import { useStore } from '../lib/store';

export function ToastHost() {
  const { toast, dismissToast } = useStore();
  return (
    <div
      role="status"
      className="pointer-events-none fixed inset-x-0 bottom-[calc(5.25rem+max(0.75rem,env(safe-area-inset-bottom)-0.5rem))] z-50 flex justify-center px-4 md:bottom-8 md:left-58"
    >
      {toast && (
        <div
          key={toast.id}
          className={`pointer-events-auto flex min-h-13 max-w-105 animate-toast-in items-center gap-4 rounded-full bg-ink py-1 pl-6 text-detail font-medium text-bg shadow-float ${toast.action ? 'pr-1' : 'pr-6'}`}
        >
          <span className="line-clamp-2 min-w-0 break-words">{toast.message}</span>
          {toast.action && (
            <button
              onClick={() => {
                toast.action!.run();
                dismissToast();
              }}
              className="press h-11 shrink-0 rounded-full bg-mint px-5 font-semibold text-ink -outline-offset-4 outline-ink focus-visible:outline-2"
            >
              {toast.action.label}
            </button>
          )}
        </div>
      )}
    </div>
  );
}
