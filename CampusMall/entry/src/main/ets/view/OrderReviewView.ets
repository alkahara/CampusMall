import { common } from '@kit.AbilityKit';
import { openDatabase } from '../data/AppDatabase';
import { ReviewRepository } from '../data/ReviewRepository';
import { OrderItem } from '../model/Order';
import { Review } from '../model/Review';

@Component
export struct OrderReviewView {
  @Prop item: OrderItem;
  @Prop userId: number = 0;
  @Prop orderId: string = '';
  onChanged: () => void = () => {};
  private repository?: ReviewRepository;
  @State review?: Review = undefined;
  @State eligible: boolean = false;
  @State loading: boolean = true;
  @State editing: boolean = false;
  @State submitting: boolean = false;
  @State rating: number = 5;
  @State content: string = '';
  @State error: string = '';
  aboutToAppear(): void { this.load(); }
  private async load(): Promise<void> {
    this.loading = true; this.error = ''; this.eligible = false;
    try {
      this.repository = new ReviewRepository(await openDatabase(this.getUIContext().getHostContext() as common.UIAbilityContext));
      const reviews = await this.repository.list(this.item.productId);
      this.review = reviews.find((review: Review) => review.userId === this.userId && review.orderId === this.orderId);
      this.eligible = !this.review && await this.repository.canReview(this.userId, this.orderId, this.item.productId);
    } catch { this.error = '评价读取失败，请重试'; }
    finally { this.loading = false; }
  }
  private async submit(): Promise<void> {
    if (this.submitting || this.loading || !this.eligible || !this.repository) { return; }
    this.submitting = true; this.error = '';
    try {
      await this.repository.add(this.userId, this.orderId, this.item.productId, this.rating, this.content);
      this.content = ''; this.editing = false; this.onChanged();
      await this.load();
    } catch (error) { this.error = (error as Error).message || '评价提交失败，请重试'; }
    finally { this.submitting = false; }
  }
  build() {
    Column({ space: 12 }) {
      Row({ space: 10 }) {
        Image($rawfile(this.item.image)).width(44).height(48).objectFit(ImageFit.Cover).borderRadius(8)
        Text(this.item.name).fontSize(14).fontColor('#2B1A17').layoutWeight(1)
        if (this.review) {
          Text('已评价').fontSize(12).fontColor('#6B5E59')
        } else if (!this.editing && this.eligible && !this.loading) {
          Button('写评价').id('order-review-open-' + this.item.productId).height(34).fontSize(12)
            .backgroundColor('#F9EBED').fontColor('#C8102E')
            .onClick(() => { this.editing = true; this.error = ''; })
        }
      }.width('100%')
      if (this.loading) {
        Text('正在读取评价…').fontSize(13).fontColor('#6B5E59')
      } else if (this.review) {
        Rating({ rating: this.review.rating, indicator: true }).stars(5).width(160).height(28)
        Text(this.review.content).fontSize(14).lineHeight(22).fontColor('#2B1A17')
        Text(new Date(this.review.createdAt).toLocaleDateString()).fontSize(11).fontColor('#6B5E59')
      } else if (this.editing && this.eligible) {
        Rating({ rating: this.rating, indicator: false }).stars(5).stepSize(1).width(180).height(32)
          .enabled(!this.submitting).onChange((value: number) => { this.rating = value; })
        TextArea({ text: this.content, placeholder: '商品用起来怎么样？分享你的感受' })
          .id('order-review-content-' + this.item.productId).maxLength(300).height(100).fontSize(14)
          .backgroundColor('#FAF7F2').enabled(!this.submitting)
          .onChange((value: string) => { this.content = value; })
        Row({ space: 10 }) {
          Button('取消').layoutWeight(1).height(40).backgroundColor('#F9EBED').fontColor('#C8102E')
            .enabled(!this.submitting).onClick(() => { this.editing = false; this.error = ''; })
          Button(this.submitting ? '正在提交…' : '发表评价').id('order-review-submit-' + this.item.productId)
            .layoutWeight(1).height(40).fontSize(14).backgroundColor('#C8102E')
            .enabled(!this.submitting && this.content.trim().length > 0).onClick(() => { this.submit(); })
        }.width('100%')
      } else if (!this.eligible && !this.error) {
        Text('确认收货并完成订单后才可评价').fontSize(12).fontColor('#6B5E59')
      }
      if (this.error) {
        Text(this.error).fontSize(13).fontColor('#C8102E')
        Button('重新读取').fontSize(12).backgroundColor('#F9EBED').fontColor('#C8102E')
          .enabled(!this.loading && !this.submitting).onClick(() => { this.load(); })
      }
    }.id('order-review-' + this.item.productId).width('100%').alignItems(HorizontalAlign.Start)
  }
}
