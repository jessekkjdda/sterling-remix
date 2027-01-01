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
 sources=sorted(ROOT.glob('luau/**/*.luau'))+[ROOT/'remix.lua',ROOT/'loader.lua']+sorted(ROOT.glob('versions/*.lua'))+sorted(ROOT.glob('tests/**/*.luau'))+[test]
 run([compiler,'--null',*sources])
 log=run([runner,test]);count=int(re.search(r'GITHUB_LOADER_CHECKS\s+(\d+)\s+MISMATCH\s+0',log)[1])
 (ROOT/'validation/loader.log').write_text(log,encoding='utf-8',newline='\n')
 meta=json.loads((ROOT/'release.json').read_text(encoding='utf-8'))
 suites=[]
 for name,marker in [('test_corner_native_v91','CORNER_NATIVE_V91_CHECKS'),('test_back_targets_v90','BACK_TARGETS_V90_CHECKS'),('test_corner_alignment_v89','CORNER_ALIGNMENT_V89_CHECKS'),('test_visual_search_v88','VISUAL_SEARCH_V88_CHECKS'),('test_ui_spacing_v88','UI_SPACING_V88_CHECKS'),('test_menu_launcher_v88','MENU_LAUNCHER_V88_CHECKS'),('test_ball_hitbox_v87','BALL_HITBOX_V87_CHECKS'),('test_akari_dash_v87','AKARI_DASH_V87_CHECKS'),('test_floating_action_v87','FLOATING_ACTION_V87_CHECKS'),('test_native_tilt_v86','NATIVE_TILT_V86_CHECKS'),('test_sharp_body_frame_v85','SHARP_BODY_FRAME_V85_CHECKS'),('test_tsh_minimum_v83','TSH_MINIMUM_V83_CHECKS'),('test_sharp_ui_v83','SHARP_UI_V83_CHECKS'),('test_receive_range_v82','RECEIVE_RANGE_V82_CHECKS'),('test_receive_range_ui_v82','RECEIVE_RANGE_UI_V82_CHECKS'),('test_pointer_drag_v81','POINTER_DRAG_V81_CHECKS'),('test_mouse_ui_v81','MOUSE_UI_V81_CHECKS'),('test_range_ui_v81','RANGE_UI_V81_CHECKS'),('test_score_catalog_v80','SCORE_CATALOG_V80_CHECKS'),('test_scoreeffect_ui_v80','SCOREEFFECT_UI_V80_CHECKS'),('test_spin_lucky_v76','SPIN_LUCKY_V76_CHECKS'),('test_spin_timeout_v75','SPIN_TIMEOUT_V75_CHECKS'),('test_spin_touch_ui_v75','SPIN_TOUCH_UI_V75_CHECKS'),('test_receive_high_v74','RECEIVE_HIGH_V74_CHECKS'),('test_spin_resume_v73','SPIN_RESUME_V73_CHECKS'),('test_spin_resume_ui_v73','SPIN_RESUME_UI_V73_CHECKS'),('test_data_layout_v72','DATA_LAYOUT_V72_CHECKS'),('test_scoreeffect_v71','SCOREEFFECT_V71_CHECKS'),('test_scoreeffect_ui_v71','SCOREEFFECT_UI_V71_CHECKS'),('test_receive_heartbeat_v70','RECEIVE_HEARTBEAT_V70_CHECKS'),('test_receive_adaptive_v69','RECEIVE_ADAPTIVE_V69_CHECKS'),('test_receive_broadphase_v69','RECEIVE_BROADPHASE_V69_CHECKS'),('test_performance_v69','PERFORMANCE_V69_CHECKS'),('test_receive_ui_v69','RECEIVE_UI_V69_CHECKS'),('test_auto_spin_v68','AUTO_SPIN_V68_CHECKS'),('test_style_catalog_v68','STYLE_CATALOG_V68_CHECKS'),('test_spin_queue_v68','SPIN_QUEUE_V68_CHECKS'),('test_spin_ui_v68','SPIN_UI_V68_CHECKS'),('test_data_rollback_v68','DATA_ROLLBACK_V68_CHECKS'),('test_receive_turn_v67','RECEIVE_TURN_V67_CHECKS'),('test_receive_modes_v67','RECEIVE_MODES_V67_CHECKS'),('test_receive_ui_v67','RECEIVE_UI_V67_CHECKS'),('test_tsh_visual_v64','TSH_VISUAL_V64_CHECKS'),('test_original_shift_v66','ORIGINAL_SHIFT_V66_CHECKS'),('test_shift_indicator_v66','SHIFT_INDICATOR_V66_CHECKS'),('test_autoreceive_v60','AUTORECEIVE_V60_CHECKS'),('test_receive_motion_v60','RECEIVE_MOTION_V60_CHECKS'),('test_receive_geometry_v57','RECEIVE_GEOMETRY_V57_CHECKS'),('test_receive_power_ui_v60','RECEIVE_POWER_UI_V60_CHECKS'),('test_ui_clicks_v57','WINDS_CLICKS_V57_CHECKS'),('test_tsh_loss_v59','TSH_LOSS_V59_CHECKS')]:
  output=run([runner,ROOT/'tests'/(name+'.luau')])
  checked=int(re.search(marker+r'\s+(\d+)\s+MISMATCH\s+0',output)[1])
  suites.append({'name':name,'checks':checked,'mismatches':0})
  (ROOT/'validation'/(name+'.log')).write_text(output,encoding='utf-8',newline='\n')
 report={'passed':True,'version':meta['version'],'compiled':[str(p.relative_to(ROOT)).replace('\\','/') for p in sources],
 'compiled_count':len(sources),'loader_checks':count,'feature_suites':suites,'feature_checks':sum(item['checks'] for item in suites),'mismatches':0,'bundle_matches_source':True,'bundle_sha256':meta['sha256'],
 'retired_feature_suites':[{'name':name,'reason':'Old automatic Sharp movement/empirical firing integration replaced in V91; historical file retained, not rerun as a current contract.'}for name in ['test_sharp_accuracy_v89', 'test_sharp_control_v84', 'test_sharp_math_v83', 'test_sharp_send_v83']],
 'historical_checks':meta['historical_luau_checks'],'historical_checks_rerun':False,'live_roblox_execution':False,'public_url_verified':False}
 (ROOT/'validation/github_package.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8',newline='\n')
 print(json.dumps({'passed':True,'compiled':len(sources),'loader_checks':count,'feature_checks':sum(item['checks'] for item in suites),'bundle_sha256':meta['sha256']}))
if __name__=='__main__':main()
