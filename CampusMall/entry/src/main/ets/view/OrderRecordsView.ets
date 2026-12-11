import { shopById } from '../data/Shops';
import { CommerceRepository, RefundInfo } from '../data/CommerceRepository';
import { SupportView } from './SupportView';
import { BudgetRepository, monthKey } from '../data/BudgetRepository';
import { common } from '@kit.AbilityKit';
import { openDatabase } from '../data/AppDatabase';
import { OrderRepository } from '../data/OrderRepository';
import { Order, OrderItem, orderStatus, orderStatusColor } from '../model/Order';
import { formatPrice } from '../model/Product';
import { OrderReviewView } from './OrderReviewView';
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
  @State serviceReason: string = '';
  private commerce?: CommerceRepository;
  @State refundInfo: RefundInfo = { status: '', reason: '', response: '' };
  @State chatting: boolean = false;
  private matches(order: Order): boolean { return this.filter === 'all' || (this.filter === 'unreviewed' ? order.status === 'completed' && order.hasUnreviewed === true : order.status === this.filter); }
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
        this.commerce = new CommerceRepository(store); this.repository = new OrderRepository(store);
      }
      if (this.mode === 'list') {
        this.orders = await this.repository.list(this.userId);
      } else {
        this.selected = await this.repository.byId(this.userId, this.initialOrderId);
        if (!this.selected) { throw new Error('订单不存在'); }
        if (this.commerce) { this.refundInfo = await this.commerce.refund(this.selected.id); }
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
  private async submitService(): Promise<void> {
    if (this.busy || !this.selected || this.selected.status !== 'paid' || !this.commerce || this.serviceReason.trim().length < 5) { return; }
    this.busy = true; this.error = '';
    try {
      if (!this.commerce) { return; }
      await this.commerce.requestRefund(this.selected.id, this.serviceReason.trim());
      this.refundInfo = await this.commerce.refund(this.selected.id);
      this.serviceReason = ''; this.serviceEditing = false;
      this.onChanged();
    } catch (error) { this.error = (error as Error).message || '退款申请保存失败，请重试'; }
    finally { this.busy = false; }
  }
  private cancel(): void {
    AlertDialog.show({ title: '取消订单', message: '取消后不能继续支付，商品不会自动放回购物车。',
      primaryButton: { value: '再想想', action: () => {} },
      secondaryButton: { value: '取消订单', action: () => { this.change('cancelled'); } } });
  }
  @Builder
  filterButton(value: string, label: string) {
    Button({ type: ButtonType.Normal }) {
      Column({ space: 10 }) {
        Text(label).fontSize(14).fontWeight(this.filter === value ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.filter === value ? '#C8102E' : '#6B5E59')
        Row().width(20).height(3).borderRadius(2)
          .backgroundColor(this.filter === value ? '#C8102E' : Color.Transparent)
      }.padding({ top: 14 }).height(48)
    }.id('order-filter-' + value).padding({ left: 10, right: 10 }).backgroundColor(Color.Transparent)
      .borderRadius(0).accessibilityText(label + '订单').onClick(() => { this.filter = value; })
  }

  build() {
    Column({ space: 12 }) {
      if (this.error) {
        Text(this.error).fontSize(13).fontColor('#C8102E').padding(12)
        if (!this.selected) { Button('重试').onClick(() => { this.load(); }) }
      }
      if (this.loading) { Text('正在读取订单…').padding(20).fontColor('#6B5E59') }
      if (this.selected && this.chatting) {
        Button('返回订单').onClick(() => { this.chatting = false; this.onChanged(); this.load(); })
        SupportView({ orderId: this.selected.id, userId: this.userId }).layoutWeight(1)
      } else if (this.selected) {
        Scroll() {
          Column({ space: 16 }) {
            if (this.mode === 'success') {
              Column({ space: 18 }) {
                Text('支付成功').id('payment-success').fontSize(28).fontWeight(FontWeight.Bold).fontColor('#C8102E')
                Text('实付 ¥ ' + formatPrice(this.selected.totalCents)).fontSize(24).fontColor('#2B1A17')
                Text('订单已支付，可在“我的订单”查看详情。').fontSize(14).lineHeight(22).fontColor('#6B5E59')
                Text(shopById(this.selected.shopId).name).fontSize(15).fontColor('#2B1A17').width('100%')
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
    Column({ space: 12 }) {
      Text(orderStatus(this.selected.status)).fontSize(22).fontWeight(FontWeight.Bold).fontColor(orderStatusColor(this.selected.status)).width('100%')
      Text(shopById(this.selected.shopId).name).fontSize(15).fontColor('#2B1A17').width('100%')
      Text('订单号：' + this.selected.id).fontSize(11).fontColor('#6B5E59').width('100%')
      if (this.selected.unreadSupport) { Text('客服新回复：' + this.selected.unreadSupport).fontSize(12).fontColor('#C8102E') }
      Text(new Date(this.selected.createdAt).toLocaleString()).fontSize(12).fontColor('#6B5E59').width('100%')
      ForEach(this.selected.items, (item: OrderItem) => {
        Row({ space: 10 }) {
          Image($rawfile(item.image)).width(48).height(54).objectFit(ImageFit.Cover).borderRadius(8)
          Text(item.name + ' × ' + item.quantity).fontSize(14).fontColor('#2B1A17').layoutWeight(1)
          Text('¥ ' + formatPrice(item.priceCents * item.quantity)).fontSize(13).fontColor('#C8102E')
        }.width('100%')
      }, (item: OrderItem) => item.productId)
      Text(this.selected.address.recipient + '  ' + this.selected.address.phone).fontSize(14).fontColor('#2B1A17').width('100%')
      Text(this.selected.address.detail).fontSize(13).fontColor('#6B5E59').width('100%')
      if (this.selected.remark) { Text('备注：' + this.selected.remark).fontSize(13).fontColor('#6B5E59').width('100%') }
      Text((['paid', 'shipped', 'completed'].includes(this.selected.status) ? '已付 ¥ ' : '订单金额 ¥ ') + formatPrice(this.selected.totalCents))
        .fontSize(20).fontWeight(FontWeight.Bold).fontColor('#C8102E').width('100%')
    }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
              if (this.selected.status === 'pending') {
                Button('去支付').width('100%').height(46).backgroundColor('#C8102E').enabled(!this.busy)
                  .onClick(() => { if (this.selected) { this.onPay(this.selected); } })
                Button('取消订单').width('100%').backgroundColor('#F9EBED').fontColor('#C8102E').enabled(this.ready && !this.busy)
                  .onClick(() => { this.cancel(); })
              }
              if (this.selected.status === 'shipped' || this.selected.status === 'completed') {
                Text('承运公司：' + (this.selected.carrier || '历史订单'))
                Text('快递单号：' + (this.selected.trackingNumber || '暂无'))
                if (this.selected.shippedAt) { Text('发货时间：' + new Date(this.selected.shippedAt).toLocaleString()) }
              }
              if (this.selected.status === 'shipped') {
                Button('确认收货').width('100%').backgroundColor('#C8102E').enabled(this.ready && !this.busy).onClick(() => {
                  AlertDialog.show({ title: '确认收货', message: '请确认已收到商品，确认后订单完成并可评价。', primaryButton: { value: '再等等', action: () => {} }, secondaryButton: { value: '确认收货', action: () => { this.change('completed'); } } });
                })
              }
              if (this.selected.completedAt) { Text('完成时间：' + new Date(this.selected.completedAt).toLocaleString()).fontSize(12).fontColor('#6B5E59') }
              if (this.selected.status === 'completed') {
                Column({ space: 16 }) {
                  Text('商品评价').fontSize(18).fontWeight(FontWeight.Bold)
                  ForEach(this.selected.items, (item: OrderItem) => {
                    OrderReviewView({ item: item, userId: this.userId, orderId: this.selected?.id || '', onChanged: this.onChanged })
                  }, (item: OrderItem) => this.selected?.id + ':' + item.productId)
                }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
              }
              if (this.refundInfo.status) {
                Column({ space: 10 }) {
                  Text('退款：' + (this.refundInfo.status === 'pending' ? '处理中' : this.refundInfo.status === 'approved' ? '已同意' : '已拒绝'))
                  Text(this.refundInfo.reason)
                  if (this.refundInfo.response) { Text('商家说明：' + this.refundInfo.response) }
                }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
              }
              if (this.selected.status === 'paid' && this.refundInfo.status !== 'pending') {
                if (this.serviceEditing) {
                  TextArea({ text: this.serviceReason, placeholder: '退款原因（5～200字）' }).maxLength(200).height(120)
                    .onChange((value: string) => { this.serviceReason = value; })
                  Button('提交退款申请').enabled(!this.busy && this.serviceReason.trim().length >= 5).onClick(() => { this.submitService(); })
                  Button('取消').enabled(!this.busy).onClick(() => { this.serviceEditing = false; })
                } else {
                  Button(this.refundInfo.status === 'rejected' ? '重新申请退款' : '申请退款').enabled(this.ready && !this.busy).onClick(() => { this.serviceEditing = true; })
                }
              }
              Button('联系客服' + (this.selected.unreadSupport ? ' · 未读 ' + this.selected.unreadSupport : '')).enabled(this.ready && !this.busy).width('100%').backgroundColor('#F9EBED').fontColor('#C8102E')
                .onClick(() => { this.chatting = true; })
            }
          }.padding(16).width('100%')
        }.align(Alignment.Top).width('100%').layoutWeight(1)
      } else if (this.mode === 'list') {
        Scroll() {
          Row({ space: 8 }) {
            this.filterButton('all', '全部')
            this.filterButton('pending', '待支付')
            this.filterButton('paid', '待发货')
            this.filterButton('shipped', '待收货')
            this.filterButton('unreviewed', '待评价')
            this.filterButton('completed', '已完成')
            this.filterButton('cancelled', '已取消')
            this.filterButton('refunded', '已退款')
          }.padding({ left: 10, right: 10 })
        }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%').height(52)
          .backgroundColor(Color.White)
        Row({ space: 6 }) {
          Text(this.filter === 'all' ? '全部订单' : (this.filter === 'unreviewed' ? '待评价订单' : orderStatus(this.filter) + '订单'))
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
          Text(String(this.orders.filter((order: Order) => this.matches(order)).length) + ' 笔')
            .fontSize(12).fontColor('#6B5E59')
          Blank()
          Button(this.loading ? '刷新中…' : '刷新').id('order-refresh').fontSize(12).height(32)
            .padding({ left: 12, right: 12 }).backgroundColor('#F9EBED').fontColor('#C8102E')
            .enabled(!this.loading).onClick(() => { this.load(); })
        }.width('100%').padding({ left: 20, right: 20, top: 4 })
        if (!this.loading && !this.error && this.orders.filter((o: Order) => this.matches(o)).length === 0) {
          Text(this.filter === 'all' ? '还没有订单，去悦集挑选喜欢的好物吧' : '暂无' + (this.filter === 'unreviewed' ? '待评价' : orderStatus(this.filter)) + '订单').padding(24).fontColor('#6B5E59')
        }
        List({ space: 14 }) {
          ForEach(this.orders.filter((o: Order) => this.matches(o)), (order: Order) => {
            ListItem() {
              Column({ space: 14 }) {
                Row() {
                  Text(orderStatus(order.status)).fontSize(16).fontWeight(FontWeight.Bold).fontColor(orderStatusColor(order.status))
                  Blank()
                  Text(new Date(order.createdAt).toLocaleDateString()).fontSize(11).fontColor('#6B5E59')
                }.width('100%')
                Text(shopById(order.shopId).name).fontSize(14).fontWeight(FontWeight.Medium).fontColor('#2B1A17').width('100%')
                Text('订单号 ' + order.id).fontSize(10).fontColor('#6B5E59').width('100%').maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                Divider().color('#F3ECE7')
                ForEach(order.items, (item: OrderItem) => {
                  Row({ space: 12 }) {
                    Image($rawfile(item.image)).width(68).height(76).objectFit(ImageFit.Cover).borderRadius(10)
                    Column({ space: 8 }) {
                      Text(item.name).fontSize(14).fontWeight(FontWeight.Medium).fontColor('#2B1A17')
                        .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
                      Text('¥' + formatPrice(item.priceCents)).fontSize(14).fontColor('#2B1A17')
                    }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                    Text('×' + item.quantity).fontSize(12).fontColor('#6B5E59')
                  }.width('100%')
                }, (item: OrderItem) => item.productId)
                if (order.unreadSupport) { Text('客服有 ' + order.unreadSupport + ' 条新回复').fontSize(12).fontColor('#C8102E').width('100%') }
                Row({ space: 6 }) {
                  Text('共 ' + order.items.reduce((sum: number, item: OrderItem) => sum + item.quantity, 0) + ' 件').fontSize(12).fontColor('#6B5E59')
                  Blank()
                  Text('合计').fontSize(12).fontColor('#6B5E59')
                  Text('¥' + formatPrice(order.totalCents)).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#C8102E')
                }.width('100%')
                Row() {
                  Blank()
                  Button('查看详情').height(36).fontSize(13).padding({ left: 20, right: 20 })
                    .backgroundColor('#F9EBED').fontColor('#C8102E').onClick(() => { this.onOpenOrder(order); })
                }.width('100%')
              }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(18)
            }
          }, (order: Order) => order.id + ':' + order.status)
        }.padding({ left: 16, right: 16, top: 4, bottom: 16 }).width('100%').layoutWeight(1)
      }
    }.width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
