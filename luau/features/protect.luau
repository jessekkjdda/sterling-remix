-- Initializer 632; state and text/name-tag callbacks 1361-1373, 5699-5703.
return function(runtime)
    return function(context)
        local ui, util, player = context.ui, context.util, context.LP
        ui.registerNotify('protect', 'Custom Protect')
        local state = {enabled = false, name = 'CUSTOM NAME'}
        local oldMasks, tokens = {}, {}
        local forceName = setmetatable({}, {__mode = 'k'})
        local mask, running = nil, false
        local connections = context.Maid.new()
        local function selectedMask()
            if not state.enabled then return nil end
            local value = tostring(state.name or '')
            return value ~= '' and value or 'CUSTOM NAME'
        end
        local function rebuildTokens()
            tokens = {player.Name, string.upper(player.Name)}
            for value in pairs(oldMasks) do tokens[#tokens + 1] = value end
        end
        local watcher = context.TextWatch.new(function(object, text)
            if not mask then return nil end
            if forceName[object] then return mask end
            return util.safeReplace(text, tokens, mask)
        end)
        local function watchCharacter(character)
            runtime.task.spawn(function()
                for _ = 1, 20 do
                    if not character.Parent or not running then break end
                    local nametag = character:FindFirstChild('Nametag', true)
                    local label = nametag and nametag:FindFirstChild('PlayerName', true)
                    if label and label:IsA('TextLabel') then
                        forceName[label] = true
                        watcher:Watch(label)
                        break
                    end
                    runtime.task.wait(0.25)
                end
            end)
        end
        local function start()
            if running then return end
            running = true
            watcher:Start()
            local gui = player:FindFirstChildOfClass('PlayerGui') or player:WaitForChild('PlayerGui')
            if gui then runtime.task.spawn(function() watcher:AddRoot(gui) end) end
            if player.Character then watchCharacter(player.Character) end
            connections:Give(player.CharacterAdded:Connect(function(character) watchCharacter(character) end))
        end
        local function stop()
            if not running then return end
            running = false
            connections:Clean()
            watcher:Stop()
        end
        local function refresh()
            mask = selectedMask()
            if mask then
                oldMasks[mask] = true
                rebuildTokens()
                start()
                watcher:Refresh()
            else stop() end
            pcall(function() ui.window:SetProtectState(mask ~= nil, mask) end)
        end
        context.maid:Give(function() mask = nil;stop() end)
        context.protect = {refresh = refresh, maskNames = function()
            local result = {}
            if mask then result[#result + 1] = mask end
            return result
        end}
        local group = ui.group('Visuals', 'Custom Protect', 'Left')
        local toggle = group:AddToggle('customprotect', {text = 'Enable Protect', tip = 'Mask your username with a custom display name',
            default = false, callback = function(value) state.enabled = value;refresh() end})
        local input = group:AddInput('customprotectname', {text = 'Custom Name', default = state.name, placeholder = 'CUSTOM NAME',
            callback = function(value) state.name = value;if state.enabled then refresh() end end})
        group:AddButton({label = 'Apply now', text = 'Apply', callback = function()
            local value = type(input) == 'table' and input.Value
            if type(value) == 'string' and value ~= '' then state.name = value end
            if state.enabled then refresh();ui.notify('Custom Protect applied', nil, 'protect')
            else ui.notify('Turn the toggle on first', nil, 'protect') end
        end})
        ui.window.OnProtectToggle = function(value) toggle:SetValue(value) end
        refresh()
    end
end
