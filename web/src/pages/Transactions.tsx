import { useEffect, useRef, useState, type ReactNode } from 'react';
import { MonthPicker } from '../components/MonthPicker';
import { OptionRow, Picker } from '../components/Picker';
import { Illustration, Tile } from '../components/Tile';
import { TxnList } from '../components/TxnList';
import type { Txn } from '../lib/api';
import { capitalise, monthLabel, rupees } from '../lib/format';
import { afterSheetCloses } from '../lib/backDismiss';
import { useApi, useStore } from '../lib/store';

const KINDS = [
  { value: 'counted', title: 'Counted', detail: 'Spends and refunds in your totals' },
  { value: 'refund', title: 'Refunds', detail: 'Money back that nets off spend' },
  { value: 'excluded', title: 'Not counted', detail: 'Card bills, own transfers, wallet top-ups' },
  { value: 'duplicate', title: 'Duplicates', detail: 'Second alerts for a spend already counted' },
  { value: 'all', title: 'Everything', detail: 'All of the above' },
] as const;

const SOURCES = [
  { value: '', title: 'Email + You', detail: 'Everything' },
  { value: 'email', title: 'Email', detail: 'Read from your bank and payment emails' },
  { value: 'manual', title: 'You', detail: 'Added by hand' },
] as const;

type Open = 'time' | 'category' | 'type' | 'source' | null;

function Icon({ d, className = 'size-5' }: { d: string; className?: string }) {
  return (
    <svg viewBox="0 0 24 24" className={`shrink-0 ${className}`} fill="none" stroke="currentColor" strokeWidth={2.2} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
      <path d={d} />
    </svg>
  );
}

function Chip({ active, onClick, children }: { active: boolean; onClick: () => void; children: ReactNode }) {
  return (
    <button
      type="button"
      onClick={onClick}
      aria-haspopup="dialog"
      className={`press flex min-h-11 max-w-full items-center gap-2 rounded-full pr-3 pl-4 text-detail font-semibold ${active ? 'bg-accent-soft text-on-accent-soft' : 'bg-sunken'}`}
    >
      {children}
      <Icon d="m6 9 6 6 6-6" className="size-4 opacity-70" />
    </button>
  );
}

function Message({ icon, title, detail, action, onAction }: { icon: string | null; title: string; detail: string; action: string; onAction: () => void }) {
  return (
    <div className="flex flex-col items-center px-4 pt-3 pb-10 text-center">
      <div key={icon} className="animate-pop-in">
        <Illustration icon={icon} className="size-28" />
      </div>
      <h2 className="mt-4 text-heading">{title}</h2>
      <p className="mt-1 max-w-72 text-detail text-muted">{detail}</p>
      <button type="button" onClick={onAction} className="press mt-6 min-h-12 rounded-full bg-accent px-7 text-body font-semibold text-on-accent">
        {action}
      </button>
    </div>
  );
}

function LoadingRows() {
  return (
    <div className="flex flex-col gap-6 pt-2" aria-hidden>
      {[60, 45, 70, 50, 65].map((width) => (
        <div key={width} className="flex items-center gap-3">
          <div className="skeleton size-11 shrink-0" />
          <div className="flex min-w-0 flex-1 flex-col gap-2">
            <div className="skeleton h-4" style={{ width: `${width}%` }} />
            <div className="skeleton h-3 w-2/5" />
          </div>
          <div className="skeleton h-4 w-14" />
        </div>
      ))}
    </div>
  );
}

export function TransactionsPage() {
  const { search, categories, navigate, refresh, openEditor } = useStore();
  const urlQ = search.get('q') ?? '';
  const [q, setQ] = useState(urlQ);
  const sentQ = useRef(urlQ);
  const searchBox = useRef<HTMLInputElement>(null);
  const [open, setOpen] = useState<Open>(null);
  const month = search.get('m') ?? '';
  const kind = search.get('kind') ?? 'counted';
  const cat = search.get('c') ?? '';
  const source = search.get('s') ?? '';

  const update = (changes: Record<string, string>) => {
    const next = new URLSearchParams(search);
    for (const [key, value] of Object.entries({ q, ...changes })) {
      if (value) next.set(key, value);
      else next.delete(key);
    }
    sentQ.current = next.get('q') ?? '';
    const to = `/transactions${next.size ? `?${next}` : ''}`;
    if (open) {
      afterSheetCloses(() => navigate(to, { replace: true }));
      setOpen(null);
    } else {
      navigate(to, { replace: true });
    }
  };

  const clearAll = () => {
    setQ('');
    update({ m: '', c: '', kind: '', s: '', q: '' });
  };

  useEffect(() => {
    // A URL change while a picker is open would land on the picker's own history entry.
    if (open || q === urlQ) return;
    const t = setTimeout(() => update({}), 300);
    return () => clearTimeout(t);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [q, open, search.toString()]);

  // Follow the URL when something other than this box changed it, such as tapping Activity again.
  useEffect(() => {
    if (urlQ === sentQ.current) return;
    sentQ.current = urlQ;
    setQ(urlQ);
  }, [urlQ]);

  const params = new URLSearchParams({ kind });
  if (month) params.set('month', month);
  if (cat) params.set('category', cat);
  if (source) params.set('source', source);
  if (urlQ) params.set('q', urlQ);
  const { data: txns, error } = useApi<Txn[]>(`/api/transactions?${params}`);

  const category = categories.find((c) => String(c.id) === cat);
  const kindInfo = KINDS.find((k) => k.value === kind) ?? KINDS[0];
  const sourceInfo = SOURCES.find((s) => s.value === source) ?? SOURCES[0];
  const anyActive = Boolean(month || cat || kind !== 'counted' || source || q);
  const total = (txns ?? []).reduce((s, t) => s + (t.kind === 'excluded' || t.duplicate_of ? 0 : t.kind === 'refund' ? -t.amount_paise : t.amount_paise), 0);

  return (
    <div className="flex flex-col gap-4">
      <h1 className="text-title">Activity</h1>

      <div className="relative">
        <span className="pointer-events-none absolute top-1/2 left-4.5 -translate-y-1/2 text-muted">
          <Icon d="M18 11a7 7 0 1 1-14 0 7 7 0 0 1 14 0Zm2 9-4-4" />
        </span>
        <input
          ref={searchBox}
          type="search"
          enterKeyHint="search"
          value={q}
          onChange={(e) => setQ(e.target.value)}
          onKeyDown={(e) => e.key === 'Enter' && e.currentTarget.blur()}
          aria-label="Search merchant or note"
          placeholder="Search merchant or note"
          className="h-13 w-full rounded-full bg-sunken pr-13 pl-12 text-body outline-none placeholder:text-muted focus:ring-2 focus:ring-accent focus:ring-inset [&::-webkit-search-cancel-button]:hidden"
        />
        {q && (
          <button
            type="button"
            onClick={() => {
              setQ('');
              searchBox.current?.focus();
            }}
            aria-label="Clear search"
            className="press absolute top-1 right-1 grid size-11 place-items-center rounded-full text-ink-2"
          >
            <Icon d="m7 7 10 10M17 7 7 17" />
          </button>
        )}
      </div>

      <div className="flex flex-wrap gap-2">
        <Chip active={Boolean(month)} onClick={() => setOpen('time')}>
          <Icon d="M8 3v4m8-4v4M4 10h16M6 5h12a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2Z" className="-ml-0.5 size-4.5" />
          {month ? monthLabel(month) : 'All time'}
        </Chip>
        <Chip active={Boolean(cat)} onClick={() => setOpen('category')}>
          {(cat === 'none' || category) && <Illustration icon={category?.icon ?? null} className="-ml-1.5 size-7 shrink-0" />}
          <span className="truncate">{cat === 'none' ? 'Uncategorised' : category ? capitalise(category.name) : 'All categories'}</span>
        </Chip>
        <Chip active={kind !== 'counted'} onClick={() => setOpen('type')}>
          {kindInfo.title}
        </Chip>
        <Chip active={Boolean(source)} onClick={() => setOpen('source')}>
          {source ? `Added by ${sourceInfo.title}` : 'Email + You'}
        </Chip>
      </div>

      <div className="flex min-h-11 items-center justify-between gap-3">
        <p className="min-w-0 text-detail text-ink-2" role="status">
          {txns && (
            <>
              {txns.length} transaction{txns.length === 1 ? '' : 's'}
              {txns.length > 0 && (kind === 'counted' || kind === 'refund') && <span className="font-semibold text-ink"> · {total < 0 && '−'}{rupees(Math.abs(total))}</span>}
            </>
          )}
        </p>
        {anyActive && txns?.length !== 0 && (
          <button type="button" onClick={clearAll} className="press -mr-3 min-h-11 shrink-0 rounded-full px-3 text-detail font-semibold text-good">
            Clear all
          </button>
        )}
      </div>

      <section aria-label="Transactions">
        {txns?.length ? (
          <TxnList txns={txns} />
        ) : txns && anyActive ? (
          <Message icon={category?.icon ?? null} title="Nothing matches" detail="Try another word, or clear the filters to see every spend." action="Clear all" onAction={clearAll} />
        ) : txns ? (
          <Message icon="🛍" title="No transactions yet" detail="Spends read from your emails show up here. You can add one by hand too." action="Add a spend" onAction={() => openEditor({})} />
        ) : error ? (
          <Message icon={null} title="Couldn’t load this" detail="Check your connection and try again." action="Try again" onAction={refresh} />
        ) : (
          <LoadingRows />
        )}
      </section>

      {open === 'time' && (
        <Picker title="Time" onClose={() => setOpen(null)}>
          <MonthPicker allowAll value={month} onPick={(m) => update({ m })} />
        </Picker>
      )}
      {open === 'category' && (
        <Picker title="Category" onClose={() => setOpen(null)}>
          <div className="flex flex-col gap-1">
            <OptionRow
              selected={!cat}
              title="All categories"
              leading={
                <span className={`grid size-11 shrink-0 place-items-center rounded-2xl ${cat ? 'bg-sunken' : 'bg-veil'}`}>
                  <Icon d="M5 5h5v5H5zM14 5h5v5h-5zM5 14h5v5H5zM14 14h5v5h-5z" />
                </span>
              }
              onClick={() => update({ c: '' })}
            />
            {categories
              .filter((c) => !c.archived)
              .map((c) => (
                <OptionRow
                  key={c.id}
                  selected={cat === String(c.id)}
                  title={capitalise(c.name)}
                  leading={<Tile icon={c.icon} color={c.color} />}
                  onClick={() => update({ c: String(c.id) })}
                />
              ))}
            <OptionRow selected={cat === 'none'} title="Uncategorised" leading={<Tile icon={null} color={null} />} onClick={() => update({ c: 'none' })} />
          </div>
        </Picker>
      )}
      {open === 'type' && (
        <Picker title="Type" onClose={() => setOpen(null)}>
          <div className="flex flex-col gap-1">
            {KINDS.map((k) => (
              <OptionRow key={k.value} selected={kind === k.value} title={k.title} detail={k.detail} onClick={() => update({ kind: k.value === 'counted' ? '' : k.value })} />
            ))}
          </div>
        </Picker>
      )}
      {open === 'source' && (
        <Picker title="Added by" onClose={() => setOpen(null)}>
          <div className="flex flex-col gap-1">
            {SOURCES.map((s) => (
              <OptionRow key={s.title} selected={source === s.value} title={s.title} detail={s.detail} onClick={() => update({ s: s.value })} />
            ))}
          </div>
        </Picker>
      )}
    </div>
  );
}
