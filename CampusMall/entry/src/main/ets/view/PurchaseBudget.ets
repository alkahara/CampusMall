import { common } from '@kit.AbilityKit';
import { openDatabase } from '../data/AppDatabase';
import { BudgetRepository, BudgetSnapshot, monthKey } from '../data/BudgetRepository';
import { formatPrice } from '../model/Product';
@Component
export struct PurchaseBudget {
  @Prop userId: number = 0;
  @Prop embedded: boolean = false;
  @Prop amount: number = 0;
  @Prop @Watch('load') revision: number = 0;
  @Prop @Watch('applySnapshot') snapshot?: BudgetSnapshot = undefined;
  @State budget: number = 0;
  @State spent: number = 0;
  @State ready: boolean = false;
  @State error: boolean = false;
  aboutToAppear(): void { this.load(); }
  private applySnapshot(): void {
    if (this.snapshot) { this.budget = this.snapshot.budget; this.spent = this.snapshot.spent; this.ready = true; this.error = this.snapshot.error || false; }
  }
  private async load(): Promise<void> {
    if (this.snapshot) { this.applySnapshot(); return; }
    if (this.userId <= 0) { this.ready = true; return; }
    try {
      const repo = new BudgetRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
      const now = new Date();
      this.budget = await repo.amount(this.userId, monthKey(now));
      this.spent = await repo.spend(this.userId, new Date(now.getFullYear(), now.getMonth(), 1).getTime(), new Date(now.getFullYear(), now.getMonth()+1, 1).getTime());
      this.ready = true;
    } catch { this.error = true; }
  }
  build() {
    Column({ space: 12 }) {
      if (this.userId <= 0) {
        Text('登录并设置月预算，查看购买后的剩余额度').fontSize(12).fontColor('#6B5E59')
      } else if (this.error) {
        Text('预算暂时无法读取，请稍后重试').fontSize(12).fontColor('#6B5E59')
      } else if (!this.ready) {
        Text('正在读取预算…').fontSize(12).fontColor('#6B5E59')
      } else if (this.budget <= 0) {
        Text('尚未设置月预算，可在“我的 → 本月购物预算”设置').fontSize(12).fontColor('#6B5E59')
      } else {
        Row() {
          Text(this.budget >= this.spent ? '本月剩余' : '当前已超支').fontSize(13).fontColor('#6B5E59')
          Blank()
          Text('¥' + formatPrice(Math.abs(this.budget - this.spent))).fontSize(15).fontWeight(FontWeight.Medium).fontColor('#2B1A17')
        }.width('100%')
        Row() {
          Text(this.spent + this.amount > this.budget ? '购买后超出预算' : '购买后剩余').fontSize(13).fontColor('#6B5E59')
          Blank()
          Text('¥' + formatPrice(Math.abs(this.budget-this.spent-this.amount)))
            .fontSize(20).fontWeight(FontWeight.Bold).fontColor(this.spent+this.amount > this.budget ? '#C8102E' : '#27805B')
        }.width('100%')
      }
    }.width('100%').alignItems(HorizontalAlign.Start).padding(this.embedded ? 0 : 12).backgroundColor(this.embedded ? Color.Transparent : '#F9EBED').borderRadius(12)
  }
}
