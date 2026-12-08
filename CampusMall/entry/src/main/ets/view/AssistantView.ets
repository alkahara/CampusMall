import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { askAssistant } from '../service/AssistantService';
import { ChatMessage, OrderSummary, AssistantReply } from '../model/Assistant';
import { Product, formatPrice } from '../model/Product';
import { PRODUCTS } from '../data/Catalog';
import { openDatabase } from '../data/AppDatabase';
import { OrderRepository } from '../data/OrderRepository';
import { Order } from '../model/Order';
import { ProductCard } from './ProductCard';
@Component
export struct AssistantView {
  @Prop @Watch('accountChanged') userId: number = 0;
  private generation: number = 0;
  onOpen: (product: Product) => void = () => {};
  onOrders: () => void = () => {};
  private scroller: Scroller = new Scroller();
  private settings?: preferences.Preferences;
  @State endpoint: string = 'http://127.0.0.1:8787';
  @State editing: boolean = false;
  @State messages: ChatMessage[] = [];
  @State input: string = '';
  @State busy: boolean = false;
  @State error: string = '';
  @State reply?: AssistantReply = undefined;
  @State products: Product[] = [];
  aboutToAppear(): void { this.loadSettings(); }
  private accountChanged(): void { this.generation++; this.messages = []; this.reply = undefined; this.products = []; this.input = ''; this.error = ''; this.busy = false; }
  private async loadSettings(): Promise<void> {
    try {
      this.settings = await preferences.getPreferences(this.getUIContext().getHostContext() as common.UIAbilityContext, 'campusmall_assistant');
      this.endpoint = await this.settings.get('endpoint', this.endpoint) as string;
    } catch { this.error = '服务地址读取失败，可以手动设置'; }
  }
  private async saveSettings(): Promise<void> {
    if (!/^https?:\/\/[^\s]+$/.test(this.endpoint.trim())) { this.error = '请输入有效的服务地址'; return; }
    try { this.endpoint = this.endpoint.trim(); await this.settings?.put('endpoint', this.endpoint); await this.settings?.flush(); this.editing = false; this.error = ''; }
    catch { this.error = '地址保存失败，请重试'; }
  }
  private async send(text: string): Promise<void> {
    if (this.busy || !text.trim()) { return; }
    const generation = ++this.generation;
    this.busy = true; this.error = ''; this.reply = undefined; this.products = []; this.input = '';
    const next: ChatMessage[] = this.messages.concat([{ role: 'user', content: text.trim() }]);
    this.messages = next;
    try {
      let orders: OrderSummary[] = [];
      if (this.userId > 0) {
        const list = await new OrderRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext)).list(this.userId);
        orders = list.slice(0,20).map((o: Order): OrderSummary => ({ id: o.id, status: o.status, totalCents: o.totalCents }));
      }
      const result = await askAssistant(this.endpoint, next.slice(-12), orders);
      if (generation !== this.generation) { return; }
      this.reply = result;
      this.products = result.productIds.map((id: string) => PRODUCTS.find((p: Product) => p.id === id))
        .filter((p: Product | undefined) => p !== undefined) as Product[];
      this.messages = next.concat([{ role: 'assistant', content: result.reply }]);
      this.scroller.scrollEdge(Edge.Bottom);
    } catch (error) { if (generation !== this.generation) { return; } this.error = (error as Error).message || '连接失败，请检查助手服务是否启动'; this.input = text; this.messages = next.slice(0,-1); }
    finally { if (generation === this.generation) { this.busy = false; } }
  }
  build() {
    Column({ space: 10 }) {
      Row() {
        Text('DeepSeek · 校园购物助手').fontSize(14).fontColor('#245C48').layoutWeight(1)
        Button('连接设置').fontSize(11).enabled(!this.busy).onClick(() => { this.editing = !this.editing; })
        Button('清空').fontSize(11).enabled(!this.busy).onClick(() => { this.messages = []; this.reply = undefined; this.products = []; this.error = ''; })
      }.padding({ left: 16, right: 16 }).width('100%')
      if (this.editing) {
        TextInput({text:this.endpoint,placeholder:'助手后端地址'}).onChange((v:string)=>{this.endpoint=v;})
        Button('保存服务地址').onClick(()=>{this.saveSettings();})
      }
      Scroll(this.scroller) {
        Column({ space: 14 }) {
          if (this.messages.length === 0) {
            Text('预算有限，也能挑到喜欢的').fontSize(23).fontWeight(FontWeight.Bold).fontColor('#183D32')
            Text('可以帮你挑商品、查订单、了解模拟售后流程。').fontSize(14).fontColor('#59665E')
            Button('200元以内有什么宿舍好物？').enabled(!this.busy).onClick(()=>{this.send('推荐单件200元以内的宿舍好物');})
            Button('200元配一套书桌用品').enabled(!this.busy).onClick(()=>{this.send('总预算200元，配一套书桌用品');})
            Button('订单与售后帮助').enabled(!this.busy).onClick(()=>{this.send('我想查看订单，并了解如何申请售后');})
          }
          ForEach(this.messages, (message: ChatMessage) => {
            Text((message.role === 'user' ? '我：' : '助手：') + message.content).fontSize(15).lineHeight(24)
              .fontColor('#183D32').padding(14).width('100%').backgroundColor(message.role === 'user' ? '#EAF1E8' : Color.White).borderRadius(12)
          }, (message: ChatMessage, index: number) => String(index))
          if (this.busy) { Text('正在思考…').fontColor('#59665E') }
          ForEach(this.products, (product: Product) => { ProductCard({product:product,onOpen:this.onOpen}) }, (product: Product)=>product.id)
          if (this.products.length > 0) {
            Text('推荐商品各1件，合计 ¥ ' + formatPrice(this.products.reduce((sum:number,p:Product)=>sum+p.priceCents,0)))
              .fontSize(14).fontColor('#B74728')
            if (this.reply && this.reply.budgetCents >= 0) {
              Text((this.reply.budgetMode === 'total' ? '整套预算 ¥ ' : '单件预算 ¥ ') + formatPrice(this.reply.budgetCents)).fontSize(12).fontColor('#59665E')
            }
          }
          if (this.reply?.showOrders) { Button('查看我的订单 / 售后').backgroundColor('#245C48').onClick(this.onOrders) }
          if (this.error) { Text(this.error).fontColor('#B74728').fontSize(13) }
        }.padding(16).width('100%').alignItems(HorizontalAlign.Start)
      }.align(Alignment.Top).width('100%').layoutWeight(1)
      Text('联网后发送对话及订单号、状态、金额摘要，不发送收货地址。AI建议仅供参考。').fontSize(10).fontColor('#59665E').padding({left:16,right:16})
      Row({ space: 8 }) {
        TextInput({text:this.input,placeholder:'说说预算或遇到的问题'}).maxLength(1000).layoutWeight(1).enabled(!this.busy)
          .onChange((v:string)=>{this.input=v;}).onSubmit(()=>{this.send(this.input);})
        Button('发送').backgroundColor('#245C48').enabled(!this.busy&&this.input.trim().length>0).onClick(()=>{this.send(this.input);})
      }.padding({left:16,right:16,bottom:10}).width('100%')
    }.width('100%').height('100%').backgroundColor('#F7F8F5')
  }
}
