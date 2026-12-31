-- Gravity-first free flight, including the native spherecast's -1 stud/s.
-- Closed-form step counts avoid a frame-by-frame simulation inside Interact.
return function(runtime)
    local vector=runtime.Vector3.new
    local abs,sqrt=math.abs,math.sqrt
    local function finite(n) return type(n)=='number' and n==n and abs(n)<math.huge end
    local function valid(v) return runtime.typeof(v)=='Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z) end
    local api={}

    function api.flight(origin,flat,horizontal,vertical,gravity,step,contactY,net)
        if not valid(origin) or not valid(flat) or not finite(horizontal) or horizontal<=.001
            or not finite(vertical) or not finite(gravity) or gravity<=0 or not finite(step) or step<=0
            or not finite(contactY) or origin.Y<=contactY then return nil end
        step=math.clamp(step,1/240,1/15)
        local a=.5*gravity*step*step
        local b=a-vertical*step
        local c=origin.Y-contactY-step
        local n=1
        if not (vertical-gravity*step<1 and origin.Y+(vertical-gravity*step-1)*step<=contactY) then
            local discriminant=b*b+4*a*c
            if discriminant<0 then return nil end
            -- Avoid cancellation for downward launches.
            local denominator=sqrt(discriminant)+b
            local root=b>=0 and c>=0 and denominator>0 and 2*c/denominator or (sqrt(discriminant)-b)/(2*a)
            n=math.max(1,math.ceil(root-1e-9))
        end
        local function height(k) return origin.Y+k*step*vertical-a*k*(k+1) end
        local function crosses(k) return vertical-k*gravity*step<1 and height(k)-step<=contactY end
        if n>1 and crosses(n-1) then n-=1 end
        if not crosses(n) then n+=1 end
        if not crosses(n) or n*step>12+step then return nil end
        local before=height(n-1)
        local cast=(vertical-n*gravity*step-1)*step
        if cast>=0 then return nil end
        local fraction=math.clamp((contactY-before)/cast,0,1)
        local time=(n-1+fraction)*step
        local distance=horizontal*time
        local blocked=false
        if net then
            local enter,leave=0,time
            for _,axis in {'X','Z'} do
                local center=axis=='X' and net.x or net.z
                local half=axis=='X' and net.halfWidth or net.halfDepth
                local velocity=flat[axis]*horizontal
                if abs(velocity)<1e-9 then
                    if abs(origin[axis]-center)>half then enter=math.huge;break end
                else
                    local t0,t1=(center-half-origin[axis])/velocity,(center+half-origin[axis])/velocity
                    if t0>t1 then t0,t1=t1,t0 end
                    enter=math.max(enter,t0);leave=math.min(leave,t1)
                end
            end
            if enter<=leave then
                -- Conservative lower envelope of the discrete cast segments.
                -- Concavity puts its minimum at an end of the net interval.
                local function low(t)
                    return origin.Y+vertical*t-.5*gravity*t*(t+step)-step-gravity*step*step/8
                end
                blocked=math.min(low(enter),low(leave))<=net.top
            end
        end
        return {distance=distance,time=time,blocked=blocked,
            position=vector(origin.X+flat.X*distance,contactY,origin.Z+flat.Z*distance)}
    end

    return api
end
