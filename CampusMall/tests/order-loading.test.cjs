const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const Module = require('node:module');
const test = require('node:test');
const assert = require('node:assert/strict');
const ts = require(process.env.CAMPUSMALL_TYPESCRIPT ||
  'D:/DevTools/DevEcoStudio/DevEco Studio/tools/ohpm/node_modules/typescript');
const compile = source => ts.transpileModule(source, {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }
}).outputText;
require.extensions['.ets'] = (module, filename) => module._compile(compile(fs.readFileSync(filename, 'utf8')), filename);
class Predicates {
  constructor(table) { this.table = table; this.conditions = []; }
  equalTo(key, value) { this.conditions.push([key, value]); return this; }
  orderByDesc() { return this; }
}
const nativeLoad = Module._load;
Module._load = function(request, ...args) {
  if (request === '@kit.ArkData') return { relationalStore: { RdbPredicates: Predicates } };
  return nativeLoad.call(this, request, ...args);
};
const { OrderRepository } = require('../entry/src/main/ets/data/OrderRepository.ets');
const { OrderPageState } = require('../entry/src/main/ets/viewmodel/OrderNavigation.ets');
const source = fs.readFileSync(path.join(__dirname, '../entry/src/main/ets/view/OrderRecordsView.ets'), 'utf8');
const logic = source.slice(0, source.indexOf('  @Builder')).replace(/^import .*;\r?$/gm, '')
  .replace('@Component', '').replace('export struct OrderRecordsView', 'export class OrderRecordsView')
  .replace(/@State /g, '') + '\n}';
const plain = value => JSON.parse(JSON.stringify(value));

function viewFixture(mode, order, initialOrder) {
  const calls = { list: 0, byId: 0, afterSales: 0, database: 0 };
  let finish;
  const database = new Promise(resolve => { finish = resolve; });
  const sandbox = { exports: {}, OrderPageState,
    openDatabase: () => { calls.database++; return database; },
    OrderRepository: class {
      async list() { calls.list++; return [order]; }
      async byId(userId, id) { calls.byId++; assert.equal(userId, 1); assert.equal(id, order.id); return order; }
    },
    CommerceRepository: class { async refund() { calls.afterSales++; return { status: '', reason: '', response: '' }; } }
  };
  vm.runInNewContext(compile(logic), sandbox);
  const view = new sandbox.exports.OrderRecordsView();
  Object.assign(view, { mode, userId: 1, initialOrderId: order.id, initialOrder });
  view.getUIContext = () => ({ getHostContext: () => ({}) });
  return { view, calls, finish: async () => { finish({}); await new Promise(resolve => setImmediate(resolve)); } };
}

test('pending detail renders its snapshot immediately and reads only that order', async () => {
  const order = { id: 'one', status: 'pending', items: [] };
  const f = viewFixture('detail', order, order);
  f.view.aboutToAppear();
  assert.equal(f.view.selected, order);
  assert.equal(f.view.loading, false);
  assert.equal(f.view.ready, false);
  await f.finish();
  assert.deepEqual(f.calls, { list: 0, byId: 1, afterSales: 1, database: 1 });
  assert.equal(f.view.ready, true);
  assert.equal(f.view.loading, false);
});

test('cashier uses a snapshot but validates its current status without listing orders or after-sales', async () => {
  const old = { id: 'one', status: 'pending', items: [] };
  const latest = { ...old, status: 'paid' };
  const f = viewFixture('payment', latest, old);
  f.view.aboutToAppear(); await f.finish();
  assert.equal(f.view.selected.status, 'paid');
  assert.deepEqual(f.calls, { list: 0, byId: 1, afterSales: 1, database: 1 });
});

test('detail loads refund information and detaches its refresh callback on removal', async () => {
  const order = { id: 'one', status: 'paid', items: [] };
  const f = viewFixture('detail', order, order);
  f.view.aboutToAppear(); await f.finish();
  assert.deepEqual(f.calls, { list: 0, byId: 1, afterSales: 1, database: 1 });
  assert.deepEqual(plain(f.view.selected), order);
  f.view.aboutToDisappear();
  assert.equal(f.view.page.refresh, undefined);
});

function repositoryFixture() {
  const orders = Array.from({ length: 100 }, (_, index) => ({
    id: 'order-' + index, user_id: index === 99 ? 2 : 1, status: 'pending', total_cents: 100,
    address_json: '{}', remark: '', created_at: index
  }));
  const lines = orders.map(order => ({ order_id: order.id, product_id: 'cup', name: '杯子', image: 'cup.png', price_cents: 100, quantity: 1 }));
  const queries = [];
  const store = { update: async (values, predicates) => {
    const matching = orders.filter(row => predicates.conditions.every(([key, value]) => row[key] === value));
    for (const row of matching) Object.assign(row, values);
    return matching.length;
  }, querySql: async (sql, args) => { queries.push({ table: 'support_messages', conditions: [['order_id', args[0]]] }); return { goToNextRow: () => false, close() {} }; }, query: async predicates => {
    queries.push(predicates);
    const records = (predicates.table === 'orders' ? orders : lines)
      .filter(row => predicates.conditions.every(([key, value]) => row[key] === value));
    const columns = Object.keys(records[0] || {}); let index = -1;
    return { goToNextRow: () => ++index < records.length, getColumnIndex: key => columns.indexOf(key),
      getString: key => String(records[index][columns[key]]), getLong: key => Number(records[index][columns[key]]), close() {} };
  } };
  return { repository: new OrderRepository(store), queries };
}

test('loading one order among 100 uses only scoped order, item and unread queries', async () => {
  const f = repositoryFixture(); const order = await f.repository.byId(1, 'order-5');
  assert.equal(order.id, 'order-5'); assert.equal(order.items.length, 1);
  assert.equal(f.queries.length, 3);
  assert.deepEqual(f.queries[0].conditions, [['user_id', 1], ['id', 'order-5']]);
  assert.deepEqual(f.queries[1].conditions, [['order_id', 'order-5']]);
  assert.deepEqual(f.queries[2].conditions, [['order_id', 'order-5']]);
});

test('another account’s order does not load any order items', async () => {
  const f = repositoryFixture();
  assert.equal(await f.repository.byId(1, 'order-99'), undefined);
  assert.equal(f.queries.length, 1);
});

test('payment status changes still validate and return only the affected order', async () => {
  const f = repositoryFixture();
  const order = await f.repository.changeStatus(1, 'order-5', 'paid');
  assert.equal(order.status, 'paid');
  assert.equal(f.queries.length, 3);
  await assert.rejects(f.repository.changeStatus(1, 'order-5', 'cancelled'), /状态已变化/);
  await assert.rejects(f.repository.changeStatus(1, 'order-99', 'paid'), /订单不存在/);
});
