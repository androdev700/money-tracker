import { capitalise } from '../lib/format';
import { useStore } from '../lib/store';

export function CategoryChips({ value, onChange, size = 'md' }: { value: number | null; onChange: (id: number) => void; size?: 'sm' | 'md' }) {
  const { categories } = useStore();
  return (
    <div className="flex flex-wrap gap-2">
      {categories
        .filter((c) => !c.archived)
        .map((c) => {
          const on = value === c.id;
          return (
            <button
              key={c.id}
              type="button"
              onClick={() => onChange(c.id)}
              aria-pressed={on}
              className={`flex items-center gap-1.5 rounded-full border transition-colors ${size === 'sm' ? 'py-1 pr-3 pl-1 text-xs' : 'py-1 pr-3.5 pl-1 text-sm'} ${
                on ? 'border-accent bg-accent text-on-accent' : 'border-line bg-card text-ink hover:bg-sunken'
              }`}
            >
              <span
                className={`tile rounded-full ${size === 'sm' ? 'size-6 text-xs' : 'size-7 text-sm'}`}
                style={{ '--tile': on ? '#ffffff' : c.color } as React.CSSProperties}
                aria-hidden
              >
                {c.icon}
              </span>
              {capitalise(c.name)}
            </button>
          );
        })}
    </div>
  );
}
