-- Regression: new opposing data between renders must arm on Heartbeat.
local fixture=require('./support/receive_fixture')
local initialize=require('../luau/features/autoreceive')
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
for _,fps in ipairs({15,20,30,60,144,240}) do
    for _,mode in ipairs({'Set','Bump'}) do
        for _,timing in ipairs({'Classic','Adaptive'}) do
            local f,c=fixture();local r=f.runtime;local v,cf=r.Vector3.new,r.CFrame.new
            c.S.Stats.Network={ServerStatsItem={['Data Ping']={GetValue=function() return 90 end}}}
            f.localRoot.CFrame=cf(0,3,-1);f.localRoot.Position=f.localRoot.CFrame.Position
            local bump={Offset=cf(0,-1,-3),Size=v(10,6,6),Custom={},DebugColor=r.Color3.fromRGB(255,255,255)}
            local get=f.nativeHitbox.get
            f.nativeHitbox.get=function(spec) if spec.MoveId=='Bump' then return bump end;return get(spec) end
            local top=mode=='Bump' and 6 or 7
            local start=v(0,top+300*math.min(.005,.5/fps),-1)
            local ball,part=f.ball(1,start)
            f.storage:SetAttribute('LastHitTeam',f.blue.Name);f.storage:SetAttribute('LastHitter',f.teammate.Name)
            initialize(r)(c);f.fire('autoreceivetrigger','Hitbox');f.fire('autoreceivemove',mode);f.fire('autoreceivetiming',timing)
            f.fire('autoreceivepower',37);f.fire('autoreceive',true)
            c.S.RunService.RenderStepped:Fire(1/fps);f.progress()
            check(#f.registrations==0,'no receive before an attributed opposing touch')

            f.time=.001;f.hit(f.red,f.enemy,'Spike')
            f.controllers.BallController.ActiveBalls[1].Velocity=v(0,-300,0)
            c.S.RunService.Heartbeat:Fire(1/fps);f.progress()
            check(#f.registrations==1,'incoming near-net spike prepares on Heartbeat before another render: '..timing..' '..mode)
            check(#f.sent==0,'early native key is preparation only, without future contact')
            check(f.registrations[1].BallId==1 and f.registrations[1].Move==mode,'Heartbeat keeps the selected native move and target')
            check(f.registrations[1].Charge==(mode=='Bump' and 0 or .37),'Set slider and minimum Bump charge are preserved')
            local candidates=c.receivePerformance().candidate_passes

            f.time+=.001;c.S.RunService.RenderStepped:Fire(1/fps);f.progress()
            check(#f.registrations==1 and #f.sent==0,'second phase does not duplicate a pending receive')
            check(c.receivePerformance().candidate_passes==candidates,'pending action still avoids a second candidate scan')
            f.place(part,v(0,3,-4));f.frame(1/fps)
            check(#f.sent==1 and #f.registrations==1,'actual contact sends once across both phases')
            check(f.sent[1].Move==mode and f.sent[1].Charge==(mode=='Bump' and 0 or .37),'real receive retains native move and charge')
            for _=1,3 do f.frame(1/fps) end
            check(#f.sent==1 and #f.registrations==1,'remaining overlap cannot produce duplicate receives')

            f.fire('autoreceive',false)
            local steps=c.receivePerformance().steps
            f.hit(f.red,f.enemy,'Spike');f.frame(1/fps)
            check(c.receivePerformance().steps==steps and #f.registrations==1,'turning off disconnects both phases')
            for _,signal in ipairs({c.S.RunService.Heartbeat,c.S.RunService.RenderStepped}) do
                for _,callback in ipairs(signal.callbacks) do check(not callback[2].Connected,'owned phase listener is cleaned') end
            end
            c.maid:Clean();f.progress()
        end
    end
end
print('RECEIVE_HEARTBEAT_V70_CHECKS',checks,'MISMATCH',0)
