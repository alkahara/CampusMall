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
const session = { user: undefined };
class Predicates { constructor(table) { this.table = table; this.conditions = []; this.desc = ''; } equalTo(k,v) { this.conditions.push([k,v]); return this; } orderByDesc(k) { this.desc=k; return this; } }
const nativeLoad = Module._load;
Module._load = function (request, ...args) {
  if (request === '../service/AuthService') return { authService: session };
  if (request === '@kit.ArkData') return {
    relationalStore: { RdbPredicates: Predicates, SecurityLevel: { S1: 1 }, getRdbStore: async () => activeStore },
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
      if (failMigration && sql.startsWith('CREATE TABLE support_messages')) throw new Error('migration copy failed');
      db.prepare(sql).run(...args);
    },
    async querySql(sql, args = []) {
      const records = db.prepare(sql).all(...args);
      const columns = Object.keys(records[0] || {});
      let index = -1;
      return { goToNextRow: () => ++index < records.length, getColumnIndex: key => columns.indexOf(key),
        getLong: column => Number(records[index][columns[column]]),
        getString: column => String(records[index][columns[column]]), isColumnNull: column => records[index][columns[column]] == null, close() {} };
    },
    async query(predicates) {
      const where = predicates.conditions.map(([key]) => key + ' = ?').join(' AND ');
      return this.querySql('SELECT * FROM ' + predicates.table + (where ? ' WHERE ' + where : '') + (predicates.desc ? ' ORDER BY ' + predicates.desc + ' DESC' : ''), predicates.conditions.map(([, value]) => value));
    },
    async update(values, predicates) {
      return db.prepare('UPDATE ' + predicates.table + ' SET ' + Object.keys(values).map(key => key + ' = ?').join(',') + ' WHERE ' + predicates.conditions.map(([key]) => key + ' = ?').join(' AND '))
        .run(...Object.values(values), ...predicates.conditions.map(([, value]) => value)).changes;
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

const { CommerceRepository } = require('../entry/src/main/ets/data/CommerceRepository.ets');
const { OrderRepository } = require('../entry/src/main/ets/data/OrderRepository.ets');
const { BudgetRepository } = require('../entry/src/main/ets/data/BudgetRepository.ets');
const { UserRepository } = require('../entry/src/main/ets/data/UserRepository.ets');
async function setup(t) {
  const f = fixture(t); await openDatabase({}); user(f,1); user(f,2); user(f,3);
  f.db.exec("UPDATE users SET role = 'merchant' WHERE id = 3");
  f.commerce = new CommerceRepository(f.store); f.orders = new OrderRepository(f.store); f.budget = new BudgetRepository(f.store);
  session.user = { id:1, role:'customer' }; return f;
}
function legacyDatabase(f, version = 8) {
  f.db.exec(`DROP TRIGGER reviews_validate_order; DROP TABLE support_messages;
    ALTER TABLE users DROP COLUMN role;
    ALTER TABLE orders DROP COLUMN carrier; ALTER TABLE orders DROP COLUMN tracking_number;
    ALTER TABLE orders DROP COLUMN shipped_at; ALTER TABLE orders DROP COLUMN completed_at;
    ALTER TABLE after_sales DROP COLUMN status; ALTER TABLE after_sales DROP COLUMN response; ALTER TABLE after_sales DROP COLUMN handled_at;
    CREATE TRIGGER after_sales_delete_reviews AFTER INSERT ON after_sales BEGIN DELETE FROM reviews WHERE order_id = NEW.order_id; END;`);
  if (version < 8) {
    f.db.exec('DROP TRIGGER after_sales_delete_reviews');
    f.db.exec(`DROP TABLE reviews; CREATE TABLE reviews(user_id INTEGER NOT NULL,product_id TEXT NOT NULL,rating INTEGER NOT NULL,content TEXT NOT NULL,created_at INTEGER NOT NULL,PRIMARY KEY(user_id,product_id));`);
  }
  if (version === 6) f.db.exec('DROP TABLE after_sales');
  f.store.version = version;
}
test('fresh database and repeated opens keep version 9 and all tables', async t => {
  const f=await setup(t); await openDatabase({}); assert.equal(f.store.version,9);
  assert.equal(f.db.prepare('SELECT COUNT(*) n FROM users').get().n,3);
});
test('purchase lifecycle, account isolation and receipt-gated reviews', async t => {
  const f=await setup(t); order(f,'flow',1,['cup'],'pending');
  await assert.rejects(f.orders.changeStatus(2,'flow','paid'), /不存在/);
  await assert.rejects(f.orders.changeStatus(1,'flow','completed'), /状态/);
  await f.orders.changeStatus(1,'flow','paid');
  assert.equal(await f.reviews.canReview(1,'flow','cup'),false);
  await assert.rejects(f.commerce.ship('flow','快递','TRACK001'), /商家/);
  session.user={id:3,role:'merchant'};
  await f.commerce.ship('flow','快递','TRACK001');
  const shipped=await f.orders.byId(1,'flow'); assert.equal(shipped.status,'shipped'); assert.equal(shipped.trackingNumber,'TRACK001');
  session.user={id:1,role:'customer'};
  await f.orders.changeStatus(1,'flow','completed');
  const completed=await f.orders.byId(1,'flow'); const time=completed.completedAt;
  await f.orders.changeStatus(1,'flow','completed'); assert.equal((await f.orders.byId(1,'flow')).completedAt,time);
  assert.equal(completed.hasUnreviewed,true);
  await f.reviews.add(1,'flow','cup',5,'确认收到商品');
  assert.equal((await f.orders.byId(1,'flow')).hasUnreviewed,false);
  await assert.rejects(f.reviews.add(1,'flow','cup',5,'重复评价'), /已经评价/);
  assert.equal(await f.reviews.canReview(2,'flow','cup'),false);
});
test('refund pending blocks shipment; rejection and resubmission then approval adjust original spend once', async t => {
  const f=await setup(t); order(f,'refund',1,['cup']);
  assert.equal(await f.budget.spend(1,0,2),100);
  await f.commerce.requestRefund('refund','买错商品希望退款');
  session.user={id:3,role:'merchant'};
  await assert.rejects(f.commerce.ship('refund','快递','TRACK001'), /退款/);
  await assert.rejects(f.commerce.resolve('refund',false,''), /原因/);
  await f.commerce.resolve('refund',false,'请补充说明');
  assert.equal((await f.commerce.refund('refund')).status,'rejected');
  assert.equal(await f.budget.spend(1,0,2),100);
  session.user={id:1,role:'customer'};
  await f.commerce.requestRefund('refund','重新说明退款原因');
  session.user={id:3,role:'merchant'};
  await f.commerce.resolve('refund',true,'同意退款');
  assert.equal((await f.orders.byId(1,'refund')).status,'refunded');
  assert.equal(await f.budget.spend(1,0,2),0);
  await assert.rejects(f.commerce.resolve('refund',true,''), /状态/);
  assert.equal(await f.budget.spend(1,0,2),0);
});
test('shipped and completed consumption remains counted, refunded and cancelled excluded', async t => {
  const f=await setup(t);
  for(const status of ['paid','shipped','completed','refunded','pending','cancelled']) order(f,status,1,['cup'],status);
  assert.equal(await f.budget.spend(1,0,2),300);
  const history=await f.budget.history(1,new Date(1970,0,15)); assert.equal(history.spent,300);
});
test('refund access and lifecycle validation reject other users and terminal orders', async t => {
  const f=await setup(t); order(f,'other',2,['cup']);
  await assert.rejects(f.commerce.requestRefund('other','申请退款原因'), /无权/);
  for (const status of ['pending','shipped','completed','cancelled','refunded']) {
    order(f,status,1,['cup'],status);
    await assert.rejects(f.commerce.requestRefund(status,'申请退款原因'), /不能/);
  }
  order(f,'paid',1,['cup']); await assert.rejects(f.commerce.requestRefund('paid','短'), /5/);
  await assert.rejects(f.commerce.resolve('paid',true,''), /商家/);
});
test('failed refund update rolls back both request and order', async t => {
  const f=await setup(t); order(f,'atomic',1,['cup']); await f.commerce.requestRefund('atomic','请求退款请审核');
  f.db.exec("CREATE TRIGGER reject_refund BEFORE UPDATE ON orders WHEN NEW.status = 'refunded' BEGIN SELECT RAISE(ABORT,'forced failure'); END");
  session.user={id:3,role:'merchant'}; await assert.rejects(f.commerce.resolve('atomic',true,''), /forced failure/);
  assert.equal((await f.commerce.refund('atomic')).status,'pending'); assert.equal((await f.orders.byId(1,'atomic')).status,'paid');
});
test('order messages persist, enforce access, track unread and mark only the other side read', async t => {
  const f=await setup(t); order(f,'chat',1,['cup']);
  await f.commerce.send('chat','什么时候发货？');
  session.user={id:2,role:'customer'}; await assert.rejects(f.commerce.messages('chat'), /无权/);
  await assert.rejects(f.commerce.send('chat','冒用订单'), /无权/);
  session.user={id:3,role:'merchant'};
  assert.equal((await f.commerce.orders())[0].unread,1);
  assert.equal((await f.commerce.messages('chat'))[0].body,'什么时候发货？');
  assert.equal((await f.commerce.orders())[0].unread,0);
  await f.commerce.send('chat','今天为您发货');
  assert.equal((await f.orders.byId(1,'chat')).unreadSupport,1);
  session.user={id:1,role:'customer'};
  assert.equal((await new CommerceRepository(f.store).messages('chat')).length,2);
  assert.equal((await f.orders.byId(1,'chat')).unreadSupport,0);
  await assert.rejects(f.commerce.send('chat',' '), /500/); await assert.rejects(f.commerce.send('chat','字'.repeat(501)), /500/);
});
test('merchant identity comes from stored role, not the supplied session label', async t => {
  const f=await setup(t); session.user={id:1,role:'merchant'}; await assert.rejects(f.commerce.orders(), /商家/);
});
test('v8 migration preserves users, paid orders, reviews and pending refunds', async t => {
  const f=await setup(t); legacyDatabase(f);
  order(f,'reviewed',1,['cup']); order(f,'waiting',1,['bag']); order(f,'request',2,['cup']);
  savedReview(f,1,'reviewed','cup'); await f.afterSales.submit(2,'request','原有退款申请');
  await openDatabase({}); assert.equal(f.store.version,9);
  assert.equal((await f.orders.byId(1,'reviewed')).status,'completed');
  assert.equal((await f.orders.byId(1,'waiting')).status,'paid');
  assert.equal((await f.reviews.list('cup')).length,1);
  session.user={id:2,role:'customer'}; assert.equal((await f.commerce.refund('request')).status,'pending');
  await openDatabase({}); assert.equal((await f.reviews.list('cup')).length,1);
});
test('v8 migration failure rolls back schema and retries without data loss', async t => {
  const f=await setup(t); legacyDatabase(f); order(f,'keep',1,['cup']);
  failMigration=true; await assert.rejects(openDatabase({}), /migration copy failed/); assert.equal(f.store.version,8);
  assert.equal(f.db.prepare("SELECT COUNT(*) n FROM pragma_table_info('users') WHERE name='role'").get().n,0);
  failMigration=false; await openDatabase({}); assert.equal(f.store.version,9); assert.equal((await f.orders.byId(1,'keep')).status,'paid');
});
test('v6 legacy refund import and v7 review migration remain compatible', async t => {
  for(const version of [6,7]) {
    const f=fixture(t); await openDatabase({}); legacyDatabase(f,version); user(f,1);
    order(f,'reviewed',1,['cup']); order(f,'refund',1,['bag']); oldReview(f,1,'cup');
    if(version===6) legacyNotes={'user_1':JSON.stringify({refund:'原来保留的退款申请'})};
    else await f.afterSales.submit(1,'refund','原来保留的退款申请');
    await openDatabase({}); assert.equal(f.store.version,9); assert.equal((await f.reviews.list('cup'))[0].orderId,'reviewed');
    assert.equal((await new OrderRepository(f.store).byId(1,'reviewed')).status,'completed');
    assert.equal(f.db.prepare("SELECT status FROM after_sales WHERE order_id='refund'").get().status,'pending');
  }
});
test('user repository persists merchant identity with the initial insert', async t => {
  const f=await setup(t); const users=new UserRepository(f.store);
  await users.add('merchant4','商家','salt','hash',100000,'merchant');
  const stored=f.db.prepare("SELECT role,password_hash FROM users WHERE account='merchant4'").get(); assert.equal(stored.role,'merchant'); assert.equal(stored.password_hash,'hash');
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
