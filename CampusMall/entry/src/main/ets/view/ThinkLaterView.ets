import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { PRODUCTS } from '../data/Catalog';
import { Product, formatPrice } from '../model/Product';
import { PurchaseBudget } from './PurchaseBudget';
import { PageState } from '../viewmodel/AppNavigation';
import { openDatabase } from '../data/AppDatabase';
import { BudgetRepository, BudgetSnapshot, monthKey } from '../data/BudgetRepository';
interface Consideration { id: string; savedAt: number; decideAt: number; }
@Component
export struct ThinkLaterButton {
  userId: number = 0;
  productId: string = '';
  onChanged: () => void = () => {};
  @State saving: boolean = false;
  private async save(days: number): Promise<void> {
    if (this.saving) { return; }
    this.saving = true;
    try {
      const store = await preferences.getPreferences(this.getUIContext().getHostContext() as common.UIAbilityContext, 'campusmall_think_later');
      const key = 'user_' + this.userId;
      const entries = JSON.parse(await store.get(key, '[]') as string) as Consideration[];
      if (!entries.some((entry: Consideration) => entry.id === this.productId)) {
        entries.push({ id: this.productId, savedAt: Date.now(), decideAt: Date.now() + days * 86400000 });
        await store.put(key, JSON.stringify(entries)); await store.flush();
        this.onChanged();
      }
      this.getUIContext().getPromptAction().showToast({ message: '已放入“先想想”，可在我的页面查看' });
    } catch { this.getUIContext().getPromptAction().showToast({ message: '保存失败，请重试' }); }
    finally { this.saving = false; }
  }
  build() {
    Button({ type: ButtonType.Normal }) {
      Row() {
        Column({ space: 4 }) {
          Text('还没想好？').fontSize(14).fontColor('#2B1A17')
          Text('放一放，晚点再决定').fontSize(12).fontColor('#6B5E59')
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Text('先想想').fontSize(14).fontWeight(FontWeight.Medium).fontColor('#C8102E')
        Image($rawfile('icons/arrow.svg')).width(16).height(16).margin({ left: 6 })
      }.width('100%')
    }.width('100%').height(48).padding(0).borderRadius(8).backgroundColor(Color.Transparent)
      .enabled(!this.saving).onClick(() => {
        if (this.userId <= 0) { this.getUIContext().getPromptAction().showToast({ message: '请先登录后使用“先想想”' }); return; }
        AlertDialog.show({ title: '给自己一点考虑时间', message: '加入清单，不会下单。到期后在清单内提醒你重新考虑。',
          primaryButton: { value: '明天再看', action: () => { this.save(1); } },
          secondaryButton: { value: '3天后再看', action: () => { this.save(3); } } });
      })
  }
}
@Component
export struct ThinkLaterView {
  userId: number = 0;
  page: PageState = new PageState();
  onChanged: () => void = () => {};
  onOpen: (product: Product) => void = () => {};
  @State entries: Consideration[] = [];
  @State error: string = '';
  @State busy: boolean = false;
  @State snapshot?: BudgetSnapshot = undefined;
  private store?: preferences.Preferences;
  private budgetRepo?: BudgetRepository;
  aboutToAppear(): void { this.page.refresh = () => { this.load(); }; this.load(); }
  aboutToDisappear(): void { this.page.refresh = undefined; }
  private async load(): Promise<void> {
    if (this.busy) { return; }
    this.busy = true; this.error = '';
    try {
      if (!this.store) { this.store = await preferences.getPreferences(this.getUIContext().getHostContext() as common.UIAbilityContext, 'campusmall_think_later'); }
      const entries = JSON.parse(await this.store.get('user_' + this.userId, '[]') as string) as Consideration[];
      try {
        if (!this.budgetRepo) { this.budgetRepo = new BudgetRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext)); }
        const now = new Date();
        this.snapshot = { budget: await this.budgetRepo.amount(this.userId, monthKey(now)),
          spent: await this.budgetRepo.spend(this.userId, new Date(now.getFullYear(), now.getMonth(), 1).getTime(), new Date(now.getFullYear(), now.getMonth() + 1, 1).getTime()) };
      } catch { this.snapshot = { budget: 0, spent: 0, error: true }; }
      this.entries = entries;
    } catch { this.error = '清单读取失败'; }
    finally { this.busy = false; }
  }
  private async update(entries: Consideration[]): Promise<boolean> {
    if (this.busy || !this.store) { return false; }
    this.busy = true;
    try {
      await this.store.put('user_' + this.userId, JSON.stringify(entries)); await this.store.flush();
      this.entries = entries; this.error = ''; this.onChanged(); return true;
    }
    catch { this.error = '保存失败，请重试'; return false; }
    finally { this.busy = false; }
  }
  private decisionMessage(productId: string): string {
    const entry = this.entries.find((item: Consideration) => item.id === productId);
    if (!entry) { return ''; }
    return Date.now() >= entry.decideAt ? '考虑时间到了，现在还需要它吗？' :
      '再给自己一点时间：' + new Date(entry.decideAt).toLocaleDateString() + '再看';
  }
  private async postpone(productId: string): Promise<void> {
    if (this.busy || !this.store) { return; }
    const entry = this.entries.find((item: Consideration) => item.id === productId);
    if (!entry) { return; }
    const decideAt = Math.max(Date.now(), entry.decideAt) + 3 * 86400000;
    const entries = this.entries.map((item: Consideration): Consideration => item.id === productId ?
      { id: item.id, savedAt: item.savedAt, decideAt: decideAt } : item);
    if (await this.update(entries)) {
      this.getUIContext().getPromptAction().showToast({ message: '已延后3天，' + new Date(decideAt).toLocaleDateString() + '再看' });
    }
  }
  build() {
    Scroll() {
      Column({ space: 16 }) {
        Text('喜欢，也可以晚点决定').fontSize(23).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
        Text('考虑期仅在本应用内提示，不影响你随时购买。').fontSize(13).fontColor('#6B5E59')
        if (this.entries.length === 0) { Text('清单还是空的，可以在商品详情点击“先想想”。').fontColor('#6B5E59') }
        if (this.error) { Text(this.error).fontColor('#C8102E'); Button('重试').onClick(() => { this.load(); }) }
        ForEach(this.entries, (entry: Consideration) => {
          ForEach(PRODUCTS.filter((product: Product) => product.id === entry.id), (product: Product) => {
            Column({ space: 12 }) {
              Text(product.name).fontSize(17).fontColor('#2B1A17')
              Text('¥' + formatPrice(product.priceCents)).fontSize(20).fontColor('#C8102E')
              Text(this.decisionMessage(entry.id)).id('think-later-deadline-' + entry.id).fontSize(13).fontColor('#6B5E59')
              PurchaseBudget({ userId: this.userId, amount: product.priceCents, snapshot: this.snapshot })
              Button('查看商品 / 去购买').width('100%').backgroundColor('#C8102E').onClick(() => { this.onOpen(product); })
              Row({ space: 8 }) {
                Button(this.busy ? '保存中…' : '继续考虑3天').id('think-later-postpone-' + entry.id)
                  .layoutWeight(1).fontSize(12).backgroundColor('#F9EBED').fontColor('#C8102E').enabled(!this.busy)
                  .onClick(() => { this.postpone(entry.id); })
                Button('不需要了').layoutWeight(1).fontSize(12).backgroundColor('#F9EBED').fontColor('#6B5E59').enabled(!this.busy)
                  .onClick(() => { this.update(this.entries.filter((item: Consideration) => item.id !== entry.id)); })
              }.width('100%')
            }.alignItems(HorizontalAlign.Start).padding(16).width('100%').backgroundColor(Color.White).borderRadius(16)
          }, (product: Product) => product.id)
        }, (entry: Consideration) => entry.id)
      }.padding(20).width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
