-- Presentation only: independent native Spring/Move state, applied to the existing HUD gradient.
-- Never writes SpecialController cells/methods, movement, spike data or gameplay timers.
return function(runtime)
    return function(context)
        local player,run=context.LP,context.S.RunService
        local enabled,dead=false,false
        local controller,Spring,Move,model,displayed
        local heartbeat,render,gui,guiAdded
        local tracked={}
        local retryAt,scanAt=0,0
        local api={}
        local function specialOf(current)
            if not current or type(current.Special)~='function' then return nil end
            local ok,value=pcall(current.Special)
            return ok and type(value)=='table' and value or nil
        end
        local function nativeOffset()
            local value=0
            if controller and type(controller.ChargeSpring)=='function' then
                local ok,result=pcall(controller.ChargeSpring)
                if ok and type(result)=='number' then value=math.clamp(result,0,1) end
            end
            local special=specialOf(controller)
            local image=special and special.Metadata and special.Metadata.BarImage
            return runtime.Vector2.new(image and image.Reverse and .5-value or value-.5,0)
        end
        local function isBarGradient(gradient)
            if not gradient:IsA('UIGradient') or gradient.Name~='UIGradient' then return false end
            local fill=gradient.Parent;local bar=fill and fill.Parent
            return fill and fill.Name=='Fill' and bar and bar.Name=='SpecialCharge'
                and bar.Parent and bar.Parent.Name=='UltimateCharge' and gui and gradient:IsDescendantOf(gui)
        end
        local function forget(gradient,restore)
            local entry=tracked[gradient];if not entry then return end
            tracked[gradient]=nil;entry.connection:Disconnect()
            if restore and gradient.Parent then pcall(function() gradient.Offset=nativeOffset() end) end
        end
        local function release()
            displayed=nil;scanAt=0
            for gradient in pairs(tracked) do forget(gradient,true) end
        end
        local function paint(gradient)
            local entry=tracked[gradient]
            if not enabled or not displayed or not entry or entry.writing then return end
            if not isBarGradient(gradient) then forget(gradient,false);return end
            local offset=gradient.Offset
            if offset and offset.X==displayed.X and offset.Y==displayed.Y then return end
            entry.writing=true
            pcall(function() gradient.Offset=displayed end)
            entry.writing=false
        end
        local function track(gradient)
            if tracked[gradient] or not displayed or not isBarGradient(gradient) then return end
            local entry={writing=false};tracked[gradient]=entry
            entry.connection=gradient:GetPropertyChangedSignal('Offset'):Connect(function() paint(gradient) end)
            paint(gradient)
        end
        local function scan()
            local nextGui=player:FindFirstChildOfClass('PlayerGui')
            if nextGui~=gui then
                local previous=displayed;release();displayed=previous
                if guiAdded then guiAdded:Disconnect();guiAdded=nil end
                gui=nextGui
                if gui then guiAdded=gui.DescendantAdded:Connect(function(child) if displayed then track(child) end end) end
                scanAt=0
            end
            if not gui or runtime.os.clock()<scanAt then return end
            scanAt=runtime.os.clock()+1
            for _,child in ipairs(gui:GetDescendants()) do track(child) end
        end
        local function resolve()
            if controller and Spring and Move then return true end
            if runtime.os.clock()<retryAt then return false end
            retryAt=runtime.os.clock()+.5
            local ok=pcall(function()
                controller=context.knit.controller('SpecialController')
                local first=context.S.ReplicatedFirst
                local controllers=first:FindFirstChild('Controllers')
                local script=controllers and controllers:FindFirstChild('SpecialController')
                local spring=script and script:FindFirstChild('Spring')
                local move=script and script:FindFirstChild('Move')
                if spring and move then Spring=runtime.require(spring);Move=runtime.require(move) end
            end)
            return ok and controller and type(Spring)=='table' and type(Spring.new)=='function'
                and type(Move)=='table' and type(Move.angleBetween)=='function' and type(Move.getDirection)=='function'
        end
        local function currentState()
            if dead or not enabled or context.unloaded or not resolve() then return nil end
            if player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true then return nil end
            local special=specialOf(controller)
            if not special or special.Id~='TimeskipShoyo' then return nil end
            local char=controller.Character;local hum=controller.Humanoid
            if not char or not char.Parent or not char.PrimaryPart or not hum or not hum.Parent or hum.Health<=0 then return nil end
            if type(controller.ChargeVisibility)=='function' and controller.ChargeVisibility()==false then return nil end
            return special,char,hum
        end
        local function parameters(special,speed)
            local data=special.Metadata and special.Metadata.Spring or {}
            model.spring.Speed=speed or data.Speed or 30
            model.spring.Damping=data.Damping or 1
        end
        local function debounce(special)
            local token=controller.Debounce
            if token~=model.debounce then
                model.debounce=token
                if token then
                    local data=special.Metadata and special.Metadata.Spring or {}
                    parameters(special,(data.Speed or 30)*.2);model.goal=0
                else parameters(special) end
            end
            return token
        end
        local function suspend()
            model=nil;release()
        end
        local function movementStep(delta)
            local special,char,hum=currentState()
            if not special then suspend();return end
            if not model or model.char~=char or model.special~=special then
                local seed=type(controller.ChargeSpring)=='function' and controller.ChargeSpring() or 0
                local data=special.Metadata and special.Metadata.Spring or {}
                model={char=char,special=special,spring=Spring.new(seed or 0,data.Speed or 30,data.Damping or 1),
                    goal=seed or 0,look=char:GetPivot().LookVector,direction=type(controller.Direction)=='function' and controller.Direction() or nil,
                    debounce=false}
            end
            if debounce(special) or delta<=0 then return end
            -- Same read-only movement/turn/jump rules as native BindToMovement.
            local look=char:GetPivot().LookVector
            if char:GetAttribute('Jumping') or hum.FloorMaterial==runtime.Enum.Material.Air then
                model.look=look;model.goal=model.spring.Position;return
            end
            if hum.WalkSpeed>0 and Move.angleBetween(look,model.look)<288*delta then
                model.look=look
                local flat=char.PrimaryPart.AssemblyLinearVelocity*runtime.Vector3.new(1,0,1)/hum.WalkSpeed
                local camera=context.S.Workspace.CurrentCamera
                if not camera then model.goal=0;return end
                local vector=camera.CFrame:VectorToObjectSpace(flat)
                local direction=Move.getDirection(vector)
                if direction~=model.direction and model.spring.Position>.05 then
                    parameters(special,20);model.goal=0;return
                end
                model.direction=direction;parameters(special);model.goal=vector.Magnitude
            else model.look=look;model.goal=0 end
        end
        local function heartbeatStep(delta)
            local ok=pcall(movementStep,delta)
            if not ok then suspend() end
        end
        local function renderStep(delta)
            if not model then return end
            local ok=pcall(function()
                local special=currentState()
                if not special then suspend();return end
                debounce(special)
                model.spring:Step(model.goal,delta)
                local value=math.clamp(model.spring.Position,0,1)
                local image=special.Metadata and special.Metadata.BarImage
                displayed=runtime.Vector2.new(image and image.Reverse and .5-value or value-.5,0)
                scan()
                for gradient in pairs(tracked) do paint(gradient) end
            end)
            if not ok then suspend() end
        end
        function api.SetEnabled(value)
            value=value==true
            if dead or enabled==value then return end
            enabled=value
            if value then
                retryAt=0;scanAt=0
                heartbeat=run.Heartbeat:Connect(heartbeatStep)
                render=run.RenderStepped:Connect(renderStep)
                heartbeatStep(0)
            else
                if heartbeat then heartbeat:Disconnect();heartbeat=nil end
                if render then render:Disconnect();render=nil end
                if guiAdded then guiAdded:Disconnect();guiAdded=nil end
                suspend();gui=nil;controller=nil;Spring=nil;Move=nil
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
