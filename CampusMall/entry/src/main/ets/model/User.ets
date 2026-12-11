export interface User {
  role?: string;
  shopId?: string;
  id: number;
  account: string;
  nickname: string;
}
export interface Credentials {
  user: User;
  salt: string;
  passwordHash: string;
  iterations: number;
}
