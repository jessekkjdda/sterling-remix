-- Initializer 568; confirmation 1128; rollback 1127/5524.
local createAutoSpin=require('./data_auto_spin')
return function(runtime)
    return function(context)
        local ui = context.ui
        ui.registerNotify('data', 'Data Rollback')
        local confirmUntil = 0
        local confirmCycle, confirmTask, rollbackButton = 0, nil, nil
        local autoSpin
        local function buttonText(value)
            if rollbackButton and type(rollbackButton.SetText)=='function' then rollbackButton:SetText(value) end
        end
        local function resetConfirmation()
            confirmCycle+=1;confirmUntil=0
            if confirmTask then pcall(runtime.task.cancel,confirmTask);confirmTask=nil end
            buttonText('Rollback & rejoin')
        end
        context.maid:Give(resetConfirmation)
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
        rollbackButton=group:AddButton({label = 'Data Rollback', text = 'Rollback & rejoin',
            tip = 'Resets your data state and rejoins the game', callback = function()
                if runtime.os.clock() < confirmUntil then resetConfirmation();if autoSpin then autoSpin.cancel() end;rollback()
                else
                    resetConfirmation()
                    confirmUntil = runtime.os.clock() + 5
                    local token=confirmCycle;buttonText('Confirm rollback')
                    confirmTask=runtime.task.delay(5,function()
                        if token~=confirmCycle or runtime.os.clock()<confirmUntil then return end
                        confirmTask=nil;confirmUntil=0;buttonText('Rollback & rejoin')
                    end)
                    ui.notify('Press Data Rollback again within 5s to confirm (you will be teleported).', 5, 'data')
                end
            end})
        autoSpin=createAutoSpin(runtime)(context,group,rollback)
    end
end
