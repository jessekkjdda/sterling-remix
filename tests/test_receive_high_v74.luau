local fixture=require('./support/receive_fixture')
local loopFixture=require('./support/receive_loop_fixture')
local createNative=require('../luau/features/receive_native')
local initialize=require('../luau/features/autoreceive')
local createForecast=require('../luau/features/receive_forecast')
local checks=0
local function check(x,message)assert(x,message);checks+=1 end
local function sphere(f,ball,position,radius)
    local r=f.runtime
    local part=r.Instance.new('Part');part.Shape=r.Enum.PartType.Ball;part.CanQuery=true
    part.Size=r.Vector3.new(2*radius,2*radius,2*radius);part.Parent=ball;f.place(part,position)
    return part
end
for _,height in {26,42} do
    local f,c=fixture();local r=f.runtime;local v=r.Vector3.new
    c.S.Stats.Network={ServerStatsItem={['Data Ping']={GetValue=function()return 90 end}}}
    f.storage.Configuration.Game.moduleValue.Physics={Gravity=17}
    local ball,part=f.ball(1,v(0,height,-13));sphere(f,ball,part.Position,20)
    f.controllers.BallController.ActiveBalls[1].Velocity=v(0,-200,0)
    local api=createNative(r)(c)
    local current,future=api.candidates(c.LP.Character,{ball},1/60)
    check(not api.canInteract(ball),'case starts above native legal range')
    check(#current==(height==26 and 1 or 0),'case covers both current enlarged overlap and an approaching ball')
    check(#future==1 and api.canInteractAt(ball,future[1].position),'later future overlap is legal and remains eligible')
    check(future[1].time>0 and future[1].time<=.135,'legal contact stays inside the original adaptive horizon')
    api.close()
    initialize(r)(c);f.fire('autoreceivetrigger','Hitbox');f.fire('autoreceive',true);f.render(1/60)
    check(#f.registrations==1 and #f.sent==0,'preparation starts early but cannot send a predicted hit')
    c.maid:Clean();f.progress()
end
do
    local f,c=fixture();local r=f.runtime;local v,cf=r.Vector3.new,r.CFrame.new
    local forecast=createForecast(r);local key={}
    local parts={[key]={position=v(0,3,0),radius=1}}
    check(forecast(cf(),v(6,6,6),parts,v(0,-10,0),v(),.1,v(),function()return true end)==nil,
        'an already legal approximate overlap cannot replace a missing exact current query')
    parts[key].position=v(0,7,0)
    check(forecast(cf(),v(6,6,6),parts,v(0,-100,0),v(),.1,v(),function()return false end)==nil,
        'no legal point never opens a forecast')
    local time=forecast(cf(),v(6,6,6),parts,v(0,-100,0),v(),.1,v(),function(t)return t>=.05 and t<=.07 end)
    check(time and time>=.05 and time<.0501,'search finds a later legal interval even when geometric entry is rejected')
    check(forecast(cf(),v(6,6,6),parts,v(0,100,0),v(),.1,v(),function()return true end)==nil,
        'a ball moving away still does not prepare a receive')
end
for _,timing in {'Classic','Adaptive'} do
for _,mode in {'Set','Bump'} do
for _,height in {11,12} do
    local f,c=loopFixture();local r=f.runtime;local v=r.Vector3.new
    local ball,part=f.ball(1,v(0,height,-13));f.controllers.BallController.ActiveBalls[1].Velocity=v(0,-200,0)
    initialize(r)(c);f.fire('autoreceivetrigger','Hitbox');f.fire('autoreceivetiming',timing);f.fire('autoreceivemove',mode);f.fire('autoreceivepower',37);f.fire('autoreceive',true)
    c.S.RunService.Heartbeat:Fire(1/15)
    check(#f.registrations==1 and #f.sent==0,'owned native stage is prepared without early interaction')
    local candidates=c.receivePerformance().candidate_passes
    f.time=.025;f.place(part,v(0,6,-13));c.S.RunService.RenderStepped:Fire(1/15)
    check(#f.sent==1 and f.sent[1].Timestamp==f.time,'real contact is sent on render before the suspended native loop resumes')
    check(f.sent[1].Move==mode and f.sent[1].Charge==(mode=='Bump' and 0 or .37),'mode and minimum Bump/slider Set charge stay native')
    check(c.receivePerformance().candidate_passes==candidates,'active frame polling does not rescan all candidates')
    check(c.receivePerformance().frame_polls==1 and c.receivePerformance().frame_poll_fallbacks==0,'only the owned original collision closure is polled')
    c.S.RunService.Heartbeat:Fire(1/15);c.S.RunService.RenderStepped:Fire(1/15)
    check(#f.sent==1,'second phase cannot duplicate a contact')
    f.resumeNative();check(f.loopCleanup==1,'original stage cleans up when its scheduler resumes')
    f.fire('autoreceive',false);check(f.orchestrator.processHitboxCollision==f.originalProcess,'native stage hook restores on disable')
    c.maid:Clean()
end end end
for _,reason in {'disable','own_team','air','ended','stunned','expired','debug_unavailable','debug_wrong_stack'} do
    local f,c=loopFixture();local r=f.runtime;local v=r.Vector3.new
    if reason=='debug_unavailable' then r.debug={info=false}
    elseif reason=='debug_wrong_stack' then r.debug={info=function()return function()end end} end
    local ball,part=f.ball(1,v(0,12,-13));f.controllers.BallController.ActiveBalls[1].Velocity=v(0,-200,0)
    initialize(r)(c);f.fire('autoreceivetrigger','Hitbox');f.fire('autoreceive',true);c.S.RunService.Heartbeat:Fire(1/15)
    check(#f.registrations==1 and #f.sent==0,'control prepares native action: '..reason)
    f.time=.025;f.place(part,v(0,6,-13))
    if reason=='disable' then f.fire('autoreceive',false)
    elseif reason=='own_team' then f.hit(f.blue,f.teammate)
    elseif reason=='air' then f.localHum.FloorMaterial=r.Enum.Material.Air
    elseif reason=='ended' then f.storage:SetAttribute('IsBallInPlay',false)
    elseif reason=='stunned' then f.flags.stunned=true
    elseif reason=='expired' then f.time=.31 end
    c.S.RunService.RenderStepped:Fire(1/15)
    check(#f.sent==0,'new polling cannot bypass native validity or unsupported callback: '..reason)
    if reason=='debug_unavailable' or reason=='debug_wrong_stack' then
        f.resumeNative();check(#f.sent==1,'unsupported introspection keeps the original native loop working: '..reason)
    end
    f.fire('autoreceive',false);f.resumeNative();c.maid:Clean()
end
print('RECEIVE_HIGH_V74_CHECKS',checks,'MISMATCH',0)
