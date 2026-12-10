// Exercise the component's real send lifecycle without ArkUI rendering or network calls.
// Native ArkTS compilation checks the full component separately.
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const test = require('node:test');
const assert = require('node:assert/strict');
const ts = require(process.env.CAMPUSMALL_TYPESCRIPT ||
  'D:/DevTools/DevEcoStudio/DevEco Studio/tools/ohpm/node_modules/typescript');
const catalog = JSON.parse(fs.readFileSync(path.join(__dirname, '../catalog-data.json'), 'utf8'));
const source = fs.readFileSync(path.join(__dirname, '../entry/src/main/ets/view/AssistantView.ets'), 'utf8');
const logic = source.slice(0, source.indexOf('  @Builder'))
  .replace(/^import .*;\r?$/gm, '')
  .replace('@Component', '')
  .replace('export struct AssistantView', 'export class AssistantView')
  .replace("@Prop @Watch('accountChanged') ", '')
  .replace(/@State /g, '') + '\n}';
const compiled = ts.transpileModule(logic, {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }
}).outputText;
const plain = value => JSON.parse(JSON.stringify(value));

function fixture() {
  const requests = [], responses = [];
  const sandbox = {
    exports: {}, PRODUCTS: catalog, Edge: { Bottom: 1 },
    Scroller: class { scrollEdge() {} },
    askAssistant: async (endpoint, messages) => {
      requests.push(plain(messages));
      assert.ok(responses.length, 'Queue a response before sending');
      return responses.shift()();
    }
  };
  vm.runInNewContext(compiled, sandbox);
  return { view: new sandbox.exports.AssistantView(), requests, responses };
}
function answer(reply, index = 0, budgetCents = 20000, showOrders = false) {
  return { reply, productIds: [catalog[index].id], budgetCents, budgetMode: 'total', showOrders };
}

test('each round keeps its cards and metadata during and after a follow-up', async () => {
  const f = fixture();
  f.responses.push(async () => answer('第一轮推荐', 0, 20000, true));
  await f.view.send('推荐商品');
  const original = plain(f.view.messages[1]);
  let finish;
  f.responses.push(() => new Promise(resolve => { finish = resolve; }));
  const pending = f.view.send('比较这些商品');
  assert.equal(f.view.busy, true);
  assert.deepEqual(plain(f.view.messages[1]), original);
  // The same product can appear in two independent replies.
  finish(answer('第二轮推荐', 0, 10000));
  await pending;
  assert.equal(f.view.messages.length, 4);
  assert.deepEqual(plain(f.view.messages[1]), original);
  assert.equal(f.view.messages[1].products[0].id, catalog[0].id);
  assert.equal(f.view.messages[3].products[0].id, catalog[0].id);
  assert.equal(f.view.messages[1].budgetCents, 20000);
  assert.equal(f.view.messages[3].budgetCents, 10000);
  assert.equal(f.view.messages[1].showOrders, true);
  assert.equal(new Set(f.view.messages.map(m => m.id)).size, 4);
  assert.deepEqual(f.requests[1], [
    { role: 'user', content: '推荐商品' },
    { role: 'assistant', content: '第一轮推荐' },
    { role: 'user', content: '比较这些商品' }
  ]);
});

test('failed follow-up and retry preserve prior recommendations', async () => {
  const f = fixture();
  f.responses.push(async () => answer('已有推荐'));
  await f.view.send('推荐商品');
  const original = plain(f.view.messages);
  f.responses.push(async () => { throw new Error('测试连接失败'); });
  await f.view.send('继续推荐');
  assert.deepEqual(plain(f.view.messages), original);
  assert.equal(f.view.error, '测试连接失败');
  assert.equal(f.view.input, '继续推荐');
  assert.equal(f.view.busy, false);
  f.responses.push(async () => answer('重试成功', 1));
  await f.view.send(f.view.input);
  assert.deepEqual(plain(f.view.messages.slice(0, 2)), original);
  assert.equal(f.view.messages[3].products[0].id, catalog[1].id);
  assert.equal(new Set(f.view.messages.map(m => m.id)).size, 4);
});

test('switching accounts clears recommendations and rejects a late reply', async () => {
  const f = fixture();
  f.responses.push(async () => answer('原账号推荐'));
  await f.view.send('推荐商品');
  let finish;
  f.responses.push(() => new Promise(resolve => { finish = resolve; }));
  const pending = f.view.send('继续推荐');
  f.view.accountChanged();
  finish(answer('原账号迟到的回复'));
  await pending;
  assert.deepEqual(plain(f.view.messages), []);
  assert.equal(f.view.busy, false);
  assert.equal(f.view.error, '');
});
