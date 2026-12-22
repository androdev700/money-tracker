import { useState } from 'react';
import type { MonthTotal } from '../lib/api';
import { afterSheetCloses } from '../lib/backDismiss';
import { currentMonth, monthLabel, rupeesShort } from '../lib/format';
import { useApi } from '../lib/store';
import { OptionRow, Picker } from './Picker';

const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

function YearButton({ label, path, disabled, onClick }: { label: string; path: string; disabled: boolean; onClick: () => void }) {
  return (
    <button type="button" onClick={onClick} disabled={disabled} aria-label={label} className="press grid size-11 place-items-center rounded-full bg-sunken disabled:opacity-40">
      <svg viewBox="0 0 24 24" className="size-5" fill="none" stroke="currentColor" strokeWidth={2.2} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
        <path d={path} />
      </svg>
    </button>
  );
}

export function MonthPicker({ value, onPick, allowAll = false }: { value: string; onPick: (month: string) => void; allowAll?: boolean }) {
  const { data: totals } = useApi<MonthTotal[]>('/api/months');
  const now = currentMonth();
  const [year, setYear] = useState(Number((value || now).slice(0, 4)));
  const byMonth = new Map((totals ?? []).map((t) => [t.month, t]));
  const years = (totals ?? []).map((t) => Number(t.month.slice(0, 4)));
  const minYear = Math.min(Number(now.slice(0, 4)), ...years);

  return (
    <div className="flex flex-col gap-4">
      {allowAll && (
        <div className="rounded-input bg-sunken">
          <OptionRow selected={!value} title="All time" detail="Every month" onClick={() => onPick('')} />
        </div>
      )}
      <div className="flex items-center justify-between">
        <YearButton label="Previous year" path="m14.5 6-6 6 6 6" disabled={year <= minYear} onClick={() => setYear(year - 1)} />
        <span className="text-heading" aria-live="polite">
          {year}
        </span>
        <YearButton label="Next year" path="m9.5 6 6 6-6 6" disabled={`${year + 1}-01` > now} onClick={() => setYear(year + 1)} />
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
              aria-current={month === now ? 'date' : undefined}
              className={`press flex h-16 min-w-0 flex-col items-center justify-center rounded-input ${
                selected ? 'bg-accent text-on-accent' : future ? 'text-muted opacity-60' : 'bg-sunken'
              }`}
            >
              <span className="flex items-center gap-1.5 text-body font-semibold">
                {name}
                {month === now && <span className={`size-1.5 rounded-full ${selected ? 'bg-on-accent' : 'bg-good'}`} aria-hidden />}
              </span>
              {!future && <span className={`text-detail ${selected ? '' : 'text-muted'}`}>{total ? rupeesShort(total.total) : '—'}</span>}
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
        className={`press flex min-h-11 shrink-0 items-center gap-2 rounded-full pr-3.5 pl-4.5 text-detail font-semibold whitespace-nowrap ${className}`}
      >
        <span className="max-[359px]:hidden">{monthLabel(month)}</span>
        <span className="min-[360px]:hidden">
          {MONTHS[Number(month.slice(5)) - 1]} {month.slice(0, 4)}
        </span>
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
