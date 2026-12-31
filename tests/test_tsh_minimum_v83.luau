local fixture=require('./support/tsh_loss_fixture')
local create=require('../luau/features/tsh_bar_minimum')
local checks=0
local function check(value,message)assert(value,message);checks+=1 end
for _,rate in {15,30,60,144,240}do for _,percent in {0,50,80,95,100}do
    local a,c=fixture();local b,bc=fixture();local n=a.native
    local original,charge,bind,update=n.ChargeSpring,n.Charge,n.BindToMovement,n.UpdateSpring
    local api=create(a.runtime)(c);api.SetPercent(percent);api.SetEnabled(true)
    local curveError,mappedError=0,0;local parametersMatch=true;local sawBoost,sawRelease=false,false
    for tick=1,rate*10 do
        local running=tick<rate*4 or tick>rate*7
        a.root.AssemblyLinearVelocity=running and a.runtime.Vector3.new(0,0,-16)or a.runtime.Vector3.zero
        b.root.AssemblyLinearVelocity=a.root.AssemblyLinearVelocity
        if tick==rate*2 then a.bodyTurning=true;b.bodyTurning=true end
        if tick==rate*2+3 then a.bodyTurning=false;b.bodyTurning=false end
        a.step(1/rate);b.step(1/rate)
        local base=b.native.ChargeSpring();curveError=math.max(curveError,math.abs(original()-base))
        local expected=base>=percent/100 and 1 or base
        mappedError=math.max(mappedError,math.abs(n.ChargeSpring()-expected))
        if base>=percent/100 then sawBoost=true elseif sawBoost then sawRelease=true end
        parametersMatch=parametersMatch and a.spring.Speed==b.spring.Speed and a.spring.Damping==b.spring.Damping
    end
    check(parametersMatch,'native spring parameters survive every turn/idle frame at '..rate..'fps')
    check(curveError<1e-10,'entire native charge AND discharge curves remain identical at '..rate..'fps/'..percent..'%')
    check(mappedError<1e-10,'only current native output decides threshold mapping')
    if percent>0 and percent<100 then check(sawBoost and sawRelease,'native loss exits boost without a spike or cooldown')end
    check(n.Charge==charge and n.BindToMovement==bind and n.UpdateSpring==update and a.refreshes==1,'native methods and target source stay installed')
    check(a.inputWrites==b.inputWrites and a.outputWrites==b.outputWrites,'Minimum never writes a goal or spring source')
    api.Destroy();check(n.ChargeSpring==original and n.ChargeSpring()==b.native.ChargeSpring(),'disable restores exact native accessor and charge')
    c.maid:Clean();bc.maid:Clean()
end end
do
    local f,c=fixture();local original=f.native.ChargeSpring;local api=create(f.runtime)(c)
    api.SetPercent(95);api.SetEnabled(true)
    for _,value in {.9499,.95,.96,.8,.99,.2,1,.949999}do
        original(value)
        check(f.native.ChargeSpring()==(value>=.95 and 1 or value),'threshold is evaluated immediately on each read without hysteresis or latch')
    end
    original(.8);api.SetPercent(75);check(f.native.ChargeSpring()==1,'lower threshold applies immediately')
    api.SetPercent(90);check(f.native.ChargeSpring()==.8,'raising threshold releases immediately')
    api.SetPercent(100);original(1);check(f.native.ChargeSpring()==1,'exact full native charge meets 100%')
    local later=function()return .37 end;f.native.ChargeSpring=later;api.Destroy()
    check(f.native.ChargeSpring==later,'cleanup preserves a later source owner');c.maid:Clean()
end
for _,reason in {'serve','hitting','dead','hidden','style','cooldown','unloaded'}do
    local f,c=fixture();local original=f.native.ChargeSpring;local api=create(f.runtime)(c);api.SetPercent(80);api.SetEnabled(true)
    original(.9);check(f.native.ChargeSpring()==1,'eligible TSH charge boosts')
    if reason=='serve'then c.LP:SetAttribute('Context_IsServing',true)
    elseif reason=='hitting'then c.LP:SetAttribute('Context_IsHitting',true)
    elseif reason=='dead'then f.humanoid.Health=0
    elseif reason=='hidden'then f.native.ChargeVisibility(false)
    elseif reason=='style'then f.native.Special({Id='Other',Metadata={Spring={Speed=4,Damping=1}}})
    elseif reason=='cooldown'then f.native.Debounce=123
    else c.unloaded=true end
    check(f.native.ChargeSpring()==.9,'native value returns immediately in inactive state: '..reason)
    api.Destroy();c.maid:Clean()
end
for _,reverse in {false,true}do
    local f,c=require('./support/tsh_visual_fixture')();local original=f.native.ChargeSpring
    f.native.Special().Metadata.BarImage={Reverse=reverse}
    local api=create(f.runtime)(c);api.SetPercent(80);api.SetEnabled(true)
    for _,value in {.2,.85,.95,.79,.4,.9,.1}do
        original(value)
        -- Simulate the native reactive HUD reading its captured original source.
        f.gradient.Offset=f.runtime.Vector2.new(reverse and .5-value or value-.5,0)
        local mapped=value>=.8 and 1 or value
        check(math.abs(f.gradient.Offset.X-(reverse and .5-mapped or mapped-.5))<1e-10,'HUD tracks the same live threshold in both fill directions')
        check(original()==value,'HUD never feeds its full display into native charge')
    end
    original(.85);c.S.RunService.Heartbeat:Fire(1/60)
    local replacement=f.buildHud();c.LP.PlayerGui.DescendantAdded:Fire(replacement);replacement.Offset=f.runtime.Vector2.new(0,0)
    check(math.abs(replacement.Offset.X-(reverse and -.5 or .5))<1e-10,'replacement HUD is discovered without changing the native controller')
    api.SetEnabled(false)
    check(math.abs(f.gradient.Offset.X-(reverse and -.35 or .35))<1e-10,'disable restores real native HUD percentage')
    check(f.native.ChargeSpring==original,'HUD cleanup restores native getter')
    c.maid:Clean()
end
print('TSH_MINIMUM_V83_CHECKS',checks,'MISMATCH',0)
