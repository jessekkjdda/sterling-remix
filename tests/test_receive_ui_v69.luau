local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for key,item in pairs(value) do out[key]=copy(item) end;return out
end
for _,platform in ipairs({'Windows','Android','IOS','WindowsTouch'}) do
    local files,encoded,serial={},{},0
    local function boot()
        local f=require('./support/test_fixture')();require('./support/test_gui_fixture')(f);require('./support/test_physics_fixture')(f)
        require('./support/test_winds_original_fixture')(f,platform=='WindowsTouch' and 'Windows' or platform)
        if platform=='WindowsTouch' then f.services.UserInputService.TouchEnabled=true end
        if platform=='Android' or platform=='IOS' then f.runtime.EnableAcrylic=nil end
        require('./support/test_async_fixture')(f);require('./support/test_gui_signal_identity_fixture')(f)
        f.services.RunService.Heartbeat=f.signal('Heartbeat');f.pingReads=0
        f.services.Stats.Network.ServerStatsItem['Data Ping'].GetValue=function() f.pingReads+=1;return 90 end
        local http=f.services.HttpService
        function http:JSONEncode(value) serial+=1;local key='json-'..serial;encoded[key]=copy(value);return key end
        function http:JSONDecode(value) return copy(assert(encoded[value])) end
        f.globals.readfile=function(path) return assert(files[path]) end
        f.globals.writefile=function(path,value) files[path]=value end
        f.globals.makefolder=function() end;f.globals.isfolder=function() return true end;f.globals.listfiles=function() return {} end
        local library=require('../luau/sterling_main')(f.runtime)
        return f,library.Context
    end
    local f,c=boot();local timing=c.ui.options.autoreceivetiming
    check(timing.Value=='Adaptive' and timing.control.Card==c.ui.toggles.autoreceive.control.Card,'adaptive timing is the default inside the existing receive card')
    local observed
    c.ui.toggles.autoreceive:OnChanged(function(value) if value then observed=timing.Value end end)
    c.config.apply({options={autoreceivetrigger='Hitbox',autoreceivetiming='Classic',autoreceivemove='Bump',autoreceivepower=25},toggles={autoreceive=true}});f.drain()
    check(observed=='Classic','saved timing restores before the receive toggle')
    c.ui.toggles.autoreceive:SetValue(false)
    local saved=c.config.serialize()
    check(saved.options.autoreceivetiming=='Classic' and saved.options.autoreceivemove=='Bump' and saved.options.autoreceivepower==25,'timing, Bump mode and saved Set strength coexist')
    for _=1,120 do f.time+=1/60;c.S.RunService.RenderStepped:Fire(1/60) end
    check(f.pingReads<=5,'visible stats do not read ping on every frame')
    c.ui.window:SetVisible(false);local reads=f.pingReads
    for _=1,60 do f.time+=1/60;c.S.RunService.RenderStepped:Fire(1/60) end
    check(f.pingReads==reads,'hidden menu does not poll network statistics while receive is off')
    local report
    for _,control in ipairs(c.ui.window.LogicalControls) do if control.Name=='Performance report' then report=control;break end end
    check(report~=nil,'performance report has a normal menu control')
    report.Button.MouseButton1Click:Fire();f.drain()
    local body=files['FalseHub/performance_V90.json']
    check(body~=nil,'report uses the existing verified file API')
    local decoded=c.S.HttpService:JSONDecode(body)
    check(decoded.version=='V90_TESTE' and decoded.environment.ping_ms==90 and decoded.receive.mode=='Classic','report contains measured environment and chosen receive mode')
    check(decoded.corner and decoded.corner.enabled==false,'report includes serializable Sharp diagnostics without enabling the feature')
    if platform=='Android' or platform=='IOS' then
        local effects=0;for _,node in ipairs(f.instances) do if node.ClassName=='DepthOfFieldEffect' then effects+=1 end end
        check(effects==0,'mobile automatic UI omits the acrylic depth-of-field effect')
    end
    c.config.flush();c.unload()
    local _,restored=boot()
    check(restored.ui.options.autoreceivetiming.Value=='Classic','new session preserves timing selection')
    check(restored.ui.options.autoreceivemove.Value=='Bump' and restored.ui.options.autoreceivepower.Value==25,'new session preserves mode and independent Set slider')
    restored.unload()
end
print('RECEIVE_UI_V69_CHECKS',checks,'MISMATCH',0)
