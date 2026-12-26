import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { openDatabase } from '../data/AppDatabase';
import { ManagementRepository, Application, PlatformOrder } from '../data/ManagementRepository';
import { PRODUCTS } from '../data/Catalog';
import { SHOPS, Shop, shopById } from '../data/Shops';
import { Product, formatPrice } from '../model/Product';
import { orderStatus } from '../model/Order';
import { authService } from '../service/AuthService';
@Component
export struct ManagementView {
  mode: string = 'merchant';
  onBack: () => void = () => {};
  @State products: Product[] = [];
  @State shops: Shop[] = [];
  @State applications: Application[] = [];
  @State orders: PlatformOrder[] = [];
  @State editing: boolean = false;
  @State productId: string = '';
  @State name: string = '';
  @State description: string = '';
  @State price: string = '';
  @State stock: string = '100';
  @State category: string = 'home';
  @State imagePath: string = '';
  @State active: boolean = true;
  @State response: string = '';
  @State error: string = '';
  @State busy: boolean = false;
  @State loading: boolean = false;
  @State notice: string = '';
  @State keyword: string = '';
  @State productFilter: string = 'all';
  @State orderShop: string = '';
  private visibleProducts(): Product[] {
    return this.products.filter(product => product.name.toLowerCase().includes(this.keyword.trim().toLowerCase()) &&
      (this.productFilter === 'all' || (this.productFilter === 'low' ? (product.stock || 0) <= 5 : product.active === false)));
  }
  private visibleOrders(): PlatformOrder[] { return this.orders.filter(order => !this.orderShop || order.shopId === this.orderShop); }
  private canApply(): boolean { return !this.applications.some(application => application.status === 'pending' || application.status === 'approved'); }
  private confirmShop(shop: Shop): void {
    if (shop.active === false) { this.perform('enable',shop.id); return; }
    AlertDialog.show({ title:'停用店铺',message:'停用“'+shop.name+'”后将停止新交易，已有订单仍可履约或退款。',
      primaryButton:{value:'取消',action:()=>{}},secondaryButton:{value:'确认停用',action:()=>{this.perform('disable',shop.id);}} });
  }
  private original?: Product;
  private repository?: ManagementRepository;
  aboutToAppear(): void { this.load(); }
  private async load(): Promise<void> {
    if (this.loading) { return; } this.loading = true; this.error = '';
    try {
      this.repository = new ManagementRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
      this.products = PRODUCTS.filter(product => product.shopId === authService.user?.shopId).slice();
      this.shops = SHOPS.slice();
      if(this.mode !== 'merchant') { this.applications = await this.repository.applications(); }
      if(this.mode === 'admin') { this.orders = await this.repository.orders(); }
    } catch(error) { this.error=(error as Error).message; } finally { this.loading=false; }
  }
  private edit(product?: Product): void {
    this.original = product;
    this.productId=product?.id || util.generateRandomUUID(true); this.name=product?.name || ''; this.description=product?.description || '';
    this.price=product ? formatPrice(product.priceCents) : ''; this.stock=String(product?.stock || 0); this.category=product?.categoryId || 'home';
    this.imagePath=product?.image || PRODUCTS[0]?.image || ''; this.active=product?.active !== false; this.editing=true;
  }
  private async perform(action: string, id: string = ''): Promise<void> {
    if(this.busy || this.loading || !this.repository) { return; } this.busy=true; this.error=''; this.notice='';
    try {
      if(action==='save') {
        if(!/^\d+(\.\d{1,2})?$/.test(this.price) || !/^\d+$/.test(this.stock)) { throw new Error('价格最多两位小数，库存需为整数'); }
        const product: Product={id:this.productId,name:this.name.trim(),description:this.description.trim(),categoryId:this.category,priceCents:Math.round(Number(this.price)*100),stock:Number(this.stock),active:this.active,image:this.imagePath,tag:this.original?.tag || '店铺好物',specification:this.original?.specification || '标准款'};
        await this.repository.saveProduct(product); this.editing=false;
      } else if(action==='apply') { await this.repository.apply(this.name,this.description); }
      else if(action==='approve' || action==='reject') { await this.repository.review(Number(id),action==='approve',this.response); this.response=''; }
      else { await this.repository.toggleShop(id,action==='enable'); }
      await this.load();
      if (!this.error) { this.notice=action==='save'?'商品已保存':action==='apply'?'申请已提交，请等待平台审核':'操作已完成'; }
    } catch(error) { this.error=(error as Error).message; } finally { this.busy=false; }
  }
  build() {
    Column({space:12}) {
      Row() { Text(this.mode==='admin'?'平台管理':this.mode==='merchant'?'商品管理':'申请开店').fontSize(24).fontWeight(FontWeight.Bold).layoutWeight(1); Button('返回').backgroundColor('#F9EBED').fontColor('#C8102E').enabled(!this.busy && !this.loading).onClick(this.onBack) }.width('100%')
      if(this.error) { Text(this.error).fontColor('#C8102E') }
      if(this.notice) { Text(this.notice).fontColor('#27805B') }
      if(this.loading) { Text('正在加载…').fontSize(13).fontColor('#6B5E59') }
      Button('刷新').backgroundColor('#F9EBED').fontColor('#C8102E').enabled(!this.busy && !this.loading).onClick(()=>{this.load();})
      Scroll() {
        Column({space:16}) {
          if(this.mode==='merchant') {
            if(!this.editing) {
              Button('新增商品').enabled(!this.busy && !this.loading).backgroundColor('#C8102E').onClick(()=>{this.edit();})
              Search({value:this.keyword,placeholder:'搜索本店商品'}).enabled(!this.busy && !this.loading).onChange((value:string)=>{this.keyword=value;})
              Row({space:8}) {
                ForEach(['all','low','inactive'],(value:string)=>{
                  Button(value==='all'?'全部':value==='low'?'低库存（≤5）':'已下架').fontSize(12)
                    .backgroundColor(this.productFilter===value?'#C8102E':'#6B5E59').onClick(()=>{this.productFilter=value;})
                })
              }
              Text('本店 '+this.products.length+' 件商品 · 低库存 '+this.products.filter(product=>(product.stock||0)<=5).length+' 件').fontSize(12).fontColor('#6B5E59')
              if(!this.loading && this.visibleProducts().length===0) { Text('暂无符合条件的商品').fontColor('#6B5E59') }
              ForEach(this.visibleProducts(),(product:Product)=>{
                Column({space:8}) {
                  Text(product.name).fontSize(17); Text('¥'+formatPrice(product.priceCents)+' · 库存 '+product.stock+' · '+(product.active?'已上架':'已下架'))
                  Button('编辑 / 上下架').backgroundColor('#F9EBED').fontColor('#C8102E').enabled(!this.busy && !this.loading).onClick(()=>{this.edit(product);})
                }.padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
              },(product:Product)=>product.id+':'+product.priceCents+':'+product.stock+':'+product.active)
            }
          }
          if((this.mode==='apply' && this.canApply()) || this.editing) {
            TextInput({text:this.name,placeholder:this.mode==='apply'?'店铺名称':'商品名称'}).maxLength(this.mode==='apply'?30:60).enabled(!this.busy && !this.loading).onChange((value:string)=>{this.name=value;})
            TextArea({text:this.description,placeholder:'介绍（至少5字）'}).maxLength(200).height(100).enabled(!this.busy && !this.loading).onChange((value:string)=>{this.description=value;})
            if(this.editing) {
              TextInput({text:this.price,placeholder:'价格（元）'}).maxLength(12).enabled(!this.busy && !this.loading).onChange((value:string)=>{this.price=value;})
              TextInput({text:this.stock,placeholder:'库存'}).maxLength(7).enabled(!this.busy && !this.loading).onChange((value:string)=>{this.stock=value;})
              Row() { ForEach(['phone','clothing','style','home'],(value:string)=>{Button(value==='phone'?'手机':value==='clothing'?'服饰':value==='style'?'穿搭':'家居').fontSize(12).backgroundColor(this.category===value?'#C8102E':'#6B5E59').onClick(()=>{this.category=value;})}) }
              Text('选择预设商品图片').fontSize(14)
              Scroll() { Row({space:8}) { ForEach(PRODUCTS.filter((product:Product,index:number,all:Product[])=>all.findIndex(candidate=>candidate.image===product.image)===index),(product:Product)=>{ Image($rawfile(product.image)).width(60).height(60).borderRadius(8).border({width:this.imagePath===product.image?2:0,color:'#C8102E'}).onClick(()=>{this.imagePath=product.image;}) },(product:Product)=>product.id) } }.scrollable(ScrollDirection.Horizontal).height(70)
              Row() { Text('上架'); Toggle({type:ToggleType.Switch,isOn:this.active}).onChange((value:boolean)=>{this.active=value;}) }
            }
            Button(this.editing?'保存商品':'提交申请').enabled(!this.busy && !this.loading).backgroundColor('#C8102E').onClick(()=>{this.perform(this.editing?'save':'apply');})
            if(this.editing) { Button('取消编辑').backgroundColor('#F9EBED').fontColor('#C8102E').enabled(!this.busy && !this.loading).onClick(()=>{this.editing=false;}) }
          }
          if(this.mode!=='merchant') {
            if(this.mode==='admin') {
              Text('店铺管理').fontSize(20)
              ForEach(this.shops,(shop:Shop)=>{ Row() { Text(shop.name).layoutWeight(1);Button(shop.active===false?'启用':'停用').backgroundColor('#F9EBED').fontColor('#C8102E').enabled(!this.busy && !this.loading).onClick(()=>{this.confirmShop(shop);}) }.padding(12).backgroundColor(Color.White).width('100%') },(shop:Shop)=>shop.id+':'+shop.active)
              Text('开店审核').fontSize(20)
              TextInput({text:this.response,placeholder:'审核说明，拒绝时必填'}).maxLength(200).enabled(!this.busy && !this.loading).onChange((value:string)=>{this.response=value;})
            }
            ForEach(this.applications,(item:Application)=>{
              Column({space:8}) {
                Text(item.name).fontSize(18);Text(item.description);Text(item.status==='pending'?'待审核':item.status==='approved'?'已通过：退出后重新登录进入商家端':'已拒绝：'+item.response)
                if(this.mode==='admin' && item.status==='pending') { Row() {Button('通过').backgroundColor('#F9EBED').fontColor('#C8102E').enabled(!this.busy && !this.loading).onClick(()=>{this.perform('approve',String(item.userId));});Button('拒绝').backgroundColor('#F9EBED').fontColor('#C8102E').enabled(!this.busy && !this.loading).onClick(()=>{this.perform('reject',String(item.userId));})} }
              }.padding(16).backgroundColor(Color.White).width('100%').borderRadius(14)
            },(item:Application)=>String(item.userId)+item.status+item.response)
            if(this.mode==='admin') {
              Text('订单总览（'+this.visibleOrders().length+'笔）').fontSize(20)
              Scroll() { Row({space:8}) {
                Button('全部店铺').fontSize(12).backgroundColor(!this.orderShop?'#C8102E':'#6B5E59').onClick(()=>{this.orderShop='';})
                ForEach(this.shops,(shop:Shop)=>{ Button(shop.name).fontSize(12).backgroundColor(this.orderShop===shop.id?'#C8102E':'#6B5E59').onClick(()=>{this.orderShop=shop.id;}) },(shop:Shop)=>shop.id)
              } }.scrollable(ScrollDirection.Horizontal).width('100%').height(44)
              Text('已支付净额 ¥'+formatPrice(this.visibleOrders().filter(order=>['paid','shipped','completed'].includes(order.status)).reduce((sum:number,order:PlatformOrder)=>sum+order.amount,0))).fontSize(18).fontColor('#C8102E')
              Text('统计待发货、待收货和已完成订单，排除已退款订单').fontSize(11).fontColor('#6B5E59')
              if(!this.loading && this.visibleOrders().length===0) { Text('该店铺暂无订单').fontColor('#6B5E59') }
              ForEach(this.visibleOrders(),(order:PlatformOrder)=>{Column({space:6}) {Text(shopById(order.shopId).name+' · '+orderStatus(order.status));Text(order.id).fontSize(11);Text('¥'+formatPrice(order.amount))}.padding(12).backgroundColor(Color.White).width('100%')},(order:PlatformOrder)=>order.id+order.status)
            }
          }
        }.width('100%')
      }.align(Alignment.Top).layoutWeight(1).width('100%')
    }.padding(16).width('100%').height('100%').backgroundColor('#FAF7F2')
  }
}
