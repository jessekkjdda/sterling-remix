-- Free-flight prediction for Auto Corner. All inputs are plain values.
-- Uses the same gravity-first step and spherecast displacement as Common.Physics.
return function(runtime)
    local vector = runtime.Vector3.new
    local abs, sqrt, sin, cos = math.abs, math.sqrt, math.sin, math.cos
    local function finite(n) return type(n)=='number' and n==n and abs(n)<math.huge end
    local function valid(v) return runtime.typeof(v)=='Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z) end
    local api = {}

    function api.predict(origin, flat, speed, pitch, gravity, step, contactY, net)
        local horizontal = speed*cos(pitch)
        if horizontal<=.001 then return nil end
        local velocityY, height, distance, elapsed = speed*sin(pitch), origin.Y, 0, 0
        local blocked = false
        for _=1,math.ceil(12/step)+2 do
            velocityY -= gravity*step
            local castY = (velocityY-1)*step
            local nextDistance = distance+horizontal*step
            local nextHeight = height+velocityY*step
            if net then
                -- Test the expanded collision box over this segment, not only its centre plane.
                local dz=flat.Z*horizontal*step
                if abs(dz)>.000001 then
                    local z0=origin.Z+flat.Z*distance
                    local z1=z0+dz
                    local near=net.z-(dz>0 and net.halfDepth or -net.halfDepth)
                    if (near-z0)/dz>=0 and (near-z0)/dz<=1 then
                        local fraction=(near-z0)/dz
                        local x=origin.X+flat.X*(distance+horizontal*step*fraction)
                        if abs(x-net.x)<=net.halfWidth and height+castY*fraction<=net.top then blocked=true end
                    elseif math.min(z0,z1)<=net.z+net.halfDepth and math.max(z0,z1)>=net.z-net.halfDepth then
                        local x=origin.X+flat.X*distance
                        if abs(x-net.x)<=net.halfWidth and math.min(height,height+castY)<=net.top then blocked=true end
                    end
                end
            end
            if castY<0 and height+castY<=contactY then
                local fraction=math.clamp((contactY-height)/castY,0,1)
                local reach=distance+horizontal*step*fraction
                return {distance=reach,time=elapsed+step*fraction,blocked=blocked,
                    position=vector(origin.X+flat.X*reach,contactY,origin.Z+flat.Z*reach)}
            end
            height, distance, elapsed = nextHeight, nextDistance, elapsed+step
            if elapsed>12 then break end
        end
        return nil
    end

    function api.solve(origin, target, speed, gravity, step, net)
        if not valid(origin) or not valid(target) or not finite(speed) or speed<1 or speed>600
            or not finite(gravity) or gravity<=0 or not finite(step) or step<=0 then return nil end
        step=math.clamp(step,1/240,1/15)
        if origin.Y<=target.Y+.001 then return nil end
        local dx,dz=target.X-origin.X,target.Z-origin.Z
        local distance=sqrt(dx*dx+dz*dz)
        if distance<.01 then return nil end
        local flat=vector(dx/distance,0,dz/distance)
        -- Search both branches. A low arc can hit the net; its higher counterpart may clear it.
        local previousPitch=math.rad(-85)
        local previous=api.predict(origin,flat,speed,previousPitch,gravity,step,target.Y,nil)
        local solutions={}
        for degrees=-83,85,2 do
            local pitch=math.rad(degrees)
            local current=api.predict(origin,flat,speed,pitch,gravity,step,target.Y,nil)
            if previous and current and (previous.distance-distance)*(current.distance-distance)<=0 then
                local lo,hi=previousPitch,pitch
                local increasing=current.distance>=previous.distance
                for _=1,30 do
                    local middle=(lo+hi)*.5
                    local result=api.predict(origin,flat,speed,middle,gravity,step,target.Y,nil)
                    if not result then break end
                    if (result.distance<distance)==increasing then lo=middle else hi=middle end
                end
                local angle=(lo+hi)*.5
                local result=api.predict(origin,flat,speed,angle,gravity,step,target.Y,net)
                if result and not result.blocked and abs(result.distance-distance)<.01 then
                    result.direction=vector(flat.X*cos(angle),sin(angle),flat.Z*cos(angle))
                    result.pitch=angle;result.target=target
                    solutions[#solutions+1]=result
                end
            end
            previousPitch,previous=pitch,current
        end
        table.sort(solutions,function(a,b) return a.time<b.time end)
        return solutions[1]
    end
    return api
end
