-- Reconstructed control flow of proto_1. Runtime bindings and factory injection
-- are explicit adapters; unregistered module bodies use the original loader.
local createFactories = require('./factories')
local createLoader = require('./module_loader')
local featureOrder = require('./feature_order')

return function(runtime, suppliedFactories)
    local factories = createFactories(runtime)
    for name, factory in pairs(suppliedFactories or {}) do factories[name] = factory end
    local genv = (type(runtime.getgenv) == 'function' and runtime.getgenv()) or runtime._G
    local started = runtime.os.clock()
    local timings = {}
    local base = genv.FALSEHUB_BASE or 'FalseHub/'
    if base:sub(-1) ~= '/' then base ..= '/' end
    local isHttp = not not base:match('^https?://')
    local logPath = not isHttp and (base .. 'crashlog.txt') or nil
    local function log(message)
        if logPath and type(runtime.appendfile) == 'function' then
            local line = string.format('%s +%.1fs %s\n', runtime.os.date('%H:%M:%S'),
                runtime.os.clock() - started, tostring(message))
            pcall(runtime.appendfile, logPath, line)
        end
    end
    local function checkpoint(name)
        timings[#timings + 1] = {name, runtime.os.clock() - started}
        log('ok ' .. name)
    end

    local booting = genv.FALSEHUB_BOOTING
    if type(booting) == 'number' and runtime.os.time() - booting < 90 then
        log('boot skipped: another boot is running')
        runtime.warn('[FalseHub] another boot is already running, skipping this one')
        return
    end
    genv.FALSEHUB_BOOTING = runtime.os.time()
    genv.FALSEHUB_BOOTS = (genv.FALSEHUB_BOOTS or 0) + 1
    log(string.format('build tp-trace-2 | boot #%d, previous session alive: %s',
        genv.FALSEHUB_BOOTS, tostring(not not genv.FALSEHUB_SESSION)))
    if not runtime.game:IsLoaded() then runtime.game.Loaded:Wait() end
    local players = runtime.game:GetService('Players')
    local player = players.LocalPlayer
    while not player do runtime.task.wait();player = players.LocalPlayer end
    player:WaitForChild('PlayerGui')
    runtime.task.wait(genv.FALSEHUB_SETTLE or 2)
    log('game loaded, settled')

    local load = createLoader(factories, base, isHttp, runtime)
    local previous = genv.FALSEHUB_SESSION
    if type(previous) ~= 'table' then previous = nil end
    if previous and type(previous.unload) == 'function' then pcall(previous.unload) end
    local Maid = load('core/maid')
    local session = {vault = previous and previous.vault or nil}
    genv.FALSEHUB_SESSION = session
    local context = {load = load, base = base, session = session, Maid = Maid}
    context.maid = Maid.new()
    context.util = load('core/util')
    context.tag = context.util.randomName()
    context.env = load('core/env')()
    context.S = context.env.S
    context.LP = context.S.Players.LocalPlayer
    function context.unload()
        if context.unloaded then return end
        context.unloaded = true
        context.maid:Clean()
        if genv.FALSEHUB_SESSION == session then genv.FALSEHUB_SESSION = nil end
    end
    session.unload = context.unload

    local function unloadForTransfer(reason)
        log('unload: ' .. reason)
        if genv.FALSEHUB_NO_TP_UNLOAD then
            log('unload skipped (FALSEHUB_NO_TP_UNLOAD)')
            genv.FALSEHUB_BOOTING = nil
            return
        end
        Maid.trace = log
        context.unload()
        Maid.trace = nil
        log('unload done')
        genv.FALSEHUB_BOOTING = nil
    end
    context.maid:Give(context.LP.OnTeleport:Connect(function(state)
        if state == runtime.Enum.TeleportState.Started or state == runtime.Enum.TeleportState.InProgress then
            unloadForTransfer('teleport ' .. tostring(state))
        end
    end))
    context.maid:Give(context.S.Players.PlayerRemoving:Connect(function(leaving)
        if leaving == context.LP then unloadForTransfer('local player removing') end
    end))

    local function core(name)
        log('start core/' .. name)
        local ok, result = pcall(function() return load('core/' .. name)(context) end)
        if not ok then
            log('core/' .. name .. ' FAILED: ' .. tostring(result))
            runtime.warn('[FalseHub] core/' .. name .. ' failed: ' .. tostring(result))
            context.unload()
            genv.FALSEHUB_BOOTING = nil
            error(result, 0)
        end
        return result
    end
    context.knit = core('knit')
    context.hooks = core('hooks')
    context.items = core('items')
    context.inventory = core('inventory')
    context.TextWatch = core('textwatch')
    context.roster = core('roster')
    context.floatbtn = core('floatbtn')
    context.ui = core('ui')
    context.config = core('config')
    checkpoint('core')
    if context.unloaded then genv.FALSEHUB_BOOTING = nil;return end
    context.ui.registerNotify('startup', 'Startup message')

    for index, name in ipairs(featureOrder) do
        if genv.FALSEHUB_LIMIT and index > genv.FALSEHUB_LIMIT then
            log('feature limit reached (FALSEHUB_LIMIT)')
            break
        end
        if context.unloaded then break end
        log('start ' .. name)
        local ok, message = pcall(function() load(name)(context) end)
        if not ok then
            log(name .. ' FAILED: ' .. tostring(message))
            runtime.warn('[FalseHub] ' .. name .. ' failed: ' .. tostring(message))
            context.ui.notify(name .. ' failed to load (see console)', 6)
        end
        checkpoint((name:gsub('features/', '')))
    end
    if context.unloaded then genv.FALSEHUB_BOOTING = nil;return end
    if context.config.available() then pcall(context.config.loadAutoload) end
    context.ui.notify('Loaded. Fake it till you make it.', nil, 'startup')
    checkpoint('done')
    genv.FALSEHUB_BOOTING = nil

    local durations, last = {}, 0
    for _, entry in ipairs(timings) do
        durations[#durations + 1] = {entry[1], entry[2] - last}
        last = entry[2]
    end
    table.sort(durations, function(left, right) return left[2] > right[2] end)
    local summary = string.format('Boot %.1fs | ', runtime.os.clock() - started)
    for index = 1, math.min(4, #durations) do
        summary ..= string.format('%s %.1f  ', durations[index][1], durations[index][2])
    end
    context.ui.notify(summary, 15)
end
