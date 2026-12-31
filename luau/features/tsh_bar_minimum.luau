-- Threshold mapping over the live native output, without feeding a boost back into it.
-- Native movement, target, spring speed, charge/loss and cooldown stay authoritative.
return function(runtime)
    return function(context)
        local player,run=context.LP,context.S.RunService
        local enabled,dead=false,false
        local threshold=.95
        local entry,heartbeat,gui,guiAdded;local tracked={};local retryAt,scanAt=0,0
        local api={};local stats={enabled=false,active=false,threshold=95,boosts=0}
        context.tshMinimumStats=stats
        local function finite(n)return type(n)=='number'and n==n and math.abs(n)<math.huge end
        local function specialOf(current)
            if not current or type(current.Special)~='function'then return nil end
            local ok,special=pcall(current.Special)
            return ok and type(special)=='table'and special.Id=='TimeskipShoyo'and special or nil
        end
        local function allowed(e)
            if dead or not enabled or context.unloaded or not e or e.current.ChargeSpring~=e.wrapper
                or e.current.Debounce or not specialOf(e.current)then return false end
            local character=player.Character
            local hum=character and character:FindFirstChildOfClass('Humanoid')
            return character==e.character and e.current.Character==character and character.Parent and hum and hum.Parent and hum.Health>0
                and player:GetAttribute('Context_IsServing')~=true and player:GetAttribute('Context_IsHitting')~=true
                and(type(e.current.ChargeVisibility)~='function'or e.current.ChargeVisibility()~=false)
        end
        local function qualifies(e,value)return finite(value)and value>=threshold and allowed(e)end
        local function offset(e,mapped)
            local read=e.current.ChargeSpring==e.wrapper and e.original or e.current.ChargeSpring
            local value=type(read)=='function'and read()or 0
            if not finite(value)then value=0 end
            if mapped and qualifies(e,value)then value=1 end
            local special=specialOf(e.current);local image=special and special.Metadata and special.Metadata.BarImage
            value=math.clamp(value,0,1)
            return runtime.Vector2.new(image and image.Reverse and .5-value or value-.5,0)
        end
        local function isGradient(gradient)
            if not gradient:IsA('UIGradient')or gradient.Name~='UIGradient'then return false end
            local fill=gradient.Parent;local bar=fill and fill.Parent
            return fill and fill.Name=='Fill'and bar and bar.Name=='SpecialCharge'and bar.Parent
                and bar.Parent.Name=='UltimateCharge'and gui and gradient:IsDescendantOf(gui)
        end
        local function paint(gradient)
            local record=tracked[gradient];local e=entry
            if not record or record.writing or not e or not isGradient(gradient)then return end
            local nextOffset=offset(e,true);local current=gradient.Offset
            if current and current.X==nextOffset.X and current.Y==nextOffset.Y then return end
            record.writing=true;pcall(function()gradient.Offset=nextOffset end);record.writing=false
        end
        local function clearHud()
            for gradient,record in pairs(tracked)do
                tracked[gradient]=nil;record.connection:Disconnect()
                if entry and gradient.Parent then pcall(function()gradient.Offset=offset(entry,false)end)end
            end
            if guiAdded then guiAdded:Disconnect();guiAdded=nil end
            gui=nil;scanAt=0
        end
        local function track(gradient)
            if tracked[gradient]or not isGradient(gradient)then return end
            local record={writing=false};tracked[gradient]=record
            record.connection=gradient:GetPropertyChangedSignal('Offset'):Connect(function()paint(gradient)end)
            paint(gradient)
        end
        local function hud()
            local nextGui=player:FindFirstChildOfClass('PlayerGui')
            if nextGui~=gui then
                clearHud();gui=nextGui
                if gui then guiAdded=gui.DescendantAdded:Connect(track)end
            end
            if gui and runtime.os.clock()>=scanAt then
                scanAt=runtime.os.clock()+1
                for gradient,record in pairs(tracked)do
                    if not isGradient(gradient)then record.connection:Disconnect();tracked[gradient]=nil end
                end
                for _,child in ipairs(gui:GetDescendants())do track(child)end
            end
            for gradient in pairs(tracked)do paint(gradient)end
        end
        local function uninstall()
            clearHud();local e=entry;entry=nil;stats.active=false
            if e and e.current.ChargeSpring==e.wrapper then e.current.ChargeSpring=e.original end
        end
        local function install(current)
            local e={current=current,original=current.ChargeSpring,character=current.Character}
            e.wrapper=function(...)
                if select('#',...)>0 then return e.original(...)end
                local value=e.original()
                return qualifies(e,value)and 1 or value
            end
            current.ChargeSpring=e.wrapper;entry=e
        end
        local function step()
            if dead or not enabled or context.unloaded then return end
            if entry and(entry.current.ChargeSpring~=entry.wrapper or entry.current.Character~=entry.character
                or not specialOf(entry.current))then uninstall();retryAt=0 end
            if not entry then
                if runtime.os.clock()<retryAt then return end
                retryAt=runtime.os.clock()+.5
                local current=context.knit.controller('SpecialController')
                if not specialOf(current)or type(current.ChargeSpring)~='function'then return end
                install(current)
            end
            local observed=entry.original();local active=qualifies(entry,observed)
            if active and not stats.active then stats.boosts+=1 end
            stats.active=active;stats.native=observed;stats.effective=active and 1 or observed
            hud()
        end
        local function monitor()
            local ok,message=pcall(step)
            if not ok then uninstall();retryAt=runtime.os.clock()+.5;stats.error=tostring(message)end
        end
        function api.SetPercent(value)
            if not finite(value)then return end
            threshold=math.clamp(value,0,100)/100;stats.threshold=threshold*100
            if enabled then monitor()end
        end
        function api.SetEnabled(value)
            value=value==true
            if dead or enabled==value then return end
            enabled=value;stats.enabled=value
            if value then retryAt=0;heartbeat=run.Heartbeat:Connect(monitor);monitor()
            else if heartbeat then heartbeat:Disconnect();heartbeat=nil end;uninstall()end
        end
        function api.Destroy()if dead then return end;api.SetEnabled(false);dead=true end
        context.maid:Give(api.Destroy)
        return api
    end
end
