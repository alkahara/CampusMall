// Native storage is replaced by in-memory ports here; device checks cover real RDB/Preferences.
const fs = require('node:fs');
const path = require('node:path');
const Module = require('node:module');
const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const ts = require(process.env.CAMPUSMALL_TYPESCRIPT || 'D:/DevTools/DevEcoStudio/DevEco Studio/tools/ohpm/node_modules/typescript');
require.extensions['.ets'] = (module, filename) => module._compile(ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }
}).outputText, filename);
const records = new Map(), session = new Map();
let failFlush = false, failInitialization = false;
class Users {
  async byAccount(account) { return records.get(account.trim().toLowerCase()); }
  async byId(id) { return [...records.values()].find(r => r.user.id === id)?.user; }
  async add(account, nickname, salt, passwordHash, iterations, role = 'customer') {
    account = account.trim().toLowerCase();
    if (records.has(account)) throw new Error('unique');
    records.set(account, { user: { id: records.size + 1, account, nickname: nickname.trim(), role }, salt, passwordHash, iterations });
  }
}
const load = Module._load;
Module._load = function(request, ...args) {
  if (request === '../data/AppDatabase') return { openDatabase: async () => {
    if (failInitialization) throw new Error('disk');
    return {};
  }};
  if (request === '../data/UserRepository') return { UserRepository: Users };
  if (request === '@kit.ArkData') return { preferences: { getPreferences: async () => ({
    get: async (k, fallback) => session.get(k) ?? fallback,
    put: async (k, v) => session.set(k, v), delete: async k => session.delete(k),
    flush: async () => { if (failFlush) throw new Error('disk'); }
  }) } };
  if (request === '@kit.AbilityKit') return {};
  if (request === '@kit.CryptoArchitectureKit') return { cryptoFramework: {
    createRandom: () => ({ generateRandom: async n => ({ data: crypto.randomBytes(n) }) }),
    createKdf: () => ({ generateSecret: spec => new Promise((resolve, reject) => {
      crypto.pbkdf2(spec.password, spec.salt, spec.iterations, spec.keySize, 'sha256',
        (e, data) => e ? reject(e) : resolve({ data }));
    }) })
  } };
  return load.call(this, request, ...args);
};
const root = path.resolve(__dirname, '../entry/src/main/ets');
const { AuthService } = require(root + '/service/AuthService.ets');
const { accountError, nicknameError, passwordError } = require(root + '/service/AuthValidation.ets');
const { passwordHash, newSalt } = require(root + '/service/Password.ets');
test.beforeEach(() => { records.clear(); session.clear(); failFlush = false; failInitialization = false; });

test('validation rejects account, nickname and password boundaries', () => {
  for (const v of ['', 'abc', '1abc', 'bad account', 'a'.repeat(21)]) assert.ok(accountError(v));
  for (const v of ['Campus_1', 'abcd', ' a123 ']) assert.equal(accountError(v), '');
  for (const v of ['', '12345678', 'abcdefgh', 'Abc1234', 'A1'.repeat(33)]) assert.ok(passwordError(v));
  assert.equal(passwordError('Campus123'), '');
  assert.ok(nicknameError('  ')); assert.ok(nicknameError('x'.repeat(21)));
});
test('PBKDF2 matches independent vector and uses distinct random salts', async () => {
  const salt = '000102030405060708090a0b0c0d0e0f';
  assert.equal(await passwordHash('Campus123', salt, 100000),
    crypto.pbkdf2Sync('Campus123', Buffer.from(salt, 'hex'), 100000, 32, 'sha256').toString('hex'));
  assert.notEqual(await newSalt(), await newSalt());
});
test('registration persists salted verifier, enforces case-insensitive uniqueness and confirmation', async () => {
  const service = new AuthService(); await service.initialize({});
  await assert.rejects(service.register('campus1', 'Test', 'Campus123', 'different'), /不一致/);
  await service.register('Campus1', ' Test ', 'Campus123', 'Campus123');
  const record = records.get('campus1');
  assert.equal(record.user.nickname, 'Test'); assert.notEqual(record.passwordHash, 'Campus123');
  assert.equal(record.salt.length, 32); assert.equal(service.user, undefined);
  await assert.rejects(service.register('CAMPUS1', 'Other', 'Campus123', 'Campus123'), /已注册/);
});
test('wrong credentials fail; session restores across service instances and logout survives restart', async () => {
  const a = new AuthService(); await a.initialize({});
  await a.register('campus1', 'Alice', 'Campus123', 'Campus123');
  await assert.rejects(a.login('campus1', 'Wrong123'), /不正确/);
  await assert.rejects(a.login('missing1', 'Campus123'), /不正确/);
  assert.equal(a.user, undefined);
  await a.login('CAMPUS1', 'Campus123');
  const b = new AuthService(); await b.initialize({}); assert.equal(b.user.nickname, 'Alice');
  await b.logout(); const c = new AuthService(); await c.initialize({}); assert.equal(c.user, undefined);
});
test('failed initialization can retry and stale user IDs are cleared', async () => {
  const a = new AuthService(); failInitialization = true;
  await assert.rejects(a.initialize({}), /初始化失败/);
  failInitialization = false; session.set('userId', 999); await a.initialize({});
  assert.equal(a.user, undefined); assert.equal(session.has('userId'), false);
});
test('failed session persistence never reports a successful login', async () => {
  const a = new AuthService(); await a.initialize({});
  await a.register('campus1', 'Alice', 'Campus123', 'Campus123');
  failFlush = true; await assert.rejects(a.login('campus1', 'Campus123'));
  assert.equal(a.user, undefined);
});

test('merchant is seeded with a verifier and reserved from public registration', async () => { const a = new AuthService(); await a.initialize({}); const user = await a.login('yueji_admin', 'Yueji2026'); assert.equal(user.role, 'merchant'); await assert.rejects(a.register('yueji_admin', 'x', 'Campus123', 'Campus123'), /保留/); });
