import { useEffect, useRef, useState } from 'react';
import { flushSync } from 'react-dom';

const COUNT_MS = 450;

export const reducedMotion = () => matchMedia('(prefers-reduced-motion: reduce)').matches;

/** The number to show while `value` counts up (or down) from what was last shown. The first value shows at once. */
export function useCountUp(value: number) {
  const [shown, setShown] = useState(value);
  const last = useRef(value);

  useEffect(() => {
    const from = last.current;
    if (from === value) return;
    const show = (n: number) => {
      last.current = n;
      setShown(n);
    };
    if (reducedMotion()) return show(value);

    const start = performance.now();
    let frame = requestAnimationFrame(function tick(now) {
      const t = Math.min(1, Math.max(0, (now - start) / COUNT_MS));
      show(Math.round(from + (value - from) * (1 - (1 - t) ** 3)));
      if (t < 1) frame = requestAnimationFrame(tick);
    });
    return () => cancelAnimationFrame(frame);
  }, [value]);

  return shown;
}

/** Applies `update` inside a view transition where supported; resolves once it has finished. */
export async function viewTransition(update: () => void) {
  if (!document.startViewTransition || reducedMotion()) return update();
  const transition = document.startViewTransition(() => flushSync(update));
  // Rejects when the browser skips the animation; the update itself still applies.
  transition.ready.catch(() => {});
  await transition.finished;
}
