-- Read-only, short yaw extrapolation. It only suggests preparation; never grants a hit.
local motion=require('./receive_motion')
return function(runtime)
    local api={};local last,rate,streak,lastTurn
    local v,cf=runtime.Vector3.new,runtime.CFrame
    local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
    local function vector(p) return runtime.typeof(p)=='Vector3' and finite(p.X) and finite(p.Y) and finite(p.Z) end
    local function yaw(frame)
        local look=frame.LookVector
        if look.X*look.X+look.Z*look.Z<.25 or frame.UpVector.Y<.85 then return nil end
        return math.atan2(-look.X,-look.Z)
    end
    function api.reset() last=nil;rate=nil;streak=0;lastTurn=nil end
    api.reset()
    function api.observe(character,root,frame,size,now,delta)
        if not root or not root.Parent or not finite(now) then api.reset();return nil end
        local angle=yaw(root.CFrame)
        if not angle then api.reset();return nil end
        local sample={character=character,root=root,frame=root.CFrame,position=root.CFrame.Position,
            relative=root.CFrame:ToObjectSpace(frame),size=size,time=now,yaw=angle}
        if not finite(angle) or not vector(sample.position) or not vector(size) then api.reset();return nil end
        local old=last
        if not old or old.root~=root or old.character~=character or now-old.time>.075
            or (old.size-size).Magnitude>.001 or (old.position-sample.position).Magnitude>8
            or (old.relative.Position-sample.relative.Position).Magnitude>.1
            or old.relative.LookVector:Dot(sample.relative.LookVector)<.9995
            or old.relative.UpVector:Dot(sample.relative.UpVector)<.9995 then
            api.reset();last=sample;return nil
        end
        local elapsed=now-old.time
        local difference=math.atan2(math.sin(angle-old.yaw),math.cos(angle-old.yaw))
        if elapsed<=1e-5 then return nil end
        if math.abs(difference)<1e-5 or elapsed<1/300 then
            if not lastTurn or now-lastTurn.time>math.min(.025,lastTurn.interval*1.5) then
                -- Render may sample the same physics pose several times. Preserve
                -- its time span, so the next pose is not mistaken for a fast snap.
                if elapsed>.04 then rate=nil;streak=0;last=sample;lastTurn=nil end
                return nil
            end
            local current=table.clone(lastTurn)
            current.frame=sample.frame;current.relative=sample.relative
            if finite(delta) and delta>0 then current.horizon=math.min(current.horizon,delta*2) end
            return current
        end
        last=sample
        local current=difference/elapsed
        local velocity=(sample.position-old.position)/elapsed
        if math.abs(difference)>math.rad(15) or math.abs(current)<math.rad(12)
            or math.abs(current)>math.rad(1080) or not vector(velocity) or velocity.Magnitude>120 then
            rate=nil;streak=0;lastTurn=nil;return nil
        end
        local stable=rate and rate*current>0
            and math.abs(current-rate)<=math.max(math.abs(rate)*.5,math.rad(30))
        streak=stable and streak+1 or 1
        local estimate=stable and math.sign(current)*math.min(math.abs(current),math.abs(rate)) or current
        rate=current
        if streak<2 then lastTurn=nil;return nil end
        local step=finite(delta) and delta>0 and math.clamp(delta,1/240,1/30) or 1/60
        lastTurn={time=now,interval=elapsed,rate=estimate,velocity=velocity,frame=root.CFrame,
            relative=sample.relative,horizon=math.min(.04,step*2,math.rad(15)/math.abs(estimate))}
        return lastTurn
    end
    function api.contact(turn,sample,size,ballVelocity)
        if not turn or not sample or not vector(ballVelocity) then return nil end
        local horizon=turn.horizon
        if not finite(horizon) or horizon<=0 then return nil end
        local steps=math.clamp(math.ceil(math.abs(turn.rate)*horizon/math.rad(2)),2,10)
        local rotation=turn.frame-turn.frame.Position
        local function frameAt(t)
            return cf.new(turn.frame.Position+turn.velocity*t)*cf.Angles(0,turn.rate*t,0)*rotation*turn.relative
        end
        local first
        for _,part in pairs(sample.parts) do
            if not vector(part.position) then continue end
            local previous=frameAt(0):PointToObjectSpace(part.position)
            for i=1,steps do
                local t=horizon*i/steps
                local current=frameAt(t):PointToObjectSpace(part.position+ballVelocity*t)
                local entry,leave=motion.segment(previous,current,size*.5,part.radius)
                if entry and leave>entry then
                    local time=horizon*(i-1+entry)/steps
                    if time>1e-6 and (not first or time<first) then first=time end
                    break
                end
                previous=current
            end
        end
        return first
    end
    return api
end
