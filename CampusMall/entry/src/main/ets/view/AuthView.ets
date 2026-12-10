import { authService } from '../service/AuthService';
import { accountError, passwordError, nicknameError } from '../service/AuthValidation';
import { User } from '../model/User';
import { ClickGate } from '../viewmodel/AppNavigation';

@Component
export struct AuthView {
  private clicks: ClickGate = new ClickGate();
  onSuccess: (user: User) => void = () => {};
  @State registering: boolean = false;
  @State account: string = '';
  @State nickname: string = '';
  @State password: string = '';
  @State confirmation: string = '';
  @State error: string = '';
  @State notice: string = '';
  @State submitted: boolean = false;
  @State busy: boolean = false;

  private async submit(): Promise<void> {
    if (this.busy) { return; }
    this.submitted = true; this.error = ''; this.notice = '';
    if (accountError(this.account) || (this.registering && (nicknameError(this.nickname) ||
      passwordError(this.password) || this.password !== this.confirmation)) || this.password.length === 0) { return; }
    this.busy = true;
    try {
      if (this.registering) {
        await authService.register(this.account, this.nickname, this.password, this.confirmation);
        this.registering = false; this.password = ''; this.confirmation = '';
        this.submitted = false; this.notice = '注册成功，请使用新账号登录';
      } else { this.onSuccess(await authService.login(this.account, this.password)); this.password = ''; }
    } catch (error) { this.error = (error as Error).message || '操作失败，请重试'; }
    finally { this.busy = false; }
  }
  build() {
    Scroll() {
      Column({ space: 16 }) {
        Text(this.registering ? '认识一下，校园新朋友' : '欢迎回到校园好物')
          .fontSize(25).fontWeight(FontWeight.Bold).fontColor('#2B1A17').width('100%')
        Text('本地演示账号 · 数据仅保存在当前设备').fontSize(13).fontColor('#6B5E59').width('100%')
        Column({ space: 8 }) {
          Text('账号').width('100%').fontColor('#2B1A17')
          TextInput({ text: this.account, placeholder: '4—20位，以字母开头' }).id('auth-account')
            .maxLength(20).height(48).enabled(!this.busy).onChange((v: string) => { this.account = v; this.error = ''; })
          if (this.submitted && accountError(this.account).length > 0) {
            Text(accountError(this.account)).fontSize(12).fontColor('#C8102E').width('100%')
          }
          if (this.registering) {
            Text('昵称').width('100%').fontColor('#2B1A17')
            TextInput({ text: this.nickname, placeholder: '怎么称呼你' }).id('auth-nickname').maxLength(20)
              .height(48).enabled(!this.busy).onChange((v: string) => { this.nickname = v; })
            if (this.submitted && nicknameError(this.nickname).length > 0) {
              Text(nicknameError(this.nickname)).fontSize(12).fontColor('#C8102E').width('100%')
            }
          }
          Text('密码').width('100%').fontColor('#2B1A17')
          TextInput({ text: this.password, placeholder: this.registering ? '8—64位，包含字母和数字' : '请输入密码' })
            .id('auth-password').type(InputType.Password).showPasswordIcon(true).maxLength(64).height(48)
            .enabled(!this.busy).onChange((v: string) => { this.password = v; this.error = ''; })
          if (this.submitted && (this.registering ? passwordError(this.password).length > 0 : this.password.length === 0)) {
            Text(this.registering ? passwordError(this.password) : '请输入密码').fontSize(12).fontColor('#C8102E').width('100%')
          }
          if (this.registering) {
            Text('确认密码').width('100%').fontColor('#2B1A17')
            TextInput({ text: this.confirmation, placeholder: '再次输入密码' }).id('auth-confirmation')
              .type(InputType.Password).showPasswordIcon(true).maxLength(64).height(48).enabled(!this.busy)
              .onChange((v: string) => { this.confirmation = v; })
            if (this.submitted && this.password !== this.confirmation) {
              Text('两次输入的密码不一致').fontSize(12).fontColor('#C8102E').width('100%')
            }
          }
        }.padding(20).backgroundColor(Color.White).borderRadius(16)
        if (this.error.length > 0) { Text(this.error).id('auth-error').fontSize(12).fontColor('#C8102E').width('100%') }
        if (this.notice.length > 0) { Text(this.notice).id('auth-notice').fontColor('#C8102E').fontSize(14) }
        Button(this.busy ? '正在处理…' : (this.registering ? '注册账号' : '登录'))
          .id('auth-submit').width('100%').height(48).backgroundColor('#C8102E').enabled(!this.busy)
          .onClick(() => { this.submit(); })
        Button(this.registering ? '已有账号，去登录' : '没有账号？注册一个').id('auth-toggle')
          .fontColor('#C8102E').backgroundColor(Color.Transparent).enabled(!this.busy)
          .onClick(() => {
            if (!this.clicks.allow('auth-mode')) { return; }
            this.registering = !this.registering; this.password = ''; this.confirmation = '';
            this.error = ''; this.notice = ''; this.submitted = false;
          })
      }.padding(24).width('100%')
    }.align(Alignment.Top).width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
