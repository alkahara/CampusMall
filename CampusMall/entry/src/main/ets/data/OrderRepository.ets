import { relationalStore } from '@kit.ArkData';
import { PRODUCTS } from './Catalog';
import { CartItem } from '../model/CartItem';
import { Order, OrderAddress, OrderItem } from '../model/Order';
import { CartRepository } from './CartRepository';
import { AddressRepository } from './AddressRepository';

export class OrderRepository {
  private store: relationalStore.RdbStore;
  private submitting: boolean = false;
  constructor(store: relationalStore.RdbStore) { this.store = store; }
  async list(userId: number): Promise<Order[]> {
    return this.read(new relationalStore.RdbPredicates('orders').equalTo('user_id', userId).orderByDesc('created_at'));
  }
  async byId(userId: number, id: string): Promise<Order | undefined> {
    return (await this.read(new relationalStore.RdbPredicates('orders').equalTo('user_id', userId).equalTo('id', id)))[0];
  }
  private async read(predicates: relationalStore.RdbPredicates): Promise<Order[]> {
    const rows = await this.store.query(predicates);
    const result: Order[] = [];
    try {
      while (rows.goToNextRow()) {
        result.push({ id: rows.getString(rows.getColumnIndex('id')), status: rows.getString(rows.getColumnIndex('status')),
          totalCents: rows.getLong(rows.getColumnIndex('total_cents')),
          address: JSON.parse(rows.getString(rows.getColumnIndex('address_json'))) as OrderAddress,
          remark: rows.getString(rows.getColumnIndex('remark')), createdAt: rows.getLong(rows.getColumnIndex('created_at')), items: [] });
      }
    } finally { rows.close(); }
    for (const order of result) {
      const lines = await this.store.query(new relationalStore.RdbPredicates('order_items').equalTo('order_id', order.id));
      try {
        while (lines.goToNextRow()) {
          order.items.push({ productId: lines.getString(lines.getColumnIndex('product_id')),
            name: lines.getString(lines.getColumnIndex('name')), image: lines.getString(lines.getColumnIndex('image')),
            priceCents: lines.getLong(lines.getColumnIndex('price_cents')), quantity: lines.getLong(lines.getColumnIndex('quantity')) });
        }
      } finally { lines.close(); }
    }
    return result;
  }
  async changeStatus(userId: number, id: string, status: string): Promise<Order> {
    if (status !== 'paid' && status !== 'cancelled') { throw new Error('订单操作无效'); }
    await this.store.update({ status: status, paid_at: status === 'paid' ? Date.now() : 0 }, new relationalStore.RdbPredicates('orders')
      .equalTo('user_id', userId).equalTo('id', id).equalTo('status', 'pending'));
    const order = await this.byId(userId, id);
    if (!order) { throw new Error('订单不存在'); }
    if (order.status !== status) { throw new Error('订单状态已变化，请查看最新状态'); }
    return order;
  }
  async create(userId: number, id: string, items: CartItem[], addressId: number, remark: string, directPurchase: boolean = false): Promise<Order> {
    if (this.submitting) { throw new Error('正在提交，请稍候'); }
    if (userId <= 0 || items.length === 0) { throw new Error('请选择需要结算的商品'); }
    this.submitting = true;
    try {
      const existing = await this.byId(userId, id);
      if (existing) { return existing; }
      this.store.beginTransaction();
      try {
        const address = (await new AddressRepository(this.store).list(userId)).find((a) => a.id === addressId);
        if (!address) { throw new Error('请先选择有效的收货地址'); }
        const cart = directPurchase ? [] : await new CartRepository(this.store).list(userId);
        const lines: OrderItem[] = [];
        let total = 0;
        for (const item of items) {
          const product = PRODUCTS.find((p) => p.id === item.product.id);
          const current: CartItem | undefined = directPurchase && product
            ? { product: product, quantity: item.quantity, selected: true }
            : cart.find((c: CartItem) => c.product.id === item.product.id);
          if (!current || !current.selected || current.quantity !== item.quantity || !Number.isInteger(item.quantity) || item.quantity < 1 || item.quantity > 99) {
            throw new Error('购物车内容已变化，请返回后重新结算');
          }
          lines.push({ productId: current.product.id, name: current.product.name, image: current.product.image,
            priceCents: current.product.priceCents, quantity: current.quantity });
          total += current.product.priceCents * current.quantity;
        }
        const snapshot: OrderAddress = { recipient: address.recipient, phone: address.phone, detail: address.detail };
        const order: Order = { id: id, status: 'pending', totalCents: total, address: snapshot,
          remark: remark.trim().substring(0, 200), createdAt: Date.now(), items: lines };
        await this.store.insert('orders', { id: id, user_id: userId, status: order.status, total_cents: total,
          address_json: JSON.stringify(snapshot), remark: order.remark, created_at: order.createdAt });
        for (const line of lines) {
          await this.store.insert('order_items', { order_id: id, product_id: line.productId, name: line.name,
            image: line.image, price_cents: line.priceCents, quantity: line.quantity });
          if (!directPurchase) {
            await this.store.delete(new relationalStore.RdbPredicates('cart_items').equalTo('user_id', userId).equalTo('product_id', line.productId));
          }
        }
        this.store.commit();
        return order;
      } catch (error) { this.store.rollBack(); throw error as Error; }
    } finally { this.submitting = false; }
  }
}
