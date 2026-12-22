import type { Txn } from '../lib/api';
import { capitalise, dayLabel, rupees, timeLabel } from '../lib/format';
import { useStore } from '../lib/store';
import { morphToReceipt } from './Receipt';
import { Tile } from './Tile';

const signed = (paise: number) => `${paise < 0 ? '−' : ''}${rupees(Math.abs(paise))}`;

export function TxnRow({ t, showDay = false }: { t: Txn; showDay?: boolean }) {
  const { openReceipt } = useStore();
  const uncounted = t.kind === 'excluded' || !!t.duplicate_of;
  const category = t.kind === 'excluded' ? t.exclude_reason : capitalise(t.category_name) || 'Uncategorised';
  // With an order label ("Lunch", "Groceries") the shop moves to the second line.
  const store = t.label ? (t.order_store ?? t.merchant) : null;
  const account = t.instrument && t.account_last4 ? `${t.instrument} ••${t.account_last4}` : t.source === 'manual' ? 'Added by you' : t.instrument;
  const sub = (showDay ? [store ?? category, dayLabel(t.txn_at.slice(0, 10))] : [store, category, timeLabel(t.txn_at), account]).filter(Boolean);

  return (
    <button
      type="button"
      onClick={(e) => morphToReceipt(e.currentTarget, () => openReceipt(t))}
      className="relative isolate flex min-h-17 w-full items-center gap-3.5 py-3 text-left before:absolute before:-inset-x-2.5 before:inset-y-1 before:-z-10 before:rounded-card-sm before:transition-colors hover:before:bg-sunken active:before:bg-sunken"
    >
      <span data-morph="txn-art" className="shrink-0">
        <Tile icon={t.kind === 'excluded' ? '⇄' : t.category_icon} color={t.kind === 'excluded' ? null : t.category_color} />
      </span>
      <span className="min-w-0 flex-1">
        <span className="flex items-center gap-1.5">
          <span data-morph="txn-name" className={`truncate text-body font-bold tracking-[-0.01em] ${uncounted ? 'text-muted line-through decoration-1' : ''}`}>
            {t.label ?? t.merchant}
          </span>
          {t.kind === 'refund' && <Pill>refund</Pill>}
          {t.duplicate_of && <Pill>duplicate</Pill>}
          {!!t.needs_review && !uncounted && <Pill tone="warn">review</Pill>}
        </span>
        <span className="block truncate text-detail text-muted">{sub.join(' · ')}</span>
        {t.note && <span className="block truncate text-detail text-ink-2">{t.note}</span>}
      </span>
      <span
        data-morph="txn-amount"
        className={`shrink-0 text-right text-body font-bold tracking-[-0.01em] ${t.kind === 'refund' ? 'text-good' : uncounted ? 'text-muted' : ''}`}
      >
        {t.kind === 'refund' ? '−' : ''}
        {rupees(t.amount_paise)}
      </span>
    </button>
  );
}

export function Pill({ children, tone }: { children: string; tone?: 'warn' }) {
  return <span className={`shrink-0 rounded-full px-2 py-px text-tab ${tone === 'warn' ? 'bg-butter text-ink' : 'bg-line text-ink-2'}`}>{children}</span>;
}

/** Rows grouped by day. Without `headings` it is one plain list, and each row says its day unless `showDay` is off. */
export function TxnList({ txns, empty = 'Nothing here.', headings = true, showDay = !headings }: { txns: Txn[]; empty?: string; headings?: boolean; showDay?: boolean }) {
  if (!txns.length) return <p className="py-10 text-center text-detail text-muted">{empty}</p>;
  if (!headings) return <Rows txns={txns} showDay={showDay} />;

  const groups = new Map<string, Txn[]>();
  for (const t of txns) {
    const day = t.txn_at.slice(0, 10);
    groups.set(day, [...(groups.get(day) ?? []), t]);
  }

  return (
    <div className="flex flex-col gap-6">
      {[...groups].map(([day, list]) => {
        const counted = list.filter((t) => t.kind !== 'excluded' && !t.duplicate_of);
        const total = counted.reduce((s, t) => s + (t.kind === 'refund' ? -t.amount_paise : t.amount_paise), 0);
        return (
          <section key={day}>
            <h3 className="flex justify-between gap-4 pb-1 text-detail font-semibold text-muted">
              <span>{dayLabel(day)}</span>
              {counted.length > 0 && <span>{signed(total)}</span>}
            </h3>
            <Rows txns={list} showDay={showDay} />
          </section>
        );
      })}
    </div>
  );
}

function Rows({ txns, showDay }: { txns: Txn[]; showDay: boolean }) {
  return (
    <ul className="divide-y divide-line">
      {txns.map((t) => (
        <li key={t.id}>
          <TxnRow t={t} showDay={showDay} />
        </li>
      ))}
    </ul>
  );
}
