const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const test = require('node:test');
const assert = require('node:assert/strict');
const { DatabaseSync } = require('node:sqlite');
const ts = require(process.env.CAMPUSMALL_TYPESCRIPT ||
  'D:/DevTools/DevEcoStudio/DevEco Studio/tools/ohpm/node_modules/typescript');
const compile = source => ts.transpileModule(source, {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }
}).outputText;
require.extensions['.ets'] = (module, filename) => module._compile(compile(fs.readFileSync(filename, 'utf8')), filename);
const { BudgetRepository } = require('../entry/src/main/ets/data/BudgetRepository.ets');
const { PageState } = require('../entry/src/main/ets/viewmodel/AppNavigation.ets');
function fixture(t) {
  const db = new DatabaseSync(':memory:'); t.after(() => db.close());
  db.exec('CREATE TABLE orders(user_id INTEGER,status TEXT,paid_at INTEGER,total_cents INTEGER)');
  let queries = 0, closed = 0;
  const repository = new BudgetRepository({ querySql: async (sql, args) => {
    queries++; const records = db.prepare(sql).all(...args); const columns = Object.keys(records[0] || {}); let index = -1;
    return { goToNextRow: () => ++index < records.length, getColumnIndex: key => columns.indexOf(key),
      getLong: key => Number(records[index][columns[key]]), close: () => { closed++; } };
  } });
  return { db, repository, queries: () => queries, closed: () => closed };
}
test('six-month totals and daily cumulative spending come from one scoped query', async t => {
  const f = fixture(t); const now = new Date(2027, 0, 10);
  const insert = (user, status, date, amount) => f.db.prepare('INSERT INTO orders VALUES (?,?,?,?)').run(user, status, date, amount);
  insert(1, 'paid', new Date(2026, 7, 1).getTime(), 6000);
  insert(1, 'paid', new Date(2026, 11, 31, 23).getTime(), 5000);
  insert(1, 'paid', new Date(2027, 0, 1).getTime(), 1000);
  insert(1, 'paid', new Date(2027, 0, 10, 12).getTime(), 2000);
  insert(2, 'paid', new Date(2027, 0, 1).getTime(), 999999);
  insert(1, 'pending', new Date(2027, 0, 1).getTime(), 999999);
  insert(1, 'cancelled', new Date(2027, 0, 1).getTime(), 999999);
  insert(1, 'paid', 0, 999999);
  insert(1, 'paid', new Date(2026, 6, 31).getTime(), 999999);
  insert(1, 'paid', new Date(2027, 1, 1).getTime(), 999999);
  const history = await f.repository.history(1, now);
  assert.deepEqual(history.months.map(m => m.label), ['2026-08', '2026-09', '2026-10', '2026-11', '2026-12', '2027-01']);
  assert.deepEqual(history.months.map(m => m.amount), [6000, 0, 0, 0, 5000, 3000]);
  assert.equal(history.previous, 5000); assert.equal(history.spent, 3000);
  assert.deepEqual(history.days.map(day => day.amount), [1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 3000]);
  assert.equal(f.queries(), 1); assert.equal(f.closed(), 1);
});
test('an empty account still has a complete zero-filled chart with one query', async t => {
  const f = fixture(t); const history = await f.repository.history(1, new Date(2026, 11, 31));
  assert.equal(history.months.length, 6); assert.equal(history.days.length, 31);
  assert.ok(history.days.every(day => day.amount === 0)); assert.equal(history.spent, 0);
  assert.equal(f.queries(), 1);
});
function component(name, boundary, sandbox) {
  const source = fs.readFileSync(path.join(__dirname, `../entry/src/main/ets/view/${name}.ets`), 'utf8');
  const logic = source.slice(0, source.indexOf(boundary)).replace(/^import .*;\r?$/gm, '').replace('@Component', '')
    .replace(`export struct ${name}`, `export class ${name}`)
    .replace(/@Prop(?: @Watch\('[^']+'\))? /g, '').replace(/@State /g, '') + '\n}';
  const context = { exports: {}, PageState, ...sandbox }; vm.runInNewContext(compile(logic), context);
  return new context.exports[name]();
}
test('saving a new budget does not reread order history', async () => {
  let saves = 0, changed = 0;
  const view = component('BudgetView', '  @Builder', { monthKey: () => '2026-12', formatPrice: value => (value / 100).toFixed(2) });
  view.repo = { save: async (user, month, amount) => { saves++; assert.equal(amount, 10025); },
    history: async () => { throw new Error('should not reload history'); } };
  view.input = '100.25'; view.onChanged = () => changed++;
  await view.save();
  assert.equal(view.budget, 10025); assert.equal(view.input, '100.25');
  assert.equal(saves, 1); assert.equal(changed, 1); assert.equal(view.busy, false);
});
test('shared budget snapshots and guest product pages do not open another database', async () => {
  const sandbox = { openDatabase: async () => { throw new Error('unexpected database access'); } };
  const shared = component('PurchaseBudget', '  build()', sandbox);
  shared.snapshot = { budget: 20000, spent: 1000 }; await shared.load();
  assert.equal(shared.budget, 20000); assert.equal(shared.spent, 1000); assert.equal(shared.ready, true);
  const guest = component('PurchaseBudget', '  build()', sandbox); await guest.load();
  assert.equal(guest.ready, true); assert.equal(guest.error, false);
});
