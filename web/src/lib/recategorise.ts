import { api, type Txn } from './api';

/** Files a spend under a category, and with `learn` every other spend at that merchant too. `undo` puts all of it back. */
export async function recategorise(id: number, categoryId: number, learn: boolean): Promise<{ saved: Txn; undo: () => Promise<void> }> {
  const { txn, undo } = await api.post<{ txn: Txn; undo: unknown }>(`/api/transactions/${id}/category`, { category_id: categoryId, learn });
  return { saved: txn, undo: async () => void (await api.post('/api/transactions/category/undo', undo)) };
}
