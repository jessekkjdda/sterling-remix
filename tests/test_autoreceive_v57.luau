local checks=0
local function check(ok,message)checks+=1;assert(ok,message)end
local fixture=require('./support/receive_fixture')
local initialize=require('../luau/features/autoreceive')
local hitbox=require('../luau/features/hitbox')
local function world()
    local f,ctx=fixture();f.model,f.part=f.ball(1)
    initialize(f.runtime)(ctx)
    return f,ctx
end
local function on(f)f.fire('autoreceive',true)end
local function count(f)return #f.actions end
local function enemyHit(f,kind)f.hit(f.red,f.enemy,kind)end
local function clean(f)f.ctx.maid:Clean()end
local f,ctx=world()
f.frame();check(count(f)==0 and f.queryCount==0,'Disabled feature performs no receive or query')
check(ctx.ui.options.autoreceiverange==nil and ctx.ui.options.autoreceiveleadtime==nil,'Both independent reach/timing controls removed')
check(ctx.ui.toggles.autoreceive~=nil and ctx.ui.options.autoreceivekey~=nil,'Toggle and bind retained')
on(f);f.frame(0)
check(count(f)==1,'A stationary enemy ball already in the real hitbox receives immediately')
check(f.actions[1].n==3 and f.actions[1][1]=='Set' and f.actions[1][2]==false and f.actions[1][3]==false,'Native action and server-send flags preserved')
check(f.emotes==1 and f.serverHitboxRequests==0,'Preserved emote cleanup; probe does not register synthetic server hitboxes')
for _=1,12 do f.frame(0)end
check(count(f)==1,'One activation while the same touch stays inside the volume')
for _,kind in ipairs({'Spike','Bump','Block','Set','JumpSet','ServeSpike','ServeBump','Special'})do
    enemyHit(f,kind);f.frame(0)
    check(count(f)>1,'Receive is not restricted to spikes: '..kind)
end
check(count(f)==9,'Each new enemy touch can rearm without an artificial millisecond cooldown')
clean(f);check(f.lastProbe.Parent==nil,'Unload destroys the owned query part')
local before=count(f);f.frame();check(count(f)==before,'Unload disconnects frame actions')

f,ctx=world();on(f)
f.place(f.part,f.runtime.Vector3.new(4.01,3,-13));f.frame()
check(count(f)==0,'No independent near-radius activation just outside the native volume')
f.place(f.part,f.runtime.Vector3.new(4,3,-13));f.frame(0)
check(count(f)==1,'Native ball surface contact includes the hitbox boundary')
f.place(f.part,f.runtime.Vector3.new(8,3,-13));f.frame()
check(count(f)==1,'Leaving real contact rearms without firing')
f.place(f.part,f.runtime.Vector3.new(0,3,-13));f.frame(0)
check(count(f)==2,'Returning to valid contact can retry without time prediction')
clean(f)

f,ctx=world();hitbox(f.runtime)(ctx);on(f)
f.place(f.part,f.runtime.Vector3.new(8,3,-13));f.frame()
check(count(f)==0,'Hitbox disabled uses the original ball geometry')
f.fire('hitboxenable',true);f.drain();ctx.S.RunService.RenderStepped:Fire()
f.frame(0);check(count(f)==1,'Configured expanded HITBOX.BALL supplies the extra contact reach')
check(f.model:FindFirstChild('HITBOX.BALL').Size.X==10,'Uses the actual current expander size')
f.fire('hitboxsize',2);enemyHit(f);f.frame(0)
check(count(f)==1,'Shrinking the same expander updates Auto Receive immediately')
f.fire('hitboxsize',8);f.frame(0)
check(count(f)==2,'Growing the same expander updates Auto Receive immediately')
f.fire('hitboxenable',false);enemyHit(f);f.frame(0)
check(count(f)==2 and f.model:FindFirstChild('HITBOX.BALL')==nil,'Disabling expander restores normal contact')
f.part.Size=f.runtime.Vector3.new(12,12,12);f.frame(0)
check(count(f)==3,'Native ball-size changes are also respected when expansion is off')
clean(f)

for _,kind in ipairs({'Spike','Bump','Block','Set','JumpSet','ServeSpike'})do
 f,ctx=world();on(f);f.hit(f.blue,f.teammate,kind);f.frame()
 check(count(f)==0,'Never receive a teammate touch: '..kind)
 f.hit(f.blue,ctx.LP,kind);f.frame(0)
 check(count(f)==0,'Never receive your own touch: '..kind)
 clean(f)
end

f,ctx=world();on(f)
f.storage:SetAttribute('LastHitTeam','Blue');f.storage:SetAttribute('LastHitter','Enemy');f.frame()
check(count(f)==0,'Partially replicated hitter/team attributes are not treated as coherent possession')
f.storage:SetAttribute('LastHitTeam','Red');f.storage:SetAttribute('LastHitter','Teammate');f.frame()
check(count(f)==0,'Stale enemy team plus new own hitter cannot activate')
f.storage:SetAttribute('LastHitTeam','Red');f.storage:SetAttribute('LastHitter','Enemy')
f.touch:Fire(f.teammate,1);f.frame(0)
check(count(f)==0,'Own BallTouched event overrides older enemy attributes before replication catches up')
f.storage:SetAttribute('LastHitTimestamp',2);f.frame(0)
check(count(f)==0,'A timestamp arriving before the own hitter/team cannot release an enemy-looking stale snapshot')
f.hit(f.blue,f.teammate,'Set');f.frame(0);check(count(f)==0,'Own touch acknowledgment stays excluded')
enemyHit(f,'Block');f.frame(0)
check(count(f)==1,'A newer authoritative enemy touch can recover even if a special omitted BallTouched')
clean(f)

f,ctx=world();on(f)
f.storage:SetAttribute('LastHitTeam',nil);f.storage:SetAttribute('LastHitter',nil);f.frame()
check(count(f)==0,'Unattributed balls never qualify as enemy')
f.storage:SetAttribute('ServedByTeam','Red');f.storage:SetAttribute('ServedByPlayer','Enemy');f.frame()
check(count(f)==1,'Opponent serve can use the native served-by ownership')
f.storage:SetAttribute('ServedByTeam','Blue');f.storage:SetAttribute('ServedByPlayer','Teammate');f.frame()
check(count(f)==1,'Own serves remain excluded')
clean(f)

for _,spec in ipairs({{'busy',true},{'stunned',true},{'serving',true},{'jumping',true},{'playing',false},{'cooldown',true}})do
 f,ctx=world();on(f);local key,blocked=spec[1],spec[2]
 f.flags[key]=blocked;f.frame();check(count(f)==0,'Native readiness blocks '..key)
 f.flags[key]=not blocked;f.frame(0);check(count(f)==1,'Contact is not consumed while '..key..' blocks action')
 clean(f)
end
for _,condition in ipairs({'Air','Jumping','Freefall','Jump','Dead'})do
 f,ctx=world();on(f)
 if condition=='Air' then f.localHum.FloorMaterial=f.runtime.Enum.Material.Air
 elseif condition=='Jump' then f.localHum.Jump=true
 elseif condition=='Dead' then f.localHum.Health=0
 else f.localHum.state=f.runtime.Enum.HumanoidStateType[condition]end
 f.frame();check(count(f)==0,'Ground receive remains unavailable in state '..condition)
 clean(f)
end

f,ctx=world();on(f);f.storage:SetAttribute('IsBallInPlay',false);f.frame()
check(count(f)==0,'Dead-ball period never receives')
f.storage:SetAttribute('IsBallInPlay',true);f.frame(0)
check(count(f)==1,'Active ball contact resumes without resetting a timer')
clean(f)

for _,index in ipairs({1,2})do
 f,ctx=world();on(f)
 if index==2 then ctx.LP.Team=f.red;f.enemy.Team=f.blue;f.teammate.Team=f.red end
 local z=index==1 and -.1 or .1
 f.localRoot.Position=f.runtime.Vector3.new(0,3,z);f.localRoot.CFrame=f.runtime.CFrame.new(f.localRoot.Position)
 f.definition.Offset=f.runtime.CFrame.new();f.definition.Size=f.runtime.Vector3.new(6,6,6)
 f.storage:SetAttribute('LastHitTeam',f.enemy.Team.Name);f.storage:SetAttribute('LastHitter',f.enemy.Name)
 f.place(f.part,f.runtime.Vector3.new(0,3,-z));f.frame()
 check(count(f)==0,'Hitbox overlap never receives across the net for team '..index)
 f.place(f.part,f.runtime.Vector3.new(0,3,z));f.frame(0)
 check(count(f)==1,'The exact same opposing ball receives after it enters own half for team '..index)
 clean(f)
end

f,ctx=world();on(f)
f.definition.Size=f.runtime.Vector3.new(60,60,60);f.place(f.part,f.runtime.Vector3.new(0,3,-31));f.frame()
check(count(f)==0,'Native maximum interaction distance still owns the server-valid limit')
f.place(f.part,f.runtime.Vector3.new(0,3,-29.9));f.frame(0)
check(count(f)==1,'No extra custom limit inside the native valid distance')
clean(f)

f,ctx=world();local own,ownPart=f.ball(2);on(f)
f.touch:Fire(f.enemy,1);f.touch:Fire(f.teammate,2);f.frame()
check(count(f)==0,'An own overlapping ball cannot be selected accidentally by the native action')
f.place(ownPart,f.runtime.Vector3.new(30,3,-13));f.frame(0)
check(count(f)==1,'Per-ball enemy identity works with another own ball elsewhere')
f.hit(f.red,f.enemy,'Spike');f.touch:Fire(f.teammate,1);f.frame(0)
check(count(f)==1,'Multi-ball identity does not reuse the global enemy flag for an own ball')
clean(f)

f,ctx=world();local second,secondPart=f.ball(2,f.runtime.Vector3.new(20,3,-13));on(f)
f.touch:Fire(f.enemy,1);f.touch:Fire(f.enemy,2);f.frame()
check(count(f)==1,'First enemy ball receives once')
f.touch:Fire(f.teammate,1);f.place(f.part,f.runtime.Vector3.new(30,3,-13));f.place(secondPart,f.runtime.Vector3.new(0,3,-13));f.frame(0)
check(count(f)==2,'Another enemy ball was not incorrectly marked handled by the first action')
clean(f)

f,ctx=world();f.model.Name='ClassicBall';on(f);f.frame()
check(count(f)==0,'Unfinished native spawn is ignored')
f.model.Name='CLIENT_BALL_1';f.frame(0)
check(count(f)==1,'Renaming after Workspace.ChildAdded is detected through the live ball collection')
clean(f)

f,ctx=world();on(f);local old=f.moveRemote.Parent;f.moveRemote.Parent=nil;f.frame()
check(count(f)==0,'Missing native move signal never consumes the contact')
f.moveRemote.Parent=old;f.frame(0);check(count(f)==1,'A restored move signal can receive the same contact')
clean(f)

f,ctx=world();on(f);local fire=ctx.env.firesignal
ctx.env.firesignal=function()error('fixture signal unavailable',0)end;f.frame();check(count(f)==0,'Executor signal failure is contained')
ctx.env.firesignal=fire;f.frame(0);check(count(f)==1,'Transient signal failure can recover')
clean(f)

f,ctx=world();on(f);local char=f.localRoot.Parent
f.frame();local probe=f.lastProbe
ctx.LP.CharacterAdded:Fire(char);check(probe.Parent==nil,'Respawn destroys the old query volume')
enemyHit(f);f.frame(0);check(count(f)==2,'Respawn can rearm against current native character state')
local autoRotate=f.localHum.AutoRotate;local rootFrame=f.localRoot.CFrame
f.fire('autoreceive',false);f.frame();check(f.lastProbe.Parent==nil and count(f)==2,'Manual disable disconnects receive and frees its probe')
check(f.localHum.AutoRotate==autoRotate and f.localRoot.CFrame==rootFrame,'Receive does not modify shift lock or character rotation')
clean(f)

f,ctx=world();local original=f.runtime.require;local yielded=false
f.runtime.require=function(module)
 if module==f.modules.hitbox and not yielded then yielded=true;coroutine.yield()end
 return original(module)
end
on(f);local thread=coroutine.create(function()f.frame()end);check(coroutine.resume(thread),'Begin a native dependency load')
check(coroutine.status(thread)=='suspended','Native loading can yield safely')
f.fire('autoreceive',false);check(coroutine.resume(thread),'Finish a cancelled native dependency load')
check(count(f)==0 and f.lastProbe==nil,'Disable during load cannot leave a probe or a stale receive')
clean(f)
print('AUTORECEIVE_V57_CHECKS',checks,'MISMATCH',0)
