-- core/ui adapter: initializer 592, adapters 1213-1227 and 5630-5638.
-- ui/MenuLib is a separate dependency loaded through context.load.
return function(runtime)
    return function(context)
        local library = context.load('ui/MenuLib')
        local api = {toggles = {}, options = {}, categories = {}, categoryList = {}, tabs = {}}
        local window = library:CreateWindow({name = 'FalseHub', guiName = context.tag .. '_Menu',
            menuKey = 'RightShift', notificationSide = 'Right'})
        api.window = window
        context.maid:Give(function() pcall(function() window:Destroy() end) end)
        for _, tab in ipairs({
            {'Main', 'Hitbox, auto receive and data controls.'},
            {'Character', 'Avatar copy and auto shift lock.'},
            {'Visuals', 'Ball, jersey, score effect, player card, protection and level.'},
            {'Configs', 'Autoexec.'},
            {'UI Settings', 'Notifications, scale and menu key.'},
        }) do api.tabs[tab[1]] = window:CreateTab({name = tab[1], description = tab[2]}) end

        function api.registerNotify(id, label)
            if api.categories[id] then return end
            api.categories[id] = label
            table.insert(api.categoryList, {id = id, label = label})
        end

        function api.notify(message, duration, category)
            local master = api.toggles.notif_master
            if master and not master.Value then return end
            local enabled = category and api.toggles['notif_' .. category]
            if enabled and not enabled.Value then return end
            pcall(function()
                window:Notify({title = api.categories[category] or 'Notice',
                    content = tostring(message), duration = duration})
            end)
        end

        local Group = {}
        Group.__index = Group
        function api.group(tabName, name, side)
            local tab = assert(api.tabs[tabName], 'unknown tab ' .. tostring(tabName))
            return setmetatable({panel = tab:CreatePanel({name = name, side = side})}, Group)
        end

        local function state(id, config, value)
            local option = {Id = id, Value = value, noSave = config.noSave, restoreSilent = config.restoreSilent == true, _listeners = {}}
            function option:OnChanged(callback)
                table.insert(self._listeners, callback)
                return self
            end
            function option:_emit(value)
                for _, callback in ipairs(self._listeners) do runtime.task.spawn(callback, value) end
            end
            return option
        end
        local function changed(option, config)
            return function(value)
                option.Value = value
                if option._setting then return end
                if config.callback then runtime.task.spawn(config.callback, value) end
                option:_emit(value)
            end
        end
        local function bind(option, config, control, fireCallback)
            function option:SetValue(value, silent)
                self.Value = value
                self._setting = true
                pcall(function() control:Set(value) end)
                self._setting = false
                if silent then return end
                if fireCallback and config.callback then runtime.task.spawn(config.callback, value) end
                self:_emit(value)
            end
            function option:GetValue() return self.Value end
            option.control = control
        end
        local function save(collection, id, config, option)
            if id and not config.noSave then collection[id] = option end
            return option
        end

        function Group:AddToggle(id, config)
            local option = state(id, config, config.default == true)
            option.label = config.text or id
            local control = self.panel:CreateToggle({id = id, name = config.text or id, description = config.tip,
                value = option.Value, callback = changed(option, config)})
            bind(option, config, control, true)
            return save(api.toggles, id, config, option)
        end
        function Group:AddSlider(id, config)
            local option = state(id, config, config.default or config.min or 0)
            local control = self.panel:CreateSlider({id = id, name = config.text or id, description = config.tip,
                range = {config.min or 0, config.max or 100}, increment = config.step or 1,
                value = option.Value, suffix = config.suffix, callback = changed(option, config)})
            bind(option, config, control, true)
            return save(api.options, id, config, option)
        end
        function Group:AddDropdown(id, config)
            local option = state(id, config, config.default)
            local control = self.panel:CreateDropdown({id = id, name = config.text or id, description = config.tip,
                options = config.values or {}, value = config.default, Multi = config.multi == true,
                PreserveSelection = config.preserveSelection == true,
                TouchSafe = config.touchSafe == true, StableOptions = config.stableOptions == true,
                MaxOptions = config.maxOptions, RowHeight = config.rowHeight, Scrollbar = config.scrollbar,
                FormatLabel = config.formatLabel,
                EmptyText = config.emptyText, placeholder = config.placeholder, callback = changed(option, config)})
            bind(option, config, control, true)
            function option:SetValues(values) control:SetOptions(values) end
            return save(api.options, id, config, option)
        end
        function Group:AddInput(id, config)
            local option = state(id, config, config.default or '')
            local control = self.panel:CreateInput({id = id, name = config.text or id, description = config.tip,
                value = option.Value, placeholder = config.placeholder or '', Height = config.height, Live = config.live == true, callback = changed(option, config)})
            bind(option, config, control, true)
            return save(api.options, id, config, option)
        end
        function Group:AddColorPicker(id, config)
            local option = state(id, config, config.default or runtime.Color3.fromRGB(184,190,198))
            local control = self.panel:CreateColorPicker({id = id, name = config.text or id, description = config.tip,
                color = option.Value, callback = changed(option, config)})
            bind(option, config, control, true)
            return save(api.options, id, config, option)
        end
        function Group:AddKeybind(id, config)
            local option = state(id, config, config.default or 'None')
            option.isKeybind = true
            option.menuKey = config.menuKey == true
            option.label = config.text or id
            option.feature = config.feature
            local control = self.panel:CreateKeybind({id = id, name = config.text or id, description = config.tip,
                value = option.Value, menuKey = option.menuKey, callback = not config.menuKey and config.callback or nil,
                onChange = function(value) option.Value = value;option:_emit(value) end})
            option.feature = config.feature or control.ToggleId
            bind(option, config, control, false)
            return save(api.options, id, config, option)
        end
        function Group:AddButton(config)
            return self.panel:CreateButton({name = config.label or config.text or 'Run',
                text = config.text or 'Run', description = config.tip, callback = config.callback})
        end
        function Group:AddLabel(text, config)
            config = config or {}
            return self.panel:CreateText({id = config.id, name = text, compact = config.compact})
        end
        return api
    end
end
