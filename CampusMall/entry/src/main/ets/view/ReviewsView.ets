import { common } from '@kit.AbilityKit';
import { openDatabase } from '../data/AppDatabase';
import { ReviewRepository } from '../data/ReviewRepository';
import { Review } from '../model/Review';

@Component
export struct ReviewsView {
  @Prop productId: string = '';
  @Prop userId: number = 0;
  private repository?: ReviewRepository;
  @State reviews: Review[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  aboutToAppear(): void { this.load(); }
  private async load(): Promise<void> {
    this.loading = true; this.error = '';
    try {
      this.repository = new ReviewRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
      this.reviews = await this.repository.list(this.productId);
    } catch { this.error = '评价读取失败，请重试'; }
    finally { this.loading = false; }
  }
  build() {
    Column({ space: 14 }) {
      Row() {
        Text('用户评价（' + this.reviews.length + '）').fontSize(17).fontWeight(FontWeight.Medium).fontColor('#2B1A17')
        Blank()
        if (this.reviews.length > 0) {
          Text((this.reviews.reduce((sum: number, review: Review) => sum + review.rating, 0) / this.reviews.length).toFixed(1) + ' 分')
            .fontSize(14).fontColor('#C8102E')
        }
      }.width('100%')
      if (this.loading) {
        Text('正在读取评价…').fontSize(13).fontColor('#6B5E59')
      } else {
        if (this.reviews.length === 0 && !this.error) {
          Text('暂无评价，期待你的使用感受').fontSize(14).fontColor('#6B5E59')
        }
        ForEach(this.reviews, (review: Review) => {
          Column({ space: 8 }) {
            Row() {
              Text(review.nickname).fontSize(14).fontWeight(FontWeight.Medium).fontColor('#2B1A17').layoutWeight(1)
              Rating({ rating: review.rating, indicator: true }).stars(5).width(96).height(20)
                .accessibilityText(review.rating + '星')
            }.width('100%')
            Text(review.content).fontSize(14).lineHeight(22).fontColor('#2B1A17')
            Text(new Date(review.createdAt).toLocaleDateString()).fontSize(11).fontColor('#6B5E59')
          }.alignItems(HorizontalAlign.Start).width('100%').padding(14).backgroundColor('#FAF7F2').borderRadius(12)
        }, (review: Review) => review.orderId)
      }
      if (this.error) {
        Text(this.error).fontSize(13).fontColor('#C8102E')
        Button('重新读取').fontSize(12).backgroundColor('#F9EBED').fontColor('#C8102E')
          .enabled(!this.loading).onClick(() => { this.load(); })
      }
      Text('评价保存在本机，仅供本地演示').fontSize(11).fontColor('#6B5E59')
    }.id('product-reviews').alignItems(HorizontalAlign.Start).padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
  }
}
