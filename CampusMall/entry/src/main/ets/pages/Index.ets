import { ManagementView } from '../view/ManagementView';
import { MerchantView } from '../view/MerchantView';
import { ThinkLaterView } from '../view/ThinkLaterView';
import { BudgetCard } from '../view/BudgetCard';
import { BudgetView } from '../view/BudgetView';
import { AssistantView } from '../view/AssistantView';
import { FavoriteRepository } from '../data/FavoriteRepository';
import { BrowseHistoryRepository } from '../data/BrowseHistoryRepository';
import { SavedProductsView } from '../view/SavedProductsView';
import { SavedProduct } from '../model/SavedProduct';
import { CheckoutView } from '../view/CheckoutView';
import { AddressBookView } from '../view/AddressBookView';
import { OrderRecordsView } from '../view/OrderRecordsView';
import { OrderNavigation, OrderRouteParams } from '../viewmodel/OrderNavigation';
import { AppNavigation, PageRouteParams, AddressRouteParams } from '../viewmodel/AppNavigation';
import { Order } from '../model/Order';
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
  private navigator: AppNavigation = new AppNavigation(this.paths);
  private orderNavigation: OrderNavigation = new OrderNavigation(this.navigator);
  private cart?: CartRepository;
  private favorites?: FavoriteRepository;
  private browsing?: BrowseHistoryRepository;
  private detailRequest: number = 0;
  @State favorite: boolean = false;
  @State favoriteBusy: boolean = false;
  private cartRequest: number = 0;
  @State budgetRevision: number = 0;
  @State directPurchase: boolean = false;
  @State checkoutItems: CartItem[] = [];
  @State pickedAddress?: Address = undefined;
  private pendingProduct?: Product;
  @State detailQuantity: number = 1;
  @State cartItems: CartItem[] = [];
  @State cartBusy: boolean = false;
  @State cartError: string = '';
  @State section: number = 0;
  @State openingShop: boolean = false;
  @State visitedSections: number[] = [0];
  @State user?: User = undefined;
  @State ready: boolean = false;
  @State sessionError: string = '';
  @State signingOut: boolean = false;
  aboutToAppear(): void { this.loadSession(); }
  private async loadSession(): Promise<void> {
    this.sessionError = '';
    try {
      await authService.initialize(this.getUIContext().getHostContext() as common.UIAbilityContext);
      const store = await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext);
      this.cart = new CartRepository(store);
      this.favorites = new FavoriteRepository(store); this.browsing = new BrowseHistoryRepository(store);
      this.user = authService.user; this.ready = true;
      await this.refreshCart();
    } catch { this.sessionError = '本地数据初始化失败，请重试'; }
  }
  private async logout(): Promise<void> {
    if (this.signingOut) { return; }
    this.signingOut = true; this.sessionError = '';
    try { await authService.logout(); this.navigator.clear(); this.user = undefined; this.detailRequest++; this.cartRequest++; this.cartItems = []; this.cartError = ''; }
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
    this.directPurchase = false;
    this.checkoutItems = this.cartItems.filter((item: CartItem) => item.selected);
    if (this.checkoutItems.length === 0) { return; }
    this.pickedAddress = undefined;
    this.navigator.pushPath({ name: 'checkout' });
  }
  private buyNow(product: Product, quantity: number): void {
    if (this.cartBusy || !this.ready) { return; }
    if (!this.user) {
      this.pendingProduct = product; this.detailQuantity = quantity; this.detail = undefined;
      this.navigator.pushPath({ name: 'auth' }); return;
    }
    this.directPurchase = true;
    this.checkoutItems = [{ product: product, quantity: quantity, selected: true }];
    this.pickedAddress = undefined; this.detail = undefined;
    this.navigator.pushPath({ name: 'checkout' });
  }
  private leaveCheckout(): void {
    if (!this.navigator.pop('checkout')) { return; }
    if (this.directPurchase && this.checkoutItems.length > 0) {
      this.detailQuantity = this.checkoutItems[0].quantity;
      this.detail = this.checkoutItems[0].product;
      this.readFavorite(this.detail);
    }
  }
  private async openProduct(product: Product): Promise<void> {
    if (this.detail?.id === product.id) { return; }
    this.searchController.stopEditing(); this.detailQuantity = 1; this.detail = product;
    await Promise.all([this.readFavorite(product), this.recordBrowse(product)]);
  }
  private async recordBrowse(product: Product): Promise<void> {
    const userId = this.user?.id;
    if (userId && this.browsing) {
      try { await this.browsing.record(userId, product.id); this.navigator.changed('history'); }
      catch { this.getUIContext().getPromptAction().showToast({ message: '浏览记录保存失败' }); }
    }
  }
  private async readFavorite(product: Product): Promise<void> {
    const request = ++this.detailRequest;
    this.favorite = false; this.favoriteBusy = true;
    const userId = this.user?.id;
    try {
      const selected = userId && this.favorites ? await this.favorites.contains(userId, product.id) : false;
      if (request === this.detailRequest) { this.favorite = selected; }
    } catch { this.getUIContext().getPromptAction().showToast({ message: '收藏状态读取失败，请重试' }); }
    finally { if (request === this.detailRequest) { this.favoriteBusy = false; } }
  }
  private async toggleFavorite(quantity: number): Promise<void> {
    const product = this.detail;
    if (!product || this.favoriteBusy) { return; }
    if (!this.user) {
      this.pendingProduct = product; this.detailQuantity = quantity; this.detail = undefined;
      this.navigator.pushPath({ name: 'auth' }); return;
    }
    if (!this.favorites) { return; }
    this.favoriteBusy = true;
    const selected = !this.favorite;
    try {
      await this.favorites.set(this.user.id, product.id, selected);
      if (this.detail?.id === product.id) { this.favorite = selected; }
      this.navigator.changed('favorites');
      this.getUIContext().getPromptAction().showToast({ message: selected ? '已收藏' : '已取消收藏' });
    } catch { this.getUIContext().getPromptAction().showToast({ message: '收藏操作失败，请重试' }); }
    finally { this.favoriteBusy = false; }
  }
  private restoreDetail(): void {
    if (this.pendingProduct) {
      this.detail = this.pendingProduct; this.pendingProduct = undefined; this.readFavorite(this.detail);
    }
  }
  private async addToCart(product: Product, quantity: number): Promise<void> {
    if (this.cartBusy) { return; }
    if (!this.ready) { this.getUIContext().getPromptAction().showToast({ message: '本地数据尚未就绪，请稍后重试' }); return; }
    if (!this.user) {
      this.pendingProduct = product; this.detailQuantity = quantity; this.detail = undefined;
      this.navigator.pushPath({ name: 'auth' }); return;
    }
    await this.changeCart(async (cart: CartRepository, id: number) => { await cart.add(id, product.id, quantity); });
    this.getUIContext().getPromptAction().showToast({ message: this.cartError || '已加入购物车' });
  }
  @State keyword: string = '';
  @State searchSort: number = 0;
  private readonly searchSortLabels: string[] = ['综合', '升序', '降序'];
  @State query: string = '';
  @State selected: number = 0;
  @State detail?: Product = undefined;
  private searchTimer: number = -1;
  private searchController: SearchController = new SearchController();

  aboutToDisappear(): void { clearTimeout(this.searchTimer); }
  onBackPress(): boolean {
    if (this.detail !== undefined) { this.closeProduct(); return true; }
    return false;
  }
  private closeProduct(): void {
    if (!this.detail) { return; }
    this.detailRequest++; this.detail = undefined; this.navigator.refreshCurrent();
  }
  private switchSection(index: number): void {
    if (this.section === index) { return; }
    this.searchController.stopEditing();
    if (!this.visitedSections.includes(index)) { this.visitedSections = this.visitedSections.concat([index]); }
    this.section = index;
  }
  private goShopping(index: number): void {
    this.navigator.clear(); this.detailRequest++; this.detail = undefined; this.switchSection(index);
  }
  private openAddresses(pickMode: boolean): void {
    const param: AddressRouteParams = { pickMode: pickMode, page: this.navigator.page('addresses') };
    this.navigator.pushPath({ name: 'addresses', param: param });
  }
  private editAddress(address?: Address, defaultForNew: boolean = false): void {
    const param: AddressRouteParams = { pickMode: false, address: address, defaultForNew: defaultForNew,
      page: this.navigator.page('address-editor') };
    this.navigator.pushPath({ name: 'address-editor', param: param });
  }

  @Builder
  navigationTitle() {
    Row({ space: 10 }) {
      Image($rawfile('icons/brand.svg')).width(34).height(34)
      Text(this.section === 0 ? '悦集' : (this.section === 1 ? '购物车' : (this.section === 3 ? '悦集购物助手' : '我的'))).fontSize(24).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
      Blank()
    }.width('100%').padding({ left: 4, right: 16 })
  }

  @Builder
  tab(category: Category, index: number) {
    Column({ space: 8 }) {
      Text(category.name).fontSize(16).fontWeight(this.selected === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.selected === index ? '#2B1A17' : '#6B5E59')
      Row().width(18).height(3).borderRadius(2).backgroundColor(this.selected === index ? '#C8102E' : Color.Transparent)
    }.id('tab-' + category.id).width('100%').height(46).justifyContent(FlexAlign.End)
  }

  @Builder
  destination(name: string, param: Object) {
    if (name === 'checkout') {
      NavDestination() {
        CheckoutView({ page: (param as PageRouteParams).page, pickedAddress: this.pickedAddress,
          directPurchase: this.directPurchase, userId: this.user?.id || 0, items: this.checkoutItems,
          onAddresses: () => { this.openAddresses(true); },
          onCreated: () => { this.orderNavigation.changed(); this.navigator.changed('orders'); this.refreshCart(); },
          onOrder: (order: Order) => { this.orderNavigation.openDetail(order.id, true, order); },
          onPay: (order: Order) => { this.orderNavigation.payFromCheckout(order.id, order); },
          onDone: () => { this.leaveCheckout(); } })
      }.title('确认订单').backgroundColor('#FAF7F2').onShown(() => { this.navigator.shown(param as PageRouteParams); })
        .onBackPressed(() => { this.leaveCheckout(); return true; })
    } else if (name === 'addresses' || name === 'address-editor') {
      NavDestination() {
        AddressBookView({ userId: this.user?.id || 0, page: (param as AddressRouteParams).page,
          editor: name === 'address-editor', initialAddress: (param as AddressRouteParams).address,
          defaultForNew: (param as AddressRouteParams).defaultForNew || false, pickMode: (param as AddressRouteParams).pickMode,
          onChanged: () => { this.navigator.changed('addresses'); this.navigator.acknowledgeCurrent('addresses'); },
          onEdit: (address?: Address, defaultForNew?: boolean) => { this.editAddress(address, defaultForNew); },
          onDone: () => { this.navigator.pop(name); },
          onPick: (address: Address) => { this.pickedAddress = address; this.navigator.pop(name); } })
      }.title(name === 'address-editor' ? '编辑收货地址' : ((param as AddressRouteParams).pickMode ? '选择收货地址' : '收货地址'))
        .backgroundColor('#FAF7F2').onShown(() => { this.navigator.shown(param as PageRouteParams); })
    } else if (name === 'think-later') {
      NavDestination() { ThinkLaterView({ page: (param as PageRouteParams).page, userId: this.user?.id || 0,
        onChanged: () => { this.navigator.changed('think-later'); this.navigator.acknowledgeCurrent('think-later'); }, onOpen: (product: Product) => { this.openProduct(product); } }) }
        .title('先想想').backgroundColor('#FAF7F2').onShown(() => { this.navigator.shown(param as PageRouteParams); })
    } else if (name === 'budget') {
      NavDestination() { BudgetView({ page: (param as PageRouteParams).page, userId: this.user?.id || 0,
        onChanged: () => { this.navigator.changed('budget'); this.navigator.acknowledgeCurrent('budget'); this.budgetRevision++; } }) }
        .title('我的预算').backgroundColor('#FAF7F2').onShown(() => { this.navigator.shown(param as PageRouteParams); })
    } else if (name === 'orders' || name === 'order-detail' || name === 'payment' || name === 'payment-success') {
      NavDestination() {
        OrderRecordsView({
          mode: name === 'orders' ? 'list' : (name === 'order-detail' ? 'detail' : (name === 'payment' ? 'payment' : 'success')),
          userId: this.user?.id || 0, page: (param as OrderRouteParams).page,
          initialOrder: (param as OrderRouteParams).order,
          initialOrderId: (param as OrderRouteParams).orderId, initialFilter: (param as OrderRouteParams).filter,
          onOpenOrder: (order: Order) => { this.orderNavigation.openDetail(order.id, true, order); },
          onPay: (order: Order) => { this.orderNavigation.openPayment(order.id, order); },
          onChanged: () => { this.orderNavigation.changed(); this.navigator.changed('orders'); this.budgetRevision++; },
          onPaymentSucceeded: (order: Order) => { this.orderNavigation.paymentSucceeded(order.id, order); },
          onBack: () => { this.orderNavigation.back(name); },
          onContinueShopping: () => { this.goShopping(0); }
        })
      }.title(name === 'orders' ? '我的订单' : (name === 'order-detail' ? '订单详情' : (name === 'payment' ? '收银台' : '支付成功')))
        .backgroundColor('#FAF7F2').onShown(() => { this.orderNavigation.shown(param as OrderRouteParams); })
    } else if (name === 'favorites' || name === 'history') {
      NavDestination() {
        SavedProductsView({ page: (param as PageRouteParams).page, userId: this.user?.id || 0, history: name === 'history',
          onChanged: () => { this.navigator.changed(name); this.navigator.acknowledgeCurrent(name); },
          onOpen: (product: Product) => { this.openProduct(product); },
          onBrowse: () => { this.goShopping(0); } })
      }.title(name === 'history' ? '最近浏览' : '我的收藏').backgroundColor('#FAF7F2')
        .onShown(() => { this.navigator.shown(param as PageRouteParams); })
    } else if (name === 'auth') {
      NavDestination() {
        AuthView({ onSuccess: (user: User) => {
          this.detailRequest++; this.user = user; this.cartItems = []; this.refreshCart(); this.navigator.pop('auth');
          if (user.role === 'merchant') { this.navigator.clear(); this.pendingProduct = undefined; this.detail = undefined; } else { this.restoreDetail(); }
        } })
      }.title('账号登录').backgroundColor('#FAF7F2')
        .onBackPressed(() => { this.navigator.pop('auth'); this.restoreDetail(); return true; })
    }
  }
  @Builder
  loginButton() {
    Button('登录 / 注册').id('open-login').height(46).backgroundColor('#C8102E')
      .enabled(this.ready).onClick(() => { this.navigator.pushPath({ name: 'auth' }); })
  }
  private openOrders(filter: string): void {
    this.orderNavigation.openList(filter);
  }
  @Builder
  orderShortcut(label: string, filter: string, icon: string) {
    Column({ space: 10 }) {
      Image($rawfile('icons/' + icon + '.svg')).width(27).height(27)
      Text(label).fontSize(13).fontColor('#2B1A17')
    }.layoutWeight(1).padding({ top: 18, bottom: 18 }).accessibilityText(label + '订单')
      .onClick(() => { this.openOrders(filter); })
  }
  @Builder
  accountPanel() {
    Column({ space: 18 }) {
      Row({ space: 16 }) {
        Image($rawfile('icons/profile.svg')).width(60).height(60).padding(15)
          .backgroundColor(Color.White).borderRadius(30)
        Column({ space: 7 }) {
          Text(this.user ? this.user.nickname : '你好，校园新朋友').id('profile-name')
            .fontSize(24).fontWeight(FontWeight.Bold).fontColor('#2B1A17').maxLines(2)
          Text(this.user ? '账号：' + this.user.account : '登录后开启你的校园购物之旅')
            .fontSize(13).fontColor('#6B5E59')
          if (this.user) { Text('悦集，随心挑选').fontSize(12).fontColor('#C8102E') }
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      }.padding(20).width('100%').backgroundColor('#F9EBED').borderRadius(18)
      if (!this.ready && this.sessionError.length === 0) { Text('正在读取本地数据…').fontColor('#6B5E59') }
      if (this.sessionError.length > 0) {
        Text(this.sessionError).fontColor('#C8102E')
        Button('重试').onClick(() => { this.ready ? this.logout() : this.loadSession(); })
      }
      if (this.user) {
        Button('申请开店 / 查看申请').width('100%').backgroundColor('#F9EBED').fontColor('#C8102E').onClick(() => { this.openingShop = true; })
        BudgetCard({ onThink: () => { this.navigator.pushPath({ name: 'think-later' }); }, revision: this.budgetRevision, userId: this.user.id, onOpen: () => { this.navigator.pushPath({ name: 'budget' }); } })
        Column() {
          Row() {
            Text('我的订单').fontSize(17).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
            Blank()
            Text('查看全部').fontSize(12).fontColor('#6B5E59')
            Image($rawfile('icons/arrow.svg')).width(16).height(16)
          }.padding(16).width('100%').onClick(() => { this.openOrders('all'); })
          Divider().color('#F3ECE7')
          Row() {
            this.orderShortcut('待支付', 'pending', 'pending')
            this.orderShortcut('待发货', 'paid', 'paid')
            this.orderShortcut('待收货', 'shipped', 'paid')
            this.orderShortcut('待评价', 'unreviewed', 'paid')
          }.width('100%')
        }.width('100%').backgroundColor(Color.White).borderRadius(16)
        Column() {
          Row({ space: 12 }) {
            Image($rawfile('icons/heart.svg')).width(23).height(23)
            Text('我的收藏').fontSize(15).fontColor('#2B1A17').layoutWeight(1)
            Image($rawfile('icons/arrow.svg')).width(17).height(17)
          }.padding(18).width('100%').onClick(() => { this.navigator.pushPath({ name: 'favorites' }); })
          Divider().color('#F3ECE7')
          Row({ space: 12 }) {
            Image($rawfile('icons/pending.svg')).width(23).height(23)
            Text('最近浏览').fontSize(15).fontColor('#2B1A17').layoutWeight(1)
            Image($rawfile('icons/arrow.svg')).width(17).height(17)
          }.padding(18).width('100%').onClick(() => { this.navigator.pushPath({ name: 'history' }); })
        }.width('100%').backgroundColor(Color.White).borderRadius(16)
        Column() {
          Row({ space: 12 }) {
            Image($rawfile('icons/address.svg')).width(23).height(23)
            Text('收货地址').fontSize(15).fontColor('#2B1A17').layoutWeight(1)
            Image($rawfile('icons/arrow.svg')).width(17).height(17)
          }.padding(18).width('100%').onClick(() => {
            this.openAddresses(false);
          })
          Divider().color('#F3ECE7')
          Row({ space: 12 }) {
            Image($rawfile('icons/cart.svg')).width(23).height(23)
            Text('我的购物车').fontSize(15).fontColor('#2B1A17').layoutWeight(1)
            Text(cartQuantity(this.cartItems) + ' 件').fontSize(12).fontColor('#6B5E59')
            Image($rawfile('icons/arrow.svg')).width(17).height(17)
          }.padding(18).width('100%').onClick(() => { this.switchSection(1); })
        }.width('100%').backgroundColor(Color.White).borderRadius(16)
        Button(this.signingOut ? '正在退出…' : '退出登录').id('logout').enabled(!this.signingOut)
          .width('100%').height(44).fontSize(14).fontColor('#6B5E59').backgroundColor(Color.White).onClick(() => {
            AlertDialog.show({ title: '退出登录', message: '退出后可以继续浏览商品，账号仍保留在本机。',
              primaryButton: { value: '取消', action: () => {} },
              secondaryButton: { value: '退出', action: () => { this.logout(); } } });
          })
      } else { this.loginButton() }
    }.width('100%')
  }
  @Builder
  bottomItem(label: string, index: number) {
    Column({ space: 5 }) {
      Stack({ alignContent: Alignment.TopEnd }) {
        Image($rawfile(index === 0 ? 'icons/browse.svg' : (index === 1 ? 'icons/cart.svg' : (index === 3 ? 'icons/assistant.svg' : 'icons/profile.svg'))))
          .width(24).height(24).opacity(this.section === index ? 1 : 0.55)
        if (index === 1 && cartQuantity(this.cartItems) > 0) {
          Text(cartQuantity(this.cartItems) > 99 ? '99+' : String(cartQuantity(this.cartItems)))
            .fontSize(9).fontColor(Color.White).backgroundColor('#C8102E')
            .padding({ left: 4, right: 4 }).constraintSize({ minWidth: 14 }).height(14)
            .textAlign(TextAlign.Center).borderRadius(7).translate({ x: 8, y: -4 })
        }
      }.width(24).height(24)
      Text(label).fontColor(this.section === index ? '#C8102E' : '#6B5E59').fontSize(12).fontWeight(this.section === index ? FontWeight.Bold : FontWeight.Normal)
    }.id('main-tab-' + index).accessibilityText(label).layoutWeight(1).height(62).justifyContent(FlexAlign.Center)
      .onClick(() => { this.switchSection(index); })
  }
  build() {
    Stack() {
      if (this.user?.role === 'admin') {
        ManagementView({ mode: 'admin', onBack: () => { this.logout(); } })
      } else if (this.openingShop) {
        ManagementView({ mode: 'apply', onBack: () => { this.openingShop = false; } })
      } else if (this.user?.role === 'merchant') {
        MerchantView({ userId: this.user.id, onLogout: () => { this.logout(); } })
      } else {
      Navigation(this.paths) {
        Column({ space: 0 }) {
          Column({ space: 0 }) {
          Row({ space: 8 }) {
            Search({ value: this.keyword, placeholder: '搜索手机、卫衣、宿舍好物', controller: this.searchController })
              .id('product-search').height(42).layoutWeight(1)
              .backgroundColor('#FFFFFF').borderRadius(12).fontColor('#2B1A17').placeholderColor('#6B5E59')
              .onChange((value: string) => {
                this.keyword = value; clearTimeout(this.searchTimer);
                if (value.trim().length === 0) { this.searchSort = 0; }
                this.searchTimer = setTimeout(() => { this.query = value.trim(); }, 250);
              })
              .onSubmit(() => { clearTimeout(this.searchTimer); this.query = this.keyword.trim(); this.searchController.stopEditing(); })
            if (this.query.length > 0) {
              Button() {
                Row({ space: 3 }) {
                  Text(this.searchSortLabels[this.searchSort]).fontSize(12).fontColor('#C8102E')
                  Text('▾').fontSize(10).fontColor('#C8102E')
                }
              }.id('search-price-sort').width(66).height(32).padding(0).borderRadius(10)
                .backgroundColor('#F9EBED').accessibilityText('搜索排序，当前' + this.searchSortLabels[this.searchSort])
                .bindMenu([
                  { value: '综合排序', action: () => { this.searchSort = 0; this.searchController.stopEditing(); } },
                  { value: '价格升序', action: () => { this.searchSort = 1; this.searchController.stopEditing(); } },
                  { value: '价格降序', action: () => { this.searchSort = 2; this.searchController.stopEditing(); } }
                ])
            }
          }.width('100%').padding({ left: 16, right: 16, top: 6, bottom: 6 })
          Tabs({ barPosition: BarPosition.Start, index: $$this.selected }) {
            ForEach(CATEGORIES, (category: Category, index: number) => {
              TabContent() {
                GoodsList({ categoryId: category.id, keyword: '', onOpen: (product: Product) => {
                  this.openProduct(product);
                } })
              }.tabBar(this.tab(category, index))
            }, (category: Category) => category.id)
          }.id('category-tabs').layoutWeight(1).width('100%').barHeight(50).barMode(BarMode.Fixed).animationDuration(200)
            .onChange((index: number) => { this.selected = index; this.searchController.stopEditing(); })
            .visibility(this.query.length === 0 ? Visibility.Visible : Visibility.None)
          if (this.query.length > 0) {
            GoodsList({ categoryId: 'featured', keyword: this.query, priceSort: this.searchSort, onOpen: (product: Product) => {
              this.openProduct(product);
            } }).layoutWeight(1)
          }
          }.width('100%').layoutWeight(1).visibility(this.section === 0 ? Visibility.Visible : Visibility.None)
          if (this.visitedSections.includes(1)) {
            Column() {
            ForEach([this.user?.id || 0], (accountId: number) => {
            if (this.user) {
              CartView({ userId: this.user?.id || 0, budgetRevision: this.budgetRevision, items: this.cartItems, busy: this.cartBusy, error: this.cartError,
                onQuantity: (id: string, quantity: number) => { this.changeCart(async (cart: CartRepository, userId: number) => { await cart.quantity(userId, id, quantity); }); },
                onSelect: (id: string, selected: boolean) => { this.changeCart(async (cart: CartRepository, userId: number) => { await cart.select(userId, selected, id); }); },
                onSelectAll: (selected: boolean) => { this.changeCart(async (cart: CartRepository, userId: number) => { await cart.select(userId, selected); }); },
                onRemoveSelected: (ids: string[]) => { this.changeCart(async (cart: CartRepository, userId: number) => { await cart.removeSelected(userId, ids); }); },
                onRemove: (id: string) => { this.changeCart(async (cart: CartRepository, userId: number) => { await cart.remove(userId, id); }); },
                onOpen: (product: Product) => { this.openProduct(product); },
                onCheckout: () => { this.checkout(); },
                onBrowse: () => { this.switchSection(0); }, onRetry: () => { this.refreshCart(); } }).layoutWeight(1)
            } else {
              Column({ space: 20 }) {
                Text('登录后查看你的购物车').fontSize(23).fontColor('#2B1A17')
                Text('不同账号的购物车分别保存在本机').fontSize(14).fontColor('#6B5E59')
                this.loginButton()
              }.padding(24).width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
            }
            }, (accountId: number) => String(accountId))
            }.width('100%').layoutWeight(1).visibility(this.section === 1 ? Visibility.Visible : Visibility.None)
          }
          if (this.visitedSections.includes(2)) {
            ForEach([this.user?.id || 0], (accountId: number) => {
              Scroll() { Column() { this.accountPanel() }.padding(20).width('100%') }
                .align(Alignment.Top).layoutWeight(1).width('100%').visibility(this.section === 2 ? Visibility.Visible : Visibility.None)
            }, (accountId: number) => String(accountId))
          }
          if (this.visitedSections.includes(3)) {
          Column() {
            AssistantView({ userId: this.user?.id || 0, onOpen: (product: Product) => { this.openProduct(product); },
              onOrders: () => { if (this.user) { this.openOrders('all'); } else { this.navigator.pushPath({name:'auth'}); } } })
          }.width('100%').layoutWeight(1).visibility(this.section === 3 ? Visibility.Visible : Visibility.None)
          }
          Row() { this.bottomItem('逛逛', 0); this.bottomItem('购物车', 1); this.bottomItem('助手', 3); this.bottomItem('我的', 2) }
            .width('100%').backgroundColor(Color.White)
        }.width('100%').height('100%')
      }.navDestination(this.destination).title(this.navigationTitle).titleMode(NavigationTitleMode.Mini).hideBackButton(true)
        .mode(NavigationMode.Stack).backgroundColor('#FAF7F2')
      if (this.detail !== undefined) {
        ProductDetail({ userId: this.user?.id || 0, product: this.detail, initialQuantity: this.detailQuantity, busy: this.cartBusy,
          favorite: this.favorite, favoriteBusy: this.favoriteBusy,
          onOpenProduct: (product: Product) => { this.openProduct(product); },
          onFavorite: (quantity: number) => { this.toggleFavorite(quantity); },
          onClose: () => { this.closeProduct(); },
          onCart: () => { this.goShopping(1); },
          onConsiderationChanged: () => { this.navigator.changed('think-later'); },
          onBuy: (product: Product, quantity: number) => { this.buyNow(product, quantity); },
          onAdd: (product: Product, quantity: number) => { this.addToCart(product, quantity); } })
      }
      }
    }.width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
