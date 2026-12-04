-- core/roster: initializer 576; list/cache helpers 1131-1136.
return function(runtime)
    return function(context)
        local players, localPlayer = context.S.Players, context.LP
        local api, others, cachedParts = {}, {}, {}

        local function contains(player)
            for index = 1, #others do if others[index] == player then return true end end
            return false
        end

        local function add(player)
            if player == localPlayer or contains(player) then return end
            others[#others + 1] = player
        end

        local function remove(player)
            cachedParts[player] = nil
            for index = #others, 1, -1 do
                if others[index] == player then table.remove(others, index);break end
            end
        end

        context.maid:Connect(players.PlayerAdded, add)
        context.maid:Connect(players.PlayerRemoving, remove)
        for _, player in ipairs(players:GetPlayers()) do add(player) end

        function api.others()
            return others
        end

        function api.parts(player)
            local character = player.Character
            if not character then return nil end
            local cached = cachedParts[player]
            if cached and cached.char == character and cached.root.Parent then
                local humanoid = cached.hum
                if not humanoid or not humanoid.Parent then
                    humanoid = character:FindFirstChildOfClass("Humanoid")
                    cached.hum = humanoid
                end
                return cached.root, humanoid
            end
            local root = character:FindFirstChild("HumanoidRootPart")
            if not root then cachedParts[player] = nil;return nil end
            local humanoid = character:FindFirstChildOfClass("Humanoid")
            cachedParts[player] = {char = character, root = root, hum = humanoid}
            return root, humanoid
        end

        context.maid:Give(function()
            table.clear(cachedParts)
            table.clear(others)
        end)
        return api
    end
end
