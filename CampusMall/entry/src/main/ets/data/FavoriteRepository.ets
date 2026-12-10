import { relationalStore } from '@kit.ArkData';
import { PRODUCTS } from './Catalog';
import { Product } from '../model/Product';
import { SavedProduct } from '../model/SavedProduct';

export class FavoriteRepository {
  private store: relationalStore.RdbStore;
  constructor(store: relationalStore.RdbStore) { this.store = store; }
  async contains(userId: number, productId: string): Promise<boolean> {
    const rows = await this.store.querySql('SELECT 1 FROM favorites WHERE user_id = ? AND product_id = ? LIMIT 1', [userId, productId]);
    try { return rows.goToNextRow(); } finally { rows.close(); }
  }
  async list(userId: number): Promise<SavedProduct[]> {
    const rows = await this.store.query(new relationalStore.RdbPredicates('favorites').equalTo('user_id', userId)
      .orderByDesc('saved_at').orderByAsc('product_id'));
    const result: SavedProduct[] = [];
    try {
      while (rows.goToNextRow()) {
        const id = rows.getString(rows.getColumnIndex('product_id'));
        const product = PRODUCTS.find((item: Product) => item.id === id);
        if (product) { result.push({ product: product, time: rows.getLong(rows.getColumnIndex('saved_at')) }); }
      }
    } finally { rows.close(); }
    return result;
  }
  async set(userId: number, productId: string, selected: boolean): Promise<void> {
    if (userId <= 0) { throw new Error('请先登录'); }
    if (selected) {
      await this.store.executeSql('INSERT OR IGNORE INTO favorites (user_id, product_id, saved_at) VALUES (?, ?, ?)',
        [userId, productId, Date.now()]);
    } else {
      await this.store.delete(new relationalStore.RdbPredicates('favorites').equalTo('user_id', userId).equalTo('product_id', productId));
    }
  }
}
