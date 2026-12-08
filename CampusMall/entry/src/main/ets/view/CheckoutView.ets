import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { openDatabase } from '../data/AppDatabase';
import { AddressRepository } from '../data/AddressRepository';
import { OrderRepository } from '../data/OrderRepository';
import { Address } from '../model/Address';
import { Order } from '../model/Order';
import { CartItem, cartTotal, cartQuantity } from '../model/CartItem';
import { formatPrice } from '../model/Product';

@Component
export struct CheckoutView {
  userId: number = 0;
  @Prop items: CartItem[] = [];
  @Prop @Watch('refreshAddresses') selectedAddressId: number = 0;
  @Prop @Watch('refreshAddresses') addressRevision: number = 0;
  onAddresses: () => void = () => {};
  onCreated: () => void = () => {};
  onOrder: (id: string) => void = () => {};
  onDone: () => void = () => {};
  private addresses?: AddressRepository;
  private orders?: OrderRepository;
  private requestId: string = util.generateRandomUUID(true);
  @State address?: Address = undefined;
  @State remark: string = '';
  @State ready: boolean = false;
  @State busy: boolean = false;
  @State error: string = '';
  @State created?: Order = undefined;
  aboutToAppear(): void { this.initialize(); }
  private async initialize(): Promise<void> {
    try {
      const store = await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext);
      this.addresses = new AddressRepository(store); this.orders = new OrderRepository(store);
      await this.refreshAddresses(); this.ready = true;
    } catch { this.error = '结算数据读取失败，请返回重试'; }
  }
  private async refreshAddresses(): Promise<void> {
    if (!this.addresses) { return; }
    try {
      const list = await this.addresses.list(this.userId);
      const id = this.selectedAddressId || this.address?.id || 0;
      this.address = list.find((a: Address) => a.id === id) || list.find((a: Address) => a.isDefault) || list[0];
      this.error = '';
    } catch { this.address = undefined; this.error = '地址读取失败，请重新选择'; }
  }
  private async submit(): Promise<void> {
    if (this.busy || !this.ready || !this.orders || !this.address || this.created) { return; }
    this.busy = true; this.error = '';
    try {
      this.created = await this.orders.create(this.userId, this.requestId, this.items, this.address.id, this.remark);
      this.onCreated();
    } catch (error) { this.error = (error as Error).message || '提交失败，请稍后重试'; }
    finally { this.busy = false; }
  }
  build() {
    Column({ space: 0 }) {
      if (this.created) {
        Scroll() {
          Column({ space: 18 }) {
            Text('订单已创建').fontSize(26).fontWeight(FontWeight.Bold).fontColor('#245C48')
            Text('待支付').fontSize(18).fontColor('#B74728')
            Text('订单号：' + this.created.id).fontSize(12).fontColor('#59665E')
            Text('应付 ¥ ' + formatPrice(this.created.totalCents)).fontSize(24).fontColor('#B74728')
            Text(this.created.address.recipient + '  ' + this.created.address.phone).fontColor('#183D32')
            Text(this.created.address.detail).fontColor('#59665E')
            Text('订单已保存，可在“我的 → 我的订单”查看。可进入订单详情继续模拟支付。').fontSize(14).fontColor('#59665E')
            Button('查看订单 / 模拟支付').width('100%').backgroundColor('#245C48')
              .onClick(() => { if (this.created) { this.onOrder(this.created.id); } })
            Button('返回购物车').width('100%').backgroundColor('#245C48').onClick(this.onDone)
          }.padding(24).width('100%')
        }.width('100%').layoutWeight(1)
      } else {
        Scroll() {
          Column({ space: 16 }) {
            Column({ space: 10 }) {
              Text('收货信息').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#183D32').width('100%')
              if (this.address) {
                Text(this.address.recipient + '  ' + this.address.phone).fontColor('#183D32').width('100%')
                Text(this.address.detail).fontColor('#59665E').width('100%')
              } else { Text('请先添加并选择收货地址').fontColor('#59665E').width('100%') }
              Button(this.address ? '更换 / 编辑地址' : '添加收货地址').backgroundColor('#EAF1E8').fontColor('#245C48')
                .enabled(!this.busy && this.ready).onClick(this.onAddresses)
            }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
            ForEach(this.items, (item: CartItem) => {
              Row({ space: 12 }) {
                Image($rawfile(item.product.image)).width(72).height(82).objectFit(ImageFit.Cover).borderRadius(10)
                Column({ space: 8 }) {
                  Text(item.product.name).fontSize(15).fontColor('#183D32')
                  Text('¥ ' + formatPrice(item.product.priceCents) + ' × ' + item.quantity).fontColor('#59665E').fontSize(13)
                  Text('小计 ¥ ' + formatPrice(item.product.priceCents * item.quantity)).fontColor('#B74728')
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
            }, (item: CartItem) => item.product.id)
            TextArea({ text: this.remark, placeholder: '订单备注（可选，最多200字）' }).maxLength(200).height(90)
              .enabled(!this.busy).onChange((v: string) => { this.remark = v; })
            Text('共 ' + cartQuantity(this.items) + ' 件 · 运费 ¥ 0.00 · 本地课程演示订单').fontSize(12).fontColor('#59665E')
            if (this.error) { Text(this.error).fontColor('#B74728').fontSize(13).width('100%') }
          }.padding(16).width('100%')
        }.align(Alignment.Top).width('100%').layoutWeight(1)
        Row({ space: 12 }) {
          Text('应付 ¥ ' + formatPrice(cartTotal(this.items))).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#B74728').layoutWeight(1)
          Button(this.busy ? '正在提交…' : '提交订单').height(46).backgroundColor('#245C48')
            .enabled(this.ready && !this.busy && this.address !== undefined && this.items.length > 0)
            .onClick(() => { this.submit(); })
        }.padding(16).width('100%').backgroundColor(Color.White)
      }
    }.width('100%').height('100%').backgroundColor('#F7F8F5')
  }
}
