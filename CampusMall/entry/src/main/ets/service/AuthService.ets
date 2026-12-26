import { SHOPS } from '../data/Shops';
import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { openDatabase } from '../data/AppDatabase';
import { UserRepository } from '../data/UserRepository';
import { User } from '../model/User';
import { accountError, passwordError, nicknameError } from './AuthValidation';
import { newSalt, passwordHash } from './Password';

export class AuthService {
  private users?: UserRepository;
  private settings?: preferences.Preferences;
  private current?: User;
  private initialization?: Promise<void>;
  initialize(context: common.UIAbilityContext): Promise<void> {
    if (!this.initialization) {
      this.initialization = this.load(context).catch(() => {
        this.initialization = undefined;
        throw new Error('本地数据初始化失败，请重试');
      });
    }
    return this.initialization;
  }
  private async load(context: common.UIAbilityContext): Promise<void> {
    const store = await openDatabase(context);
    this.users = new UserRepository(store);
    for (const shop of SHOPS.filter(shop => ['digital', 'apparel', 'home'].includes(shop.id))) {
      if (!(await this.users.byAccount(shop.account))) {
        const salt = await newSalt();
        await this.users.add(shop.account, shop.name, salt, await passwordHash('Yueji2026', salt, 100000), 100000, 'merchant', shop.id);
      }
    }
    if (!(await this.users.byAccount('yueji_platform'))) {
      const salt = await newSalt();
      await this.users.add('yueji_platform', '悦集平台管理员', salt, await passwordHash('Yueji2026', salt, 100000), 100000, 'admin');
    }
    this.settings = await preferences.getPreferences(context, { name: 'campusmall_session' });
    const id = await this.settings.get('userId', 0) as number;
    this.current = id > 0 ? await this.users.byId(id) : undefined;
    if (id > 0 && !this.current) { await this.settings.delete('userId'); await this.settings.flush(); }
  }
  get user(): User | undefined { return this.current; }
  async register(account: string, nickname: string, password: string, confirmation: string): Promise<void> {
    if (account.trim().toLowerCase() === 'yueji_platform' || SHOPS.some(shop => shop.account === account.trim().toLowerCase())) { throw new Error('此账号为商家保留账号'); }
    const issue = accountError(account) || nicknameError(nickname) || passwordError(password) ||
      (password !== confirmation ? '两次输入的密码不一致' : '');
    if (issue) { throw new Error(issue); }
    const users = this.users;
    if (!users) { throw new Error('本地数据尚未就绪，请重试'); }
    if (await users.byAccount(account)) { throw new Error('这个账号已注册，请直接登录'); }
    const salt = await newSalt();
    const hash = await passwordHash(password, salt, 100000);
    try { await users.add(account, nickname, salt, hash, 100000); }
    catch {
      if (await users.byAccount(account)) { throw new Error('这个账号已注册，请直接登录'); }
      throw new Error('注册失败，请稍后重试');
    }
  }
  async login(account: string, password: string): Promise<User> {
    const issue = accountError(account) || (password.length === 0 ? '请输入密码' : '');
    if (issue) { throw new Error(issue); }
    const users = this.users;
    const settings = this.settings;
    if (!users || !settings) { throw new Error('本地数据尚未就绪，请重试'); }
    const stored = await users.byAccount(account);
    if (!stored || await passwordHash(password, stored.salt, stored.iterations) !== stored.passwordHash) {
      throw new Error('账号或密码不正确');
    }
    await settings.put('userId', stored.user.id);
    await settings.flush();
    this.current = stored.user;
    return stored.user;
  }
  async logout(): Promise<void> {
    const settings = this.settings;
    if (!settings) { throw new Error('本地数据尚未就绪，请重试'); }
    await settings.delete('userId');
    await settings.flush();
    this.current = undefined;
  }
}
export const authService: AuthService = new AuthService();
