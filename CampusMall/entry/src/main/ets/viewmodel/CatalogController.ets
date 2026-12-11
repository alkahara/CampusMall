import { CatalogSnapshot, Product } from '../model/Product';
import { ProductRepository } from '../data/ProductRepository';
export class CatalogController {
  private repository: ProductRepository;
  private publish: (snapshot: CatalogSnapshot) => void;
  private category: string = 'featured';
  private keyword: string = '';
  private sort: number = 0;
  private generation: number = 0;
  private replaceOnFetch: boolean = false;
  private state: CatalogSnapshot = {
    items: [], total: 0, loading: false, refreshing: false,
    hasMore: true, revision: 0, error: ''
  };
  constructor(repository: ProductRepository, publish: (snapshot: CatalogSnapshot) => void) {
    this.repository = repository; this.publish = publish;
  }
  private emit(): void {
    this.publish({
      items: this.state.items.slice(), total: this.state.total,
      loading: this.state.loading, refreshing: this.state.refreshing,
      hasMore: this.state.hasMore, revision: this.state.revision, error: this.state.error
    });
  }
  async select(category: string, keyword: string, sort: number = 0): Promise<void> {
    this.category = category; this.keyword = keyword; this.state.revision = 0;
    this.sort = sort;
    await this.reset(false);
  }
  async refresh(): Promise<void> {
    if (this.state.refreshing) { return; }
    this.state.revision++;
    await this.reset(true);
  }
  private async reset(refreshing: boolean): Promise<void> {
    const request = ++this.generation;
    this.replaceOnFetch = refreshing;
    if (!refreshing) { this.state.items = []; this.state.total = 0; this.state.hasMore = true; }
    this.state.loading = true; this.state.refreshing = refreshing; this.state.error = '';
    this.emit();
    await this.fetch(request, 0);
  }
  async loadMore(): Promise<void> {
    if (this.state.loading || !this.state.hasMore || this.state.error.length > 0) { return; }
    this.state.loading = true; this.emit();
    await this.fetch(this.generation, this.state.items.length);
  }
  async retry(): Promise<void> {
    if (this.state.loading) { return; }
    this.state.error = ''; this.state.loading = true; this.emit();
    await this.fetch(this.generation, this.replaceOnFetch ? 0 : this.state.items.length);
  }
  private async fetch(request: number, offset: number): Promise<void> {
    try {
      const page = await this.repository.query(this.category, this.keyword, offset, this.state.revision, this.sort);
      // 选择新分类、搜索或刷新后丢弃旧请求，避免数据串页。
      if (request !== this.generation) { return; }
      const retained: Product[] = this.replaceOnFetch ? [] : this.state.items;
      const known = retained.map((item: Product) => item.id);
      this.state.items = retained.concat(page.items.filter((item: Product) => !known.includes(item.id)));
      this.replaceOnFetch = false;
      this.state.total = page.total; this.state.hasMore = page.hasMore;
    } catch {
      if (request !== this.generation) { return; }
      this.state.error = '暂时无法读取商品，请重试';
    }
    if (request !== this.generation) { return; }
    this.state.loading = false; this.state.refreshing = false; this.emit();
  }
  dispose(): void { this.generation++; }
}
