local create=require('../runtime_bindings')
return function()
    local runtime=create()
    runtime.Font=Font;runtime.ColorSequenceKeypoint=ColorSequenceKeypoint
    runtime.NumberSequenceKeypoint=NumberSequenceKeypoint;runtime.UserSettings=UserSettings
    runtime.cloneref=cloneref;runtime.EnableAcrylic=true
    return runtime
end
