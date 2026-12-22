import { api, type Rule, type Txn } from './api';

const mostCommon = (ids: (number | null)[]) => {
  const counts = new Map<number, number>();
  for (const id of ids) if (id !== null) counts.set(id, (counts.get(id) ?? 0) + 1);
  return [...counts].sort((a, b) => b[1] - a[1])[0]?.[0] ?? null;
};

/** Files a spend under a category, and with `learn` every other spend at that merchant too. `undo` puts all of it back. */
export async function recategorise(txn: Txn, categoryId: number, learn: boolean): Promise<{ saved: Txn; undo: () => Promise<void> }> {
  const file = (id: number, category_id: number | null, apply_to_merchant = false) =>
    api.patch<Txn>(`/api/transactions/${id}`, { category_id, apply_to_merchant });

  if (!learn) return { saved: await file(txn.id, categoryId), undo: async () => void (await file(txn.id, txn.category_id)) };

  const atMerchant = () => api.get<Txn[]>(`/api/transactions?kind=all&limit=2000&q=${encodeURIComponent(txn.merchant_key)}`);
  const [before, rules] = await Promise.all([atMerchant(), api.get<Rule[]>('/api/rules')]);
  const was = new Map(before.map((t) => [t.id, t.category_id]));
  const rule = rules.find((r) => r.merchant_key === txn.merchant_key);
  const saved = await file(txn.id, categoryId, true);

  async function undo() {
    // Editing a spend by hand shields it from later rules, so a rule puts back as many as it can first.
    const usual = rule?.category_id ?? mostCommon(before.filter((t) => !t.user_edited).map((t) => t.category_id));
    if (usual !== null) await file(txn.id, usual, true);
    if (!rule) await api.del(`/api/rules/${encodeURIComponent(txn.merchant_key)}`);
    const moved = (await atMerchant()).filter((t) => was.has(t.id) && was.get(t.id) !== t.category_id);
    await Promise.all(moved.map((t) => file(t.id, was.get(t.id)!)));
  }
  return { saved, undo };
}
