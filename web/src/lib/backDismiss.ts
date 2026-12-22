import { useEffect, useRef } from 'react';

/**
 * Keeps one history entry per open sheet. Each entry stores its depth (`state.sheets`), and history is brought
 * in line with the number of open sheets once per tick, so closing several together is a single `go(-n)` and
 * StrictMode's unmount/remount or swapping one sheet for another changes nothing.
 */
export function createSheetStack(win: Pick<Window, 'history' | 'addEventListener'>, onCount: (open: number) => void = () => {}) {
  const { history } = win;
  let open: { dismiss: () => void }[] = [];
  let next: (() => void) | null = null;
  let waiting: (() => void)[] = [];
  let scheduled = false;
  let goingBack = false;

  const depth = (): number => history.state?.sheets ?? 0;
  const setDepth = (sheets: number) => ({ ...history.state, sheets });

  // After a reload no sheet is open, whatever the restored entry says.
  if (depth()) history.replaceState(setDepth(0), '');

  function settle() {
    scheduled = false;
    if (goingBack) return;
    const extra = depth() - open.length;
    if (extra > 0) {
      goingBack = true;
      history.go(-extra);
      return;
    }
    const run = waiting;
    waiting = [];
    run.forEach((fn) => fn());
    for (let d = depth() + 1; d <= open.length; d++) history.pushState(setDepth(d), '');
  }

  function schedule() {
    if (scheduled) return;
    scheduled = true;
    queueMicrotask(settle);
  }

  win.addEventListener('popstate', () => {
    if (goingBack) {
      goingBack = false;
      settle();
      return;
    }
    open
      .splice(depth())
      .reverse()
      .forEach((sheet) => sheet.dismiss());
    // Forward can land on the entry of a sheet that is already closed.
    schedule();
  });

  return {
    /** Registers an open sheet; the returned function unregisters it. */
    add(dismiss: () => void) {
      const sheet = { dismiss };
      open.push(sheet);
      onCount(open.length);
      schedule();
      return () => {
        open = open.filter((s) => s !== sheet);
        onCount(open.length);
        if (next) waiting.push(next);
        next = null;
        schedule();
      };
    },
    dismissTop: () => open.at(-1)?.dismiss(),
    afterClose(fn: () => void) {
      next = fn;
    },
  };
}

let shared: ReturnType<typeof createSheetStack> | undefined;
function stack() {
  if (shared) return shared;
  const created = createSheetStack(window, (open) => {
    document.body.style.overflow = open ? 'hidden' : '';
  });
  addEventListener('keydown', (e) => e.key === 'Escape' && created.dismissTop());
  return (shared = created);
}

/**
 * Run `fn` once the sheet(s) about to close are gone from history too. A URL change made while a sheet's
 * entry is still on top would be undone when that entry is popped.
 */
export const afterSheetCloses = (fn: () => void) => stack().afterClose(fn);

/** While mounted, Back and Escape close this sheet (topmost first) instead of leaving the page, and the page behind can't scroll. */
export function useBackDismiss(onDismiss: () => void) {
  const dismiss = useRef(onDismiss);
  dismiss.current = onDismiss;

  useEffect(() => stack().add(() => dismiss.current()), []);
}
