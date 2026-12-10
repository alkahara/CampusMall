// Exercise the real component lifecycle with controlled Preferences and time.
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const test = require('node:test');
const assert = require('node:assert/strict');
const ts = require(process.env.CAMPUSMALL_TYPESCRIPT ||
  'D:/DevTools/DevEcoStudio/DevEco Studio/tools/ohpm/node_modules/typescript');
require.extensions['.ets'] = (module, filename) => module._compile(ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }
}).outputText, filename);
const { PageState } = require('../entry/src/main/ets/viewmodel/AppNavigation.ets');
const source = fs.readFileSync(path.join(__dirname, '../entry/src/main/ets/view/ThinkLaterView.ets'), 'utf8');
const start = source.indexOf('export struct ThinkLaterView');
const logic = source.slice(start, source.indexOf('  build()', start))
  .replace('export struct ThinkLaterView', 'export class ThinkLaterView').replace(/@State /g, '') + '\n}';
const compiled = ts.transpileModule(logic, {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }
}).outputText;
const DAY = 86400000;
const now = Date.UTC(2026, 11, 10, 8);
const plain = value => JSON.parse(JSON.stringify(value));

async function fixture(entries, failBudget = false) {
  const durable = new Map([['user_1', JSON.stringify(entries)], ['user_2', '[]']]);
  const staged = new Map();
  const f = { durable, toasts: [], puts: 0, flushes: 0, budgetReads: 0, failPut: false, failFlush: false, wait: undefined };
  const store = {
    get: async (key, fallback) => durable.get(key) ?? fallback,
    put: async (key, value) => {
      f.puts++;
      if (f.failPut) throw new Error('write failed');
      staged.set(key, value);
    },
    flush: async () => {
      f.flushes++;
      if (f.wait) await f.wait;
      if (f.failFlush) throw new Error('flush failed');
      for (const [key, value] of staged) durable.set(key, value);
      staged.clear();
    }
  };
  const sandbox = { exports: {}, PageState, openDatabase: async () => ({}), monthKey: () => '2026-12',
    BudgetRepository: class {
      async amount() { f.budgetReads++; if (failBudget) throw new Error('budget unavailable'); return 10000; }
      async spend() { f.budgetReads++; return 1000; }
    }, Date: class extends Date { static now() { return now; } },
    preferences: { getPreferences: async () => store } };
  vm.runInNewContext(compiled, sandbox);
  f.view = new sandbox.exports.ThinkLaterView(); f.view.userId = 1;
  f.view.getUIContext = () => ({ getHostContext: () => ({}),
    getPromptAction: () => ({ showToast: value => f.toasts.push(value.message) }) });
  await f.view.load();
  return f;
}

test('many consideration cards share one budget read instead of querying per card', async () => {
  const entries = Array.from({ length: 20 }, (_, id) => ({ id: String(id), savedAt: now, decideAt: now + DAY }));
  const f = await fixture(entries);
  assert.equal(f.view.entries.length, 20);
  assert.equal(f.budgetReads, 2);
  assert.equal(f.view.snapshot.budget, 10000);
});

test('budget failure leaves the consideration list available', async () => {
  const entries = [{ id: 'phone', savedAt: now, decideAt: now + DAY }];
  const f = await fixture(entries, true);
  assert.deepEqual(plain(f.view.entries), entries);
  assert.equal(f.view.snapshot.error, true);
  assert.equal(f.view.error, '');
  await f.view.postpone('phone');
  assert.equal(f.view.entries[0].decideAt, now + 4 * DAY);
});

test('extend an upcoming deadline by three more days; update its label and preserve other items', async () => {
  const original = [{ id: 'phone', savedAt: now - DAY, decideAt: now + 3 * DAY },
    { id: 'cup', savedAt: now, decideAt: now + DAY }];
  const f = await fixture(original);
  const before = f.view.decisionMessage('phone');
  await f.view.postpone('phone');
  assert.equal(f.view.entries[0].decideAt, now + 6 * DAY);
  assert.equal(f.view.entries[0].savedAt, original[0].savedAt);
  assert.deepEqual(plain(f.view.entries[1]), original[1]);
  assert.notEqual(f.view.decisionMessage('phone'), before);
  assert.ok(f.view.decisionMessage('phone').includes(new Date(now + 6 * DAY).toLocaleDateString()));
  assert.deepEqual(JSON.parse(f.durable.get('user_1')), plain(f.view.entries));
  assert.equal(f.durable.get('user_2'), '[]');
  assert.equal(f.view.busy, false);
  assert.equal(f.toasts.length, 1);
});

test('expired deadlines start from now and subsequent clicks extend another three days', async () => {
  const f = await fixture([{ id: 'phone', savedAt: now - 5 * DAY, decideAt: now - DAY }]);
  await f.view.postpone('phone');
  assert.equal(f.view.entries[0].decideAt, now + 3 * DAY);
  await f.view.postpone('phone');
  assert.equal(f.view.entries[0].decideAt, now + 6 * DAY);
  assert.equal(f.view.busy, false);
  assert.equal(f.toasts.length, 2);
});

test('rapid double-clicks cannot save concurrently or leave the buttons busy', async () => {
  const f = await fixture([{ id: 'phone', savedAt: now, decideAt: now + DAY }]);
  let finish;
  f.wait = new Promise(resolve => { finish = resolve; });
  const pending = f.view.postpone('phone');
  assert.equal(f.view.busy, true);
  await f.view.postpone('phone');
  assert.equal(f.puts, 1);
  finish(); await pending;
  assert.equal(f.flushes, 1);
  assert.equal(f.view.entries[0].decideAt, now + 4 * DAY);
  assert.equal(f.view.busy, false);
});

for (const failure of ['failPut', 'failFlush']) {
  test(`${failure}: failed save keeps the original list, unlocks controls and can retry`, async () => {
    const original = [{ id: 'phone', savedAt: now, decideAt: now + DAY }];
    const f = await fixture(original); f[failure] = true;
    await f.view.postpone('phone');
    assert.deepEqual(plain(f.view.entries), original);
    assert.deepEqual(JSON.parse(f.durable.get('user_1')), original);
    assert.equal(f.view.busy, false);
    assert.equal(f.toasts.length, 0);
    assert.match(f.view.error, /保存失败/);
    f[failure] = false;
    await f.view.postpone('phone');
    assert.equal(f.view.entries[0].decideAt, now + 4 * DAY);
    assert.equal(f.view.error, '');
    assert.equal(f.view.busy, false);
    assert.equal(f.toasts.length, 1);
  });
}
