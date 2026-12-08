import { CheckoutView } from '../view/CheckoutView';
import { AddressBookView } from '../view/AddressBookView';
import { OrderRecordsView } from '../view/OrderRecordsView';
import { Address } from '../model/Address';
import { openDatabase } from '../data/AppDatabase';
import { CartRepository } from '../data/CartRepository';
import { CartItem, cartQuantity } from '../model/CartItem';
import { CartView } from '../view/CartView';
import { common } from '@kit.AbilityKit';
import { authService } from '../service/AuthService';
import { User } from '../model/User';
import { AuthView } from '../view/AuthView';
import { Category, Product } from '../model/Product';
import { CATEGORIES } from '../data/Catalog';
import { GoodsList } from '../view/GoodsList';
import { ProductDetail } from '../view/ProductDetail';

@Entry
@Component
struct Index {
  private paths: NavPathStack = new NavPathStack();
  private cart?: CartRepository;
  private cartRequest: number = 0;
  @State initialOrderId: string = '';
  @State checkoutItems: CartItem[] = [];
  @State selectedAddressId: number = 0;
  @State addressRevision: number = 0;
  @State choosingAddress: boolean = false;
  private pendingProduct?: Product;
  @State detailQuantity: number = 1;
  @State cartItems: CartItem[] = [];
  @State cartBusy: boolean = false;
  @State cartError: string = '';
  @State section: number = 0;
  @State user?: User = undefined;
  @State ready: boolean = false;
  @State sessionError: string = '';
  @State signingOut: boolean = false;
  aboutToAppear(): void { this.loadSession(); }
  private async loadSession(): Promise<void> {
    this.sessionError = '';
    try {
      await authService.initialize(this.getUIContext().getHostContext() as common.UIAbilityContext);
      this.cart = new CartRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
      this.user = authService.user; this.ready = true;
      await this.refreshCart();
    } catch { this.sessionError = '本地数据初始化失败，请重试'; }
  }
  private async logout(): Promise<void> {
    if (this.signingOut) { return; }
    this.signingOut = true; this.sessionError = '';
    try { await authService.logout(); this.user = undefined; this.cartRequest++; this.cartItems = []; this.cartError = ''; }
    catch { this.sessionError = '退出失败，请重试'; }
    finally { this.signingOut = false; }
  }
  private async refreshCart(): Promise<void> {
    const request = ++this.cartRequest;
    const id = this.user?.id;
    if (!id || !this.cart) { this.cartItems = []; return; }
    try {
      const items = await this.cart.list(id);
      if (request === this.cartRequest && this.user?.id === id) { this.cartItems = items; this.cartError = ''; }
    } catch { if (request === this.cartRequest) { this.cartError = '购物车读取失败，请重试'; } }
  }
  private async changeCart(operation: (cart: CartRepository, id: number) => Promise<void>): Promise<void> {
    const cart = this.cart;
    const id = this.user?.id;
    if (this.cartBusy || !cart || !id) { return; }
    this.cartBusy = true; this.cartError = '';
    try { await operation(cart, id); await this.refreshCart(); }
    catch (error) { this.cartError = (error as Error).message || '操作失败，请重试'; }
    finally { this.cartBusy = false; }
  }
  private checkout(): void {
    if (!this.user || this.cartBusy) { return; }
    this.checkoutItems = this.cartItems.filter((item: CartItem) => item.selected);
    if (this.checkoutItems.length === 0) { return; }
    this.selectedAddressId = 0;
    this.paths.pushPath({ name: 'checkout' });
  }
  private restoreDetail(): void {
    if (this.pendingProduct) { this.detail = this.pendingProduct; this.pendingProduct = undefined; }
  }
  private async addToCart(product: Product, quantity: number): Promise<void> {
    if (this.cartBusy) { return; }
    if (!this.ready) { this.getUIContext().getPromptAction().showToast({ message: '本地数据尚未就绪，请稍后重试' }); return; }
    if (!this.user) {
      this.pendingProduct = product; this.detailQuantity = quantity; this.detail = undefined;
      this.paths.pushPath({ name: 'auth' }); return;
    }
    await this.changeCart(async (cart: CartRepository, id: number) => { await cart.add(id, product.id, quantity); });
    this.getUIContext().getPromptAction().showToast({ message: this.cartError || '已加入购物车' });
  }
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
      Text(this.section === 0 ? '校园好物' : (this.section === 1 ? '购物车' : '我的')).fontSize(24).fontWeight(FontWeight.Bold).fontColor('#183D32')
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

  @Builder
  destination(name: string) {
    if (name === 'checkout') {
      NavDestination() {
        CheckoutView({ userId: this.user?.id || 0, items: this.checkoutItems, selectedAddressId: this.selectedAddressId,
          addressRevision: this.addressRevision,
          onAddresses: () => { this.choosingAddress = true; this.paths.pushPath({ name: 'addresses' }); },
          onCreated: () => { this.refreshCart(); },
          onOrder: (id: string) => { this.initialOrderId = id; this.paths.pop(); this.paths.pushPath({ name: 'orders' }); },
          onDone: () => { this.paths.pop(); this.section = 1; this.refreshCart(); } })
      }.title('确认订单').backgroundColor('#F7F8F5')
    } else if (name === 'addresses') {
      NavDestination() {
        AddressBookView({ userId: this.user?.id || 0, pickMode: this.choosingAddress,
          onChanged: () => { this.addressRevision++; },
          onPick: (address: Address) => { this.selectedAddressId = address.id; this.paths.pop(); } })
      }.title(this.choosingAddress ? '选择收货地址' : '收货地址').backgroundColor('#F7F8F5')
    } else if (name === 'orders') {
      NavDestination() { OrderRecordsView({ userId: this.user?.id || 0, initialOrderId: this.initialOrderId }) }.title('我的订单').backgroundColor('#F7F8F5')
    } else if (name === 'auth') {
      NavDestination() {
        AuthView({ onSuccess: (user: User) => {
          this.user = user; this.cartItems = []; this.refreshCart(); this.paths.pop(); this.restoreDetail();
        } })
      }.title('账号登录').backgroundColor('#F7F8F5')
        .onBackPressed(() => { this.paths.pop(); this.restoreDetail(); return true; })
    }
  }
  @Builder
  loginButton() {
    Button('登录 / 注册').id('open-login').height(46).backgroundColor('#245C48')
      .enabled(this.ready).onClick(() => { this.paths.pushPath({ name: 'auth' }); })
  }
  @Builder
  accountPanel() {
    Column({ space: 20 }) {
      Text(this.user ? this.user.nickname : '你好，校园新朋友').id('profile-name')
        .fontSize(25).fontWeight(FontWeight.Bold).fontColor('#183D32')
      Text(this.user ? '账号：' + this.user.account : '登录后开启你的校园购物之旅')
        .fontSize(14).fontColor('#59665E')
      if (!this.ready && this.sessionError.length === 0) { Text('正在读取本地数据…').fontColor('#59665E') }
      if (this.sessionError.length > 0) {
        Text(this.sessionError).fontColor('#B74728')
        Button('重试').onClick(() => { this.ready ? this.logout() : this.loadSession(); })
      }
      if (this.user) {
        Text('本地演示账号 · 数据保存在当前设备').fontSize(13).fontColor('#59665E')
        Button('我的订单').width('100%').backgroundColor('#EAF1E8').fontColor('#245C48')
          .onClick(() => { this.initialOrderId = ''; this.paths.pushPath({ name: 'orders' }); })
        Button('收货地址').width('100%').backgroundColor('#EAF1E8').fontColor('#245C48')
          .onClick(() => { this.choosingAddress = false; this.paths.pushPath({ name: 'addresses' }); })
        Button(this.signingOut ? '正在退出…' : '退出登录').id('logout').enabled(!this.signingOut)
          .fontColor('#245C48').backgroundColor('#EAF1E8').onClick(() => {
            AlertDialog.show({ title: '退出登录', message: '退出后可以继续浏览商品，账号仍保留在本机。',
              primaryButton: { value: '取消', action: () => {} },
              secondaryButton: { value: '退出', action: () => { this.logout(); } } });
          })
      } else { this.loginButton() }
    }.width('100%').padding(28).backgroundColor(Color.White).borderRadius(16)
  }
  @Builder
  bottomItem(label: string, index: number) {
    Column({ space: 5 }) {
      Image($rawfile(index === 0 ? 'icons/browse.svg' : (index === 1 ? 'icons/cart.svg' : 'icons/profile.svg')))
        .width(24).height(24).opacity(this.section === index ? 1 : 0.55)
      Text(index === 1 && cartQuantity(this.cartItems) > 0 ? label + '（' + cartQuantity(this.cartItems) + '）' : label).fontColor(this.section === index ? '#245C48' : '#59665E').fontSize(12).fontWeight(this.section === index ? FontWeight.Bold : FontWeight.Normal)
    }.id('main-tab-' + index).accessibilityText(label).layoutWeight(1).height(62).justifyContent(FlexAlign.Center)
      .onClick(() => { this.section = index; this.searchController.stopEditing(); if (index === 1) { this.refreshCart(); } })
  }
  build() {
    Stack() {
      Navigation(this.paths) {
        Column({ space: 0 }) {
          Column({ space: 0 }) {
          Text('为你的校园日常，挑点喜欢的。').width('100%').fontSize(12).fontColor('#59665E')
            .padding({ left: 20, right: 20, top: 4, bottom: 14 })
          Search({ value: this.keyword, placeholder: '搜索手机、卫衣、宿舍好物', controller: this.searchController })
            .id('product-search').height(44).margin({ left: 16, right: 16, bottom: 16 })
            .backgroundColor('#FFFFFF').borderRadius(12).fontColor('#183D32').placeholderColor('#59665E')
            .onChange((value: string) => {
              this.keyword = value; clearTimeout(this.searchTimer);
              this.searchTimer = setTimeout(() => { this.query = value.trim(); }, 250);
            })
            .onSubmit(() => { clearTimeout(this.searchTimer); this.query = this.keyword.trim(); this.searchController.stopEditing(); })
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
                GoodsList({ categoryId: category.id, keyword: '', onOpen: (product: Product) => {
                  this.searchController.stopEditing(); this.detailQuantity = 1; this.detail = product;
                } })
              }.tabBar(this.tab(category, index))
            }, (category: Category) => category.id)
          }.id('category-tabs').layoutWeight(1).width('100%').barHeight(50).barMode(BarMode.Fixed).animationDuration(200)
            .onChange((index: number) => { this.selected = index; this.searchController.stopEditing(); })
            .visibility(this.query.length === 0 ? Visibility.Visible : Visibility.None)
          if (this.query.length > 0) {
            GoodsList({ categoryId: 'featured', keyword: this.query, onOpen: (product: Product) => {
              this.searchController.stopEditing(); this.detailQuantity = 1; this.detail = product;
            } }).layoutWeight(1)
          }
          }.width('100%').layoutWeight(1).visibility(this.section === 0 ? Visibility.Visible : Visibility.None)
          if (this.section === 1) {
            if (this.user) {
              CartView({ items: this.cartItems, busy: this.cartBusy, error: this.cartError,
                onQuantity: (id: string, quantity: number) => { this.changeCart(async (cart: CartRepository, userId: number) => { await cart.quantity(userId, id, quantity); }); },
                onSelect: (id: string, selected: boolean) => { this.changeCart(async (cart: CartRepository, userId: number) => { await cart.select(userId, selected, id); }); },
                onSelectAll: (selected: boolean) => { this.changeCart(async (cart: CartRepository, userId: number) => { await cart.select(userId, selected); }); },
                onRemove: (id: string) => { this.changeCart(async (cart: CartRepository, userId: number) => { await cart.remove(userId, id); }); },
                onOpen: (product: Product) => { this.detailQuantity = 1; this.detail = product; },
                onCheckout: () => { this.checkout(); },
                onBrowse: () => { this.section = 0; }, onRetry: () => { this.refreshCart(); } }).layoutWeight(1)
            } else {
              Column({ space: 20 }) {
                Text('登录后查看你的购物车').fontSize(23).fontColor('#183D32')
                Text('不同账号的购物车分别保存在本机').fontSize(14).fontColor('#59665E')
                this.loginButton()
              }.padding(24).width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
            }
          }
          if (this.section === 2) {
            Scroll() { Column() { this.accountPanel() }.padding(20).width('100%') }.align(Alignment.Top).layoutWeight(1).width('100%')
          }
          Row() { this.bottomItem('逛逛', 0); this.bottomItem('购物车', 1); this.bottomItem('我的', 2) }
            .width('100%').backgroundColor(Color.White)
        }.width('100%').height('100%')
      }.navDestination(this.destination).title(this.navigationTitle).titleMode(NavigationTitleMode.Mini).hideBackButton(true)
        .mode(NavigationMode.Stack).backgroundColor('#F7F8F5')
      if (this.detail !== undefined) {
        ProductDetail({ product: this.detail, initialQuantity: this.detailQuantity, busy: this.cartBusy,
          onClose: () => { this.detail = undefined; },
          onCart: () => { this.detail = undefined; this.section = 1; this.refreshCart(); },
          onAdd: (product: Product, quantity: number) => { this.addToCart(product, quantity); } })
      }
    }.width('100%').height('100%').backgroundColor('#F7F8F5')
  }
}
