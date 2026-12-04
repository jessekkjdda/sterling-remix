-- Reconstructed core/env initializer, prototype 585.
-- runtime supplies the original global bindings; no global API runs on import.
return function(runtime)
    local result = {}
    result.S = setmetatable({}, {
        __index = function(cache, name)
            local service = runtime.game:GetService(name)
            rawset(cache, name, service)
            return service
        end,
    })
    local genv = (type(runtime.getgenv) == "function" and runtime.getgenv()) or runtime._G
    result.genv = genv
    local function fn(name)
        local value = genv[name]
        if type(value) == "function" then return value end
        value = runtime._G[name]
        if type(value) == "function" then return value end
        local ok, candidate = pcall(function() return runtime.getfenv(0)[name] end)
        if ok and type(candidate) == "function" then return candidate end
        return nil
    end
    result.fn = fn
    result.firesignal = fn("firesignal") or fn("fire_signal")
    result.gethui = fn("gethui") or fn("get_hidden_gui")
    result.getrawmetatable = fn("getrawmetatable")
    result.setreadonly = fn("setreadonly")
    result.getnamecallmethod = fn("getnamecallmethod")
    result.newcclosure = fn("newcclosure")
    result.getthreadidentity = fn("getthreadidentity")
    result.queue_on_teleport = fn("queue_on_teleport")
    if not result.queue_on_teleport then
        for _, name in ipairs({"syn", "fluxus"}) do
            local namespace = genv[name]
            if type(namespace) == "table" and type(namespace.queue_on_teleport) == "function" then
                result.queue_on_teleport = namespace.queue_on_teleport
                break
            end
        end
    end
    local request = fn("request") or fn("http_request")
    local syn = genv.syn
    if not request and type(syn) == "table" and type(syn.request) == "function" then
        request = syn.request
    end
    result.request = request
    result.httpGet = function(url)
        local ok, body = pcall(function() return runtime.game:HttpGet(url) end)
        if ok and type(body) == "string" and body ~= "" then return body end
        if request then
            local worked, response = pcall(request, {Url = url, Method = "GET"})
            if worked and type(response) == "table" and type(response.Body) == "string" then
                return response.Body
            end
        end
        return nil
    end
    local write, read, list = fn("writefile"), fn("readfile"), fn("listfiles")
    if write and read and list then
        result.fs = {write = write, read = read, list = list, del = fn("delfile")}
    end
    return result
end
