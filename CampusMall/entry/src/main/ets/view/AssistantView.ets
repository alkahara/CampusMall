import { BudgetRepository, monthKey } from '../data/BudgetRepository';
import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { askAssistant } from '../service/AssistantService';
import { ChatMessage, AssistantMessage, OrderSummary } from '../model/Assistant';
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
  private messageId: number = 0;
  onOpen: (product: Product) => void = () => {};
  onOrders: () => void = () => {};
  private scroller: Scroller = new Scroller();
  private settings?: preferences.Preferences;
  @State endpoint: string = 'http://127.0.0.1:8787';
  @State messages: AssistantMessage[] = [];
  @State input: string = '';
  @State busy: boolean = false;
  @State error: string = '';
  aboutToAppear(): void { this.loadSettings(); }
  private accountChanged(): void { this.generation++; this.messages = []; this.input = ''; this.error = ''; this.busy = false; }
  private async loadSettings(): Promise<void> {
    try {
      this.settings = await preferences.getPreferences(this.getUIContext().getHostContext() as common.UIAbilityContext, 'campusmall_assistant');
      this.endpoint = await this.settings.get('endpoint', this.endpoint) as string;
    } catch { this.error = '助手配置读取失败，请重启应用后重试'; }
  }
  private async send(text: string): Promise<void> {
    if (this.busy || !text.trim()) { return; }
    const generation = ++this.generation;
    this.busy = true; this.error = ''; this.input = '';
    const next: AssistantMessage[] = this.messages.concat([{
      id: ++this.messageId, role: 'user', content: text.trim(), products: [],
      budgetCents: -1, budgetMode: 'single', showOrders: false
    }]);
    this.messages = next;
    try {
      let orders: OrderSummary[] = [];
      let remainingBudget: number = -1;
      if (this.userId > 0) {
        const list = await new OrderRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext)).list(this.userId);
        const budgetRepo = new BudgetRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
        const now = new Date();
        const budget = await budgetRepo.amount(this.userId, monthKey(now));
        if (budget > 0) {
          remainingBudget = Math.max(0, budget - await budgetRepo.spend(this.userId, new Date(now.getFullYear(), now.getMonth(), 1).getTime(), new Date(now.getFullYear(), now.getMonth()+1, 1).getTime()));
        }
        orders = list.slice(0,20).map((o: Order): OrderSummary => ({ id: o.id, status: o.status, totalCents: o.totalCents }));
      }
      const context: ChatMessage[] = next.slice(-12).map((message: AssistantMessage): ChatMessage => ({
        role: message.role, content: message.content
      }));
      const result = await askAssistant(this.endpoint, context, orders, remainingBudget);
      if (generation !== this.generation) { return; }
      const products = result.productIds.map((id: string) => PRODUCTS.find((p: Product) => p.id === id))
        .filter((p: Product | undefined) => p !== undefined) as Product[];
      this.messages = next.concat([{
        id: ++this.messageId, role: 'assistant', content: result.reply, products: products,
        budgetCents: result.budgetCents, budgetMode: result.budgetMode, showOrders: result.showOrders
      }]);
      this.scroller.scrollEdge(Edge.Bottom);
    } catch (error) { if (generation !== this.generation) { return; } this.error = (error as Error).message || '连接失败，请检查助手服务是否启动'; this.input = text; this.messages = next.slice(0,-1); }
    finally { if (generation === this.generation) { this.busy = false; } }
  }
  @Builder
  suggestion(label: string, prompt: string) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 12 }) {
        Text(label).fontSize(15).fontColor('#2B1A17').layoutWeight(1).textAlign(TextAlign.Start)
        Image($rawfile('icons/arrow.svg')).width(16).height(16)
      }.width('100%')
    }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: 16 })
      .backgroundColor(Color.White).border({ width: 1, color: '#E8DFD9' }).borderRadius(14)
      .enabled(!this.busy).onClick(() => { this.send(prompt); })
  }
  build() {
    Column() {
      if (this.messages.length > 0) {
        Row() {
          Blank()
          Button('清空对话', { type: ButtonType.Normal }).fontSize(12).fontColor('#6B5E59')
            .backgroundColor(Color.Transparent).height(40).borderRadius(8).enabled(!this.busy)
            .onClick(() => { this.messages = []; this.error = ''; })
        }.padding({ left: 16, right: 8 }).width('100%')
      }
      Scroll(this.scroller) {
        Column({ space: 14 }) {
          if (this.messages.length === 0) {
            Column({ space: 12 }) {
              Image($rawfile('icons/assistant.svg')).width(32).height(32)
                .padding(12).size({ width: 56, height: 56 }).backgroundColor('#F9EBED').borderRadius(18)
              Text('今天想淘点什么？').fontSize(26).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
              Text('告诉我预算和用途，\n帮你在悦集挑选合适的好物。').fontSize(15).lineHeight(24).fontColor('#6B5E59')
            }.alignItems(HorizontalAlign.Start).width('100%').padding({ top: 24, bottom: 24 })
            Column({ space: 10 }) {
              Text('试着这样问').fontSize(12).fontColor('#6B5E59').margin({ bottom: 2 })
              this.suggestion('200 元以内，有什么宿舍好物？', '推荐单件200元以内的宿舍好物')
              this.suggestion('200 元，怎么配齐书桌用品？', '总预算200元，配一套书桌用品')
              this.suggestion('查订单、了解售后流程', '我想查看订单，并了解如何申请售后')
            }.width('100%').alignItems(HorizontalAlign.Start)
          }
          ForEach(this.messages, (message: AssistantMessage) => {
            Column({ space: 14 }) {
              Column({ space: 6 }) {
                Text(message.role === 'user' ? '我' : '购物助手').fontSize(11).fontColor('#6B5E59')
                Text(message.content).fontSize(15).lineHeight(24).fontColor('#2B1A17').width('100%')
              }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
                .backgroundColor(message.role === 'user' ? '#F9EBED' : Color.White).borderRadius(14)
              ForEach(message.products, (product: Product) => {
                ProductCard({product:product,onOpen:this.onOpen})
              }, (product: Product) => product.id)
              if (message.products.length > 0) {
                Text('共推荐' + message.products.length + '件商品，合计' + formatPrice(message.products.reduce((sum:number,p:Product)=>sum+p.priceCents,0)) + '元')
                  .fontSize(14).fontColor('#C8102E')
              }
              if (message.showOrders) { Button('查看我的订单 / 售后').backgroundColor('#C8102E').onClick(this.onOrders) }
            }.width('100%').alignItems(HorizontalAlign.Start)
          }, (message: AssistantMessage) => String(message.id))
          if (this.busy) { Text('正在帮你找好物…').fontSize(13).fontColor('#6B5E59') }
          if (this.error) { Text(this.error).fontColor('#C8102E').fontSize(13) }
        }.padding({ left: 20, right: 20, bottom: 20 }).width('100%').alignItems(HorizontalAlign.Start)
      }.align(Alignment.Top).width('100%').layoutWeight(1)
      Column({ space: 10 }) {
        Text('AI 建议仅供参考').fontSize(11).fontColor('#6B5E59')
        Row({ space: 8 }) {
          TextInput({ text: this.input, placeholder: '说说预算、用途，或订单问题…' })
            .maxLength(1000).layoutWeight(1).enabled(!this.busy).fontSize(14).height(44)
            .backgroundColor(Color.Transparent).padding({ left: 8, right: 0 })
            .onChange((v: string) => { this.input = v; }).onSubmit(() => { this.send(this.input); })
          Button(this.busy ? '思考中' : '发送', { type: ButtonType.Normal })
            .fontSize(14).fontWeight(FontWeight.Medium).height(40).borderRadius(12)
            .backgroundColor('#C8102E').enabled(!this.busy && this.input.trim().length > 0)
            .onClick(() => { this.send(this.input); })
        }.padding(6).width('100%').backgroundColor(Color.White)
          .border({ width: 1, color: '#E8DFD9' }).borderRadius(18)
      }.padding({ left: 16, right: 16, top: 8, bottom: 12 }).width('100%')
    }.width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
