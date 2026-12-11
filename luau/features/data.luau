-- Initializer 568; confirmation 1128; rollback 1127/5524.
local createAutoSpin=require('./data_auto_spin')
return function(runtime)
    return function(context)
        local ui = context.ui
        ui.registerNotify('data', 'Data Rollback')
        local confirmUntil = 0
        local autoSpin
        local function rollback(allowed)
            if allowed and not allowed() then return false,'Cancelled' end
            local remote = context.knit.remote('SettingsService', 'RF', 'UpdateKeybind')
            if not remote then ui.notify('Rollback remote not found', nil, 'data');return false,'Rollback remote not found' end
            -- This is the byte 0x8f, recovered by the original constant decoder.
            local ok, message = pcall(function() remote:InvokeServer('MouseButton1', true, 'Spike\143') end)
            if not ok then runtime.warn('[FalseHub] rollback: ' .. tostring(message)) end
            if allowed and not allowed() then return false,'Cancelled' end
            local joined,reason=pcall(context.S.TeleportService.Teleport,context.S.TeleportService,runtime.game.PlaceId)
            return joined,reason
        end
        local group=ui.group('Main', 'Data', 'Right')
        group:AddButton({label = 'Data Rollback', text = 'Run',
            tip = 'Resets your data state and rejoins the game', callback = function()
                if runtime.os.clock() < confirmUntil then confirmUntil = 0;if autoSpin then autoSpin.cancel() end;rollback()
                else
                    confirmUntil = runtime.os.clock() + 5
                    ui.notify('Press Data Rollback again within 5s to confirm (you will be teleported).', 5, 'data')
                end
            end})
        autoSpin=createAutoSpin(runtime)(context,group,rollback)
    end
end
