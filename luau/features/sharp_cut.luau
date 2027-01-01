-- Camera targets and a bounded search over body tilt plus equivalent camera partial.
-- Camera/root/joints/input and native hitbox registration are never written here.
local createFlight=require('./sharp_flight')
local createModel=require('./corner_tsh_model')
return function(runtime)
    local v=runtime.Vector3.new
    local flight,model=createFlight(runtime),createModel(runtime)
    local api={}
    local function finite(n)return type(n)=='number'and n==n and math.abs(n)<math.huge end
    local function valid(p)return runtime.typeof(p)=='Vector3'and finite(p.X)and finite(p.Y)and finite(p.Z)end
    local function dot(a,b)return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
    local function flat(p)
        if not valid(p)then return nil end
        local q=v(p.X,0,p.Z);return q.Magnitude>.001 and q.Unit or nil
    end
    function api.targets(spec)
        if not valid(spec.center)or not valid(spec.half)or not finite(spec.floor)or not finite(spec.radius)
            or not finite(spec.netZ)or(spec.sign~=1 and spec.sign~=-1)then return nil end
        local margin=spec.margin or 2
        if not finite(margin)or spec.radius<=0 then return nil end
        margin=math.max(margin,spec.radius+.5)
        if spec.half.X<=margin+1 then return nil end
        local attackLine=(spec.center.Z+spec.sign*spec.half.Z-spec.netZ)*spec.sign/3
        local far=attackLine-spec.radius-.25
        local near=spec.net and spec.net.halfDepth or spec.radius
        local requested=spec.depth or 10
        if not finite(requested)or not finite(near)or far<near+1 then return nil end
        local depth=math.clamp(requested,near+1,far)
        local out={}
        for _,side in {-1,1}do
            out[#out+1]={lane=-side*spec.sign>0 and 'Right'or 'Left',
                position=v(spec.center.X+side*(spec.half.X-margin),spec.floor+spec.radius,spec.netZ+spec.sign*depth),margin=margin,maxDepth=far}
        end
        return out
    end
    function api.select(cameraPosition,cameraLook,targets,sign,cone,lockedLane)
        local look=flat(cameraLook)
        if not valid(cameraPosition)or not look or look.Z*sign<=.025 or type(targets)~='table'then return nil end
        cone=finite(cone)and math.clamp(cone,5,35)or 25
        local threshold=math.cos(math.rad(cone));local best,score,second
        for _,target in ipairs(targets)do
            local direction=flat(target.position-cameraPosition)
            local alignment=direction and dot(look,direction)
            if(not lockedLane or target.lane==lockedLane)and alignment and alignment>=threshold then
                if not score or alignment>score then second=score;score=alignment;best=target
                elseif not second or alignment>second then second=alignment end
            end
        end
        -- Looking between symmetric points is not an instruction to pick a side.
        if second and score-second<.005 then return nil end
        return best
    end
    local function wrapped(angle)return (angle+math.pi)%(2*math.pi)-math.pi end
    local presets={{name='A',angle=-math.pi/2},{name='S+A',angle=-math.pi/4},
        {name='S+D',angle=math.pi/4},{name='D',angle=math.pi/2}}
    function api.supports(style)return model.isTsh(style)end
    function api.solve(spec)
        local targets=api.targets(spec)
        if not targets then return nil,'Court targets unavailable'end
        local selected=api.select(spec.cameraPosition,spec.cameraLook,targets,spec.sign,spec.cone,spec.lockedLane)
        if not selected then return nil,'Aim toward a sharp target'end
        if not model.isTsh(spec.style)then return nil,'Sharp model: TSH only'end
        if not finite(spec.normalCharge)or spec.normalCharge<.95 or spec.normalCharge>1.05 then return nil,'Use full normal charge'end
        if not finite(spec.charge)or not(spec.charge<=.03 or spec.charge>=.95 and spec.charge<=1.05)then return nil,'TSH charge outside measured range'end
        if not finite(spec.spikePower)or math.abs(spec.spikePower-1.3)>.001 then return nil,'Modified spike power'end
        if not valid(spec.origin)or not valid(spec.contact)or not valid(spec.tilt)then return nil,'Contact unavailable'end
        local gravity=model.gravity(spec.gravity,spec.charge)
        if not gravity then return nil,'Modified ball gravity'end
        local heading=flat(selected.position-spec.origin);local body=flat(spec.bodyLook);local camera=flat(spec.cameraLook)
        if not heading or not body or not camera or math.abs(heading.Z)<.05 then return nil,'Sharp angle unavailable'end
        -- Measured tilt_z and contact are BODY-local, not relative to redirected aim.
        -- Keep that feature definition when LookVector is changed independently.
        local right,back=v(-body.Z,0,body.X),-body
        local contact=spec.contact
        local move=v(spec.tilt.X,0,spec.tilt.Z);local nativeMagnitude=move.Magnitude
        if not finite(nativeMagnitude)or nativeMagnitude>1.01 or math.abs(spec.tilt.Y-1)>.01 then return nil,'Unsupported native tilt'end
        local nativeAngle=nativeMagnitude>.05 and math.atan2(dot(move,right),dot(move,back))or 0
        local cameraRight,cameraBack=v(-camera.Z,0,camera.X),-camera
        local maxCorrection=math.rad(math.clamp(spec.partialAssist or 60,0,90))
        local managed=spec.autoTilt~=false
        local distance=v(selected.position.X-spec.origin.X,0,selected.position.Z-spec.origin.Z).Magnitude
        local netDistance=math.abs((spec.netZ-spec.origin.Z)/heading.Z)
        local maxError=finite(spec.maxError)and math.clamp(spec.maxError,.001,.6)or .6
        local fixed=spec.fixedTilt==true
        local best,evaluations
        evaluations=0
        local function control(z,magnitude)
            if fixed then return {tilt=spec.tilt,partial=0,name='Native'}end
            if magnitude<=.05 then return {tilt=v(0,spec.tilt.Y,0),partial=0,name='Neutral'}end
            local x=math.sqrt(math.max(0,magnitude*magnitude-z*z));local chosen
            for _,side in {-1,1}do
                local tilt=right*(side*x)+back*z
                local angle=math.atan2(dot(tilt,right),dot(tilt,back))
                if managed then
                    local cameraAngle=math.atan2(dot(tilt,cameraRight),dot(tilt,cameraBack))
                    for _,preset in ipairs(presets)do
                        local partial=wrapped(cameraAngle-preset.angle)
                        if math.abs(partial)<=maxCorrection+1e-7 then
                            local cost=math.abs(partial)+.02*math.abs(wrapped(angle-nativeAngle))
                            if not chosen or cost<chosen.cost then chosen={tilt=tilt+v(0,spec.tilt.Y,0),partial=partial,name=preset.name,cost=cost}end
                        end
                    end
                else
                    local partial=wrapped(angle-nativeAngle)
                    if math.abs(partial)<=maxCorrection+1e-7 and(not chosen or math.abs(partial)<chosen.cost)then
                        chosen={tilt=tilt+v(0,spec.tilt.Y,0),partial=partial,name='Manual',cost=math.abs(partial)}
                    end
                end
            end
            return chosen
        end
        local function evaluate(z,magnitude)
            evaluations+=1
            local horizontal,vertical=model.predict(spec.charge,z,contact,spec.origin.Y-spec.floor,netDistance)
            if not horizontal then return nil end
            local result=flight.flight(spec.origin,heading,horizontal,vertical,gravity,spec.step,selected.position.Y,spec.net)
            if not result then return nil end
            local error=result.distance-distance;local p=result.position
            local inside=math.abs(p.X-spec.center.X)<=spec.half.X-math.max(spec.radius+.25,selected.margin-.6)
                and math.abs(p.Z-spec.center.Z)<=spec.half.Z-selected.margin
                and(p.Z-spec.netZ)*spec.sign>spec.radius+.5
                and(p.Z-spec.netZ)*spec.sign<=selected.maxDepth
            if not result.blocked and inside and math.abs(error)<=maxError then
                local candidate=control(z,magnitude)
                if candidate then
                    local score=math.abs(error)+math.abs(candidate.partial)*.02
                    if not best or score<best.score then
                        result.direction=heading;result.tilt=candidate.tilt;result.error=math.abs(error);result.score=score
                        result.lane=selected.lane;result.target=selected.position;result.partialDelta=math.deg(candidate.partial)
                        result.tiltName=candidate.name;result.tiltZ=z;result.modelContact=contact;result.modelBodyLook=body
                        result.bodyAimDegrees=math.deg(math.acos(math.clamp(dot(body,heading),-1,1)))
                        result.horizontal=horizontal;result.vertical=vertical;result.gravity=gravity;best=result
                    end
                end
            end
            return error
        end
        if fixed then
            evaluate(dot(move,back),nativeMagnitude)
        elseif managed or nativeMagnitude<=.05 then evaluate(0,0)end
        local magnitude=managed and 1 or nativeMagnitude
        if not fixed and magnitude>.05 then
            local previousZ,previousError=-magnitude,evaluate(-magnitude,magnitude)
            for i=1,24 do
                local z=-magnitude+2*magnitude*i/24
                local error=evaluate(z,magnitude)
                if error and previousError and error*previousError<0 then
                    local lo,hi,loError=previousZ,z,previousError
                    for _=1,12 do
                        local mid=(lo+hi)*.5;local current=evaluate(mid,magnitude)
                        if not current then break end
                        if current*loError>0 then lo=mid;loError=current else hi=mid end
                    end
                end
                previousZ,previousError=z,error
            end
        end
        if not best then return nil,fixed and 'No safe sharp with current native tilt'or 'No safe sharp: tilt/partial or contact limit'end
        best.evaluations=evaluations
        return best
    end
    return api
end
