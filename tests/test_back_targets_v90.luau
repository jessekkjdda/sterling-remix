-- Current Back targets at the far end, using the original solver and native attack contract.
local setup=require('./support/sharp_wire_fixture')
local checks,shots,assisted=0,0,0
local function check(value,message)assert(value,message);checks+=1 end
local function same(a,b)return(a-b).Magnitude<1e-8 end
local function target(r,sign,side,depth,margin)
    local radius=1.2835
    return r.Vector3.new(side*(20-math.max(margin,radius+.5)),radius,sign*(40-math.clamp(depth,radius+.5,40/3-radius-.25)))
end
local function net()return{x=0,z=0,halfWidth=21.2835,halfDepth=1.5335,top=11.2935}end
local function configure(f,c,depth,margin)
    f.fire('autocornerreach','Back corners');f.fire('autocornerbackinset',depth);f.fire('autocornersharpmargin',margin)
    f.fire('autocornersharptargets',true)
    c.LP:SetAttribute('Gameplay_Style','NonTSHStyle');f.frame(1/60)
end
for _,team in {1,2}do for _,lane in {'Left','Right'}do for _,mobile in {false,true}do
    for _,depth in {3,8.5,12}do for _,margin in {1,2,5}do
        local f,c,packet,part=setup({team=team,lane=lane,mobile=mobile})
        local r=f.runtime;local v=r.Vector3.new;local sign=team==1 and 1 or -1;local side=lane=='Right'and -sign or sign
        configure(f,c,depth,margin)
        local camera,root=c.S.Workspace.CurrentCamera.CFrame,f.localRoot.CFrame
        local point=target(r,sign,side,depth,margin)
        local trajectory=require('../luau/features/corner_trajectory')(r)
        local expected=trajectory.solve(part.Position,point,100,17,1/60,net())
        f.manualWorldInput=v(.6,0,-.8);f.frame(1/60)
        local p=packet();p.BallId=7;p.Charge=.8;p.SpecialCharge=.25
        local original=table.clone(p);local ok,out,empty,tag,last=f.invoke(p)
        check(ok and out=='native-server'and empty==nil and tag=='native-tag'and last==42 and #f.wire==1,'Back preserves one native send and the complete server return tuple')
        if expected then
            assisted+=1
            check(same(p.LookVector,expected.direction)and same(p.Direction,expected.direction),'only the target changes: direction matches the original Back trajectory solver')
        else check(p.LookVector==original.LookVector and p.Direction==original.Direction,'a target unreachable by the existing Back solver keeps the native attack')end
        for key,value in pairs(original)do if key~='LookVector'and key~='Direction'then check(p[key]==value,'native packet field preserved: '..key)end end
        check(c.S.Workspace.CurrentCamera.CFrame==camera and f.localRoot.CFrame==root,'shared target controls never turn the camera or an airborne body')
        check(f.controls.moveFunction==f.nativeMove and same(f.localHum.MoveDirection,f.manualWorldInput),'Back retains native manual tilt/movement rather than starting Sharp input control')
        local folder=c.S.Workspace:FindFirstChild(c.tag..'_SharpTargets');local count=0
        for _,part in ipairs(folder:GetChildren())do
            count+=1;local x=part.Position.X>0 and 1 or -1
            check(same(part.Position,target(r,sign,x,depth,margin)),'preview shows the same shared depth/margin used by Back')
            check(part.Anchored and not part.CanCollide and not part.CanTouch and not part.CanQuery,'preview remains local and non-collidable')
            local label=part:FindFirstChild('Label'):FindFirstChildOfClass('TextLabel')
            check(label.Text:find('Back ',1,true)==1,'Back preview is named for the selected mode')
        end
        check(count==2,'both configured side targets appear in Back mode')
        f.fire('autocornersharpcone',5);f.fire('autocornerpartial',0)
        local other=packet();other.BallId=7;other.Charge=.8;other.SpecialCharge=.25;f.invoke(other)
        check((expected and same(other.LookVector,expected.direction)or not expected and same(other.LookVector,original.LookVector))and other.TiltDirection==p.TiltDirection,'Sharp aim-cone/partial settings cannot change Back firing logic or native tilt')
        shots+=1;c.maid:Clean();check(not folder.Parent,'shared previews are removed on unload')
    end end
end end end
check(assisted==shots,'far-end Back placement matrix stays feasible with the unchanged solver')
for _,team in {1,2}do for _,lane in {'Left','Right'}do
    local f,c,packet,part=setup({team=team,lane=lane,align=true})
    local r=f.runtime;local v=r.Vector3.new;local sign=team==1 and 1 or -1;local side=lane=='Right'and -sign or sign
    configure(f,c,8.5,4);f.ground();f.enterGroundJump()
    local oldTarget=target(r,sign,side,8.5,4);local heading=v(oldTarget.X-f.localRoot.Position.X,0,oldTarget.Z-f.localRoot.Position.Z).Unit
    check(same(f.localRoot.CFrame.LookVector,heading),'grounded Back alignment uses the shared target, including for a non-TSH style')
    f.lift();local aligned=f.localRoot.CFrame
    f.fire('autocornerbackinset',3);f.fire('autocornersharpmargin',6);f.frame(1/60)
    local p=packet();p.BallId=7
    local expected=require('../luau/features/corner_trajectory')(r).solve(part.Position,oldTarget,100,17,1/60,net())
    f.invoke(p)
    check(same(p.LookVector,expected.direction)and f.localRoot.CFrame==aligned,'position edits keep the reserved target for the current jump without an airborne turn')
    local folder=c.S.Workspace:FindFirstChild(c.tag..'_SharpTargets')
    for _,point in ipairs(folder:GetChildren())do
        local x=point.Position.X>0 and 1 or -1
        check(same(point.Position,target(r,sign,x,8.5,4)),'frozen preview agrees with the target used in the locked shot')
    end
    f.ground();f.enterGroundJump();local nextPoint=target(r,sign,side,3,6)
    local nextHeading=v(nextPoint.X-f.localRoot.Position.X,0,nextPoint.Z-f.localRoot.Position.Z).Unit
    check(same(f.localRoot.CFrame.LookVector,nextHeading),'updated depth/margin apply on the next grounded jump')
    c.maid:Clean()
end end
-- Outgoing native velocity still calibrates Back's speed/gravity key as before.
do
    local f,c,packet,part=setup();local r=f.runtime;local v=r.Vector3.new
    configure(f,c,8.5,3);local p=packet();p.BallId=7;f.invoke(p)
    local flat=v(p.LookVector.X,0,p.LookVector.Z).Unit
    f.nativeBall.Velocity=flat*170+v(0,-20,0);f.nativeBall.GravityMultiplier=1.2
    c.S.Workspace.GetServerTimeNow=function()return 1234 end
    f.storage:SetAttribute('LastHitter',c.LP.Name);f.storage:SetAttribute('LastHitType','Spike');f.storage:SetAttribute('LastHitTimestamp',1234)
    f.frame(1/60)
    local p2=packet();p2.BallId=7;local expected=require('../luau/features/corner_trajectory')(r).solve(part.Position,target(r,1,1,8.5,3),math.sqrt(170^2+20^2),17*1.2,1/60,net())
    check(expected~=nil and f.invoke(p2),'calibrated Back still forwards the original native attack')
    check(same(p2.LookVector,expected.direction),'learned speed and gravity multiplier retain the original calibration behavior')
    c.maid:Clean()
end
for _,reason in {'curve','acceleration','jerk','serve','notSpike','serverError'}do
    local f,c,packet=setup();local r=f.runtime;local v=r.Vector3.new
    configure(f,c,10,2);local p=packet();p.BallId=7;local original=p.LookVector
    if reason=='curve'then f.nativeBall.Target={}
    elseif reason=='acceleration'then f.nativeBall.Acceleration=v(1,0,0)
    elseif reason=='jerk'then f.nativeBall.Jerk=v(1,0,0)
    elseif reason=='serve'then c.LP:SetAttribute('Context_IsServing',true);f.frame(1/60)
    elseif reason=='notSpike'then p.Move='Receive'
    else f.serverError=true end
    local ok,message=f.invoke(p)
    check(#f.wire==1,'Back native fallback never duplicates a request: '..reason)
    if reason=='serverError'then check(not ok and tostring(message):find('native%-server%-error')~=nil,'original server errors propagate')
    else check(ok and p.LookVector==original,'native fallback stays unchanged: '..reason)end
    c.maid:Clean()
end
print('BACK_TARGETS_V90_CHECKS',checks,'MISMATCH',0,'PLACEMENT_CASES',shots,'ASSISTED',assisted)
