import { SHOPS, productShop } from './Shops';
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
        result.push({ shopId: rows.getString(rows.getColumnIndex('shop_id')), id: rows.getString(rows.getColumnIndex('id')), status: rows.getString(rows.getColumnIndex('status')),
          carrier: rows.getString(rows.getColumnIndex('carrier')), trackingNumber: rows.getString(rows.getColumnIndex('tracking_number')), shippedAt: rows.getLong(rows.getColumnIndex('shipped_at')), completedAt: rows.getLong(rows.getColumnIndex('completed_at')),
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
    for (const order of result) {
      const unread = await this.store.querySql("SELECT COUNT(*) FROM support_messages m JOIN users u ON u.id = m.sender_id WHERE m.order_id = ? AND u.role = 'merchant' AND m.is_read = 0", [order.id]);
      try { order.unreadSupport = unread.goToNextRow() ? unread.getLong(0) : 0; } finally { unread.close(); }
      if (order.status === 'completed') {
        const pending = await this.store.querySql(`SELECT 1 FROM order_items i WHERE i.order_id = ? AND NOT EXISTS
          (SELECT 1 FROM reviews r WHERE r.order_id = i.order_id AND r.product_id = i.product_id) LIMIT 1`, [order.id]);
        try { order.hasUnreviewed = pending.goToNextRow(); } finally { pending.close(); }
      }
    }
    return result;
  }
  async changeStatus(userId: number, id: string, status: string): Promise<Order> {
    if (status !== 'paid' && status !== 'cancelled' && status !== 'completed') { throw new Error('订单操作无效'); }
    await this.store.update(status === 'completed' ? { status: status, completed_at: Date.now() } : { status: status, paid_at: status === 'paid' ? Date.now() : 0 }, new relationalStore.RdbPredicates('orders')
      .equalTo('user_id', userId).equalTo('id', id).equalTo('status', status === 'completed' ? 'shipped' : 'pending'));
    const order = await this.byId(userId, id);
    if (!order) { throw new Error('订单不存在'); }
    if (order.status !== status) { throw new Error('订单状态已变化，请查看最新状态'); }
    return order;
  }
  async createMany(userId: number, id: string, items: CartItem[], addressId: number, remark: string, directPurchase: boolean = false): Promise<Order[]> {
    if (this.submitting) { throw new Error('正在提交，请稍候'); }
    if (userId <= 0 || items.length === 0) { throw new Error('请选择需要结算的商品'); }
    this.submitting = true;
    try {
      const existing = await this.read(new relationalStore.RdbPredicates('orders').equalTo('user_id', userId).equalTo('checkout_id', id));
      if (existing.length > 0) { return existing; }
      this.store.beginTransaction();
      try {
        const address = (await new AddressRepository(this.store).list(userId)).find(a => a.id === addressId);
        if (!address) { throw new Error('请先选择有效的收货地址'); }
        const cart = directPurchase ? [] : await new CartRepository(this.store).list(userId);
        const validated: CartItem[] = [];
        for (const item of items) {
          const product = PRODUCTS.find(p => p.id === item.product.id);
          const current: CartItem | undefined = directPurchase && product ? { product: product, quantity: item.quantity, selected: true } : cart.find(c => c.product.id === item.product.id);
          if (!current || !current.selected || current.quantity !== item.quantity || !Number.isInteger(item.quantity) || item.quantity < 1 || item.quantity > 99 || validated.some(v => v.product.id === item.product.id)) {
            throw new Error('购物车内容已变化，请返回后重新结算');
          }
          const rows = await this.store.querySql('SELECT p.price_cents, p.stock, p.active, s.active FROM products p JOIN shops s ON s.id = p.shop_id WHERE p.id = ?', [current.product.id]);
          try {
            if (!rows.goToNextRow() || rows.getLong(2) !== 1 || rows.getLong(3) !== 1) { throw new Error('商品已下架或店铺已停用，请刷新后重选'); }
            if (rows.getLong(0) !== item.product.priceCents) { throw new Error('商品价格已变化，请返回购物车刷新后结算'); }
            if (rows.getLong(1) < item.quantity) { throw new Error('商品库存不足，请减少数量'); }
          } finally { rows.close(); }
          await this.store.executeSql('UPDATE products SET stock = stock - ? WHERE id = ?', [item.quantity, current.product.id]);
          validated.push(current);
        }
        const snapshot: OrderAddress = { recipient: address.recipient, phone: address.phone, detail: address.detail };
        const result: Order[] = [];
        for (const shop of SHOPS) {
          const group = validated.filter(item => productShop(item.product).id === shop.id);
          if (group.length === 0) { continue; }
          const lines: OrderItem[] = group.map((item: CartItem): OrderItem => ({ productId: item.product.id, name: item.product.name, image: item.product.image, priceCents: item.product.priceCents, quantity: item.quantity }));
          const order: Order = { id: id + '-' + shop.id, shopId: shop.id, status: 'pending', totalCents: lines.reduce((sum, line) => sum + line.priceCents * line.quantity, 0), address: snapshot, remark: remark.trim().substring(0, 200), createdAt: Date.now(), items: lines };
          await this.store.insert('orders', { id: order.id, user_id: userId, shop_id: shop.id, checkout_id: id, inventory_reserved: 1, status: order.status, total_cents: order.totalCents, address_json: JSON.stringify(snapshot), remark: order.remark, created_at: order.createdAt });
          for (const line of lines) {
            await this.store.insert('order_items', { order_id: order.id, product_id: line.productId, name: line.name, image: line.image, price_cents: line.priceCents, quantity: line.quantity });
            if (!directPurchase) { await this.store.delete(new relationalStore.RdbPredicates('cart_items').equalTo('user_id', userId).equalTo('product_id', line.productId)); }
          }
          result.push(order);
        }
        this.store.commit(); return result;
      } catch (error) { this.store.rollBack(); throw error as Error; }
    } finally { this.submitting = false; }
  }
}
