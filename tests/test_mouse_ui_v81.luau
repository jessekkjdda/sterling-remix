local fixture=require('./support/pointer_fixture')
local initialize=require('../luau/sterling_main')
local checks=0
local function check(value,message)checks+=1;assert(value,message)end
local function copy(value)
    if type(value)~='table'then return value end
    local out={};for k,v in value do out[k]=copy(v)end;return out
end
for _,platform in {'Windows','Android','IOS','WindowsTouch'}do
    local f,input=fixture(platform)
    f.services.RunService.Heartbeat=f.signal('Heartbeat')
    local files,encoded,serial={},{},0
    local function attachFiles(session)
        function session.services.HttpService:JSONEncode(value)serial+=1;local key='json-'..serial;encoded[key]=copy(value);return key end
        function session.services.HttpService:JSONDecode(key)return copy(assert(encoded[key]))end
        session.globals.readfile=function(path)return assert(files[path])end
        session.globals.writefile=function(path,body)files[path]=body end
        session.globals.makefolder=function()end;session.globals.isfolder=function()return true end;session.globals.listfiles=function()return {}end
    end
    attachFiles(f)
    input.MouseBehavior=f.runtime.Enum.MouseBehavior.LockCenter;input.MouseDeltaSensitivity=.75;input.MouseIconEnabled=true
    local lib=initialize(f.runtime)
    for _=1,6 do f.drain()end
    local c,w=lib.Context,lib.Windows[1];local pointer=w.Vendor.PointerDrag
    local control=c.ui.options.supernovastickduration.control
    w:SelectTab('Visuals')
    local snapshots=0;local save=c.config.serialize
    c.config.serialize=function(...)snapshots+=1;return save(...)end
    local function tweenCount()
        local n=0;for _,e in f.events do if e[1]=='TweenService.Create'then n+=1 end end;return n
    end
    local function inputPointer(kind,x)
        f.held.MouseButton1=kind=='MouseButton1';local p=f.pointer(kind,x or 25,0)
        f.mouse.X=x or 25;control.Frame.InputBegan:Fire(p);f.drain();return p
    end
    local function moves(p,count,x)
        local before,serialized=tweenCount(),snapshots
        for _=1,count do f.move(p,x or 25,0);f.drain()end
        return tweenCount()-before,snapshots-serialized
    end
    local p=inputPointer('MouseButton1',25)
    check(pointer.active~=nil,'real slider mouse input starts: '..platform)
    local before=c.ui.options.supernovastickduration.Value
    f.move(p,45,0);f.drain()
    check(c.ui.options.supernovastickduration.Value~=before,'mouse drag updates native slider value')
    local animation,serialization=moves(p,100,45)
    check(animation==0 and serialization==0,'unchanged mouse position does no tween/callback/save work')
    w:SetVisible(false)
    check(not pointer.active and f.active(f.mouse.Move)==0,'menu hide immediately cancels mouse drag')
    local hiddenAnimation,hiddenSerialization=moves(p,100,10)
    check(hiddenAnimation==0 and hiddenSerialization==0,'100 hidden mouse moves do zero animations/config snapshots')
    print('HIDDEN_MOUSE_V81',platform,'tweens',hiddenAnimation,'config_snapshots',hiddenSerialization)
    w:SetVisible(true);p=inputPointer('MouseButton1',20)
    input.WindowFocusReleased:Fire();check(not pointer.active,'focus loss cancels without InputEnded')
    -- Repeat the former orphan scenario; both primary and legacy mouse events are exercised.
    for cycle=1,30 do
        w:SetVisible(true);p=inputPointer('MouseButton1',20)
        control.Frame.MouseButton1Down:Fire();f.drain()
        f.release(p);f.drain()
    end
    w:SetVisible(false)
    animation,serialization=moves(p,100,30)
    check(animation==0 and serialization==0 and not pointer.active and f.active(f.mouse.Move)==0,'repeated starts and releases leave no orphan drag')
    w:SetVisible(true);p=inputPointer('MouseButton1',20)
    f.release(p,'Cancel');check(not pointer.active,'canceled mouse input releases drag')
    for _,route in {'key','minimize','gui'}do
        w:SetVisible(true);p=inputPointer('MouseButton1',20)
        if route=='key'then
            input.InputBegan:Fire({KeyCode=f.runtime.Enum.KeyCode[w.MenuKey],UserInputType=f.runtime.Enum.UserInputType.Keyboard},false)
        elseif route=='minimize'then w.Root.Handler.Minimize.MouseButton1Click:Fire()
        else w.Gui.Enabled=false;w.Gui:GetPropertyChangedSignal('Enabled'):Fire()end
        f.drain();check(not pointer.active,'drag stops through visibility route: '..route)
    end
    w:SetVisible(true)
    local width,offset=control.Track.AbsoluteSize,control.Track.AbsolutePosition
    control.Track.AbsoluteSize=f.runtime.Vector2.new(400,4);control.Track.AbsolutePosition=f.runtime.Vector2.new(100,0)
    p=inputPointer('MouseButton1',300)
    check(c.ui.options.supernovastickduration.Value==5.5,'mouse slider uses rendered width under UI scaling')
    f.release(p);control.Track.AbsoluteSize=width;control.Track.AbsolutePosition=offset
    w:SetVisible(true);p=inputPointer('Touch',10)
    check(pointer.active and pointer.active.input==p,'touch owns its own input object')
    local other=f.pointer('Touch',45,0);local value=c.ui.options.supernovastickduration.Value
    f.move(other,45,0);input.InputEnded:Fire(other);f.drain()
    check(c.ui.options.supernovastickduration.Value==value and pointer.active.input==p,'other finger does not alter the slider')
    f.move(p,45,0);f.drain();check(c.ui.options.supernovastickduration.Value~=value,'active finger moves the slider')
    f.release(p);f.drain();check(not pointer.active,'touch release disconnects its move handler')
    p=inputPointer('Touch',20);w:SetVisible(false);animation,serialization=moves(p,100,40)
    check(animation==0 and serialization==0,'hidden touch movement cannot alter settings')
    w:SetVisible(true)
    local header=w.Root:FindFirstChild('ClientName',true);local drag=f.pointer('MouseButton1',10,10);f.held.MouseButton1=true
    header.InputBegan:Fire(drag);check(w.View._dragging,'header drag starts')
    local old=w.Root.Position;f.move(drag,30,30)
    check(w.Root.Position.X.Offset~=old.X.Offset,'header still moves normally')
    input.WindowFocusReleased:Fire();old=w.Root.Position;f.move(drag,60,60)
    check(not w.View._dragging and w.Root.Position.X.Offset==old.X.Offset,'focus cancels header without moving hidden/idle window')
    w:SetVisible(true);header.InputBegan:Fire(drag);w:SetVisible(false)
    old=w.Root.Position;f.move(drag,90,90)
    check(not w.View._dragging and w.Root.Position.X.Offset==old.X.Offset,'closing menu cancels header drag')
    w:SetVisible(true);p=inputPointer('MouseButton1',20);w:SelectTab('Main')
    check(not pointer.active,'switching tabs cancels control interaction')
    -- Shift lock and RMB remain owned by Roblox, including while the menu is hidden.
    w:SetVisible(false);f.held.MouseButton2=true
    animation,serialization=moves(f.pointer('MouseButton1'),100,25)
    check(animation==0 and serialization==0 and input.MouseBehavior==f.runtime.Enum.MouseBehavior.LockCenter
        and input.MouseDeltaSensitivity==.75 and input.MouseIconEnabled,'UI does not change mouse lock, sensitivity or icon')
    local option=c.ui.options.supernovastickduration;local explicit=0
    option:OnChanged(function()explicit+=1 end);option:SetValue(6);f.drain()
    option:SetValue(6);f.drain();check(option.Value==6 and explicit==2,'explicit setters still emit a valid repeated value for config restoration')
    c.config.flush();local state=c.config.serialize();check(state.options.supernovastickduration==6,'final slider value remains saved')
    w:SetVisible(true);w:SelectTab('Visuals');p=inputPointer('MouseButton1',20)
    c.unload();f.move(p,40,0);f.drain()
    check(pointer.active==nil and f.active(input.WindowFocusReleased)==0,'unload removes active gesture and focus listener')
    local restored=fixture(platform);restored.services.RunService.Heartbeat=restored.signal('Heartbeat');attachFiles(restored)
    local second=initialize(restored.runtime)
    for _=1,5 do restored.drain()end
    check(second.Context.ui.options.supernovastickduration.Value==c.ui.options.supernovastickduration.Value,'fresh session restores the last actual slider value')
    second.Context.unload();restored.drain()
    print('MOUSE_UI_PLATFORM',platform)
end
print('MOUSE_UI_V81_CHECKS',checks,'MISMATCH',0)
