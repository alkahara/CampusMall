import { Category, Product } from '../model/Product';
import { CATEGORIES } from '../data/Catalog';
import { GoodsList } from '../view/GoodsList';
import { ProductDetail } from '../view/ProductDetail';

@Entry
@Component
struct Index {
  @State keyword: string = '';
  @State query: string = '';
  @State selected: number = 0;
  @State detail?: Product = undefined;
  private searchTimer: number = -1;
  private searchController: SearchController = new SearchController();

  aboutToDisappear(): void { clearTimeout(this.searchTimer); }
  onBackPress(): boolean {
    if (this.detail !== undefined) { this.detail = undefined; return true; }
    return false;
  }

  @Builder
  navigationTitle() {
    Row({ space: 10 }) {
      Image($rawfile('icons/brand.svg')).width(34).height(34)
      Text('校园好物').fontSize(24).fontWeight(FontWeight.Bold).fontColor('#183D32')
      Blank()
      Text('CampusMall').fontSize(11).fontColor('#59665E')
    }.width('100%').padding({ left: 4, right: 16 })
  }

  @Builder
  tab(category: Category, index: number) {
    Column({ space: 8 }) {
      Text(category.name).fontSize(16).fontWeight(this.selected === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.selected === index ? '#183D32' : '#59665E')
      Row().width(18).height(3).borderRadius(2).backgroundColor(this.selected === index ? '#245C48' : Color.Transparent)
    }.id('tab-' + category.id).width('100%').height(46).justifyContent(FlexAlign.End)
  }

  build() {
    Stack() {
      Navigation() {
        Column({ space: 0 }) {
          Text('为你的校园日常，挑点喜欢的。').width('100%').fontSize(12).fontColor('#59665E')
            .padding({ left: 20, right: 20, top: 4, bottom: 14 })
          Search({ value: this.keyword, placeholder: '搜索手机、卫衣、宿舍好物', controller: this.searchController })
            .id('product-search').height(44).margin({ left: 16, right: 16, bottom: 16 })
            .backgroundColor('#FFFFFF').borderRadius(12).fontColor('#183D32').placeholderColor('#59665E')
            .onChange((value: string) => {
              this.keyword = value; clearTimeout(this.searchTimer);
              this.searchTimer = setTimeout(() => { this.query = value; }, 250);
            })
            .onSubmit(() => { clearTimeout(this.searchTimer); this.query = this.keyword; this.searchController.stopEditing(); })
          if (this.query.length === 0) {
            Row() {
              Column({ space: 7 }) {
                Text('把日常，过成喜欢的样子').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
                Text('学习装备与宿舍灵感，都在这里').fontSize(11).fontColor('#E8F0E4')
                Text('校园生活精选').fontSize(10).fontColor('#183D32').backgroundColor('#DCE9B2')
                  .padding({ left: 8, right: 8, top: 4, bottom: 4 }).borderRadius(5)
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
              Image($rawfile('products/home_3.jpg')).width(82).height(98).objectFit(ImageFit.Cover).borderRadius(10)
            }.height(124).padding(16).margin({ left: 16, right: 16, bottom: 12 }).backgroundColor('#245C48').borderRadius(14)
          }
          Tabs({ barPosition: BarPosition.Start, index: $$this.selected }) {
            ForEach(CATEGORIES, (category: Category, index: number) => {
              TabContent() {
                GoodsList({ categoryId: category.id, keyword: this.query, onOpen: (product: Product) => {
                  this.searchController.stopEditing(); this.detail = product;
                } })
              }.tabBar(this.tab(category, index))
            }, (category: Category) => category.id)
          }.id('category-tabs').layoutWeight(1).width('100%').barHeight(50).barMode(BarMode.Fixed).animationDuration(200)
            .onChange((index: number) => { this.selected = index; this.searchController.stopEditing(); })
        }.width('100%').height('100%')
      }.title(this.navigationTitle).titleMode(NavigationTitleMode.Mini).hideBackButton(true)
        .mode(NavigationMode.Stack).backgroundColor('#F7F8F5')
      if (this.detail !== undefined) {
        ProductDetail({ product: this.detail, onClose: () => { this.detail = undefined; } })
      }
    }.width('100%').height('100%').backgroundColor('#F7F8F5')
  }
}
