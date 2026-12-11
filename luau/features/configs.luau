-- V53: only Autoexec is exposed; the permanent last-state service remains automatic.
local createLagSwitch=require('./lag_switch')
return function(runtime)
    return function(context)
        local ui,config,env=context.ui,context.config,context.env
        ui.registerNotify('config','Configs')
        local function notify(message) ui.notify(message,nil,'config') end
        createLagSwitch(runtime)(context)
        local flagPath, sourcePath = config.folder .. '/autoload_exec.txt', config.folder .. '/autoload_source.txt'
        local function read(path)
            if not env.fs or not env.fs.read then return '' end
            local ok, value = pcall(env.fs.read, path)
            return ok and type(value) == 'string' and value:gsub('^%s+', ''):gsub('%s+$', '') or ''
        end
        local function write(path, value)
            if not env.fs or not env.fs.write then return false end
            return config.writeSetting(path,value)
        end
        local source = env.genv.FALSEHUB_SOURCE or ''
        local sourceRead,storedSource=pcall(function() return env.fs.read(sourcePath) end)
        if sourceRead and type(storedSource)=='string' then source=storedSource:gsub('^%s+',''):gsub('%s+$','') end
        local autoexec = ui.group('Configs', 'Autoexec', 'Right')
        autoexec:AddInput(nil, {text = 'Script source (URL or file)', placeholder = 'FalseHub/main.lua  or  https://.../main.lua',
            default = source, noSave = true, callback = function(value) source = tostring(value or '');write(sourcePath,source) end})
        if not config.available() then autoexec:AddLabel('File read/write unavailable: Autoexec cannot store its source.') end
        local queued, didQueue, queuedSource = false, false, nil
        local function queue(quiet, once)
            if not once and queued then return true end
            local queueFunction = env.queue_on_teleport or (runtime.syn and runtime.syn.queue_on_teleport) or runtime.queue_on_teleport
            if not queueFunction then
                if not quiet then notify('This executor does not support queue_on_teleport.') end
                return false
            end
            local trimmed = (source or ''):gsub('^%s+', ''):gsub('%s+$', '')
            if once and trimmed=='' then
                trimmed=tostring(env.genv.FALSEHUB_SOURCE or 'https://raw.githubusercontent.com/jessekkjdda/sterling-remix/main/loader.lua'):gsub('^%s+',''):gsub('%s+$','')
            end
            if trimmed == '' then
                if not quiet then notify('Enter the script source first.') end
                return false
            end
            if didQueue and queuedSource==trimmed then queued=true;return true end
            local action = trimmed:match('^https?://')
                and string.format('pcall(function() loadstring(game:HttpGet(%q))() end)', trimmed)
                or string.format('pcall(function() loadstring(readfile(%q))() end)', trimmed)
            local script = string.format('      repeat task.wait(0.5) until game:IsLoaded()\n      task.wait(1.5)\n      getgenv().FALSEHUB_BASE = %q\n      %s\n    ',
                context.base or '', action)
            local ok, message = pcall(queueFunction, script)
            if not ok then
                if not quiet then notify('Could not queue autoexec: ' .. tostring(message)) end
                return false
            end
            queued = true;didQueue = true;queuedSource=trimmed
            return true
        end
        -- One-shot continuation shares the existing queue and does not change Autoexec preferences.
        context.queueHubOnTeleport=function() return queue(false,true) end
        local toggle
        toggle = autoexec:AddToggle(nil, {text = 'Autoexec', tip = 'Run the hub again in every new lobby', noSave = true,
            default = read(flagPath) == '1', callback = function(enabled)
                if enabled then
                    local trimmed = (source or ''):gsub('^%s+', ''):gsub('%s+$', '')
                    if trimmed == '' then notify('Enter the script source first.');toggle:SetValue(false, true);return end
                    if not write(sourcePath, trimmed) or not write(flagPath, '1') then
                        toggle:SetValue(false,true);notify('Could not save autoexec settings.');return
                    end
                    queued = false
                    if queue(false) then notify('Autoexec enabled: the hub will run again in every new lobby.')
                    else write(flagPath, '');toggle:SetValue(false, true) end
                else write(flagPath, '');queued = true;notify('Autoexec disabled.') end
            end})
        runtime.task.defer(function() if read(flagPath) == '1' then queue(true) end end)
    end
end
