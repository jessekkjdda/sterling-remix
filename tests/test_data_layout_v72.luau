-- Cover visible/editable states, not merely callbacks on hidden controls.
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local function copy(value)
    if type(value)~='table' then return value end
    local result={};for key,item in pairs(value) do result[key]=copy(item) end;return result
end
for _,platform in ipairs({'Windows','Android','IOS','WindowsTouch'}) do
    local f=require('./support/test_fixture')();require('./support/test_gui_fixture')(f);require('./support/test_physics_fixture')(f)
    require('./support/test_winds_original_fixture')(f,platform=='WindowsTouch' and 'Windows' or platform)
    if platform=='WindowsTouch' then f.services.UserInputService.TouchEnabled=true end
    require('./support/test_async_fixture')(f);require('./support/test_gui_signal_identity_fixture')(f)
    f.runtime.game.JobId='layout-server';f.services.RunService.Heartbeat=f.signal('Heartbeat')
    local files,encoded,serial={},{},0
    function f.services.HttpService:JSONEncode(value) serial+=1;local id='json-'..serial;encoded[id]=copy(value);return id end
    function f.services.HttpService:JSONDecode(value) return copy(assert(encoded[value])) end
    f.globals.readfile=function(path) return assert(files[path]) end
    f.globals.writefile=function(path,value) files[path]=value end
    f.globals.makefolder=function() end;f.globals.isfolder=function() return true end;f.globals.listfiles=function() return {} end
    local delay=f.runtime.task.delay
    f.runtime.task.delay=function(seconds,callback,...)
        local item=delay(seconds,callback,...);item.due=f.time+seconds;return item
    end
    local drain=f.drain
    function f.drain()
        local ready,later={},{}
        for _,item in ipairs(f.pending) do
            if item.due and item.due>f.time then later[#later+1]=item else ready[#ready+1]=item end
        end
        f.pending=ready;drain()
        for _,item in ipairs(later) do f.pending[#f.pending+1]=item end
    end
    local storage=f.runtime.game:GetService('ReplicatedStorage')
    local function folder(parent,name) return parent:FindFirstChild(name) or f.instance(name,'Folder',parent) end
    local styles,ids={},{}
    for index=1,30 do local id=string.format('S%02d',index);ids[#ids+1]=id;styles[id]={Id=id,DisplayName='Style '..id,Rarity='Common'} end
    local content=folder(storage,'Content')
    f.instance('Style','ModuleScript',content).moduleValue={GetActiveIds=function() return ids end,Get=function(_,id) return styles[id] end}
    local packages=folder(storage,'Packages')
    f.instance('Knit','ModuleScript',packages).moduleValue={GetController=function(name)
        if name=='StyleController' then return {Styles=function() return {'Owned'} end,CurrentStyleSlot=function() return 1 end,
            Spins=function() return 100 end,LuckySpins=function() return 100 end,LockedSlots=function() return {} end} end
    end}
    local service=folder(folder(folder(folder(packages,'_Index'),'sleitnick_knit@1.7.0'),'knit'),'Services')
    local rf=folder(folder(service,'SettingsService'),'RF');local rpc=f.instance('UpdateKeybind','RemoteFunction',rf)
    local requests,teleports={},0
    function rpc:InvokeServer(...) requests[#requests+1]=table.pack(...) end
    local teleport=f.runtime.game:GetService('TeleportService')
    function teleport:Teleport(place) check(place==f.runtime.game.PlaceId,'manual action rejoins the same game');teleports+=1 end
    local library=require('../luau/sterling_main')(f.runtime);f.drain();f.drain()
    local c=library.Context;local toggle=c.ui.toggles.dataautospin;local targets=c.ui.options.dataautotargets
    local card=toggle.control.Card;local search,status,rollback
    for _,control in ipairs(c.ui.window.LogicalControls) do
        if control.Id=='dataautosearch' then search=control elseif control.Id=='dataautostatus' then status=control
        elseif control.Name=='Data Rollback' and control.Kind=='Button' then rollback=control end
    end
    check(not toggle.Value and card.EditableWhenOff and card.Options.Visible,'Auto Spin setup is visible while its toggle is off: '..platform)
    check(search and targets.control.Card==card and search.Card==card,'search and style selection share the existing toggle card')
    check(status and status.Card==card and status.Frame.BackgroundTransparency==1,'status belongs to Auto Spin as compact plain text')
    check(status.Height<50 and status.Label.TextWrapped,'status wraps without a large empty block')
    check(search.Input.Size.Y.Offset==24,'search has an accessible input height')
    check(rollback.Card~=card and rollback.Card.Utility and rollback.Card.HeaderHeight==44,'rollback has its own compact action card')
    check(not rollback.Card.Header.Toggle.Visible and not rollback.Card.Header.Keybind.Visible,'rollback action has no phantom switch or binding row')
    check(rollback.Frame.Size.Y.Offset==30 and rollback.Button.Size.X.Scale==1 and rollback.Button.Size.X.Offset==0,'rollback is a full-width normal action button')
    check(rollback.Button.Text=='Rollback & rejoin' and rollback.Button.BorderSizePixel==0,'rollback has a clear action label without the thin textbox border')
    local canvas=targets.control.OptionsFrame
    check(canvas:IsA('ScrollingFrame') and canvas.ScrollingEnabled and canvas.ScrollingDirection==f.runtime.Enum.ScrollingDirection.Y,'style list supports vertical native scrolling')
    check(canvas.ScrollBarThickness==3 and canvas.CanvasSize.Y.Offset>canvas.Size.Y.Offset,'large catalog has a visible scrollbar and a scrollable canvas')
    check(targets.control.Native._size==((platform=='Android' or platform=='IOS') and 163 or 123),'expanded list is capped at five rows with larger mobile targets')
    check(targets.control.Label.Text=='Select styles','empty selector uses a clear selection prompt')
    local closed=card.Frame.Size.Y.Offset
    targets.control.Button.Activated:Fire()
    check(not toggle.Value and targets.control.Native._state and card.Options.Visible and card.Frame.Size.Y.Offset>closed,'dropdown opens without enabling automation')
    targets.control.Button.Activated:Fire()
    check(card.Frame.Size.Y.Offset==closed and card.Options.Visible,'closing the list keeps setup visible')
    toggle:SetValue(true);f.drain();f.drain()
    check(not toggle.Value and status.Label.Text:find('Select at least one',1,true),'enabling without targets stops safely with an inline message')
    check(card.Options.Visible and search.Card==card and targets.control.Frame.Parent,'failed enable does not hide the controls needed to fix it')
    targets:SetValue({['Style S01 [Common]']=true,['Style S30 [Common]']=true});f.drain()
    search.Input.Text=' s01 ';search.Input.FocusLost:Fire();f.drain()
    local labels,visible={}
    for _,child in ipairs(targets.control.OptionsFrame:GetChildren()) do if child:IsA('TextButton') then labels[#labels+1]=child.Text;visible=child end end
    check(#labels==1 and labels[1]=='Style S01 [Common]','search is literal, case insensitive and trims edge spaces')
    check(targets.Value['Style S30 [Common]'],'hidden selection survives filtering')
    visible.Activated:Fire();f.drain()
    check(not targets.Value['Style S01 [Common]'] and targets.Value['Style S30 [Common]'],'filtered native click updates only its own style')
    check(not toggle.Value and card.Options.Visible,'editing target selection never enables automation')
    search.Input.Text='';search.Input.FocusLost:Fire();f.drain()
    local scroll=targets.control.OptionsFrame;scroll.CanvasPosition=f.runtime.Vector2.new(0,500)
    local last
    for _,child in ipairs(scroll:GetChildren()) do if child:IsA('TextButton') and child.Text=='Style S29 [Common]' then last=child end end
    check(last and scroll.CanvasSize.Y.Offset>scroll.Size.Y.Offset,'clearing search restores all entries including lower rows')
    last.Activated:Fire();f.drain()
    check(targets.Value['Style S29 [Common]'] and targets.Value['Style S30 [Common]'],'lower list entry is selectable without dropping another target')
    local saved=c.config.serialize()
    check(saved.options.dataautotargets['Style S30 [Common]'] and saved.options.dataautosearch==nil,'selection persists while temporary search stays out of config')
    check(card.BindingKey=='Main/Data/Auto Spin','existing toggle binding key is preserved')
    local height=card.Frame.Size.Y.Offset
    status:Set(string.rep('Status update with enough text to wrap. ',5))
    check(status.Height>30 and card.Frame.Size.Y.Offset>=height,'long status expands inside its own card')
    status:Set('Ready.');check(status.Height==20,'short status shrinks back to a compact line')
    rollback.Button.MouseButton1Click:Fire();f.drain()
    check(rollback.Button.Text=='Confirm rollback' and #requests==0 and teleports==0,'first click visibly arms confirmation without executing')
    f.time+=5.1;f.drain()
    check(rollback.Button.Text=='Rollback & rejoin' and #requests==0,'confirmation timeout restores the action label')
    rollback.Button.MouseButton1Click:Fire();f.drain()
    rollback.Button.MouseButton1Click:Fire();f.drain()
    local args=requests[1]
    check(#requests==1 and args.n==3 and args[1]=='MouseButton1' and args[2]==true and args[3]=='Spike'..string.char(143),'confirmed action preserves the original rollback payload')
    check(teleports==1 and not toggle.Value,'confirmation executes one rejoin and leaves Auto Spin off')
    check(card.Options.Visible and rollback.Button.Text=='Rollback & rejoin','both cards stay usable after the action')
    c.unload()
end
print('DATA_LAYOUT_V72_CHECKS',checks,'MISMATCH',0)
