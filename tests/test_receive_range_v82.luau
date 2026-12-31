local fixture=require('./support/receive_fixture')
local initialize=require('../luau/features/autoreceive')
local createRange=require('../luau/features/receive_range')
local checks=0
local function check(value,message)assert(value,message);checks+=1 end
local function world(position)
    local f,c=fixture();f.model,f.part=f.ball(1,position and position(f.runtime.Vector3.new)or nil)
    initialize(f.runtime)(c);f.fire('autoreceive',true)
    return f,c
end
do
    local f,c=world(function(v)return v(10,3,-10)end);local v=f.runtime.Vector3.new
    check(c.ui.options.autoreceivetrigger.Value=='Range','range is the default trigger')
    check(c.ui.options.autoreceiverange.Value==20 and c.ui.options.autoreceiveleadtime.Value==.3,'legacy range and lead defaults are restored')
    f.frame(.1);check(#f.actions==0 and f.queryCount==0,'distant stationary ball does not open receive or run bounds queries')
    f.fire('autoreceiveleadtime',.1);f.place(f.part,v(8,3,-10));f.frame(.1)
    check(#f.actions==0,'0.10s anticipation waits when arrival is 0.40s away')
    f.fire('autoreceiveleadtime',.5);f.place(f.part,v(7.98,3,-10));f.frame(.001)
    check(#f.actions==1 and #f.sent==0,'live slider increase opens the action before any real hitbox contact')
    check(c.receivePerformance().last_requested_lead_ms>398,'report records the requested range lead')
    check(c.receivePerformance().candidate_passes==0,'range trigger skips the hitbox candidate/trajectory scanner')
    f.place(f.part,v(0,3,-13));f.frame(.01)
    check(#f.sent==1 and f.sent[1].Move=='Set','actual contact still uses the native receive action')
end
for _,move in {'Set','Bump'}do
    local f,c=world(function(v)return v(0,8,-10)end)
    f.fire('autoreceivemove',move);f.fire('autoreceivepower',27);f.frame()
    check(#f.actions==1 and #f.sent==0,'near high ball opens '..move..' without claiming contact')
    check(f.registrations[1].Charge==(move=='Bump'and 0 or .27),'native action receives configured Set charge or minimum Bump charge')
    f.place(f.part,f.runtime.Vector3.new(0,3,-13));f.frame()
    check(#f.sent==1 and f.sent[1].Charge==(move=='Bump'and 0 or .27),'native hit preserves the selected charge')
end
for _,reason in {'teammate','self','no_team','stunned','busy','serving','cooldown','dead','jump','ball_out'}do
    local f,c=world()
    if reason=='teammate'then f.hit(f.blue,f.teammate)
    elseif reason=='self'then f.hit(f.blue,c.LP)
    elseif reason=='no_team'then c.LP.Team=nil
    elseif reason=='dead'then f.localHum.Health=0
    elseif reason=='jump'then f.localHum.Jump=true
    elseif reason=='ball_out'then f.storage:SetAttribute('IsBallInPlay',false)
    else f.flags[reason]=true end
    f.frame();check(#f.actions==0,'range trigger preserves eligibility: '..reason)
end
do
    local f,c=world(function(v)return v(0,3,1)end)
    f.frame(.1);f.place(f.part,f.runtime.Vector3.new(0,3,-2));f.frame(.1)
    check(#f.actions==1 and #f.sent==0,'range can prepare for an incoming ball across the net without granting a hit')
end
do
    local f,c=world(function(v)return v(6,3,-10)end)
    f.fire('autoreceiverange',3);f.frame();check(#f.actions==0,'range slider is enforced even inside the legacy near radius')
    f.fire('autoreceiverange',20);f.frame();check(#f.actions==1,'range changes take effect without reexecuting the hub')
    f.fire('autoreceive',false);f.place(f.part,f.runtime.Vector3.new(0,3,-13));f.frame()
    check(#f.sent==0,'disable cancels a range-prepared action before contact')
end
do
    local f,c=world(function(v)return v(6,3,-10)end)
    f.frame();check(#f.actions==1,'range opens a receive at the side of the character')
    f.fire('autoreceivetrigger','Hitbox');f.progress()
    check(c.receivePerformance().trigger=='Hitbox'and #f.sent==0,'changing trigger cancels the pending range action')
    f.frame(.5);check(#f.actions==1,'hitbox mode retains its original directional candidate gate')
    f.fire('autoreceivetrigger','Range');f.frame(.01);check(#f.actions==2,'switching back to range is immediately usable')
end
do
    local f,c=world(function(v)return v(5,3,-10)end)
    f.frame();f.frame(.1);check(#f.actions==1,'one pending action is shared by Heartbeat and RenderStepped')
    f.frame(.21);check(#f.actions==1,'legacy minimum interval prevents immediate retry after expiry')
    f.frame(.05);check(#f.actions==2,'range can retry after the native action expires and the minimum interval elapses')
end
-- Numeric/geometry boundaries independent from native contact prediction.
for _,fps in {15,30,60,144}do
    for _,direction in {{1,0,0},{-1,0,0},{0,1,0},{.6,.8,0},{.6,.4,.69}}do
        local f,c=fixture();local v=f.runtime.Vector3.new;local api=createRange(f.runtime)
        local axis=v(table.unpack(direction)).Unit;local root=f.localRoot.Position
        local ball,part=f.ball(1,root+axis*18);api.candidates(c.LP.Character,{ball})
        f.time+=1/fps;f.place(part,root+axis*(18-30/fps))
        api.leadTime=.1;check(#api.candidates(c.LP.Character,{ball})==0,'short lead waits for distant approach at '..fps..'fps')
        api.leadTime=.8;check(#api.candidates(c.LP.Character,{ball})==1,'long lead detects high/diagonal/side approach at '..fps..'fps')
        api.invalidate(ball);check(#api.candidates(c.LP.Character,{ball})==0,'new touch drops old trajectory samples')
    end
end
do
    local f,c=fixture();local api=createRange(f.runtime);local v=f.runtime.Vector3.new
    local ball,part=f.ball(1,v(0,30,-10));local box=f.runtime.Instance.new('Part',ball);box.Name='HITBOX.BALL';box.Position=f.localRoot.Position
    check(#api.candidates(c.LP.Character,{ball})==0,'helper hitbox overlapping player does not replace physical ball distance')
    f.place(part,v(0,3,-16));api.leadTime=0
    check(#api.candidates(c.LP.Character,{ball})==1,'zero prediction retains the documented immediate near fallback')
    f.place(part,v(0/0,3,-16));check(#api.candidates(c.LP.Character,{ball})==0,'invalid coordinates do not open an action')
end
print('RECEIVE_RANGE_V82_CHECKS',checks,'MISMATCH',0)
