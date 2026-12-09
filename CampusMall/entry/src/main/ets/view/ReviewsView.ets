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
  @State eligible: boolean = false;
  @State loading: boolean = true;
  @State submitting: boolean = false;
  @State rating: number = 5;
  @State content: string = '';
  @State error: string = '';
  aboutToAppear(): void { this.load(); }
  private async load(): Promise<void> {
    this.loading = true; this.error = '';
    try {
      this.repository = new ReviewRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
      this.reviews = await this.repository.list(this.productId);
      this.eligible = await this.repository.canReview(this.userId, this.productId);
    } catch { this.error = '评价读取失败，请重试'; }
    finally { this.loading = false; }
  }
  private async submit(): Promise<void> {
    if (this.submitting || !this.repository) { return; }
    this.submitting = true; this.error = '';
    try {
      await this.repository.add(this.userId, this.productId, this.rating, this.content);
      this.content = '';
      await this.load();
    } catch (error) { this.error = (error as Error).message || '评价提交失败，请重试'; }
    finally { this.submitting = false; }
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
              Text(review.rating + ' 星').fontSize(13).fontColor('#C8102E')
            }.width('100%')
            Text(review.content).fontSize(14).lineHeight(22).fontColor('#2B1A17')
            Text(new Date(review.createdAt).toLocaleDateString()).fontSize(11).fontColor('#6B5E59')
          }.alignItems(HorizontalAlign.Start).width('100%').padding(14).backgroundColor('#FAF7F2').borderRadius(12)
        }, (review: Review) => String(review.userId))
        if (this.reviews.some((review: Review) => review.userId === this.userId)) {
          Text('你已评价过这件商品').fontSize(12).fontColor('#6B5E59')
        } else if (this.eligible) {
          Text('写下你的评价').fontSize(15).fontColor('#2B1A17')
          Rating({ rating: this.rating, indicator: false }).stars(5).stepSize(1).width(180).height(32)
            .enabled(!this.submitting).onChange((value: number) => { this.rating = value; })
          TextArea({ text: this.content, placeholder: '商品用起来怎么样？分享你的感受' }).id('review-content')
            .maxLength(300).height(100).fontSize(14).backgroundColor('#FAF7F2')
            .enabled(!this.submitting).onChange((value: string) => { this.content = value; })
          Button(this.submitting ? '正在提交…' : '发表评价').id('review-submit').fontSize(14).backgroundColor('#C8102E')
            .enabled(!this.submitting && this.content.trim().length > 0).onClick(() => { this.submit(); })
        } else {
          Text(this.userId > 0 ? '购买并完成模拟支付后可发表评价' : '登录并购买后可发表评价')
            .fontSize(12).fontColor('#6B5E59')
        }
      }
      if (this.error) {
        Text(this.error).fontSize(13).fontColor('#C8102E')
        Button('重新读取').fontSize(12).backgroundColor('#F9EBED').fontColor('#C8102E')
          .enabled(!this.submitting).onClick(() => { this.load(); })
      }
      Text('评价保存在本机，仅供本地演示').fontSize(11).fontColor('#6B5E59')
    }.id('product-reviews').alignItems(HorizontalAlign.Start).padding(16).width('100%').backgroundColor(Color.White).borderRadius(14)
  }
}
