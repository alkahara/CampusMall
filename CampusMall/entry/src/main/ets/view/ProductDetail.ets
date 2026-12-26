import { available, availabilityText } from '../data/Inventory';
import { productShop } from '../data/Shops';
import { ShopView } from './ShopView';
import { ThinkLaterButton } from './ThinkLaterView';
import { PurchaseBudget } from './PurchaseBudget';
import { ReviewsView } from './ReviewsView';
import { Product, formatPrice } from '../model/Product';
@Component
export struct ProductDetail {
  @Prop product: Product;
  @Prop userId: number = 0;
  onClose: () => void = () => {};
  onCart: () => void = () => {};
  onConsiderationChanged: () => void = () => {};
  onAdd: (product: Product, quantity: number) => void = () => {};
  onBuy: (product: Product, quantity: number) => void = () => {};
  @Prop initialQuantity: number = 1;
  @Prop busy: boolean = false;
  @Prop favorite: boolean = false;
  @Prop favoriteBusy: boolean = false;
  onFavorite: (quantity: number) => void = () => {};
  @State viewingShop: boolean = false;
  onOpenProduct: (product: Product) => void = () => {};
  @State quantity: number = 1;
  aboutToAppear(): void { this.quantity = this.initialQuantity; }
  build() {
    Column() {
      if (this.viewingShop) {
        ShopView({ shopId: productShop(this.product).id, onBack: () => { this.viewingShop = false; },
          onOpen: (product: Product) => { this.viewingShop = false; this.quantity = 1; this.onOpenProduct(product); } })
      } else {
    Column() {
      Row({ space: 8 }) {
        Button({ type: ButtonType.Normal }) {
          Image($rawfile('icons/back.svg')).width(24).height(24)
        }.id('detail-back').width(40).height(40).backgroundColor('#FFFFFF').borderRadius(12)
          .onClick(this.onClose).accessibilityText('返回商品列表')
        Text('好物详情').fontSize(18).fontWeight(FontWeight.Medium).fontColor('#2B1A17')
        Blank()
      }.width('100%').padding({ left: 16, right: 16, top: 10, bottom: 10 })
      Scroll() {
        Column({ space: 20 }) {
          Image($rawfile(this.product.image)).width('100%').aspectRatio(1.15).objectFit(ImageFit.Cover).borderRadius(16)
          Column({ space: 10 }) {
            Text(this.product.tag).fontSize(12).fontColor('#C8102E')
            Text(this.product.name).id('detail-name').fontSize(26).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
            Text('¥ ' + formatPrice(this.product.priceCents)).fontSize(30).fontWeight(FontWeight.Bold).fontColor('#C8102E')
            Text(availabilityText(this.product)).fontSize(13).fontColor(available(this.product)?'#6B5E59':'#C8102E')
            Text(this.product.description).fontSize(16).lineHeight(25).fontColor('#6B5E59')
          }.alignItems(HorizontalAlign.Start).width('100%')
          Button(productShop(this.product).name + ' · 进店逛逛').width('100%').height(44).backgroundColor(Color.White).fontColor('#C8102E').onClick(() => { this.viewingShop = true; })
          Divider().color('#E8DFD9')
          Column({ space: 10 }) {
            Text('商品信息').fontSize(17).fontWeight(FontWeight.Medium).fontColor('#2B1A17')
            Text(this.product.specification).fontSize(14).lineHeight(24).fontColor('#6B5E59')
            Text('展示说明：商品、规格和价格均为课程演示数据，图片为示意图。本应用支持本地下单与模拟支付，不会产生真实交易。')
              .fontSize(12).lineHeight(20).fontColor('#6B5E59')
          }.alignItems(HorizontalAlign.Start).width('100%')
          Row({ space: 12 }) {
            Text('购买数量').fontSize(15).fontColor('#2B1A17')
            Blank()
            Button({ type: ButtonType.Normal }) {
              Image($rawfile('icons/minus.svg')).width(18).height(18)
            }.width(36).height(34).padding(0).borderRadius(10).accessibilityText('减少数量').enabled(!this.busy && this.quantity > 1)
              .backgroundColor('#F9EBED').fontColor('#C8102E').onClick(() => { this.quantity--; })
            Text(String(this.quantity)).width(30).textAlign(TextAlign.Center)
            Button({ type: ButtonType.Normal }) {
              Image($rawfile('icons/plus.svg')).width(18).height(18)
            }.width(36).height(34).padding(0).borderRadius(10).accessibilityText('增加数量').enabled(!this.busy && this.quantity < Math.min(99,this.product.stock === undefined ? 99 : this.product.stock))
              .backgroundColor('#F9EBED').fontColor('#C8102E').onClick(() => { this.quantity++; })
          }.width('100%')
          Column({ space: 16 }) {
            Text('预算提醒').fontSize(17).fontWeight(FontWeight.Bold).fontColor('#2B1A17').width('100%')
            PurchaseBudget({ embedded: true, userId: this.userId, amount: this.product.priceCents * this.quantity })
            Divider().color('#F3ECE7')
            ThinkLaterButton({ userId: this.userId, productId: this.product.id, onChanged: this.onConsiderationChanged })
          }.padding(16).width('100%').backgroundColor('#EEF3F8').borderRadius(16)
          ReviewsView({ productId: this.product.id, userId: this.userId })
          Button('继续逛逛').id('detail-continue').width('100%').height(48).backgroundColor('#C8102E').onClick(this.onClose)
        }.width('100%').padding({ left: 20, right: 20, bottom: 28 })
      }.layoutWeight(1).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
      Row({ space: 8 }) {
        Button({ type: ButtonType.Normal }) {
          Image($rawfile('icons/cart.svg')).width(24).height(24)
        }.id('detail-cart').width(46).height(46).padding(0).borderRadius(14)
          .backgroundColor('#F9EBED').accessibilityText('打开购物车').onClick(this.onCart)
        Button({ type: ButtonType.Normal }) {
          Image($rawfile(this.favorite ? 'icons/heart-filled.svg' : 'icons/heart.svg')).width(24).height(24)
        }.width(46).height(46).padding(0).borderRadius(14).backgroundColor('#F9EBED')
          .enabled(!this.favoriteBusy).accessibilityText(this.favorite ? '取消收藏' : '收藏商品')
          .onClick(() => { this.onFavorite(this.quantity); })
        Button(this.busy ? '正在添加…'  : '加入购物车').id('add-to-cart').layoutWeight(1).height(46).fontSize(13).padding({ left: 4, right: 4 })
          .enabled(!this.busy && available(this.product)).backgroundColor('#F9EBED').fontColor('#C8102E').onClick(() => { this.onAdd(this.product, this.quantity); })
        Button(available(this.product)?'直接付款':availabilityText(this.product)).id('buy-now').layoutWeight(1).height(46).fontSize(13).padding({ left: 4, right: 4 })
          .enabled(!this.busy && available(this.product)).backgroundColor('#C8102E').onClick(() => { this.onBuy(this.product, this.quantity); })
      }.padding({ left: 20, right: 20, top: 10, bottom: 14 }).width('100%').backgroundColor(Color.White)
    }.width('100%').height('100%').backgroundColor('#FAF7F2')
      }
    }.width('100%').height('100%')
  }
}
