import { useEffect, useLayoutEffect, useRef, type RefObject } from 'react';
import { Wallet } from '../components/art';
import { CategoryPills } from '../components/CategoryPills';
import { MonthPill } from '../components/MonthPicker';
import { Illustration, Tile } from '../components/Tile';
import { TxnList, TxnRow } from '../components/TxnList';
import { WeekBars } from '../components/WeekBars';
import type { Summary, Txn } from '../lib/api';
import { resolveDay, signedRupees } from '../lib/days';
import { capitalise, currentMonth, dayLabel, monthLabel, rupeesWhole } from '../lib/format';
import { reducedMotion, useCountUp } from '../lib/motion';
import { useApi, useStore } from '../lib/store';

type Selected = number | 'none' | null;

const LAYOUT = 'grid grid-cols-1 gap-x-10 gap-y-8 lg:grid-cols-[minmax(0,1.15fr)_minmax(0,1fr)] xl:gap-x-14';

const shortDay = (day: string) => new Date(`${day}T00:00:00`).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' });
const monthName = (month: string) => monthLabel(month).split(' ')[0];

const sameMonth = (summary: Summary, txns: Txn[]) => (txns.length ? txns[0].txn_at.startsWith(summary.month) : !summary.byDay.length);

/** The month's summary and transactions, always of the same month: the previous pair stays until both have loaded. */
function useMonth(month: string) {
  const summary = useApi<Summary>(`/api/summary?month=${month}`);
  const txns = useApi<Txn[]>(`/api/transactions?month=${month}&limit=2000`);
  const pair = useRef<{ summary: Summary; txns: Txn[] } | null>(null);
  if (summary.data && txns.data && sameMonth(summary.data, txns.data)) pair.current = { summary: summary.data, txns: txns.data };
  const stale = pair.current?.summary.month !== month;
  return { data: pair.current, stale, failed: stale && Boolean(summary.error || txns.error) };
}

/** Keeps the page reaching the bottom of the screen, so a list getting shorter can't move what is being looked at. */
function holdHeight(page: HTMLElement) {
  const { top, bottom } = page.getBoundingClientRect();
  const below = document.documentElement.scrollHeight - scrollY - bottom;
  page.style.minHeight = `${innerHeight - below - top}px`;
}

function MonthTotal({ summary }: { summary: Summary }) {
  const { total, prevToDate, prevTotal, month } = summary;
  const shown = useCountUp(total);
  const base = prevToDate ?? prevTotal;
  const [y, m] = month.split('-').map(Number);
  const before = prevToDate === null ? `in ${new Date(y, m - 2, 1).toLocaleDateString('en-IN', { month: 'long' })}` : 'by this day last month';
  const change = base > 0 && total >= 0 ? Math.round(((total - base) / base) * 100) : null;

  return (
    <section aria-label="Monthly spending" className="mt-6">
      <div className="flex items-end justify-between gap-3">
        <div className="min-w-0">
          <h2 className="text-overline text-muted">Monthly spending</h2>
          <p className={`mt-1 text-title whitespace-nowrap ${total < 0 ? 'text-good' : ''}`}>
            <span aria-hidden>{signedRupees(shown)}</span>
            <span className="sr-only">{signedRupees(total)}</span>
          </p>
        </div>
        {change !== null && (
          <p className="shrink-0 rounded-full bg-sunken px-4 py-2 text-detail font-semibold whitespace-nowrap text-ink-2">
            {change === 0 ? 'About the same' : `${Math.abs(change).toLocaleString('en-IN')}% ${change < 0 ? 'less' : 'more'}`}
          </p>
        )}
      </div>
      <p className="mt-1.5 text-detail text-muted">{base > 0 ? `${change === null ? '' : 'vs '}${rupeesWhole(base)} ${before}` : `Nothing ${before} to compare with`}</p>
    </section>
  );
}

function Purchases({ day, txns }: { day: string; txns: Txn[] }) {
  const list = txns.filter((t) => t.txn_at.startsWith(day));
  const label = dayLabel(day);
  const named = label === 'Today' || label === 'Yesterday';

  return (
    <section aria-labelledby="purchases">
      <h2 id="purchases" className="text-heading">
        {named ? `${label}’s` : shortDay(day)} purchases
      </h2>
      <div key={day} className="mt-1">
        {list.length ? (
          <ul className="divide-y divide-line">
            {list.map((t, i) => (
              <li key={t.id} className="animate-rise-in" style={{ '--i': Math.min(i, 8) } as React.CSSProperties}>
                <TxnRow t={t} />
              </li>
            ))}
          </ul>
        ) : (
          <div className="flex min-h-22 animate-rise-in items-center gap-4">
            <Wallet className="h-18 w-20 shrink-0" />
            <p className="min-w-0">
              <span className="block text-body font-bold">{label === 'Today' ? 'Nothing spent yet' : 'A no-spend day'}</span>
              <span className="block text-detail text-muted">{label === 'Today' ? 'Today’s purchases will show up here.' : `Nothing went out ${named ? 'yesterday' : `on ${shortDay(day)}`}.`}</span>
            </p>
          </div>
        )}
      </div>
    </section>
  );
}

function CategorySpends({ selected, summary, txns, onClear, ref }: { selected: Exclude<Selected, null>; summary: Summary; txns: Txn[]; onClear: () => void; ref: RefObject<HTMLElement | null> }) {
  const { categories } = useStore();
  const id = selected === 'none' ? null : selected;
  const row = summary.byCategory.find((r) => r.category_id === id);
  const category = row ?? categories.find((c) => c.id === id);
  const list = txns.filter((t) => t.category_id === id);
  const name = id === null ? 'Uncategorised' : capitalise(category?.name) || 'This category';

  return (
    <section ref={ref} aria-labelledby="category-spends" className="scroll-mt-[40svh]">
      <div key={selected} className="animate-rise-in">
        <div className="flex items-center gap-3.5 pb-2">
          <Tile icon={category?.icon ?? null} color={category?.color} />
          <div className="min-w-0 flex-1">
            <h2 id="category-spends" className="truncate text-heading">
              {name}
            </h2>
            <p className="truncate text-detail text-muted">
              <span className="font-semibold text-ink">{signedRupees(row?.total ?? 0)}</span> in {monthName(summary.month)}
            </p>
          </div>
          <button type="button" onClick={onClear} aria-label={`Clear ${name} filter`} className="press flex min-h-11 shrink-0 items-center rounded-full bg-sunken px-4.5 text-detail font-semibold">
            Clear
          </button>
        </div>
        <TxnList txns={list} headings={false} empty={`Nothing in this category in ${monthName(summary.month)}.`} />
      </div>
    </section>
  );
}

function Skeleton() {
  return (
    <div className={LAYOUT} aria-hidden>
      <div>
        <div className="skeleton h-104 rounded-card" />
        <div className="skeleton mt-6 h-4 w-32" />
        <div className="skeleton mt-2 h-8 w-40" />
      </div>
      <div className="flex flex-col gap-6">
        <div className="skeleton h-6 w-44" />
        {[60, 45, 70].map((width) => (
          <div key={width} className="flex items-center gap-3.5">
            <div className="skeleton size-11 shrink-0" />
            <div className="skeleton h-4" style={{ width: `${width}%` }} />
          </div>
        ))}
      </div>
    </div>
  );
}

export function SpendingPage() {
  const { search, navigate, refresh } = useStore();
  const month = search.get('m') ?? currentMonth();
  const cat = search.get('c');
  const selected: Selected = cat === 'none' ? 'none' : Number(cat) || null;
  const { data, stale, failed } = useMonth(month);

  const page = useRef<HTMLDivElement>(null);
  const picture = useRef<HTMLHeadingElement>(null);
  const filtered = useRef<HTMLElement>(null);
  const settled = useRef(false);

  const change = (key: 'c' | 'd', value: string | null) => {
    holdHeight(page.current!);
    const next = new URLSearchParams(search);
    if (value === null) next.delete(key);
    else next.set(key, value);
    navigate(`/spending${next.size ? `?${next}` : ''}`, { replace: true });
  };

  const clear = () => {
    change('c', null);
    picture.current?.focus({ preventScroll: true });
    picture.current?.scrollIntoView({ block: 'nearest', behavior: reducedMotion() ? 'instant' : 'smooth' });
  };

  const pickMonth = (m: string) => {
    if (m === month) return;
    page.current!.style.minHeight = '';
    navigate(m === currentMonth() ? '/spending' : `/spending?m=${m}`);
  };

  useEffect(() => {
    const giveBack = () => page.current?.style.minHeight && holdHeight(page.current);
    addEventListener('scroll', giveBack, { passive: true });
    return () => removeEventListener('scroll', giveBack);
  }, []);

  const loaded = data !== null;
  useLayoutEffect(() => {
    if (!loaded) return;
    const smooth = settled.current && !reducedMotion();
    settled.current = true;
    const section = filtered.current;
    if (section && section.getBoundingClientRect().top > innerHeight / 2) section.scrollIntoView({ behavior: smooth ? 'smooth' : 'instant' });
  }, [loaded, selected]);

  const day = data && resolveDay(data.summary.month, search.get('d'), data.summary.byDay);

  return (
    <div ref={page}>
      <header className="mb-5 flex items-center justify-between gap-3">
        <h1 className="text-title">Spending</h1>
        <MonthPill month={failed || !data ? month : data.summary.month} onPick={pickMonth} />
      </header>

      {failed ? (
        <div className="flex flex-col items-center px-4 pt-10 text-center">
          <Illustration icon={null} className="size-28" />
          <h2 className="mt-4 text-heading">Couldn’t load this month</h2>
          <p className="mt-1 text-detail text-muted">Check your connection and try again.</p>
          <button type="button" onClick={refresh} className="press mt-6 min-h-12 rounded-full bg-accent px-7 text-body font-semibold text-on-accent">
            Try again
          </button>
        </div>
      ) : data && day ? (
        <div className={`${LAYOUT} transition-opacity ${stale ? 'opacity-50 delay-200' : ''}`} aria-busy={stale}>
          <div>
            <WeekBars summary={data.summary} txns={data.txns} day={day} onDay={(d) => change('d', d)} />
            <MonthTotal summary={data.summary} />
          </div>

          <Purchases day={day} txns={data.txns} />

          <section aria-labelledby="picture">
            <div className="flex items-baseline justify-between gap-3 pb-3">
              <h2 id="picture" ref={picture} tabIndex={-1} className="scroll-mt-6 text-heading outline-none">
                The bigger picture
              </h2>
              <p className="shrink-0 text-detail text-muted">{data.summary.month === currentMonth() ? 'This month' : monthName(data.summary.month)}</p>
            </div>
            {data.summary.byCategory.length ? (
              <CategoryPills rows={data.summary.byCategory} selected={selected} onSelect={(id) => change('c', id === null ? null : String(id))} />
            ) : (
              <p className="text-detail text-muted">Nothing spent in {monthName(data.summary.month)}.</p>
            )}
            {data.summary.excludedCount > 0 && (
              <button
                type="button"
                onClick={() => navigate(`/transactions?kind=excluded&m=${data.summary.month}`)}
                className="press mt-1 min-h-11 w-full rounded-full text-center text-detail text-muted"
              >
                {data.summary.excludedCount} not counted (card bills, own transfers) ›
              </button>
            )}
          </section>

          {selected !== null ? (
            <CategorySpends ref={filtered} selected={selected} summary={data.summary} txns={data.txns} onClear={clear} />
          ) : (
            data.summary.byCategory.length > 0 && (
              <div className="hidden flex-col items-center justify-center rounded-card bg-sunken p-8 text-center lg:flex">
                <Illustration icon="🛍" className="size-24" />
                <p className="mt-3 text-body font-bold">Pick a category</p>
                <p className="mt-0.5 max-w-56 text-detail text-muted">What you spent on it shows up here.</p>
              </div>
            )
          )}
        </div>
      ) : (
        <Skeleton />
      )}
    </div>
  );
}
