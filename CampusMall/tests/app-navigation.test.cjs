const fs = require('node:fs');
const test = require('node:test');
const assert = require('node:assert/strict');
const ts = require(process.env.CAMPUSMALL_TYPESCRIPT ||
  'D:/DevTools/DevEcoStudio/DevEco Studio/tools/ohpm/node_modules/typescript');
require.extensions['.ets'] = (module, filename) => module._compile(ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }
}).outputText, filename);
const { AppNavigation, ClickGate } = require('../entry/src/main/ets/viewmodel/AppNavigation.ets');
const { OrderNavigation } = require('../entry/src/main/ets/viewmodel/OrderNavigation.ets');
function fixture() {
  const pages = [];
  const stack = { size: () => pages.length, getAllPathName: () => pages.map(page => page.name),
    getParamByIndex: index => pages[index]?.param, pushPath: page => pages.push(page),
    replacePath: page => pages.splice(-1, 1, page), pop: () => pages.pop(), clear: () => { pages.length = 0; } };
  return { pages, nav: new AppNavigation(stack) };
}
test('all main destination buttons reject repeated pushes of the current page', () => {
  for (const name of ['checkout', 'addresses', 'address-editor', 'favorites', 'history', 'think-later', 'budget', 'auth']) {
    const f = fixture();
    assert.equal(f.nav.pushPath({ name }), true);
    assert.equal(f.nav.pushPath({ name }), false);
    assert.equal(f.pages.length, 1);
    assert.ok(f.pages[0].param.page);
  }
});
test('order deduplication retains the intentional detail and payment hierarchy', () => {
  const f = fixture(), orders = new OrderNavigation(f.nav);
  orders.openList('pending'); orders.openList('pending');
  orders.openDetail('one'); orders.openDetail('one');
  orders.openPayment('one'); orders.openPayment('one');
  assert.deepEqual(f.pages.map(page => page.name), ['orders', 'order-detail', 'payment']);
});
test('checkout can push an intermediate detail and cashier in one action', () => {
  const f = fixture(), orders = new OrderNavigation(f.nav);
  f.nav.pushPath({ name: 'checkout' }); orders.payFromCheckout('one');
  assert.deepEqual(f.pages.map(page => page.name), ['checkout', 'order-detail', 'payment']);
});
test('stale back callbacks cannot skip a parent but a new parent back works immediately', () => {
  const f = fixture(); f.nav.pushPath({ name: 'addresses' }); f.nav.pushPath({ name: 'address-editor' });
  assert.equal(f.nav.pop('address-editor').name, 'address-editor');
  assert.equal(f.nav.pop('address-editor'), undefined);
  assert.equal(f.nav.pop('addresses').name, 'addresses');
});
test('quick genuine re-entry after back is allowed', () => {
  const f = fixture(); f.nav.pushPath({ name: 'favorites' }); f.nav.pop('favorites');
  assert.equal(f.nav.pushPath({ name: 'favorites' }), true);
});
test('data changes refresh only the related returning page once', () => {
  const f = fixture(), calls = [];
  f.nav.pushPath({ name: 'favorites' }); const favorites = f.pages.at(-1).param;
  favorites.page.refresh = () => calls.push('favorites');
  f.nav.pushPath({ name: 'history' }); const history = f.pages.at(-1).param;
  history.page.refresh = () => calls.push('history');
  f.nav.changed('favorites'); f.nav.refreshCurrent();
  assert.deepEqual(calls, []);
  f.nav.pop('history'); f.nav.refreshCurrent(); f.nav.refreshCurrent();
  assert.deepEqual(calls, ['favorites']);
});
test('opening a product from history does not refresh unrelated favorites', () => {
  const f = fixture(); f.nav.pushPath({ name: 'favorites' });
  let calls = 0; f.pages.at(-1).param.page.refresh = () => calls++;
  f.nav.changed('history'); f.nav.refreshCurrent();
  assert.equal(calls, 0);
});
test('local saves acknowledge only their own data while external order changes remain pending', () => {
  const f = fixture(); f.nav.pushPath({ name: 'budget' });
  let calls = 0; f.pages.at(-1).param.page.refresh = () => calls++;
  f.nav.changed('budget'); f.nav.acknowledgeCurrent('budget'); f.nav.refreshCurrent();
  assert.equal(calls, 0);
  f.nav.changed('orders'); f.nav.refreshCurrent();
  assert.equal(calls, 1);
});
test('address edit returns to the same picker and only saves trigger a reload', () => {
  const f = fixture(); const param = { pickMode: true, page: f.nav.page('addresses') };
  f.nav.pushPath({ name: 'addresses', param });
  let calls = 0; param.page.refresh = () => calls++;
  f.nav.pushPath({ name: 'address-editor' }); f.nav.pop('address-editor'); f.nav.shown(param);
  assert.equal(calls, 0); assert.equal(f.pages[0].param.pickMode, true);
  f.nav.pushPath({ name: 'address-editor' }); f.nav.changed('addresses'); f.nav.pop('address-editor'); f.nav.shown(param);
  assert.equal(calls, 1);
});
test('local mode toggles debounce double clicks without blocking unrelated actions', () => {
  const gate = new ClickGate();
  assert.equal(gate.allow('auth-mode', 1000), true);
  assert.equal(gate.allow('auth-mode', 1100), false);
  assert.equal(gate.allow('other-mode', 1100), true);
  assert.equal(gate.allow('auth-mode', 1400), true);
});
