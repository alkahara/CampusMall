"""HDC/uitest acceptance of the actual native app; no Windows UI automation."""
import argparse, json, re, subprocess, time
from datetime import datetime
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'research/coursework'
OUT.mkdir(parents=True,exist_ok=True)
HDC=r'D:\DevTools\DevEcoStudio\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
TARGET='127.0.0.1:5555'
parser=argparse.ArgumentParser()
parser.add_argument('phase',choices=['categories','pagination','search','refresh','reset'])
args=parser.parse_args()
records=[]

def hdc(*parts):
 r=subprocess.run([HDC,'-t',TARGET,*parts],capture_output=True,encoding='utf-8',errors='replace',timeout=30)
 if r.returncode: raise RuntimeError(r.stdout+r.stderr)
 return r.stdout

def nodes(node):
 yield node.get('attributes',{})
 for child in node.get('children',[]): yield from nodes(child)

def layout(name='current'):
 remote=f'/data/local/tmp/campusmall-{name}.json'
 result=hdc('shell','uitest','dumpLayout','-p',remote)
 if 'failed' in result.lower(): raise RuntimeError(result)
 local=OUT/f'{name}.json'
 hdc('file','recv',remote,str(local))
 return list(nodes(json.loads(local.read_text(encoding='utf-8'))))

def find_id(items,id):
 return next((a for a in items if a.get('id')==id),None)

def click(item):
 assert item, 'UI target missing'
 x1,y1,x2,y2=map(int,re.findall(r'-?\d+',item['bounds']))
 return hdc('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2))

def capture(name):
 items=layout(name)
 remote=f'/data/local/tmp/campusmall-{name}.jpeg'
 assert 'success:' in hdc('shell','snapshot_display','-f',remote)
 hdc('file','recv',remote,str(OUT/f'{name}.jpeg'))
 return items

def wait_for(predicate):
 for _ in range(8):
  items=layout()
  # First-use system IME privacy screen can appear when native Search regains
  # focus. Dismiss this optional setup; do not grant contacts/microphone access.
  ime_cancel=find_id(items,'Paf.Permission.button_cancel')
  if ime_cancel:
   click(ime_cancel)
   continue
  if predicate(items): return items
  time.sleep(.35)
 raise AssertionError('UI did not reach expected state')

def count(items,category):
 a=find_id(items,'count-'+category)
 return tuple(map(int,re.findall(r'\d+',a['text']))) if a else (0,0)

def recommendation_visible(items):
 return find_id(items,'refresh-status-featured') and not find_id(items,'search-price-sort') and any(
  re.match(r'^product-(phone|clothing|style|home)-',a.get('id','')) for a in items)

def search_total(items):
 a=find_id(items,'refresh-status-featured')
 match=re.search(r'搜索结果 · 共 (\d+) 件',a.get('text','')) if a else None
 return int(match[1]) if match else None

def choose(category):
 click(find_id(layout(),'tab-'+category))
 return wait_for(recommendation_visible if category=='featured' else lambda n:count(n,category)[1]>0)

def record(name,detail):
 records.append(dict(name=name,passed=True,detail=detail))
 print('PASS: '+name,flush=True)

hdc('shell','power-shell','wakeup')
# Keep the emulator awake for the bounded acceptance run; restored in the reset phase.
hdc('shell','power-shell','timeout','-o','1800000')

try:
 if args.phase=='categories':
  for category in ['featured','phone','clothing','style','home']:
   items=choose(category)
   expected=64 if category=='featured' else 16
   if category!='featured': assert count(items,category)[1]==expected
   items=capture('category-'+category)
   ids=[a['id'][8:] for a in items if a.get('id','').startswith('product-') and a.get('id')!='product-search']
   assert ids, 'No product cards'
   if category!='featured': assert all(i.startswith(category+'-') for i in ids)
   record('category-'+category,dict(total=expected,visibleProductIds=ids))
 elif args.phase=='pagination':
  items=choose('home')
  start=count(items,'home')[0]
  sequence=[start]
  for _ in range(14):
   hdc('shell','uitest','uiInput','swipe','660','2500','660','1500','1800')
   time.sleep(.5)
   items=layout()
   sequence.append(count(items,'home')[0])
   if find_id(items,'end-of-list'): break
  assert sequence[-1]==16,sequence
  assert find_id(items,'end-of-list')
  capture('pagination-end')
  for _ in range(2): hdc('shell','uitest','uiInput','swipe','660','2500','660','1550','1800')
  assert count(layout(),'home')[0]==16
  record('pagination-finite-end',dict(counts=sequence,finalCount=16))
 elif args.phase=='refresh':
  choose('phone')
  items=layout()
  before=[a['id'] for a in items if a.get('id','').startswith('product-phone')]
  capture('refresh-before')
  hdc('shell','uitest','uiInput','swipe','660','1550','660','2550','1000')
  items=wait_for(lambda n: '好物已更新' in (find_id(n,'refresh-status-phone') or {}).get('text',''))
  after=[a['id'] for a in items if a.get('id','').startswith('product-phone')]
  assert before and after and before[0]!=after[0],(before,after)
  assert 6<=count(items,'phone')[0]<=16 and count(items,'phone')[1]==16
  capture('refresh-after')
  record('pull-to-refresh',dict(before=before,after=after,count=count(items,'phone')))
 elif args.phase=='search':
  hdc('shell','aa','force-stop','com.example.campusmall')
  hdc('shell','aa','start','-a','EntryAbility','-b','com.example.campusmall')
  wait_for(recommendation_visible)
  choose('featured')
  field=find_id(layout(),'product-search')
  x1,y1,x2,y2=map(int,re.findall(r'\d+',field['bounds']))
  hdc('shell','uitest','uiInput','inputText',str((x1+x2)//2),str((y1+y2)//2),'卫衣')
  hdc('shell','uitest','uiInput','keyEvent','2054')
  items=wait_for(lambda n: search_total(n)==4)
  capture('search-results')
  product=next(a for a in items if a.get('id','').startswith('product-clothing'))
  click(product)
  items=wait_for(lambda n:find_id(n,'detail-name'))
  assert '卫衣' in find_id(items,'detail-name')['text']
  capture('detail')
  click(find_id(items,'detail-back'))
  items=wait_for(lambda n:find_id(n,'product-search') and not find_id(n,'detail-name'))
  assert search_total(items)==4
  record('search-and-detail-return',dict(search='卫衣',count=4))
  click(next(a for a in items if a.get('id','').startswith('product-clothing')))
  wait_for(lambda n:find_id(n,'detail-name'))
  hdc('shell','uitest','uiInput','keyEvent','Back')
  items=wait_for(lambda n:find_id(n,'product-search') and not find_id(n,'detail-name'))
  assert search_total(items)==4
  record('system-back-from-detail',dict(preservedSearch=True))
  click(find_id(items,'__SearchField__CancelButton__product-search'))
  items=wait_for(recommendation_visible)
  field=find_id(items,'product-search')
  x1,y1,x2,y2=map(int,re.findall(r'\d+',field['bounds']))
  hdc('shell','uitest','uiInput','inputText',str((x1+x2)//2),str((y1+y2)//2),'UNFINDABLE')
  hdc('shell','uitest','uiInput','keyEvent','2054')
  items=wait_for(lambda n:any(a.get('text')=='暂时没有找到这件好物' for a in n))
  capture('search-empty')
  record('search-empty',dict(total=search_total(items)))
  click(find_id(items,'__SearchField__CancelButton__product-search'))
  items=wait_for(recommendation_visible)
  record('search-clear-recovery',dict(recommendationsVisible=True))
 elif args.phase=='reset':
  hdc('shell','aa','force-stop','com.example.campusmall')
  hdc('shell','aa','start','-a','EntryAbility','-b','com.example.campusmall')
  wait_for(recommendation_visible)
  capture('final-home')
  logs=hdc('shell','hilog','-x','-T','CampusMall,CampusMallLazy')
  (OUT/'application-hilog.txt').write_text(logs,encoding='utf-8')
  hdc('shell','power-shell','timeout','-r')
  record('cold-start-and-final-home',dict(recommendationsVisible=True))
except Exception as error:
 records.append(dict(name=args.phase,passed=False,error=str(error)))
 raise
finally:
 (OUT/f'device-{args.phase}.json').write_text(json.dumps(dict(checkedAt=datetime.now().astimezone().isoformat(),target=TARGET,tests=records),ensure_ascii=False,indent=2),encoding='utf-8')
