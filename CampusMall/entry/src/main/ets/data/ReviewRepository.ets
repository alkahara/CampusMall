import { relationalStore } from '@kit.ArkData';
import { Review } from '../model/Review';

export class ReviewRepository {
  private store: relationalStore.RdbStore;
  constructor(store: relationalStore.RdbStore) { this.store = store; }
  async list(productId: string): Promise<Review[]> {
    const rows = await this.store.querySql(`SELECT r.order_id, r.user_id, u.nickname, r.rating, r.content, r.created_at
      FROM reviews r JOIN users u ON u.id = r.user_id WHERE r.product_id = ? ORDER BY r.created_at DESC`, [productId]);
    const result: Review[] = [];
    try {
      while (rows.goToNextRow()) {
        result.push({ orderId: rows.getString(rows.getColumnIndex('order_id')), userId: rows.getLong(rows.getColumnIndex('user_id')),
          nickname: rows.getString(rows.getColumnIndex('nickname')), rating: rows.getLong(rows.getColumnIndex('rating')),
          content: rows.getString(rows.getColumnIndex('content')), createdAt: rows.getLong(rows.getColumnIndex('created_at')) });
      }
    } finally { rows.close(); }
    return result;
  }
  async canReview(userId: number, orderId: string, productId: string): Promise<boolean> {
    if (userId <= 0 || !orderId) { return false; }
    const rows = await this.store.querySql(`SELECT o.id FROM orders o JOIN order_items i ON i.order_id = o.id
      WHERE o.user_id = ? AND o.id = ? AND o.status = 'paid' AND i.product_id = ?
      AND NOT EXISTS (SELECT 1 FROM after_sales a WHERE a.order_id = o.id) LIMIT 1`, [userId, orderId, productId]);
    try { return rows.goToNextRow(); } finally { rows.close(); }
  }
  async add(userId: number, orderId: string, productId: string, rating: number, content: string): Promise<void> {
    if (!Number.isInteger(rating) || rating < 1 || rating > 5) { throw new Error('请选择1～5星评分'); }
    const text = content.trim();
    if (!text || text.length > 300) { throw new Error('请填写1～300字评价'); }
    if (!(await this.canReview(userId, orderId, productId))) { throw new Error('仅本人已支付且未申请退款的订单可以评价'); }
    if ((await this.list(productId)).some((review: Review) => review.orderId === orderId)) {
      throw new Error('你已经评价过这笔订单中的商品');
    }
    await this.store.insert('reviews', { order_id: orderId, user_id: userId, product_id: productId,
      rating: rating, content: text, created_at: Date.now() });
  }
}
