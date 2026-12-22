import { useEffect, type ReactNode } from 'react';
import { Wallet } from '../components/art';
import { MonthPill } from '../components/MonthPicker';
import { Sparkline } from '../components/Sparkline';
import { Illustration } from '../components/Tile';
import { TxnList } from '../components/TxnList';
import type { Status, Summary, Txn } from '../lib/api';
import { dailyTotals, shareOfMonth, signedRupees } from '../lib/days';
import { capitalise, currentMonth, nowLocal, rupeesShort, shiftMonth } from '../lib/format';
import { useCountUp } from '../lib/motion';
import { useApi, useStore } from '../lib/store';

// Five on a phone. Beside the cards, seven fill the column to the same height.
const RECENT = 7;
const FIVE_ROWS = 'max-lg:[&_li:nth-child(n+6)]:hidden max-lg:[&_li:nth-child(5)]:border-b-0';
const FOCUS = 'outline-offset-2 outline-ink focus-visible:outline-2';
const CARD = 'card-tint relative flex h-44 min-w-0 flex-col overflow-hidden p-4 min-[360px]:p-4.5';

const UP_RIGHT = 'M7 17 17 7M8.5 7H17v8.5';
const DOWN_RIGHT = 'M7 7l10 10M17 8.5V17H8.5';
const LEVEL = 'M5 9.5h14M5 14.5h14';
const RECEIPT = 'M5 3.5h14v17l-2.33-1.8-2.34 1.8L12 18.7l-2.33 1.8-2.34-1.8L5 20.5zM9 8.5h6M9 12.5h6';
const CHECK = 'M20.5 11v1a8.5 8.5 0 1 1-5-7.75M8.5 11.5l3 3 9-9.5';
const GEAR =
  'M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z';

const plural = (n: number, word: string) => `${n} ${word}${n === 1 ? '' : 's'}`;

const monthName = (month: string, style: 'long' | 'short' = 'long') => new Date(`${month}-01T00:00:00`).toLocaleDateString('en-IN', { month: style });

const validMonth = (m: string | null) => (m && /^\d{4}-(0[1-9]|1[0-2])$/.test(m) && m <= currentMonth() ? m : currentMonth());

function Icon({ d, className = 'size-5' }: { d: string; className?: string }) {
  return (
    <svg viewBox="0 0 24 24" className={`shrink-0 ${className}`} fill="none" stroke="currentColor" strokeWidth={1.9} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
      <path d={d} />
    </svg>
  );
}

function Link({ to, className = '', label, children }: { to: string; className?: string; label?: string; children: ReactNode }) {
  const { navigate } = useStore();
  return (
    <a
      href={to}
      aria-label={label}
      onClick={(e) => {
        if (e.metaKey || e.ctrlKey || e.shiftKey) return;
        e.preventDefault();
        navigate(to);
      }}
      className={`press ${FOCUS} ${className}`}
    >
      {children}
    </a>
  );
}

/** A total on one line, set smaller when it would not fit the width it is given. */
function Amount({ paise, max, className }: { paise: number; max: string; className: string }) {
  const value = signedRupees(paise);
  const shown = signedRupees(useCountUp(paise));
  const longest = shown.length > value.length ? shown : value;
  const ems = [...longest].reduce((sum, ch) => sum + (ch === ',' ? 0.27 : 0.64), 0);
  return (
    <p className={`@container whitespace-nowrap ${className}`}>
      <span className="block" style={{ fontSize: `min(${max}, ${100 / ems}cqw)` }} aria-hidden>
        {shown}
      </span>
      <span className="sr-only">{value}</span>
    </p>
  );
}

/** This month so far is only comparable with the same days of the last one; a finished month with all of it. */
function comparison({ month, total, prevTotal, prevToDate }: Summary) {
  const prev = shiftMonth(month, -1);
  const base = prevToDate ?? prevTotal;
  const [y, m] = prev.split('-').map(Number);
  const day = Math.min(Number(nowLocal().slice(8, 10)), new Date(y, m, 0).getDate());
  const period = prevToDate === null ? monthName(prev) : `${day > 1 ? '1–' : ''}${day} ${monthName(prev, 'short')}`;

  if (base <= 0) return { label: period, value: base < 0 ? 'Net refund' : 'No spends', icon: LEVEL };
  const label = `vs ${period}`;
  if (total < 0) return { label, value: `${rupeesShort(base - total)} less`, icon: DOWN_RIGHT };
  const pct = Math.round((total / base - 1) * 100);
  if (pct === 0) return { label, value: 'About equal', icon: LEVEL };
  if (pct >= 900) return { label, value: `${Math.round(total / base)}× more`, icon: UP_RIGHT };
  return { label, value: `${Math.abs(pct)}% ${pct > 0 ? 'more' : 'less'}`, icon: pct > 0 ? UP_RIGHT : DOWN_RIGHT };
}

function Stat({ icon, label, value }: { icon: string; label: string; value: ReactNode }) {
  return (
    <div className="flex min-w-0 items-center gap-2 min-[375px]:gap-2.5">
      <span className="grid size-9 min-[375px]:size-10 shrink-0 place-items-center rounded-full bg-veil max-[359px]:hidden">
        <Icon d={icon} />
      </span>
      <dl className="min-w-0">
        <dt className="truncate text-detail text-on-tint">{label}</dt>
        <dd className="truncate text-body leading-5 font-bold tracking-[-0.01em]">{value}</dd>
      </dl>
    </div>
  );
}

function Hero({ summary, onMonth }: { summary: Summary; onMonth: (month: string) => void }) {
  const { month, total, byCategory } = summary;
  const compared = comparison(summary);
  return (
    <section className="card-tint relative overflow-hidden bg-mint p-5" aria-label="Month total">
      <div className="pointer-events-none absolute -top-2 -right-5 w-37 rotate-8 min-[360px]:-right-6 min-[360px]:w-46">
        <Wallet className="w-full animate-pop-in" sparkles />
      </div>
      <div className="relative mr-27 min-[360px]:mr-34">
        <h2 className="text-body font-semibold whitespace-nowrap max-[359px]:text-[0.9375rem]">{month === currentMonth() ? 'Spent this month' : `Spent in ${monthName(month)}`}</h2>
        <div className="mt-2 mb-4 flex h-11 items-center *:w-full">
          <Amount paise={total} max="2.625rem" className="text-display" />
        </div>
      </div>
      <div className="relative flex">
        <MonthPill month={month} onPick={onMonth} className="bg-veil" />
      </div>
      <div className="relative mt-5 grid grid-cols-[minmax(0,1fr)_1px_auto] gap-x-3 sm:grid-cols-[minmax(0,1fr)_1px_minmax(0,1fr)] sm:gap-x-4 border-t border-ink/12 pt-4">
        <Stat {...compared} />
        <span className="bg-ink/12" aria-hidden />
        <Stat icon={RECEIPT} label="Transactions" value={byCategory.reduce((n, c) => n + c.count, 0)} />
      </div>
    </section>
  );
}

function CardTitle({ children, arrow = true }: { children: ReactNode; arrow?: boolean }) {
  return (
    <span className="mb-2 flex items-center justify-between gap-1">
      <span className="truncate text-body font-bold tracking-[-0.01em] max-[359px]:text-[0.875rem]">{children}</span>
      {arrow && <Icon d={UP_RIGHT} className="-mr-1 size-5 min-[360px]:size-6" />}
    </span>
  );
}

function SpendingCard({ summary, to }: { summary: Summary; to: string }) {
  const days = dailyTotals(summary.month, summary.byDay);
  const current = summary.month === currentMonth();
  const amount = current ? (days.at(-1) ?? 0) : summary.total / Math.max(1, days.length);
  return (
    <Link to={to} className={`${CARD} bg-sky`}>
      <CardTitle>Spending</CardTitle>
      <Amount paise={amount} max="1.625rem" className="text-amount" />
      <span className="mt-1 text-detail text-on-tint">{current ? 'Today' : 'Daily average'}</span>
      <Sparkline summary={summary} className="-mx-1.5 mt-auto h-14" />
    </Link>
  );
}

function TopCategoryCard({ summary, to }: { summary: Summary; to: (category: string) => string }) {
  const top = summary.byCategory.find((c) => c.total > 0);
  if (!top) {
    const current = summary.month === currentMonth();
    return (
      <div className={`${CARD} bg-peach`}>
        <CardTitle arrow={false}>Top category</CardTitle>
        <span className="text-detail text-on-tint">
          {summary.byCategory.length ? `Only refunds${current ? ' so far' : ''}` : `No spends${current ? ' yet' : ''}`}
        </span>
        <Illustration icon={null} className="absolute -right-3 -bottom-4 size-28 rotate-6" />
      </div>
    );
  }

  const share = shareOfMonth(top.total, summary.total);
  const unsorted = top.category_id === null;
  const review = unsorted && summary.reviewCount > 0;
  return (
    <Link to={review ? '/review' : to(unsorted ? 'none' : String(top.category_id))} className={`${CARD} bg-peach`}>
      <span key={`${top.category_id} ${top.icon}`} className="absolute -right-4 -bottom-4 size-23 rotate-6 min-[360px]:size-27">
        <Illustration icon={top.icon} className="size-full animate-pop-in" />
      </span>
      <span className="relative flex min-h-0 flex-1 flex-col">
        <CardTitle>{unsorted ? 'No category' : capitalise(top.name)}</CardTitle>
        <Amount paise={top.total} max="1.625rem" className="text-amount" />
        <span className="mt-1 text-detail text-on-tint">{review ? 'Sort in Review' : unsorted ? 'Not sorted yet' : 'Top category'}</span>
        {share && (
          <span className="mt-auto self-start rounded-full bg-veil px-3 py-1.5 text-detail leading-4 font-bold">
            {share}
            <span className="sr-only"> of the month</span>
          </span>
        )}
      </span>
    </Link>
  );
}

/** Counts what the badge on Review counts, from every month, so the two always agree. */
function ReviewBanner() {
  const { data: status } = useApi<Status>('/api/status');
  if (!status) return null;
  const { reviewCount, unmatchedOrders, unparsedCount } = status;
  const waiting = reviewCount + unmatchedOrders + unparsedCount;
  if (!waiting) return null;
  const parts = [reviewCount && plural(reviewCount, 'spend'), unmatchedOrders && plural(unmatchedOrders, 'order'), unparsedCount && plural(unparsedCount, 'email')];
  return (
    <Link to="/review" className="card-tint flex min-h-18 items-center gap-3 rounded-card-sm bg-butter px-4 py-3">
      <span className="grid size-11 shrink-0 place-items-center rounded-full bg-veil max-[359px]:hidden">
        <Icon d={CHECK} className="size-5.5" />
      </span>
      <span className="min-w-0 flex-1">
        <span className="block text-body leading-5 font-bold tracking-[-0.01em]">{waiting} to review</span>
        <span className="block text-detail text-on-tint">{parts.filter(Boolean).join(' · ')}</span>
      </span>
      <Icon d="m9.5 6 6 6-6 6" />
    </Link>
  );
}

function LoadingRows() {
  return (
    <div className="flex flex-col gap-6 pt-3" aria-hidden>
      {[60, 45, 70, 50, 65].map((width) => (
        <div key={width} className="flex items-center gap-3.5">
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

function LoadingCards() {
  return (
    <div className="flex animate-pulse flex-col gap-3" aria-hidden>
      <div className="card-tint h-62 bg-mint" />
      <div className="grid grid-cols-2 gap-3">
        <div className="card-tint h-44 bg-sky" />
        <div className="card-tint h-44 bg-peach" />
      </div>
    </div>
  );
}

function LoadFailed({ month, onMonth }: { month: string; onMonth: (month: string) => void }) {
  const { refresh } = useStore();
  return (
    <section className="card-tint flex flex-col items-start gap-4 bg-mint p-5">
      <p className="text-body font-semibold">Couldn’t load {monthName(month)}. Check your connection and try again.</p>
      <div className="flex flex-wrap gap-2">
        <button type="button" onClick={refresh} className={`press ${FOCUS} min-h-11 rounded-full bg-accent px-5 text-detail font-semibold text-on-accent`}>
          Try again
        </button>
        <MonthPill month={month} onPick={onMonth} className="bg-veil" />
      </div>
    </section>
  );
}

function Header() {
  return (
    <header className="flex items-center justify-between md:hidden">
      <span className="flex items-center gap-2.5 text-[1.625rem] leading-8 font-extrabold tracking-[-0.04em]">
        <img src="/icon.svg" alt="" className="size-9 rounded-[28%]" /> Money
      </span>
      <Link to="/settings" label="Settings" className="grid size-11 place-items-center rounded-full bg-sunken">
        <Icon d={GEAR} className="size-5.5" />
      </Link>
    </header>
  );
}

function Home() {
  const { search, navigate } = useStore();
  const month = validMonth(search.get('m'));
  const { data: summary, error, loading } = useApi<Summary>(`/api/summary?month=${month}`);
  const { data: txns, error: txnsError, loading: txnsLoading } = useApi<Txn[]>(`/api/transactions?month=${month}&limit=${RECENT}`);

  const query = month === currentMonth() ? '' : `m=${month}`;
  const go = (m: string) => navigate(m === currentMonth() ? '/' : `/?m=${m}`);
  const spending = (category?: string) => {
    const q = [query, category && `c=${category}`].filter(Boolean).join('&');
    return `/spending${q && `?${q}`}`;
  };
  // While another month loads, what is on screen is still the last one, so every label follows the data.
  const failed = !loading && error !== null && summary?.month !== month;
  const listFailed = !txnsLoading && txnsError !== null && !txns?.[0]?.txn_at.startsWith(month);

  return (
    <div className="flex flex-col gap-5">
      <h1 className="sr-only">Home</h1>
      <Header />
      <div className="grid grid-cols-[minmax(0,1fr)] gap-6 lg:grid-cols-2 lg:items-start lg:gap-8">
        <div className="flex min-w-0 flex-col gap-3">
          {failed ? (
            <LoadFailed month={month} onMonth={go} />
          ) : summary ? (
            <>
              <Hero summary={summary} onMonth={go} />
              <div className="grid grid-cols-[repeat(2,minmax(0,1fr))] gap-3">
                <SpendingCard summary={summary} to={spending()} />
                <TopCategoryCard summary={summary} to={spending} />
              </div>
            </>
          ) : (
            <LoadingCards />
          )}
          <ReviewBanner />
        </div>
        <section className={`min-w-0 ${FIVE_ROWS}`}>
          <div className="flex items-center justify-between gap-3">
            <h2 className="text-heading">Recent activity</h2>
            <Link to={`/transactions?m=${month}`} label="See all activity" className="-mr-2 flex min-h-11 items-center rounded-full px-2 text-detail font-semibold text-good">
              See all
            </Link>
          </div>
          {listFailed ? (
            <p className="py-10 text-center text-detail text-muted">Couldn’t load recent activity.</p>
          ) : txns ? (
            <TxnList txns={txns} headings={false} empty={month === currentMonth() ? 'No spends yet this month.' : `No spends in ${monthName(month)}.`} />
          ) : (
            <LoadingRows />
          )}
        </section>
      </div>
    </div>
  );
}

/** Links from when categories were filtered here. */
function ToSpending({ query }: { query: string }) {
  const { navigate } = useStore();
  useEffect(() => navigate(`/spending?${query}`, { replace: true }), [navigate, query]);
  return null;
}

export function HomePage() {
  const { search } = useStore();
  return search.has('c') ? <ToSpending query={search.toString()} /> : <Home />;
}
