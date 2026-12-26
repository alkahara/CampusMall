import { Product } from '../model/Product';
export interface Shop { active?: boolean; id: string; name: string; description: string; account: string; }
export const SHOPS: Shop[] = [
  { id: 'digital', name: '悦集数码', description: '轻巧随身的数码装备', account: 'yueji_admin' },
  { id: 'apparel', name: '悦集衣橱', description: '日常衣着与轻松穿搭', account: 'yueji_style' },
  { id: 'home', name: '悦集生活', description: '把喜欢的好物带回家', account: 'yueji_home' }
];
export function shopById(id: string = 'digital'): Shop { return SHOPS.find(shop => shop.id === id) || SHOPS[0]; }
export function productShop(product: Product): Shop {
  if (product.shopId) { return shopById(product.shopId); }
  return shopById(product.categoryId === 'home' ? 'home' : ['clothing', 'style'].includes(product.categoryId) ? 'apparel' : 'digital');
}
