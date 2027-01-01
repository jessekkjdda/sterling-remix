-- Current live path: shared Back solver, native tilt, two destination regions.
-- Native game/engine/network/device boundaries are simulated, not real match accuracy.
local setup=require('./support/sharp_wire_fixture')
local checks,shots,contacts=0,0,0
local function check(value,message)assert(value,message);checks+=1 end
local function same(a,b)return(a-b).Magnitude<1e-8 end
local function target(r,sign,side,mode,depth,inset,margin)
    local radius=1.2835;local z
    if mode=='Back corners'then z=40-math.clamp(inset,radius+.5,40/3-radius-.25)
    else z=math.clamp(depth,2.5335,40/3-radius-.25)end
    return r.Vector3.new(side*(20-math.max(margin,radius+.5)),radius,sign*z)
end
local function net()return{x=0,z=0,halfWidth=21.2835,halfDepth=1.5335,top=11.2935}end
local function expected(f,origin,point,gravity,speed,dt)
    return require('../luau/features/corner_trajectory')(f.runtime).solve(origin,point,speed or 100,gravity or 17,dt or 1/60,net())
end
for _,mode in {'Sharp cut','Back corners'}do for _,team in {1,2}do for _,lane in {'Left','Right'}do for _,mobile in {false,true}do
    local f,c,packet,part=setup({team=team,lane=lane,mobile=mobile});local r=f.runtime;local v=r.Vector3.new
    local sign=team==1 and 1 or -1;local side=lane=='Right'and -sign or sign
    f.place(part,part.Position+v(0,2,0))
    f.fire('autocornerreach',mode);f.fire('autocornersharptargets',true)
    local camera,root=c.S.Workspace.CurrentCamera.CFrame,f.localRoot.CFrame
    local point=target(r,sign,side,mode,10,2,2)
    for _,fps in {30,60,144}do for _,input in {v(0,0,0),v(-1,0,0),v(1,0,0),v(0,0,-1),v(.6,0,.8)}do
        f.manualWorldInput=input
        for _=1,math.ceil(fps/30)+1 do f.frame(1/fps)end
        for _,special in {0,.5,.98}do
            local p=packet();p.SpecialCharge=special;p.Charge=.8;local original=table.clone(p)
            local result=expected(f,part.Position,point,17,100,1/fps)
            local ok,out,empty,tag,last=f.invoke(p)
            check(result and ok and out=='native-server'and empty==nil and tag=='native-tag'and last==42,'both modes keep the Back solver and native return tuple')
            check(same(p.LookVector,result.direction)and same(p.Direction,result.direction),'Sharp and Back use the same calculation with different destination regions')
            for key,value in pairs(original)do if key~='LookVector'and key~='Direction'then check(p[key]==value,'native packet field retained: '..key)end end
            check(f.controls.moveFunction==f.nativeMove and same(f.localHum.MoveDirection,input),'native movement is never replaced or continuously driven by either mode')
            check(same(p.TiltDirection,input+v(0,1,0))and f.tiltPhysics._handleTilt==f.nativeTiltOriginal,'actual native tilt is preserved for neutral, lateral, diagonal and backward inputs')
            check(c.S.Workspace.CurrentCamera.CFrame==camera and f.localRoot.CFrame==root,'no camera write or airborne root rotation')
            check(c.autoSharpAim==nil and c.autoCornerStats.automaticTiltControl==false and c.autoCornerStats.nativeInputFrames==0,'old Sharp movement controller and priority path are absent')
            shots+=1
        end
    end end
    local folder=c.S.Workspace:FindFirstChild(c.tag..'_SharpTargets')
    for _,point in ipairs(folder:GetChildren())do
        local z=point.Position.Z*sign
        check(mode=='Sharp cut'and z>0 and z<40/3 or mode=='Back corners'and z>80/3 and z<40,'preview is short for Sharp and deep for Back')
    end
    c.maid:Clean()
end end end end
-- Independent depth controls stay in their own region and cannot move the other mode.
for _,team in {1,2}do
    local f,c,packet,part=setup({team=team});local r=f.runtime;local sign=team==1 and 1 or -1
    f.fire('autocornersharpdepth',8.5);f.fire('autocornerbackinset',4);f.fire('autocornersharpmargin',3);f.fire('autocornersharptargets',true);f.frame(1/30)
    for _,mode in {'Sharp cut','Back corners','Sharp cut'}do
        f.fire('autocornerreach',mode);f.frame(1/30)
        local folder=c.S.Workspace:FindFirstChild(c.tag..'_SharpTargets')
        for _,point in ipairs(folder:GetChildren())do
            local side=point.Position.X>0 and 1 or -1
            check(same(point.Position,target(r,sign,side,mode,8.5,4,3)),'switching modes restores its own depth without sharing near/far placement')
        end
    end
    f.fire('autocornerreach','Back corners');f.fire('autocornersharpdepth',3);f.frame(1/30)
    for _,point in ipairs(c.S.Workspace:FindFirstChild(c.tag..'_SharpTargets'):GetChildren())do
        check(math.abs(point.Position.Z-sign*36)<1e-8,'Sharp depth cannot pull Back to the first attack line')
    end
    c.maid:Clean()
end
-- The new Sharp works without an available PlayerModule adapter capability.
do
    local f,c,packet=setup();local pm=c.LP.PlayerScripts:FindFirstChild('PlayerModule');pm.moduleValue=nil;f.frame(1/30)
    check(f.invoke(packet())and c.autoCornerStats.aimed==1 and f.controls.moveFunction==f.nativeMove,'missing input-adapter capability cannot disable the Back-based Sharp shot')
    c.maid:Clean()
end
-- Original Back speed/gravity calibration is also used by Sharp after a confirmed local spike.
do
    local f,c,packet,part=setup();local r=f.runtime;local v=r.Vector3.new
    local p=packet();f.invoke(p);local flat=v(p.LookVector.X,0,p.LookVector.Z).Unit
    f.nativeBall.Velocity=flat*170+v(0,-20,0);f.nativeBall.GravityMultiplier=1.2
    c.S.Workspace.GetServerTimeNow=function()return 1234 end
    f.storage:SetAttribute('LastHitter',c.LP.Name);f.storage:SetAttribute('LastHitType','Spike');f.storage:SetAttribute('LastHitTimestamp',1234)
    f.frame(1/30);local p2=packet()
    local result=expected(f,part.Position,target(r,1,1,'Sharp cut',10,2,2),17*1.2,math.sqrt(170^2+20^2),1/30)
    check(result and f.invoke(p2)and same(p2.LookVector,result.direction),'Sharp uses the same charge/style speed key and outgoing gravity multiplier as Back')
    c.maid:Clean()
end
-- Both registration orders preserve the same explicit Spike Settings effects as Back.
for _,mode in {'Sharp cut','Back corners'}do for _,order in {'cornerFirst','settingsFirst'}do
    local f,c,packet,part=setup();local r=f.runtime;local v=r.Vector3.new;f.fire('autocorner',false)
    require('../luau/features/spikesettings')(r)(c);f.fire('autocornerreach',mode)
    if order=='cornerFirst'then f.fire('autocorner',true)end
    f.fire('sanju',true);f.fire('redirectspike',true)
    if order=='settingsFirst'then f.fire('autocorner',true)end
    f.manualWorldInput=v(.6,0,.8);f.frame(1/30);f.frame(1/30)
    local p=packet();local native=p.TiltDirection;local move=p.MoveDirection
    local result=expected(f,part.Position,target(r,1,1,mode,10,2,2),17,100,1/30)
    check(f.invoke(p)and #f.wire==1 and same(p.LookVector,result.direction),'corner direction wins with one native send in either hook order')
    check(same(p.TiltDirection,v(native.X*1.35,native.Y,native.Z*1.35))and p.MoveDirection==move,'explicit Sanju/Redirect behavior matches the existing Back path in either mode')
    c.maid:Clean()
end end
for _,change in {'ball','camera','charge','power','special','tilt','gravity','curve'}do
    local f,c,packet,part=setup();local r=f.runtime;local v=r.Vector3.new
    local p=packet();check(f.invoke(p)and c.autoCornerStats.aimed==1,'valid shot before same-packet cache check')
    local attempts=c.autoCornerStats.attempts;local original=v(0,0,1);p.LookVector=original;p.Direction=nil
    if change=='ball'then f.place(part,part.Position+v(0,2,0))
    elseif change=='camera'then c.S.Workspace.CurrentCamera.CFrame=r.CFrame.lookAt(v(0,20,-20),v(0,20,-40))
    elseif change=='charge'then p.Charge=.5
    elseif change=='power'then p.Power=.6
    elseif change=='special'then p.SpecialCharge=.5
    elseif change=='tilt'then p.TiltDirection=v(.6,1,.8)
    elseif change=='gravity'then f.nativeBall.GravityMultiplier=2
    else f.nativeBall.Target={}end
    local tilt=p.TiltDirection;f.invoke(p)
    check(c.autoCornerStats.attempts==attempts+1 and #f.wire==2 and p.TiltDirection==tilt,'changed contact/charge/tilt/native physics invalidates the same-packet cache immediately')
    if change=='camera'or change=='curve'then check(p.LookVector==original and p.Direction==nil,'invalid fresh context cannot reuse an old aim')
    else
        local result=expected(f,part.Position,target(r,1,1,'Sharp cut',10,2,2),change=='gravity'and 34 or 17,100,1/30)
        check(result and same(p.LookVector,result.direction),'fresh calculation is identical to the unchanged Back solver')
    end
    c.maid:Clean()
end
for _,reason in {'cameraBack','cameraMissing','missingBall','stale','serve','curve','acceleration','jerk','frozen','server'}do
    local f,c,packet=setup();local r=f.runtime;local v=r.Vector3.new;local p=packet();local old=p.LookVector;local tilt=p.TiltDirection
    if reason=='cameraBack'then c.S.Workspace.CurrentCamera.CFrame=r.CFrame.lookAt(v(0,20,-20),v(0,20,-40))
    elseif reason=='cameraMissing'then c.S.Workspace.CurrentCamera=nil
    elseif reason=='missingBall'then p.BallId='unknown'
    elseif reason=='stale'then f.time+=.3
    elseif reason=='serve'then c.LP:SetAttribute('Context_IsServing',true);f.frame(1/30)
    elseif reason=='curve'then f.nativeBall.Target={}
    elseif reason=='acceleration'then f.nativeBall.Acceleration=v(1,0,0)
    elseif reason=='jerk'then f.nativeBall.Jerk=v(1,0,0)
    elseif reason=='frozen'then table.freeze(p)
    else f.serverError=true end
    local ok,message=f.invoke(p);check(#f.wire==1,'native fallback never loses or duplicates an original send')
    if reason=='server'then check(not ok and tostring(message):find('native%-server%-error')~=nil,'server errors remain native')
    else check(ok and p.LookVector==old and p.TiltDirection==tilt,'unsupported contexts retain the native packet')end
    c.maid:Clean()
end
-- Real native contact eligibility remains equal to manually using the same input.
for _,kind in {'Motor6D','AnimationConstraint'}do
    local f,c,packet,part=setup({jointKind=kind});local r=f.runtime;local v=r.Vector3.new
    f.definition.Offset=r.CFrame.new(0,4,-3);f.definition.Size=v(6,6,6)
    for _,input in {v(0,0,0),v(1,0,0),v(-1,0,0),v(0,0,-1),v(.6,0,.8)}do
        f.manualWorldInput=input
        for _,x in {-4,0,4}do for _,y in {1,4,7}do for _,z in {-7,-1,1}do
            f.fire('autocorner',true);f.place(part,f.localRoot.CFrame*v(x,y,z));f.frame(1/30)
            local auto=f.client.new({MovementName='Spike',Hitbox=f.definition,Ball=f.cornerBall,Charge=1})
            local actual=auto.tryCollidingWithBall()
            if actual then
                contacts+=1;local before=#f.wire;local p=packet();local native=p.TiltDirection
                check(f.invoke(p)and #f.wire==before+1 and p.TiltDirection==native,'every real native contact forwards exactly once with unchanged tilt')
            end
            auto.destroy();f.fire('autocorner',false);f.frame(1/30)
            local manual=f.client.new({MovementName='Spike',Hitbox=f.definition,Ball=f.cornerBall,Charge=1})
            check(manual.tryCollidingWithBall()==actual,'hub does not change native contact eligibility for the same manual tilt')
            check(f.controls.moveFunction==f.nativeMove and f.tiltPhysics._handleTilt==f.nativeTiltOriginal,'manual movement and native tilt function ownership remain intact')
            manual.destroy()
        end end end
    end
    c.maid:Clean()
end
check(contacts>0,'native contact matrix contains actual overlaps')
print('CORNER_NATIVE_V91_CHECKS',checks,'MISMATCH',0,'SHOTS',shots,'CONTACTS',contacts)
