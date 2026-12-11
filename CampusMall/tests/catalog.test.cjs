// Exercise the actual pure ArkTS modules through the bundled TypeScript transpiler.
const fs = require('node:fs');
const path = require('node:path');
const Module = require('node:module');
const test = require('node:test');
const assert = require('node:assert/strict');
const ts = require(process.env.CAMPUSMALL_TYPESCRIPT || 'D:/DevTools/DevEcoStudio/DevEco Studio/tools/ohpm/node_modules/typescript');
require.extensions['.ets'] = (module, filename) => {
  const result = ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }
  });
  module._compile(result.outputText, filename);
};
const root = path.resolve(__dirname, '../entry/src/main/ets');
const { PRODUCTS, CATEGORIES } = require(root + '/data/Catalog.ets');
const { ProductRepository, PAGE_SIZE } = require(root + '/data/ProductRepository.ets');
const { CatalogController } = require(root + '/viewmodel/CatalogController.ets');
const { ProductDataSource } = require(root + '/viewmodel/ProductDataSource.ets');
const { formatPrice } = require(root + '/model/Product.ets');

test('catalogue has 64 unique, valid products, each category has 16 local images', () => {
  assert.equal(PRODUCTS.length, 64);
  assert.equal(new Set(PRODUCTS.map(p => p.id)).size, 64);
  for (const c of CATEGORIES.slice(1)) assert.equal(PRODUCTS.filter(p => p.categoryId === c.id).length, 16);
  for (const p of PRODUCTS) {
    assert.ok(Number.isInteger(p.priceCents) && p.priceCents > 0);
    assert.ok(fs.existsSync(path.resolve(__dirname, '../entry/src/main/resources/rawfile', p.image)));
  }
  assert.equal(formatPrice(5900), '59.00');
});
test('all five categories paginate to a finite end without duplicate IDs', async () => {
  const repo = new ProductRepository(0);
  for (const category of CATEGORIES) {
    let offset = 0, ids = [], result;
    do {
      result = await repo.query(category.id, '', offset, 0);
      assert.ok(result.items.length <= PAGE_SIZE);
      ids.push(...result.items.map(p => p.id));
      offset += result.items.length;
    } while (result.hasMore);
    assert.equal(ids.length, result.total);
    assert.equal(new Set(ids).size, ids.length);
    assert.equal(result.total, category.id === 'featured' ? 64 : 16);
    assert.equal((await repo.query(category.id, '', offset, 0)).items.length, 0);
  }
});
test('refresh changes order and search spans categories with empty recovery', async () => {
  const repo = new ProductRepository(0);
  const initial = await repo.query('featured', '', 0, 0);
  const fresh = await repo.query('featured', '', 0, 1);
  assert.notEqual(initial.items[0].id, fresh.items[0].id);
  assert.equal(fresh.total, 64);
  assert.equal((await repo.query('phone', '卫衣', 0, 0)).total, 4);
  assert.equal((await repo.query('featured', ' 卫衣 ', 0, 0)).total, 4);
  assert.equal((await repo.query('featured', 'UNFINDABLE', 0, 0)).total, 0);
  assert.equal((await repo.query('featured', '', 0, 0)).total, 64);
});
test('controller serializes repeated load, refresh resets page and end is stable', async () => {
  let state;
  const controller = new CatalogController(new ProductRepository(2), s => state = s);
  await controller.select('home', '');
  assert.equal(state.items.length, 6);
  await Promise.all([controller.loadMore(), controller.loadMore(), controller.loadMore()]);
  assert.equal(state.items.length, 12);
  await controller.loadMore();
  assert.equal(state.items.length, 16);
  assert.equal(state.hasMore, false);
  await controller.loadMore();
  assert.equal(state.items.length, 16);
  await controller.refresh();
  assert.equal(state.items.length, 6);
  assert.equal(state.revision, 1);
  assert.equal(state.refreshing, false);
});
test('old category, old search and old pagination cannot overwrite a new selection', async () => {
  let state;
  const controller = new CatalogController(new ProductRepository(5), s => state = s);
  await Promise.all([controller.select('phone', ''), controller.select('clothing', '卫衣')]);
  assert.equal(state.total, 4);
  assert.ok(state.items.every(p => p.categoryId === 'clothing'));
  await controller.select('phone', '');
  await Promise.all([controller.loadMore(), controller.select('home', '')]);
  assert.equal(state.items.length, 6);
  assert.ok(state.items.every(p => p.categoryId === 'home'));
});
test('refresh cancels an in-flight page and double-refresh does not duplicate requests', async () => {
  let state;
  const controller = new CatalogController(new ProductRepository(5), s => state = s);
  await controller.select('phone', '');
  await Promise.all([controller.loadMore(), controller.refresh(), controller.refresh()]);
  assert.equal(state.items.length, 6);
  assert.equal(state.revision, 1);
  assert.equal(state.loading, false);
});
test('failure can retry and a disposed controller never publishes a late result', async () => {
  let state, calls = 0, emits = 0;
  const repo = new ProductRepository(5);
  const query = repo.query.bind(repo);
  repo.query = async (...args) => { if (++calls === 1) throw Error('simulated read error'); return query(...args); };
  const controller = new CatalogController(repo, s => { state = s; emits++; });
  await controller.select('style', '');
  assert.ok(state.error);
  await controller.retry();
  assert.equal(state.items.length, 6);
  assert.equal(state.error, '');
  const pending = controller.loadMore();
  controller.dispose();
  const before = emits;
  await pending;
  assert.equal(emits, before);
});
test('lazy data source notifies exact append indices, reload and listener cleanup', () => {
  const source = new ProductDataSource();
  const events = [];
  const listener = { onDataReloaded: () => events.push('reload'), onDataAdd: i => events.push(i) };
  source.registerDataChangeListener(listener);
  source.registerDataChangeListener(listener);
  source.update(PRODUCTS.slice(0, 6));
  source.update(PRODUCTS.slice(0, 9));
  assert.deepEqual(events, ['reload', 6, 7, 8]);
  assert.equal(source.totalCount(), 9);
  assert.equal(source.getData(8).product.id, PRODUCTS[8].id);
  source.update(PRODUCTS.slice(3, 9));
  assert.equal(events.at(-1), 'reload');
  source.unregisterDataChangeListener(listener);
  const before = events.length;
  source.update([]);
  assert.equal(events.length, before);
});

test('price ordering applies to the whole search before pagination', async () => {
  const repo = new ProductRepository(0);
  const low = await repo.query('featured', '手机', 0, 0, 1);
  const high = await repo.query('featured', '手机', 0, 0, 2);
  assert.ok(low.items.length > 1);
  assert.ok(low.items.every((p, i, items) => (!i || items[i - 1].priceCents <= p.priceCents)));
  assert.ok(high.items.every((p, i, items) => (!i || items[i - 1].priceCents >= p.priceCents)));
});

test('recommendation data advances beyond one catalogue pass with stable positions', () => {
  const source = new ProductDataSource();
  source.setRecommendations(PRODUCTS);
  const initial = source.totalCount();
  assert.ok(initial > 0 && initial < PRODUCTS.length);
  assert.notEqual(source.getData(0).key, source.getData(1).key);
  while (source.totalCount() <= PRODUCTS.length) source.extendRecommendations();
  assert.equal(source.getData(0).product.id, PRODUCTS[0].id);
  assert.notEqual(source.getData(63).product.id, source.getData(64).product.id);
  assert.equal(new Set(Array.from({ length: 64 }, (_, i) => source.getData(i).product.id)).size, 64);
});
