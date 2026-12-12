-- Actual hub/config/queue/cleanup integration with engine, files and RPC mocked.
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for key,item in pairs(value) do out[key]=copy(item) end;return out
end
for _,platform in ipairs({'Windows','Android'}) do
    local shared={files={['FalseHub/autoload_exec.txt']='',['FalseHub/autoload_source.txt']='https://example.com/current.lua'},encoded={},serial=0,queue={},absolute=0}
    local function boot(job,winningSpin)
        local f=require('./support/test_fixture')();require('./support/test_gui_fixture')(f);require('./support/test_physics_fixture')(f)
        require('./support/test_winds_original_fixture')(f,platform)
        require('./support/test_async_fixture')(f);require('./support/test_gui_signal_identity_fixture')(f)
        f.runtime.game.JobId=job;f.services.RunService.Heartbeat=f.signal('Heartbeat')
        f.runtime.os.time=function() return 1700000000+math.floor(shared.absolute+f.time) end
        function f.services.HttpService:JSONEncode(value) shared.serial+=1;local id='json-'..shared.serial;shared.encoded[id]=copy(value);return id end
        function f.services.HttpService:JSONDecode(value) return copy(assert(shared.encoded[value])) end
        f.globals.readfile=function(path) return assert(shared.files[path]) end
        f.globals.writefile=function(path,value) shared.files[path]=value end
        f.globals.makefolder=function() end;f.globals.isfolder=function() return true end;f.globals.listfiles=function() return {} end
        f.globals.queue_on_teleport=function(code) shared.queue[#shared.queue+1]=code end
        local storage=f.runtime.game:GetService('ReplicatedStorage')
        local function folder(parent,name) return parent:FindFirstChild(name) or f.instance(name,'Folder',parent) end
        local styles={A={Id='A',DisplayName='Alpha',Rarity='Common'},S={Id='S',DisplayName='Secret Ace',Rarity='Secret'}}
        local content=folder(storage,'Content');f.instance('Style','ModuleScript',content).moduleValue={GetActiveIds=function() return {'A','S'} end,Get=function(_,id) return styles[id] end}
        local state={styles={'A'},spins=100,luckySpins=100,rolls=0,rollbacks=0,teleports=0}
        local controller={Styles=function() return state.styles end,CurrentStyleSlot=function() return 1 end,
            Spins=function() return state.spins end,LuckySpins=function() return state.luckySpins end,LockedSlots=function() return {} end}
        local packages=folder(storage,'Packages')
        f.instance('Knit','ModuleScript',packages).moduleValue={GetController=function(name) return name=='StyleController' and controller or nil end}
        local services=folder(folder(folder(folder(packages,'_Index'),'sleitnick_knit@1.7.0'),'knit'),'Services')
        local roll=f.instance('Roll','RemoteFunction',folder(folder(services,'StyleService'),'RF'))
        function roll:InvokeServer(lucky)
            check(lucky==true,'resume uses Lucky spins')
            state.rolls+=1;state.luckySpins-=1;local id=state.rolls==winningSpin and 'S' or 'A';state.styles[1]=id
            return true,{'A',id}
        end
        local rollback=f.instance('UpdateKeybind','RemoteFunction',folder(folder(services,'SettingsService'),'RF'))
        function rollback:InvokeServer(a,b,payload)
            check(a=='MouseButton1' and b==true and payload=='Spike'..string.char(143),'automatic resume preserves the rollback RPC')
            state.rollbacks+=1
        end
        local teleport=f.runtime.game:GetService('TeleportService')
        function teleport:Teleport(place)
            check(place==f.runtime.game.PlaceId,'automatic batch rejoins its place')
            state.teleports+=1
            -- Roblox can fire this before Teleport returns to the caller.
            f.services.Players.LocalPlayer.OnTeleport:Fire(f.runtime.Enum.TeleportState.Started)
        end
        local library=require('../luau/sterling_main')(f.runtime);f.drain();f.drain()
        local c=library.Context
        function f.advance(dt) f.time+=dt or .6;c.S.RunService.Heartbeat:Fire(dt or .6);f.drain();f.drain() end
        return f,c,state
    end
    local a,ac,as=boot('server-A')
    check(not ac.ui.toggles.dataautospin.Value,'ordinary fresh hub does not activate Auto Spin')
    ac.ui.options.autoreceivepower:SetValue(37);ac.ui.options.autoreceivemove:SetValue('Bump');ac.ui.options.autoreceivetiming:SetValue('Classic')
    ac.ui.options.effectselect:SetValue('GroundHit2');ac.ui.toggles.autoreceive:SetValue(true)
    ac.ui.options.dataautotargets:SetValue({['Secret Ace [Secret]']=true});ac.ui.toggles.dataautospin:SetValue(true);a.drain();a.drain()
    for _=1,20 do if not ac.unloaded then a.advance() end end
    check(as.rolls==10 and as.rollbacks==1 and as.teleports==1 and ac.unloaded,'actual hub reaches ten, rolls back and unloads inside Teleport')
    local record=ac.S.HttpService:JSONDecode(shared.files['FalseHub/style_auto_spin.json'])
    check(record.active and record.resume and record.phase=='rollback','handoff remains durable even when post-teleport code never executes')
    local last=ac.S.HttpService:JSONDecode(shared.files['FalseHub/sterling_last_state.json'])
    last.toggles.dataautospin=false
    shared.files['FalseHub/sterling_last_state.json']=ac.S.HttpService:JSONEncode(last)
    shared.absolute+=a.time
    local b,bc,bs=boot('server-B',2)
    check(not bc.ui.toggles.dataautospin.Value and bc.ui.options.dataautotargets.Value['Secret Ace [Secret]'],'real config service restores retained targets with the reported off flag')
    b.advance(.3)
    check(bc.ui.toggles.dataautospin.Value and bs.rolls==1,'checkpoint re-enables the normal UI toggle after config restoration')
    check(bc.ui.toggles.autoreceive.Value and bc.ui.options.autoreceivepower.Value==37
        and bc.ui.options.autoreceivemove.Value=='Bump' and bc.ui.options.autoreceivetiming.Value=='Classic','other feature toggle and receive settings remain intact')
    check(bc.ui.options.effectselect.Value=='GroundHit2','visual selection is not overwritten by the recovery')
    for _=1,6 do b.advance() end
    check(bs.rolls==2 and not bc.ui.toggles.dataautospin.Value and bs.teleports==0,'winning resumed batch stops without another rejoin')
    local done=bc.S.HttpService:JSONDecode(shared.files['FalseHub/style_auto_spin.json'])
    check(not done.active and not done.resume and done.found=='S','winning result clears the handoff')
    local saved=bc.config.serialize()
    check(saved.toggles.autoreceive and saved.options.autoreceivepower==37 and saved.options.effectselect=='GroundHit2','normal persistence retains unrelated settings after the win')
    check(shared.files['FalseHub/autoload_exec.txt']=='' and shared.files['FalseHub/autoload_source.txt']=='https://example.com/current.lua','Autoexec preferences/source are unchanged')
    check(#shared.queue==2,'Auto Spin and Autoexec share one queue entry per server')
    bc.unload()
end
print('SPIN_RESUME_UI_V73_CHECKS',checks,'MISMATCH',0)
