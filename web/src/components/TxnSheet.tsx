import { useEffect, useRef, useState } from 'react';
import { api, type Kind, type MerchantSuggestion, type Txn, type TxnInput } from '../lib/api';
import { useBackDismiss } from '../lib/backDismiss';
import { amountToPaise, capitalise, groupAmountInput, nowLocal, rupees } from '../lib/format';
import { useStore } from '../lib/store';
import { CategoryChips } from './CategoryChips';
import { useSwipeToClose } from './Picker';
import { canLearn, LearnSwitch, Receipt, useDeleteTxn } from './Receipt';
import { Tile } from './Tile';

const field = 'min-h-13 w-full min-w-0 rounded-input bg-sunken px-4 text-body text-ink outline-accent placeholder:font-normal placeholder:text-muted focus:outline-2';
const label = 'text-detail font-semibold text-ink-2';

export function TxnSheet() {
  const { editing } = useStore();
  return (
    <>
      <Receipt />
      {editing && <Form key={editing.id ?? `new-${editing.email_id ?? ''}`} txn={editing} />}
    </>
  );
}

const dayPart = (iso: string) => iso.slice(0, 10);
function shiftDays(localIso: string, days: number) {
  const d = new Date(`${localIso}:00`);
  d.setDate(d.getDate() + days);
  const p = (n: number) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}${localIso.slice(10)}`;
}

/** On phones the keyboard covers the page instead of shrinking it; this is the part of the screen still visible above it. */
function useAreaAboveKeyboard() {
  const [area, setArea] = useState<{ top: number; height: number }>();
  useEffect(() => {
    const view = window.visualViewport;
    if (!view) return;
    const update = () => setArea(view.scale === 1 && innerHeight - view.height > 100 ? { top: view.offsetTop, height: view.height } : undefined);
    update();
    view.addEventListener('resize', update);
    view.addEventListener('scroll', update);
    return () => {
      view.removeEventListener('resize', update);
      view.removeEventListener('scroll', update);
    };
  }, []);
  useEffect(() => {
    if (area?.height) document.activeElement?.scrollIntoView({ block: 'nearest' });
  }, [area?.height]);
  return area;
}

function Form({ txn }: { txn: Partial<Txn> }) {
  const { categories, showToast, refresh, openEditor, openReceipt, viewing } = useStore();
  const isNew = !txn.id;
  const close = () => openEditor(null);
  const deleteTxn = useDeleteTxn();
  const [amount, setAmount] = useState(txn.amount_paise ? groupAmountInput(String(txn.amount_paise / 100)) : '');
  const [merchant, setMerchant] = useState(txn.merchant ?? '');
  const [when, setWhen] = useState(txn.txn_at?.slice(0, 16) ?? nowLocal());
  const [categoryId, setCategoryId] = useState<number | null>(txn.category_id ?? null);
  const [kind, setKind] = useState<Kind>(txn.kind ?? 'spend');
  const [note, setNote] = useState(txn.note ?? '');
  const [applyAll, setApplyAll] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [suggestions, setSuggestions] = useState<MerchantSuggestion[]>([]);
  const [merchantFocused, setMerchantFocused] = useState(false);
  const amountRef = useRef<HTMLInputElement>(null);
  const area = useAreaAboveKeyboard();
  const swipe = useSwipeToClose(close);
  useBackDismiss(close);

  useEffect(() => {
    if (isNew) amountRef.current?.focus();
  }, [isNew]);

  useEffect(() => {
    if (!isNew) return;
    const t = setTimeout(() => {
      api.get<MerchantSuggestion[]>(`/api/merchants?q=${encodeURIComponent(merchant.trim())}`).then(setSuggestions).catch(() => {});
    }, 150);
    return () => clearTimeout(t);
  }, [merchant, isNew]);

  const category = categories.find((c) => c.id === categoryId);
  const tint = (kind !== 'excluded' && category?.color) || undefined;
  const categoryChanged = categoryId !== null && categoryId !== (txn.category_id ?? null);
  const learnable = !isNew && categoryChanged && canLearn({ ...txn, kind });
  const today = dayPart(nowLocal());
  const yesterday = dayPart(shiftDays(nowLocal(), -1));
  const visibleSuggestions = suggestions.filter((s) => s.merchant.toLowerCase() !== merchant.trim().toLowerCase()).slice(0, 5);

  function pickSuggestion(s: MerchantSuggestion) {
    setMerchant(s.merchant);
    if (s.category_id && categoryId === null) setCategoryId(s.category_id);
  }

  async function save() {
    const paise = amountToPaise(amount);
    if (!(paise > 0)) return setError('Enter an amount');
    if (!merchant.trim()) return setError('Enter where you spent it');
    setBusy(true);
    setError(null);
    const body: TxnInput = { amount_paise: paise, merchant: merchant.trim(), txn_at: when, category_id: categoryId, note: note.trim() || null, kind };
    const learn = learnable && applyAll;
    try {
      if (isNew) await api.post('/api/transactions', { ...body, email_id: txn.email_id ?? undefined, order_id: txn.order_id ?? undefined });
      else {
        const saved = await api.patch<Txn>(`/api/transactions/${txn.id}`, { ...body, apply_to_merchant: learn });
        openReceipt((open) => (open?.id === saved.id ? saved : open));
      }
      close();
      refresh();
      showToast(isNew ? `Added ${rupees(paise)} · ${merchant.trim()}` : learn ? `Saved · ${txn.merchant} is now ${capitalise(category?.name)}` : 'Saved');
    } catch (e) {
      setError((e as Error).message);
      setBusy(false);
    }
  }

  async function remove() {
    setBusy(true);
    try {
      await deleteTxn(txn);
    } catch (e) {
      setError((e as Error).message);
      setBusy(false);
    }
  }

  const kinds: Kind[] = isNew ? ['spend', 'refund'] : ['spend', 'refund', 'excluded'];

  return (
    <div className="fixed inset-0 z-50" role="dialog" aria-modal aria-label={isNew ? 'Add spend' : 'Edit spend'}>
      <div className={`absolute inset-0 animate-fade-in bg-black/50 ${viewing ? 'md:bg-transparent' : ''}`} onClick={close} />
      <div className="pointer-events-none absolute inset-x-0 top-0 h-full" style={area}>
        <form
          onSubmit={(e) => {
            e.preventDefault();
            save();
          }}
          style={swipe.style}
          className="pointer-events-auto absolute inset-x-0 bottom-0 flex max-h-[94%] animate-sheet-up flex-col overflow-clip rounded-t-sheet bg-bg transition-transform duration-200 md:inset-y-4 md:right-4 md:left-auto md:max-h-none md:w-[440px] md:animate-fade-in md:rounded-card"
        >
          <header className="relative shrink-0">
            <div {...swipe.handlers} className="touch-none px-5 pt-2.5 pb-3 select-none">
              <div className="mx-auto mb-1 h-1.5 w-10 rounded-full bg-line md:invisible" aria-hidden />
              <h2 className="flex h-11 items-center text-heading">{isNew ? 'Add spend' : 'Edit spend'}</h2>
            </div>
            <button type="button" onClick={close} aria-label="Close" className="press absolute right-4 bottom-3 grid size-11 place-items-center rounded-full bg-sunken">
              <svg viewBox="0 0 24 24" className="size-5" fill="none" stroke="currentColor" strokeWidth={2.2} strokeLinecap="round" aria-hidden>
                <path d="M6 6l12 12M18 6 6 18" />
              </svg>
            </button>
          </header>

          <div className="flex min-h-0 flex-1 flex-col gap-6 overflow-y-auto overscroll-contain px-5 pb-6">
            <label
              className={`card-tint flex min-h-28 shrink-0 cursor-text items-center justify-center gap-1 px-4 transition-colors duration-300 ${tint ? '' : 'bg-sunken'}`}
              style={{ '--tile': tint } as React.CSSProperties}
            >
              <span className={amount.length > 11 ? 'text-heading' : 'text-title'}>₹</span>
              <span className={`inline-grid min-w-[1ch] ${amount.length > 11 ? 'text-title' : 'text-display'}`}>
                <span className="invisible col-start-1 row-start-1 whitespace-pre" aria-hidden>
                  {amount || '0'}
                </span>
                <input
                  ref={amountRef}
                  value={amount}
                  onChange={(e) => setAmount(groupAmountInput(e.target.value))}
                  inputMode="decimal"
                  placeholder="0"
                  size={1}
                  aria-label="Amount"
                  className="col-start-1 row-start-1 w-full min-w-0 bg-transparent tracking-[inherit] outline-none placeholder:text-ink/35"
                />
              </span>
            </label>

            <div className="flex flex-col gap-2">
              <div className="flex rounded-full bg-sunken p-1" role="radiogroup" aria-label="Type">
                {kinds.map((k) => (
                  <button
                    key={k}
                    type="button"
                    role="radio"
                    aria-checked={kind === k}
                    onClick={() => setKind(k)}
                    className={`press min-h-11 flex-1 rounded-full px-1 text-detail font-semibold ${kind === k ? 'bg-accent-soft text-on-accent-soft' : 'text-ink-2'}`}
                  >
                    {k === 'excluded' ? 'Not spend' : capitalise(k)}
                  </button>
                ))}
              </div>
              {kind === 'excluded' && <p className="px-1 text-detail text-muted">Not counted: card bill payments, transfers to your own accounts, wallet top-ups.</p>}
            </div>

            <div className="flex flex-col gap-2">
              <label htmlFor="merchant" className={label}>
                Where
              </label>
              <input
                id="merchant"
                value={merchant}
                onChange={(e) => setMerchant(e.target.value)}
                onFocus={() => setMerchantFocused(true)}
                onBlur={() => setTimeout(() => setMerchantFocused(false), 150)}
                placeholder="Swiggy, petrol pump, …"
                autoComplete="off"
                maxLength={80}
                className={`${field} scroll-mb-18`}
              />
              {isNew && merchantFocused && visibleSuggestions.length > 0 && (
                <div className="no-scrollbar -mx-5 flex shrink-0 gap-2 overflow-x-auto px-5">
                  {visibleSuggestions.map((s) => {
                    const cat = categories.find((c) => c.id === s.category_id);
                    return (
                      <button
                        key={s.merchant}
                        type="button"
                        onMouseDown={(e) => e.preventDefault()}
                        onClick={() => pickSuggestion(s)}
                        className="press flex min-h-11 max-w-60 shrink-0 items-center gap-2 rounded-full bg-sunken py-1.5 pr-4 pl-1.5 text-detail font-semibold"
                      >
                        <Tile icon={cat?.icon} color={cat?.color} size="sm" />
                        <span className="truncate">{s.merchant}</span>
                      </button>
                    );
                  })}
                </div>
              )}
              {isNew && txn.order_id && <p className="px-1 text-detail text-muted">This spend will be linked to the order you picked in Review.</p>}
            </div>

            <div className="flex flex-col gap-2">
              <span className={label}>When</span>
              <div className="flex flex-wrap gap-2">
                {[
                  ['Today', today],
                  ['Yesterday', yesterday],
                ].map(([name, day]) => (
                  <button
                    key={name}
                    type="button"
                    onClick={() => setWhen(`${day}${when.slice(10)}`)}
                    aria-pressed={dayPart(when) === day}
                    className={`press min-h-11 rounded-full px-5 text-detail font-semibold ${dayPart(when) === day ? 'bg-accent text-on-accent' : 'bg-sunken'}`}
                  >
                    {name}
                  </button>
                ))}
                <input
                  type="datetime-local"
                  value={when}
                  onChange={(e) => e.target.value && setWhen(e.target.value)}
                  aria-label="Date and time"
                  className={field}
                />
              </div>
            </div>

            {kind !== 'excluded' && (
              <div className="flex flex-col gap-2">
                <span className={label}>Category</span>
                <CategoryChips value={categoryId} onChange={setCategoryId} />
                {learnable && (
                  <div className="mt-1">
                    <LearnSwitch merchant={txn.merchant!} on={applyAll} onChange={setApplyAll} />
                  </div>
                )}
              </div>
            )}

            <div className="flex flex-col gap-2">
              <label htmlFor="note" className={label}>
                Note
              </label>
              <input id="note" value={note} onChange={(e) => setNote(e.target.value)} placeholder="Optional" maxLength={500} className={field} />
            </div>

            {!isNew && (
              <button type="button" onClick={remove} disabled={busy} className="-my-2 min-h-11 self-center rounded-full px-5 text-detail font-semibold text-danger">
                Delete spend
              </button>
            )}
          </div>

          <footer className="pb-safe shrink-0 px-5">
            {error && (
              <p role="alert" className="pt-2 text-detail font-medium text-danger">
                {error}
              </p>
            )}
            <button type="submit" disabled={busy} className="press mt-2 mb-4 h-14 w-full rounded-full bg-accent font-bold text-on-accent disabled:opacity-50">
              {isNew ? 'Add spend' : 'Save changes'}
            </button>
          </footer>
        </form>
      </div>
    </div>
  );
}
