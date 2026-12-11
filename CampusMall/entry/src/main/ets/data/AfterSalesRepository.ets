import { common } from '@kit.AbilityKit';
import { preferences, relationalStore } from '@kit.ArkData';

export class AfterSalesRepository {
  private store: relationalStore.RdbStore;
  constructor(store: relationalStore.RdbStore) { this.store = store; }
  async list(userId: number): Promise<Record<string, string>> {
    const rows = await this.store.querySql('SELECT order_id, reason FROM after_sales WHERE user_id = ?', [userId]);
    const notes: Record<string, string> = {};
    try {
      while (rows.goToNextRow()) {
        notes[rows.getString(rows.getColumnIndex('order_id'))] = rows.getString(rows.getColumnIndex('reason'));
      }
    } finally { rows.close(); }
    return notes;
  }
  async submit(userId: number, orderId: string, reason: string): Promise<void> {
    const text = reason.trim();
    if (userId <= 0 || text.length < 5 || text.length > 230) { throw new Error('请填写有效的售后申请'); }
    const rows = await this.store.querySql("SELECT id FROM orders WHERE id = ? AND user_id = ? AND status = 'paid'", [orderId, userId]);
    try { if (!rows.goToNextRow()) { throw new Error('仅能申请本人已支付订单的售后'); } }
    finally { rows.close(); }
    // Legacy callers submit a pending refund; the commerce repository handles review decisions.
    await this.store.executeSql('INSERT OR IGNORE INTO after_sales(order_id, user_id, reason, created_at) VALUES (?, ?, ?, ?)',
      [orderId, userId, text, Date.now()]);
  }
}

export async function migrateLegacyAfterSales(store: relationalStore.RdbStore, context: common.UIAbilityContext): Promise<void> {
  const legacy = await preferences.getPreferences(context, 'campusmall_after_sales');
  const rows = await store.querySql('SELECT id FROM users');
  const userIds: number[] = [];
  try { while (rows.goToNextRow()) { userIds.push(rows.getLong(0)); } }
  finally { rows.close(); }
  for (const userId of userIds) {
    const saved = await legacy.get('user_' + userId, '{}') as string;
    const notes = JSON.parse(saved) as Record<string, string>;
    for (const orderId of Object.keys(notes)) {
      if (typeof notes[orderId] !== 'string' || !notes[orderId].trim()) { continue; }
      await store.executeSql(`INSERT OR IGNORE INTO after_sales(order_id, user_id, reason, created_at)
        SELECT id, user_id, ?, ? FROM orders WHERE id = ? AND user_id = ? AND status = 'paid'`,
        [notes[orderId], Date.now(), orderId, userId]);
    }
  }
}
