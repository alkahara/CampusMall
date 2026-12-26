import { available } from './Inventory';
import { CatalogPage, Product } from '../model/Product';
import { PRODUCTS } from './Catalog';
export const PAGE_SIZE: number = 6;

const SEARCH_ALIASES: string[][] = [
  ['杯', '杯子', '马克杯', '水杯', '陶瓷杯'],
  ['手机', '智能手机'],
  ['t恤', '短袖', '体恤', 't-shirt', 'tshirt'],
  ['双肩包', '背包', '书包'],
  ['运动鞋', '鞋子', '球鞋'],
  ['棒球帽', '帽子', '鸭舌帽'],
  ['腕表', '手表'],
  ['靠枕', '抱枕'],
  ['台灯', '阅读灯'],
  ['盆栽', '绿植']
];

function normalize(value: string): string {
  return value.toLowerCase().replace(/\s+/g, '');
}

function searchScore(item: Product, keyword: string, aliases: string[]): number {
  const name = normalize(item.name);
  const fields = normalize(item.tag + ' ' + item.description + ' ' + item.specification);
  if (name.includes(keyword)) { return 3; }
  if (aliases.some((alias: string) => name.includes(alias))) { return 2; }
  if (fields.includes(keyword) || aliases.some((alias: string) => fields.includes(alias))) { return 1; }
  return 0;
}

export class ProductRepository {
  private latency: number;
  constructor(latency: number = 0) { this.latency = latency; }
  async query(category: string, keyword: string, offset: number, revision: number, sort: number = 0): Promise<CatalogPage> {
    // 本地异步分页接口，不依赖电商后台。
    if (this.latency > 0) { await new Promise<void>((resolve: () => void) => { setTimeout(resolve, this.latency); }); }
    const normalized = normalize(keyword);
    let ordered: Product[];
    if (normalized.length > 0) {
      const aliases = SEARCH_ALIASES.find((group: string[]) => group.includes(normalized)) || [];
      ordered = PRODUCTS.filter(available).filter((item: Product) => searchScore(item, normalized, aliases) > 0)
        .sort((a: Product, b: Product) => searchScore(b, normalized, aliases) - searchScore(a, normalized, aliases));
    } else {
      const filtered = PRODUCTS.filter(available).filter((item: Product) => category === 'featured' || item.categoryId === category);
      const shift = filtered.length === 0 ? 0 : (revision * 3) % filtered.length;
      ordered = filtered.slice(shift).concat(filtered.slice(0, shift));
    }
    if (sort === 1) { ordered.sort((a: Product, b: Product) => a.priceCents - b.priceCents); }
    if (sort === 2) { ordered.sort((a: Product, b: Product) => b.priceCents - a.priceCents); }
    const items = ordered.slice(offset, offset + PAGE_SIZE);
    return { items: items, total: ordered.length, hasMore: offset + items.length < ordered.length };
  }
}
