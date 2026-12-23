// Fill an empty database with invented spends, for screenshots and UI tests.
//   DB_PATH=/some/new/demo.db node scripts/seed-demo.ts
//   DEMO_TODAY=2026-12-23 fixes the day everything is dated from (default: today in India).
// Rows come from the app's own code: made-up emails go through the real parsers, and edits through the real API.
import { existsSync, statSync } from 'node:fs';
import { resolve } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { buildApp } from '../server/app.ts';
import { normaliseMerchant } from '../server/classify/merchant.ts';
import { openDb, setSetting, type DB } from '../server/db.ts';
import { processPendingOrders } from '../server/orders/ingest.ts';
import { processPending } from '../server/pipeline/ingest.ts';
import type { SyncStatus } from '../server/sync.ts';

interface Mail {
  from: string;
  subject: string;
  body: string;
  at: string;
  mailbox?: 'orders';
}

interface Payment {
  name: string;
  amount: string;
  at: string;
  ref: string;
}

type Via = (p: Payment) => Omit<Mail, 'at'>;

const QUIET_DAY = 3;
const REFUND_DAY = 5;
// Mail older than this is read first, so what you teach the app then shapes the newer spends.
const LEARNED_BEFORE = 30;
const DAYS = 90;

const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const pad = (n: number) => String(n).padStart(2, '0');
const dmy = (at: string, sep = '-', yearFrom = 0) => `${at.slice(8, 10)}${sep}${at.slice(5, 7)}${sep}${at.slice(yearFrom, 4)}`;
const monthDay = (at: string) => `${MONTHS[Number(at.slice(5, 7)) - 1]} ${at.slice(8, 10)}`;
const inr = (rupees: number) => rupees.toLocaleString('en-IN', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
const handle = (name: string) => name.toLowerCase().replace(/[^a-z]+/g, '.').slice(0, 24);

const HDFC = 'Demo InstaAlerts <alerts@hdfcbank.net>';

const upiTo = (payee: string): Via => ({ amount, at, ref }) => ({
  from: HDFC,
  subject: 'You have done a UPI txn',
  body: `Dear Customer, Rs.${amount} has been debited from account **0001 to ${payee} on ${dmy(at, '-', 2)}. Your UPI transaction reference number is ${ref}.`,
});
const upi: Via = (p) => upiTo(`VPA ${handle(p.name)}@demo ${p.name.toUpperCase()}`)(p);
const card: Via = ({ name, amount, at }) => ({
  from: HDFC,
  subject: 'Alert: your card was used',
  body: `Thank you for using your HDFC Bank Credit Card ending 1111 for Rs ${amount} at ${name.toUpperCase()} on ${dmy(at)} ${at.slice(11)}.`,
});
const debitCard: Via = (p) => ({ ...card(p), body: card(p).body.replace('Credit Card ending 1111', 'Debit Card ending 5555') });
const icici: Via = ({ name, amount, at }) => ({
  from: 'Demo Cards <credit_cards@icicibank.com>',
  subject: 'Transaction alert for your Credit Card',
  body: `Your ICICI Bank Credit Card XX2222 has been used for a transaction of INR ${amount} on ${monthDay(at)}, ${at.slice(0, 4)} at ${at.slice(11)}. Info: ${name.toUpperCase()}. The Available Credit Limit on your card is INR 1,00,000.00.`,
});
const kotak: Via = ({ name, amount, at, ref }) => ({
  from: 'BankAlerts@kotak.com',
  subject: 'Money sent',
  body: `Sent Rs.${amount} from Kotak Bank AC X3333 to ${name.toUpperCase()} on ${dmy(at, '-', 2)}.UPI Ref ${ref}.`,
});
const axis: Via = ({ name, amount, at }) => ({
  from: 'Demo Alerts <alerts@axisbank.com>',
  subject: 'Transaction alert on your Credit Card',
  body: `Axis Bank Credit Card no. XX4444 INR ${amount} spent on ${dmy(at)} ${at.slice(11)} IST at ${name.toUpperCase()}. Available Limit: INR 45,000.`,
});
const sbi: Via = ({ name, amount, at }) => ({
  from: 'Demo Card <onlinesbicard@sbicard.com>',
  subject: 'Transaction Alert',
  body: `Rs.${amount} spent on your SBI Credit Card ending 6666 at ${name.toUpperCase()} on ${dmy(at, '/', 2)}.`,
});
const wallet: Via = ({ amount }) => ({
  from: 'no-reply@amazonpay.in',
  subject: `Rs ${amount} was paid on Amazon.in`,
  body: 'Thanks for using Amazon Pay Balance. Your payment was successful.',
});
const payu: Via = ({ name, amount, at }) => ({
  from: 'noreply@payu.in',
  subject: `Your Order at ${name.toUpperCase()} PRIVATE LIMITED is successful`,
  body: `Rs. ${amount} Paid to ${name.toUpperCase()} PRIVATE LIMITED via creditcard on ${dmy(at)} ${at.slice(11, 16)}.`,
});
const refund: Via = ({ name, amount, at }) => ({
  from: HDFC,
  subject: 'Refund credited to your Credit Card',
  body: `Rs.${amount} has been credited to your HDFC Bank Credit Card ending 1111 towards refund from ${name.toUpperCase()} on ${dmy(at)}.`,
});

const LONG_MERCHANT = 'Sri Venkateshwara Stationery Photocopying And Lamination Centre';

// Merchant, how it was paid, usual time, then "days ago:rupees".
const SPENDS: [string, Via, string, string][] = [
  ['Corner Tea Stall', upi, '08:10', '1:40 2:40 4:55 5:40 8:40 11:60 15:40 18:40 22:55 25:40 29:40 36:60 43:40 50:40 57:55 71:40 85:40'],
  ['Corner Cafe', card, '17:05', '4:385 13:460 27:420 41:510 80:440'],
  ['Udupi Darshini', kotak, '13:05', '2:180 7:160 17:175 24:190 31:165 45:220 66:205 88:195'],
  ['Swiggy', upi, '20:15', '12:356 35:412 58:298'],
  ['Green Basket Supermarket', card, '18:20', '1:1284.50 9:2310 19:1875.35 28:1640 38:2105 49:1980 59:1520 70:2260 81:1745'],
  ['Happy Cow Dairy', upi, '07:15', '6:340 20:340 34:340 62:340 76:340'],
  ['City Electricity Board', sbi, '10:30', '14:1860 44:2145 75:1990'],
  ['Speedy Broadband', axis, '09:30', '16:999 46:999 77:999'],
  ['Green Leaf Nursery', upi, '11:20', '22:380 60:450'],
  ['Ring Road Petrol Pump', debitCard, '09:05', '6:1500 21:1800 37:1500 52:2000 68:1600 84:1500'],
  ['Smart Parking', upi, '12:10', '4:60 13:80 26:60 47:100'],
  ['City Car Wash', upi, '10:10', '23:650 69:650'],
  ['Highway Toll Plaza', upi, '07:40', '26:185 27:185'],
  ['Trendy Fashion Store', card, '15:30', '11:3298 33:1799 72:2599'],
  ['Wellness Pharmacy', icici, '19:20', '8:486.75 30:1240 55:365 83:720'],
  ['City Dental Clinic', icici, '11:15', '40:3500'],
  ['Metro Card Recharge', kotak, '08:50', '10:299 38:299 66:299'],
  ['Star Salon', upi, '16:10', '18:600 51:600 79:650'],
  ['The Hoppy Tavern', axis, '21:05', '14:1840 42:2260 73:1590'],
  ['Old Town Brewpub', axis, '20:40', '28:1980'],
  ['Moviebox Subscription', card, '06:30', '30:199 61:199'],
  ['Little Steps Daycare', upi, '09:20', '12:6500 42:6500 73:6500'],
  ['Quick Cab Rides', upi, '18:50', '2:245 15:310 22:180 29:275 40:220 54:265'],
  ['Aurora Electronics', card, '16:45', '36:124999.50'],
  ['Urban Nest Decor', card, '14:20', '48:3450'],
  ['Paper Rose Studio', upi, '12:40', '82:1100'],
  ['Sunrise Traders', upi, '11:40', '2:1150'],
  ['Pixel Print Studio', upi, '15:10', '9:350 47:280'],
  ['Nila Fresh Point', kotak, '18:05', '17:540'],
  [LONG_MERCHANT, upi, '14:05', '1:275'],
  ['Blue Lotus Enterprises', card, '13:40', '7:2200'],
  ['Quick Fix Corner', upi, '17:30', '56:480'],
  ['Flatmate Share', upi, '20:30', '6:4200'],
  ['Summit Outdoor Gear', icici, '18:10', '19:1499'],
  ['Hilltop Adventure Club', kotak, '10:20', '26:1499'],
  ['Playfield Sports Hub', card, '12:25', '32:2149'],
];

// Payments that need an exact time: they pair with an order or another alert, or happened today.
const TIMED: [string, Via, number, string, number][] = [
  ['Moviebox Subscription', card, 0, '00:02:00', 199],
  ['Quick Cab Rides', upi, 0, '00:05:00', 310],
  ['Zomato', upi, 0, '00:08:00', 418.5],
  ['Swiggy', upi, 4, '20:12:00', 356],
  ['Swiggy Instamart', upi, 10, '19:02:00', 397],
  ['Zomato', upi, 21, '20:05:00', 642],
  ['Amazon', card, 13, '11:04:00', 1636],
  ['Amazon', wallet, 25, '12:35:00', 197],
  ['Bookmyshow', card, 24, '14:18:00', 488.06],
  ['Maker Motor Parts', card, 8, '12:57:20', 1850],
  ['Maker Motor Parts', payu, 8, '12:58:00', 1850],
  ['Trendy Fashion Store', refund, REFUND_DAY, '16:20:00', 2499],
  ['Urban Nest Decor', refund, 20, '13:30:00', 1200],
  ['Credit Card Bill', upi, 13, '09:40:00', 24500],
  ['Demo Wallet', upiTo('VPA wallet@demo ADD MONEY TO WALLET'), 16, '19:10:00', 2000],
  ['Savings', upiTo('VPA demo.self@demo DEMO SAVINGS'), 21, '10:15:00', 15000],
  ['Savings', upiTo('SELF XX0002'), 50, '10:25:00', 10000],
  ['QR', upiTo('VPA q00000001@demo'), 4, '19:25:00', 120],
];

const amazonOrder = (ref: number, items: [string, number][], total: number) => ({
  from: 'Amazon.in <auto-confirm@amazon.in>',
  subject: `Ordered: "${items[0][0]}"`,
  body: `Order # 000-0000000-${String(ref).padStart(7, '0')} View or edit order ${items.map(([n, r]) => `${n} Quantity: 1 ₹${r}00`).join(' ')} Total ₹${inr(total)}`,
});
const decathlonOrder = (ref: number, item: string, total: number) => ({
  from: 'Decathlon <noreply-decathlonindia@decathlon.com>',
  subject: `Your Decathlon Order ${String(ref).padStart(8, '0')} is Confirmed`,
  body: `Order details ${item} Qty:1 ₹${inr(total)} Order value (1 items) ₹${inr(total)} Total ₹${inr(total)}`,
});

/** Throws, leaving `db` as it was, if anything can't be written. */
export async function seedDemo(db: DB, today: string) {
  const day = (ago: number) => new Date(Date.parse(`${today}T00:00:00Z`) - ago * 86_400_000).toISOString().slice(0, 10);
  const when = (ago: number, time: string) => `${day(ago)}T${time}`;
  let refs = 0;
  const pay = (name: string, via: Via, at: string, rupees: number): Mail => ({
    ...via({ name, at, amount: inr(rupees), ref: String(++refs).padStart(12, '0') }),
    at,
  });

  const mails: Mail[] = SPENDS.flatMap(([name, via, time, list]) =>
    list.split(' ').map((entry) => {
      const [ago, rupees] = entry.split(':').map(Number);
      const minutes = Number(time.slice(0, 2)) * 60 + Number(time.slice(3)) + ((ago * 7) % 20);
      return pay(name, via, when(ago, `${pad(Math.floor(minutes / 60))}:${pad(minutes % 60)}:${pad((ago * 13) % 60)}`), rupees);
    }),
  );
  for (const [name, via, ago, time, rupees] of TIMED) mails.push(pay(name, via, when(ago, time), rupees));
  for (let ago = 0; ago < DAYS; ago++) {
    if (!day(ago).endsWith('-01')) continue;
    const paid = ago === QUIET_DAY || ago === REFUND_DAY ? ago - 1 : ago;
    mails.push(pay('Lakeview Apartments Rent', upi, when(paid, paid === 0 ? '00:01:00' : '09:00:00'), 28000));
  }

  mails.push(
    { from: HDFC, subject: 'Debit alert', body: `Rs.150.00 has been debited from account **0001 on ${dmy(when(10, ''))}.`, at: when(10, '21:12:00') },
    { from: 'Demo Co-op Bank <alerts@coopbank.example>', subject: 'Account activity', body: 'Rs.640.00 paid at counter 4. Thank you for banking with us.', at: when(2, '15:45:00') },
    { from: HDFC, subject: 'Standing instruction update', body: 'Rs.1,250.00 processed under your standing instruction. Ref 000000009001.', at: when(11, '08:05:00') },
    { from: 'Corner Gym <billing@cornergym.example>', subject: 'Thanks for renewing', body: 'We got your Rs.1,800.00. See you at the gym!', at: when(18, '18:30:00') },
    { from: 'Hill View Stay <desk@hillview.example>', subject: 'Your stay', body: 'Total for one night: Rs.3,200.00. Safe travels!', at: when(23, '11:00:00') },
    { from: 'Demo Raffle <hello@raffle.example>', subject: 'You could win big', body: 'Win Rs.50,000.00 this weekend.', at: when(27, '10:00:00') },
    { from: HDFC, subject: 'Your OTP', body: 'Your one time password for Rs.460.00 is on its way.', at: when(13, '17:00:00') },
  );

  const orders: Mail[] = [
    {
      from: 'Zomato <noreply@zomato.com>',
      subject: 'Your Zomato order from Midnight Rolls',
      body: 'Your order from Midnight Rolls was delivered in just 5 minutes. ORDER ID: 000000001 1 X Paneer Roll 2 X Masala Fries Total paid - ₹418.50',
      at: when(0, '00:13:00'),
    },
    {
      from: 'Swiggy <noreply@swiggy.in>',
      subject: 'Your Swiggy order was delivered on time',
      body: `ORDER JOURNEY Green Bowl Kitchen, Sample Road ${monthDay(when(4, ''))}, 8:12 PM Order ID: 000000000000001 BILL DETAILS Mushroom Fried Rice x2 ₹340 Taxes ₹16 Paid Via UPI ₹356`,
      at: when(4, '20:40:00'),
    },
    {
      from: 'Instamart <noreply@instamart.in>',
      subject: 'Your Instamart order was successfully delivered',
      body: 'Your Instamart order id: 000000000000002 was successfully delivered. Order Items 2 x Toned Milk 500ml ₹58.00 1 x Fresh Tomato 500g ₹38.00 1 x Wheat Atta 5kg ₹289.00 Order Summary Item Bill ₹385.00 Handling Fee ₹12.00 Grand Total ₹397.00',
      at: when(10, '19:14:00'),
    },
    {
      from: 'Zomato <noreply@zomato.com>',
      subject: 'Your Zomato order from Sample Biryani House',
      body: 'Your order from Sample Biryani House was delivered in just 25 minutes. ORDER ID: 000000002 1 X Veg Biryani 1 X Raita 2 X Gulab Jamun Total paid - ₹642.00',
      at: when(21, '20:30:00'),
    },
    {
      ...amazonOrder(1, [['Microfibre Mop Refill', 649], ['Braided USB Cable', 299], ['Herbal Shampoo 400ml', 249], ['Jigsaw Puzzle 500 Pieces', 439]], 1636),
      at: when(13, '11:05:00'),
    },
    { ...amazonOrder(2, [['Ceramic Planter Set', 1129]], 1129), at: when(12, '21:30:00') },
    { ...amazonOrder(3, [['Bluetooth Speaker Mini', 1749]], 1749), at: when(29, '13:10:00') },
    {
      from: 'BookMyShow <tickets@bookmyshow.com>',
      subject: 'Your Tickets',
      body: 'Your booking is confirmed! Booking ID DEMO001 Sample Movie The Beginning (UA16+) 2 tickets AMOUNT PAID Rs.488.06',
      at: when(24, '14:20:00'),
    },
    { ...decathlonOrder(1, 'Trekking Backpack 20L', 1499), at: when(22, '20:30:00') },
    { ...decathlonOrder(2, 'Trail Running Shoes', 2149), at: when(33, '19:00:00') },
    {
      from: 'Flipkart <noreply@rmt.flipkart.com>',
      subject: 'Your Order for Study Lamp has been successfully placed',
      body: 'Order ID OD000000000000000001 The item will be shipped by the seller. Study Lamp With Clamp Delivery by Monday Qty: 1 Amount Paid Rs. 899',
      at: when(16, '22:15:00'),
    },
  ];

  const inbox = [...mails, ...orders.map((o): Mail => ({ ...o, mailbox: 'orders' }))].sort((a, b) => a.at.localeCompare(b.at));
  const insert = db.prepare('INSERT INTO emails (id, uid, from_addr, subject, received_at, body_text, mailbox) VALUES (?, ?, ?, ?, ?, ?, ?)');
  let uid = 0;
  const read = async (batch: Mail[]) => {
    for (const m of batch) insert.run(`demo-${String(++uid).padStart(4, '0')}`, uid, m.from, m.subject, m.at, m.body, m.mailbox ?? 'transactions');
    return { fetched: batch.length, counts: await processPending(db, { useLlm: false }), orders: await processPendingOrders(db, { useLlm: false }) };
  };

  const one = <T>(what: string, sql: string, ...args: (string | number)[]) => {
    const row = db.prepare(sql).get(...args);
    if (!row) throw new Error(`Demo data: no ${what}`);
    return row as T;
  };
  const idOf = (sql: string, ...args: (string | number)[]) => one<{ id: number }>(args.join(' '), sql, ...args).id;
  const txn = (merchant: string, ago: number) =>
    idOf('SELECT id FROM transactions WHERE merchant_key = ? AND substr(txn_at, 1, 10) = ?', normaliseMerchant(merchant).key, day(ago));
  const category = (name: string) => idOf('SELECT id FROM categories WHERE name = ?', name);
  const orderWith = (item: string) => idOf('SELECT order_id AS id FROM order_items WHERE name = ?', item);
  const email = (subject: string) => one<{ id: string }>(subject, 'SELECT id FROM emails WHERE subject = ?', subject).id;

  const app = await buildApp(db);
  const call = async (method: 'POST' | 'PATCH' | 'PUT', url: string, payload?: object) => {
    const res = await app.inject({ method, url, ...(payload && { payload }) });
    if (res.statusCode >= 400) throw new Error(`${method} ${url}: ${res.statusCode} ${res.body}`);
    return res.json();
  };
  const edit = (id: number, body: object) => call('PATCH', `/api/transactions/${id}`, body);
  const file = (id: number, name: string, learn = false) => call('POST', `/api/transactions/${id}/category`, { category_id: category(name), learn });
  const add = (ago: number, time: string, rupees: number, merchant: string, extra: object = {}) =>
    call('POST', '/api/transactions', { txn_at: when(ago, time), amount_paise: Math.round(rupees * 100), merchant, ...extra });
  // Exactly what the pipeline stores when the local model picks the category; no model is needed to seed.
  const guess = (merchant: string, name: string) =>
    db
      .prepare(`UPDATE transactions SET category_id = ?, categorised_by = 'llm' WHERE merchant_key = ? AND category_id IS NULL AND needs_review = 1`)
      .run(category(name), normaliseMerchant(merchant).key);

  db.exec('BEGIN');
  try {
    await call('PUT', '/api/settings', { ownAccounts: ['demo.self@demo', '0002'] });
    await call('POST', '/api/categories', { name: 'family', icon: '👨‍👩‍👧', color: '#0b7285' });
    const gifts = (await call('POST', '/api/categories', { name: 'gifts', icon: '🎁', color: '#a61e4d' })) as { id: number };

    await read(inbox.filter((m) => m.at < when(LEARNED_BEFORE, '')));
    await file(txn('Paper Rose Studio', 82), 'gifts');
    await call('PATCH', `/api/categories/${gifts.id}`, { archived: true });
    await file(txn('Little Steps Daycare', 73), 'family', true);
    await file(txn('Green Leaf Nursery', 60), 'home', true);
    await edit(txn('Quick Cab Rides', 54), { merchant: 'Quick Cabs', category_id: category('personal'), apply_to_merchant: true });
    await file(txn('Urban Nest Decor', 48), 'home');
    await edit(txn('Aurora Electronics', 36), { category_id: category('shopping'), note: 'Laptop for work. Three-year warranty.' });
    await edit(txn('City Dental Clinic', 40), { note: 'Next check-up in six months' });
    await call('POST', `/api/orders/${orderWith('Trail Running Shoes')}/link`, { txn_id: txn('Playfield Sports Hub', 32) });

    const { fetched, counts, orders: orderCounts } = await read(inbox.filter((m) => m.at >= when(LEARNED_BEFORE, '')));
    guess('Sunrise Traders', 'home');
    guess('Pixel Print Studio', 'shopping');
    guess('Nila Fresh Point', 'groceries');
    await edit(txn('Flatmate Share', 6), { kind: 'excluded' });
    await edit(txn('Green Basket Supermarket', 9), { note: 'Snacks for the housewarming', amount_paise: 226000 });
    await call('PATCH', `/api/order-items/${idOf('SELECT id FROM order_items WHERE name = ?', 'Braided USB Cable')}`, { category_id: category('shopping') });
    await call('POST', `/api/orders/${orderWith('Bluetooth Speaker Mini')}/dismiss`);
    await call('POST', `/api/emails/${email('You could win big')}/dismiss`);
    await add(23, '11:00', 3200, 'Hill View Stay', { category_id: category('personal'), email_id: email('Your stay') });
    await add(1, '07:50', 160, 'Vegetable Cart', { category_id: category('groceries') });
    await add(15, '19:20', 120, 'Auto Rickshaw', { category_id: category('personal'), note: 'Paid in cash' });
    await add(19, '10:00', 3200, 'Sunshine School', { category_id: category('family'), note: 'Annual day costume and bus' });
    await add(9, '16:00', 90, 'Bottle Deposit', { category_id: category('groceries'), kind: 'refund' });
    await add(34, '18:00', 100, 'Neighbourhood Fair');

    const last: SyncStatus = { at: new Date(`${when(0, '00:13:30')}+05:30`).toISOString(), ok: true, fetched, counts, orders: orderCounts };
    setSetting(db, 'last_sync', last);

    // The app stamps rows with the clock (UTC); date them from the spend instead, so a given day always seeds the same file.
    const utc = (column: string) => `strftime('%Y-%m-%d %H:%M:%S', ${column}, '-330 minutes')`;
    db.exec(`
      UPDATE emails SET created_at = ${utc('received_at')};
      UPDATE orders SET created_at = ${utc('ordered_at')};
      UPDATE transactions SET created_at = ${utc('txn_at')}, updated_at = ${utc('txn_at')};
    `);
    for (const table of ['merchant_rules', 'item_rules'])
      db.prepare(`UPDATE ${table} SET updated_at = strftime('%Y-%m-%d %H:%M:%S', ?, rowid || ' minutes')`).run(day(LEARNED_BEFORE));
    db.exec('COMMIT');
  } catch (e) {
    db.exec('ROLLBACK');
    throw e;
  } finally {
    await app.close();
  }
}

/** Why `path` must not be seeded, or null when it is safe. Opens the file read-only, so a refusal changes nothing. */
export function refusal(path: string | undefined): string | null {
  if (!path) return 'Set DB_PATH to a new file, e.g. DB_PATH=/tmp/demo.db';
  const same = (a: string, b: string) => {
    if (resolve(a).toLowerCase() === resolve(b).toLowerCase()) return true;
    const [x, y] = [a, b].map((p) => statSync(p, { throwIfNoEntry: false }));
    return Boolean(x && y && x.dev === y.dev && x.ino === y.ino);
  };
  if (['data/money.db', resolve(import.meta.dirname, '../data/money.db')].some((real) => same(path, real)))
    return 'DB_PATH is the real database (data/money.db). Point it at a new file.';
  if (!existsSync(path)) return null;

  const db = new DatabaseSync(path, { readOnly: true });
  try {
    const tables = (db.prepare(`SELECT name FROM sqlite_schema WHERE type = 'table'`).all() as { name: string }[]).map((t) => t.name);
    if (tables.length && !tables.includes('transactions')) return `${path} is not a Money Tracker database.`;
    // A database cleared with reset-data still holds what it learned, and seeding would mix with that.
    const used = ['transactions', 'emails', 'orders', 'merchant_rules', 'item_rules', 'settings'].filter(
      (t) => tables.includes(t) && db.prepare(`SELECT 1 FROM ${t} LIMIT 1`).get(),
    );
    return used.length ? `${path} already has data (${used.join(', ')}). Point DB_PATH at a new file.` : null;
  } finally {
    db.close();
  }
}

/** The day to date everything from: `DEMO_TODAY`, or today in India. */
export function demoToday(wanted = process.env.DEMO_TODAY): string {
  const now = new Date().toLocaleDateString('en-CA', { timeZone: 'Asia/Kolkata' });
  if (!wanted) return now;
  const real = /^\d{4}-\d{2}-\d{2}$/.test(wanted) && !Number.isNaN(Date.parse(wanted)) && new Date(wanted).toISOString().startsWith(wanted);
  if (!real) throw new Error('DEMO_TODAY must be a date like 2026-12-23');
  if (wanted > now) throw new Error('DEMO_TODAY is in the future');
  return wanted;
}

async function main() {
  const path = process.env.DB_PATH;
  const refused = refusal(path);
  if (refused) throw new Error(refused);
  const today = demoToday();
  const db = openDb(path!);
  await seedDemo(db, today);
  const { n } = db.prepare('SELECT COUNT(*) AS n FROM transactions').get() as { n: number };
  db.close();
  console.log(`Added ${n} demo transactions up to ${today} to ${path}`);
}

if (process.argv[1] === import.meta.filename) {
  await main().catch((e: Error) => {
    console.error(e.message);
    process.exitCode = 1;
  });
}
