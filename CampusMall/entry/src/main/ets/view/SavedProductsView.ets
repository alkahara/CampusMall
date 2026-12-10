import { common } from '@kit.AbilityKit';
import { openDatabase } from '../data/AppDatabase';
import { FavoriteRepository } from '../data/FavoriteRepository';
import { BrowseHistoryRepository } from '../data/BrowseHistoryRepository';
import { SavedProduct } from '../model/SavedProduct';
import { Product } from '../model/Product';
import { ProductCard } from './ProductCard';
import { PageState } from '../viewmodel/AppNavigation';

@Component
export struct SavedProductsView {
  userId: number = 0;
  history: boolean = false;
  page: PageState = new PageState();
  onChanged: () => void = () => {};
  onOpen: (product: Product) => void = () => {};
  onBrowse: () => void = () => {};
  private favorites?: FavoriteRepository;
  private browsing?: BrowseHistoryRepository;
  @State items: SavedProduct[] = [];
  @State busy: boolean = true;
  @State error: string = '';
  aboutToAppear(): void { this.page.refresh = () => { this.load(); }; this.load(); }
  aboutToDisappear(): void { this.page.refresh = undefined; }
  private async load(): Promise<void> {
    this.busy = true; this.error = '';
    try {
      if (!this.favorites || !this.browsing) {
        const store = await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext);
        this.favorites = new FavoriteRepository(store); this.browsing = new BrowseHistoryRepository(store);
      }
      this.items = this.history ? await this.browsing.list(this.userId) : await this.favorites.list(this.userId);
    } catch { this.error = '读取失败，请重试'; }
    finally { this.busy = false; }
  }
  private async remove(id: string): Promise<void> {
    if (this.busy || !this.favorites) { return; }
    this.busy = true; this.error = '';
    try { await this.favorites.set(this.userId, id, false); this.items = this.items.filter((item: SavedProduct) => item.product.id !== id); this.onChanged(); }
    catch { this.error = '取消收藏失败，请重试'; }
    finally { this.busy = false; }
  }
  private async clear(): Promise<void> {
    if (this.busy || !this.browsing) { return; }
    this.busy = true; this.error = '';
    try { await this.browsing.clear(this.userId); this.items = []; this.onChanged(); }
    catch { this.error = '清空失败，请重试'; }
    finally { this.busy = false; }
  }
  build() {
    Column({ space: 10 }) {
      Row() {
        Text(this.history ? '最近查看的30件好物' : '喜欢的好物，留着慢慢选').fontSize(12).fontColor('#6B5E59').layoutWeight(1)
        if (this.history && this.items.length > 0) {
          Button('清空').fontSize(12).fontColor('#6B5E59').backgroundColor(Color.White).enabled(!this.busy)
            .onClick(() => { AlertDialog.show({ title: '清空浏览记录', message: '清空后无法恢复，收藏和订单不受影响。',
              primaryButton: { value: '取消', action: () => {} },
              secondaryButton: { value: '清空', action: () => { this.clear(); } } }); })
        }
      }.width('100%').padding({ left: 16, right: 16, top: 10 })
      if (this.error) {
        Text(this.error).fontColor('#C8102E').fontSize(13)
        Button('重试').enabled(!this.busy).onClick(() => { this.load(); })
      }
      if (this.busy) { LoadingProgress().width(28).height(28).color('#C8102E') }
      if (!this.busy && !this.error && this.items.length === 0) {
        Column({ space: 18 }) {
          Text(this.history ? '还没有浏览记录' : '还没有收藏的好物').fontSize(22).fontColor('#2B1A17')
          Text(this.history ? '看过的商品会留在这里，方便下次找回' : '在商品详情点击爱心，留住喜欢的好物').fontSize(13).fontColor('#6B5E59')
          Button('去逛逛').backgroundColor('#C8102E').onClick(this.onBrowse)
        }.padding(24).width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List({ space: 12 }) {
          ForEach(this.items, (item: SavedProduct) => {
            ListItem() {
              Column({ space: 6 }) {
                ProductCard({ product: item.product, onOpen: this.onOpen })
                if (this.history) {
                  Text('最近查看：' + new Date(item.time).toLocaleString()).fontSize(11).fontColor('#6B5E59').padding({ left: 12, bottom: 8 })
                } else {
                  Button('取消收藏').fontSize(12).fontColor('#6B5E59').backgroundColor(Color.White).enabled(!this.busy)
                    .onClick(() => { this.remove(item.product.id); })
                }
              }.width('100%').alignItems(HorizontalAlign.Start)
            }
          }, (item: SavedProduct) => item.product.id + ':' + item.time)
        }.padding({ left: 16, right: 16 }).width('100%').layoutWeight(1)
      }
    }.width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
