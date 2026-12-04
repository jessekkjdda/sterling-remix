-- Public SpecialController cells confirmed in both supplied 73956553001240 places.
-- Charge -> private movement spring -> ChargeSpring -> Orchestrator.SpecialCharge.
return function(runtime)
    return function(context)
        local player,run=context.LP,context.S.RunService
        local enabled,dead=false,false
        local controller,character,active
        local heartbeat,render
        local serveConnections={}
        local pendingResume
        local retryAt=0
        local binding
        local step
        local api={}
        local function specialOf(value)
            if not value or type(value.Special)~='function' then return nil end
            local ok,special=pcall(value.Special)
            return ok and type(special)=='table' and special or nil
        end
        local function target(value)
            local special=specialOf(value)
            return special and special.Id=='TimeskipShoyo' and special or nil
        end
        local function reset(clear)
            if active then
                local special=target(active)
                if special then
                    pcall(function()
                        if active.Debounce then
                            local spring=special.Metadata and special.Metadata.Spring or {}
                            active:UpdateSpring({Speed=(spring.Speed or 30)*.2,Damping=spring.Damping or 1})
                        else active:UpdateSpring() end
                    end)
                    if clear then pcall(function() active.Charge(0) end) end
                end
            end
            active=nil
        end
        local function resolve()
            if controller then return controller end
            if runtime.os.clock()<retryAt then return nil end
            retryAt=runtime.os.clock()+.5
            controller=context.knit.controller('SpecialController')
            return controller
        end
        local function serving()
            -- Common.State.getKey(Context, key), confirmed in both places.
            -- Common.Action.isServing treats either phase as part of the serve.
            return player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true
        end
        local function restoreBinding()
            local owned=binding;binding=nil
            if not owned then return end
            owned.dead=true
            if owned.connection then owned.connection:Disconnect();owned.connection=nil end
            if owned.controller.BindToMovement==owned.wrapper then
                owned.controller.BindToMovement=owned.original
                pcall(owned.controller.RefreshSpecial)
            end
        end
        local function controlBinding(current)
            if binding and binding.controller~=current then restoreBinding() end
            if not binding then
                if type(current.BindToMovement)~='function' or type(current.RefreshSpecial)~='function' then return false end
                local owned={controller=current,original=current.BindToMovement,controlled=false}
                owned.wrapper=function(self,...)
                    if owned.connection then owned.connection:Disconnect();owned.connection=nil end
                    owned.controlled=not owned.dead and enabled and not dead and not context.unloaded and target(self)~=nil and not serving()
                    if not owned.controlled then return owned.original(self,...) end
                    owned.connection=run.Heartbeat:Connect(function()
                        if binding==owned and not owned.dead then step() end
                    end)
                    return owned.connection
                end
                local ok=pcall(function() current.BindToMovement=owned.wrapper end)
                if not ok then return false end
                binding=owned
            end
            if not binding.controlled then
                local ok=pcall(current.RefreshSpecial)
                if not ok then restoreBinding();return false end
            end
            return binding and binding.controlled==true
        end
        local function updateDirection(current)
            local char=player.Character;local root=char and (char.PrimaryPart or char:FindFirstChild('HumanoidRootPart'))
            local hum=char and char:FindFirstChildOfClass('Humanoid')
            local vector=root and root.AssemblyLinearVelocity
            if not vector or vector.X*vector.X+vector.Z*vector.Z<=.01 then vector=hum and hum.MoveDirection end
            local name
            if vector then
                local flat=runtime.Vector3.new(vector.X,0,vector.Z)
                if flat.Magnitude>.001 then
                    flat=flat.Unit
                    local camera=context.S.Workspace.CurrentCamera
                    if camera then flat=camera.CFrame:VectorToObjectSpace(flat) end
                    if flat.Z>=.1 then name='Backward' elseif flat.Z<=-.1 then name='Forward'
                    elseif flat.X>=.1 then name='Right' elseif flat.X<=-.1 then name='Left' end
                end
            end
            if type(current.CurrentDirection)=='function' then current.CurrentDirection(name) end
            if type(current.Direction)=='function' then current.Direction(name) end
        end
        local function eligible(current)
            local currentCharacter=player.Character
            local humanoid=currentCharacter and currentCharacter:FindFirstChildOfClass('Humanoid')
            local root=currentCharacter and (currentCharacter.PrimaryPart or currentCharacter:FindFirstChild('HumanoidRootPart'))
            if not currentCharacter or not currentCharacter.Parent or not root or not humanoid or not humanoid.Parent or humanoid.Health<=0 then return false end
            if type(current.ChargeVisibility)=='function' then
                local ok,visible=pcall(current.ChargeVisibility)
                if ok and visible==false then return false end
            end
            -- Releasing keys, zero speed and an airborne apex must not drain the bar.
            return true
        end
        step=function()
            if dead or not enabled or context.unloaded then return end
            -- Restore native dynamics once, then leave all charge values to the
            -- game's own movement/serve logic throughout both serving phases.
            if serving() then
                reset(false)
                if binding and binding.controlled then
                    binding.controlled=false
                    pcall(binding.controller.RefreshSpecial)
                end
                return
            end
            local current=resolve()
            if not target(current) then reset(false);character=nil;return end
            if type(current.Charge)~='function' or type(current.ChargeSpring)~='function' or type(current.UpdateSpring)~='function' then return end
            local currentCharacter=player.Character
            if character~=currentCharacter then reset(true);character=currentCharacter end
            if not eligible(current) then reset(true);return end
            if not controlBinding(current) then reset(false);return end
            active=current
            -- The public method updates the spring used by the game's own render step.
            -- A fast, critically damped step prevents stale low values overwriting the cells.
            local ok=pcall(function()
                -- Debounce and the game's spike timers are never changed. The bar
                -- stays full even while idle, airborne or the native special timer is active.
                current:UpdateSpring({Speed=1000000,Damping=1})
                current.Charge(1)
                updateDirection(current)
                -- The game's spring, not this helper, writes ChargeSpring and
                -- supplies the UI and StyleSpecial.getSpecialChargeSpringed().
            end)
            if not ok then reset(false);controller=nil;retryAt=runtime.os.clock()+.5 end
        end
        local function cancelResume()
            if pendingResume then pcall(runtime.task.cancel,pendingResume);pendingResume=nil end
        end
        local function serveChanged()
            cancelResume()
            if serving() then step();return end
            -- Coalesce a synchronous IsServing -> IsHitting handoff. Resume in
            -- the same scheduler cycle, after both context attributes settle.
            pendingResume=runtime.task.defer(function()
                pendingResume=nil
                if enabled and not dead and not context.unloaded then step() end
            end)
        end
        function api.SetEnabled(value)
            value=value==true
            if dead or value==enabled then return end
            enabled=value
            if value then
                retryAt=0;controller=nil;character=nil
                heartbeat=run.Heartbeat:Connect(function()
                    if not binding or not binding.controlled then step() end
                end)
                render=run.RenderStepped:Connect(step)
                for _,name in {'Context_IsServing','Context_IsHitting'} do
                    serveConnections[#serveConnections+1]=player:GetAttributeChangedSignal(name):Connect(serveChanged)
                end
                step()
            else
                cancelResume()
                for _,connection in ipairs(serveConnections) do connection:Disconnect() end
                table.clear(serveConnections)
                if heartbeat then heartbeat:Disconnect();heartbeat=nil end
                if render then render:Disconnect();render=nil end
                reset(true);restoreBinding();controller=nil;character=nil
            end
        end
        function api.Destroy()
            if dead then return end
            api.SetEnabled(false);dead=true
        end
        context.maid:Give(api.Destroy)
        return api
    end
end
