local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local fixture=require('./support/native_shift_fixture')
local createView=require('../luau/features/shift_view')
local function near(a,b) return (a-b).Magnitude<1e-6 end
for _,raw in {0,1.75} do for _,initial in {0,1.75} do
 local f=fixture();local r=f.runtime;local view=createView(r)(f.ctx)
 f.nativeViewOffset=r.Vector3.new(raw,.3,.4);f.humanoid.CameraOffset=r.Vector3.new(initial,.2,-.1)
 local previous=f.humanoid.CameraOffset;local getter=f.cameras.activeMouseLockController.GetMouseLockOffset
 local cameraFrame=f.ctx.S.Workspace.CurrentCamera.CFrame
 check(view.begin(f.context(),f.cameras),'camera layer begins')
 check(near(f.humanoid.CameraOffset,r.Vector3.new(0,.2,-.1)),'humanoid lateral offset is centered while other axes survive')
 check(near(f.cameraLockOffset,r.Vector3.new(0,.3,.4)),'PlayerModule lateral offset is centered while other axes survive')
 check(f.ctx.S.Workspace.CurrentCamera.CFrame==cameraFrame,'camera orientation and transform are not rewritten')
 -- Native Set(true) writes its usual offset; apply neutralizes that write before rendering.
 f.controller:Set(true);view.apply()
 check(f.humanoid.CameraOffset.X==0,'native shoulder write is neutralized')
 view.close()
 check(near(f.humanoid.CameraOffset,previous),'closing restores the owned previous value')
 check(f.cameras.activeMouseLockController.GetMouseLockOffset==getter and f.cameraLockOffset.X==raw,'native getter and current camera offset restore')
 view.close();check(near(f.humanoid.CameraOffset,previous),'repeated cleanup is harmless')
 f.ctx.maid:Clean()
end end
do
 local f=fixture();local r=f.runtime;local view=createView(r)(f.ctx)
 view.begin(f.context(),f.cameras);local external=r.Vector3.new(7,3,-2);f.humanoid.CameraOffset=external;view.close()
 check(near(f.humanoid.CameraOffset,external),'a later unrelated camera write is preserved')
 f.ctx.maid:Clean()
end
do
 local f=fixture();local view=createView(f.runtime)(f.ctx);view.begin(f.context(),f.cameras)
 local mouse=f.cameras.activeMouseLockController;local own=mouse.GetMouseLockOffset
 local later=function(...) return own(...) end;mouse.GetMouseLockOffset=later;view.close()
 check(mouse.GetMouseLockOffset==later and mouse:GetMouseLockOffset().X==1.75,'cleanup preserves later wrapper and dead layer delegates native value')
 view.begin(f.context(),f.cameras);check(mouse:GetMouseLockOffset().X==0,'new view layer can safely wrap a retained dead layer')
 view.close();check(mouse:GetMouseLockOffset().X==1.75,'new layer cleanup restores native framing')
 f.ctx.maid:Clean()
end
do
 local f=fixture();local view=createView(f.runtime)(f.ctx);f.enable();f.enter()
 check(f.humanoid.CameraOffset.X==0 and f.cameraLockOffset.X==0,'automatic entry has no shoulder displacement')
 f.controller:Set(true)
 check(f.humanoid.CameraOffset.X==1.75 and f.cameraLockOffset.X==1.75,'manual native selection restores normal manual framing')
 f.disable();check(f.locked and f.humanoid.CameraOffset.X==1.75,'automation cleanup preserves handed-off manual framing')
 f.ctx.maid:Clean()
end
print('SHIFT_VIEW_V63_CHECKS',checks,'MISMATCH',0)
