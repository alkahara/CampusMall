import { available } from '../data/Inventory';
import { shopById, productShop } from '../data/Shops';
import { PRODUCTS } from '../data/Catalog';
import { Product, formatPrice } from '../model/Product';
@Component
export struct ShopView {
  shopId: string = 'digital';
  onBack: () => void = () => {};
  onOpen: (product: Product) => void = () => {};
  build() {
    Column({ space: 16 }) {
      Row() {
        Button('返回商品').fontColor('#C8102E').backgroundColor('#F9EBED').onClick(this.onBack)
        Blank()
      }.width('100%')
      Text(shopById(this.shopId).name).fontSize(26).fontWeight(FontWeight.Bold).fontColor('#2B1A17')
      Text(shopById(this.shopId).description).fontSize(14).fontColor('#6B5E59')
      List({ space: 12 }) {
        ForEach(PRODUCTS.filter(available).filter(product => productShop(product).id === this.shopId), (product: Product) => {
          ListItem() {
            Row({ space: 12 }) {
              Image($rawfile(product.image)).width(80).height(90).objectFit(ImageFit.Cover).borderRadius(10)
              Column({ space: 12 }) {
                Text(product.name).fontSize(15).fontColor('#2B1A17').maxLines(2)
                Text('¥' + formatPrice(product.priceCents)).fontSize(20).fontColor('#C8102E')
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            }.padding(14).width('100%').backgroundColor(Color.White).borderRadius(14).onClick(() => { this.onOpen(product); })
          }
        }, (product: Product) => product.id)
      }.layoutWeight(1).width('100%')
    }.padding(16).width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
