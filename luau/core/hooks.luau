-- core/hooks: factory 53, initializer 638, lifecycle 1417-1420,
-- removal 5716 and namecall dispatcher 5717.
return function(runtime)
    return function(context)
        local env = context.env
        local api = {}
        local registrations = setmetatable({}, {__mode = "k"})
        local installed, count = false, 0
        local metatable, original, owned, wrapper, state

        local function uninstall()
            if not installed then return end
            installed = false
            if state then state.dead = true end
            if metatable then
                pcall(env.setreadonly, metatable, false)
                local current = metatable.__namecall
                if current == owned then metatable.__namecall = original end
                pcall(env.setreadonly, metatable, true)
            end
            metatable, original, owned, wrapper, state = nil, nil, nil, nil, nil
        end

        local function install()
            if installed then return true end
            if not (env.getrawmetatable and env.setreadonly and env.getnamecallmethod) then
                return nil
            end
            local getMethod = env.getnamecallmethod
            metatable = env.getrawmetatable(runtime.game)
            original = metatable.__namecall
            local previous = original
            local lifecycle = {dead = false}
            local function dispatch(object, ...)
                if lifecycle.dead then return previous(object, ...) end
                local methods = registrations[object]
                if methods then
                    local callbacks = methods[getMethod()]
                    if callbacks then
                        for index = 1, #callbacks do
                            local result = table.pack(callbacks[index](...))
                            if result[1] == "args" then
                                return previous(object, table.unpack(result, 2, result.n))
                            elseif result[1] then
                                return table.unpack(result, 2, result.n)
                            end
                        end
                    end
                end
                return previous(object, ...)
            end
            if env.newcclosure then dispatch = env.newcclosure(dispatch) end
            env.setreadonly(metatable, false)
            metatable.__namecall = dispatch
            owned = metatable.__namecall
            env.setreadonly(metatable, true)
            wrapper, state = dispatch, lifecycle
            installed = true
            return true
        end

        context.maid:Give(function()
            uninstall()
            count = 0
            for object in pairs(registrations) do registrations[object] = nil end
        end)

        function api.add(object, method, callback)
            if not object or not install() then return nil end
            local methods = registrations[object]
            if not methods then methods = {};registrations[object] = methods end
            local callbacks = methods[method]
            if not callbacks then callbacks = {};methods[method] = callbacks end
            callbacks[#callbacks + 1] = callback
            count += 1
            local removed = false
            return function()
                if removed then return end
                removed = true
                for index, existing in ipairs(callbacks) do
                    if existing == callback then table.remove(callbacks, index);break end
                end
                count -= 1
                if count <= 0 then count = 0;uninstall() end
            end
        end

        return api
    end
end
