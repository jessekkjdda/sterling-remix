-- Pure camera-target selection and bounded, post-contact partial assistance.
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
    function api.select(cameraPosition,cameraLook,targets,sign,cone)
        local look=flat(cameraLook)
        if not valid(cameraPosition)or not look or look.Z*sign<=.025 or type(targets)~='table'then return nil end
        cone=finite(cone)and math.clamp(cone,5,35)or 25
        local threshold=math.cos(math.rad(cone));local best,score,second
        for _,target in ipairs(targets)do
            local direction=flat(target.position-cameraPosition)
            local alignment=direction and dot(look,direction)
            if alignment and alignment>=threshold then
                if not score or alignment>score then second=score;score=alignment;best=target
                elseif not second or alignment>second then second=alignment end
            end
        end
        -- Looking between symmetric points is not an instruction to pick a side.
        if second and score-second<.005 then return nil end
        return best
    end
    function api.solve(spec)
        local targets=api.targets(spec)
        if not targets then return nil,'Court targets unavailable'end
        local selected=api.select(spec.cameraPosition,spec.cameraLook,targets,spec.sign,spec.cone)
        if not selected then return nil,'Aim toward a sharp target'end
        if not model.isTsh(spec.style)then return nil,'Sharp model: TSH only'end
        if not finite(spec.normalCharge)or spec.normalCharge<.95 or spec.normalCharge>1.05 then return nil,'Use full normal charge'end
        if not finite(spec.charge)or not(spec.charge<=.03 or spec.charge>=.95 and spec.charge<=1.05)then return nil,'TSH charge outside measured range'end
        if not finite(spec.spikePower)or math.abs(spec.spikePower-1.3)>.001 then return nil,'Modified spike power'end
        if not valid(spec.origin)or not valid(spec.contact)or not valid(spec.tilt)then return nil,'Contact unavailable'end
        local gravity=model.gravity(spec.gravity,spec.charge)
        if not gravity then return nil,'Modified ball gravity'end
        local heading=flat(selected.position-spec.origin);local body=flat(spec.bodyLook)
        if not heading or not body or math.abs(heading.Z)<.05 then return nil,'Sharp angle unavailable'end
        local rightBody=v(-body.Z,0,body.X);local backBody=-body
        local move=v(spec.tilt.X,0,spec.tilt.Z);local magnitude=move.Magnitude
        if not finite(magnitude)or magnitude>1.01 or math.abs(spec.tilt.Y-1)>.01 then return nil,'Unsupported native tilt'end
        local x0,z0=dot(move,rightBody),dot(move,backBody)
        local angle=magnitude>.05 and math.atan2(x0,z0)or 0
        local maxCorrection=math.rad(math.clamp(spec.partialAssist or 60,0,90))
        local right,back=v(-heading.Z,0,heading.X),-heading
        local distance=v(selected.position.X-spec.origin.X,0,selected.position.Z-spec.origin.Z).Magnitude
        local netDistance=math.abs((spec.netZ-spec.origin.Z)/heading.Z)
        local best
        local function evaluate(delta)
            local a=angle-delta
            local x,z=magnitude*math.sin(a),magnitude*math.cos(a)
            if magnitude<=.05 then x,z=0,0 end
            local horizontal,vertical=model.predict(spec.charge,z,spec.contact,spec.origin.Y-spec.floor,netDistance)
            if not horizontal then return nil end
            local result=flight.flight(spec.origin,heading,horizontal,vertical,gravity,spec.step,selected.position.Y,spec.net)
            if not result then return nil end
            local error=result.distance-distance;local p=result.position
            local inside=math.abs(p.X-spec.center.X)<=spec.half.X-math.max(spec.radius+.25,selected.margin-.6)
                and math.abs(p.Z-spec.center.Z)<=spec.half.Z-selected.margin
                and(p.Z-spec.netZ)*spec.sign>spec.radius+.5
                and(p.Z-spec.netZ)*spec.sign<=selected.maxDepth
            if not result.blocked and inside and math.abs(error)<=.6 then
                local score=math.abs(error)+math.abs(delta)*.02
                if not best or score<best.score then
                    result.direction=heading;result.tilt=right*x+back*z+v(0,spec.tilt.Y,0)
                    result.error=math.abs(error);result.score=score;result.lane=selected.lane;result.target=selected.position
                    result.partialDelta=math.deg(delta);result.nativePartial=math.deg(angle)
                    result.horizontal=horizontal;result.vertical=vertical;result.gravity=gravity;best=result
                end
            end
            return error
        end
        evaluate(0)
        if magnitude>.05 and maxCorrection>.00001 then
            local previousDelta,previousError=-maxCorrection,evaluate(-maxCorrection)
            for i=1,24 do
                local delta=-maxCorrection+2*maxCorrection*i/24
                local error=evaluate(delta)
                if error and previousError and error*previousError<0 then
                    local lo,hi,loError=previousDelta,delta,previousError
                    for _=1,12 do
                        local mid=(lo+hi)*.5;local current=evaluate(mid)
                        if not current then break end
                        if current*loError>0 then lo=mid;loError=current else hi=mid end
                    end
                end
                previousDelta,previousError=delta,error
            end
        end
        if not best then return nil,'No safe sharp within partial limit'end
        return best
    end
    return api
end
