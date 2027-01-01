-- Current native menu with mocked engine/files; no browser or game server is involved.
return function(platform,store)
    local f,input=require('./pointer_fixture')(platform)
    store=store or {files={},encoded={},serial=0}
    local function copy(value)
        if type(value)~='table'then return value end
        local result={};for key,item in pairs(value)do result[key]=copy(item)end;return result
    end
    local http=f.services.HttpService
    function http:JSONEncode(value)store.serial+=1;local key='json-'..store.serial;store.encoded[key]=copy(value);return key end
    function http:JSONDecode(value)return copy(assert(store.encoded[value]))end
    f.globals.readfile=function(path)return assert(store.files[path])end
    f.globals.writefile=function(path,value)store.files[path]=value end
    f.globals.listfiles=function()return {}end;f.globals.makefolder=function()end;f.globals.isfolder=function()return true end
    local make=f.runtime.Instance.new
    f.runtime.Instance.new=function(class,parent)
        local object=make(class,parent)
        if class=='Frame'and parent and parent:IsA('ScreenGui')then object.AbsoluteSize=f.runtime.Vector2.new(800,600)end
        return object
    end
    local storage=f.runtime.game:GetService('ReplicatedStorage')
    local content=f.instance('Content','Folder',storage)
    local registry=f.instance('Item','ModuleScript',content)
    local definitions={
        {'ClassicBall','Classic','Ball'},{'BeachBall','Beach Ball','Ball'},{'CoconutBall','Coconut Ball','Ball'},
        {'WaterId','<b>Água</b>','Ball'},{'DragonTuxedoJersey','Dragon Tuxedo Jersey','Jersey'},
        {'AnotherJersey','Another Jersey','Jersey'},{'UltimateChampionPlayerCard','Ultimate Champion','PlayerCard'},
        {'ContentCreatorPlayerCard','Content Creator','PlayerCard'}}
    registry.moduleValue={Type={Jersey='Jersey',Ball='Ball',PlayerCard='PlayerCard',ScoreEffect='ScoreEffect'}}
    local entities=f.instance('Entities','Folder',registry)
    for _,entry in ipairs(definitions)do
        f.instance(entry[1],'ModuleScript',entities).moduleValue={Id=entry[1],DisplayName=entry[2],Type=entry[3]}
    end
    f.services.RunService.Heartbeat=f.signal('Heartbeat')
    local lib=require('../../luau/sterling_main')(f.runtime)
    for _=1,6 do f.drain()end
    local c,w=lib.Context,lib.Windows[1]
    function f.control(id)
        for _,item in ipairs(w.Controls)do if item.Id==id then return item end end
    end
    function f.rows(option)
        local result={}
        for _,item in ipairs(option.control.OptionsFrame:GetChildren())do if item:IsA('TextButton')then result[#result+1]=item end end
        return result
    end
    function f.query(id,text)
        local item=assert(f.control(id),id);item.Input.Text=text;item.Input:GetPropertyChangedSignal('Text'):Fire()
        f.drain();f.drain()
    end
    function f.menu()
        for _,item in ipairs(f.instances)do if item:IsA('ScreenGui')and item.Name:sub(-11)=='_MenuButton'and item.Parent then return item end end
    end
    f.ctx,f.window,f.store=c,w,store
    return f,c,w,input
end
