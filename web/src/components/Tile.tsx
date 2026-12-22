import { artId } from '../lib/art';
import { ART } from './art';

const SIZES = {
  sm: { tile: 'size-8 text-xl leading-none', art: 'size-7' },
  md: { tile: 'size-11 text-[1.75rem] leading-none', art: 'size-9.5' },
  lg: { tile: 'size-16 text-[2.5rem] leading-none', art: 'size-14' },
  xl: { tile: 'size-24 text-6xl leading-none', art: 'size-20' },
};

/** A category's drawing, or its emoji, on a tint of its colour. */
export function Tile({ icon, color, size = 'md' }: { icon: string | null | undefined; color: string | null | undefined; size?: keyof typeof SIZES }) {
  const id = artId(icon);
  const Drawing = id && ART[id];
  return (
    <span className={`tile ${SIZES[size].tile}`} style={{ '--tile': color ?? undefined } as React.CSSProperties} aria-hidden>
      {Drawing ? <Drawing className={SIZES[size].art} sparkles={size === 'xl'} /> : icon}
    </span>
  );
}

/** The same drawing or emoji without a tile. Size it with a width and height class. */
export function Illustration({ icon, className = 'size-24' }: { icon: string | null | undefined; className?: string }) {
  const id = artId(icon);
  const Drawing = id && ART[id];
  if (Drawing) return <Drawing className={className} sparkles />;
  return (
    <svg viewBox="0 0 120 120" className={className} aria-hidden>
      <text x="60" y="64" fontSize="84" textAnchor="middle" dominantBaseline="central" fill="currentColor">{icon}</text>
    </svg>
  );
}
