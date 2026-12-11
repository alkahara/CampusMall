import { common } from '@kit.AbilityKit';
import { openDatabase } from '../data/AppDatabase';
import { CommerceRepository, SupportMessage } from '../data/CommerceRepository';
@Component
export struct SupportView {
  orderId: string = '';
  userId: number = 0;
  @State messages: SupportMessage[] = [];
  @State text: string = '';
  @State error: string = '';
  @State busy: boolean = false;
  private repository?: CommerceRepository;
  aboutToAppear(): void { this.refresh(); }
  private async refresh(): Promise<void> {
    this.error = '';
    try {
      this.repository = new CommerceRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
      this.messages = await this.repository.messages(this.orderId);
    } catch (error) { this.error = (error as Error).message; }
  }
  private async send(): Promise<void> {
    if (this.busy || !this.repository) { return; }
    this.busy = true; this.error = '';
    try { await this.repository.send(this.orderId, this.text); this.text = ''; await this.refresh(); }
    catch (error) { this.error = (error as Error).message; }
    finally { this.busy = false; }
  }
  build() {
    Column({ space: 12 }) {
      Text('悦集客服').fontSize(20).fontWeight(FontWeight.Bold)
      Text('订单：' + this.orderId).fontSize(11).fontColor('#6B5E59')
      Button('刷新消息').onClick(() => { this.refresh(); })
      if (this.error) { Text(this.error).fontColor('#C8102E') }
      if (this.messages.length === 0) { Text('有任何订单问题，都可以在这里留言。').fontColor('#6B5E59') }
      List({ space: 12 }) {
        ForEach(this.messages, (message: SupportMessage) => {
          ListItem() {
            Column({ space: 8 }) {
              Text(message.senderId === this.userId ? '我' : '对方').fontSize(12).fontColor('#C8102E')
              Text(message.body).fontSize(15).width('100%')
              Text(new Date(message.createdAt).toLocaleString()).fontSize(11).fontColor('#6B5E59')
            }.padding(14).width('100%').alignItems(HorizontalAlign.Start)
              .backgroundColor(message.senderId === this.userId ? '#F9EBED' : Color.White).borderRadius(12)
          }
        }, (message: SupportMessage) => String(message.id))
      }.layoutWeight(1).width('100%')
      TextArea({ text: this.text, placeholder: '请输入消息（最多500字）' }).maxLength(500).height(90)
        .onChange((value: string) => { this.text = value; })
      Button(this.busy ? '发送中…' : '发送').width('100%').backgroundColor('#C8102E')
        .enabled(!this.busy && this.text.trim().length > 0).onClick(() => { this.send(); })
    }.padding(16).width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
