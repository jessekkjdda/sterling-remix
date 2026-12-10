local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local fixture=require('./support/native_shift_fixture_v65')
local function near(a,b) return (a-b).Magnitude<1e-6 end
do
 local f=fixture();local r=f.runtime
 local getter,evaluate=f.controller.Enabled,f.physics._evaluateJumpVelocity
 local cameraGetter=f.cameras.activeMouseLockController.GetMouseLockOffset
 check(not f.ctx.ui.toggles.autoshiftlock.Value,'auto defaults off')
 check(f.ctx.ui.options.autoshiftlockkey.Value=='V','existing toggle bind stays V')
 f.enable();local time,pending,frame=f.time,#f.pending,f.root.CFrame
 local result=table.pack(f.enter('tag',nil,17))
 check(result.n==5 and result[1]=='native' and result[2]==nil and result[3]=='tag' and result[5]==17,'native entry tuple is retained')
 check(f.locked and f.nativeEntries[#f.nativeEntries].locked,'native lock is active before jump entry')
 check(f.time==time and #f.pending==pending,'entry adds no scheduled wait')
 check(f.root.CFrame==frame,'auto does not explicitly turn root')
 check(f.humanoid.CameraOffset.X==1.75 and f.cameraLockOffset.X==1.75,'normal native shoulder camera is preserved')
 check(f.controller.Enabled==getter and f.physics._evaluateJumpVelocity==evaluate,'native getter and evaluator are never wrapped')
 check(f.cameras.activeMouseLockController.GetMouseLockOffset==cameraGetter,'camera getter is never wrapped')
 f.descend();f.step();f.exit();f.disable()
 check(not f.locked and f.humanoid.CameraOffset.X==0,'automatic release uses normal native off')
 check(f.validation.enterJumpState==f.original and f.validation.exitJumpState==f.originalExit and f.jump._step==f.originalStep,'disable restores owned entry/exit/step')
 check(f.controller.Enabled==getter and f.physics._evaluateJumpVelocity==evaluate,'cleanup leaves native getter/evaluator identities intact')
 f.ctx.maid:Clean()
end
for _,fps in {30,60,144,240} do for _,strafe in {false,true} do for _,turn in {0,math.pi/2,-math.pi/2} do
 local f=fixture();local r=f.runtime;f.enable();f.enter()
 local jump=f.current;jump.State.IsStrafe=strafe
 f.root.CFrame=r.CFrame.Angles(0,.3+turn,0)
 local input=jump.State.MoveDirection;local before=f.physics._evaluateJumpVelocity(jump)
 local camera=f.ctx.S.Workspace.CurrentCamera.CFrame
 local frame=f.root.CFrame;local lead=math.clamp(1/fps,1/240,1/30)
 local travel=30*lead+.5*f.ctx.S.Workspace.Gravity*lead*lead
 f.descend(3.1+travel*1.05);f.evaluateDuringStep=true
 f.step(1/fps);check(f.locked,'ground beyond one-frame lead keeps lock')
 before=f.physics._evaluateJumpVelocity(jump)
 f.groundDistance=3.1+travel*.5;local calls=f.setCalls
 local result=table.pack(f.step(1/fps,'tag'))
 check(not f.locked and f.controller.Enabled()==false,'real lock is off during last airborne frame')
 check(f.setCalls==calls+1 and f.humanoid.FloorMaterial==r.Enum.Material.Air,'one native off precedes foot contact')
 check(result.n==4 and result[1]=='step' and result[2]==nil and result[4]=='tag','native step tuple survives release')
 check(f.casts[#f.casts].params==f.collisions.RaycastParams,'release probe preserves native ray filters')
 check(math.abs(-f.casts[#f.casts].direction.Y-(3.1+travel))<1e-8,'release uses one-frame descent distance')
 check(f.casts[#f.casts].size.Y==0,'release probe uses native footprint')
 check(near(f.root.AssemblyLinearVelocity,r.Vector3.new(before.X,-30,before.Z)),'native motion remains continuous across release')
 check(f.evaluatedEnabled==false,'remaining native physics sees genuine unlocked state')
 check(f.root.CFrame==frame and f.ctx.S.Workspace.CurrentCamera.CFrame==camera,'transition does not explicitly rotate body or camera')
 if strafe then
  check(jump.State.IsStrafe==false,'released strafe becomes world movement')
  check(not f.humanoid.AutoRotate,'brief owned strafe tail protects heading')
 else
  check(jump.State.MoveDirection==input and f.ctx.rotation==nil,'normal movement uses no rebase or rotation claim')
 end
 calls=f.setCalls;f.step(1/fps);f.exit()
 check(f.setCalls==calls,'release is never repeated')
 check(f.humanoid.AutoRotate,'native exit clears temporary heading ownership')
 f.disable();f.ctx.maid:Clean()
end end end
for _,manual in {false,true} do
 local f=fixture();f.enable();f.enter();f.controller:Set(manual)
 local calls=f.setCalls;f.descend();f.step();f.exit();f.disable()
 check(f.locked==manual and f.setCalls==calls,'manual selection ends auto ownership')
 f.ctx.maid:Clean()
end
do
 local f=fixture();f.controller:Set(true);f.enable();f.enter()
 local calls=f.setCalls;f.descend();f.step();f.exit();f.disable()
 check(f.locked and f.setCalls==calls,'already-on manual lock remains on like V61')
 f.ctx.maid:Clean()
end
do
 local f=fixture();local r=f.runtime;f.enable();f.enter();f.descend()
 f.humanoid.FloorMaterial=r.Enum.Material.Ground;f.step();check(f.locked and #f.casts==0,'grounded animation does not trigger airborne release')
 f.humanoid.FloorMaterial=r.Enum.Material.Air;f.root.AssemblyLinearVelocity=r.Vector3.new(0,30,0);f.step();check(f.locked and #f.casts==0,'ascent never releases')
 f.descend();f.normal=r.Vector3.new(1,0,0);f.step();check(f.locked,'wall is not treated as landing ground')
 f.normal=r.Vector3.new(0,1,0);f.castError=true;local count=f.stepCount;f.step();check(f.locked and f.stepCount==count+1,'probe error still runs original physics')
 f.castError=false;f.setError=true;f.step();check(f.locked,'failed native off remains recoverable')
 f.setError=false;f.step();check(not f.locked,'next frame retries failed release')
 f.ctx.maid:Clean()
end
do
 local f=fixture();f.enable();f.setError=true;f.enter()
 check(not f.locked and #f.nativeEntries==1,'failed activation never blocks original jump')
 f.setError=false;f.enter();f.descend();f.step();check(not f.locked,'later jump recovers after activation error')
 f.ctx.maid:Clean()
end
for _,kind in {'manual','redirect','disable','remove','exit'} do
 local f=fixture();local r=f.runtime;f.enable();f.enter();f.current.State.IsStrafe=true
 f.descend();f.evaluateDuringStep=true;f.step();check(not f.humanoid.AutoRotate,'test enters protected tail')
 if kind=='manual' then f.controller:Set(false)
 elseif kind=='redirect' then f.current.Properties.IsRedirect=true;f.step()
 elseif kind=='disable' then f.disable()
 elseif kind=='remove' then f.ctx.LP.CharacterRemoving:Fire(f.character)
 else f.exit() end
 check(f.humanoid.AutoRotate,'tail releases on '..kind)
 f.ctx.maid:Clean()
end
do
 local f=fixture();f.enable();local enter,step,exit,set=f.validation.enterJumpState,f.jump._step,f.validation.exitJumpState,f.controller.Set
 local laterEnter=function(...) return enter(...) end;local laterStep=function(...) return step(...) end
 local laterExit=function(...) return exit(...) end;local laterSet=function(...) return set(...) end
 f.validation.enterJumpState=laterEnter;f.jump._step=laterStep;f.validation.exitJumpState=laterExit;f.controller.Set=laterSet
 f.enter();f.disable()
 check(not f.locked,'unload releases unfinished automatic jump')
 check(f.validation.enterJumpState==laterEnter and f.jump._step==laterStep and f.validation.exitJumpState==laterExit and f.controller.Set==laterSet,'cleanup preserves wrappers installed later')
 f.controller:Set(true);f.enter();f.step();f.exit();check(f.locked,'retained dead wrappers never take manual state')
 f.ctx.maid:Clean()
end
print('NATIVE_SHIFT_V65_CHECKS',checks,'MISMATCH',0)
