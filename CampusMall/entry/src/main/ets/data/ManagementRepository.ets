import { relationalStore } from '@kit.ArkData';
import { authService } from '../service/AuthService';
import { Product } from '../model/Product';
import { refreshInventory } from './Inventory';
export interface Application { userId: number; name: string; description: string; status: string; response: string; }
export interface PlatformOrder { id: string; shopId: string; status: string; amount: number; }
export class ManagementRepository {
  private store: relationalStore.RdbStore;
  constructor(store: relationalStore.RdbStore) { this.store = store; }
  private async identity(role: string): Promise<string> {
    const rows = await this.store.querySql('SELECT shop_id FROM users WHERE id = ? AND role = ?', [authService.user?.id || 0, role]);
    try { if (!rows.goToNextRow()) { throw new Error('没有操作权限'); } return rows.getString(0); } finally { rows.close(); }
  }
  async saveProduct(product: Product): Promise<void> {
    const shopId = await this.identity('merchant');
    if (!product.name.trim() || product.name.length > 60 || product.description.trim().length < 5 || product.description.length > 200 || !Number.isSafeInteger(product.priceCents) || product.priceCents <= 0 || product.priceCents > 9999999900 || !Number.isSafeInteger(product.stock) || (product.stock || 0) < 0 || (product.stock || 0) > 9999999 || !['phone','clothing','style','home'].includes(product.categoryId)) { throw new Error('请填写商品名称、介绍、有效价格及非负整数库存'); }
    const own = await this.store.querySql('SELECT shop_id FROM products WHERE id = ?', [product.id]);
    try { if (own.goToNextRow() && own.getString(0) !== shopId) { throw new Error('只能编辑本店商品'); } } finally { own.close(); }
    product.shopId = shopId;
    await this.store.executeSql(`INSERT INTO products(id,shop_id,body,price_cents,stock,active) VALUES(?,?,?,?,?,?)
      ON CONFLICT(id) DO UPDATE SET body=excluded.body,price_cents=excluded.price_cents,stock=excluded.stock,active=excluded.active`,
      [product.id, shopId, JSON.stringify(product), product.priceCents, product.stock || 0, product.active === false ? 0 : 1]);
    await refreshInventory(this.store);
  }
  async apply(name: string, description: string): Promise<void> {
    await this.identity('customer');
    if (!name.trim() || name.trim().length > 30 || description.trim().length < 5 || description.length > 200) { throw new Error('店名1～30字，简介5～200字'); }
    const pending = await this.store.querySql('SELECT status FROM shop_applications WHERE user_id=?',[authService.user?.id || 0]);
    try { if(pending.goToNextRow() && pending.getString(0)!=='rejected') { throw new Error('已有申请，请查看审核状态'); } } finally { pending.close(); }
    await this.store.executeSql(`INSERT INTO shop_applications(user_id,name,description) VALUES(?,?,?)
      ON CONFLICT(user_id) DO UPDATE SET name=excluded.name,description=excluded.description,status='pending',response='' WHERE shop_applications.status='rejected'`, [authService.user?.id || 0,name.trim(),description.trim()]);
  }
  async applications(): Promise<Application[]> {
    const admin = authService.user?.role === 'admin';
    await this.identity(admin ? 'admin' : 'customer');
    const rows = await this.store.querySql('SELECT * FROM shop_applications' + (admin ? '' : ' WHERE user_id = ?'), admin ? [] : [authService.user?.id || 0]);
    const result: Application[] = [];
    try { while (rows.goToNextRow()) { result.push({ userId: rows.getLong(0), name: rows.getString(1), description: rows.getString(2), status: rows.getString(3), response: rows.getString(4) }); } } finally { rows.close(); }
    return result;
  }
  async review(userId: number, approve: boolean, response: string): Promise<void> {
    await this.identity('admin');
    if (!approve && !response.trim()) { throw new Error('请填写拒绝原因'); }
    this.store.beginTransaction();
    try {
      const rows = await this.store.querySql("SELECT a.name,a.description,u.account FROM shop_applications a JOIN users u ON u.id=a.user_id WHERE a.user_id=? AND a.status='pending' AND u.role='customer'",[userId]);
      try {
        if (!rows.goToNextRow()) { throw new Error('申请状态已变化，请刷新'); }
        if (approve) {
          const id = 'shop-' + userId;
          await this.store.insert('shops',{id:id,name:rows.getString(0),description:rows.getString(1),account:rows.getString(2),active:1});
          await this.store.executeSql("UPDATE users SET role='merchant',shop_id=? WHERE id=?",[id,userId]);
        }
      } finally { rows.close(); }
      await this.store.executeSql('UPDATE shop_applications SET status=?,response=? WHERE user_id=?',[approve?'approved':'rejected',response.trim(),userId]);
      this.store.commit();
    } catch(error) { this.store.rollBack(); throw error as Error; }
    await refreshInventory(this.store);
  }
  async toggleShop(id: string, active: boolean): Promise<void> {
    await this.identity('admin');
    await this.store.executeSql('UPDATE shops SET active=? WHERE id=?',[active?1:0,id]);
    await refreshInventory(this.store);
  }
  async orders(): Promise<PlatformOrder[]> {
    await this.identity('admin'); const result: PlatformOrder[] = [];
    const rows=await this.store.querySql('SELECT id,shop_id,status,total_cents FROM orders ORDER BY created_at DESC');
    try { while(rows.goToNextRow()) { result.push({id:rows.getString(0),shopId:rows.getString(1),status:rows.getString(2),amount:rows.getLong(3)}); } } finally { rows.close(); }
    return result;
  }
}
