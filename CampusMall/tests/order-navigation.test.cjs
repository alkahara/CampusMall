const fs = require('node:fs');
const test = require('node:test');
const assert = require('node:assert/strict');
const ts = require(process.env.CAMPUSMALL_TYPESCRIPT ||
  'D:/DevTools/DevEcoStudio/DevEco Studio/tools/ohpm/node_modules/typescript');
require.extensions['.ets'] = (module, filename) => module._compile(ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }
}).outputText, filename);
const { OrderNavigation } = require('../entry/src/main/ets/viewmodel/OrderNavigation.ets');

function fixture(initial = []) {
  const pages = [...initial], animations = [];
  const stack = {
    pushPath(info, animated = true) { pages.push(info); animations.push(animated); },
    replacePath(info) { pages.splice(-1, 1, info); },
    pop() { return pages.pop(); }
  };
  return { pages, animations, nav: new OrderNavigation(stack) };
}

test('detail back returns to the same filtered order list before leaving orders', () => {
  const f = fixture(); f.nav.openList('paid');
  const list = f.pages[0]; f.nav.openDetail('order-1');
  assert.deepEqual(f.pages.map(p => p.name), ['orders', 'order-detail']);
  f.nav.back();
  assert.equal(f.pages[0], list);
  assert.equal(f.pages[0].param.filter, 'paid');
  f.nav.back(); assert.deepEqual(f.pages, []);
});

test('cashier back returns to detail, then to the order list', () => {
  const f = fixture(); f.nav.openList('pending'); f.nav.openDetail('order-1'); f.nav.openPayment('order-1');
  assert.deepEqual(f.pages.map(p => p.name), ['orders', 'order-detail', 'payment']);
  f.nav.back(); assert.equal(f.pages.at(-1).name, 'order-detail');
  assert.equal(f.pages.at(-1).param.orderId, 'order-1');
  f.nav.back(); assert.equal(f.pages.at(-1).name, 'orders');
  assert.equal(f.pages.at(-1).param.filter, 'pending');
});

test('successful payment replaces the cashier so back never reopens it', () => {
  const f = fixture(); f.nav.openList('all'); f.nav.openDetail('order-1'); f.nav.openPayment('order-1');
  f.nav.paymentSucceeded('order-1');
  assert.deepEqual(f.pages.map(p => p.name), ['orders', 'order-detail', 'payment-success']);
  assert.equal(f.pages.at(-1).param.orderId, 'order-1');
  f.nav.back(); assert.equal(f.pages.at(-1).name, 'order-detail');
  f.nav.back(); assert.equal(f.pages.at(-1).name, 'orders');
});

test('checkout payment retains an intermediate detail page and returns to checkout', () => {
  const checkout = { name: 'checkout' };
  const f = fixture([checkout]); f.nav.payFromCheckout('new-order');
  assert.deepEqual(f.pages.map(p => p.name), ['checkout', 'order-detail', 'payment']);
  assert.deepEqual(f.animations, [false, true]);
  f.nav.back(); assert.equal(f.pages.at(-1).param.orderId, 'new-order');
  f.nav.back(); assert.equal(f.pages.at(-1), checkout);
});

test('opening details directly from checkout returns to that parent page', () => {
  const checkout = { name: 'checkout' };
  const f = fixture([checkout]); f.nav.openDetail('new-order');
  f.nav.back(); assert.equal(f.pages.at(-1), checkout);
});

test('each route retains its own order id instead of sharing mutable selection', () => {
  const f = fixture(); f.nav.openList('cancelled'); f.nav.openDetail('order-1');
  const first = f.pages.at(-1); f.nav.openDetail('order-2'); f.nav.openPayment('order-2');
  assert.equal(first.param.orderId, 'order-1');
  f.nav.back(); assert.equal(f.pages.at(-1).param.orderId, 'order-2');
  f.nav.back(); assert.equal(f.pages.at(-1), first);
  assert.equal(f.pages[0].param.filter, 'cancelled');
});

test('opening detail and cashier carries existing data without refreshing hidden pages', () => {
  const f = fixture(), calls = [];
  const order = { id: 'order-1', status: 'pending' };
  f.nav.openList('pending');
  const list = f.pages.at(-1).param; list.page.refresh = () => calls.push('list');
  f.nav.shown(list);
  f.nav.openDetail(order.id, true, order);
  const detail = f.pages.at(-1).param; detail.page.refresh = () => calls.push('detail');
  f.nav.shown(detail);
  f.nav.openPayment(order.id, order);
  f.nav.shown(f.pages.at(-1).param);
  assert.equal(detail.order, order);
  assert.equal(f.pages.at(-1).param.order, order);
  f.nav.back(); f.nav.shown(detail);
  f.nav.back(); f.nav.shown(list);
  assert.deepEqual(calls, []);
});

test('changed data refreshes each returning page once and never refreshes hidden pages', () => {
  const f = fixture(), calls = [];
  f.nav.openList('pending'); const list = f.pages.at(-1).param;
  list.page.refresh = () => calls.push('list');
  f.nav.openDetail('order-1'); const detail = f.pages.at(-1).param;
  detail.page.refresh = () => calls.push('detail');
  f.nav.openPayment('order-1'); f.nav.changed();
  assert.deepEqual(calls, []);
  f.nav.paymentSucceeded('order-1'); f.nav.shown(f.pages.at(-1).param);
  assert.deepEqual(calls, []);
  f.nav.back(); f.nav.shown(detail); f.nav.shown(detail);
  assert.deepEqual(calls, ['detail']);
  f.nav.back(); f.nav.shown(list); f.nav.shown(list);
  assert.deepEqual(calls, ['detail', 'list']);
  assert.equal(list.filter, 'pending');
});
