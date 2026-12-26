import { available } from '../data/Inventory';
import { SHOPS, productShop } from '../data/Shops';
import { PurchaseBudget } from './PurchaseBudget';
import { CartItem, cartQuantity, cartTotal } from '../model/CartItem';
import { Product, formatPrice } from '../model/Product';

@Component
export struct CartView {
  private groupedItems(): CartItem[] {
    const result: CartItem[] = [];
    for (const shop of SHOPS) { result.push(...this.items.filter(item => productShop(item.product).id === shop.id)); }
    return result;
  }
  @Prop userId: number = 0;
  @Prop budgetRevision: number = 0;
  @State managing: boolean = false;
  @Prop items: CartItem[] = [];
  @Prop busy: boolean = false;
  @Prop error: string = '';
  onQuantity: (id: string, quantity: number) => void = () => {};
  onSelect: (id: string, selected: boolean) => void = () => {};
  onSelectAll: (selected: boolean) => void = () => {};
  onRemove: (id: string) => void = () => {};
  onRemoveSelected: (ids: string[]) => void = () => {};
  onOpen: (product: Product) => void = () => {};
  onBrowse: () => void = () => {};
  onRetry: () => void = () => {};
  onCheckout: () => void = () => {};

  build() {
    Column({ space: 0 }) {
      if (this.error.length > 0) {
        Row({ space: 8 }) {
          Text(this.error).fontSize(12).fontColor('#C8102E').layoutWeight(1)
          Button('重试').fontSize(12).enabled(!this.busy).onClick(this.onRetry)
        }.padding(12).width('100%')
      }
      if (this.items.length === 0) {
        Column({ space: 18 }) {
          Text(this.busy ? '正在读取购物车…' : '购物车还是空的').fontSize(23).fontColor('#2B1A17')
          Text('发现喜欢的商品后，可以在详情页加入购物车').fontSize(14).fontColor('#6B5E59')
          Button('去逛逛').backgroundColor('#C8102E').onClick(this.onBrowse)
        }.padding(24).width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        Row() {
          Text('共 ' + cartQuantity(this.items) + ' 件商品').fontSize(13).fontColor('#6B5E59')
          Blank()
          Button(this.managing ? '完成' : '管理', { type: ButtonType.Normal }).id('cart-manage')
            .fontSize(14).fontColor('#C8102E').backgroundColor(Color.Transparent).height(40)
            .enabled(!this.busy).onClick(() => { this.managing = !this.managing; })
        }.width('100%').padding(16)
        List({ space: 12 }) {
          ForEach(this.groupedItems(), (item: CartItem) => {
            ListItem() {
              Column({ space: 12 }) {
                if (this.items.find(entry => productShop(entry.product).id === productShop(item.product).id)?.product.id === item.product.id) {
                  Text(productShop(item.product).name).fontSize(16).fontWeight(FontWeight.Bold).fontColor('#2B1A17').width('100%')
                  Divider().color('#F3ECE7')
                }
                Row({ space: 10 }) {
                  Checkbox().select(item.selected).selectedColor('#C8102E').enabled(!this.busy)
                    .onChange((selected: boolean) => { if (selected !== item.selected) { this.onSelect(item.product.id, selected); } })
                  Image($rawfile(item.product.image)).width(76).height(88).objectFit(ImageFit.Cover).borderRadius(10)
                    .onClick(() => { this.onOpen(item.product); })
                  Column({ space: 8 }) {
                    Text(item.product.name).fontSize(15).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                      .fontColor('#2B1A17').onClick(() => { this.onOpen(item.product); })
                    Text('¥ ' + formatPrice(item.product.priceCents)).fontSize(18).fontColor('#C8102E').fontWeight(FontWeight.Bold)
                    if (!available(item.product)) { Text('商品已下架、售罄或店铺停用').fontSize(11).fontColor('#C8102E') }
                    Text('小计 ¥ ' + formatPrice(item.product.priceCents * item.quantity)).fontSize(12).fontColor('#6B5E59')
                  }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                }.width('100%')
                Row({ space: 10 }) {
                  Button('删除').fontSize(12).fontColor('#6B5E59').backgroundColor(Color.Transparent).enabled(!this.busy)
                    .onClick(() => {
                      AlertDialog.show({ title: '移除商品', message: '确定从购物车移除此商品？',
                        primaryButton: { value: '取消', action: () => {} },
                        secondaryButton: { value: '移除', action: () => { this.onRemove(item.product.id); } } });
                    })
                  Blank()
                  Button({ type: ButtonType.Normal }) {
                    Image($rawfile('icons/minus.svg')).width(18).height(18)
                  }.width(36).height(34).padding(0).borderRadius(10).backgroundColor('#F9EBED').accessibilityText('减少数量')
                    .enabled(!this.busy && item.quantity > 1).onClick(() => { this.onQuantity(item.product.id, item.quantity - 1); })
                  Text(String(item.quantity)).width(28).textAlign(TextAlign.Center).fontColor('#2B1A17')
                  Button({ type: ButtonType.Normal }) {
                    Image($rawfile('icons/plus.svg')).width(18).height(18)
                  }.width(36).height(34).padding(0).borderRadius(10).backgroundColor('#F9EBED').accessibilityText('增加数量')
                    .enabled(!this.busy && item.quantity < 99).onClick(() => { this.onQuantity(item.product.id, item.quantity + 1); })
                }.width('100%')
              }.padding(14).backgroundColor(Color.White).borderRadius(14)
            }
          }, (item: CartItem) => item.product.id + ':' + item.quantity + ':' + item.selected)
        }.width('100%').padding({ left: 16, right: 16 }).layoutWeight(1)
        Row({ space: 8 }) {
          Checkbox().select(this.items.every((item: CartItem) => item.selected)).selectedColor('#C8102E').enabled(!this.busy)
            .onChange((selected: boolean) => {
              if (selected !== this.items.every((item: CartItem) => item.selected)) { this.onSelectAll(selected); }
            })
          Text('全选').fontSize(13).fontColor('#2B1A17')
          Blank()
          Column({ space: 3 }) {
            if (!this.managing) {
              Text('合计 ¥ ' + formatPrice(cartTotal(this.items))).fontSize(17).fontWeight(FontWeight.Bold).fontColor('#C8102E')
            }
            Text('已选 ' + cartQuantity(this.items, true) + ' 件').fontSize(12).fontColor('#6B5E59')
          }.alignItems(HorizontalAlign.End)
        }.padding(16).width('100%').backgroundColor(Color.White)
        if (!this.managing) { PurchaseBudget({ revision: this.budgetRevision, userId: this.userId, amount: cartTotal(this.items) }) }
        if (this.managing) {
          Button('删除所选（' + cartQuantity(this.items, true) + '）').id('cart-delete-selected').width('90%').height(46)
            .backgroundColor('#C8102E').enabled(!this.busy && !this.error && cartQuantity(this.items, true) > 0)
            .onClick(() => {
              const ids = this.items.filter((item: CartItem) => item.selected).map((item: CartItem) => item.product.id);
              AlertDialog.show({ title: '删除所选商品', message: '确定从购物车删除所选的 ' + ids.length + ' 种商品？',
                primaryButton: { value: '取消', action: () => {} },
                secondaryButton: { value: '删除', action: () => { this.onRemoveSelected(ids); } } });
            }).margin({ top: 8, bottom: 12 })
        } else {
          Button('去结算（' + cartQuantity(this.items, true) + '）').id('checkout').width('90%').height(46)
            .backgroundColor('#C8102E').enabled(!this.busy && !this.error && cartQuantity(this.items, true) > 0)
            .onClick(this.onCheckout).margin({ top: 8, bottom: 12 })
        }
      }
    }.width('100%').height('100%')
  }
}
