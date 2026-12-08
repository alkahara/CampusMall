export function accountError(account: string): string {
  return /^[a-zA-Z][a-zA-Z0-9_]{3,19}$/.test(account.trim()) ? '' : '账号需为4—20位字母、数字或下划线，以字母开头';
}
export function passwordError(password: string): string {
  return password.length >= 8 && password.length <= 64 && /[a-zA-Z]/.test(password) && /[0-9]/.test(password)
    ? '' : '密码需为8—64位，包含字母和数字';
}
export function nicknameError(nickname: string): string {
  return nickname.trim().length >= 1 && nickname.trim().length <= 20 ? '' : '昵称需为1—20个字符';
}
