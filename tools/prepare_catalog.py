"""Build a deterministic 64-item offline catalogue and authored vector icons."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / 'CampusMall'
raw = ROOT / 'entry/src/main/resources/rawfile'
(raw / 'icons').mkdir(parents=True, exist_ok=True)
categories = [('featured','精选','校园生活精选'),('phone','手机','学习生活装备'),('clothing','服饰','舒适校园衣橱'),('style','穿搭','出门搭配灵感'),('home','家居','把宿舍变成家')]
# 每类 4 种款式、每款 4 个独立规格；图片为同款示意图。
models = {
 'phone': [
 ('轻巧随身智能手机',159900,'轻装出门，记录校园每一天','轻巧随身','6.1 英寸 / 128GB'),
 ('大屏学习智能手机',219900,'资料阅读与日常学习好搭档','学习装备','6.7 英寸 / 256GB'),
 ('影像记录智能手机',289900,'留住社团活动与毕业季回忆','记录日常','6.4 英寸 / 256GB'),
 ('简约通勤智能手机',129900,'简洁实用，满足日常通讯','实用之选','6.2 英寸 / 128GB')],
 'clothing': [
 ('纯棉圆领 T 恤',5900,'清爽亲肤，适合课间与周末','日常基础款','纯棉 / 常规版型'),
 ('宽松连帽卫衣',12900,'柔软包裹，陪你走过微凉傍晚','校园衣橱','棉混纺 / 宽松版型'),
 ('简约休闲上衣',9900,'单穿叠穿都自在，清爽不费力','轻松上课','棉质面料 / 常规版型'),
 ('经典直筒牛仔裤',15900,'耐穿百搭，装下自由的校园日常','耐穿好物','牛仔面料 / 直筒裤型')],
 'style': [
 ('轻盈日常运动鞋',19900,'从早八到操场，步履轻松','自在出行','透气鞋面 / 轻量鞋底'),
 ('多隔层通勤双肩包',13900,'书本和随身小物，各有位置','收纳有序','15 英寸电脑隔层 / 20L'),
 ('简约休闲棒球帽',4900,'周末出游，给搭配一点新意','周末出游','可调节帽围 / 棉质'),
 ('简约表盘腕表',22900,'让时间回到手腕，专注当下','搭配灵感','石英机芯 / 简约表盘')],
 'home': [
 ('暖光阅读台灯',8900,'为每一个认真阅读的夜晚留一盏灯','宿舍好物','暖白光 / 桌面款'),
 ('日常陶瓷马克杯',3900,'把热茶与小小的松弛感握在手中','慢下来','陶瓷 / 350mL'),
 ('柔软方形靠枕',4500,'午后小憩，给背部温柔支撑','舒适角落','可拆洗枕套 / 45×45cm'),
 ('桌面绿植装饰盆栽',2900,'给书桌留一角绿意，给日常一点生气','一角绿意','桌面装饰 / 含盆')]
}
variants = {'phone':['雾白','曜黑','浅蓝','松绿'], 'clothing':['S 码','M 码','L 码','XL 码'], 'style':['经典款','轻巧款','日常款','周末款'], 'home':['标准款','清新款','温暖款','简约款']}
products=[]
for variant in range(4):
 for index in range(4):
  for category in ['phone','clothing','style','home']:
   name,price,description,tag,spec=models[category][index]
   products.append(dict(id=f'{category}-{index}-{variant}',categoryId=category,name=f'{name} · {variants[category][variant]}',description=description,priceCents=price+variant*500,image=f'products/{category}_{index}.jpg',tag=tag,specification=f'{spec}；规格：{variants[category][variant]}。课程演示商品，图片为同款示意图。'))
q=lambda x:json.dumps(x,ensure_ascii=False)
text="import { Category, Product } from '../model/Product';\n\nexport const CATEGORIES: Category[] = " + json.dumps([dict(id=i,name=n,subtitle=s) for i,n,s in categories],ensure_ascii=False,indent=2)+';\n\n'
text+='export const PRODUCTS: Product[] = '+json.dumps(products,ensure_ascii=False,indent=2)+';\n'
(ROOT/'entry/src/main/ets/data/Catalog.ets').write_text(text,encoding='utf-8')
(ROOT/'catalog-data.json').write_text(json.dumps(products,ensure_ascii=False,indent=2),encoding='utf-8')
paths={'search':'<circle cx="10.5" cy="10.5" r="6.5"/><path d="m16 16 4 4"/>','arrow':'<path d="m9 5 7 7-7 7"/>','back':'<path d="m15 5-7 7 7 7"/>','brand':'<rect x="2" y="2" width="20" height="20" rx="6" fill="#245C48" stroke="none"/><path d="M7 9h10l-1 9H8L7 9Zm3 0V7a2 2 0 0 1 4 0v2" stroke="#FFFFFF"/>'}
for name,path in paths.items():
 (raw/'icons'/f'{name}.svg').write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#245C48" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">{path}</svg>',encoding='utf-8')
# 本次页面统一浅色，避免系统深色模式导致局部文字或状态栏不可读。
ability=ROOT/'entry/src/main/ets/entryability/EntryAbility.ets'
s=ability.read_text(encoding='utf-8').replace('ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET','ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT')
ability.write_text(s,encoding='utf-8')
for name in ['AppScope/resources/base/element/string.json','entry/src/main/resources/base/element/string.json']:
 p=ROOT/name
 obj=json.loads(p.read_text(encoding='utf-8-sig'))
 for item in obj['string']:
  if item['name'] in ['app_name','EntryAbility_label']: item['value']='校园好物'
 p.write_text(json.dumps(obj,ensure_ascii=False,indent=2),encoding='utf-8')
print(f'Prepared {len(products)} products, five categories and offline vector icons.')
