import { common } from '@kit.AbilityKit';
import { openDatabase } from '../data/AppDatabase';
import { AddressRepository } from '../data/AddressRepository';
import { Address, addressError } from '../model/Address';
import { PageState } from '../viewmodel/AppNavigation';

@Component
export struct AddressBookView {
  userId: number = 0;
  pickMode: boolean = false;
  page: PageState = new PageState();
  editor: boolean = false;
  initialAddress?: Address;
  defaultForNew: boolean = false;
  onEdit: (address?: Address, defaultForNew?: boolean) => void = () => {};
  onDone: () => void = () => {};
  onPick: (address: Address) => void = () => {};
  onChanged: () => void = () => {};
  private repository?: AddressRepository;
  @State addresses: Address[] = [];
  @State editing: boolean = false;
  @State editingId: number = 0;
  @State recipient: string = '';
  @State phone: string = '';
  @State detail: string = '';
  @State isDefault: boolean = false;
  @State busy: boolean = true;
  @State error: string = '';
  aboutToAppear(): void {
    this.page.refresh = () => { this.load(); };
    if (this.editor) { this.edit(this.initialAddress); }
    this.load();
  }
  aboutToDisappear(): void { this.page.refresh = undefined; }
  private async load(): Promise<void> {
    this.busy = true; this.error = '';
    try {
      if (!this.repository) { this.repository = new AddressRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext)); }
      if (!this.editor) { this.addresses = await this.repository.list(this.userId); }
    } catch { this.error = '地址读取失败，请重试'; }
    finally { this.busy = false; }
  }
  private edit(address?: Address): void {
    this.editingId = address?.id || 0; this.recipient = address?.recipient || '';
    this.phone = address?.phone || ''; this.detail = address?.detail || '';
    this.isDefault = address?.isDefault || this.defaultForNew;
    this.error = ''; this.editing = true;
  }
  private async save(): Promise<void> {
    if (this.busy || !this.repository) { return; }
    this.error = addressError(this.recipient, this.phone, this.detail);
    if (this.error) { return; }
    this.busy = true;
    try {
      await this.repository.save(this.userId, { id: this.editingId, recipient: this.recipient, phone: this.phone,
        detail: this.detail, isDefault: this.isDefault });
      this.onChanged(); this.onDone();
    } catch { this.error = '地址保存失败，请重试'; }
    finally { this.busy = false; }
  }
  private async change(id: number, remove: boolean): Promise<void> {
    if (this.busy || !this.repository) { return; }
    this.busy = true; this.error = '';
    try {
      if (remove) { await this.repository.remove(this.userId, id); }
      else { await this.repository.makeDefault(this.userId, id); }
      this.addresses = await this.repository.list(this.userId); this.onChanged();
    } catch { this.error = '地址操作失败，请重试'; }
    finally { this.busy = false; }
  }
  build() {
    Column({ space: 12 }) {
      if (this.error) { Text(this.error).fontColor('#C8102E').fontSize(13).padding(12) }
      if (this.editing) {
        Scroll() {
          Column({ space: 14 }) {
            Text(this.editingId > 0 ? '编辑收货地址' : '新增收货地址').fontSize(23).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
            TextInput({ text: this.recipient, placeholder: '收件人（1—30字）' }).maxLength(30).enabled(!this.busy)
              .onChange((v: string) => { this.recipient = v; })
            TextInput({ text: this.phone, placeholder: '11位手机号码' }).type(InputType.PhoneNumber).maxLength(11).enabled(!this.busy)
              .onChange((v: string) => { this.phone = v; })
            TextArea({ text: this.detail, placeholder: '学校、校区、宿舍楼或详细门牌（至少5字）' }).height(110).maxLength(200).enabled(!this.busy)
              .onChange((v: string) => { this.detail = v; })
            Row() {
              Text('设为默认地址').fontColor('#2B1A17')
              Blank()
              Toggle({ type: ToggleType.Switch, isOn: this.isDefault }).enabled(!this.busy)
                .onChange((v: boolean) => { this.isDefault = v; })
            }.width('100%')
            Text('每个账号保留一个默认地址，当前默认地址需通过选择其他地址来更换。').fontSize(12).fontColor('#6B5E59')
            Button(this.busy ? '正在保存…' : '保存地址').width('100%').height(46).backgroundColor('#C8102E')
              .enabled(!this.busy).onClick(() => { this.save(); })
          }.padding(20).width('100%')
        }.layoutWeight(1).width('100%').align(Alignment.Top)
      } else {
        if (this.addresses.length === 0) {
          Text(this.busy ? '正在读取地址…' : '还没有收货地址，先添加一个吧').fontColor('#6B5E59').padding(20)
        }
        List({ space: 12 }) {
          ForEach(this.addresses, (address: Address) => {
            ListItem() {
              Column({ space: 12 }) {
                Row() {
                  Text(address.recipient + '  ' + address.phone).fontSize(16).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
                  Blank()
                  if (address.isDefault) { Text('默认').fontSize(12).fontColor('#C8102E') }
                }.width('100%')
                Text(address.detail).fontSize(14).fontColor('#6B5E59').width('100%')
                Row({ space: 8 }) {
                  if (!address.isDefault) {
                    Button('设为默认').fontSize(12).backgroundColor('#F9EBED').fontColor('#C8102E')
                      .enabled(!this.busy).onClick(() => { this.change(address.id, false); })
                  }
                  Blank()
                  Button('编辑').fontSize(12).backgroundColor('#F9EBED').fontColor('#C8102E').enabled(!this.busy)
                    .onClick(() => { this.onEdit(address); })
                  Button('删除').fontSize(12).fontColor('#6B5E59').backgroundColor(Color.Transparent).enabled(!this.busy)
                    .onClick(() => {
                      AlertDialog.show({ title: '删除地址', message: '历史订单中的收货地址不会改变。确定删除？',
                        primaryButton: { value: '取消', action: () => {} },
                        secondaryButton: { value: '删除', action: () => { this.change(address.id, true); } } });
                    })
                }.width('100%')
                if (this.pickMode) {
                  Button('送到这里').width('100%').backgroundColor('#C8102E').enabled(!this.busy).onClick(() => { this.onPick(address); })
                }
              }.padding(16).backgroundColor(Color.White).borderRadius(14)
            }
          }, (a: Address) => a.id + ':' + a.recipient + ':' + a.phone + ':' + a.detail + ':' + a.isDefault)
        }.layoutWeight(1).width('100%').padding({ left: 16, right: 16 })
        if (this.error) { Button('重新读取').enabled(!this.busy).onClick(() => { this.load(); }) }
        Button('新增地址').width('90%').height(46).backgroundColor('#C8102E').enabled(!this.busy && this.repository !== undefined)
          .onClick(() => { this.onEdit(undefined, this.addresses.length === 0); }).margin({ bottom: 16 })
      }
    }.width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
