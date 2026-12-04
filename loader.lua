-- sterling remix: stable GitHub entrypoint. Feature code stays in remix.lua.
local base = "https://raw.githubusercontent.com/jessekkjdda/sterling-remix/main/"
local loaderUrl = base .. "loader.lua"
if type(loadstring) ~= "function" then
    error("[sterling remix] Este executor não oferece loadstring.", 0)
end
local environment = _G
if type(getgenv) == "function" then
    local ok, value = pcall(getgenv)
    if ok and type(value) == "table" then environment = value end
end
if type(environment) == "table" and (environment.FALSEHUB_SOURCE == nil or environment.FALSEHUB_SOURCE == "") then
    environment.FALSEHUB_SOURCE = loaderUrl
end
local ok, body = pcall(function() return game:HttpGet(base .. "remix.lua") end)
if not ok then error("[sterling remix] Não foi possível baixar a hub: " .. tostring(body), 0) end
if type(body) ~= "string" or body == "" then error("[sterling remix] O GitHub retornou um arquivo vazio ou inválido.", 0) end
local compiled, chunk, reason = pcall(loadstring, body, "sterling remix")
if not compiled then error("[sterling remix] Falha ao preparar a hub: " .. tostring(chunk), 0) end
if type(chunk) ~= "function" then error("[sterling remix] Falha ao preparar a hub: " .. tostring(reason), 0) end
return chunk()
