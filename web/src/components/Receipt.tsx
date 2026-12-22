import { useEffect, useRef, useState, type ReactNode } from 'react';
import { api, type EmailRow, type Txn, type TxnInput } from '../lib/api';
import { useBackDismiss } from '../lib/backDismiss';
import { capitalise, rupees, timeLabel } from '../lib/format';
import { viewTransition } from '../lib/motion';
import { recategorise } from '../lib/recategorise';
import { useApi, useStore } from '../lib/store';
import { OrderItems } from './OrderItems';
import { OptionRow, Picker, useSwipeToClose } from './Picker';
import { Illustration, Tile } from './Tile';

const INSTRUMENTS: Record<string, string> = { UPI: 'UPI', CC: 'Credit card', DC: 'Debit card', WALLET: 'Wallet', ACCOUNT: 'Bank account' };
const CATEGORISED_BY: Record<string, string> = {
  user: 'You',
  rule: 'Your pick for this merchant',
  history: 'Your past spends here',
  seed: 'The merchant’s name',
  order: 'What you bought',
  llm: 'A guess',
};

let morphing = false;

/** Opens the receipt by growing the tapped row into its card. Without view transitions the receipt slides up instead. */
export async function morphToReceipt(row: HTMLElement, open: () => void) {
  const parts: [HTMLElement, string][] = [[row, 'txn-card'], ...[...row.querySelectorAll<HTMLElement>('[data-morph]')].map((el): [HTMLElement, string] => [el, el.dataset.morph!])];
  parts.forEach(([el, name]) => (el.style.viewTransitionName = name));
  try {
    await viewTransition(() => {
      // The receipt takes these names over, and a name may only appear once.
      parts.forEach(([el]) => (el.style.viewTransitionName = ''));
      morphing = 'startViewTransition' in document;
      open();
    });
  } finally {
    morphing = false;
  }
}

export function useDeleteTxn() {
  const { openEditor, openReceipt, refresh, showToast } = useStore();
  return async (txn: Partial<Txn>) => {
    await api.del(`/api/transactions/${txn.id}`);
    openEditor((open) => (open?.id === txn.id ? null : open));
    openReceipt((open) => (open?.id === txn.id ? null : open));
    refresh();
    showToast(`Deleted ${txn.label ?? txn.merchant}`, {
      label: 'Undo',
      run: () => void api.post(`/api/transactions/${txn.id}/restore`).then(refresh),
    });
  };
}

export const canLearn = (txn: Partial<Txn>) => txn.merchant_key !== 'unknown' && txn.kind !== 'excluded';

export function LearnSwitch({ merchant, on, onChange }: { merchant: string; on: boolean; onChange: (on: boolean) => void }) {
  return (
    <label className="flex min-h-16 cursor-pointer items-center justify-between gap-4 rounded-input bg-sunken px-4 py-3">
      <span className="min-w-0">
        <span className="block text-detail font-semibold break-words">Always use for “{merchant}”</span>
        <span className="block text-detail text-muted">{on ? 'Past and future spends move too' : 'Off: only this spend changes'}</span>
      </span>
      <input type="checkbox" role="switch" checked={on} onChange={(e) => onChange(e.target.checked)} className="peer sr-only" />
      <span
        aria-hidden
        className="relative h-8 w-13 shrink-0 rounded-full bg-muted transition-colors peer-checked:bg-accent peer-focus-visible:outline-2 peer-focus-visible:outline-offset-2 peer-focus-visible:outline-accent after:absolute after:top-1 after:left-1 after:size-6 after:rounded-full after:bg-on-accent after:transition-transform after:duration-300 after:ease-spring peer-checked:after:translate-x-5"
      />
    </label>
  );
}

export function Receipt() {
  const { viewing } = useStore();
  return viewing && <Sheet key={viewing.id} txn={viewing} />;
}

function Sheet({ txn }: { txn: Txn }) {
  const { openEditor, openReceipt, refresh, showToast, categories } = useStore();
  const [slideUp] = useState(!morphing);
  const [picking, setPicking] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const panel = useRef<HTMLDivElement>(null);
  const close = () => openReceipt(null);
  // A reply can arrive after this receipt was closed, or another one opened.
  const replace = (next: Txn | null) => openReceipt((open) => (open?.id === txn.id ? next : open));
  const swipe = useSwipeToClose(close);
  const deleteTxn = useDeleteTxn();
  useBackDismiss(close);

  const { data, error } = useApi<Txn>(`/api/transactions/${txn.id}`);
  useEffect(() => {
    if (data) openReceipt(data);
  }, [data, openReceipt]);
  useEffect(() => {
    if (error === 'not found') openReceipt(null);
  }, [error, openReceipt]);

  useEffect(() => {
    const before = document.activeElement as HTMLElement | null;
    panel.current?.focus({ preventScroll: true });
    return () => before?.focus({ preventScroll: true });
  }, []);

  async function attempt(action: () => Promise<void>) {
    try {
      await action();
    } catch (e) {
      const message = (e as Error).message;
      if (message === 'not found') replace(null);
      showToast(message === 'not found' ? 'This spend was deleted' : message);
    }
  }

  const patch = (body: TxnInput, message: string) =>
    attempt(async () => {
      replace(await api.patch<Txn>(`/api/transactions/${txn.id}`, body));
      refresh();
      showToast(message);
    });

  const file = (categoryId: number, learn: boolean) =>
    attempt(async () => {
      setPicking(false);
      if (categoryId === txn.category_id && !txn.needs_review && !learn) return;
      const { saved, undo } = await recategorise(txn.id, categoryId, learn);
      replace(saved);
      refresh();
      const name = capitalise(categories.find((c) => c.id === categoryId)?.name);
      const runUndo = () => void undo().then(refresh, (e: Error) => showToast(e.message, { label: 'Try again', run: runUndo }));
      showToast(learn ? `${txn.merchant} is now ${name}` : `Filed under ${name}`, { label: 'Undo', run: runUndo });
    });

  async function remove() {
    setDeleting(true);
    await attempt(() => deleteTxn(txn));
    setDeleting(false);
  }

  const excluded = txn.kind === 'excluded';
  const tint = (!excluded && txn.category_color) || undefined;
  const needsReview = !!txn.needs_review && !excluded && !txn.duplicate_of;
  const amount = `${txn.kind === 'refund' ? '−' : ''}${rupees(txn.amount_paise)}`;
  const store = txn.order_store ?? txn.merchant;

  return (
    <>
      <div className="fixed inset-0 z-40" role="dialog" aria-modal aria-label="Transaction">
        <div className="absolute inset-0 animate-fade-in bg-black/50" onClick={close} />
        <div
          ref={panel}
          tabIndex={-1}
          style={swipe.style}
          className={`absolute inset-0 flex flex-col overflow-clip bg-bg pt-[env(safe-area-inset-top)] outline-none transition-transform duration-200 md:inset-y-4 md:right-4 md:left-auto md:w-[440px] md:rounded-card ${slideUp ? 'animate-sheet-up md:animate-fade-in' : ''}`}
        >
          <header className="relative flex h-17 shrink-0 items-center justify-center">
            <h2 {...swipe.handlers} className="grid size-full touch-none place-items-center text-body font-bold select-none">
              Transaction
            </h2>
            <button type="button" onClick={close} aria-label="Back" className="press absolute left-4 grid size-11 place-items-center rounded-full bg-sunken">
              <Chevron className="size-5 rotate-90" />
            </button>
          </header>

          <div className="min-h-0 flex-1 overflow-y-auto overscroll-contain px-4 pt-1 pb-6">
            <div
              className={`card-tint scallop flex flex-col items-center px-5 pt-7 pb-10 text-center ${tint ? '' : 'bg-line'}`}
              style={{ '--tile': tint, viewTransitionName: 'txn-card' } as React.CSSProperties}
            >
              <span style={{ viewTransitionName: 'txn-art' }}>
                <Illustration icon={excluded ? '⇄' : txn.category_icon} className="size-36" />
              </span>
              <h3 style={{ viewTransitionName: 'txn-name' }} className="mt-3 max-w-full text-heading break-words text-balance">
                {txn.label ?? txn.merchant}
              </h3>
              <p
                style={{ viewTransitionName: 'txn-amount' }}
                className={`mt-2 ${amount.length > 12 ? 'text-title' : 'text-display'} ${excluded || txn.duplicate_of ? 'text-on-tint' : ''}`}
              >
                {amount}
              </p>
              {excluded ? (
                <span className="mt-4 flex min-h-11 items-center rounded-full bg-veil px-5 font-semibold">Not counted</span>
              ) : (
                <button
                  type="button"
                  onClick={() => setPicking(true)}
                  aria-haspopup="dialog"
                  aria-label={txn.category_name ? `Category: ${capitalise(txn.category_name)}. Change` : 'Pick a category'}
                  className="press mt-4 flex min-h-11 items-center gap-1.5 rounded-full bg-veil pr-4 pl-5 font-semibold"
                >
                  {capitalise(txn.category_name) || 'Pick a category'}
                  <Chevron className="size-4" />
                </button>
              )}
            </div>

            {needsReview && txn.category_id && (
              <Notice
                text={`${capitalise(txn.category_name)} is a guess. Is it right?`}
                action="Yes, it’s right"
                onAction={() => patch({ category_id: txn.category_id }, `Filed under ${capitalise(txn.category_name)}`)}
              />
            )}
            {txn.duplicate_of && (
              <Notice
                text="Hidden as a duplicate of another alert for the same spend."
                action="Not a duplicate"
                onAction={() => patch({ not_duplicate: true }, 'Counted as its own spend')}
              />
            )}

            <dl className="mt-2 divide-y divide-line">
              <Row name="Date">
                {new Date(txn.txn_at).toLocaleDateString('en-IN', { weekday: 'short', day: 'numeric', month: 'short', year: 'numeric' })}
                {timeLabel(txn.txn_at) && <span className="block text-detail text-muted">{timeLabel(txn.txn_at)}</span>}
              </Row>
              {txn.instrument && (
                <Row name="Paid with">
                  {INSTRUMENTS[txn.instrument] ?? txn.instrument}
                  {(txn.bank || txn.account_last4) && (
                    <span className="block text-detail text-muted">{[txn.bank?.toUpperCase(), txn.account_last4 && `••${txn.account_last4}`].filter(Boolean).join(' ')}</span>
                  )}
                </Row>
              )}
              {txn.label && (
                <Row name="Shop">
                  {store}
                  {store.toLowerCase() !== txn.merchant.toLowerCase() && <span className="block text-detail text-muted">Billed as {txn.merchant}</span>}
                </Row>
              )}
              <Row name="Type">
                <Status txn={txn} needsReview={needsReview} />
                {txn.exclude_reason && <span className="mt-1.5 block text-detail text-muted">{capitalise(txn.exclude_reason)}</span>}
              </Row>
              {txn.note && <Row name="Note">{txn.note}</Row>}
              {txn.ref_no && <Row name="Reference">{txn.ref_no}</Row>}
              {txn.source === 'manual' ? (
                <Row name="Added by">You</Row>
              ) : (
                txn.categorised_by && <Row name="Category from">{CATEGORISED_BY[txn.categorised_by] ?? capitalise(txn.categorised_by)}</Row>
              )}
            </dl>

            <div className="mt-8 flex flex-col gap-8 empty:hidden">
              {txn.order_id && <OrderItems txn={txn} onChange={refresh} />}
              {txn.email_id && <OriginalEmail id={txn.email_id} />}
            </div>

            <button type="button" onClick={remove} disabled={deleting} className="mx-auto mt-6 block min-h-11 rounded-full px-5 text-detail font-semibold text-danger disabled:opacity-50">
              Delete spend
            </button>
          </div>

          <footer className="pb-safe shrink-0 px-4">
            <div className="flex gap-3 pt-2 pb-4">
              <button type="button" onClick={() => openEditor(txn)} className="press h-14 flex-1 rounded-full font-bold ring-[1.5px] ring-muted/50 ring-inset">
                Edit
              </button>
              <button type="button" onClick={close} className="press h-14 flex-[2] rounded-full bg-accent font-bold text-on-accent">
                Done
              </button>
            </div>
          </footer>
        </div>
      </div>
      {picking && <CategoryPicker txn={txn} onClose={() => setPicking(false)} onPick={file} />}
    </>
  );
}

function CategoryPicker({ txn, onClose, onPick }: { txn: Txn; onClose: () => void; onPick: (categoryId: number, learn: boolean) => void }) {
  const { categories } = useStore();
  const [learn, setLearn] = useState(false);
  return (
    <Picker title="Category" onClose={onClose}>
      {canLearn(txn) && <LearnSwitch merchant={txn.merchant} on={learn} onChange={setLearn} />}
      <div className="mt-3 flex flex-col gap-1">
        {categories
          .filter((c) => !c.archived)
          .map((c) => (
            <OptionRow
              key={c.id}
              selected={c.id === txn.category_id}
              title={capitalise(c.name)}
              leading={<Tile icon={c.icon} color={c.color} size="sm" />}
              onClick={() => onPick(c.id, learn)}
            />
          ))}
      </div>
    </Picker>
  );
}

function Row({ name, children }: { name: string; children: ReactNode }) {
  return (
    <div className="flex min-h-15 items-center justify-between gap-6 py-3.5">
      <dt className="shrink-0 text-ink-2">{name}</dt>
      <dd className="min-w-0 text-right font-bold break-words">{children}</dd>
    </div>
  );
}

function Status({ txn, needsReview }: { txn: Txn; needsReview: boolean }) {
  const chip = 'inline-flex min-h-8 items-center gap-1.5 rounded-full px-3.5 text-detail font-semibold';
  if (txn.kind === 'excluded') return <span className={`${chip} bg-sunken text-ink-2`}>Not spend</span>;
  if (txn.duplicate_of) return <span className={`${chip} bg-sunken text-ink-2`}>Duplicate</span>;
  return (
    <span className="flex flex-wrap justify-end gap-2">
      {needsReview && <span className={`${chip} bg-butter text-ink`}>Needs review</span>}
      <span className={`${chip} bg-accent-soft text-on-accent-soft`}>{capitalise(txn.kind)}</span>
    </span>
  );
}

function Notice({ text, action, onAction }: { text: string; action: string; onAction: () => void }) {
  return (
    <div className="mt-4 flex flex-wrap items-center justify-between gap-x-4 gap-y-3 rounded-card-sm bg-butter p-4 text-ink">
      <p className="min-w-0 flex-[1_1_10rem] text-detail font-medium">{text}</p>
      <button type="button" onClick={onAction} className="press min-h-11 shrink-0 rounded-full bg-veil px-4 text-detail font-semibold">
        {action}
      </button>
    </div>
  );
}

function OriginalEmail({ id }: { id: string }) {
  const [open, setOpen] = useState(false);
  const { data, error } = useApi<EmailRow>(open ? `/api/emails/${encodeURIComponent(id)}` : null);
  return (
    <section>
      <button type="button" onClick={() => setOpen(!open)} aria-expanded={open} className="press flex min-h-13 w-full items-center justify-between rounded-full bg-sunken px-5 text-detail font-semibold">
        {open ? 'Hide original email' : 'Show original email'}
        <Chevron className={`size-4 ${open ? 'rotate-180' : ''}`} />
      </button>
      {open && (
        <div className="mt-2 rounded-card-sm bg-sunken p-5 text-detail break-words whitespace-pre-wrap text-ink-2">
          {data ? (
            <>
              <strong className="mb-1 block text-ink">{data.subject}</strong>
              {data.body_text?.trim().slice(0, 1500)}
            </>
          ) : (
            (error ?? 'Loading…')
          )}
        </div>
      )}
    </section>
  );
}

function Chevron({ className }: { className: string }) {
  return (
    <svg viewBox="0 0 24 24" className={className} fill="none" stroke="currentColor" strokeWidth={2.2} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
      <path d="m6 9 6 6 6-6" />
    </svg>
  );
}
