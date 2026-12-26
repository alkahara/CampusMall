import { hilog } from '@kit.PerformanceAnalysisKit';
import { Product, CatalogSnapshot } from '../model/Product';
import { PRODUCTS } from '../data/Catalog';
import { ProductRepository } from '../data/ProductRepository';
import { CatalogController } from '../viewmodel/CatalogController';
import { ProductDataSource, ProductListEntry } from '../viewmodel/ProductDataSource';
import { ProductCard } from './ProductCard';
@Component
export struct GoodsList {
  @Prop categoryId: string = 'featured';
  @Prop @Watch('onQueryChanged') keyword: string = '';
  onOpen: (product: Product) => void = () => {};
  private source: ProductDataSource = new ProductDataSource();
  private scroller: Scroller = new Scroller();
  private controller?: CatalogController;
  @Prop @Watch('onQueryChanged') priceSort: number = 0;
  @State total: number = 0;
  @State count: number = 0;
  @State loading: boolean = true;
  @State refreshing: boolean = false;
  @State hasMore: boolean = true;
  @State revision: number = 0;
  @State error: string = '';
  @State updated: string = '下拉刷新，发现更多好物';
  private alive: boolean = false;
  aboutToAppear(): void {
    this.alive = true;
    if (this.isRecommendation()) { this.reloadRecommendations(); return; }
    this.controller = new CatalogController(new ProductRepository(), (snapshot: CatalogSnapshot) => {
      if (!this.alive) { return; }
      this.source.update(snapshot.items);
      this.count = snapshot.items.length; this.total = snapshot.total; this.loading = snapshot.loading;
      this.refreshing = snapshot.refreshing; this.hasMore = snapshot.hasMore;
      this.revision = snapshot.revision; this.error = snapshot.error;
      if (snapshot.refreshing) { this.updated = '正在更新好物…'; }
      else if (!snapshot.loading && !snapshot.error && snapshot.revision > 0) { this.updated = '好物已更新，继续挑选吧'; }
      else if (snapshot.error) { this.updated = '更新未完成，请重试'; }
      hilog.info(0x1000, 'CampusMall', 'state category=%{public}s count=%{public}d total=%{public}d loading=%{public}s revision=%{public}d',
        this.categoryId, this.count, this.total, String(this.loading), this.revision);
    });
    this.controller.select(this.categoryId, this.keyword, this.priceSort);
  }
  aboutToDisappear(): void { this.alive = false; this.controller?.dispose(); }
  private onQueryChanged(): void {
    this.updated = '下拉刷新，发现更多好物';
    this.reloadSearch();
  }
  private isRecommendation(): boolean {
    return this.categoryId === 'featured' && this.keyword.length === 0;
  }
  private reloadRecommendations(): void {
    const start = (this.revision * 3) % PRODUCTS.length;
    this.source.setRecommendations(PRODUCTS.slice(start).concat(PRODUCTS.slice(0, start)));
    this.count = this.source.totalCount();
    this.loading = false;
    this.refreshing = false;
  }
  private refreshList(): void {
    if (this.isRecommendation()) {
      this.revision++;
      this.reloadRecommendations();
      return;
    }
    this.controller?.refresh();
  }
  private prefetch(last: number): void {
    if (this.isRecommendation()) {
      if (last >= this.source.totalCount() - 10) { this.source.extendRecommendations(); }
    } else if (last >= this.count - 4) {
      this.controller?.loadMore();
    }
  }
  private reloadSearch(): void {
    this.scroller.scrollTo({ xOffset: 0, yOffset: 0 });
    this.controller?.select(this.categoryId, this.keyword, this.priceSort);
  }
  @Builder
  footer() {
    Column({ space: 10 }) {
      if (this.loading) {
        LoadingProgress().width(24).height(24).color('#C8102E')
        Text(this.refreshing ? '正在更新推荐…' : '正在加载商品…').fontSize(12).fontColor('#6B5E59')
      } else if (this.error.length > 0) {
        Text(this.error).fontSize(13).fontColor('#C8102E')
        Button('重新加载').onClick(() => this.controller?.retry()).backgroundColor('#C8102E')
      } else if (this.count === 0) {
        Image($rawfile('icons/search.svg')).width(42).height(42).opacity(0.6)
        Text('暂时没有找到这件好物').fontSize(16).fontColor('#2B1A17')
        Text(this.keyword.length > 0 ? '试试常用名称，或清空搜索看看全部好物' : '暂时没有商品，请稍后重试')
          .fontSize(13).fontColor('#6B5E59')
      } else if (!this.hasMore) {
        Text('已经到底了').id('end-of-list').fontSize(13).fontColor('#6B5E59')
        Text('共 ' + this.total + ' 件好物，愿你找到喜欢的').fontSize(11).fontColor('#6B5E59')
      } else {
        Button('继续加载').id('load-more').fontSize(12).fontColor('#C8102E').backgroundColor('#F9EBED')
          .height(34).onClick(() => this.controller?.loadMore())
      }
    }.width('100%').padding({ top: 24, bottom: 28 })
  }
  build() {
    Column({ space: 0 }) {
      Row() {
        Text(this.keyword.length > 0 ? '搜索结果 · 共 ' + this.total + ' 件' : this.updated).id('refresh-status-' + this.categoryId).fontSize(11).fontColor('#6B5E59')
        Blank()
        if (!this.isRecommendation() && this.keyword.length === 0) {
          Text(this.count + ' / ' + this.total + ' 件').id('count-' + this.categoryId).fontSize(11).fontColor('#6B5E59')
        }
      }.padding({ left: 20, right: 20, top: 6, bottom: 8 }).width('100%')
      Refresh({ refreshing: $$this.refreshing }) {
        List({ space: 10, scroller: this.scroller }) {
          if (this.categoryId === 'featured' && this.keyword.length === 0) {
            ListItem() {
              Row({ space: 12 }) {
                Column({ space: 6 }) {
                  Text('校园生活精选').fontSize(11).fontColor('#F3D8CD')
                  Text('给日常，添点喜欢').fontSize(20).fontWeight(FontWeight.Bold).fontColor(Color.White)
                  Text('学习装备 · 宿舍好物 · 轻松穿搭').fontSize(11).fontColor('#F8EDE5')
                }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                Image($rawfile('products/home_3.jpg')).width(68).height(76).objectFit(ImageFit.Cover).borderRadius(10)
              }.padding(14).width('100%').backgroundColor('#C8102E').borderRadius(14)
            }
          }
          LazyForEach(this.source, (entry: ProductListEntry) => {
            ListItem() { ProductCard({ product: entry.product, onOpen: this.onOpen }) }
              .onAppear(() => {
                hilog.debug(0x1000, 'CampusMallLazy', 'visible category=%{public}s id=%{public}s', this.categoryId, entry.product.id);
              })
          }, (entry: ProductListEntry) => entry.key)
          if (!this.isRecommendation()) { ListItem() { this.footer() } }
        }.id('goods-list-' + this.categoryId).width('100%').height('100%').padding({ left: 16, right: 16 })
          .cachedCount(2).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
          .onScrollIndex((_first: number, last: number) => { this.prefetch(last); })
          .onReachEnd(() => { this.prefetch(this.source.totalCount()); })
      }.refreshOffset(64).onRefreshing(() => this.refreshList()).layoutWeight(1)
    }.width('100%').height('100%')
  }
}
