import { CatalogPage, Product } from '../model/Product';
import { PRODUCTS } from './Catalog';
export const PAGE_SIZE: number = 6;
export class ProductRepository {
  private latency: number;
  constructor(latency: number = 320) { this.latency = latency; }
  async query(category: string, keyword: string, offset: number, revision: number): Promise<CatalogPage> {
    // 本地异步分页接口，不依赖电商后台。
    await new Promise<void>((resolve: () => void) => { setTimeout(resolve, this.latency); });
    const normalized = keyword.trim().toLowerCase();
    const filtered = PRODUCTS.filter((item: Product) => {
      return (category === 'featured' || item.categoryId === category) &&
        (normalized.length === 0 || (item.name + item.description + item.tag).toLowerCase().includes(normalized));
    });
    const shift = filtered.length === 0 ? 0 : (revision * 3) % filtered.length;
    const ordered: Product[] = filtered.slice(shift).concat(filtered.slice(0, shift));
    const items = ordered.slice(offset, offset + PAGE_SIZE);
    return { items: items, total: filtered.length, hasMore: offset + items.length < filtered.length };
  }
}
