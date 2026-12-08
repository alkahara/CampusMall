import { CartItem, cartQuantity, cartTotal } from '../model/CartItem';
import { Product, formatPrice } from '../model/Product';

@Component
export struct CartView {
  @Prop items: CartItem[] = [];
  @Prop busy: boolean = false;
  @Prop error: string = '';
  onQuantity: (id: string, quantity: number) => void = () => {};
  onSelect: (id: string, selected: boolean) => void = () => {};
  onSelectAll: (selected: boolean) => void = () => {};
  onRemove: (id: string) => void = () => {};
  onOpen: (product: Product) => void = () => {};
  onBrowse: () => void = () => {};
  onRetry: () => void = () => {};
  onCheckout: () => void = () => {};

  build() {
    Column({ space: 0 }) {
      if (this.error.length > 0) {
        Row({ space: 8 }) {
          Text(this.error).fontSize(12).fontColor('#B74728').layoutWeight(1)
          Button('重试').fontSize(12).enabled(!this.busy).onClick(this.onRetry)
        }.padding(12).width('100%')
      }
      if (this.items.length === 0) {
        Column({ space: 18 }) {
          Text(this.busy ? '正在读取购物车…' : '购物车还是空的').fontSize(23).fontColor('#183D32')
          Text('发现喜欢的商品后，可以在详情页加入购物车').fontSize(14).fontColor('#59665E')
          Button('去逛逛').backgroundColor('#245C48').onClick(this.onBrowse)
        }.padding(24).width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        Row() {
          Text('共 ' + cartQuantity(this.items) + ' 件商品').fontSize(13).fontColor('#59665E')
          Blank()
          Text(this.busy ? '正在保存…' : '已保存到本机').fontSize(12).fontColor('#59665E')
        }.width('100%').padding(16)
        List({ space: 12 }) {
          ForEach(this.items, (item: CartItem) => {
            ListItem() {
              Column({ space: 12 }) {
                Row({ space: 10 }) {
                  Checkbox().select(item.selected).selectedColor('#245C48').enabled(!this.busy)
                    .onChange((selected: boolean) => { if (selected !== item.selected) { this.onSelect(item.product.id, selected); } })
                  Image($rawfile(item.product.image)).width(76).height(88).objectFit(ImageFit.Cover).borderRadius(10)
                    .onClick(() => { this.onOpen(item.product); })
                  Column({ space: 8 }) {
                    Text(item.product.name).fontSize(15).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                      .fontColor('#183D32').onClick(() => { this.onOpen(item.product); })
                    Text('¥ ' + formatPrice(item.product.priceCents)).fontSize(18).fontColor('#B74728').fontWeight(FontWeight.Bold)
                    Text('小计 ¥ ' + formatPrice(item.product.priceCents * item.quantity)).fontSize(12).fontColor('#59665E')
                  }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                }.width('100%')
                Row({ space: 10 }) {
                  Button('删除').fontSize(12).fontColor('#59665E').backgroundColor(Color.Transparent).enabled(!this.busy)
                    .onClick(() => {
                      AlertDialog.show({ title: '移除商品', message: '确定从购物车移除此商品？',
                        primaryButton: { value: '取消', action: () => {} },
                        secondaryButton: { value: '移除', action: () => { this.onRemove(item.product.id); } } });
                    })
                  Blank()
                  Button({ type: ButtonType.Normal }) {
                    Image($rawfile('icons/minus.svg')).width(18).height(18)
                  }.width(36).height(34).padding(0).borderRadius(10).backgroundColor('#EAF1E8').accessibilityText('减少数量')
                    .enabled(!this.busy && item.quantity > 1).onClick(() => { this.onQuantity(item.product.id, item.quantity - 1); })
                  Text(String(item.quantity)).width(28).textAlign(TextAlign.Center).fontColor('#183D32')
                  Button({ type: ButtonType.Normal }) {
                    Image($rawfile('icons/plus.svg')).width(18).height(18)
                  }.width(36).height(34).padding(0).borderRadius(10).backgroundColor('#EAF1E8').accessibilityText('增加数量')
                    .enabled(!this.busy && item.quantity < 99).onClick(() => { this.onQuantity(item.product.id, item.quantity + 1); })
                }.width('100%')
              }.padding(14).backgroundColor(Color.White).borderRadius(14)
            }
          }, (item: CartItem) => item.product.id + ':' + item.quantity + ':' + item.selected)
        }.width('100%').padding({ left: 16, right: 16 }).layoutWeight(1)
        Row({ space: 8 }) {
          Checkbox().select(this.items.every((item: CartItem) => item.selected)).selectedColor('#245C48').enabled(!this.busy)
            .onChange((selected: boolean) => {
              if (selected !== this.items.every((item: CartItem) => item.selected)) { this.onSelectAll(selected); }
            })
          Text('全选').fontSize(13).fontColor('#183D32')
          Blank()
          Column({ space: 3 }) {
            Text('合计 ¥ ' + formatPrice(cartTotal(this.items))).fontSize(17).fontWeight(FontWeight.Bold).fontColor('#B74728')
            Text('已选 ' + cartQuantity(this.items, true) + ' 件').fontSize(12).fontColor('#59665E')
          }.alignItems(HorizontalAlign.End)
        }.padding(16).width('100%').backgroundColor(Color.White)
        Button('去结算（' + cartQuantity(this.items, true) + '）').id('checkout').width('90%').height(46)
          .backgroundColor('#245C48').enabled(!this.busy && !this.error && cartQuantity(this.items, true) > 0)
          .onClick(this.onCheckout).margin({ top: 8, bottom: 12 })
      }
    }.width('100%').height('100%')
  }
}
