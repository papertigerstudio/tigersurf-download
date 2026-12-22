#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
readonly source_manifest='https://papertigerstudio.design/surf/android-version.json'
readonly source_apk='https://papertigerstudio.design/surf/android.apk'
readonly github_apk='https://raw.githubusercontent.com/papertigerstudio/tigersurf-download/main/android/PaperTigerStud.apk'
readonly expected_cert='0a5df54f409b1e97248748085db049d1cb7ef9d288b615f1aca6c977dfc24f29'
readonly expected_package='io.papertigerstudio.tigersurf.offline'
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
seed=0
if [ -f android/seed.json ] && [ -f android/seed-part-0 ] && [ -f android/seed-part-1 ]; then
  # A signed release is staged in bounded Git blobs because the API has a request-size limit.
  # Verify the concatenated APK through the same package/certificate/digest checks below before publishing. Existing version checks apply to staged releases too.
  cp android/seed.json "$temp/source.json"
  parts=(android/seed-part-0 android/seed-part-1)
  for i in 2 3 4 5 6 7; do
    if [ -f "android/seed-part-$i" ]; then parts+=("android/seed-part-$i"); else break; fi
  done
  cat "${parts[@]}" > "$temp/PaperTigerStud.apk"
  seed=1
else
  set +e
  status=$(curl --silent --show-error --location --proto '=https' --proto-redir '=https' --max-time 30 --max-filesize 65536 --output "$temp/source.json" --write-out '%{http_code}' "$source_manifest")
  rc=$?
  set -e
  if [ "$status" = 404 ]; then echo 'Waiting for the current WordPress plugin to expose its signed Android release manifest.'; exit 0; fi
  if [ "$status" != 200 ]; then echo "Source status: $status"; exit 1; fi
  if [ "$rc" != 0 ]; then exit "$rc"; fi
fi
set +e
python3 - "$temp/source.json" "$source_apk" "$expected_package" "$expected_cert" <<'PY'
import json,sys,re,os,hashlib
src,url,pkg,cert=sys.argv[1:]
m=json.load(open(src))
assert m['schema']==1 and m['package']==pkg and m['apkUrl']==url and m['certificateSha256']==cert
assert isinstance(m['versionCode'],int) and m['versionCode']>=110141
assert isinstance(m['versionName'],str) and re.fullmatch(r'\d+\.\d+\.\d+',m['versionName'])
assert isinstance(m['bytes'],int) and 1024<m['bytes']<=50*1024*1024
assert re.fullmatch(r'[0-9a-f]{64}',m['sha256'])
old='android/latest.json'; apk='android/PaperTigerStud.apk'
if os.path.isfile(old):
 o=json.load(open(old))
 if o['versionCode']>m['versionCode']: print('WordPress is older than GitHub; refusing downgrade.');sys.exit(3)
 if o['versionCode']==m['versionCode']:
  assert o['sha256']==m['sha256'],'same version code has different APK digest'
  if os.path.isfile(apk):
   with open(apk,'rb') as f: same=hashlib.file_digest(f,'sha256').hexdigest()==m['sha256']
   if same: print('GitHub already has this verified release.');sys.exit(3)
print(m['versionName'],m['versionCode'])
PY

check=$?
set -e
if [ "$check" = 3 ]; then exit 0; fi
if [ "$check" != 0 ]; then exit "$check"; fi
if [ "$seed" = 0 ]; then curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --max-time 180 --max-filesize 52428800 --output "$temp/PaperTigerStud.apk" "$source_apk"; fi
python3 - "$temp/source.json" "$temp/PaperTigerStud.apk" <<'PY2'
import json,sys,os,hashlib
m=json.load(open(sys.argv[1]));p=sys.argv[2]
assert os.path.getsize(p)==m['bytes'],'APK length mismatch'
with open(p,'rb') as f: assert hashlib.file_digest(f,'sha256').hexdigest()==m['sha256'],'APK hash mismatch'
PY2
sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if [ -z "$sdk" ]; then echo 'Android SDK unavailable'; exit 1; fi
bt=$(find "$sdk/build-tools" -maxdepth 2 -type f -name apksigner -print 2>/dev/null | sort -V | tail -1)
if [ -z "$bt" ]; then sdkmanager 'build-tools;35.0.0'; bt="$sdk/build-tools/35.0.0/apksigner"; fi
"$bt" verify --verbose --print-certs "$temp/PaperTigerStud.apk" > "$temp/signature.txt"
cat "$temp/signature.txt"
# Independent signer check from the signed JAR certificate using Android/JDK tools.
keytool -printcert -jarfile "$temp/PaperTigerStud.apk" > "$temp/jarcert.txt"
python3 - "$temp/jarcert.txt" "$expected_cert" <<'PYSIG'
import re,sys
s=open(sys.argv[1],encoding='utf-8-sig').read()
signers=re.findall(r'^\s*SHA256:\s*([0-9A-Fa-f:]{64,95})\s*$',s,re.M)
digests=[v.replace(':','').lower() for v in signers]
print('Verified JAR certificate digest(s):',digests)
assert digests==[sys.argv[2]],'Signing certificate mismatch or unexpected signer count'
PYSIG
"$(dirname "$bt")/aapt2" dump badging "$temp/PaperTigerStud.apk" > "$temp/badging.txt"
python3 - "$temp/source.json" "$temp/badging.txt" "$github_apk" "$temp/latest.json" <<'PY3'
import json,sys,re
m=json.load(open(sys.argv[1]))
s=open(sys.argv[2]).read().splitlines()[0]
match=re.search(r"package: name='([^']+)' versionCode='(\d+)' versionName='([^']+)'",s)
assert match and match[1]==m['package'] and int(match[2])==m['versionCode'] and match[3]==m['versionName'],'APK package/version mismatch'
m['apkUrl']=sys.argv[3]
with open(sys.argv[4],'w') as f:json.dump(m,f,indent=2,sort_keys=True);f.write('\n')
PY3
mkdir -p android
mv "$temp/PaperTigerStud.apk" android/PaperTigerStud.apk
mv "$temp/latest.json" android/latest.json
if [ "$seed" = 1 ]; then rm -f android/seed.json android/seed-part-{0,1,2,3,4,5,6,7}; fi
echo 'Verified release ready to publish atomically.' 
