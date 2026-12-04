from pathlib import Path
import argparse,json,os,re,shutil,subprocess,sys
ROOT=Path(__file__).resolve().parents[1]
def run(args):
 r=subprocess.run([str(a) for a in args],cwd=ROOT,capture_output=True,text=True,encoding='utf-8',errors='replace',timeout=60)
 if r.returncode:raise RuntimeError(r.stdout+r.stderr)
 return r.stdout+r.stderr
def main():
 parser=argparse.ArgumentParser();parser.add_argument('--luau-bin',default=os.environ.get('LUAU_BIN',''));args=parser.parse_args()
 suffix='.exe' if os.name=='nt' else ''
 compiler=Path(args.luau_bin)/('luau-compile'+suffix) if args.luau_bin else shutil.which('luau-compile')
 runner=Path(args.luau_bin)/('luau'+suffix) if args.luau_bin else shutil.which('luau')
 if not compiler or not runner:raise SystemExit('Set --luau-bin to Luau 0.748 or place both tools on PATH.')
 run([sys.executable,ROOT/'tools/build.py','--check'])
 loader=(ROOT/'loader.lua').read_text(encoding='utf-8')
 fixture=(ROOT/'tools/test_loader_template.txt').read_text(encoding='utf-8')
 test=ROOT/'tools/test_loader.luau';test.write_text(fixture.replace('-- INSERT_ACTUAL_LOADER_HERE',loader),encoding='utf-8',newline='\n')
 sources=sorted(ROOT.glob('luau/**/*.luau'))+[ROOT/'remix.lua',ROOT/'loader.lua',ROOT/'versions/V55.lua',test]
 run([compiler,'--null',*sources])
 log=run([runner,test]);count=int(re.search(r'GITHUB_LOADER_CHECKS\s+(\d+)\s+MISMATCH\s+0',log)[1])
 (ROOT/'validation/loader.log').write_text(log,encoding='utf-8',newline='\n')
 meta=json.loads((ROOT/'release.json').read_text(encoding='utf-8'))
 report={'passed':True,'version':meta['version'],'compiled':[str(p.relative_to(ROOT)).replace('\\','/') for p in sources],
 'compiled_count':len(sources),'loader_checks':count,'mismatches':0,'bundle_matches_source':True,'bundle_sha256':meta['sha256'],
 'historical_checks':meta['historical_luau_checks'],'historical_checks_rerun':False,'live_roblox_execution':False,'public_url_verified':False}
 (ROOT/'validation/github_package.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8',newline='\n')
 print(json.dumps({'passed':True,'compiled':len(sources),'loader_checks':count,'bundle_sha256':meta['sha256']}))
if __name__=='__main__':main()
