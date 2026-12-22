import type { Summary } from '../lib/api';
import { dailyTotals, scaleTop } from '../lib/days';

/** Daily spend so far this month, as decoration beside a figure. Set the height with `className`. */
export function Sparkline({ summary, className = 'h-12' }: { summary: Pick<Summary, 'month' | 'byDay'>; className?: string }) {
  const values = dailyTotals(summary.month, summary.byDay).map((v) => Math.max(0, v));
  const top = scaleTop(values);
  const y = (v: number) => 100 - Math.min(1, v / top) * 100;
  const last = values.at(-1) ?? 0;
  const line = values.length > 1 ? values.map((v, i) => `${(i / (values.length - 1)) * 100},${y(v)}`).join(' ') : `0,${y(last)} 100,${y(last)}`;

  return (
    <div className={`p-1.5 ${className}`} aria-hidden>
      <div className="relative size-full">
        <svg viewBox="0 0 100 100" preserveAspectRatio="none" className="absolute inset-0 size-full overflow-visible">
          <polygon points={`0,100 ${line} 100,100`} className="fill-bar opacity-15" />
          <polyline points={line} fill="none" stroke="var(--bar-strong)" strokeWidth={2} strokeLinecap="round" strokeLinejoin="round" vectorEffect="non-scaling-stroke" />
        </svg>
        <span className="absolute left-full size-2.5 -translate-1/2 rounded-full bg-bar-strong" style={{ top: `${y(last)}%` }} />
      </div>
    </div>
  );
}
