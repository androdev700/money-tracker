import type { Summary, Txn } from '../lib/api';
import { activityLabel, BAR_TRACK, barHeight, dayActivity, dayInWeek, scaleTop, shareOfMonth, signedRupees, totalOn, weekRange } from '../lib/days';
import { currentMonth, dayLabel } from '../lib/format';
import { useCountUp } from '../lib/motion';
import { monthWeeks, type WeekDay } from '../lib/weeks';
import { Illustration } from './Tile';

const asDate = (day: string) => new Date(`${day}T00:00:00`);

function headerLabel(day: string) {
  const label = dayLabel(day);
  if (label === 'Today' || label === 'Yesterday') return label;
  return asDate(day).toLocaleDateString('en-IN', { weekday: 'long', day: 'numeric', month: 'short' });
}

function PageButton({ label, points, enabled, onClick }: { label: string; points: string; enabled: boolean; onClick: () => void }) {
  return (
    <button
      type="button"
      onClick={enabled ? onClick : undefined}
      // Not `disabled`: that would drop keyboard focus on reaching the first or last week.
      aria-disabled={!enabled}
      aria-label={label}
      className={`press grid size-11 place-items-center rounded-full bg-veil ${enabled ? '' : 'cursor-default opacity-40'}`}
    >
      <svg viewBox="0 0 24 24" className="size-5" fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
        <path d={points} />
      </svg>
    </button>
  );
}

function DayColumn({ day, total, activity, top, selected, onSelect }: { day: WeekDay; total: number; activity: string; top: number; selected: boolean; onSelect: () => void }) {
  const date = asDate(day.date);
  const open = day.inMonth && !day.future;
  const amount = total < 0 ? `net refund of ${signedRupees(-total)}` : signedRupees(total);
  const fill = total < 0 ? 'bg-good' : total === 0 ? (selected ? 'bg-sky' : 'bg-bar-glow') : selected ? 'bg-bar-strong' : 'bg-bar';

  return (
    <button
      type="button"
      onClick={onSelect}
      disabled={!open}
      aria-pressed={open ? selected : undefined}
      aria-label={[
        date.toLocaleDateString('en-IN', { weekday: 'short', day: 'numeric', month: 'short' }),
        ...(open ? [amount, activity || (total === 0 && 'no spends')] : [day.inMonth ? 'still to come' : 'in another month']),
      ]
        .filter(Boolean)
        .join(', ')}
      className="relative flex w-full max-w-11 flex-col items-center justify-self-center rounded-full pt-2.5 pb-2 outline-offset-[-2px]"
    >
      <span className="flex w-full items-end justify-center" style={{ height: BAR_TRACK }}>
        {open && (
          <span
            className={`relative w-[62%] max-w-7 overflow-hidden rounded-full transition-[height,background-color] duration-500 ease-out ${fill}`}
            style={{ height: barHeight(total, top) }}
          >
            {total > top && <span className={`absolute -inset-x-1 top-7 h-1.5 -rotate-20 ${selected ? 'bg-bar-glow' : 'bg-sky'}`} />}
          </span>
        )}
      </span>
      <span className={`mt-2 text-xs text-on-tint ${open ? '' : 'opacity-45'}`}>{date.toLocaleDateString('en-IN', { weekday: 'narrow' })}</span>
      <span
        className={`mt-0.5 grid size-7 place-items-center rounded-full text-sm font-semibold transition-colors duration-200 ${
          selected ? 'bg-ink text-bg' : open ? 'text-on-tint' : 'text-on-tint opacity-45'
        }`}
      >
        {date.getDate()}
      </span>
    </button>
  );
}

/**
 * One week of daily spend and the selected day's figures. `txns` is the whole month's list, unfiltered by category;
 * `day` must be one `resolveDay` returned for `summary.month`.
 */
export function WeekBars({ summary, txns, day, onDay }: { summary: Summary; txns: Txn[] | null; day: string; onDay: (day: string) => void }) {
  const { month, byDay } = summary;
  const weeks = monthWeeks(month);
  const index = Math.max(0, weeks.findIndex((w) => w.some((d) => d.date === day)));
  const week = weeks[index];
  const weekday = week.findIndex((d) => d.date === day);
  const top = scaleTop(byDay.map((d) => d.total));

  const total = totalOn(day, byDay);
  const shown = signedRupees(useCountUp(total));
  const activity = dayActivity(day, txns ?? []);
  const share = shareOfMonth(total, summary.total);
  const monthName = month === currentMonth() ? 'this month' : asDate(`${month}-01`).toLocaleDateString('en-IN', { month: 'long' });
  const detail = [total < 0 && 'Net refund', activityLabel(activity), share && `${share} of ${monthName}`].filter(Boolean).join(' · ');

  const prev = dayInWeek(weeks[index - 1], weekday, byDay);
  const next = dayInWeek(weeks[index + 1], weekday, byDay);

  return (
    <section className="card-tint relative overflow-hidden bg-sky" aria-label="Your daily rhythm">
      <div className="px-5 pt-5">
        <h2 className="text-overline text-on-tint">Your daily rhythm</h2>
        <p className="mt-2 text-detail text-on-tint">{headerLabel(day)}</p>
        <p className={`mt-0.5 flex h-9 items-center whitespace-nowrap ${signedRupees(total).length > 10 ? 'text-amount' : 'text-title'} ${total < 0 ? 'text-good' : ''}`}>
          <span aria-hidden>{shown}</span>
          <span className="sr-only">{signedRupees(total)}</span>
        </p>
        <p className="mt-1 text-detail text-on-tint">{detail || (total === 0 ? 'No spends' : '\u00A0')}</p>
      </div>
      {activity.top && (
        <div key={activity.top.icon} className="pointer-events-none absolute top-4 right-4 animate-pop-in">
          <Illustration icon={activity.top.icon} className="size-16 min-[360px]:size-24" />
        </div>
      )}

      <div className="relative mx-3 mt-3 grid grid-cols-7">
        {weekday >= 0 && (
          <span
            className="absolute inset-y-0 left-0 flex w-1/7 justify-center transition-transform duration-500 ease-spring"
            style={{ transform: `translateX(${weekday * 100}%)` }}
            aria-hidden
          >
            <span className="w-full max-w-11 rounded-full bg-bar-glow" />
          </span>
        )}
        {week.map((d, i) => (
          <DayColumn
            key={i}
            day={d}
            total={totalOn(d.date, byDay)}
            activity={activityLabel(dayActivity(d.date, txns ?? []))}
            top={top}
            selected={d.date === day}
            onSelect={() => onDay(d.date)}
          />
        ))}
      </div>

      <div className="flex items-center justify-between px-4 pt-2 pb-4">
        <PageButton label="Previous week" points="m15 6-6 6 6 6" enabled={prev !== null} onClick={() => onDay(prev!)} />
        <p className="text-sm font-semibold text-on-tint" aria-live="polite">
          {weekRange(week)}
        </p>
        <PageButton label="Next week" points="m9 6 6 6-6 6" enabled={next !== null} onClick={() => onDay(next!)} />
      </div>
    </section>
  );
}
