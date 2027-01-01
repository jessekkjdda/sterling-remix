-- Predicted accuracy only: independent discrete integration, not observed Roblox landings.
local f,c=require('./support/receive_fixture')()
local r=f.runtime;local v=r.Vector3.new
local sharp=require('../luau/features/sharp_cut')(r)
local model=require('../luau/features/corner_tsh_model')(r)
local checks,solved,maxError=0,0,0
local coverage={}
local function check(value,message)assert(value,message);checks+=1 end
local function reference(origin,direction,h,vy,g,dt,contactY)
    local p=origin
    for _=1,math.ceil(12/dt)+2 do
        vy-=g*dt
        local cast=(vy-1)*dt
        if cast<0 and p.Y+cast<=contactY then
            local alpha=math.clamp((contactY-p.Y)/cast,0,1)
            return p+v(direction.X*h*dt,cast,direction.Z*h*dt)*alpha
        end
        p+=v(direction.X*h*dt,vy*dt,direction.Z*h*dt)
    end
end
for _,sign in {1,-1}do for _,side in {-1,1}do for _,x in {24,32,40}do
    for _,height in {14,18,24}do for _,fps in {30,60,144}do for _,offset in {v(0,5,0),v(1,4,-1),v(-1,6,1)}do
        local root=v(-side*x,height-offset.Y,-2*sign);local target=v(side*18,1.2835,10*sign)
        local body=v(target.X-root.X,0,target.Z-root.Z).Unit
        local right=v(-body.Z,0,body.X);local back=-body
        local origin=root+right*offset.X+v(0,offset.Y,0)+back*offset.Z
        local spec={origin=origin,contact=offset,bodyLook=body,center=v(0,0,0),half=v(20,0,40),floor=0,radius=1.2835,
            netZ=0,sign=sign,depth=10,margin=2,cone=25,partialAssist=60,normalCharge=1,charge=.98,
            cameraPosition=v(root.X,height+7,-12*sign),tilt=v(0,1,0),spikePower=1.3,gravity=17,step=1/fps,
            style='TimeskipShoyo4',maxError=.25,lockedLane=-side*sign>0 and 'Right'or 'Left',
            net={x=0,z=0,halfWidth=21.2835,halfDepth=1.5335,top=11.2935}}
        spec.cameraLook=(target-spec.cameraPosition).Unit
        local result=sharp.solve(spec)
        if result then
            solved+=1
            coverage[sign..':'..side..':'..fps]=true
            local tiltZ=-(result.tilt.X*body.X+result.tilt.Z*body.Z)
            local h,vy=model.predict(spec.charge,tiltZ,offset,origin.Y,math.abs(origin.Z/result.direction.Z))
            local landing=reference(origin,result.direction,h,vy,model.gravity(17,spec.charge),1/fps,target.Y)
            check(landing~=nil,'independent stepping reaches the ground')
            local error=(landing-target).Magnitude;maxError=math.max(maxError,error)
            check(error<=.2500001 and (landing-result.position).Magnitude<1e-7,'encoded native tilt reaches the bounded target in independent integration')
            check(math.abs(landing.X)<20-1.5335 and landing.Z*sign>1.7835 and landing.Z*sign<40/3-1.5335,'accepted solution remains inside sideline/net/front attack zone')
            spec.fixedTilt=true;spec.tilt=result.tilt
            local sent=sharp.solve(spec)
            check(sent and sent.tilt==spec.tilt and (sent.direction-result.direction).Magnitude<1e-8,'contact recheck accepts the tilt the game actually generated without inventing another pose')
        end
    end end end
end end end
for _,sign in {1,-1}do for _,side in {-1,1}do for _,fps in {30,60,144}do
    check(coverage[sign..':'..side..':'..fps],'independent flight matrix includes both teams/sides at every tested frame rate')
end end end
c.maid:Clean()
local setup=require('./support/sharp_wire_fixture')
for _,change in {'ball','root','camera','tilt','charge','special','nativeRedirect','nativeStrafe','nativeMove'}do
    local g,ctx,packet,part=setup({align=true});local rr=g.runtime;local vv=rr.Vector3.new
    g.ground();g.enterGroundJump();g.lift()
    local p=packet();check(g.invoke(p)and ctx.autoCornerStats.aimed==1,'valid starting shot before stale-cache check: '..change)
    local attempts=ctx.autoCornerStats.attempts;local native=vv(0,0,1);p.LookVector=native;p.Direction=nil
    if change=='ball'then g.place(part,part.Position+vv(0,10,0))
    elseif change=='root'then g.localRoot.CFrame=rr.CFrame.lookAt(g.localRoot.Position,g.localRoot.Position+vv(0,0,-1))
    elseif change=='camera'then ctx.S.Workspace.CurrentCamera.CFrame=rr.CFrame.lookAt(vv(0,20,-20),vv(0,20,-40))
    elseif change=='tilt'then p.TiltDirection=vv(5,1,0)
    elseif change=='charge'then p.Charge=.5
    elseif change=='special'then p.SpecialCharge=.5
    elseif change=='nativeRedirect'then g.jump.Properties.IsRedirect=true
    elseif change=='nativeStrafe'then g.jump.State.IsStrafe=true
    else g.handlers.Values.CurrentMove='Receive'end
    local originalTilt=p.TiltDirection
    check(g.invoke(p)and #g.wire==2,'changed same packet still forwards its original RPC once: '..change)
    check(ctx.autoCornerStats.attempts==attempts+1 and p.LookVector==native and p.Direction==nil and p.TiltDirection==originalTilt,'no old aim survives a changed contact inside the 50ms cache window: '..change)
    ctx.maid:Clean()
end
-- A cached failure cannot suppress the same now-valid contact.
do
    local g,ctx,packet=setup({align=true});g.ground();g.enterGroundJump();g.lift()
    local p=packet();p.SpecialCharge=.5;g.invoke(p);local attempts=ctx.autoCornerStats.attempts
    p.SpecialCharge=.98;g.invoke(p)
    check(ctx.autoCornerStats.attempts==attempts+1 and ctx.autoCornerStats.aimed==1,'correcting charge invalidates a cached failure immediately')
    ctx.maid:Clean()
end
-- A camera turn towards the other lane cannot retarget a locked airborne shot.
do
    local g,ctx,packet=setup({align=true});local rr=g.runtime;local vv=rr.Vector3.new
    g.ground();g.enterGroundJump();g.lift();local heading=g.localRoot.CFrame
    ctx.S.Workspace.CurrentCamera.CFrame=rr.CFrame.lookAt(vv(-32,25,-12),vv(-18,1.2835,10))
    g.frame(1/30);local p=packet();g.invoke(p)
    check(ctx.autoCornerStats.lane~='Right'and g.localRoot.CFrame==heading,'camera cannot switch a left-target jump to a right target in flight')
    ctx.maid:Clean()
end
print('SHARP_ACCURACY_V89_CHECKS',checks,'MISMATCH',0,'SOLVED',solved,'MAX_PREDICTED_ERROR',maxError)
