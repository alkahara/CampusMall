export interface Category {
  id: string;
  name: string;
  subtitle: string;
}
export interface Product {
  shopId?: string;
  stock?: number;
  active?: boolean;
  id: string;
  categoryId: string;
  name: string;
  description: string;
  priceCents: number;
  image: string;
  tag: string;
  specification: string;
}
export interface CatalogPage {
  items: Product[];
  total: number;
  hasMore: boolean;
}
export interface CatalogSnapshot {
  items: Product[];
  total: number;
  loading: boolean;
  refreshing: boolean;
  hasMore: boolean;
  revision: number;
  error: string;
}
export function formatPrice(cents: number): string {
  return (cents / 100).toFixed(2);
}
