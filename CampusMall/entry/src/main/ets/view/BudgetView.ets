import { common } from '@kit.AbilityKit';
import { openDatabase } from '../data/AppDatabase';
import { BudgetRepository, MonthSpend, monthKey } from '../data/BudgetRepository';
import { formatPrice } from '../model/Product';
@Component
export struct BudgetView {
  userId: number = 0;
  private repo?: BudgetRepository;
  @State budget: number = 0;
  @State spent: number = 0;
  @State previous: number = 0;
  @State input: string = '';
  @State months: MonthSpend[] = [];
  @State days: MonthSpend[] = [];
  @State expanded: boolean = false;
  @State busy: boolean = false;
  @State error: string = '';
  aboutToAppear(): void { this.load(); }
  private async load(): Promise<void> {
    this.busy = true; this.error = '';
    try {
      this.repo = new BudgetRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
      const now = new Date();
      this.budget = await this.repo.amount(this.userId, monthKey(now));
      this.input = this.budget > 0 ? formatPrice(this.budget) : '';
      const months: MonthSpend[] = [];
      for (let i = 5; i >= 0; i--) {
        const date = new Date(now.getFullYear(), now.getMonth() - i, 1);
        months.push({ label: monthKey(date), amount: await this.repo.spend(this.userId, date.getTime(), new Date(date.getFullYear(), date.getMonth() + 1, 1).getTime()) });
      }
      this.months = months; this.spent = months[5].amount; this.previous = months[4].amount;
      const days: MonthSpend[] = [];
      const start = new Date(now.getFullYear(), now.getMonth(), 1).getTime();
      for (let day = 1; day <= now.getDate(); day++) {
        days.push({ label: String(day), amount: await this.repo.spend(this.userId, start, new Date(now.getFullYear(), now.getMonth(), day + 1).getTime()) });
      }
      this.days = days;
    } catch { this.error = '预算读取失败，请重试'; }
    finally { this.busy = false; }
  }
  private async save(): Promise<void> {
    if (!this.repo || this.busy) { return; }
    if (!/^\d+(\.\d{1,2})?$/.test(this.input.trim())) { this.error = '请输入金额，最多两位小数'; return; }
    this.busy = true;
    try { await this.repo.save(this.userId, monthKey(new Date()), Math.round(Number(this.input) * 100)); await this.load(); }
    catch (error) { this.error = (error as Error).message; }
    finally { this.busy = false; }
  }
  @Builder
  charts() {
    Text('近6个月支出 · 点击柱形查看金额').fontSize(16).fontColor('#2B1A17')
    Row({ space: 8 }) {
      ForEach(this.months, (month: MonthSpend) => {
        Column({ space: 8 }) {
          Text(formatPrice(month.amount)).fontSize(10).fontColor('#6B5E59')
          Column().width(26).height(Math.max(3, month.amount / Math.max(1, ...this.months.map((m: MonthSpend) => m.amount)) * (this.expanded ? 220 : 110)))
            .backgroundColor('#C8102E').borderRadius(4)
          Text(month.label.slice(5) + '月').fontSize(11).fontColor('#6B5E59')
        }.layoutWeight(1).onClick(() => { this.getUIContext().getPromptAction().showToast({ message: month.label + ' 支出 ¥' + formatPrice(month.amount) }); })
      }, (month: MonthSpend) => month.label)
    }.height(this.expanded ? 280 : 170).alignItems(VerticalAlign.Bottom).width('100%')
    Text('本月累计支出趋势').fontSize(16).fontColor('#2B1A17')
    if (this.budget > 0) { Text('预算参考线 ¥' + formatPrice(this.budget)).fontSize(11).fontColor('#6B5E59') }

    Stack({ alignContent: Alignment.TopStart }) {
      if (this.budget > 0) {
        Line().startPoint([0, (this.expanded ? 220 : 130) - this.budget / Math.max(1, this.budget, this.spent) * (this.expanded ? 210 : 120)])
          .endPoint([280, (this.expanded ? 220 : 130) - this.budget / Math.max(1, this.budget, this.spent) * (this.expanded ? 210 : 120)])
          .width(300).height(this.expanded ? 240 : 150).stroke('#8A7470').strokeWidth(1).strokeDashArray([4, 4])
      }
      Polyline().points(this.days.map((day: MonthSpend, index: number) => [index * (280 / Math.max(1, this.days.length - 1)), (this.expanded ? 220 : 130) - day.amount / Math.max(1, this.budget, this.spent) * (this.expanded ? 210 : 120)]))
        .width(300).height(this.expanded ? 240 : 150).stroke('#C8102E').strokeWidth(2).fill(Color.Transparent)
    }.width(300).height(this.expanded ? 240 : 150)
    Row() {
      Text('1日').fontSize(11).fontColor('#6B5E59')
      Blank()
      Text('今日').fontSize(11).fontColor('#6B5E59')
    }.width(280)
    if (this.spent === 0) { Text('本月暂无已支付消费').fontSize(12).fontColor('#6B5E59') }
    Text('1日 → 今日 · 累计 ¥' + formatPrice(this.spent) + (this.budget > 0 ? ' / 预算 ¥' + formatPrice(this.budget) : ''))
      .fontSize(12).fontColor('#6B5E59')
  }
  build() {
    Scroll() {
      Column({ space: 18 }) {
        Text(monthKey(new Date()) + ' 月度购物预算').fontSize(22).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
        TextInput({ text: this.input, placeholder: '设置本月预算（元）' }).onChange((value: string) => { this.input = value; }).enabled(!this.busy)
        Button('保存预算').backgroundColor('#C8102E').enabled(!this.busy).onClick(() => { this.save(); })
        Text('已消费 ¥' + formatPrice(this.spent)).fontSize(20).fontColor('#2B1A17')
        Text(this.budget > 0 ? (this.spent > this.budget ? '已超预算 ¥' : '剩余可用 ¥') + formatPrice(Math.abs(this.budget - this.spent)) : '尚未设置预算')
          .fontSize(24).fontWeight(FontWeight.Bold).fontColor('#C8102E')
        if (this.budget > 0) { Progress({ value: Math.min(100, this.spent / this.budget * 100), total: 100 }).color('#C8102E').width('100%') }
        if (this.previous > 0) {
          Text() {
            Span('本月累计比上月整月' + (this.spent <= this.previous ? '少花 ' : '多花 ')).fontColor('#6B5E59')
            Span('¥' + formatPrice(Math.abs(this.previous - this.spent))).fontSize(16)
              .fontColor(this.spent < this.previous ? '#27805B' : (this.spent > this.previous ? '#C8102E' : '#6B5E59'))
              .fontWeight(FontWeight.Bold)
          }.fontSize(14)
        } else {
          Text('暂无上月对比数据').fontSize(14).fontColor('#6B5E59')
        }
        Button(this.expanded ? '收起图表' : '放大图表').backgroundColor('#F9EBED').fontColor('#C8102E').onClick(() => { this.expanded = !this.expanded; })
        this.charts()
        Text('仅统计本应用内的模拟消费。新月份沿用最近预算，余额不结转。旧订单缺少付款时间，不计入图表。').fontSize(12).fontColor('#6B5E59')
        if (this.error) { Text(this.error).fontColor('#C8102E'); Button('重试').onClick(() => { this.load(); }) }
      }.padding(20).width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
