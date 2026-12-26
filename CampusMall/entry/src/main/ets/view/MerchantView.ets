import { ManagementView } from './ManagementView';
import { shopById } from '../data/Shops';
import { authService } from '../service/AuthService';
import { common } from '@kit.AbilityKit';
import { openDatabase } from '../data/AppDatabase';
import { CommerceRepository, MerchantOrder } from '../data/CommerceRepository';
import { orderStatus } from '../model/Order';
import { formatPrice } from '../model/Product';
import { SupportView } from './SupportView';
@Component
export struct MerchantView {
  userId: number = 0;
  onLogout: () => void = () => {};
  @State orders: MerchantOrder[] = [];
  @State tab: number = 0;
  @State managingProducts: boolean = false;
  @State filter: string = 'all';
  @State keyword: string = '';
  @State selected?: MerchantOrder = undefined;
  @State chatting: boolean = false;
  @State carrier: string = '';
  @State tracking: string = '';
  @State response: string = '';
  @State error: string = '';
  @State busy: boolean = false;
  private repository?: CommerceRepository;
  aboutToAppear(): void { this.refresh(); }
  private async refresh(): Promise<void> {
    this.error = '';
    try {
      this.repository = new CommerceRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
      this.orders = await this.repository.orders();
      if (this.selected) { this.selected = this.orders.find(order => order.id === this.selected?.id); }
    } catch (error) { this.error = (error as Error).message; }
  }
  private async operate(action: string): Promise<void> {
    if (this.busy || !this.repository || !this.selected) { return; }
    this.busy = true; this.error = '';
    try {
      if (action === 'ship') { await this.repository.ship(this.selected.id, this.carrier, this.tracking); }
      else { await this.repository.resolve(this.selected.id, action === 'approve', this.response); }
      this.carrier = ''; this.tracking = ''; this.response = ''; await this.refresh();
    } catch (error) { this.error = (error as Error).message; }
    finally { this.busy = false; }
  }
  private visible(): MerchantOrder[] {
    return this.orders.filter(order => order.id.includes(this.keyword.trim()) &&
      (this.tab === 1 ? !!order.refundStatus : this.tab === 2 ? !!order.lastMessage : this.filter === 'all' || order.status === this.filter));
  }
  build() {
    Column({ space: 12 }) {
      Row() {
        Text(shopById(authService.user?.shopId).name + ' · 商家').fontSize(24).fontWeight(FontWeight.Bold).layoutWeight(1)
        Button('退出登录').enabled(!this.busy).onClick(this.onLogout)
      }.width('100%')
      if (this.error) { Text(this.error).fontColor('#C8102E') }
      Button(this.managingProducts ? '返回订单工作台' : '商品管理').onClick(() => { this.managingProducts = !this.managingProducts; })
      if (this.managingProducts) {
        ManagementView({ mode: 'merchant', onBack: () => { this.managingProducts = false; } }).layoutWeight(1)
      } else if (this.selected && this.chatting) {
        Button('返回').onClick(() => { this.chatting = false; this.refresh(); })
        SupportView({ orderId: this.selected.id, userId: this.userId }).layoutWeight(1)
      } else if (this.selected) {
        Button('返回列表').enabled(!this.busy).onClick(() => { this.selected = undefined; this.refresh(); })
        Scroll() {
          Column({ space: 16 }) {
            Text(orderStatus(this.selected.status)).fontSize(22).fontColor('#C8102E')
            Text('订单号：' + this.selected.id).fontSize(12)
            Text(this.selected.items).fontSize(16)
            Text('¥ ' + formatPrice(this.selected.totalCents)).fontSize(22)
            Text(this.selected.recipient).width('100%')
            Text(this.selected.address).width('100%')
            if (this.selected.trackingNumber) { Text(this.selected.carrier + '：' + this.selected.trackingNumber) }
            if (this.selected.refundStatus) {
              Text('退款：' + (this.selected.refundStatus === 'pending' ? '待处理' : this.selected.refundStatus === 'approved' ? '已同意' : '已拒绝'))
              Text(this.selected.reason)
              if (this.selected.response) { Text('处理说明：' + this.selected.response) }
            }
            if (this.selected.refundStatus === 'pending' && this.selected.status === 'paid') {
              TextArea({ text: this.response, placeholder: '处理说明，拒绝时必填' }).maxLength(200).height(100).onChange((value: string) => { this.response = value; })
              Button('同意退款').enabled(!this.busy).onClick(() => {
                AlertDialog.show({ title: '同意整单退款', message: '确认后订单关闭，消费金额从原支付月份扣除。', primaryButton: { value: '返回', action: () => {} }, secondaryButton: { value: '确认退款', action: () => { this.operate('approve'); } } });
              })
              Button('拒绝退款').enabled(!this.busy && !!this.response.trim()).onClick(() => { this.operate('reject'); })
            } else if (this.selected.status === 'paid') {
              TextInput({ text: this.carrier, placeholder: '承运公司' }).maxLength(30).onChange((value: string) => { this.carrier = value; })
              TextInput({ text: this.tracking, placeholder: '快递单号' }).maxLength(40).onChange((value: string) => { this.tracking = value; })
              Button('确认发货').enabled(!this.busy).backgroundColor('#C8102E').onClick(() => { this.operate('ship'); })
            }
            Button('联系用户').onClick(() => { this.chatting = true; })
          }.padding(16).width('100%').alignItems(HorizontalAlign.Start)
        }.layoutWeight(1).width('100%')
      } else {
        Text('待发货 ' + this.orders.filter(order => order.status === 'paid').length + '  ·  待处理退款 ' + this.orders.filter(order => order.refundStatus === 'pending').length + '  ·  未读咨询 ' + this.orders.reduce((sum, order) => sum + order.unread, 0)).fontSize(12)
        Row({ space: 12 }) {
          ForEach(['订单', '售后', '咨询'], (label: string, index: number) => {
            Button(label).backgroundColor(this.tab === index ? '#C8102E' : '#6B5E59').onClick(() => { this.tab = index; this.refresh(); })
          })
          Button('刷新').onClick(() => { this.refresh(); })
        }
        Search({ value: this.keyword, placeholder: '搜索订单编号' }).onChange((value: string) => { this.keyword = value; })
        if (this.tab === 0) {
          Row({ space: 4 }) {
            ForEach(['all', 'paid', 'shipped', 'completed'], (value: string) => {
              Button(value === 'all' ? '全部' : orderStatus(value)).fontSize(12)
                .backgroundColor(this.filter === value ? '#C8102E' : '#6B5E59').onClick(() => { this.filter = value; })
            })
          }
        }
        List({ space: 12 }) {
          ForEach(this.visible(), (order: MerchantOrder) => {
            ListItem() {
              Column({ space: 10 }) {
                Text(orderStatus(order.status) + (order.unread > 0 ? ' · 未读 ' + order.unread : '')).fontColor('#C8102E')
                Text(order.id).fontSize(11)
                Text(order.items).fontSize(14)
                if (this.tab === 2) { Text(order.lastMessage).fontSize(13).fontColor('#6B5E59') }
                Text('¥ ' + formatPrice(order.totalCents))
                Button(this.tab === 2 ? '查看咨询' : '处理订单').onClick(() => { this.selected = order; this.chatting = this.tab === 2; this.response = ''; this.carrier = ''; this.tracking = ''; })
              }.alignItems(HorizontalAlign.Start).padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
            }
          }, (order: MerchantOrder) => order.id + ':' + order.status + ':' + order.refundStatus + ':' + order.unread)
        }.layoutWeight(1).width('100%')
      }
    }.padding(16).width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
