local fixture=require('./support/receive_fixture')
local initialize=require('../luau/features/autoreceive')
local createNative=require('../luau/features/receive_native')
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local function setup(ping,mode,timing)
    local f,c=fixture();local r=f.runtime;local v,cf=r.Vector3.new,r.CFrame.new
    f.ping=ping;f.pingReads=0
    c.S.Stats.Network={ServerStatsItem={['Data Ping']={GetValue=function() f.pingReads+=1;return f.ping end}}}
    f.bump={Offset=cf(0,-1,-3),Size=v(10,6,6),Custom={},DebugColor=r.Color3.fromRGB(255,255,255)}
    local get=f.nativeHitbox.get
    f.nativeHitbox.get=function(spec) if spec.MoveId=='Bump' then return f.bump end;return get(spec) end
    f.model,f.part=f.ball(1,v(0,3,15))
    f.controllers.BallController.ActiveBalls[1].Velocity=v(0,0,-200)
    initialize(r)(c);f.fire('autoreceivetrigger','Hitbox');f.fire('autoreceivemove',mode or 'Set');f.fire('autoreceivetiming',timing or 'Adaptive');f.fire('autoreceive',true)
    return f,c
end
for _,fps in ipairs({15,20,30,60,144,240}) do
    for _,ping in ipairs({0,90,180,350}) do
        for _,mode in ipairs({'Set','Bump'}) do
            local measured={}
            for _,timing in ipairs({'Adaptive','Classic'}) do
                local f,c=setup(ping,mode,timing);local dt=1/fps;local first
                f.frame(dt)
                check(#f.sent==0,'forecast never creates a premature interaction')
                if #f.registrations>0 then first=f.time end
                for index=1,math.ceil(.24/dt) do
                    f.place(f.part,f.runtime.Vector3.new(0,3,15-200*index*dt));f.frame(dt)
                    if not first and #f.registrations>0 then first=f.time end
                end
                check(#f.sent==1,'incoming spike is received in the FPS/ping matrix')
                check(f.sent[1].Move==mode and f.sent[1].Charge==(mode=='Bump' and 0 or 1),'adaptive path retains mode and native charge')
                check(f.registrations[1].BallId==f.sent[1].BallId,'early registration remains tied to its real target')
                measured[#measured+1]=assert(first)
                c.maid:Clean();f.progress()
            end
            check(measured[1]<=measured[2]+1e-8,'adaptive timing never starts later than Classic for the same incoming spike')
            if ping>=90 then check(measured[2]-measured[1]>=math.min(1/fps,.02),'measured ping advances native preparation before actual contact') end
        end
    end
end
do
    local f,c=setup(90,'Set');f.frame(1/60)
    check(#f.registrations==1 and #f.sent==0,'can prepare while the incoming ball is still across the net and beyond current range')
    check(f.part.Position.Z>0 and (f.part.Position-f.localRoot.Position).Magnitude>20,'test begins outside both current-contact conditions')
    for index=1,3 do f.place(f.part,f.runtime.Vector3.new(0,3,15-200*index/60));f.frame(1/60) end
    check(#f.sent==0,'early preparation never turns across-net flight into an interaction')
    c.maid:Clean();f.progress()
end
for _,case in ipairs({'away','miss','too_early','same_team','cooldown','air'}) do
    local f,c=setup(180,'Set');local v=f.runtime.Vector3.new
    if case=='away' then f.controllers.BallController.ActiveBalls[1].Velocity=v(0,0,200)
    elseif case=='miss' then f.place(f.part,v(30,3,15))
    elseif case=='too_early' then f.place(f.part,v(0,3,150))
    elseif case=='same_team' then f.hit(f.blue,f.teammate)
    elseif case=='cooldown' then f.flags.cooldown=true
    elseif case=='air' then f.localHum.FloorMaterial=f.runtime.Enum.Material.Air end
    f.frame(1/30);check(#f.registrations==0 and #f.sent==0,'does not arm an unrelated/invalid forecast: '..case)
    c.maid:Clean();f.progress()
end
do
    local f,c=setup(90,'Set');f.frame(1/60);f.touch:Fire(f.teammate,1)
    f.place(f.part,f.runtime.Vector3.new(0,3,-13));f.frame(1/60)
    check(#f.sent==0,'new own-team touch cancels an early opposing prediction')
    c.maid:Clean();f.progress()
end
do
    local f,c=setup(90,'Set')
    f.storage:SetAttribute('LastHitTeam','Blue');f.storage:SetAttribute('LastHitter',c.LP.Name)
    f.touch:Fire(f.enemy,1);f.frame(1/60)
    check(#f.registrations==1 and #f.sent==0,'identified enemy server touch can prepare while global attributes still describe the previous own touch')
    f.hit(f.blue,f.teammate);f.place(f.part,f.runtime.Vector3.new(0,3,-13));f.frame(1/60)
    check(#f.sent==0,'a newer global rally timestamp prevents an old pending enemy event from authorizing a hit')
    c.maid:Clean();f.progress()
end
do
    local f,c=setup(90,'Bump');f.frame(1/60);f.fire('autoreceivetiming','Classic')
    f.place(f.part,f.runtime.Vector3.new(0,3,-13));f.frame(1/60)
    check(#f.sent<=1 and (not f.sent[1] or f.sent[1].Charge==0),'timing changes cannot mix an old ticket or Bump charge')
    c.maid:Clean();f.progress()
end
do
    local f,c=fixture();local r=f.runtime;local v=r.Vector3.new;local ball,part=f.ball(1)
    local api=createNative(r)(c);api.candidates(c.LP.Character,{ball},1/60)
    local count=api.stats.shape_builds
    for _=1,30 do api.candidates(c.LP.Character,{ball},1/60) end
    check(api.stats.shape_builds==count,'unchanged ball geometry is not rediscovered every sample')
    local sphere=r.Instance.new('Part');sphere.Name='HITBOX.BALL';sphere.Shape=r.Enum.PartType.Ball;sphere.Size=v(10,10,10);sphere.Parent=ball
    f.place(sphere,v(8,3,-13));ball.DescendantAdded:Fire(sphere)
    local current=api.candidates(c.LP.Character,{ball},1/60)
    check(api.stats.shape_builds==count+1 and current[1]==ball,'new expanded geometry invalidates the instance cache')
    local attachment=r.Instance.new('Attachment');attachment.Parent=part;ball.DescendantAdded:Fire(attachment)
    api.candidates(c.LP.Character,{ball},1/60)
    check(api.stats.shape_builds==count+1,'cosmetic descendants do not invalidate the geometry cache')
    sphere.Size=v(2,2,2);local contacts=api.candidates(c.LP.Character,{ball},1/60)
    check(api.stats.shape_builds==count+1,'size/shape properties are sampled live without a rescan')
    api.close()
    for _,entry in ipairs(ball.DescendantAdded.callbacks) do check(not entry[2].Connected,'cache listeners disconnect on close') end
end
do
    local f,c=setup(180,'Set');local v=f.runtime.Vector3.new
    f.storage.Configuration.Game.moduleValue.Physics={Gravity=400}
    local state=f.controllers.BallController.ActiveBalls[1];state.Velocity=v(0,0,-100);state.GravityMultiplier=1
    f.place(f.part,v(0,8,5));f.frame(1/60)
    check(#f.registrations==1 and #f.sent==0,'longer forecast accounts for a ball descending into a high diagonal instead of assuming straight flight')
    for index=1,12 do local t=index/60;f.place(f.part,v(0,8-200*t*t,5-100*t));f.frame(1/60) end
    check(#f.sent==1,'curved prediction still waits for actual observed contact')
    c.maid:Clean();f.progress()
end
print('RECEIVE_ADAPTIVE_V69_CHECKS',checks,'MISMATCH',0)
