import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';

export async function openDatabase(context: common.UIAbilityContext): Promise<relationalStore.RdbStore> {
  const store = await relationalStore.getRdbStore(context, {
    name: 'campusmall.db', securityLevel: relationalStore.SecurityLevel.S1
  });
  if (store.version === 0) {
    await store.executeSql(`CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY AUTOINCREMENT, account TEXT NOT NULL UNIQUE COLLATE NOCASE,
      nickname TEXT NOT NULL, salt TEXT NOT NULL, password_hash TEXT NOT NULL,
      iterations INTEGER NOT NULL, created_at INTEGER NOT NULL)`);
    store.version = 1;
  }
  if (store.version === 1) {
    await store.executeSql(`CREATE TABLE IF NOT EXISTS cart_items (
      user_id INTEGER NOT NULL, product_id TEXT NOT NULL,
      quantity INTEGER NOT NULL CHECK(quantity BETWEEN 1 AND 99),
      selected INTEGER NOT NULL DEFAULT 1 CHECK(selected IN (0, 1)),
      PRIMARY KEY(user_id, product_id))`);
    store.version = 2;
  }
  if (store.version === 2) {
    store.beginTransaction();
    try {
      await store.executeSql(`CREATE TABLE IF NOT EXISTS addresses (
        id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL,
        recipient TEXT NOT NULL, phone TEXT NOT NULL, detail TEXT NOT NULL, is_default INTEGER NOT NULL DEFAULT 0)`);
      await store.executeSql(`CREATE TABLE IF NOT EXISTS orders (
        id TEXT PRIMARY KEY, user_id INTEGER NOT NULL, status TEXT NOT NULL,
        total_cents INTEGER NOT NULL, address_json TEXT NOT NULL, remark TEXT NOT NULL, created_at INTEGER NOT NULL)`);
      await store.executeSql(`CREATE TABLE IF NOT EXISTS order_items (
        order_id TEXT NOT NULL, product_id TEXT NOT NULL, name TEXT NOT NULL, image TEXT NOT NULL,
        price_cents INTEGER NOT NULL, quantity INTEGER NOT NULL, PRIMARY KEY(order_id, product_id))`);
      store.version = 3;
      store.commit();
    } catch (error) { store.rollBack(); throw error as Error; }
  }
  if (store.version === 3) {
    store.beginTransaction();
    try {
      await store.executeSql(`CREATE TABLE IF NOT EXISTS favorites (
        user_id INTEGER NOT NULL, product_id TEXT NOT NULL, saved_at INTEGER NOT NULL,
        PRIMARY KEY(user_id, product_id))`);
      await store.executeSql(`CREATE TABLE IF NOT EXISTS browse_history (
        user_id INTEGER NOT NULL, product_id TEXT NOT NULL, viewed_at INTEGER NOT NULL,
        PRIMARY KEY(user_id, product_id))`);
      store.version = 4; store.commit();
    } catch (error) { store.rollBack(); throw error as Error; }
  }
  if (store.version === 4) {
    await store.executeSql(`CREATE TABLE IF NOT EXISTS reviews (
      user_id INTEGER NOT NULL, product_id TEXT NOT NULL,
      rating INTEGER NOT NULL CHECK(rating BETWEEN 1 AND 5), content TEXT NOT NULL,
      created_at INTEGER NOT NULL, PRIMARY KEY(user_id, product_id))`);
    store.version = 5;
  }
  if (store.version === 5) {
    store.beginTransaction();
    try {
      await store.executeSql('ALTER TABLE orders ADD COLUMN paid_at INTEGER NOT NULL DEFAULT 0');
      await store.executeSql('CREATE TABLE IF NOT EXISTS budgets (user_id INTEGER NOT NULL, month TEXT NOT NULL, amount INTEGER NOT NULL, PRIMARY KEY(user_id, month))');
      store.version = 6; store.commit();
    } catch (error) { store.rollBack(); throw error as Error; }
  }
  if (store.version !== 6) { throw new Error('数据库版本不兼容，请保留数据并联系开发者'); }
  return store;
}
