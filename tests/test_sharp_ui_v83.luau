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
    local f,c,input=boot();local ui=c.ui;local corner=ui.toggles.autocorner.control.Card
    check(ui.options.autocornerreach.Value=='Sharp cut','new installs show the Sharp Cut mode on '..platform)
    for _,id in {'autocornerreach','autocornersharpdepth','autocornerbackinset','autocornersharpmargin','autocornersharpcone'}do
        check(ui.options[id].control.Card==corner,'sharp option stays in existing Auto Corner card: '..id)
    end
    check(ui.toggles.autocornersharptargets.control.Card==corner,'guide toggle stays in the same card')
    check(ui.options.autocornersharpdepth.control.Name=='Sharp depth'and ui.options.autocornerbackinset.control.Name=='Back inset','mode-specific depth controls are clearly named in the same card')
    check(ui.options.autocornerpartial.control==nil,'retired automatic partial slider is not exposed as an inactive control')
    check(ui.toggles.autocorneralign.Value and ui.toggles.autocorneralign.control.Card==corner,'grounded alignment defaults on inside the existing Auto Corner card')
    local diagnostic,statusIndex,depthIndex
    for index,control in ipairs(ui.window.LogicalControls)do
        if control.Id=='autocornerstatus'then diagnostic=control;statusIndex=index end
        if control.Id=='autocornersharpdepth'then depthIndex=index end
    end
    check(diagnostic and diagnostic.Card==corner and statusIndex<depthIndex,'diagnostic is plain visible text above sharp sliders')
    diagnostic:Set('Ready Right | game-native tilt')
    check(diagnostic.Label.Text:find('Ready Right',1,true)~=nil and diagnostic.Height>=20,'actual UI renders the current native tilt status')
    diagnostic:Set('No safe trajectory: native spike')
    check(diagnostic.Label.Text:find('No safe trajectory',1,true)~=nil and diagnostic.Label.TextWrapped,'actual UI wraps a failure reason inside the same card')

    local minimum=ui.toggles.maxchargeminimum.control.Card;local percent=ui.options.maxchargeminpercent
    check(percent.control.Card==minimum and percent.Value==95,'minimum percentage belongs to the normal Minimum card')
    ui.window:SelectTab('Main');ui.toggles.maxchargeminimum:SetValue(true);for _=1,4 do f.drain()end
    check(c.tshMinimumStats.enabled and not ui.toggles.maxcharge.Value and not ui.toggles.maxchargelegit.Value,'Minimum enables independently and excludes the other bar modes')
    percent.control.Track.AbsolutePosition=f.runtime.Vector2.new(100,0);percent.control.Track.AbsoluteSize=f.runtime.Vector2.new(200,4)
    local p=f.pointer('Touch',260,0);percent.control.Frame.InputBegan:Fire(p);f.drain();f.release(p)
    check(percent.Value==80 and c.tshMinimumStats.threshold==80,'touch edits the real threshold')
    local mouse=f.pointer('MouseButton1',270,0);f.held.MouseButton1=true;f.mouse.X=270
    percent.control.Frame.InputBegan:Fire(mouse);f.drain();f.release(mouse)
    check(percent.Value==85 and c.tshMinimumStats.threshold==85,'mouse edits the same percentage')
    ui.toggles.maxcharge:SetValue(true);for _=1,4 do f.drain()end
    check(not ui.toggles.maxchargeminimum.Value and not c.tshMinimumStats.enabled,'original Bar Lock turns Minimum off')
    ui.toggles.maxchargelegit:SetValue(true);for _=1,4 do f.drain()end
    check(not ui.toggles.maxcharge.Value and ui.toggles.maxchargelegit.Value,'Legit remains its own mode')
    ui.toggles.maxcharge:SetValue(true);ui.toggles.maxchargelegit:SetValue(true);ui.toggles.maxchargeminimum:SetValue(true)
    for _=1,6 do f.drain()end
    local active=0;for _,id in {'maxcharge','maxchargelegit','maxchargeminimum'}do if ui.toggles[id].Value then active+=1 end end
    check(active==1,'queued rapid mode changes cannot leave conflicting toggles')
    ui.options.autocornersharpdepth:SetValue(8.5);ui.options.autocornersharpmargin:SetValue(3)
    ui.options.autocornersharpcone:SetValue(18);ui.options.autocornerpartial:SetValue(45)
    ui.options.autocornerbackinset:SetValue(4.5)
    ui.toggles.autocorneralign:SetValue(false)
    ui.toggles.autocornersharptargets:SetValue(true);ui.toggles.maxchargeminimum:SetValue(true);percent:SetValue(87)
    for _=1,6 do f.drain()end
    check(c.tshMinimumStats.enabled and c.tshMinimumStats.threshold==87,'latest mode state and percentage agree with UI')
    local saved=c.config.serialize();check(saved.options.autocornersharpdepth==8.5 and saved.options.maxchargeminpercent==87,'sharp and minimum use ordinary config persistence')
    check(saved.toggles.autocorneralign==false,'alignment can be disabled for comparison and saved normally')
    c.config.flush();c.unload();f.drain()
    local nextF,nextC=boot()
    check(nextC.ui.options.autocornersharpdepth.Value==8.5 and nextC.ui.options.autocornerpartial.Value==45,'profiles keep Sharp depth and retired partial values without reactivating old control')
    check(nextC.ui.options.autocornerbackinset.Value==4.5,'fresh session restores independent Back inset')
    check(nextC.ui.toggles.autocorneralign.Value==false,'fresh session preserves the chosen alignment mode on desktop/mobile')
    check(nextC.ui.toggles.maxchargeminimum.Value and nextC.tshMinimumStats.enabled and nextC.tshMinimumStats.threshold==87,'threshold restores before Minimum enables')
    check(nextC.ui.options.autoreceivetrigger.Value=='Range'and nextC.ui.options.autoreceiveleadtime.Value==.3,'V82 receive defaults remain intact')
    nextC.ui.options.autocornerreach:SetValue('Back corners');nextF.drain()
    check(nextC.autoCornerStats.mode=='Back corners','legacy back-corner mode remains selectable')
    check(nextC.ui.options.autocornersharpdepth.Value==8.5 and nextC.ui.options.autocornersharpmargin.Value==3,'Back uses the same persisted placement settings')
    nextC.ui.options.autocornerreach:SetValue('Sharp cut');nextF.drain()
    check(nextC.ui.options.autocornersharpdepth.Value==8.5 and nextC.ui.options.autocornersharpmargin.Value==3,'returning to Sharp preserves the shared positions')
    nextC.unload();nextF.drain();print('SHARP_MINIMUM_UI_PLATFORM',platform)
end
print('SHARP_UI_V83_CHECKS',checks,'MISMATCH',0)
