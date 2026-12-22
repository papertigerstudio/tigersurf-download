#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f windows/seed.json ] || { echo 'No staged Windows portable release'; exit 0; }
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
python3 - "$temp" <<'PY'
import json,re,sys,pathlib,hashlib
root=pathlib.Path('windows');out=pathlib.Path(sys.argv[1]);m=json.loads((root/'seed.json').read_text())
assert m['schema']==1 and re.fullmatch(r'\d+\.\d+\.\d+',m['versionName']) and re.fullmatch(r'[a-f0-9]{64}',m['sha256'])
assert type(m['bytes']) is int and 1024<m['bytes']<100*1024*1024
parts=m['parts'];assert isinstance(parts,list) and 1<=len(parts)<=24
assert parts==[f'seed-part-{i:03d}' for i in range(len(parts))]
p=out/'TigerSurf-portable.exe';h=hashlib.sha256();size=0
with p.open('wb') as f:
 for n in parts:
  q=root/n;assert q.is_file() and not q.is_symlink()
  b=q.read_bytes();assert 0<len(b)<=12*1024*1024
  h.update(b);f.write(b);size+=len(b)
assert size==m['bytes'] and h.hexdigest()==m['sha256'],'staged EXE digest mismatch'
assert p.open('rb').read(2)==b'MZ','not a PE executable'
old=root/'latest.json'
if old.exists():
 prev=json.loads(old.read_text())
 assert tuple(map(int,m['versionName'].split('.')))>=tuple(map(int,prev['versionName'].split('.'))),'downgrade refused'
 if m['versionName']==prev['versionName']:assert m['sha256']==prev['sha256'],'same-version replacement refused'
print('Verified staged Windows executable SHA-256',m['sha256'])
PY
if command -v 7zz >/dev/null; then seven=7zz; else seven=7z; fi
"$seven" x -o"$temp/unpacked" "$temp/TigerSurf-portable.exe" -y
python3 - "$temp" <<'PY'
import json,hashlib,pathlib,sys
root=pathlib.Path('windows');out=pathlib.Path(sys.argv[1]);m=json.loads((root/'seed.json').read_text())
apps=[p.parent for p in (out/'unpacked').rglob('package.json') if p.parent.name=='app' and p.parent.parent.name=='resources']
assert len(apps)==1,'expected exactly one Electron app'
app=apps[0];pkg=json.loads((app/'package.json').read_text())
assert pkg['name']=='tiger-surf' and pkg['productName']=='Tiger Surf' and pkg['version']==m['versionName'],'wrong launcher identity/version'
assert (app/'main.js').is_file() and (app/'update-store.js').is_file()
g=app/'game';manifest=json.loads((g/'files.json').read_text());assert json.loads((g/'version.json').read_text())['version']==m['versionName']
for f in manifest['files']:
 p=g/f['p'];assert p.resolve().is_relative_to(g.resolve());b=p.read_bytes()
 assert len(b)==f['s'] and len(f['h'])==64 and hashlib.sha256(b).hexdigest()==f['h'],f['p']
print('Verified bundled Electron identity and',len(manifest['files']),'game files')
outm={k:m[k] for k in ['schema','versionName','sha256','bytes']}
outm['exeUrl']='https://github.com/papertigerstudio/tigersurf-download/raw/main/TigerSurf-portable.exe'
(root/'latest.json').write_text(json.dumps(outm,sort_keys=True,indent=2)+'\n')
PY
mv "$temp/TigerSurf-portable.exe" TigerSurf-portable.exe
rm windows/seed.json windows/seed-part-*
echo 'Verified portable EXE ready to publish atomically. It has not been executed.'
