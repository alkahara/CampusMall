import { productShop, shopById } from '../data/Shops';
import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { openDatabase } from '../data/AppDatabase';
import { AddressRepository } from '../data/AddressRepository';
import { OrderRepository } from '../data/OrderRepository';
import { Address } from '../model/Address';
import { Order, orderStatus } from '../model/Order';
import { CartItem, cartTotal, cartQuantity } from '../model/CartItem';
import { formatPrice } from '../model/Product';
import { PageState } from '../viewmodel/AppNavigation';

@Component
export struct CheckoutView {
  page: PageState = new PageState();
  directPurchase: boolean = false;
  userId: number = 0;
  @Prop items: CartItem[] = [];
  @Prop @Watch('applyPickedAddress') pickedAddress?: Address = undefined;
  onAddresses: () => void = () => {};
  onCreated: () => void = () => {};
  onOrder: (order: Order) => void = () => {};
  onPay: (order: Order) => void = () => {};
  onDone: () => void = () => {};
  private addresses?: AddressRepository;
  private orders?: OrderRepository;
  private requestId: string = util.generateRandomUUID(true);
  @State address?: Address = undefined;
  @State remark: string = '';
  @State ready: boolean = false;
  @State busy: boolean = false;
  @State error: string = '';
  @State createdOrders: Order[] = [];
  aboutToAppear(): void {
    this.page.refresh = () => { this.refreshCreated(); this.refreshAddresses(); };
    this.initialize();
  }
  aboutToDisappear(): void { this.page.refresh = undefined; }
  private applyPickedAddress(): void { if (this.pickedAddress) { this.address = this.pickedAddress; this.error = ''; } }
  private async refreshCreated(): Promise<void> {
    if (!this.orders || this.createdOrders.length === 0) { return; }
    try {
      const updated: Order[] = [];
      for (const order of this.createdOrders) {
        const current = await this.orders.byId(this.userId, order.id);
        if (!current) { throw new Error('订单不存在'); }
        updated.push(current);
      }
      this.createdOrders = updated;
    } catch { this.error = '订单状态读取失败，请返回我的订单查看'; }
  }
  private async initialize(): Promise<void> {
    try {
      const store = await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext);
      this.addresses = new AddressRepository(store); this.orders = new OrderRepository(store);
      if (this.pickedAddress) { this.applyPickedAddress(); } else { await this.refreshAddresses(); }
      this.ready = true;
    } catch { this.error = '结算数据读取失败，请返回重试'; }
  }
  private async refreshAddresses(): Promise<void> {
    if (!this.addresses) { return; }
    try {
      const list = await this.addresses.list(this.userId);
      const id = this.address?.id || 0;
      this.address = list.find((a: Address) => a.id === id) || list.find((a: Address) => a.isDefault) || list[0];
      this.error = '';
    } catch { this.address = undefined; this.error = '地址读取失败，请重新选择'; }
  }
  private async submit(): Promise<void> {
    if (this.busy || !this.ready || !this.orders || !this.address || this.createdOrders.length > 0) { return; }
    this.busy = true; this.error = '';
    try {
      this.createdOrders = await this.orders.createMany(this.userId, this.requestId, this.items, this.address.id, this.remark, this.directPurchase);
      this.onCreated();
    } catch (error) { this.error = (error as Error).message || '提交失败，请稍后重试'; }
    finally { this.busy = false; }
  }
  build() {
    Column({ space: 0 }) {
      if (this.createdOrders.length > 0) {
        Scroll() {
          Column({ space: 18 }) {
            Text('订单已创建').fontSize(26).fontWeight(FontWeight.Bold).fontColor('#C8102E')
            Text(this.createdOrders.length > 1 ? '已按店铺拆成 ' + this.createdOrders.length + ' 笔订单，请分别支付。' : '订单已保存，可查看详情或前往支付。').fontSize(14).fontColor('#6B5E59')
            ForEach(this.createdOrders, (order: Order) => {
              Column({ space: 12 }) {
                Text(shopById(order.shopId).name).fontSize(18).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
                Text(orderStatus(order.status)).fontSize(14).fontColor('#C8102E')
                Text('订单号：' + order.id).fontSize(11).fontColor('#6B5E59')
                Text(order.items.map(item => item.name + ' × ' + item.quantity).join('；')).fontSize(14)
                Text('订单金额 ¥' + formatPrice(order.totalCents)).fontSize(22).fontColor('#C8102E')
                Button('查看订单').id(this.createdOrders.length === 1 ? 'created-order-details' : 'created-order-details-' + order.id).backgroundColor('#F9EBED').fontColor('#C8102E').onClick(() => { this.onOrder(order); })
                Button('去支付').id(this.createdOrders.length === 1 ? 'created-order-pay' : 'created-order-pay-' + order.id).backgroundColor('#C8102E').enabled(order.status === 'pending').onClick(() => { this.onPay(order); })
              }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
            }, (order: Order) => order.id + ':' + order.status)
            if (this.error) { Text(this.error).fontColor('#C8102E') }
            Button(this.directPurchase ? '返回商品详情' : '返回购物车').width('100%').backgroundColor(Color.Transparent)
              .fontColor('#6B5E59').onClick(this.onDone)
          }.padding(24).width('100%')
        }.width('100%').layoutWeight(1)
      } else {
        Scroll() {
          Column({ space: 16 }) {
            Column({ space: 10 }) {
              Text('收货信息').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#2B1A17').width('100%')
              if (this.address) {
                Text(this.address.recipient + '  ' + this.address.phone).fontColor('#2B1A17').width('100%')
                Text(this.address.detail).fontColor('#6B5E59').width('100%')
              } else { Text('请先添加并选择收货地址').fontColor('#6B5E59').width('100%') }
              Button(this.address ? '更换 / 编辑地址' : '添加收货地址').backgroundColor('#F9EBED').fontColor('#C8102E')
                .enabled(!this.busy && this.ready).onClick(this.onAddresses)
            }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
            ForEach(this.items, (item: CartItem) => {
              Row({ space: 12 }) {
                Image($rawfile(item.product.image)).width(72).height(82).objectFit(ImageFit.Cover).borderRadius(10)
                Column({ space: 8 }) {
                  Text(productShop(item.product).name).fontSize(12).fontColor('#C8102E')
                  Text(item.product.name).fontSize(15).fontColor('#2B1A17')
                  Text('¥ ' + formatPrice(item.product.priceCents) + ' × ' + item.quantity).fontColor('#6B5E59').fontSize(13)
                  Text('小计 ¥ ' + formatPrice(item.product.priceCents * item.quantity)).fontColor('#C8102E')
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
            }, (item: CartItem) => item.product.id)
            Text('不同店铺的商品将分别生成订单、支付和发货。').fontSize(12).fontColor('#6B5E59')
            TextArea({ text: this.remark, placeholder: '订单备注（可选，最多200字）' }).maxLength(200).height(90)
              .enabled(!this.busy).onChange((v: string) => { this.remark = v; })
            Text('共 ' + cartQuantity(this.items) + ' 件 · 运费 ¥ 0.00 · 本地课程演示订单').fontSize(12).fontColor('#6B5E59')
            if (this.error) { Text(this.error).fontColor('#C8102E').fontSize(13).width('100%') }
          }.padding(16).width('100%')
        }.align(Alignment.Top).width('100%').layoutWeight(1)
        Row({ space: 12 }) {
          Text('应付 ¥ ' + formatPrice(cartTotal(this.items))).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#C8102E').layoutWeight(1)
          Button(this.busy ? '正在提交…' : '提交订单').height(46).backgroundColor('#C8102E')
            .enabled(this.ready && !this.busy && this.address !== undefined && this.items.length > 0)
            .onClick(() => { this.submit(); })
        }.padding(16).width('100%').backgroundColor(Color.White)
      }
    }.width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
