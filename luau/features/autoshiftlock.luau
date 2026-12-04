-- Initializer 579; callbacks 1137-1142, 5534/5536/5537 and 7964.
-- V40: shared rotation ownership and stale-task guards.
local getRotation=require('../core/rotation')
return function(runtime)
    local task=runtime.task
    return function(context)
        local ui,player,workspace=context.ui,context.LP,context.S.Workspace
        ui.registerNotify('autoshiftlock','Auto Shift Lock')
        local state={enabled=false}
        local maid,characterMaid=context.Maid.new(),context.Maid.new()
        local rotation=getRotation(context)
        local rotationClaim;local generation,characterGeneration=0,0
        local function restore()
            local claim=rotationClaim;rotationClaim=nil
            if claim then claim:release() end
        end
        local function bind(character,token)
            if not state.enabled or generation~=token or player.Character~=character then return end
            characterMaid:Clean();restore()
            characterGeneration+=1;local characterToken=characterGeneration
            local humanoid=character:WaitForChild('Humanoid',10)
            local root=character:WaitForChild('HumanoidRootPart',10)
            if not humanoid or not root or not state.enabled or generation~=token
                or characterGeneration~=characterToken or player.Character~=character then return end
            local claim=rotation:capture(humanoid);rotationClaim=claim
            local function valid()
                return state.enabled and generation==token and characterGeneration==characterToken
                    and rotationClaim==claim and player.Character==character and humanoid.Parent and root.Parent
            end
            local function faceCamera()
                if not valid() then return end
                local camera=workspace.CurrentCamera
                if camera then
                    local look=camera.CFrame.LookVector
                    local flat=runtime.Vector3.new(look.X,0,look.Z)
                    if flat.Magnitude>0 then root.CFrame=runtime.CFrame.lookAt(root.Position,root.Position+flat.Unit) end
                end
            end
            characterMaid:Give(humanoid:GetPropertyChangedSignal('Jump'):Connect(function()
                if not valid() then return end
                if humanoid.Jump then
                    task.defer(function()
                        task.wait(.03)
                        if valid() then claim:hold(10,faceCamera) end
                    end)
                else claim:hold(10) end
            end))
        end
        local function start()
            if state.enabled then return end
            state.enabled=true;generation+=1
            local token=generation
            if player.Character then task.spawn(bind,player.Character,token) end
            maid:Give(player.CharacterAdded:Connect(function(character) task.spawn(bind,character,token) end))
        end
        local function stop()
            state.enabled=false;generation+=1;characterGeneration+=1
            maid:Clean();characterMaid:Clean();restore()
        end
        context.maid:Give(stop)
        local group=ui.group('Character','Auto Shift Lock','Left')
        local toggle=group:AddToggle('autoshiftlock',{text='Auto Shift Lock',tip='Face the camera direction whenever you jump',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddKeybind('autoshiftlockkey',{text='Toggle key',tip='Press to switch Auto Shift Lock on or off',default='V',
            callback=function()
                toggle:SetValue(not toggle.Value)
                ui.notify('Auto Shift Lock '..(toggle.Value and 'ON' or 'OFF'),2,'autoshiftlock')
            end})
    end
end
