-- core/inventory: initializer 617, helpers 1325-1338 and 5689-5694.
-- Inventory/Equipped are observed properties exposing :get() and :set(value).
return function(runtime)
    return function(context)
        local util, items, session = context.util, context.items, context.session
        local api = {painters = {}, want = {}, unlockJerseys = false, realEquipped = {}}
        local removeHook

        local function controller()
            return context.knit.controller("InventoryController")
        end

        local function read(property)
            local ok, value = pcall(function() return property:get() end)
            if ok and type(value) == "table" then return value end
            return nil
        end

        local function capture(current)
            if api.real then return true end
            if session.vault then
                api.real = util.copy(session.vault.inventory)
                api.realEquipped = util.copy(session.vault.equipped or {})
                return true
            end
            local inventory = current.Inventory and read(current.Inventory)
            if not inventory then return false end
            api.real = util.copy(inventory)
            api.realEquipped = current.Equipped and util.copy(read(current.Equipped) or {}) or {}
            session.vault = {inventory = api.real, equipped = api.realEquipped}
            return true
        end

        local function setEquipped(kind, name)
            local current = controller()
            if not current or not current.Equipped then return false end
            local equipped = read(current.Equipped)
            if not equipped then return false end
            local changed = util.copy(equipped)
            changed[kind] = name
            return pcall(function() current.Equipped:set(changed) end)
        end

        local function equipped(kind)
            local current = controller()
            local values = current and current.Equipped and read(current.Equipped)
            return values and values[kind] or nil
        end

        local function paint(name)
            local kind = items.typeOf(name)
            local painter = kind and api.painters[kind]
            if not painter then return false end
            painter(name)
            setEquipped(kind, name)
            return true
        end

        local function paintReal(kind, name)
            local painter = api.painters[kind]
            if painter then painter(name) end
        end

        local function restore(kind)
            local painter = api.painters[kind]
            if painter then painter(nil) end
            setEquipped(kind, api.realEquipped[kind])
        end

        local function installHook()
            if removeHook then return end
            local remote = context.knit.remote("InventoryService", "RF", "Equip")
            removeHook = context.hooks.add(remote, "InvokeServer", function(name)
                if type(name) ~= "string" or not api.real then return false end
                local kind = items.typeOf(name)
                if api.real[name] then
                    if kind then paintReal(kind, name) end
                    return false
                end
                if not kind then return false end
                if equipped(kind) == name then restore(kind);return true, true end
                if paint(name) then return true, true end
                return false
            end)
        end

        function api.refresh()
            local current = controller()
            if not current or not current.Inventory then return end
            local active = next(api.want) ~= nil or api.unlockJerseys
            if active and not capture(current) then return end
            if not api.real then return end
            if not active then
                pcall(function() current.Inventory:set(api.real) end)
                api.real, session.vault = nil, nil
                return
            end
            local inventory = util.copy(api.real)
            for kind in pairs(api.want) do
                for _, name in ipairs(items.lists[kind] or {}) do inventory[name] = inventory[name] or 1 end
            end
            if api.unlockJerseys then
                for _, name in ipairs(items.lists.Jersey) do inventory[name] = inventory[name] or 1 end
            end
            pcall(function() current.Inventory:set(inventory) end)
        end

        function api.painter(kind, callback)
            api.painters[kind] = callback
        end

        function api.mark(kind, enabled)
            api.want[kind] = enabled and true or nil
            if enabled then installHook() end
            api.refresh()
        end

        function api.setUnlockJerseys(enabled)
            api.unlockJerseys = enabled == true
            if enabled then installHook() end
            api.refresh()
        end

        items.onReady(function() api.refresh() end)
        context.maid:Give(function()
            local current = controller()
            if api.real and current and current.Inventory then
                pcall(function() current.Inventory:set(api.real) end)
            end
            api.real, session.vault = nil, nil
        end)
        return api
    end
end
