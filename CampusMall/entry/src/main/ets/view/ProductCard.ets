import { formatPrice, Product } from '../model/Product';
@Component
export struct ProductCard {
  @Prop product: Product;
  onOpen: (product: Product) => void = () => {};
  build() {
    Row({ space: 12 }) {
      Image($rawfile(this.product.image)).width(100).height(108).objectFit(ImageFit.Cover).borderRadius(10)
        .accessibilityText(this.product.name + '商品图片')
      Column({ space: 6 }) {
        Text(this.product.tag).fontSize(10).fontWeight(FontWeight.Medium).fontColor('#C8102E')
          .backgroundColor('#F9EBED').borderRadius(4).padding({ left: 6, right: 6, top: 3, bottom: 3 })
        Text(this.product.name).fontSize(16).fontWeight(FontWeight.Medium).fontColor('#2B1A17')
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.product.description).fontSize(12).fontColor('#6B5E59')
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Row({ space: 3 }) {
          Text('¥').fontSize(12).fontColor('#C8102E').padding({ bottom: 2 })
          Text(formatPrice(this.product.priceCents)).fontSize(21).fontWeight(FontWeight.Bold).fontColor('#C8102E')
          Blank()
          Image($rawfile('icons/arrow.svg')).width(18).height(18)
        }.width('100%').alignItems(VerticalAlign.Bottom)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1).constraintSize({ minHeight: 108 })
    }.id('product-' + this.product.id).padding(12).width('100%').backgroundColor('#FFFFFF').borderRadius(14)
      .onClick(() => this.onOpen(this.product)).accessibilityGroup(true)
      .accessibilityText(this.product.name + '，' + formatPrice(this.product.priceCents) + '元，查看详情')
  }
}
