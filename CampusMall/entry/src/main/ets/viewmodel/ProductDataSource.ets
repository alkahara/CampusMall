import { Product } from '../model/Product';
export class ProductDataSource implements IDataSource {
  private items: Product[] = [];
  private listeners: DataChangeListener[] = [];
  totalCount(): number { return this.items.length; }
  getData(index: number): Product { return this.items[index]; }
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
