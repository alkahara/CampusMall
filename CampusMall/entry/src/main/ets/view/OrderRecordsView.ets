import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { openDatabase } from '../data/AppDatabase';
import { OrderRepository } from '../data/OrderRepository';
import { Order, OrderItem, orderStatus, orderStatusColor } from '../model/Order';
import { formatPrice } from '../model/Product';

@Component
export struct OrderRecordsView {
  userId: number = 0;
  initialOrderId: string = '';
  initialFilter: string = 'all';
  private repository?: OrderRepository;
  @State orders: Order[] = [];
  @State selected?: Order = undefined;
  @State paying: boolean = false;
  @State filter: string = 'all';
  @State loading: boolean = true;
  @State busy: boolean = false;
  @State error: string = '';
  @State serviceReason: string = '';
  @State serviceNotes: string = '{}';
  private serviceStore?: preferences.Preferences;
  aboutToAppear(): void { this.filter = this.initialFilter; this.load(); }
  private async load(): Promise<void> {
    this.loading = true; this.error = '';
    try {
      this.repository = new OrderRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
      this.orders = await this.repository.list(this.userId);
      this.serviceStore = await preferences.getPreferences(this.getUIContext().getHostContext() as common.UIAbilityContext, 'campusmall_after_sales');
      this.serviceNotes = await this.serviceStore.get('user_' + this.userId, '{}') as string;
      if (this.selected) { this.selected = this.orders.find((o: Order) => o.id === this.selected?.id); }
      else if (this.initialOrderId) { this.selected = this.orders.find((o: Order) => o.id === this.initialOrderId); }
    } catch { this.error = '订单读取失败，请重试'; }
    finally { this.loading = false; }
  }
  private async change(status: string): Promise<void> {
    if (this.busy || !this.repository || !this.selected) { return; }
    this.busy = true; this.error = '';
    try {
      const updated = await this.repository.changeStatus(this.userId, this.selected.id, status);
      this.orders = this.orders.map((o: Order) => o.id === updated.id ? updated : o);
      this.selected = updated; this.paying = false;
    } catch (error) { this.error = (error as Error).message || '操作失败，请重试'; }
    finally { this.busy = false; }
  }
  private serviceNote(id: string): string {
    const notes = JSON.parse(this.serviceNotes) as Record<string, string>;
    return notes[id] || '';
  }
  private async submitService(): Promise<void> {
    if (this.busy || !this.selected || this.selected.status !== 'paid' || !this.serviceStore || this.serviceReason.trim().length < 5) { return; }
    this.busy = true; this.error = '';
    try {
      const notes = JSON.parse(this.serviceNotes) as Record<string, string>;
      if (notes[this.selected.id]) { return; }
      notes[this.selected.id] = this.serviceReason.trim();
      const saved = JSON.stringify(notes);
      await this.serviceStore.put('user_' + this.userId, saved); await this.serviceStore.flush();
      this.serviceNotes = saved; this.serviceReason = '';
    } catch { this.error = '售后申请保存失败，请重试'; }
    finally { this.busy = false; }
  }
  private cancel(): void {
    AlertDialog.show({ title: '取消订单', message: '取消后不能继续支付，商品不会自动放回购物车。',
      primaryButton: { value: '再想想', action: () => {} },
      secondaryButton: { value: '取消订单', action: () => { this.change('cancelled'); } } });
  }
  @Builder
  summary(order: Order) {
    Column({ space: 12 }) {
      Text(orderStatus(order.status)).fontSize(22).fontWeight(FontWeight.Bold).fontColor(orderStatusColor(order.status)).width('100%')
      Text('订单号：' + order.id).fontSize(11).fontColor('#59665E').width('100%')
      Text(new Date(order.createdAt).toLocaleString()).fontSize(12).fontColor('#59665E').width('100%')
      ForEach(order.items, (item: OrderItem) => {
        Row({ space: 10 }) {
          Image($rawfile(item.image)).width(48).height(54).objectFit(ImageFit.Cover).borderRadius(8)
          Text(item.name + ' × ' + item.quantity).fontSize(14).fontColor('#183D32').layoutWeight(1)
          Text('¥ ' + formatPrice(item.priceCents * item.quantity)).fontSize(13).fontColor('#B74728')
        }.width('100%')
      }, (item: OrderItem) => item.productId)
      Text(order.address.recipient + '  ' + order.address.phone).fontSize(14).fontColor('#183D32').width('100%')
      Text(order.address.detail).fontSize(13).fontColor('#59665E').width('100%')
      if (order.remark) { Text('备注：' + order.remark).fontSize(13).fontColor('#59665E').width('100%') }
      Text((order.status === 'paid' ? '已付 ¥ ' : '订单金额 ¥ ') + formatPrice(order.totalCents))
        .fontSize(20).fontWeight(FontWeight.Bold).fontColor('#B74728').width('100%')
    }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
  }
  @Builder
  filterButton(value: string, label: string) {
    Button(label).fontSize(13).padding({ left: 10, right: 10 }).height(36)
      .backgroundColor(this.filter === value ? '#245C48' : '#EAF1E8')
      .fontColor(this.filter === value ? Color.White : '#245C48')
      .onClick(() => { this.filter = value; })
  }
  build() {
    Column({ space: 12 }) {
      if (this.error) {
        Text(this.error).fontSize(13).fontColor('#B74728').padding(12)
        if (!this.selected) { Button('重试').onClick(() => { this.load(); }) }
      }
      if (this.loading) { Text('正在读取订单…').padding(20).fontColor('#59665E') }
      if (this.selected) {
        Scroll() {
          Column({ space: 16 }) {
            if (this.paying) {
              Text('模拟收银台').fontSize(26).fontWeight(FontWeight.Bold).fontColor('#183D32')
              Text('应付 ¥ ' + formatPrice(this.selected.totalCents)).fontSize(28).fontColor('#B74728')
              Text('课程演示，不会产生真实扣款。确认后订单将标记为已支付。').fontSize(14).fontColor('#59665E')
              Button(this.busy ? '正在处理…' : '确认模拟支付').width('100%').height(48).backgroundColor('#245C48')
                .enabled(!this.busy && this.selected.status === 'pending').onClick(() => { this.change('paid'); })
              Button('暂不支付，返回订单').width('100%').backgroundColor('#EAF1E8').fontColor('#245C48')
                .enabled(!this.busy).onClick(() => { this.paying = false; })
            } else {
              this.summary(this.selected)
              if (this.selected.status === 'pending') {
                Button('去模拟支付').width('100%').height(46).backgroundColor('#245C48').enabled(!this.busy)
                  .onClick(() => { this.error = ''; this.paying = true; })
                Button('取消订单').width('100%').backgroundColor('#EAF1E8').fontColor('#245C48').enabled(!this.busy)
                  .onClick(() => { this.cancel(); })
              }
              if (this.selected.status === 'paid') {
                Text('模拟售后申请').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#183D32')
                Text('仅保存在本机，状态为待处理；不会提交商家或产生退款。').fontSize(12).fontColor('#59665E')
                if (this.serviceNote(this.selected.id)) {
                  Text('待处理 · ' + this.serviceNote(this.selected.id)).fontColor('#245C48').fontSize(14)
                } else {
                  TextArea({text:this.serviceReason,placeholder:'请描述问题（5—200字）'}).maxLength(200).height(100)
                    .enabled(!this.busy).onChange((v:string)=>{this.serviceReason=v;})
                  Button('提交模拟售后申请').enabled(!this.busy && this.serviceReason.trim().length >= 5)
                    .backgroundColor('#245C48').onClick(()=>{this.submitService();})
                }
              }
              Button('返回订单列表').width('100%').backgroundColor('#EAF1E8').fontColor('#245C48').enabled(!this.busy)
                .onClick(() => { this.selected = undefined; this.error = ''; })
            }
          }.padding(16).width('100%')
        }.align(Alignment.Top).width('100%').layoutWeight(1)
      } else {
        Row({ space: 6 }) {
          this.filterButton('all', '全部')
          this.filterButton('pending', '待支付')
          this.filterButton('paid', '已支付')
          this.filterButton('cancelled', '已取消')
        }.padding({ left: 12, right: 12 }).width('100%')
        if (!this.loading && !this.error && this.orders.filter((o: Order) => this.filter === 'all' || o.status === this.filter).length === 0) {
          Text(this.filter === 'all' ? '还没有订单，去挑选喜欢的校园好物吧' : '暂无' + orderStatus(this.filter) + '订单').padding(24).fontColor('#59665E')
        }
        List({ space: 14 }) {
          ForEach(this.orders.filter((o: Order) => this.filter === 'all' || o.status === this.filter), (order: Order) => {
            ListItem() {
              Column({ space: 10 }) {
                Text(orderStatus(order.status)).fontSize(18).fontWeight(FontWeight.Bold).fontColor(orderStatusColor(order.status)).width('100%')
                Text('订单号：' + order.id).fontSize(11).fontColor('#59665E').width('100%')
                Text(order.items.map((item: OrderItem) => item.name + ' × ' + item.quantity).join('、'))
                  .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).fontSize(14).fontColor('#183D32').width('100%')
                Text('¥ ' + formatPrice(order.totalCents)).fontSize(19).fontColor('#B74728').width('100%')
                Button('查看订单').backgroundColor('#EAF1E8').fontColor('#245C48')
                  .onClick(() => { this.selected = order; this.serviceReason = ''; this.paying = false; this.error = ''; })
              }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
            }
          }, (order: Order) => order.id + ':' + order.status)
        }.padding(16).width('100%').layoutWeight(1)
      }
    }.width('100%').height('100%').backgroundColor('#F7F8F5')
  }
}
