return function(runtime)
    local typeof = runtime and runtime.typeof or typeof
    local warn = runtime and runtime.warn or warn
    local debug = runtime and runtime.debug or debug
    -- Reconstructed core/maid. Captured prototypes 618, 619, 620 and 621.
    local Maid = {}
    Maid.__index = Maid

    function Maid.new()
        return setmetatable({tasks = {}}, Maid)
    end

    function Maid:Give(value)
        self.tasks[#self.tasks + 1] = value
        return value
    end

    function Maid:Connect(signal, callback)
        return self:Give(signal:Connect(callback))
    end

    function Maid:Clean()
        local tasks = self.tasks
        self.tasks = {}
        local trace = Maid.trace
        for index = #tasks, 1, -1 do
            local value = tasks[index]
            local kind = typeof(value)
            if trace then
                local location = ""
                if type(value) == "function" then
                    local ok, source, line = pcall(debug.info, value, "sl")
                    if ok then location = string.format(" %s:%s", tostring(source), tostring(line)) end
                end
                trace(string.format("clean %d/%d %s%s", index, #tasks, kind, location))
            end
            if kind == "RBXScriptConnection" then
                pcall(function() value:Disconnect() end)
            elseif kind == "Instance" then
                pcall(function() value:Destroy() end)
            elseif type(value) == "function" then
                local ok, message = pcall(value)
                if not ok then warn("[FalseHub] cleanup error: " .. tostring(message)) end
            elseif type(value) == "table" and type(value.Clean) == "function" then
                pcall(value.Clean, value)
            elseif type(value) == "table" and type(value.Destroy) == "function" then
                pcall(value.Destroy, value)
            end
        end
    end

    return Maid
end
