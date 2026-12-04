local initialize=require('./main')
local createMenu=require('./ui/winds_original_menu')
local createSettings=require('./ui/sterling_settings')
local createUi=require('./core/ui')
return function(runtime,suppliedFactories)
    local library=createMenu(runtime)
    local factories=table.clone(suppliedFactories or {})
    factories['ui/MenuLib']=function() return library end
    factories['features/uisettings']=function() return createSettings(runtime) end
    factories['core/ui']=function() return function(context)
        local ui=createUi(runtime)(context)
        library.Context=context
        library.Windows[1]:BindContext(context,ui)
        return ui
    end end
    initialize(runtime,factories)
    if library.Windows[1] then library.Windows[1]:Finalize() end
    return library
end
