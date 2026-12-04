import { Product, formatPrice } from '../model/Product';
@Component
export struct ProductDetail {
  @Prop product: Product;
  onClose: () => void = () => {};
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
            Text('展示说明：商品、规格和价格均为课程演示数据，图片为示意图。本应用提供浏览与筛选，不提供真实购买服务。')
              .fontSize(12).lineHeight(20).fontColor('#59665E')
          }.alignItems(HorizontalAlign.Start).width('100%')
          Button('继续逛逛').id('detail-continue').width('100%').height(48).backgroundColor('#245C48').onClick(this.onClose)
        }.width('100%').padding({ left: 20, right: 20, bottom: 28 })
      }.layoutWeight(1).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
    }.width('100%').height('100%').backgroundColor('#F7F8F5')
  }
}
