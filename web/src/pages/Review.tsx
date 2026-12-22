import { useState, type ReactNode } from 'react';
import { Wallet } from '../components/art';
import { CategoryChips } from '../components/CategoryChips';
import { OptionRow, Picker } from '../components/Picker';
import { Tile } from '../components/Tile';
import { Pill } from '../components/TxnList';
import { api, type Candidate, type EmailRow, type Order, type Txn } from '../lib/api';
import { capitalise, dayLabel, rupees, timeLabel } from '../lib/format';
import { useApi, useStore } from '../lib/store';

const btn = 'press min-h-11 rounded-full px-1 text-sm whitespace-nowrap font-semibold outline-offset-2 outline-ink focus-visible:outline-2 disabled:opacity-50';
const primary = `${btn} bg-accent text-on-accent`;
const quiet = `${btn} bg-bg text-ink`;
const cardClass = 'min-w-0 rounded-card-sm bg-sunken p-4';

function CardHead({ tile, title, detail, amount }: { tile: ReactNode; title: string; detail: string[]; amount?: ReactNode }) {
  return (
    <span className="flex w-full items-center gap-3">
      {tile}
      <span className="min-w-0 flex-1">
        <span className="line-clamp-2 leading-5 font-semibold break-words">{title}</span>
        <span className="mt-0.5 flex flex-wrap gap-x-1 text-detail text-muted">
          {detail.map((part, i) => (
            <span key={part} className="max-w-full truncate">
              {part}
              {i < detail.length - 1 && ' ·'}
            </span>
          ))}
        </span>
      </span>
      {amount && <span className="flex shrink-0 flex-col items-end gap-1 text-lg font-bold tracking-tight max-[359px]:text-base">{amount}</span>}
    </span>
  );
}

/** An order whose payment we couldn't find: add it as a spend, attach it to one, or drop it. */
function OrderCard({ o }: { o: Order }) {
  const { refresh, openEditor, categories, showToast } = useStore();
  const [linking, setLinking] = useState(false);
  const { data: candidates } = useApi<Candidate[]>(`/api/orders/${o.id}/candidates`);
  const cat = categories.find((c) => c.id === o.suggested?.categoryId);
  const store = o.store ?? capitalise(o.source);
  // Adding a second spend of the same amount would count it twice, so linking leads when one exists.
  const linkFirst = Boolean(candidates?.length);

  async function link(c: Candidate) {
    await api.post(`/api/orders/${o.id}/link`, { txn_id: c.id });
    setLinking(false);
    refresh();
    showToast(`Linked to ${c.label ?? c.merchant}`);
  }

  return (
    <li className={cardClass}>
      <CardHead
        tile={<Tile icon={cat?.icon} color={cat?.color} />}
        title={o.suggested?.label ?? store}
        detail={[store, `${dayLabel(o.ordered_at.slice(0, 10))} ${timeLabel(o.ordered_at)}`]}
        amount={rupees(o.total_paise)}
      />
      <ul className="mt-3 border-t border-line pt-3 text-detail text-ink-2">
        {o.items.slice(0, 4).map((i) => (
          <li key={i.id} className="flex justify-between gap-3">
            <span className="min-w-0 truncate">{i.name}</span>
            {i.qty > 1 && <span className="shrink-0">×{i.qty}</span>}
          </li>
        ))}
        {o.items.length > 4 && <li className="text-muted">+{o.items.length - 4} more</li>}
      </ul>
      <div className="mt-4 grid grid-cols-2 gap-2">
        <button
          onClick={() =>
            openEditor({ amount_paise: o.total_paise, merchant: store, txn_at: o.ordered_at, category_id: o.suggested?.categoryId ?? null, order_id: o.id })
          }
          className={linkFirst ? quiet : primary}
        >
          Add as spend
        </button>
        <button onClick={() => setLinking(true)} aria-haspopup="dialog" className={linkFirst ? primary : quiet}>
          Link to a spend
        </button>
      </div>
      <button
        onClick={async () => {
          await api.post(`/api/orders/${o.id}/dismiss`);
          refresh();
          showToast('Order ignored');
        }}
        className={`${btn} mt-1 -mb-2 w-full text-ink-2`}
      >
        Not mine
      </button>
      {linking && (
        <Picker title="Which spend paid for it?" onClose={() => setLinking(false)}>
          {!candidates && <p className="py-6 text-center text-detail text-muted">Looking…</p>}
          {candidates?.length === 0 && <p className="py-6 text-center text-detail text-muted">No spend of {rupees(o.total_paise)} within a week of this order.</p>}
          <div className="flex flex-col gap-1">
            {candidates?.map((c) => (
              <OptionRow
                key={c.id}
                selected={false}
                title={`${c.label ?? c.merchant} · ${rupees(c.amount_paise)}`}
                detail={`${dayLabel(c.txn_at.slice(0, 10))} ${timeLabel(c.txn_at)} · ${capitalise(c.category_name) || 'Uncategorised'}`}
                leading={<Tile icon={c.category_icon} color={c.category_color} size="sm" />}
                onClick={() => link(c)}
              />
            ))}
          </div>
        </Picker>
      )}
    </li>
  );
}

function ReviewCard({ t }: { t: Txn }) {
  const { refresh, openReceipt, categories, showToast } = useStore();
  const [busy, setBusy] = useState(false);
  const [choosing, setChoosing] = useState(!t.category_id);
  const learnable = t.merchant_key !== 'unknown';
  const guess = capitalise(t.category_name);

  const pick = async (categoryId: number) => {
    setBusy(true);
    try {
      await api.patch(`/api/transactions/${t.id}`, { category_id: categoryId, apply_to_merchant: learnable });
    } catch (e) {
      setBusy(false);
      showToast((e as Error).message);
      return;
    }
    refresh();
    const name = capitalise(categories.find((c) => c.id === categoryId)?.name);
    showToast(learnable ? `${t.merchant} → ${name}, now and in future` : `Filed under ${name}`);
  };

  return (
    <li className={`${cardClass} transition-opacity ${busy ? 'pointer-events-none opacity-50' : ''}`}>
      <button onClick={() => openReceipt(t)} className="block w-full rounded-2xl text-left outline-offset-4 outline-ink focus-visible:outline-2">
        <CardHead
          tile={<Tile icon={t.category_icon} color={t.category_color} />}
          title={t.merchant}
          detail={[dayLabel(t.txn_at.slice(0, 10)), [t.bank?.toUpperCase(), t.instrument].filter(Boolean).join(' ')].filter(Boolean)}
          amount={
            <>
              {rupees(t.amount_paise)}
              {t.kind === 'refund' && <Pill>refund</Pill>}
            </>
          }
        />
      </button>
      <div className="mt-4">
        {choosing ? (
          <CategoryChips value={t.category_id} onChange={pick} size="sm" />
        ) : (
          <>
            <p className="mb-2 text-detail text-ink-2">We think this is {guess}. Is that right?</p>
            <div className="grid grid-cols-2 gap-2">
              <button onClick={() => pick(t.category_id!)} className={`${primary} truncate`}>
                Yes, {guess}
              </button>
              <button onClick={() => setChoosing(true)} className={quiet}>
                Something else
              </button>
            </div>
          </>
        )}
      </div>
      {!learnable && <p className="mt-3 text-xs text-muted">We don’t know the shop, so this files only this spend.</p>}
    </li>
  );
}

function UnparsedCard({ e }: { e: EmailRow }) {
  const { refresh, openEditor } = useStore();
  return (
    <li className={cardClass}>
      <CardHead
        tile={
          <span className="tile size-11 bg-sky text-bar-strong" aria-hidden>
            <svg viewBox="0 0 24 24" className="size-6" fill="none" stroke="currentColor" strokeWidth={1.8} strokeLinecap="round" strokeLinejoin="round">
              <path d="M5.5 5h13A2.5 2.5 0 0 1 21 7.5v9a2.5 2.5 0 0 1-2.5 2.5h-13A2.5 2.5 0 0 1 3 16.5v-9A2.5 2.5 0 0 1 5.5 5zM3.5 7.5l8.5 6 8.5-6" />
            </svg>
          </span>
        }
        title={e.subject || '(no subject)'}
        detail={[dayLabel(e.received_at.slice(0, 10)), e.from_addr]}
      />
      <p className="mt-3 line-clamp-3 border-t border-line pt-3 text-detail break-words text-ink-2">{e.snippet}</p>
      <div className="mt-4 grid grid-cols-2 gap-2">
        <button onClick={() => openEditor({ email_id: e.id, txn_at: e.received_at })} className={primary}>
          Add as spend
        </button>
        <button
          onClick={async () => {
            await api.post(`/api/emails/${encodeURIComponent(e.id)}/dismiss`);
            refresh();
          }}
          className={quiet}
        >
          Not a spend
        </button>
      </div>
    </li>
  );
}

function Section({ title, count, hint, children }: { title: string; count: number; hint: string; children: ReactNode }) {
  return (
    <section>
      <div className="flex items-center justify-between gap-3">
        <h2 className="min-w-0 text-heading">{title}</h2>
        <span className="min-w-8 shrink-0 rounded-full bg-accent-soft px-2.5 py-1 text-center text-sm font-bold text-on-accent-soft">{count}</span>
      </div>
      <p className="mt-0.5 mb-4 text-detail text-muted">{hint}</p>
      <ul className="grid grid-cols-[minmax(0,1fr)] items-start gap-3 lg:grid-cols-2">{children}</ul>
    </section>
  );
}

export function ReviewPage() {
  const { data: txns, loading } = useApi<Txn[]>('/api/transactions?review=1&kind=all');
  const { data: emails } = useApi<EmailRow[]>('/api/emails?status=unparsed');
  const { data: orders } = useApi<Order[]>('/api/orders?status=unmatched');

  const empty = txns?.length === 0 && emails?.length === 0 && orders?.length === 0;

  return (
    <div className="flex flex-col gap-8">
      <h1 className="text-title">Review</h1>
      {empty && (
        <div className="card-tint flex animate-rise-in flex-col items-center bg-mint px-6 pt-8 pb-10 text-center">
          <Wallet className="h-40 animate-pop-in" />
          <h2 className="mt-5 text-heading">All caught up</h2>
          <p className="mt-1 max-w-72 text-detail text-on-tint">Every spend has a category. Anything new that needs you will show up here.</p>
        </div>
      )}
      {!txns && loading && (
        <div className="flex flex-col gap-3" aria-hidden>
          {[0, 1, 2].map((i) => (
            <div key={i} className="skeleton h-56 rounded-card-sm" />
          ))}
        </div>
      )}
      {!!txns?.length && (
        <Section title="Needs a category" count={txns.length} hint="Pick once and every future spend there gets it automatically.">
          {txns.map((t) => (
            <ReviewCard key={t.id} t={t} />
          ))}
        </Section>
      )}
      {!!orders?.length && (
        <Section title="Orders without a payment" count={orders.length} hint="Paid by cash, a wallet, or a card whose alerts don’t reach Gmail.">
          {orders.map((o) => (
            <OrderCard key={o.id} o={o} />
          ))}
        </Section>
      )}
      {!!emails?.length && (
        <Section title="Emails we couldn’t read" count={emails.length} hint="Add the spend yourself, or tell us it isn’t one.">
          {emails.map((e) => (
            <UnparsedCard key={e.id} e={e} />
          ))}
        </Section>
      )}
    </div>
  );
}
