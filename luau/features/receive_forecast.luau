-- A forecast only opens the native action. It never grants predicted contact.
local motion=require('./receive_motion')
return function(runtime)
    local zero=runtime.Vector3.zero
    return function(frame,size,parts,velocity,acceleration,horizon,frameVelocity,eligible)
        if horizon<=0 then return nil end
        acceleration=acceleration or zero;frameVelocity=frameVelocity or zero
        local curved=acceleration.Magnitude>1e-4
        local steps=curved and math.clamp(math.ceil(horizon/.035),2,8) or 1
        local half=size*.5;local first
        local function accepted(start,finish)
            if start>1e-6 and (not eligible or eligible(start)) then return start end
            if not eligible or finish<=1e-6 then return nil end
            -- A geometric entry can precede the native range/team-side window.
            -- Search only inside this contact interval; prediction still cannot hit.
            local count=math.clamp(math.ceil((finish-start)*120),1,24)
            local previous=start
            for index=1,count do
                local time=start+(finish-start)*index/count
                if time>1e-6 and eligible(time) then
                    local low,high=previous,time
                    for _=1,7 do
                        local middle=(low+high)*.5
                        if middle>1e-6 and eligible(middle) then high=middle else low=middle end
                    end
                    return high
                end
                previous=time
            end
            return nil
        end
        for _,part in pairs(parts) do
            local previous=frame:PointToObjectSpace(part.position)
            for index=1,steps do
                local time=horizon*index/steps
                local world=part.position+(velocity-frameVelocity)*time+acceleration*(.5*time*time)
                local current=frame:PointToObjectSpace(world)
                local enter,leave=motion.segment(previous,current,half,part.radius)
                if enter and leave>enter then
                    -- Preserve the current-query rule for an approximation that
                    -- already overlaps at t0. Only a currently ineligible contact
                    -- may search onward to a later legal receive window.
                    if index==1 and enter<=1e-6 and eligible and eligible(0) then break end
                    local start=horizon*(index-1+enter)/steps
                    local finish=horizon*(index-1+leave)/steps
                    if first and start>=first then break end
                    local hit=accepted(start,math.min(finish,first or finish))
                    if hit then first=hit;break end
                    if not eligible then break end
                end
                previous=current
            end
        end
        return first
    end
end
