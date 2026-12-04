return function(runtime)
    local math = runtime and runtime.math or math
    -- Reconstructed core/util. Original helper names; local names are editorial.
    local util = {}

    -- Prototype 627.
    function util.randomName()
        return string.char(math.random(97, 122), math.random(97, 122), math.random(97, 122))
            .. tostring(math.random(100000, 999999))
    end

    -- Prototype 626.
    function util.toSet(values)
        local result = {}
        for _, value in ipairs(values or {}) do
            if type(value) == "string" then result[value] = true end
        end
        return result
    end

    -- Prototype 625. Enabled dictionary keys take priority over the fallback list.
    function util.pick(values, enabled)
        local candidates = {}
        if enabled then
            for name, selected in pairs(enabled) do
                if selected then candidates[#candidates + 1] = name end
            end
        end
        if #candidates > 0 then return candidates[math.random(1, #candidates)] end
        if values and #values > 0 then return values[math.random(1, #values)] end
        return nil
    end

    -- Prototype 629; preserves nested references.
    function util.copy(value)
        local result = {}
        for key, item in pairs(value) do result[key] = item end
        return result
    end

    -- Prototype 628. Literal matching; temporary markers prevent replacement text
    -- from being processed again as another search token.
    function util.safeReplace(text, search, replacement)
        if type(text) ~= "string" or text == "" then return text end
        local found = false
        for index = 1, #search do
            local token = search[index]
            if type(token) == "string" and token ~= "" and string.find(text, token, 1, true) then
                found = true
                break
            end
        end
        if not found then return text end
        local tokens = {}
        for _, token in ipairs(search) do
            if type(token) == "string" and token ~= "" then tokens[#tokens + 1] = token end
        end
        table.sort(tokens, function(left, right) return #left > #right end)
        local marker = "\001FH\002"
        local masked, changed = text, false
        for _, token in ipairs(tokens) do
            local pieces, start = {}, 1
            while true do
                local first, last = string.find(masked, token, start, true)
                if not first then break end
                pieces[#pieces + 1] = string.sub(masked, start, first - 1)
                pieces[#pieces + 1] = marker
                start = last + 1
                changed = true
            end
            pieces[#pieces + 1] = string.sub(masked, start)
            masked = table.concat(pieces)
        end
        if changed then
            local result = masked:gsub(marker, function() return replacement end)
            return result
        end
        return text
    end

    return util
end
