import type { ReactNode } from 'react';
import { useApi, useStore } from '../lib/store';
import type { Status } from '../lib/api';

const Icon = ({ d }: { d: string }) => (
  <svg viewBox="0 0 24 24" className="size-5.5 shrink-0" fill="none" stroke="currentColor" strokeWidth={1.75} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
    <path d={d} />
  </svg>
);

const HOME = { path: '/', label: 'Home', icon: <Icon d="M4 10.2 12 3.5l8 6.7V19a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 19zM9.5 20.5v-5a1 1 0 0 1 1-1h3a1 1 0 0 1 1 1v5" /> };
const SPENDING = { path: '/spending', label: 'Spending', icon: <Icon d="M3.5 12.5h4v8h-4zM10 3.5h4v17h-4zM16.5 9h4v11.5h-4z" /> };
const ACTIVITY = { path: '/transactions', label: 'Activity', icon: <Icon d="M5 3.5h14v17l-2.33-1.8-2.34 1.8L12 18.7l-2.33 1.8-2.34-1.8L5 20.5zM9 8h6M9 11.5h6M9 15h3" /> };
const REVIEW = { path: '/review', label: 'Review', icon: <Icon d="M20.5 11v1a8.5 8.5 0 1 1-5-7.75M8.5 11.5l3 3 9-9.5" /> };
const SETTINGS = { path: '/settings', label: 'Settings', icon: <Icon d="M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z" /> };

type Item = { path: string; label: string; icon: ReactNode };

const FOCUS = 'outline-ink focus-visible:outline-2';
const MONTHLY = [HOME.path, SPENDING.path];

function NavLink({ item, className, badge = 0, badgeClass }: { item: Item; className: (active: boolean) => string; badge?: number; badgeClass?: string }) {
  const { path, search, navigate } = useStore();
  const active = path === item.path;
  const month = !active && MONTHLY.includes(path) && MONTHLY.includes(item.path) ? search.get('m') : null;
  const href = month ? `${item.path}?m=${month}` : item.path;
  return (
    <a
      href={href}
      onClick={(e) => {
        e.preventDefault();
        navigate(href);
      }}
      aria-current={active ? 'page' : undefined}
      className={`press ${FOCUS} ${className(active)}`}
    >
      {item.icon}
      <span>{item.label}</span>
      {badge > 0 && (
        <span className={`min-w-4.5 rounded-full bg-ink px-1.25 text-center text-[0.625rem] leading-4.5 font-bold text-bg ${badgeClass}`}>
          {badge}
          <span className="sr-only"> waiting</span>
        </span>
      )}
    </a>
  );
}

const barLink = (active: boolean) =>
  `relative flex h-12.5 min-w-0 flex-col items-center justify-center gap-0.5 rounded-full text-tab -outline-offset-2 ${active ? 'bg-accent-soft text-on-accent-soft' : 'text-muted'}`;

const railLink = (active: boolean) =>
  `flex h-12 shrink-0 items-center gap-3 rounded-full px-4 text-[0.9375rem] font-semibold ${active ? 'bg-accent-soft text-on-accent-soft' : 'text-ink-2 hover:bg-bg'}`;

export function Nav() {
  const { openEditor } = useStore();
  const { data: status } = useApi<Status>('/api/status');
  const badge = (status?.reviewCount ?? 0) + (status?.unparsedCount ?? 0) + (status?.unmatchedOrders ?? 0);

  return (
    <>
      <nav
        aria-label="Main"
        className="fixed inset-x-3 bottom-[max(0.75rem,calc(env(safe-area-inset-bottom)-0.5rem))] z-20 mx-auto grid h-16.5 max-w-105 grid-cols-5 items-center rounded-full bg-card px-2 shadow-float md:hidden"
      >
        <NavLink item={HOME} className={barLink} />
        <NavLink item={SPENDING} className={barLink} />
        <button onClick={() => openEditor({})} aria-label="Add spend" className={`press ${FOCUS} grid size-12 place-items-center place-self-center rounded-full bg-accent text-on-accent outline-offset-2`}>
          <Icon d="M12 4v16M4 12h16" />
        </button>
        <NavLink item={ACTIVITY} className={barLink} />
        <NavLink item={REVIEW} className={barLink} badge={badge} badgeClass="absolute top-0.5 left-1/2 ml-1.5" />
      </nav>
      <nav aria-label="Main" className="fixed inset-y-0 left-0 z-20 hidden w-58 flex-col gap-1 overflow-y-auto bg-sunken p-4 md:flex">
        <div className="flex items-center gap-2.5 px-2 pt-2 text-heading font-extrabold">
          <img src="/icon.svg" alt="" className="size-9 rounded-[28%]" /> Money
        </div>
        <button onClick={() => openEditor({})} className={`press ${FOCUS} my-5 flex h-12 shrink-0 items-center justify-center gap-2 rounded-full bg-accent text-[0.9375rem] font-semibold text-on-accent outline-offset-2`}>
          <Icon d="M12 5v14M5 12h14" /> Add spend
        </button>
        <NavLink item={HOME} className={railLink} />
        <NavLink item={SPENDING} className={railLink} />
        <NavLink item={ACTIVITY} className={railLink} />
        <NavLink item={REVIEW} className={railLink} badge={badge} badgeClass="ml-auto" />
        <div className="mt-auto pt-4">
          <NavLink item={SETTINGS} className={railLink} />
        </div>
      </nav>
    </>
  );
}
