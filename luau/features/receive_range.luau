-- Legacy distance/closing-speed trigger. Opening an action never grants a hit.
return function(runtime)
    local api={radius=20,leadTime=.3,nearRadius=7}
    local history,candidates,inside,rearm={},{},{},{}
    local characterSeen
    local function finite(n)return type(n)=='number' and n==n and math.abs(n)<math.huge end
    local function vector(v)return runtime.typeof(v)=='Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z)end
    local function ballRoot(ball)
        local root=ball.PrimaryPart
        if root and root:IsA('BasePart') and root.Parent and root.Name~='HITBOX.BALL'then return root end
        for _,part in ipairs(ball:GetChildren())do
            if part:IsA('BasePart') and part.Name~='HITBOX.BALL'then return part end
        end
    end
    function api.invalidate(ball)history[ball]=nil end
    function api.reset()
        table.clear(history);table.clear(candidates);table.clear(inside);table.clear(rearm);characterSeen=nil
    end
    function api.candidates(character,balls)
        if characterSeen~=character then api.reset();characterSeen=character end
        table.clear(candidates);table.clear(inside);table.clear(rearm)
        local root=character and (character.PrimaryPart or character:FindFirstChild('HumanoidRootPart'))
        if not root or not root.Parent or not vector(root.Position)then return candidates,inside,rearm end
        local now=runtime.os.clock();local live={}
        for _,ball in ipairs(balls)do
            local part=ballRoot(ball)
            if part and vector(part.Position)then
                live[ball]=true
                local position=part.Position;local sample=history[ball]
                local id=ball:GetAttribute('ServerId');local velocity=runtime.Vector3.zero
                if sample and sample.part==part and sample.id==id then
                    velocity=sample.velocity
                    local delta=now-sample.time
                    if delta>.0005 then
                        if delta<=.5 then
                            velocity=(position-sample.position)/delta
                            if not vector(velocity)then velocity=runtime.Vector3.zero end
                            if (velocity-sample.velocity).Magnitude>30 then rearm[ball]=true end
                        else velocity=runtime.Vector3.zero;rearm[ball]=true end
                        sample.position=position;sample.time=now;sample.velocity=velocity
                    end
                else
                    history[ball]={part=part,id=id,position=position,time=now,velocity=velocity}
                end
                local difference=root.Position-position;local distance=difference.Magnitude
                if finite(distance) and distance<=api.radius then
                    inside[ball]=true
                    local closing=distance>.01 and velocity:Dot(difference/distance)or 0
                    if closing < -2 then rearm[ball]=true end
                    local near=distance<=api.nearRadius
                    local arrival=closing>1 and distance/closing or math.huge
                    if near or arrival<=api.leadTime then
                        candidates[#candidates+1]={ball=ball,time=near and 0 or arrival,distance=distance,kind='range'}
                    end
                end
            end
        end
        for ball in pairs(history)do if not live[ball]then history[ball]=nil end end
        table.sort(candidates,function(a,b)return a.time<b.time or a.time==b.time and a.distance<b.distance end)
        return candidates,inside,rearm
    end
    return api
end
