-- core/knit: factory 52, initializer 637; helpers 1413-1416 and 5715.
return function(runtime)
    return function(context)
        local services = context.S
        local api, cache = {}, {}

        local function findRoot()
            if cache.root and cache.root.Parent then return cache.root end
            local packages = services.ReplicatedStorage:FindFirstChild("Packages")
            local index = packages and packages:FindFirstChild("_Index")
            if index then
                local package = index:FindFirstChild("sleitnick_knit@1.7.0")
                if not package then
                    for _, candidate in ipairs(index:GetChildren()) do
                        if candidate.Name:find("knit") then package = candidate;break end
                    end
                end
                local root = package and package:FindFirstChild("knit")
                if root then cache.root = root;return cache.root end
            end
            return nil
        end

        function api.service(name)
            local root = findRoot()
            if not root then return nil end
            local folder = root:FindFirstChild("Services")
            local service = folder and folder:FindFirstChild(name)
            if service then return service end
            return nil
        end

        function api.remote(serviceName, kind, name)
            local key = serviceName .. "/" .. kind .. "/" .. name
            local cached = cache[key]
            if cached and cached.Parent then return cached end
            local service = api.service(serviceName)
            local folder = service and service:FindFirstChild(kind)
            local remote = folder and folder:FindFirstChild(name)
            cache[key] = remote
            return remote
        end

        function api.controller(name)
            local key = "c/" .. name
            if cache[key] then return cache[key] end
            local ok, controller = pcall(function()
                return runtime.require(services.ReplicatedStorage.Packages.Knit).GetController(name)
            end)
            if ok and controller then cache[key] = controller;return controller end
            return nil
        end

        return api
    end
end
