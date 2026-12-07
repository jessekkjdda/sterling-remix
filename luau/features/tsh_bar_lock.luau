-- V59: native ground charging and reduced movement loss; requested air gain uses the native spring.
-- The game keeps BindToMovement and its Charge cell. Only airborne gain writes a target of one.
return function(runtime)
    return function(context)
        local player,run=context.LP,context.S.RunService
        local LOSS_SPEED_FACTOR=.5
        local enabled,dead,busy=false,false,false
        local generation,nextTry=0,0
        local owned,heartbeat
        local phaseListeners={}
        local api={}
        local function target(current)
            if not current or type(current.Special)~='function' then return nil end
            local ok,value=pcall(current.Special)
            return ok and type(value)=='table' and value.Id=='TimeskipShoyo' and value or nil
        end
        local function serving()
            return player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true
        end
        local function active(entry)
            if entry.closed or not enabled or dead or context.unloaded or serving() then return false end
            local current=entry.controller
            if current.UpdateSpring~=entry.wrapper or current.Debounce or not target(current) then return false end
            local char=player.Character;local hum=char and char:FindFirstChildOfClass('Humanoid')
            return char and char.Parent and current.Character==char and hum and hum.Parent and hum.Health>0
                and (type(current.ChargeVisibility)~='function' or current.ChargeVisibility()~=false)
        end
        local function onGround(entry)
            local char=player.Character;local hum=char and char:FindFirstChildOfClass('Humanoid')
            -- Exactly the native movement controller's two airborne conditions.
            return char and hum and not char:GetAttribute('Jumping') and hum.FloorMaterial~=runtime.Enum.Material.Air
        end
        local function nativeParameters(entry)
            if entry.controller.UpdateSpring~=entry.wrapper then return end
            entry.reduced=false;entry.airOverride=false
            local current=entry.controller;local special=target(current)
            if current.Debounce and special then
                local data=special.Metadata and special.Metadata.Spring or {}
                entry.original(current,{Speed=(data.Speed or 30)*.2,Damping=data.Damping or 1})
            elseif special then
                entry.original(current,entry.lastOptions and table.clone(entry.lastOptions) or nil)
            else entry.original(current) end
        end
        local function lossSpeed(entry)
            local special=target(entry.controller)
            local data=special and special.Metadata and special.Metadata.Spring or {}
            return (data.Speed or 30)*LOSS_SPEED_FACTOR
        end
        local function acceptNativeDirection(entry)
            local current=entry.controller
            if type(current.CurrentDirection)~='function' or type(current.Direction)~='function' then return end
            local direction=current.CurrentDirection()
            -- The game already measured this direction. Accept it after a real loss
            -- pulse so its next heartbeat can recharge without first emptying the bar.
            if direction~=nil and current.Direction()~=direction then current.Direction(direction) end
        end
        local function cancelAir(entry)
            if entry.pendingAir then pcall(runtime.task.cancel,entry.pendingAir);entry.pendingAir=nil end
        end
        local function requestAir(entry)
            if entry.pendingAir or not active(entry) or onGround(entry) or entry.controller.Charge()>=1
                or entry.controller.ChargeSpring()>=1-.0001 then return end
            local cycle,char=generation,player.Character
            -- Vide strict mode forbids writing a source from its own active effect.
            -- Defer to the next scheduler resumption, never a timed ground-grace window.
            entry.pendingAir=runtime.task.defer(function()
                entry.pendingAir=nil
                if cycle~=generation or player.Character~=char or not active(entry) or onGround(entry) then return end
                local current=entry.controller
                if current.Charge()>=1 or current.ChargeSpring()>=1-.0001 then return end
                entry.original(current);entry.reduced=false;entry.airOverride=true
                current.Charge(1)
            end)
        end
        local function applyLoss(entry)
            if not active(entry) then return end
            local current=entry.controller
            if not onGround(entry) then requestAir(entry);return end
            local goal=current.Charge();local observed=current.ChargeSpring()
            if type(goal)=='number' and type(observed)=='number' and goal<observed then
                entry.original(current,{Speed=lossSpeed(entry)})
                entry.reduced=true;acceptNativeDirection(entry)
            elseif entry.reduced then nativeParameters(entry) end
        end
        local function uninstall()
            local entry=owned;owned=nil
            if not entry then return end
            entry.closed=true
            cancelAir(entry)
            if entry.dispose then pcall(entry.dispose);entry.dispose=nil end
            if entry.controller.UpdateSpring==entry.wrapper then
                local releaseAir=entry.airOverride and target(entry.controller) and not onGround(entry) and not entry.controller.Debounce
                if entry.reduced or entry.airOverride then pcall(nativeParameters,entry) end
                entry.controller.UpdateSpring=entry.original
                if releaseAir and entry.controller.Charge()==1 then
                    pcall(entry.controller.Charge,entry.controller.ChargeSpring())
                end
            end
        end
        local function install(current,vide)
            local entry={controller=current,original=current.UpdateSpring,reduced=false}
            entry.wrapper=function(self,options,...)
                entry.lastOptions=type(options)=='table' and table.clone(options) or nil
                if onGround(entry) then entry.airOverride=false end
                local resetRequest=type(options)=='table' and options.Speed==20
                local defaultRequest=options==nil or type(options)=='table' and options.Speed==nil
                local goal,observed=current.Charge(),current.ChargeSpring()
                local losing=defaultRequest and type(goal)=='number' and type(observed)=='number' and goal<observed
                if self==current and active(entry) and onGround(entry) and (resetRequest or losing) then
                    local adjusted=type(options)=='table' and table.clone(options) or {};adjusted.Speed=lossSpeed(entry)
                    local result=entry.original(self,adjusted,...)
                    entry.reduced=true;acceptNativeDirection(entry)
                    return result
                end
                entry.reduced=false
                return entry.original(self,options,...)
            end
            current.UpdateSpring=entry.wrapper
            local ok,dispose=pcall(vide.root,function()
                vide.effect(function()
                    current.Charge() -- Track only the game's original target cell.
                    vide.untrack(function() applyLoss(entry) end)
                end)
            end)
            if not ok or type(dispose)~='function' then
                entry.closed=true
                if current.UpdateSpring==entry.wrapper then
                    if entry.reduced then pcall(nativeParameters,entry) end
                    current.UpdateSpring=entry.original
                end
                return false
            end
            entry.dispose=dispose;owned=entry
            return true
        end
        local function monitor()
            if dead or not enabled or context.unloaded or busy then return end
            if owned then
                if not target(owned.controller) or owned.controller.UpdateSpring~=owned.wrapper then
                    uninstall();nextTry=runtime.os.clock()+.5
                elseif not active(owned) then
                    cancelAir(owned)
                    if owned.reduced or owned.airOverride then pcall(nativeParameters,owned) end
                elseif not onGround(owned) then requestAir(owned)
                else cancelAir(owned)
                end
                return
            end
            if runtime.os.clock()<nextTry then return end
            nextTry=runtime.os.clock()+.5;busy=true
            local cycle=generation
            pcall(function()
                local current=context.knit.controller('SpecialController')
                if not target(current) or type(current.UpdateSpring)~='function' or type(current.Charge)~='function'
                    or type(current.ChargeSpring)~='function' then return end
                local packages=context.S.ReplicatedStorage:FindFirstChild('Packages')
                local script=packages and packages:FindFirstChild('Vide')
                local vide=script and runtime.require(script)
                if not vide or type(vide.root)~='function' or type(vide.effect)~='function' or type(vide.untrack)~='function' then return end
                if cycle~=generation or not enabled or dead or context.unloaded then return end
                install(current,vide)
            end)
            busy=false
        end
        local function phaseChanged()
            local entry=owned
            if not entry then return end
            if serving() then
                cancelAir(entry)
                if entry.reduced or entry.airOverride then pcall(nativeParameters,entry) end
            else pcall(applyLoss,entry) end
        end
        function api.SetEnabled(value)
            value=value==true
            if dead or value==enabled or value and context.unloaded then return end
            enabled=value;generation+=1
            if value then
                nextTry=0
                heartbeat=run.Heartbeat:Connect(monitor)
                for _,name in {'Context_IsServing','Context_IsHitting'} do
                    phaseListeners[#phaseListeners+1]=player:GetAttributeChangedSignal(name):Connect(phaseChanged)
                end
                monitor()
            else
                if heartbeat then heartbeat:Disconnect();heartbeat=nil end
                for _,connection in ipairs(phaseListeners) do connection:Disconnect() end
                table.clear(phaseListeners);uninstall()
            end
        end
        function api.Destroy() if dead then return end;api.SetEnabled(false);dead=true end
        context.maid:Give(api.Destroy)
        return api
    end
end
