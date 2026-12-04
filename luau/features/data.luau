-- Initializer 568; confirmation 1128; rollback 1127/5524.
return function(runtime)
    return function(context)
        local ui = context.ui
        ui.registerNotify('data', 'Data Rollback')
        local confirmUntil = 0
        local function rollback()
            local remote = context.knit.remote('SettingsService', 'RF', 'UpdateKeybind')
            if not remote then ui.notify('Rollback remote not found', nil, 'data');return end
            -- This is the byte 0x8f, recovered by the original constant decoder.
            local ok, message = pcall(function() remote:InvokeServer('MouseButton1', true, 'Spike\143') end)
            if not ok then runtime.warn('[FalseHub] rollback: ' .. tostring(message)) end
            context.S.TeleportService:Teleport(runtime.game.PlaceId)
        end
        ui.group('Main', 'Data', 'Right'):AddButton({label = 'Data Rollback', text = 'Run',
            tip = 'Resets your data state and rejoins the game', callback = function()
                if runtime.os.clock() < confirmUntil then confirmUntil = 0;rollback()
                else
                    confirmUntil = runtime.os.clock() + 5
                    ui.notify('Press Data Rollback again within 5s to confirm (you will be teleported).', 5, 'data')
                end
            end})
    end
end
