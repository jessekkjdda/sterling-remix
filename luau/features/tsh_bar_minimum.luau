-- Native charging up to a user threshold, then a full-charge latch until consumption.
-- Original/Legit modes are separate; only this requested mode snaps at the threshold.
return function(runtime)
    return function(context)
        local player,run=context.LP,context.S.RunService
        local enabled,dead=false,false
        local threshold=.95
        local entry,heartbeat;local listeners={};local retryAt=0
        local api={};local stats={enabled=false,latched=false,threshold=95,boosts=0}
        context.tshMinimumStats=stats
        local function finite(n)return type(n)=='number'and n==n and math.abs(n)<math.huge end
        local function target(current)
            if not current or type(current.Special)~='function'then return nil end
            local ok,special=pcall(current.Special)
            return ok and type(special)=='table'and special.Id=='TimeskipShoyo'and special or nil
        end
        local function serving()
            return player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true
        end
        local function nativeParameters(e)
            if e.current.UpdateSpring~=e.update then return end
            local special=target(e.current)
            if e.current.Debounce and special then
                local data=special.Metadata and special.Metadata.Spring or {}
                e.update(e.current,{Speed=(data.Speed or 30)*.2,Damping=data.Damping or 1})
            else e.update(e.current)end
            e.boosted=false
        end
        local function release(e)
            if not e then return end
            e.allowed=false;e.latched=false;stats.latched=false
            if e.current.ChargeSpring==e.wrapper then
                if e.boosted then pcall(nativeParameters,e)end
                e.current.ChargeSpring=e.original
                if e.wroteTarget and target(e.current)and e.current.Character==e.character then
                    pcall(function()
                        if e.current.Charge()==1 then e.current.Charge(e.original())end
                    end)
                end
            end
        end
        local function uninstall()local old=entry;entry=nil;release(old)end
        local function canLatch(e)
            return not dead and enabled and not context.unloaded and e.allowed and e.latched
                and not e.current.Debounce and e.current.Character==e.character and player.Character==e.character
                and e.current.ChargeSpring==e.wrapper and target(e.current)~=nil
        end
        local function install(current)
            local e={current=current,original=current.ChargeSpring,update=current.UpdateSpring,character=current.Character,
                allowed=false,latched=false,armed=true,boosted=false}
            e.wrapper=function(...)
                if select('#',...)>0 then return e.original(...)end
                local value=e.original()
                if canLatch(e)then return 1 end
                return value
            end
            current.ChargeSpring=e.wrapper;entry=e
        end
        local function step()
            if dead or not enabled or context.unloaded then return end
            if entry and(entry.current.ChargeSpring~=entry.wrapper or entry.current.UpdateSpring~=entry.update
                or entry.current.Character~=entry.character or not target(entry.current))then uninstall();retryAt=0 end
            if not entry then
                if runtime.os.clock()<retryAt then return end
                retryAt=runtime.os.clock()+.5
                local current=context.knit.controller('SpecialController')
                if not target(current)or type(current.ChargeSpring)~='function'or type(current.Charge)~='function'
                    or type(current.UpdateSpring)~='function'then return end
                install(current)
            end
            local e=entry;local current=e.current
            local character=player.Character;local hum=character and character:FindFirstChildOfClass('Humanoid')
            local allowed=character and character.Parent and current.Character==character and hum and hum.Parent and hum.Health>0
                and not serving()and(type(current.ChargeVisibility)~='function'or current.ChargeVisibility()~=false)
            local observed=e.original()
            if not finite(observed)then return end
            if not allowed or current.Debounce then
                e.allowed=false;e.latched=false;stats.latched=false
                e.armed=threshold<=.0001 or observed<threshold-.005
                if e.boosted then nativeParameters(e)end
                return
            end
            e.allowed=true
            if observed<threshold-.005 then e.armed=true end
            if not e.latched and e.armed and observed>=threshold-.0001 then
                e.latched=true;stats.latched=true;stats.boosts+=1
                e.original(1)
            end
            if e.latched then
                -- Bring the underlying spring to the same full value after the snap;
                -- native movement bindings and the target source stay installed.
                if observed<1-1e-10 then e.update(current,{Speed=1000,Damping=1});e.boosted=true
                elseif e.boosted then nativeParameters(e)end
                if current.Charge()<1 then e.wroteTarget=true;current.Charge(1)end
            end
        end
        local function monitor()
            local ok,message=pcall(step)
            if not ok then uninstall();retryAt=runtime.os.clock()+.5;stats.error=tostring(message)end
        end
        local function phaseChanged()
            if entry and serving()then
                entry.allowed=false;entry.latched=false;entry.armed=false;stats.latched=false
                if entry.boosted then pcall(nativeParameters,entry)end
            end
            monitor()
        end
        function api.SetPercent(value)
            if not finite(value)then return end
            threshold=math.clamp(value,0,100)/100;stats.threshold=threshold*100
            if entry and not entry.latched and not entry.current.Debounce then entry.armed=true end
            if enabled then monitor()end
        end
        function api.SetEnabled(value)
            value=value==true
            if dead or enabled==value then return end
            enabled=value;stats.enabled=value
            if value then
                retryAt=0
                heartbeat=run.Heartbeat:Connect(monitor)
                for _,name in {'Context_IsServing','Context_IsHitting'}do listeners[#listeners+1]=player:GetAttributeChangedSignal(name):Connect(phaseChanged)end
                monitor()
            else
                if heartbeat then heartbeat:Disconnect();heartbeat=nil end
                for _,connection in ipairs(listeners)do connection:Disconnect()end
                table.clear(listeners);uninstall()
            end
        end
        function api.Destroy()if dead then return end;api.SetEnabled(false);dead=true end
        context.maid:Give(api.Destroy)
        return api
    end
end
