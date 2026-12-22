import { capitalise } from '../lib/format';
import { useStore } from '../lib/store';
import { Tile } from './Tile';

// `sm` sits on grey cards, `md` straight on the page. The ::after fills the gaps between rows up to a 44px target.
const SIZES = {
  sm: { chip: 'h-9 pr-3 pl-0.5 text-[0.8125rem] after:-inset-y-1', off: 'bg-bg' },
  md: { chip: 'h-10 pr-3.5 pl-1 text-sm after:-inset-y-0.5', off: 'bg-sunken' },
};

export function CategoryChips({ value, onChange, size = 'md' }: { value: number | null; onChange: (id: number) => void; size?: 'sm' | 'md' }) {
  const { categories } = useStore();
  return (
    <div className={`flex flex-wrap gap-x-1.5 ${size === 'sm' ? 'gap-y-2' : 'gap-y-1.5'}`}>
      {categories
        .filter((c) => !c.archived)
        .map((c) => (
          <button
            key={c.id}
            type="button"
            onClick={() => onChange(c.id)}
            aria-pressed={value === c.id}
            className={`press relative flex max-w-full items-center gap-1.5 rounded-full font-semibold outline-offset-2 outline-ink after:absolute after:inset-x-0 focus-visible:outline-2 [&>.tile]:rounded-full ${SIZES[size].chip} ${
              value === c.id ? 'bg-accent text-on-accent' : `${SIZES[size].off} text-ink`
            }`}
          >
            <Tile icon={c.icon} color={c.color} size="sm" />
            <span className="min-w-0 truncate">{capitalise(c.name)}</span>
          </button>
        ))}
    </div>
  );
}
