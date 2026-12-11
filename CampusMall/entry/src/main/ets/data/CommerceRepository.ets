import { relationalStore } from '@kit.ArkData';
import { authService } from '../service/AuthService';
import { OrderRepository } from './OrderRepository';
export interface MerchantOrder { id: string; userId: number; status: string; totalCents: number; recipient: string; address: string; items: string; refundStatus: string; reason: string; response: string; unread: number; lastMessage: string; carrier: string; trackingNumber: string; }
export interface SupportMessage { id: number; senderId: number; body: string; createdAt: number; }
export interface RefundInfo { status: string; reason: string; response: string; }
export class CommerceRepository {
  private store: relationalStore.RdbStore;
  constructor(store: relationalStore.RdbStore) { this.store = store; }
  private async merchant(): Promise<string> {
    const id = authService.user?.id || 0;
    const rows = await this.store.querySql("SELECT shop_id FROM users WHERE id = ? AND role = 'merchant'", [id]);
    try { if (!rows.goToNextRow()) { throw new Error('仅商家可以执行此操作'); } const shopId = rows.getString(0); if (!shopId) { throw new Error('商家尚未关联店铺'); } return shopId; } finally { rows.close(); }
  }
  private async access(orderId: string): Promise<number> {
    const user = authService.user;
    if (!user) { throw new Error('请先登录'); }
    const shopId = user.role === 'merchant' ? await this.merchant() : '';
    const rows = await this.store.querySql('SELECT user_id, shop_id FROM orders WHERE id = ?', [orderId]);
    try {
      if (!rows.goToNextRow()) { throw new Error('订单不存在'); }
      if (rows.getLong(0) !== user.id && user.role !== 'merchant') { throw new Error('无权访问此订单'); }
      if (user.role === 'merchant' && rows.getString(1) !== shopId) { throw new Error('无权处理其他店铺的订单'); }
      return user.id;
    } finally { rows.close(); }
  }
  async orders(): Promise<MerchantOrder[]> {
    const shopId = await this.merchant();
    const rows = await this.store.querySql(`SELECT o.*, a.status AS refund_status, a.reason AS refund_reason, a.response AS refund_response, (SELECT body FROM support_messages last WHERE last.order_id = o.id ORDER BY id DESC LIMIT 1) AS last_message,
      (SELECT COUNT(*) FROM support_messages m WHERE m.order_id = o.id AND m.sender_id = o.user_id AND m.is_read = 0) AS unread
      FROM orders o LEFT JOIN after_sales a ON a.order_id = o.id WHERE o.shop_id = ? ORDER BY o.created_at DESC`, [shopId]);
    const result: MerchantOrder[] = [];
    try {
      while (rows.goToNextRow()) {
        const address = JSON.parse(rows.getString(rows.getColumnIndex('address_json'))) as Record<string, string>;
        result.push({ id: rows.getString(rows.getColumnIndex('id')), userId: rows.getLong(rows.getColumnIndex('user_id')),
          status: rows.getString(rows.getColumnIndex('status')), totalCents: rows.getLong(rows.getColumnIndex('total_cents')),
          carrier: rows.getString(rows.getColumnIndex('carrier')), trackingNumber: rows.getString(rows.getColumnIndex('tracking_number')),
          recipient: address['recipient'] + ' ' + address['phone'], address: address['detail'], items: '',
          refundStatus: rows.isColumnNull(rows.getColumnIndex('refund_status')) ? '' : rows.getString(rows.getColumnIndex('refund_status')),
          reason: rows.isColumnNull(rows.getColumnIndex('refund_reason')) ? '' : rows.getString(rows.getColumnIndex('refund_reason')),
          response: rows.isColumnNull(rows.getColumnIndex('refund_response')) ? '' : rows.getString(rows.getColumnIndex('refund_response')),
          lastMessage: rows.isColumnNull(rows.getColumnIndex('last_message')) ? '' : rows.getString(rows.getColumnIndex('last_message')),
          unread: rows.getLong(rows.getColumnIndex('unread')) });
      }
    } finally { rows.close(); }
    for (const order of result) {
      const full = await new OrderRepository(this.store).byId(order.userId, order.id);
      order.items = full?.items.map(item => item.name + ' × ' + item.quantity).join('；') || '';
    }
    return result;
  }
  async ship(orderId: string, carrier: string, tracking: string): Promise<void> {
    await this.merchant(); await this.access(orderId);
    if (!carrier.trim() || carrier.trim().length > 30 || !/^[A-Za-z0-9-]{5,40}$/.test(tracking.trim())) { throw new Error('请填写承运公司和5～40位字母、数字或横线组成的单号'); }
    await this.store.executeSql(`UPDATE orders SET status = 'shipped', carrier = ?, tracking_number = ?, shipped_at = ?
      WHERE id = ? AND status = 'paid' AND NOT EXISTS (SELECT 1 FROM after_sales a WHERE a.order_id = orders.id AND a.status = 'pending')`, [carrier.trim(), tracking.trim(), Date.now(), orderId]);
    const rows = await this.store.querySql("SELECT id FROM orders WHERE id = ? AND status = 'shipped' AND carrier = ? AND tracking_number = ?", [orderId, carrier.trim(), tracking.trim()]);
    try { if (!rows.goToNextRow()) { throw new Error('订单状态已变化或有待处理退款，请刷新'); } } finally { rows.close(); }
  }
  async refund(orderId: string): Promise<RefundInfo> {
    await this.access(orderId);
    const rows = await this.store.querySql('SELECT status, reason, response FROM after_sales WHERE order_id = ?', [orderId]);
    try { return rows.goToNextRow() ? { status: rows.getString(0), reason: rows.getString(1), response: rows.getString(2) } : { status: '', reason: '', response: '' }; } finally { rows.close(); }
  }
  async requestRefund(orderId: string, reason: string): Promise<void> {
    const userId = await this.access(orderId);
    if (reason.trim().length < 5 || reason.trim().length > 200) { throw new Error('请填写5～200字退款原因'); }
    await this.store.executeSql(`INSERT INTO after_sales(order_id, user_id, reason, created_at, status, response, handled_at)
      SELECT id, user_id, ?, ?, 'pending', '', 0 FROM orders WHERE id = ? AND user_id = ? AND status = 'paid'
      ON CONFLICT(order_id) DO UPDATE SET reason = excluded.reason, created_at = excluded.created_at, status = 'pending', response = '', handled_at = 0 WHERE after_sales.status = 'rejected'`, [reason.trim(), Date.now(), orderId, userId]);
    const info = await this.refund(orderId);
    if (info.status !== 'pending') { throw new Error('当前订单不能申请退款'); }
  }
  async resolve(orderId: string, approved: boolean, response: string): Promise<void> {
    await this.merchant(); await this.access(orderId);
    if (!approved && !response.trim()) { throw new Error('拒绝时请填写原因'); }
    this.store.beginTransaction();
    try {
      const rows = await this.store.querySql("SELECT o.id FROM orders o JOIN after_sales a ON a.order_id = o.id WHERE o.id = ? AND o.status = 'paid' AND a.status = 'pending'", [orderId]);
      try { if (!rows.goToNextRow()) { throw new Error('申请状态已变化，请刷新'); } } finally { rows.close(); }
      await this.store.executeSql('UPDATE after_sales SET status = ?, response = ?, handled_at = ? WHERE order_id = ?', [approved ? 'approved' : 'rejected', response.trim(), Date.now(), orderId]);
      if (approved) { await this.store.executeSql("UPDATE orders SET status = 'refunded' WHERE id = ? AND status = 'paid'", [orderId]); }
      this.store.commit();
    } catch (error) { this.store.rollBack(); throw error as Error; }
  }
  async messages(orderId: string): Promise<SupportMessage[]> {
    const userId = await this.access(orderId);
    await this.store.executeSql('UPDATE support_messages SET is_read = 1 WHERE order_id = ? AND sender_id != ?', [orderId, userId]);
    const rows = await this.store.querySql('SELECT id, sender_id, body, created_at FROM support_messages WHERE order_id = ? ORDER BY id', [orderId]);
    const result: SupportMessage[] = [];
    try { while (rows.goToNextRow()) { result.push({ id: rows.getLong(0), senderId: rows.getLong(1), body: rows.getString(2), createdAt: rows.getLong(3) }); } } finally { rows.close(); }
    return result;
  }
  async send(orderId: string, body: string): Promise<void> {
    const userId = await this.access(orderId);
    if (!body.trim() || body.trim().length > 500) { throw new Error('请输入1～500字消息'); }
    await this.store.insert('support_messages', { order_id: orderId, sender_id: userId, body: body.trim(), created_at: Date.now(), is_read: 0 });
  }
}
