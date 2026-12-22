import { nowLocal } from './format';

export interface WeekDay {
  date: string;
  inMonth: boolean;
  future: boolean;
}

const today = () => nowLocal().slice(0, 10);

const isoDay = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;

/** The month in runs of seven days, the last one ending today (or on the month's last day), padded before the 1st. */
export function monthWeeks(month: string, now = today()): WeekDay[][] {
  const [y, m] = month.split('-').map(Number);
  const days = now.startsWith(month) ? Number(now.slice(8)) : new Date(y, m, 0).getDate();
  const weeks = Math.ceil(days / 7);
  const lead = weeks * 7 - days;
  return Array.from({ length: weeks }, (_, week) =>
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
