local fixture=require('./support/tsh_loss_fixture')
local create=require('../luau/features/tsh_bar_minimum')
local checks=0
local function check(value,message)assert(value,message);checks+=1 end
for _,rate in {30,60,144,240}do
    for _,percent in {0,50,80,95,100}do
        local a,c=fixture();local b,bc=fixture();local n=a.native
        local original,charge,bind,update=n.ChargeSpring,n.Charge,n.BindToMovement,n.UpdateSpring
        local api=create(a.runtime)(c);api.SetPercent(percent);api.SetEnabled(true)
        a.root.AssemblyLinearVelocity=a.runtime.Vector3.new(0,0,-16);b.root.AssemblyLinearVelocity=b.runtime.Vector3.new(0,0,-16)
        local prior=original();local beforeError=0
        for _=1,rate*4 do
            a.step(1/rate);b.step(1/rate)
            if not c.tshMinimumStats.latched then beforeError=math.max(beforeError,math.abs(original()-b.native.ChargeSpring()))end
        end
        check(beforeError<1e-8,'normal charge curve below threshold at '..rate..'fps/'..percent..'%')
        check(c.tshMinimumStats.latched and n.ChargeSpring()==1,'threshold produces a full native charge reading')
        check(original()>1-1e-5,'native spring also finishes its remaining travel')
        check(n.Charge==charge and n.BindToMovement==bind and n.UpdateSpring==update and a.refreshes==1,'minimum mode preserves native movement, charge cell and spring method')
        a.root.AssemblyLinearVelocity=a.runtime.Vector3.zero
        for _=1,rate do a.step(1/rate)end
        check(n.ChargeSpring()==1,'full latch survives idle loss until consumption')
        api.Destroy();check(n.ChargeSpring==original,'disable restores the original source accessor')
        c.maid:Clean();bc.maid:Clean()
    end
end
do
    local f,c=fixture();local api=create(f.runtime)(c);api.SetPercent(80);api.SetEnabled(true)
    f.root.AssemblyLinearVelocity=f.runtime.Vector3.new(0,0,-16)
    for _=1,180 do f.step(1/60)end
    local boosts=c.tshMinimumStats.boosts
    f.native.Debounce=123;f.gameCharge(0);f.spring.Speed=.8
    for _=1,180 do f.step(1/60)end
    check(not c.tshMinimumStats.latched and c.tshMinimumStats.boosts==boosts,'native consumption/cooldown releases the latch without topping up')
    check(f.native.ChargeSpring()<.8,'consumed charge can actually discharge below threshold')
    f.native.Debounce=false;f.root.AssemblyLinearVelocity=f.runtime.Vector3.new(0,0,-16)
    local passed=false
    for _=1,180 do f.step(1/60);if c.tshMinimumStats.boosts>boosts then passed=true;break end end
    check(passed and f.native.ChargeSpring()==1,'a new natural charge cycle can complete again')
    api.Destroy();c.maid:Clean()
end
for _,reason in {'serve','hitting','dead','hidden','style'}do
    local f,c=fixture();local original=f.native.ChargeSpring;local api=create(f.runtime)(c);api.SetPercent(0);api.SetEnabled(true)
    f.step(1/60)
    if reason=='serve'then c.LP:SetAttribute('Context_IsServing',true);c.LP:GetAttributeChangedSignal('Context_IsServing'):Fire()
    elseif reason=='hitting'then c.LP:SetAttribute('Context_IsHitting',true);c.LP:GetAttributeChangedSignal('Context_IsHitting'):Fire()
    elseif reason=='dead'then f.humanoid.Health=0
    elseif reason=='hidden'then f.native.ChargeVisibility(false)
    else f.native.Special({Id='Other',Metadata={Spring={Speed=4,Damping=1}}})end
    f.step(1/60)
    check(not c.tshMinimumStats.latched,'inactive state releases minimum latch: '..reason)
    check(f.native.ChargeSpring()==original(),'inactive state reads the native output: '..reason)
    api.Destroy();c.maid:Clean()
end
do
    local f,c=fixture();local original=f.native.ChargeSpring;local api=create(f.runtime)(c);api.SetPercent(95);api.SetEnabled(true)
    f.root.AssemblyLinearVelocity=f.runtime.Vector3.new(0,0,-16)
    for _=1,30 do f.step(1/60)end
    check(not c.tshMinimumStats.latched,'high threshold waits while current charge is lower')
    api.SetPercent(10);check(f.native.ChargeSpring()==1,'lowering the threshold takes effect without reload')
    local later=function()return .37 end;f.native.ChargeSpring=later;api.Destroy()
    check(f.native.ChargeSpring==later,'cleanup preserves a later source owner')
    c.maid:Clean()
end
print('TSH_MINIMUM_V83_CHECKS',checks,'MISMATCH',0)
