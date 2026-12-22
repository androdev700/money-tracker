import type { Summary } from '../lib/api';
import { signedRupees } from '../lib/days';
import { capitalise } from '../lib/format';

/** Two pills to a row, sized by their text so names stay whole; a pill left alone on a row fills it. */
export function CategoryPills({
  rows,
  selected,
  onSelect,
}: {
  rows: Summary['byCategory'];
  selected: number | 'none' | null;
  onSelect: (id: number | 'none' | null) => void;
}) {
  if (!rows.length) return <p className="text-detail text-muted">No spends this month.</p>;

  return (
    <ul className="flex flex-wrap gap-2" aria-label="Filter by category">
      {rows.map((r) => {
        const id = r.category_id ?? 'none';
        const active = selected === id;
        return (
          // Over a third each, so a third pill never fits on the row.
          <li key={id} className="max-w-full min-w-[34%] flex-auto">
            <button
              type="button"
              onClick={() => onSelect(active ? null : id)}
              aria-pressed={active}
              className={`press flex min-h-12 w-full items-center gap-2 rounded-full px-3.5 text-left text-sm ${active ? 'bg-accent text-on-accent' : 'bg-sunken'}`}
            >
              <span className="size-2 shrink-0 rounded-full ring-2 ring-bg" style={{ background: r.color ?? 'var(--muted)' }} aria-hidden />
              <span className="min-w-0 flex-1 truncate font-medium">{capitalise(r.name) || 'Uncategorised'}</span>
              <span className={`shrink-0 font-semibold ${r.total < 0 && !active ? 'text-good' : ''}`}>
                {signedRupees(r.total)}
                {r.total < 0 && <span className="sr-only"> net refund</span>}
              </span>
            </button>
          </li>
        );
      })}
    </ul>
  );
}
