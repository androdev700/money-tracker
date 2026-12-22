import { nowLocal } from './format';

export interface WeekDay {
  date: string;
  inMonth: boolean;
  future: boolean;
}

const today = () => nowLocal().slice(0, 10);

const isoDay = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;

/** The Monday-start weeks that cover a month, padded with the neighbouring months' days. */
export function monthWeeks(month: string, now = today()): WeekDay[][] {
  const [y, m] = month.split('-').map(Number);
  const lead = (new Date(y, m - 1, 1).getDay() + 6) % 7;
  const days = new Date(y, m, 0).getDate();
  return Array.from({ length: Math.ceil((lead + days) / 7) }, (_, week) =>
    Array.from({ length: 7 }, (_, i) => {
      const date = isoDay(new Date(y, m - 1, 1 - lead + week * 7 + i));
      return { date, inMonth: date.startsWith(month), future: date > now };
    }),
  );
}

/** Today in the current month; otherwise the last day with spend, or the month's last day if there was none. */
export function defaultDay(month: string, byDay: { day: string; total: number }[], now = today()) {
  if (now.startsWith(month)) return now;
  const spent = byDay.filter((d) => d.total > 0).map((d) => d.day);
  const [y, m] = month.split('-').map(Number);
  return spent.sort().at(-1) ?? isoDay(new Date(y, m, 0));
}
