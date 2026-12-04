"""Download fixed product illustration photos once; app has no network dependency."""
import concurrent.futures, hashlib, json, urllib.request
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
out=ROOT/'CampusMall/entry/src/main/resources/rawfile/products'
out.mkdir(parents=True,exist_ok=True)
photos={
 'phone':['1511707171634-5f897ff02aa9','1592750475338-74b7b21085ab','1512499617640-c74ae3a79d37','1605236453806-6ff36851218e'],
 'clothing':['1521572163474-6864f9cf17ab','1556821840-3a63f95609a7','1523381210434-271e8be1f52b','1542272604-787c3835535d'],
 'style':['1542291026-7eec264c27ff','1553062407-98eeb64c6a62','1521369909029-2afed882baee','1524805444758-089113d48a6d'],
 'home':['1507473885765-e6ed057f782c','1514228742587-6b1558fcca3d','1584100936595-c0654b55a2e2','1485955900006-10f4d324d411']}
def fetch(task):
 name,photo=task
 url=f'https://images.unsplash.com/photo-{photo}?auto=format&fit=crop&w=640&h=700&q=82&fm=jpg'
 p=out/name
 if not p.exists():
  request=urllib.request.Request(url,headers={'User-Agent':'CampusMall coursework asset preparation'})
  with urllib.request.urlopen(request,timeout=60) as response: data=response.read()
  if not data.startswith(b'\xff\xd8'): raise ValueError(f'{name}: invalid JPEG')
  p.write_bytes(data)
 return dict(file='products/'+name,source=url,sha256=hashlib.sha256(p.read_bytes()).hexdigest(),purpose='课程商品示意图；非真实销售记录')
tasks=[(f'{category}_{i}.jpg',photo) for category,items in photos.items() for i,photo in enumerate(items)]
with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool: results=list(pool.map(fetch,tasks))
(ROOT/'CampusMall/ASSET_SOURCES.json').write_text(json.dumps(results,ensure_ascii=False,indent=2),encoding='utf-8')
print(f'Prepared {len(results)} local photos; {sum(p.stat().st_size for p in out.glob("*.jpg"))//1024} KiB')
