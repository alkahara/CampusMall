"""Create a self-contained, cache-free coursework archive and inspect its contents."""
import hashlib, json, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'交付'
SOURCE=ROOT/'CampusMall'
excluded={'build','.hvigor','.idea','oh_modules','.git','local.properties','__pycache__'}
files=[]
for p in SOURCE.rglob('*'):
 if p.is_file() and not any(part in excluded for part in p.relative_to(SOURCE).parts):
  files.append((p,p.relative_to(ROOT).as_posix()))
for name in ['Build-CampusMall.ps1','Enter-DevEcoEnvironment.ps1','Open-CampusMall.ps1','Start-CampusMallEmulator.ps1','verify_coursework_device.py','prepare_catalog.py','fetch_product_images.py','create_coursework_reports.py','package_coursework.py']:
 files.append((ROOT/'tools'/name,'tools/'+name))
for folder in ['文档','应用','运行截图']:
 for p in (OUT/folder).rglob('*'):
  if p.is_file(): files.append((p,p.relative_to(OUT).as_posix()))
for name in ['先读我.txt','验收清单.json']: files.append((OUT/name,name))
evidence=ROOT/'research/coursework'
for p in evidence.iterdir():
 if p.is_file() and (p.name.startswith('device-') and p.suffix=='.json' or p.name in ['unit-tests.tap','build.txt','install.txt','launch.txt','application-hilog.txt']):
  files.append((p,p.relative_to(ROOT).as_posix()))
manifest={relative:hashlib.sha256(p.read_bytes()).hexdigest() for p,relative in sorted(files,key=lambda item:item[1])}
(OUT/'文件校验.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf-8')
files.append((OUT/'文件校验.json','文件校验.json'))
target=OUT/'CampusMall源码与材料.zip'
with zipfile.ZipFile(target,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as archive:
 for p,relative in files: archive.write(p,relative)
with zipfile.ZipFile(target) as archive:
 assert archive.testzip() is None
 names=archive.namelist()
 assert 'CampusMall/entry/src/main/ets/pages/Index.ets' in names
 assert 'tools/Build-CampusMall.ps1' in names
 assert len([n for n in names if n.startswith('文档/') and n.endswith('.pdf')])==4
 assert len([n for n in names if n.startswith('CampusMall/entry/src/main/resources/rawfile/products/') and n.endswith('.jpg')])==16
 assert not any(any(part in excluded for part in Path(n).parts) for n in names)
 for name,digest in manifest.items(): assert hashlib.sha256(archive.read(name)).hexdigest()==digest
print(f'Validated archive: {target}; {len(files)} files; {target.stat().st_size/1024/1024:.2f} MiB')
