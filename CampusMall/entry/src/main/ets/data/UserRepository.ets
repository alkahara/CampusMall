import { relationalStore } from '@kit.ArkData';
import { User, Credentials } from '../model/User';

export class UserRepository {
  private store: relationalStore.RdbStore;
  constructor(store: relationalStore.RdbStore) { this.store = store; }
  private async find(predicates: relationalStore.RdbPredicates): Promise<Credentials | undefined> {
    const rows = await this.store.query(predicates);
    try {
      if (!rows.goToFirstRow()) { return undefined; }
      return {
        user: { role: rows.getString(rows.getColumnIndex('role')), shopId: rows.getString(rows.getColumnIndex('shop_id')), id: rows.getLong(rows.getColumnIndex('id')),
          account: rows.getString(rows.getColumnIndex('account')),
          nickname: rows.getString(rows.getColumnIndex('nickname')) },
        salt: rows.getString(rows.getColumnIndex('salt')),
        passwordHash: rows.getString(rows.getColumnIndex('password_hash')),
        iterations: rows.getLong(rows.getColumnIndex('iterations'))
      };
    } finally { rows.close(); }
  }
  async byAccount(account: string): Promise<Credentials | undefined> {
    return this.find(new relationalStore.RdbPredicates('users').equalTo('account', account.trim().toLowerCase()));
  }
  async byId(id: number): Promise<User | undefined> {
    return (await this.find(new relationalStore.RdbPredicates('users').equalTo('id', id)))?.user;
  }
  async add(account: string, nickname: string, salt: string, passwordHash: string, iterations: number, role: string = 'customer', shopId: string = ''): Promise<void> {
    await this.store.insert('users', { account: account.trim().toLowerCase(), nickname: nickname.trim(),
      role: role, shop_id: shopId, salt: salt, password_hash: passwordHash, iterations: iterations, created_at: Date.now() });
  }
}
