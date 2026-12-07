local create=require('../luau/features/tsh_bar_lock')
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
for _,rate in {30,60,144,240} do
    local f,ctx=require('./support/tsh_fixture')()
    local api=create(f.runtime)(ctx);local n=f.native;local dt=1/rate
    local original=n.BindToMovement
    local function frames(seconds) for _=1,math.ceil(seconds*rate) do f.step(dt) end end
    api.SetEnabled(true);frames(.3)
    check(n.Charge()==0 and n.ChargeSpring()==0,'standing at enable does not grant charge')
    f.root.AssemblyLinearVelocity=f.runtime.Vector3.new(0,0,-16)
    for i=1,rate do
        f.step(dt)
        local t=i*dt;local expected=1-(1+4*t)*math.exp(-4*t)
        assert(math.abs(n.ChargeSpring()-expected)<1e-8,'native-speed charging curve')
    end
    check(f.spring.Speed==4 and f.spring.Damping==1,'charging retains the special spring parameters')
    frames(2);local full=n.ChargeSpring()
    f.root.AssemblyLinearVelocity=f.runtime.Vector3.new(16,0,0)
    local minimum=full
    for _=1,math.ceil(.8*rate) do f.step(dt);minimum=math.min(minimum,n.ChargeSpring()) end
    check(minimum<full-.001 and minimum>full-.10,'turn reduces charge slightly without wiping it')
    frames(2);full=n.ChargeSpring()
    f.root.AssemblyLinearVelocity=f.runtime.Vector3.zero
    for _=1,math.max(1,math.floor(.06*rate)) do f.step(dt) end
    f.humanoid.Jump=true;f.humanoid.WalkSpeed=0;f.step(dt)
    f.humanoid.FloorMaterial=f.runtime.Enum.Material.Air
    frames(.8)
    check(n.ChargeSpring()>full-.001,'brief stop and standing jump retain full charge')
    f.humanoid.Jump=false;f.humanoid.FloorMaterial=f.runtime.Enum.Material.Ground;f.humanoid.WalkSpeed=16
    local previous=n.ChargeSpring();local intermediate=false
    for _=1,math.ceil(.7*rate) do
        f.step(dt);local value=n.ChargeSpring()
        assert(previous-value<.5,'ground idle never erases the entire output in one frame')
        intermediate=intermediate or value>.05 and value<.9;previous=value
    end
    check(intermediate and previous<.01,'continued ground idle drains rapidly and smoothly')
    local refreshes=f.refreshes
    ctx.LP:SetAttribute('Context_IsServing',true);frames(.1)
    local stock=f.stockSteps
    check(stock>0 and f.refreshes==refreshes,'serve hands over the movement connection without special refresh')
    ctx.LP:SetAttribute('Context_IsHitting',true);ctx.LP:SetAttribute('Context_IsServing',false);frames(.1)
    check(f.stockSteps>stock,'the second serving phase remains native')
    ctx.LP:SetAttribute('Context_IsHitting',false);frames(.1)
    check(f.refreshes==refreshes,'serve resume does not tear down the special')
    api.SetEnabled(false)
    check(n.BindToMovement==original and f.spring.Speed==4,'disable restores the native method and spring')
    check(f.outputWrites==0,'feature never assigns the spring output directly')
    api.Destroy();ctx.maid:Clean()
end
-- Lifecycle ownership, alternate jump signals and cooldown are separate from turn policy.
for _,signal in {'intent','attribute','state','air'} do
    local f,ctx=require('./support/tsh_fixture')();local r=f.runtime
    local api=create(r)(ctx);api.SetEnabled(true)
    f.root.AssemblyLinearVelocity=r.Vector3.new(0,0,-16)
    for _=1,180 do f.step(1/60) end
    local before=f.native.ChargeSpring();f.root.AssemblyLinearVelocity=r.Vector3.zero
    if signal=='intent' then f.humanoid.Jump=true;f.step(1/60);f.humanoid.FloorMaterial=r.Enum.Material.Air
    elseif signal=='attribute' then f.character:SetAttribute('Jumping',true)
    elseif signal=='state' then f.humanoid:ChangeState(r.Enum.HumanoidStateType.Jumping)
    else f.humanoid.FloorMaterial=r.Enum.Material.Air end
    f.humanoid.WalkSpeed=0
    for _=1,30 do f.step(1/60) end
    check(f.native.ChargeSpring()>before-.001,'each early/native airborne signal protects the charge')
    f.native.Debounce=123;f.native.Charge(0);f.native:UpdateSpring({Speed=.8})
    for _=1,30 do f.step(1/60) end
    check(f.native.Debounce==123 and f.native.Charge()==0 and f.spring.Speed==.8,'native cooldown target, speed and token are preserved')
    api.Destroy();ctx.maid:Clean()
end
do
    local f,ctx=require('./support/tsh_fixture')();local r=f.runtime
    local api=create(r)(ctx);api.SetEnabled(true)
    f.root.AssemblyLinearVelocity=r.Vector3.new(0,0,-16)
    for _=1,180 do f.step(1/60) end
    f.root.AssemblyLinearVelocity=r.Vector3.zero;f.humanoid.Jump=true
    for _=1,60 do f.step(1/60) end
    check(f.native.ChargeSpring()<.01,'a held jump request that never leaves the ground cannot preserve charge indefinitely')
    api.Destroy();ctx.maid:Clean()
end
for _,speed in {1,16} do
    local f,ctx=require('./support/tsh_fixture')();local r=f.runtime
    ctx.S.Workspace.CurrentCamera.CFrame=r.CFrame.Angles(math.pi/2,0,0)
    local api=create(r)(ctx);api.SetEnabled(true)
    f.root.AssemblyLinearVelocity=r.Vector3.new(0,0,-speed)
    for i=1,60 do
        f.step(1/60);local t=i/60
        local expected=(speed/16)*(1-(1+4*t)*math.exp(-4*t))
        assert(math.abs(f.native.ChargeSpring()-expected)<1e-8,'vertical camera and slow movement retain the native charge curve')
    end
    check(f.native.Charge()>0,'an unclassified camera-relative direction is not a physical stop')
    api.Destroy();ctx.maid:Clean()
end
print('TSH_CHARGE_V58_CHECKS',checks,'MISMATCH',0)
