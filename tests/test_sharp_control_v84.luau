local setup=require('./support/sharp_wire_fixture')
local checks=0
local function check(value,message)assert(value,message);checks+=1 end
local function flat(v,r)return r.Vector3.new(v.X,0,v.Z)end
for _,kind in {'Motor6D','AnimationConstraint'}do for _,team in {1,2}do for _,lane in {'Left','Right'}do
    local f,c,packet=setup({jointKind=kind,team=team,lane=lane});local r=f.runtime;local v=r.Vector3.new
    local camera,root=c.S.Workspace.CurrentCamera.CFrame,f.localRoot.CFrame
    f.fire('autocornersharptargets',true)
    for _,fps in {15,30,60,144,240}do f.frame(1/fps)end
    check(c.autoCornerStats.nativeTiltReady and c.autoCornerStats.nativeInputFrames>0,'native input is running for '..kind..'/'..team..'/'..lane)
    check(f.tiltPhysics._handleTilt==f.nativeTiltOriginal,'native jump routine is never replaced')
    local expected=f.localHum.MoveDirection+v(0,1,0)
    check((f.handlers.Values.TiltDirection-expected).Magnitude<1e-9,'the game produces its own tilt from native movement input')
    local sentinel=r.CFrame.Angles(.2,.3,.4);f.rigJoint.Transform=sentinel
    c.S.RunService.PreAnimation:Fire(1/60);c.S.RunService.PostSimulation:Fire(1/60)
    check(f.rigJoint.Transform==sentinel,'no artificial pose layer writes joint Transform')
    local folder=c.S.Workspace:FindFirstChild(c.tag..'_SharpTargets');local selected
    for _,point in ipairs(folder:GetChildren())do local text=point:FindFirstChild('Label'):FindFirstChildOfClass('TextLabel')
        if text.Text:find('selected',1,true)then selected=text end
    end
    check(selected and not selected.Text:find('assisted',1,true),'selection alone is never presented as an applied shot')
    local p=packet();local nativeTilt=p.TiltDirection
    check(f.invoke(p)and #f.wire==1 and c.autoCornerStats.aimed==1,'native tilt gets one original contact send')
    check(p.TiltDirection==nativeTilt,'the native attack tilt is retained without any remote-field substitution')
    check(flat(p.TiltDirection,r).Magnitude>.99,'automatic movement input produces a native-range lean')
    f.frame(1/30)
    check(selected.Text:find('assisted',1,true)and c.autoCornerStats.last:find('Applied',1,true),'successful aim has a distinct visible diagnostic')
    check(c.S.Workspace.CurrentCamera.CFrame==camera and f.localRoot.CFrame==root,'native input adapter never writes camera or body root')
    local rejected=packet();rejected.SpecialCharge=.5;f.time+=.1;f.invoke(rejected);f.frame(1/30)
    check(c.autoCornerStats.last=='TSH charge outside measured range'and not selected.Text:find('assisted',1,true),'unsupported attempts preserve native attack and show the reason')
    f.time+=3;f.frame(1/30)
    check(c.autoCornerStats.last=='TSH charge outside measured range','last attempt diagnostic survives reopening the menu later')
    f.fire('autocorner',false)
    check(f.controls.moveFunction==f.nativeMove and not folder.Parent,'disable restores the native input owner and removes guides')
    f.frame(1/30)
    check(f.localHum.MoveDirection.Magnitude==0 and f.handlers.Values.TiltDirection.Y==1,'game resumes normal manual movement and tilt after disable')
    c.maid:Clean()
end end end
-- Model features keep the native body reference even while outgoing aim is redirected.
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
                local independent=spec.contact
                check((result.modelContact-independent).Magnitude<1e-9,'model contact keeps the measured native body reference')
                check(math.abs(result.tilt:Dot(-body)-result.tiltZ)<1e-9,'modeled tilt equals the actual native body-relative tilt in the packet')
                local h,vy=model.predict(spec.charge,result.tiltZ,independent,18,math.abs(2/heading.Z))
                check(math.abs(h-result.horizontal)<1e-8 and math.abs(vy-result.vertical)<1e-8,'predicted velocity uses the actual body tilt/contact features')
                prior=result
            else check(type(reason)=='string','unreachable contacts remain explicit and do not send fabricated solutions')end
        end
    end end
    check(solved>=8,'frame consistency matrix includes feasible controlled sharp solutions')
    c.maid:Clean()
end
print('SHARP_CONTROL_V84_CHECKS',checks,'MISMATCH',0)
