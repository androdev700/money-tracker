import { useState } from 'react';
import { api, type Order, type OrderItem, type Txn } from '../lib/api';
import { capitalise, rupees } from '../lib/format';
import { useApi, useStore } from '../lib/store';
import { CategoryChips } from './CategoryChips';
import { Tile } from './Tile';

/** "What you bought": the order behind this spend. Re-filing an item teaches that product's category. */
export function OrderItems({ txn, onChange }: { txn: Txn; onChange: () => void }) {
  const { showToast } = useStore();
  const { data: order } = useApi<Order | null>(`/api/transactions/${txn.id}/order`);
  const [editing, setEditing] = useState<number | null>(null);

  if (!order) return null;

  async function change(request: Promise<unknown>, message: string) {
    try {
      await request;
      setEditing(null);
      onChange();
      showToast(message);
    } catch (e) {
      showToast((e as Error).message);
    }
  }
  const recategorise = (item: OrderItem, categoryId: number) =>
    change(api.patch(`/api/order-items/${item.id}`, { category_id: categoryId }), `${item.name.slice(0, 28)} filed — remembered for next time`);
  const unlink = () => change(api.post(`/api/orders/${order.id}/unlink`), 'Order details removed from this spend');

  return (
    <section className="flex flex-col gap-3">
      <div className="flex items-baseline justify-between gap-4">
        <h3 className="shrink-0 text-heading">What you bought</h3>
        <span className="min-w-0 truncate text-detail text-muted">{order.store ?? order.source}</span>
      </div>
      <div className="rounded-card-sm bg-sunken px-4 py-1">
        <ul className="divide-y divide-line">
          {order.items.map((item) => (
            <li key={item.id} className="py-3">
              <div className="flex min-h-11 items-center gap-3">
                <span className="min-w-0 flex-1">
                  <span className="block text-detail font-semibold break-words">
                    {item.name}
                    {item.qty > 1 && <span className="font-normal text-muted"> ×{item.qty}</span>}
                  </span>
                  {item.price_paise !== null && <span className="block text-detail text-muted">{rupees(item.price_paise * item.qty)}</span>}
                </span>
                {order.kind !== 'food' && (
                  <button
                    type="button"
                    onClick={() => setEditing(editing === item.id ? null : item.id)}
                    aria-expanded={editing === item.id}
                    aria-label={`Category of ${item.name}: ${capitalise(item.category_name) || 'none'}`}
                    className="press flex min-h-11 shrink-0 items-center gap-1.5 rounded-full bg-bg py-1.5 pr-3.5 pl-1.5 text-detail font-semibold"
                  >
                    <Tile icon={item.category_icon} color={item.category_color} size="sm" />
                    {capitalise(item.category_name) || 'Pick'}
                  </button>
                )}
              </div>
              {editing === item.id && (
                <div className="mt-3 animate-rise-in">
                  <CategoryChips value={item.category_id} onChange={(id) => recategorise(item, id)} size="sm" />
                </div>
              )}
            </li>
          ))}
        </ul>
        <p className="flex justify-between gap-4 border-t border-line py-3.5 text-detail">
          <span className="text-ink-2">Order total</span>
          <span className="font-bold">{rupees(order.total_paise)}</span>
        </p>
      </div>
      <button type="button" onClick={unlink} className="-my-1 min-h-11 self-start text-detail text-ink-2 underline decoration-line decoration-2 underline-offset-4">
        Not this order? Remove its details
      </button>
    </section>
  );
}
