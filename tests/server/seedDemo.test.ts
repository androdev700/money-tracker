import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { demoToday, refusal, seedDemo } from '../../scripts/seed-demo.ts';
import { openDb, type DB } from '../../server/db.ts';

const TABLES = ['categories', 'emails', 'transactions', 'merchant_rules', 'settings', 'orders', 'order_items', 'item_rules'];
const dump = (db: DB) => TABLES.map((t) => db.prepare(`SELECT * FROM ${t}`).all());
const values = (db: DB, sql: string, ...args: string[]) => db.prepare(sql).all(...args).map((r) => Object.values(r)[0]);

async function seeded(today: string) {
  const db = openDb(':memory:');
  await seedDemo(db, today);
  return db;
}

describe('demo data', () => {
  it('is the same every time for a given day', async () => {
    expect(dump(await seeded('2026-03-20'))).toEqual(dump(await seeded('2026-03-20')));
  });

  // The 1st puts rent on today; on the 4th and the 6th it would land on the no-spend day and the refund day.
  it.each(['2026-03-20', '2026-01-01', '2026-03-04', '2026-03-06', '2024-02-29'])('covers every state on %s', async (today) => {
    const db = await seeded(today);
    const ago = (n: number) => new Date(Date.parse(today) - n * 86_400_000).toISOString().slice(0, 10);
    const net = `SELECT SUM(CASE kind WHEN 'refund' THEN -amount_paise ELSE amount_paise END) FROM transactions
                 WHERE kind != 'excluded' AND duplicate_of IS NULL AND substr(txn_at, 1, 10) = ?`;

    expect(values(db, `SELECT MAX(txn_at) FROM transactions UNION ALL SELECT MAX(received_at) FROM emails`).every((at) => String(at) < `${today}T00:15`)).toBe(true);
    expect(values(db, `SELECT DISTINCT exclude_reason FROM transactions WHERE kind = 'excluded' ORDER BY 1`)).toEqual([
      'credit card bill payment', 'marked by you', 'transfer to own account', 'wallet top-up',
    ]);
    expect(values(db, `SELECT DISTINCT categorised_by FROM transactions WHERE categorised_by IS NOT NULL ORDER BY 1`)).toEqual(['history', 'llm', 'order', 'rule', 'seed', 'user']);
    expect(values(db, `SELECT name FROM categories WHERE id NOT IN (SELECT category_id FROM transactions WHERE category_id IS NOT NULL)`)).toEqual([]);
    expect(values(db, `SELECT COUNT(*) FROM transactions WHERE duplicate_of IS NOT NULL`)).toEqual([1]);
    expect(values(db, `SELECT status || ' ' || COUNT(*) FROM orders GROUP BY status ORDER BY 1`)).toEqual(['dismissed 1', 'matched 7', 'unmatched 3']);
    expect(values(db, `SELECT COUNT(*) FROM emails WHERE parse_status = 'unparsed'`)).toEqual([3]);
    expect(values(db, net, ago(3))).toEqual([null]);
    expect(values(db, net, ago(5))[0]).toBeLessThan(0);
  });

  it('leaves the database empty when it fails part-way', async () => {
    const db = openDb(':memory:');
    db.exec(`INSERT INTO categories (name, icon, color) VALUES ('gifts', 'x', '#000000')`);
    await expect(seedDemo(db, '2026-03-20')).rejects.toThrow('409');
    expect(values(db, `SELECT COUNT(*) FROM categories WHERE name = 'family'`)).toEqual([0]);
  });
});

describe('refusing to seed', () => {
  let dir: string;
  beforeEach(() => void (dir = mkdtempSync(join(tmpdir(), 'seed-demo-'))));
  afterEach(() => rmSync(dir, { recursive: true }));

  it('needs a database that is neither missing from the settings nor the real one', () => {
    expect(refusal(undefined)).toMatch('Set DB_PATH');
    for (const path of ['data/money.db', './data/../data/money.db', join(process.cwd(), 'data/money.db')]) expect(refusal(path)).toMatch('real database');
    expect(refusal(join(dir, 'new.db'))).toBeNull();
  });

  it.each([
    `INSERT INTO emails (id, received_at, body_text) VALUES ('e', '2026-01-01T10:00:00', 'x')`,
    `INSERT INTO transactions (source, txn_at, amount_paise, merchant, merchant_key, kind) VALUES ('manual', '2026-01-01T10:00:00', 1, 'A', 'a', 'spend')`,
    `INSERT INTO merchant_rules (merchant_key, category_id) VALUES ('a', 1)`,
  ])('refuses a database in use and leaves it alone: %s', (sql) => {
    const path = join(dir, 'used.db');
    const db = openDb(path);
    expect(refusal(path)).toBeNull();
    db.exec(sql);
    db.close();
    const before = readFileSync(path);
    expect(refusal(path)).toMatch('already has data');
    expect(readFileSync(path).equals(before)).toBe(true);
  });

  it('refuses a file that is not a database', () => {
    const path = join(dir, 'notes.txt');
    writeFileSync(path, 'x'.repeat(5000));
    expect(() => refusal(path)).toThrow();
  });

  it('only takes a real day that has happened', () => {
    expect(demoToday('2026-01-31')).toBe('2026-01-31');
    expect(() => demoToday('2026-02-30')).toThrow('must be a date');
    expect(() => demoToday('2999-01-01')).toThrow('future');
  });
});
