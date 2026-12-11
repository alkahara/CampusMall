// Run production repositories and migrations against real SQLite, replacing only native ports.
const fs = require('node:fs');
const Module = require('node:module');
const test = require('node:test');
const assert = require('node:assert/strict');
const { DatabaseSync } = require('node:sqlite');
const ts = require(process.env.CAMPUSMALL_TYPESCRIPT ||
  'D:/DevTools/DevEcoStudio/DevEco Studio/tools/ohpm/node_modules/typescript');
require.extensions['.ets'] = (module, filename) => module._compile(ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }
}).outputText, filename);
let activeStore, legacyNotes, failRead, failMigration;
const nativeLoad = Module._load;
Module._load = function (request, ...args) {
  if (request === '@kit.ArkData') return {
    relationalStore: { SecurityLevel: { S1: 1 }, getRdbStore: async () => activeStore },
    preferences: { getPreferences: async () => ({ get: async (key, fallback) => {
      if (failRead) throw new Error('legacy storage unavailable');
      return legacyNotes[key] ?? fallback;
    } }) }
  };
  return nativeLoad.call(this, request, ...args);
};
const { openDatabase } = require('../entry/src/main/ets/data/AppDatabase.ets');
const { ReviewRepository } = require('../entry/src/main/ets/data/ReviewRepository.ets');
const { AfterSalesRepository } = require('../entry/src/main/ets/data/AfterSalesRepository.ets');

function fixture(t) {
  const db = new DatabaseSync(':memory:');
  t.after(() => db.close());
  const store = {
    get version() { return db.prepare('PRAGMA user_version').get().user_version; },
    set version(value) { db.exec('PRAGMA user_version = ' + Number(value)); },
    beginTransaction() { db.exec('BEGIN'); }, commit() { db.exec('COMMIT'); }, rollBack() { db.exec('ROLLBACK'); },
    async executeSql(sql, args = []) {
      if (failMigration && sql.startsWith('INSERT INTO reviews_by_order')) throw new Error('migration copy failed');
      db.prepare(sql).run(...args);
    },
    async querySql(sql, args = []) {
      const records = db.prepare(sql).all(...args);
      const columns = Object.keys(records[0] || {});
      let index = -1;
      return { goToNextRow: () => ++index < records.length, getColumnIndex: key => columns.indexOf(key),
        getLong: column => Number(records[index][columns[column]]),
        getString: column => String(records[index][columns[column]]), close() {} };
    },
    async insert(table, record) {
      const columns = Object.keys(record);
      assert.match(table, /^[a-z_]+$/);
      for (const column of columns) assert.match(column, /^[a-z_]+$/);
      return db.prepare(`INSERT INTO ${table}(${columns.join(',')}) VALUES (${columns.map(() => '?').join(',')})`)
        .run(...columns.map(key => record[key])).lastInsertRowid;
    }
  };
  activeStore = store; legacyNotes = {}; failRead = false; failMigration = false;
  return { db, store, reviews: new ReviewRepository(store), afterSales: new AfterSalesRepository(store) };
}
function user(f, id) {
  f.db.prepare('INSERT INTO users(id,account,nickname,salt,password_hash,iterations,created_at) VALUES (?,?,?,?,?,?,?)')
    .run(id, 'user' + id, '用户' + id, 'salt', 'hash', 100000, 1);
}
function order(f, id, userId, products, status = 'paid') {
  f.db.prepare('INSERT INTO orders(id,user_id,status,total_cents,address_json,remark,created_at,paid_at) VALUES (?,?,?,?,?,?,?,?)')
    .run(id, userId, status, 100, '{}', '', 1, 1);
  for (const product of products) f.db.prepare('INSERT INTO order_items(order_id,product_id,name,image,price_cents,quantity) VALUES (?,?,?,?,?,?)')
    .run(id, product, product, 'image.png', 100, 1);
}
function oldReview(f, userId, product) {
  f.db.prepare('INSERT INTO reviews(user_id,product_id,rating,content,created_at) VALUES (?,?,?,?,?)')
    .run(userId, product, 5, '原来的评价', 1);
}
function savedReview(f, userId, orderId, product) {
  f.db.prepare('INSERT INTO reviews(order_id,user_id,product_id,rating,content,created_at) VALUES (?,?,?,?,?,?)')
    .run(orderId, userId, product, 5, '原来的评价', 1);
}
function returnToLegacy(f, version = 6) {
  f.db.exec(`DROP TRIGGER after_sales_delete_reviews; DROP TRIGGER reviews_validate_order; DROP TABLE reviews;
    CREATE TABLE reviews(user_id INTEGER NOT NULL,product_id TEXT NOT NULL,rating INTEGER NOT NULL,
      content TEXT NOT NULL,created_at INTEGER NOT NULL,PRIMARY KEY(user_id,product_id));`);
  if (version === 6) f.db.exec('DROP TABLE after_sales;');
  f.store.version = version;
}

test('refund removes only the selected order’s reviews, preserving other purchases', async t => {
  const f = fixture(t); await openDatabase({});
  user(f, 1); user(f, 2);
  order(f, 'refund', 1, ['bag', 'cup']); order(f, 'keep', 1, ['bag', 'book']); order(f, 'other-user', 2, ['bag']);
  savedReview(f, 1, 'refund', 'bag'); savedReview(f, 1, 'refund', 'cup');
  savedReview(f, 1, 'keep', 'bag'); savedReview(f, 1, 'keep', 'book'); savedReview(f, 2, 'other-user', 'bag');
  await f.afterSales.submit(1, 'refund', '商品质量问题：申请退款');
  assert.deepEqual(f.db.prepare('SELECT order_id,product_id FROM reviews ORDER BY order_id,product_id').all()
    .map(r => [r.order_id, r.product_id]), [['keep', 'bag'], ['keep', 'book'], ['other-user', 'bag']]);
  assert.equal(await f.reviews.canReview(1, 'refund', 'bag'), false);
  assert.equal(await f.reviews.canReview(1, 'refund', 'cup'), false);
  assert.equal(await f.reviews.canReview(1, 'keep', 'bag'), true);
  assert.equal(await f.reviews.canReview(2, 'other-user', 'bag'), true);
  assert.equal((await f.reviews.list('bag')).length, 2);
  assert.equal(f.db.prepare('SELECT status FROM orders WHERE id = ?').get('refund').status, 'paid');
});

test('refund blocks a stale submission but permits a different paid order for the same product', async t => {
  const f = fixture(t); await openDatabase({}); user(f, 1);
  order(f, 'refund', 1, ['cup']); order(f, 'another-paid-order', 1, ['cup']);
  assert.equal(await f.reviews.canReview(1, 'refund', 'cup'), true);
  await f.afterSales.submit(1, 'refund', '商品质量问题：申请退款');
  await assert.rejects(f.reviews.add(1, 'refund', 'cup', 5, '不能再评价'), /退款/);
  await assert.rejects(f.store.insert('reviews', { order_id: 'refund', user_id: 1, product_id: 'cup', rating: 5, content: '迟到的提交', created_at: 2 }), /退款/);
  await f.reviews.add(1, 'another-paid-order', 'cup', 4, '另一单的评价');
  assert.equal((await f.reviews.list('cup')).length, 1);
  assert.equal((await f.reviews.list('cup'))[0].orderId, 'another-paid-order');
});

test('repeat purchases permit separate reviews but each order item can be reviewed only once', async t => {
  const f = fixture(t); await openDatabase({}); user(f, 1);
  order(f, 'first', 1, ['cup', 'bag']); order(f, 'second', 1, ['cup']);
  await f.reviews.add(1, 'first', 'cup', 4, '第一次购买');
  await f.reviews.add(1, 'second', 'cup', 5, '第二次购买');
  await f.reviews.add(1, 'first', 'bag', 3, '同单另一件商品');
  assert.deepEqual((await f.reviews.list('cup')).map(r => r.orderId).sort(), ['first', 'second']);
  await assert.rejects(f.reviews.add(1, 'first', 'cup', 5, '重复评价'), /已经评价/);
  await assert.rejects(f.store.insert('reviews', { order_id: 'first', user_id: 1, product_id: 'cup', rating: 5, content: '同时提交', created_at: 2 }), /UNIQUE/);
});

test('reviews must belong to the exact paid order, account and product', async t => {
  const f = fixture(t); await openDatabase({}); user(f, 1); user(f, 2);
  order(f, 'paid', 1, ['cup']); order(f, 'pending', 1, ['cup'], 'pending'); order(f, 'cancelled', 1, ['cup'], 'cancelled');
  for (const [userId, id, product] of [[2, 'paid', 'cup'], [1, 'pending', 'cup'], [1, 'cancelled', 'cup'], [1, 'missing', 'cup'], [1, 'paid', 'bag']]) {
    assert.equal(await f.reviews.canReview(userId, id, product), false);
    await assert.rejects(f.reviews.add(userId, id, product, 5, '不允许的评价'), /已支付/);
    await assert.rejects(f.store.insert('reviews', { order_id: id, user_id: userId, product_id: product, rating: 5, content: '不允许的评价', created_at: 2 }), /已支付/);
  }
});

test('unpaid, cancelled and another account’s orders cannot be refunded', async t => {
  const f = fixture(t); await openDatabase({}); user(f, 1); user(f, 2);
  order(f, 'paid', 1, ['bag']); order(f, 'pending', 1, ['cup'], 'pending'); order(f, 'cancelled', 1, ['book'], 'cancelled');
  savedReview(f, 1, 'paid', 'bag');
  for (const [userId, id] of [[2, 'paid'], [1, 'pending'], [1, 'cancelled'], [1, 'missing']]) {
    await assert.rejects(f.afterSales.submit(userId, id, '商品质量问题：申请退款'), /已支付/);
  }
  assert.equal(f.db.prepare('SELECT COUNT(*) AS n FROM after_sales').get().n, 0);
  assert.equal((await f.reviews.list('bag')).length, 1);
});

test('refund request is idempotent and survives reopening', async t => {
  const f = fixture(t); await openDatabase({}); user(f, 1); order(f, 'paid', 1, ['cup']);
  await f.afterSales.submit(1, 'paid', '商品质量问题：第一次申请');
  await f.afterSales.submit(1, 'paid', '其他问题：重复点击');
  await openDatabase({});
  assert.deepEqual(await new AfterSalesRepository(f.store).list(1), { paid: '商品质量问题：第一次申请' });
  assert.equal(await f.reviews.canReview(1, 'paid', 'cup'), false);
});

test('failed review removal rolls back the refund request too', async t => {
  const f = fixture(t); await openDatabase({}); user(f, 1); order(f, 'paid', 1, ['cup']); savedReview(f, 1, 'paid', 'cup');
  f.db.exec("CREATE TRIGGER simulate_delete_failure BEFORE DELETE ON reviews BEGIN SELECT RAISE(ABORT, 'delete failed'); END;");
  await assert.rejects(f.afterSales.submit(1, 'paid', '商品质量问题：申请退款'), /delete failed/);
  assert.equal(f.db.prepare('SELECT COUNT(*) AS n FROM after_sales').get().n, 0);
  assert.equal((await f.reviews.list('cup')).length, 1);
  assert.equal(await f.reviews.canReview(1, 'paid', 'cup'), true);
});

test('v6 upgrade imports legacy requests for every account and removes matching reviews', async t => {
  const f = fixture(t); await openDatabase({}); returnToLegacy(f);
  user(f, 1); user(f, 2);
  order(f, 'old-1', 1, ['bag']); order(f, 'old-2', 2, ['cup']); order(f, 'keep', 2, ['bag']); order(f, 'pending', 1, ['book'], 'pending');
  oldReview(f, 1, 'bag'); oldReview(f, 2, 'cup'); oldReview(f, 2, 'bag');
  legacyNotes = {
    user_1: JSON.stringify({ 'old-1': '原有申请一', 'old-2': '不属于这个账号', pending: '不能迁移未支付订单' }),
    user_2: JSON.stringify({ 'old-2': '原有申请二' })
  };
  await openDatabase({});
  assert.equal(f.store.version, 8);
  assert.deepEqual(await f.afterSales.list(1), { 'old-1': '原有申请一' });
  assert.deepEqual(await f.afterSales.list(2), { 'old-2': '原有申请二' });
  assert.equal((await f.reviews.list('bag')).length, 1);
  assert.equal((await f.reviews.list('bag'))[0].userId, 2);
  assert.equal((await f.reviews.list('bag'))[0].orderId, 'keep');
  assert.equal((await f.reviews.list('cup')).length, 0);
  await openDatabase({});
  assert.equal(f.db.prepare('SELECT COUNT(*) AS n FROM after_sales').get().n, 2);
});

test('failed migration preserves v6 data and retries successfully', async t => {
  const f = fixture(t); await openDatabase({}); returnToLegacy(f);
  user(f, 1); order(f, 'old', 1, ['cup']); oldReview(f, 1, 'cup');
  legacyNotes = { user_1: JSON.stringify({ old: '原有退款申请' }) }; failRead = true;
  await assert.rejects(openDatabase({}), /legacy storage/);
  assert.equal(f.store.version, 6);
  assert.equal(f.db.prepare('SELECT COUNT(*) AS n FROM reviews').get().n, 1);
  failRead = false;
  await openDatabase({});
  assert.equal(f.store.version, 8);
  assert.equal((await f.reviews.list('cup')).length, 0);
});

test('v7 reviews migrate to one latest non-refunded paid purchase and leave other orders reviewable', async t => {
  const f = fixture(t); await openDatabase({}); returnToLegacy(f, 7); user(f, 1); user(f, 2);
  order(f, 'earlier', 1, ['cup']); order(f, 'latest', 1, ['cup']); order(f, 'refunded', 1, ['cup']);
  order(f, 'other-user', 2, ['cup']); order(f, 'pending', 1, ['bag'], 'pending');
  f.db.exec("UPDATE orders SET created_at=10 WHERE id='earlier'; UPDATE orders SET created_at=20 WHERE id='latest'; UPDATE orders SET created_at=30 WHERE id='refunded';");
  await f.afterSales.submit(1, 'refunded', '商品质量问题：申请退款');
  oldReview(f, 1, 'cup'); oldReview(f, 2, 'cup'); oldReview(f, 1, 'bag');
  await openDatabase({});
  assert.equal(f.store.version, 8);
  assert.deepEqual((await f.reviews.list('cup')).map(r => [r.userId, r.orderId]).sort(), [[1, 'latest'], [2, 'other-user']]);
  assert.equal((await f.reviews.list('bag')).length, 0);
  await f.reviews.add(1, 'earlier', 'cup', 4, '另一笔购买的评价');
  assert.equal((await f.reviews.list('cup')).length, 3);
  await openDatabase({});
  assert.equal((await f.reviews.list('cup')).length, 3);
});

test('v7 migration failure rolls back the schema and preserves the original review', async t => {
  const f = fixture(t); await openDatabase({}); returnToLegacy(f, 7); user(f, 1);
  order(f, 'paid', 1, ['cup']); oldReview(f, 1, 'cup'); failMigration = true;
  await assert.rejects(openDatabase({}), /migration copy failed/);
  assert.equal(f.store.version, 7);
  assert.equal(f.db.prepare('SELECT COUNT(*) AS n FROM reviews').get().n, 1);
  assert.equal(f.db.prepare("SELECT COUNT(*) AS n FROM sqlite_master WHERE name='reviews_by_order'").get().n, 0);
  failMigration = false;
  await openDatabase({});
  assert.equal((await f.reviews.list('cup'))[0].orderId, 'paid');
});

test('upgrades the local version 8 that still has product-level reviews', async t => {
  const f = fixture(t); await openDatabase({});
  returnToLegacy(f);
  f.store.version = 8;
  user(f, 1);
  order(f, 'old-purchase', 1, ['bag'], 'completed');
  oldReview(f, 1, 'bag');
  await openDatabase({});
  assert.equal(f.store.version, 8);
  assert.equal(f.db.prepare('SELECT status FROM orders').get().status, 'paid');
  assert.equal(f.db.prepare('SELECT paid_at FROM orders').get().paid_at, 1);
  assert.equal(f.db.prepare('SELECT order_id FROM reviews').get().order_id, 'old-purchase');
  assert.equal(f.db.prepare("SELECT COUNT(*) AS n FROM sqlite_master WHERE name = 'after_sales'").get().n, 1);
  await openDatabase({});
  assert.equal(f.db.prepare('SELECT COUNT(*) AS n FROM reviews').get().n, 1);
});
