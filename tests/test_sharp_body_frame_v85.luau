local fixture=require('./support/receive_fixture')
local checks=0
local function check(value,message)assert(value,message);checks+=1 end
local f,c=fixture();local r=f.runtime;local v=r.Vector3.new
local api=require('../luau/features/sharp_cut')(r)
local model=require('../luau/features/corner_tsh_model')(r)
local flight=require('../luau/features/sharp_flight')(r)
local solved=0;local maxFeatureError,maxVelocityError,maxPositionError=0,0,0
for _,sign in {1,-1}do for _,side in {-1,1}do for _,x in {24,28,32,36}do
    for _,height in {14,18,24}do for _,z in {2,4,8}do for _,yaw in {-.6,0,.6}do
        local spec={origin=v(-side*x,height,-sign*z),contact=v(0,5,0),bodyLook=v(math.sin(yaw),0,sign*math.cos(yaw)),
            center=v(0,0,0),half=v(20,0,40),floor=0,radius=1.2835,netZ=0,sign=sign,depth=10,margin=2,cone=25,
            cameraPosition=v(-side*x,height+7,-sign*(z+10)),tilt=v(0,1,0),normalCharge=1,charge=.98,
            spikePower=1.3,gravity=17,step=1/60,style='TimeskipShoyo4',partialAssist=60,
            net={x=0,z=0,halfWidth=21.2835,halfDepth=1.5335,top=11.2935}}
        spec.cameraLook=(v(side*18,1.2835,10*sign)-spec.cameraPosition).Unit
        local result=api.solve(spec)
        if result then
            solved+=1
            -- This is the native jump's body-axis projection, independent of the solver's shot frame.
            local actualBodyTiltZ=-result.tilt:Dot(spec.bodyLook)
            maxFeatureError=math.max(maxFeatureError,math.abs(actualBodyTiltZ-result.tiltZ))
            local h,vy=model.predict(spec.charge,actualBodyTiltZ,spec.contact,height,math.abs(z/result.direction.Z))
            check(h~=nil,'encoded tilt stays inside the measured native feature domain')
            maxVelocityError=math.max(maxVelocityError,math.abs(h-result.horizontal),math.abs(vy-result.vertical))
            local actual=flight.flight(spec.origin,result.direction,h,vy,result.gravity,spec.step,result.target.Y,spec.net)
            check(actual~=nil,'independent body-feature velocity has a valid flight')
            maxPositionError=math.max(maxPositionError,(actual.position-result.position).Magnitude)
            check((result.modelContact-spec.contact).Magnitude<1e-12,'native body-local contact is not silently reinterpreted as virtual aim-local contact')
        end
    end end end
end end end
check(solved>100,'grid covers body/aim separation on both sides and teams')
check(maxFeatureError<1e-12,'actual encoded body tilt equals the feature used to select it')
check(maxVelocityError<1e-10,'native body-feature forward prediction agrees with the planned velocity')
check(maxPositionError<1e-10,'the forward body-feature check cannot contradict the solver landing')
-- A whole-court half-turn preserves body-local geometry and swaps world vectors.
local halfTurns=0
for _,yaw in {-.6,0,.6}do for _,offset in {v(0,5,0),v(1,5,1),v(-1,5,-1)}do
    local spec={origin=v(-32,18,-2),contact=offset,bodyLook=v(math.sin(yaw),0,math.cos(yaw)),
        center=v(0,0,0),half=v(20,0,40),floor=0,radius=1.2835,netZ=0,sign=1,depth=10,margin=2,cone=25,
        cameraPosition=v(-32,25,-12),cameraLook=v(50,-23.7165,22).Unit,tilt=v(0,1,0),normalCharge=1,charge=.98,
        spikePower=1.3,gravity=17,step=1/60,style='TimeskipShoyo4',partialAssist=60,
        net={x=0,z=0,halfWidth=21.2835,halfDepth=1.5335,top=11.2935}}
    local first=api.solve(spec)
    for _,key in {'origin','cameraPosition','cameraLook','bodyLook'}do
        local p=spec[key];spec[key]=v(-p.X,p.Y,-p.Z)
    end
    spec.sign=-1
    local second=api.solve(spec)
    check((first~=nil)==(second~=nil),'the same local situation has the same feasibility on the opposite team')
    if first and second then
        halfTurns+=1
        check(math.abs(first.tiltZ-second.tiltZ)<1e-9,'native forward/back lean is team-independent')
        check(math.abs(first.horizontal-second.horizontal)<1e-9 and math.abs(first.vertical-second.vertical)<1e-9,'half-turn preserves predicted speed and pitch')
        check((second.direction-v(-first.direction.X,first.direction.Y,-first.direction.Z)).Magnitude<1e-9,'half-turn rotates aim instead of reinterpreting the body')
    end
end end
check(halfTurns>=3,'half-turn matrix includes applied sharp solutions')
c.maid:Clean()
for _,team in {1,2}do for _,lane in {'Left','Right'}do
    local g,ctx,packet=require('./support/sharp_wire_fixture')({team=team,lane=lane})
    local p=packet();p.TiltDirection=g.runtime.Vector3.new(0,1,0)
    check(g.invoke(p)and #g.wire==1,'body-frame correction keeps one native send')
    local body=g.localRoot.CFrame.LookVector
    check(math.abs(ctx.autoCornerStats.bodyTiltZ+p.TiltDirection:Dot(body))<1e-9,'diagnostics describe the body tilt actually in the outgoing native packet')
    ctx.maid:Clean()
end end
print('SHARP_BODY_FRAME_V85_CHECKS',checks,'MISMATCH',0)
