local setup=require('./support/sharp_wire_fixture')
local checks=0
local function check(value,message)assert(value,message);checks+=1 end
for _,team in {1,2}do for _,lane in {'Left','Right'}do
    local f,c,packet=setup({team=team,lane=lane})
    local p=packet();local original=table.clone(p)
    local camera,root,c0,tilt,move=c.S.Workspace.CurrentCamera.CFrame,f.localRoot.CFrame,f.joint:GetC0(),f.handlers.Values.TiltDirection,f.localHum.MoveDirection
    local ok,a,b,tag,last=f.invoke(p)
    check(ok and a=='native-server'and b==nil and tag=='native-tag'and last==42,'native send and return tuple remain intact')
    check(#f.wire==1 and c.autoCornerStats.aimed==1 and c.autoCornerStats.lane==lane,'camera selects the requested sharp on either team')
    check(p.LookVector~=original.LookVector and p.TiltDirection==original.TiltDirection,'sharp aims using the unchanged native tilt')
    for key,value in original do if key~='LookVector'and key~='TiltDirection'then check(p[key]==value,'native field retained: '..key)end end
    check(c.S.Workspace.CurrentCamera.CFrame==camera and f.localRoot.CFrame==root,'camera and body orientation are never written')
    check(f.joint:GetC0()==c0 and f.handlers.Values.TiltDirection==tilt and f.localHum.MoveDirection==move,'native joint, tilt cell and movement are unchanged')
    f.fire('autocornersharptargets',true);f.frame(1/30)
    local folder=c.S.Workspace:FindFirstChild(c.tag..'_SharpTargets')
    check(folder and #folder:GetChildren()==2,'two local sharp guides are available')
    for _,point in ipairs(folder:GetChildren())do
        check(not point.CanCollide and not point.CanTouch and not point.CanQuery,'guides cannot affect game collisions')
        check(point.Position.Z*(team==1 and 1 or -1)>0 and math.abs(point.Position.Z)<40/3,'targets stay between net and first attack line')
    end
    f.fire('autocorner',false);check(not folder.Parent and c.autoSharpAim==nil,'disable removes guides and partial assistance')
    c.maid:Clean()
end end
-- Both hook orders must produce the same result as Sharp alone.
for _,order in {'sharpFirst','settingsFirst'}do
    local f,c,packet=setup();f.fire('autocorner',false)
    require('../luau/features/spikesettings')(f.runtime)(c)
    if order=='sharpFirst'then f.fire('autocorner',true)end
    f.fire('sanju',true);f.fire('redirectspike',true)
    if order=='settingsFirst'then f.fire('autocorner',true)end
    f.frame(1/30);local p=packet();local count=c.autoCornerStats.attempts
    local ok=f.invoke(p)
    check(ok and #f.wire==1 and c.autoCornerStats.aimed==1,'Sharp survives Redirect/Sanju in '..order)
    check(c.autoCornerStats.attempts==count+1,'duplicate aim callbacks reuse the same native packet plan')
    local horizontal=f.runtime.Vector3.new(p.TiltDirection.X,0,p.TiltDirection.Z).Magnitude
    check(math.abs(horizontal-1)<1e-7,'Sanju does not multiply a corrected native partial')
    c.maid:Clean()
end
for _,failure in {'cameraBack','cameraMissing','missingBall','stale','gravity','power','charge','style','curve','frozen','prediction','server'}do
    local f,c,packet,part=setup();local r=f.runtime;local v=r.Vector3.new
    local p=packet();local original=table.clone(p)
    if failure=='cameraBack'then c.S.Workspace.CurrentCamera.CFrame=r.CFrame.lookAt(v(0,20,-20),v(0,20,-40))
    elseif failure=='cameraMissing'then c.S.Workspace.CurrentCamera=nil
    elseif failure=='missingBall'then p.BallId='unknown'
    elseif failure=='stale'then f.time+=.3
    elseif failure=='gravity'then f.storage:SetAttribute('Modifier_BallGravity',30);f.frame(1/30)
    elseif failure=='power'then c.LP:SetAttribute('Multiplier_SpikePower',2);f.frame(1/30)
    elseif failure=='charge'then p.SpecialCharge=.5
    elseif failure=='style'then c.LP:SetAttribute('Gameplay_Style','Other');f.frame(1/30)
    elseif failure=='curve'then f.nativeBall.Target={}
    elseif failure=='frozen'then table.freeze(p)
    elseif failure=='prediction'then
        local cm=getmetatable(r.CFrame.identity);local index=cm.__index
        cm.__index=function(value,key)if f.inRpc and key=='UpVector'then error('prediction failure')end;return index(value,key)end
    else f.serverError=true end
    local ok,message=f.invoke(p)
    check(#f.wire==1,'native RPC is forwarded exactly once: '..failure)
    if failure=='server'then check(not ok and tostring(message):find('native%-server%-error')~=nil,'original server failure propagates')
    else check(ok,'own failure cannot escape into native dispatch: '..failure)end
    if failure~='server'and failure~='missingBall'then
        check(p.LookVector==original.LookVector and p.TiltDirection==original.TiltDirection and p.Direction==original.Direction,'unsupported/failed plan preserves aim: '..failure)
    end
    c.maid:Clean()
end
local contacts=0
for _,kind in {'Motor6D','AnimationConstraint'}do for _,fps in {15,30,60,144,240}do
    local f,c,packet,part=setup({jointKind=kind});local r=f.runtime;local v=r.Vector3.new
    f.definition.Offset=r.CFrame.new(0,4,-3);f.definition.Size=v(6,6,6)
    for _,x in {-4,0,4}do for _,y in {1,4,7}do for _,z in {-7,-1,1}do
        f.fire('autocorner',true);f.place(part,f.localRoot.CFrame*v(x,y,z));f.frame(1/fps);f.frame(1/fps)
        local input=f.localHum.MoveDirection;local nativeTilt=f.handlers.Values.TiltDirection
        local autoBox=f.client.new({MovementName='Spike',Hitbox=f.definition,Ball=f.cornerBall,Charge=1})
        local autoHit=autoBox.tryCollidingWithBall()
        if autoHit then
            contacts+=1;local before=#f.wire;check(f.invoke(packet())and #f.wire==before+1,'each native managed-input contact forwards one Spike')
        end
        autoBox.destroy();f.fire('autocorner',false)
        f.manualWorldInput=input;f.frame(1/fps)
        local manualBox=f.client.new({MovementName='Spike',Hitbox=f.definition,Ball=f.cornerBall,Charge=1})
        check(manualBox.tryCollidingWithBall()==autoHit,'same genuine movement input gives the same native contact at '..fps..'fps')
        check((f.handlers.Values.TiltDirection-nativeTilt).Magnitude<1e-9,'manual and automated native input produce the same game tilt')
        check(f.tiltPhysics._handleTilt==f.nativeTiltOriginal,'input management never wraps native jump or collision routines')
        manualBox.destroy();f.manualWorldInput=v(0,0,0)
    end end end
    c.maid:Clean()
end end
check(contacts>0,'contact matrix exercised actual overlap with native tilt')
print('SHARP_SEND_V83_CHECKS',checks,'MISMATCH',0,'CONTACTS',contacts)
