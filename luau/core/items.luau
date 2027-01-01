-- core/items: initializer 587; readiness 1149/1152, lookup 1150,
-- scan 1151 and deduplication helper 5544.
return function(runtime)
    return function(context)
        local services = context.S
        local api = {
            lists = {Ball = {}, PlayerCard = {}, ScoreEffect = {}, Jersey = {}},
            kindOf = {}, names = {}, ready = false, _waiters = {},
        }
        local defaults = {
            Ball = {"ClassicBall", "ExtremeBall", "MediumBall"},
            PlayerCard = {"ContentCreatorPlayerCard", "UltimateChampionPlayerCard", "ProPlayerCard"},
            ScoreEffect = {"GroundHit1", "GroundHit2", "SupernovaScoreEffect"},
            Jersey = {"DragonTuxedoJersey"},
        }
        for kind, names in pairs(defaults) do
            for _, name in ipairs(names) do
                table.insert(api.lists[kind], name)
                api.kindOf[name] = kind
            end
        end

        function api.onReady(callback)
            if api.ready then runtime.task.spawn(callback) else table.insert(api._waiters, callback) end
        end

        function api.typeOf(name)
            return api.kindOf[name]
        end

        function api.name(id)return api.names[id] or tostring(id or '')end

        local function scan()
            local storage = services.ReplicatedStorage
            local lists = {Ball = {}, PlayerCard = {}, ScoreEffect = {}, Jersey = {}}
            local seen = {Ball = {}, PlayerCard = {}, ScoreEffect = {}, Jersey = {}}
            local kinds = {}
            local function add(kind, name)
                if type(name) ~= "string" or name == "" or seen[kind][name] then return end
                seen[kind][name] = true
                table.insert(lists[kind], name)
                kinds[name] = kinds[name] or kind
            end

            local assets = storage:FindFirstChild("Assets")
            local balls = assets and assets:FindFirstChild("Ball")
            if balls then
                for _, object in ipairs(balls:GetChildren()) do
                    if object:IsA("Model") then add("Ball", object.Name) end
                end
            end
            local scoreEffects = assets and assets:FindFirstChild("ScoreEffect")
            if scoreEffects then
                for _, object in ipairs(scoreEffects:GetChildren()) do
                    if object:IsA("ModuleScript") then add("ScoreEffect", object.Name) end
                end
            end
            local effects = assets and assets:FindFirstChild("Effects")
            if effects then
                for _, name in ipairs({"GroundHit1", "GroundHit2", "SupernovaScoreEffect"}) do
                    if effects:FindFirstChild(name) then add("ScoreEffect", name) end
                end
            end

            local item = storage:FindFirstChild("Content") and storage.Content:FindFirstChild("Item")
            local entities = item and item:FindFirstChild("Entities")
            local jerseyType
            if item then
                local ok, definition = pcall(runtime.require, item)
                if ok and type(definition) == "table" and type(definition.Type) == "table" then
                    jerseyType = definition.Type.Jersey
                end
            end
            if entities then
                local processed = 0
                for _, module in ipairs(entities:GetChildren()) do
                    if module:IsA("ModuleScript") then
                        processed += 1
                        if processed % 25 == 0 then runtime.task.wait() end
                        local ok, definition = pcall(runtime.require, module)
                        local name = module.Name
                        if ok and type(definition)=='table' and type(definition.DisplayName)=='string' then
                            local label=definition.DisplayName:gsub('<.->',''):gsub('[\r\n\t]',' '):match('^%s*(.-)%s*$')
                            if label~='' then api.names[name]=label;api.names[tostring(definition.Id or name)]=label end
                        end
                        local kind = ok and type(definition) == "table" and definition.Type
                        if kind == "Ball" then
                            add("Ball", name)
                        elseif kind == "ScoreEffect" then
                            add("ScoreEffect", name)
                        elseif kind == "PlayerCard" or kind == "Card" or string.find(name, "Card", 1, true) then
                            add("PlayerCard", name)
                        elseif jerseyType ~= nil and kind == jerseyType then
                            add("Jersey", tostring(definition.Id or name))
                        end
                    end
                end
            end
            if #lists.Jersey == 0 then
                local jerseys = assets and assets:FindFirstChild("Jersey")
                if jerseys then
                    for _, object in ipairs(jerseys:GetChildren()) do add("Jersey", object.Name) end
                end
            end
            for kind, names in pairs(lists) do
                if #names > 0 then
                    table.sort(names)
                    local target = api.lists[kind]
                    for index = #target, 1, -1 do target[index] = nil end
                    for index, name in ipairs(names) do target[index] = name end
                end
            end
            for name, kind in pairs(kinds) do api.kindOf[name] = kind end
        end

        runtime.task.spawn(function()
            local ok, message = pcall(scan)
            if not ok then runtime.warn("[FalseHub] item scan failed: " .. tostring(message)) end
            api.ready = true
            for _, callback in ipairs(api._waiters) do runtime.task.spawn(callback) end
            api._waiters = {}
        end)
        return api
    end
end
