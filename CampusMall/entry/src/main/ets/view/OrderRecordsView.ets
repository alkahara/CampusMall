import { BudgetRepository, monthKey } from '../data/BudgetRepository';
import { common } from '@kit.AbilityKit';
import { openDatabase } from '../data/AppDatabase';
import { OrderRepository } from '../data/OrderRepository';
import { Order, OrderItem, orderStatus, orderStatusColor } from '../model/Order';
import { formatPrice } from '../model/Product';
import { OrderReviewView } from './OrderReviewView';
import { AfterSalesRepository } from '../data/AfterSalesRepository';
import { OrderPageState } from '../viewmodel/OrderNavigation';

@Component
export struct OrderRecordsView {
  userId: number = 0;
  mode: string = 'list';
  page: OrderPageState = new OrderPageState();
  initialOrder?: Order;
  onContinueShopping: () => void = () => {};
  onOpenOrder: (order: Order) => void = () => {};
  onPay: (order: Order) => void = () => {};
  onPaymentSucceeded: (order: Order) => void = () => {};
  onChanged: () => void = () => {};
  onBack: () => void = () => {};
  initialOrderId: string = '';
  initialFilter: string = 'all';
  private repository?: OrderRepository;
  @State orders: Order[] = [];
  @State selected?: Order = undefined;
  @State filter: string = 'all';
  @State loading: boolean = true;
  @State ready: boolean = false;
  @State busy: boolean = false;
  @State error: string = '';
  @State serviceEditing: boolean = false;
  @State serviceType: string = '商品质量问题';
  @State serviceReason: string = '';
  @State serviceNotes: string = '{}';
  private afterSales?: AfterSalesRepository;
  aboutToAppear(): void {
    this.filter = this.initialFilter; this.selected = this.initialOrder;
    this.page.refresh = () => { this.load(); };
    this.load();
  }
  aboutToDisappear(): void { this.page.refresh = undefined; }
  private async load(): Promise<void> {
    this.loading = this.mode === 'list' ? this.orders.length === 0 : !this.selected;
    this.error = '';
    try {
      if (!this.repository) {
        const store = await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext);
        this.repository = new OrderRepository(store); this.afterSales = new AfterSalesRepository(store);
      }
      if (this.mode === 'list') {
        this.orders = await this.repository.list(this.userId);
      } else {
        this.selected = await this.repository.byId(this.userId, this.initialOrderId);
        if (!this.selected) { throw new Error('订单不存在'); }
        if (this.mode === 'detail' && this.selected.status === 'paid' && this.afterSales) {
          this.serviceNotes = JSON.stringify(await this.afterSales.list(this.userId));
        }
      }
      this.ready = true;
    } catch { this.error = '订单读取失败，请重试'; }
    finally { this.loading = false; }
  }
  private async confirmPayment(): Promise<void> {
    if (this.busy || !this.ready || !this.selected) { return; }
    this.busy = true; this.error = '';
    try {
      const repo = new BudgetRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
      const now = new Date();
      const budget = await repo.amount(this.userId, monthKey(now));
      const spent = await repo.spend(this.userId, new Date(now.getFullYear(), now.getMonth(), 1).getTime(), new Date(now.getFullYear(), now.getMonth() + 1, 1).getTime());
      const after = spent + this.selected.totalCents;
      if (budget > 0 && after >= budget * 0.8) {
        AlertDialog.show({ title: after > budget ? '本次付款将超出预算' : '本月预算即将用完',
          message: '付款后' + (after > budget ? '超出 ¥' + formatPrice(after - budget) : '剩余 ¥' + formatPrice(budget - after)),
          primaryButton: { value: '返回看看', action: () => {} },
          secondaryButton: { value: '仍然付款', action: () => { this.change('paid'); } } });
      } else { this.busy = false; await this.change('paid'); }
    } catch { this.error = '预算检查失败，请重试'; }
    finally { this.busy = false; }
  }
  private async change(status: string): Promise<void> {
    if (this.busy || !this.repository || !this.selected) { return; }
    this.busy = true; this.error = '';
    try {
      const updated = await this.repository.changeStatus(this.userId, this.selected.id, status);
      this.orders = this.orders.map((o: Order) => o.id === updated.id ? updated : o);
      this.selected = updated;
      this.serviceEditing = false; this.serviceReason = '';
      this.onChanged();
      if (status === 'paid') { this.onPaymentSucceeded(updated); }
    } catch (error) { this.error = (error as Error).message || '操作失败，请重试'; }
    finally { this.busy = false; }
  }
  private serviceNote(id: string): string {
    const notes = JSON.parse(this.serviceNotes) as Record<string, string>;
    return notes[id] || '';
  }
  private async submitService(): Promise<void> {
    if (this.busy || !this.selected || this.selected.status !== 'paid' || !this.afterSales || this.serviceReason.trim().length < 5) { return; }
    this.busy = true; this.error = '';
    try {
      const notes = JSON.parse(this.serviceNotes) as Record<string, string>;
      if (notes[this.selected.id]) { return; }
      await this.afterSales.submit(this.userId, this.selected.id, this.serviceType + '：' + this.serviceReason.trim());
      this.serviceNotes = JSON.stringify(await this.afterSales.list(this.userId));
      this.serviceReason = ''; this.serviceEditing = false;
      this.onChanged();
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
      Text('订单号：' + order.id).fontSize(11).fontColor('#6B5E59').width('100%')
      Text(new Date(order.createdAt).toLocaleString()).fontSize(12).fontColor('#6B5E59').width('100%')
      ForEach(order.items, (item: OrderItem) => {
        Row({ space: 10 }) {
          Image($rawfile(item.image)).width(48).height(54).objectFit(ImageFit.Cover).borderRadius(8)
          Text(item.name + ' × ' + item.quantity).fontSize(14).fontColor('#2B1A17').layoutWeight(1)
          Text('¥ ' + formatPrice(item.priceCents * item.quantity)).fontSize(13).fontColor('#C8102E')
        }.width('100%')
      }, (item: OrderItem) => item.productId)
      Text(order.address.recipient + '  ' + order.address.phone).fontSize(14).fontColor('#2B1A17').width('100%')
      Text(order.address.detail).fontSize(13).fontColor('#6B5E59').width('100%')
      if (order.remark) { Text('备注：' + order.remark).fontSize(13).fontColor('#6B5E59').width('100%') }
      Text((order.status === 'paid' ? '已付 ¥ ' : '订单金额 ¥ ') + formatPrice(order.totalCents))
        .fontSize(20).fontWeight(FontWeight.Bold).fontColor('#C8102E').width('100%')
    }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
  }
  @Builder
  filterButton(value: string, label: string) {
    Button(label).fontSize(13).padding({ left: 10, right: 10 }).height(36)
      .backgroundColor(this.filter === value ? '#C8102E' : '#F9EBED')
      .fontColor(this.filter === value ? Color.White : '#C8102E')
      .onClick(() => { this.filter = value; })
  }
  build() {
    Column({ space: 12 }) {
      if (this.error) {
        Text(this.error).fontSize(13).fontColor('#C8102E').padding(12)
        if (!this.selected) { Button('重试').onClick(() => { this.load(); }) }
      }
      if (this.loading) { Text('正在读取订单…').padding(20).fontColor('#6B5E59') }
      if (this.selected) {
        Scroll() {
          Column({ space: 16 }) {
            if (this.mode === 'success') {
              Column({ space: 18 }) {
                Text('支付成功').id('payment-success').fontSize(28).fontWeight(FontWeight.Bold).fontColor('#C8102E')
                Text('实付 ¥ ' + formatPrice(this.selected.totalCents)).fontSize(24).fontColor('#2B1A17')
                Text('订单已支付，可在“我的订单”查看详情。').fontSize(14).lineHeight(22).fontColor('#6B5E59')
                Text('订单号：' + this.selected.id).fontSize(11).fontColor('#6B5E59')
                Button('查看订单').id('payment-view-order').width('100%').height(46).backgroundColor('#C8102E')
                  .onClick(this.onBack)
                Button('继续购物').id('payment-continue').width('100%').height(46).backgroundColor('#F9EBED').fontColor('#C8102E')
                  .onClick(this.onContinueShopping)
                Text('课程演示，本次支付未产生真实扣款。').fontSize(11).fontColor('#6B5E59')
              }.padding(24).width('100%').backgroundColor(Color.White).borderRadius(18).margin({ top: 32 })
            } else if (this.mode === 'payment') {
              Text('收银台').fontSize(26).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
              Text('应付 ¥ ' + formatPrice(this.selected.totalCents)).fontSize(28).fontColor('#C8102E')
              Text('课程演示，不会产生真实扣款。确认后订单将标记为已支付。').fontSize(14).fontColor('#6B5E59')
              Button(this.busy ? '正在处理…' : '确认支付').width('100%').height(48).backgroundColor('#C8102E')
                .enabled(this.ready && !this.busy && this.selected.status === 'pending').onClick(() => { this.confirmPayment(); })
              Button('暂不支付，返回订单').width('100%').backgroundColor('#F9EBED').fontColor('#C8102E')
                .enabled(!this.busy).onClick(this.onBack)
            } else {
              this.summary(this.selected)
              if (this.selected.status === 'pending') {
                Button('去支付').width('100%').height(46).backgroundColor('#C8102E').enabled(!this.busy)
                  .onClick(() => { if (this.selected) { this.onPay(this.selected); } })
                Button('取消订单').width('100%').backgroundColor('#F9EBED').fontColor('#C8102E').enabled(this.ready && !this.busy)
                  .onClick(() => { this.cancel(); })
              }
              if (this.selected.status === 'paid') {
                if (this.ready && !this.serviceNote(this.selected.id)) {
                  Column({ space: 16 }) {
                    Text('商品评价').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
                    ForEach(this.selected.items, (item: OrderItem) => {
                      OrderReviewView({ item: item, userId: this.userId, orderId: this.selected?.id || '' })
                    }, (item: OrderItem) => this.selected?.id + ':' + item.productId)
                    Text('评价保存在本机，仅供本地演示').fontSize(11).fontColor('#6B5E59')
                  }.id('order-reviews').width('100%').alignItems(HorizontalAlign.Start)
                    .padding(16).backgroundColor(Color.White).borderRadius(16)
                }
                Column({ space: 14 }) {
                  Row() {
                    Text('售后服务').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
                    Blank()
                    Text(this.serviceNote(this.selected.id) ? '待处理' : '订单保障').fontSize(12).fontColor('#C8102E')
                  }.width('100%')
                  if (this.serviceNote(this.selected.id)) {
                    Text('申请已提交').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#2B1A17')
                    Text(this.serviceNote(this.selected.id)).fontSize(14).lineHeight(22).fontColor('#6B5E59')
                    Text('当前状态：待处理').fontSize(12).fontColor('#C8102E')
                  } else if (this.serviceEditing) {
                    Text('选择售后原因').fontSize(14).fontColor('#2B1A17')
                    Flex({ wrap: FlexWrap.Wrap }) {
                      ForEach(['商品质量问题', '商品与描述不符', '其他问题'], (reason: string) => {
                        Button(reason).fontSize(12).height(34).margin({ right: 8, bottom: 8 })
                          .backgroundColor(this.serviceType === reason ? '#C8102E' : '#F9EBED')
                          .fontColor(this.serviceType === reason ? Color.White : '#C8102E')
                          .enabled(!this.busy).onClick(() => { this.serviceType = reason; })
                      })
                    }.width('100%')
                    TextArea({ text: this.serviceReason, placeholder: '请说明遇到的问题与处理诉求（5—200字）' })
                      .id('after-sales-reason').maxLength(200).height(120).fontSize(14).backgroundColor('#FAF7F2').borderRadius(12)
                      .enabled(!this.busy).onChange((value: string) => { this.serviceReason = value; })
                    Text(this.serviceReason.length + '/200').width('100%').textAlign(TextAlign.End).fontSize(11).fontColor('#6B5E59')
                    Row({ space: 10 }) {
                      Button('取消').layoutWeight(1).height(42).backgroundColor('#F9EBED').fontColor('#C8102E')
                        .enabled(!this.busy).onClick(() => { this.serviceEditing = false; this.error = ''; })
                      Button(this.busy ? '提交中…' : '提交申请').id('after-sales-submit').layoutWeight(1).height(42).backgroundColor('#C8102E')
                        .enabled(!this.busy && this.serviceReason.trim().length >= 5).onClick(() => { this.submitService(); })
                    }.width('100%')
                  } else {
                    Text('商品遇到问题？可以提交售后申请，记录问题与处理诉求。').fontSize(14).lineHeight(22).fontColor('#6B5E59')
                    Button('申请售后').id('after-sales-open').width('100%').height(42).backgroundColor('#F9EBED').fontColor('#C8102E')
                      .enabled(!this.busy).onClick(() => { this.serviceEditing = true; this.error = ''; })
                  }
                  Text('课程演示：申请仅保存在本机，不会发送商家或产生真实退款。').fontSize(11).lineHeight(18).fontColor('#6B5E59')
                }.width('100%').alignItems(HorizontalAlign.Start).padding(16).backgroundColor(Color.White).borderRadius(16)
              }
            }
          }.padding(16).width('100%')
        }.align(Alignment.Top).width('100%').layoutWeight(1)
      } else if (this.mode === 'list') {
        Row({ space: 6 }) {
          this.filterButton('all', '全部')
          this.filterButton('pending', '待支付')
          this.filterButton('paid', '已支付')
          this.filterButton('cancelled', '已取消')
        }.padding({ left: 12, right: 12 }).width('100%')
        if (!this.loading && !this.error && this.orders.filter((o: Order) => this.filter === 'all' || o.status === this.filter).length === 0) {
          Text(this.filter === 'all' ? '还没有订单，去挑选喜欢的校园好物吧' : '暂无' + orderStatus(this.filter) + '订单').padding(24).fontColor('#6B5E59')
        }
        List({ space: 14 }) {
          ForEach(this.orders.filter((o: Order) => this.filter === 'all' || o.status === this.filter), (order: Order) => {
            ListItem() {
              Column({ space: 10 }) {
                Text(orderStatus(order.status)).fontSize(18).fontWeight(FontWeight.Bold).fontColor(orderStatusColor(order.status)).width('100%')
                Text('订单号：' + order.id).fontSize(11).fontColor('#6B5E59').width('100%')
                Text(order.items.map((item: OrderItem) => item.name + ' × ' + item.quantity).join('\n'))
                  .fontSize(14).fontColor('#2B1A17').width('100%')
                Text('¥ ' + formatPrice(order.totalCents)).fontSize(19).fontColor('#C8102E').width('100%')
                Button('查看订单').backgroundColor('#F9EBED').fontColor('#C8102E')
                  .onClick(() => { this.onOpenOrder(order); })
              }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
            }
          }, (order: Order) => order.id + ':' + order.status)
        }.padding(16).width('100%').layoutWeight(1)
      }
    }.width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
