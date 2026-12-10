local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local fixture=require('./support/native_shift_fixture')
do
 local f=fixture();local ctx=f.ctx
 check(not ctx.ui.toggles.autoshiftlock.Value,'automation defaults off')
 check(ctx.ui.options.autoshiftlockkey.Value=='V','existing V bind is preserved')
 f.enter();check(f.setCalls==0 and not f.locked,'disabled entry leaves native lock alone')
 f.enable();check(f.validation.enterJumpState~=f.original,'native entry is prepared')
 check(f.setCalls==0 and not f.locked,'enabling automation does not lock on the ground')
 local before,pending,frame=f.time,#f.pending,f.root.CFrame
 local result=table.pack(f.enter('marker',nil,17))
 check(f.locked and f.setCalls==1,'jump directly activates native lock')
 check(f.nativeEntries[#f.nativeEntries].locked,'lock is active before original jump entry')
 check(f.time==before and #f.pending==pending,'jump adds no wait, defer or scheduled task')
 check(result.n==5 and result[1]=='native' and result[2]==nil and result[3]=='marker' and result[4]==nil and result[5]==17,'native arguments and return tuple are intact')
 check(f.root.CFrame==frame and f.humanoid.AutoRotate==true and ctx.rotation==nil,'automation leaves orientation and AutoRotate to native code')
 check(f.humanoid.CameraOffset.X==0 and f.cameraLockOffset.X==0,'automatic native lock is centered at both camera layers')
 f.humanoid.Jump=false;f.humanoid:GetPropertyChangedSignal('Jump'):Fire()
 f.humanoid.StateChanged:Fire(f.runtime.Enum.HumanoidStateType.Freefall,f.runtime.Enum.HumanoidStateType.Landed)
 ctx.S.RunService.Heartbeat:Fire(1/60)
 check(f.locked and f.setCalls==1,'unrelated jump property signals do not force a release')
 f.enter();check(f.setCalls==1,'an already active native lock is never toggled off or rewritten')
 f.controller:Set(false);local manual=f.setCalls
 ctx.S.RunService.Heartbeat:Fire(1/60);check(not f.locked and f.setCalls==manual,'manual off remains off between jumps')
 f.enter();check(f.locked and f.setCalls==manual+1,'next jump can activate it again')
 f.disable();check(f.validation.enterJumpState==f.original,'disable restores original entry')
 check(not f.locked,'disable releases the automatic lock for an unfinished jump')
 f.controller:Set(false);f.enter();check(not f.locked,'disabled automation respects a later manual off')
 f.enable();ctx.maid:Clean();f.enter();check(not f.locked and f.validation.enterJumpState==f.original,'unload removes automation')
end
for _,kind in {'missing_controller','missing_mouse','missing_cameras','missing_camera_lock','missing_validation','invalid_enabled'} do
 local f=fixture();local originalController=f.controller;local originalCameraLock=f.cameras.activeMouseLockController
 if kind=='missing_controller' then f.controllers.MouseLockController=nil
 elseif kind=='missing_mouse' then f.controller.MouseLock=nil
 elseif kind=='missing_cameras' then f.mouse.GetCameras=function() return nil end
 elseif kind=='missing_camera_lock' then f.cameras.activeMouseLockController=nil
 elseif kind=='missing_validation' then f.module.Parent=nil
 elseif kind=='invalid_enabled' then f.controller.Enabled=function() return 'unready' end end
 f.enable();f.enter();check(f.setCalls==0 and f.validation.enterJumpState==f.original,'unready native path leaves jump intact: '..kind)
 f.controllers.MouseLockController=originalController;f.controller.MouseLock=f.mouse
 f.mouse.GetCameras=function() return f.cameras end;f.cameras.activeMouseLockController=originalCameraLock
 if kind=='missing_validation' then
  local parent=f.ctx.S.ReplicatedFirst.Controllers.GameController.Actions.Move.Jump;f.module.Parent=parent
 end
 f.controller.Enabled=function() return f.locked end
 f.time+=1.1;f.ctx.S.RunService.Heartbeat:Fire(1/60);f.drain();f.enter()
 check(f.locked,'readiness retries outside jump path: '..kind)
 f.ctx.maid:Clean()
end

for _,fps in {30,60,144,240} do for _,gravity in {0,196.2} do for _,speed in {30,60} do
 local f=fixture();local r=f.runtime;f.ctx.S.Workspace.Gravity=gravity;f.enable();f.enter()
 f.humanoid.FloorMaterial=r.Enum.Material.Air;f.root.AssemblyLinearVelocity=r.Vector3.new(0,-speed,0)
 local lead=math.clamp(2/fps,1/120,1/15);local travel=speed*lead+.5*gravity*lead*lead
 f.groundDistance=3.1+travel*.5
 local before,pending=f.time,#f.pending
 local result=table.pack(f.step(1/fps,'marker'))
 check(not f.locked and f.humanoid.FloorMaterial==r.Enum.Material.Air,'releases while still airborne '..fps)
 check(f.groundDistance>3.1 and not f.current.State.HasLanded,'releases before original landing sweep can detect ground '..fps)
 check(f.current.State.HasLifted==false,'does not depend on a missed initial native ground sweep')
 check(#f.casts==1 and f.casts[1].params==f.collisions.RaycastParams,'predictive probe uses native filters')
 check(f.casts[1].size.X==2 and f.casts[1].size.Y==0 and f.casts[1].size.Z==1,'probe uses native foot footprint')
 check(math.abs(-f.casts[1].direction.Y-(3.1+travel))<1e-8,'probe accounts for descent, gravity and frame time')
 check(f.time==before and #f.pending==pending,'release adds no scheduled wait')
 check(result.n==4 and result[1]=='step' and result[2]==nil and result[3]==1/fps and result[4]=='marker','native step return values preserved')
 local count=f.setCalls;f.step(1/fps);f.exit()
 check(f.setCalls==count and #f.casts==1,'released jump cannot toggle repeatedly or again on exit')
 f.ctx.maid:Clean()
end end end
do
 local f=fixture();local r=f.runtime;f.enable();f.enter();f.groundDistance=3.2
 f.root.AssemblyLinearVelocity=r.Vector3.new(0,30,0);f.step();check(f.locked and #f.casts==0,'near ground during ascent stays on')
 f.root.AssemblyLinearVelocity=r.Vector3.zero;f.step();check(f.locked and #f.casts==0,'apex stays on')
 f.root.AssemblyLinearVelocity=r.Vector3.new(0,-30,0);f.groundDistance=30;f.step();check(f.locked,'far ground during descent stays on')
 f.groundDistance=3.5;f.normal=r.Vector3.new(1,0,0);f.step();check(f.locked,'wall hit is not treated as ground')
 f.normal=r.Vector3.new(0,1,0);f.step();check(not f.locked,'walkable ground approach releases lock')
 f.ctx.maid:Clean()
end
for _,manual in {false,true} do
 local f=fixture();local r=f.runtime;f.enable();f.enter();f.controller:Set(manual)
 local calls=f.setCalls;f.root.AssemblyLinearVelocity=r.Vector3.new(0,-30,0);f.groundDistance=3.2;f.step();f.exit();f.disable()
 check(f.locked==manual and f.setCalls==calls,'manual/native change takes ownership from automatic jump')
 check(#f.casts==0,'manual override is not polled or overwritten')
 f.ctx.maid:Clean()
end
do
 local f=fixture();f.enable();f.enter();local result=table.pack(f.exit('marker'))
 check(not f.locked,'native exit is a fallback release for cancelled or exhausted jumps')
 check(result.n==3 and result[1]=='exit' and result[2]==nil and result[3]=='marker','original native exit tuple preserved')
 check(f.humanoid.AutoRotate==true,'automation never writes AutoRotate during release')
 f.ctx.maid:Clean()
 check(f.jump._step==f.originalStep and f.validation.exitJumpState==f.originalExit,'cleanup restores step and exit')
end
do
 local f=fixture();local r=f.runtime;f.enable();f.enter();local old=f.current;f.enter();local newest=f.current
 f.validation.exitJumpState(old);check(f.locked,'stale old exit cannot release newer jump')
 f.ctx.LP.Character=f.makeCharacter('Respawn');local calls=f.setCalls
 f.root.AssemblyLinearVelocity=r.Vector3.new(0,-30,0);f.groundDistance=3.2;f.jump._step(newest,1/60)
 check(f.setCalls==calls,'stale jump does not toggle lock on another character')
 f.ctx.maid:Clean()
end
do
 local f=fixture();f.enable();f.enter();f.ctx.LP.CharacterRemoving:Fire(f.character)
 check(not f.locked,'character removal releases the owned native state while actor is still valid')
 f.ctx.maid:Clean()
end
do
 local f=fixture();local r=f.runtime;f.enable();f.enter();f.root.AssemblyLinearVelocity=r.Vector3.new(0,-30,0);f.groundDistance=3.2
 f.castError=true;f.step();check(f.locked and f.stepCount==1,'probe error never prevents original native physics')
 f.castError=false;f.setError=true;f.step();check(f.locked,'failed native release remains recoverable')
 f.setError=false;f.step();check(not f.locked,'next descent sample retries failed native release')
 f.ctx.maid:Clean()
end
do
 local f=fixture();f.enable();local step,exit,set=f.jump._step,f.validation.exitJumpState,f.controller.Set
 local laterStep=function(...) return step(...) end;local laterExit=function(...) return exit(...) end;local laterSet=function(...) return set(...) end
 f.jump._step=laterStep;f.validation.exitJumpState=laterExit;f.controller.Set=laterSet
 f.enter();f.disable()
 check(not f.locked and f.jump._step==laterStep and f.validation.exitJumpState==laterExit and f.controller.Set==laterSet,'cleanup releases ownership and preserves all later wrappers')
 f.controller:Set(true);f.step();f.exit();check(f.locked,'retained dead wrappers leave manual state intact')
 f.ctx.maid:Clean()
end
for _,kind in {'old_character','wrong_player','dead_humanoid','missing_root','removed_humanoid'} do
 local f=fixture();f.enable();local jump=f.context()
 if kind=='old_character' then f.ctx.LP.Character=f.makeCharacter('Respawn')
 elseif kind=='wrong_player' then jump.Client.Player={}
 elseif kind=='dead_humanoid' then f.humanoid.Health=0
 elseif kind=='missing_root' then jump.Client.Root=nil
 elseif kind=='removed_humanoid' then f.humanoid.Parent=nil end
 f.validation.enterJumpState(jump)
 check(f.setCalls==0 and #f.nativeEntries==1,'foreign/stale input delegates unchanged: '..kind)
 f.ctx.maid:Clean()
end
do
 local f=fixture();f.enable();local old=f.context()
 f.character,f.root,f.humanoid=f.makeCharacter('Respawn');f.ctx.LP.Character=f.character
 f.validation.enterJumpState(old);check(f.setCalls==0,'previous character cannot activate lock')
 f.enter();check(f.locked and f.setCalls==1,'new character activates on its own jump')
 f.ctx.maid:Clean()
end
do
 local f=fixture();f.ctx.ui.toggles.autoshiftlock:fire(true);f.disable();f.drain()
 check(f.validation.enterJumpState==f.original and f.setCalls==0,'queued setup cannot revive a disabled feature')
 f.ctx.ui.toggles.autoshiftlock:fire(true);f.disable();f.enable();f.drain()
 f.enter();check(f.setCalls==1,'old setup cannot replace newer generation')
 f.ctx.maid:Clean()
end
do
 local f=fixture();f.enable();f.setError=true
 local a=f.enter('ok');check(a=='native' and #f.nativeEntries==1 and not f.locked,'native lock error does not cancel or delay original jump')
 f.setError=false;f.enter();check(f.locked,'next jump recovers after native lock error')
 f.ctx.maid:Clean()
end
do
 local f=fixture();f.enable();local wrapped=f.validation.enterJumpState
 local later=function(...) return wrapped(...) end;f.validation.enterJumpState=later;f.disable()
 check(f.validation.enterJumpState==later,'cleanup preserves a later third-party wrapper')
 f.enter();check(f.setCalls==0 and #f.nativeEntries==1,'retained dead wrapper delegates original only')
 f.enable();f.enter();check(f.setCalls==1,'re-enable through retained wrapper activates once')
 f.disable();check(f.validation.enterJumpState==later,'re-enable cleanup returns to later wrapper')
 f.ctx.maid:Clean()
end
do
 local f=fixture();f.locked=true;f.enable();f.enter();f.disable()
 check(f.setCalls==1 and not f.locked,'each accepted automatic jump now owns a release window even if lock started on')
 f.ctx.maid:Clean()
end
do
 local f=fixture();f.enable();f.enter();f.humanoid.Health=0;f.step()
 check(not f.locked,'dead current character can release automatic lock without affecting another actor')
 f.ctx.maid:Clean()
end
do
 local f=fixture();local r=f.runtime;local enabled=f.controller.Enabled;f.enable();f.enter()
 f.current.State.IsStrafe=true;f.humanoid.AutoRotate=true;f.evaluateDuringStep=true
 f.root.AssemblyLinearVelocity=r.Vector3.new(0,-30,0);f.groundDistance=3.2;f.step()
 check(not f.locked and f.controller.Enabled()==false,'real native lock is off after pre-landing release')
 check(f.evaluatedEnabled==true,'original airborne calculation retains its pre-release input basis')
 check(f.humanoid.AutoRotate==false,'brief release tail protects heading from free-movement rotation')
 f.step();check(f.evaluatedEnabled and not f.humanoid.AutoRotate,'native redirection update cannot undo owned tail heading protection')
 local other=f.context();f.physics._evaluateJumpVelocity(other)
 check(f.evaluatedEnabled==false,'other jump contexts observe actual native lock state')
 f.evaluateError=true;local ok=pcall(f.physics._evaluateJumpVelocity,f.current)
 check(not ok and f.controller.Enabled()==false,'native error restores getter scope before propagating')
 f.evaluateError=false;f.exit()
 check(f.humanoid.AutoRotate==true,'native exit releases temporary heading ownership')
 f.physics._evaluateJumpVelocity(f.current);check(not f.evaluatedEnabled,'finished jump cannot retain scoped airborne input')
 f.ctx.maid:Clean()
 check(f.controller.Enabled==enabled and f.physics._evaluateJumpVelocity==f.originalEvaluate,'cleanup restores original getter and evaluator')
end
do
 local f=fixture();local r=f.runtime;f.enable();f.enter();f.current.State.IsStrafe=true
 f.humanoid.AutoRotate=true;f.evaluateDuringStep=true;f.root.AssemblyLinearVelocity=r.Vector3.new(0,-30,0);f.groundDistance=3.2;f.step()
 f.controller:Set(false);f.physics._evaluateJumpVelocity(f.current)
 check(not f.evaluatedEnabled and f.humanoid.AutoRotate,'manual input ends tail input and heading ownership')
 f.ctx.maid:Clean()
end
do
 local f=fixture();local r=f.runtime;f.enable();f.enter();f.current.State.IsStrafe=true
 f.humanoid.AutoRotate=true;f.root.AssemblyLinearVelocity=r.Vector3.new(0,-30,0);f.groundDistance=3.2;f.step()
 local old=f.current;f.enter();check(f.locked and f.humanoid.AutoRotate,'new jump releases the old tail and activates native lock')
 f.physics._evaluateJumpVelocity(old);check(f.evaluatedEnabled,'stale context sees actual new lock without retaining an old scope')
 f.ctx.maid:Clean()
end
do
 local f=fixture();local r=f.runtime;f.enable();local enabled,evaluate=f.controller.Enabled,f.physics._evaluateJumpVelocity
 local laterEnabled=function(...) return enabled(...) end;local laterEvaluate=function(...) return evaluate(...) end
 f.controller.Enabled=laterEnabled;f.physics._evaluateJumpVelocity=laterEvaluate
 f.enter();f.current.State.IsStrafe=true;f.humanoid.AutoRotate=true;f.evaluateDuringStep=true
 f.root.AssemblyLinearVelocity=r.Vector3.new(0,-30,0);f.groundDistance=3.2;f.step();f.disable()
 check(f.controller.Enabled==laterEnabled and f.physics._evaluateJumpVelocity==laterEvaluate,'cleanup preserves later input/evaluator wrappers')
 f.controller:Set(true);f.physics._evaluateJumpVelocity(f.current)
 check(f.evaluatedEnabled and f.humanoid.AutoRotate,'retained dead wrappers use actual manual state without heading ownership')
 f.enable();f.enter();f.current.State.IsStrafe=true;f.humanoid.AutoRotate=true;f.step()
 check(not f.controller.Enabled() and f.evaluatedEnabled,'re-enable through retained wrappers keeps own evaluation scope isolated')
 f.disable();f.physics._evaluateJumpVelocity(f.current)
 check(not f.evaluatedEnabled and f.controller.Enabled==laterEnabled,'second cleanup returns to later wrapper without stale input')
 f.ctx.maid:Clean()
end
print('NATIVE_SHIFT_V63_CHECKS',checks,'MISMATCH',0)
