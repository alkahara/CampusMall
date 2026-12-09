import { common } from '@kit.AbilityKit';
import { openDatabase } from '../data/AppDatabase';
import { BudgetRepository, monthKey } from '../data/BudgetRepository';
import { formatPrice } from '../model/Product';
@Component
export struct BudgetCard {
  @Prop @Watch('load') revision: number = 0;
  userId: number = 0;
  onOpen: () => void = () => {};
  onThink: () => void = () => {};
  @State label: string = '本月剩余';
  @State amount: string = '读取中…';
  aboutToAppear(): void { this.load(); }
  private async load(): Promise<void> {
    try {
      const repo = new BudgetRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
      const now = new Date();
      const budget = await repo.amount(this.userId, monthKey(now));
      const spent = await repo.spend(this.userId, new Date(now.getFullYear(), now.getMonth(), 1).getTime(), new Date(now.getFullYear(), now.getMonth() + 1, 1).getTime());
      this.label = budget > 0 ? (spent > budget ? '本月超支' : '本月剩余') : '本月预算';
      this.amount = budget > 0 ? '¥' + formatPrice(Math.abs(budget - spent)) : '去设置';
    } catch { this.label = '本月预算'; this.amount = '点击重试'; }
  }
  build() {
    Column({ space: 18 }) {
      Text('购物计划').fontSize(17).fontWeight(FontWeight.Bold).fontColor('#2B1A17').width('100%')
      Row({ space: 16 }) {
        Button({ type: ButtonType.Normal }) {
          Column({ space: 7 }) {
            Text(this.label).fontSize(12).fontColor('#6B5E59')
            Text(this.amount).fontSize(22).fontWeight(FontWeight.Bold).fontColor('#C8102E').maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Row({ space: 4 }) {
              Text('预算与分析').fontSize(12).fontColor('#6B5E59')
              Image($rawfile('icons/arrow.svg')).width(12).height(12)
            }
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.id('profile-budget').layoutWeight(1).padding(0).backgroundColor(Color.Transparent).borderRadius(0).onClick(this.onOpen)
        Column().width(1).height(76).backgroundColor('#F3ECE7')
        Button({ type: ButtonType.Normal }) {
          Column({ space: 7 }) {
            Text('留点时间给自己').fontSize(12).fontColor('#6B5E59')
            Text('先想想').fontSize(22).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
            Row({ space: 4 }) {
              Text('查看待考虑清单').fontSize(12).fontColor('#6B5E59')
              Image($rawfile('icons/arrow.svg')).width(12).height(12)
            }
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.id('profile-think-later').layoutWeight(1).padding(0).backgroundColor(Color.Transparent).borderRadius(0).onClick(this.onThink)
      }.width('100%')
    }.padding(18).width('100%').backgroundColor(Color.White).borderRadius(16)
  }
}
