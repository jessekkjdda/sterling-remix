-- Initializer 633; text classifiers/formatters 1374-1386; lifecycle 1387/5704-5706.
return function(runtime)
    return function(context)
        local ui, player = context.ui, context.LP
        ui.registerNotify('level', 'Visual Level')
        local level, streak = {enabled = false, value = '1000'}, {enabled = false, value = '0'}
        local flame = '🔥'
        local function levelWord(text) return text:find('level', 1, true) or text:find('lvl', 1, true) end
        local function levelText(text)
            return levelWord(text) or text:find('lv.', 1, true) or text:match('^%s*lv%s*%d+')
        end
        local function isLevel(object, text)
            local name, lower = object.Name:lower(), text:lower()
            if name:find('streak', 1, true) or lower:find('streak', 1, true) then return false end
            local named = levelWord(name)
            local caption = levelText(lower)
            local numeric = text:match('^%s*%d+%s*$') ~= nil
            local parent = object.Parent
            while parent do
                if parent.Name:lower():find('streak', 1, true) then return false end
                parent = parent.Parent
            end
            return not not (named or caption or (numeric and name:find('exp', 1, true)))
        end
        local function number(state) return tostring(math.max(0, math.floor(tonumber(state.value) or 0))) end
        local function replaceLevel(object, text)
            local value, lower = number(level), text:lower()
            if text:match('^%s*%d+%s*$') then
                if levelWord(object.Name:lower()) then return (text:gsub('%d+', value, 1)) end
                return nil
            end
            if levelText(lower) then
                local result, count = text:gsub('%d+', value, 1)
                if count > 0 then return result end
            end
            return nil
        end
        local function isStreak(object, text)
            local name, lower = object.Name:lower(), text:lower()
            if name:find('streak', 1, true) or (name:find('win', 1, true) and name:find('series', 1, true))
                or lower:find('streak', 1, true) or lower:match('^%s*st%s*[:%.%-]?%s*%d+') or text:find(flame, 1, true) then return true end
            local billboard, humanoidModel = false, false
            local parent = object.Parent
            while parent do
                if parent.Name:lower():find('streak', 1, true) then return true end
                if parent:IsA('BillboardGui') then billboard = true end
                if parent:IsA('Model') and parent:FindFirstChildOfClass('Humanoid') then humanoidModel = true end
                parent = parent.Parent
            end
            local character = player.Character
            return billboard and humanoidModel and character ~= nil
                and text:match('^%s*%d+%s*$') ~= nil and object:IsDescendantOf(character)
        end
        local function replaceStreak(text)
            local value = number(streak)
            if text:match('^%s*%d+%s*$') then return (text:gsub('%d+', value, 1)) end
            local lower = text:lower()
            if lower:find('streak', 1, true) or lower:match('^%s*st%s*[:%.%-]?%s*%d+') or text:find(flame, 1, true) then
                local result, count = text:gsub('%d+', value, 1)
                if count > 0 then return result end
            end
            return nil
        end
        local levelWatch = context.TextWatch.new(function(object, text)
            if text == '' or not string.find(text, '%d') then return nil end
            if isLevel(object, text) then return replaceLevel(object, text) end
            return nil
        end)
        local streakWatch = context.TextWatch.new(function(object, text)
            if text == '' or not string.find(text, '%d') then return nil end
            if isStreak(object, text) then return replaceStreak(text) end
            return nil
        end)
        local function lifecycle(watcher)
            local connections = context.Maid.new()
            local api = {}
            function api.start()
                watcher:Start()
                local gui = player:FindFirstChildOfClass('PlayerGui') or player:WaitForChild('PlayerGui')
                if gui then runtime.task.spawn(function() watcher:AddRoot(gui) end) end
                local function characterAdded(character) runtime.task.spawn(function() watcher:AddRoot(character) end) end
                if player.Character then characterAdded(player.Character) end
                connections:Give(player.CharacterAdded:Connect(function(character) runtime.task.wait(0.5);characterAdded(character) end))
            end
            function api.stop() connections:Clean();watcher:Stop() end
            function api.restart() api.stop();api.start() end
            context.maid:Give(api.stop)
            return api
        end
        local levelLife, streakLife = lifecycle(levelWatch), lifecycle(streakWatch)
        local group = ui.group('Visuals', 'Visual Level', 'Right')
        group:AddInput('visuallevelvalue', {text = 'Displayed Level', default = '1000', placeholder = '1000', callback = function(value)
            local parsed = tonumber(value)
            if parsed and parsed >= 0 then
                level.value = tostring(math.floor(parsed))
                if level.enabled then levelWatch:Refresh() end
            end
        end})
        group:AddToggle('visuallevel', {text = 'Change Level (Visual Only)', tip = 'Display only. Your real level does not change.', default = false,
            callback = function(enabled)
                level.enabled = enabled
                if enabled then levelLife.start() else levelLife.stop() end
                ui.notify(enabled and ('Visual level set to ' .. level.value) or 'Visual level disabled', nil, 'level')
            end})
        group:AddButton({label = 'Apply Visual Level', text = 'Apply', callback = function()
            if level.enabled then levelLife.restart();ui.notify('Visual level applied: ' .. level.value, nil, 'level')
            else ui.notify('Enable Change Level (Visual Only) first', nil, 'level') end
        end})
        group:AddInput('visualstreakvalue', {text = 'Displayed Streak', default = '0', placeholder = '0', callback = function(value)
            local parsed = tonumber(value)
            if parsed and parsed >= 0 then
                streak.value = tostring(math.floor(parsed))
                if streak.enabled then streakWatch:Refresh() end
            end
        end})
        group:AddToggle('visualstreak', {text = 'Streak Change (Visual Only)', tip = 'Display only. Your real wins and level do not change.', default = false,
            callback = function(enabled)
                streak.enabled = enabled
                if enabled then streakLife.start() else streakLife.stop() end
                ui.notify(enabled and ('Visual streak set to ' .. streak.value) or 'Visual streak disabled', nil, 'level')
            end})
        group:AddButton({label = 'Apply Visual Streak', text = 'Apply', callback = function()
            if streak.enabled then streakLife.restart();ui.notify('Visual streak applied: ' .. streak.value, nil, 'level')
            else ui.notify('Enable Streak Change (Visual Only) first', nil, 'level') end
        end})
    end
end
