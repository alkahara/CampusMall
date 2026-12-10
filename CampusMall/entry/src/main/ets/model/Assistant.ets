import { Product } from './Product';

export interface ChatMessage { role: string; content: string; }
export interface AssistantMessage extends ChatMessage {
  id: number;
  products: Product[];
  budgetCents: number;
  budgetMode: string;
  showOrders: boolean;
}
export interface OrderSummary { id: string; status: string; totalCents: number; }
export interface AssistantReply {
  reply: string;
  productIds: string[];
  budgetCents: number;
  budgetMode: string;
  showOrders: boolean;
}
