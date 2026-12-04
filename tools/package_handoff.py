"""Package all current project code with a portable, correctly rooted handoff layout."""
import hashlib
import json
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / '交付'
SOURCE = ROOT / 'CampusMall'
excluded = {'build', '.hvigor', '.idea', 'oh_modules', 'node_modules', '.git', '__pycache__', 'local.properties'}
secret_suffixes = {'.p12', '.cer', '.p7b', '.jks', '.keystore'}
files = {}

def add(path, name=None):
    relative = name or path.relative_to(ROOT).as_posix()
    parts = Path(relative).parts
    if any(part in excluded for part in parts) or path.suffix.lower() in secret_suffixes:
        return
    if path.is_file():
        assert not relative.startswith('/') and '..' not in parts
        assert relative not in files, relative
        files[relative] = path

for path in SOURCE.rglob('*'):
    add(path)
for path in (ROOT / 'tools').rglob('*'):
    if path.suffix.lower() in {'.ps1', '.py', '.js', '.cjs', '.mjs', '.json', '.md'}:
        add(path)
for path in (ROOT / 'docs').rglob('*'):
    add(path)
for folder in ['文档', '应用', '运行截图']:
    for path in (OUT / folder).rglob('*'):
        add(path)
for name in ['README-交接.md', '先读我.txt', '验收清单.json']:
    add(OUT / name)
add(OUT / 'README-交接.md', 'README.md')
for path in (ROOT / 'research/coursework').iterdir():
    if not path.is_file():
        continue
    name = path.name
    if ((name.startswith('device-') and path.suffix == '.json') or
        name in {'unit-tests.tap', 'build.txt', 'ohpm-install.txt', 'install.txt', 'launch.txt', 'application-hilog.txt'} or
        (path.suffix in {'.json', '.jpeg'} and name.startswith(('category-', 'refresh-', 'pagination-end', 'search-results', 'search-empty', 'detail', 'final-home')))):
        add(path)

assert 'README.md' in files
assert 'CampusMall/entry/src/main/ets/pages/Index.ets' in files
assert all('tools/' + path.name in files for path in (ROOT / 'tools').glob('*.py'))
assert all('tools/' + path.name in files for path in (ROOT / 'tools').glob('*.ps1'))
manifest = {name: hashlib.sha256(path.read_bytes()).hexdigest() for name, path in sorted(files.items())}
manifest_bytes = (json.dumps(manifest, ensure_ascii=False, indent=2) + '\n').encode('utf-8')
target = OUT / 'CampusMall代码交接包.zip'
with zipfile.ZipFile(target, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
    for name, path in sorted(files.items()):
        archive.write(path, name)
    archive.writestr('MANIFEST.sha256.json', manifest_bytes)
with zipfile.ZipFile(target) as archive:
    assert archive.testzip() is None
    assert len(archive.namelist()) == len(set(archive.namelist()))
    for name, digest in manifest.items():
        assert hashlib.sha256(archive.read(name)).hexdigest() == digest, name
    assert len([name for name in files if name.startswith('交付/文档/') and name.endswith('.pdf')]) == 4
    assert len([name for name in files if name.startswith('CampusMall/entry/src/main/resources/rawfile/products/') and name.endswith('.jpg')]) == 16
    assert not any(name.endswith('.zip') for name in archive.namelist())
digest = hashlib.sha256(target.read_bytes()).hexdigest()
target.with_suffix('.zip.sha256').write_text(digest + '  ' + target.name + '\n', encoding='utf-8')
summary = dict(archive=target.name, sizeBytes=target.stat().st_size, sha256=digest,
               files=len(files) + 1, arktsFiles=sum(name.endswith('.ets') for name in files),
               toolScripts=sum(name.startswith('tools/') for name in files),
               manifest='MANIFEST.sha256.json', crcVerified=True, allFileHashesVerified=True)
(OUT / '代码交接包校验.json').write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding='utf-8')
print(json.dumps(summary, ensure_ascii=False, indent=2))
