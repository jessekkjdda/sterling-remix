-- Initializer 591; controls 1204-1212; mobile button 5618-5628/7976-7981.
local createPerformance=require('../core/performance')
local createMenuLauncher=require('../ui/menu_launcher')
return function(runtime)
    return function(context)
        local ui, window = context.ui, context.ui.window
        local menu = ui.group('UI Settings', 'Menu', 'Left')
        menu:AddDropdown('NotificationSide', {text = 'Notification Side', values = {'Left', 'Right'}, default = 'Right',
            callback = function(value) pcall(function() window:SetNotificationSide(value) end) end})
        menu:AddDropdown('DPIDropdown', {text = 'DPI Scale', values = {'50%', '75%', '100%', '125%', '150%', '175%', '200%'}, default = '100%',
            callback = function(value)
                local percent = tonumber((tostring(value):gsub('%%', '')))
                if percent then pcall(function() window:SetScaleMultiplier(percent / 100) end) end
            end})
        local http=context.S.HttpService
        local launcher=createMenuLauncher(runtime)(context,window)
        menu:AddToggle('MobileMenuButton',{text='Mobile Menu Button',tip='Small draggable symbol that opens and closes the menu',default=true,
            callback=function(value)launcher.SetEnabled(value)end})
        launcher.SetEnabled(true)
        menu:AddKeybind('MenuKeybind', {text = 'Menu bind', default = 'RightShift', menuKey = true})
        menu:AddButton({label = 'Unload', text = 'Unload', tip = 'Remove the hub and undo all changes', callback = function() context.unload() end})
        menu:AddButton({label='Performance report',text='Save',tip='Save current FPS, ping, Auto Receive and Sharp diagnostics for this test build',callback=function()
            local report={version='V90_TESTE',environment=createPerformance(runtime).snapshot(),corner=context.autoCornerStats,
                receive=type(context.receivePerformance)=='function' and context.receivePerformance() or nil,
                live_server_acceptance_verified=false,time=runtime.os.time()}
            local ok,body=pcall(http.JSONEncode,http,report)
            if not ok then ui.notify('Could not encode performance report.',5);return end
            local config=context.config
            if not config or type(config.writeSetting)~='function' then ui.notify('File saving is unavailable in this executor.',5);return end
            local path=config.folder..'/performance_V90.json';local saved,message=config.writeSetting(path,body)
            ui.notify(saved and ('Report saved: '..path) or ('Could not save report: '..tostring(message)),6)
        end})
        local keybinds = ui.group('UI Settings', 'Keybinds', 'Left')
        keybinds:AddButton({label='Clear All Binds',text='Clear',tip='Remove every feature binding; keep the menu key so the hub can be reopened',callback=function()
            if type(ui.window.ClearFeatureBindings)=='function' then ui.window:ClearFeatureBindings() end
        end})
        local label = keybinds:AddLabel('No active keybinds')
        local pending = false
        local function featureName(option)
            if option.feature then return option.feature end
            local value = tostring(option.Id):gsub('firebind$', ''):gsub('bind$', ''):gsub('key$', '')
            return value
        end
        local function refreshKeys()
            pending = false
            local rows = {}
            if type(ui.window.GetFeatureBindings)=='function' then
                for _,binding in ipairs(ui.window:GetFeatureBindings()) do
                    if binding.enabled and binding.key~='None' then rows[#rows+1]=binding.name..'  ['..binding.key..']' end
                end
            else
            for _, option in pairs(ui.options) do
                if option.isKeybind and not option.menuKey then
                    local key = tostring(option.Value or '')
                    if key ~= 'None' and key ~= '' then
                        local toggle = ui.toggles[featureName(option)]
                        if toggle == nil or toggle.Value == true then
                            local name = toggle and toggle.label or option.label
                            rows[#rows + 1] = name .. '  [' .. key .. ']'
                        end
                    end
                end
            end
            end
            table.sort(rows)
            pcall(function() label:Set(#rows > 0 and table.concat(rows, '\n') or 'No active keybinds') end)
        end
        local function schedule()
            if pending then return end
            pending = true;runtime.task.defer(refreshKeys)
        end
        for _, option in pairs(ui.options) do
            if option.isKeybind and not option.menuKey then
                option:OnChanged(schedule)
                local toggle = ui.toggles[featureName(option)]
                if toggle then toggle:OnChanged(schedule) end
            end
        end
        if ui.options.WindsCardKeybinds then ui.options.WindsCardKeybinds:OnChanged(schedule) end
        for _,toggle in pairs(ui.toggles) do toggle:OnChanged(schedule) end
        refreshKeys()
        local notifications = ui.group('UI Settings', 'Notifications', 'Right')
        notifications:AddToggle('notif_master', {text = 'Show Notifications', default = true, tip = 'Turn off to hide every notification'})
        for _, category in ipairs(ui.categoryList) do notifications:AddToggle('notif_' .. category.id,
            {text = category.label, default = true, tip = 'Show notifications from ' .. category.label}) end
    end
end
