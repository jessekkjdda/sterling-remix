-- Authored native API boundaries; no extracted place source is included here.
return function()
 local f=require('./test_fixture')();local ctx=require('./test_feature_fixture')(f)
 require('./test_physics_fixture')(f,ctx);require('./test_async_fixture')(f)
 local r=f.runtime;f.ctx=ctx
 f.character,f.root,f.humanoid=f.makeCharacter('LocalCharacter');ctx.LP.Character=f.character
 f.character.PrimaryPart=f.root;f.humanoid.CameraOffset=r.Vector3.zero
 f.cameras={activeMouseLockController={}}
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
 for _,name in {'Controllers','GameController','Actions','Move','Jump'} do folder=f.instance(name,'Folder',folder) end
 f.module=f.instance('Validation','ModuleScript',folder)
 f.original=function(jump,...)
  f.nativeEntries[#f.nativeEntries+1]={jump=jump,args=table.pack(...),locked=f.locked,time=f.time}
  return 'native',nil,...
 end
 f.validation={enterJumpState=f.original};f.module.moduleValue=f.validation
 function f.context(character,root,humanoid)
  return {Client={Player=ctx.LP,Character=character or f.character,Root=root or f.root,Humanoid=humanoid or f.humanoid}}
 end
 function f.enter(...) return f.validation.enterJumpState(f.context(),...) end
 require('../../luau/features/autoshiftlock')(r)(ctx)
 function f.enable() ctx.ui.toggles.autoshiftlock:fire(true);f.drain() end
 function f.disable() ctx.ui.toggles.autoshiftlock:fire(false) end
 return f
end
