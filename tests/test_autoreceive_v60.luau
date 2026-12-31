local fixture=require('./support/receive_fixture')
local initialize=require('../luau/features/autoreceive')
local createNative=require('../luau/features/receive_native')
local hitbox=require('../luau/features/hitbox')
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local function world()
    local f,c=fixture();f.model,f.part=f.ball(1);initialize(f.runtime)(c);f.fire('autoreceivetrigger','Hitbox');return f,c
end
local function enable(f) f.fire('autoreceive',true) end
local function cleanup(f) f.ctx.maid:Clean();f.progress() end
do
    local f,c=world();f.frame()
    check(#f.sent==0 and f.queryCount==0,'disabled feature is idle')
    check(c.ui.options.autoreceivepower.Value==100,'default receive power is full native charge')
    check(c.ui.options.autoreceiverange.Value==20 and c.ui.options.autoreceiveleadtime.Value==.3,'manual range controls coexist with the explicitly selected Hitbox mode')
    enable(f);f.frame()
    check(#f.sent==1 and #f.actions==1,'actual contact reaches native receive output')
    check(f.sent[1].Move=='Set' and f.sent[1].Charge==1 and f.sent[1].SpecialCharge==.61,'native receive charge with untouched special charge')
    check(f.registrations[1].BallId==f.sent[1].BallId and f.registrations[1].Charge==f.sent[1].Charge,'server key and interaction agree')
    for _=1,12 do f.frame(0);f.render(0) end
    check(#f.sent==1,'confirmed client contact does not repeat on every phase')
    for _,kind in {'Spike','Bump','Block','Set','JumpSet','ServeSpike','ServeBump','Special'} do
        local before=#f.sent;f.hit(f.red,f.enemy,kind);f.frame(0)
        check(#f.sent==before+1,'each kind of new opposing touch rearms: '..kind)
    end
    cleanup(f);local count=#f.sent;f.frame();f.render();check(#f.sent==count,'cleanup stops sends')
end
for _,power in {0,1,25,50,99,100} do
    local f,c=world();f.fire('autoreceivepower',power);enable(f);f.frame()
    check(#f.sent==1 and math.abs(f.sent[1].Charge-power/100)<1e-10,'configured power reaches receive output')
    check(f.registrations[1].Charge==power/100,'configured power reaches native hitbox registration')
    check(f.sent[1].Power==.42,'unrelated native Power field remains untouched')
    cleanup(f)
end
do
    local f,c=world();f.rejectNext=true;enable(f)
    c.S.RunService.Heartbeat:Fire(1/60);f.progress()
    check(#f.requests==1 and #f.sent==0,'native action refusal does not manufacture a receive')
    f.render(0)
    check(#f.requests==2 and #f.sent==1,'refused attempt retries while same ball stays in volume')
    cleanup(f)
end
do
    local f,c=world();f.throwNext=true;enable(f);f.frame();f.frame(0)
    check(#f.sent==1,'failed action promise can recover on the same contact')
    cleanup(f)
end
for _,flag in {'busy','stunned','serving','jumping','cooldown','playing'} do
    local f,c=world();f.flags[flag]=flag~='playing';enable(f);f.frame()
    check(#f.requests==0,'native state blocks dispatch: '..flag)
    f.flags[flag]=not f.flags[flag];f.frame(0)
    check(#f.sent==1,'state recovery does not consume contact: '..flag)
    cleanup(f)
end
for _,condition in {'Air','Jump','Jumping','Freefall','Dead'} do
    local f,c=world()
    if condition=='Air' then f.localHum.FloorMaterial=f.runtime.Enum.Material.Air
    elseif condition=='Jump' then f.localHum.Jump=true
    elseif condition=='Dead' then f.localHum.Health=0
    else f.localHum.state=f.runtime.Enum.HumanoidStateType[condition] end
    enable(f);f.frame();check(#f.requests==0,'ground-only receive respects '..condition)
    cleanup(f)
end
do
    local f,c=world();enable(f)
    f.storage:SetAttribute('LastHitTeam','Blue');f.storage:SetAttribute('LastHitter','Enemy');f.frame()
    check(#f.requests==0,'incoherent team/hitter snapshot excluded')
    f.storage:SetAttribute('LastHitTeam','Red');f.storage:SetAttribute('LastHitter','Teammate');f.frame()
    check(#f.requests==0,'stale enemy team excluded')
    f.hit(f.red,f.enemy);f.touch:Fire(f.teammate,1);f.frame()
    check(#f.requests==0,'own BallTouched supersedes stale enemy ownership')
    f.hit(f.blue,f.teammate);f.frame();check(#f.sent==0,'teammate ball excluded')
    f.hit(f.blue,c.LP);f.frame();check(#f.sent==0,'own ball excluded')
    f.hit(f.red,f.enemy);f.frame();check(#f.sent==1,'new authoritative enemy touch recovers')
    cleanup(f)
end
do
    local f,c=world();f.storage:SetAttribute('LastHitTeam',nil);f.storage:SetAttribute('LastHitter',nil)
    enable(f);f.frame();check(#f.sent==0,'unattributed ball excluded')
    f.storage:SetAttribute('ServedByTeam','Red');f.storage:SetAttribute('ServedByPlayer','Enemy');f.frame()
    check(#f.sent==1,'opponent serve ownership is accepted')
    cleanup(f)
end
for _,team in {1,2} do
    local f,c=world();local v,cf=f.runtime.Vector3.new,f.runtime.CFrame.new
    if team==2 then c.LP.Team=f.red;f.enemy.Team=f.blue;f.teammate.Team=f.red end
    local z=team==1 and -.1 or .1
    f.localRoot.Position=v(0,3,z);f.localRoot.CFrame=cf(f.localRoot.Position)
    f.definition.Offset=cf();f.storage:SetAttribute('LastHitTeam',f.enemy.Team.Name)
    f.place(f.part,v(0,3,-z));enable(f);f.frame()
    check(#f.sent==0,'no across-net receive: team '..team)
    f.place(f.part,v(0,3,z));f.frame()
    check(#f.sent==1,'same ball can receive in own court: team '..team)
    cleanup(f)
end
do
    local f,c=world();local v=f.runtime.Vector3.new
    f.definition.Size=v(60,60,60);f.place(f.part,f.localRoot.Position+v(14,13,-8));enable(f);f.frame()
    check(#f.sent==0,'full 3D distance over twenty is rejected despite visual overlap')
    f.place(f.part,f.localRoot.Position+v(14,6,-8));f.frame()
    check(#f.sent==1,'same horizontal diagonal is eligible when 3D distance fits')
    cleanup(f)
end
do
    local f,c=world();local v=f.runtime.Vector3.new
    f.place(f.part,v(-4.1,3,-13));f.controllers.BallController.ActiveBalls[1].Velocity=v(120,0,0)
    enable(f);f.frame();check(#f.actions==1 and #f.sent==0,'forecast is armed before metadata-only new touch')
    f.hit(f.red,f.enemy);f.place(f.part,v(4.1,3,-13));f.frame()
    check(#f.sent==0,'new authoritative timestamp without BallTouched resets the old motion chord')
    cleanup(f)
end
for _,radius in {1.2835,5,8} do
    for _,fps in {30,60,144,240} do
        local f,c=world();local r=f.runtime;local v,cf=r.Vector3.new,r.CFrame.new
        f.definition.Size=v(9,8.90541458,7.82184219);f.definition.Offset=cf(-.04,.5388937,-1.01556373)
        f.part.Size=v(2.567,2.567,2.567)
        local expanded
        if radius>1.2835 then expanded=r.Instance.new('Part');expanded.Name='HITBOX.BALL';expanded.Shape=r.Enum.PartType.Ball;expanded.Size=v(radius*2,radius*2,radius*2);expanded.Parent=f.model end
        local box=f.localRoot.CFrame*f.definition.Offset;local half=f.definition.Size*.5
        local dt=1/fps;local margin=math.min(.02,radius*(dt*80)^2*.003)
        local height=math.sqrt(radius^2-2*.33^2)-margin
        local function position(t)
            local p=box:PointToWorldSpace(v(half.X+.33+110*t,half.Y+height,-half.Z-.33+110*t))
            f.place(f.part,p);if expanded then f.place(expanded,p) end
            f.controllers.BallController.ActiveBalls[1].Velocity=v(110,0,110)
        end
        position(-dt*.5);enable(f);f.frame(dt)
        check(#f.actions==1 and #f.sent==0,'predictive preparation occurs before the diagonal crosses '..fps)
        position(dt*.5);f.frame(dt)
        check(#f.sent==1,'short high diagonal sends an interaction between sampled contacts '..fps)
        check(f.sent[1].BallId==1 and f.registrations[1].BallId==1,'continuous contact retains correct server ball/key')
        f.render(dt);f.frame(dt)
        check(#f.sent==1,'continuous crossing is not replayed by the next phase')
        cleanup(f)
    end
end
do
    local f,c=world();local v=f.runtime.Vector3.new
    f.place(f.part,v(-8,3,-13));f.controllers.BallController.ActiveBalls[1].Velocity=v(150,0,0)
    f.delayDispatch=true;enable(f);f.frame()
    check(#f.queuedActions==1,'native dispatch may be queued')
    f.fire('autoreceive',false);f.dispatch()
    check(#f.sent==0 and #f.actions==0,'disable rejects queued native preparation')
    check(f.orchestrator.prepare~=nil and f.client.new~=nil,'queued cancellation settles and leaves native APIs usable')
    cleanup(f)
end
do
    local f,c=world();local v=f.runtime.Vector3.new
    f.place(f.part,v(-8,3,-13));f.controllers.BallController.ActiveBalls[1].Velocity=v(150,0,0)
    f.fire('autoreceivepower',25);enable(f);f.frame()
    check(#f.actions==1 and #f.sent==0,'pending native action prepared with selected power')
    f.fire('autoreceivepower',100);f.place(f.part,v(0,3,-13));f.frame()
    check(#f.sent==1 and f.sent[1].Charge==.25,'power changes apply to the next action rather than rewriting an in-flight key')
    cleanup(f)
end
do
    local f,c=world();local v=f.runtime.Vector3.new
    f.place(f.part,v(-8,3,-13));f.controllers.BallController.ActiveBalls[1].Velocity=v(150,0,0)
    enable(f);f.frame();f.touch:Fire(c.LP,1);f.place(f.part,v(0,3,-13));f.frame()
    check(#f.sent==0,'own touch cancels an armed enemy prediction before it can send')
    cleanup(f)
end
do
    local f,c=world();local other,part=f.ball(2)
    enable(f);f.touch:Fire(f.enemy,1);f.touch:Fire(f.teammate,2);f.frame()
    check(#f.actions==0,'ambiguous overlapping own ball does not trigger')
    f.place(part,f.runtime.Vector3.new(30,3,-13));f.frame()
    check(#f.sent==1 and f.sent[1].BallId==1,'another own ball elsewhere does not prevent an enemy receive')
    cleanup(f)
end
do
    local f,c=world();local other,part=f.ball(2)
    -- Collection order points to ball 1, but only ball 2 is reachable.
    f.place(f.part,f.runtime.Vector3.new(30,3,-13));enable(f);f.touch:Fire(f.enemy,1);f.touch:Fire(f.enemy,2)
    f.frame()
    check(#f.sent==1 and f.sent[1].BallId==2 and f.registrations[1].BallId==2,'chosen target is registered rather than first tagged ball')
    cleanup(f)
end
do
    local f,c=world();hitbox(f.runtime)(c);f.fire('hitboxenable',true);f.drain();c.S.RunService.RenderStepped:Fire()
    f.place(f.part,f.runtime.Vector3.new(8,3,-13));c.S.RunService.RenderStepped:Fire()
    enable(f);f.frame();check(#f.sent==1,'current expanded sphere remains part of receive geometry')
    cleanup(f)
end
do
    local f,c=world();f.place(f.part,f.runtime.Vector3.new(30,3,-13))
    local originalPrepare=f.orchestrator.prepare;local originalBuild=f.orchestrator.buildContext;local originalNew=f.client.new
    local adapter=createNative(f.runtime)(c)
    f.place(f.part,f.runtime.Vector3.new(0,3,-13))
    local ticket=adapter.begin(c.LP.Character,f.model,.1,function() return true end)
    check(ticket.context.Charge==.1,'owned direct adapter action uses selected charge')
    f.controller:DoMove({ActionName='Set'})
    check(f.sent[#f.sent].Charge==f.manualCharge,'manual Set retains player charge while wrappers are installed')
    adapter.close()
    check(f.orchestrator.prepare==originalPrepare and f.orchestrator.buildContext==originalBuild and f.client.new==originalNew,'cleanup restores only owned native wrappers')
    cleanup(f)
end
print('AUTORECEIVE_V60_CHECKS',checks,'MISMATCH',0)
