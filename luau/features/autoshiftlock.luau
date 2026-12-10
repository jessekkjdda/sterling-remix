-- Use native mouse lock for the jump and release it on a predicted ground approach.
-- A released jump retains its movement basis and heading until the native exit.
local createView=require('./shift_view')
local getRotation=require('../core/rotation')
return function(runtime)
    return function(context)
        local ui,player=context.ui,context.LP
        local enabled,generation,loading,nextTry=false,0,nil,0
        local installed,warned
        local maid=context.Maid.new()
        local view=createView(runtime)(context);local rotation
        ui.registerNotify('autoshiftlock','Auto Shift Lock')
        local function notify(message)
            if warned then return end
            warned=true;ui.notify('Auto Shift Lock: '..tostring(message),5,'autoshiftlock')
        end
        local function live(token)
            return enabled and token==generation and not context.unloaded
        end
        local function find(root,names)
            for _,name in ipairs(names) do root=root and root:FindFirstChild(name) end
            return root
        end
        local function actor(jump,allowDead)
            local client=type(jump)=='table' and jump.Client
            local character=player.Character
            return client and client.Player==player and character and client.Character==character
                and client.Humanoid and client.Root and client.Humanoid.Parent==character and client.Root.Parent==character
                and character:FindFirstChild('Humanoid')==client.Humanoid and (allowDead or client.Humanoid.Health>0)
        end
        local function finite(value)
            return type(value)=='number' and value==value and math.abs(value)<math.huge
        end
        local function setAutomatic(state,value)
            local previous=state.setting;state.setting=true
            local ok,message=pcall(state.controller.Set,state.controller,value)
            state.setting=previous
            if not ok then notify(message) end
            return ok
        end
        local function clearTail(state,jump)
            if jump and state.tail~=jump then return end
            state.tail=nil;state.tailEnabled=nil
            local claim=state.tailClaim;state.tailClaim=nil
            if claim then claim:release() end
        end
        local function release(state,preLanding)
            local jump=state.active;state.active=nil
            view.close()
            if not jump or not actor(jump,true) then return end
            local ok,value=pcall(state.controller.Enabled)
            if ok and value==true and state.controller.MouseLock==state.mouse and state.cameras.activeMouseLockController then
                if preLanding then
                    state.tail=jump;state.tailEnabled=value
                    if jump.State.IsStrafe and not (jump.Properties and jump.Properties.IsRedirect) and jump.Client.Humanoid.AutoRotate then
                        rotation=rotation or getRotation(context)
                        state.tailClaim=rotation:capture(jump.Client.Humanoid);state.tailClaim:hold(10)
                    end
                end
                if not setAutomatic(state,false) and not state.dead then
                    state.active=jump;clearTail(state);view.begin(jump,state.cameras);view.apply()
                end
            end
        end
        local function approachingGround(state,jump,delta)
            local client=jump.Client;local root,humanoid=client.Root,client.Humanoid
            local jumpState=jump.State
            if not jumpState or jumpState.HasLanded then return false end
            local velocity=root.AssemblyLinearVelocity
            if runtime.typeof(velocity)~='Vector3' or not finite(velocity.Y) or velocity.Y>=-.05 then return false end
            local dt=finite(delta) and delta>0 and math.clamp(delta,1/240,1/15) or 1/60
            local lead=math.clamp(dt*2,1/120,1/15)
            local gravity=context.S.Workspace.Gravity
            gravity=finite(gravity) and math.max(gravity,0) or 196.2
            local height=root.Size.Y*.5+humanoid.HipHeight+.1
            local travel=-velocity.Y*lead+.5*gravity*lead*lead
            local params=state.collisions.RaycastParams
            if not finite(height) or height<=0 or not params then return false end
            -- Same footprint and filters as the native jump's downward sweep;
            -- only our separate probe extends it by the predicted descent.
            local hit=context.S.Workspace:Blockcast(root.CFrame,root.Size*runtime.Vector3.new(1,0,1),
                runtime.Vector3.new(0,-(height+travel),0),params)
            return hit~=nil and hit.Normal~=nil and hit.Normal.Y>.25
        end
        local function uninstall()
            local state=installed;installed=nil
            if not state then return end
            state.dead=true
            release(state);clearTail(state);view.close()
            if state.validation.enterJumpState==state.wrapper then
                state.validation.enterJumpState=state.original
            end
            if state.validation.exitJumpState==state.exit then state.validation.exitJumpState=state.originalExit end
            if state.jump._step==state.step then state.jump._step=state.originalStep end
            if state.controller.Set==state.set then state.controller.Set=state.originalSet end
            if state.controller.Enabled==state.enabled then state.controller.Enabled=state.originalEnabled end
            if state.physics._evaluateJumpVelocity==state.evaluate then state.physics._evaluateJumpVelocity=state.originalEvaluate end
        end
        local function prepare(token)
            if not live(token) then return end
            local ok,state=pcall(function()
                local controller=context.knit.controller('MouseLockController')
                if not controller or type(controller.Set)~='function' or type(controller.Enabled)~='function' then return nil end
                local mouse=controller.MouseLock
                if type(mouse)~='table' or type(mouse.ToggleMouseLock)~='function' or type(mouse.GetCameras)~='function' then return nil end
                local cameras=mouse:GetCameras()
                -- Native ToggleMouseLock waits during camera startup. Prepare outside
                -- the jump path and install only after that controller is available.
                if type(cameras)~='table' or not cameras.activeMouseLockController then return nil end
                if type(cameras.activeMouseLockController.GetMouseLockOffset)~='function'
                    or type(cameras.OnMouseLockToggled)~='function' then return nil end
                if type(controller.Enabled())~='boolean' then return nil end
                local module=find(context.S.ReplicatedFirst,{'Controllers','GameController','Actions','Move','Jump','Validation'})
                if not module then return nil end
                local validation=runtime.require(module)
                if type(validation)~='table' or type(validation.enterJumpState)~='function'
                    or type(validation.exitJumpState)~='function' then return nil end
                local jump=runtime.require(module.Parent)
                local collisionModule=module.Parent.Parent:FindFirstChild('Collisions')
                if not collisionModule then return nil end
                local collisions=runtime.require(collisionModule)
                local physics=runtime.require(module.Parent:FindFirstChild('Physics'))
                if type(jump)~='table' or type(jump._step)~='function' or type(collisions)~='table'
                    or type(physics)~='table' or type(physics._evaluateJumpVelocity)~='function' then return nil end
                return {controller=controller,mouse=mouse,cameras=cameras,validation=validation,
                    original=validation.enterJumpState,originalExit=validation.exitJumpState,
                    originalStep=jump._step,originalSet=controller.Set,originalEnabled=controller.Enabled,
                    physics=physics,originalEvaluate=physics._evaluateJumpVelocity,jump=jump,collisions=collisions,token=token}
            end)
            if not live(token) then return end
            if not ok then notify(state);return end
            if not state then return end
            local original=state.original
            state.wrapper=function(jump,...)
                if not state.dead and live(state.token) and actor(jump) then
                    local activated,message=pcall(function()
                        local controller=state.controller
                        if controller.MouseLock~=state.mouse or not state.cameras.activeMouseLockController then return end
                        clearTail(state);state.active=jump;view.begin(jump,state.cameras)
                        if not controller.Enabled() then setAutomatic(state,true) end
                        view.apply()
                    end)
                    if not activated then notify(message) end
                end
                -- The original entry performs the alignment and retains all jump
                -- parameters, state transitions and return values.
                return original(jump,...)
            end
            state.step=function(jump,delta,...)
                if not state.dead and live(state.token) and state.active==jump then
                    local ok,message=pcall(function()
                        if not actor(jump) then release(state);return end
                        if not state.controller.Enabled() then state.active=nil;return end
                        if approachingGround(state,jump,delta) then release(state,true) end
                    end)
                    if not ok then notify(message) end
                end
                if not state.dead and state.tail==jump and state.tailClaim then
                    local values=table.pack(pcall(state.originalStep,jump,delta,...))
                    if state.tail==jump and state.tailClaim and actor(jump) then state.tailClaim:hold(10) end
                    if not values[1] then error(values[2],0) end
                    return table.unpack(values,2,values.n)
                end
                return state.originalStep(jump,delta,...)
            end
            state.exit=function(jump,...)
                if not state.dead and state.active==jump then release(state) end
                if not state.dead then clearTail(state,jump) end
                return state.originalExit(jump,...)
            end
            state.set=function(self,...)
                -- Manual input and native menu/round changes end this jump's
                -- automatic ownership; subsequent automatic frames leave them alone.
                if self==state.controller and not state.dead and not state.setting then
                    state.active=nil;clearTail(state);view.close()
                end
                return state.originalSet(self,...)
            end
            state.enabled=function(...)
                if not state.dead and select('#',...)==0 and state.evaluating and state.evaluating==state.tail then
                    return state.tailEnabled
                end
                return state.originalEnabled(...)
            end
            state.evaluate=function(jump,...)
                if state.dead or not live(state.token) or state.tail~=jump or not actor(jump) then
                    return state.originalEvaluate(jump,...)
                end
                local previous=state.evaluating;state.evaluating=jump
                local values=table.pack(pcall(state.originalEvaluate,jump,...));state.evaluating=previous
                if not values[1] then error(values[2],0) end
                return table.unpack(values,2,values.n)
            end
            state.validation.enterJumpState=state.wrapper;state.validation.exitJumpState=state.exit
            state.jump._step=state.step;state.controller.Set=state.set;state.controller.Enabled=state.enabled
            state.physics._evaluateJumpVelocity=state.evaluate;installed=state
        end
        local function queuePrepare()
            local token=generation
            if not live(token) or installed or loading==token or runtime.os.clock()<nextTry then return end
            loading=token;nextTry=runtime.os.clock()+1
            runtime.task.spawn(function()
                prepare(token)
                if loading==token then loading=nil end
            end)
        end
        local function start()
            if enabled then return end
            enabled=true;generation+=1;nextTry=0;warned=false
            maid:Give(context.S.RunService.Heartbeat:Connect(queuePrepare))
            maid:Give(player.CharacterRemoving:Connect(function(character)
                local state=installed
                if state and state.active and state.active.Client.Character==character then release(state) end
            end))
            queuePrepare()
        end
        local function stop()
            enabled=false;generation+=1;maid:Clean();uninstall()
            -- Only a jump still owned by this feature is released.
        end
        context.maid:Give(stop)
        local group=ui.group('Character','Auto Shift Lock','Left')
        local toggle=group:AddToggle('autoshiftlock',{text='Auto Shift Lock',
            tip='Use normal Shift Lock on jump; release during descent just before landing',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddKeybind('autoshiftlockkey',{text='Toggle key',tip='Press to switch Auto Shift Lock on or off',default='V',
            callback=function()
                toggle:SetValue(not toggle.Value)
                ui.notify('Auto Shift Lock '..(toggle.Value and 'ON' or 'OFF'),2,'autoshiftlock')
            end})
    end
end
