import { Order } from '../model/Order';
import { AppNavigation, PageState } from './AppNavigation';

export class OrderPageState extends PageState {
  revision: number;
  constructor(revision: number = 0) { super(); this.revision = revision; }
}

export interface OrderRouteParams {
  orderId: string;
  filter: string;
  order?: Order;
  page: OrderPageState;
}

export class OrderNavigation {
  private paths: AppNavigation;
  private revision: number = 0;
  constructor(paths: AppNavigation) { this.paths = paths; }
  openList(filter: string): void {
    const param: OrderRouteParams = { orderId: '', filter: filter, page: new OrderPageState(this.revision) };
    this.paths.pushPath({ name: 'orders', param: param });
  }
  openDetail(orderId: string, animated: boolean = true, order?: Order): void {
    const param: OrderRouteParams = { orderId: orderId, filter: 'all', order: order, page: new OrderPageState(this.revision) };
    this.paths.pushPath({ name: 'order-detail', param: param }, animated);
  }
  openPayment(orderId: string, order?: Order): void {
    const param: OrderRouteParams = { orderId: orderId, filter: 'all', order: order, page: new OrderPageState(this.revision) };
    this.paths.pushPath({ name: 'payment', param: param });
  }
  payFromCheckout(orderId: string, order?: Order): void {
    this.openDetail(orderId, false, order);
    this.openPayment(orderId, order);
  }
  paymentSucceeded(orderId: string, order?: Order): void {
    const param: OrderRouteParams = { orderId: orderId, filter: 'all', order: order, page: new OrderPageState(this.revision) };
    this.paths.replacePath({ name: 'payment-success', param: param });
  }
  changed(): void { this.revision++; }
  shown(param: OrderRouteParams): void {
    if (param.page.revision === this.revision) { return; }
    param.page.revision = this.revision;
    param.page.refresh?.();
  }
  back(expectedName?: string): void { this.paths.pop(expectedName); }
}
