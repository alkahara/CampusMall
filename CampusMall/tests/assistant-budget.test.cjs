const fs = require('node:fs');
const vm = require('node:vm');
const test = require('node:test');
const assert = require('node:assert/strict');
const catalog = JSON.parse(fs.readFileSync(__dirname + '/../catalog-data.json', 'utf8'));
const source = fs.readFileSync(__dirname + '/../../assistant-server/server.mjs', 'utf8')
  .replace(/^import .*;$/gm, '').replace('import.meta.url', "'file:///test/server.mjs'");
async function chat(remainingBudgetCents) {
  let handler, forwarded;
  const selected = catalog.slice(0, 6);
  vm.runInNewContext(source, {
    http: { createServer: fn => { handler = fn; return { listen() {} }; } },
    readFileSync: () => JSON.stringify(catalog), URL, Buffer, AbortSignal, console,
    process: { env: { DEEPSEEK_API_KEY: 'test-only' } },
    fetch: async (url, options) => {
      forwarded = JSON.parse(options.body);
      return { ok: true, json: async () => ({ choices: [{ message: { content: JSON.stringify({
        reply: '推荐', productIds: selected.map(p => p.id), budgetCents: null, budgetMode: 'total'
      }) } }] }) };
    }
  });
  let output;
  const req = { method: 'POST', url: '/chat', async *[Symbol.asyncIterator]() {
    yield JSON.stringify({ messages: [{ role: 'user', content: '推荐商品' }], remainingBudgetCents });
  } };
  await handler(req, { writeHead() {}, end: value => { output = JSON.parse(value); } });
  return { output, forwarded };
}
test('monthly remaining budget caps total returned recommendations', async () => {
  const { output, forwarded } = await chat(20000);
  const total = output.productIds.reduce((sum, id) => sum + catalog.find(p => p.id === id).priceCents, 0);
  assert.ok(total <= 20000);
  assert.ok(forwarded.messages.some(m => m.content.includes('20000分')));
});
test('zero remaining budget returns no purchasable recommendations', async () => {
  const { output } = await chat(0);
  assert.deepEqual(output.productIds, []);
});
test('unset budget is described honestly', async () => {
  const { forwarded } = await chat(-1);
  assert.ok(forwarded.messages.some(m => m.content.includes('未设置月预算')));
});
