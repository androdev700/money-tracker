import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import { buildApp } from '../../server/app.ts';
import { openDb, type DB } from '../../server/db.ts';
import { recategorise } from '../../web/src/lib/recategorise.ts';

const FOOD = 1;
const GROCERIES = 2;
const HOME = 3;
let db: DB;

beforeEach(async () => {
  db = openDb(':memory:');
  const app = await buildApp(db);
  vi.stubGlobal('fetch', async (url: string, init: RequestInit) => {
    const res = await app.inject({ url, method: init.method as 'GET', payload: init.body as string, headers: init.headers as Record<string, string> });
    return new Response(res.statusCode === 204 ? null : res.body, { status: res.statusCode });
  });
});
afterEach(() => vi.unstubAllGlobals());

const add = (categoryId: number | null, userEdited = 0) =>
  Number(
    db
      .prepare(
        `INSERT INTO transactions (source, txn_at, amount_paise, merchant, merchant_key, category_id, kind, user_edited)
         VALUES ('email', '2026-10-05T10:00:00', 1000, 'Corner Shop', 'cornershop', ?, 'spend', ?)`,
      )
      .run(categoryId, userEdited).lastInsertRowid,
  );
const categories = () => db.prepare('SELECT category_id AS c, user_edited AS e FROM transactions ORDER BY id').all().map((t) => [t.c, t.e]);
const rules = () => db.prepare('SELECT merchant_key, category_id FROM merchant_rules').all();

it('changes and restores one spend, leaving the others alone', async () => {
  const id = add(null);
  add(FOOD);
  const { saved, undo } = await recategorise(id, HOME, false);
  expect(saved.category_id).toBe(HOME);
  await undo();
  expect(categories()).toEqual([[null, 0], [FOOD, 0]]);
});

it('undoing "always use" restores every spend and forgets the rule', async () => {
  const id = add(FOOD);
  add(FOOD);
  add(GROCERIES);
  add(GROCERIES, 1);
  add(null);
  const { undo } = await recategorise(id, HOME, true);
  expect(categories().map(([c]) => c)).toEqual([HOME, HOME, HOME, GROCERIES, HOME]);
  await undo();
  expect(categories()).toEqual([[FOOD, 0], [FOOD, 0], [GROCERIES, 0], [GROCERIES, 1], [null, 0]]);
  expect(rules()).toEqual([]);
});

it('undoing "always use" brings an earlier rule back', async () => {
  const id = add(null);
  await recategorise(id, FOOD, true);
  add(FOOD);
  const { undo } = await recategorise(id, HOME, true);
  await undo();
  expect(categories().map(([c]) => c)).toEqual([FOOD, FOOD]);
  expect(rules()).toEqual([{ merchant_key: 'cornershop', category_id: FOOD }]);
});

it('undoing a change to a guess leaves it a guess, still waiting in Review', async () => {
  const id = add(FOOD);
  const read = () => db.prepare('SELECT category_id, categorised_by, needs_review FROM transactions WHERE id = ?').get(id);
  db.prepare(`UPDATE transactions SET needs_review = 1, categorised_by = 'llm' WHERE id = ?`).run(id);
  const { undo } = await recategorise(id, HOME, false);
  expect(read()).toEqual({ category_id: HOME, categorised_by: 'user', needs_review: 0 });
  await undo();
  expect(read()).toEqual({ category_id: FOOD, categorised_by: 'llm', needs_review: 1 });
});

it('undoing without "always use" keeps a rule the merchant already had', async () => {
  const id = add(null);
  await recategorise(id, FOOD, true);
  const { undo } = await recategorise(id, HOME, false);
  await undo();
  expect(rules()).toEqual([{ merchant_key: 'cornershop', category_id: FOOD }]);
});
