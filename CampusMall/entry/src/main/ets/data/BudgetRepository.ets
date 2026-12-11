import { relationalStore } from '@kit.ArkData';
export interface MonthSpend { label: string; amount: number; }
export interface BudgetSnapshot { budget: number; spent: number; error?: boolean; }
export interface BudgetHistory { months: MonthSpend[]; days: MonthSpend[]; spent: number; previous: number; }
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
    const rows = await this.store.querySql("SELECT COALESCE(SUM(total_cents),0) FROM orders WHERE user_id = ? AND status IN ('paid', 'shipped', 'completed') AND paid_at >= ? AND paid_at < ?", [userId, start, end]);
    try { return rows.goToNextRow() ? rows.getLong(0) : 0; } finally { rows.close(); }
  }
  async history(userId: number, now: Date): Promise<BudgetHistory> {
    const months: MonthSpend[] = [];
    for (let index = 5; index >= 0; index--) {
      months.push({ label: monthKey(new Date(now.getFullYear(), now.getMonth() - index, 1)), amount: 0 });
    }
    const days: MonthSpend[] = [];
    for (let day = 1; day <= now.getDate(); day++) { days.push({ label: String(day), amount: 0 }); }
    const rows = await this.store.querySql(`SELECT paid_at, total_cents FROM orders
      WHERE user_id = ? AND status IN ('paid', 'shipped', 'completed') AND paid_at >= ? AND paid_at < ?`,
      [userId, new Date(now.getFullYear(), now.getMonth() - 5, 1).getTime(), new Date(now.getFullYear(), now.getMonth() + 1, 1).getTime()]);
    try {
      while (rows.goToNextRow()) {
        const date = new Date(rows.getLong(rows.getColumnIndex('paid_at')));
        const amount = rows.getLong(rows.getColumnIndex('total_cents'));
        const index = (date.getFullYear() - now.getFullYear()) * 12 + date.getMonth() - now.getMonth() + 5;
        months[index].amount += amount;
        if (index === 5 && date.getDate() <= now.getDate()) { days[date.getDate() - 1].amount += amount; }
      }
    } finally { rows.close(); }
    let cumulative = 0;
    for (const day of days) { cumulative += day.amount; day.amount = cumulative; }
    return { months: months, days: days, spent: months[5].amount, previous: months[4].amount };
  }
}
export function monthKey(date: Date): string {
  return date.getFullYear() + '-' + String(date.getMonth() + 1).padStart(2, '0');
}
