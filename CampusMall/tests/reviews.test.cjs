const fs = require('node:fs');
const test = require('node:test');
const assert = require('node:assert/strict');
const ts = require(process.env.CAMPUSMALL_TYPESCRIPT || 'D:/DevTools/DevEcoStudio/DevEco Studio/tools/ohpm/node_modules/typescript');
require.extensions['.ets'] = (module, filename) => module._compile(ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }
}).outputText, filename);
const { ReviewRepository } = require('../entry/src/main/ets/data/ReviewRepository.ets');
function fixture() {
  const reviews = [], paid = new Set();
  const columns = ['order_id', 'user_id', 'nickname', 'rating', 'content', 'created_at'];
  const rows = data => {
    let index = -1;
    return { goToNextRow: () => ++index < data.length, getColumnIndex: key => columns.indexOf(key),
      getLong: col => data[index][columns[col]], getString: col => data[index][columns[col]], close() {} };
  };
  const store = {
    querySql: async (sql, args) => sql.includes('FROM orders')
      ? rows(paid.has(args.join(':')) ? [{}] : [])
      : rows(reviews.filter(r => r.product_id === args[0])),
    insert: async (table, value) => { assert.equal(table, 'reviews'); reviews.push({ ...value, nickname: '测试用户' }); }
  };
  return { repo: new ReviewRepository(store), reviews, paid };
}
test('only the completed account and product may be reviewed', async () => {
  const f = fixture(); f.paid.add('1:order-1:cup');
  assert.equal(await f.repo.canReview(0, 'order-1', 'cup'), false);
  await assert.rejects(f.repo.add(2, 'order-1', 'cup', 5, '好用'), /完成/);
  await assert.rejects(f.repo.add(1, 'order-1', 'shirt', 5, '好用'), /完成/);
  assert.equal(f.reviews.length, 0);
});
test('reject invalid ratings and empty or oversized text', async () => {
  const f = fixture(); f.paid.add('1:order-1:cup');
  for (const rating of [0, 6, 2.5]) await assert.rejects(f.repo.add(1, 'order-1', 'cup', rating, '好用'), /评分/);
  for (const content of ['  ', '好'.repeat(301)]) await assert.rejects(f.repo.add(1, 'order-1', 'cup', 5, content), /评价/);
  assert.equal(f.reviews.length, 0);
});
test('save rating and trimmed text; prevent duplicate reviews; isolate products', async () => {
  const f = fixture(); f.paid.add('1:order-1:cup'); f.paid.add('2:order-2:cup'); f.paid.add('1:order-3:cup');
  await f.repo.add(1, 'order-1', 'cup', 4, '  杯子好用  ');
  const [review] = await f.repo.list('cup');
  assert.equal(review.rating, 4); assert.equal(review.content, '杯子好用');
  assert.equal(review.nickname, '测试用户'); assert.ok(review.createdAt > 0);
  assert.equal(review.orderId, 'order-1');
  await assert.rejects(f.repo.add(1, 'order-1', 'cup', 5, '再次评价'), /已经评价/);
  await f.repo.add(2, 'order-2', 'cup', 5, '不错');
  await f.repo.add(1, 'order-3', 'cup', 3, '再次购买的评价');
  assert.equal((await f.repo.list('cup')).length, 3);
  assert.deepEqual(await f.repo.list('shirt'), []);
});
