import { relationalStore } from '@kit.ArkData';
export interface MonthSpend { label: string; amount: number; }
export class BudgetRepository {
  private store: relationalStore.RdbStore;
  constructor(store: relationalStore.RdbStore) { this.store = store; }
  async amount(userId: number, month: string): Promise<number> {
    const rows = await this.store.querySql('SELECT amount FROM budgets WHERE user_id = ? AND month <= ? ORDER BY month DESC LIMIT 1', [userId, month]);
    try { return rows.goToNextRow() ? rows.getLong(0) : 0; } finally { rows.close(); }
  }
  async save(userId: number, month: string, amount: number): Promise<void> {
    if (!Number.isSafeInteger(amount) || amount <= 0 || amount > 9999999900) { throw new Error('请输入有效预算，最多99999999元'); }
    await this.store.executeSql('INSERT OR REPLACE INTO budgets(user_id, month, amount) VALUES (?, ?, ?)', [userId, month, amount]);
  }
  async spend(userId: number, start: number, end: number): Promise<number> {
    const rows = await this.store.querySql("SELECT COALESCE(SUM(total_cents),0) FROM orders WHERE user_id = ? AND status = 'paid' AND paid_at >= ? AND paid_at < ?", [userId, start, end]);
    try { return rows.goToNextRow() ? rows.getLong(0) : 0; } finally { rows.close(); }
  }
}
export function monthKey(date: Date): string {
  return date.getFullYear() + '-' + String(date.getMonth() + 1).padStart(2, '0');
}
