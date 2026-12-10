-- Authored original-alignment/rotation contract; private native tests cover engine boundaries.
local fixture=require('./support/native_shift_fixture')
local checks=0
local function check(v,m) assert(v,m);checks+=1 end
local function jump(f,redirect)
 f.current=f.context();f.current.Properties.IsRedirect=redirect==true;f.jump._CachedContext=f.current
 f.humanoid.Jump=true;f.humanoid.AutoRotate=redirect==true
 f.humanoid:GetPropertyChangedSignal('Jump'):Fire()
end
local function attr(f,key,value)
 f.ctx.LP:SetAttribute(key,value);f.ctx.LP:GetAttributeChangedSignal(key):Fire()
end
local function settle(f) f.drain();f.drain() end
local function look(f) return f.root.CFrame.LookVector end
local function same(a,b) return (a-b).Magnitude<1e-7 end
do
 local f=fixture();local r=f.runtime
 local enter,step,exit,enabled,evaluate=f.validation.enterJumpState,f.jump._step,f.validation.exitJumpState,f.controller.Enabled,f.physics._evaluateJumpVelocity
 f.enable();check(f.setCalls==0 and not f.locked,'enabling only draws a cosmetic indicator')
 local before=f.root.CFrame;f.ctx.S.Workspace.CurrentCamera.CFrame=r.CFrame.Angles(.2,.6,0)
 jump(f,false);f.drain()
 check(f.time>=.03 and f.root.CFrame==before,'original30ms delay precedes one-time alignment')
 f.drain();local expected=r.Vector3.new(f.ctx.S.Workspace.CurrentCamera.CFrame.LookVector.X,0,f.ctx.S.Workspace.CurrentCamera.CFrame.LookVector.Z).Unit
 check(same(look(f),expected) and not f.humanoid.AutoRotate,'normal jump faces camera once using the original mechanism')
 f.ctx.S.Workspace.CurrentCamera.CFrame=r.CFrame.Angles(0,-.9,0);f.ctx.S.RunService.Heartbeat:Fire(1/60)
 check(same(look(f),expected),'camera is not tracked every frame')
 check(f.setCalls==0 and not f.locked and f.humanoid.CameraOffset.X==0,'real mouse lock and camera are never enabled or offset')
 check(f.validation.enterJumpState==enter and f.jump._step==step and f.validation.exitJumpState==exit and f.controller.Enabled==enabled and f.physics._evaluateJumpVelocity==evaluate,'native jump, mouse state and physics methods stay untouched')
 f.disable();check(f.humanoid.AutoRotate,'disable restores original ground rotation')
 f.ctx.maid:Clean()
end
for _,route in {'ability','modifier','cached'} do for _,phase in {'before','waiting','after'} do
 local f=fixture();local r=f.runtime;f.enable();jump(f,false)
 if phase=='waiting' then f.drain() elseif phase=='after' then settle(f) end
 local heading=look(f)
 if route=='ability' then attr(f,'Ability_Current','RedirectionJump')
 elseif route=='modifier' then attr(f,'Modifier_RedirectionJump',true)
 else f.current.Properties.IsRedirect=true end
 -- Native redirection publishes true; its ability token may be consumed before the context flag is written.
 f.humanoid.AutoRotate=true
 if route=='ability' then attr(f,'Ability_Current',nil) end
 f.current.Properties.IsRedirect=true
 f.ctx.S.RunService.Heartbeat:Fire(1/60);settle(f)
 check(f.humanoid.AutoRotate,'redirection keeps native free rotation: '..route..' '..phase)
 check(same(look(f),heading),'pending original alignment cannot rotate a redirect jump')
 local owner=f.ctx.rotation:capture(f.humanoid);owner:hold(20)
 check(not f.humanoid.AutoRotate,'other feature retains its own rotation ownership')
 owner:release();check(f.humanoid.AutoRotate,'no hidden Auto Shift owner remains active')
 f.humanoid.Jump=false;f.humanoid:GetPropertyChangedSignal('Jump'):Fire()
 check(f.humanoid.AutoRotate,'jump property reset does not reactivate a blocked jump')
 attr(f,'Modifier_RedirectionJump',nil);f.jump._CachedContext=nil
 f.ctx.S.Workspace.CurrentCamera.CFrame=r.CFrame.Angles(0,.8,0)
 jump(f,false);settle(f)
 check(not f.humanoid.AutoRotate and same(look(f),r.CFrame.Angles(0,.8,0).LookVector),'next normal jump resumes original alignment')
 f.humanoid.AutoRotate=true;f.humanoid.Jump=false;f.humanoid:GetPropertyChangedSignal('Jump'):Fire()
 f.disable();check(f.humanoid.AutoRotate,'normal after redirect still restores the original baseline')
 f.ctx.maid:Clean()
end end
do
 local f=fixture();f.humanoid.AutoRotate=false;f.enable();jump(f,true)
 f.humanoid.AutoRotate=true;f.ctx.S.RunService.Heartbeat:Fire(1/60)
 check(f.humanoid.AutoRotate,'a native true after a midair bind survives suspension')
 f.disable();check(f.humanoid.AutoRotate,'disabling during redirection preserves the native true')
 f.ctx.maid:Clean()
end
for _,stop in {'disable','death','remove','new_jump'} do
 local f=fixture();f.enable();jump(f,false);f.drain();local heading=look(f)
 if stop=='disable' then f.disable()
 elseif stop=='death' then f.humanoid.Health=0;f.humanoid.Died:Fire()
 elseif stop=='remove' then f.ctx.LP.CharacterRemoving:Fire(f.character)
 else jump(f,true);f.humanoid.AutoRotate=true end
 settle(f);check(same(look(f),heading),'stale task cannot realign after '..stop)
 f.ctx.maid:Clean()
end
do
 local f=fixture();f.controller:Set(true);local calls=f.setCalls;f.enable();jump(f,false);settle(f);f.disable()
 check(f.locked and f.setCalls==calls,'manual real Shift is never toggled by the original automation')
 f.ctx.maid:Clean()
end
print('ORIGINAL_SHIFT_V66_CHECKS',checks,'MISMATCH',0)
