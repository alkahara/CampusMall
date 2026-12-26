import { Product } from '../model/Product';
export interface ProductListEntry {
  product: Product;
  key: string;
}

export class ProductDataSource implements IDataSource {
  private items: Product[] = [];
  private listeners: DataChangeListener[] = [];
  private recommendations: Product[] = [];
  private recommendationCount: number = 0;
  totalCount(): number { return this.recommendationCount || this.items.length; }
  getData(index: number): ProductListEntry {
    if (this.recommendationCount === 0) {
      const product = this.items[index];
      return { product: product, key: product.id };
    }
    const size = this.recommendations.length;
    const round = Math.floor(index / size);
    const product = this.recommendations[(index + round * 3) % size];
    return { product: product, key: product.id + ':' + index };
  }
  setRecommendations(products: Product[]): void {
    this.recommendations = products;
    this.recommendationCount = products.length > 0 ? 24 : 0;
    this.listeners.forEach((listener: DataChangeListener) => listener.onDataReloaded());
  }
  extendRecommendations(): void {
    if (this.recommendationCount === 0) { return; }
    const start = this.recommendationCount;
    this.recommendationCount += 24;
    for (let index = start; index < this.recommendationCount; index++) {
      this.listeners.forEach((listener: DataChangeListener) => listener.onDataAdd(index));
    }
  }
  registerDataChangeListener(listener: DataChangeListener): void {
    if (!this.listeners.includes(listener)) { this.listeners.push(listener); }
  }
  unregisterDataChangeListener(listener: DataChangeListener): void {
    const index = this.listeners.indexOf(listener);
    if (index >= 0) { this.listeners.splice(index, 1); }
  }
  update(items: Product[]): void {
    const append = this.items.length > 0 && items.length >= this.items.length &&
      this.items.every((item: Product, index: number) => item.id === items[index].id);
    const previousLength = this.items.length;
    this.items = items.slice();
    if (append) {
      for (let index = previousLength; index < items.length; index++) {
        this.listeners.forEach((listener: DataChangeListener) => listener.onDataAdd(index));
      }
    } else {
      this.listeners.forEach((listener: DataChangeListener) => listener.onDataReloaded());
    }
  }
}
