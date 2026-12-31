local setup=require('./support/sharp_wire_fixture')
local checks=0
local function check(value,message)assert(value,message);checks+=1 end
local function flat(v,r)return r.Vector3.new(v.X,0,v.Z)end
local presets={A=-math.pi/2,D=math.pi/2,['S+A']=-math.pi/4,['S+D']=math.pi/4}
for _,kind in {'Motor6D','AnimationConstraint'}do for _,team in {1,2}do for _,lane in {'Left','Right'}do
    local f,c,packet=setup({jointKind=kind,team=team,lane=lane});local r=f.runtime;local v=r.Vector3.new
    local camera,root=c.S.Workspace.CurrentCamera.CFrame,f.localRoot.CFrame
    f.localHum.MoveDirection=v(0,0,0)
    f.tiltPhysics._handleTilt(f.jump,1/60,'native')
    local c0,nativeTilt=f.joint:GetC0(),f.handlers.Values.TiltDirection
    f.fire('autocornersharptargets',true)
    for _,fps in {15,30,60,144,240}do f.frame(1/fps)end
    check(c.autoCornerStats.poseReady and c.autoCornerStats.poseFrames>0,'managed body pose is running for '..kind..'/'..team..'/'..lane)
    check(f.joint:GetC0()==c0 and f.handlers.Values.TiltDirection==nativeTilt,'presentation never changes the native collision basis')
    check(f.tiltPhysics._handleTilt==f.nativeTiltOriginal and f.localHum.MoveDirection.Magnitude==0,'native jump routine and input are still owned by the game')
    c.S.RunService.PreAnimation:Fire(1/60);local base=f.rigJoint.Transform
    c.S.RunService.PostSimulation:Fire(1/60);local managed=f.rigJoint.Transform
    check(managed~=base,'body tilt is visibly applied even with neutral user input')
    c.S.RunService.PreAnimation:Fire(1/60)
    check(f.rigJoint.Transform==base,'native animator receives its original Transform at the next frame')
    c.S.RunService.PostSimulation:Fire(1/60)
    local folder=c.S.Workspace:FindFirstChild(c.tag..'_SharpTargets');local selected
    for _,point in ipairs(folder:GetChildren())do local text=point:FindFirstChild('Label'):FindFirstChildOfClass('TextLabel')
        if text.Text:find('selected',1,true)then selected=text end
    end
    check(selected and not selected.Text:find('assisted',1,true),'selection alone is never presented as an applied shot')
    local p=packet();p.TiltDirection=v(0,1,0)
    check(f.invoke(p)and #f.wire==1 and c.autoCornerStats.aimed==1,'a neutral player now gets automatic tilt plus one native contact send')
    local tilt=flat(p.TiltDirection,r)
    check(tilt.Magnitude>.99 and tilt.Magnitude<1.001,'automatic tilt can create a native-range lean from neutral')
    local cameraLook=flat(camera.LookVector,r).Unit;local right=v(-cameraLook.Z,0,cameraLook.X)
    local angle=presets[c.autoCornerStats.tiltName]+math.rad(c.autoCornerStats.partialDelta)
    local expected=right*math.sin(angle)-cameraLook*math.cos(angle)
    check((tilt-expected).Magnitude<1e-7,'encoded world tilt contains the chosen camera-relative key tilt AND partial')
    check(math.abs(c.autoCornerStats.partialDelta)<=60.0001,'automatic partial respects its user limit')
    f.frame(1/30)
    check(selected.Text:find('assisted',1,true)and c.autoCornerStats.last:find('Applied',1,true),'successful dispatch has a distinct visible diagnostic')
    check(c.S.Workspace.CurrentCamera.CFrame==camera and f.localRoot.CFrame==root,'managed tilt and partial do not rotate the camera or body root')
    local rejected=packet();rejected.SpecialCharge=.5;f.time+=.1;f.invoke(rejected);f.frame(1/30)
    check(c.autoCornerStats.last=='TSH charge outside measured range'and not selected.Text:find('assisted',1,true),'unsupported attempts show their reason instead of a success marker')
    f.time+=3;f.frame(1/30)
    check(c.autoCornerStats.last=='TSH charge outside measured range','last attempt diagnostic survives reopening the menu later')
    c.S.RunService.PreAnimation:Fire(1/60);base=f.rigJoint.Transform;c.S.RunService.PostSimulation:Fire(1/60)
    f.fire('autocorner',false)
    check(f.rigJoint.Transform==base and not folder.Parent,'disable restores the pose and removes its guides')
    c.maid:Clean()
end end end
-- Changing the real body axes must not change the same world contact/model query.
do
    local f,c=require('./support/receive_fixture')();local r=f.runtime;local v=r.Vector3.new
    local api=require('../luau/features/sharp_cut')(r);local model=require('../luau/features/corner_tsh_model')(r)
    local solved=0
    for _,sign in {1,-1}do for _,offset in {v(0,5,0),v(1,5,1),v(-1,5,-1)}do
        local spec={center=v(0,0,0),half=v(20,0,40),floor=0,radius=1.2835,netZ=0,sign=sign,depth=10,margin=2,cone=25,
            origin=v(-32,18,-2*sign),cameraPosition=v(-32,25,-12*sign),cameraLook=v(50,-23.7165,22*sign).Unit,
            normalCharge=1,charge=.98,spikePower=1.3,gravity=17,step=1/60,style='TimeskipShoyo4',partialAssist=60,
            tilt=v(0,1,0),net={x=0,z=0,halfWidth=21.2835,halfDepth=1.5335,top=11.2935}}
        local prior
        for _,yaw in {0,.4,-.7,1.2}do
            local body=v(math.sin(yaw),0,sign*math.cos(yaw));local right=v(-body.Z,0,body.X)
            spec.bodyLook=body;spec.contact=v(offset:Dot(right),offset.Y,offset:Dot(-body))
            local result,reason=api.solve(spec)
            if result then
                solved+=1;local heading=result.direction;local rightShot=v(-heading.Z,0,heading.X)
                local independent=v(offset:Dot(rightShot),offset.Y,offset:Dot(-heading))
                check((result.modelContact-independent).Magnitude<1e-9,'model contact uses the actual outgoing shot frame')
                check(math.abs(result.tilt:Dot(-heading)-result.tiltZ)<1e-9,'modeled tilt equals the tilt really encoded in the packet')
                local h,vy=model.predict(spec.charge,result.tiltZ,independent,18,math.abs(2/heading.Z))
                check(math.abs(h-result.horizontal)<1e-8 and math.abs(vy-result.vertical)<1e-8,'predicted velocity matches independent frame projections')
                if prior then check(math.abs(result.horizontal-prior.horizontal)<1e-8 and math.abs(result.vertical-prior.vertical)<1e-8,'body-frame changes cannot alter identical world-contact predictions')end
                prior=result
            else check(not prior and type(reason)=='string','unreachable contacts remain explicit and do not send fabricated solutions')end
        end
    end end
    check(solved>=8,'frame consistency matrix includes feasible controlled sharp solutions')
    c.maid:Clean()
end
print('SHARP_CONTROL_V84_CHECKS',checks,'MISMATCH',0)
