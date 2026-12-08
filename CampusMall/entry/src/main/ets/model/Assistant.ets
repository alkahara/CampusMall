export interface ChatMessage { role: string; content: string; }
export interface OrderSummary { id: string; status: string; totalCents: number; }
export interface AssistantReply {
  reply: string;
  productIds: string[];
  budgetCents: number;
  budgetMode: string;
  showOrders: boolean;
}
