import { relationalStore } from '@kit.ArkData';
import { CartItem } from '../model/CartItem';
import { PRODUCTS } from './Catalog';

export class CartRepository {
  private store: relationalStore.RdbStore;
  constructor(store: relationalStore.RdbStore) { this.store = store; }
  private predicate(userId: number, productId?: string): relationalStore.RdbPredicates {
    if (userId <= 0) { throw new Error('请先登录'); }
    const result = new relationalStore.RdbPredicates('cart_items').equalTo('user_id', userId);
    return productId === undefined ? result : result.equalTo('product_id', productId);
  }
  async list(userId: number): Promise<CartItem[]> {
    const rows = await this.store.query(this.predicate(userId));
    const items: CartItem[] = [];
    try {
      while (rows.goToNextRow()) {
        const productId = rows.getString(rows.getColumnIndex('product_id'));
        const product = PRODUCTS.find((item) => item.id === productId);
        if (product) {
          items.push({ product: product, quantity: rows.getLong(rows.getColumnIndex('quantity')),
            selected: rows.getLong(rows.getColumnIndex('selected')) === 1 });
        }
      }
    } finally { rows.close(); }
    return items;
  }
  async add(userId: number, productId: string, quantity: number): Promise<void> {
    this.predicate(userId, productId);
    if (!Number.isInteger(quantity) || quantity < 1 || quantity > 99) { throw new Error('数量需为1—99件'); }
    const current = (await this.list(userId)).find((item: CartItem) => item.product.id === productId);
    if (current && current.quantity + quantity > 99) { throw new Error('该商品购物车数量最多99件，请减少添加数量'); }
    await this.store.executeSql(`INSERT INTO cart_items(user_id, product_id, quantity, selected) VALUES (?, ?, ?, 1)
      ON CONFLICT(user_id, product_id) DO UPDATE SET quantity = quantity + excluded.quantity, selected = 1`,
      [userId, productId, quantity]);
  }
  async quantity(userId: number, productId: string, quantity: number): Promise<void> {
    if (!Number.isInteger(quantity) || quantity < 1 || quantity > 99) { throw new Error('数量需为1—99件'); }
    await this.store.update({ quantity: quantity }, this.predicate(userId, productId));
  }
  async select(userId: number, selected: boolean, productId?: string): Promise<void> {
    await this.store.update({ selected: selected ? 1 : 0 }, this.predicate(userId, productId));
  }
  async removeSelected(userId: number, productIds: string[]): Promise<void> {
    if (productIds.length === 0) { return; }
    await this.store.delete(this.predicate(userId).in('product_id', productIds));
  }
  async remove(userId: number, productId: string): Promise<void> {
    await this.store.delete(this.predicate(userId, productId));
  }
}
