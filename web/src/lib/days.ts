import type { Summary, Txn } from './api';
import { nowLocal, rupeesWhole } from './format';
import { defaultDay, monthWeeks, type WeekDay } from './weeks';

type ByDay = Summary['byDay'];

const today = () => nowLocal().slice(0, 10);

const selectable = (d: WeekDay) => d.inMonth && !d.future;

export const totalOn = (day: string, byDay: ByDay) => byDay.find((d) => d.day === day)?.total ?? 0;

/** Whole rupees with a true minus sign, for totals that refunds can push below zero. */
export const signedRupees = (paise: number) => `${Math.round(paise / 100) < 0 ? '−' : ''}${rupeesWhole(Math.abs(paise))}`;

/** `day` if it can be selected in this month, otherwise the month's default day. */
export function resolveDay(month: string, day: string | null, byDay: ByDay, now = today()) {
  const known = monthWeeks(month, now).flat().some((d) => d.date === day && selectable(d));
  return known ? day! : defaultDay(month, byDay, now);
}

/** Where paging lands: the day with activity nearest the same weekday, else the nearest selectable day. Null if there is none. */
export function dayInWeek(week: WeekDay[] | undefined, weekday: number, byDay: ByDay) {
  const open = (week ?? []).map((d, i) => ({ date: d.date, away: Math.abs(i - weekday), open: selectable(d) })).filter((d) => d.open);
  const active = open.filter((d) => totalOn(d.date, byDay) !== 0);
  const [nearest] = (active.length ? active : open).sort((a, b) => a.away - b.away);
  return nearest?.date ?? null;
}

/** One total per day from the 1st, up to today or the month's end. */
export const dailyTotals = (month: string, byDay: ByDay, now = today()) =>
  monthWeeks(month, now)
    .flat()
    .filter(selectable)
    .map((d) => totalOn(d.date, byDay));

export interface DayActivity {
  purchases: number;
  refunds: number;
  top: { icon: string | null } | null;
}

/** What happened on a day, counting the same transactions as /api/summary. `top` is the category that drove the day's net total. */
export function dayActivity(day: string, txns: Txn[]): DayActivity {
  const counted = txns.filter((t) => t.txn_at.startsWith(day) && t.kind !== 'excluded' && t.duplicate_of === null);
  const byCategory = new Map<number | null, { icon: string | null; total: number }>();
  for (const t of counted) {
    const c = byCategory.get(t.category_id) ?? { icon: t.category_icon, total: 0 };
    c.total += t.kind === 'refund' ? -t.amount_paise : t.amount_paise;
    byCategory.set(t.category_id, c);
  }
  const refunds = counted.filter((t) => t.kind === 'refund').length;
  const categories = [...byCategory.values()];
  const sign = categories.reduce((sum, c) => sum + c.total, 0) < 0 ? -1 : 1;
  const [top] = categories.sort((a, b) => sign * (b.total - a.total));
  return { purchases: counted.length - refunds, refunds, top: top ? { icon: top.icon } : null };
}

const plural = (n: number, word: string) => `${n} ${word}${n === 1 ? '' : 's'}`;

/** "2 purchases, 1 refund"; empty when nothing is known about the day. */
export const activityLabel = ({ purchases, refunds }: DayActivity) =>
  [purchases && plural(purchases, 'purchase'), refunds && plural(refunds, 'refund')].filter(Boolean).join(', ');

/** A day's share of the month's net total. Null when refunds make a percentage meaningless. */
export function shareOfMonth(total: number, monthTotal: number) {
  if (total <= 0 || monthTotal <= 0 || total > monthTotal) return null;
  const pct = Math.round((total / monthTotal) * 100);
  if (pct === 0) return '<1%';
  if (pct === 100 && total < monthTotal) return '>99%';
  return `${pct}%`;
}

export const BAR_TRACK = 120;
const MIN_BAR = 10;
const STUB = 6;

const GAP = 2.5;

/**
 * The total a full-height bar stands for, one scale for the whole month so weeks compare. That is the biggest day,
 * unless a few days (rent, a vehicle) tower over the rest: those go off the scale, with headroom above the others.
 */
export function scaleTop(totals: number[]) {
  const spent = totals.filter((t) => t > 0).sort((a, b) => b - a);
  if (spent.length >= 3) {
    for (let n = Math.max(1, Math.floor(spent.length / 4)); n > 0; n--) {
      if (spent[n - 1] > GAP * spent[n]) return spent[n] * 1.25;
    }
  }
  return spent[0] ?? 1;
}

/** Linear up to `top`; small days keep a visible bar. */
export const barHeight = (total: number, top: number) => (total > 0 ? Math.max(MIN_BAR, Math.round(Math.min(1, total / top) * BAR_TRACK)) : STUB);

/** "7 – 13 Dec", clamped to the month's own days. */
export function weekRange(week: WeekDay[]) {
  const days = week.filter((d) => d.inMonth).map((d) => d.date);
  if (!days.length) return '';
  const month = new Date(`${days[0]}T00:00:00`).toLocaleDateString('en-IN', { month: 'short' });
  const [from, to] = [days[0], days.at(-1)!].map((d) => Number(d.slice(8)));
  return `${from === to ? from : `${from} – ${to}`} ${month}`;
}
