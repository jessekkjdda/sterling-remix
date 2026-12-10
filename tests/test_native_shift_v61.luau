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
 check(f.humanoid.CameraOffset.X==1.75,'normal native lock camera offset is used')
 f.humanoid.Jump=false;f.humanoid:GetPropertyChangedSignal('Jump'):Fire()
 f.humanoid.StateChanged:Fire(f.runtime.Enum.HumanoidStateType.Freefall,f.runtime.Enum.HumanoidStateType.Landed)
 ctx.S.RunService.Heartbeat:Fire(1/60)
 check(f.locked and f.setCalls==1,'landing keeps normal Shift Lock active')
 f.enter();check(f.setCalls==1,'an already active native lock is never toggled off or rewritten')
 f.controller:Set(false);local manual=f.setCalls
 ctx.S.RunService.Heartbeat:Fire(1/60);check(not f.locked and f.setCalls==manual,'manual off remains off between jumps')
 f.enter();check(f.locked and f.setCalls==manual+1,'next jump can activate it again')
 f.disable();check(f.validation.enterJumpState==f.original,'disable restores original entry')
 check(f.locked,'disable stops automation without turning native lock off')
 f.controller:Set(false);f.enter();check(not f.locked,'disabled automation respects a later manual off')
 f.enable();ctx.maid:Clean();f.enter();check(not f.locked and f.validation.enterJumpState==f.original,'unload removes automation')
end
for _,kind in {'missing_controller','missing_mouse','missing_cameras','missing_camera_lock','missing_validation','invalid_enabled'} do
 local f=fixture();local originalController=f.controller
 if kind=='missing_controller' then f.controllers.MouseLockController=nil
 elseif kind=='missing_mouse' then f.controller.MouseLock=nil
 elseif kind=='missing_cameras' then f.mouse.GetCameras=function() return nil end
 elseif kind=='missing_camera_lock' then f.cameras.activeMouseLockController=nil
 elseif kind=='missing_validation' then f.module.Parent=nil
 elseif kind=='invalid_enabled' then f.controller.Enabled=function() return 'unready' end end
 f.enable();f.enter();check(f.setCalls==0 and f.validation.enterJumpState==f.original,'unready native path leaves jump intact: '..kind)
 f.controllers.MouseLockController=originalController;f.controller.MouseLock=f.mouse
 f.mouse.GetCameras=function() return f.cameras end;f.cameras.activeMouseLockController={}
 if kind=='missing_validation' then
  local parent=f.ctx.S.ReplicatedFirst.Controllers.GameController.Actions.Move.Jump;f.module.Parent=parent
 end
 f.controller.Enabled=function() return f.locked end
 f.time+=1.1;f.ctx.S.RunService.Heartbeat:Fire(1/60);f.drain();f.enter()
 check(f.locked,'readiness retries outside jump path: '..kind)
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
 check(f.setCalls==0 and f.locked,'existing manual on state is preserved throughout')
 f.ctx.maid:Clean()
end
print('NATIVE_SHIFT_V61_CHECKS',checks,'MISMATCH',0)
