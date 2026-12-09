import { relationalStore } from '@kit.ArkData';
import { Review } from '../model/Review';

export class ReviewRepository {
  private store: relationalStore.RdbStore;
  constructor(store: relationalStore.RdbStore) { this.store = store; }
  async list(productId: string): Promise<Review[]> {
    const rows = await this.store.querySql(`SELECT r.user_id, u.nickname, r.rating, r.content, r.created_at
      FROM reviews r JOIN users u ON u.id = r.user_id WHERE r.product_id = ? ORDER BY r.created_at DESC`, [productId]);
    const result: Review[] = [];
    try {
      while (rows.goToNextRow()) {
        result.push({ userId: rows.getLong(rows.getColumnIndex('user_id')),
          nickname: rows.getString(rows.getColumnIndex('nickname')), rating: rows.getLong(rows.getColumnIndex('rating')),
          content: rows.getString(rows.getColumnIndex('content')), createdAt: rows.getLong(rows.getColumnIndex('created_at')) });
      }
    } finally { rows.close(); }
    return result;
  }
  async canReview(userId: number, productId: string): Promise<boolean> {
    if (userId <= 0) { return false; }
    const rows = await this.store.querySql(`SELECT o.id FROM orders o JOIN order_items i ON i.order_id = o.id
      WHERE o.user_id = ? AND o.status = 'paid' AND i.product_id = ? LIMIT 1`, [userId, productId]);
    try { return rows.goToNextRow(); } finally { rows.close(); }
  }
  async add(userId: number, productId: string, rating: number, content: string): Promise<void> {
    if (!Number.isInteger(rating) || rating < 1 || rating > 5) { throw new Error('请选择1～5星评分'); }
    const text = content.trim();
    if (!text || text.length > 300) { throw new Error('请填写1～300字评价'); }
    if (!(await this.canReview(userId, productId))) { throw new Error('购买并完成模拟支付后才能评价'); }
    if ((await this.list(productId)).some((review: Review) => review.userId === userId)) {
      throw new Error('你已经评价过这件商品');
    }
    await this.store.insert('reviews', { user_id: userId, product_id: productId,
      rating: rating, content: text, created_at: Date.now() });
  }
}
