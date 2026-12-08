import { relationalStore } from '@kit.ArkData';
import { Address, addressError } from '../model/Address';

export class AddressRepository {
  private store: relationalStore.RdbStore;
  constructor(store: relationalStore.RdbStore) { this.store = store; }
  private where(userId: number, id?: number): relationalStore.RdbPredicates {
    if (userId <= 0) { throw new Error('请先登录'); }
    const p = new relationalStore.RdbPredicates('addresses').equalTo('user_id', userId);
    return id === undefined ? p : p.equalTo('id', id);
  }
  async list(userId: number): Promise<Address[]> {
    const rows = await this.store.query(this.where(userId).orderByDesc('is_default').orderByDesc('id'));
    const result: Address[] = [];
    try {
      while (rows.goToNextRow()) {
        result.push({ id: rows.getLong(rows.getColumnIndex('id')),
          recipient: rows.getString(rows.getColumnIndex('recipient')),
          phone: rows.getString(rows.getColumnIndex('phone')), detail: rows.getString(rows.getColumnIndex('detail')),
          isDefault: rows.getLong(rows.getColumnIndex('is_default')) === 1 });
      }
    } finally { rows.close(); }
    return result;
  }
  async save(userId: number, address: Address): Promise<void> {
    const error = addressError(address.recipient, address.phone, address.detail);
    if (error) { throw new Error(error); }
    const current = await this.list(userId);
    if (address.id > 0 && !current.some((a: Address) => a.id === address.id)) { throw new Error('地址已不存在，请重新选择'); }
    const makeDefault = address.isDefault || current.length === 0 ||
      current.some((a: Address) => a.id === address.id && a.isDefault);
    this.store.beginTransaction();
    try {
      if (makeDefault) { await this.store.update({ is_default: 0 }, this.where(userId)); }
      const values: relationalStore.ValuesBucket = { user_id: userId, recipient: address.recipient.trim(),
        phone: address.phone.trim(), detail: address.detail.trim(), is_default: makeDefault ? 1 : 0 };
      if (address.id > 0) { await this.store.update(values, this.where(userId, address.id)); }
      else { await this.store.insert('addresses', values); }
      this.store.commit();
    } catch (error) { this.store.rollBack(); throw error as Error; }
  }
  async makeDefault(userId: number, id: number): Promise<void> {
    const address = (await this.list(userId)).find((a: Address) => a.id === id);
    if (!address) { throw new Error('地址已不存在'); }
    address.isDefault = true;
    await this.save(userId, address);
  }
  async remove(userId: number, id: number): Promise<void> {
    this.store.beginTransaction();
    try {
      await this.store.delete(this.where(userId, id));
      const remaining = await this.list(userId);
      if (remaining.length > 0 && !remaining.some((a: Address) => a.isDefault)) {
        await this.store.update({ is_default: 1 }, this.where(userId, remaining[0].id));
      }
      this.store.commit();
    } catch (error) { this.store.rollBack(); throw error as Error; }
  }
}
