import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import { buildApp } from '../../server/app.ts';
import { openDb, type DB } from '../../server/db.ts';
import type { Txn } from '../../web/src/lib/api.ts';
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
const get = async (id: number) => (await (await fetch(`/api/transactions/${id}`, { method: 'GET' })).json()) as Txn;
const categories = () => db.prepare('SELECT category_id AS c, user_edited AS e FROM transactions ORDER BY id').all().map((t) => [t.c, t.e]);
const rules = () => db.prepare('SELECT merchant_key, category_id FROM merchant_rules').all();

it('changes and restores one spend, leaving the others alone', async () => {
  const id = add(null);
  add(FOOD);
  const { saved, undo } = await recategorise(await get(id), HOME, false);
  expect(saved.category_id).toBe(HOME);
  await undo();
  expect(categories()).toEqual([[null, 1], [FOOD, 0]]);
});

it('undoing "always use" restores every spend and forgets the rule', async () => {
  const id = add(FOOD);
  add(FOOD);
  add(GROCERIES);
  add(GROCERIES, 1);
  add(null);
  const { undo } = await recategorise(await get(id), HOME, true);
  expect(categories().map(([c]) => c)).toEqual([HOME, HOME, HOME, GROCERIES, HOME]);
  await undo();
  expect(categories()).toEqual([[FOOD, 1], [FOOD, 0], [GROCERIES, 1], [GROCERIES, 1], [null, 1]]);
  expect(rules()).toEqual([]);
});

it('undoing "always use" brings an earlier rule back', async () => {
  const id = add(null);
  await recategorise(await get(id), FOOD, true);
  add(FOOD);
  const { undo } = await recategorise(await get(id), HOME, true);
  await undo();
  expect(categories().map(([c]) => c)).toEqual([FOOD, FOOD]);
  expect(rules()).toEqual([{ merchant_key: 'cornershop', category_id: FOOD }]);
});
