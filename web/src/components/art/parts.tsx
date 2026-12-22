import type { ReactNode } from 'react';

export type ArtProps = { className?: string; sparkles?: boolean };

/** Shared neutrals. Light falls from the top left, so every side face sits to the right and below. */
export const CREAM = '#fff3dc';
export const CREAM_SHADE = '#e6c795';
export const NAVY = '#1d3350';

/** Pure white is right on a pale tint and glares on a dark one. */
export const GLOW = { fill: 'light-dark(rgb(255 255 255 / 0.92), rgb(255 255 255 / 0.5))' };

type Spark = [x: number, y: number, size: number];

export function Art({ className, sparkles, at = [], ground = [60, 107, 40], viewBox = '0 0 120 120', children }: ArtProps & {
  at?: Spark[];
  ground?: [cx: number, cy: number, rx: number];
  viewBox?: string;
  children: ReactNode;
}) {
  const [cx, cy, rx] = ground;
  return (
    <svg viewBox={viewBox} className={className} fill="none" aria-hidden>
      <ellipse cx={cx} cy={cy} rx={rx} ry={rx * 0.14} fill="#0c1f19" opacity=".14" />
      {children}
      {sparkles &&
        at.map(([x, y, s]) => (
          <path key={`${x},${y}`} transform={`translate(${x} ${y}) scale(${s})`} d="M0-1Q.16-.16 1 0 .16.16 0 1-.16.16-1 0-.16-.16 0-1Z" fill="#fff" style={GLOW} />
        ))}
    </svg>
  );
}

/** A flat face with its darker side showing behind it. */
export function Solid({ d, fill, side, dx = 4, dy = 4 }: { d: string; fill: string; side: string; dx?: number; dy?: number }) {
  const steps = Math.ceil(Math.max(dx, dy));
  return (
    <>
      {Array.from({ length: steps }, (_, i) => (
        <path key={i} d={d} fill={side} transform={`translate(${(dx * (i + 1)) / steps} ${(dy * (i + 1)) / steps})`} />
      ))}
      <path d={d} fill={fill} />
    </>
  );
}

/** A round-capped stroke, for highlights and small details. */
export function Line({ d, color, w = 4 }: { d: string; color: string; w?: number }) {
  return <path d={d} stroke={color} strokeWidth={w} strokeLinecap="round" strokeLinejoin="round" />;
}
