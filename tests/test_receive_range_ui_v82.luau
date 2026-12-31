local fixture=require('./support/pointer_fixture')
local initialize=require('../luau/sterling_main')
local checks=0
local function check(value,message)assert(value,message);checks+=1 end
local function copy(v)if type(v)~='table'then return v end;local out={};for k,x in v do out[k]=copy(x)end;return out end
for _,platform in {'Windows','Android','IOS','WindowsTouch'}do
    local files,encoded,serial={},{},0
    local function boot()
        local f,input=fixture(platform);f.services.RunService.Heartbeat=f.signal('Heartbeat')
        function f.services.HttpService:JSONEncode(v)serial+=1;local key='saved-'..serial;encoded[key]=copy(v);return key end
        function f.services.HttpService:JSONDecode(v)return copy(assert(encoded[v]))end
        f.globals.readfile=function(path)return assert(files[path])end;f.globals.writefile=function(path,body)files[path]=body end
        f.globals.makefolder=function()end;f.globals.isfolder=function()return true end;f.globals.listfiles=function()return {}end
        local lib=initialize(f.runtime);for _=1,8 do f.drain()end
        return f,lib.Context,input
    end
    local f,c,input=boot();local ui=c.ui;local card=ui.toggles.autoreceive.control.Card
    local radius,lead,trigger=ui.options.autoreceiverange,ui.options.autoreceiveleadtime,ui.options.autoreceivetrigger
    check(trigger.Value=='Range'and radius.Value==20 and lead.Value==.3,'range trigger and legacy defaults appear on '..platform)
    check(radius.control.Card==card and lead.control.Card==card and trigger.control.Card==card,'all new controls remain inside the existing Auto Receive card')
    check(lead.control.Config.range[1]==0 and lead.control.Config.range[2]==.8 and lead.control.Config.increment==.01,'anticipation has the intended range and precision')
    check(radius.control.Config.range[1]==3 and radius.control.Config.range[2]==50,'distance slider has legacy limits')
    ui.window:SelectTab('Main');ui.toggles.autoreceive:SetValue(true);f.drain()
    local track=lead.control.Track;track.AbsolutePosition=f.runtime.Vector2.new(100,0);track.AbsoluteSize=f.runtime.Vector2.new(200,4)
    local touch=f.pointer('Touch',200,0);lead.control.Frame.InputBegan:Fire(touch);f.drain()
    check(math.abs(lead.Value-.4)<1e-9 and math.abs(c.receivePerformance().anticipation_ms-400)<1e-9,'touch edits anticipation and active runtime value')
    f.move(touch,300,0);f.drain();f.release(touch)
    check(lead.Value==.8 and c.receivePerformance().anticipation_ms==800,'touch reaches the upper limit')
    local mouse=f.pointer('MouseButton1',125,0);f.held.MouseButton1=true;f.mouse.X=125
    lead.control.Frame.InputBegan:Fire(mouse);f.drain();f.release(mouse)
    check(math.abs(lead.Value-.1)<1e-9,'mouse uses the same precise anticipation scale')
    radius:SetValue(35);lead:SetValue(.47);f.drain()
    local performance=c.receivePerformance()
    check(performance.trigger=='Range'and performance.range==35 and math.abs(performance.anticipation_ms-470)<1e-8,'live manual settings reach the report without reloading')
    ui.options.autoreceivetiming:SetValue('Classic');f.drain()
    check(c.receivePerformance().mode=='Range'and lead.Value==.47,'hitbox timing does not override manual range anticipation')
    trigger:SetValue('Hitbox');f.drain()
    check(c.receivePerformance().mode=='Classic'and lead.Value==.47,'prior hitbox timing and saved range settings coexist')
    trigger:SetValue('Range');ui.toggles.autoreceive:SetValue(false);c.config.flush();f.drain()
    local saved=c.config.serialize()
    check(saved.options.autoreceiverange==35 and saved.options.autoreceiveleadtime==.47 and saved.options.autoreceivetrigger=='Range','manual controls use ordinary config persistence')
    c.unload();f.drain()
    local nextF,nextC=boot()
    check(nextC.ui.options.autoreceiverange.Value==35 and nextC.ui.options.autoreceiveleadtime.Value==.47,'fresh session restores exact distance and fractional anticipation')
    check(nextC.receivePerformance().trigger=='Range'and nextC.receivePerformance().anticipation_ms==470,'restored settings reach the runtime')
    nextC.config.apply({options={autoreceiveleadtime=0,autoreceiverange=3},toggles={autoreceive=true}});nextF.drain()
    check(nextC.receivePerformance().anticipation_ms==0 and nextC.receivePerformance().range==3,'zero anticipation survives config validation and apply')
    nextC.ui.options.autoreceiveleadtime:SetValue(99);nextF.drain()
    check(nextC.ui.options.autoreceiveleadtime.Value==.8 and nextC.receivePerformance().anticipation_ms==800,'out-of-range programmatic values clamp')
    nextC.unload();nextF.drain()
    print('RANGE_RECEIVE_UI_PLATFORM',platform)
end
print('RECEIVE_RANGE_UI_V82_CHECKS',checks,'MISMATCH',0)
