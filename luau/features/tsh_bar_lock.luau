-- V58: native TSH charging, reduced turn loss and a short stop-to-jump grace period.
-- Only Charge/UpdateSpring are inputs. The game's spring, HUD and sender own the output.
return function(runtime)
    return function(context)
        local player,run=context.LP,context.S.RunService
        local STOP_GRACE,TURN_LOSS,TURN_DURATION=.12,.05,.30
        local enabled,dead=false,false
        local controller,binding,active,character,special
        local heartbeat,render,pendingResume
        local listeners={};local retryAt=0
        local lastAt,lastLook,lastDirection,lastMovingGoal,idleSince
        local jumpRequested,jumpUntil=false,0
        local turnFloor,turnUntil,turnReady=nil,0,0
        local api={};local step

        local function target(current)
            if not current or type(current.Special)~='function' then return nil end
            local ok,value=pcall(current.Special)
            return ok and type(value)=='table' and value.Id=='TimeskipShoyo' and value or nil
        end
        local function serving()
            return player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true
        end
        local function valueOf(current)
            local value=current.ChargeSpring()
            return type(value)=='number' and value==value and math.max(value,0) or 0
        end
        local function reset(clear)
            lastAt=nil;lastLook=nil;lastDirection=nil;lastMovingGoal=nil;idleSince=nil
            jumpRequested=false;jumpUntil=0
            turnFloor=nil;turnUntil=0;turnReady=0
            if active and target(active) then
                pcall(function()
                    local metadata=target(active).Metadata or {};local spring=metadata.Spring or {}
                    if active.Debounce then active:UpdateSpring({Speed=(spring.Speed or 30)*.2,Damping=spring.Damping or 1})
                    else active:UpdateSpring() end
                    if clear then active.Charge(0) end
                end)
            end
            active=nil
        end
        local function disconnect(cycle)
            if cycle and cycle.connection then cycle.connection:Disconnect();cycle.connection=nil end
        end
        local function configure(owned,cycle,stock)
            disconnect(cycle)
            cycle.controlled=not stock and not owned.closed and enabled and not dead and not context.unloaded
                and target(owned.controller)~=nil and not serving()
            owned.controlled=cycle.controlled
            if cycle.controlled then
                cycle.connection=run.Heartbeat:Connect(function() if cycle.live and binding==owned then step() end end)
            else cycle.connection=owned.original(owned.controller) end
        end
        local function restoreBinding()
            local owned=binding;binding=nil
            if not owned then return end
            owned.closed=true;owned.controlled=false
            if owned.controller.BindToMovement==owned.wrapper then
                owned.controller.BindToMovement=owned.original
                if owned.cycle and owned.cycle.live then configure(owned,owned.cycle,true) end
            elseif owned.cycle then owned.cycle.dispose() end
        end
        local function controlBinding(current)
            if binding and binding.controller~=current then restoreBinding() end
            if not binding then
                if type(current.BindToMovement)~='function' or type(current.RefreshSpecial)~='function' then return false end
                local owned={controller=current,original=current.BindToMovement}
                owned.wrapper=function()
                    if owned.cycle then owned.cycle.dispose() end
                    local cycle={live=true};owned.cycle=cycle
                    cycle.dispose=function()
                        if not cycle.live then return end
                        cycle.live=false;disconnect(cycle)
                        if owned.cycle==cycle then owned.cycle=nil;owned.controlled=false end
                    end
                    configure(owned,cycle,false)
                    -- Native release(t1) owns this cleanup function, including stock handoffs.
                    return cycle.dispose
                end
                current.BindToMovement=owned.wrapper;binding=owned
                -- Install once outside a serve. Never refresh the full special mid-action.
                local ok=pcall(current.RefreshSpecial)
                if not ok then restoreBinding();return false end
            elseif binding.cycle and binding.cycle.live and not binding.controlled then
                configure(binding,binding.cycle,false)
            end
            return binding and binding.controlled==true
        end
        local function resolve()
            if controller then return controller end
            if runtime.os.clock()<retryAt then return nil end
            retryAt=runtime.os.clock()+.5;controller=context.knit.controller('SpecialController')
            return controller
        end
        local function airborne(char,hum,now)
            local requested=hum.Jump==true
            if requested and not jumpRequested then jumpUntil=now+STOP_GRACE end
            jumpRequested=requested
            if char:GetAttribute('Jumping') or hum.FloorMaterial==runtime.Enum.Material.Air then return true end
            if type(hum.GetState)=='function' then
                local state=hum:GetState()
                if state==runtime.Enum.HumanoidStateType.Jumping or state==runtime.Enum.HumanoidStateType.Freefall then return true end
            end
            -- An input that never becomes a jump cannot hold charge on the ground forever.
            return requested and now<jumpUntil
        end
        local function directionOf(vector)
            -- Same camera-relative thresholds as SpecialController.Move.getDirection.
            if vector.Magnitude<.1 then return nil end
            if vector.Z>=.1 then return 'Backward' elseif vector.Z<=-.1 then return 'Forward'
            elseif vector.X>=.1 then return 'Right' elseif vector.X<=-.1 then return 'Left' end
            return nil
        end
        local function directionCells(current,name)
            if type(current.CurrentDirection)=='function' then current.CurrentDirection(name) end
            if type(current.Direction)=='function' then current.Direction(name) end
        end
        local function update(current,char,hum,root,now)
            local delta=lastAt and math.max(0,now-lastAt) or 0;lastAt=now
            local look=char:GetPivot().LookVector
            if current.Debounce then
                -- DebounceSprings already owns Charge(0), its spring speed and its timer.
                lastLook=look;lastDirection=nil;lastMovingGoal=nil;idleSince=nil;turnFloor=nil
                return
            end
            if airborne(char,hum,now) then
                -- Native jump rule: hold the spring's actual value, including partial charge.
                current.Charge(valueOf(current))
                lastLook=look;lastDirection=nil;lastMovingGoal=nil;idleSince=nil;turnFloor=nil
                return
            end
            local velocity=root.AssemblyLinearVelocity
            local flat=runtime.Vector3.new(velocity.X,0,velocity.Z)
            local camera=context.S.Workspace.CurrentCamera
            local vector=hum.WalkSpeed>0 and camera and camera.CFrame:VectorToObjectSpace(flat/hum.WalkSpeed) or nil
            local direction=vector and directionOf(vector)
            if vector and vector.Magnitude>.001 then
                local turned=lastMovingGoal~=nil and lastDirection~=direction
                if lastLook and lastLook.Magnitude>0 then
                    local angle=math.deg(math.acos(math.clamp(look:Dot(lastLook),-1,1)))
                    turned=turned or angle>288*math.max(delta,1/240)
                end
                local goal=vector.Magnitude
                if turned and now>=turnReady and valueOf(current)>.05 then
                    turnFloor=valueOf(current)*(1-TURN_LOSS)
                    turnUntil=now+TURN_DURATION;turnReady=turnUntil
                end
                lastMovingGoal=goal;idleSince=nil
                if turnFloor and now<turnUntil then goal=math.min(goal,turnFloor) else turnFloor=nil end
                current:UpdateSpring();current.Charge(goal)
                lastDirection=direction;directionCells(current,direction)
            else
                if not idleSince then idleSince=now end
                turnFloor=nil
                if lastMovingGoal and now-idleSince<STOP_GRACE then
                    -- Preserve a brief release before jump intent/air state arrives.
                    current:UpdateSpring();current.Charge(lastMovingGoal)
                else
                    -- Native direction-to-idle decay uses Speed=20, not an output-cell reset.
                    current:UpdateSpring({Speed=20});current.Charge(0)
                    lastDirection=nil;lastMovingGoal=nil
                end
                directionCells(current,nil)
            end
            lastLook=look
        end
        step=function()
            if dead or not enabled or context.unloaded then return end
            if serving() then
                reset(false)
                if binding and binding.controlled and binding.cycle then configure(binding,binding.cycle,true) end
                return
            end
            local current=resolve();local nextSpecial=target(current)
            if not nextSpecial then reset(false);restoreBinding();character=nil;special=nil;return end
            if type(current.Charge)~='function' or type(current.ChargeSpring)~='function' or type(current.UpdateSpring)~='function' then return end
            local char=player.Character;local hum=char and char:FindFirstChildOfClass('Humanoid')
            local root=char and (char.PrimaryPart or char:FindFirstChild('HumanoidRootPart'))
            if not char or not char.Parent or not root or not hum or not hum.Parent or hum.Health<=0 then reset(true);return end
            if current.Character and current.Character~=char then reset(false);return end
            if type(current.ChargeVisibility)=='function' then
                local ok,visible=pcall(current.ChargeVisibility);if ok and visible==false then reset(true);return end
            end
            if character~=char or special~=nextSpecial then reset(false);character=char;special=nextSpecial end
            if not controlBinding(current) then reset(false);return end
            active=current
            local ok=pcall(update,current,char,hum,root,runtime.os.clock())
            if not ok then reset(false);restoreBinding();controller=nil;retryAt=runtime.os.clock()+.5 end
        end
        local function cancelResume()
            if pendingResume then pcall(runtime.task.cancel,pendingResume);pendingResume=nil end
        end
        local function phaseChanged()
            cancelResume()
            if serving() then step();return end
            pendingResume=runtime.task.defer(function()
                pendingResume=nil;if enabled and not dead and not context.unloaded then step() end
            end)
        end
        function api.SetEnabled(value)
            value=value==true
            if dead or value==enabled or value and context.unloaded then return end
            enabled=value
            if value then
                retryAt=0;controller=nil;character=nil;special=nil
                heartbeat=run.Heartbeat:Connect(function() if not binding or not binding.controlled then step() end end)
                render=run.RenderStepped:Connect(step)
                for _,name in {'Context_IsServing','Context_IsHitting'} do
                    listeners[#listeners+1]=player:GetAttributeChangedSignal(name):Connect(phaseChanged)
                end
                step()
            else
                cancelResume();for _,connection in ipairs(listeners) do connection:Disconnect() end;table.clear(listeners)
                if heartbeat then heartbeat:Disconnect();heartbeat=nil end
                if render then render:Disconnect();render=nil end
                reset(true);restoreBinding();controller=nil;character=nil;special=nil
            end
        end
        function api.Destroy() if dead then return end;api.SetEnabled(false);dead=true end
        context.maid:Give(api.Destroy)
        return api
    end
end
