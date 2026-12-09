import { common } from '@kit.AbilityKit';
import { openDatabase } from '../data/AppDatabase';
import { BudgetRepository, monthKey } from '../data/BudgetRepository';
import { formatPrice } from '../model/Product';
@Component
export struct BudgetCard {
  @Prop @Watch('load') revision: number = 0;
  userId: number = 0;
  onOpen: () => void = () => {};
  @State label: string = '设置预算，查看消费分析';
  aboutToAppear(): void { this.load(); }
  private async load(): Promise<void> {
    try {
      const repo = new BudgetRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
      const now = new Date();
      const budget = await repo.amount(this.userId, monthKey(now));
      const spent = await repo.spend(this.userId, new Date(now.getFullYear(), now.getMonth(), 1).getTime(), new Date(now.getFullYear(), now.getMonth() + 1, 1).getTime());
      this.label = budget > 0 ? (spent > budget ? '已超预算 ¥' : '剩余可用 ¥') + formatPrice(Math.abs(budget - spent)) : '尚未设置 · 点击设置月预算';
    } catch { this.label = '点击查看或重新读取预算'; }
  }
  build() {
    Button({ type: ButtonType.Normal }) {
      Column({ space: 8 }) {
        Text('本月购物预算').fontSize(15).fontColor('#2B1A17')
        Text(this.label).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#C8102E')
        Text('查看消费分析 →').fontSize(12).fontColor('#6B5E59')
      }.width('100%').alignItems(HorizontalAlign.Start).padding(18)
    }.width('100%').backgroundColor('#F9EBED').borderRadius(16).onClick(this.onOpen)
  }
}
