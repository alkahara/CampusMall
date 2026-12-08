import { Product } from './Product';
export interface CartItem {
  product: Product;
  quantity: number;
  selected: boolean;
}
export function cartQuantity(items: CartItem[], selectedOnly: boolean = false): number {
  return items.reduce((sum: number, item: CartItem) => sum + ((!selectedOnly || item.selected) ? item.quantity : 0), 0);
}
export function cartTotal(items: CartItem[]): number {
  return items.reduce((sum: number, item: CartItem) => sum + (item.selected ? item.product.priceCents * item.quantity : 0), 0);
}
