import { useState } from 'react';
import { artId } from '../lib/art';
import { Picker } from './Picker';
import { Illustration, Tile } from './Tile';

// Icons that suit spending categories, with the words people search for them by.
const EMOJIS: [string, string][] = [
  ['🍜', 'food noodles meal eat'], ['🍕', 'pizza food'], ['🍔', 'burger food fast'], ['🍛', 'curry rice biryani food'], ['🍱', 'bento lunch tiffin'],
  ['🥗', 'salad healthy food'], ['🍰', 'cake dessert sweet'], ['☕', 'coffee tea cafe'], ['🍩', 'donut snack sweet'], ['🥡', 'takeaway delivery food'],
  ['🛒', 'groceries cart shopping supermarket'], ['🥦', 'vegetables groceries veggies'], ['🍎', 'fruit apple groceries'], ['🥛', 'milk dairy groceries'], ['🧺', 'basket laundry groceries'],
  ['🏠', 'home house rent'], ['🏡', 'house garden home family'], ['🛋️', 'furniture sofa home'], ['🧹', 'cleaning broom home maid'], ['🔌', 'electricity power plug bill'],
  ['💡', 'electricity bulb light utilities idea'], ['🪴', 'plant garden home'], ['🛠️', 'tools repair maintenance'], ['🔑', 'key rent deposit'],
  ['👨‍👩‍👧', 'family parents kids'], ['👨‍👩‍👧‍👦', 'family parents children'], ['👪', 'family'], ['👶', 'baby kids child'], ['👵', 'grandma parents elders'],
  ['👴', 'grandpa parents elders'], ['💑', 'couple partner date love'], ['❤️', 'love heart partner'], ['🎁', 'gift present birthday'], ['🎂', 'birthday cake party'],
  ['🚗', 'car vehicle'], ['🏍️', 'motorcycle bike vehicle'], ['🛵', 'scooter bike vehicle'], ['⛽', 'fuel petrol gas'], ['🚕', 'taxi cab uber ola'],
  ['✈️', 'flight travel plane trip'], ['🚆', 'train travel railway'], ['🚌', 'bus travel commute'], ['🅿️', 'parking'], ['🧳', 'travel luggage trip holiday'],
  ['🏨', 'hotel stay travel'], ['🗺️', 'trip travel map holiday'],
  ['💊', 'health medicine pharmacy'], ['🏥', 'hospital health doctor'], ['🩺', 'doctor health checkup'], ['🦷', 'dentist teeth health'], ['💪', 'gym fitness workout'],
  ['🧘', 'yoga wellness fitness'],
  ['🛍️', 'shopping bags'], ['👕', 'clothes tshirt shopping'], ['👟', 'shoes sneakers'], ['👗', 'dress clothes fashion'], ['📱', 'phone mobile recharge'],
  ['💻', 'laptop computer electronics'], ['🎧', 'headphones music electronics'], ['⌚', 'watch accessories'],
  ['👤', 'personal self me'], ['💇', 'haircut salon grooming'], ['💅', 'beauty nails salon'], ['🧴', 'skincare toiletries personal care'], ['📚', 'books reading education'],
  ['🎬', 'movies cinema entertainment'], ['🎮', 'games gaming entertainment'], ['🎵', 'music subscription spotify'], ['🎟️', 'tickets events entertainment'], ['📺', 'tv streaming netflix subscription'],
  ['🍺', 'beer drinks bar'], ['🍷', 'wine drinks'], ['🍸', 'cocktail drinks party'], ['🥂', 'celebration drinks party'],
  ['📶', 'internet wifi broadband bill'], ['🧾', 'bills receipt invoice'], ['💳', 'card credit payment'], ['🏦', 'bank emi loan'], ['💰', 'money savings cash'],
  ['📈', 'investment stocks savings'], ['🛡️', 'insurance protection'], ['💧', 'water bill utilities'], ['🔥', 'gas cooking utilities'], ['⚡', 'electricity power utilities'],
  ['🎓', 'education school college fees'], ['✏️', 'stationery school'], ['🐶', 'dog pet'], ['🐱', 'cat pet'], ['🐾', 'pets animals vet'],
  ['🙏', 'donation charity religion temple'], ['🎉', 'party celebration events'], ['📦', 'delivery package misc'], ['✨', 'misc other special'], ['🏷️', 'misc tag other'],
];

const EMOJI_RE = /\p{Extended_Pictographic}/u;
// ":house_with_garden:" (Slack/GitHub style) → "house with garden"
const FILLER = new Set(['with', 'and', 'of', 'the', 'a', 'for', 'face']);
const words = (q: string) => q.toLowerCase().replace(/[:_-]+/g, ' ').trim().split(/\s+/).filter((w) => w && !FILLER.has(w));

/** The icon as it will look on a category; tapping it opens a searchable grid. Typing or pasting any emoji works too. */
export function EmojiField({ value, color, onChange, label }: { value: string; color?: string; onChange: (emoji: string) => void; label: string }) {
  const [open, setOpen] = useState(false);
  const [q, setQ] = useState('');
  const typed = [...q.trim()].filter((ch) => EMOJI_RE.test(ch)).length ? q.trim() : null;
  const terms = words(q);
  const matches = typed ? [] : EMOJIS.filter(([, keys]) => terms.every((t) => keys.split(' ').some((k) => k.startsWith(t))));
  const groups = [
    { title: 'Drawings', icons: matches.filter(([emoji]) => artId(emoji)) },
    { title: 'Emoji', icons: matches.filter(([emoji]) => !artId(emoji)) },
  ].filter((g) => g.icons.length);

  const close = () => {
    setOpen(false);
    setQ('');
  };
  const pick = (emoji: string) => {
    onChange(emoji);
    close();
  };

  return (
    <>
      <button type="button" onClick={() => setOpen(true)} aria-label={label} aria-haspopup="dialog" className="press shrink-0 rounded-2xl outline-offset-2 outline-ink focus-visible:outline-2">
        <Tile icon={value} color={color} />
      </button>
      {open && (
        <Picker title="Pick an icon" onClose={close}>
          <div className="min-h-[60dvh]">
            <input
              value={q}
              onChange={(e) => setQ(e.target.value)}
              placeholder="Search, or type an emoji"
              aria-label="Search icons, or type an emoji"
              autoFocus
              className="mb-4 h-12 w-full rounded-full bg-sunken px-5 text-body outline-ink placeholder:text-muted focus:outline-2"
            />
            {typed && (
              <button type="button" onClick={() => pick(typed)} className="press mb-3 flex w-full items-center gap-4 rounded-card-sm bg-sunken p-3 text-left outline-ink focus-visible:outline-2">
                <Tile icon={typed} color={color} size="lg" />
                <span className="font-semibold">Use this icon</span>
              </button>
            )}
            {!typed && matches.length === 0 && <p className="py-6 text-center text-detail text-muted">No icon for “{q}”. Type or paste an emoji instead.</p>}
            {groups.map((g) => (
              <section key={g.title} className="mb-4">
                <h3 className="mb-1.5 text-overline text-muted">{g.title}</h3>
                <div className="grid grid-cols-6 gap-1 sm:grid-cols-7">
                  {g.icons.map(([emoji, keys]) => (
                    <button
                      key={emoji}
                      type="button"
                      onClick={() => pick(emoji)}
                      title={keys}
                      aria-label={keys.split(' ')[0]}
                      aria-pressed={emoji === value}
                      style={{ '--tile': color } as React.CSSProperties}
                      className={`press grid aspect-square place-items-center rounded-2xl outline-ink focus-visible:outline-2 ${emoji === value ? 'tile ring-2 ring-accent' : 'hover:bg-sunken'}`}
                    >
                      <Illustration icon={emoji} className={g.title === 'Drawings' ? 'size-10' : 'size-8'} />
                    </button>
                  ))}
                </div>
              </section>
            ))}
          </div>
        </Picker>
      )}
    </>
  );
}
