-- Reconstructed loader: prototype 61 and its local/HTTP reader closure.
-- runtime is an explicit binding for the original script's globals.
return function(factories, base, isHttp, runtime)
    local cache = {}
    return function(name)
        if cache[name] ~= nil then return cache[name] end
        local factory = factories[name]
        if factory then
            local value = factory()
            cache[name] = value
            return value
        end
        local path = base .. name .. ".lua"
        local ok, source = pcall(function()
            if isHttp then return runtime.game:HttpGet(path) end
            return runtime.readfile(path)
        end)
        if not ok or type(source) ~= "string" then
            local message = "[FalseHub] cannot read " .. path .. ": " .. tostring(source)
            if not isHttp then
                message ..= "\n  Make sure the folder is at <executor>/workspace/" .. base .. " with "
                    .. name .. ".lua inside it (keep the core/, ui/, features/ subfolders)."
            end
            error(message, 0)
        end
        local chunk, message = runtime.loadstring(source, "=" .. name)
        if not chunk then error("[FalseHub] syntax error in " .. name .. ": " .. tostring(message), 0) end
        local value = chunk()
        cache[name] = value
        return value
    end
end
