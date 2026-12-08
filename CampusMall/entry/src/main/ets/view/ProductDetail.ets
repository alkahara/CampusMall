import { Product, formatPrice } from '../model/Product';
@Component
export struct ProductDetail {
  @Prop product: Product;
  onClose: () => void = () => {};
  onCart: () => void = () => {};
  onAdd: (product: Product, quantity: number) => void = () => {};
  @Prop initialQuantity: number = 1;
  @Prop busy: boolean = false;
  @Prop favorite: boolean = false;
  @Prop favoriteBusy: boolean = false;
  onFavorite: (quantity: number) => void = () => {};
  @State quantity: number = 1;
  aboutToAppear(): void { this.quantity = this.initialQuantity; }
  build() {
    Column() {
      Row({ space: 12 }) {
        Button({ type: ButtonType.Normal }) {
          Image($rawfile('icons/back.svg')).width(24).height(24)
        }.id('detail-back').width(40).height(40).backgroundColor('#FFFFFF').borderRadius(12)
          .onClick(this.onClose).accessibilityText('返回商品列表')
        Text('好物详情').fontSize(18).fontWeight(FontWeight.Medium).fontColor('#183D32')
        Blank()
      }.width('100%').padding({ left: 16, right: 16, top: 10, bottom: 10 })
      Scroll() {
        Column({ space: 20 }) {
          Image($rawfile(this.product.image)).width('100%').aspectRatio(1.15).objectFit(ImageFit.Cover).borderRadius(16)
          Column({ space: 10 }) {
            Text(this.product.tag).fontSize(12).fontColor('#245C48')
            Text(this.product.name).id('detail-name').fontSize(26).fontWeight(FontWeight.Bold).fontColor('#183D32')
            Text('¥ ' + formatPrice(this.product.priceCents)).fontSize(30).fontWeight(FontWeight.Bold).fontColor('#B74728')
            Text(this.product.description).fontSize(16).lineHeight(25).fontColor('#59665E')
          }.alignItems(HorizontalAlign.Start).width('100%')
          Divider().color('#E6EAE3')
          Column({ space: 10 }) {
            Text('商品信息').fontSize(17).fontWeight(FontWeight.Medium).fontColor('#183D32')
            Text(this.product.specification).fontSize(14).lineHeight(24).fontColor('#59665E')
            Text('展示说明：商品、规格和价格均为课程演示数据，图片为示意图。本应用支持本地下单与模拟支付，不会产生真实交易。')
              .fontSize(12).lineHeight(20).fontColor('#59665E')
          }.alignItems(HorizontalAlign.Start).width('100%')
          Row({ space: 12 }) {
            Text('购买数量').fontSize(15).fontColor('#183D32')
            Blank()
            Button({ type: ButtonType.Normal }) {
              Image($rawfile('icons/minus.svg')).width(18).height(18)
            }.width(36).height(34).padding(0).borderRadius(10).accessibilityText('减少数量').enabled(!this.busy && this.quantity > 1)
              .backgroundColor('#EAF1E8').fontColor('#245C48').onClick(() => { this.quantity--; })
            Text(String(this.quantity)).width(30).textAlign(TextAlign.Center)
            Button({ type: ButtonType.Normal }) {
              Image($rawfile('icons/plus.svg')).width(18).height(18)
            }.width(36).height(34).padding(0).borderRadius(10).accessibilityText('增加数量').enabled(!this.busy && this.quantity < 99)
              .backgroundColor('#EAF1E8').fontColor('#245C48').onClick(() => { this.quantity++; })
          }.width('100%')
          Button('继续逛逛').id('detail-continue').width('100%').height(48).backgroundColor('#245C48').onClick(this.onClose)
        }.width('100%').padding({ left: 20, right: 20, bottom: 28 })
      }.layoutWeight(1).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
      Row({ space: 12 }) {
        Button({ type: ButtonType.Normal }) {
          Image($rawfile('icons/cart.svg')).width(24).height(24)
        }.id('detail-cart').width(46).height(46).padding(0).borderRadius(14)
          .backgroundColor('#EAF1E8').accessibilityText('打开购物车').onClick(this.onCart)
        Button({ type: ButtonType.Normal }) {
          Image($rawfile(this.favorite ? 'icons/heart-filled.svg' : 'icons/heart.svg')).width(24).height(24)
        }.width(46).height(46).padding(0).borderRadius(14).backgroundColor('#EAF1E8')
          .enabled(!this.favoriteBusy).accessibilityText(this.favorite ? '取消收藏' : '收藏商品')
          .onClick(() => { this.onFavorite(this.quantity); })
        Button(this.busy ? '正在添加…'  : '加入购物车').id('add-to-cart').layoutWeight(1).height(46)
          .enabled(!this.busy).backgroundColor('#245C48').onClick(() => { this.onAdd(this.product, this.quantity); })
      }.padding({ left: 20, right: 20, top: 10, bottom: 14 }).width('100%').backgroundColor(Color.White)
    }.width('100%').height('100%').backgroundColor('#F7F8F5')
  }
}
