import { cryptoFramework } from '@kit.CryptoArchitectureKit';

export function toHex(bytes: Uint8Array): string {
  return Array.from(bytes).map((value: number) => value.toString(16).padStart(2, '0')).join('');
}
export function fromHex(value: string): Uint8Array {
  const bytes = new Uint8Array(value.length / 2);
  for (let i = 0; i < bytes.length; i++) { bytes[i] = parseInt(value.substring(i * 2, i * 2 + 2), 16); }
  return bytes;
}
export async function newSalt(): Promise<string> {
  return toHex((await cryptoFramework.createRandom().generateRandom(16)).data);
}
export async function passwordHash(password: string, salt: string, iterations: number): Promise<string> {
  const spec: cryptoFramework.PBKDF2Spec = {
    algName: 'PBKDF2', password: password, salt: fromHex(salt), iterations: iterations, keySize: 32
  };
  return toHex((await cryptoFramework.createKdf('PBKDF2|SHA256').generateSecret(spec)).data);
}
