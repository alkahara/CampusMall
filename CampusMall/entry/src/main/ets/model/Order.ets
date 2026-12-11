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
  shopId?: string;
  hasUnreviewed?: boolean;
  unreadSupport?: number;
  carrier?: string;
  trackingNumber?: string;
  shippedAt?: number;
  completedAt?: number;
  id: string;
  status: string;
  totalCents: number;
  address: OrderAddress;
  remark: string;
  createdAt: number;
  items: OrderItem[];
}

export function orderStatus(status: string): string {
  if (status === 'paid') { return '待发货'; }
  if (status === 'shipped') { return '待收货'; }
  if (status === 'completed') { return '已完成'; }
  if (status === 'refunded') { return '已退款'; }
  if (status === 'cancelled') { return '已取消'; }
  return '待支付';
}

export function orderStatusColor(status: string): string {
  if (status === 'paid') { return '#C8102E'; }
  if (status === 'cancelled') { return '#6B5E59'; }
  return '#C8102E';
}
