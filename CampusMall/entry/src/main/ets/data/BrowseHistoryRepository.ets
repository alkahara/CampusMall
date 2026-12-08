import { relationalStore } from '@kit.ArkData';
import { PRODUCTS } from './Catalog';
import { Product } from '../model/Product';
import { SavedProduct } from '../model/SavedProduct';

export class BrowseHistoryRepository {
  private store: relationalStore.RdbStore;
  constructor(store: relationalStore.RdbStore) { this.store = store; }
  async list(userId: number): Promise<SavedProduct[]> {
    const rows = await this.store.query(new relationalStore.RdbPredicates('browse_history').equalTo('user_id', userId)
      .orderByDesc('viewed_at').orderByAsc('product_id'));
    const result: SavedProduct[] = [];
    try {
      while (rows.goToNextRow()) {
        const id = rows.getString(rows.getColumnIndex('product_id'));
        const product = PRODUCTS.find((item: Product) => item.id === id);
        if (product) { result.push({ product: product, time: rows.getLong(rows.getColumnIndex('viewed_at')) }); }
      }
    } finally { rows.close(); }
    return result;
  }
  async record(userId: number, productId: string): Promise<void> {
    if (userId <= 0) { return; }
    this.store.beginTransaction();
    try {
      await this.store.executeSql('INSERT OR REPLACE INTO browse_history (user_id, product_id, viewed_at) VALUES (?, ?, ?)',
        [userId, productId, Date.now()]);
      await this.store.executeSql(`DELETE FROM browse_history WHERE user_id = ? AND product_id NOT IN
        (SELECT product_id FROM browse_history WHERE user_id = ? ORDER BY viewed_at DESC, product_id ASC LIMIT 30)`, [userId, userId]);
      this.store.commit();
    } catch (error) { this.store.rollBack(); throw error as Error; }
  }
  async clear(userId: number): Promise<void> {
    await this.store.delete(new relationalStore.RdbPredicates('browse_history').equalTo('user_id', userId));
  }
}
