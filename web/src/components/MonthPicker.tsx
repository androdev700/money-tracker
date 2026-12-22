import { useState } from 'react';
import type { MonthTotal } from '../lib/api';
import { afterSheetCloses } from '../lib/backDismiss';
import { currentMonth, monthLabel, rupeesShort } from '../lib/format';
import { useApi } from '../lib/store';
import { OptionRow, Picker } from './Picker';

const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

export function MonthPicker({ value, onPick, allowAll = false }: { value: string; onPick: (month: string) => void; allowAll?: boolean }) {
  const { data: totals } = useApi<MonthTotal[]>('/api/months');
  const now = currentMonth();
  const [year, setYear] = useState(Number((value || now).slice(0, 4)));
  const byMonth = new Map((totals ?? []).map((t) => [t.month, t]));
  const years = (totals ?? []).map((t) => Number(t.month.slice(0, 4)));
  const minYear = Math.min(Number(now.slice(0, 4)), ...years);

  return (
    <div className="flex flex-col gap-4">
      {allowAll && <OptionRow selected={!value} title="All time" detail="Every month" onClick={() => onPick('')} />}
      <div className="flex items-center justify-between px-1">
        <button type="button" onClick={() => setYear(year - 1)} disabled={year <= minYear} aria-label="Previous year" className="grid size-10 place-items-center rounded-full bg-sunken text-lg disabled:opacity-30">
          ‹
        </button>
        <span className="text-lg font-semibold">{year}</span>
        <button type="button" onClick={() => setYear(year + 1)} disabled={`${year + 1}-01` > now} aria-label="Next year" className="grid size-10 place-items-center rounded-full bg-sunken text-lg disabled:opacity-30">
          ›
        </button>
      </div>
      <div className="grid grid-cols-3 gap-2">
        {MONTHS.map((name, i) => {
          const month = `${year}-${String(i + 1).padStart(2, '0')}`;
          const total = byMonth.get(month);
          const future = month > now;
          const selected = month === value;
          return (
            <button
              key={month}
              type="button"
              disabled={future}
              onClick={() => onPick(month)}
              aria-pressed={selected}
              className={`flex flex-col items-center rounded-2xl border py-3 transition-colors disabled:opacity-30 ${
                selected ? 'border-accent bg-accent text-on-accent' : month === now ? 'border-accent/50 bg-card' : 'border-line bg-card hover:bg-sunken'
              }`}
            >
              <span className="font-semibold">{name}</span>
              <span className={`text-xs ${selected ? 'opacity-90' : 'text-muted'}`}>{total ? rupeesShort(total.total) : future ? '' : '—'}</span>
            </button>
          );
        })}
      </div>
    </div>
  );
}

/** The month as a pill that opens the picker. `onPick` runs after the picker has closed, so it can navigate. */
export function MonthPill({ month, onPick, className = 'bg-sunken' }: { month: string; onPick: (month: string) => void; className?: string }) {
  const [open, setOpen] = useState(false);
  return (
    <>
      <button
        type="button"
        onClick={() => setOpen(true)}
        aria-haspopup="dialog"
        className={`press flex min-h-11 shrink-0 items-center gap-2 rounded-full px-4 text-sm font-semibold ${className}`}
      >
        {monthLabel(month)}
        <svg viewBox="0 0 24 24" className="size-4" fill="none" stroke="currentColor" strokeWidth={2.2} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
          <path d="m6 9 6 6 6-6" />
        </svg>
      </button>
      {open && (
        <Picker title="Month" onClose={() => setOpen(false)}>
          <MonthPicker
            value={month}
            onPick={(m) => {
              afterSheetCloses(() => onPick(m));
              setOpen(false);
            }}
          />
        </Picker>
      )}
    </>
  );
}
