from pathlib import Path
import argparse,hashlib,json,posixpath,re
ROOT=Path(__file__).resolve().parents[1]
REQUIRE=re.compile(r"(?<![\w.])require\((['\"])(\.[^'\"]+)\1\)")
def digest(data):return hashlib.sha256(data).hexdigest()
def generate(meta):
 modules={Path(name).relative_to('luau').with_suffix('').as_posix():ROOT/name for name in meta['modules']}
 body=[meta['bundle_header'],'local modules,cache,loading={},{},{}','local function requireBundled(name)',
  ' if cache[name]~=nil then return cache[name] end',' assert(not loading[name],"Circular module: "..name)',
  ' loading[name]=true;local value=assert(modules[name],"Missing module: "..name)(requireBundled)',
  ' loading[name]=nil;cache[name]=value;return value','end']
 for name,path in sorted(modules.items()):
  def rewrite(match):
   target=posixpath.normpath(posixpath.join(posixpath.dirname(name),match[2]))
   if target not in modules:raise ValueError('Missing local module: '+name+' -> '+target)
   return '__bundleRequire('+json.dumps(target)+')'
  body+=['\n-- Module: '+name,'modules['+json.dumps(name)+']=function(__bundleRequire)',REQUIRE.sub(rewrite,path.read_text(encoding='utf-8')),'end']
 body+=['return {start=requireBundled("sterling_main"),bindings=requireBundled("ui/sterling_bindings")}']
 return ('local hub=(function()\n'+'\n'.join(body)+'\nend)()\nreturn hub.start(hub.bindings())\n').encode('utf-8')
def main():
 parser=argparse.ArgumentParser();parser.add_argument('--check',action='store_true');args=parser.parse_args()
 meta=json.loads((ROOT/'release.json').read_text(encoding='utf-8'));entry=generate(meta)
 manifest={name:digest((ROOT/name).read_bytes()) for name in meta['modules']}
 if args.check:
  assert (ROOT/'remix.lua').read_bytes()==entry,'Bundle differs from source. Run tools/build.py.'
  assert meta['sha256']==digest(entry),'Release digest differs from bundle.'
  assert json.loads((ROOT/'source_manifest.json').read_text())==manifest,'Module manifest differs.'
 else:
  (ROOT/'remix.lua').write_bytes(entry);meta['sha256']=digest(entry)
  (ROOT/'release.json').write_text(json.dumps(meta,ensure_ascii=False,indent=2)+'\n',encoding='utf-8',newline='\n')
  (ROOT/'source_manifest.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf-8',newline='\n')
 print(json.dumps({'version':meta['version'],'modules':len(manifest),'sha256':digest(entry),'check_only':args.check}))
if __name__=='__main__':main()
