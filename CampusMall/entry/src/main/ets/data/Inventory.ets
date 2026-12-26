import { relationalStore } from '@kit.ArkData';
import { PRODUCTS } from './Catalog';
import { SHOPS, productShop } from './Shops';
import { Product } from '../model/Product';
export async function refreshInventory(store: relationalStore.RdbStore): Promise<void> {
  const shops = await store.querySql('SELECT * FROM shops');
  try {
    SHOPS.splice(0, SHOPS.length);
    while (shops.goToNextRow()) { SHOPS.push({ id: shops.getString(0), name: shops.getString(1), description: shops.getString(2), account: shops.getString(3), active: shops.getLong(4) === 1 }); }
  } finally { shops.close(); }
  const rows = await store.querySql('SELECT body, shop_id, price_cents, stock, active FROM products');
  const products: Product[] = [];
  try { while (rows.goToNextRow()) {
    const product = JSON.parse(rows.getString(0)) as Product;
    product.shopId = rows.getString(1); product.priceCents = rows.getLong(2); product.stock = rows.getLong(3); product.active = rows.getLong(4) === 1;
    products.push(product);
  } } finally { rows.close(); }
  PRODUCTS.splice(0, PRODUCTS.length, ...products);
}
export function available(product: Product): boolean { return product.active !== false && product.stock !== 0 && SHOPS.some(shop => shop.id === productShop(product).id && shop.active !== false); }

export function availabilityText(product: Product): string {
  if (productShop(product).active === false) { return '店铺暂停营业'; }
  if (product.active === false) { return '商品已下架'; }
  if (product.stock === 0) { return '商品已售罄'; }
  return '库存 ' + (product.stock === undefined ? '充足' : String(product.stock)) + (product.stock !== undefined && product.stock <= 5 ? ' · 库存紧张' : '');
}
