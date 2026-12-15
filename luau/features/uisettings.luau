-- Initializer 591; controls 1204-1212; mobile button 5618-5628/7976-7981.
local createPerformance=require('../core/performance')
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
        local inputService, http = context.S.UserInputService, context.S.HttpService
        local fs = context.env.fs
        local imageUrl = 'https://i.pinimg.com/736x/19/83/3f/19833f95c68c9fb02730cb65335ba603.jpg'
        local imagePath, positionPath = context.base .. 'menu_button.jpg', context.base .. 'menu_button_pos.json'
        local folder = (context.base:gsub('/$', ''))
        local size, buttonMaid = 56, nil
        local function createButton()
            if buttonMaid then buttonMaid:Clean() end
            buttonMaid = context.Maid.new()
            local gui = runtime.Instance.new('ScreenGui')
            gui.Name = context.tag .. '_MenuButton';gui.ResetOnSpawn = false;gui.IgnoreGuiInset = true;gui.DisplayOrder = 100
            local parent = context.env.gethui and context.env.gethui()
            gui.Parent = parent or context.LP:WaitForChild('PlayerGui')
            buttonMaid:Give(gui)
            local button = runtime.Instance.new('ImageButton')
            button.Size = runtime.UDim2.fromOffset(size, size);button.BackgroundColor3 = runtime.Color3.fromRGB(15, 15, 17)
            button.BackgroundTransparency = 0.1;button.BorderSizePixel = 0;button.AutoButtonColor = false;button.Image = '';button.ZIndex = 5;button.Parent = gui
            runtime.Instance.new('UICorner', button).CornerRadius = runtime.UDim.new(1, 0)
            local stroke = runtime.Instance.new('UIStroke', button)
            stroke.Color = runtime.Color3.fromRGB(72, 72, 77);stroke.Thickness = 1.5
            local image = runtime.Instance.new('ImageLabel')
            image.Size = runtime.UDim2.fromScale(1, 1);image.BackgroundTransparency = 1;image.ScaleType = runtime.Enum.ScaleType.Crop;image.ZIndex = 6;image.Parent = button
            runtime.Instance.new('UICorner', image).CornerRadius = runtime.UDim.new(1, 0)
            local caption = runtime.Instance.new('TextLabel')
            caption.Size = runtime.UDim2.fromScale(1, 1);caption.BackgroundTransparency = 1;caption.Font = runtime.Enum.Font.GothamBold
            caption.TextSize = 13;caption.TextColor3 = runtime.Color3.fromRGB(250, 250, 252);caption.Text = 'MENU';caption.ZIndex = 7;caption.Parent = button
            local function position(x, y)
                local available = gui.AbsoluteSize
                if available.X <= 0 or available.Y <= 0 then return end
                button.Position = runtime.UDim2.fromOffset(math.clamp(x, 0, math.max(0, available.X - size)), math.clamp(y, 0, math.max(0, available.Y - size)))
            end
            local x, y = 12, 120
            pcall(function()
                if fs and fs.isfile and fs.isfile(positionPath) then
                    local stored = http:JSONDecode(fs.read(positionPath))
                    if type(stored) == 'table' and tonumber(stored.x) and tonumber(stored.y) then x, y = tonumber(stored.x), tonumber(stored.y) end
                end
            end)
            position(x, y)
            buttonMaid:Connect(gui:GetPropertyChangedSignal('AbsoluteSize'), function() position(button.Position.X.Offset, button.Position.Y.Offset) end)
            local function savePosition()
                pcall(function()
                    if not fs then return end
                    if fs.mkdir and fs.isfolder and not fs.isfolder(folder) then fs.mkdir(folder) end
                    fs.write(positionPath, http:JSONEncode({x = button.Position.X.Offset, y = button.Position.Y.Offset}))
                end)
            end
            local dragging, moved, startInput, startPosition = false, false, nil, nil
            buttonMaid:Connect(button.InputBegan, function(input)
                if input.UserInputType ~= runtime.Enum.UserInputType.MouseButton1 and input.UserInputType ~= runtime.Enum.UserInputType.Touch then return end
                if dragging then return end
                dragging, moved = true, false
                startInput, startPosition = input.Position, runtime.Vector2.new(button.Position.X.Offset, button.Position.Y.Offset)
                input.Changed:Connect(function()
                    if input.UserInputState ~= runtime.Enum.UserInputState.End or not dragging then return end
                    dragging = false
                    if moved then savePosition() else pcall(function() window:Toggle() end) end
                end)
            end)
            buttonMaid:Connect(inputService.InputChanged, function(input)
                if not dragging then return end
                if input.UserInputType ~= runtime.Enum.UserInputType.MouseMovement and input.UserInputType ~= runtime.Enum.UserInputType.Touch then return end
                local delta = input.Position - startInput
                if not moved and delta.Magnitude > 8 then moved = true end
                if moved then position(startPosition.X + delta.X, startPosition.Y + delta.Y) end
            end)
            runtime.task.spawn(function()
                local ok, asset = pcall(function()
                    local getAsset = context.env.fn('getcustomasset') or context.env.fn('getsynasset')
                    if not fs or not getAsset then error('asset API unavailable') end
                    if not fs.isfile or not fs.isfile(imagePath) then
                        local bytes = context.env.httpGet(imageUrl)
                        if not bytes or #bytes < 1000 then error('download failed') end
                        if fs.mkdir and fs.isfolder and not fs.isfolder(folder) then fs.mkdir(folder) end
                        fs.write(imagePath, bytes)
                    end
                    return getAsset(imagePath)
                end)
                if ok and asset and gui.Parent then image.Image = asset;caption.Visible = false end
            end)
        end
        menu:AddToggle('MobileMenuButton', {text = 'Mobile Menu Button', tip = 'Show a draggable button that opens and closes the menu', default = true,
            callback = function(enabled)
                if enabled then createButton()
                elseif buttonMaid then buttonMaid:Clean();buttonMaid = nil end
            end})
        createButton()
        context.maid:Give(function() if buttonMaid then buttonMaid:Clean();buttonMaid = nil end end)
        menu:AddKeybind('MenuKeybind', {text = 'Menu bind', default = 'RightShift', menuKey = true})
        menu:AddButton({label = 'Unload', text = 'Unload', tip = 'Remove the hub and undo all changes', callback = function() context.unload() end})
        menu:AddButton({label='Performance report',text='Save',tip='Save current FPS, ping and Auto Receive counters for this test build',callback=function()
            local report={version='V80_TESTE',environment=createPerformance(runtime).snapshot(),
                receive=type(context.receivePerformance)=='function' and context.receivePerformance() or nil,
                live_server_acceptance_verified=false,time=runtime.os.time()}
            local ok,body=pcall(http.JSONEncode,http,report)
            if not ok then ui.notify('Could not encode performance report.',5);return end
            local config=context.config
            if not config or type(config.writeSetting)~='function' then ui.notify('File saving is unavailable in this executor.',5);return end
            local path=config.folder..'/performance_V80.json';local saved,message=config.writeSetting(path,body)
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
