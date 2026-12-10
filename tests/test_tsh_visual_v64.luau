local fixture=require('./support/tsh_visual_fixture')
local createLock=require('../luau/features/tsh_bar_lock')
local createVisual=require('../luau/features/tsh_bar_visual')
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
for _,fps in {30,60,144,240} do
    local a,ac=fixture();local b,bc=fixture()
    local al,bl=createLock(a.runtime)(ac),createLock(b.runtime)(bc)
    al.SetEnabled(true);bl.SetEnabled(true)
    local visual=createVisual(a.runtime)(ac);visual.SetEnabled(true)
    local writesA,writesB=a.inputWrites,b.inputWrites
    local function frames(seconds)
        local error=0
        for _=1,math.ceil(seconds*fps) do
            a.frame(1/fps);b.frame(1/fps)
            error=math.max(error,math.abs(a.native.ChargeSpring()-b.native.ChargeSpring()))
            check(a.native.Charge()==b.native.Charge() and a.spring.Speed==b.spring.Speed,'visual keeps every gameplay goal and speed identical')
        end
        check(error<1e-10 and a.inputWrites-writesA==b.inputWrites-writesB and a.outputWrites==0,'visual never changes real spring output or input writes')
    end
    local function velocity(x,z)
        for _,f in {a,b} do f.root.AssemblyLinearVelocity=f.runtime.Vector3.new(x,0,z) end
    end
    velocity(0,-16);frames(3)
    check(a.gradient.Offset.X>.49,'normal visual reaches full from sustained running')
    velocity(16,0);frames(.25)
    check(a.gradient.Offset.X+.5<a.native.ChargeSpring()-.2,'visual turn penalty stays native while real loss stays reduced')
    frames(3);velocity(0,0);frames(.3)
    check(a.gradient.Offset.X+.5<a.native.ChargeSpring()-.15,'idle HUD drains normally while gameplay keeps reduced loss')
    frames(4)
    check(a.gradient.Offset.X<-.499 and a.native.ChargeSpring()<.01,'both can eventually empty')
    for _,f in {a,b} do f.humanoid.FloorMaterial=f.runtime.Enum.Material.Air end
    frames(.7)
    check(a.gradient.Offset.X<-.49 and a.native.ChargeSpring()>.7,'air gain remains real but does not appear in native visual')
    for _,f in {a,b} do f.native.Debounce=123;f.native:UpdateSpring({Speed=.8});f.gameCharge(0) end
    frames(.5)
    check(a.native.Debounce==123 and a.spring.Speed==.8,'cooldown is never changed by presentation')
    local shown=a.gradient.Offset.X;a.gradient.Offset=a.runtime.Vector2.new(.123,0)
    check(a.gradient.Offset.X==shown,'late native property writes do not replace visual value')
    visual.SetEnabled(false)
    check(math.abs(a.gradient.Offset.X-(a.native.ChargeSpring()-.5))<1e-10,'disable immediately restores real HUD')
    a.gradient.Offset=a.runtime.Vector2.new(.123,0)
    check(a.gradient.Offset.X==.123,'disable disconnects gradient writer')
    visual.SetEnabled(true);frames(.1);ac.maid:Clean();bc.maid:Clean()
    a.gradient.Offset=a.runtime.Vector2.new(.321,0)
    check(a.gradient.Offset.X==.321,'unload releases the visual writer')
end
-- Saved toggle IDs still select one gameplay owner; only normal mode owns the visual.
do
    local f,ctx=fixture();require('../luau/features/spikesettings')(f.runtime)(ctx)
    local normal,legit=ctx.ui.toggles.maxcharge,ctx.ui.toggles.maxchargelegit
    normal:fire(true);for _=1,10 do f.frame(.1) end
    local shown=f.gradient.Offset.X;f.gradient.Offset=f.runtime.Vector2.new(.123,0)
    check(f.gradient.Offset.X==shown and normal.Value,'saved normal toggle enables presentation')
    legit:fire(true);f.drain()
    f.gradient.Offset=f.runtime.Vector2.new(.123,0)
    check(not normal.Value and legit.Value and f.gradient.Offset.X==.123,'Legit switch stops presentation')
    normal:fire(true);f.drain();f.frame(.1)
    check(normal.Value and not legit.Value,'normal switch preserves exclusive mode selection')
    normal:fire(false);f.gradient.Offset=f.runtime.Vector2.new(.321,0)
    check(f.gradient.Offset.X==.321,'normal disable removes presentation')
    ctx.maid:Clean()
end
print('TSH_VISUAL_V64_CHECKS',checks,'MISMATCH',0)
