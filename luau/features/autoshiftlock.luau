-- Original one-time camera alignment after 30 ms. Mouse lock is never toggled.
-- Redirection owns the whole jump once detected; the blue icon is presentation only.
local getRotation=require('../core/rotation')
local createIndicator=require('./shift_indicator')
return function(runtime)
    local task=runtime.task
    return function(context)
        local ui,player,workspace=context.ui,context.LP,context.S.Workspace
        ui.registerNotify('autoshiftlock','Auto Shift Lock')
        local state={enabled=false}
        local maid,characterMaid=context.Maid.new(),context.Maid.new()
        local rotation=getRotation(context)
        local indicator=createIndicator(runtime)(context)
        local rotationClaim,boundHumanoid
        local generation,characterGeneration=0,0
        local jumpModule,nextTry=nil,0
        local function resolveJump()
            if jumpModule then return jumpModule end
            if runtime.os.clock()<nextTry then return nil end
            nextTry=runtime.os.clock()+.5
            local node=context.S.ReplicatedFirst
            for _,name in {'Controllers','GameController','Actions','Move','Jump'} do node=node and node:FindFirstChild(name) end
            if node then
                local ok,value=pcall(runtime.require,node)
                if ok and type(value)=='table' then jumpModule=value end
            end
            return jumpModule
        end
        local function restore(preserveNative,suspend)
            local claim=rotationClaim
            if not suspend then rotationClaim=nil end
            local humanoid=boundHumanoid
            local observed=humanoid and humanoid.AutoRotate
            if claim then
                if suspend then claim:suspend() else claim:release() end
            end
            -- A mid-jump bind can capture false. Preserve a later native true.
            if preserveNative and observed==true and humanoid and humanoid.Parent then
                local entry=rotation.humanoids[humanoid]
                local owned=false
                if entry then for owner in pairs(entry.claims) do if owner.active and not owner.released then owned=true;break end end end
                if not owned then humanoid.AutoRotate=true end
            end
        end
        local function bind(character,token)
            if not state.enabled or generation~=token or player.Character~=character then return end
            characterMaid:Clean();restore(true)
            characterGeneration+=1;local characterToken=characterGeneration
            local humanoid=character:WaitForChild('Humanoid',10)
            local root=character:WaitForChild('HumanoidRootPart',10)
            if not humanoid or not root or not state.enabled or generation~=token
                or characterGeneration~=characterToken or player.Character~=character then return end
            boundHumanoid=humanoid
            local cycle,redirected=0,false
            local function valid()
                return state.enabled and not context.unloaded and generation==token and characterGeneration==characterToken
                    and player.Character==character and humanoid.Parent and root.Parent and humanoid.Health>0
            end
            local function isRedirect()
                if player:GetAttribute('Ability_Current')=='RedirectionJump'
                    or player:GetAttribute('Modifier_RedirectionJump')==true then return true end
                local module=resolveJump();local jump=module and module._CachedContext
                return jump and jump.Client and jump.Client.Character==character and jump.Properties
                    and jump.Properties.IsRedirect==true or false
            end
            local function yieldRedirect()
                if redirected then return end
                cycle+=1;redirected=true;restore(true,true)
            end
            local function faceCamera()
                if not valid() or redirected then return end
                if isRedirect() then yieldRedirect();return end
                local camera=workspace.CurrentCamera
                if camera then
                    local look=camera.CFrame.LookVector
                    local flat=runtime.Vector3.new(look.X,0,look.Z)
                    if flat.Magnitude>0 then root.CFrame=runtime.CFrame.lookAt(root.Position,root.Position+flat.Unit) end
                end
            end
            local function claim()
                if not rotationClaim then rotationClaim=rotation:capture(humanoid) end
                return rotationClaim
            end
            resolveJump();claim()
            local function watchRedirect()
                if not valid() then return end
                if isRedirect() then yieldRedirect() end
            end
            for _,name in {'Ability_Current','Modifier_RedirectionJump'} do
                characterMaid:Give(player:GetAttributeChangedSignal(name):Connect(watchRedirect))
            end
            characterMaid:Give(context.S.RunService.Heartbeat:Connect(function()
                if not valid() then cycle+=1;restore(true);return end
                watchRedirect()
            end))
            characterMaid:Give(humanoid.Died:Connect(function() cycle+=1;restore(true) end))
            characterMaid:Give(humanoid:GetPropertyChangedSignal('Jump'):Connect(function()
                if not valid() then return end
                if humanoid.Jump then
                    cycle+=1;local ticket=cycle;redirected=false
                    if isRedirect() then yieldRedirect();return end
                    task.defer(function()
                        task.wait(.03)
                        if not valid() or cycle~=ticket or redirected then return end
                        if isRedirect() then yieldRedirect();return end
                        claim():hold(10,faceCamera)
                    end)
                elseif redirected or isRedirect() then
                    yieldRedirect()
                else
                    claim():hold(10)
                end
            end))
            watchRedirect()
        end
        local function start()
            if state.enabled then return end
            state.enabled=true;generation+=1
            indicator.SetEnabled(true)
            local token=generation
            if player.Character then task.spawn(bind,player.Character,token) end
            maid:Give(player.CharacterAdded:Connect(function(character) task.spawn(bind,character,token) end))
            maid:Give(player.CharacterRemoving:Connect(function(character)
                if player.Character==character then characterGeneration+=1;characterMaid:Clean();restore(true);boundHumanoid=nil end
            end))
        end
        local function stop()
            state.enabled=false;generation+=1;characterGeneration+=1
            maid:Clean();characterMaid:Clean();restore(true);boundHumanoid=nil
            indicator.SetEnabled(false)
        end
        context.maid:Give(stop)
        local group=ui.group('Character','Auto Shift Lock','Left')
        local toggle=group:AddToggle('autoshiftlock',{text='Auto Shift Lock',
            tip='Original camera-facing jump alignment; blue icon is visual only. Redirection keeps control.',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddKeybind('autoshiftlockkey',{text='Toggle key',tip='Press to switch Auto Shift Lock on or off',default='V',
            callback=function()
                toggle:SetValue(not toggle.Value)
                ui.notify('Auto Shift Lock '..(toggle.Value and 'ON' or 'OFF'),2,'autoshiftlock')
            end})
    end
end
