return function(runtime)
    local input=runtime.game:GetService('UserInputService')
    local ok,platform=pcall(function() return input:GetPlatform() end)
    local name=ok and platform and string.lower(platform.Name or tostring(platform)) or ''
    if name:find('android',1,true) or name:find('ios',1,true) then return true end
    if name:find('windows',1,true) or name:find('osx',1,true) or name:find('linux',1,true) or name:find('uwp',1,true) then return false end
    return input.TouchEnabled==true and input.KeyboardEnabled~=true
end
