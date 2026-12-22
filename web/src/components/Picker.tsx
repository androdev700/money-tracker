import { useEffect, useRef, useState, type PointerEvent as ReactPointerEvent, type ReactNode } from 'react';
import { createPortal } from 'react-dom';
import { useBackDismiss } from '../lib/backDismiss';

/** Drag a sheet's top area down to dismiss it, like a native bottom sheet. */
export function useSwipeToClose(close: () => void) {
  const [dy, setDy] = useState(0);
  const start = useRef<number | null>(null);
  return {
    dy,
    style: dy ? { transform: `translateY(${dy}px)`, transition: 'none' } : undefined,
    handlers: {
      onPointerDown: (e: ReactPointerEvent) => {
        // Capturing the pointer would send a button's click to this element instead.
        if (e.pointerType === 'mouse' || (e.target as Element).closest('button')) return;
        start.current = e.clientY;
        (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
      },
      onPointerMove: (e: ReactPointerEvent) => start.current !== null && setDy(Math.max(0, e.clientY - start.current)),
      onPointerUp: () => {
        if (start.current === null) return;
        start.current = null;
        if (dy > 110) close();
        else setDy(0);
      },
      onPointerCancel: () => {
        start.current = null;
        setDy(0);
      },
    },
  };
}

function useDialogFocus() {
  const panel = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const opener = document.activeElement;
    if (!panel.current?.contains(opener)) panel.current?.focus({ preventScroll: true });
    return () => {
      // Handing focus back to a text field would pop the phone's keyboard up.
      if (opener instanceof HTMLButtonElement) opener.focus({ preventScroll: true });
    };
  }, []);
  return panel;
}

/**
 * In-app replacement for native <select> pop-ups: a bottom sheet on phones, a centred panel on desktop.
 * Rendered into <body> so it covers whatever opened it, including another full-screen sheet.
 */
export function Picker({ title, onClose, children }: { title: string; onClose: () => void; children: ReactNode }) {
  const swipe = useSwipeToClose(onClose);
  const panel = useDialogFocus();
  useBackDismiss(onClose);

  return createPortal(
    <div className="fixed inset-0 z-[60]" role="dialog" aria-modal aria-label={title}>
      <div className="absolute inset-0 animate-fade-in bg-black/45" onClick={onClose} />
      <div
        ref={panel}
        tabIndex={-1}
        style={swipe.style}
        className="pb-safe absolute inset-x-0 bottom-0 flex max-h-[85dvh] animate-sheet-up flex-col rounded-t-sheet bg-bg text-ink shadow-float outline-none transition-transform duration-200 md:inset-x-auto md:top-1/2 md:bottom-auto md:left-1/2 md:w-[26.25rem] md:-translate-x-1/2 md:-translate-y-1/2 md:animate-fade-in md:rounded-card"
      >
        <div {...swipe.handlers} className="touch-none px-5 pt-3 pb-3 select-none md:pt-5">
          <div className="mx-auto mb-3 h-1.5 w-10 rounded-full bg-line md:hidden" aria-hidden />
          <div className="flex items-center justify-between gap-3">
            <h2 className="min-w-0 text-heading">{title}</h2>
            <button type="button" onClick={onClose} aria-label="Close" className="press grid size-11 shrink-0 place-items-center rounded-full bg-sunken text-ink">
              <svg viewBox="0 0 24 24" className="size-5" fill="none" stroke="currentColor" strokeWidth={2.2} strokeLinecap="round" aria-hidden>
                <path d="m7 7 10 10M17 7 7 17" />
              </svg>
            </button>
          </div>
        </div>
        <div className="min-h-0 overflow-y-auto overscroll-contain px-5 pt-1 pb-6">{children}</div>
      </div>
    </div>,
    document.body,
  );
}

/** A tappable option row with a check mark, for single-choice lists. */
export function OptionRow({ selected, title, detail, onClick, leading }: { selected: boolean; title: string; detail?: string; onClick: () => void; leading?: ReactNode }) {
  return (
    <button
      type="button"
      onClick={onClick}
      aria-pressed={selected}
      className={`press flex min-h-14 w-full items-center gap-3 rounded-input px-3 py-2 text-left ${selected ? 'bg-accent-soft text-on-accent-soft' : 'hover:bg-sunken'}`}
    >
      {leading}
      <span className="min-w-0 flex-1 wrap-anywhere">
        <span className="block text-body font-semibold">{title}</span>
        {detail && <span className={`block text-detail ${selected ? '' : 'text-muted'}`}>{detail}</span>}
      </span>
      {selected && (
        <svg viewBox="0 0 24 24" className="size-5 shrink-0" fill="none" stroke="currentColor" strokeWidth={2.6} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
          <path d="m5 12.5 4.5 4.5L19 7.5" />
        </svg>
      )}
    </button>
  );
}
