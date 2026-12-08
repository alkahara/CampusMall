export interface OrderAddress {
  recipient: string;
  phone: string;
  detail: string;
}
export interface OrderItem {
  productId: string;
  name: string;
  image: string;
  priceCents: number;
  quantity: number;
}
export interface Order {
  id: string;
  status: string;
  totalCents: number;
  address: OrderAddress;
  remark: string;
  createdAt: number;
  items: OrderItem[];
}

export function orderStatus(status: string): string {
  if (status === 'paid') { return '已支付'; }
  if (status === 'cancelled') { return '已取消'; }
  return '待支付';
}

export function orderStatusColor(status: string): string {
  if (status === 'paid') { return '#245C48'; }
  if (status === 'cancelled') { return '#59665E'; }
  return '#B74728';
}
