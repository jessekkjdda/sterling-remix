local fixture=require('./support/receive_fixture')
local create=require('../luau/core/performance')
local initialize=require('../luau/features/autoreceive')
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
do
    local f,c=fixture();local reads=0;local ping=90
    c.S.Stats.Network={ServerStatsItem={['Data Ping']={GetValue=function() reads+=1;return ping end}}}
    local api=create(f.runtime)
    local first=api.lead(1/60,.3)
    check(math.abs(first-.135)<1e-8,'90 ms RTT gets an explicit preparation budget instead of a two-frame horizon')
    for _=1,240 do api.network() end
    check(reads==1,'UI and receive consumers share the network read cache')
    f.time+=.51;ping=200;local nextLead=api.lead(1/60,.3)
    check(reads==2 and api.jitter>0 and nextLead>first and nextLead<.3,'jitter budget is bounded inside native duration')
    f.time+=.51;ping=0/0;api.network();check(api.rtt==.2,'invalid ping cannot poison timing state')
    check(api.lead(1/20,.05)<.05,'short native actions are never extended for latency')
    check(create(table.clone(f.runtime))==api,'adapted UI runtime shares the same sampler')
end
do
    local f,c=fixture();local api=create(f.runtime)
    for _=1,60 do f.time+=1/60;api.frame(1/60) end
    check(api.fps>=59 and api.fps<=61,'FPS is divided by the elapsed sample duration')
    check(not api.snapshot().network_available,'missing statistics are an explicit fallback')
end
do
    local f,c=fixture();local model,part=f.ball(1,f.runtime.Vector3.new(0,3,100))
    local collection=c.S.CollectionService;local added,removed=f.signal('added'),f.signal('removed');local original=collection.GetTagged;local tagReads=0
    function collection:GetTagged(tag) tagReads+=1;return original(self,tag) end
    function collection:GetInstanceAddedSignal() return added end
    function collection:GetInstanceRemovedSignal() return removed end
    initialize(f.runtime)(c);f.fire('autoreceivetrigger','Hitbox');f.fire('autoreceive',true)
    for _=1,20 do f.frame(1/60) end
    check(tagReads==1,'event-supported collection is discovered once instead of twice every frame')
    local metrics=c.receivePerformance();check(metrics.steps==40 and metrics.candidate_passes==40 and metrics.queries==0,'both frame phases preserve the far-ball broad phase without engine collision queries')
    f.render(0);check(c.receivePerformance().steps==41,'render phase remains responsive without a fixed polling delay')
    removed:Fire(model);f.tagged={};f.frame(1/60)
    check(c.receivePerformance().queries==0,'removed balls do not retain a query workload')
    c.maid:Clean();f.progress()
    check(not added.callbacks[1][2].Connected and not removed.callbacks[1][2].Connected,'tag event listeners clean up')
end
do
    local f,c=fixture();local model,part=f.ball(1,f.runtime.Vector3.new(-8,3,-13))
    f.controllers.BallController.ActiveBalls[1].Velocity=f.runtime.Vector3.new(150,0,0)
    initialize(f.runtime)(c);f.fire('autoreceivetrigger','Hitbox');f.fire('autoreceive',true);f.frame(1/60)
    check(#f.actions==1 and #f.sent==0,'test has an active action awaiting contact')
    for _=1,4 do f.frame(.01) end
    -- Each native poll may perform its target-only fallback, but the feature
    -- itself must not run another candidate scan while the action owns the ball.
    check(c.receivePerformance().shape_builds==1,'pending native action shares cached geometry')
    check(c.receivePerformance().candidate_passes==1,'pending action avoids a duplicate trajectory/candidate pass')
    check(c.receivePerformance().steps==10,'Heartbeat and render each remain responsive while candidate scans stay suppressed')
    c.maid:Clean();f.progress()
end
print('PERFORMANCE_V69_CHECKS',checks,'MISMATCH',0)
