import { http } from '@kit.NetworkKit';
import { AssistantReply, ChatMessage, OrderSummary } from '../model/Assistant';
interface ErrorReply { error: string; }
export async function askAssistant(endpoint: string, messages: ChatMessage[], orders: OrderSummary[], remainingBudgetCents: number = -1): Promise<AssistantReply> {
  const request = http.createHttp();
  try {
    const result = await request.request(endpoint.replace(/\/$/, '') + '/chat', {
      method: http.RequestMethod.POST, header: { 'Content-Type': 'application/json' },
      extraData: JSON.stringify({ messages: messages, orders: orders, remainingBudgetCents: remainingBudgetCents }), connectTimeout: 10000, readTimeout: 70000,
      expectDataType: http.HttpDataType.STRING
    });
    if (result.responseCode !== 200) {
      const error = JSON.parse(result.result as string) as ErrorReply;
      throw new Error(error.error || '助手服务暂不可用');
    }
    return JSON.parse(result.result as string) as AssistantReply;
  } finally { request.destroy(); }
}
