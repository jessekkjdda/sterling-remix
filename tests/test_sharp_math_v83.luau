local f,c=require('./support/receive_fixture')()
local api=require('../luau/features/sharp_cut')(f.runtime)
local flight=require('../luau/features/sharp_flight')(f.runtime)
local v=f.runtime.Vector3.new
local checks=0
local function check(value,message)assert(value,message);checks+=1 end
for _,sign in {1,-1}do
    local spec={center=v(0,0,0),half=v(20,0,40),floor=0,radius=1.2835,netZ=0,sign=sign,depth=99,margin=2,
        net={halfDepth=1.5335}}
    local targets=api.targets(spec)
    check(#targets==2 and targets[1].lane~=targets[2].lane,'exactly two distinct sharp lanes')
    for _,target in ipairs(targets)do
        check(target.position.Z*sign>spec.net.halfDepth and target.position.Z*sign<40/3,'depth clamp keeps every target before the first attack line')
        local camera=v(0,20,-30*sign);local look=(target.position-camera).Unit
        check(api.select(camera,look,targets,sign,25)==target,'camera ray selects the actual world target on both teams')
        check(api.select(camera,-look,targets,sign,25)==nil,'backward camera cannot select a front target')
        check(api.select(camera,v(0,-1,0),targets,sign,25)==nil,'vertical camera does not invent a horizontal direction')
    end
    check(api.select(v(0,20,-40*sign),v(0,0,sign),targets,sign,35)==nil,'ambiguous middle aim does not pick an arbitrary side')
end
local function reference(origin,flat,horizontal,vertical,gravity,step,contactY)
    local y,d,t=origin.Y,0,0
    for _=1,math.ceil(12/step)+2 do
        vertical-=gravity*step
        local cast=(vertical-1)*step
        if cast<0 and y+cast<=contactY then
            local a=math.clamp((contactY-y)/cast,0,1)
            return d+horizontal*step*a,t+step*a
        end
        y+=vertical*step;d+=horizontal*step;t+=step
    end
end
for _,fps in {15,30,60,144,240}do for _,height in {14,20,24}do for _,horizontal in {80,150,220}do
    for _,vertical in {-90,-45,-20}do for _,gravity in {17,78.2}do
        local origin=v(-8,height,-4);local flat=v(.8,0,.6)
        local distance,time=reference(origin,flat,horizontal,vertical,gravity,1/fps,1.2835)
        local result=flight.flight(origin,flat,horizontal,vertical,gravity,1/fps,1.2835)
        check(result and math.abs(result.distance-distance)<1e-7,'closed-form landing agrees with independent stepping at '..fps..'fps')
        check(math.abs(result.time-time)<1e-9,'closed-form flight time agrees with independent stepping')
    end end
end end end
for _,team in {1,2}do for _,lane in {'Left','Right'}do
    local g,ctx,packet,part=require('./support/sharp_wire_fixture')({team=team,lane=lane})
    local p=packet();g.invoke(p)
    check(ctx.autoCornerStats.aimed==1 and ctx.autoCornerStats.predictedError<=.6,'bounded partial has a feasible front-zone solution')
    check(math.abs(ctx.autoCornerStats.partialDelta)<=60.001,'partial adjustment stays inside configured limit')
    local magnitude=v(p.TiltDirection.X,0,p.TiltDirection.Z).Magnitude
    check(math.abs(magnitude-1)<1e-8 and p.TiltDirection.Y==1,'partial preserves native horizontal magnitude and vertical component')
    ctx.maid:Clean()
end end
do
    local g,ctx,packet=require('./support/sharp_wire_fixture')();local p=packet();g.invoke(p)
    local aimed=ctx.autoCornerStats.aimed
    g.time+=.1;ctx.S.Workspace.CurrentCamera.CFrame=g.runtime.CFrame.lookAt(v(0,20,-20),v(0,20,-40))
    local before=p.LookVector;g.invoke(p)
    check(ctx.autoCornerStats.aimed==aimed and p.LookVector==before,'old packet cache cannot apply a stale target after a later camera turn')
    ctx.maid:Clean()
end
print('SHARP_MATH_V83_CHECKS',checks,'MISMATCH',0)
