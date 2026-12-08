export interface Address {
  id: number;
  recipient: string;
  phone: string;
  detail: string;
  isDefault: boolean;
}
export function addressError(recipient: string, phone: string, detail: string): string {
  if (recipient.trim().length < 1 || recipient.trim().length > 30) { return '请填写1—30字的收件人'; }
  if (!/^1[0-9]{10}$/.test(phone.trim())) { return '请填写11位手机号码'; }
  if (detail.trim().length < 5 || detail.trim().length > 200) { return '详细地址需为5—200字，请包含楼栋或门牌'; }
  return '';
}
