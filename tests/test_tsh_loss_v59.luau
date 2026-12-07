local fixture=require('./support/tsh_loss_fixture')
local create=require('../luau/features/tsh_bar_lock')
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
for _,rate in {30,60,144,240} do
    local a,ac=fixture();local b,bc=fixture();local n=a.native
    local bind,charge,refresh=n.BindToMovement,n.Charge,a.refreshes
    local api=create(a.runtime)(ac);api.SetEnabled(true)
    local dt=1/rate
    local function both() a.step(dt);b.step(dt) end
    local function move(f,x,z) f.root.AssemblyLinearVelocity=f.runtime.Vector3.new(x,0,z) end
    check(n.BindToMovement==bind and n.Charge==charge and a.refreshes==refresh,'original movement and target cell remain installed')
    move(a,0,-16);move(b,0,-16);local error=0
    for _=1,rate*3 do both();error=math.max(error,math.abs(n.ChargeSpring()-b.native.ChargeSpring())) end
    check(error<1e-8 and a.nativeSteps==rate*3,'only the game charges, with the exact original spring curve')
    for _,f in {a,b} do f.humanoid.FloorMaterial=f.runtime.Enum.Material.Air;move(f,0,0) end
    for _=1,rate do both();error=math.max(error,math.abs(n.ChargeSpring()-b.native.ChargeSpring())) end
    check(error<1e-8,'jump feedback and native air handling stay unchanged')
    for _,f in {a,b} do f.humanoid.FloorMaterial=f.runtime.Enum.Material.Ground;move(f,0,-16) end
    for _=1,rate*2 do both() end
    local full=n.ChargeSpring();move(a,16,0);move(b,16,0)
    local amin,bmin=full,b.native.ChargeSpring()
    for _=1,math.ceil(.7*rate) do both();amin=math.min(amin,n.ChargeSpring());bmin=math.min(bmin,b.native.ChargeSpring()) end
    check(amin>bmin+.5 and amin<full-.00001,'turn still loses charge but no longer empties it to accept the new direction')
    for _=1,rate*2 do both() end
    full=n.ChargeSpring();amin=full;bmin=b.native.ChargeSpring();move(a,0,0);move(b,0,0)
    for _=1,math.ceil(.3*rate) do both();amin=math.min(amin,n.ChargeSpring());bmin=math.min(bmin,b.native.ChargeSpring()) end
    check(amin>bmin+.5 and amin<full-.01,'idle loss is lower and remains visible internally')
    for _=1,rate*4 do both() end
    check(n.ChargeSpring()<.01,'progress can still be lost entirely')
    check(a.groundWrites==0 and a.outputWrites==0,'ground targets and all spring output remain owned by the game')
    check(a.refreshes==refresh and n.BindToMovement==bind,'native lifecycle remains the owner')
    api.Destroy();ac.maid:Clean();bc.maid:Clean()
end
do
    local f,ctx=fixture();local n=f.native;local original=n.UpdateSpring
    local api=create(f.runtime)(ctx);api.SetEnabled(true)
    f.root.AssemblyLinearVelocity=f.runtime.Vector3.new(0,0,-16)
    for _=1,180 do f.step(1/60) end
    f.bodyTurning=true;f.step(1/60)
    check(n.Charge()==0 and f.spring.Speed==2,'a native body-turn reset is softened without rewriting its target')
    n.Debounce=123;f.spring.Speed=.8;f.gameCharge(0);f.step(1/60)
    check(n.Debounce==123 and f.spring.Speed==.8,'native cooldown parameters remain authoritative')
    api.Destroy()
    check(n.UpdateSpring==original,'disable removes the loss adapter')
    ctx.maid:Clean()
end
for _,rate in {30,60,144,240} do
    local f,ctx=fixture();local n=f.native
    local api=create(f.runtime)(ctx);api.SetEnabled(true)
    f.humanoid.FloorMaterial=f.runtime.Enum.Material.Air;f.humanoid.WalkSpeed=0
    local error=0
    for i=1,math.ceil(.6*rate) do
        f.step(1/rate);local t=i/rate;local expected=1-(1+4*t)*math.exp(-4*t)
        error=math.max(error,math.abs(n.ChargeSpring()-expected))
    end
    check(error<1e-8 and f.inputWrites>0,'requested air gain uses the same native spring speed')
    check(f.groundWrites==0 and f.outputWrites==0,'air gain never grants ground charge or edits the output')
    api.Destroy();ctx.maid:Clean()
end
do
    local a,ac=fixture();local b,bc=fixture();local api=create(a.runtime)(ac);api.SetEnabled(true)
    for _,f in {a,b} do f.root.AssemblyLinearVelocity=f.runtime.Vector3.new(0,0,-16) end
    for _=1,180 do a.step(1/60);b.step(1/60) end
    for _,f in {a,b} do f.root.AssemblyLinearVelocity=f.runtime.Vector3.new(0,0,-8) end
    for _=1,18 do a.step(1/60);b.step(1/60) end
    check(a.native.Charge()==.5 and a.native.ChargeSpring()>b.native.ChargeSpring()+.05,'a lower native movement target loses less progress without changing that target')
    for _=1,240 do a.step(1/60) end
    check(math.abs(a.native.ChargeSpring()-.5)<.01,'lower targets can still take away real progress')
    api.Destroy();ac.maid:Clean();bc.maid:Clean()
end
print('TSH_LOSS_V59_CHECKS',checks,'MISMATCH',0)
