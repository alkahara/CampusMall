const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const test = require('node:test');
const assert = require('node:assert/strict');
const ts = require(process.env.CAMPUSMALL_TYPESCRIPT ||
  'D:/DevTools/DevEcoStudio/DevEco Studio/tools/ohpm/node_modules/typescript');
const compile = source => ts.transpileModule(source, { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 } }).outputText;
require.extensions['.ets'] = (module, filename) => module._compile(compile(fs.readFileSync(filename, 'utf8')), filename);
const { AppNavigation } = require('../entry/src/main/ets/viewmodel/AppNavigation.ets');
const { OrderNavigation } = require('../entry/src/main/ets/viewmodel/OrderNavigation.ets');
const source = fs.readFileSync(path.join(__dirname, '../entry/src/main/ets/pages/Index.ets'), 'utf8');
const logic = source.slice(0, source.indexOf('  @Builder')).replace(/^import .*;\r?$/gm, '')
  .replace('@Entry', '').replace('@Component', '').replace('struct Index', 'export class Index').replace(/@State /g, '') + '\n}';
function fixture() {
  const pages = []; let stoppedEditing = 0;
  const sandbox = { exports: {}, AppNavigation, OrderNavigation,
    NavPathStack: class { size() { return pages.length; } getAllPathName() { return pages.map(p => p.name); }
      getParamByIndex(i) { return pages[i]?.param; } pushPath(p) { pages.push(p); } pop() { return pages.pop(); } clear() { pages.length = 0; } },
    SearchController: class { stopEditing() { stoppedEditing++; } }
  };
  vm.runInNewContext(compile(logic), sandbox);
  return { view: new sandbox.exports.Index(), pages, stopped: () => stoppedEditing };
}
test('main tab visits are retained and switching tabs never reloads the cart', () => {
  const f = fixture(); f.view.refreshCart = () => { throw new Error('unexpected cart query'); };
  f.view.switchSection(2); f.view.switchSection(1); f.view.switchSection(2); f.view.switchSection(2);
  assert.deepEqual(Array.from(f.view.visitedSections), [0, 2, 1]);
  assert.equal(f.view.section, 2); assert.equal(f.stopped(), 3);
});
test('duplicate product clicks open one detail and perform one favorite/history read', async () => {
  const f = fixture(); let favorites = 0, history = 0;
  f.view.readFavorite = async () => { favorites++; };
  f.view.recordBrowse = async () => { history++; };
  const product = { id: 'cup' };
  await Promise.all([f.view.openProduct(product), f.view.openProduct(product)]);
  assert.equal(favorites, 1); assert.equal(history, 1); assert.equal(f.view.detail, product);
});
test('the detail cart button exits parent pages and opens the cached main cart', () => {
  const f = fixture(); f.view.navigator.pushPath({ name: 'favorites' }); f.view.detail = { id: 'cup' };
  f.view.refreshCart = () => { throw new Error('unexpected cart query'); };
  f.view.goShopping(1);
  assert.equal(f.pages.length, 0); assert.equal(f.view.detail, undefined); assert.equal(f.view.section, 1);
});
test('favorite status reads one product instead of listing all favorites', async () => {
  const f = fixture(); let reads = 0; f.view.user = { id: 1 };
  f.view.favorites = { contains: async (user, product) => { reads++; assert.equal(user, 1); assert.equal(product, 'cup'); return true; },
    list: async () => { throw new Error('unnecessary full favorites query'); } };
  await f.view.readFavorite({ id: 'cup' });
  assert.equal(reads, 1); assert.equal(f.view.favorite, true); assert.equal(f.view.favoriteBusy, false);
});
