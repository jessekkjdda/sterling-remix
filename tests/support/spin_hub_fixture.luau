-- Full hub with authored file/style/RPC boundaries and real project UI/config.
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for key,item in pairs(value) do out[key]=copy(item) end;return out
end
return function(shared,platform,job,winningSpin)
    shared=shared or {files={['FalseHub/autoload_exec.txt']='',['FalseHub/autoload_source.txt']='https://example.com/test.txt'},encoded={},serial=0,queue={},absolute=0}
    local f=require('./test_fixture')();require('./test_gui_fixture')(f);require('./test_physics_fixture')(f)
    require('./test_winds_original_fixture')(f,platform=='WindowsTouch' and 'Windows' or platform)
    if platform=='WindowsTouch' then f.services.UserInputService.TouchEnabled=true end
    require('./test_async_fixture')(f);require('./test_gui_signal_identity_fixture')(f)
    f.shared=shared;f.runtime.game.JobId=job or 'server-A';f.services.RunService.Heartbeat=f.signal('Heartbeat')
    f.runtime.os.time=function()return 1700000000+math.floor(shared.absolute+f.time)end
    function f.services.HttpService:JSONEncode(value)shared.serial+=1;local key='json-'..shared.serial;shared.encoded[key]=copy(value);return key end
    function f.services.HttpService:JSONDecode(value)return copy(assert(shared.encoded[value]))end
    f.globals.readfile=function(path)return assert(shared.files[path])end
    f.globals.writefile=function(path,value)shared.files[path]=value end
    f.globals.makefolder=function()end;f.globals.isfolder=function()return true end;f.globals.listfiles=function()return {}end
    f.globals.queue_on_teleport=function(code)shared.queue[#shared.queue+1]=code end
    local storage=f.runtime.game:GetService('ReplicatedStorage')
    local function folder(parent,name)return parent:FindFirstChild(name) or f.instance(name,'Folder',parent)end
    local styles={A={Id='A',DisplayName='Alpha',Rarity='Common'},B={Id='B',DisplayName='Beta',Rarity='Rare'},
        S={Id='S',DisplayName=shared.secretName or 'Secret Ace',Rarity='Secret'}}
    local ids={'A','B','S'}
    f.styles=styles
    for n=1,30 do local id=string.format('T%02d',n);ids[#ids+1]=id;styles[id]={Id=id,DisplayName='Style '..id,Rarity='Common'}end
    local content=folder(storage,'Content')
    f.instance('Style','ModuleScript',content).moduleValue={GetActiveIds=function()return ids end,Get=function(_,id)return styles[id]end}
    local state={styles={'A'},spins=100,luckySpins=100,rolls=0,rollbacks=0,teleports=0}
    local controller={Styles=function()return state.styles end,CurrentStyleSlot=function()return 1 end,
        Spins=function()return state.spins end,LuckySpins=function()return state.luckySpins end,LockedSlots=function()return {}end}
    local packages=folder(storage,'Packages')
    f.instance('Knit','ModuleScript',packages).moduleValue={GetController=function(name)return name=='StyleController' and controller or nil end}
    local services=folder(folder(folder(folder(packages,'_Index'),'sleitnick_knit@1.7.0'),'knit'),'Services')
    local refresh=f.instance('RefreshStyles','RemoteEvent',folder(folder(services,'StyleService'),'RE'))
    refresh.OnClientEvent=f.signal('RefreshStyles');f.styleRefresh=refresh
    local roll=f.instance('Roll','RemoteFunction',folder(folder(services,'StyleService'),'RF'))
    function roll:InvokeServer(lucky)
        assert(lucky==true,'Lucky spins only')
        state.rolls+=1;state.luckySpins-=1;state.lastRollAt=f.time
        local id=state.rolls==winningSpin and 'B' or 'A';state.styles[1]=id
        return true,{'A',id}
    end
    local rollback=f.instance('UpdateKeybind','RemoteFunction',folder(folder(services,'SettingsService'),'RF'))
    function rollback:InvokeServer(a,b,payload)
        assert(a=='MouseButton1' and b==true and payload=='Spike'..string.char(143),'rollback RPC unchanged')
        state.rollbacks+=1
    end
    local teleport=f.runtime.game:GetService('TeleportService')
    function teleport:Teleport(place)
        assert(place==f.runtime.game.PlaceId,'same place')
        state.teleports+=1;state.teleportAt=f.time
        f.services.Players.LocalPlayer.OnTeleport:Fire(f.runtime.Enum.TeleportState.Started)
    end
    local library=require('../../luau/sterling_main')(f.runtime);f.drain();f.drain()
    local c=library.Context
    function f.advance(dt)f.time+=dt or .6;c.S.RunService.Heartbeat:Fire(dt or .6);f.drain();f.drain()end
    return f,c,state
end
