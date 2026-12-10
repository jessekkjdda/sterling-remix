-- Activate the game's own mouse lock before its jump entry reads the lock state.
-- No synthetic key, CFrame override, AutoRotate claim or delayed jump callback.
return function(runtime)
    return function(context)
        local ui,player=context.ui,context.LP
        local enabled,generation,loading,nextTry=false,0,nil,0
        local installed,warned
        local maid=context.Maid.new()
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
        local function uninstall()
            local state=installed;installed=nil
            if not state then return end
            state.dead=true
            if state.validation.enterJumpState==state.wrapper then
                state.validation.enterJumpState=state.original
            end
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
                if type(controller.Enabled())~='boolean' then return nil end
                local module=find(context.S.ReplicatedFirst,{'Controllers','GameController','Actions','Move','Jump','Validation'})
                if not module then return nil end
                local validation=runtime.require(module)
                if type(validation)~='table' or type(validation.enterJumpState)~='function' then return nil end
                return {controller=controller,mouse=mouse,cameras=cameras,validation=validation,
                    original=validation.enterJumpState,token=token}
            end)
            if not live(token) then return end
            if not ok then notify(state);return end
            if not state then return end
            local original=state.original
            state.wrapper=function(jump,...)
                local client=type(jump)=='table' and jump.Client
                local character=player.Character
                if not state.dead and live(state.token) and client and client.Player==player
                    and character and client.Character==character and client.Humanoid and client.Root
                    and client.Humanoid.Parent==character and client.Root.Parent==character
                    and character:FindFirstChild('Humanoid')==client.Humanoid and client.Humanoid.Health>0 then
                    local activated,message=pcall(function()
                        local controller=state.controller
                        if controller.Enabled() then return end
                        if controller.MouseLock~=state.mouse or not state.cameras.activeMouseLockController then return end
                        controller:Set(true)
                    end)
                    if not activated then notify(message) end
                end
                -- The original entry performs the alignment and retains all jump
                -- parameters, state transitions and return values.
                return original(jump,...)
            end
            state.validation.enterJumpState=state.wrapper;installed=state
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
            queuePrepare()
        end
        local function stop()
            enabled=false;generation+=1;maid:Clean();uninstall()
            -- A real Shift Lock stays in the state the player/game last selected.
            -- Disabling automation does not toggle that native state.
        end
        context.maid:Give(stop)
        local group=ui.group('Character','Auto Shift Lock','Left')
        local toggle=group:AddToggle('autoshiftlock',{text='Auto Shift Lock',
            tip='Enable normal Shift Lock as a jump begins; stays on until manually toggled',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddKeybind('autoshiftlockkey',{text='Toggle key',tip='Press to switch Auto Shift Lock on or off',default='V',
            callback=function()
                toggle:SetValue(not toggle.Value)
                ui.notify('Auto Shift Lock '..(toggle.Value and 'ON' or 'OFF'),2,'autoshiftlock')
            end})
    end
end
