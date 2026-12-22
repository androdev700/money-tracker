import { useEffect, useState, type ReactNode } from 'react';
import { EmojiField } from '../components/EmojiPicker';
import { Picker } from '../components/Picker';
import { Tile } from '../components/Tile';
import { api, type Category, type Rule, type Status, type SyncStatus } from '../lib/api';
import { capitalise, relativeTime } from '../lib/format';
import { useApi, useStore } from '../lib/store';

const btn = 'press min-h-11 shrink-0 rounded-full px-5 whitespace-nowrap text-sm font-semibold outline-offset-2 outline-ink focus-visible:outline-2 disabled:opacity-50';
const primary = `${btn} bg-accent text-on-accent`;
const quiet = `${btn} bg-bg text-ink`;
const textBtn = 'press -mr-2.5 min-h-11 shrink-0 rounded-full px-2.5 text-sm font-semibold outline-ink focus-visible:outline-2';
const field = 'bg-bg text-body outline-ink placeholder:text-muted focus:outline-2';

/** At least 3:1 on the page and card colours of both themes, so each works as a dot as well as a tile tint. */
const PALETTE = [
  { name: 'Red', hex: '#d9443f' },
  { name: 'Orange', hex: '#dd6420' },
  { name: 'Amber', hex: '#b9800f' },
  { name: 'Olive', hex: '#8a8a1f' },
  { name: 'Green', hex: '#3f9447' },
  { name: 'Teal', hex: '#1b8aa6' },
  { name: 'Blue', hex: '#3b7ddd' },
  { name: 'Indigo', hex: '#6a6ae0' },
  { name: 'Purple', hex: '#9a5bcf' },
  { name: 'Pink', hex: '#cf4d92' },
  { name: 'Brown', hex: '#a06a45' },
];

const rgb = (hex: string) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
const distance = (a: string, b: string) => Math.hypot(...rgb(a).map((v, i) => v - rgb(b)[i]!));

/** The palette colour least like any in use; the seeded categories have colours of their own, close to some of these. */
function nextColour(used: string[]) {
  const gap = (hex: string) => Math.min(...used.map((u) => distance(u, hex)));
  return PALETTE.reduce((best, p) => (gap(p.hex) > gap(best.hex) ? p : best)).hex;
}

function Card({ title, hint, children }: { title: string; hint?: string; children: ReactNode }) {
  return (
    <section className="min-w-0 rounded-card bg-sunken p-4 min-[360px]:p-5">
      <h2 className="text-heading">{title}</h2>
      {hint && <p className="mt-1 text-detail text-muted">{hint}</p>}
      <div className="mt-4">{children}</div>
    </section>
  );
}

function Row({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className="grid grid-cols-[auto_minmax(0,1fr)] items-baseline gap-4 border-b border-line py-3 first:pt-0">
      <dt className="text-detail text-muted">{label}</dt>
      <dd className="text-right text-sm font-semibold break-words">{children}</dd>
    </div>
  );
}

function SyncCard() {
  const { refresh } = useStore();
  const { data: status } = useApi<Status>('/api/status');
  const [busy, setBusy] = useState<string | null>(null);
  const [result, setResult] = useState<string | null>(null);

  const run = async (label: string, fn: () => Promise<unknown>) => {
    setBusy(label);
    setResult(null);
    try {
      const r = await fn();
      const s = r as SyncStatus & Record<string, number>;
      setResult(s.ok === false ? s.error! : `Done: ${Object.entries(s.counts ?? s).filter(([k, v]) => typeof v === 'number' && v > 0 && k !== 'fetched').map(([k, v]) => `${v} ${k}`).join(', ') || 'nothing new'}`);
    } catch (e) {
      setResult((e as Error).message);
    }
    setBusy(null);
    refresh();
  };

  const last = status?.lastSync;
  return (
    <Card title="Gmail sync">
      <dl>
        <Row label="Account">
          {!status ? (
            '…'
          ) : status.gmail.configured ? (
            <>
              {status.gmail.user}
              <span className="block font-normal text-muted">Label “{status.gmail.label}”</span>
            </>
          ) : (
            <>
              <span className="text-danger">Not configured</span>
              <span className="block font-normal text-muted">Set it in .env</span>
            </>
          )}
        </Row>
        <Row label="Last sync">
          {last ? (
            <>
              {relativeTime(last.at)} · {last.ok ? <span className="text-good">OK</span> : <span className="text-danger">failed</span>}
              {!last.ok && <span className="block font-normal text-danger">{last.error}</span>}
            </>
          ) : status ? (
            'Never'
          ) : (
            '…'
          )}
        </Row>
        <Row label="Smart parsing">
          {!status ? (
            '…'
          ) : status.ollama.available ? (
            <>
              <span className="text-good">On</span>
              <span className="block font-normal text-muted">{status.ollama.model} on Ollama</span>
            </>
          ) : (
            <>
              Off
              <span className="block font-normal text-muted">Regex only{status.ollama.enabled ? ` (Ollama or ${status.ollama.model} not found)` : ''}</span>
            </>
          )}
        </Row>
      </dl>
      <div className="mt-4 flex flex-wrap gap-2">
        <button className={`${primary} flex-1`} disabled={!!busy || status?.syncing} onClick={() => run('sync', () => api.post('/api/sync'))}>
          {busy === 'sync' || status?.syncing ? 'Syncing…' : 'Sync now'}
        </button>
        <button className={`${quiet} flex-1`} disabled={!!busy} onClick={() => run('reparse', () => api.post('/api/reparse', { scope: 'all' }))}>
          {busy === 'reparse' ? 'Re-reading…' : 'Re-read all emails'}
        </button>
      </div>
      {result && (
        <p role="status" className="mt-3 text-detail break-words text-ink-2">
          {result}
        </p>
      )}
    </Card>
  );
}

function OwnAccountsCard() {
  const { data } = useApi<{ ownAccounts: string[] }>('/api/settings');
  const [text, setText] = useState('');
  const [saved, setSaved] = useState(false);
  const stored = data?.ownAccounts.join('\n');
  // Keyed on the text: every refresh brings a new `data`, which would wipe what you're typing.
  useEffect(() => {
    if (stored !== undefined) setText(stored);
  }, [stored]);

  return (
    <Card title="Your own accounts" hint="Money sent to these isn’t counted as spend. One per line: last 4 digits of another account, or your UPI ID. Then re-read emails.">
      <textarea
        value={text}
        onChange={(e) => {
          setText(e.target.value);
          setSaved(false);
        }}
        rows={4}
        placeholder={'9911\nyou@okhdfcbank'}
        aria-label="Your own accounts, one per line"
        className={`${field} block w-full rounded-input px-4 py-3`}
      />
      <button
        className={`${primary} mt-3`}
        onClick={async () => {
          await api.put('/api/settings', { ownAccounts: text.split(/\n|,/) });
          setSaved(true);
        }}
      >
        {saved ? 'Saved ✓' : 'Save'}
      </button>
    </Card>
  );
}

function ColourField({ category: c, onChange }: { category: Category; onChange: (hex: string) => void }) {
  const [open, setOpen] = useState(false);
  const options = PALETTE.some((p) => p.hex === c.color) ? PALETTE : [{ name: 'Current', hex: c.color }, ...PALETTE];

  return (
    <>
      <button
        type="button"
        onClick={() => setOpen(true)}
        aria-label={`Change ${c.name} colour`}
        aria-haspopup="dialog"
        className="press grid size-11 shrink-0 place-items-center rounded-full outline-ink focus-visible:outline-2"
      >
        <span className="size-6 rounded-full" style={{ background: c.color }} />
      </button>
      {open && (
        <Picker title={`${capitalise(c.name)} colour`} onClose={() => setOpen(false)}>
          <div className="grid grid-cols-4 gap-1">
            {options.map((p) => {
              const on = p.hex === c.color;
              return (
                <button
                  key={p.hex}
                  type="button"
                  aria-pressed={on}
                  onClick={() => {
                    if (!on) onChange(p.hex);
                    setOpen(false);
                  }}
                  className={`press flex min-w-0 flex-col items-center gap-2 rounded-card-sm py-3 outline-ink focus-visible:outline-2 ${on ? 'bg-accent-soft text-on-accent-soft' : 'text-ink-2 hover:bg-sunken'}`}
                >
                  <Tile icon={c.icon} color={p.hex} />
                  <span className="flex items-center gap-1.5 text-xs font-semibold">
                    <span className="size-2.5 rounded-full" style={{ background: p.hex }} />
                    {p.name}
                  </span>
                </button>
              );
            })}
          </div>
        </Picker>
      )}
    </>
  );
}

const NEW_ICON = '🏷️';

function CategoriesCard() {
  const { categories, refresh, showToast } = useStore();
  const [name, setName] = useState('');
  const [icon, setIcon] = useState(NEW_ICON);
  const [error, setError] = useState<string | null>(null);
  const colour = nextColour(categories.map((c) => c.color));

  const update = async (id: number, body: object) => {
    try {
      await api.patch(`/api/categories/${id}`, body);
      refresh();
      return true;
    } catch (e) {
      showToast(capitalise((e as Error).message));
      return false;
    }
  };

  // The seeded colours aren't in the palette, so Undo is the only way back to one.
  const recolour = async (c: Category, color: string) => {
    if (await update(c.id, { color })) showToast(`${capitalise(c.name)} recoloured`, { label: 'Undo', run: () => update(c.id, { color: c.color }) });
  };

  return (
    <Card title="Categories" hint="Tap an icon, a name or a colour to change it. Hidden ones keep their spends.">
      <ul className="flex flex-col divide-y divide-line">
        {categories.map((c) => (
          <li key={c.id} className="flex items-center gap-1 py-2">
            <span className={c.archived ? 'opacity-40' : ''}>
              <EmojiField value={c.icon} color={c.color} onChange={(icon) => icon !== c.icon && update(c.id, { icon })} label={`Change ${c.name} icon`} />
            </span>
            <input
              defaultValue={capitalise(c.name)}
              onKeyDown={(e) => e.key === 'Enter' && e.currentTarget.blur()}
              onBlur={async (e) => {
                const input = e.target;
                const next = input.value.trim();
                if (next && next.toLowerCase() !== c.name && (await update(c.id, { name: next }))) return;
                input.value = capitalise(c.name);
              }}
              className={`h-11 min-w-0 flex-1 truncate rounded-input bg-transparent px-2 text-body font-semibold outline-ink hover:bg-bg focus:bg-bg focus:outline-2 ${c.archived ? 'text-muted' : ''}`}
              aria-label={`${c.name} name`}
            />
            {!c.archived && <ColourField category={c} onChange={(color) => recolour(c, color)} />}
            <button
              onClick={() => update(c.id, { archived: !c.archived })}
              aria-label={`${c.archived ? 'Restore' : 'Hide'} ${c.name}`}
              className={`${textBtn} ${c.archived ? 'text-good' : 'text-ink-2'}`}
            >
              {c.archived ? 'Restore' : 'Hide'}
            </button>
          </li>
        ))}
      </ul>
      <form
        className="mt-3 flex items-center gap-2 rounded-card-sm bg-bg p-2"
        onSubmit={async (e) => {
          e.preventDefault();
          setError(null);
          try {
            await api.post('/api/categories', { name, icon, color: colour });
            setName('');
            setIcon(NEW_ICON);
            refresh();
          } catch (err) {
            setError(capitalise((err as Error).message));
          }
        }}
      >
        <EmojiField value={icon} color={colour} onChange={setIcon} label="Pick an icon for the new category" />
        <input
          value={name}
          onChange={(e) => {
            setName(e.target.value);
            setError(null);
          }}
          placeholder="New category"
          aria-label="New category name"
          className={`${field} h-11 min-w-0 flex-1 rounded-input px-2`}
        />
        <button className={`${primary} max-[359px]:px-4`} disabled={!name.trim()}>
          Add
        </button>
      </form>
      {error && (
        <p role="alert" className="mt-2 text-detail text-danger">
          {error}
        </p>
      )}
    </Card>
  );
}

function RulesCard() {
  const { refresh, categories } = useStore();
  const { data: rules } = useApi<Rule[]>('/api/rules');
  return (
    <Card title="Learned merchants" hint="Created when you pick a category. Remove one to let auto-categorising decide again.">
      {rules?.length === 0 && <p className="text-detail text-muted">None yet.</p>}
      <ul className="flex flex-col divide-y divide-line">
        {rules?.map((r) => (
          <li key={r.merchant_key} className="flex items-center gap-3 py-2.5">
            <Tile icon={r.category_icon} color={categories.find((c) => c.id === r.category_id)?.color} />
            <span className="min-w-0 flex-1">
              <span className="block truncate font-semibold">{r.display_name ?? r.merchant_key}</span>
              <span className="block truncate text-detail text-muted">
                {capitalise(r.category_name)} · {r.txn_count}×
              </span>
            </span>
            <button
              onClick={async () => {
                await api.del(`/api/rules/${encodeURIComponent(r.merchant_key)}`);
                refresh();
              }}
              className={`${textBtn} text-danger`}
              aria-label={`Remove rule for ${r.display_name ?? r.merchant_key}`}
            >
              Remove
            </button>
          </li>
        ))}
      </ul>
    </Card>
  );
}

export function SettingsPage() {
  const { navigate } = useStore();
  return (
    <div className="flex flex-col gap-5">
      <header className="grid grid-cols-[2.75rem_minmax(0,1fr)_2.75rem] items-center md:block">
        <button
          onClick={() => navigate('/')}
          aria-label="Back to Home"
          className="press grid size-11 place-items-center rounded-full bg-sunken outline-offset-2 outline-ink focus-visible:outline-2 md:hidden"
        >
          <svg viewBox="0 0 24 24" className="size-5" fill="none" stroke="currentColor" strokeWidth={2.2} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
            <path d="m14.5 5-7 7 7 7" />
          </svg>
        </button>
        <h1 className="text-center text-lg font-bold tracking-tight md:text-left md:text-title">Settings</h1>
      </header>
      <div className="grid grid-cols-[minmax(0,1fr)] items-start gap-4 lg:grid-cols-2">
        <div className="grid grid-cols-[minmax(0,1fr)] gap-4">
          <SyncCard />
          <OwnAccountsCard />
        </div>
        <div className="grid grid-cols-[minmax(0,1fr)] gap-4">
          <CategoriesCard />
          <RulesCard />
        </div>
      </div>
    </div>
  );
}
