import { PRODUCTS } from './Catalog';
import { SHOPS, productShop } from './Shops';
import { refreshInventory } from './Inventory';
import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { migrateLegacyAfterSales } from './AfterSalesRepository';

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
  // A local preview reused version 8 while still storing product-level reviews.
  let legacyVersionEight = false;
  if (store.version === 8) {
    const columns = await store.querySql("PRAGMA table_info('reviews')");
    try {
      let hasProduct = false;
      let hasOrder = false;
      while (columns.goToNextRow()) {
        const name = columns.getString(columns.getColumnIndex('name'));
        hasProduct = hasProduct || name === 'product_id';
        hasOrder = hasOrder || name === 'order_id';
      }
      legacyVersionEight = hasProduct && !hasOrder;
    } finally { columns.close(); }
  }
  if (store.version === 6 || legacyVersionEight) {
    store.beginTransaction();
    try {
      await store.executeSql(`CREATE TABLE IF NOT EXISTS after_sales (
        order_id TEXT PRIMARY KEY, user_id INTEGER NOT NULL, reason TEXT NOT NULL, created_at INTEGER NOT NULL)`);
      await store.executeSql("UPDATE orders SET status = 'paid' WHERE status IN ('shipped', 'completed')");
      await migrateLegacyAfterSales(store, context);
      store.version = 7; store.commit();
    } catch (error) { store.rollBack(); throw error as Error; }
  }
  if (store.version === 7) {
    store.beginTransaction();
    try {
      await store.executeSql('DROP TRIGGER IF EXISTS after_sales_delete_reviews');
      await store.executeSql('DROP TRIGGER IF EXISTS reviews_block_after_sales');
      await store.executeSql(`CREATE TABLE reviews_by_order (
        order_id TEXT NOT NULL, user_id INTEGER NOT NULL, product_id TEXT NOT NULL,
        rating INTEGER NOT NULL CHECK(rating BETWEEN 1 AND 5), content TEXT NOT NULL,
        created_at INTEGER NOT NULL, PRIMARY KEY(order_id, product_id))`);
      // Old reviews had no order ID. Keep each on one most recent eligible purchase.
      await store.executeSql(`INSERT INTO reviews_by_order(order_id, user_id, product_id, rating, content, created_at)
        SELECT o.id, r.user_id, r.product_id, r.rating, r.content, r.created_at FROM reviews r
        JOIN orders o ON o.id = (
          SELECT candidate.id FROM orders candidate JOIN order_items i ON i.order_id = candidate.id
          WHERE candidate.user_id = r.user_id AND candidate.status = 'paid' AND i.product_id = r.product_id
          AND NOT EXISTS (SELECT 1 FROM after_sales a WHERE a.order_id = candidate.id)
          ORDER BY candidate.created_at DESC, candidate.id DESC LIMIT 1)`);
      await store.executeSql('DROP TABLE reviews');
      await store.executeSql('ALTER TABLE reviews_by_order RENAME TO reviews');
      await store.executeSql(`CREATE TRIGGER after_sales_delete_reviews AFTER INSERT ON after_sales
        BEGIN DELETE FROM reviews WHERE order_id = NEW.order_id AND user_id = NEW.user_id; END`);
      await store.executeSql(`CREATE TRIGGER reviews_validate_order BEFORE INSERT ON reviews
        WHEN NOT EXISTS (SELECT 1 FROM orders o JOIN order_items i ON i.order_id = o.id
          WHERE o.id = NEW.order_id AND o.user_id = NEW.user_id AND o.status = 'paid'
          AND i.product_id = NEW.product_id AND NOT EXISTS (SELECT 1 FROM after_sales a WHERE a.order_id = o.id))
        BEGIN SELECT RAISE(ABORT, '仅本人已支付且未申请退款的订单可以评价'); END`);
      store.version = 8; store.commit();
    } catch (error) { store.rollBack(); throw error as Error; }
  }
  if (store.version === 8) {
    store.beginTransaction();
    try {
      await store.executeSql("ALTER TABLE users ADD COLUMN role TEXT NOT NULL DEFAULT 'customer'");
      await store.executeSql("ALTER TABLE orders ADD COLUMN carrier TEXT NOT NULL DEFAULT ''");
      await store.executeSql("ALTER TABLE orders ADD COLUMN tracking_number TEXT NOT NULL DEFAULT ''");
      await store.executeSql('ALTER TABLE orders ADD COLUMN shipped_at INTEGER NOT NULL DEFAULT 0');
      await store.executeSql('ALTER TABLE orders ADD COLUMN completed_at INTEGER NOT NULL DEFAULT 0');
      await store.executeSql("ALTER TABLE after_sales ADD COLUMN status TEXT NOT NULL DEFAULT 'pending'");
      await store.executeSql("ALTER TABLE after_sales ADD COLUMN response TEXT NOT NULL DEFAULT ''");
      await store.executeSql('ALTER TABLE after_sales ADD COLUMN handled_at INTEGER NOT NULL DEFAULT 0');
      await store.executeSql('DROP TRIGGER IF EXISTS after_sales_delete_reviews');
      await store.executeSql('DROP TRIGGER IF EXISTS reviews_validate_order');
      await store.executeSql("UPDATE orders SET status = 'completed', completed_at = created_at WHERE status = 'paid' AND EXISTS (SELECT 1 FROM reviews WHERE reviews.order_id = orders.id)");
      await store.executeSql(`CREATE TRIGGER reviews_validate_order BEFORE INSERT ON reviews
        WHEN NOT EXISTS (SELECT 1 FROM orders o JOIN order_items i ON i.order_id = o.id
          WHERE o.id = NEW.order_id AND o.user_id = NEW.user_id AND o.status = 'completed' AND i.product_id = NEW.product_id)
        BEGIN SELECT RAISE(ABORT, '仅本人已完成订单可以评价'); END`);
      await store.executeSql(`CREATE TABLE support_messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT, order_id TEXT NOT NULL, sender_id INTEGER NOT NULL,
        body TEXT NOT NULL, created_at INTEGER NOT NULL, is_read INTEGER NOT NULL DEFAULT 0)`);
      store.version = 9; store.commit();
    } catch (error) { store.rollBack(); throw error as Error; }
  }
  if (store.version === 9) {
    store.beginTransaction();
    try {
      await store.executeSql("ALTER TABLE users ADD COLUMN shop_id TEXT NOT NULL DEFAULT ''");
      await store.executeSql("UPDATE users SET shop_id = 'digital' WHERE role = 'merchant'");
      await store.executeSql("ALTER TABLE orders ADD COLUMN shop_id TEXT NOT NULL DEFAULT 'digital'");
      await store.executeSql("ALTER TABLE orders ADD COLUMN checkout_id TEXT NOT NULL DEFAULT ''");
      await store.executeSql('CREATE INDEX orders_shop_created ON orders(shop_id, created_at)');
      await store.executeSql('CREATE INDEX orders_checkout ON orders(user_id, checkout_id)');
      store.version = 10; store.commit();
    } catch (error) { store.rollBack(); throw error as Error; }
  }
  if (store.version === 10) {
    store.beginTransaction();
    try {
      await store.executeSql('CREATE TABLE shops(id TEXT PRIMARY KEY, name TEXT NOT NULL, description TEXT NOT NULL, account TEXT NOT NULL, active INTEGER NOT NULL DEFAULT 1)');
      for (const shop of SHOPS) { await store.insert('shops', { id: shop.id, name: shop.name, description: shop.description, account: shop.account, active: 1 }); }
      await store.executeSql('CREATE TABLE products(id TEXT PRIMARY KEY, shop_id TEXT NOT NULL, body TEXT NOT NULL, price_cents INTEGER NOT NULL CHECK(price_cents > 0), stock INTEGER NOT NULL CHECK(stock >= 0), active INTEGER NOT NULL DEFAULT 1)');
      for (const product of PRODUCTS) { await store.insert('products', { id: product.id, shop_id: productShop(product).id, body: JSON.stringify(product), price_cents: product.priceCents, stock: 100, active: 1 }); }
      await store.executeSql("CREATE TABLE shop_applications(user_id INTEGER PRIMARY KEY, name TEXT NOT NULL, description TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'pending', response TEXT NOT NULL DEFAULT '')");
      await store.executeSql('ALTER TABLE orders ADD COLUMN inventory_reserved INTEGER NOT NULL DEFAULT 0');
      await store.executeSql(`CREATE TRIGGER restore_inventory AFTER UPDATE OF status ON orders
        WHEN (OLD.status = 'pending' AND NEW.status = 'cancelled') OR (OLD.status = 'paid' AND NEW.status = 'refunded')
        BEGIN UPDATE products SET stock = stock + (SELECT quantity FROM order_items WHERE order_id = NEW.id AND product_id = products.id)
          WHERE id IN (SELECT product_id FROM order_items WHERE order_id = NEW.id) AND NEW.inventory_reserved = 1; END`);
      store.version = 11; store.commit();
    } catch (error) { store.rollBack(); throw error as Error; }
  }
  if (store.version !== 11) { throw new Error('数据库版本不兼容，请保留数据并联系开发者'); }
  await refreshInventory(store);
  return store;
}
