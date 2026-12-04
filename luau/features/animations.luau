-- Initializer 644; helpers 1453-1465 and 5807-5808.
return function(runtime)
    return function(context)
        local ui,player=context.ui,context.LP
        local storage,workspace=context.S.ReplicatedStorage,context.S.Workspace
        local input=runtime.game:GetService('UserInputService')
        ui.registerNotify('animations','Animations')
        local state={tsh=false,hidari=false,kblue=false,kwhite=false,akari=false}
        local removeHook,jumpConnection
        local lastJump,lastDash=0,0
        local cache={}
        local function spikeEffect(effect)
            local character=player.Character
            local remote=context.knit.remote('BallService','RE','Effects')
            local fire=context.env.firesignal or runtime.firesignal
            if character and remote and fire then pcall(fire,remote.OnClientEvent,{Character=character,Sound='PowerSpike',Effect=effect}) end
        end
        local function intercept(payload)
            if type(payload)~='table' or payload.Move~='Spike' then return false end
            local effect=state.tsh and 'SpecialChargeSpikeVFX' or state.hidari and 'HidariSpikeVFX'
            if effect then runtime.task.defer(spikeEffect,effect) end
            return false
        end
        local function updateSpike()
            if state.tsh or state.hidari then
                if not removeHook then
                    local remote=context.knit.remote('BallService','RF','Interact')
                    if not remote then ui.notify('Spike animation: remote not found',nil,'animations');return end
                    removeHook=context.hooks.add(remote,'InvokeServer',intercept)
                    if not removeHook then ui.notify('Spike animation: hooks are not available on this executor',nil,'animations') end
                end
            elseif removeHook then removeHook();removeHook=nil end
        end
        local function asset(name)
            local found=cache[name]
            if found and found.Parent then return found end
            local assets=storage:FindFirstChild('Assets')
            local effects=assets and assets:FindFirstChild('Effects')
            found=effects and effects:FindFirstChild(name)
            cache[name]=found;return found
        end
        local function jump()
            local character=player.Character
            if not character or not character.PrimaryPart then return end
            local now=runtime.os.clock()
            if now-lastJump<.35 then return end
            lastJump=now
            local white=state.kwhite
            local module=asset(white and 'KazanaWhite' or 'KazanaBlue')
            if module then pcall(function()
                runtime.require(module)(character)
                runtime.require(storage.Tools.Sound).fromName(white and 'Kazana_White' or 'Kazana_Blue')({})
            end) end
        end
        local function updateJump()
            if state.kblue or state.kwhite then
                if not jumpConnection then jumpConnection=input.JumpRequest:Connect(jump) end
            elseif jumpConnection then jumpConnection:Disconnect();jumpConnection=nil end
        end
        local function dash()
            if not state.akari then return end
            local now=runtime.os.clock()
            if now-lastDash<.1 then return end
            lastDash=now
            local camera=workspace.CurrentCamera
            if not camera then return end
            local look=camera.CFrame.LookVector
            local direction=runtime.Vector3.new(look.X,0,look.Z)
            if direction.Magnitude<.01 then return end
            direction=direction.Unit
            pcall(function() runtime.require(storage.Content.Effect):Play('KuraiDashFX')({Player=player,Direction=direction}) end)
        end
        context.maid:Give(function()
            if removeHook then removeHook() end
            if jumpConnection then jumpConnection:Disconnect() end
        end)
        local group=ui.group('Visuals','Animations','Right')
        group:AddToggle('tshanimation',{text='TSH Animation',tip='PowerSpike + SpecialChargeSpikeVFX on spike',callback=function(value) state.tsh=value;updateSpike() end})
        group:AddToggle('hidarianimation',{text='Hidari Animation',tip='PowerSpike + HidariSpikeVFX on spike (TSH wins if both are on)',callback=function(value) state.hidari=value;updateSpike() end})
        group:AddToggle('kazanabluejump',{text='Kazana Blue Jump',tip='Plays KazanaBlue on jump',callback=function(value) state.kblue=value;updateJump() end})
        group:AddToggle('kazanawhitejump',{text='Kazana White Jump',tip='Plays KazanaWhite on jump (wins if both are on)',callback=function(value) state.kwhite=value;updateJump() end})
        group:AddToggle('akarianimation',{text='Akari Dash Animation',tip='Press the key to play the Akari dash effect. Visual only, you do not move',callback=function(value) state.akari=value end})
        group:AddKeybind('akarianimationbind',{text='Dash animation key',default='H',callback=dash})
    end
end
