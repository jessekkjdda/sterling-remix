-- Initializer 595; lifecycle 1229-1230; argument replacement 1231.
return function(runtime)
    return function(context)
        local ui = context.ui
        ui.registerNotify('maxserve', 'Max Serve')
        local remove
        local function hook(...)
            local count = select('#', ...)
            local args = table.pack(...)
            args[2] = 5
            return 'args', table.unpack(args, 1, count < 2 and 2 or count)
        end
        local function enabled(value)
            if value and not remove then
                local remote = context.knit.remote('GameService', 'RF', 'Serve')
                if not remote then ui.notify('Max Serve: remote not found', nil, 'maxserve');return end
                remove = context.hooks.add(remote, 'InvokeServer', hook)
                if not remove then ui.notify('Max Serve: hooks are not available on this executor', nil, 'maxserve') end
            elseif not value and remove then remove();remove = nil end
        end
        context.maid:Give(function() if remove then remove();remove = nil end end)
        ui.group('Main', 'Max Serve', 'Left'):AddToggle('maxserve',
            {text = 'Max Serve', tip = 'Max serve power', callback = enabled})
    end
end
