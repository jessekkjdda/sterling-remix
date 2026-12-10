-- Authored native API boundaries; no extracted place source is included here.
return function()
 local f=require('./test_fixture')();local ctx=require('./test_feature_fixture')(f)
 require('./test_physics_fixture')(f,ctx);require('./test_async_fixture')(f)
 local r=f.runtime;f.ctx=ctx
 local vectorMeta=getmetatable(r.Vector3.zero);local multiply=vectorMeta.__mul
 vectorMeta.__mul=function(a,b)
  if r.typeof(a)=='Vector3' and r.typeof(b)=='Vector3' then return r.Vector3.new(a.X*b.X,a.Y*b.Y,a.Z*b.Z) end
  return multiply(a,b)
 end
 f.character,f.root,f.humanoid=f.makeCharacter('LocalCharacter');ctx.LP.Character=f.character
 f.character.PrimaryPart=f.root;f.humanoid.CameraOffset=r.Vector3.zero
 f.root.Size=r.Vector3.new(2,2,1);f.humanoid.HipHeight=2
 ctx.S.Workspace.Gravity=196.2
 f.nativeViewOffset=r.Vector3.new(1.75,0,0)
 f.cameras={activeMouseLockController={GetMouseLockOffset=function() return f.nativeViewOffset end}}
 function f.cameras:OnMouseLockToggled() f.cameraLockOffset=self.activeMouseLockController:GetMouseLockOffset() end
 f.locked=false;f.setCalls=0;f.nativeEntries={}
 f.mouse={GetCameras=function() return f.cameras end,ToggleMouseLock=function(_,value) f.locked=value end}
 f.controller={MouseLock=f.mouse,Enabled=function() return f.locked end}
 function f.controller:Set(value)
  f.setCalls+=1
  if f.setError then error('native set failed') end
  self.MouseLock:ToggleMouseLock(value)
  local hum=ctx.LP.Character:FindFirstChild('Humanoid')
  hum.CameraOffset=value and r.Vector3.new(1.75,0,0) or r.Vector3.zero
 end
 f.controllers.MouseLockController=f.controller
 local folder=ctx.S.ReplicatedFirst
 for _,name in {'Controllers','GameController','Actions','Move'} do folder=f.instance(name,'Folder',folder) end
 f.collisions={RaycastParams={filter='native'}};f.instance('Collisions','ModuleScript',folder).moduleValue=f.collisions
 folder=f.instance('Jump','ModuleScript',folder)
 f.module=f.instance('Validation','ModuleScript',folder)
 f.original=function(jump,...)
  f.nativeEntries[#f.nativeEntries+1]={jump=jump,args=table.pack(...),locked=f.locked,time=f.time}
  return 'native',nil,...
 end
 f.originalExit=function(jump,...) f.exitCount=(f.exitCount or 0)+1;return 'exit',nil,... end
 f.originalStep=function(jump,delta,...)
  f.stepCount=(f.stepCount or 0)+1
  if f.evaluateDuringStep then
   if jump.State.IsStrafe then jump.Client.Humanoid.AutoRotate=true end
   f.physics._evaluateJumpVelocity(jump)
  end
  return 'step',nil,delta,...
 end
 f.validation={enterJumpState=f.original,exitJumpState=f.originalExit};f.module.moduleValue=f.validation
 f.jump={_step=f.originalStep};folder.moduleValue=f.jump
 f.originalEvaluate=function(jump)
  f.evaluatedEnabled=f.controller.Enabled();f.evaluatedJump=jump
  if f.evaluateError then error('native evaluate failed') end
  return f.root.AssemblyLinearVelocity
 end
 f.physics={_evaluateJumpVelocity=f.originalEvaluate};f.instance('Physics','ModuleScript',folder).moduleValue=f.physics
 f.casts={}
 function ctx.S.Workspace:Blockcast(frame,size,direction,params)
  f.casts[#f.casts+1]={frame=frame,size=size,direction=direction,params=params}
  if f.castError then error('fixture cast failed') end
  if f.groundDistance and f.groundDistance<=-direction.Y then
   return {Normal=f.normal or r.Vector3.new(0,1,0),Distance=f.groundDistance}
  end
 end
 function f.context(character,root,humanoid)
  return {Client={Player=ctx.LP,Character=character or f.character,Root=root or f.root,Humanoid=humanoid or f.humanoid},
   Properties={},State={StartTime=r.os.clock(),HasLifted=false,HasLanded=false}}
 end
 function f.enter(...) f.current=f.context();return f.validation.enterJumpState(f.current,...) end
 function f.step(delta,...) return f.jump._step(f.current,delta or 1/60,...) end
 function f.exit(...) return f.validation.exitJumpState(f.current,...) end
 require('../../luau/features/autoshiftlock')(r)(ctx)
 function f.enable() ctx.ui.toggles.autoshiftlock:fire(true);f.drain() end
 function f.disable() ctx.ui.toggles.autoshiftlock:fire(false) end
 return f
end
