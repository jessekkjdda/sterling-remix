local hub=(function()
-- sterling remix V90 TESTE | Shared Sharp/Back target placement; original Back trajectory and native tilt retained.
local modules,cache,loading={},{},{}
local function requireBundled(name)
 if cache[name]~=nil then return cache[name] end
 assert(not loading[name],"Circular module: "..name)
 loading[name]=true;local value=assert(modules[name],"Missing module: "..name)(requireBundled)
 loading[name]=nil;cache[name]=value;return value
end

-- Module: core/config
modules["core/config"]=function(__bundleRequire)
-- V51: always persist the last state; named profiles remain optional snapshots.
return function(runtime)
    return function(context)
        local ui,fs,http=context.ui,context.env.fs,context.S.HttpService
        if not fs and type(context.env.fn)=='function' then
            local read,write=context.env.fn('readfile'),context.env.fn('writefile')
            if read and write then
                fs={read=read,write=write,list=context.env.fn('listfiles'),del=context.env.fn('delfile'),
                    mkdir=context.env.fn('makefolder'),isfolder=context.env.fn('isfolder')}
                context.env.fs=fs
            end
        end
        local api={folder='FalseHub',applying=false}
        local closed,started=false,false
        local baseline,lastError
        local writing,queued,restored=false,nil,false
        local listeners,watched={},{}
        local preferences={autosave=true,active=''}
        api.stateFile=api.folder..'/sterling_last_state.json'
        local preferencesRead=false
        local function finite(value) return type(value)=='number' and value==value and math.abs(value)<math.huge end
        local function copy(value,seen)
            if runtime.typeof(value)=='Color3' then return {__color={value.R,value.G,value.B}} end
            if type(value)~='table' then return value end
            seen=seen or {};assert(not seen[value],'Cyclic configuration value');seen[value]=true
            local result={};for key,item in pairs(value) do result[key]=copy(item,seen) end
            seen[value]=nil;return result
        end
        local function equal(a,b)
            if type(a)~=type(b) then return false end
            if type(a)~='table' then return a==b end
            for key,value in pairs(a) do if not equal(value,b[key]) then return false end end
            for key in pairs(b) do if a[key]==nil then return false end end
            return true
        end
        local function emit() for _,entry in ipairs(listeners) do if entry.live then pcall(entry.callback) end end end
        local function fail(message) lastError=tostring(message);emit();return false,lastError end
        local function success() lastError=nil;emit() end
        function api.available()
            return type(fs)=='table' and type(fs.write)=='function' and type(fs.read)=='function'
        end
        function api.clean(name) return tostring(name or ''):gsub('^%s+',''):gsub('%s+$',''):gsub('[^%w_%-]','_'):sub(1,48) end
        local function path(name) return api.folder..'/configs/'..name..'.json' end
        local function optional(name) if type(context.env.fn)=='function' then return context.env.fn(name) end end
        function api.ensureFolders()
            if not api.available() then return false,'File API unavailable.' end
            local mkdir,isfolder=fs.mkdir or optional('makefolder'),fs.isfolder or optional('isfolder')
            local current=''
            for part in (api.folder..'/configs'):gmatch('[^/\\]+') do
                current=current=='' and part or current..'/'..part
                local exists=false
                if isfolder then local ok,value=pcall(isfolder,current);exists=ok and value==true end
                if not exists and mkdir then
                    local ok,message=pcall(mkdir,current)
                    if not ok or message==false then
                        local verified,found=false,false
                        if isfolder then verified,found=pcall(isfolder,current) end
                        if not verified or not found then return false,'Could not create folder '..current..': '..tostring(message) end
                    end
                end
            end
            return true
        end
        local function read(file)
            if not api.available() then return nil end
            local ok,value=pcall(fs.read,file);return ok and type(value)=='string' and value or nil
        end
        local function write(file,value)
            local ok,message=api.ensureFolders();if not ok then return false,message end
            ok,message=pcall(fs.write,file,value)
            if not ok or message==false then return false,'Write failed for '..file..': '..tostring(message) end
            if read(file)~=value then return false,'Could not verify the saved file: '..file end
            return true
        end
        local function decode(text)
            if type(text)~='string' or text=='' then return nil end
            local ok,data=pcall(http.JSONDecode,http,text);return ok and type(data)=='table' and data or nil
        end
        local function valid(data)
            return type(data)=='table' and (type(data.toggles)=='table' or type(data.options)=='table')
                and (data.toggles==nil or type(data.toggles)=='table') and (data.options==nil or type(data.options)=='table')
        end
        local function readPreferences()
            if preferencesRead then return end
            preferencesRead=true
            local data=decode(read(api.folder..'/sterling_config_settings.json'))
            if data then preferences.active=api.clean(data.active) end
        end
        local function savePreferences()
            local ok,text=pcall(http.JSONEncode,http,preferences)
            if not ok then return false,tostring(text) end
            return write(api.folder..'/sterling_config_settings.json',text)
        end
        function api.getAutosave() return true end
        function api.getActive() readPreferences();return preferences.active end
        function api.getAutoload() return (read(api.folder..'/autoload.txt') or ''):gsub('^%s+',''):gsub('%s+$','') end
        function api.status()
            readPreferences();return {active=preferences.active,autosave=true,automatic=true,available=api.available(),saved=baseline~=nil,restored=restored,saving=writing,autoload=api.getAutoload(),error=lastError}
        end
        function api.onStatus(callback)
            local entry={callback=callback,live=true};listeners[#listeners+1]=entry
            return function() entry.live=false end
        end
        function api.serialize()
            local data={toggles={},options={}}
            for name,option in pairs(ui.toggles) do if not option.noSave then data.toggles[name]=option.Value==true end end
            for name,option in pairs(ui.options) do if not option.noSave then data.options[name]=option.Value==nil and {__nil=true} or copy(option.Value) end end
            return data
        end
        local function optionValue(option,value)
            local kind=option.control and option.control.Kind or option.kind
            if type(value)=='table' and value.__nil==true then
                if kind~='Dropdown' then return false end
                local multi=option.control and option.control.Config.Multi or option.config and option.config.multi
                if multi then return true,{} end
                return true,nil
            end
            if kind=='Slider' then return finite(value),value end
            if kind=='Input' then return type(value)=='string',value end
            if kind=='Keybind' then
                if type(value)~='string' then return false end
                if value=='None' then return true,value end
                local ok,key=pcall(function() return runtime.Enum.KeyCode[value] end);return ok and key~=nil,value
            end
            if kind=='ColorPicker' or runtime.typeof(option.Value)=='Color3' then
                local rgb=type(value)=='table' and value.__color
                if type(rgb)=='table' and #rgb==3 and finite(rgb[1]) and finite(rgb[2]) and finite(rgb[3]) then
                    return true,runtime.Color3.new(math.clamp(rgb[1],0,1),math.clamp(rgb[2],0,1),math.clamp(rgb[3],0,1))
                end
                return false
            end
            if kind=='Dropdown' then
                local multi=option.control and option.control.Config.Multi or option.config and option.config.multi
                if multi then return type(value)=='table',copy(value) end
                return type(value)=='string',value
            end
            return type(value)=='string' or type(value)=='boolean' or finite(value) or type(value)=='table',copy(value)
        end
        function api.apply(data)
            if not valid(data) then return fail('Invalid configuration format.') end
            local options,toggles,errors={},{},{}
            for name,value in pairs(data.options or {}) do
                local option=ui.options[name]
                if option and not option.noSave then
                    local accepted,converted=optionValue(option,value)
                    if accepted then options[#options+1]={option,converted}
                    else errors[#errors+1]=tostring(name)..': invalid value' end
                end
            end
            for name,value in pairs(data.toggles or {}) do
                local option=ui.toggles[name]
                if option and not option.noSave then
                    if type(value)=='boolean' then toggles[#toggles+1]={option,value}
                    else errors[#errors+1]=tostring(name)..': invalid toggle' end
                end
            end
            if #errors>0 then return fail('Could not restore settings: '..table.concat(errors,'; ')) end
            api.applying=true
            -- Parameters are restored before features are enabled.
            -- UI binding aliases restore first; their consolidated header map has final precedence.
            table.sort(options,function(a,b) return (a[1].restoreOrder or 0)<(b[1].restoreOrder or 0) end)
            for _,entries in ipairs({options,toggles}) do for _,entry in ipairs(entries) do
                local ok,message=pcall(function() entry[1]:SetValue(entry[2],entry[1].restoreSilent==true) end)
                if not ok then errors[#errors+1]=tostring(message) end
            end end
            api.applying=false
            if #errors>0 then return fail('Some settings could not be restored: '..table.concat(errors,'; ')) end
            if started then return api.markDirty() end
            return true
        end
        function api.list()
            if not api.available() or type(fs.list)~='function' then return {} end
            local ok,files=pcall(fs.list,api.folder..'/configs');if not ok or type(files)~='table' then return {} end
            local names,seen={},{}
            for _,file in ipairs(files) do
                local name=tostring(file):match('([^/\\]+)%.json$')
                if name and not seen[name] then seen[name]=true;names[#names+1]=name end
            end
            table.sort(names);return names
        end
        local function snapshotFile(file,data)
            local ok,text=pcall(http.JSONEncode,http,data);if not ok then return false,'Could not encode configuration: '..tostring(text) end
            local previous=read(file)
            if previous and valid(decode(previous)) then
                local backed,message=write(file..'.bak',previous)
                if not backed then return false,'Could not back up the previous config: '..tostring(message) end
            end
            local written,message=write(file,text)
            if not written then if previous then pcall(fs.write,file,previous) end;return false,message end
            return true
        end
        function api.save(name)
            name=api.clean(name)
            if name=='' then return fail('Enter a configuration name.') end
            if not api.available() then return fail('File API unavailable.') end
            readPreferences()
            local encoded,data=pcall(api.serialize);if not encoded then return fail(data) end
            local ok,message=snapshotFile(path(name),data);if not ok then return fail(message) end
            preferences.active=name
            ok,message=savePreferences();if not ok then return fail('Config saved, but preferences could not be saved: '..tostring(message)) end
            success();if started then return api.markDirty() end;return true
        end
        function api.load(name)
            name=api.clean(name)
            if name=='' then return fail('Select a configuration.') end
            if not api.available() then return fail('File API unavailable.') end
            local data=decode(read(path(name)));local recovered=false
            if not valid(data) then data=decode(read(path(name)..'.bak'));recovered=valid(data) end
            if not valid(data) then return fail('Config not found or invalid: '..name) end
            local ok,message=api.apply(data);if not ok then return false,message end
            readPreferences();preferences.active=name
            local saved,err=savePreferences();if not saved then return fail('Config loaded, but preferences could not be saved: '..tostring(err)) end
            success();if started then local stored,err=api.markDirty();if not stored then return false,err end end
            return true,recovered and 'Loaded the previous valid backup.' or nil
        end
        function api.setAutoload(name)
            name=api.clean(name)
            if name~='' and not valid(decode(read(path(name)))) then return fail('Save this configuration before setting autoload: '..name) end
            local ok,message=write(api.folder..'/autoload.txt',name);if not ok then return fail(message) end
            success();return true
        end
        local function persist()
            if not api.available() then return fail('This executor cannot store settings between sessions.') end
            local ok,data=pcall(api.serialize);if not ok then return fail(data) end
            queued=data
            if writing then return true end
            writing=true
            local changed=false
            while queued do
                local nextData=queued;queued=nil
                if not equal(nextData,baseline) then
                    local saved,message=snapshotFile(api.stateFile,nextData)
                    if not saved then writing=false;return fail(message) end
                    baseline=copy(nextData);changed=true
                end
            end
            writing=false
            if changed or lastError then success() end
            return true
        end
        function api.markDirty()
            if closed or not started or api.applying or context.unloaded then return true end
            local previousError=lastError
            local ok,message=persist()
            if not ok and previousError~=message then ui.notify('Could not remember settings: '..tostring(message),6,'config') end
            return ok,message
        end
        function api.flush()
            if closed or not started or api.applying then return true end
            return persist()
        end
        function api.startAutosave()
            started=true;readPreferences()
            for _,collection in ipairs({ui.options,ui.toggles}) do for _,option in pairs(collection) do
                if not option.noSave and not watched[option] then watched[option]=true;option:OnChanged(api.markDirty) end
            end end
        end
        function api.setAutosave(value)
            if value==false then return false,'Settings are always remembered automatically.' end
            api.startAutosave();return api.flush()
        end
        function api.delete(name)
            name=api.clean(name)
            if not api.available() or type(fs.del)~='function' then return fail('delfile is unavailable.') end
            if name=='' then return fail('Select a configuration to delete.') end
            local ok,message=pcall(fs.del,path(name))
            if not ok or message==false or read(path(name))~=nil then return fail('Could not delete '..name..': '..tostring(message)) end
            pcall(fs.del,path(name)..'.bak')
            if api.getAutoload()==name then api.setAutoload('') end
            readPreferences()
            if preferences.active==name then
                preferences.active=''
                local saved,err=savePreferences();if not saved then return fail(err) end
            end
            success();return true
        end
        function api.writeSetting(file,value) local ok,message=write(file,value);if not ok then return fail(message) end;if started and not api.applying then return api.flush() end;return true end
        function api.loadAutoload()
            readPreferences()
            local primary=read(api.stateFile)
            local backup=read(api.stateFile..'.bak')
            local data=decode(primary)
            local recovered,migrated=false,false
            if not valid(data) then data=decode(backup);recovered=valid(data) end
            if not valid(data) then
                -- Use old profiles only for the first migration, never in place of a valid last state.
                local names={api.clean(api.getAutoload()),preferences.active,'autosave'}
                for _,name in ipairs(names) do
                    if name~='' then
                        local candidate=decode(read(path(name)))
                        if not valid(candidate) then candidate=decode(read(path(name)..'.bak')) end
                        if valid(candidate) then data=candidate;migrated=true;break end
                    end
                end
            end
            local ok,message=true,nil
            if valid(data) then
                ok,message=api.apply(data)
                if ok then
                    restored=true
                    if not recovered and not migrated then baseline=copy(data) end
                end
            elseif primary~=nil or backup~=nil then
                ok,message=fail('The saved state is invalid and no valid backup was found.')
            end
            api.startAutosave()
            if ok then ok,message=api.flush() end
            emit();return ok,message
        end
        api.restoreLastState=api.loadAutoload
        context.maid:Give(function()
            if closed then return end
            if started then api.flush() end
            closed=true;table.clear(listeners)
        end)
        return api
    end
end

end

-- Module: core/env
modules["core/env"]=function(__bundleRequire)
-- Reconstructed core/env initializer, prototype 585.
-- runtime supplies the original global bindings; no global API runs on import.
return function(runtime)
    local result = {}
    result.S = setmetatable({}, {
        __index = function(cache, name)
            local service = runtime.game:GetService(name)
            rawset(cache, name, service)
            return service
        end,
    })
    local genv = (type(runtime.getgenv) == "function" and runtime.getgenv()) or runtime._G
    result.genv = genv
    local function fn(name)
        local value = genv[name]
        if type(value) == "function" then return value end
        value = runtime._G[name]
        if type(value) == "function" then return value end
        local ok, candidate = pcall(function() return runtime.getfenv(0)[name] end)
        if ok and type(candidate) == "function" then return candidate end
        return nil
    end
    result.fn = fn
    result.firesignal = fn("firesignal") or fn("fire_signal")
    result.gethui = fn("gethui") or fn("get_hidden_gui")
    result.getrawmetatable = fn("getrawmetatable")
    result.setreadonly = fn("setreadonly")
    result.getnamecallmethod = fn("getnamecallmethod")
    result.newcclosure = fn("newcclosure")
    result.getthreadidentity = fn("getthreadidentity")
    result.queue_on_teleport = fn("queue_on_teleport")
    if not result.queue_on_teleport then
        for _, name in ipairs({"syn", "fluxus"}) do
            local namespace = genv[name]
            if type(namespace) == "table" and type(namespace.queue_on_teleport) == "function" then
                result.queue_on_teleport = namespace.queue_on_teleport
                break
            end
        end
    end
    local request = fn("request") or fn("http_request")
    local syn = genv.syn
    if not request and type(syn) == "table" and type(syn.request) == "function" then
        request = syn.request
    end
    result.request = request
    result.httpGet = function(url)
        local ok, body = pcall(function() return runtime.game:HttpGet(url) end)
        if ok and type(body) == "string" and body ~= "" then return body end
        if request then
            local worked, response = pcall(request, {Url = url, Method = "GET"})
            if worked and type(response) == "table" and type(response.Body) == "string" then
                return response.Body
            end
        end
        return nil
    end
    local write, read, list = fn("writefile"), fn("readfile"), fn("listfiles")
    if write and read and list then
        result.fs = {write = write, read = read, list = list, del = fn("delfile")}
    end
    return result
end

end

-- Module: core/floatbtn
modules["core/floatbtn"]=function(__bundleRequire)
-- Initializer 604; construction 1271; parent selection 1272; callbacks 5658-5664/7985-7986.
return function(runtime)
    return function(context)
        local services, env = context.S, context.env
        local function parentGui(gui)
            if env.gethui then
                local ok = pcall(function() gui.Parent = env.gethui() end)
                if ok and gui.Parent then return end
            end
            local ok = pcall(function() gui.Parent = services.CoreGui end)
            if ok and gui.Parent then return end
            gui.Parent = context.LP:WaitForChild('PlayerGui')
        end
        local api = {}
        function api.new(config)
            local gui = runtime.Instance.new('ScreenGui')
            gui.Name = context.tag .. '_' .. (config.name or 'Btn')
            gui.ResetOnSpawn = false
            gui.DisplayOrder = 50
            local size = config.size or 50
            local button = runtime.Instance.new('TextButton')
            button.Size = runtime.UDim2.new(0, size, 0, size)
            button.Position = config.pos or runtime.UDim2.new(0.5, -size / 2, 0.8, -size / 2)
            button.BackgroundColor3 = config.color or runtime.Color3.fromRGB(50, 150, 255)
            button.BackgroundTransparency = 0.2
            button.BorderSizePixel = 0
            button.Selectable = false
            button.Text = config.text or ''
            button.TextColor3 = runtime.Color3.new(1, 1, 1)
            button.TextScaled = true
            button.Font = runtime.Enum.Font.GothamBold
            button.Parent = gui
            local corner = runtime.Instance.new('UICorner')
            corner.CornerRadius = runtime.UDim.new(1, 0)
            corner.Parent = button
            local dragging, moved = false, false
            local dragStart, startPosition
            button.InputBegan:Connect(function(input)
                if input.UserInputType ~= runtime.Enum.UserInputType.MouseButton1
                    and input.UserInputType ~= runtime.Enum.UserInputType.Touch then return end
                dragging, moved = true, false
                dragStart, startPosition = input.Position, button.Position
                input.Changed:Connect(function()
                    if input.UserInputState ~= runtime.Enum.UserInputState.End then return end
                    dragging = false
                    if moved then
                        if config.onMoved then pcall(config.onMoved, button.Position) end
                    elseif config.onClick then runtime.task.spawn(config.onClick) end
                end)
            end)
            button.InputChanged:Connect(function(input)
                if not dragging then return end
                if input.UserInputType ~= runtime.Enum.UserInputType.MouseMovement
                    and input.UserInputType ~= runtime.Enum.UserInputType.Touch then return end
                local delta = input.Position - dragStart
                if moved or not (delta.Magnitude < 6) then
                    moved = true
                    button.Position = runtime.UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X,
                        startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
                end
            end)
            parentGui(gui)
            context.maid:Give(gui)
            local result = {gui = gui, button = button, visible = true}
            function result:SetVisible(visible)
                self.visible = visible and true or false
                gui.Enabled = self.visible
            end
            function result:Toggle() self:SetVisible(not self.visible) end
            function result:Destroy() pcall(function() gui:Destroy() end) end
            return result
        end
        return api
    end
end

end

-- Module: core/hooks
modules["core/hooks"]=function(__bundleRequire)
-- core/hooks: factory 53, initializer 638, lifecycle 1417-1420,
-- removal 5716 and namecall dispatcher 5717.
return function(runtime)
    return function(context)
        local env = context.env
        local api = {}
        local registrations = setmetatable({}, {__mode = "k"})
        local installed, count = false, 0
        local metatable, original, owned, wrapper, state

        local function uninstall()
            if not installed then return end
            installed = false
            if state then state.dead = true end
            if metatable then
                pcall(env.setreadonly, metatable, false)
                local current = metatable.__namecall
                if current == owned then metatable.__namecall = original end
                pcall(env.setreadonly, metatable, true)
            end
            metatable, original, owned, wrapper, state = nil, nil, nil, nil, nil
        end

        local function install()
            if installed then return true end
            if not (env.getrawmetatable and env.setreadonly and env.getnamecallmethod) then
                return nil
            end
            local getMethod = env.getnamecallmethod
            metatable = env.getrawmetatable(runtime.game)
            original = metatable.__namecall
            local previous = original
            local lifecycle = {dead = false}
            local function dispatch(object, ...)
                if lifecycle.dead then return previous(object, ...) end
                local methods = registrations[object]
                if methods then
                    local callbacks = methods[getMethod()]
                    if callbacks then
                        for index = 1, #callbacks do
                            local result = table.pack(callbacks[index](...))
                            if result[1] == "args" then
                                return previous(object, table.unpack(result, 2, result.n))
                            elseif result[1] then
                                return table.unpack(result, 2, result.n)
                            end
                        end
                    end
                end
                return previous(object, ...)
            end
            if env.newcclosure then dispatch = env.newcclosure(dispatch) end
            env.setreadonly(metatable, false)
            metatable.__namecall = dispatch
            owned = metatable.__namecall
            env.setreadonly(metatable, true)
            wrapper, state = dispatch, lifecycle
            installed = true
            return true
        end

        context.maid:Give(function()
            uninstall()
            count = 0
            for object in pairs(registrations) do registrations[object] = nil end
        end)

        function api.add(object, method, callback)
            if not object or not install() then return nil end
            local methods = registrations[object]
            if not methods then methods = {};registrations[object] = methods end
            local callbacks = methods[method]
            if not callbacks then callbacks = {};methods[method] = callbacks end
            callbacks[#callbacks + 1] = callback
            count += 1
            local removed = false
            return function()
                if removed then return end
                removed = true
                for index, existing in ipairs(callbacks) do
                    if existing == callback then table.remove(callbacks, index);break end
                end
                count -= 1
                if count <= 0 then count = 0;uninstall() end
            end
        end

        return api
    end
end

end

-- Module: core/inventory
modules["core/inventory"]=function(__bundleRequire)
-- core/inventory: initializer 617, helpers 1325-1338 and 5689-5694.
-- Inventory/Equipped are observed properties exposing :get() and :set(value).
return function(runtime)
    return function(context)
        local util, items, session = context.util, context.items, context.session
        local api = {painters = {}, want = {}, unlockJerseys = false, realEquipped = {}}
        local removeHook

        local function controller()
            return context.knit.controller("InventoryController")
        end

        local function read(property)
            local ok, value = pcall(function() return property:get() end)
            if ok and type(value) == "table" then return value end
            return nil
        end

        local function capture(current)
            if api.real then return true end
            if session.vault then
                api.real = util.copy(session.vault.inventory)
                api.realEquipped = util.copy(session.vault.equipped or {})
                return true
            end
            local inventory = current.Inventory and read(current.Inventory)
            if not inventory then return false end
            api.real = util.copy(inventory)
            api.realEquipped = current.Equipped and util.copy(read(current.Equipped) or {}) or {}
            session.vault = {inventory = api.real, equipped = api.realEquipped}
            return true
        end

        local function setEquipped(kind, name)
            local current = controller()
            if not current or not current.Equipped then return false end
            local equipped = read(current.Equipped)
            if not equipped then return false end
            local changed = util.copy(equipped)
            changed[kind] = name
            return pcall(function() current.Equipped:set(changed) end)
        end

        local function equipped(kind)
            local current = controller()
            local values = current and current.Equipped and read(current.Equipped)
            return values and values[kind] or nil
        end

        local function paint(name)
            local kind = items.typeOf(name)
            local painter = kind and api.painters[kind]
            if not painter then return false end
            painter(name)
            setEquipped(kind, name)
            return true
        end

        local function paintReal(kind, name)
            local painter = api.painters[kind]
            if painter then painter(name) end
        end

        local function restore(kind)
            local painter = api.painters[kind]
            if painter then painter(nil) end
            setEquipped(kind, api.realEquipped[kind])
        end

        local function installHook()
            if removeHook then return end
            local remote = context.knit.remote("InventoryService", "RF", "Equip")
            removeHook = context.hooks.add(remote, "InvokeServer", function(name)
                if type(name) ~= "string" or not api.real then return false end
                local kind = items.typeOf(name)
                if api.real[name] then
                    if kind then paintReal(kind, name) end
                    return false
                end
                if not kind then return false end
                if equipped(kind) == name then restore(kind);return true, true end
                if paint(name) then return true, true end
                return false
            end)
        end

        function api.refresh()
            local current = controller()
            if not current or not current.Inventory then return end
            local active = next(api.want) ~= nil or api.unlockJerseys
            if active and not capture(current) then return end
            if not api.real then return end
            if not active then
                pcall(function() current.Inventory:set(api.real) end)
                api.real, session.vault = nil, nil
                return
            end
            local inventory = util.copy(api.real)
            for kind in pairs(api.want) do
                for _, name in ipairs(items.lists[kind] or {}) do inventory[name] = inventory[name] or 1 end
            end
            if api.unlockJerseys then
                for _, name in ipairs(items.lists.Jersey) do inventory[name] = inventory[name] or 1 end
            end
            pcall(function() current.Inventory:set(inventory) end)
        end

        function api.painter(kind, callback)
            api.painters[kind] = callback
        end

        function api.mark(kind, enabled)
            api.want[kind] = enabled and true or nil
            if enabled then installHook() end
            api.refresh()
        end

        function api.setUnlockJerseys(enabled)
            api.unlockJerseys = enabled == true
            if enabled then installHook() end
            api.refresh()
        end

        items.onReady(function() api.refresh() end)
        context.maid:Give(function()
            local current = controller()
            if api.real and current and current.Inventory then
                pcall(function() current.Inventory:set(api.real) end)
            end
            api.real, session.vault = nil, nil
        end)
        return api
    end
end

end

-- Module: core/items
modules["core/items"]=function(__bundleRequire)
-- core/items: initializer 587; readiness 1149/1152, lookup 1150,
-- scan 1151 and deduplication helper 5544.
return function(runtime)
    return function(context)
        local services = context.S
        local api = {
            lists = {Ball = {}, PlayerCard = {}, ScoreEffect = {}, Jersey = {}},
            kindOf = {}, names = {}, ready = false, _waiters = {},
        }
        local defaults = {
            Ball = {"ClassicBall", "ExtremeBall", "MediumBall"},
            PlayerCard = {"ContentCreatorPlayerCard", "UltimateChampionPlayerCard", "ProPlayerCard"},
            ScoreEffect = {"GroundHit1", "GroundHit2", "SupernovaScoreEffect"},
            Jersey = {"DragonTuxedoJersey"},
        }
        for kind, names in pairs(defaults) do
            for _, name in ipairs(names) do
                table.insert(api.lists[kind], name)
                api.kindOf[name] = kind
            end
        end

        function api.onReady(callback)
            if api.ready then runtime.task.spawn(callback) else table.insert(api._waiters, callback) end
        end

        function api.typeOf(name)
            return api.kindOf[name]
        end

        function api.name(id)return api.names[id] or tostring(id or '')end

        local function scan()
            local storage = services.ReplicatedStorage
            local lists = {Ball = {}, PlayerCard = {}, ScoreEffect = {}, Jersey = {}}
            local seen = {Ball = {}, PlayerCard = {}, ScoreEffect = {}, Jersey = {}}
            local kinds = {}
            local function add(kind, name)
                if type(name) ~= "string" or name == "" or seen[kind][name] then return end
                seen[kind][name] = true
                table.insert(lists[kind], name)
                kinds[name] = kinds[name] or kind
            end

            local assets = storage:FindFirstChild("Assets")
            local balls = assets and assets:FindFirstChild("Ball")
            if balls then
                for _, object in ipairs(balls:GetChildren()) do
                    if object:IsA("Model") then add("Ball", object.Name) end
                end
            end
            local scoreEffects = assets and assets:FindFirstChild("ScoreEffect")
            if scoreEffects then
                for _, object in ipairs(scoreEffects:GetChildren()) do
                    if object:IsA("ModuleScript") then add("ScoreEffect", object.Name) end
                end
            end
            local effects = assets and assets:FindFirstChild("Effects")
            if effects then
                for _, name in ipairs({"GroundHit1", "GroundHit2", "SupernovaScoreEffect"}) do
                    if effects:FindFirstChild(name) then add("ScoreEffect", name) end
                end
            end

            local item = storage:FindFirstChild("Content") and storage.Content:FindFirstChild("Item")
            local entities = item and item:FindFirstChild("Entities")
            local jerseyType
            if item then
                local ok, definition = pcall(runtime.require, item)
                if ok and type(definition) == "table" and type(definition.Type) == "table" then
                    jerseyType = definition.Type.Jersey
                end
            end
            if entities then
                local processed = 0
                for _, module in ipairs(entities:GetChildren()) do
                    if module:IsA("ModuleScript") then
                        processed += 1
                        if processed % 25 == 0 then runtime.task.wait() end
                        local ok, definition = pcall(runtime.require, module)
                        local name = module.Name
                        if ok and type(definition)=='table' and type(definition.DisplayName)=='string' then
                            local label=definition.DisplayName:gsub('<.->',''):gsub('[\r\n\t]',' '):match('^%s*(.-)%s*$')
                            if label~='' then api.names[name]=label;api.names[tostring(definition.Id or name)]=label end
                        end
                        local kind = ok and type(definition) == "table" and definition.Type
                        if kind == "Ball" then
                            add("Ball", name)
                        elseif kind == "ScoreEffect" then
                            add("ScoreEffect", name)
                        elseif kind == "PlayerCard" or kind == "Card" or string.find(name, "Card", 1, true) then
                            add("PlayerCard", name)
                        elseif jerseyType ~= nil and kind == jerseyType then
                            add("Jersey", tostring(definition.Id or name))
                        end
                    end
                end
            end
            if #lists.Jersey == 0 then
                local jerseys = assets and assets:FindFirstChild("Jersey")
                if jerseys then
                    for _, object in ipairs(jerseys:GetChildren()) do add("Jersey", object.Name) end
                end
            end
            for kind, names in pairs(lists) do
                if #names > 0 then
                    table.sort(names)
                    local target = api.lists[kind]
                    for index = #target, 1, -1 do target[index] = nil end
                    for index, name in ipairs(names) do target[index] = name end
                end
            end
            for name, kind in pairs(kinds) do api.kindOf[name] = kind end
        end

        runtime.task.spawn(function()
            local ok, message = pcall(scan)
            if not ok then runtime.warn("[FalseHub] item scan failed: " .. tostring(message)) end
            api.ready = true
            for _, callback in ipairs(api._waiters) do runtime.task.spawn(callback) end
            api._waiters = {}
        end)
        return api
    end
end

end

-- Module: core/knit
modules["core/knit"]=function(__bundleRequire)
-- core/knit: factory 52, initializer 637; helpers 1413-1416 and 5715.
return function(runtime)
    return function(context)
        local services = context.S
        local api, cache = {}, {}

        local function findRoot()
            if cache.root and cache.root.Parent then return cache.root end
            local packages = services.ReplicatedStorage:FindFirstChild("Packages")
            local index = packages and packages:FindFirstChild("_Index")
            if index then
                local package = index:FindFirstChild("sleitnick_knit@1.7.0")
                if not package then
                    for _, candidate in ipairs(index:GetChildren()) do
                        if candidate.Name:find("knit") then package = candidate;break end
                    end
                end
                local root = package and package:FindFirstChild("knit")
                if root then cache.root = root;return cache.root end
            end
            return nil
        end

        function api.service(name)
            local root = findRoot()
            if not root then return nil end
            local folder = root:FindFirstChild("Services")
            local service = folder and folder:FindFirstChild(name)
            if service then return service end
            return nil
        end

        function api.remote(serviceName, kind, name)
            local key = serviceName .. "/" .. kind .. "/" .. name
            local cached = cache[key]
            if cached and cached.Parent then return cached end
            local service = api.service(serviceName)
            local folder = service and service:FindFirstChild(kind)
            local remote = folder and folder:FindFirstChild(name)
            cache[key] = remote
            return remote
        end

        function api.controller(name)
            local key = "c/" .. name
            if cache[key] then return cache[key] end
            local ok, controller = pcall(function()
                return runtime.require(services.ReplicatedStorage.Packages.Knit).GetController(name)
            end)
            if ok and controller then cache[key] = controller;return controller end
            return nil
        end

        return api
    end
end

end

-- Module: core/maid
modules["core/maid"]=function(__bundleRequire)
return function(runtime)
    local typeof = runtime and runtime.typeof or typeof
    local warn = runtime and runtime.warn or warn
    local debug = runtime and runtime.debug or debug
    -- Reconstructed core/maid. Captured prototypes 618, 619, 620 and 621.
    local Maid = {}
    Maid.__index = Maid

    function Maid.new()
        return setmetatable({tasks = {}}, Maid)
    end

    function Maid:Give(value)
        self.tasks[#self.tasks + 1] = value
        return value
    end

    function Maid:Connect(signal, callback)
        return self:Give(signal:Connect(callback))
    end

    function Maid:Clean()
        local tasks = self.tasks
        self.tasks = {}
        local trace = Maid.trace
        for index = #tasks, 1, -1 do
            local value = tasks[index]
            local kind = typeof(value)
            if trace then
                local location = ""
                if type(value) == "function" then
                    local ok, source, line = pcall(debug.info, value, "sl")
                    if ok then location = string.format(" %s:%s", tostring(source), tostring(line)) end
                end
                trace(string.format("clean %d/%d %s%s", index, #tasks, kind, location))
            end
            if kind == "RBXScriptConnection" then
                pcall(function() value:Disconnect() end)
            elseif kind == "Instance" then
                pcall(function() value:Destroy() end)
            elseif type(value) == "function" then
                local ok, message = pcall(value)
                if not ok then warn("[FalseHub] cleanup error: " .. tostring(message)) end
            elseif type(value) == "table" and type(value.Clean) == "function" then
                pcall(value.Clean, value)
            elseif type(value) == "table" and type(value.Destroy) == "function" then
                pcall(value.Destroy, value)
            end
        end
    end

    return Maid
end

end

-- Module: core/performance
modules["core/performance"]=function(__bundleRequire)
-- Shared, bounded sampling. Network statistics are read at most twice per second.
local shared=setmetatable({},{__mode='k'})
return function(runtime)
    local key=runtime.game
    if shared[key] then return shared[key] end
    local api={fps=0,frameTime=1/60,rtt=0,jitter=0,networkValid=false,networkSource='unavailable'}
    local frames,lastFrame,nextNetwork=0,runtime.os.clock(),0
    local stats,player
    local function finite(value) return type(value)=='number' and value==value and math.abs(value)<math.huge end
    function api.frame(delta)
        frames+=1
        if finite(delta) and delta>0 and delta<1 then api.frameTime=api.frameTime*.8+delta*.2 end
        local now=runtime.os.clock();local elapsed=now-lastFrame
        if elapsed>=.5 then api.fps=math.floor(frames/elapsed+.5);frames=0;lastFrame=now end
    end
    function api.network()
        local now=runtime.os.clock()
        if now<nextNetwork then return api.rtt,api.jitter,api.networkValid end
        nextNetwork=now+.5
        local ok,value=pcall(function()
            stats=stats or runtime.game:GetService('Stats')
            return stats.Network.ServerStatsItem['Data Ping']:GetValue()/1000
        end)
        local source='Data Ping'
        if not ok or not finite(value) or value<0 or value>5 then
            ok,value=pcall(function()
                player=player or runtime.game:GetService('Players').LocalPlayer
                return player:GetNetworkPing()*2
            end)
            source='GetNetworkPing estimate'
        end
        if ok and finite(value) and value>=0 and value<=5 then
            if api.networkValid then api.jitter=api.jitter*.75+math.abs(value-api.rtt)*.25 end
            api.rtt=value;api.networkValid=true;api.networkSource=source
        end
        return api.rtt,api.jitter,api.networkValid
    end
    function api.lead(delta,duration)
        local rtt,jitter,valid=api.network()
        local step=finite(delta) and delta>0 and math.clamp(delta,1/240,.1) or api.frameTime
        duration=finite(duration) and duration>0 and duration or .3
        -- Budget observed-state age plus delivery and a frame margin. This is not
        -- a promise of exact one-way latency, and never lengthens the native action.
        local maximum=math.max(.01,math.min(.25,duration*.65,duration-math.max(.05,step)))
        return math.min(maximum,math.max(.04,(valid and rtt or 0)+2*jitter+step*1.5+.02))
    end
    function api.snapshot()
        api.network()
        return {fps=api.fps,frame_ms=api.frameTime*1000,ping_ms=api.rtt*1000,jitter_ms=api.jitter*1000,
            network_available=api.networkValid,network_source=api.networkSource}
    end
    shared[key]=api;return api
end

end

-- Module: core/roster
modules["core/roster"]=function(__bundleRequire)
-- core/roster: initializer 576; list/cache helpers 1131-1136.
return function(runtime)
    return function(context)
        local players, localPlayer = context.S.Players, context.LP
        local api, others, cachedParts = {}, {}, {}

        local function contains(player)
            for index = 1, #others do if others[index] == player then return true end end
            return false
        end

        local function add(player)
            if player == localPlayer or contains(player) then return end
            others[#others + 1] = player
        end

        local function remove(player)
            cachedParts[player] = nil
            for index = #others, 1, -1 do
                if others[index] == player then table.remove(others, index);break end
            end
        end

        context.maid:Connect(players.PlayerAdded, add)
        context.maid:Connect(players.PlayerRemoving, remove)
        for _, player in ipairs(players:GetPlayers()) do add(player) end

        function api.others()
            return others
        end

        function api.parts(player)
            local character = player.Character
            if not character then return nil end
            local cached = cachedParts[player]
            if cached and cached.char == character and cached.root.Parent then
                local humanoid = cached.hum
                if not humanoid or not humanoid.Parent then
                    humanoid = character:FindFirstChildOfClass("Humanoid")
                    cached.hum = humanoid
                end
                return cached.root, humanoid
            end
            local root = character:FindFirstChild("HumanoidRootPart")
            if not root then cachedParts[player] = nil;return nil end
            local humanoid = character:FindFirstChildOfClass("Humanoid")
            cachedParts[player] = {char = character, root = root, hum = humanoid}
            return root, humanoid
        end

        context.maid:Give(function()
            table.clear(cachedParts)
            table.clear(others)
        end)
        return api
    end
end

end

-- Module: core/rotation
modules["core/rotation"]=function(__bundleRequire)
-- Shared ownership of AutoRotate. The original value belongs to the humanoid,
-- not to whichever feature happened to observe another feature's temporary lock.
return function(context)
    if context.rotation then return context.rotation end
    local rotation={humanoids={}}
    local function refresh(entry,touched,keepHeading)
        local winner
        for claim in pairs(entry.claims) do
            if claim.active and (not winner or claim.priority>winner.priority) then winner=claim end
        end
        local previous=entry.winner;entry.winner=winner
        if entry.humanoid.Parent then
            if winner then entry.humanoid.AutoRotate=false else entry.humanoid.AutoRotate=entry.original end
        end
        if not keepHeading and winner and winner.orient and (winner~=previous or winner==touched) then winner.orient() end
    end
    function rotation:capture(humanoid,baseline)
        local entry=self.humanoids[humanoid]
        if not entry then
            local original=humanoid.AutoRotate
            if type(baseline)=='boolean'then original=baseline end
            entry={humanoid=humanoid,original=original,claims={}}
            self.humanoids[humanoid]=entry
        end
        local claim={humanoid=humanoid,active=false,released=false,priority=0}
        entry.claims[claim]=true
        function claim:hold(priority,orient)
            if self.released then return end
            self.active=true;self.priority=priority
            if orient then self.orient=orient end
            refresh(entry,orient and self or nil)
        end
        function claim:suspend()
            if self.released then return end
            self.active=false;self.orient=nil
            refresh(entry)
        end
        function claim:release(keepHeading)
            if self.released then return end
            self.released=true;entry.claims[self]=nil
            -- A completed one-shot body turn must not replay an old, preempted camera turn.
            refresh(entry,nil,keepHeading==true)
            if next(entry.claims)==nil then rotation.humanoids[humanoid]=nil end
        end
        return claim
    end
    context.rotation=rotation
    return rotation
end

end

-- Module: core/textwatch
modules["core/textwatch"]=function(__bundleRequire)
-- core/textwatch: initializer 641; class methods 1421-1429.
-- transform receives (instance, originalText).
return function(runtime)
    return function(context)
        local Maid = context.Maid
        local TextWatch = {}
        TextWatch.__index = TextWatch

        local function isText(object)
            return object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")
        end

        function TextWatch.new(transform)
            return setmetatable({transform = transform, records = {}, sub = Maid.new(),
                running = false, added = 0}, TextWatch)
        end

        function TextWatch:_apply(object, record)
            local ok, text = pcall(self.transform, object, record.orig)
            if ok and type(text) == "string" and text ~= record.orig then
                record.masked = text
                if object.Text ~= text then object.Text = text end
            else
                record.masked = nil
                if object.Text ~= record.orig then object.Text = record.orig end
            end
        end

        function TextWatch:_prune()
            for object, record in pairs(self.records) do
                if not object.Parent then
                    if record.conn then record.conn:Disconnect() end
                    self.records[object] = nil
                end
            end
        end

        function TextWatch:Watch(object)
            if not self.running or self.records[object] or not isText(object) then return end
            local record = {orig = object.Text}
            self.records[object] = record
            record.conn = object:GetPropertyChangedSignal("Text"):Connect(function()
                local current = object.Text
                if record.masked and current == record.masked then return end
                record.orig = current
                self:_apply(object, record)
            end)
            self.added += 1
            if self.added % 250 == 0 then self:_prune() end
            self:_apply(object, record)
        end

        function TextWatch:AddRoot(root)
            if not root or not self.running then return end
            for _, object in ipairs(root:GetDescendants()) do self:Watch(object) end
            self:Watch(root)
            self.sub:Give(root.DescendantAdded:Connect(function(object) self:Watch(object) end))
        end

        function TextWatch:Start()
            self.running = true
        end

        function TextWatch:Refresh()
            for object, record in pairs(self.records) do self:_apply(object, record) end
        end

        function TextWatch:Stop()
            self.running = false
            self.sub:Clean()
            for object, record in pairs(self.records) do
                if record.conn then record.conn:Disconnect() end
                if record.masked then pcall(function() object.Text = record.orig end) end
            end
            self.records = {}
        end

        return TextWatch
    end
end

end

-- Module: core/ui
modules["core/ui"]=function(__bundleRequire)
-- core/ui adapter: initializer 592, adapters 1213-1227 and 5630-5638.
-- ui/MenuLib is a separate dependency loaded through context.load.
return function(runtime)
    return function(context)
        local library = context.load('ui/MenuLib')
        local api = {toggles = {}, options = {}, categories = {}, categoryList = {}, tabs = {}}
        local window = library:CreateWindow({name = 'FalseHub', guiName = context.tag .. '_Menu',
            menuKey = 'RightShift', notificationSide = 'Right'})
        api.window = window
        context.maid:Give(function() pcall(function() window:Destroy() end) end)
        for _, tab in ipairs({
            {'Main', 'Hitbox, auto receive and data controls.'},
            {'Character', 'Avatar copy and auto shift lock.'},
            {'Visuals', 'Ball, jersey, score effect, player card, protection and level.'},
            {'Configs', 'Autoexec.'},
            {'UI Settings', 'Notifications, scale and menu key.'},
        }) do api.tabs[tab[1]] = window:CreateTab({name = tab[1], description = tab[2]}) end

        function api.registerNotify(id, label)
            if api.categories[id] then return end
            api.categories[id] = label
            table.insert(api.categoryList, {id = id, label = label})
        end

        function api.notify(message, duration, category)
            local master = api.toggles.notif_master
            if master and not master.Value then return end
            local enabled = category and api.toggles['notif_' .. category]
            if enabled and not enabled.Value then return end
            pcall(function()
                window:Notify({title = api.categories[category] or 'Notice',
                    content = tostring(message), duration = duration})
            end)
        end

        local Group = {}
        Group.__index = Group
        function api.group(tabName, name, side)
            local tab = assert(api.tabs[tabName], 'unknown tab ' .. tostring(tabName))
            return setmetatable({panel = tab:CreatePanel({name = name, side = side})}, Group)
        end

        local function state(id, config, value)
            local option = {Id = id, Value = value, noSave = config.noSave, restoreSilent = config.restoreSilent == true, _listeners = {}}
            function option:OnChanged(callback)
                table.insert(self._listeners, callback)
                return self
            end
            function option:_emit(value)
                for _, callback in ipairs(self._listeners) do runtime.task.spawn(callback, value) end
            end
            return option
        end
        local function changed(option, config)
            return function(value)
                option.Value = value
                if option._setting then return end
                if config.callback then runtime.task.spawn(config.callback, value) end
                option:_emit(value)
            end
        end
        local function bind(option, config, control, fireCallback)
            function option:SetValue(value, silent)
                self.Value = value
                self._setting = true
                pcall(function() control:Set(value) end)
                self._setting = false
                if silent then return end
                if fireCallback and config.callback then runtime.task.spawn(config.callback, value) end
                self:_emit(value)
            end
            function option:GetValue() return self.Value end
            option.control = control
        end
        local function save(collection, id, config, option)
            if id and not config.noSave then collection[id] = option end
            return option
        end

        function Group:AddToggle(id, config)
            local option = state(id, config, config.default == true)
            option.label = config.text or id
            local control = self.panel:CreateToggle({id = id, name = config.text or id, description = config.tip,
                value = option.Value, callback = changed(option, config)})
            bind(option, config, control, true)
            return save(api.toggles, id, config, option)
        end
        function Group:AddSlider(id, config)
            local option = state(id, config, config.default or config.min or 0)
            local control = self.panel:CreateSlider({id = id, name = config.text or id, description = config.tip,
                range = {config.min or 0, config.max or 100}, increment = config.step or 1,
                value = option.Value, suffix = config.suffix, callback = changed(option, config)})
            bind(option, config, control, true)
            return save(api.options, id, config, option)
        end
        function Group:AddDropdown(id, config)
            local option = state(id, config, config.default)
            local control = self.panel:CreateDropdown({id = id, name = config.text or id, description = config.tip,
                options = config.values or {}, value = config.default, Multi = config.multi == true,
                PreserveSelection = config.preserveSelection == true,
                TouchSafe = config.touchSafe == true, StableOptions = config.stableOptions == true,
                MaxOptions = config.maxOptions, RowHeight = config.rowHeight, Scrollbar = config.scrollbar,
                FormatLabel = config.formatLabel,
                EmptyText = config.emptyText, placeholder = config.placeholder, callback = changed(option, config)})
            bind(option, config, control, true)
            function option:SetValues(values) control:SetOptions(values) end
            return save(api.options, id, config, option)
        end
        function Group:AddInput(id, config)
            local option = state(id, config, config.default or '')
            local control = self.panel:CreateInput({id = id, name = config.text or id, description = config.tip,
                value = option.Value, placeholder = config.placeholder or '', Height = config.height, Live = config.live == true, callback = changed(option, config)})
            bind(option, config, control, true)
            return save(api.options, id, config, option)
        end
        function Group:AddColorPicker(id, config)
            local option = state(id, config, config.default or runtime.Color3.fromRGB(184,190,198))
            local control = self.panel:CreateColorPicker({id = id, name = config.text or id, description = config.tip,
                color = option.Value, callback = changed(option, config)})
            bind(option, config, control, true)
            return save(api.options, id, config, option)
        end
        function Group:AddKeybind(id, config)
            local option = state(id, config, config.default or 'None')
            option.isKeybind = true
            option.menuKey = config.menuKey == true
            option.label = config.text or id
            option.feature = config.feature
            local control = self.panel:CreateKeybind({id = id, name = config.text or id, description = config.tip,
                value = option.Value, menuKey = option.menuKey, callback = not config.menuKey and config.callback or nil,
                onChange = function(value) option.Value = value;option:_emit(value) end})
            option.feature = config.feature or control.ToggleId
            bind(option, config, control, false)
            return save(api.options, id, config, option)
        end
        function Group:AddButton(config)
            return self.panel:CreateButton({name = config.label or config.text or 'Run',
                text = config.text or 'Run', description = config.tip, callback = config.callback})
        end
        function Group:AddLabel(text, config)
            config = config or {}
            return self.panel:CreateText({id = config.id, name = text, compact = config.compact})
        end
        return api
    end
end

end

-- Module: core/util
modules["core/util"]=function(__bundleRequire)
return function(runtime)
    local math = runtime and runtime.math or math
    -- Reconstructed core/util. Original helper names; local names are editorial.
    local util = {}

    -- Prototype 627.
    function util.randomName()
        return string.char(math.random(97, 122), math.random(97, 122), math.random(97, 122))
            .. tostring(math.random(100000, 999999))
    end

    -- Prototype 626.
    function util.toSet(values)
        local result = {}
        for _, value in ipairs(values or {}) do
            if type(value) == "string" then result[value] = true end
        end
        return result
    end

    -- Prototype 625. Enabled dictionary keys take priority over the fallback list.
    function util.pick(values, enabled)
        local candidates = {}
        if enabled then
            for name, selected in pairs(enabled) do
                if selected then candidates[#candidates + 1] = name end
            end
        end
        if #candidates > 0 then return candidates[math.random(1, #candidates)] end
        if values and #values > 0 then return values[math.random(1, #values)] end
        return nil
    end

    -- Prototype 629; preserves nested references.
    function util.copy(value)
        local result = {}
        for key, item in pairs(value) do result[key] = item end
        return result
    end

    -- Prototype 628. Literal matching; temporary markers prevent replacement text
    -- from being processed again as another search token.
    function util.safeReplace(text, search, replacement)
        if type(text) ~= "string" or text == "" then return text end
        local found = false
        for index = 1, #search do
            local token = search[index]
            if type(token) == "string" and token ~= "" and string.find(text, token, 1, true) then
                found = true
                break
            end
        end
        if not found then return text end
        local tokens = {}
        for _, token in ipairs(search) do
            if type(token) == "string" and token ~= "" then tokens[#tokens + 1] = token end
        end
        table.sort(tokens, function(left, right) return #left > #right end)
        local marker = "\001FH\002"
        local masked, changed = text, false
        for _, token in ipairs(tokens) do
            local pieces, start = {}, 1
            while true do
                local first, last = string.find(masked, token, start, true)
                if not first then break end
                pieces[#pieces + 1] = string.sub(masked, start, first - 1)
                pieces[#pieces + 1] = marker
                start = last + 1
                changed = true
            end
            pieces[#pieces + 1] = string.sub(masked, start)
            masked = table.concat(pieces)
        end
        if changed then
            local result = masked:gsub(marker, function() return replacement end)
            return result
        end
        return text
    end

    return util
end

end

-- Module: factories
modules["factories"]=function(__bundleRequire)
local createMaid = __bundleRequire("core/maid")
local createUtil = __bundleRequire("core/util")
local createEnvironment = __bundleRequire("core/env")
local createKnit = __bundleRequire("core/knit")
local createHooks = __bundleRequire("core/hooks")
local createItems = __bundleRequire("core/items")
local createInventory = __bundleRequire("core/inventory")
local createTextWatch = __bundleRequire("core/textwatch")
local createRoster = __bundleRequire("core/roster")
local createConfig = __bundleRequire("core/config")
local createUi = __bundleRequire("core/ui")
local createFloatButton = __bundleRequire("core/floatbtn")
local createAttributes = __bundleRequire("features/attributes")
local createMaxServe = __bundleRequire("features/maxserve")
local createData = __bundleRequire("features/data")
local createConfigs = __bundleRequire("features/configs")
local createAirMovement = __bundleRequire("features/airmovement")
local createAnimations = __bundleRequire("features/animations")
local createAutoShiftlock = __bundleRequire("features/autoshiftlock")
local createAvatar = __bundleRequire("features/avatar")
local createAutoReceive = __bundleRequire("features/autoreceive")
local createAutoCorner = __bundleRequire("features/autocorner")
local createSpikeSettings = __bundleRequire("features/spikesettings")
local createSpikeSettings2 = __bundleRequire("features/spikesettings2")
local createMovement = __bundleRequire("features/movement")
local createScoreEffect = __bundleRequire("features/scoreeffect")
local createBall = __bundleRequire("features/ball")
local createBallPrediction = __bundleRequire("features/ballprediction")
local createBallEsp = __bundleRequire("features/ballesp")
local createCharacterLines = __bundleRequire("features/characterlines")
local createHitbox = __bundleRequire("features/hitbox")
local createJersey = __bundleRequire("features/jersey")
local createJumpEsp = __bundleRequire("features/jumpesp")
local createPlayerCard = __bundleRequire("features/playercard")
local createProtect = __bundleRequire("features/protect")
local createUiSettings = __bundleRequire("features/uisettings")
local createVisualLevel = __bundleRequire("features/visuallevel")

-- Only recovered bodies are registered. The original loader handles other names.
return function(runtime)
    return {
        ['core/maid'] = function() return createMaid(runtime) end,
        ['core/util'] = function() return createUtil(runtime) end,
        ['core/env'] = function() return function() return createEnvironment(runtime) end end,
        ['core/knit'] = function() return createKnit(runtime) end,
        ['core/hooks'] = function() return createHooks(runtime) end,
        ['core/items'] = function() return createItems(runtime) end,
        ['core/inventory'] = function() return createInventory(runtime) end,
        ['core/textwatch'] = function() return createTextWatch(runtime) end,
        ['core/roster'] = function() return createRoster(runtime) end,
        ['core/config'] = function() return createConfig(runtime) end,
        ['core/ui'] = function() return createUi(runtime) end,
        ['core/floatbtn'] = function() return createFloatButton(runtime) end,
        ['features/attributes'] = function() return createAttributes(runtime) end,
        ['features/maxserve'] = function() return createMaxServe(runtime) end,
        ['features/data'] = function() return createData(runtime) end,
        ['features/configs'] = function() return createConfigs(runtime) end,
        ['features/airmovement'] = function() return createAirMovement(runtime) end,
        ['features/animations'] = function() return createAnimations(runtime) end,
        ['features/autoshiftlock'] = function() return createAutoShiftlock(runtime) end,
        ['features/avatar'] = function() return createAvatar(runtime) end,
        ['features/autoreceive'] = function() return createAutoReceive(runtime) end,
        ['features/autocorner'] = function() return createAutoCorner(runtime) end,
        ['features/spikesettings'] = function() return createSpikeSettings(runtime) end,
        ['features/spikesettings2'] = function() return createSpikeSettings2(runtime) end,
        ['features/movement'] = function() return createMovement(runtime) end,
        ['features/scoreeffect'] = function() return createScoreEffect(runtime) end,
        ['features/ball'] = function() return createBall(runtime) end,
        ['features/ballprediction'] = function() return createBallPrediction(runtime) end,
        ['features/ballesp'] = function() return createBallEsp(runtime) end,
        ['features/characterlines'] = function() return createCharacterLines(runtime) end,
        ['features/hitbox'] = function() return createHitbox(runtime) end,
        ['features/jersey'] = function() return createJersey(runtime) end,
        ['features/jumpesp'] = function() return createJumpEsp(runtime) end,
        ['features/playercard'] = function() return createPlayerCard(runtime) end,
        ['features/protect'] = function() return createProtect(runtime) end,
        ['features/uisettings'] = function() return createUiSettings(runtime) end,
        ['features/visuallevel'] = function() return createVisualLevel(runtime) end,
    }
end

end

-- Module: feature_order
modules["feature_order"]=function(__bundleRequire)
-- Order recovered from proto_1's live registry/list construction.
return {
    'features/hitbox','features/autoreceive','features/autocorner',
    'features/spikesettings','features/spikesettings2','features/attributes',
    'features/jumpesp','features/maxserve','features/data','features/avatar',
    'features/autoshiftlock','features/airmovement','features/characterlines',
    'features/ballesp','features/ballprediction','features/protect',
    'features/visuallevel','features/scoreeffect','features/playercard',
    'features/ball','features/jersey','features/movement',
    'features/animations',
    'features/configs','features/uisettings',
}

end

-- Module: features/airmovement
modules["features/airmovement"]=function(__bundleRequire)
-- Initializer 613; movement helpers 1318-1324, 5687-5688.
return function(runtime)
    local task,Vector3,Enum=runtime.task,runtime.Vector3,runtime.Enum
    return function(context)
        local ui,player=context.ui,context.LP
        local run,workspace=context.S.RunService,context.S.Workspace
        local name=context.util.randomName()
        local air=Enum.Material.Air
        local force=Vector3.new(math.huge,0,math.huge)
        local speed,running=16,false
        local maid=context.Maid.new()
        local body,active,character,humanoid,root,controls=nil,false,nil,nil,nil,nil
        local nextAttempt=0
        local function getControls(now)
            if controls~=nil then return controls end
            if now<nextAttempt then return nil end
            nextAttempt=now+2
            local ok,value=pcall(function() return runtime.require(player.PlayerScripts.PlayerModule):GetControls() end)
            if ok and value then controls=value end
            return controls
        end
        local function release()
            if body and active then
                body.MaxForce=Vector3.zero
                body.Velocity=Vector3.zero
                active=false
            end
        end
        local function step()
            local current=player.Character
            if current~=character or not humanoid or not humanoid.Parent or not root or not root.Parent then
                character=current
                humanoid=current and current:FindFirstChildOfClass('Humanoid') or nil
                root=current and current:FindFirstChild('HumanoidRootPart') or nil
            end
            if not humanoid or not root then return end
            if body and body.Parent~=root then body:Destroy();body=nil end
            if not body then
                body=runtime.Instance.new('BodyVelocity')
                body.Name=name;body.MaxForce=Vector3.zero;body.Velocity=Vector3.zero;body.P=12500;body.Parent=root
                active=false
            end
            if humanoid.FloorMaterial~=air then release();return end
            local direction=humanoid.MoveDirection
            if direction.Magnitude==0 then
                local input=getControls(runtime.os.clock())
                if input then
                    local ok,value=pcall(input.GetMoveVector,input)
                    if ok and runtime.typeof(value)=='Vector3' and value.Magnitude>0 then
                        local camera=workspace.CurrentCamera
                        if camera then value=camera.CFrame:VectorToWorldSpace(value) end
                        direction=Vector3.new(value.X,0,value.Z)
                    end
                end
            end
            if direction.Magnitude>0 then
                if not active then body.MaxForce=force;active=true end
                body.Velocity=direction.Unit*speed
            else release() end
        end
        local function stop()
            running=false;maid:Clean()
            if body then pcall(function() body:Destroy() end) end
            body=nil;active=false;character=nil;humanoid=nil;root=nil
        end
        local function start()
            if running then return end
            running=true;maid:Give(run.Heartbeat:Connect(step))
        end
        context.maid:Give(stop)
        local group=ui.group('Character','Movement','Right')
        group:AddToggle('airmove',{text='Air Movement',tip='Move in the air',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddSlider('airspeed',{text='Air Movement Speed',default=16,min=0,max=100,step=1,
            callback=function(value) speed=tonumber(value) or 16 end})
    end
end

end

-- Module: features/akari_dash
modules["features/akari_dash"]=function(__bundleRequire)
-- Aim only Akari's per-activation native context. Never write movement or camera state.
local createFloatingAction=__bundleRequire("ui/floating_action")
return function(runtime)
    return function(context)
        local player,workspace=context.LP,context.S.Workspace
        local enabled,aiming,dead=false,true,false
        local bridge,float
        local api={}
        local function finite(value)return type(value)=='number' and value==value and math.abs(value)<math.huge end
        local function vector(value)
            return runtime.typeof(value)=='Vector3' and finite(value.X) and finite(value.Y) and finite(value.Z)
        end
        local function moduleAt(parent,path)
            for _,name in ipairs(path)do parent=parent and parent:FindFirstChild(name)end
            if parent then return runtime.require(parent)end
        end
        local function localRoot(character)
            local root=character and character:FindFirstChild('HumanoidRootPart')
            if root and root:IsA('BasePart') and root:IsDescendantOf(character) and vector(root.Position)then return root end
        end
        local function aim(data)
            if not enabled or not aiming or dead or context.unloaded or type(data)~='table' then return data end
            local user,values=data.User,data.Values
            if type(user)~='table' or type(values)~='table' or user.Player~=player
                or user.Character~=player.Character or not user.Special or user.Special.Id~='Kurai'
                or type(data.Input)~='table' or data.Input.InputBegan~=true then return data end
            local root=localRoot(user.Character);if not root then return data end
            local direction,distance=nil,math.huge
            for _,ball in ipairs(workspace:GetChildren())do
                if ball:IsA('Model') and ball.Name:match('^CLIENT_BALL_%d+$')then
                    local part=ball.PrimaryPart
                    if part and part:IsA('BasePart') and part.Name~='HITBOX.BALL' and part:IsDescendantOf(ball) and vector(part.Position)then
                        local delta=part.Position-root.Position
                        local flat=runtime.Vector3.new(delta.X,0,delta.Z)
                        if flat.Magnitude>.01 and delta.Magnitude<distance then distance=delta.Magnitude;direction=flat.Unit end
                    end
                end
            end
            if not direction then return data end
            local adjusted=table.clone(data);adjusted.Values=table.clone(values)
            adjusted.Values.TiltDirection=direction
            return adjusted
        end
        local function install()
            if bridge then bridge.adjust=aim;return true end
            local hook=context.env.fn('hookfunction') or context.env.fn('replaceclosure')
            if type(hook)~='function' then return false,'this executor does not support native function hooks' end
            local ok,target=pcall(moduleAt,context.S.ReplicatedStorage,{'Content','Special','Kurai','Callback','ClientPlugin','Perform','BuildContext'})
            if not ok or type(target)~='function'then return false,'the native Akari dash context was not found' end
            local own={adjust=aim}
            local clone=context.env.fn('clonefunction') or context.env.fn('clonefunc')
            if clone then local worked,value=pcall(clone,target);if worked and type(value)=='function'then own.original=value end end
            local wrapped=function(...)
                local result=table.pack(own.original(...))
                if own.adjust then
                    local worked,value=pcall(own.adjust,result[1])
                    if worked then result[1]=value end
                end
                return table.unpack(result,1,result.n)
            end
            local worked,original=pcall(hook,target,wrapped)
            if not worked then return false,'the executor refused the native Akari hook' end
            if type(original)=='function'then own.original=original end
            if not own.original then
                local restore=context.env.fn('restorefunction')
                if restore then pcall(restore,target)end
                own.adjust=nil
                return false,'the executor did not return a callable original function'
            end
            bridge=own
            return true
        end
        local function showState()
            if float then float:SetText(aiming and 'AIM\nON' or 'AIM\nOFF');float:SetActive(aiming)end
        end
        function api.IsAiming()return enabled and aiming and not dead end
        function api.ToggleAim()
            if not enabled or dead or context.unloaded then return false end
            aiming=not aiming;showState()
            return aiming
        end
        function api.SetEnabled(value)
            if dead then return false end
            if value~=true then
                enabled=false;if bridge then bridge.adjust=nil end
                if float then float:SetVisible(false)end
                return true
            end
            local ok,message=install()
            if not ok then
                context.ui.notify('Akari Dash Aim: '..message,nil,'movement');return false
            end
            if not enabled then aiming=true end
            enabled=true
            if not float then
                float=createFloatingAction(runtime)(context,{name='AkariNativeDash',text='AIM\nON',onClick=api.ToggleAim})
            else float:SetVisible(true)end
            showState()
            return true
        end
        function api.Destroy()
            if dead then return end
            enabled=false;dead=true
            -- Dormant pass-through protects a later hook owner that retained this wrapper.
            if bridge then bridge.adjust=nil end
            if float then float:Destroy();float=nil end
        end
        context.maid:Give(api.Destroy)
        return api
    end
end

end

-- Module: features/animations
modules["features/animations"]=function(__bundleRequire)
-- Initializer 644; helpers 1453-1465 and 5807-5808.
return function(runtime)
    return function(context)
        local ui,player=context.ui,context.LP
        local storage,workspace=context.S.ReplicatedStorage,context.S.Workspace
        local input=runtime.game:GetService('UserInputService')
        ui.registerNotify('animations','Animations')
        local state={tsh=false,hidari=false,kblue=false,kwhite=false,akari=false}
        local removeHook,jumpConnection
        local lastJump,lastDash=0,0
        local cache={}
        local function spikeEffect(effect)
            local character=player.Character
            local remote=context.knit.remote('BallService','RE','Effects')
            local fire=context.env.firesignal or runtime.firesignal
            if character and remote and fire then pcall(fire,remote.OnClientEvent,{Character=character,Sound='PowerSpike',Effect=effect}) end
        end
        local function intercept(payload)
            if type(payload)~='table' or payload.Move~='Spike' then return false end
            local effect=state.tsh and 'SpecialChargeSpikeVFX' or state.hidari and 'HidariSpikeVFX'
            if effect then runtime.task.defer(spikeEffect,effect) end
            return false
        end
        local function updateSpike()
            if state.tsh or state.hidari then
                if not removeHook then
                    local remote=context.knit.remote('BallService','RF','Interact')
                    if not remote then ui.notify('Spike animation: remote not found',nil,'animations');return end
                    removeHook=context.hooks.add(remote,'InvokeServer',intercept)
                    if not removeHook then ui.notify('Spike animation: hooks are not available on this executor',nil,'animations') end
                end
            elseif removeHook then removeHook();removeHook=nil end
        end
        local function asset(name)
            local found=cache[name]
            if found and found.Parent then return found end
            local assets=storage:FindFirstChild('Assets')
            local effects=assets and assets:FindFirstChild('Effects')
            found=effects and effects:FindFirstChild(name)
            cache[name]=found;return found
        end
        local function jump()
            local character=player.Character
            if not character or not character.PrimaryPart then return end
            local now=runtime.os.clock()
            if now-lastJump<.35 then return end
            lastJump=now
            local white=state.kwhite
            local module=asset(white and 'KazanaWhite' or 'KazanaBlue')
            if module then pcall(function()
                runtime.require(module)(character)
                runtime.require(storage.Tools.Sound).fromName(white and 'Kazana_White' or 'Kazana_Blue')({})
            end) end
        end
        local function updateJump()
            if state.kblue or state.kwhite then
                if not jumpConnection then jumpConnection=input.JumpRequest:Connect(jump) end
            elseif jumpConnection then jumpConnection:Disconnect();jumpConnection=nil end
        end
        local function dash()
            if not state.akari then return end
            local now=runtime.os.clock()
            if now-lastDash<.1 then return end
            lastDash=now
            local camera=workspace.CurrentCamera
            if not camera then return end
            local look=camera.CFrame.LookVector
            local direction=runtime.Vector3.new(look.X,0,look.Z)
            if direction.Magnitude<.01 then return end
            direction=direction.Unit
            pcall(function() runtime.require(storage.Content.Effect):Play('KuraiDashFX')({Player=player,Direction=direction}) end)
        end
        context.maid:Give(function()
            if removeHook then removeHook() end
            if jumpConnection then jumpConnection:Disconnect() end
        end)
        local group=ui.group('Visuals','Animations','Right')
        group:AddToggle('tshanimation',{text='TSH Animation',tip='PowerSpike + SpecialChargeSpikeVFX on spike',callback=function(value) state.tsh=value;updateSpike() end})
        group:AddToggle('hidarianimation',{text='Hidari Animation',tip='PowerSpike + HidariSpikeVFX on spike (TSH wins if both are on)',callback=function(value) state.hidari=value;updateSpike() end})
        group:AddToggle('kazanabluejump',{text='Kazana Blue Jump',tip='Plays KazanaBlue on jump',callback=function(value) state.kblue=value;updateJump() end})
        group:AddToggle('kazanawhitejump',{text='Kazana White Jump',tip='Plays KazanaWhite on jump (wins if both are on)',callback=function(value) state.kwhite=value;updateJump() end})
        group:AddToggle('akarianimation',{text='Akari Dash Animation',tip='Press the key to play the Akari dash effect. Visual only, you do not move',callback=function(value) state.akari=value end})
        group:AddKeybind('akarianimationbind',{text='Dash animation key',default='H',callback=dash})
    end
end

end

-- Module: features/attributes
modules["features/attributes"]=function(__bundleRequire)
-- Attributes are a reversible feature; saved values are separate from its enable switch.
return function(runtime)
    return function(context)
        local ui,player=context.ui,context.LP
        local enabled=false
        local changed,original,desired={},{},{}
        local entries={{'divespeed','Dive Speed','0.95','Multiplier_DiveSpeed'},
            {'jumppower','Jump Power','1.1','Multiplier_JumpPower'},{'speed','Speed','0.85','Multiplier_Speed'}}
        local function restore(name)
            if changed[name] then player:SetAttribute(name,original[name]);changed[name]=nil;original[name]=nil end
        end
        local function apply(name,text)
            local number=tonumber(text)
            if not enabled or not number or number~=number or math.abs(number)==math.huge then restore(name);return end
            if not changed[name] then changed[name]=true;original[name]=player:GetAttribute(name) end
            player:SetAttribute(name,number)
        end
        local function setEnabled(value)
            enabled=value==true and not context.unloaded
            for _,entry in ipairs(entries) do apply(entry[4],desired[entry[4]]) end
        end
        local group=ui.group('Character','Attributes','Left')
        group:AddToggle('attributesenable',{text='Attributes',tip='Enable the edited multipliers; disabling restores the original values',default=false,callback=setEnabled})
        for _,entry in ipairs(entries) do
            group:AddInput(entry[1],{text=entry[2],default='',placeholder=entry[3],callback=function(value)
                desired[entry[4]]=value;apply(entry[4],value)
            end})
        end
        context.maid:Give(function() setEnabled(false) end)
    end
end

end

-- Module: features/autocorner
modules["features/autocorner"]=function(__bundleRequire)
-- V90: both modes share target placement; Back retains its existing trajectory and native tilt.
local createTrajectory=__bundleRequire("features/corner_trajectory")
local createSharp=__bundleRequire("features/sharp_cut")
local createMarkers=__bundleRequire("features/sharp_markers")
local createPose=__bundleRequire("features/sharp_pose")
local createBody=__bundleRequire("features/corner_body_align")
return function(runtime)
    local vector=runtime.Vector3.new
    local trajectory=createTrajectory(runtime)
    local sharp=createSharp(runtime)
    local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
    local function valid(v) return runtime.typeof(v)=='Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z) end
    local function dot(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
    return function(context)
        local player,ui=context.LP,context.ui
        local world,storage=context.S.Workspace,context.S.ReplicatedStorage
        local enabled,removeHook,render=false,nil,nil
        local mode,depth,margin,cone,partialAssist,showTargets='Sharp cut',10,2,25,60,false
        local markers=createMarkers(runtime)(context)
        local pose=createPose(runtime)(context)
        local body=createBody(runtime)(context)
        local alignOnJump=true
        local prepared,prepare,sharpPlan
        local startBody
        local cache=setmetatable({},{__mode='k'})
        local stats={enabled=false,mode=mode,attempts=0,aimed=0,skipped=0,errors=0,last='Sharp Cut ready'}
        context.autoCornerStats=stats
        local status,lastStatus
        local sharpFirst
        local frameElapsed=0
        local snapshot,physics,state,gameConfig,ballClass
        local step=1/60
        local pendingShot
        local learnedSpeeds={}
        -- Bootstrap only: the full server spike-to-velocity formula is absent from the dumps.
        -- A verified outgoing local spike replaces this estimate for its charge/style key.
        local bootstrapSpeed=100

        local function load(module)
            if not module then return nil end
            local ok,result=pcall(runtime.require,module)
            return ok and type(result)=='table' and result or nil
        end
        local function dependencies()
            if physics==nil then physics=load(storage.Common and storage.Common.Physics) or false end
            if state==nil then state=load(storage.Common and storage.Common.State) or false end
            if gameConfig==nil then gameConfig=load(storage.Configuration and storage.Configuration.Game) or false end
            if ballClass==nil then
                local first=context.S.ReplicatedFirst
                local controllers=first and first:FindFirstChild('Controllers')
                local controller=controllers and controllers:FindFirstChild('BallController')
                ballClass=load(controller and controller:FindFirstChild('Ball')) or false
            end
        end
        local function modifier(name,default)
            if state and state.Id and state.Id.Modifier and type(state.get)=='function' then
                local ok,value=pcall(state.get,storage,state.Id.Modifier,name,default)
                if ok and finite(value) then return value end
            end
            local value=storage:GetAttribute('Modifier_'..name)
            return finite(value) and value or default
        end
        local function geometry()
            local lines=physics and type(physics._getCourtlines)=='function' and physics._getCourtlines()
            local map=world:FindFirstChild('Map')
            local court=map and map:FindFirstChild('Court')
            if lines and lines:IsA('BasePart') then
                return lines.Position,lines.Size*.5,court and court.Position.Y+court.Size.Y*.5 or lines.Position.Y+lines.Size.Y*.5,map
            end
            if court and court:IsA('BasePart') then
                return court.Position,court.Size*.5-vector(1,0,1),court.Position.Y+court.Size.Y*.5,map
            end
        end
        local function nativeBall(model,controller)
            local all=ballClass and ballClass.All
            if type(all)=='table' then
                local id=model:GetAttribute('Id') or tonumber(model.Name:match('(%d+)$'))
                local candidate=id and all[id]
                if candidate and candidate.Ball==model then return candidate end
            end
            local active=controller and (controller.ActiveBalls or controller.Balls)
            if type(active)=='table' then
                for _,candidate in pairs(active) do
                    if type(candidate)=='table' and (candidate.Ball==model or candidate.Model==model or candidate.Instance==model) then return candidate end
                end
            end
        end
        local function calibrate(data)
            local shot=pendingShot
            if not shot then return end
            if runtime.os.clock()-shot.clock>1.5 then pendingShot=nil;return end
            if not finite(data.lastHit) or finite(shot.lastHit) and data.lastHit<=shot.lastHit
                or data.lastHitter~=player.Name or data.lastType~='Spike' then return end
            for _,ball in ipairs(data.balls) do
                if ball.model==shot.model and ball.native and valid(ball.native.Velocity) then
                    local velocity=ball.native.Velocity
                    local elapsed=finite(data.serverTime) and finite(data.lastHit) and math.clamp(data.serverTime-data.lastHit,0,.5) or 0
                    local multiplier=finite(ball.native.GravityMultiplier) and ball.native.GravityMultiplier>0 and ball.native.GravityMultiplier or 1
                    local launch=velocity+vector(0,data.gravity*multiplier*elapsed,0)
                    local horizontal=vector(launch.X,0,launch.Z)
                    if horizontal.Magnitude>1 and dot(horizontal.Unit,shot.flat)>.85 and launch.Magnitude>=20 and launch.Magnitude<=400 then
                        local prior=learnedSpeeds[shot.key]
                        learnedSpeeds[shot.key]={speed=prior and prior.speed*.35+launch.Magnitude*.65 or launch.Magnitude,gravityMultiplier=multiplier}
                    end
                    pendingShot=nil;return
                end
            end
        end
        local function targetPoints(data,locked)
            local sign=data.index==1 and 1 or data.index==2 and -1 or data.root.Position.Z<data.netZ and 1 or -1
            return sharp.targets({center=data.center,half=data.half,floor=data.floor,radius=data.radius,netZ=data.netZ,net=data.net,sign=sign,
                depth=locked and locked.depth or depth,margin=locked and locked.margin or margin}),sign
        end
        local function backTarget(origin,look,targets)
            if not targets then return end
            local left=vector(targets[1].position.X-origin.X,0,targets[1].position.Z-origin.Z)
            local right=vector(targets[2].position.X-origin.X,0,targets[2].position.Z-origin.Z)
            if left.Magnitude<.001 or right.Magnitude<.001 then return end
            local side
            if math.abs(look.X)>.0001 then side=look.X>0 and 1 or -1
            else side=dot(left.Unit,look)>dot(right.Unit,look)and -1 or 1 end
            return targets[side>0 and 2 or 1]
        end
        local function collect(delta)
            dependencies()
            if finite(delta) and delta>0 then
                local scale=storage:GetAttribute('GlobalTimeScale')
                step=math.clamp(delta*(finite(scale) and scale>0 and scale or 1),1/240,1/15)
            end
            local character=player.Character
            local root=character and (character.PrimaryPart or character:FindFirstChild('HumanoidRootPart'))
            local center,half,floor,map=geometry()
            if not root or not center then snapshot=nil;prepared=nil;stats.last='Court or character unavailable';markers.Hide();return end
            local serving=player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true
            local controller=context.knit.controller('GameController')
            local cell=controller and (controller.IsServing or controller.States and controller.States.IsServing)
            if type(cell)=='function' then local ok,value=pcall(cell);serving=serving or ok and value==true end
            local cfg=gameConfig and gameConfig.Physics or {}
            local gravity=modifier('BallGravity',finite(cfg.Gravity) and cfg.Gravity or 17)
            local radius=(finite(cfg.Radius) and cfg.Radius or 1.2835)*modifier('BallSizeMultiplier',1)
            local collision=map and map:FindFirstChild('BallCollideOnly')
            local net=collision and collision:FindFirstChild('Net')
            local balls={};local ballController=context.knit.controller('BallController')
            for _,model in ipairs(world:GetChildren()) do
                if model:IsA('Model') and model.Name:match('^CLIENT_BALL_%d+$') then
                    local part=model.PrimaryPart
                    if not part then for _,child in ipairs(model:GetChildren()) do if child:IsA('BasePart') and child.Name~='HITBOX.BALL' then part=child;break end end end
                    if part then balls[#balls+1]={model=model,part=part,id=model:GetAttribute('ServerId'),native=nativeBall(model,ballController)} end
                end
            end
            local serverTime
            if type(world.GetServerTimeNow)=='function' then local ok,value=pcall(world.GetServerTimeNow,world);serverTime=ok and value or nil end
            local data={root=root,center=center,half=half,floor=floor,radius=radius,gravity=gravity,step=step,balls=balls,clock=runtime.os.clock(),
                net=net and {x=net.Position.X,z=net.Position.Z,halfWidth=net.Size.X*.5+radius,halfDepth=net.Size.Z*.5+radius,top=net.Position.Y+net.Size.Y*.5+radius+.01} or nil,
                netZ=net and net.Position.Z or center.Z,index=player.Team and player.Team:GetAttribute('Index'),serving=serving,
                style=tostring(player:GetAttribute('Game_Style')or player:GetAttribute('Gameplay_Style')or ''),spikePower=player:GetAttribute('Multiplier_SpikePower'),serverTime=serverTime,
                lastHit=storage:GetAttribute('LastHitTimestamp'),lastHitter=storage:GetAttribute('LastHitter'),lastType=storage:GetAttribute('LastHitType')}
            snapshot=data;calibrate(data)
            pose.Step()
            if prepare then prepare()end
            stats.nativeTiltReady=pose.Ready();stats.nativeInputFrames=pose.applied;stats.nativeInputErrors=pose.errors;stats.nativeTiltActive=pose.Active()
            stats.alignOnJump=alignOnJump;stats.bodyAligned=body.applied;stats.bodyErrors=body.errors;stats.bodyStatus=body.reason
            if showTargets then
                local selection=alignOnJump and body.Selection()
                local target=selection and selection.target
                local targets,sign=targetPoints(data,target)
                local camera=world.CurrentCamera;local selected
                if camera then
                    if mode=='Sharp cut'then selected=sharp.select(camera.CFrame.Position,camera.CFrame.LookVector,targets,sign,cone,target and target.lane)
                    elseif not alignOnJump or camera.CFrame.LookVector.Z*sign>.025 then
                        if target then selected=target else selected=backTarget(root.Position,camera.CFrame.LookVector,targets)end
                    end
                end
                local sent=mode=='Sharp cut'and selected and stats.sentLane==selected.lane and stats.lastShotClock and runtime.os.clock()-stats.lastShotClock<1.5
                pcall(markers.Show,targets,selected and selected.lane,sent,mode=='Sharp cut'and 'Sharp'or 'Back')
            else markers.Hide()end
        end
        local function sample(delta)
            if mode=='Sharp cut'and finite(delta)and delta>0 then
                frameElapsed+=delta
                if frameElapsed<1/30 then return end
                frameElapsed=0
            end
            local ok,message=pcall(collect,delta)
            if not ok then snapshot=nil;prepared=nil;stats.last='Sharp data unavailable';stats.lastError=tostring(message);pcall(markers.Hide)end
            local message=stats.last
            if mode=='Sharp cut'and stats.lastShotClock and stats.preview and stats.preview~=message then message..='\n'..stats.preview end
            if status and message~=lastStatus then
                local shown=pcall(status.Set,status,message)
                if shown then lastStatus=message end
            end
        end
        local function plan(payload)
            local data=snapshot
            if not data or data.serving or not data.root.Parent then return nil end
            local ball,distance=nil,math.huge
            for _,candidate in ipairs(data.balls) do
                if candidate.part.Parent and (payload.BallId==nil or candidate.id==payload.BallId) then
                    local d=(candidate.part.Position-data.root.Position).Magnitude
                    if d<distance then ball,distance=candidate,d end
                end
            end
            if not ball then return nil end
            local origin=ball.part.Position
            if not valid(origin) then return nil end
            local camera=world.CurrentCamera
            local look=camera and camera.CFrame.LookVector or data.root.CFrame.LookVector
            if not valid(look) then return nil end
            local sign=data.index==1 and 1 or data.index==2 and -1 or data.root.Position.Z<data.netZ and 1 or -1
            local selection=alignOnJump and body.Selection()
            if alignOnJump then
                if not selection or selection.root~=data.root or selection.target.mode~=mode or look.Z*sign<=.025 then return nil end
            end
            local targets=targetPoints(data,selection and selection.target)
            local selected=backTarget(origin,look,targets)
            if not selected then return nil end
            local target=selection and selection.target.position or selected.position
            local charge=finite(payload.Power) and payload.Power or finite(payload.Charge) and payload.Charge or 1
            local special=finite(payload.SpecialCharge) and payload.SpecialCharge or 0
            local key=string.format('%s:%.0f:%.0f',data.style,charge*20,special*10)
            local learned=learnedSpeeds[key]
            local speed=learned and learned.speed or bootstrapSpeed
            local gravity=data.gravity
            local native=ball.native
            if native then
                -- Curved/homing shots have a different model: preserve their native packet.
                if native.Target or valid(native.Acceleration) and native.Acceleration.Magnitude>.001 or valid(native.Jerk) and native.Jerk.Magnitude>.001 then return nil end
                if finite(native.GravityMultiplier) and native.GravityMultiplier>0 then gravity*=native.GravityMultiplier end
            end
            if learned then gravity=data.gravity*learned.gravityMultiplier end
            local result=trajectory.solve(origin,target,speed,gravity,data.step,data.net)
            if not result then return nil end
            result.key=key;result.ball=ball;result.lastHit=data.lastHit
            return result
        end
        local function apply(payload)
            local result=plan(payload)
            if not result then return end
            payload.LookVector=result.direction;payload.Direction=result.direction
            pendingShot={clock=runtime.os.clock(),model=result.ball.model,key=result.key,lastHit=result.lastHit,
                flat=vector(result.direction.X,0,result.direction.Z).Unit}
        end
        sharpPlan=function(payload,preview)
            local data=snapshot
            if not data or data.serving or not data.root.Parent or runtime.os.clock()-data.clock>.2 then return nil,'Court snapshot unavailable'end
            if not preview and(payload.BallId==nil or payload.Key==nil)then return nil,'Waiting for a native Spike contact'end
            if not pose.Ready()or not preview and not pose.Active()then return nil,pose.reason end
            local camera=world.CurrentCamera
            if not camera then return nil,'Camera unavailable'end
            local selection=alignOnJump and body.Selection()
            if alignOnJump and(not selection or selection.root~=data.root or selection.target.mode~=mode)then return nil,body.reason end
            local locked=selection and selection.target
            local ball,distance=nil,math.huge
            for _,candidate in ipairs(data.balls)do
                if candidate.part.Parent and(preview and payload.BallId==nil or tostring(candidate.id)==tostring(payload.BallId))then
                    local d=(candidate.part.Position-data.root.Position).Magnitude
                    if d<distance then ball=candidate;distance=d end
                end
            end
            if not ball then return nil,'Contact ball unavailable'end
            local native=ball.native
            if native and(native.Target or valid(native.Acceleration)and native.Acceleration.Magnitude>.001
                or valid(native.Jerk)and native.Jerk.Magnitude>.001)then return nil,'Native special trajectory'end
            local pivot=data.root.CFrame*(data.root.PivotOffset or runtime.CFrame.identity)
            if not valid(pivot.UpVector)or pivot.UpVector.Y<.95 then return nil,'Unsupported character orientation'end
            local origin=ball.part.Position
            if not valid(origin)then return nil,'Contact position unavailable'end
            local relative=origin-pivot.Position
            local contact=vector(dot(relative,pivot.RightVector),dot(relative,pivot.UpVector),-dot(relative,pivot.LookVector))
            local sign=data.index==1 and 1 or data.index==2 and -1 or pivot.Position.Z<data.netZ and 1 or -1
            if payload.ClientCanRunSpecial==false and finite(payload.SpecialCharge)and payload.SpecialCharge>.03 then return nil,'TSH special not active'end
            return sharp.solve({origin=origin,contact=contact,center=data.center,half=data.half,floor=data.floor,radius=data.radius,
                netZ=data.netZ,net=data.net,sign=sign,depth=locked and locked.depth or depth,margin=locked and locked.margin or margin,cone=cone,partialAssist=partialAssist,
                lockedLane=locked and locked.lane,maxError=alignOnJump and .25 or .6,
                cameraPosition=camera.CFrame.Position,cameraLook=camera.CFrame.LookVector,bodyLook=pivot.LookVector,
                tilt=payload.TiltDirection,style=data.style,spikePower=data.spikePower,gravity=data.gravity,step=data.step,
                normalCharge=payload.Charge,charge=payload.SpecialCharge,fixedTilt=not preview})
        end
        prepare=function()
            prepared=nil
            if not enabled or mode~='Sharp cut'then return end
            local preview,reason=pose.Preview()
            local result
            if preview then result,reason=sharpPlan(preview,true)end
            if result then
                result.root=snapshot.root;result.expires=runtime.os.clock()+.12;prepared=result
            end
            if result then stats.preview=string.format('Ready %s | %s | partial %.1f deg',result.lane,result.tiltName,result.partialDelta)
            else stats.preview=reason or 'Jump and aim at a sharp target'end
            if not stats.lastShotClock then stats.last=stats.preview end
        end
        local function startPose()
            pose.Start(function()
                if prepared and snapshot and prepared.root==snapshot.root and runtime.os.clock()<=prepared.expires
                    and(not alignOnJump or body.Selection())then
                    local look=prepared.root.CFrame.LookVector
                    if dot(look,prepared.modelBodyLook)>.9999 then return prepared.tilt end
                end
            end)
        end
        startBody=function()
            body.Stop()
            if not enabled or not alignOnJump then return end
            body.Start(function()
                collect(0)
                local data=snapshot;local camera=world.CurrentCamera
                if not data or data.serving or not data.root.Parent or runtime.os.clock()-data.clock>.2 or not camera then return end
                local sign=data.index==1 and 1 or data.index==2 and -1 or data.root.Position.Z<data.netZ and 1 or -1
                local target
                if mode=='Sharp cut'then
                    if not sharp.supports(data.style)then return end
                    local targets=sharp.targets({center=data.center,half=data.half,floor=data.floor,radius=data.radius,netZ=data.netZ,net=data.net,sign=sign,depth=depth,margin=margin})
                    target=sharp.select(camera.CFrame.Position,camera.CFrame.LookVector,targets,sign,cone)
                else
                    local look=camera.CFrame.LookVector
                    if not valid(look)or look.Z*sign<=.025 then return end
                    local targets=targetPoints(data)
                    target=targets and targets[look.X>=0 and 2 or 1]
                end
                if not target then return end
                return {position=target.position,lane=target.lane,mode=mode,depth=depth,margin=margin}
            end,function()
                prepared=nil;table.clear(cache);pose.Rebase()
                collect(0)
            end)
        end
        local function signature(payload)
            local data=snapshot;local camera=world.CurrentCamera;local origin
            if data then for _,candidate in ipairs(data.balls)do
                if tostring(candidate.id)==tostring(payload.BallId)then origin=candidate.part.Parent and candidate.part.Position;break end
            end end
            return {snapshot=data,root=data and data.root.CFrame,camera=camera and camera.CFrame,origin=origin,tilt=payload.TiltDirection,
                charge=payload.Charge,special=payload.SpecialCharge,canSpecial=payload.ClientCanRunSpecial,selection=body.Selection()}
        end
        local function sameSignature(a,b)
            if not a then return false end
            for key,value in pairs(b)do if a[key]~=value then return false end end
            for key,value in pairs(a)do if b[key]~=value then return false end end
            return true
        end
        local function intercept(payload)
            if not enabled or type(payload)~='table' or payload.Move~='Spike' then return false end
            if mode~='Sharp cut'then pcall(apply,payload);return false end
            local originalLook,originalDirection,originalTilt=payload.LookVector,payload.Direction,payload.TiltDirection
            local applied=false
            local ok=pcall(function()
                local entry=cache[payload]
                local now=runtime.os.clock()
                local current=signature(payload)
                if not entry or now-entry.clock>.05 or entry.key~=payload.Key or entry.ball~=payload.BallId or not sameSignature(entry.signature,current)then
                    stats.attempts+=1
                    local result,reason=sharpPlan(payload)
                    entry={result=result or false,clock=now,key=payload.Key,ball=payload.BallId,signature=current};cache[payload]=entry
                    if not result then stats.skipped+=1;stats.sentLane=nil;stats.lastShotClock=now;stats.last=reason or 'Native spike'end
                end
                if entry.result and snapshot and snapshot.root.Parent and not snapshot.serving then
                    local result=entry.result
                    payload.LookVector=result.direction;payload.Direction=result.direction;applied=true
                    if not entry.applied then
                        entry.applied=true;stats.aimed+=1;stats.lane=result.lane;stats.partialDelta=result.partialDelta;stats.tiltName=result.tiltName;stats.bodyTiltZ=result.tiltZ;stats.predictedError=result.error
                        stats.contactX=result.modelContact.X;stats.contactY=result.modelContact.Y;stats.contactZ=result.modelContact.Z
                        stats.bodyAimDegrees=result.bodyAimDegrees;stats.predictedX=result.position.X;stats.predictedZ=result.position.Z
                        stats.sentLane=result.lane;stats.lastShotClock=now
                        stats.last=string.format('Applied %s | native tilt retained',result.lane)
                    end
                end
            end)
            if not ok then
                pcall(function()payload.LookVector=originalLook;payload.Direction=originalDirection;payload.TiltDirection=originalTilt end)
                stats.errors+=1;stats.sentLane=nil;stats.lastShotClock=runtime.os.clock();stats.last='Native spike: sharp calculation unavailable'
            end
            return false,applied
        end
        sharpFirst=function(payload)intercept(payload);return enabled and mode=='Sharp cut'and type(payload)=='table'and payload.Move=='Spike'end
        local function setEnabled(value)
            value=value==true
            if value==enabled then return end
            if not value then
                enabled=false;prepared=nil;body.Stop();pose.Stop();snapshot=nil;pendingShot=nil;stats.enabled=false;table.clear(cache);markers.Hide()
                if render then render:Disconnect();render=nil end
                if removeHook then removeHook();removeHook=nil end
                if context.autoCornerAim==intercept then context.autoCornerAim=nil end
                if context.autoSharpAim==sharpFirst then context.autoSharpAim=nil end
                return
            end
            local remote=context.knit.remote('BallService','RF','Interact')
            if remote then removeHook=context.hooks.add(remote,'InvokeServer',intercept) end
            if not removeHook then
                ui.notify('Auto Corner: Interact hook is unavailable',nil,'spikesettings')
                local toggle=ui.toggles.autocorner;if toggle then toggle:SetValue(false,true) end
                return
            end
            enabled=true;stats.enabled=true;frameElapsed=0;if mode=='Sharp cut'then startPose()end;sample();startBody();render=world and context.S.RunService.RenderStepped:Connect(sample)
            context.autoCornerAim=intercept
            context.autoSharpAim=mode=='Sharp cut'and sharpFirst or nil
        end
        for _,name in {'Context_IsServing','Context_IsHitting'} do context.maid:Give(player:GetAttributeChangedSignal(name):Connect(function() if enabled then sample() end end)) end
        context.maid:Give(function() setEnabled(false) end)
        local group=context.spikeGroup or ui.group('Main','Auto Corner','Right')
        group:AddToggle('autocorner',{text='Auto Corner',tip='Sharp coordinates the grounded jump heading, native tilt and partial; camera stays free',callback=setEnabled})
        group:AddToggle('autocorneralign',{text='Align body on jump',tip='Choose a corner before jumping. Turns once before launch and holds the heading in flight; Redirection keeps priority.',default=true,callback=function(value)
            alignOnJump=value==true;prepared=nil;table.clear(cache);pose.Rebase();startBody();if enabled then sample()end
        end})
        local targetOption
        targetOption=group:AddDropdown('autocornerreach',{text='Corner target',values={'Sharp cut','Back corners'},default='Sharp cut',callback=function(value)
            -- Migrate old All/Nearest profiles without changing their saved option ID.
            if value~='Back corners'and value~='Sharp cut'then value='Back corners';if targetOption then targetOption:SetValue(value,true)end end
            mode=value;stats.mode=value;stats.last=value=='Sharp cut'and 'Sharp Cut ready'or 'Back corners active';table.clear(cache);pendingShot=nil;prepared=nil;frameElapsed=0
            if enabled and mode=='Sharp cut'then pose.Stop();startPose()else pose.Stop()end
            startBody()
            context.autoSharpAim=enabled and mode=='Sharp cut'and sharpFirst or nil
            if enabled then sample()end
        end})
        status=group:AddLabel('Sharp Cut ready',{id='autocornerstatus',compact=true})
        local function setting(name,value,lo,hi)
            if not finite(value)then return end
            value=math.clamp(value,lo,hi)
            if name=='depth'then depth=value elseif name=='margin'then margin=value elseif name=='cone'then cone=value else partialAssist=value end
            table.clear(cache);if enabled then sample()end
        end
        group:AddSlider('autocornersharpdepth',{text='Target depth',tip='Both modes: studs beyond the net; targets stay before the first attack line',default=10,min=3,max=12,step=.5,callback=function(value)setting('depth',value,3,12)end})
        group:AddSlider('autocornersharpmargin',{text='Line margin',tip='Both modes: inset from the sidelines; ball size is also respected',default=2,min=1,max=6,step=.5,callback=function(value)setting('margin',value,1,6)end})
        group:AddSlider('autocornersharpcone',{text='Aim cone',tip='Sharp mode: maximum horizontal camera correction toward a target, in degrees',default=25,min=5,max=35,step=1,callback=function(value)setting('cone',value,5,35)end})
        group:AddSlider('autocornerpartial',{text='Partial assist',tip='Sharp mode: maximum partial adjustment around automatic A/D/S+A/S+D tilt; keeps your camera free',default=60,min=0,max=90,step=1,callback=function(value)setting('partial',value,0,90)end})
        group:AddToggle('autocornersharptargets',{text='Show targets',tip='Shared target positions for Sharp and Back; two local, non-collidable guides',default=false,callback=function(value)showTargets=value==true;if enabled then sample()else markers.Hide()end end})
        group:AddKeybind('autocornerbind',{text='Auto Corner bind',default='C',callback=function()
            local toggle=ui.toggles.autocorner;if toggle then toggle:SetValue(not toggle.Value) end
        end})
    end
end

end

-- Module: features/autoreceive
modules["features/autoreceive"]=function(__bundleRequire)
-- Configurable legacy range trigger or hitbox prediction; actual contacts stay native.
local createNative=__bundleRequire("features/receive_native")
local createPerformance=__bundleRequire("core/performance")
local createRange=__bundleRequire("features/receive_range")
return function(runtime)
    return function(context)
        local services,ui,player=context.S,context.ui,context.LP
        local storage,run,collection=services.ReplicatedStorage,services.RunService,services.CollectionService
        local native=createNative(runtime)(context)
        local performance=createPerformance(runtime)
        local ranges=createRange(runtime)
        local trigger,lastRangeFire='Range',nil
        local enabled,stepping,warned,generation=false,false,false,0
        local entries,hits={},{};local serial=0;local hitConnection
        local tracked,balls,seen={},{},{};local tagSignals=false
        local metrics={steps=0,cpu_total=0,cpu_max=0,own_touch_ack=0}
        local power=1;local active
        local maid=context.Maid.new()
        ui.registerNotify('autoreceive','Auto Receive')
        local function notify(message) ui.notify(message,5,'autoreceive') end
        local function grounded(character)
            local hum=character and character:FindFirstChildOfClass('Humanoid')
            if not hum or hum.Health<=0 or hum.Jump then return false end
            local state=hum:GetState()
            return hum.FloorMaterial~=runtime.Enum.Material.Air
                and state~=runtime.Enum.HumanoidStateType.Jumping and state~=runtime.Enum.HumanoidStateType.Freefall
        end
        local function collect()
            table.clear(balls);table.clear(seen)
            -- The native controller tags a ball before parenting/naming it. Sampling its
            -- live collection also catches spawns renamed after Workspace.ChildAdded.
            if not tagSignals then
                table.clear(tracked);for _,ball in ipairs(collection:GetTagged('Ball')) do tracked[ball]=true end
            end
            for ball in pairs(tracked) do
                if ball:IsA('Model') and ball.Parent and ball.Name:match('^CLIENT_BALL_%d+$') then
                    balls[#balls+1]=ball;seen[ball]=true
                    if not entries[ball] then entries[ball]={handled=false,id=ball:GetAttribute('ServerId'),revision=0} end
                end
            end
            for ball,entry in pairs(entries) do
                if not seen[ball] then
                    if entry.id~=nil then hits[entry.id]=nil end
                    native.releaseBall(ball)
                    ranges.invalidate(ball)
                    entries[ball]=nil
                end
            end
            return balls
        end
        local function hit(ball,count)
            local id=ball:GetAttribute('ServerId');local event=id~=nil and hits[id] or nil
            -- LastHitTeam is the game's authoritative rally field. It is global,
            -- so only apply it directly when exactly one native ball is present.
            if count==1 then
                local team=storage:GetAttribute('LastHitTeam')
                local hitter=storage:GetAttribute('LastHitter')
                local timestamp=storage:GetAttribute('LastHitTimestamp')
                -- A per-ball server touch can arrive before the replicated global
                -- attributes. Trust that identified touch only while the observed
                -- global timestamp is still unchanged; a newer rally invalidates it.
                if event and event.pending and type(event.team)=='string' and event.team~='' and event.hitter
                    and timestamp==event.observedStamp and (team~=event.team or hitter~=event.hitter) then
                    return event.team,event.serial,event.hitter
                end
                if type(team)=='string' and team~='' then
                    local actor=type(hitter)=='string' and services.Players:FindFirstChild(hitter) or nil
                    -- Attribute replication is not atomic. Wait if the hitter and team
                    -- describe different teams instead of acting on a stale enemy flag.
                    if actor and actor.Team and actor.Team.Name~=team then return nil end
                    if event and event.pending then
                        if team==event.team and hitter==event.hitter then event.pending=false
                        elseif event.team==player.Team.Name then return event.team,event.serial,event.hitter end
                    end
                    if event and timestamp==event.observedStamp and hitter~=event.hitter then
                        return event.team,event.serial,event.hitter
                    end
                    return team,timestamp,hitter
                end
                local serving=storage:GetAttribute('ServedByTeam')
                if type(serving)=='string' and serving~='' then
                    return serving,timestamp,storage:GetAttribute('ServedByPlayer')
                end
                if event then return event.team,event.serial,event.hitter end
                return nil
            end
            -- Multiple balls must be associated with the actual BallTouched ServerId;
            -- never copy another ball's global team attribute onto them.
            if event then return event.team,event.serial,event.hitter end
            return nil
        end
        local function refresh(ball,count)
            local entry=entries[ball];if not entry then return nil end
            local lastTeam,stamp,lastHitter=hit(ball,count)
            local id=ball:GetAttribute('ServerId');local event=id~=nil and hits[id] or nil
            local eventSerial=event and event.serial
            local changed=entry.id~=id or entry.team~=lastTeam or entry.stamp~=stamp or entry.hitter~=lastHitter
            local newEvent=entry.eventSerial~=eventSerial
            local acknowledgment=not newEvent and entry.awaitingStamp and event
                and lastTeam==event.team and lastHitter==event.hitter
            if newEvent then entry.eventSerial=eventSerial;entry.awaitingStamp=event~=nil end
            if acknowledgment and stamp~=event.serial and stamp~=event.observedStamp then entry.awaitingStamp=false end
            if changed or newEvent then
                entry.id=id;entry.team=lastTeam;entry.stamp=stamp;entry.hitter=lastHitter
                if not acknowledgment then
                    entry.handled=false;entry.revision+=1;native.invalidate(ball);ranges.invalidate(ball)
                end
            end
            return entry
        end
        local function touched(hitter,ballId)
            if ballId==nil then return end
            serial+=1
            local team,name
            local ok=pcall(function()
                if hitter and hitter:IsA('Player') then team=hitter.Team;name=hitter.Name end
            end)
            hits[ballId]={team=ok and team and team.Name or nil,hitter=name,serial=serial,observedStamp=storage:GetAttribute('LastHitTimestamp'),pending=true}
            for ball,entry in pairs(entries) do
                if entry.id==ballId then
                    native.invalidate(ball)
                    ranges.invalidate(ball)
                    if name==player.Name then
                        entry.handled=true
                        if active and active.ball==ball then active.confirmed=true;metrics.own_touch_ack+=1 end
                    end
                end
            end
        end
        local function bindHits()
            if hitConnection and hitConnection.Connected then return end
            local remote=context.knit.remote('BallService','RE','BallTouched')
            if remote and remote.Parent and remote.OnClientEvent then
                hitConnection=remote.OnClientEvent:Connect(touched);maid:Give(hitConnection)
            end
        end
        local function cancelActive()
            if active then native.cancel(active);active=nil end
        end
        local function stopEmotes(ticket)
            if not ticket.accepted or ticket.emotesStopped then return end
            ticket.emotesStopped=true
            local fire=context.env.firesignal
            local emotes=context.knit.remote('AnimationService','RE','StopAllEmotes')
            if type(fire)=='function' and emotes and emotes.Parent then pcall(fire,emotes.OnClientEvent) end
        end
        local function frame(delta)
            local cycle=generation;bindHits()
            local character,team=player.Character,player.Team
            if not team or not grounded(character) or storage:GetAttribute('IsBallInPlay')==false then cancelActive();return end
            local balls=collect();if #balls==0 then cancelActive();return end
            if not enabled or cycle~=generation then return end
            for _,ball in ipairs(balls) do refresh(ball,#balls) end
            -- An owned action already samples its native hitbox. Do not run a
            -- second full candidate/trajectory pass while that action is pending.
            if active then
                stopEmotes(active)
                local entry=entries[active.ball]
                native.poll(active)
                if active.context and active.context.IsHit and not active.observedHit then
                    active.observedHit=true
                    if entry and entry.revision==active.revision then entry.handled=true end
                end
                if not entry or entry.team==team.Name or entry.hitter==player.Name then native.cancel(active) end
                if active.done then
                    if active.error and not warned then warned=true;notify('Auto Receive: '..active.error) end
                    active=nil
                else return end
            end
            if not native.ready(character) or not enabled or cycle~=generation then return end
            local opponent=false
            for _,ball in ipairs(balls) do local entry=entries[ball];if entry.team and entry.team~=team.Name and entry.hitter~=player.Name then opponent=true;break end end
            if not opponent then return end
            local target,preparation,canPrepare
            if trigger=='Range'then
                local candidates,inside,rearm=ranges.candidates(character,balls)
                for _,ball in ipairs(balls)do
                    if not inside[ball]or rearm[ball]then entries[ball].handled=false end
                end
                local now=runtime.os.clock()
                if lastRangeFire and now-lastRangeFire<.35 then return end
                for _,candidate in ipairs(candidates)do
                    local entry=entries[candidate.ball]
                    if entry and not entry.handled and entry.team and entry.team~=team.Name and entry.hitter~=player.Name then
                        target=candidate.ball;preparation=candidate;canPrepare=true;break
                    end
                end
            else
                local contacts,forecasts=native.candidates(character,balls,delta)
                if not contacts or not enabled or cycle~=generation then return end
                local inside={};for _,ball in ipairs(contacts) do inside[ball]=true end
                local blocked=false
                for _,ball in ipairs(balls) do
                    local entry=entries[ball]
                    if not inside[ball] then entry.handled=false
                    elseif entry.team==nil or entry.team==team.Name or entry.hitter==player.Name then blocked=true end
                end
                if blocked then return end
                for _,ball in ipairs(contacts) do
                    local entry=entries[ball]
                    if entry and not entry.handled and entry.team and entry.team~=team.Name
                        and entry.hitter~=player.Name and native.canInteract(ball) then target=ball;canPrepare=true;break end
                end
                if not target then
                    for _,candidate in ipairs(forecasts or {}) do
                        local entry=entries[candidate.ball]
                        if entry and not entry.handled and entry.team and entry.team~=team.Name and entry.hitter~=player.Name then
                            local allowed
                            if native.timingMode~='Classic' and candidate.position then allowed=native.canInteractAt(candidate.ball,candidate.position)
                            else allowed=native.canInteract(candidate.ball) end
                            if allowed then target=candidate.ball;preparation=candidate;canPrepare=true;break end
                        end
                    end
                end
            end
            local entry=target and entries[target]
            if not entry or entry.handled then return end
            -- Future position is considered only for opening the receive. The
            -- native collision wrapper still requires real current/observed contact.
            if not canPrepare then return end
            local function eligible()
                if not enabled or cycle~=generation or player.Character~=character or not player.Team
                    or not grounded(character) or storage:GetAttribute('IsBallInPlay')==false
                    or not target.Parent or not native.allowed(character) then return false end
                local current=collect()
                local present=refresh(target,#current)
                return present~=nil and present.team~=nil and present.team~=player.Team.Name and present.hitter~=player.Name
            end
            local ticket=native.begin(character,target,power,eligible)
            if ticket then
                if trigger=='Range'then lastRangeFire=runtime.os.clock()end
                ticket.revision=entry.revision;ticket.predicted_time=preparation and preparation.time;active=ticket
                metrics.last_requested_lead_ms=preparation and preparation.time*1000 or 0
                if ticket.context and ticket.context.IsHit then entry.handled=true;ticket.observedHit=true end
                stopEmotes(ticket)
            elseif not warned then warned=true;notify('Auto Receive: native '..native.move..' action is not ready') end
        end
        local function step(delta)
            if not enabled or stepping then return end
            local began=runtime.os.clock();stepping=true;local ok,message=pcall(frame,delta);stepping=false
            local elapsed=math.max(0,runtime.os.clock()-began);metrics.steps+=1;metrics.cpu_total+=elapsed;metrics.cpu_max=math.max(metrics.cpu_max,elapsed)
            if not ok and not warned and enabled then warned=true;notify('Auto Receive: '..tostring(message)) end
        end
        local function reset() generation+=1;cancelActive();table.clear(entries);table.clear(hits);native.close();ranges.reset();lastRangeFire=nil end
        local function stop()
            enabled=false;generation+=1;maid:Clean();hitConnection=nil;tagSignals=false;table.clear(tracked);table.clear(balls);reset()
        end
        local function start()
            if enabled then return end
            enabled=true;generation+=1;warned=false
            bindHits()
            maid:Give(player.CharacterAdded:Connect(reset))
            if type(collection.GetInstanceAddedSignal)=='function' and type(collection.GetInstanceRemovedSignal)=='function' then
                local ok,added,removed=pcall(function() return collection:GetInstanceAddedSignal('Ball'),collection:GetInstanceRemovedSignal('Ball') end)
                if ok and added and removed then
                    tagSignals=true
                    maid:Give(added:Connect(function(ball) tracked[ball]=true end))
                    maid:Give(removed:Connect(function(ball) tracked[ball]=nil end))
                    for _,ball in ipairs(collection:GetTagged('Ball')) do tracked[ball]=true end
                end
            end
            -- Preserve both V68 opportunities: new network/touch data can become
            -- available between rendered ball updates. Keep V69 caches/fast paths.
            maid:Give(run.Heartbeat:Connect(step))
            maid:Give(run.RenderStepped:Connect(step))
        end
        context.receivePerformance=function()
            local out=table.clone(native.stats);out.enabled=enabled;out.mode=trigger=='Range' and 'Range' or native.timingMode;out.move=native.move
            out.trigger=trigger;out.range=ranges.radius;out.anticipation_ms=ranges.leadTime*1000
            out.steps=metrics.steps;out.callback_mean_ms=metrics.steps>0 and metrics.cpu_total*1000/metrics.steps or 0
            out.callback_max_ms=metrics.cpu_max*1000;out.last_requested_lead_ms=metrics.last_requested_lead_ms
            out.own_touch_ack=metrics.own_touch_ack;out.environment=performance.snapshot()
            return out
        end
        context.maid:Give(stop)
        local group=ui.group('Main','Auto Receive','Left')
        local toggle=group:AddToggle('autoreceive',{text='Auto Receive',tip='Open native receives by configurable range and anticipation, or compare the hitbox trigger',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddDropdown('autoreceivetrigger',{text='Receive trigger',values={'Range','Hitbox'},default='Range',callback=function(value)
            if (value=='Range'or value=='Hitbox')and trigger~=value then reset();trigger=value end
        end})
        group:AddSlider('autoreceiverange',{text='Receive Range',tip='Range trigger: maximum 3D distance from your character, in studs',default=20,min=3,max=50,step=1,
            callback=function(value)if type(value)=='number'and value==value then ranges.radius=math.clamp(value,3,50)end end})
        group:AddSlider('autoreceiveleadtime',{text='Anticipation',tip='Range trigger: seconds before estimated arrival. Within 7 studs, receive can open immediately',default=.3,min=0,max=.8,step=.01,suffix='s',
            callback=function(value)if type(value)=='number'and value==value then ranges.leadTime=math.clamp(value,0,.8)end end})
        group:AddDropdown('autoreceivemove',{text='Receive type',values={'Set','Bump'},default='Set',callback=function(value)
            if (value=='Set' or value=='Bump') and native.move~=value then reset();native.move=value end
        end})
        group:AddToggle('autoreceiveturn',{text='Predict turns (Hitbox)',tip='Hitbox trigger: short prediction for an ongoing body turn; real contact is still required',default=true,
            callback=function(value) native.predictTurns=value==true end})
        group:AddDropdown('autoreceivetiming',{text='Hitbox timing',values={'Adaptive','Classic'},default='Adaptive',
            tip='Hitbox trigger only: Adaptive uses ping/frame time; Classic keeps its shorter prediction. Range uses the Anticipation slider.',
            callback=function(value) if (value=='Adaptive' or value=='Classic') and native.timingMode~=value then reset();native.timingMode=value end end})
        group:AddSlider('autoreceivepower',{text='Receive Power (%)',tip='Set charge; Bump always uses minimum charge. Manual moves keep their own charge',
            default=100,min=0,max=100,step=1,callback=function(value)
                if type(value)=='number' and value==value then power=math.clamp(value,0,100)/100 end
            end})
        group:AddKeybind('autoreceivekey',{text='Toggle key',tip='Press to switch Auto Receive on or off',default='X',callback=function()
            toggle:SetValue(not toggle.Value);ui.notify('Auto Receive '..(toggle.Value and 'ON' or 'OFF'),2,'autoreceive')
        end})
    end
end

end

-- Module: features/autoshiftlock
modules["features/autoshiftlock"]=function(__bundleRequire)
-- Original one-time camera alignment after 30 ms. Mouse lock is never toggled.
-- Redirection owns the whole jump once detected; the blue icon is presentation only.
local getRotation=__bundleRequire("core/rotation")
local createIndicator=__bundleRequire("features/shift_indicator")
return function(runtime)
    local task=runtime.task
    return function(context)
        local ui,player,workspace=context.ui,context.LP,context.S.Workspace
        ui.registerNotify('autoshiftlock','Auto Shift Lock')
        local state={enabled=false}
        local maid,characterMaid=context.Maid.new(),context.Maid.new()
        local rotation=getRotation(context)
        local indicator=createIndicator(runtime)(context)
        local rotationClaim,boundHumanoid
        local generation,characterGeneration=0,0
        local jumpModule,nextTry=nil,0
        local function resolveJump()
            if jumpModule then return jumpModule end
            if runtime.os.clock()<nextTry then return nil end
            nextTry=runtime.os.clock()+.5
            local node=context.S.ReplicatedFirst
            for _,name in {'Controllers','GameController','Actions','Move','Jump'} do node=node and node:FindFirstChild(name) end
            if node then
                local ok,value=pcall(runtime.require,node)
                if ok and type(value)=='table' then jumpModule=value end
            end
            return jumpModule
        end
        local function restore(preserveNative,suspend)
            local claim=rotationClaim
            if not suspend then rotationClaim=nil end
            local humanoid=boundHumanoid
            local observed=humanoid and humanoid.AutoRotate
            if claim then
                if suspend then claim:suspend() else claim:release() end
            end
            -- A mid-jump bind can capture false. Preserve a later native true.
            if preserveNative and observed==true and humanoid and humanoid.Parent then
                local entry=rotation.humanoids[humanoid]
                local owned=false
                if entry then for owner in pairs(entry.claims) do if owner.active and not owner.released then owned=true;break end end end
                if not owned then humanoid.AutoRotate=true end
            end
        end
        local function bind(character,token)
            if not state.enabled or generation~=token or player.Character~=character then return end
            characterMaid:Clean();restore(true)
            characterGeneration+=1;local characterToken=characterGeneration
            local humanoid=character:WaitForChild('Humanoid',10)
            local root=character:WaitForChild('HumanoidRootPart',10)
            if not humanoid or not root or not state.enabled or generation~=token
                or characterGeneration~=characterToken or player.Character~=character then return end
            boundHumanoid=humanoid
            local cycle,redirected=0,false
            local function valid()
                return state.enabled and not context.unloaded and generation==token and characterGeneration==characterToken
                    and player.Character==character and humanoid.Parent and root.Parent and humanoid.Health>0
            end
            local function isRedirect()
                if player:GetAttribute('Ability_Current')=='RedirectionJump'
                    or player:GetAttribute('Modifier_RedirectionJump')==true then return true end
                local module=resolveJump();local jump=module and module._CachedContext
                return jump and jump.Client and jump.Client.Character==character and jump.Properties
                    and jump.Properties.IsRedirect==true or false
            end
            local function yieldRedirect()
                if redirected then return end
                cycle+=1;redirected=true;restore(true,true)
            end
            local function faceCamera()
                if not valid() or redirected then return end
                if isRedirect() then yieldRedirect();return end
                local camera=workspace.CurrentCamera
                if camera then
                    local look=camera.CFrame.LookVector
                    local flat=runtime.Vector3.new(look.X,0,look.Z)
                    if flat.Magnitude>0 then root.CFrame=runtime.CFrame.lookAt(root.Position,root.Position+flat.Unit) end
                end
            end
            local function claim()
                if not rotationClaim then rotationClaim=rotation:capture(humanoid) end
                return rotationClaim
            end
            resolveJump();claim()
            local function watchRedirect()
                if not valid() then return end
                if isRedirect() then yieldRedirect() end
            end
            for _,name in {'Ability_Current','Modifier_RedirectionJump'} do
                characterMaid:Give(player:GetAttributeChangedSignal(name):Connect(watchRedirect))
            end
            characterMaid:Give(context.S.RunService.Heartbeat:Connect(function()
                if not valid() then cycle+=1;restore(true);return end
                watchRedirect()
            end))
            characterMaid:Give(humanoid.Died:Connect(function() cycle+=1;restore(true) end))
            characterMaid:Give(humanoid:GetPropertyChangedSignal('Jump'):Connect(function()
                if not valid() then return end
                if humanoid.Jump then
                    cycle+=1;local ticket=cycle;redirected=false
                    if isRedirect() then yieldRedirect();return end
                    task.defer(function()
                        task.wait(.03)
                        if not valid() or cycle~=ticket or redirected then return end
                        if isRedirect() then yieldRedirect();return end
                        claim():hold(10,faceCamera)
                    end)
                elseif redirected or isRedirect() then
                    yieldRedirect()
                else
                    claim():hold(10)
                end
            end))
            watchRedirect()
        end
        local function start()
            if state.enabled then return end
            state.enabled=true;generation+=1
            indicator.SetEnabled(true)
            local token=generation
            if player.Character then task.spawn(bind,player.Character,token) end
            maid:Give(player.CharacterAdded:Connect(function(character) task.spawn(bind,character,token) end))
            maid:Give(player.CharacterRemoving:Connect(function(character)
                if player.Character==character then characterGeneration+=1;characterMaid:Clean();restore(true);boundHumanoid=nil end
            end))
        end
        local function stop()
            state.enabled=false;generation+=1;characterGeneration+=1
            maid:Clean();characterMaid:Clean();restore(true);boundHumanoid=nil
            indicator.SetEnabled(false)
        end
        context.maid:Give(stop)
        local group=ui.group('Character','Auto Shift Lock','Left')
        local toggle=group:AddToggle('autoshiftlock',{text='Auto Shift Lock',
            tip='Original camera-facing jump alignment; blue icon is visual only. Redirection keeps control.',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddKeybind('autoshiftlockkey',{text='Toggle key',tip='Press to switch Auto Shift Lock on or off',default='V',
            callback=function()
                toggle:SetValue(not toggle.Value)
                ui.notify('Auto Shift Lock '..(toggle.Value and 'ON' or 'OFF'),2,'autoshiftlock')
            end})
    end
end

end

-- Module: features/avatar
modules["features/avatar"]=function(__bundleRequire)
-- Initializer 657; helpers 1529-1540, 5825-5836 and 8158-8160.
return function(runtime)
    return function(context)
        local services,ui,player=context.S,context.ui,context.LP
        local players=services.Players
        ui.registerNotify('avatar','Copy Avatar')
        local state={original=nil,copied=nil,enabled=false,revision=0,busy=false,dead=false}
        local function log(message) runtime.warn('[Copy Avatar] '..tostring(message)) end
        local function humanoid()
            local character=player.Character
            return character and character:FindFirstChildOfClass('Humanoid')
        end
        local function userId(name)
            local lower=name:lower()
            for _,candidate in ipairs(players:GetPlayers()) do
                if candidate.Name:lower()==lower or candidate.DisplayName:lower()==lower then return candidate.UserId end
            end
            local ok,id=pcall(function() return players:GetUserIdFromNameAsync(name) end)
            if ok and id then return id end
            log('GetUserIdFromNameAsync failed: '..tostring(id))
            if context.env.request then
                local worked,response=pcall(context.env.request,{
                    Url='https://users.roblox.com/v1/usernames/users',Method='POST',
                    Headers={['Content-Type']='application/json'},
                    Body=services.HttpService:JSONEncode({usernames={name},excludeBannedUsers=false}),
                })
                if worked and response and response.Body then
                    local decoded,data=pcall(function() return services.HttpService:JSONDecode(response.Body) end)
                    if decoded and data and data.data and data.data[1] then return data.data[1].id end
                end
            end
            return nil
        end
        local function loadAsset(id)
            local ok,objects=pcall(function() return runtime.game:GetObjects('rbxassetid://'..tostring(id)) end)
            if ok and type(objects)=='table' and objects[1] then return objects[1] end
            state.lastError=ok and 'empty asset' or tostring(objects)
            return nil
        end
        local function accessoryIds(description)
            local ids,seen={},{}
            local ok,list=pcall(function() return description:GetAccessories(true) end)
            if ok and type(list)=='table' then
                for _,item in ipairs(list) do
                    local id=tonumber(item.AssetId)
                    if id and id>0 and not seen[id] then seen[id]=true;ids[#ids+1]=id end
                end
            end
            return ids
        end
        local function attach(character,hum,accessory)
            pcall(function() hum:AddAccessory(accessory) end)
            if accessory.Parent~=character then accessory.Parent=character end
            local handle=accessory:FindFirstChild('Handle')
            if not handle then return true end
            for _,child in ipairs(handle:GetChildren()) do
                if child:IsA('JointInstance') or child:IsA('WeldConstraint') then return true end
            end
            local attachment=handle:FindFirstChildOfClass('Attachment')
            local matching
            if attachment then
                for _,part in ipairs(character:GetChildren()) do
                    if part:IsA('BasePart') then
                        local candidate=part:FindFirstChild(attachment.Name)
                        if candidate and candidate:IsA('Attachment') then matching=candidate;break end
                    end
                end
            end
            local weld=runtime.Instance.new('Weld');weld.Name='AccessoryWeld'
            if attachment and matching then
                weld.Part0=matching.Parent;weld.C0=matching.CFrame;weld.C1=attachment.CFrame
            else
                local head=character:FindFirstChild('Head')
                if not head then return false end
                weld.Part0=head;weld.C0=runtime.CFrame.new(0,head.Size.Y/2,0);weld.C1=accessory.AttachmentPoint
            end
            weld.Part1=handle;weld.Parent=handle
            pcall(function() handle.Anchored=false;handle.CanCollide=false;handle.Massless=true end)
            return true
        end
        local function accessories(character,hum,description)
            local ids=accessoryIds(description)
            if #ids==0 then
                for _,child in ipairs(character:GetChildren()) do if child:IsA('Accessory') then child:Destroy() end end
                return 0,0
            end
            local loaded={}
            for _,id in ipairs(ids) do
                local object=loadAsset(id)
                local accessory=object and (object:IsA('Accessory') and object or object:FindFirstChildWhichIsA('Accessory',true))
                if accessory then loaded[#loaded+1]=accessory end
            end
            if #loaded==0 then return 0,#ids end
            for _,child in ipairs(character:GetChildren()) do if child:IsA('Accessory') then child:Destroy() end end
            local count=0
            for _,accessory in ipairs(loaded) do
                local ok,result=pcall(attach,character,hum,accessory)
                if ok and result then count+=1 else state.lastError=tostring(result) end
            end
            return count,#ids
        end
        local function basicAppearance(character,description)
            local colors=character:FindFirstChildOfClass('BodyColors')
            if colors then pcall(function()
                colors.HeadColor3=description.HeadColor;colors.TorsoColor3=description.TorsoColor
                colors.LeftArmColor3=description.LeftArmColor;colors.RightArmColor3=description.RightArmColor
                colors.LeftLegColor3=description.LeftLegColor;colors.RightLegColor3=description.RightLegColor
            end) end
            local function clothing(kind,id)
                for _,child in ipairs(character:GetChildren()) do if child:IsA(kind) then child:Destroy() end end
                if not id or id==0 then return end
                local object=loadAsset(id)
                if object and object:IsA(kind) then object.Parent=character end
            end
            clothing('Shirt',description.Shirt);clothing('Pants',description.Pants);clothing('ShirtGraphic',description.GraphicTShirt)
        end
        local function apply(description)
            local hum=humanoid()
            if not hum or not description then return false,'character has not loaded' end
            local character=hum.Parent;state.lastError=nil
            local previous={}
            for _,child in ipairs(character:GetChildren()) do if child:IsA('Accessory') then previous[child]=true end end
            local ok,err=pcall(function() hum:ApplyDescription(description) end)
            if not ok then
                log('ApplyDescription failed: '..tostring(err))
                if not pcall(basicAppearance,character,description) then return false,tostring(err) end
            end
            runtime.task.wait(.5)
            local wanted=#accessoryIds(description)
            local count=0
            for _,child in ipairs(character:GetChildren()) do if child:IsA('Accessory') and not previous[child] then count+=1 end end
            if wanted>0 and count>=wanted then return true,nil,count,wanted end
            local worked,applied,total=pcall(accessories,character,hum,description)
            if worked then return true,nil,applied,total end
            return false,tostring(applied)
        end
        local function current(job) return not state.dead and state.enabled and state.revision==job.revision end
        local function rememberOriginal(hum)
            if state.originalHumanoid==hum and state.original then return end
            state.originalHumanoid=hum;state.original=nil
            local ok,description=pcall(function() return hum:GetAppliedDescription() end)
            if ok and description then state.original=description
            else pcall(function() state.original=players:GetHumanoidDescriptionFromUserId(player.UserId) end) end
        end
        local function process(job)
            if job.restore then
                state.copied=nil
                if state.original and state.originalHumanoid==humanoid() then
                    local worked,err=apply(state.original)
                    if not job.quiet and not state.dead and state.revision==job.revision then
                        ui.notify(worked and 'Original avatar restored' or 'Failed to restore avatar: '..tostring(err),nil,'avatar')
                    end
                end
                return
            end
            if not current(job) then return end
            local id=userId(job.name)
            if not current(job) then return end
            if not id then ui.notify('Player not found: '..job.name,nil,'avatar');return end
            local hum=humanoid()
            if not hum then ui.notify('Your character has not loaded yet',nil,'avatar');return end
            rememberOriginal(hum)
            if not state.original then ui.notify('Could not save your original avatar; copy skipped.',nil,'avatar');return end
            if not current(job) then return end
            local ok,description=pcall(function() return players:GetHumanoidDescriptionFromUserId(id) end)
            if not current(job) then return end
            if not ok or not description then ui.notify('Failed to retrieve the avatar of '..job.name,nil,'avatar');return end
            if humanoid()~=hum then return end
            local worked,err,count,total=apply(description)
            if not current(job) then return end
            if worked then
                state.copied=description
                local message=('Avatar copied: %s (accessories %d/%d)'):format(job.name,count or 0,total or 0)
                if (count or 0)<(total or 0) and state.lastError then message..=' - '..state.lastError end
                ui.notify(message,nil,'avatar')
            else ui.notify('Failed to apply avatar: '..tostring(err),nil,'avatar') end
        end
        local function submit(job)
            state.revision+=1;job.revision=state.revision;state.pending=job
            if state.busy then return end
            state.busy=true
            runtime.task.spawn(function()
                while state.pending do
                    local nextJob=state.pending;state.pending=nil
                    local ok,err=pcall(process,nextJob)
                    if not ok then log(err) end
                end
                state.busy=false
            end)
        end
        local group=ui.group('Character','Copy Avatar','Left')
        local input,toggle
        local function copy()
            if not state.enabled or state.dead then return end
            local name=tostring(input.Value or ''):gsub('^%s+',''):gsub('%s+$','')
            if name=='' then ui.notify('Enter a player username first',nil,'avatar');return end
            submit({name=name})
        end
        toggle=group:AddToggle('copyavatarenable',{text='Copy Avatar',tip='Enable avatar copying; disabling restores your original appearance',default=false,callback=function(value)
            if state.dead then return end
            state.enabled=value==true
            if state.enabled then
                if input and tostring(input.Value or ''):match('%S') then copy() end
            else state.copied=nil;submit({restore=true,quiet=true}) end
        end})
        input=group:AddInput('copyskinname',{text='Roblox Username',placeholder='Player Username'})
        group:AddButton({text='Copy Avatar',label='Copy Avatar',callback=copy})
        group:AddButton({text='Restore Original Avatar',label='Restore Original Avatar',callback=function() toggle:SetValue(false) end})
        context.maid:Give(player.CharacterAdded:Connect(function(character)
            if not state.enabled or state.dead then return end
            local revision=state.revision
            if character:WaitForChild('Humanoid',10) then
                runtime.task.wait(1)
                if state.enabled and not state.dead and state.revision==revision then copy() end
            end
        end))
        context.maid:Give(function()
            state.dead=true;state.enabled=false;state.copied=nil;submit({restore=true,quiet=true})
        end)
    end
end

end

-- Module: features/ball
modules["features/ball"]=function(__bundleRequire)
local createVisualSelector=__bundleRequire("features/visual_selector")
-- Initializer 649; helpers 1511-1525 and 5820-5824.
return function(runtime)
    return function(context)
        local services,ui,util,items,inventory=context.S,context.ui,context.util,context.items,context.inventory
        local workspace=services.Workspace
        ui.registerNotify('ball','Ball Skin Changer')
        local state={auto=false,random=false,skin='ClassicBall',pool={}}
        local entries={};local maid=context.Maid.new();local active=false
        local function assets()
            local folder=services.ReplicatedStorage:FindFirstChild('Assets')
            return folder and folder:FindFirstChild('Ball')
        end
        local function restore(ball)
            local entry=entries[ball]
            if not entry then return end
            entries[ball]=nil
            if entry.clone then entry.clone:Destroy() end
            for object,saved in pairs(entry.saved) do
                if object.Parent then pcall(function() object[saved.field]=saved.value end) end
            end
        end
        local function root(ball)
            if ball.PrimaryPart then return ball.PrimaryPart end
            for _,child in ipairs(ball:GetChildren()) do
                if child:IsA('BasePart') and child.Name~='HITBOX.BALL' then return child end
            end
        end
        local function paint(ball,name)
            local folder=assets();local template=folder and folder:FindFirstChild(name)
            local ballPart=root(ball)
            if not template or not ballPart then return end
            restore(ball)
            local saved={}
            local function change(object,field,value)
                saved[object]={field=field,value=object[field]};object[field]=value
            end
            for _,object in ipairs(ball:GetDescendants()) do
                if object.Name~='HITBOX.BALL' then
                    if object:IsA('BasePart') then change(object,'Transparency',1)
                    elseif object:IsA('Decal') or object:IsA('Texture') then change(object,'Transparency',1)
                    elseif object:IsA('Trail') or object:IsA('ParticleEmitter') or object:IsA('Beam') or object:IsA('Light')
                        or object:IsA('Smoke') or object:IsA('Fire') or object:IsA('Sparkles') then change(object,'Enabled',false) end
                end
            end
            local clone=template:Clone();clone.Name=context.tag..'_ball';clone.Parent=ball
            local parts={}
            if clone:IsA('BasePart') then parts[#parts+1]=clone end
            for _,object in ipairs(clone:GetDescendants()) do if object:IsA('BasePart') then parts[#parts+1]=object end end
            local mainPart=clone:IsA('Model') and clone.PrimaryPart or nil
            if not mainPart then
                local best
                for _,part in ipairs(parts) do
                    local size=part.Size;local score=size.X*size.Y*size.Z
                    if part:IsA('Part') and part.Shape==runtime.Enum.PartType.Ball then score*=6
                    elseif math.abs(size.X-size.Y)<.5 and math.abs(size.Y-size.Z)<.5 then score*=3 end
                    if not best or score>best then mainPart=part;best=score end
                end
            end
            if mainPart then clone:PivotTo(ballPart.CFrame*clone:GetPivot():ToObjectSpace(mainPart.CFrame):Inverse())
            else clone:PivotTo(ballPart.CFrame) end
            for _,part in ipairs(parts) do
                part.Anchored=false;part.CanCollide=false;part.CanQuery=false;part.CanTouch=false;part.Massless=true
                local weld=runtime.Instance.new('WeldConstraint');weld.Part0=ballPart;weld.Part1=part;weld.Parent=part
            end
            entries[ball]={clone=clone,saved=saved}
        end
        local function isBall(object) return object:IsA('Model') and object.Name:match('^CLIENT_BALL_')~=nil end
        local function paintAll()
            for _,object in ipairs(workspace:GetChildren()) do if isBall(object) then paint(object,state.skin) end end
        end
        local function spawned(ball)
            runtime.task.spawn(function()
                for _=1,40 do
                    if not ball.Parent then return end
                    if root(ball) then break end
                    runtime.task.wait(.05)
                end
                if not ball.Parent then return end
                local skin=state.skin
                if state.random then
                    skin=util.pick(items.lists.Ball,state.pool) or skin;state.skin=skin
                    ui.notify('Random Ball: '..skin,nil,'ball')
                end
                paint(ball,skin)
            end)
        end
        local function update()
            local enabled=state.auto or state.random
            if enabled and not active then
                active=true;paintAll()
                maid:Give(workspace.ChildAdded:Connect(function(object) if isBall(object) then spawned(object) end end))
                maid:Give(workspace.ChildRemoved:Connect(function(object) if entries[object] then restore(object) end end))
            elseif not enabled and active then
                active=false;maid:Clean()
                for ball in pairs(entries) do restore(ball) end
            end
            inventory.mark('Ball',enabled)
        end
        context.maid:Give(function() maid:Clean();for ball in pairs(entries) do restore(ball) end end)
        inventory.painter('Ball',function(value)
            local skin=value or inventory.realEquipped.Ball
            if skin then state.skin=skin;if active then paintAll() end end
        end)
        local group=ui.group('Visuals','Ball Changer','Left')
        local selected=createVisualSelector(runtime)(context,group,'ballskinselect',{searchId='ballsearch',searchText='Search balls',text='Select Ball Skin',values=items.lists.Ball,
            default=items.lists.Ball and items.lists.Ball[1] or 'ClassicBall',callback=function(value)
                if not value then return end
                state.skin=value;ui.notify('Selected Ball Skin: '..value,nil,'ball')
                if active then paintAll() end
            end})
        group:AddToggle('autoapplyball',{text='Auto Apply Ball',tip='Automatically apply the selected ball skin',default=false,callback=function(value) state.auto=value;update() end})
        group:AddToggle('randomball',{text='Random Ball',tip='Pick a random ball skin every time a ball spawns',default=false,callback=function(value) state.random=value;update() end})
        local pool=createVisualSelector(runtime)(context,group,'randomballpool',{searchId='randomballsearch',searchText='Search random ball pool',text='Random Ball: Selected Balls (empty = all)',values=items.lists.Ball,default={},multi=true,
            callback=function(values) state.pool=util.toSet(values) end})
    end
end

end

-- Module: features/ball_hitbox
modules["features/ball_hitbox"]=function(__bundleRequire)
-- One stable helper per native ball; normal sizing and temporary overrides share ownership.
return function(runtime)
    return function(context)
        if context.ballHitbox then return context.ballHitbox end
        local workspace,run=context.S.Workspace,context.S.RunService
        local name,pattern='HITBOX.BALL','^CLIENT_BALL_%d+$'
        local entries,watchers={},{}
        local enabled,dead=false,false
        local style={radius=5,color=runtime.Color3.fromRGB(0,0,255),transparency=.3}
        local maid=context.Maid.new()
        local api={}
        local function isBall(model)
            return model and model.Parent==workspace and model:IsA('Model') and model.Name:match(pattern)~=nil
        end
        local function rootOf(model)
            local root=model.PrimaryPart
            if root and root:IsA('BasePart') and root.Name~=name and root:IsDescendantOf(model) then return root end
        end
        local function releaseBox(entry)
            local box,original=entry.box,entry.original
            entry.box=nil;entry.original=nil;entry.root=nil
            if not box then return end
            if not original then box:Destroy();return end
            if not box.Parent then return end
            pcall(function()
                local root=rootOf(entry.model)
                if box:IsDescendantOf(entry.model) and root then box.CFrame=root.CFrame*original.offset end
                for field,value in pairs(original.properties)do box[field]=value end
            end)
        end
        local function remove(model)
            local entry=entries[model];entries[model]=nil
            if entry then releaseBox(entry) end
            if watchers[model] then watchers[model]:Disconnect();watchers[model]=nil end
        end
        local function applyStyle(entry)
            local box=entry.box;if not box or not box.Parent then return end
            local original=entry.original and entry.original.properties
            local radius=enabled and style.radius or original and original.Size.X*.5 or 5
            local color=enabled and style.color or original and original.Color or style.color
            local transparency=enabled and style.transparency or original and original.Transparency or 1
            local query=enabled or original and original.CanQuery==true or false
            for _,override in ipairs(entry.overrides)do
                if override.radius~=nil then radius=override.radius end
                if override.color~=nil then color=override.color end
                if override.transparency~=nil then transparency=override.transparency end
            end
            box.Shape=runtime.Enum.PartType.Ball
            box.Size=runtime.Vector3.new(2,2,2)*radius;box.Color=color;box.Transparency=transparency
            box.Anchored=true;box.CanCollide=false;box.CanTouch=false;box.CanQuery=query
        end
        local function update(entry)
            local model=entry.model
            if not isBall(model) then remove(model);return end
            local root=rootOf(model)
            if not root then releaseBox(entry);return end
            local box=entry.box
            if box and box.Parent~=model then releaseBox(entry);box=nil end
            if not box then
                local existing=model:FindFirstChild(name)
                if existing and existing~=root and existing:IsA('Part') then
                    local saved={}
                    for _,field in ipairs({'Size','Color','Transparency','Shape','Anchored','CanCollide','CanTouch','CanQuery'})do
                        saved[field]=existing[field]
                    end
                    entry.original={properties=saved,offset=root.CFrame:ToObjectSpace(existing.CFrame)}
                    box=existing
                else
                    box=runtime.Instance.new('Part');box.Name=name;box.CastShadow=false;box.Massless=true
                    box.Material=runtime.Enum.Material.ForceField;box.Anchored=true;box.CanCollide=false;box.CanTouch=false
                    box.CFrame=root.CFrame;box.Parent=model
                end
                entry.box=box;entry.root=root;applyStyle(entry)
            end
            entry.root=root
            if box.CFrame~=root.CFrame then box.CFrame=root.CFrame end
            if not box.Anchored then box.Anchored=true end
        end
        local function track(model)
            local entry=entries[model]
            if not entry then entry={model=model,overrides={}};entries[model]=entry end
            return entry
        end
        local function consider(model)
            if not enabled or not model:IsA('Model') then return end
            if isBall(model) then
                if watchers[model] then watchers[model]:Disconnect();watchers[model]=nil end
                update(track(model))
            elseif model.Parent==workspace and not watchers[model] then
                -- Native creation can parent a model before assigning CLIENT_BALL_<id>.
                watchers[model]=model:GetPropertyChangedSignal('Name'):Connect(function()
                    if enabled and isBall(model) then
                        local connection=watchers[model]
                        if connection then connection:Disconnect();watchers[model]=nil end
                        update(track(model))
                    end
                end)
            end
        end
        local running=false
        local function stopIfIdle()
            if enabled or next(entries)~=nil then return end
            maid:Clean();running=false
            for model,connection in pairs(watchers)do connection:Disconnect();watchers[model]=nil end
        end
        local function start()
            if running then return end;running=true
            maid:Give(workspace.ChildAdded:Connect(consider))
            maid:Give(workspace.ChildRemoved:Connect(function(model)remove(model);stopIfIdle()end))
            maid:Give(run.RenderStepped:Connect(function()
                for _,entry in pairs(entries)do update(entry)end
                stopIfIdle()
            end))
        end
        function api.SetEnabled(value)
            if dead then return end
            enabled=value==true
            if enabled then
                start();for _,model in ipairs(workspace:GetChildren())do consider(model)end
                for _,entry in pairs(entries)do applyStyle(entry)end
            else
                for model,connection in pairs(watchers)do connection:Disconnect();watchers[model]=nil end
                for model,entry in pairs(entries)do
                    if #entry.overrides==0 then remove(model)else applyStyle(entry)end
                end
                stopIfIdle()
            end
        end
        function api.SetStyle(radius,color,transparency)
            if dead then return end
            if type(radius)=='number' and radius==radius then style.radius=math.clamp(radius,0,20)end
            if color~=nil then style.color=color end
            if type(transparency)=='number' then style.transparency=math.clamp(transparency,0,1)end
            if enabled then for _,entry in pairs(entries)do applyStyle(entry)end end
        end
        function api.Push(model,override)
            if dead or not isBall(model) then return function()end end
            local entry=track(model);local lease=table.clone(override or {});local released=false
            entry.overrides[#entry.overrides+1]=lease;start();update(entry);applyStyle(entry)
            return function()
                if released then return end;released=true
                if entries[model]~=entry then return end
                local index=table.find(entry.overrides,lease);if index then table.remove(entry.overrides,index)end
                if not enabled and #entry.overrides==0 then remove(model)else update(entry);applyStyle(entry)end
                stopIfIdle()
            end
        end
        function api.Destroy()
            if dead then return end;dead=true;enabled=false
            maid:Clean();running=false
            for model in pairs(entries)do remove(model)end
            for model,connection in pairs(watchers)do connection:Disconnect();watchers[model]=nil end
        end
        context.ballHitbox=api;context.maid:Give(api.Destroy)
        return api
    end
end

end

-- Module: features/ballesp
modules["features/ballesp"]=function(__bundleRequire)
-- Initializer 600; helpers 1249-1256 and 5652-5653.
return function(runtime)
    return function(context)
        local ui=context.ui;ui.registerNotify('ballesp','Ball ESP')
        local name=context.util.randomName()
        local values={'Red','Green','Blue','Yellow','Purple','Orange','Pink','Cyan','White'}
        local colors={Red=runtime.Color3.fromRGB(255,0,0),Green=runtime.Color3.fromRGB(0,255,0),Blue=runtime.Color3.fromRGB(0,0,255),
            Yellow=runtime.Color3.fromRGB(255,255,0),Purple=runtime.Color3.fromRGB(128,0,128),Orange=runtime.Color3.fromRGB(255,165,0),
            Pink=runtime.Color3.fromRGB(255,105,180),Cyan=runtime.Color3.fromRGB(0,255,255),White=runtime.Color3.fromRGB(255,255,255)}
        local color=colors.Red;local running=false
        local maid,playerMaid=context.Maid.new(),context.Maid.new()
        local player,highlight
        local function clear()
            if highlight then pcall(function() highlight:Destroy() end);highlight=nil end
        end
        local function refresh()
            clear()
            local character=player and player.Character
            if not character then return end
            highlight=runtime.Instance.new('Highlight')
            highlight.Name=name;highlight.Adornee=character;highlight.FillColor=color;highlight.FillTransparency=.25
            highlight.OutlineColor=color;highlight.OutlineTransparency=0;highlight.DepthMode=runtime.Enum.HighlightDepthMode.AlwaysOnTop;highlight.Parent=character
        end
        local function select(nextPlayer)
            playerMaid:Clean();player=nextPlayer;refresh()
            if nextPlayer then
                playerMaid:Give(nextPlayer.CharacterAdded:Connect(function()
                    if running and player==nextPlayer then runtime.task.defer(refresh) end
                end))
            end
        end
        local function touched(value)
            if running and runtime.typeof(value)=='Instance' and value:IsA('Player') and player~=value then select(value) end
        end
        local function start()
            if running then return end
            local remote=context.knit.remote('BallService','RE','BallTouched')
            if not remote then ui.notify('Ball ESP: BallTouched remote not found',nil,'ballesp');return end
            running=true;maid:Give(remote.OnClientEvent:Connect(touched))
        end
        local function stop()
            running=false;maid:Clean();playerMaid:Clean();player=nil;clear()
        end
        context.maid:Give(stop)
        local group=ui.group('Character','Ball ESP','Left')
        group:AddToggle('ballesp',{text='Ball ESP',tip='Highlights the player who last touched the ball',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddDropdown('ballespcolor',{text='ESP Color',values=values,default='Red',callback=function(value)
            color=colors[value] or colors.Red
            if highlight then highlight.FillColor=color;highlight.OutlineColor=color end
        end})
    end
end

end

-- Module: features/ballprediction
modules["features/ballprediction"]=function(__bundleRequire)
-- Initializer 598; helpers 1232-1248 and 5643-5651.
local isMobile=__bundleRequire("ui/mobile_device")
return function(runtime)
    return function(context)
        local ui,player,services=context.ui,context.LP,context.S
        local workspace,run,storage=services.Workspace,services.RunService,services.ReplicatedStorage
        local name=context.util.randomName()
        local green=runtime.Color3.fromRGB(60,220,90);local red=runtime.Color3.fromRGB(235,60,60);local orange=runtime.Color3.fromRGB(250,180,40)
        local rotation=runtime.CFrame.Angles(0,0,math.rad(90));local offset=runtime.Vector3.new(0,.1,0)
        local enabled=false;local maid=context.Maid.new();local balls={}
        local interval=isMobile(runtime) and .1 or .05
        local physics,controller,marker,label,lastPart,lastPosition,lastColor,lastText,net
        local lastTime,nextLoad,nextGravity,nextNet=0,0,0,0
        local lastVelocity=runtime.Vector3.zero;local gravity=17
        local function dependencies(now)
            if physics and controller then return end
            if now<nextLoad then return end
            nextLoad=now+2
            if not physics then
                local ok,value=pcall(runtime.require,storage.Common.Physics)
                if ok and type(value)=='table' then physics=value end
            end
            if not controller then controller=context.knit.controller('BallController') end
        end
        local function getGravity()
            local ok,value=pcall(function()
                local config=runtime.require(storage.Configuration.Game)
                local state=runtime.require(storage.Common.State)
                return state.get(storage,state.Id.Modifier,'BallGravity',config.Physics.Gravity)
            end)
            if ok and type(value)=='number' and value>0 then return value end
            return 17
        end
        local function findNet()
            local map=workspace:FindFirstChild('Map')
            local collide=map and map:FindFirstChild('BallCollideOnly')
            local found=collide and collide:FindFirstChild('Net')
            return found or nil
        end
        local function root(ball)
            if ball.PrimaryPart then return ball.PrimaryPart end
            for _,part in ipairs(ball:GetChildren()) do if part:IsA('BasePart') and part.Name~='HITBOX.BALL' then return part end end
        end
        local function track(ball)
            if ball:IsA('Model') and ball.Name:match('^CLIENT_BALL_%d+$') and balls[ball]==nil then balls[ball]=false end
        end
        local function nearest(position)
            local selected;local distance=math.huge
            for ball,part in pairs(balls) do
                if ball.Parent then
                    if not part or not part.Parent then part=root(ball);balls[ball]=part or false end
                    if part then local current=(part.Position-position).Magnitude;if current<distance then distance=current;selected=part end end
                end
            end
            return selected
        end
        local function flightTime(position,velocity,acceleration,floor)
            local height=position.Y-floor
            if height<0 then return nil end
            local discriminant=velocity.Y*velocity.Y+2*acceleration*height
            if discriminant<0 then return nil end
            local time=(velocity.Y+math.sqrt(discriminant))/acceleration
            if time~=time or time<=0 or time>15 then return nil end
            return time
        end
        local function hitsNet(position,velocity,acceleration,time)
            if not net or not net.Parent or math.abs(velocity.Z)<.01 then return false end
            local crossing=(net.Position.Z-position.Z)/velocity.Z
            if crossing<=0 or time<=crossing then return false end
            local y=position.Y+velocity.Y*crossing-.5*acceleration*crossing*crossing
            local x=position.X+velocity.X*crossing;local center,size=net.Position,net.Size
            if center.Y+size.Y*.5<y or y<center.Y-size.Y*.5 then return false end
            return math.abs(x-center.X)<=size.X*.5
        end
        local function velocity(part)
            local active=controller and controller.ActiveBalls
            if type(active)=='table' then
                for _,entry in pairs(active) do
                    local ball=entry.Ball
                    if ball and ball.Parent and ball:IsAncestorOf(part) and runtime.typeof(entry.Velocity)=='Vector3' then return entry.Velocity end
                end
            end
            return lastVelocity
        end
        local function predict(part)
            local position=part.Position;local speed=velocity(part)
            local floor=physics.LastFloorHeight
            if not floor then
                local ok,value=pcall(physics.calculateFloorHeight,position,true)
                floor=ok and value or nil
            end
            if not floor then return nil end
            local time=flightTime(position,speed,gravity,floor)
            if not time then return nil end
            local point=runtime.Vector3.new(position.X+speed.X*time,floor,position.Z+speed.Z*time)
            local ok,height=pcall(physics.calculateFloorHeight,runtime.Vector3.new(point.X,position.Y,point.Z),true)
            if ok and type(height)=='number' and math.abs(height-floor)>.05 then
                local refined=flightTime(position,speed,gravity,height)
                if refined then time=refined;point=runtime.Vector3.new(position.X+speed.X*time,height,position.Z+speed.Z*time) end
            end
            return point,time,hitsNet(position,speed,gravity,time)
        end
        local function createMarker()
            local part=runtime.Instance.new('Part');part.Name=name;part.Shape=runtime.Enum.PartType.Cylinder
            part.Size=runtime.Vector3.new(.2,7,7);part.Anchored=true;part.CanCollide=false;part.CanQuery=false;part.CanTouch=false
            part.Material=runtime.Enum.Material.Neon;part.Transparency=1;part.CastShadow=false;part.Parent=workspace.CurrentCamera or workspace
            local gui=runtime.Instance.new('BillboardGui');gui.Size=runtime.UDim2.new(0,90,0,30);gui.StudsOffset=runtime.Vector3.new(0,4,0);gui.AlwaysOnTop=true;gui.Parent=part
            local text=runtime.Instance.new('TextLabel');text.Size=runtime.UDim2.fromScale(1,1);text.BackgroundTransparency=1;text.TextScaled=true
            text.Font=runtime.Enum.Font.GothamBold;text.TextStrokeTransparency=0;text.Parent=gui
            marker=part;label=text;lastColor=nil;lastText=nil
        end
        local function hide() if marker and marker.Parent and marker.Transparency~=1 then marker.Transparency=1 end end
        local function destroyMarker()
            if marker then pcall(function() marker:Destroy() end) end
            marker=nil;label=nil;lastColor=nil;lastText=nil
        end
        local function step()
            local now=runtime.os.clock();dependencies(now)
            if not physics then hide();return end
            if nextGravity<=now then nextGravity=now+1;gravity=getGravity() end
            if (not net or not net.Parent) and nextNet<=now then nextNet=now+2;net=findNet() end
            local character=player.Character;local playerRoot=character and character:FindFirstChild('HumanoidRootPart')
            local part=playerRoot and nearest(playerRoot.Position)
            if not part then hide();lastPart=nil;lastPosition=nil;return end
            if lastPart==part and lastPosition and lastTime<now then lastVelocity=(part.Position-lastPosition)/(now-lastTime) end
            lastPart=part;lastPosition=part.Position;lastTime=now
            local point,time,blocked=predict(part)
            if not point then hide();return end
            if not marker or not marker.Parent then destroyMarker();createMarker() end
            local color,text
            if blocked then color=orange;text='NET'
            else
                local inside=true
                if physics._getCourtlines and physics._getCourtlines() and physics.isPositionInCourt then
                    local ok,result=pcall(physics.isPositionInCourt,point,nil,part.Size.X*.5,nil)
                    inside=not ok or result
                end
                if inside then color=green;text='IN' else color=red;text='OUT' end
            end
            local urgency=math.clamp(1-time/2,0,1);local size=6+urgency*3
            marker.Size=runtime.Vector3.new(.2,size,size);marker.Transparency=.35-urgency*.15;marker.CFrame=runtime.CFrame.new(point+offset)*rotation
            if color~=lastColor then lastColor=color;marker.Color=color;label.TextColor3=color end
            local caption=text..'  '..string.format('%.1fs',time)
            if caption~=lastText then lastText=caption;label.Text=caption end
        end
        local function start()
            if enabled then return end
            enabled=true
            for _,child in ipairs(workspace:GetChildren()) do track(child) end
            maid:Give(workspace.ChildAdded:Connect(track))
            maid:Give(workspace.ChildRemoved:Connect(function(ball) balls[ball]=nil end))
            local elapsed=0
            maid:Give(run.Heartbeat:Connect(function(dt) elapsed+=dt;if elapsed<interval then return end;elapsed=0;step() end))
        end
        local function stop()
            enabled=false;maid:Clean();table.clear(balls);destroyMarker()
            lastPart=nil;lastPosition=nil;lastTime=0;lastVelocity=runtime.Vector3.zero
            nextGravity=0;nextNet=0;net=nil
        end
        context.maid:Give(stop)
        ui.group('Visuals','Ball Prediction','Right'):AddToggle('ballmarker',{text='Landing Marker',tip="Predict where the ball land and say if it's out or not",default=false,
            callback=function(value) if value then start() else stop() end end})
    end
end

end

-- Module: features/characterlines
modules["features/characterlines"]=function(__bundleRequire)
-- Initializer 602; helpers 1257-1270, 5654-5657, 7984 and 9163.
return function(runtime)
    local task=runtime.task
    return function(context)
        local ui,players,localPlayer=context.ui,context.S.Players,context.LP
        local settings={Distance=50,Thickness=.09,Enemy=runtime.Color3.fromRGB(255,70,70),Team=runtime.Color3.fromRGB(70,170,255)}
        local enabled,generation=false,0
        local lines,watchers={},{}
        local maid=context.Maid.new()
        local function color(player)
            local ours,theirs=localPlayer.Team,player.Team
            if ours and theirs and ours==theirs then return settings.Team end
            return settings.Enemy
        end
        local function removeLine(player)
            local line=lines[player]
            if not line then return end
            lines[player]=nil
            for _,object in ipairs({line.beam,line.start,line.finish}) do pcall(function() object:Destroy() end) end
        end
        local function createLine(player)
            removeLine(player)
            if not enabled or player==localPlayer then return end
            local character=player.Character
            local root=character and character:FindFirstChild('HumanoidRootPart')
            local humanoid=character and character:FindFirstChildOfClass('Humanoid')
            if not root or not humanoid or humanoid.Health<=0 then return end
            local start=runtime.Instance.new('Attachment');start.Name='HUB_CharacterLineStart';start.Parent=root
            local finish=runtime.Instance.new('Attachment');finish.Name='HUB_CharacterLineEnd';finish.Position=runtime.Vector3.new(0,0,-settings.Distance);finish.Parent=root
            local beam=runtime.Instance.new('Beam');beam.Name='HUB_CharacterAimLine';beam.Attachment0=start;beam.Attachment1=finish
            beam.FaceCamera=true;beam.Width0=settings.Thickness;beam.Width1=settings.Thickness*.5;beam.LightEmission=.7
            beam.Transparency=runtime.NumberSequence.new(.12);beam.Color=runtime.ColorSequence.new(color(player));beam.Parent=root
            lines[player]={root=root,start=start,finish=finish,beam=beam}
        end
        local function refreshColors()
            for player,line in pairs(lines) do line.beam.Color=runtime.ColorSequence.new(color(player)) end
        end
        local function refreshGeometry()
            for _,line in pairs(lines) do
                line.finish.Position=runtime.Vector3.new(0,0,-settings.Distance)
                line.beam.Width0=settings.Thickness;line.beam.Width1=settings.Thickness*.5
            end
        end
        local function watch(player)
            if player==localPlayer or watchers[player] then return end
            local playerMaid,characterMaid=context.Maid.new(),context.Maid.new()
            watchers[player]=playerMaid;playerMaid:Give(characterMaid)
            local function bind(character)
                characterMaid:Clean()
                task.spawn(function()
                    local root=character:WaitForChild('HumanoidRootPart',10)
                    local humanoid=character:WaitForChild('Humanoid',10)
                    if not enabled or player.Character~=character or not root or not humanoid then return end
                    createLine(player)
                    characterMaid:Give(humanoid.Died:Connect(function() removeLine(player) end))
                end)
            end
            playerMaid:Give(player.CharacterAdded:Connect(bind))
            playerMaid:Give(player.CharacterRemoving:Connect(function() removeLine(player) end))
            playerMaid:Give(player:GetPropertyChangedSignal('Team'):Connect(refreshColors))
            if player.Character then bind(player.Character) end
        end
        local function unwatch(player)
            local playerMaid=watchers[player];watchers[player]=nil
            if playerMaid then playerMaid:Clean() end
            removeLine(player)
        end
        local function start()
            if enabled then return end
            enabled=true;generation+=1;local current=generation
            for _,player in ipairs(players:GetPlayers()) do watch(player) end
            maid:Give(players.PlayerAdded:Connect(watch));maid:Give(players.PlayerRemoving:Connect(unwatch))
            maid:Give(localPlayer:GetPropertyChangedSignal('Team'):Connect(refreshColors))
            task.spawn(function()
                while enabled and generation==current do
                    task.wait(1)
                    if not enabled or generation~=current then break end
                    for player in pairs(watchers) do
                        local line=lines[player]
                        if not line or not line.beam.Parent then createLine(player) end
                    end
                end
            end)
        end
        local function stop()
            if not enabled then return end
            enabled=false;generation+=1;maid:Clean()
            for player,playerMaid in pairs(watchers) do watchers[player]=nil;playerMaid:Clean() end
            for player in pairs(lines) do removeLine(player) end
        end
        context.maid:Give(stop)
        local group=ui.group('Character','Character Lines','Right')
        group:AddToggle('characterlines',{text='Character Enemy/Team Line',tip='Show colored beams to enemies',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddSlider('linethickness',{text='Line Thickness',default=.09,min=.01,max=.5,step=.01,callback=function(value)
            settings.Thickness=tonumber(value) or .09;refreshGeometry()
        end})
        group:AddColorPicker('lineenemycolor',{text='Enemy Line Color',default=settings.Enemy,callback=function(value)
            if runtime.typeof(value)=='Color3' then settings.Enemy=value;refreshColors() end
        end})
        group:AddColorPicker('lineteamcolor',{text='Team Line Color',default=settings.Team,callback=function(value)
            if runtime.typeof(value)=='Color3' then settings.Team=value;refreshColors() end
        end})
        group:AddSlider('linedistance',{text='Line Distance',default=50,min=10,max=200,step=1,callback=function(value)
            settings.Distance=tonumber(value) or 50;refreshGeometry()
        end})
    end
end

end

-- Module: features/configs
modules["features/configs"]=function(__bundleRequire)
-- V53: only Autoexec is exposed; the permanent last-state service remains automatic.
local createLagSwitch=__bundleRequire("features/lag_switch")
return function(runtime)
    return function(context)
        local ui,config,env=context.ui,context.config,context.env
        ui.registerNotify('config','Configs')
        local function notify(message) ui.notify(message,nil,'config') end
        createLagSwitch(runtime)(context)
        local flagPath, sourcePath = config.folder .. '/autoload_exec.txt', config.folder .. '/autoload_source.txt'
        local function read(path)
            if not env.fs or not env.fs.read then return '' end
            local ok, value = pcall(env.fs.read, path)
            return ok and type(value) == 'string' and value:gsub('^%s+', ''):gsub('%s+$', '') or ''
        end
        local function write(path, value)
            if not env.fs or not env.fs.write then return false end
            return config.writeSetting(path,value)
        end
        local source = env.genv.FALSEHUB_SOURCE or ''
        local sourceRead,storedSource=pcall(function() return env.fs.read(sourcePath) end)
        if sourceRead and type(storedSource)=='string' then source=storedSource:gsub('^%s+',''):gsub('%s+$','') end
        local autoexec = ui.group('Configs', 'Autoexec', 'Right')
        autoexec:AddInput(nil, {text = 'Script source (URL or file)', placeholder = 'FalseHub/main.lua  or  https://.../main.lua',
            default = source, noSave = true, callback = function(value) source = tostring(value or '');write(sourcePath,source) end})
        if not config.available() then autoexec:AddLabel('File read/write unavailable: Autoexec cannot store its source.') end
        local queued, didQueue, queuedSource = false, false, nil
        local function queue(quiet, once)
            if not once and queued then return true end
            local queueFunction = env.queue_on_teleport or (runtime.syn and runtime.syn.queue_on_teleport) or runtime.queue_on_teleport
            if not queueFunction then
                if not quiet then notify('This executor does not support queue_on_teleport.') end
                return false
            end
            local trimmed = (source or ''):gsub('^%s+', ''):gsub('%s+$', '')
            if once and trimmed=='' then
                trimmed=tostring(env.genv.FALSEHUB_SOURCE or 'https://raw.githubusercontent.com/jessekkjdda/sterling-remix/main/loader.lua'):gsub('^%s+',''):gsub('%s+$','')
            end
            if trimmed == '' then
                if not quiet then notify('Enter the script source first.') end
                return false
            end
            if didQueue and queuedSource==trimmed then queued=true;return true end
            local action = trimmed:match('^https?://')
                and string.format('pcall(function() loadstring(game:HttpGet(%q))() end)', trimmed)
                or string.format('pcall(function() loadstring(readfile(%q))() end)', trimmed)
            local script = string.format('      repeat task.wait(0.5) until game:IsLoaded()\n      task.wait(1.5)\n      getgenv().FALSEHUB_BASE = %q\n      %s\n    ',
                context.base or '', action)
            local ok, message = pcall(queueFunction, script)
            if not ok then
                if not quiet then notify('Could not queue autoexec: ' .. tostring(message)) end
                return false
            end
            queued = true;didQueue = true;queuedSource=trimmed
            return true
        end
        -- One-shot continuation shares the existing queue and does not change Autoexec preferences.
        context.queueHubOnTeleport=function() return queue(false,true) end
        local toggle
        toggle = autoexec:AddToggle(nil, {text = 'Autoexec', tip = 'Run the hub again in every new lobby', noSave = true,
            default = read(flagPath) == '1', callback = function(enabled)
                if enabled then
                    local trimmed = (source or ''):gsub('^%s+', ''):gsub('%s+$', '')
                    if trimmed == '' then notify('Enter the script source first.');toggle:SetValue(false, true);return end
                    if not write(sourcePath, trimmed) or not write(flagPath, '1') then
                        toggle:SetValue(false,true);notify('Could not save autoexec settings.');return
                    end
                    queued = false
                    if queue(false) then notify('Autoexec enabled: the hub will run again in every new lobby.')
                    else write(flagPath, '');toggle:SetValue(false, true) end
                else write(flagPath, '');queued = true;notify('Autoexec disabled.') end
            end})
        runtime.task.defer(function() if read(flagPath) == '1' then queue(true) end end)
    end
end

end

-- Module: features/corner_body_align
modules["features/corner_body_align"]=function(__bundleRequire)
-- The Sharp coordinator chooses once at the native jump entry, before launch.
-- Heartbeat only releases ownership; it never turns a character already in flight.
local getRotation=__bundleRequire("core/rotation")
return function(runtime)
    local v=runtime.Vector3.new
    local function finite(n)return type(n)=='number'and n==n and math.abs(n)<math.huge end
    local function vector(p)return runtime.typeof(p)=='Vector3'and finite(p.X)and finite(p.Y)and finite(p.Z)end
    local function flat(p)
        if not vector(p)then return end
        local result=v(p.X,0,p.Z);if result.Magnitude>.001 then return result.Unit end
    end
    local function dot(a,b)return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
    return function(context)
        local player,input=context.LP,context.S.UserInputService
        local rotation=getRotation(context)
        local api={applied=0,errors=0,reason='Body alignment inactive'}
        local enabled,focused=false,true
        local provider,onAligned,handlers,jumpModule,entry,blockedOwner
        local claim,locked
        local nextTry=0;local listeners={}
        local function release()
            locked=nil
            local old=claim;claim=nil
            if old then
                local observed=old.humanoid.AutoRotate
                old:release(true)
                local shared=rotation.humanoids[old.humanoid]
                if observed==true and old.humanoid.Parent and(not shared or not shared.winner)then old.humanoid.AutoRotate=true end
            end
        end
        local function blocked(jump)
            if not focused or context.unloaded then return 'Body alignment paused'end
            if type(input.GetFocusedTextBox)=='function'and input:GetFocusedTextBox()then return 'Typing: native body control'end
            local properties=jump.Properties or {};local values=handlers and handlers.Values or {}
            if properties.IsRedirect or properties.IsStrafe or jump.State.IsStrafe
                or player:GetAttribute('Ability_Current')=='RedirectionJump'
                or player:GetAttribute('Modifier_RedirectionJump')==true then return 'Redirection owns this jump'end
            local air=context.ui.toggles.airmove
            if air and air.Value or values.Flags and values.Flags.IgnoreJumpVelocity then return 'Native air ability owns this jump'end
            if player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true then return 'Native serving body control'end
            local states=handlers and handlers.States or {}
            if type(states.IsServing)=='function'and states.IsServing()
                or type(states.IsStunned)=='function'and states.IsStunned()then return 'Native jump unavailable'end
            if values.CurrentMove then return 'Action already started: native body control'end
            if type(states.IsBusy)=='function'and states.IsBusy()then return 'Other action owns this jump'end
        end
        local function enter(jump,baseline,entryPosition)
            release()
            if not enabled or type(jump)~='table'or type(jump.State)~='table'or not jump.Client then return end
            local client=jump.Client;local character=player.Character;local hum,root=client.Humanoid,client.Root
            if client.Character~=character or client.Player~=player or not character or not character.Parent
                or not hum or not hum.Parent or hum.Health<=0 or hum.Sit or not root or not root.Parent or root.Anchored then return end
            -- Run after native validation (including its real Shift alignment), before applyLaunchVelocity.
            -- A yielded/late entry, double jump or already-lifted context cannot turn the body in the air.
            if jumpModule._CachedContext~=jump or jump.State.HasLifted or jump.State.HasLanded
                or hum.FloorMaterial==runtime.Enum.Material.Air or not vector(entryPosition)
                or (root.Position-entryPosition).Magnitude>.05 then api.reason='Airborne entry: wait for next grounded jump';return end
            local reason=blocked(jump)
            if reason then api.reason=reason;return end
            if root.CFrame.UpVector.Y<.95 then api.reason='Unsupported body orientation';return end
            local target=provider and provider()
            local direction=type(target)=='table'and vector(target.position)and flat(target.position-root.Position)
            if not direction then api.reason='Aim at a corner before jumping';return end
            claim=rotation:capture(hum,baseline)
            locked={root=root,humanoid=hum,character=character,jump=jump,target=table.clone(target),direction=direction,clock=runtime.os.clock(),applied=false}
            local ticket=locked
            claim:hold(20,function()
                if not enabled or locked~=ticket or ticket.applied then return end
                -- A retained callback cannot turn the character after a late ownership handoff.
                if jump.State.HasLifted or hum.FloorMaterial==runtime.Enum.Material.Air or blocked(jump)then return end
                root.CFrame=runtime.CFrame.lookAt(root.Position,root.Position+direction)
                ticket.applied=true;api.applied+=1;api.reason='Body aligned '..tostring(target.lane or 'corner')
                if onAligned then onAligned(ticket)end
            end)
            if not ticket.applied then release();api.reason='Another rotation owner has priority'end
        end
        local function uninstall()
            local e=entry;entry=nil
            if not e then return end
            e.dead=true
            if e.module.enterJumpState==e.wrapper then pcall(function()e.module.enterJumpState=e.original end)end
        end
        local function install()
            if entry then
                if entry.module.enterJumpState~=entry.wrapper then
                    blockedOwner=entry.module;uninstall();release();api.reason='Native jump entry owner changed'
                end
                return
            end
            if runtime.os.clock()<nextTry then return end
            nextTry=runtime.os.clock()+.5
            local node=context.S.ReplicatedFirst
            for _,name in {'Controllers','GameController'}do node=node and node:FindFirstChild(name)end
            local function load(module)
                if not module then return end
                local ok,value=pcall(runtime.require,module)
                if ok and type(value)=='table'then return value end
            end
            handlers=load(node and node:FindFirstChild('Handlers'))
            local move=node and node:FindFirstChild('Actions');move=move and move:FindFirstChild('Move')
            local jump=move and move:FindFirstChild('Jump');jumpModule=load(jump)
            local validation=load(jump and jump:FindFirstChild('Validation'))
            if not handlers or not jumpModule or not validation or validation==blockedOwner or type(validation.enterJumpState)~='function'then
                api.reason='Native jump entry unavailable';return
            end
            local e={module=validation,original=validation.enterJumpState,dead=false}
            e.wrapper=function(jump,...)
                if e.dead or not enabled then return e.original(jump,...)end
                local hum=type(jump)=='table'and jump.Client and jump.Client.Humanoid
                local root=type(jump)=='table'and jump.Client and jump.Client.Root
                local shared=hum and rotation.humanoids[hum]
                local baseline=shared and shared.original
                if baseline==nil and hum then baseline=hum.AutoRotate end
                local position=root and root.Position
                local result=table.pack(e.original(jump,...))
                local ok,message=pcall(enter,jump,baseline,position)
                if not ok then api.errors+=1;api.lastError=tostring(message);release();api.reason='Body alignment unavailable'end
                return table.unpack(result,1,result.n)
            end
            local ok=pcall(function()validation.enterJumpState=e.wrapper end)
            if ok then entry=e;api.reason='Aim at a corner before the next jump'
            else e.dead=true;api.reason='Native jump entry is read-only'end
        end
        function api.Selection()
            if not enabled or context.unloaded or not focused or not locked or not locked.applied or not entry or entry.dead or entry.module.enterJumpState~=entry.wrapper then return end
            -- Passive checks only: this is also called from the native RPC hook.
            local jump=locked.jump;local properties=jump.Properties or {};local values=handlers and handlers.Values or {}
            local air=context.ui.toggles.airmove;local hum,root=locked.humanoid,locked.root
            if jumpModule._CachedContext~=jump or jump.State.HasLanded or properties.IsRedirect or properties.IsStrafe or jump.State.IsStrafe
                or values.Flags and values.Flags.IgnoreJumpVelocity or values.CurrentMove and values.CurrentMove~='Spike'
                or air and air.Value or hum.AutoRotate==true or hum.Health<=0 or hum.Sit
                or not root.Parent or root.Anchored or player.Character~=locked.character then return end
            local shared=rotation.humanoids[hum];local look=flat(root.CFrame.LookVector)
            if not shared or shared.winner~=claim or not look or dot(look,locked.direction)<math.cos(math.rad(5))then return end
            return locked
        end
        function api.Step()
            if not enabled then return end
            local ok,message=pcall(function()
                install()
                if locked and(not api.Selection()or not focused or context.unloaded or runtime.os.clock()-locked.clock>4)then
                    release();api.reason='Native body control: wait for next jump'
                end
            end)
            if not ok then api.errors+=1;api.lastError=tostring(message);release();api.reason='Body alignment unavailable'end
        end
        function api.Start(callback,aligned)
            api.Stop();enabled=true;focused=true;provider=callback;onAligned=aligned;nextTry=0;install()
            listeners[#listeners+1]=context.S.RunService.Heartbeat:Connect(api.Step)
            if input.WindowFocusReleased then listeners[#listeners+1]=input.WindowFocusReleased:Connect(function()
                focused=false;release();api.reason='Window unfocused: wait for next jump'
            end)end
            if input.WindowFocused then listeners[#listeners+1]=input.WindowFocused:Connect(function()focused=true end)end
            for _,name in {'Ability_Current','Modifier_RedirectionJump'}do
                listeners[#listeners+1]=player:GetAttributeChangedSignal(name):Connect(function()
                    if player:GetAttribute('Ability_Current')=='RedirectionJump'or player:GetAttribute('Modifier_RedirectionJump')==true then
                        release();api.reason='Redirection owns this jump'
                    end
                end)
            end
        end
        function api.Stop()
            enabled=false;release();uninstall();provider=nil;onAligned=nil
            for _,connection in ipairs(listeners)do connection:Disconnect()end;table.clear(listeners)
            handlers=nil;jumpModule=nil;blockedOwner=nil;nextTry=0;api.reason='Body alignment inactive'
        end
        context.maid:Give(api.Stop)
        return api
    end
end

end

-- Module: features/corner_trajectory
modules["features/corner_trajectory"]=function(__bundleRequire)
-- Free-flight prediction for Auto Corner. All inputs are plain values.
-- Uses the same gravity-first step and spherecast displacement as Common.Physics.
return function(runtime)
    local vector = runtime.Vector3.new
    local abs, sqrt, sin, cos = math.abs, math.sqrt, math.sin, math.cos
    local function finite(n) return type(n)=='number' and n==n and abs(n)<math.huge end
    local function valid(v) return runtime.typeof(v)=='Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z) end
    local api = {}

    function api.predict(origin, flat, speed, pitch, gravity, step, contactY, net)
        local horizontal = speed*cos(pitch)
        if horizontal<=.001 then return nil end
        local velocityY, height, distance, elapsed = speed*sin(pitch), origin.Y, 0, 0
        local blocked = false
        for _=1,math.ceil(12/step)+2 do
            velocityY -= gravity*step
            local castY = (velocityY-1)*step
            local nextDistance = distance+horizontal*step
            local nextHeight = height+velocityY*step
            if net then
                -- Test the expanded collision box over this segment, not only its centre plane.
                local dz=flat.Z*horizontal*step
                if abs(dz)>.000001 then
                    local z0=origin.Z+flat.Z*distance
                    local z1=z0+dz
                    local near=net.z-(dz>0 and net.halfDepth or -net.halfDepth)
                    if (near-z0)/dz>=0 and (near-z0)/dz<=1 then
                        local fraction=(near-z0)/dz
                        local x=origin.X+flat.X*(distance+horizontal*step*fraction)
                        if abs(x-net.x)<=net.halfWidth and height+castY*fraction<=net.top then blocked=true end
                    elseif math.min(z0,z1)<=net.z+net.halfDepth and math.max(z0,z1)>=net.z-net.halfDepth then
                        local x=origin.X+flat.X*distance
                        if abs(x-net.x)<=net.halfWidth and math.min(height,height+castY)<=net.top then blocked=true end
                    end
                end
            end
            if castY<0 and height+castY<=contactY then
                local fraction=math.clamp((contactY-height)/castY,0,1)
                local reach=distance+horizontal*step*fraction
                return {distance=reach,time=elapsed+step*fraction,blocked=blocked,
                    position=vector(origin.X+flat.X*reach,contactY,origin.Z+flat.Z*reach)}
            end
            height, distance, elapsed = nextHeight, nextDistance, elapsed+step
            if elapsed>12 then break end
        end
        return nil
    end

    function api.solve(origin, target, speed, gravity, step, net)
        if not valid(origin) or not valid(target) or not finite(speed) or speed<1 or speed>600
            or not finite(gravity) or gravity<=0 or not finite(step) or step<=0 then return nil end
        step=math.clamp(step,1/240,1/15)
        if origin.Y<=target.Y+.001 then return nil end
        local dx,dz=target.X-origin.X,target.Z-origin.Z
        local distance=sqrt(dx*dx+dz*dz)
        if distance<.01 then return nil end
        local flat=vector(dx/distance,0,dz/distance)
        -- Search both branches. A low arc can hit the net; its higher counterpart may clear it.
        local previousPitch=math.rad(-85)
        local previous=api.predict(origin,flat,speed,previousPitch,gravity,step,target.Y,nil)
        local solutions={}
        for degrees=-83,85,2 do
            local pitch=math.rad(degrees)
            local current=api.predict(origin,flat,speed,pitch,gravity,step,target.Y,nil)
            if previous and current and (previous.distance-distance)*(current.distance-distance)<=0 then
                local lo,hi=previousPitch,pitch
                local increasing=current.distance>=previous.distance
                for _=1,30 do
                    local middle=(lo+hi)*.5
                    local result=api.predict(origin,flat,speed,middle,gravity,step,target.Y,nil)
                    if not result then break end
                    if (result.distance<distance)==increasing then lo=middle else hi=middle end
                end
                local angle=(lo+hi)*.5
                local result=api.predict(origin,flat,speed,angle,gravity,step,target.Y,net)
                if result and not result.blocked and abs(result.distance-distance)<.01 then
                    result.direction=vector(flat.X*cos(angle),sin(angle),flat.Z*cos(angle))
                    result.pitch=angle;result.target=target
                    solutions[#solutions+1]=result
                end
            end
            previousPitch,previous=pitch,current
        end
        table.sort(solutions,function(a,b) return a.time<b.time end)
        return solutions[1]
    end
    return api
end

end

-- Module: features/corner_tsh_model
modules["features/corner_tsh_model"]=function(__bundleRequire)
-- Empirical normal TSH flight model. Only aggregate coefficients are embedded.
-- Trained on 153 controlled normal contacts; this is not the private server formula.
-- Charge/tilt/contact/net geometry are continuous; key names are never used.
return function(runtime)
    local v=runtime.Vector3.new
    local horizontal={100.47020068676,52.900270087784,13.461184328826,7.0609329810657,9.142421436978,-8.8405615801805,-1.6268112363878,1.5977251908338,-6.8252199842536,4.7199202770799,15.63349034493,2.6554492186485,0.12505907147479,-0.87561398573476,-3.0180066114597}
    local vertical={-44.370197731785,-1.0963245834398,9.5360448622114,0.55737135454685,-3.580256605888,6.2384309973909,5.1692658776155,-5.75342423672,-10.941097993635,1.4360537973392,21.372312477857,1.5913362396518,0.80163647759752,-0.2958089553357,-3.7221211903285}
    local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
    local api={}
    function api.isTsh(style)
        return type(style)=='string' and (style=='TimeskipShoyo' or string.match(style,'^TimeskipShoyo[234]$')~=nil)
    end
    function api.gravity(base,charge)
        if not finite(base) or base<=0 or not finite(charge) then return nil end
        -- The measured domain is base gravity 17; do not extrapolate to modifiers.
        if math.abs(base-17)>.001 or charge<-.1 or charge>1.05 then return nil end
        return 17+61.2*math.clamp(charge,0,1)
    end
    function api.predict(charge,tiltZ,contact,height,netDistance)
        if not finite(charge) or charge<-.1 or charge>1.05 or not finite(tiltZ) or math.abs(tiltZ)>1.001
            or runtime.typeof(contact)~='Vector3' or not finite(contact.X) or not finite(contact.Y) or not finite(contact.Z)
            or math.abs(contact.X)>7.5 or contact.Y<-.5 or contact.Y>8.5 or math.abs(contact.Z)>7.5
            or not finite(height) or height<14 or height>24 or not finite(netDistance) or netDistance<4 or netDistance>52 then return nil end
        local q=math.clamp(charge,0,1)
        local h,d,s=height/30,netDistance/30,height/netDistance
        local terms={1,q,tiltZ,q*tiltZ,s,q*s,s*s,q*s*s,h,q*h,d,q*d,contact.X/6,contact.Y/6,contact.Z/6}
        local x,y=0,0
        for i=1,#terms do x+=terms[i]*horizontal[i];y+=terms[i]*vertical[i] end
        if not finite(x) or not finite(y) or x<50 or x>260 or y< -130 or y>50 then return nil end
        return x,y
    end
    return api
end

end

-- Module: features/data
modules["features/data"]=function(__bundleRequire)
-- Initializer 568; confirmation 1128; rollback 1127/5524.
local createAutoSpin=__bundleRequire("features/data_auto_spin")
return function(runtime)
    return function(context)
        local ui = context.ui
        ui.registerNotify('data', 'Data Rollback')
        local confirmUntil = 0
        local confirmCycle, confirmTask, rollbackButton = 0, nil, nil
        local autoSpin
        local function buttonText(value)
            if rollbackButton and type(rollbackButton.SetText)=='function' then rollbackButton:SetText(value) end
        end
        local function resetConfirmation()
            confirmCycle+=1;confirmUntil=0
            if confirmTask then pcall(runtime.task.cancel,confirmTask);confirmTask=nil end
            buttonText('Rollback & rejoin')
        end
        context.maid:Give(resetConfirmation)
        local function rollback(allowed)
            if allowed and not allowed() then return false,'Cancelled' end
            local remote = context.knit.remote('SettingsService', 'RF', 'UpdateKeybind')
            if not remote then ui.notify('Rollback remote not found', nil, 'data');return false,'Rollback remote not found' end
            -- This is the byte 0x8f, recovered by the original constant decoder.
            local ok, message = pcall(function() remote:InvokeServer('MouseButton1', true, 'Spike\143') end)
            if not ok then runtime.warn('[FalseHub] rollback: ' .. tostring(message)) end
            if allowed and not allowed() then return false,'Cancelled' end
            local joined,reason=pcall(context.S.TeleportService.Teleport,context.S.TeleportService,runtime.game.PlaceId)
            return joined,reason
        end
        local group=ui.group('Main', 'Data', 'Right')
        rollbackButton=group:AddButton({label = 'Data Rollback', text = 'Rollback & rejoin',
            tip = 'Resets your data state and rejoins the game', callback = function()
                if runtime.os.clock() < confirmUntil then resetConfirmation();if autoSpin then autoSpin.cancel() end;rollback()
                else
                    resetConfirmation()
                    confirmUntil = runtime.os.clock() + 5
                    local token=confirmCycle;buttonText('Confirm rollback')
                    confirmTask=runtime.task.delay(5,function()
                        if token~=confirmCycle or runtime.os.clock()<confirmUntil then return end
                        confirmTask=nil;confirmUntil=0;buttonText('Rollback & rejoin')
                    end)
                    ui.notify('Press Data Rollback again within 5s to confirm (you will be teleported).', 5, 'data')
                end
            end})
        autoSpin=createAutoSpin(runtime)(context,group,rollback)
    end
end

end

-- Module: features/data_auto_spin
modules["features/data_auto_spin"]=function(__bundleRequire)
-- Sequential Lucky spins, a strict ten-spin checkpoint, and verified continuation.
local createCatalog=__bundleRequire("features/style_catalog")
local isMobile=__bundleRequire("ui/mobile_device")
return function(runtime)
    return function(context,group,rollback)
        local ui,player=context.ui,context.LP
        local catalog=createCatalog(runtime)(context)
        local active,busy,departing,generation=false,false,false,0
        local toggle,targets,status,timeoutToggle,timeoutAmount;local search=''
        local ledger,slot,deadline,pendingDeadline,nextAt,failures,queued
        local worker;local nextCatalog=0;local catalogSignature
        local resumeChecked=false;local resumeAt=runtime.os.clock()+.25;local resumeDeadline
        local waitAnchor,waitStamp
        local statusText
        local file=(context.config.folder or 'FalseHub')..'/style_auto_spin.json'
        local function text(value) if status and statusText~=value then statusText=value;status:Set(value) end end
        local function fs()
            local files=context.env.fs
            if files and files.read and files.write then return files.read,files.write end
            if type(context.env.fn)=='function' then return context.env.fn('readfile'),context.env.fn('writefile') end
        end
        local function readLedger()
            local read=fs();if type(read)~='function' then return nil end
            local ok,value=pcall(function() return context.S.HttpService:JSONDecode(read(file)) end)
            return ok and type(value)=='table' and value.version==1 and value or nil
        end
        local function save()
            local read,write=fs()
            if type(read)~='function' or type(write)~='function' then return false,'File read/write unavailable' end
            if type(context.config.ensureFolders)=='function' then
                local ok,message=context.config.ensureFolders();if not ok then return false,message end
            end
            local ok,message=pcall(function()
                local body=context.S.HttpService:JSONEncode(ledger)
                assert(write(file,body)~=false,'Checkpoint write failed')
                assert(read(file)==body,'Checkpoint read-back failed')
            end)
            return ok,message
        end
        local function disconnect()
            if worker then worker:Disconnect();worker=nil end
        end
        local function finish(message,found)
            active=false;departing=false;generation+=1;disconnect()
            if ledger then ledger.active=false;ledger.phase=found and 'found' or 'stopped';ledger.found=found;ledger.resume=nil;ledger.wait=nil end
            waitAnchor=nil;waitStamp=nil
            if toggle and toggle.Value then toggle:SetValue(false) end
            if ledger then save() end
            if type(context.config.flush)=='function' then context.config.flush() end
            text(message);ui.notify('Auto Spin: '..message,6,'data')
        end
        local function selection() return targets and type(targets.Value)=='table' and targets.Value or {} end
        local function targetIds() return catalog.targets(selection()) end
        local function timeoutSeconds()
            if not timeoutToggle or timeoutToggle.Value~=true then return 0 end
            local seconds=timeoutAmount and tonumber(timeoutAmount.Value) or 60
            if not seconds or seconds~=seconds or math.abs(seconds)==math.huge then seconds=60 end
            return math.clamp(math.floor(seconds+.5),30,150)
        end
        local function completedBatch()
            waitAnchor=runtime.os.clock();waitStamp=runtime.os.time()
            local seconds=timeoutSeconds()
            ledger.phase=seconds>0 and 'waiting' or 'rollback'
            ledger.wait=seconds>0 and {at=waitStamp,seconds=seconds} or nil
            return save()
        end
        local function waiting(now)
            local seconds=timeoutSeconds()
            if seconds==0 then ledger.wait=nil;ledger.phase='rollback';return false end
            if not waitAnchor then
                local stored=type(ledger.wait)=='table' and ledger.wait.at
                local wall=runtime.os.time()
                local valid=type(stored)=='number' and stored==stored and math.abs(stored)<math.huge and stored<=wall+5
                waitStamp=valid and stored or wall
                waitAnchor=now-math.max(0,wall-waitStamp)
            end
            local remaining=seconds-(now-waitAnchor)
            if remaining<=0 then ledger.wait=nil;ledger.phase='rollback';return false end
            if ledger.phase~='waiting' or type(ledger.wait)~='table' or ledger.wait.seconds~=seconds then
                ledger.phase='waiting';ledger.wait={at=waitStamp,seconds=seconds}
                local ok,message=save();if not ok then finish('Could not save timeout: '..tostring(message));return true end
            end
            text(ledger.count..'/10 — rejoin in '..math.ceil(remaining)..'s...')
            return true
        end
        local function snapshot()
            local controller=context.knit.controller('StyleController')
            if not controller or type(controller.Styles)~='function' or type(controller.CurrentStyleSlot)~='function'
                or type(controller.LuckySpins)~='function' then return nil end
            local ok,value=pcall(function()
                local styles,index,spins=controller.Styles(),controller.CurrentStyleSlot(),controller.LuckySpins()
                if type(styles)~='table' or type(index)~='number' or index<1 or index%1~=0
                    or type(spins)~='number' or spins<0 or spins%1~=0 then return nil end
                if type(styles[index])~='string' or styles[index]=='' then return nil end
                local locks=type(controller.LockedSlots)=='function' and controller.LockedSlots() or {}
                local pending=type(controller.PendingRoll)=='function' and controller.PendingRoll() or nil
                return {styles=styles,index=index,spins=spins,locked=locks and locks[index]==true,
                    pending=type(pending)=='table' and pending.Slot==index and type(pending.Name)=='string' and pending.Name or nil,
                    rolling=controller.IsRolling==true or type(controller.IsSpinning)=='function' and controller.IsSpinning()==true}
            end)
            return ok and value or nil
        end
        local function owned(data,ids)
            for _,id in pairs(data.styles) do if type(id)=='string' and ids[id] then return id end end
            if data.pending and ids[data.pending] then return data.pending end
        end
        local function found(id,source)
            if ledger then ledger.pending=false;ledger.lastResult=id;ledger.foundSource=source or 'game_state' end
            local entry=catalog.byId[id]
            finish('Found '..(entry and entry.name or id)..'. Auto Spin stopped.',id)
        end
        local function finalResult(result)
            if type(result)=='string' then return result~='' and result or nil end
            if type(result)~='table' or #result==0 then return nil end
            local length,count=#result,0
            for key,value in pairs(result) do
                if type(key)~='number' or key<1 or key>length or key%1~=0 or type(value)~='string' or value=='' then return nil end
                count+=1
            end
            return count==length and result[length] or nil
        end
        local function flush()
            if type(context.config.flush)~='function' then return false,'Config persistence unavailable' end
            return context.config.flush()
        end
        local function refresh()
            local remapped={};local rename=false
            for key,value in pairs(selection()) do
                local name=type(key)=='string' and value==true and key or type(value)=='string' and value or nil
                local entry=name and (catalog.byLabel[name] or catalog.byId[name])
                if name then remapped[#remapped+1]={name=name,id=entry and entry.id} end
            end
            local ok=catalog.refresh()
            if ok and targets then
                local signature=table.concat(catalog.labels,'\0')
                if signature~=catalogSignature then
                    catalogSignature=signature;targets:SetValues(catalog.search(search))
                    local values={}
                    for _,saved in ipairs(remapped) do
                        local current=saved.id and catalog.byId[saved.id]
                        local label=current and current.label or saved.name
                        values[label]=true;if label~=saved.name then rename=true end
                    end
                    if rename then targets:SetValue(values) end
                end
            end
            return ok
        end
        local function live(token) return active and toggle.Value==true and generation==token and not context.unloaded end
        local function step()
            if not active or toggle.Value~=true or departing or context.unloaded or context.config.applying then return end
            if context.env.genv and context.env.genv.FALSEHUB_BOOTING then return end
            local token=generation
            local now=runtime.os.clock()
            if now<nextAt then return end
            nextAt=now+.15
            if not catalog.ready then refresh() end
            local data=snapshot()
            if not catalog.ready or not data or type(context.queueHubOnTeleport)~='function' then
                if now>deadline then finish('Style data or rejoin continuation is not ready.')
                else text('Waiting for style data...') end
                return
            end
            local ids=targetIds()
            if not next(ids) then
                -- A restored selection can precede the game's weekly style registry.
                if next(selection()) and now<=deadline then refresh();text('Waiting for selected styles...');return end
                finish('Select at least one available target style.');return
            end
            local existing=owned(data,ids);if existing then found(existing);return end
            if slot and slot~=data.index then finish('Active style slot changed; stopped.');return end
            slot=data.index
            if data.locked then finish('The current style slot is locked.');return end
            if data.rolling then
                if now>deadline then finish('Finish the current manual spin first.') end
                return
            end
            if not queued then
                local ok,message=flush()
                if not ok then finish('Could not save settings: '..tostring(message));return end
                ok=context.queueHubOnTeleport()
                if not ok then finish('Automatic rejoin needs a working teleport queue.');return end
                queued=true
            end
            if not live(token) then return end
            if ledger.pending then
                if data.spins<(ledger.balanceBefore or -1) or data.styles[slot]~=ledger.beforeId then
                    ledger.pending=false
                    local ok,message=save();if not ok then finish(tostring(message));return end
                elseif now>pendingDeadline then
                    finish('Previous spin result is uncertain; stopped without rollback.');return
                else text('Waiting for the previous spin result...');return end
            end
            if ledger.count>=10 or ledger.phase=='rollback' or ledger.phase=='waiting' then
                if waiting(now) then return end
                local ok,message=flush();if not ok then finish('Could not save continuation: '..tostring(message));return end
                local targetList={};for id in pairs(ids) do targetList[#targetList+1]=id end;table.sort(targetList)
                -- Save intent and targets before Teleport can unload this context.
                ledger.phase='rollback';ledger.resume={at=runtime.os.time(),targets=targetList,user=player.UserId}
                ok,message=save();if not ok then finish(tostring(message));return end
                if not live(token) then return end
                departing=true;text(tostring(ledger.count)..'/10 — rollback and rejoin...')
                local worked,result,reason=pcall(rollback,function()
                    if not live(token) then return false end
                    local latest=snapshot()
                    if not latest then finish('Style verification unavailable; rejoin stopped.');return false end
                    local current=targetIds()
                    if not next(current) then finish('No valid targets; rejoin stopped.');return false end
                    local match=owned(latest,ids) or owned(latest,current)
                    if match then found(match);return false end
                    return true
                end)
                if not live(token) then return end
                if not worked or result==false then finish('Rejoin failed: '..tostring(worked and reason or result));return end
                departing=true;ledger.phase='teleporting';save();return
            end
            local remote=context.knit.remote('StyleService','RF','Roll')
            if not remote or not remote.Parent then
                if now>deadline then finish('Style Roll remote is not ready.') end
                return
            end
            if data.spins<=0 then
                if ledger.count>0 then
                    local ok,message=completedBatch();if not ok then finish(tostring(message)) end;return
                end
                finish('No Lucky spins available.');return
            end
            -- Reserve before invoking: reloads cannot submit an eleventh spin in this batch.
            ledger.count+=1;ledger.pending=true;ledger.balanceBefore=data.spins;ledger.beforeId=data.styles[slot]
            local stored,message=save();if not stored then finish('Could not save spin checkpoint: '..tostring(message));return end
            if not live(token) then return end
            text('Lucky spin '..ledger.count..'/10...')
            local before=snapshot();local current=targetIds()
            if not before then finish('Style verification unavailable; stopped without spinning.');return end
            if not next(current) then finish('No valid targets; stopped without spinning.');return end
            local match=owned(before,ids) or owned(before,current)
            if match then ledger.count-=1;found(match);return end
            if before.index~=slot or before.locked or before.rolling then finish('Style state changed; stopped without spinning.');return end
            if before.spins<=0 then
                ledger.count-=1;ledger.pending=false
                if ledger.count>0 then
                    local ok,message=completedBatch();if not ok then finish(tostring(message)) end
                else finish('No Lucky spins available.') end
                return
            end
            local requestIds=ids
            for id in pairs(current) do requestIds[id]=true end
            if not live(token) then return end
            local ok,accepted,result=pcall(remote.InvokeServer,remote,true)
            if not live(token) then return end
            if not ok then finish('Spin result is uncertain: '..tostring(accepted));return end
            if accepted~=true then
                ledger.count-=1;ledger.pending=false
                local saved,errorMessage=save();if not saved then finish(tostring(errorMessage));return end
                local reason=tostring(result or 'Spin rejected')
                local lower=string.lower(reason)
                if lower:find('enough',1,true) and lower:find('spin',1,true) then
                    if ledger.count>0 then
                        local ok,message=completedBatch();if not ok then finish(tostring(message)) end
                    else finish(reason) end
                    return
                end
                failures+=1
                if failures>=5 then finish(reason) else text(reason);nextAt=runtime.os.clock()+.75 end
                return
            end
            failures=0
            -- Native Roll returns an animation sequence. Only its final ID is the result.
            local id=finalResult(result)
            if not id then finish('Unknown spin result; stopped without rollback.');return end
            ledger.pending=false;ledger.lastResult=id
            if requestIds[id] or targetIds()[id] then found(id,'server_result');return end
            if not catalog.get(id) then finish('Unrecognized style result; stopped without rollback.');return end
            local latest=snapshot();local match=latest and (owned(latest,requestIds) or owned(latest,targetIds()))
            if match then found(match);return end
            local saved,errorMessage=save();if not saved then finish(tostring(errorMessage));return end
            if ledger.count==10 then
                local ok,message=completedBatch();if not ok then finish(tostring(message));return end
            end
            nextAt=runtime.os.clock()+.55
            text(ledger.count..'/10 — '..catalog.name(id))
        end
        local function safeStep()
            if busy then return end
            busy=true
            local ok,message=pcall(step)
            busy=false
            if not ok and active then finish('Stopped: '..tostring(message)) end
        end
        local function stop()
            if not active then return end
            active=false;departing=false;generation+=1;disconnect()
            if ledger then ledger.active=false;ledger.phase='stopped';ledger.resume=nil;ledger.wait=nil;save() end
            waitAnchor=nil;waitStamp=nil
            text('Auto Spin stopped.')
        end
        local function start()
            if active or context.unloaded or not toggle or not toggle.Value then return end
            resumeChecked=true
            if busy then
                if toggle then toggle:SetValue(false,true) end
                ui.notify('Auto Spin: wait for the pending result before restarting.',5,'data');return
            end
            local job=tostring(runtime.game.JobId or '')
            if job=='' then finish('Server identity is unavailable; cannot track rejoin batches.');return end
            local previous=readLedger()
            if previous and previous.active==true and previous.job==job and previous.place==runtime.game.PlaceId
                and (previous.phase=='teleporting' or previous.phase=='rollback' and previous.resume~=nil) then
                ledger=previous;finish('Rejoin returned to the same server; stopped to avoid a rejoin loop.');return
            end
            if previous and previous.active==true and previous.job==job and previous.place==runtime.game.PlaceId
                and previous.spinType~='Lucky' and previous.pending then
                ledger=previous;finish('Previous regular spin is uncertain; stopped without rollback.');return
            end
            ledger=previous and previous.active==true and previous.job==job and previous.place==runtime.game.PlaceId and previous or
                {version=1,job=job,place=runtime.game.PlaceId,count=0,pending=false,phase='rolling',spinType='Lucky'}
            if type(ledger.count)~='number' or ledger.count<0 or ledger.count>10 or ledger.count%1~=0 then ledger.count=0;ledger.pending=false end
            if ledger.spinType~='Lucky' then ledger.carriedRegular=ledger.count;ledger.spinType='Lucky' end
            ledger.active=true
            local stored,message=save()
            if not stored then finish('File checkpoint unavailable: '..tostring(message));return end
            active=true;generation+=1;departing=false;slot=nil;failures=0;queued=false
            waitAnchor=nil;waitStamp=nil
            deadline=runtime.os.clock()+20;pendingDeadline=runtime.os.clock()+4;nextAt=0
            worker=context.S.RunService.Heartbeat:Connect(safeStep)
            runtime.task.defer(safeStep)
        end
        toggle=group:AddToggle('dataautospin',{text='Auto Spin',tip='Up to 10 Lucky spins, then rollback/rejoin.',default=false,
            callback=function(value) if value then start() else stop() end end})
        local searchInput,input
        searchInput=group:AddInput('dataautosearch',{text='Search styles',placeholder='Name, ID or rarity',height=24,default='',noSave=true,
            callback=function(value) search=tostring(input and input.Text or value or '');if targets then targets:SetValues(catalog.search(search)) end end})
        targets=group:AddDropdown('dataautotargets',{text='Target styles',placeholder='Select styles',values={},default={},multi=true,preserveSelection=true,
            maxOptions=5,rowHeight=isMobile(runtime) and 32 or 24,scrollbar=true,touchSafe=true,stableOptions=true})
        input=searchInput.control and searchInput.control.Input
        if input then context.maid:Give(input:GetPropertyChangedSignal('Text'):Connect(function()
            search=tostring(input.Text or '');targets:SetValues(catalog.search(search))
        end)) end
        timeoutToggle=group:AddToggle('dataautotimeout',{text='Rejoin timeout',tip='Wait after a batch before rollback/rejoin.',default=false})
        timeoutAmount=group:AddSlider('dataautotimeoutseconds',{text='Timeout (s)',default=60,min=30,max=150,step=1,suffix='s'})
        status=group:AddLabel('Choose styles before enabling.\nUp to 10 Lucky spins per batch.',{id='dataautostatus',compact=true})
        local function resumeAfterRejoin()
            if resumeChecked or context.unloaded or context.config.applying then return end
            if context.env.genv and context.env.genv.FALSEHUB_BOOTING then return end
            local now=runtime.os.clock();if now<resumeAt then return end
            if active or toggle.Value then resumeChecked=true;return end
            local previous=readLedger();local handoff=previous and previous.resume
            if not previous or previous.active~=true or type(handoff)~='table'
                or previous.place~=runtime.game.PlaceId or type(previous.job)~='string' or handoff.user~=player.UserId
                or previous.pending==true or type(previous.count)~='number' or previous.count<1 or previous.count>10 or previous.count%1~=0
                or (previous.phase~='rollback' and previous.phase~='teleporting')
                or type(handoff.at)~='number' or handoff.at~=handoff.at or handoff.at>runtime.os.time()+5
                or runtime.os.time()-handoff.at>3600 or type(handoff.targets)~='table' or #handoff.targets==0 then
                resumeChecked=true;return
            end
            local job=tostring(runtime.game.JobId or '')
            if job=='' then return end
            if job==previous.job then
                resumeChecked=true;ledger=previous;finish('Rejoin returned to the same server; stopped to avoid a rejoin loop.');return
            end
            resumeAt=now+.5;resumeDeadline=resumeDeadline or now+20
            if not refresh() or #catalog.entries==0 then
                if now>resumeDeadline then resumeChecked=true;ledger=previous;finish('Style data is not ready for Auto Spin continuation.') end
                return
            end
            local values=selection();local ids=catalog.targets(values)
            local handoffIds={};for _,id in ipairs(handoff.targets) do if type(id)=='string' then handoffIds[id]=true end end
            local unresolved=false
            for key,value in pairs(values) do
                local name=type(key)=='string' and value==true and key or type(value)=='string' and value or nil
                if name and not catalog.byLabel[name] and not catalog.byId[name] then unresolved=true end
            end
            local compatible=true;for id in pairs(ids) do if not handoffIds[id] then compatible=false;break end end
            local recover=not next(values) or unresolved and compatible
            local complete=true
            if recover then
                values={}
                for _,id in ipairs(handoff.targets) do
                    local entry=type(id)=='string' and catalog.byId[id]
                    if entry then values[entry.label]=true else complete=false end
                end
            end
            if not complete or not next(catalog.targets(values)) then
                if now>resumeDeadline then resumeChecked=true;ledger=previous;finish('Saved target styles are unavailable; Auto Spin stopped.') end
                return
            end
            resumeChecked=true
            -- Touch only this feature's controls, after general config restoration.
            if recover then targets:SetValue(values) end
            text('Resuming Auto Spin after rejoin...');toggle:SetValue(true)
            if type(context.config.flush)=='function' then context.config.flush() end
        end
        context.maid:Give(context.S.RunService.Heartbeat:Connect(function()
            local now=runtime.os.clock()
            if now>=nextCatalog then nextCatalog=now+15;refresh() end
            if not resumeChecked then resumeAfterRejoin() end
        end))
        local remote=context.knit.remote('StyleService','RE','RefreshStyles')
        if remote and remote.Parent and remote.OnClientEvent then context.maid:Give(remote.OnClientEvent:Connect(refresh)) end
        local failed=context.S.TeleportService.TeleportInitFailed
        if failed and type(failed.Connect)=='function' then
            context.maid:Give(failed:Connect(function(who,_,message)
                if who==player and active and departing then finish('Teleport failed: '..tostring(message)) end
            end))
        end
        context.maid:Give(function() active=false;generation+=1;disconnect() end)
        runtime.task.defer(refresh)
        return {catalog=catalog,step=safeStep,cancel=function()
            stop();if toggle.Value then toggle:SetValue(false) end
            if type(context.config.flush)=='function' then context.config.flush() end
        end}
    end
end

end

-- Module: features/desync_rotation_guard
modules["features/desync_rotation_guard"]=function(__bundleRequire)
return function(runtime)
 return function(context)
  local pending,connection;local api={}
  local function grounded(hum)
   if hum.FloorMaterial==runtime.Enum.Material.Air then return false end
   if type(hum.GetState)=='function' then
    local ok,state=pcall(hum.GetState,hum)
    if ok and (state==runtime.Enum.HumanoidStateType.Jumping or state==runtime.Enum.HumanoidStateType.Freefall) then return false end
   end
   return true
  end
  local function stop()
   pending=nil;if connection then connection:Disconnect();connection=nil end
  end
  local function repair()
   local job=pending;if not job then return end
   local character=context.LP.Character
   if not job.humanoid.Parent or character~=job.character then stop();return end
   if runtime.os.clock()<job.after or not grounded(job.humanoid) then return end
   local rotation=context.rotation;local entry=rotation and rotation.humanoids[job.humanoid]
   if entry then
    for claim in pairs(entry.claims) do if claim.active and not claim.released then return end end
   end
   -- This mirrors the supplied native exitJumpState. Manual mouse/shift state is untouched.
   job.humanoid.AutoRotate=entry and entry.original or job.baseline
   stop()
  end
  function api.Mark()
   local character=context.LP.Character;local hum=character and character:FindFirstChildOfClass('Humanoid')
   if not hum or not hum.Parent then return end
   local entry=context.rotation and context.rotation.humanoids[hum]
   local baseline=entry and entry.original
   if baseline==nil then
    -- A native jump temporarily forces false. Normal grounded exit restores true.
    baseline=hum.AutoRotate~=false or not grounded(hum)
   end
   pending={character=character,humanoid=hum,baseline=baseline,after=runtime.os.clock()+.1}
   if not connection then connection=context.S.RunService.Heartbeat:Connect(repair) end
  end
  function api.Finish()
   if pending then pending.after=0;repair() end
  end
  function api.Destroy() api.Finish();stop() end
  context.maid:Give(api.Destroy)
  return api
 end
end

end

-- Module: features/hitbox
modules["features/hitbox"]=function(__bundleRequire)
local createBallHitbox=__bundleRequire("features/ball_hitbox")
return function(runtime)
    return function(context)
        local ui=context.ui
        local controller=createBallHitbox(runtime)(context)
        local palette={}
        for _,entry in {{'Invisible',255,255,255,1},{'White',255,255,255,.3},{'Green',0,255,0,.3},{'Blue',0,0,255,.3},
            {'Red',255,0,0,.3},{'Yellow',255,255,0,.3},{'Purple',128,0,128,.3},{'Orange',255,165,0,.3},{'Pink',255,105,180,.3}}do
            palette[entry[1]]={runtime.Color3.fromRGB(entry[2],entry[3],entry[4]),entry[5]}
        end
        local radius,color=5,'Blue'
        local function restyle()
            local value=palette[color] or palette.Blue;controller.SetStyle(radius,value[1],value[2])
        end
        local group=ui.group('Main','Hitbox Settings','Right')
        local toggle=group:AddToggle('hitboxenable',{text='Enable Hitbox',tip='Keep the helper centered on the native ball',default=false,
            callback=function(value)controller.SetEnabled(value)end})
        group:AddSlider('hitboxsize',{text='Hitbox Size',tip='Reach in studs, the server refuses anything past 20',default=5,min=0,max=20,step=.1,
            callback=function(value)radius=value;restyle()end})
        group:AddDropdown('hitboxcolor',{text='Hitbox Color',values={'Invisible','White','Green','Blue','Red','Yellow','Purple','Orange','Pink'},default='Blue',
            callback=function(value)color=value;restyle()end})
        group:AddButton({text='Remove Hitboxes',label='Remove Hitboxes',callback=function()toggle:SetValue(false)end})
    end
end

end

-- Module: features/jersey
modules["features/jersey"]=function(__bundleRequire)
local createVisualSelector=__bundleRequire("features/visual_selector")
-- Initializer 660; helpers 1543-1554 and 5838-5839.
return function(runtime)
    return function(context)
        local S,ui,items,inventory,player=context.S,context.ui,context.items,context.inventory,context.LP
        ui.registerNotify('jersey','Jersey Changer')
        local state={auto=false,jersey='DragonTuxedoJersey',team=nil}
        local backups=setmetatable({},{__mode='k'})
        local maid=context.Maid.new()
        local function isJersey(object)
            return object.Name=='JerseyFront' or object.Name=='JerseyBack' or object:IsA('Clothing') or object:IsA('ShirtGraphic')
        end
        local function teamName(character)
            local shirt=character:FindFirstChildOfClass('Shirt')
            local assets=S.ReplicatedStorage:FindFirstChild('Assets')
            local jerseys=assets and assets:FindFirstChild('Jersey')
            if not shirt or not jerseys then return nil end
            for _,team in ipairs(jerseys:GetChildren()) do
                for _,variant in ipairs(team:GetChildren()) do
                    local template=variant:FindFirstChild('Shirt')
                    if template and template:IsA('Shirt') and template.ShirtTemplate==shirt.ShirtTemplate then return variant.Name end
                end
            end
            return nil
        end
        local function clear(character)
            for _,object in ipairs(character:GetChildren()) do
                if object.Name=='_jerseyInstances' or isJersey(object) then object:Destroy() end
            end
        end
        local function restore()
            local character=player.Character
            local saved=character and backups[character]
            if saved then
                clear(character)
                for _,object in ipairs(saved) do
                    local copy=object:Clone()
                    if copy:IsA('SurfaceGui') then copy.Adornee=character:FindFirstChild('UpperTorso') end
                    copy.Parent=character
                end
                backups[character]=nil
            end
            state.team=nil
        end
        local function apply(id)
            local character=player.Character
            if not character or not character:FindFirstChild('UpperTorso') then return false end
            local ok,module=pcall(function() return runtime.require(S.ReplicatedStorage.Tools.Jersey) end)
            if not ok or type(module)~='table' or not module.set then return false end
            if not backups[character] then
                local saved={}
                for _,object in ipairs(character:GetChildren()) do
                    if isJersey(object) then saved[#saved+1]=object:Clone() end
                end
                backups[character]=saved
            end
            state.team=state.team or teamName(character)
            local applied,err=pcall(module.set,{Player=player,Character=character,Id=id or state.jersey,TeamName=state.team})
            if not applied then runtime.warn('[FalseHub] jersey apply failed: '..tostring(err));return false end
            state.team=state.team or teamName(character)
            return true
        end
        local function setAuto(value)
            if state.auto==value then return end
            state.auto=value
            if value then
                apply(state.jersey)
                maid:Give(player.CharacterAdded:Connect(function(character)
                    state.team=nil
                    if character:WaitForChild('UpperTorso',10) and state.auto then runtime.task.wait(1);apply(state.jersey) end
                end))
            else maid:Clean();restore() end
        end
        context.maid:Give(function() maid:Clean() end)
        inventory.painter('Jersey',function(id)
            state.team=nil
            if id then state.jersey=id;runtime.task.spawn(apply,id)
            else
                state.jersey=inventory.realEquipped.Jersey or 'DragonTuxedoJersey'
                if state.auto then runtime.task.spawn(apply,state.jersey) else runtime.task.spawn(restore) end
            end
        end)
        local group=ui.group('Visuals','Jersey Changer','Right')
        local select=createVisualSelector(runtime)(context,group,'jerseyselect',{searchId='jerseysearch',searchText='Search jerseys',text='Select Jersey',values=items.lists.Jersey,default=items.lists.Jersey[1] or state.jersey,
            callback=function(value)
                if not value then return end
                state.jersey=value;state.team=nil;ui.notify('Selected Jersey: '..value,nil,'jersey')
                if state.auto then runtime.task.spawn(apply,value) end
            end})
        group:AddToggle('unlockalljerseysinventory',{text='Unlock All Jerseys in Inventory',tip='Local view only. Does not equip or grant ownership.',default=false,
            callback=function(value) inventory.setUnlockJerseys(value) end})
        group:AddToggle('autoapplyjersey',{text='Auto Apply Jersey',tip='Applies the selected jersey (visual only)',default=false,callback=setAuto})
    end
end

end

-- Module: features/jumpesp
modules["features/jumpesp"]=function(__bundleRequire)
-- Initializer 590; helpers 1197-1203 and 5616-5617.
return function(runtime)
    return function(context)
        local ui,player,roster=context.ui,context.LP,context.roster
        local run,players=context.S.RunService,context.S.Players
        local jumping,falling=runtime.Enum.HumanoidStateType.Jumping,runtime.Enum.HumanoidStateType.Freefall
        local name=context.util.randomName();local color=runtime.Color3.fromRGB(255,72,72)
        local entries={};local maid=context.Maid.new();local running=false
        local function remove(player)
            local entry=entries[player]
            if not entry then return end
            entries[player]=nil;pcall(function() entry.hl:Destroy() end)
        end
        local function hide(player)
            local entry=entries[player]
            if entry and entry.hl.Parent and entry.hl.Enabled then entry.hl.Enabled=false end
        end
        local function show(player,character)
            local entry=entries[player]
            if not entry or entry.char~=character or not entry.hl.Parent then
                remove(player)
                local hl=runtime.Instance.new('Highlight')
                hl.Name=name;hl.Adornee=character;hl.FillColor=color;hl.FillTransparency=.72
                hl.OutlineColor=color;hl.OutlineTransparency=0;hl.DepthMode=runtime.Enum.HighlightDepthMode.AlwaysOnTop;hl.Parent=character
                entry={hl=hl,char=character};entries[player]=entry
            end
            if not entry.hl.Enabled then entry.hl.Enabled=true end
        end
        local function step()
            local team=player.Team;local others=roster.others()
            for index=1,#others do
                local other=others[index];local otherTeam=other.Team;local humanoid
                if team and otherTeam and team~=otherTeam then
                    local root,hum=roster.parts(other)
                    if root then humanoid=hum end
                end
                if humanoid then
                    local state=humanoid:GetState()
                    if state==jumping or state==falling then show(other,other.Character) else hide(other) end
                else hide(other) end
            end
        end
        local function stop()
            running=false;maid:Clean()
            for player in pairs(entries) do remove(player) end
        end
        local function start()
            if running then return end
            running=true;local elapsed=0
            maid:Give(run.Heartbeat:Connect(function(dt)
                elapsed+=dt
                if elapsed<1/15 then return end
                elapsed=0;step()
            end))
            maid:Give(players.PlayerRemoving:Connect(remove))
        end
        context.maid:Give(stop)
        ui.group('Main','Jump ESP','Left'):AddToggle('jumpesp',{text='Jump ESP',tip='Highlight enemies while they are jumping',
            callback=function(value) if value then start() else stop() end end})
    end
end

end

-- Module: features/lag_switch
modules["features/lag_switch"]=function(__bundleRequire)
-- V55: real-packet companion bridge. No IncomingReplicationLag writes and no fabricated ping.
return function(runtime)
 return function(context)
  local ui=context.ui;local group=ui.group('Configs','Lag Switch','Left')
  local folder=context.config.folder or 'FalseHub'
  local requestPath=folder..'/lag_switch_request.json';local statusPath=folder..'/lag_switch_status.json'
  local session=context.tag or 'sterling';local enabled,dead=false,false
  local toggle,label,connection;local nextPoll=0;local lastNonce
  local env=context.env
  local read=env.fs and env.fs.read or env.fn and env.fn('readfile')
  local write=env.fs and env.fs.write or env.fn and env.fn('writefile')
  local function finite(value) return type(value)=='number' and value==value and math.abs(value)<math.huge end
  local function decode(path)
   if type(read)~='function' then return nil end
   local ok,result=pcall(function() return context.S.HttpService:JSONDecode(read(path)) end)
   return ok and type(result)=='table' and result or nil
  end
  local function status()
   local value=decode(statusPath)
   if not value or value.version~=1 or value.backend~='windivert' or type(value.nonce)~='string' or #value.nonce<8 then return nil end
   if not finite(value.updated_at) or math.abs(runtime.os.time()-value.updated_at)>3 then return nil end
   return value
  end
  local function ping()
   local ok,value=pcall(function()
    local item=context.S.Stats.Network.ServerStatsItem['Data Ping']
    local good,number=pcall(item.GetValue,item)
    if good and finite(number) then return number end
    return tonumber(tostring(item:GetValueString()):match('[%d]+%.?[%d]*'))
   end)
   return ok and finite(value) and value>=0 and value or nil
  end
  local function publish(value,info,measured)
   if type(write)~='function' then return false end
   if not value then
    local current=decode(requestPath)
    if current and current.session~=session then return true end
   end
   local ok,result=pcall(function()
    local body={version=1,session=session,nonce=info and info.nonce or lastNonce,enabled=value==true,
     ping_ms=measured or 0,threshold_ms=100,target_ms=250,updated_at=runtime.os.time()}
    return write(requestPath,context.S.HttpService:JSONEncode(body))
   end)
   return ok and result~=false
  end
  local function text(value) if label then label:Set(value) end end
  local function stop()
   enabled=false;if connection then connection:Disconnect();connection=nil end
   publish(false,nil,0)
  end
  local function fail(message)
   stop();text(message)
   if toggle and toggle.Value then toggle:SetValue(false,true) end
   ui.notify('Lag Switch: '..message,nil,'config')
  end
  local function step()
   if not enabled or dead or context.unloaded or runtime.os.clock()<nextPoll then return end
   nextPoll=runtime.os.clock()+.25
   local info=status()
   if not info or info.ready~=true then fail(info and tostring(info.message or 'Packet controller is not ready') or 'Start the external Windows packet controller from the ZIP.');return end
   local measured=ping();if not measured then fail('Real Data Ping is unavailable.');return end
   lastNonce=info.nonce
   if not publish(true,info,measured) then fail('Could not communicate with the Windows packet controller.');return end
   local description=tostring(info.message or 'Monitoring network'):sub(1,160)
   text(string.format('Ping: %.0f ms\n%s',measured,description))
  end
  local function setEnabled(value)
   value=value==true;if dead or value==enabled then return end
   if not value then stop();text('Windows packet controller required');return end
   if type(read)~='function' or type(write)~='function' then fail('This executor cannot communicate with the Windows packet controller.');return end
   if type(context.config.ensureFolders)=='function' then context.config.ensureFolders() end
   local info=status()
   if not info or info.ready~=true then fail(info and tostring(info.message or 'Packet controller is not ready') or 'Start the external Windows packet controller from the ZIP.');return end
   enabled=true;nextPoll=0;lastNonce=info.nonce
   connection=context.S.RunService.Heartbeat:Connect(step);step()
  end
  toggle=group:AddToggle('lagswitch',{text='Lag Switch',tip='Real UDP delay through the optional Windows packet controller; requires external setup, not a replication-only delay',default=false,callback=setEnabled})
  label=group:AddLabel('Windows packet controller required')
  context.maid:Give(function() if dead then return end;stop();dead=true end)
 end
end

end

-- Module: features/maxserve
modules["features/maxserve"]=function(__bundleRequire)
-- Initializer 595; lifecycle 1229-1230; argument replacement 1231.
return function(runtime)
    return function(context)
        local ui = context.ui
        ui.registerNotify('maxserve', 'Max Serve')
        local remove
        local function hook(...)
            local count = select('#', ...)
            local args = table.pack(...)
            args[2] = 5
            return 'args', table.unpack(args, 1, count < 2 and 2 or count)
        end
        local function enabled(value)
            if value and not remove then
                local remote = context.knit.remote('GameService', 'RF', 'Serve')
                if not remote then ui.notify('Max Serve: remote not found', nil, 'maxserve');return end
                remove = context.hooks.add(remote, 'InvokeServer', hook)
                if not remove then ui.notify('Max Serve: hooks are not available on this executor', nil, 'maxserve') end
            elseif not value and remove then remove();remove = nil end
        end
        context.maid:Give(function() if remove then remove();remove = nil end end)
        ui.group('Main', 'Max Serve', 'Left'):AddToggle('maxserve',
            {text = 'Max Serve', tip = 'Max serve power', callback = enabled})
    end
end

end

-- Module: features/movement
modules["features/movement"]=function(__bundleRequire)
-- Initializer 646; helpers 1466-1481 and 5809-5816.
local createDesyncGuard=__bundleRequire("features/desync_rotation_guard")
local createAkariDash=__bundleRequire("features/akari_dash")
return function(runtime)
    local vector=runtime.Vector3.new
    return function(context)
        local ui,player=context.ui,context.LP
        local storage,workspace=context.S.ReplicatedStorage,context.S.Workspace
        local input=runtime.game:GetService('UserInputService')
        local run=runtime.game:GetService('RunService');local tween=runtime.game:GetService('TweenService')
        local first=runtime.game:GetService('ReplicatedFirst')
        ui.registerNotify('movement','Movement')
        local desyncGuard=createDesyncGuard(runtime)(context)
        local akariDash=createAkariDash(runtime)(context)
        local desyncGeneration=0
        local assets={};local desyncConnection
        local diveState={charge=1,aim=false};local diveController,originalDive,installedDive,metadata
        local lead={on=false};local lastLead=0;local leadConnection,leadController,leadFloat
        local dashState={on=false};local lastDash=0;local dashFloat
        local function asset(name)
            local found=assets[name]
            if found and found.Parent then return found end
            local folder=storage:FindFirstChild('Assets');local effects=folder and folder:FindFirstChild('Effects')
            found=effects and effects:FindFirstChild(name);assets[name]=found;return found
        end
        local function setDesync(value)
            if value and not desyncConnection then
                desyncGeneration+=1;local generation=desyncGeneration
                desyncConnection=input.JumpRequest:Connect(function()
                    local character=player.Character
                    runtime.task.wait(.03)
                    if not desyncConnection or desyncGeneration~=generation or context.unloaded or player.Character~=character then return end
                    local remote=context.knit.remote('BallService','RE','DoMove');local fire=context.env.firesignal or runtime.firesignal
                    if remote and fire then
                        desyncGuard.Mark()
                        pcall(fire,remote.OnClientEvent,'Spike',false,false)
                    end
                end)
            elseif not value and desyncConnection then
                desyncGeneration+=1;desyncConnection:Disconnect();desyncConnection=nil;desyncGuard.Finish()
            end
        end
        local function nearest(position)
            local selected,distance=nil,math.huge
            for _,ball in ipairs(workspace:GetChildren()) do
                if ball:IsA('Model') and ball.Name:match('^CLIENT_BALL_%d+$') then
                    local part=ball.PrimaryPart or ball:FindFirstChildWhichIsA('BasePart',true)
                    if part then local current=(part.Position-position).Magnitude;if current<distance then distance=current;selected=part end end
                end
            end
            return selected
        end
        local function getMetadata()
            if metadata then return metadata end
            local ok,module=pcall(function() return runtime.require(storage.Content.Style.Kimiro.Special) end)
            if ok and type(module)=='table' and type(module.Metadata)=='table' then metadata=module.Metadata end
            return metadata
        end
        local function diveEffect(strong)
            local character=player.Character
            if not character or not character.PrimaryPart then return end
            local module=asset('SuperDive')
            if module then pcall(function() runtime.task.spawn(runtime.require(module),character,{IsStrong=strong}) end) end
        end
        local function dive(self,options,...)
            local charge=math.clamp(diveState.charge,0,1);local info=getMetadata();local aim
            if diveState.aim then
                local character=player.Character;local root=character and character:FindFirstChild('HumanoidRootPart')
                local part=root and nearest(root.Position)
                if part then local delta=vector(part.Position.X-root.Position.X,0,part.Position.Z-root.Position.Z);if delta.Magnitude>.01 then aim=delta.Unit end end
            end
            if info then
                options=type(options)=='table' and options or {}
                options.MaxForce=info.MaxForce;options.TimeScale=info.TimeScale;options.StretchSpeedFactor=info.StretchSpeedFactor
                options.EasingStyle=info.EasingStyle;options.Debounce=info.Debounce
                if runtime.typeof(info.Power)=='NumberRange' then
                    local power=info.Power.Min+(info.Power.Max-info.Power.Min)*charge
                    if aim then options.Target=aim*power
                    elseif not options.Target then
                        local character=player.Character;local humanoid=character and character:FindFirstChildOfClass('Humanoid')
                        local move=humanoid and humanoid.MoveDirection or vector(0,0,0)
                        if move.Magnitude<.5 and character then move=character:GetPivot().LookVector end
                        local flat=vector(move.X,0,move.Z);if flat.Magnitude>.01 then options.Target=flat.Unit*power end
                    end
                end
            elseif aim and type(options)=='table' and runtime.typeof(options.Target)=='Vector3' then options.Target=aim*options.Target.Magnitude end
            local result=originalDive(self,options,...)
            if result~=nil then diveEffect(charge>=.5) end
            return result
        end
        local function setDive(value)
            if value and not installedDive then
                local controller=context.knit.controller('GameController')
                if type(controller)~='table' or type(controller.Dive)~='function' then ui.notify('Kisuki Dive: GameController.Dive not found',nil,'movement');return end
                diveController=controller;originalDive=controller.Dive;installedDive=dive;controller.Dive=dive
            elseif not value and installedDive then
                if diveController.Dive==installedDive then diveController.Dive=originalDive end
                diveController=nil;originalDive=nil;installedDive=nil
            end
        end
        local function stopLead()
            if leadConnection then leadConnection:Disconnect();leadConnection=nil end
            if leadController then pcall(function() leadController.IsBusy:set(false) end);leadController=nil end
        end
        local function leadFeet()
            if not lead.on then return end
            local character=player.Character;local root=character and character.PrimaryPart
            local humanoid=character and character:FindFirstChildOfClass('Humanoid')
            if not root or not humanoid or humanoid.Health<=0 or leadConnection then return end
            if humanoid.FloorMaterial~=runtime.Enum.Material.Air then return end
            local now=runtime.os.clock();if now-lastLead<1.5 then return end;lastLead=now
            local info={Acceleration=-10000,TerminalVelocity=-300,Duration=2};local controller
            pcall(function()
                local module=runtime.require(storage.Content.Ability.LeadFeet)
                if type(module)=='table' and type(module.Metadata)=='table' then info=module.Metadata end
                controller=context.knit.controller('GameController')
                if controller then controller.IsBusy:set(false) end
                runtime.require(storage.Content.Effect):Play('LeadFeetFX')({Player=player})
                runtime.require(first.Controllers.GameController.Actions.Move.Jump).stop()
                if controller then controller.IsBusy:set(true) end
            end)
            leadController=controller
            local expires=runtime.os.clock()+(info.Duration or 2)
            local acceleration,terminal=info.Acceleration or -10000,info.TerminalVelocity or -300
            leadConnection=run.Heartbeat:Connect(function(dt)
                if not root.Parent or humanoid.FloorMaterial~=runtime.Enum.Material.Air or runtime.os.clock()>=expires then stopLead();return end
                local velocity=root.AssemblyLinearVelocity
                root.AssemblyLinearVelocity=vector(velocity.X,math.max(velocity.Y+acceleration*dt,terminal),velocity.Z)
            end)
        end
        local function dash()
            if not dashState.on then return end
            local now=runtime.os.clock();if now-lastDash<.1 then return end;lastDash=now
            local character=player.Character;local root=character and character:FindFirstChild('HumanoidRootPart')
            if not root then return end
            local distance,direction=10,nil;local part=nearest(root.Position)
            if part then
                local delta=vector(part.Position.X-root.Position.X,0,part.Position.Z-root.Position.Z)
                if delta.Magnitude>.01 then direction=delta.Unit;distance=math.clamp(delta.Magnitude-1,0,16) end
            end
            if not direction then
                local camera=workspace.CurrentCamera;local look=camera and camera.CFrame.LookVector or root.CFrame.LookVector
                local flat=vector(look.X,0,look.Z);if flat.Magnitude<.01 then return end;direction=flat.Unit
            end
            pcall(function() runtime.require(storage.Content.Effect):Play('KuraiDashFX')({Player=player,Direction=direction}) end)
            tween:Create(root,runtime.TweenInfo.new(.2,runtime.Enum.EasingStyle.Linear),{
                CFrame=runtime.CFrame.new(root.Position+direction*distance)*runtime.CFrame.Angles(0,math.rad(root.Orientation.Y),0)
            }):Play()
        end
        local function float(button,config,value)
            if value and not button then button=context.floatbtn.new(config)
            elseif button then button:SetVisible(value) end
            return button
        end
        context.maid:Give(function() setDesync(false);setDive(false);stopLead() end)
        local group=ui.group('Main','Movement','Right')
        group:AddToggle('desync',{text='Desync',tip='Desync movement',callback=setDesync})
        group:AddToggle('kisukidive',{text='Kisuki Dive',tip='Kisuki super dive',callback=setDive})
        group:AddSlider('kisukicharge',{text='Dive Charge',tip="Lerps Kimiro's real 19.5-45 power range, past 0.5 the FX go strong",default=1,min=0,max=1,rounding=2,callback=function(value) diveState.charge=value end})
        group:AddToggle('kisukiaim',{text='Auto Aim Dive',tip='Aims the Kisuki dive at the nearest ball (needs Kisuki Dive on)',callback=function(value) diveState.aim=value end})
        group:AddToggle('akaridash',{text='Akari Dash (Legacy)',tip='Legacy custom dash movement',callback=function(value)
            local own=ui.toggles.akaridash;if own and own.Value~=value then return end
            if value then local other=ui.toggles.akarinativedash;if other and other.Value then other:SetValue(false)end end
            dashState.on=value;dashFloat=float(dashFloat,{name='AkariDash',text='Dash',color=runtime.Color3.fromRGB(255,200,0),pos=runtime.UDim2.new(.15,-25,.8,-25),onClick=dash},value)
        end})
        group:AddKeybind('akaridashbind',{text='Akari Dash key',default='F',callback=dash})
        group:AddToggle('akarinativedash',{text='Akari Dash Aim',tip='Show a small draggable AIM button to switch automatic dash aiming ON/OFF; use the normal game ability button to dash',default=false,callback=function(value)
            local own=ui.toggles.akarinativedash;if own and own.Value~=value then return end
            if value then
                local other=ui.toggles.akaridash;if other and other.Value then other:SetValue(false)end
            end
            if not akariDash.SetEnabled(value) and own then own:SetValue(false)end
        end})
        group:AddToggle('leadfeet',{text='Lead Feet',tip="Slams you down at the ability's own -10000 acceleration",callback=function(value)
            lead.on=value;if not value then stopLead() end
            leadFloat=float(leadFloat,{name='LeadFeet',text='LF',color=runtime.Color3.fromRGB(0,255,200),pos=runtime.UDim2.new(.25,-25,.8,-25),onClick=leadFeet},value)
        end})
        group:AddKeybind('leadfeetbind',{text='Lead Feet key',default='G',callback=leadFeet})
    end
end

end

-- Module: features/playercard
modules["features/playercard"]=function(__bundleRequire)
local createVisualSelector=__bundleRequire("features/visual_selector")
-- Initializer 606; helpers 1292-1305 and 5683-5685.
return function(runtime)
    local task=runtime.task
    return function(context)
        local ui,util,items,inventory,player=context.ui,context.util,context.items,context.inventory,context.LP
        ui.registerNotify('card','Player Card Changer')
        local remote=context.knit.remote('PlayerCardService','RE','OnFlashCard')
        local state={changer=false,random=false,card='UltimateChampionPlayerCard',pool={}}
        local maid=context.Maid.new()
        local lastFrame,sending,processing,watching=nil,false,false,false
        local function show()
            if sending or not remote or not context.env.firesignal then return end
            sending=true
            pcall(context.env.firesignal,remote.OnClientEvent,{PlayerCardItemId=state.card,Context={Custom={},PlacementId='ScoredPoint'},Player=player})
            task.wait(.3);sending=false
        end
        local function belongsToPlayer(frame)
            local label=frame:FindFirstChild('Username',true)
            if not label or not label:IsA('TextLabel') then return nil end
            local text=string.upper(label.Text or '')
            if text=='' then return nil end
            if string.find(text,string.upper(player.Name),1,true) then return true end
            local masks=context.protect and context.protect.maskNames() or {}
            for _,mask in ipairs(masks) do if string.find(text,string.upper(mask),1,true) then return true end end
            return false
        end
        local function inspect(frame)
            if frame.Name~='FlashPlayerCardFrame' or processing then return end
            processing=true
            task.spawn(function()
                local mine
                for _=1,12 do
                    if not frame.Parent then break end
                    mine=belongsToPlayer(frame)
                    if mine~=nil then break end
                    task.wait(.05)
                end
                if mine and frame.Parent and lastFrame~=frame then
                    lastFrame=frame
                    if state.random then
                        local card=util.pick(items.lists.PlayerCard,state.pool)
                        if card then state.card=card;ui.notify('Random Card: '..card,nil,'card') end
                    end
                    frame:Destroy();task.wait(.1);show()
                end
                processing=false
            end)
        end
        local function watchPersistent(persistent)
            for _,child in ipairs(persistent:GetChildren()) do inspect(child) end
            maid:Give(persistent.ChildAdded:Connect(inspect))
        end
        local function watchInterface(interface)
            local persistent=interface:FindFirstChild('Persistent')
            if persistent then watchPersistent(persistent) end
            maid:Give(interface.ChildAdded:Connect(function(child) if child.Name=='Persistent' then watchPersistent(child) end end))
        end
        local function watchGui()
            local gui=player:FindFirstChildOfClass('PlayerGui') or player:WaitForChild('PlayerGui')
            if not gui then return end
            local interface=gui:FindFirstChild('Interface')
            if interface then watchInterface(interface) end
            maid:Give(gui.ChildAdded:Connect(function(child) if child.Name=='Interface' then watchInterface(child) end end))
        end
        local function refresh()
            local enabled=state.changer or state.random
            if enabled then
                if not watching then watching=true;task.spawn(watchGui) end
            elseif watching then
                watching=false;maid:Clean();lastFrame=nil;processing=false;sending=false
            end
            inventory.mark('PlayerCard',enabled)
        end
        context.maid:Give(function() maid:Clean() end)
        inventory.painter('PlayerCard',function(id) if id then state.card=id end end)
        local group=ui.group('Visuals','Player Card','Left')
        local select=createVisualSelector(runtime)(context,group,'cardselect',{searchId='cardsearch',searchText='Search player cards',text='Select Player Card',values=items.lists.PlayerCard,default=items.lists.PlayerCard[1] or state.card,
            callback=function(value)
                if not value then return end
                state.card=value;ui.notify('Selected Card: '..value,nil,'card')
                if state.changer then lastFrame=nil;task.spawn(show) else ui.notify('Turn PlayerCard Changer on first',nil,'card') end
            end})
        group:AddToggle('playercard',{text='PlayerCard Changer',default=false,callback=function(value) state.changer=value;refresh() end})
        group:AddToggle('randomcard',{text='Random Card',tip='Pick a random player card every time one appears',default=false,
            callback=function(value) state.random=value;refresh() end})
        local pool=createVisualSelector(runtime)(context,group,'randomcardpool',{searchId='randomcardsearch',searchText='Search random card pool',text='Random Card Pool',tip='Empty means all cards',values=items.lists.PlayerCard,default={},multi=true,
            callback=function(value) state.pool=util.toSet(value) end})
    end
end

end

-- Module: features/protect
modules["features/protect"]=function(__bundleRequire)
-- Initializer 632; state and text/name-tag callbacks 1361-1373, 5699-5703.
return function(runtime)
    return function(context)
        local ui, util, player = context.ui, context.util, context.LP
        ui.registerNotify('protect', 'Custom Protect')
        local state = {enabled = false, name = 'CUSTOM NAME'}
        local oldMasks, tokens = {}, {}
        local forceName = setmetatable({}, {__mode = 'k'})
        local mask, running = nil, false
        local connections = context.Maid.new()
        local function selectedMask()
            if not state.enabled then return nil end
            local value = tostring(state.name or '')
            return value ~= '' and value or 'CUSTOM NAME'
        end
        local function rebuildTokens()
            tokens = {player.Name, string.upper(player.Name)}
            for value in pairs(oldMasks) do tokens[#tokens + 1] = value end
        end
        local watcher = context.TextWatch.new(function(object, text)
            if not mask then return nil end
            if forceName[object] then return mask end
            return util.safeReplace(text, tokens, mask)
        end)
        local function watchCharacter(character)
            runtime.task.spawn(function()
                for _ = 1, 20 do
                    if not character.Parent or not running then break end
                    local nametag = character:FindFirstChild('Nametag', true)
                    local label = nametag and nametag:FindFirstChild('PlayerName', true)
                    if label and label:IsA('TextLabel') then
                        forceName[label] = true
                        watcher:Watch(label)
                        break
                    end
                    runtime.task.wait(0.25)
                end
            end)
        end
        local function start()
            if running then return end
            running = true
            watcher:Start()
            local gui = player:FindFirstChildOfClass('PlayerGui') or player:WaitForChild('PlayerGui')
            if gui then runtime.task.spawn(function() watcher:AddRoot(gui) end) end
            if player.Character then watchCharacter(player.Character) end
            connections:Give(player.CharacterAdded:Connect(function(character) watchCharacter(character) end))
        end
        local function stop()
            if not running then return end
            running = false
            connections:Clean()
            watcher:Stop()
        end
        local function refresh()
            mask = selectedMask()
            if mask then
                oldMasks[mask] = true
                rebuildTokens()
                start()
                watcher:Refresh()
            else stop() end
            pcall(function() ui.window:SetProtectState(mask ~= nil, mask) end)
        end
        context.maid:Give(function() mask = nil;stop() end)
        context.protect = {refresh = refresh, maskNames = function()
            local result = {}
            if mask then result[#result + 1] = mask end
            return result
        end}
        local group = ui.group('Visuals', 'Custom Protect', 'Left')
        local toggle = group:AddToggle('customprotect', {text = 'Enable Protect', tip = 'Mask your username with a custom display name',
            default = false, callback = function(value) state.enabled = value;refresh() end})
        local input = group:AddInput('customprotectname', {text = 'Custom Name', default = state.name, placeholder = 'CUSTOM NAME',
            callback = function(value) state.name = value;if state.enabled then refresh() end end})
        group:AddButton({label = 'Apply now', text = 'Apply', callback = function()
            local value = type(input) == 'table' and input.Value
            if type(value) == 'string' and value ~= '' then state.name = value end
            if state.enabled then refresh();ui.notify('Custom Protect applied', nil, 'protect')
            else ui.notify('Turn the toggle on first', nil, 'protect') end
        end})
        ui.window.OnProtectToggle = function(value) toggle:SetValue(value) end
        refresh()
    end
end

end

-- Module: features/receive_forecast
modules["features/receive_forecast"]=function(__bundleRequire)
-- A forecast only opens the native action. It never grants predicted contact.
local motion=__bundleRequire("features/receive_motion")
return function(runtime)
    local zero=runtime.Vector3.zero
    return function(frame,size,parts,velocity,acceleration,horizon,frameVelocity,eligible)
        if horizon<=0 then return nil end
        acceleration=acceleration or zero;frameVelocity=frameVelocity or zero
        local curved=acceleration.Magnitude>1e-4
        local steps=curved and math.clamp(math.ceil(horizon/.035),2,8) or 1
        local half=size*.5;local first
        local function accepted(start,finish)
            if start>1e-6 and (not eligible or eligible(start)) then return start end
            if not eligible or finish<=1e-6 then return nil end
            -- A geometric entry can precede the native range/team-side window.
            -- Search only inside this contact interval; prediction still cannot hit.
            local count=math.clamp(math.ceil((finish-start)*120),1,24)
            local previous=start
            for index=1,count do
                local time=start+(finish-start)*index/count
                if time>1e-6 and eligible(time) then
                    local low,high=previous,time
                    for _=1,7 do
                        local middle=(low+high)*.5
                        if middle>1e-6 and eligible(middle) then high=middle else low=middle end
                    end
                    return high
                end
                previous=time
            end
            return nil
        end
        for _,part in pairs(parts) do
            local previous=frame:PointToObjectSpace(part.position)
            for index=1,steps do
                local time=horizon*index/steps
                local world=part.position+(velocity-frameVelocity)*time+acceleration*(.5*time*time)
                local current=frame:PointToObjectSpace(world)
                local enter,leave=motion.segment(previous,current,half,part.radius)
                if enter and leave>enter then
                    -- Preserve the current-query rule for an approximation that
                    -- already overlaps at t0. Only a currently ineligible contact
                    -- may search onward to a later legal receive window.
                    if index==1 and enter<=1e-6 and eligible and eligible(0) then break end
                    local start=horizon*(index-1+enter)/steps
                    local finish=horizon*(index-1+leave)/steps
                    if first and start>=first then break end
                    local hit=accepted(start,math.min(finish,first or finish))
                    if hit then first=hit;break end
                    if not eligible then break end
                end
                previous=current
            end
        end
        return first
    end
end

end

-- Module: features/receive_motion
modules["features/receive_motion"]=function(__bundleRequire)
-- Continuous sphere contact with a box, in the box's own coordinates.
-- Each interval between face crossings has a quadratic squared distance.
local motion={}
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
function motion.segment(a,b,half,radius)
    if not finite(radius) or radius<=0 then return nil end
    -- Conservative slab rejection avoids allocations and quadratic work for
    -- trajectories that cannot reach even the rounded box's bounding volume.
    if not finite(a.X) or not finite(a.Y) or not finite(a.Z) or not finite(b.X) or not finite(b.Y) or not finite(b.Z)
        or not finite(half.X) or not finite(half.Y) or not finite(half.Z) or half.X<=0 or half.Y<=0 or half.Z<=0 then return nil end
    if math.min(a.X,b.X)>half.X+radius or math.max(a.X,b.X)<-half.X-radius
        or math.min(a.Y,b.Y)>half.Y+radius or math.max(a.Y,b.Y)<-half.Y-radius
        or math.min(a.Z,b.Z)>half.Z+radius or math.max(a.Z,b.Z)<-half.Z-radius then return nil end
    local p={a.X,a.Y,a.Z};local q={b.X,b.Y,b.Z};local h={half.X,half.Y,half.Z}
    local d={};local cuts={0,1}
    for i=1,3 do
        if not finite(p[i]) or not finite(q[i]) or not finite(h[i]) or h[i]<=0 then return nil end
        d[i]=q[i]-p[i]
        if math.abs(d[i])>1e-10 then
            for _,side in {-1,1} do
                local t=(h[i]*side-p[i])/d[i]
                if t>0 and t<1 then cuts[#cuts+1]=t end
            end
        end
    end
    table.sort(cuts)
    local enter,leave
    for index=1,#cuts-1 do
        local lo,hi=cuts[index],cuts[index+1]
        local middle=(lo+hi)*.5
        local aa,bb,cc=0,0,-radius*radius
        for axis=1,3 do
            local value=p[axis]+d[axis]*middle
            if math.abs(value)>h[axis] then
                local offset=p[axis]-(value>0 and h[axis] or -h[axis])
                aa+=d[axis]*d[axis];bb+=2*d[axis]*offset;cc+=offset*offset
            end
        end
        local first,last
        if aa<1e-16 then
            if cc<=1e-9 then first,last=lo,hi end
        else
            local discriminant=bb*bb-4*aa*cc
            if discriminant>=-1e-9 then
                local root=math.sqrt(math.max(0,discriminant))
                first=math.max(lo,(-bb-root)/(2*aa));last=math.min(hi,(-bb+root)/(2*aa))
                if first>last+1e-9 then first,last=nil,nil end
            end
        end
        if first then enter=enter or math.clamp(first,0,1);leave=math.clamp(last,0,1) end
    end
    return enter,leave
end
return motion

end

-- Module: features/receive_native
modules["features/receive_native"]=function(__bundleRequire)
-- Native Set/Bump adapter; continuous contacts and charge apply only to owned auto actions.
local motion=__bundleRequire("features/receive_motion")
local createTurn=__bundleRequire("features/receive_turn")
local createForecast=__bundleRequire("features/receive_forecast")
local createPerformance=__bundleRequire("core/performance")
return function(runtime)
    return function(context)
        local services,player=context.S,context.LP
        local workspace,storage=services.Workspace,services.ReplicatedStorage
        local api={move='Set',predictTurns=true,timingMode='Adaptive',stats={queries=0,candidate_passes=0,broad_skips=0,shape_builds=0,prepared=0,contacts=0,lead_ms=0,frame_polls=0,frame_poll_fallbacks=0}}
        local turns=createTurn(runtime)
        local forecast=createForecast(runtime)
        local performance=createPerformance(runtime)
        local dependencies,loading,nextTry,epoch=nil,false,0,0
        local probe,params
        local filterBalls,querySet,querySeen={},{},{}
        local shapes={}
        local sampleWork,nearWork={},{}
        local history={}
        local configs=setmetatable({},{__mode='k'})
        local contexts=setmetatable({},{__mode='k'})
        local tickets={}
        local installation,closed=nil,false
        local debugInfo=(runtime.debug or debug).info
        local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
        local function vector(v) return runtime.typeof(v)=='Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z) end
        local function find(root,names)
            local node=root
            for _,name in ipairs(names) do node=node and node:FindFirstChild(name) end
            return node
        end
        local function requireAt(root,names)
            local node=find(root,names)
            assert(node,'Native receive dependency is not ready')
            return runtime.require(node)
        end
        local function resolve()
            if dependencies then return dependencies end
            local now=runtime.os.clock()
            if loading or now<nextTry then return nil end
            loading=true;nextTry=now+1
            local ok,value=pcall(function()
                local controller=find(services.ReplicatedFirst,{'Controllers','GameController'})
                assert(controller,'GameController is not ready')
                local result={
                    hitbox=requireAt(storage,{'Tools','Hitbox'}),
                    tilt=requireAt(storage,{'Tools','TiltJoint'}),
                    physics=requireAt(storage,{'Common','Physics'}),
                    state=requireAt(storage,{'Common','State'}),
                    handlers=requireAt(controller,{'Handlers'}),
                    orchestrator=requireAt(controller,{'Actions','Move','DoMove','Orchestrator'}),
                    client=requireAt(controller,{'Actions','Move','DoMove','ClientHitbox'}),
                    config=requireAt(storage,{'Configuration','Game'}),
                }
                result.special=context.knit.controller('SpecialController')
                result.controller=context.knit.controller('GameController')
                result.balls=context.knit.controller('BallController')
                assert(result.special and type(result.hitbox.get)=='function'
                    and type(result.physics.canInteract)=='function'
                    and type(result.orchestrator.isOnCooldown)=='function','Native receive is not ready')
                return result
            end)
            loading=false
            if ok then dependencies=value end
            return dependencies
        end
        local function aliveRoot(character)
            local root=character and character.PrimaryPart
            return root and root.Parent and root or nil
        end
        function api.ready(character)
            local d=resolve();if not d or not aliveRoot(character) then return false end
            local ok,value=pcall(function()
                local states=d.handlers.States
                return states.Character==character and states.IsPlaying() and not states.IsBusy()
                    and not states.IsStunned() and not states.IsServing() and not states.IsJumping()
                    and not d.orchestrator.isOnCooldown()
            end)
            return ok and value==true
        end
        function api.allowed(character)
            local d=resolve();if not d or not aliveRoot(character) then return false end
            local ok,value=pcall(function()
                local states=d.handlers.States
                return states.Character==character and states.IsPlaying() and not states.IsStunned()
                    and not states.IsServing() and not states.IsJumping()
            end)
            return ok and value==true
        end
        function api.bounds(character,options,move)
            local d=resolve();local root=aliveRoot(character)
            if not d or not root then return nil end
            move=move or options and options.MovementName or api.move
            local special=d.special.Special()
            local definition=options and options.Hitbox or d.hitbox.get({Special=special,MoveId=move})
            if not definition then return nil end
            local offset,size=definition.Offset,definition.Size
            local extraOffset,tiltFactor
            if options then
                size=options.HitboxSize or size;extraOffset=options.HitboxOffset;tiltFactor=options.TiltFactor
            elseif d.state.get(player,d.state.Id.Special,'ActivationState')==true and special
                and (special.Type=='Action' or special.Type=='ActionActivatable')
                and special.ActionMove==move and special.Metadata and special.Metadata.HitboxSize then
                size=special.Metadata.HitboxSize;extraOffset=special.Metadata.HitboxOffset
                tiltFactor=special.Metadata.TiltHitboxFactor
            end
            offset=offset+(extraOffset or runtime.Vector3.zero)
            if definition.Custom and definition.Custom.AdjustBoundsLocal then
                offset,size=definition.Custom.AdjustBoundsLocal(offset,size)
            end
            local c0=runtime.CFrame.identity
            local joint=d.tilt.All and d.tilt.All[character]
            if joint then c0=joint:GetC0()
            else
                local torso=character:FindFirstChild('LowerTorso');local motor=torso and torso:FindFirstChild('Root')
                if motor and motor:IsA('Motor6D') then c0=motor.C0 end
            end
            local frame=root.CFrame*(runtime.CFrame.new(runtime.Vector3.zero)*c0-c0.Position)*offset
            if tiltFactor and tiltFactor>0 then
                local direction=d.handlers.Values.TiltDirection*runtime.Vector3.new(1,0,1)
                if direction.Magnitude>0 then
                    local look=character:GetPivot().LookVector
                    local flat=runtime.Vector3.new(look.X,0,look.Z)
                    if flat.Magnitude>0 then
                        local forward=flat.Unit;local right=runtime.Vector3.new(forward.Z,0,-forward.X)
                        local unit=direction.Unit
                        local shift=forward*math.max(0,unit:Dot(forward))+right*unit:Dot(right)
                        if shift.Magnitude>.1 then frame+=shift.Unit*tiltFactor end
                    end
                end
            end
            return frame,size
        end
        local function query(frame,size,balls)
            if not probe or not probe.Parent then
                probe=runtime.Instance.new('Part');probe.Name=context.tag..'_receive_query'
                probe.Anchored=true;probe.CanCollide=false;probe.CanTouch=false;probe.CanQuery=false
                probe.Transparency=1;probe.CastShadow=false;probe.Parent=workspace
            end
            if not params then
                local class=runtime.OverlapParams or OverlapParams
                params=class.new();params.FilterType=runtime.Enum.RaycastFilterType.Include
                params.MaxParts=0
                params.FilterDescendantsInstances={}
            end
            if probe.CFrame~=frame then probe.CFrame=frame end
            if probe.Size~=size then probe.Size=size end
            local changed=#filterBalls~=#balls
            if not changed then for index,ball in ipairs(balls) do if filterBalls[index]~=ball then changed=true;break end end end
            if changed then
                table.clear(filterBalls);for index,ball in ipairs(balls) do filterBalls[index]=ball end
                params.FilterDescendantsInstances=filterBalls
            end
            api.stats.queries+=1
            local parts=workspace:GetPartsInPart(probe,params)
            local set,seen,result=querySet,querySeen,{}
            table.clear(set);table.clear(seen)
            for _,ball in ipairs(balls) do set[ball]=true end
            for _,part in ipairs(parts) do
                local node=part
                while node and not set[node] do node=node.Parent end
                if node and not seen[node] then seen[node]=true;result[#result+1]=node end
            end
            return result
        end
        function api.contacts(character,balls)
            local generation=epoch
            local frame,size=api.bounds(character)
            if generation~=epoch or not frame or not size then return nil end
            return query(frame,size,balls)
        end
        local function ballPosition(ball)
            local root=ball and ball.PrimaryPart
            return root and root.Parent and root.Position or nil
        end
        local function ballState(ball,d)
            local active=d.balls and d.balls.ActiveBalls
            if type(active)=='table' then
                local candidate=active[ball:GetAttribute('ServerId')]
                if candidate and candidate.Ball==ball and vector(candidate.Velocity) then return candidate end
                for _,item in pairs(active) do
                    if type(item)=='table' and item.Ball==ball and vector(item.Velocity) then return item end
                end
            end
        end
        function api.releaseBall(ball)
            history[ball]=nil
            sampleWork[ball]=nil
            for index=#nearWork,1,-1 do if nearWork[index]==ball then table.remove(nearWork,index) end end
            table.clear(querySet);table.clear(querySeen)
            if table.find(filterBalls,ball) then
                table.clear(filterBalls);if params then params.FilterDescendantsInstances={} end
            end
            local cached=shapes[ball]
            if cached then for _,connection in ipairs(cached.connections) do connection:Disconnect() end;shapes[ball]=nil end
        end
        local function shapeParts(ball,root)
            local cached=shapes[ball]
            if cached and cached.root~=root then api.releaseBall(ball);cached=nil end
            if not cached then
                cached={root=root,parts={},connections={},dirty=true};shapes[ball]=cached
                local function changed(node) if not node or node:IsA('BasePart') then cached.dirty=true end end
                if ball.DescendantAdded then cached.connections[#cached.connections+1]=ball.DescendantAdded:Connect(changed) end
                if ball.DescendantRemoving then cached.connections[#cached.connections+1]=ball.DescendantRemoving:Connect(changed) end
            end
            if cached.dirty then
                cached.dirty=false;table.clear(cached.parts);api.stats.shape_builds+=1
                for _,part in ipairs(ball:GetDescendants()) do if part:IsA('BasePart') then cached.parts[#cached.parts+1]=part end end
            end
            return cached.parts
        end
        local function snapshot(ball,frame,size,d,move)
            local root=ball.PrimaryPart
            if not root or not root.Parent then return nil end
            local parts={};local near=false;local half=size*.5
            for _,part in ipairs(shapeParts(ball,root)) do
                if part.Parent and part:IsDescendantOf(ball) and part.CanQuery~=false then
                    local position=part.CFrame.Position
                    -- The bounding sphere contains every orientation and shape
                    -- of this physical part. It can reject a query, never grant one.
                    local bound=part.Size.Magnitude*.5+.001 -- Float rounding guard; exact contact is unchanged.
                    if vector(position) and finite(bound) then
                        local point=frame:PointToObjectSpace(position)
                        local x=math.max(0,math.abs(point.X)-half.X)
                        local y=math.max(0,math.abs(point.Y)-half.Y)
                        local z=math.max(0,math.abs(point.Z)-half.Z)
                        if x*x+y*y+z*z<=bound*bound then near=true end
                    else near=true end
                    local shape=part:IsA('Part') and part.Shape==runtime.Enum.PartType.Ball
                    -- The game simulates native ball roots as spheres even for mesh skins.
                    -- Cosmetic meshes do not become additional continuous hitboxes.
                    local mesh=part==root and part:IsA('MeshPart')
                    if shape or mesh then
                        local radius=math.min(part.Size.X,part.Size.Y,part.Size.Z)*.5
                        if finite(radius) and radius>0 then parts[part]={position=position,radius=radius} end
                    end
                end
            end
            local state=ballState(ball,d)
            return {time=runtime.os.clock(),frame=frame,size=size,parts=parts,near=near,root=root,position=root.Position,
                id=ball:GetAttribute('ServerId'),velocity=state and state.Velocity,ballState=state,character=player.Character,move=move or api.move}
        end
        local function compatible(a,b)
            if not a or not b or a.id~=b.id or a.root~=b.root or a.character~=b.character or a.move~=b.move then return false end
            local dt=b.time-a.time
            if dt<=1e-5 or dt>.15 or (a.size-b.size).Magnitude>.001 then return false end
            if a.frame.LookVector:Dot(b.frame.LookVector)<.9659 or a.frame.UpVector:Dot(b.frame.UpVector)<.9659 then return false end
            if (a.frame.Position-b.frame.Position).Magnitude>8 then return false end
            local speed=math.max(a.velocity and a.velocity.Magnitude or 0,b.velocity and b.velocity.Magnitude or 0)
            return (b.position-a.position).Magnitude/dt<=math.max(600,speed*2+50)
        end
        function api.candidates(character,balls,delta)
            api.stats.candidate_passes+=1
            local generation=epoch
            local d=resolve();local frame,size=api.bounds(character)
            if not d or not frame or generation~=epoch then return nil end
            table.clear(sampleWork);table.clear(nearWork)
            for _,ball in ipairs(balls) do
                local sample=snapshot(ball,frame,size,d);sampleWork[ball]=sample
                if sample and sample.near then nearWork[#nearWork+1]=ball end
            end
            local current
            if #nearWork>0 then current=query(frame,size,nearWork)
            else current={};api.stats.broad_skips+=1 end
            local present={};for _,ball in ipairs(current) do present[ball]=true end
            local forecasts={};local live={}
            local dt=finite(delta) and delta>0 and math.clamp(delta,1/240,1/15) or 1/60
            local classicHorizon=math.min(.1,dt*2)
            local duration=d.config and d.config.Ball and d.config.Ball.DefaultHitboxDuration
            local adaptive=api.timingMode~='Classic'
            local horizon=adaptive and performance.lead(delta,duration) or classicHorizon
            api.stats.lead_ms=horizon*1000
            local turn
            if api.predictTurns then turn=turns.observe(character,aliveRoot(character),frame,size,runtime.os.clock(),delta)
            else turns.reset() end
            local scale=storage:GetAttribute('GlobalTimeScale')
            scale=finite(scale) and scale>0 and scale or 1
            for _,ball in ipairs(balls) do
                live[ball]=true
                local sample=sampleWork[ball];local previous=history[ball]
                if sample then
                    local forecasted=false
                    local speed=sample.velocity and sample.velocity*scale
                    local frameSpeed=runtime.Vector3.zero
                    if compatible(previous,sample) then
                        local elapsed=sample.time-previous.time
                        if not adaptive or not vector(speed) then speed=(sample.position-previous.position)/elapsed end
                        frameSpeed=(sample.frame.Position-previous.frame.Position)/elapsed
                    end
                    if not previous or sample.time-previous.time>.1 or (sample.position-previous.position).Magnitude>1e-5
                        or (sample.frame.Position-previous.frame.Position).Magnitude>1e-5
                        or sample.frame.LookVector:Dot(previous.frame.LookVector)<.99999 then history[ball]=sample end
                    local currentAllowed=present[ball] and adaptive and api.canInteractAt(ball,sample.position)
                    if (not present[ball] or adaptive and not currentAllowed) and vector(speed) and speed.Magnitude>.01 then
                        local acceleration=runtime.Vector3.zero;local window=horizon
                        local state=sample.ballState
                        if adaptive and state then
                            if state.Target or type(state.Step)=='function' or vector(state.Jerk) and state.Jerk.Magnitude>.001 then window=classicHorizon
                            else
                                local gravity=d.config and d.config.Physics and d.config.Physics.Gravity or 0
                                if d.state.Id.Modifier~=nil then
                                    local ok,value=pcall(d.state.get,storage,d.state.Id.Modifier,'BallGravity',gravity)
                                    if ok and finite(value) then gravity=value end
                                end
                                local multiplier=finite(state.GravityMultiplier) and state.GravityMultiplier or 1
                                acceleration=((vector(state.Acceleration) and state.Acceleration or runtime.Vector3.zero)
                                    -runtime.Vector3.new(0,gravity*multiplier,0))*scale*scale
                                if not vector(acceleration) or acceleration.Magnitude>10000 then acceleration=runtime.Vector3.zero;window=classicHorizon end
                            end
                        end
                        local permitted
                        if adaptive then
                            local cache={}
                            permitted=function(time)
                                local allowed=cache[time]
                                if allowed==nil then
                                    allowed=api.canInteractAt(ball,sample.position+speed*time+acceleration*(.5*time*time))
                                    cache[time]=allowed
                                end
                                return allowed
                            end
                        end
                        local first=forecast(frame,size,sample.parts,speed,acceleration,window,frameSpeed,permitted)
                        if first then
                            local position=sample.position+speed*first+acceleration*(.5*first*first)
                            forecasts[#forecasts+1]={ball=ball,time=first,position=position,kind=adaptive and 'early' or 'classic'};forecasted=true
                        end
                    end
                    if turn and not present[ball] and not forecasted then
                        local ballVelocity=sample.velocity and sample.velocity*scale or speed
                        local time=turns.contact(turn,sample,size,ballVelocity)
                        if time then forecasts[#forecasts+1]={ball=ball,time=time,kind='turn'} end
                    end
                end
            end
            for ball in pairs(shapes) do if not live[ball] then api.releaseBall(ball) end end
            table.sort(forecasts,function(a,b) return a.time<b.time end)
            return current,forecasts
        end
        function api.canInteractAt(ball,position,move)
            local d=resolve()
            if not d or not vector(position) or not ball or not ball.Parent then return false end
            local ok,value=pcall(d.physics.canInteract,player,move or api.move,position)
            return ok and value==true
        end
        function api.canInteract(ball,move)
            local position=ballPosition(ball)
            return position and api.canInteractAt(ball,position,move) or false
        end
        local function valid(ticket)
            if ticket.cancelled or ticket.epoch~=epoch or closed or player.Character~=ticket.character
                or not ticket.ball.Parent or ticket.ball:GetAttribute('ServerId')~=ticket.id then return false end
            if ticket.context and dependencies.orchestrator._activeContext~=ticket.context and not ticket.context.IsHit then return false end
            local ok,value=pcall(ticket.eligible)
            return ok and value==true
        end
        function api.poll(ticket)
            if not ticket or ticket.polling or not ticket.nativePoll or ticket.done or not valid(ticket)
                or not ticket.context or ticket.context.Cancelled or ticket.context.IsHit
                or not api.canInteract(ticket.ball,ticket.move) then return end
            ticket.polling=true
            local ok,result=pcall(ticket.nativePoll)
            ticket.polling=false
            api.stats.frame_polls+=1
            -- A changed native contract falls back to its original scheduler.
            if not ok or type(result)~='boolean' then
                ticket.nativePoll=nil;ticket.pollUnavailable=true;api.stats.frame_poll_fallbacks+=1
            end
        end
        local function restore()
            if not installation or not closed or next(tickets) then return end
            local installed=installation;installation=nil;installed.dead=true
            local d=installed.dependencies
            if d.orchestrator.prepare==installed.prepare then d.orchestrator.prepare=installed.oldPrepare end
            if d.orchestrator.buildContext==installed.build then d.orchestrator.buildContext=installed.oldBuild end
            if d.client.new==installed.new then d.client.new=installed.oldNew end
            if installed.process and d.orchestrator.processHitboxCollision==installed.process then
                d.orchestrator.processHitboxCollision=installed.oldProcess
            end
        end
        local function install(d)
            if installation then return true end
            if type(d.orchestrator.prepare)~='function' or type(d.orchestrator.buildContext)~='function'
                or type(d.client.new)~='function' then return false end
            local state={dependencies=d,oldPrepare=d.orchestrator.prepare,oldBuild=d.orchestrator.buildContext,oldNew=d.client.new,
                oldProcess=d.orchestrator.processHitboxCollision}
            api.stats.frame_poll_available=type(state.oldProcess)=='function' and type(debugInfo)=='function'
            local oldPrepare,oldBuild,oldNew=state.oldPrepare,state.oldBuild,state.oldNew
            state.prepare=function(config,...)
                local ticket=not state.dead and configs[config]
                if not ticket then return oldPrepare(config,...) end
                if not valid(ticket) then ticket.rejected=true;return false,nil,nil end
                local values=table.pack(oldPrepare(config,...))
                ticket.accepted=values[1]==true;ticket.rejected=not ticket.accepted
                if ticket.accepted then api.stats.prepared+=1 end
                return table.unpack(values,1,values.n)
            end
            state.build=function(config,charge,power,...)
                local ticket=not state.dead and configs[config]
                if not ticket then return oldBuild(config,charge,power,...) end
                local nativeContext=oldBuild(config,ticket.charge,power,...)
                ticket.context=nativeContext;contexts[nativeContext]=ticket
                if not valid(ticket) then nativeContext.Cancelled=true end
                return nativeContext
            end
            state.new=function(options,...)
                local ticket=not state.dead and contexts[d.orchestrator._activeContext]
                if not ticket or options.MovementName~=ticket.move then return oldNew(options,...) end
                -- Register the key for precisely the ball this auto action may receive.
                local owned=table.clone(options);owned.Ball=ticket.ball
                local frame,size=api.bounds(ticket.character,owned,ticket.move)
                local previous=frame and snapshot(ticket.ball,frame,size,d,ticket.move)
                local hitbox=oldNew(owned,...);ticket.hitbox=hitbox
                local originalTry=hitbox.tryCollidingWithBall
                local function contact(kind)
                    ticket.contact=kind
                    if not ticket.contactCounted then ticket.contactCounted=true;api.stats.contacts+=1 end
                    return ticket.ball
                end
                hitbox.tryCollidingWithBall=function(...)
                    if ticket.nativeThread and not ticket.nativePoll and not ticket.pollUnavailable and ticket.nativeThread==coroutine.running() then
                        -- Capture only the collision step currently executing inside
                        -- this owned native stage. Its original closure keeps all
                        -- serve checks, special behavior, payload and one-hit guards.
                        local ok,caller=pcall(debugInfo,3,'f')
                        local args,n,vararg=false,nil,nil
                        local source,callerSource=false,nil
                        if ok and type(caller)=='function' and caller~=state.oldProcess then
                            args,n,vararg=pcall(debugInfo,caller,'a')
                            source,callerSource=pcall(debugInfo,caller,'s')
                        end
                        if args and n==0 and vararg==false and source and callerSource==state.processSource then ticket.nativePoll=caller
                        else ticket.pollUnavailable=true;api.stats.frame_poll_fallbacks+=1 end
                    end
                    if not valid(ticket) or ticket.context.Cancelled or ticket.context.IsHit then return nil end
                    local result=originalTry(...)
                    if not valid(ticket) or not api.canInteract(ticket.ball,ticket.move) or hitbox.isDead() then return nil end
                    if result==ticket.ball then return contact('native') end
                    local transform=hitbox.getTransform()
                    local now=snapshot(ticket.ball,transform.CFrame,transform.Size,d,ticket.move)
                    if ticket.motionChanged then previous=nil;ticket.motionChanged=nil end
                    -- Exact current query first, restricted to the registered target.
                    if now and now.near and query(transform.CFrame,transform.Size,{ticket.ball})[1] then
                        return contact('native_target')
                    end
                    local past=previous
                    if now and (not previous or now.time>previous.time+1e-5) then previous=now end
                    if compatible(past,now) then
                        for part,current in pairs(now.parts) do
                            local before=past.parts[part]
                            if before and math.abs(before.radius-current.radius)<.001 then
                                local a=past.frame:PointToObjectSpace(before.position)
                                local b=now.frame:PointToObjectSpace(current.position)
                                local entry=motion.segment(a,b,now.size*.5,current.radius)
                                if entry then
                                    local contactPosition=past.position:Lerp(now.position,entry)
                                    if api.canInteractAt(ticket.ball,contactPosition,ticket.move) then
                                        return contact('continuous')
                                    end
                                end
                            end
                        end
                    end
                    return nil
                end
                return hitbox
            end
            d.orchestrator.prepare=state.prepare;d.orchestrator.buildContext=state.build;d.client.new=state.new
            if type(state.oldProcess)=='function' and type(debugInfo)=='function' then
                local ok,source=pcall(debugInfo,state.oldProcess,'s')
                if ok then state.processSource=source end
                state.process=function(nativeContext,...)
                    local ticket=not state.dead and contexts[nativeContext]
                    if not ticket then return state.oldProcess(nativeContext,...) end
                    ticket.nativeThread=coroutine.running()
                    local values=table.pack(pcall(state.oldProcess,nativeContext,...))
                    ticket.nativeThread=nil;ticket.nativePoll=nil
                    if not values[1] then error(values[2],0) end
                    return table.unpack(values,2,values.n)
                end
                d.orchestrator.processHitboxCollision=state.process
            end
            installation=state
            return true
        end
        function api.begin(character,ball,charge,eligible)
            local generation=epoch
            local d=resolve()
            if not d or generation~=epoch or type(eligible)~='function' then return nil end
            d.controller=d.controller or context.knit.controller('GameController')
            if not d.controller or type(d.controller.DoMove)~='function' or not install(d) then return nil end
            closed=false
            local move=api.move=='Bump' and 'Bump' or 'Set'
            local config={ActionName=move,IsAlreadyHit=false,IgnoreServer=false}
            local ticket={character=character,ball=ball,id=ball:GetAttribute('ServerId'),eligible=eligible,
                move=move,charge=move=='Bump' and 0 or math.clamp(finite(charge) and charge or 1,0,1),epoch=epoch,started=runtime.os.clock(),config=config}
            if not valid(ticket) then return nil end
            configs[config]=ticket;tickets[ticket]=true
            local function settled()
                ticket.nativePoll=nil;ticket.nativeThread=nil
                ticket.done=true;tickets[ticket]=nil;configs[config]=nil
                if ticket.context then contexts[ticket.context]=nil end
                restore()
            end
            local ok,result=pcall(d.controller.DoMove,d.controller,config)
            if not ok then ticket.error=tostring(result);settled();return ticket end
            if type(result)=='table' and type(result.finally)=='function' then
                local attached,chain=pcall(result.finally,result,settled)
                if not attached then ticket.error=tostring(chain);settled()
                elseif type(chain)=='table' and type(chain.catch)=='function' then
                    chain:catch(function(message) ticket.error=tostring(message) end)
                end
            else
                -- A missing action promise must not leave a permanently occupied ticket.
                settled()
            end
            return ticket
        end
        function api.cancel(ticket)
            if not ticket then return end
            ticket.cancelled=true
            ticket.nativePoll=nil
            if ticket.context then ticket.context.Cancelled=true end
            if ticket.hitbox and type(ticket.hitbox.destroy)=='function' then pcall(ticket.hitbox.destroy) end
        end
        function api.invalidate(ball)
            history[ball]=nil
            -- A new touch/identity must not draw a chord across the old trajectory.
            for ticket in pairs(tickets) do
                if ticket.ball==ball then ticket.motionChanged=true end
            end
        end
        function api.close()
            epoch+=1;closed=true
            turns.reset()
            for ticket in pairs(tickets) do api.cancel(ticket) end
            table.clear(history)
            for ball in pairs(shapes) do api.releaseBall(ball) end
            if probe then probe:Destroy();probe=nil end
            params=nil;table.clear(filterBalls);table.clear(querySet);table.clear(querySeen);table.clear(sampleWork);table.clear(nearWork)
            restore()
        end
        return api
    end
end

end

-- Module: features/receive_range
modules["features/receive_range"]=function(__bundleRequire)
-- Legacy distance/closing-speed trigger. Opening an action never grants a hit.
return function(runtime)
    local api={radius=20,leadTime=.3,nearRadius=7}
    local history,candidates,inside,rearm={},{},{},{}
    local characterSeen
    local function finite(n)return type(n)=='number' and n==n and math.abs(n)<math.huge end
    local function vector(v)return runtime.typeof(v)=='Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z)end
    local function ballRoot(ball)
        local root=ball.PrimaryPart
        if root and root:IsA('BasePart') and root.Parent and root.Name~='HITBOX.BALL'then return root end
        for _,part in ipairs(ball:GetChildren())do
            if part:IsA('BasePart') and part.Name~='HITBOX.BALL'then return part end
        end
    end
    function api.invalidate(ball)history[ball]=nil end
    function api.reset()
        table.clear(history);table.clear(candidates);table.clear(inside);table.clear(rearm);characterSeen=nil
    end
    function api.candidates(character,balls)
        if characterSeen~=character then api.reset();characterSeen=character end
        table.clear(candidates);table.clear(inside);table.clear(rearm)
        local root=character and (character.PrimaryPart or character:FindFirstChild('HumanoidRootPart'))
        if not root or not root.Parent or not vector(root.Position)then return candidates,inside,rearm end
        local now=runtime.os.clock();local live={}
        for _,ball in ipairs(balls)do
            local part=ballRoot(ball)
            if part and vector(part.Position)then
                live[ball]=true
                local position=part.Position;local sample=history[ball]
                local id=ball:GetAttribute('ServerId');local velocity=runtime.Vector3.zero
                if sample and sample.part==part and sample.id==id then
                    velocity=sample.velocity
                    local delta=now-sample.time
                    if delta>.0005 then
                        if delta<=.5 then
                            velocity=(position-sample.position)/delta
                            if not vector(velocity)then velocity=runtime.Vector3.zero end
                            if (velocity-sample.velocity).Magnitude>30 then rearm[ball]=true end
                        else velocity=runtime.Vector3.zero;rearm[ball]=true end
                        sample.position=position;sample.time=now;sample.velocity=velocity
                    end
                else
                    history[ball]={part=part,id=id,position=position,time=now,velocity=velocity}
                end
                local difference=root.Position-position;local distance=difference.Magnitude
                if finite(distance) and distance<=api.radius then
                    inside[ball]=true
                    local closing=distance>.01 and velocity:Dot(difference/distance)or 0
                    if closing < -2 then rearm[ball]=true end
                    local near=distance<=api.nearRadius
                    local arrival=closing>1 and distance/closing or math.huge
                    if near or arrival<=api.leadTime then
                        candidates[#candidates+1]={ball=ball,time=near and 0 or arrival,distance=distance,kind='range'}
                    end
                end
            end
        end
        for ball in pairs(history)do if not live[ball]then history[ball]=nil end end
        table.sort(candidates,function(a,b)return a.time<b.time or a.time==b.time and a.distance<b.distance end)
        return candidates,inside,rearm
    end
    return api
end

end

-- Module: features/receive_turn
modules["features/receive_turn"]=function(__bundleRequire)
-- Read-only, short yaw extrapolation. It only suggests preparation; never grants a hit.
local motion=__bundleRequire("features/receive_motion")
return function(runtime)
    local api={};local last,rate,streak,lastTurn
    local v,cf=runtime.Vector3.new,runtime.CFrame
    local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
    local function vector(p) return runtime.typeof(p)=='Vector3' and finite(p.X) and finite(p.Y) and finite(p.Z) end
    local function yaw(frame)
        local look=frame.LookVector
        if look.X*look.X+look.Z*look.Z<.25 or frame.UpVector.Y<.85 then return nil end
        return math.atan2(-look.X,-look.Z)
    end
    function api.reset() last=nil;rate=nil;streak=0;lastTurn=nil end
    api.reset()
    function api.observe(character,root,frame,size,now,delta)
        if not root or not root.Parent or not finite(now) then api.reset();return nil end
        local angle=yaw(root.CFrame)
        if not angle then api.reset();return nil end
        local sample={character=character,root=root,frame=root.CFrame,position=root.CFrame.Position,
            relative=root.CFrame:ToObjectSpace(frame),size=size,time=now,yaw=angle}
        if not finite(angle) or not vector(sample.position) or not vector(size) then api.reset();return nil end
        local old=last
        if not old or old.root~=root or old.character~=character or now-old.time>.075
            or (old.size-size).Magnitude>.001 or (old.position-sample.position).Magnitude>8
            or (old.relative.Position-sample.relative.Position).Magnitude>.1
            or old.relative.LookVector:Dot(sample.relative.LookVector)<.9995
            or old.relative.UpVector:Dot(sample.relative.UpVector)<.9995 then
            api.reset();last=sample;return nil
        end
        local elapsed=now-old.time
        local difference=math.atan2(math.sin(angle-old.yaw),math.cos(angle-old.yaw))
        if elapsed<=1e-5 then return nil end
        if math.abs(difference)<1e-5 or elapsed<1/300 then
            if not lastTurn or now-lastTurn.time>math.min(.025,lastTurn.interval*1.5) then
                -- Render may sample the same physics pose several times. Preserve
                -- its time span, so the next pose is not mistaken for a fast snap.
                if elapsed>.04 then rate=nil;streak=0;last=sample;lastTurn=nil end
                return nil
            end
            local current=table.clone(lastTurn)
            current.frame=sample.frame;current.relative=sample.relative
            if finite(delta) and delta>0 then current.horizon=math.min(current.horizon,delta*2) end
            return current
        end
        last=sample
        local current=difference/elapsed
        local velocity=(sample.position-old.position)/elapsed
        if math.abs(difference)>math.rad(15) or math.abs(current)<math.rad(12)
            or math.abs(current)>math.rad(1080) or not vector(velocity) or velocity.Magnitude>120 then
            rate=nil;streak=0;lastTurn=nil;return nil
        end
        local stable=rate and rate*current>0
            and math.abs(current-rate)<=math.max(math.abs(rate)*.5,math.rad(30))
        streak=stable and streak+1 or 1
        local estimate=stable and math.sign(current)*math.min(math.abs(current),math.abs(rate)) or current
        rate=current
        if streak<2 then lastTurn=nil;return nil end
        local step=finite(delta) and delta>0 and math.clamp(delta,1/240,1/30) or 1/60
        lastTurn={time=now,interval=elapsed,rate=estimate,velocity=velocity,frame=root.CFrame,
            relative=sample.relative,horizon=math.min(.04,step*2,math.rad(15)/math.abs(estimate))}
        return lastTurn
    end
    function api.contact(turn,sample,size,ballVelocity)
        if not turn or not sample or not vector(ballVelocity) then return nil end
        local horizon=turn.horizon
        if not finite(horizon) or horizon<=0 then return nil end
        local steps=math.clamp(math.ceil(math.abs(turn.rate)*horizon/math.rad(2)),2,10)
        local rotation=turn.frame-turn.frame.Position
        local function frameAt(t)
            return cf.new(turn.frame.Position+turn.velocity*t)*cf.Angles(0,turn.rate*t,0)*rotation*turn.relative
        end
        local first
        for _,part in pairs(sample.parts) do
            if not vector(part.position) then continue end
            local previous=frameAt(0):PointToObjectSpace(part.position)
            for i=1,steps do
                local t=horizon*i/steps
                local current=frameAt(t):PointToObjectSpace(part.position+ballVelocity*t)
                local entry,leave=motion.segment(previous,current,size*.5,part.radius)
                if entry and leave>entry then
                    local time=horizon*(i-1+entry)/steps
                    if time>1e-6 and (not first or time<first) then first=time end
                    break
                end
                previous=current
            end
        end
        return first
    end
    return api
end

end

-- Module: features/score_catalog
modules["features/score_catalog"]=function(__bundleRequire)
-- Score-effect metadata only. UI labels may change; stored selections stay item IDs.
return function(runtime)
    return function(context)
        local storage=context.S.ReplicatedStorage
        local api={ids={},byId={},ready=false,revision=0,pending=0}
        local dead,running,dirty=false,false,false
        local queued,retry,registryNode,registry
        local cache=setmetatable({},{__mode='k'})
        local listeners,watched={},{ }
        local basic={GroundHit1='Default Ground Hit',GroundHit2='Hard Ground Hit'}
        local backoff=.5
        local request
        local function child(node,name)return node and node:FindFirstChild(name)end
        local function plain(value)
            return tostring(value or ''):gsub('<.->',''):gsub('[\r\n\t]',' '):match('^%s*(.-)%s*$')
        end
        function api.name(id)
            local entry=api.byId[id]
            return entry and entry.name or basic[id] or tostring(id or '')
        end
        function api.onChanged(callback)
            local token={};listeners[token]=callback
            return function()listeners[token]=nil end
        end
        local function watch(key,node,signal,callback)
            local old=watched[key]
            if old and old.node==node then return end
            if old then old.connection:Disconnect();watched[key]=nil end
            if node and signal and type(signal.Connect)=='function'then
                watched[key]={node=node,connection=signal:Connect(callback or function()request()end)}
            end
        end
        local function bind(content,item,entities)
            watch('storage-add',storage,storage.ChildAdded,function(v)if v.Name=='Content' or v.Name=='Assets'then request()end end)
            watch('storage-remove',storage,storage.ChildRemoved,function(v)if v.Name=='Content' or v.Name=='Assets'then request()end end)
            for key,node in {content=content,item=item,entities=entities}do
                watch(key..'-add',node,node and node.ChildAdded)
                watch(key..'-remove',node,node and node.ChildRemoved)
            end
            watch('dependency',entities,entities and entities.DescendantAdded,function(node)
                local top=node
                while top and top.Parent~=entities do top=top.Parent end
                if top and cache[top] and cache[top].failed then cache[top]=nil;request()end
            end)
        end
        local function update(found,complete)
            local ids={};for id in found do ids[#ids+1]=id end
            table.sort(ids,function(a,b)
                local x,y=string.lower(found[a].name),string.lower(found[b].name)
                return x==y and a<b or x<y
            end)
            local changed=complete~=api.ready or #ids~=#api.ids
            for i,id in ids do
                local old=api.byId[id]
                if api.ids[i]~=id or not old or old.name~=found[id].name then changed=true end
            end
            api.ids,api.byId,api.ready=ids,found,complete
            -- The generic initial inventory scan can finish later. Reassert only this kind.
            local shared=context.items and context.items.lists and context.items.lists.ScoreEffect
            local sharedChanged=false
            if shared then
                sharedChanged=#shared~=#ids
                for index,id in ids do if shared[index]~=id then sharedChanged=true;break end end
                if sharedChanged then table.clear(shared);for _,id in ids do shared[#shared+1]=id end end
                local kinds=context.items.kindOf
                if kinds then
                    for id,kind in kinds do if kind=='ScoreEffect' and not found[id]then kinds[id]=nil end end
                    for _,id in ids do kinds[id]='ScoreEffect'end
                end
            end
            local inventory=context.inventory
            if (changed or sharedChanged) and inventory and inventory.want and inventory.want.ScoreEffect and type(inventory.refresh)=='function'then inventory.refresh()end
            if not changed then return end
            api.revision+=1
            for _,callback in listeners do runtime.task.spawn(function()if not dead then callback()end end)end
        end
        local function scan()
            local content=child(storage,'Content');local item=child(content,'Item');local entities=child(item,'Entities')
            bind(content,item,entities)
            local pending=0
            if item~=registryNode then registryNode,registry=item,nil;table.clear(cache)end
            if item and not registry then
                local ok,value=pcall(runtime.require,item)
                if dead then return end
                if ok and type(value)=='table'then registry=value else pending+=1 end
            end
            local scoreType=registry and registry.Type and registry.Type.ScoreEffect or 'ScoreEffect'
            local found={}
            for id,name in basic do found[id]={id=id,name=name,basic=true}end
            local function add(definition,module)
                if type(definition)~='table' or definition.Type~=scoreType then return end
                local id=definition.Id or module and module.Name
                if type(id)~='string' or id==''then return end
                local name=plain(definition.DisplayName or id);if name==''then name=id end
                found[id]={id=id,name=name}
            end
            local complete=false
            if entities then
                local count=0
                for _,module in entities:GetChildren()do
                    if dead then return end
                    if not module:IsA('ModuleScript') or module.Name:match('%.spec$')then continue end
                    local entry=cache[module]
                    if not entry then
                        local ok,value=pcall(runtime.require,module)
                        if dead then return end
                        entry={value=ok and value or nil,failed=not ok};cache[module]=entry
                    elseif entry.failed then
                        local ok,value=pcall(runtime.require,module)
                        if dead then return end
                        entry.value=ok and value or nil;entry.failed=not ok
                    end
                    if entry.failed then pending+=1 else add(entry.value,module)end
                    count+=1;if count%50==0 then runtime.task.wait()end
                end
                complete=registry~=nil
            elseif registry and type(registry.GetAllFromType)=='function'then
                local ok,values=pcall(registry.GetAllFromType,registry,scoreType)
                if dead then return end
                if ok and type(values)=='table'then for _,value in values do add(value)end;complete=true else pending+=1 end
            end
            if dead then return end
            api.pending=pending
            update(found,complete)
            if pending>0 then
                local delay=backoff;backoff=math.min(8,backoff*2)
                retry=runtime.task.delay(delay,function()
                    retry=nil
                    for module,entry in cache do if entry.failed then cache[module]=nil end end
                    request()
                end)
            else backoff=.5 end
        end
        request=function()
            if dead or context.unloaded then return end
            if retry then pcall(runtime.task.cancel,retry);retry=nil end
            if running then dirty=true;return end
            if queued then return end
            queued=runtime.task.defer(function()
                queued=nil;if dead then return end
                running=true
                local ok,message=pcall(scan)
                running=false
                if not ok and not dead then
                    runtime.warn('[Sterling] score catalog: '..tostring(message))
                    retry=runtime.task.delay(5,function()retry=nil;request()end)
                end
                if dirty then dirty=false;request()end
            end)
        end
        function api.refresh()request()end
        function api.search(query)
            query=string.lower(plain(query));local result={}
            for _,id in api.ids do
                if query=='' or string.find(string.lower(api.name(id)),query,1,true) or string.find(string.lower(id),query,1,true)then result[#result+1]=id end
            end
            return result
        end
        context.maid:Give(function()
            dead=true
            if queued then pcall(runtime.task.cancel,queued)end
            if retry then pcall(runtime.task.cancel,retry)end
            for _,entry in watched do entry.connection:Disconnect()end
            table.clear(watched);table.clear(cache);table.clear(listeners)
        end)
        if context.items and type(context.items.onReady)=='function'then context.items.onReady(request)end
        request()
        return api
    end
end

end

-- Module: features/scoreeffect
modules["features/scoreeffect"]=function(__bundleRequire)
-- Initializer 605; helpers 1273-1291, 5666-5681 and 7987-7992.
local createCatalog=__bundleRequire("features/score_catalog")
return function(runtime)
    local vector=runtime.Vector3.new
    return function(context)
        local services,ui,util,items,inventory,player=context.S,context.ui,context.util,context.items,context.inventory,context.LP
        local workspace,run=services.Workspace,services.RunService
        ui.registerNotify('score','Score Effect Changer')
        local catalog=createCatalog(runtime)(context)
        context.scoreCatalog=catalog
        local state={changer=false,random=false,effect='SupernovaScoreEffect',pool={},pull=true,emote=true,slow=true,guardTime=4,slowTime=4,debug=false}
        local maid=context.Maid.new();local watching,installation=false,nil;local watchCycle=0
        local names,search={},''
        local kinds={SupernovaScoreEffect='pull',BlackHoleScoreEffect='pull',BallPortalScoreEffect='pull',GreenEnergyScoreEffect='pull',
            SixSeven2ScoreEffect='emote',EverybodyDanceScoreEffect='emote',TimeStopperEasterScoreEffect='slow',TimeStopperScoreEffect='slow'}
        local movers={BodyVelocity=true,BodyPosition=true,BodyForce=true,BodyThrust=true,BodyGyro=true,BodyAngularVelocity=true,
            RocketPropulsion=true,LinearVelocity=true,VectorForce=true,AlignPosition=true,AngularVelocity=true,Torque=true}
        local locomotion={walk=true,run=true,jump=true,fall=true,idle=true,climb=true,swim=true,sit=true,toolnone=true}
        local guardMaid=context.Maid.new();local generation=0
        local function parentName(object) local parent=object and object.Parent;return parent and parent:GetFullName() or '?' end
        local function stopGuard() generation+=1;guardMaid:Clean() end
        context.maid:Give(stopGuard)
        local function protect(kind,duration)
            stopGuard();local token=generation
            local character=player.Character;local root=character and character:FindFirstChild('HumanoidRootPart')
            local humanoid=character and character:FindFirstChildOfClass('Humanoid')
            if not root or not humanoid then return end
            local expires=runtime.os.clock()+duration
            if kind=='pull' then
                local anchor=root.Position
                local function remove(object) if movers[object.ClassName] then pcall(function() object:Destroy() end) end end
                for _,object in ipairs(character:GetDescendants()) do remove(object) end
                guardMaid:Give(character.DescendantAdded:Connect(remove))
                guardMaid:Give(run.Heartbeat:Connect(function()
                    if token~=generation or runtime.os.clock()>expires or not root.Parent then stopGuard();return end
                    local position=root.Position
                    if humanoid.MoveDirection.Magnitude>.1 then anchor=position;return end
                    anchor=vector(anchor.X,math.min(anchor.Y,position.Y),anchor.Z)
                    local velocity=root.AssemblyLinearVelocity;root.AssemblyLinearVelocity=vector(0,math.min(velocity.Y,0),0)
                    root.AssemblyAngularVelocity=runtime.Vector3.zero
                    if vector(position.X-anchor.X,0,position.Z-anchor.Z).Magnitude>.25 or position.Y-anchor.Y>.25 then
                        local rotation=root.CFrame-root.Position
                        root.CFrame=runtime.CFrame.new(anchor.X,math.min(position.Y,anchor.Y),anchor.Z)*rotation
                    end
                end))
            elseif kind=='emote' then
                local animator=humanoid:FindFirstChildOfClass('Animator');local existing={}
                if animator then
                    for _,track in ipairs(animator:GetPlayingAnimationTracks()) do existing[track]=true end
                    guardMaid:Give(animator.AnimationPlayed:Connect(function(track)
                        if token~=generation or existing[track] then return end
                        local name=string.lower(track.Name or '');local animationName=track.Animation and string.lower(track.Animation.Name) or ''
                        local priority=track.Priority;local normal=priority==runtime.Enum.AnimationPriority.Core or priority==runtime.Enum.AnimationPriority.Idle or priority==runtime.Enum.AnimationPriority.Movement
                        local suspicious=name:find('emote') or name:find('dance') or animationName:find('emote') or animationName:find('dance')
                            or name:find('67') or animationName:find('67') or name:find('six') or animationName:find('six')
                        if suspicious or not normal and not locomotion[name] and not locomotion[animationName] then pcall(function() track:Stop(0) end) end
                    end))
                end
                guardMaid:Give(run.Heartbeat:Connect(function() if token~=generation or runtime.os.clock()>expires or not root.Parent then stopGuard() end end))
            elseif kind=='slow' then
                local walkSpeed,jumpPower,jumpHeight,gravity=humanoid.WalkSpeed,humanoid.JumpPower,humanoid.JumpHeight,workspace.Gravity
                local animator=humanoid:FindFirstChildOfClass('Animator');local logged={}
                local function log(key,message) if state.debug and not logged[key] then logged[key]=true;runtime.warn('[FalseHub][slowmo] '..message) end end
                local function remove(object)
                    if movers[object.ClassName] then
                        log('mover'..object.Name,"removed "..object.ClassName.." '"..object.Name.."' from "..parentName(object))
                        pcall(function() object:Destroy() end)
                    end
                end
                for _,object in ipairs(character:GetDescendants()) do remove(object) end
                guardMaid:Give(character.DescendantAdded:Connect(function(object)
                    log('add'..object.ClassName..object.Name,"added "..object.ClassName.." '"..object.Name.."' under "..parentName(object))
                    if (object:IsA('LocalScript') or object:IsA('Script')) and string.find(string.lower(object.Name),'slow') then
                        log('kill'..object.Name,"stopped and removed script '"..object.Name.."'")
                        pcall(function() object.Disabled=true end);pcall(function() object:Destroy() end);return
                    end
                    remove(object)
                end))
                local watched={character,humanoid,root,player};local attributes={}
                for _,object in ipairs(watched) do attributes[object]=object:GetAttributes() end
                local function restore()
                    if not root.Parent then return end
                    if walkSpeed>0 and humanoid.WalkSpeed>0 and humanoid.WalkSpeed<walkSpeed then
                        log('ws','WalkSpeed '..tostring(humanoid.WalkSpeed)..' -> reset to '..tostring(walkSpeed));humanoid.WalkSpeed=walkSpeed
                    end
                    if humanoid.UseJumpPower then
                        if jumpPower>0 and humanoid.JumpPower>0 and humanoid.JumpPower<jumpPower then humanoid.JumpPower=jumpPower end
                    elseif jumpHeight>0 and humanoid.JumpHeight>0 and humanoid.JumpHeight<jumpHeight then humanoid.JumpHeight=jumpHeight end
                    if workspace.Gravity~=gravity then log('grav','Gravity '..tostring(workspace.Gravity)..' -> reset to '..tostring(gravity));workspace.Gravity=gravity end
                    if animator then for _,track in ipairs(animator:GetPlayingAnimationTracks()) do
                        if track.Speed<1 and track.Speed>=0 then
                            log('anim'..track.Name,"animation '"..track.Name.."' speed "..tostring(track.Speed)..' -> 1')
                            pcall(function() track:AdjustSpeed(1) end)
                        end
                    end end
                    if state.debug then for object,previous in pairs(attributes) do for key,value in pairs(object:GetAttributes()) do
                        if previous[key]~=value then log('attr'..object.Name..key,'attribute '..object.Name..'.'..key..' = '..tostring(value)..' (was '..tostring(previous[key])..')') end
                    end end end
                end
                local function valid()
                    if token~=generation or runtime.os.clock()>expires or not root.Parent then stopGuard();return false end
                    return true
                end
                local previousY
                guardMaid:Give(run.Stepped:Connect(function(_,dt)
                    if not valid() then return end;restore()
                    if humanoid:GetState()==runtime.Enum.HumanoidStateType.Freefall then
                        local velocity=root.AssemblyLinearVelocity
                        if previousY and previousY<=0 and velocity.Y<=0 then
                            local expected=previousY-workspace.Gravity*dt
                            if velocity.Y>expected+.5 then root.AssemblyLinearVelocity=vector(velocity.X,expected,velocity.Z) end
                        end
                    else previousY=nil end
                end))
                guardMaid:Give(run.Heartbeat:Connect(function()
                    if not valid() then return end;restore()
                    if humanoid:GetState()==runtime.Enum.HumanoidStateType.Freefall then previousY=root.AssemblyLinearVelocity.Y end
                end))
                guardMaid:Give(run.RenderStepped:Connect(function() if valid() then restore() end end))
                guardMaid:Give(humanoid:GetPropertyChangedSignal('WalkSpeed'):Connect(function()
                    if token==generation and walkSpeed>0 and humanoid.WalkSpeed>0 and humanoid.WalkSpeed<walkSpeed then humanoid.WalkSpeed=walkSpeed end
                end))
            end
        end
        local function install(token)
            if not watching or token~=watchCycle then return false end
            if installation then return true end
            local node=services.ReplicatedFirst
            for _,name in ipairs({'Controllers','GameController','Effects','Registry','HitGround'}) do
                node=node and node:FindFirstChild(name)
            end
            if not node then return false end
            local ok,native=pcall(runtime.require,node)
            if not ok or type(native)~='table' or type(native.play)~='function' or not watching or token~=watchCycle then return false end
            local owned={native=native,original=native.play,dead=false}
            owned.wrapper=function(payload,...)
                local character=player.Character
                if owned.dead or not watching or not (state.changer or state.random) or type(payload)~='table'
                    or not character or payload.Character~=character or payload.IsOutOfBounds~=false
                    or payload.IsReplay==true or payload.IsPreview==true then return owned.original(payload,...) end
                local effect=state.effect
                if state.random then
                    local chosen=util.pick(names,state.pool)
                    if chosen then effect=chosen;ui.notify('Random Effect: '..catalog.name(chosen),nil,'score') end
                end
                if type(effect)~='string' or effect=='' then return owned.original(payload,...) end
                if not catalog.byId[effect]then return owned.original(payload,...)end
                -- Replace the native payload before any visual/sound is spawned.
                -- No second HitGround event, indicator, highlight or replay cue.
                local replacement=table.clone(payload)
                replacement.IsHardHit=effect~='GroundHit1'
                replacement.ScoreEffect=(effect~='GroundHit1' and effect~='GroundHit2') and effect or nil
                local kind=kinds[effect]
                if kind and state[kind] then protect(kind,kind=='slow' and state.slowTime or state.guardTime) end
                return owned.original(replacement,...)
            end
            local applied=pcall(function() native.play=owned.wrapper end)
            if not applied then owned.dead=true;return false end
            installation=owned;return true
        end
        local function stop()
            watching=false;watchCycle+=1;maid:Clean();stopGuard()
            local owned=installation;installation=nil
            if owned then
                owned.dead=true
                if owned.native.play==owned.wrapper then pcall(function() owned.native.play=owned.original end) end
            end
        end
        context.maid:Give(stop)
        local function start()
            if watching then return end
            watching=true;watchCycle+=1;local token=watchCycle;local pending
            local function attempt()
                pending=nil
                if not watching or token~=watchCycle or install(token) then return end
                pending=runtime.task.delay(1,attempt)
            end
            maid:Give(function() if pending then pcall(runtime.task.cancel,pending);pending=nil end end)
            attempt()
            if not installation then ui.notify('Waiting for the native score-effect handler.',5,'score') end
        end
        local function update() local enabled=state.changer or state.random;if enabled then start() else stop() end;inventory.mark('ScoreEffect',enabled) end
        inventory.painter('ScoreEffect',function(value) local effect=value or inventory.realEquipped.ScoreEffect;if effect then state.effect=effect end end)
        local function rebuild()
            names=table.clone(catalog.ids)
        end
        local function filtered()
            return catalog.search(search)
        end
        rebuild();state.effect=names[1] or state.effect
        local group=ui.group('Visuals','Score Effect','Left')
        local selected,pool
        local function refresh() local values=filtered();if selected then selected:SetValues(values) end;if pool then pool:SetValues(values) end end
        group:AddInput('effectsearch',{text='Search effects',placeholder='Effect name',default='',noSave=true,live=true,
            callback=function(value) search=tostring(value or '');refresh() end})
        selected=group:AddDropdown('effectselect',{text='Select Score Effect',values=filtered(),default=state.effect,
            formatLabel=catalog.name,stableOptions=true,scrollbar=true,maxOptions=8,rowHeight=22,callback=function(value)
            if value then state.effect=value;ui.notify('Selected Effect: '..catalog.name(value),nil,'score') end
        end})
        group:AddButton({text='Refresh effects',callback=function()catalog.refresh()end})
        group:AddToggle('scoreeffect',{text='ScoreEffect Changer',default=false,callback=function(value) state.changer=value;update() end})
        group:AddToggle('randomeffect',{text='Random Effect',tip='Pick a random effect every time you score',default=false,callback=function(value) state.random=value;update() end})
        group:AddToggle('supernovastick',{text='Anti-Pull',default=true,tip='Supernova, Black Hole, Ball Portal, Green Energy',callback=function(value) state.pull=value;if not value then stopGuard() end end})
        group:AddToggle('blockemote',{text='Anti-Emote',default=true,tip='',callback=function(value) state.emote=value;if not value then stopGuard() end end})
        group:AddToggle('blockslowmo',{text='Block Slow Motion',default=true,tip='Anti-Slow Motion',callback=function(value) state.slow=value;if not value then stopGuard() end end})
        group:AddSlider('supernovastickduration',{text='Protection Duration',tip='Seconds the protection stays active after the effect fires',default=4,min=1,max=10,step=.5,callback=function(value) state.guardTime=value end})
        group:AddSlider('slowmoduration',{text='Slow Motion Protection',tip='Seconds to keep your movement normal after a Time Stopper effect',default=8,min=2,max=20,step=.5,callback=function(value) state.slowTime=value end})
        group:AddToggle('slowmodebug',{text='Log Slow Motion Changes',default=false,noSave=true,tip='Prints what the Time Stopper effect changed to the console (F9), for troubleshooting',callback=function(value) state.debug=value end})
        pool=group:AddDropdown('randomeffectpool',{text='Random Effect Pool',tip='Empty means all effects',values=filtered(),default={},multi=true,preserveSelection=true,
            formatLabel=catalog.name,stableOptions=true,scrollbar=true,maxOptions=8,rowHeight=22,callback=function(values)
            state.pool={}
            for key,value in pairs(values or {}) do
                if type(key)=='string' and value==true then state.pool[key]=true
                elseif type(value)=='string' then state.pool[value]=true end
            end
        end})
        context.maid:Give(catalog.onChanged(function()rebuild();refresh()end))
    end
end

end

-- Module: features/sharp_cut
modules["features/sharp_cut"]=function(__bundleRequire)
-- Camera targets and a bounded search over body tilt plus equivalent camera partial.
-- Camera/root/joints/input and native hitbox registration are never written here.
local createFlight=__bundleRequire("features/sharp_flight")
local createModel=__bundleRequire("features/corner_tsh_model")
return function(runtime)
    local v=runtime.Vector3.new
    local flight,model=createFlight(runtime),createModel(runtime)
    local api={}
    local function finite(n)return type(n)=='number'and n==n and math.abs(n)<math.huge end
    local function valid(p)return runtime.typeof(p)=='Vector3'and finite(p.X)and finite(p.Y)and finite(p.Z)end
    local function dot(a,b)return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
    local function flat(p)
        if not valid(p)then return nil end
        local q=v(p.X,0,p.Z);return q.Magnitude>.001 and q.Unit or nil
    end
    function api.targets(spec)
        if not valid(spec.center)or not valid(spec.half)or not finite(spec.floor)or not finite(spec.radius)
            or not finite(spec.netZ)or(spec.sign~=1 and spec.sign~=-1)then return nil end
        local margin=spec.margin or 2
        if not finite(margin)or spec.radius<=0 then return nil end
        margin=math.max(margin,spec.radius+.5)
        if spec.half.X<=margin+1 then return nil end
        local attackLine=(spec.center.Z+spec.sign*spec.half.Z-spec.netZ)*spec.sign/3
        local far=attackLine-spec.radius-.25
        local near=spec.net and spec.net.halfDepth or spec.radius
        local requested=spec.depth or 10
        if not finite(requested)or not finite(near)or far<near+1 then return nil end
        local depth=math.clamp(requested,near+1,far)
        local out={}
        for _,side in {-1,1}do
            out[#out+1]={lane=-side*spec.sign>0 and 'Right'or 'Left',
                position=v(spec.center.X+side*(spec.half.X-margin),spec.floor+spec.radius,spec.netZ+spec.sign*depth),margin=margin,maxDepth=far}
        end
        return out
    end
    function api.select(cameraPosition,cameraLook,targets,sign,cone,lockedLane)
        local look=flat(cameraLook)
        if not valid(cameraPosition)or not look or look.Z*sign<=.025 or type(targets)~='table'then return nil end
        cone=finite(cone)and math.clamp(cone,5,35)or 25
        local threshold=math.cos(math.rad(cone));local best,score,second
        for _,target in ipairs(targets)do
            local direction=flat(target.position-cameraPosition)
            local alignment=direction and dot(look,direction)
            if(not lockedLane or target.lane==lockedLane)and alignment and alignment>=threshold then
                if not score or alignment>score then second=score;score=alignment;best=target
                elseif not second or alignment>second then second=alignment end
            end
        end
        -- Looking between symmetric points is not an instruction to pick a side.
        if second and score-second<.005 then return nil end
        return best
    end
    local function wrapped(angle)return (angle+math.pi)%(2*math.pi)-math.pi end
    local presets={{name='A',angle=-math.pi/2},{name='S+A',angle=-math.pi/4},
        {name='S+D',angle=math.pi/4},{name='D',angle=math.pi/2}}
    function api.supports(style)return model.isTsh(style)end
    function api.solve(spec)
        local targets=api.targets(spec)
        if not targets then return nil,'Court targets unavailable'end
        local selected=api.select(spec.cameraPosition,spec.cameraLook,targets,spec.sign,spec.cone,spec.lockedLane)
        if not selected then return nil,'Aim toward a sharp target'end
        if not model.isTsh(spec.style)then return nil,'Sharp model: TSH only'end
        if not finite(spec.normalCharge)or spec.normalCharge<.95 or spec.normalCharge>1.05 then return nil,'Use full normal charge'end
        if not finite(spec.charge)or not(spec.charge<=.03 or spec.charge>=.95 and spec.charge<=1.05)then return nil,'TSH charge outside measured range'end
        if not finite(spec.spikePower)or math.abs(spec.spikePower-1.3)>.001 then return nil,'Modified spike power'end
        if not valid(spec.origin)or not valid(spec.contact)or not valid(spec.tilt)then return nil,'Contact unavailable'end
        local gravity=model.gravity(spec.gravity,spec.charge)
        if not gravity then return nil,'Modified ball gravity'end
        local heading=flat(selected.position-spec.origin);local body=flat(spec.bodyLook);local camera=flat(spec.cameraLook)
        if not heading or not body or not camera or math.abs(heading.Z)<.05 then return nil,'Sharp angle unavailable'end
        -- Measured tilt_z and contact are BODY-local, not relative to redirected aim.
        -- Keep that feature definition when LookVector is changed independently.
        local right,back=v(-body.Z,0,body.X),-body
        local contact=spec.contact
        local move=v(spec.tilt.X,0,spec.tilt.Z);local nativeMagnitude=move.Magnitude
        if not finite(nativeMagnitude)or nativeMagnitude>1.01 or math.abs(spec.tilt.Y-1)>.01 then return nil,'Unsupported native tilt'end
        local nativeAngle=nativeMagnitude>.05 and math.atan2(dot(move,right),dot(move,back))or 0
        local cameraRight,cameraBack=v(-camera.Z,0,camera.X),-camera
        local maxCorrection=math.rad(math.clamp(spec.partialAssist or 60,0,90))
        local managed=spec.autoTilt~=false
        local distance=v(selected.position.X-spec.origin.X,0,selected.position.Z-spec.origin.Z).Magnitude
        local netDistance=math.abs((spec.netZ-spec.origin.Z)/heading.Z)
        local maxError=finite(spec.maxError)and math.clamp(spec.maxError,.001,.6)or .6
        local fixed=spec.fixedTilt==true
        local best,evaluations
        evaluations=0
        local function control(z,magnitude)
            if fixed then return {tilt=spec.tilt,partial=0,name='Native'}end
            if magnitude<=.05 then return {tilt=v(0,spec.tilt.Y,0),partial=0,name='Neutral'}end
            local x=math.sqrt(math.max(0,magnitude*magnitude-z*z));local chosen
            for _,side in {-1,1}do
                local tilt=right*(side*x)+back*z
                local angle=math.atan2(dot(tilt,right),dot(tilt,back))
                if managed then
                    local cameraAngle=math.atan2(dot(tilt,cameraRight),dot(tilt,cameraBack))
                    for _,preset in ipairs(presets)do
                        local partial=wrapped(cameraAngle-preset.angle)
                        if math.abs(partial)<=maxCorrection+1e-7 then
                            local cost=math.abs(partial)+.02*math.abs(wrapped(angle-nativeAngle))
                            if not chosen or cost<chosen.cost then chosen={tilt=tilt+v(0,spec.tilt.Y,0),partial=partial,name=preset.name,cost=cost}end
                        end
                    end
                else
                    local partial=wrapped(angle-nativeAngle)
                    if math.abs(partial)<=maxCorrection+1e-7 and(not chosen or math.abs(partial)<chosen.cost)then
                        chosen={tilt=tilt+v(0,spec.tilt.Y,0),partial=partial,name='Manual',cost=math.abs(partial)}
                    end
                end
            end
            return chosen
        end
        local function evaluate(z,magnitude)
            evaluations+=1
            local horizontal,vertical=model.predict(spec.charge,z,contact,spec.origin.Y-spec.floor,netDistance)
            if not horizontal then return nil end
            local result=flight.flight(spec.origin,heading,horizontal,vertical,gravity,spec.step,selected.position.Y,spec.net)
            if not result then return nil end
            local error=result.distance-distance;local p=result.position
            local inside=math.abs(p.X-spec.center.X)<=spec.half.X-math.max(spec.radius+.25,selected.margin-.6)
                and math.abs(p.Z-spec.center.Z)<=spec.half.Z-selected.margin
                and(p.Z-spec.netZ)*spec.sign>spec.radius+.5
                and(p.Z-spec.netZ)*spec.sign<=selected.maxDepth
            if not result.blocked and inside and math.abs(error)<=maxError then
                local candidate=control(z,magnitude)
                if candidate then
                    local score=math.abs(error)+math.abs(candidate.partial)*.02
                    if not best or score<best.score then
                        result.direction=heading;result.tilt=candidate.tilt;result.error=math.abs(error);result.score=score
                        result.lane=selected.lane;result.target=selected.position;result.partialDelta=math.deg(candidate.partial)
                        result.tiltName=candidate.name;result.tiltZ=z;result.modelContact=contact;result.modelBodyLook=body
                        result.bodyAimDegrees=math.deg(math.acos(math.clamp(dot(body,heading),-1,1)))
                        result.horizontal=horizontal;result.vertical=vertical;result.gravity=gravity;best=result
                    end
                end
            end
            return error
        end
        if fixed then
            evaluate(dot(move,back),nativeMagnitude)
        elseif managed or nativeMagnitude<=.05 then evaluate(0,0)end
        local magnitude=managed and 1 or nativeMagnitude
        if not fixed and magnitude>.05 then
            local previousZ,previousError=-magnitude,evaluate(-magnitude,magnitude)
            for i=1,24 do
                local z=-magnitude+2*magnitude*i/24
                local error=evaluate(z,magnitude)
                if error and previousError and error*previousError<0 then
                    local lo,hi,loError=previousZ,z,previousError
                    for _=1,12 do
                        local mid=(lo+hi)*.5;local current=evaluate(mid,magnitude)
                        if not current then break end
                        if current*loError>0 then lo=mid;loError=current else hi=mid end
                    end
                end
                previousZ,previousError=z,error
            end
        end
        if not best then return nil,fixed and 'No safe sharp with current native tilt'or 'No safe sharp: tilt/partial or contact limit'end
        best.evaluations=evaluations
        return best
    end
    return api
end

end

-- Module: features/sharp_flight
modules["features/sharp_flight"]=function(__bundleRequire)
-- Gravity-first free flight, including the native spherecast's -1 stud/s.
-- Closed-form step counts avoid a frame-by-frame simulation inside Interact.
return function(runtime)
    local vector=runtime.Vector3.new
    local abs,sqrt=math.abs,math.sqrt
    local function finite(n) return type(n)=='number' and n==n and abs(n)<math.huge end
    local function valid(v) return runtime.typeof(v)=='Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z) end
    local api={}

    function api.flight(origin,flat,horizontal,vertical,gravity,step,contactY,net)
        if not valid(origin) or not valid(flat) or not finite(horizontal) or horizontal<=.001
            or not finite(vertical) or not finite(gravity) or gravity<=0 or not finite(step) or step<=0
            or not finite(contactY) or origin.Y<=contactY then return nil end
        step=math.clamp(step,1/240,1/15)
        local a=.5*gravity*step*step
        local b=a-vertical*step
        local c=origin.Y-contactY-step
        local n=1
        if not (vertical-gravity*step<1 and origin.Y+(vertical-gravity*step-1)*step<=contactY) then
            local discriminant=b*b+4*a*c
            if discriminant<0 then return nil end
            -- Avoid cancellation for downward launches.
            local denominator=sqrt(discriminant)+b
            local root=b>=0 and c>=0 and denominator>0 and 2*c/denominator or (sqrt(discriminant)-b)/(2*a)
            n=math.max(1,math.ceil(root-1e-9))
        end
        local function height(k) return origin.Y+k*step*vertical-a*k*(k+1) end
        local function crosses(k) return vertical-k*gravity*step<1 and height(k)-step<=contactY end
        if n>1 and crosses(n-1) then n-=1 end
        if not crosses(n) then n+=1 end
        if not crosses(n) or n*step>12+step then return nil end
        local before=height(n-1)
        local cast=(vertical-n*gravity*step-1)*step
        if cast>=0 then return nil end
        local fraction=math.clamp((contactY-before)/cast,0,1)
        local time=(n-1+fraction)*step
        local distance=horizontal*time
        local blocked=false
        if net then
            local enter,leave=0,time
            for _,axis in {'X','Z'} do
                local center=axis=='X' and net.x or net.z
                local half=axis=='X' and net.halfWidth or net.halfDepth
                local velocity=flat[axis]*horizontal
                if abs(velocity)<1e-9 then
                    if abs(origin[axis]-center)>half then enter=math.huge;break end
                else
                    local t0,t1=(center-half-origin[axis])/velocity,(center+half-origin[axis])/velocity
                    if t0>t1 then t0,t1=t1,t0 end
                    enter=math.max(enter,t0);leave=math.min(leave,t1)
                end
            end
            if enter<=leave then
                -- Conservative lower envelope of the discrete cast segments.
                -- Concavity puts its minimum at an end of the net interval.
                local function low(t)
                    return origin.Y+vertical*t-.5*gravity*t*(t+step)-step-gravity*step*step/8
                end
                blocked=math.min(low(enter),low(leave))<=net.top
            end
        end
        return {distance=distance,time=time,blocked=blocked,
            position=vector(origin.X+flat.X*distance,contactY,origin.Z+flat.Z*distance)}
    end

    return api
end

end

-- Module: features/sharp_markers
modules["features/sharp_markers"]=function(__bundleRequire)
-- Two optional, non-collidable client markers. They never become game balls.
return function(runtime)
    return function(context)
        local api={};local folder;local entries={}
        function api.Hide()
            if folder then folder:Destroy();folder=nil end
            table.clear(entries)
        end
        function api.Show(targets,selected,sent,prefix)
            if not targets then api.Hide();return end
            prefix=prefix or 'Sharp'
            if not folder or not folder.Parent then
                api.Hide();folder=runtime.Instance.new('Folder');folder.Name=context.tag..'_SharpTargets';folder.Parent=context.S.Workspace
            end
            for _,target in ipairs(targets)do
                local entry=entries[target.lane]
                if not entry then
                    local part=runtime.Instance.new('Part');part.Name='Sharp'..target.lane
                    part.Shape=runtime.Enum.PartType.Ball;part.Size=runtime.Vector3.new(.5,.5,.5)
                    part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false;part.CastShadow=false
                    part.Material=runtime.Enum.Material.Neon;part.Parent=folder
                    local gui=runtime.Instance.new('BillboardGui');gui.Name='Label';gui.Size=runtime.UDim2.fromOffset(100,22)
                    gui.StudsOffset=runtime.Vector3.new(0,1.5,0);gui.AlwaysOnTop=true;gui.MaxDistance=180;gui.Parent=part
                    local text=runtime.Instance.new('TextLabel');text.BackgroundTransparency=1;text.Size=runtime.UDim2.fromScale(1,1)
                    text.Font=runtime.Enum.Font.GothamSemibold;text.TextSize=12;text.Text='Sharp '..target.lane;text.TextStrokeTransparency=.4;text.Parent=gui
                    entry={part=part,text=text};entries[target.lane]=entry
                end
                entry.part.Position=target.position
                local chosen=target.lane==selected
                local color=chosen and(sent and runtime.Color3.fromRGB(98,232,156)or runtime.Color3.fromRGB(255,201,105))or runtime.Color3.fromRGB(119,177,255)
                entry.text.Text=prefix..' '..target.lane..(chosen and(sent and ' | assisted'or ' | selected')or '')
                entry.part.Color=color;entry.part.Transparency=chosen and .1 or .35;entry.text.TextColor3=color
            end
        end
        context.maid:Give(api.Hide)
        return api
    end
end

end

-- Module: features/sharp_pose
modules["features/sharp_pose"]=function(__bundleRequire)
-- Native movement-input adapter. The game owns tilt values, joints and UpdateTilt.
-- No synthetic key events, joint transforms, jump-function replacements or attack writes.
return function(runtime)
    local v=runtime.Vector3.new
    local function valid(p)
        return runtime.typeof(p)=='Vector3'and p.X==p.X and p.Y==p.Y and p.Z==p.Z
            and math.abs(p.X)<math.huge and math.abs(p.Y)<math.huge and math.abs(p.Z)<math.huge
    end
    return function(context)
        local player,input=context.LP,context.S.UserInputService
        local api={applied=0,errors=0,reason='Native input inactive'}
        local enabled,focused,provider=false,true,nil
        local handlers,orchestrator,jumpModule,special,entry,blocked
        local retryAt=0;local listeners={}
        local function child(parent,name)return parent and parent:FindFirstChild(name)end
        local function module(item)
            if not item then return nil end
            local ok,value=pcall(runtime.require,item);return ok and type(value)=='table'and value or nil
        end
        local function release(e,zero)
            if not e or not e.active then return end
            e.active=false;e.held=nil;e.stroke=nil;e.wasSpiking=false;e.skipStroke=nil;e.goal=nil
            if e.controls.moveFunction~=e.wrapper or e.character~=player.Character or not e.humanoid
                or not e.humanoid.Parent or e.humanoid.Health<=0 or not e.user then return end
            local saved=e.user
            local move,relative=saved.move,saved.relative
            if zero then move=v(0,0,0);relative=false end
            pcall(e.original,player,move,relative,table.unpack(saved.args,1,saved.args.n))
        end
        local function uninstall()
            local e=entry;entry=nil
            if not e then return end
            release(e,not focused);e.dead=true
            if e.controls.moveFunction==e.wrapper then pcall(function()e.controls.moveFunction=e.original end)end
        end
        local function state()
            if not enabled or context.unloaded or not focused then return nil,'Native input paused'end
            if not handlers or not handlers.States or not jumpModule then return nil,'Native jump unavailable'end
            if type(input.GetFocusedTextBox)=='function'and input:GetFocusedTextBox()then return nil,'Typing: manual controls'end
            local jump=jumpModule._CachedContext
            local client=type(jump)=='table'and jump.Client
            local flags=type(jump)=='table'and jump.State
            local character=player.Character;local hum=client and client.Humanoid
            local root=client and client.Root
            if not character or not character.Parent or not client or client.Character~=character
                or not hum or not hum.Parent or hum.Health<=0 or hum.Sit or not root or not root.Parent or root.Anchored
                or not flags or flags.HasLanded or not flags.HasLifted or hum.FloorMaterial~=runtime.Enum.Material.Air
                or type(handlers.States.IsJumping)~='function'or not handlers.States.IsJumping()then return nil,'Native airborne jump required'end
            local properties=jump.Properties or {}
            local values=handlers.Values or {}
            local air=context.ui.toggles.airmove
            if properties.IsRedirect or properties.IsStrafe or flags.IsStrafe or hum.AutoRotate==true
                or player:GetAttribute('Ability_Current')=='RedirectionJump'
                or player:GetAttribute('Modifier_RedirectionJump')==true
                or values.Flags and values.Flags.IgnoreJumpVelocity or air and air.Value then return nil,'Manual air/redirection controls'end
            if player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true then return nil,'Native serve controls'end
            if type(handlers.States.IsServing)=='function'and handlers.States.IsServing()
                or type(handlers.States.IsStunned)=='function'and handlers.States.IsStunned()then return nil,'Native jump unavailable'end
            local move=values.CurrentMove
            if move and move~='Spike'then return nil,'Other move: manual controls'end
            local active=orchestrator and orchestrator._activeContext
            if type(handlers.States.IsBusy)=='function'and handlers.States.IsBusy()and move~='Spike'
                and not(active and active.Move=='Spike')then return nil,'Other action: manual controls'end
            return jump,move=='Spike'or active and active.Move=='Spike',active
        end
        local function install()
            if not enabled then return end
            if entry then
                if entry.controls.moveFunction==entry.wrapper then return end
                blocked=entry.controls;uninstall();api.reason='Movement owner changed';return
            end
            if runtime.os.clock()<retryAt then return end
            retryAt=runtime.os.clock()+.5
            local controllers=child(context.S.ReplicatedFirst,'Controllers')
            local game=child(controllers,'GameController')
            local move=child(child(game,'Actions'),'Move')
            handlers=module(child(game,'Handlers'))
            orchestrator=module(child(child(move,'DoMove'),'Orchestrator'))
            jumpModule=module(child(move,'Jump'))
            special=context.knit.controller('SpecialController')
            local scripts=child(player,'PlayerScripts');local playerModule=module(child(scripts,'PlayerModule'))
            local ok,controls=pcall(function()return playerModule and playerModule:GetControls()end)
            if not ok or type(controls)~='table'or type(controls.moveFunction)~='function'or controls==blocked then
                api.reason='Native PlayerModule input unavailable';return
            end
            if not handlers or not handlers.Values or not jumpModule then api.reason='Native jump unavailable';return end
            local e={controls=controls,original=controls.moveFunction,dead=false,active=false}
            e.wrapper=function(who,moveVector,cameraRelative,...)
                if e.dead or not enabled or who~=player then return e.original(who,moveVector,cameraRelative,...)end
                e.user={move=moveVector,relative=cameraRelative,args=table.pack(...)}
                local ok,goal=pcall(function()
                    if controls.controlsEnabled==false or not controls.activeController or controls.activeController.enabled==false
                        then e.held=nil;e.stroke=nil;e.wasSpiking=false;e.skipStroke=nil;e.goal=nil;api.reason='Native controls disabled';return end
                    local jump,spiking,stroke=state()
                    if not jump then api.reason=spiking;e.held=nil;e.stroke=nil;e.jump=nil;e.wasSpiking=false;e.skipStroke=nil;return end
                    if e.jump~=jump then
                        e.jump=jump;e.held=nil;e.stroke=nil;e.wasSpiking=false;e.skipStroke=nil;e.active=false;e.goal=nil
                    end
                    local newStroke=spiking and(not e.wasSpiking or e.stroke and stroke and e.stroke~=stroke)
                    if not spiking then e.held=nil;e.stroke=nil;e.skipStroke=nil end
                    if newStroke then
                        e.held=e.active and e.goal and v(e.goal.X,1,e.goal.Z)or nil
                        e.skipStroke=e.held==nil
                    end
                    e.wasSpiking=spiking
                    if spiking and e.skipStroke then api.reason='Spike already started: native manual tilt';e.stroke=stroke;return end
                    local value
                    if spiking and e.held then value=e.held
                    elseif provider then value=provider(jump)end
                    if not valid(value)or math.abs(value.Y-1)>.001 or v(value.X,0,value.Z).Magnitude>1.001 then
                        api.reason='No native tilt plan';return
                    end
                    if spiking then e.held=value;e.stroke=stroke else e.held=nil;e.stroke=nil end
                    e.character=jump.Client.Character;e.humanoid=jump.Client.Humanoid
                    return v(value.X,0,value.Z)
                end)
                if ok and goal then
                    e.active=false
                    local result=table.pack(e.original(who,goal,false,...))
                    e.active=true;e.appliedAt=runtime.os.clock();e.goal=goal;api.applied+=1;api.reason='Native tilt active'
                    return table.unpack(result,1,result.n)
                end
                if not ok then api.errors+=1;api.reason='Native input calculation unavailable' end
                e.active=false
                return e.original(who,moveVector,cameraRelative,...)
            end
            local assigned=pcall(function()controls.moveFunction=e.wrapper end)
            if assigned then entry=e;api.reason='Native input ready'else e.dead=true;api.reason='Native input is read-only'end
        end
        function api.Ready()return enabled and entry~=nil and not entry.dead and entry.controls.moveFunction==entry.wrapper end
        function api.Active()
            return api.Ready()and entry.active and runtime.os.clock()-(entry.appliedAt or -math.huge)<.2
        end
        function api.Rebase()
            if not entry then return end
            entry.active=false;entry.goal=nil;entry.held=nil;entry.stroke=nil;entry.jump=nil;entry.wasSpiking=false;entry.skipStroke=nil
            api.reason='Body aligned: waiting for fresh native input'
        end
        function api.Preview()
            if not api.Ready()then return nil,api.reason end
            local jump,reason=state()
            if not jump then return nil,reason end
            local active=orchestrator and orchestrator._activeContext
            local charge=active and active.Move=='Spike'and active.Charge
            if charge==nil and type(handlers.States.Charge)=='function'then charge=handlers.States.Charge()end
            if charge==nil then charge=1 end
            if not special or type(special.ChargeSpring)~='function'then return nil,'Native TSH charge unavailable'end
            local direction=jump.Client.Humanoid.MoveDirection
            local tilt=valid(direction)and v(direction.X,1,direction.Z)or handlers.Values.TiltDirection
            return {Charge=charge,SpecialCharge=special.ChargeSpring(),TiltDirection=tilt}
        end
        function api.Step()if enabled then install()end end
        function api.Start(callback)
            if enabled then api.Stop()end
            enabled=true;focused=true;provider=callback;blocked=nil;retryAt=0;install()
            if input.WindowFocusReleased then listeners[#listeners+1]=input.WindowFocusReleased:Connect(function()
                focused=false;release(entry,true);api.reason='Window unfocused: manual controls'
            end)end
            if input.WindowFocused then listeners[#listeners+1]=input.WindowFocused:Connect(function()focused=true end)end
        end
        function api.Stop()
            enabled=false;provider=nil;uninstall()
            for _,connection in ipairs(listeners)do connection:Disconnect()end
            table.clear(listeners);handlers,orchestrator,jumpModule,special=nil,nil,nil,nil;blocked=nil;retryAt=0
            api.reason='Native input inactive'
        end
        context.maid:Give(api.Stop)
        return api
    end
end

end

-- Module: features/shift_indicator
modules["features/shift_indicator"]=function(__bundleRequire)
-- Presentation only: highlight the existing Game HUD's mouse-lock artwork.
-- Native input, lock state, camera, handlers and button contents stay untouched.
return function(runtime)
    return function(context)
        local player,run=context.LP,context.S.RunService
        local blue=runtime.Color3.fromRGB(0,166,255)
        local white=runtime.Color3.new(1,1,1)
        local enabled,dead=false,false
        local gui,added,heartbeat;local scanAt=0
        local tracked={};local api={}
        local function same(a,b)
            return runtime.typeof(a)=='Color3' and runtime.typeof(b)=='Color3'
                and math.abs(a.R-b.R)<1e-6 and math.abs(a.G-b.G)<1e-6 and math.abs(a.B-b.B)<1e-6
        end
        local function nativeColor()
            -- A native write of blue while already blue emits no property signal.
            -- Read its source when restoring; never set or wrap this controller.
            local ok,value=pcall(function()
                local controller=context.knit.controller('MouseLockController')
                return controller and type(controller.Enabled)=='function' and controller.Enabled()
            end)
            if ok and type(value)=='boolean' then return value and blue or white end
            return nil
        end
        local function target(button)
            if not gui or not button:IsA('ImageButton')
                or (button.Name~='MouseLockComputer' and button.Name~='MouseLock') then return false end
            local game=button.Parent;local interface=game and game.Parent
            if not game or game.Name~='Game' or not game:IsA('Frame')
                or not interface or interface.Name~='Interface' or not interface:IsA('ScreenGui')
                or interface.Parent~=gui then return false end
            local icon,key=button:FindFirstChild('Icon'),button:FindFirstChild('Key')
            local actions=game:FindFirstChild('InGameActionsBar')
            return icon and icon:IsA('ImageLabel') and key and key:IsA('ImageLabel')
                and actions and actions:IsA('Frame') or false
        end
        local function forget(button,restore)
            local entry=tracked[button];if not entry then return end
            tracked[button]=nil
            for _,connection in ipairs(entry.connections) do connection:Disconnect() end
            if restore then pcall(function()
                if same(button.ImageColor3,blue) then
                    local color=nativeColor() or entry.native
                    if color then button.ImageColor3=color end
                end
            end) end
        end
        local function paint(button)
            local entry=tracked[button]
            if not enabled or not entry or entry.writing then return end
            if not target(button) then forget(button,true);return end
            if same(button.ImageColor3,blue) then return end
            entry.writing=true
            pcall(function() button.ImageColor3=blue end)
            entry.writing=false
        end
        local function track(button)
            if tracked[button] or not target(button) then return end
            local entry={native=button.ImageColor3,writing=false,connections={}}
            tracked[button]=entry
            entry.connections[#entry.connections+1]=button:GetPropertyChangedSignal('ImageColor3'):Connect(function()
                if entry.writing or tracked[button]~=entry then return end
                local value=button.ImageColor3
                -- Ignore our own blue, including deferred property notifications.
                if not same(value,blue) then entry.native=value end
                paint(button)
            end)
            entry.connections[#entry.connections+1]=button.AncestryChanged:Connect(function()
                if tracked[button]==entry and not target(button) then forget(button,true) end
            end)
            entry.connections[#entry.connections+1]=button:GetPropertyChangedSignal('Name'):Connect(function()
                if tracked[button]==entry and not target(button) then forget(button,true) end
            end)
            paint(button)
        end
        local function release()
            local buttons={};for button in pairs(tracked) do buttons[#buttons+1]=button end
            for _,button in ipairs(buttons) do forget(button,true) end
        end
        local function scan(force)
            if not enabled or dead then return end
            local nextGui=player:FindFirstChildOfClass('PlayerGui')
            if nextGui~=gui then
                release()
                if added then added:Disconnect();added=nil end
                gui=nextGui;scanAt=0
                if gui then
                    added=gui.DescendantAdded:Connect(function(child)
                        if not enabled or dead then return end
                        track(child)
                        if child.Parent then track(child.Parent) end
                    end)
                end
            end
            if not force and runtime.os.clock()<scanAt then return end
            scanAt=runtime.os.clock()+1
            for button in pairs(tracked) do if not target(button) then forget(button,true) end end
            if gui then for _,child in ipairs(gui:GetDescendants()) do track(child) end end
        end
        function api.SetEnabled(value)
            value=value==true
            if dead or value==enabled then return end
            enabled=value
            if enabled then
                scanAt=0;scan(true)
                heartbeat=run.Heartbeat:Connect(function() scan(false) end)
            else
                if heartbeat then heartbeat:Disconnect();heartbeat=nil end
                if added then added:Disconnect();added=nil end
                release();gui=nil;scanAt=0
            end
        end
        function api.Destroy()
            if dead then return end
            api.SetEnabled(false);dead=true
        end
        context.maid:Give(api.Destroy)
        return api
    end
end

end

-- Module: features/spikesettings
modules["features/spikesettings"]=function(__bundleRequire)
-- Initializer 588; helpers 1153-1169 and 5552-5566. V42 adds scoped TSH bar control.
local createTshBarLock=__bundleRequire("features/tsh_bar_lock")
local createTshBarVisual=__bundleRequire("features/tsh_bar_visual")
local createTshBarLegit=__bundleRequire("features/tsh_bar_lock_legit")
local createTshMinimum=__bundleRequire("features/tsh_bar_minimum")
local createBallHitbox=__bundleRequire("features/ball_hitbox")
return function(runtime)
    return function(context)
        local ui,player,services=context.ui,context.LP,context.S
        local workspace,storage=services.Workspace,services.ReplicatedStorage
        ui.registerNotify('spikesettings','Spike Settings')
        local state={redirect=false,silent=false,sanju=false,maxcharge=false}
        local tshBarLock=createTshBarLock(runtime)(context)
        local tshBarVisual=createTshBarVisual(runtime)(context)
        local tshBarLegit=createTshBarLegit(runtime)(context)
        local tshMinimum=createTshMinimum(runtime)(context)
        local ballHitbox=createBallHitbox(runtime)(context)
        local target,targetUntil,removeHook,float=nil,0,nil,nil
        local physics;local ballList={};local busy=false
        local muteMaid=context.Maid.new();local connections,sounds,boxes={},{},{}
        local function allBalls()
            table.clear(ballList)
            for _,child in ipairs(workspace:GetChildren()) do if child:IsA('Model') and child.Name:match('^CLIENT_BALL_%d+$') then ballList[#ballList+1]=child end end
            return ballList
        end
        local function ballPart(ball)
            if ball.PrimaryPart then return ball.PrimaryPart end
            for _,part in ipairs(ball:GetChildren()) do if part:IsA('BasePart') and part.Name~='HITBOX.BALL' then return part end end
        end
        local function geometry()
            if physics==nil then local ok,value=pcall(runtime.require,storage.Common.Physics);physics=ok and value or false end
            if physics and physics._getCourtlines then
                local ok,part=pcall(physics._getCourtlines)
                if ok and part and part:IsA('BasePart') then return part.Position,part.Size*.5,part.Position.Y end
            end
            local map=workspace:FindFirstChild('Map');local court=map and map:FindFirstChild('Court')
            if court then return court.Position,court.Size*.5-runtime.Vector3.new(1,0,1),court.Position.Y+court.Size.Y*.5 end
            return nil
        end
        local function aim(root)
            local center,half,floor=geometry()
            if not center then return nil end
            local map=workspace:FindFirstChild('Map');local collide=map and map:FindFirstChild('BallCollideOnly');local net=collide and collide:FindFirstChild('Net')
            local netZ=net and net.Position.Z or center.Z
            local netTop=net and net.Position.Y+net.Size.Y*.5 or floor+8
            local team=player.Team;local index=team and team:GetAttribute('Index')
            local sign=index==1 and 1 or index==2 and -1 or root.Position.Z<netZ and 1 or -1
            local nearest,distance=nil,math.huge
            for _,ball in ipairs(allBalls()) do local part=ballPart(ball);if part then local current=(part.Position-root.Position).Magnitude;if current<distance then distance=current;nearest=part end end end
            local position=nearest and nearest.Position or root.Position+runtime.Vector3.new(0,6,0)
            local slope=math.clamp(.45*(position.Y-netTop)/math.max(math.abs(netZ-position.Z),2),-.05,.3)
            local depth=math.max(half.Z-2,1)
            local goal=runtime.Vector3.new(center.X+(position.X-center.X)*.25,floor,center.Z+sign*depth*.55)
            local flat=runtime.Vector3.new(goal.X-position.X,0,goal.Z-position.Z)
            if flat.Magnitude<.01 then return nil end
            return (flat.Unit-runtime.Vector3.new(0,slope,0)).Unit
        end
        local function restoreMute()
            muteMaid:Clean()
            for _,connection in ipairs(connections) do pcall(function() connection:Enable() end) end
            for _,saved in ipairs(sounds) do if saved.inst.Parent then pcall(function() saved.inst.Volume=saved.level end) end end
            for _,saved in ipairs(boxes) do
                saved()
            end
            table.clear(connections);table.clear(sounds);table.clear(boxes);busy=false
        end
        local function muteConnections(remote)
            local get=context.env.fn('getconnections')
            if not get or not remote then return end
            local ok,list=pcall(get,remote.OnClientEvent)
            if ok and type(list)=='table' then
                for _,connection in ipairs(list) do pcall(function()
                    if connection.Enabled~=false then connection:Disable();connections[#connections+1]=connection end
                end) end
            end
        end
        local function muteSound(object)
            if not object:IsA('Sound') then return end
            sounds[#sounds+1]={inst=object,level=object.Volume}
            pcall(function() object.Volume=0;object:Stop() end)
        end
        local function beginMute(character)
            muteConnections(context.knit.remote('BallService','RE','Effects'))
            muteConnections(context.knit.remote('GameService','RE','Effect'))
            for _,parent in ipairs({workspace,services.SoundService,character}) do muteMaid:Give(parent.DescendantAdded:Connect(muteSound)) end
            for _,ball in ipairs(allBalls()) do
                boxes[#boxes+1]=ballHitbox.Push(ball,{radius=300})
            end
        end
        context.maid:Give(restoreMute)
        local function intercept(payload)
            if type(payload)~='table' then return false end
            local move=payload.Move
            if move~='Spike' and move~='ServeSpike' then return false end
            if move=='Spike' then
                local sharp=context.autoSharpAim
                if type(sharp)=='function'then
                    local ok,applied=pcall(sharp,payload)
                    if ok and applied then return false end
                end
                if state.redirect and(type(context.autoCornerAim)~='function'or type(sharp)=='function')then
                    local camera=workspace.CurrentCamera
                    if camera then local look=camera.CFrame.LookVector;payload.LookVector=look;payload.Direction=look;if payload.MoveDirection then payload.MoveDirection=look end end
                end
                if state.sanju then
                    local tilt,look=payload.TiltDirection,payload.LookVector
                    if runtime.typeof(tilt)=='Vector3' and runtime.typeof(look)=='Vector3' and (math.abs(tilt.X)>.01 or math.abs(tilt.Z)>.01) then
                        local direction=runtime.Vector3.new(look.X+tilt.X*.3,look.Y,look.Z+tilt.Z*.3)
                        if direction.Magnitude>0 then payload.LookVector=direction.Unit end
                        payload.TiltDirection=runtime.Vector3.new(tilt.X*1.35,tilt.Y,tilt.Z*1.35)
                    end
                end
            end
            if target and runtime.os.clock()<targetUntil then
                payload.LookVector=target;payload.Direction=target
                local tilt=payload.TiltDirection;local flat=runtime.Vector3.new(target.X,0,target.Z)
                if runtime.typeof(tilt)=='Vector3' and flat.Magnitude>.01 then
                    local length=runtime.Vector3.new(tilt.X,0,tilt.Z).Magnitude
                    if length>.05 then local value=flat.Unit*length;payload.TiltDirection=runtime.Vector3.new(value.X,tilt.Y,value.Z) end
                end
            end
            -- Corner is an explicit direction mode and must win regardless of hook registration order.
            if type(context.autoCornerAim)=='function' then context.autoCornerAim(payload) end
            return false
        end
        local function updateHook()
            if state.redirect or state.silent or state.sanju then
                if not removeHook then
                    local remote=context.knit.remote('BallService','RF','Interact')
                    if not remote then ui.notify('Spike Settings: Interact remote not found',nil,'spikesettings');return end
                    removeHook=context.hooks.add(remote,'InvokeServer',intercept)
                    if not removeHook then ui.notify('Spike Settings: hooks are not available on this executor',nil,'spikesettings') end
                end
            elseif removeHook then removeHook();removeHook=nil;target=nil end
        end
        local function silentSpike()
            if not state.silent or busy then return end
            local fire=context.env.firesignal or runtime.firesignal
            local remote=context.knit.remote('BallService','RE','DoMove')
            if not fire or not remote then ui.notify('Silent Spike: needs firesignal and the DoMove remote',nil,'spikesettings');return end
            local character=player.Character;local root=character and character:FindFirstChild('HumanoidRootPart')
            if not root then return end
            local camera=workspace.CurrentCamera;local direction=aim(root) or camera and camera.CFrame.LookVector
            if not direction then return end
            busy=true;updateHook();target=direction;targetUntil=runtime.os.clock()+.8
            beginMute(character)
            local ok=pcall(fire,remote.OnClientEvent,'Spike',false,false,direction)
            if not ok then restoreMute();return end
            runtime.task.delay(.3,restoreMute)
        end
        local function showFloat(visible)
            if visible and not float then
                float=context.floatbtn.new({name='SilentSpike',text='Spike',color=runtime.Color3.fromRGB(255,165,0),pos=runtime.UDim2.new(.5,-25,.85,-25),onClick=silentSpike})
            elseif float then float:SetVisible(visible) end
        end
        context.maid:Give(function()
            state.redirect=false;state.silent=false;state.sanju=false;state.maxcharge=false
            if removeHook then removeHook() end
            target=nil
        end)
        local group=ui.group('Main','Spike Settings','Left');context.spikeGroup=group
        group:AddToggle('redirectspike',{text='Redirect Spike',tip='Redirect spike to camera direction',callback=function(value) state.redirect=value;updateHook() end})
        group:AddToggle('newspike',{text='Silent Spike',tip='Spike with no animation or sound',callback=function(value) state.silent=value;showFloat(value);updateHook() end})
        group:AddKeybind('newspikebind',{text='Silent Spike bind',default='R',callback=silentSpike})
        group:AddToggle('sanju',{text='Sanju Tilt',tip='Sanju tilt effect',callback=function(value) state.sanju=value;updateHook() end})
        -- Keep the saved ID so V41 profiles continue to restore the renamed toggle.
        group:AddToggle('maxcharge',{text='TSH Bar Lock',tip='Original ground charging, reduced loss and gradual air charging; HUD animates with normal game rules and can differ from real charge',callback=function(value)
            local own=ui.toggles.maxcharge;if own and own.Value~=value then return end
            if value then
                tshMinimum.SetEnabled(false)
                local minimum=ui.toggles.maxchargeminimum;if minimum and minimum.Value then minimum:SetValue(false)end
                tshBarLegit.SetEnabled(false)
                local other=ui.toggles.maxchargelegit;if other and other.Value then other:SetValue(false) end
            end
            state.maxcharge=value;tshBarLock.SetEnabled(value);tshBarVisual.SetEnabled(value)
        end})
        group:AddToggle('maxchargelegit',{text='TSH Bar Lock Legit',tip='Smooth native charge, small direction loss and gradual air gain above 75%; native serving. Separate mode.',callback=function(value)
            local own=ui.toggles.maxchargelegit;if own and own.Value~=value then return end
            if value then
                tshMinimum.SetEnabled(false)
                local minimum=ui.toggles.maxchargeminimum;if minimum and minimum.Value then minimum:SetValue(false)end
                tshBarVisual.SetEnabled(false)
                tshBarLock.SetEnabled(false)
                local other=ui.toggles.maxcharge;if other and other.Value then other:SetValue(false) end
            end
            tshBarLegit.SetEnabled(value)
        end})
        group:AddToggle('maxchargeminimum',{text='TSH Barlock Minimum',tip='Native charge and loss; use 100% only while the original charge meets your threshold',default=false,callback=function(value)
            local own=ui.toggles.maxchargeminimum;if own and own.Value~=value then return end
            if value then
                tshBarLock.SetEnabled(false);tshBarVisual.SetEnabled(false);tshBarLegit.SetEnabled(false)
                for _,id in {'maxcharge','maxchargelegit'}do local other=ui.toggles[id];if other and other.Value then other:SetValue(false)end end
            end
            tshMinimum.SetEnabled(value)
        end})
        group:AddSlider('maxchargeminpercent',{text='Minimum charge (%)',tip='Native TSH percentage required for 100%; native behavior returns below it',default=95,min=0,max=100,step=1,
            callback=function(value)tshMinimum.SetPercent(value)end})
    end
end

end

-- Module: features/spikesettings2
modules["features/spikesettings2"]=function(__bundleRequire)
local createFarmGui=__bundleRequire("features/spikesettings2_ui")
-- Initializer 589; shared ball tracking, Fake Spike, Auto Counter and Auto Farm.
return function(runtime)
    local vector=runtime.Vector3.new
    return function(context)
        local ui,player,services=context.ui,context.LP,context.S
        local workspace,run=services.Workspace,services.RunService
        local input=runtime.game:GetService('UserInputService');local collection=runtime.game:GetService('CollectionService');local first=runtime.game:GetService('ReplicatedFirst')
        ui.registerNotify('spikesettings','Spike Settings')
        local balls={};local users=0;local ballMaid=context.Maid.new()
        local function track(ball) if ball:IsA('Model') and ball.Name:match('^CLIENT_BALL_%d+$') and not balls[ball] then balls[ball]={} end end
        local function acquire()
            users+=1;if users~=1 then return end
            for _,ball in ipairs(workspace:GetChildren()) do track(ball) end
            ballMaid:Give(workspace.ChildAdded:Connect(track));ballMaid:Give(workspace.ChildRemoved:Connect(function(ball) balls[ball]=nil end))
        end
        local function release() if users==0 then return end;users-=1;if users==0 then ballMaid:Clean();table.clear(balls) end end
        local function ballInfo(ball,entry)
            local part=entry.part
            if not part or not part.Parent then
                part=ball.PrimaryPart
                if not part then for _,child in ipairs(ball:GetChildren()) do if child:IsA('BasePart') and child.Name~='HITBOX.BALL' then part=child;break end end end
                entry.part=part;entry.id=nil
            end
            if part and not entry.id then entry.id=ball:GetAttribute('ServerId') or part:GetAttribute('ServerId') or ball:GetAttribute('Id') or part:GetAttribute('Id') or tonumber(ball.Name:sub(13)) end
            return entry.part,entry.id
        end
        local function nearest(position)
            local selected,id,distance=nil,nil,math.huge
            for ball,entry in pairs(balls) do if ball.Parent then
                local part,ballId=ballInfo(ball,entry)
                if part and ballId then local current=(part.Position-position).Magnitude;if current<distance then selected=part;id=ballId;distance=current end end
            end end
            return selected,id
        end
        local counter={on=false,move='Auto',netRange=9,lateral=14,reach=16,delay=.05,cooldown=.5,autoJump=true}
        local counterMaid=context.Maid.new();local executing,lastCounter,accumulator=false,0,0
        local net,nextNet=nil,0;local handlers,controller
        local function getNet()
            if net and net.Parent then return net end
            local now=runtime.os.clock();if now<nextNet then return nil end;nextNet=now+1
            local tagged=collection:GetTagged('Net')
            if tagged and tagged[1] then net=tagged[1];return net end
            local map=workspace:FindFirstChild('Map');local collide=map and map:FindFirstChild('BallCollideOnly');net=collide and collide:FindFirstChild('Net') or nil
            return net
        end
        local function loadCounter()
            if handlers and controller then return true end
            pcall(function() handlers=runtime.require(first.Controllers.GameController.Handlers);controller=context.knit.controller('GameController') end)
            return handlers~=nil and controller~=nil
        end
        local function executeCounter(move)
            if not loadCounter() then return end
            local states=handlers.States
            if states.IsBusy:get() or states.IsStunned:get() or states.IsServing:get() or not states.IsPlaying:get() or services.ReplicatedStorage:GetAttribute('ServedByTeam') then return end
            executing=true
            runtime.task.spawn(function()
                if counter.autoJump and not states.IsJumping:get() then pcall(function() controller:PerformJump() end) end
                if counter.delay>0 then runtime.task.wait(counter.delay) end
                pcall(function() controller:DoMove({ActionName=move,IsAerial=true,InputState=runtime.Enum.UserInputState.Begin,Metadata={}}) end)
                lastCounter=runtime.os.clock();executing=false
            end)
        end
        local function chooseMove(part,netZ,side) if counter.move~='Auto' then return counter.move end;return (part.Position.Z-netZ)*side>0 and 'Spike' or 'Block' end
        local function counterStep(dt)
            accumulator+=dt;if accumulator<.05 then return end;accumulator=0
            if executing or runtime.os.clock()-lastCounter<counter.cooldown then return end
            local character=player.Character;local root=character and character:FindFirstChild('HumanoidRootPart');if not root then return end
            local currentNet=getNet();if not currentNet then return end
            local netZ,top=currentNet.Position.Z,currentNet.Position.Y+currentNet.Size.Y*.5
            local team=player.Team;local index=team and team:GetAttribute('Index');local side=index==1 and -1 or index==2 and 1 or root.Position.Z>=netZ and 1 or -1
            local depth=(root.Position.Z-netZ)*side;if depth<0 or counter.netRange<depth then return end
            local part=nearest(root.Position);if not part then return end;local position=part.Position
            if position.Y<top-3 or math.abs(position.Z-netZ)>counter.netRange+6 or math.abs(position.X-root.Position.X)>counter.lateral then return end
            local roster=context.roster;local others=roster.others()
            for index=1,#others do local other=others[index]
                if team==nil or other.Team~=team then
                    local otherRoot=roster.parts(other)
                    if otherRoot and other.Character:GetAttribute('Jumping') then
                        local otherDepth=(otherRoot.Position.Z-netZ)*side
                        if otherDepth<0 and -otherDepth<=counter.netRange+4 and (position-otherRoot.Position).Magnitude<=counter.reach and math.abs(otherRoot.Position.X-root.Position.X)<=counter.lateral then
                            executeCounter(chooseMove(part,netZ,side));return
                        end
                    end
                end
            end
        end
        local function setCounter(value)
            if value and not counter.on then counter.on=true;accumulator=0;lastCounter=0;executing=false;acquire();counterMaid:Give(run.Heartbeat:Connect(counterStep))
            elseif not value and counter.on then counter.on=false;counterMaid:Clean();release() end
        end
        local fakeConnection,nextFake,animation=nil,0,nil
        local function fakeSpike()
            local now=runtime.os.clock();if now<nextFake then return end
            local character=player.Character;local humanoid=character and character:FindFirstChildOfClass('Humanoid');if not humanoid then return end
            if not animation then local ok,module=pcall(function() return runtime.require(first.Controllers.AnimationController) end);animation=ok and module or false end
            if not animation or not animation.PlayAnimation then return end
            nextFake=now+.3;humanoid.Jump=true;animation:PlayAnimation('SpikeJump')
            runtime.task.delay(.28,function() pcall(function() animation:PlayAnimation('Spike') end) end)
        end
        local function setFake(value) if value and not fakeConnection then fakeConnection=input.JumpRequest:Connect(fakeSpike) elseif not value and fakeConnection then fakeConnection:Disconnect();fakeConnection=nil end end
        local farm={running=false,tp=false,block=false,spike=false,jump=false,interval=.05,jumpState=false}
        local farmGui,tpConnection,remotes
        local function setTeleport(value)
            farm.tp=value
            if value and farm.running and not tpConnection then
                tpConnection=run.Heartbeat:Connect(function()
                    local character=player.Character;local root=character and character:FindFirstChild('HumanoidRootPart');if not root then return end
                    local part=nearest(root.Position);if part then pcall(function() root.CFrame=part.CFrame end) end
                end)
            elseif not value and tpConnection then tpConnection:Disconnect();tpConnection=nil end
        end
        local function serverTime() local ok,value=pcall(workspace.GetServerTimeNow,workspace);return ok and value or runtime.tick() end
        local function farmLoop()
            local blockTilt=vector(0,1,0)
            while farm.running do
                if not farm.block and not farm.spike and not farm.jump then runtime.task.wait(.25)
                else
                    local character=player.Character;local root=character and character:FindFirstChild('HumanoidRootPart');local part,id
                    if root and (farm.block or farm.spike) then part,id=nearest(root.Position) end
                    local camera=workspace.CurrentCamera;local look=camera and camera.CFrame.LookVector or root and root.CFrame.LookVector or vector(0,0,-1)
                    local move=root and root.CFrame.LookVector or vector(0,0,-1)
                    local now=serverTime();local remote=remotes
                    if farm.block and part and id and remote.CreateHitbox and remote.Interact then
                        local key='Block'..runtime.math.random(1000000,9999999)
                        pcall(function() remote.CreateHitbox:InvokeServer({BallId=id,Charge=1,Key=key,ClientTimestamp=now,Move='Block'}) end)
                        pcall(function() remote.Interact:InvokeServer({Charge=1,Move='Block',SpecialCharge=0,TiltDirection=blockTilt,BallId=id,MoveDirection=move,Key=key,From='Client',LookVector=look,Timestamp=now,ClientCanRunSpecial=false,CustomClient={}}) end)
                        if remote.UpdateTilt then pcall(function() remote.UpdateTilt:InvokeServer(blockTilt) end) end
                    end
                    if farm.spike and part and id and remote.Interact then
                        local tilt=vector(look.X,1,look.Z)
                        pcall(function() remote.Interact:InvokeServer({Charge=1,Move='Spike',SpecialCharge=0,TiltDirection=tilt,LookVector=look,MoveDirection=move,ClientCanRunSpecial=false,From='Client',Timestamp=now,BallId=id,CustomClient={}}) end)
                        if remote.UpdateTilt then pcall(function() remote.UpdateTilt:InvokeServer(tilt) end) end
                    end
                    if farm.jump and remote.Jump then farm.jumpState=not farm.jumpState;pcall(function() remote.Jump:InvokeServer(farm.jumpState) end) end
                    runtime.task.wait(math.max(farm.interval,.03))
                end
            end
        end
        local function mount(gui)
            if context.env.gethui then local ok=pcall(function() gui.Parent=context.env.gethui() end);if ok and gui.Parent then return end end
            local ok=pcall(function() gui.Parent=services.CoreGui end);if ok and gui.Parent then return end
            gui.Parent=player:WaitForChild('PlayerGui')
        end
        local function setFarm(value)
            if value and not farm.running then
                local knit=context.knit;remotes={CreateHitbox=knit.remote('BallService','RF','CreateHitbox'),Interact=knit.remote('BallService','RF','Interact'),Jump=knit.remote('BallService','RF','Jump'),UpdateTilt=knit.remote('BallService','RF','UpdateTilt')}
                farm.running=true;acquire();if not farmGui then farmGui=createFarmGui(runtime,context,farm,setTeleport,mount) end;runtime.task.spawn(farmLoop)
            elseif not value and farm.running then
                farm.running=false;setTeleport(false);farm.block=false;farm.spike=false;farm.jump=false;farm.jumpState=false
                if farmGui then farmGui:Destroy();farmGui=nil end;release()
            end
        end
        context.maid:Give(function() setFarm(false);setCounter(false);setFake(false);ballMaid:Clean();table.clear(balls) end)
        local group=context.spikeGroup or ui.group('Main','Spike Settings','Left')
        group:AddToggle('autofarm',{text='Auto Farm',tip='Spike/Block/Jump/TP farm loop with its own GUI',callback=setFarm})
        group:AddToggle('fakespike',{text='Fake Spike',tip='Auto fake spike when jumping',callback=setFake})
        group:AddToggle('autocounter',{text='Auto Counter',tip='Counters an enemy spike when both of you are at the net',callback=setCounter})
        group:AddDropdown('autocountermove',{text='Counter Move',tip='Auto: block while the ball is still on their half, spike once it crosses',values={'Auto','Block','Spike'},default='Auto',callback=function(value) counter.move=value end})
        group:AddSlider('autocounternetrange',{text='Counter Net Range',default=9,min=3,max=20,step=.1,rounding=1,callback=function(value) counter.netRange=value end})
        group:AddSlider('autocounterlateral',{text='Counter Width',default=14,min=4,max=30,step=.1,rounding=1,callback=function(value) counter.lateral=value end})
        group:AddSlider('autocounterdelay',{text='Counter Delay',default=.05,min=0,max=.5,step=.01,rounding=2,callback=function(value) counter.delay=value end})
        group:AddToggle('autocounterjump',{text='Counter Auto Jump',tip='Jump before the counter, the block hitbox dies the moment you land',default=true,callback=function(value) counter.autoJump=value end})
        group:AddKeybind('autocounterbind',{text='Auto Counter bind',default='N',callback=function() local toggle=ui.toggles.autocounter;if toggle then toggle:SetValue(not toggle.Value) end end})
    end
end

end

-- Module: features/spikesettings2_ui
modules["features/spikesettings2_ui"]=function(__bundleRequire)
-- Auto Farm window: 1183, 1170, 5589-5594 and 7971-7972.
return function(r,context,state,setTeleport,mount)
    local colors={bg=r.Color3.fromRGB(18,18,17),inset=r.Color3.fromRGB(10,10,10),line=r.Color3.fromRGB(42,42,39),
        rule=r.Color3.fromRGB(70,69,64),text=r.Color3.fromRGB(232,229,220),mute=r.Color3.fromRGB(98,96,90)}
    local function new(class,properties) local object=r.Instance.new(class);for key,value in pairs(properties) do object[key]=value end;return object end
    local function border(object,radius,color)
        new('UICorner',{CornerRadius=r.UDim.new(0,radius),Parent=object})
        local stroke=new('UIStroke',{Color=color,Thickness=1,ApplyStrokeMode=r.Enum.ApplyStrokeMode.Border,Parent=object})
        return object,stroke
    end
    local gui=r.Instance.new('ScreenGui');gui.Name=context.tag..'_Farm';gui.ResetOnSpawn=false;gui.DisplayOrder=50;mount(gui)
    local panel=border(new('Frame',{Size=r.UDim2.fromOffset(196,196),Position=r.UDim2.new(.05,0,.3,0),BackgroundColor3=colors.bg,BorderSizePixel=0,Active=true,Parent=gui}),5,colors.rule)
    local header=new('Frame',{Size=r.UDim2.new(1,0,0,36),BackgroundTransparency=1,Active=true,Parent=panel})
    new('TextLabel',{Size=r.UDim2.new(1,-28,1,0),Position=r.UDim2.fromOffset(14,0),BackgroundTransparency=1,Text='Auto Farm',TextColor3=colors.text,Font=r.Enum.Font.GothamSemibold,TextSize=13,TextXAlignment=r.Enum.TextXAlignment.Left,Parent=header})
    new('Frame',{Size=r.UDim2.new(1,0,0,1),Position=r.UDim2.fromOffset(0,35),BackgroundColor3=colors.line,BorderSizePixel=0,Parent=panel})
    local dragging,start,position
    header.InputBegan:Connect(function(input)
        if input.UserInputType==r.Enum.UserInputType.MouseButton1 or input.UserInputType==r.Enum.UserInputType.Touch then
            dragging=true;start=input.Position;position=panel.Position
            input.Changed:Connect(function() if input.UserInputState==r.Enum.UserInputState.End then dragging=false end end)
        end
    end)
    header.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType==r.Enum.UserInputType.MouseMovement or input.UserInputType==r.Enum.UserInputType.Touch) then
            local delta=input.Position-start
            panel.Position=r.UDim2.new(position.X.Scale,position.X.Offset+delta.X,position.Y.Scale,position.Y.Offset+delta.Y)
        end
    end)
    local function row(index,text,key)
        local button=new('TextButton',{Size=r.UDim2.new(1,0,0,30),Position=r.UDim2.fromOffset(0,36+(index-1)*30),BackgroundTransparency=1,Text='',AutoButtonColor=false,Parent=panel})
        new('TextLabel',{Size=r.UDim2.new(1,-70,1,0),Position=r.UDim2.fromOffset(14,0),BackgroundTransparency=1,Text=text,TextColor3=colors.text,Font=r.Enum.Font.GothamMedium,TextSize=12,TextXAlignment=r.Enum.TextXAlignment.Left,Parent=button})
        local area,stroke=border(new('Frame',{Size=r.UDim2.fromOffset(32,18),Position=r.UDim2.new(1,-14,.5,0),AnchorPoint=r.Vector2.new(1,.5),BorderSizePixel=0,Parent=button}),3,colors.line)
        local knob=new('Frame',{Size=r.UDim2.fromOffset(12,12),BorderSizePixel=0,ZIndex=3,Parent=area})
        new('UICorner',{CornerRadius=r.UDim.new(0,2),Parent=knob})
        local function update(value)
            area.BackgroundColor3=value and colors.text or colors.inset;stroke.Color=value and colors.text or colors.line
            knob.Position=r.UDim2.fromOffset(value and 17 or 3,3);knob.BackgroundColor3=value and colors.bg or colors.mute
        end
        update(state[key]);button.Activated:Connect(function() local value=not state[key];if key=='tp' then setTeleport(value) else state[key]=value end;update(value) end)
    end
    row(1,'Teleport to ball','tp');row(2,'Auto block','block');row(3,'Auto spike','spike');row(4,'Auto jump','jump')
    new('Frame',{Size=r.UDim2.new(1,0,0,1),Position=r.UDim2.fromOffset(0,158),BackgroundColor3=colors.line,BorderSizePixel=0,Parent=panel})
    new('TextLabel',{Size=r.UDim2.new(1,-100,0,34),Position=r.UDim2.fromOffset(14,159),BackgroundTransparency=1,Text='Interval (s)',TextColor3=colors.text,Font=r.Enum.Font.GothamMedium,TextSize=12,TextXAlignment=r.Enum.TextXAlignment.Left,Parent=panel})
    local input,stroke=border(new('TextBox',{AnchorPoint=r.Vector2.new(1,0),Position=r.UDim2.new(1,-14,0,164),Size=r.UDim2.fromOffset(72,24),BackgroundColor3=colors.inset,BorderSizePixel=0,Text=tostring(state.interval),PlaceholderText='0.05',PlaceholderColor3=colors.mute,TextColor3=colors.text,Font=r.Enum.Font.GothamMedium,TextSize=11,ClearTextOnFocus=false,Parent=panel}),3,colors.line)
    input.Focused:Connect(function() stroke.Color=colors.text end)
    input.FocusLost:Connect(function() stroke.Color=colors.line;state.interval=math.clamp(tonumber(input.Text) or .05,.03,5);input.Text=tostring(state.interval) end)
    return gui
end

end

-- Module: features/spins_engine
modules["features/spins_engine"]=function(__bundleRequire)
-- Shared spin worker: original prototypes 1392, 5707-5710, 7997, 9165-9166.
return function(runtime,context,config)
    local active,generation=false,0
    local cachedLabel
    local function findLabel()
        if cachedLabel and cachedLabel.Parent then return cachedLabel end
        local current=context.LP:FindFirstChild('PlayerGui')
        for _,name in ipairs(config.path) do current=current and current:FindFirstChild(name) end
        cachedLabel=current
        return current
    end
    local function finish(token,message)
        if generation~=token or not active then return end
        active=false
        if message then context.ui.notify(message,nil,config.notify) end
        local toggle=context.ui.toggles[config.toggle]
        if toggle and toggle.Value then toggle:SetValue(false,true) end
    end
    local function stop() active=false;generation+=1 end
    local function start()
        if active then return end
        active=true;generation+=1
        local token=generation
        runtime.task.spawn(function()
            local remote=context.knit.remote(config.service,'RF','Roll')
            if not remote then finish(token,config.tag..' Roll remote not found');return end
            local didRoll=false
            local function check()
                local label=findLabel()
                return label and config.check(label.Text,didRoll) or nil
            end
            while active and generation==token do
                if not findLabel() then finish(token,config.tag..' Lobby UI not found, open the lobby first');return end
                local message=check()
                if message then finish(token,message);return end
                local ok,result,reason=pcall(remote.InvokeServer,remote,config.lucky())
                if not active or generation~=token then return end
                if not ok then finish(token,config.tag..' Roll error: '..tostring(result));return end
                if result==true then
                    didRoll=true
                elseif result==false and type(reason)=='string' then
                    local lower=reason:lower()
                    if lower:find('enough',1,true) and lower:find('spin',1,true) then
                        local rollback=config.rollback
                        local attempts=(rollback and rollback.enabled()) and 40 or 8
                        for _=1,attempts do
                            runtime.task.wait(.25)
                            if not active or generation~=token then return end
                            message=check()
                            if message then break end
                        end
                        if message then finish(token,message);return end
                        if rollback and rollback.enabled() then
                            finish(token,rollback.run(function() return active and generation==token end))
                        else
                            finish(token,config.tag..' Out of spins')
                        end
                        return
                    else
                        runtime.task.wait(.25)
                    end
                end
                runtime.task.wait(.05)
            end
        end)
    end
    context.maid:Give(stop)
    return start,stop
end

end

-- Module: features/style_catalog
modules["features/style_catalog"]=function(__bundleRequire)
-- Read the game's current style registry; no weekly hard-coded character list.
return function(runtime)
    return function(context)
        local api={entries={},labels={},byId={},byLabel={},ready=false}
        local registry,node
        local order={Common=1,Rare=2,Epic=3,Legendary=4,Godly=5,Secret=6}
        local function plain(value) return tostring(value or ''):gsub('<.->','') end
        local function resolve()
            if registry then return registry end
            local content=context.S.ReplicatedStorage:FindFirstChild('Content')
            node=content and content:FindFirstChild('Style')
            if not node then return nil end
            local ok,value=pcall(runtime.require,node)
            if ok and type(value)=='table' then registry=value;return value end
        end
        function api.get(id)
            if type(id)~='string' then return nil end
            local source=resolve();if not source then return nil end
            if type(source.Get)=='function' then
                local ok,value=pcall(source.Get,source,id)
                if ok and type(value)=='table' then return value end
            end
            return api.byId[id] and api.byId[id].data or nil
        end
        function api.refresh()
            local source=resolve();if not source then return false,'Style registry is not ready' end
            local rarity=source.Rarity
            if type(rarity)~='table' then
                local configuration=context.S.ReplicatedStorage:FindFirstChild('Configuration')
                local module=configuration and configuration:FindFirstChild('Rarity')
                local ok,value=pcall(runtime.require,module)
                if ok then rarity=value end
            end
            local list,activeIds
            for _,method in {'GetActiveIds','GetActive','GetAll'} do
                if type(source[method])=='function' then
                    local ok,value=pcall(source[method],source)
                    if ok and type(value)=='table' then list=value;activeIds=method=='GetActiveIds';break end
                end
            end
            if not list then return false,'Style catalog is not ready' end
            local entries,seen={},{}
            for key,value in pairs(list) do
                local data=type(value)=='table' and value or nil
                local id=type(value)=='string' and value or data and data.Id or type(key)=='string' and key or nil
                if id and not data then data=api.get(id) end
                if type(id)~='string' or type(data)~='table' or seen[id] then continue end
                local active=true
                if not activeIds and type(source.isActive)=='function' then
                    local ok,value=pcall(source.isActive,data);active=ok and value==true
                end
                if not active then continue end
                local name=type(data.Rarity)=='string' and data.Rarity or nil
                if rarity and rarity.Data and rarity.Data[data.Rarity] then name=rarity.Data[data.Rarity].Name end
                if not name and rarity and rarity.Type then
                    for candidate in pairs(order) do if rarity.Type[candidate]==data.Rarity then name=candidate;break end end
                end
                if not order[name] then continue end
                seen[id]=true
                local display=plain(data.DisplayName or id)
                entries[#entries+1]={id=id,name=display,rarity=name,rank=order[name],data=data,
                    label=display..' ['..name..']',search=string.lower(display..' '..id..' '..name)}
            end
            table.sort(entries,function(a,b) if a.rank~=b.rank then return a.rank<b.rank end;if a.name~=b.name then return a.name<b.name end;return a.id<b.id end)
            local counts={}
            for _,entry in ipairs(entries) do counts[entry.label]=(counts[entry.label] or 0)+1 end
            api.entries=entries;api.labels={};api.byId={};api.byLabel={}
            for _,entry in ipairs(entries) do
                if counts[entry.label]>1 then entry.label=entry.label..' ('..entry.id..')' end
                api.labels[#api.labels+1]=entry.label;api.byId[entry.id]=entry;api.byLabel[entry.label]=entry
            end
            api.ready=true;return true
        end
        function api.search(query)
            query=string.lower(tostring(query or '')):match('^%s*(.-)%s*$');local labels={}
            for _,entry in ipairs(api.entries) do if query=='' or entry.search:find(query,1,true) then labels[#labels+1]=entry.label end end
            return labels
        end
        function api.targets(selected)
            local ids={}
            if type(selected)=='table' then
                for key,value in pairs(selected) do
                    local name=type(key)=='string' and value==true and key or type(value)=='string' and value or nil
                    local entry=name and (api.byLabel[name] or api.byId[name])
                    if entry then ids[entry.id]=true end
                end
            end
            return ids
        end
        function api.name(id)
            local entry=api.byId[id];local data=not entry and api.get(id)
            return entry and entry.name or data and plain(data.DisplayName or id) or tostring(id or '')
        end
        return api
    end
end

end

-- Module: features/tsh_bar_lock
modules["features/tsh_bar_lock"]=function(__bundleRequire)
-- V59: native ground charging and reduced movement loss; requested air gain uses the native spring.
-- The game keeps BindToMovement and its Charge cell. Only airborne gain writes a target of one.
return function(runtime)
    return function(context)
        local player,run=context.LP,context.S.RunService
        local LOSS_SPEED_FACTOR=.5
        local enabled,dead,busy=false,false,false
        local generation,nextTry=0,0
        local owned,heartbeat
        local phaseListeners={}
        local api={}
        local function target(current)
            if not current or type(current.Special)~='function' then return nil end
            local ok,value=pcall(current.Special)
            return ok and type(value)=='table' and value.Id=='TimeskipShoyo' and value or nil
        end
        local function serving()
            return player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true
        end
        local function active(entry)
            if entry.closed or not enabled or dead or context.unloaded or serving() then return false end
            local current=entry.controller
            if current.UpdateSpring~=entry.wrapper or current.Debounce or not target(current) then return false end
            local char=player.Character;local hum=char and char:FindFirstChildOfClass('Humanoid')
            return char and char.Parent and current.Character==char and hum and hum.Parent and hum.Health>0
                and (type(current.ChargeVisibility)~='function' or current.ChargeVisibility()~=false)
        end
        local function onGround(entry)
            local char=player.Character;local hum=char and char:FindFirstChildOfClass('Humanoid')
            -- Exactly the native movement controller's two airborne conditions.
            return char and hum and not char:GetAttribute('Jumping') and hum.FloorMaterial~=runtime.Enum.Material.Air
        end
        local function nativeParameters(entry)
            if entry.controller.UpdateSpring~=entry.wrapper then return end
            entry.reduced=false;entry.airOverride=false
            local current=entry.controller;local special=target(current)
            if current.Debounce and special then
                local data=special.Metadata and special.Metadata.Spring or {}
                entry.original(current,{Speed=(data.Speed or 30)*.2,Damping=data.Damping or 1})
            elseif special then
                entry.original(current,entry.lastOptions and table.clone(entry.lastOptions) or nil)
            else entry.original(current) end
        end
        local function lossSpeed(entry)
            local special=target(entry.controller)
            local data=special and special.Metadata and special.Metadata.Spring or {}
            return (data.Speed or 30)*LOSS_SPEED_FACTOR
        end
        local function acceptNativeDirection(entry)
            local current=entry.controller
            if type(current.CurrentDirection)~='function' or type(current.Direction)~='function' then return end
            local direction=current.CurrentDirection()
            -- The game already measured this direction. Accept it after a real loss
            -- pulse so its next heartbeat can recharge without first emptying the bar.
            if direction~=nil and current.Direction()~=direction then current.Direction(direction) end
        end
        local function cancelAir(entry)
            if entry.pendingAir then pcall(runtime.task.cancel,entry.pendingAir);entry.pendingAir=nil end
        end
        local function requestAir(entry)
            if entry.pendingAir or not active(entry) or onGround(entry) or entry.controller.Charge()>=1
                or entry.controller.ChargeSpring()>=1-.0001 then return end
            local cycle,char=generation,player.Character
            -- Vide strict mode forbids writing a source from its own active effect.
            -- Defer to the next scheduler resumption, never a timed ground-grace window.
            entry.pendingAir=runtime.task.defer(function()
                entry.pendingAir=nil
                if cycle~=generation or player.Character~=char or not active(entry) or onGround(entry) then return end
                local current=entry.controller
                if current.Charge()>=1 or current.ChargeSpring()>=1-.0001 then return end
                entry.original(current);entry.reduced=false;entry.airOverride=true
                current.Charge(1)
            end)
        end
        local function applyLoss(entry)
            if not active(entry) then return end
            local current=entry.controller
            if not onGround(entry) then requestAir(entry);return end
            local goal=current.Charge();local observed=current.ChargeSpring()
            if type(goal)=='number' and type(observed)=='number' and goal<observed then
                entry.original(current,{Speed=lossSpeed(entry)})
                entry.reduced=true;acceptNativeDirection(entry)
            elseif entry.reduced then nativeParameters(entry) end
        end
        local function uninstall()
            local entry=owned;owned=nil
            if not entry then return end
            entry.closed=true
            cancelAir(entry)
            if entry.dispose then pcall(entry.dispose);entry.dispose=nil end
            if entry.controller.UpdateSpring==entry.wrapper then
                local releaseAir=entry.airOverride and target(entry.controller) and not onGround(entry) and not entry.controller.Debounce
                if entry.reduced or entry.airOverride then pcall(nativeParameters,entry) end
                entry.controller.UpdateSpring=entry.original
                if releaseAir and entry.controller.Charge()==1 then
                    pcall(entry.controller.Charge,entry.controller.ChargeSpring())
                end
            end
        end
        local function install(current,vide)
            local entry={controller=current,original=current.UpdateSpring,reduced=false}
            entry.wrapper=function(self,options,...)
                entry.lastOptions=type(options)=='table' and table.clone(options) or nil
                if onGround(entry) then entry.airOverride=false end
                local resetRequest=type(options)=='table' and options.Speed==20
                local defaultRequest=options==nil or type(options)=='table' and options.Speed==nil
                local goal,observed=current.Charge(),current.ChargeSpring()
                local losing=defaultRequest and type(goal)=='number' and type(observed)=='number' and goal<observed
                if self==current and active(entry) and onGround(entry) and (resetRequest or losing) then
                    local adjusted=type(options)=='table' and table.clone(options) or {};adjusted.Speed=lossSpeed(entry)
                    local result=entry.original(self,adjusted,...)
                    entry.reduced=true;acceptNativeDirection(entry)
                    return result
                end
                entry.reduced=false
                return entry.original(self,options,...)
            end
            current.UpdateSpring=entry.wrapper
            local ok,dispose=pcall(vide.root,function()
                vide.effect(function()
                    current.Charge() -- Track only the game's original target cell.
                    vide.untrack(function() applyLoss(entry) end)
                end)
            end)
            if not ok or type(dispose)~='function' then
                entry.closed=true
                if current.UpdateSpring==entry.wrapper then
                    if entry.reduced then pcall(nativeParameters,entry) end
                    current.UpdateSpring=entry.original
                end
                return false
            end
            entry.dispose=dispose;owned=entry
            return true
        end
        local function monitor()
            if dead or not enabled or context.unloaded or busy then return end
            if owned then
                if not target(owned.controller) or owned.controller.UpdateSpring~=owned.wrapper then
                    uninstall();nextTry=runtime.os.clock()+.5
                elseif not active(owned) then
                    cancelAir(owned)
                    if owned.reduced or owned.airOverride then pcall(nativeParameters,owned) end
                elseif not onGround(owned) then requestAir(owned)
                else cancelAir(owned)
                end
                return
            end
            if runtime.os.clock()<nextTry then return end
            nextTry=runtime.os.clock()+.5;busy=true
            local cycle=generation
            pcall(function()
                local current=context.knit.controller('SpecialController')
                if not target(current) or type(current.UpdateSpring)~='function' or type(current.Charge)~='function'
                    or type(current.ChargeSpring)~='function' then return end
                local packages=context.S.ReplicatedStorage:FindFirstChild('Packages')
                local script=packages and packages:FindFirstChild('Vide')
                local vide=script and runtime.require(script)
                if not vide or type(vide.root)~='function' or type(vide.effect)~='function' or type(vide.untrack)~='function' then return end
                if cycle~=generation or not enabled or dead or context.unloaded then return end
                install(current,vide)
            end)
            busy=false
        end
        local function phaseChanged()
            local entry=owned
            if not entry then return end
            if serving() then
                cancelAir(entry)
                if entry.reduced or entry.airOverride then pcall(nativeParameters,entry) end
            else pcall(applyLoss,entry) end
        end
        function api.SetEnabled(value)
            value=value==true
            if dead or value==enabled or value and context.unloaded then return end
            enabled=value;generation+=1
            if value then
                nextTry=0
                heartbeat=run.Heartbeat:Connect(monitor)
                for _,name in {'Context_IsServing','Context_IsHitting'} do
                    phaseListeners[#phaseListeners+1]=player:GetAttributeChangedSignal(name):Connect(phaseChanged)
                end
                monitor()
            else
                if heartbeat then heartbeat:Disconnect();heartbeat=nil end
                for _,connection in ipairs(phaseListeners) do connection:Disconnect() end
                table.clear(phaseListeners);uninstall()
            end
        end
        function api.Destroy() if dead then return end;api.SetEnabled(false);dead=true end
        context.maid:Give(api.Destroy)
        return api
    end
end

end

-- Module: features/tsh_bar_lock_legit
modules["features/tsh_bar_lock_legit"]=function(__bundleRequire)
-- V55 Legit: progressive native charge, small turn loss, conditional gradual air gain.
-- Serve handoff switches only the movement connection; it never refreshes the entire special mid-serve.
return function(runtime)
 return function(context)
  local player,run=context.LP,context.S.RunService
  local enabled,dead=false,false
  local controller,binding,active,character
  local heartbeat,render,pendingResume
  local listeners={};local retryAt=0;local resumeAfter=0
  local progress,lastAt,lastDirection,wasAir,airGain
  local stillFor,nextTurn=0,0
  local api={};local step
  local function target(value)
   if not value or type(value.Special)~='function' then return nil end
   local ok,special=pcall(value.Special)
   return ok and type(special)=='table' and special.Id=='TimeskipShoyo' and special or nil
  end
  local function serving()
   if player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true then return true end
   local game=context.knit.controller('GameController')
   local cell=game and (game.IsServing or game.States and game.States.IsServing)
   if type(cell)=='function' then local ok,value=pcall(cell);if ok and value==true then return true end end
   return false
  end
  local function reset(clear)
   progress=nil;lastAt=nil;lastDirection=nil;wasAir=nil;airGain=false;stillFor=0;nextTurn=0
   if active and target(active) then
    pcall(function()
     local metadata=target(active).Metadata or {};local spring=metadata.Spring or {}
     if active.Debounce then active:UpdateSpring({Speed=(spring.Speed or 30)*.2,Damping=spring.Damping or 1})
     else active:UpdateSpring() end
     if clear then active.Charge(0) end
    end)
   end
   active=nil
  end
  local function disconnect(cycle)
   if cycle and cycle.connection then cycle.connection:Disconnect();cycle.connection=nil end
  end
  local function configure(owned,cycle,stock)
   disconnect(cycle)
   cycle.controlled=not stock and not owned.closed and enabled and not dead and not context.unloaded and target(owned.controller)~=nil and not serving() and runtime.os.clock()>=resumeAfter
   owned.controlled=cycle.controlled
   if cycle.controlled then
    cycle.connection=run.Heartbeat:Connect(function() if cycle.live and binding==owned then step() end end)
   else cycle.connection=owned.original(owned.controller) end
  end
  local function restoreBinding()
   local owned=binding;binding=nil
   if not owned then return end
   owned.closed=true;owned.controlled=false
   if owned.controller.BindToMovement==owned.wrapper then
    owned.controller.BindToMovement=owned.original
    if owned.cycle and owned.cycle.live then configure(owned,owned.cycle,true) end
   elseif owned.cycle then owned.cycle.dispose() end
   -- The native release(t1) supports cleanup functions in both supplied places.
   -- It still owns the cycle's cleanup, including the restored stock connection.
  end
  local function controlBinding(current)
   if binding and binding.controller~=current then restoreBinding() end
   if not binding then
    if type(current.BindToMovement)~='function' or type(current.RefreshSpecial)~='function' then return false end
    local owned={controller=current,original=current.BindToMovement}
    owned.wrapper=function(self,...)
     if owned.cycle then owned.cycle.dispose() end
     local cycle={live=true};owned.cycle=cycle
     cycle.dispose=function()
      if not cycle.live then return end
      cycle.live=false;disconnect(cycle)
      if owned.cycle==cycle then owned.cycle=nil;owned.controlled=false end
     end
     configure(owned,cycle,false)
     return cycle.dispose
    end
    current.BindToMovement=owned.wrapper;binding=owned
    -- Install once outside serving; subsequent phase changes do not call RefreshSpecial.
    local ok=pcall(current.RefreshSpecial)
    if not ok then restoreBinding();return false end
   elseif binding.cycle and binding.cycle.live and not binding.controlled then
    configure(binding,binding.cycle,false)
   end
   return binding and binding.controlled==true
  end
  local function resolve()
   if controller then return controller end
   if runtime.os.clock()<retryAt then return nil end
   retryAt=runtime.os.clock()+.5;controller=context.knit.controller('SpecialController')
   return controller
  end
  local function nativeValue(current)
   local ok,value=pcall(current.ChargeSpring)
   return ok and type(value)=='number' and value==value and math.clamp(value,0,1) or 0
  end
  local function setDirection(current,velocity)
   local name
   if velocity and velocity.Magnitude>.001 then
    local flat=velocity.Unit;local camera=context.S.Workspace.CurrentCamera
    if camera then flat=camera.CFrame:VectorToObjectSpace(flat) end
    if flat.Z>=.1 then name='Backward' elseif flat.Z<=-.1 then name='Forward'
    elseif flat.X>=.1 then name='Right' elseif flat.X<=-.1 then name='Left' end
   end
   if type(current.CurrentDirection)=='function' then current.CurrentDirection(name) end
   if type(current.Direction)=='function' then current.Direction(name) end
  end
  step=function()
   if dead or not enabled or context.unloaded then return end
   local now=runtime.os.clock()
   if serving() or now<resumeAfter then
    reset(false)
    if binding and binding.controlled and binding.cycle then configure(binding,binding.cycle,true) end
    return
   end
   local current=resolve()
   if not target(current) then reset(false);restoreBinding();character=nil;return end
   if type(current.Charge)~='function' or type(current.ChargeSpring)~='function' or type(current.UpdateSpring)~='function' then return end
   local char=player.Character;local hum=char and char:FindFirstChildOfClass('Humanoid')
   local root=char and (char.PrimaryPart or char:FindFirstChild('HumanoidRootPart'))
   if not char or not char.Parent or not root or not hum or not hum.Parent or hum.Health<=0 then reset(true);return end
   if type(current.ChargeVisibility)=='function' then local ok,visible=pcall(current.ChargeVisibility);if ok and visible==false then reset(true);return end end
   if character~=char then reset(true);character=char end
   if not controlBinding(current) then reset(false);return end
   active=current
   local elapsed=lastAt and math.clamp(now-lastAt,0,.1) or 0;lastAt=now
   local observed=nativeValue(current)
   if progress==nil then progress=observed end
   local airborne=hum.FloorMaterial==runtime.Enum.Material.Air
   if type(hum.GetState)=='function' then
    local ok,kind=pcall(hum.GetState,hum)
    airborne=airborne or ok and (kind==runtime.Enum.HumanoidStateType.Jumping or kind==runtime.Enum.HumanoidStateType.Freefall)
   end
   local velocity=root.AssemblyLinearVelocity;local flat=runtime.Vector3.new(velocity.X,0,velocity.Z)
   local speed=flat.Magnitude
   if airborne then
    stillFor=0;lastDirection=nil
    if not wasAir then
     progress=observed;airGain=observed>=.75
    end
    if airGain then progress=math.min(1,progress+.22*elapsed) end
   elseif speed>.25 then
    stillFor=0
    local direction=flat.Unit
    if lastDirection and lastDirection:Dot(direction)<.7 then
     if now>=nextTurn then progress=math.max(0,progress-math.min(.10,progress*.18));nextTurn=now+.2 end
     lastDirection=direction
    elseif not lastDirection then lastDirection=direction end
    progress=math.min(1,progress+.9*math.clamp(speed/16,.5,1.5)*elapsed)
   else
    lastDirection=nil;stillFor+=elapsed
    if stillFor>.12 then progress=math.max(0,progress-.9*elapsed) end
   end
   wasAir=airborne
   local ok=pcall(function()
    current:UpdateSpring({Speed=8,Damping=1});current.Charge(progress);setDirection(current,flat)
   end)
   if not ok then reset(false);restoreBinding();controller=nil;retryAt=now+.5 end
  end
  local function cancelResume()
   if pendingResume then pcall(runtime.task.cancel,pendingResume);pendingResume=nil end
  end
  local function phaseChanged()
   cancelResume()
   if serving() then step();return end
   resumeAfter=runtime.os.clock()+.1
   pendingResume=runtime.task.defer(function() pendingResume=nil;if enabled and not dead then step() end end)
  end
  function api.SetEnabled(value)
   value=value==true;if dead or value==enabled then return end
   enabled=value
   if value then
    retryAt=0;resumeAfter=0;controller=nil;character=nil
    heartbeat=run.Heartbeat:Connect(function() if not binding or not binding.controlled then step() end end)
    render=run.RenderStepped:Connect(step)
    for _,name in {'Context_IsServing','Context_IsHitting'} do listeners[#listeners+1]=player:GetAttributeChangedSignal(name):Connect(phaseChanged) end
    step()
   else
    cancelResume();for _,connection in ipairs(listeners) do connection:Disconnect() end;table.clear(listeners)
    if heartbeat then heartbeat:Disconnect();heartbeat=nil end
    if render then render:Disconnect();render=nil end
    reset(true);restoreBinding();controller=nil;character=nil
   end
  end
  function api.Destroy() if dead then return end;api.SetEnabled(false);dead=true end
  context.maid:Give(api.Destroy)
  return api
 end
end

end

-- Module: features/tsh_bar_minimum
modules["features/tsh_bar_minimum"]=function(__bundleRequire)
-- Threshold mapping over the live native output, without feeding a boost back into it.
-- Native movement, target, spring speed, charge/loss and cooldown stay authoritative.
return function(runtime)
    return function(context)
        local player,run=context.LP,context.S.RunService
        local enabled,dead=false,false
        local threshold=.95
        local entry,heartbeat,gui,guiAdded;local tracked={};local retryAt,scanAt=0,0
        local api={};local stats={enabled=false,active=false,threshold=95,boosts=0}
        context.tshMinimumStats=stats
        local function finite(n)return type(n)=='number'and n==n and math.abs(n)<math.huge end
        local function specialOf(current)
            if not current or type(current.Special)~='function'then return nil end
            local ok,special=pcall(current.Special)
            return ok and type(special)=='table'and special.Id=='TimeskipShoyo'and special or nil
        end
        local function allowed(e)
            if dead or not enabled or context.unloaded or not e or e.current.ChargeSpring~=e.wrapper
                or e.current.Debounce or not specialOf(e.current)then return false end
            local character=player.Character
            local hum=character and character:FindFirstChildOfClass('Humanoid')
            return character==e.character and e.current.Character==character and character.Parent and hum and hum.Parent and hum.Health>0
                and player:GetAttribute('Context_IsServing')~=true and player:GetAttribute('Context_IsHitting')~=true
                and(type(e.current.ChargeVisibility)~='function'or e.current.ChargeVisibility()~=false)
        end
        local function qualifies(e,value)return finite(value)and value>=threshold and allowed(e)end
        local function offset(e,mapped)
            local read=e.current.ChargeSpring==e.wrapper and e.original or e.current.ChargeSpring
            local value=type(read)=='function'and read()or 0
            if not finite(value)then value=0 end
            if mapped and qualifies(e,value)then value=1 end
            local special=specialOf(e.current);local image=special and special.Metadata and special.Metadata.BarImage
            value=math.clamp(value,0,1)
            return runtime.Vector2.new(image and image.Reverse and .5-value or value-.5,0)
        end
        local function isGradient(gradient)
            if not gradient:IsA('UIGradient')or gradient.Name~='UIGradient'then return false end
            local fill=gradient.Parent;local bar=fill and fill.Parent
            return fill and fill.Name=='Fill'and bar and bar.Name=='SpecialCharge'and bar.Parent
                and bar.Parent.Name=='UltimateCharge'and gui and gradient:IsDescendantOf(gui)
        end
        local function paint(gradient)
            local record=tracked[gradient];local e=entry
            if not record or record.writing or not e or not isGradient(gradient)then return end
            local nextOffset=offset(e,true);local current=gradient.Offset
            if current and current.X==nextOffset.X and current.Y==nextOffset.Y then return end
            record.writing=true;pcall(function()gradient.Offset=nextOffset end);record.writing=false
        end
        local function clearHud()
            for gradient,record in pairs(tracked)do
                tracked[gradient]=nil;record.connection:Disconnect()
                if entry and gradient.Parent then pcall(function()gradient.Offset=offset(entry,false)end)end
            end
            if guiAdded then guiAdded:Disconnect();guiAdded=nil end
            gui=nil;scanAt=0
        end
        local function track(gradient)
            if tracked[gradient]or not isGradient(gradient)then return end
            local record={writing=false};tracked[gradient]=record
            record.connection=gradient:GetPropertyChangedSignal('Offset'):Connect(function()paint(gradient)end)
            paint(gradient)
        end
        local function hud()
            local nextGui=player:FindFirstChildOfClass('PlayerGui')
            if nextGui~=gui then
                clearHud();gui=nextGui
                if gui then guiAdded=gui.DescendantAdded:Connect(track)end
            end
            if gui and runtime.os.clock()>=scanAt then
                scanAt=runtime.os.clock()+1
                for gradient,record in pairs(tracked)do
                    if not isGradient(gradient)then record.connection:Disconnect();tracked[gradient]=nil end
                end
                for _,child in ipairs(gui:GetDescendants())do track(child)end
            end
            for gradient in pairs(tracked)do paint(gradient)end
        end
        local function uninstall()
            clearHud();local e=entry;entry=nil;stats.active=false
            if e and e.current.ChargeSpring==e.wrapper then e.current.ChargeSpring=e.original end
        end
        local function install(current)
            local e={current=current,original=current.ChargeSpring,character=current.Character}
            e.wrapper=function(...)
                if select('#',...)>0 then return e.original(...)end
                local value=e.original()
                return qualifies(e,value)and 1 or value
            end
            current.ChargeSpring=e.wrapper;entry=e
        end
        local function step()
            if dead or not enabled or context.unloaded then return end
            if entry and(entry.current.ChargeSpring~=entry.wrapper or entry.current.Character~=entry.character
                or not specialOf(entry.current))then uninstall();retryAt=0 end
            if not entry then
                if runtime.os.clock()<retryAt then return end
                retryAt=runtime.os.clock()+.5
                local current=context.knit.controller('SpecialController')
                if not specialOf(current)or type(current.ChargeSpring)~='function'then return end
                install(current)
            end
            local observed=entry.original();local active=qualifies(entry,observed)
            if active and not stats.active then stats.boosts+=1 end
            stats.active=active;stats.native=observed;stats.effective=active and 1 or observed
            hud()
        end
        local function monitor()
            local ok,message=pcall(step)
            if not ok then uninstall();retryAt=runtime.os.clock()+.5;stats.error=tostring(message)end
        end
        function api.SetPercent(value)
            if not finite(value)then return end
            threshold=math.clamp(value,0,100)/100;stats.threshold=threshold*100
            if enabled then monitor()end
        end
        function api.SetEnabled(value)
            value=value==true
            if dead or enabled==value then return end
            enabled=value;stats.enabled=value
            if value then retryAt=0;heartbeat=run.Heartbeat:Connect(monitor);monitor()
            else if heartbeat then heartbeat:Disconnect();heartbeat=nil end;uninstall()end
        end
        function api.Destroy()if dead then return end;api.SetEnabled(false);dead=true end
        context.maid:Give(api.Destroy)
        return api
    end
end

end

-- Module: features/tsh_bar_visual
modules["features/tsh_bar_visual"]=function(__bundleRequire)
-- Presentation only: independent native Spring/Move state, applied to the existing HUD gradient.
-- Never writes SpecialController cells/methods, movement, spike data or gameplay timers.
return function(runtime)
    return function(context)
        local player,run=context.LP,context.S.RunService
        local enabled,dead=false,false
        local controller,Spring,Move,model,displayed
        local heartbeat,render,gui,guiAdded
        local tracked={}
        local retryAt,scanAt=0,0
        local api={}
        local function specialOf(current)
            if not current or type(current.Special)~='function' then return nil end
            local ok,value=pcall(current.Special)
            return ok and type(value)=='table' and value or nil
        end
        local function nativeOffset()
            local value=0
            if controller and type(controller.ChargeSpring)=='function' then
                local ok,result=pcall(controller.ChargeSpring)
                if ok and type(result)=='number' then value=math.clamp(result,0,1) end
            end
            local special=specialOf(controller)
            local image=special and special.Metadata and special.Metadata.BarImage
            return runtime.Vector2.new(image and image.Reverse and .5-value or value-.5,0)
        end
        local function isBarGradient(gradient)
            if not gradient:IsA('UIGradient') or gradient.Name~='UIGradient' then return false end
            local fill=gradient.Parent;local bar=fill and fill.Parent
            return fill and fill.Name=='Fill' and bar and bar.Name=='SpecialCharge'
                and bar.Parent and bar.Parent.Name=='UltimateCharge' and gui and gradient:IsDescendantOf(gui)
        end
        local function forget(gradient,restore)
            local entry=tracked[gradient];if not entry then return end
            tracked[gradient]=nil;entry.connection:Disconnect()
            if restore and gradient.Parent then pcall(function() gradient.Offset=nativeOffset() end) end
        end
        local function release()
            displayed=nil;scanAt=0
            for gradient in pairs(tracked) do forget(gradient,true) end
        end
        local function paint(gradient)
            local entry=tracked[gradient]
            if not enabled or not displayed or not entry or entry.writing then return end
            if not isBarGradient(gradient) then forget(gradient,false);return end
            local offset=gradient.Offset
            if offset and offset.X==displayed.X and offset.Y==displayed.Y then return end
            entry.writing=true
            pcall(function() gradient.Offset=displayed end)
            entry.writing=false
        end
        local function track(gradient)
            if tracked[gradient] or not displayed or not isBarGradient(gradient) then return end
            local entry={writing=false};tracked[gradient]=entry
            entry.connection=gradient:GetPropertyChangedSignal('Offset'):Connect(function() paint(gradient) end)
            paint(gradient)
        end
        local function scan()
            local nextGui=player:FindFirstChildOfClass('PlayerGui')
            if nextGui~=gui then
                local previous=displayed;release();displayed=previous
                if guiAdded then guiAdded:Disconnect();guiAdded=nil end
                gui=nextGui
                if gui then guiAdded=gui.DescendantAdded:Connect(function(child) if displayed then track(child) end end) end
                scanAt=0
            end
            if not gui or runtime.os.clock()<scanAt then return end
            scanAt=runtime.os.clock()+1
            for _,child in ipairs(gui:GetDescendants()) do track(child) end
        end
        local function resolve()
            if controller and Spring and Move then return true end
            if runtime.os.clock()<retryAt then return false end
            retryAt=runtime.os.clock()+.5
            local ok=pcall(function()
                controller=context.knit.controller('SpecialController')
                local first=context.S.ReplicatedFirst
                local controllers=first:FindFirstChild('Controllers')
                local script=controllers and controllers:FindFirstChild('SpecialController')
                local spring=script and script:FindFirstChild('Spring')
                local move=script and script:FindFirstChild('Move')
                if spring and move then Spring=runtime.require(spring);Move=runtime.require(move) end
            end)
            return ok and controller and type(Spring)=='table' and type(Spring.new)=='function'
                and type(Move)=='table' and type(Move.angleBetween)=='function' and type(Move.getDirection)=='function'
        end
        local function currentState()
            if dead or not enabled or context.unloaded or not resolve() then return nil end
            if player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true then return nil end
            local special=specialOf(controller)
            if not special or special.Id~='TimeskipShoyo' then return nil end
            local char=controller.Character;local hum=controller.Humanoid
            if not char or not char.Parent or not char.PrimaryPart or not hum or not hum.Parent or hum.Health<=0 then return nil end
            if type(controller.ChargeVisibility)=='function' and controller.ChargeVisibility()==false then return nil end
            return special,char,hum
        end
        local function parameters(special,speed)
            local data=special.Metadata and special.Metadata.Spring or {}
            model.spring.Speed=speed or data.Speed or 30
            model.spring.Damping=data.Damping or 1
        end
        local function debounce(special)
            local token=controller.Debounce
            if token~=model.debounce then
                model.debounce=token
                if token then
                    local data=special.Metadata and special.Metadata.Spring or {}
                    parameters(special,(data.Speed or 30)*.2);model.goal=0
                else parameters(special) end
            end
            return token
        end
        local function suspend()
            model=nil;release()
        end
        local function movementStep(delta)
            local special,char,hum=currentState()
            if not special then suspend();return end
            if not model or model.char~=char or model.special~=special then
                local seed=type(controller.ChargeSpring)=='function' and controller.ChargeSpring() or 0
                local data=special.Metadata and special.Metadata.Spring or {}
                model={char=char,special=special,spring=Spring.new(seed or 0,data.Speed or 30,data.Damping or 1),
                    goal=seed or 0,look=char:GetPivot().LookVector,direction=type(controller.Direction)=='function' and controller.Direction() or nil,
                    debounce=false}
            end
            if debounce(special) or delta<=0 then return end
            -- Same read-only movement/turn/jump rules as native BindToMovement.
            local look=char:GetPivot().LookVector
            if char:GetAttribute('Jumping') or hum.FloorMaterial==runtime.Enum.Material.Air then
                model.look=look;model.goal=model.spring.Position;return
            end
            if hum.WalkSpeed>0 and Move.angleBetween(look,model.look)<288*delta then
                model.look=look
                local flat=char.PrimaryPart.AssemblyLinearVelocity*runtime.Vector3.new(1,0,1)/hum.WalkSpeed
                local camera=context.S.Workspace.CurrentCamera
                if not camera then model.goal=0;return end
                local vector=camera.CFrame:VectorToObjectSpace(flat)
                local direction=Move.getDirection(vector)
                if direction~=model.direction and model.spring.Position>.05 then
                    parameters(special,20);model.goal=0;return
                end
                model.direction=direction;parameters(special);model.goal=vector.Magnitude
            else model.look=look;model.goal=0 end
        end
        local function heartbeatStep(delta)
            local ok=pcall(movementStep,delta)
            if not ok then suspend() end
        end
        local function renderStep(delta)
            if not model then return end
            local ok=pcall(function()
                local special=currentState()
                if not special then suspend();return end
                debounce(special)
                model.spring:Step(model.goal,delta)
                local value=math.clamp(model.spring.Position,0,1)
                local image=special.Metadata and special.Metadata.BarImage
                displayed=runtime.Vector2.new(image and image.Reverse and .5-value or value-.5,0)
                scan()
                for gradient in pairs(tracked) do paint(gradient) end
            end)
            if not ok then suspend() end
        end
        function api.SetEnabled(value)
            value=value==true
            if dead or enabled==value then return end
            enabled=value
            if value then
                retryAt=0;scanAt=0
                heartbeat=run.Heartbeat:Connect(heartbeatStep)
                render=run.RenderStepped:Connect(renderStep)
                heartbeatStep(0)
            else
                if heartbeat then heartbeat:Disconnect();heartbeat=nil end
                if render then render:Disconnect();render=nil end
                if guiAdded then guiAdded:Disconnect();guiAdded=nil end
                suspend();gui=nil;controller=nil;Spring=nil;Move=nil
            end
        end
        function api.Destroy()
            if dead then return end
            api.SetEnabled(false);dead=true
        end
        context.maid:Give(api.Destroy)
        return api
    end
end

end

-- Module: features/uisettings
modules["features/uisettings"]=function(__bundleRequire)
-- Initializer 591; controls 1204-1212; mobile button 5618-5628/7976-7981.
local createPerformance=__bundleRequire("core/performance")
local createMenuLauncher=__bundleRequire("ui/menu_launcher")
return function(runtime)
    return function(context)
        local ui, window = context.ui, context.ui.window
        local menu = ui.group('UI Settings', 'Menu', 'Left')
        menu:AddDropdown('NotificationSide', {text = 'Notification Side', values = {'Left', 'Right'}, default = 'Right',
            callback = function(value) pcall(function() window:SetNotificationSide(value) end) end})
        menu:AddDropdown('DPIDropdown', {text = 'DPI Scale', values = {'50%', '75%', '100%', '125%', '150%', '175%', '200%'}, default = '100%',
            callback = function(value)
                local percent = tonumber((tostring(value):gsub('%%', '')))
                if percent then pcall(function() window:SetScaleMultiplier(percent / 100) end) end
            end})
        local http=context.S.HttpService
        local launcher=createMenuLauncher(runtime)(context,window)
        menu:AddToggle('MobileMenuButton',{text='Mobile Menu Button',tip='Small draggable symbol that opens and closes the menu',default=true,
            callback=function(value)launcher.SetEnabled(value)end})
        launcher.SetEnabled(true)
        menu:AddKeybind('MenuKeybind', {text = 'Menu bind', default = 'RightShift', menuKey = true})
        menu:AddButton({label = 'Unload', text = 'Unload', tip = 'Remove the hub and undo all changes', callback = function() context.unload() end})
        menu:AddButton({label='Performance report',text='Save',tip='Save current FPS, ping, Auto Receive and Sharp diagnostics for this test build',callback=function()
            local report={version='V90_TESTE',environment=createPerformance(runtime).snapshot(),corner=context.autoCornerStats,
                receive=type(context.receivePerformance)=='function' and context.receivePerformance() or nil,
                live_server_acceptance_verified=false,time=runtime.os.time()}
            local ok,body=pcall(http.JSONEncode,http,report)
            if not ok then ui.notify('Could not encode performance report.',5);return end
            local config=context.config
            if not config or type(config.writeSetting)~='function' then ui.notify('File saving is unavailable in this executor.',5);return end
            local path=config.folder..'/performance_V90.json';local saved,message=config.writeSetting(path,body)
            ui.notify(saved and ('Report saved: '..path) or ('Could not save report: '..tostring(message)),6)
        end})
        local keybinds = ui.group('UI Settings', 'Keybinds', 'Left')
        keybinds:AddButton({label='Clear All Binds',text='Clear',tip='Remove every feature binding; keep the menu key so the hub can be reopened',callback=function()
            if type(ui.window.ClearFeatureBindings)=='function' then ui.window:ClearFeatureBindings() end
        end})
        local label = keybinds:AddLabel('No active keybinds')
        local pending = false
        local function featureName(option)
            if option.feature then return option.feature end
            local value = tostring(option.Id):gsub('firebind$', ''):gsub('bind$', ''):gsub('key$', '')
            return value
        end
        local function refreshKeys()
            pending = false
            local rows = {}
            if type(ui.window.GetFeatureBindings)=='function' then
                for _,binding in ipairs(ui.window:GetFeatureBindings()) do
                    if binding.enabled and binding.key~='None' then rows[#rows+1]=binding.name..'  ['..binding.key..']' end
                end
            else
            for _, option in pairs(ui.options) do
                if option.isKeybind and not option.menuKey then
                    local key = tostring(option.Value or '')
                    if key ~= 'None' and key ~= '' then
                        local toggle = ui.toggles[featureName(option)]
                        if toggle == nil or toggle.Value == true then
                            local name = toggle and toggle.label or option.label
                            rows[#rows + 1] = name .. '  [' .. key .. ']'
                        end
                    end
                end
            end
            end
            table.sort(rows)
            pcall(function() label:Set(#rows > 0 and table.concat(rows, '\n') or 'No active keybinds') end)
        end
        local function schedule()
            if pending then return end
            pending = true;runtime.task.defer(refreshKeys)
        end
        for _, option in pairs(ui.options) do
            if option.isKeybind and not option.menuKey then
                option:OnChanged(schedule)
                local toggle = ui.toggles[featureName(option)]
                if toggle then toggle:OnChanged(schedule) end
            end
        end
        if ui.options.WindsCardKeybinds then ui.options.WindsCardKeybinds:OnChanged(schedule) end
        for _,toggle in pairs(ui.toggles) do toggle:OnChanged(schedule) end
        refreshKeys()
        local notifications = ui.group('UI Settings', 'Notifications', 'Right')
        notifications:AddToggle('notif_master', {text = 'Show Notifications', default = true, tip = 'Turn off to hide every notification'})
        for _, category in ipairs(ui.categoryList) do notifications:AddToggle('notif_' .. category.id,
            {text = category.label, default = true, tip = 'Show notifications from ' .. category.label}) end
    end
end

end

-- Module: features/visual_selector
modules["features/visual_selector"]=function(__bundleRequire)
-- Search changes only visible choices; selections and callbacks continue to use native item IDs.
local isMobile=__bundleRequire("ui/mobile_device")
return function(runtime)
    return function(context,group,id,config)
        local items=context.items
        local query=''
        local selected
        local values=config.values or {}
        local folds={['á']='a',['à']='a',['ã']='a',['â']='a',['ä']='a',['Á']='a',['À']='a',['Ã']='a',['Â']='a',['Ä']='a',
            ['é']='e',['è']='e',['ê']='e',['ë']='e',['É']='e',['È']='e',['Ê']='e',['Ë']='e',
            ['í']='i',['ì']='i',['î']='i',['ï']='i',['Í']='i',['Ì']='i',['Î']='i',['Ï']='i',
            ['ó']='o',['ò']='o',['õ']='o',['ô']='o',['ö']='o',['Ó']='o',['Ò']='o',['Õ']='o',['Ô']='o',['Ö']='o',
            ['ú']='u',['ù']='u',['û']='u',['ü']='u',['Ú']='u',['Ù']='u',['Û']='u',['Ü']='u',['ç']='c',['Ç']='c'}
        local function normalize(value)
            value=string.lower(tostring(value or ''):gsub('<.->',''))
            for from,to in pairs(folds)do value=value:gsub(from,to)end
            return value:match('^%s*(.-)%s*$')
        end
        local function label(value)
            if type(items.name)=='function'then return items.name(value)end
            return tostring(value)
        end
        local ordered,keys={},{}
        local function rebuild()
            ordered=table.clone(values);table.clear(keys)
            for _,value in ipairs(ordered)do keys[value]={name=normalize(label(value)),id=normalize(value)}end
            table.sort(ordered,function(a,b)
                local x,y=keys[a].name,keys[b].name
                return x==y and tostring(a)<tostring(b)or x<y
            end)
        end
        local function filtered()
            local result={}
            for _,value in ipairs(ordered)do
                local key=keys[value]
                if query=='' or key.name:find(query,1,true)or key.id:find(query,1,true)then result[#result+1]=value end
            end
            return result
        end
        rebuild()
        group:AddInput(config.searchId,{text=config.searchText or 'Search by name',placeholder='Item name',default='',noSave=true,live=true,
            height=isMobile(runtime) and 28 or 24,callback=function(value)
                if context.unloaded then return end
                query=normalize(value);if selected then selected:SetValues(filtered())end
            end})
        local options=table.clone(config);options.searchId=nil;options.searchText=nil
        options.values=filtered();options.formatLabel=label;options.stableOptions=true;options.scrollbar=true
        options.touchSafe=true;options.preserveSelection=true;options.maxOptions=5;options.rowHeight=isMobile(runtime) and 32 or 24
        options.placeholder=config.multi and 'All items' or 'Select an item';options.emptyText='No matches'
        selected=group:AddDropdown(id,options)
        items.onReady(function()if context.unloaded then return end;rebuild();selected:SetValues(filtered())end)
        return selected
    end
end

end

-- Module: features/visuallevel
modules["features/visuallevel"]=function(__bundleRequire)
-- Initializer 633; text classifiers/formatters 1374-1386; lifecycle 1387/5704-5706.
return function(runtime)
    return function(context)
        local ui, player = context.ui, context.LP
        ui.registerNotify('level', 'Visual Level')
        local level, streak = {enabled = false, value = '1000'}, {enabled = false, value = '0'}
        local flame = '🔥'
        local function levelWord(text) return text:find('level', 1, true) or text:find('lvl', 1, true) end
        local function levelText(text)
            return levelWord(text) or text:find('lv.', 1, true) or text:match('^%s*lv%s*%d+')
        end
        local function isLevel(object, text)
            local name, lower = object.Name:lower(), text:lower()
            if name:find('streak', 1, true) or lower:find('streak', 1, true) then return false end
            local named = levelWord(name)
            local caption = levelText(lower)
            local numeric = text:match('^%s*%d+%s*$') ~= nil
            local parent = object.Parent
            while parent do
                if parent.Name:lower():find('streak', 1, true) then return false end
                parent = parent.Parent
            end
            return not not (named or caption or (numeric and name:find('exp', 1, true)))
        end
        local function number(state) return tostring(math.max(0, math.floor(tonumber(state.value) or 0))) end
        local function replaceLevel(object, text)
            local value, lower = number(level), text:lower()
            if text:match('^%s*%d+%s*$') then
                if levelWord(object.Name:lower()) then return (text:gsub('%d+', value, 1)) end
                return nil
            end
            if levelText(lower) then
                local result, count = text:gsub('%d+', value, 1)
                if count > 0 then return result end
            end
            return nil
        end
        local function isStreak(object, text)
            local name, lower = object.Name:lower(), text:lower()
            if name:find('streak', 1, true) or (name:find('win', 1, true) and name:find('series', 1, true))
                or lower:find('streak', 1, true) or lower:match('^%s*st%s*[:%.%-]?%s*%d+') or text:find(flame, 1, true) then return true end
            local billboard, humanoidModel = false, false
            local parent = object.Parent
            while parent do
                if parent.Name:lower():find('streak', 1, true) then return true end
                if parent:IsA('BillboardGui') then billboard = true end
                if parent:IsA('Model') and parent:FindFirstChildOfClass('Humanoid') then humanoidModel = true end
                parent = parent.Parent
            end
            local character = player.Character
            return billboard and humanoidModel and character ~= nil
                and text:match('^%s*%d+%s*$') ~= nil and object:IsDescendantOf(character)
        end
        local function replaceStreak(text)
            local value = number(streak)
            if text:match('^%s*%d+%s*$') then return (text:gsub('%d+', value, 1)) end
            local lower = text:lower()
            if lower:find('streak', 1, true) or lower:match('^%s*st%s*[:%.%-]?%s*%d+') or text:find(flame, 1, true) then
                local result, count = text:gsub('%d+', value, 1)
                if count > 0 then return result end
            end
            return nil
        end
        local levelWatch = context.TextWatch.new(function(object, text)
            if text == '' or not string.find(text, '%d') then return nil end
            if isLevel(object, text) then return replaceLevel(object, text) end
            return nil
        end)
        local streakWatch = context.TextWatch.new(function(object, text)
            if text == '' or not string.find(text, '%d') then return nil end
            if isStreak(object, text) then return replaceStreak(text) end
            return nil
        end)
        local function lifecycle(watcher)
            local connections = context.Maid.new()
            local api = {}
            function api.start()
                watcher:Start()
                local gui = player:FindFirstChildOfClass('PlayerGui') or player:WaitForChild('PlayerGui')
                if gui then runtime.task.spawn(function() watcher:AddRoot(gui) end) end
                local function characterAdded(character) runtime.task.spawn(function() watcher:AddRoot(character) end) end
                if player.Character then characterAdded(player.Character) end
                connections:Give(player.CharacterAdded:Connect(function(character) runtime.task.wait(0.5);characterAdded(character) end))
            end
            function api.stop() connections:Clean();watcher:Stop() end
            function api.restart() api.stop();api.start() end
            context.maid:Give(api.stop)
            return api
        end
        local levelLife, streakLife = lifecycle(levelWatch), lifecycle(streakWatch)
        local group = ui.group('Visuals', 'Visual Level', 'Right')
        group:AddInput('visuallevelvalue', {text = 'Displayed Level', default = '1000', placeholder = '1000', callback = function(value)
            local parsed = tonumber(value)
            if parsed and parsed >= 0 then
                level.value = tostring(math.floor(parsed))
                if level.enabled then levelWatch:Refresh() end
            end
        end})
        group:AddToggle('visuallevel', {text = 'Change Level (Visual Only)', tip = 'Display only. Your real level does not change.', default = false,
            callback = function(enabled)
                level.enabled = enabled
                if enabled then levelLife.start() else levelLife.stop() end
                ui.notify(enabled and ('Visual level set to ' .. level.value) or 'Visual level disabled', nil, 'level')
            end})
        group:AddButton({label = 'Apply Visual Level', text = 'Apply', callback = function()
            if level.enabled then levelLife.restart();ui.notify('Visual level applied: ' .. level.value, nil, 'level')
            else ui.notify('Enable Change Level (Visual Only) first', nil, 'level') end
        end})
        group:AddInput('visualstreakvalue', {text = 'Displayed Streak', default = '0', placeholder = '0', callback = function(value)
            local parsed = tonumber(value)
            if parsed and parsed >= 0 then
                streak.value = tostring(math.floor(parsed))
                if streak.enabled then streakWatch:Refresh() end
            end
        end})
        group:AddToggle('visualstreak', {text = 'Streak Change (Visual Only)', tip = 'Display only. Your real wins and level do not change.', default = false,
            callback = function(enabled)
                streak.enabled = enabled
                if enabled then streakLife.start() else streakLife.stop() end
                ui.notify(enabled and ('Visual streak set to ' .. streak.value) or 'Visual streak disabled', nil, 'level')
            end})
        group:AddButton({label = 'Apply Visual Streak', text = 'Apply', callback = function()
            if streak.enabled then streakLife.restart();ui.notify('Visual streak applied: ' .. streak.value, nil, 'level')
            else ui.notify('Enable Streak Change (Visual Only) first', nil, 'level') end
        end})
    end
end

end

-- Module: main
modules["main"]=function(__bundleRequire)
-- Reconstructed control flow of proto_1. Runtime bindings and factory injection
-- are explicit adapters; unregistered module bodies use the original loader.
local createFactories = __bundleRequire("factories")
local createLoader = __bundleRequire("module_loader")
local featureOrder = __bundleRequire("feature_order")

return function(runtime, suppliedFactories)
    local factories = createFactories(runtime)
    for name, factory in pairs(suppliedFactories or {}) do factories[name] = factory end
    local genv = (type(runtime.getgenv) == 'function' and runtime.getgenv()) or runtime._G
    local started = runtime.os.clock()
    local timings = {}
    local base = genv.FALSEHUB_BASE or 'FalseHub/'
    if base:sub(-1) ~= '/' then base ..= '/' end
    local isHttp = not not base:match('^https?://')
    local logPath = not isHttp and (base .. 'crashlog.txt') or nil
    local function log(message)
        if logPath and type(runtime.appendfile) == 'function' then
            local line = string.format('%s +%.1fs %s\n', runtime.os.date('%H:%M:%S'),
                runtime.os.clock() - started, tostring(message))
            pcall(runtime.appendfile, logPath, line)
        end
    end
    local function checkpoint(name)
        timings[#timings + 1] = {name, runtime.os.clock() - started}
        log('ok ' .. name)
    end

    local booting = genv.FALSEHUB_BOOTING
    if type(booting) == 'number' and runtime.os.time() - booting < 90 then
        log('boot skipped: another boot is running')
        runtime.warn('[FalseHub] another boot is already running, skipping this one')
        return
    end
    genv.FALSEHUB_BOOTING = runtime.os.time()
    genv.FALSEHUB_BOOTS = (genv.FALSEHUB_BOOTS or 0) + 1
    log(string.format('build tp-trace-2 | boot #%d, previous session alive: %s',
        genv.FALSEHUB_BOOTS, tostring(not not genv.FALSEHUB_SESSION)))
    if not runtime.game:IsLoaded() then runtime.game.Loaded:Wait() end
    local players = runtime.game:GetService('Players')
    local player = players.LocalPlayer
    while not player do runtime.task.wait();player = players.LocalPlayer end
    player:WaitForChild('PlayerGui')
    runtime.task.wait(genv.FALSEHUB_SETTLE or 2)
    log('game loaded, settled')

    local load = createLoader(factories, base, isHttp, runtime)
    local previous = genv.FALSEHUB_SESSION
    if type(previous) ~= 'table' then previous = nil end
    if previous and type(previous.unload) == 'function' then pcall(previous.unload) end
    local Maid = load('core/maid')
    local session = {vault = previous and previous.vault or nil}
    genv.FALSEHUB_SESSION = session
    local context = {load = load, base = base, session = session, Maid = Maid}
    context.maid = Maid.new()
    context.util = load('core/util')
    context.tag = context.util.randomName()
    context.env = load('core/env')()
    context.S = context.env.S
    context.LP = context.S.Players.LocalPlayer
    function context.unload()
        if context.unloaded then return end
        context.unloaded = true
        context.maid:Clean()
        if genv.FALSEHUB_SESSION == session then genv.FALSEHUB_SESSION = nil end
    end
    session.unload = context.unload

    local function unloadForTransfer(reason)
        log('unload: ' .. reason)
        if genv.FALSEHUB_NO_TP_UNLOAD then
            log('unload skipped (FALSEHUB_NO_TP_UNLOAD)')
            genv.FALSEHUB_BOOTING = nil
            return
        end
        Maid.trace = log
        context.unload()
        Maid.trace = nil
        log('unload done')
        genv.FALSEHUB_BOOTING = nil
    end
    context.maid:Give(context.LP.OnTeleport:Connect(function(state)
        if state == runtime.Enum.TeleportState.Started or state == runtime.Enum.TeleportState.InProgress then
            unloadForTransfer('teleport ' .. tostring(state))
        end
    end))
    context.maid:Give(context.S.Players.PlayerRemoving:Connect(function(leaving)
        if leaving == context.LP then unloadForTransfer('local player removing') end
    end))

    local function core(name)
        log('start core/' .. name)
        local ok, result = pcall(function() return load('core/' .. name)(context) end)
        if not ok then
            log('core/' .. name .. ' FAILED: ' .. tostring(result))
            runtime.warn('[FalseHub] core/' .. name .. ' failed: ' .. tostring(result))
            context.unload()
            genv.FALSEHUB_BOOTING = nil
            error(result, 0)
        end
        return result
    end
    context.knit = core('knit')
    context.hooks = core('hooks')
    context.items = core('items')
    context.inventory = core('inventory')
    context.TextWatch = core('textwatch')
    context.roster = core('roster')
    context.floatbtn = core('floatbtn')
    context.ui = core('ui')
    context.config = core('config')
    checkpoint('core')
    if context.unloaded then genv.FALSEHUB_BOOTING = nil;return end
    context.ui.registerNotify('startup', 'Startup message')

    for index, name in ipairs(featureOrder) do
        if genv.FALSEHUB_LIMIT and index > genv.FALSEHUB_LIMIT then
            log('feature limit reached (FALSEHUB_LIMIT)')
            break
        end
        if context.unloaded then break end
        log('start ' .. name)
        local ok, message = pcall(function() load(name)(context) end)
        if not ok then
            log(name .. ' FAILED: ' .. tostring(message))
            runtime.warn('[FalseHub] ' .. name .. ' failed: ' .. tostring(message))
            context.ui.notify(name .. ' failed to load (see console)', 6)
        end
        checkpoint((name:gsub('features/', '')))
    end
    if context.unloaded then genv.FALSEHUB_BOOTING = nil;return end
    if context.config.available() then pcall(context.config.loadAutoload) end
    context.ui.notify('Loaded. Fake it till you make it.', nil, 'startup')
    checkpoint('done')
    genv.FALSEHUB_BOOTING = nil

    local durations, last = {}, 0
    for _, entry in ipairs(timings) do
        durations[#durations + 1] = {entry[1], entry[2] - last}
        last = entry[2]
    end
    table.sort(durations, function(left, right) return left[2] > right[2] end)
    local summary = string.format('Boot %.1fs | ', runtime.os.clock() - started)
    for index = 1, math.min(4, #durations) do
        summary ..= string.format('%s %.1f  ', durations[index][1], durations[index][2])
    end
    context.ui.notify(summary, 15)
end

end

-- Module: module_loader
modules["module_loader"]=function(__bundleRequire)
-- Reconstructed loader: prototype 61 and its local/HTTP reader closure.
-- runtime is an explicit binding for the original script's globals.
return function(factories, base, isHttp, runtime)
    local cache = {}
    return function(name)
        if cache[name] ~= nil then return cache[name] end
        local factory = factories[name]
        if factory then
            local value = factory()
            cache[name] = value
            return value
        end
        local path = base .. name .. ".lua"
        local ok, source = pcall(function()
            if isHttp then return runtime.game:HttpGet(path) end
            return runtime.readfile(path)
        end)
        if not ok or type(source) ~= "string" then
            local message = "[FalseHub] cannot read " .. path .. ": " .. tostring(source)
            if not isHttp then
                message ..= "\n  Make sure the folder is at <executor>/workspace/" .. base .. " with "
                    .. name .. ".lua inside it (keep the core/, ui/, features/ subfolders)."
            end
            error(message, 0)
        end
        local chunk, message = runtime.loadstring(source, "=" .. name)
        if not chunk then error("[FalseHub] syntax error in " .. name .. ": " .. tostring(message), 0) end
        local value = chunk()
        cache[name] = value
        return value
    end
end

end

-- Module: runtime_bindings
modules["runtime_bindings"]=function(__bundleRequire)
-- Real Roblox/executor globals. Local module imports are bundled separately;
-- runtime.require remains Roblox's require for the game's own ModuleScripts.
return function()
    return {
        game=game,workspace=workspace,task=task,os=os,math=math,debug=debug,_G=_G,
        typeof=typeof,getfenv=getfenv,getgenv=getgenv,require=require,
        Instance=Instance,Enum=Enum,Color3=Color3,ColorSequence=ColorSequence,
        NumberSequence=NumberSequence,NumberRange=NumberRange,CFrame=CFrame,
        Vector2=Vector2,Vector3=Vector3,UDim=UDim,UDim2=UDim2,TweenInfo=TweenInfo,
        settings=settings,tick=tick,warn=warn,print=print,loadstring=loadstring,readfile=readfile,appendfile=appendfile,
        gethui=gethui,firesignal=firesignal,queue_on_teleport=queue_on_teleport,syn=syn,
    }
end

end

-- Module: sterling_main
modules["sterling_main"]=function(__bundleRequire)
local initialize=__bundleRequire("main")
local createMenu=__bundleRequire("ui/winds_original_menu")
local createSettings=__bundleRequire("ui/sterling_settings")
local createUi=__bundleRequire("core/ui")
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

end

-- Module: ui/control_spacing
modules["ui/control_spacing"]=function(__bundleRequire)
-- Fit the current Winds controls using their real rows, retaining its style and interaction model.
local isMobile=__bundleRequire("ui/mobile_device")
return function(runtime)
    local mobile=isMobile(runtime)
    local api={}
    function api.Header(panel)
        panel.HeaderHeight=84;panel.Header.Size=runtime.UDim2.new(1,0,0,84)
        panel.Header.ModuleName.Position=runtime.UDim2.new(.073,0,0,22)
        panel.Header.Description.Position=runtime.UDim2.new(.073,0,0,39)
        panel.Header.Keybind.Position=runtime.UDim2.new(.052,0,0,63)
        panel.Header.Toggle.Position=runtime.UDim2.new(.82,0,0,65)
        local first=true
        for _,child in ipairs(panel.Header:GetChildren())do if child.Name=='Divider'then
            child.Position=runtime.UDim2.new(.5,0,0,first and 55 or 84);first=false
        end end
    end
    function api.Input(panel,item,owner,height)
        local field=item.Input;local title
        for _,child in ipairs(panel.Options:GetChildren())do
            if child:IsA('TextLabel') and child.LayoutOrder==field.LayoutOrder then title=child end
        end
        local minimum=height or(mobile and 28 or 24)
        field.Size=runtime.UDim2.new(field.Size.X.Scale,field.Size.X.Offset,0,minimum)
        if not title then return end
        local row=runtime.Instance.new('Frame');row.Name='InputField';row.BackgroundTransparency=1;row.BorderSizePixel=0
        row.LayoutOrder=field.LayoutOrder;row.Size=runtime.UDim2.fromOffset(207,13+4+minimum);row.Parent=panel.Options
        owner.instances[#owner.instances+1]=row
        title.Parent=row;title.Position=runtime.UDim2.fromOffset(0,0)
        field.Parent=row;field.Position=runtime.UDim2.fromOffset(0,17)
        item.Frame=row;item.Title=title
    end
    function api.Height(panel)
        local list=panel.Options:FindFirstChildOfClass('UIListLayout')
        if list then list.Padding=runtime.UDim.new(0,10)end
        local padding=panel.Options:FindFirstChildOfClass('UIPadding')
        if padding then padding.PaddingTop=runtime.UDim.new(0,12);padding.PaddingBottom=runtime.UDim.new(0,12)end
        local total,count=0,0
        for _,child in ipairs(panel.Options:GetChildren())do
            if child:IsA('GuiObject') and child.Visible~=false then
                local minimum=child.Name=='Slider' and(mobile and 40 or 32)or child.Name=='Checkbox' and(mobile and 32 or 24)
                if minimum and child.Size.Y.Offset<minimum then child.Size=runtime.UDim2.new(child.Size.X.Scale,child.Size.X.Offset,0,minimum)end
                total+=child.Size.Y.Offset;count+=1
            end
        end
        return count>0 and total+(count-1)*10+24 or 0
    end
    return api
end

end

-- Module: ui/floating_action
modules["ui/floating_action"]=function(__bundleRequire)
-- Compact action button. Only the owning finger can drag/release; a drag never taps.
local createPointer=__bundleRequire("ui/pointer_drag")
return function(runtime)
    return function(context,config)
        local maid=context.Maid.new()
        local gui=runtime.Instance.new('ScreenGui')
        gui.Name=context.tag..'_'..(config.name or 'Action');gui.ResetOnSpawn=false;gui.DisplayOrder=config.displayOrder or 55
        gui.IgnoreGuiInset=false;gui.ZIndexBehavior=runtime.Enum.ZIndexBehavior.Sibling
        local root=runtime.Instance.new('Frame',gui)
        root.Name='Bounds';root.Size=runtime.UDim2.new(1,0,1,0);root.BackgroundTransparency=1
        root.Active=false;root.Selectable=false
        local button=runtime.Instance.new('TextButton',root)
        local hitSize=48
        button.Name='TouchTarget';button.Size=runtime.UDim2.new(0,hitSize,0,hitSize)
        button.Position=config.pos or runtime.UDim2.new(.72,-24,.7,-24)
        button.BackgroundTransparency=1;button.BorderSizePixel=0;button.Text=''
        button.AutoButtonColor=false;button.Selectable=false;button.Active=true
        local face=runtime.Instance.new('Frame',button)
        face.Name='Face';face.Size=runtime.UDim2.new(0,40,0,40);face.AnchorPoint=runtime.Vector2.new(.5,.5)
        face.Position=runtime.UDim2.new(.5,0,.5,0);face.BackgroundColor3=config.background or runtime.Color3.fromRGB(22,23,28)
        face.BackgroundTransparency=.08;face.BorderSizePixel=0;face.Active=false
        local corner=runtime.Instance.new('UICorner',face);corner.CornerRadius=runtime.UDim.new(1,0)
        local stroke=runtime.Instance.new('UIStroke',face)
        stroke.Color=config.color or runtime.Color3.fromRGB(255,202,80);stroke.Thickness=1.5;stroke.Transparency=.12
        local text=runtime.Instance.new('TextLabel',face)
        text.Name='Caption';text.Size=runtime.UDim2.new(1,0,1,0);text.BackgroundTransparency=1
        text.Text=config.text or 'Dash';text.TextColor3=runtime.Color3.fromRGB(249,244,226)
        text.TextSize=11;text.Font=runtime.Enum.Font.GothamBold;text.Active=false;text.Selectable=false
        local visible,dead,active,isPressed=true,false,true,false
        local pointer=createPointer(runtime,function()return visible and not dead end)
        maid:Give(function()pointer:Destroy()end)
        local function dimensions()
            local size=root.AbsoluteSize
            if size and size.X>0 and size.Y>0 then return size.X,size.Y end
            local camera=context.S.Workspace.CurrentCamera
            size=camera and camera.ViewportSize
            return size and size.X or 800,size and size.Y or 600
        end
        local function coordinates()
            local width,height=dimensions();local position=button.Position
            return width*position.X.Scale+position.X.Offset,height*position.Y.Scale+position.Y.Offset
        end
        local function place(x,y)
            local width,height=dimensions()
            button.Position=runtime.UDim2.new(0,math.clamp(x,0,math.max(0,width-hitSize)),0,math.clamp(y,0,math.max(0,height-hitSize)))
        end
        local function pressed(value)
            isPressed=value
            face.BackgroundColor3=value and(config.pressedBackground or runtime.Color3.fromRGB(54,47,29))or(config.background or runtime.Color3.fromRGB(22,23,28))
            stroke.Transparency=value and 0 or .12
        end
        maid:Give(button.InputBegan:Connect(function(input)
            if dead or not visible or pointer.active then return end
            local start=input.Position;if not start then return end
            local x,y=coordinates();local moved=false
            local threshold=input.UserInputType==runtime.Enum.UserInputType.Touch and 8 or 6
            local accepted=pointer:Begin(button,input,function(changed)
                local delta=changed.Position-start
                if not moved and delta.X*delta.X+delta.Y*delta.Y>=threshold*threshold then moved=true end
                if moved then place(x+delta.X,y+delta.Y)end
            end,function(reason)
                if dead then return end
                pressed(false)
                if not visible or reason~='released' then return end
                if moved then
                    if config.onMoved then pcall(config.onMoved,button.Position)end
                elseif config.onClick then runtime.task.spawn(config.onClick,input)end
            end)
            if accepted then pressed(true)end
        end))
        maid:Give(root:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
            pointer:Cancel('resize');place(coordinates())
        end))
        local function parent()
            if context.env.gethui then
                local ok=pcall(function()gui.Parent=context.env.gethui()end)
                if ok and gui.Parent then return end
            end
            local ok=pcall(function()gui.Parent=context.S.CoreGui end)
            if not ok or not gui.Parent then gui.Parent=context.LP:WaitForChild('PlayerGui')end
        end
        parent();place(coordinates());maid:Give(gui)
        local api={gui=gui,button=button,face=face}
        function api:SetVisible(value)
            if dead then return end
            visible=value==true;pointer:SetVisible(visible);gui.Enabled=visible
        end
        function api:SetText(value)if not dead then text.Text=value end end
        function api:SetActive(value)
            if dead then return end;active=value==true
            stroke.Color=active and(config.color or runtime.Color3.fromRGB(255,202,80))or runtime.Color3.fromRGB(112,116,128)
            text.TextColor3=active and runtime.Color3.fromRGB(249,244,226)or runtime.Color3.fromRGB(173,177,188)
            pressed(isPressed)
        end
        function api:Destroy()
            if dead then return end;dead=true;visible=false;maid:Clean()
        end
        context.maid:Give(function()api:Destroy()end)
        return api
    end
end

end

-- Module: ui/menu_launcher
modules["ui/menu_launcher"]=function(__bundleRequire)
-- Compact native menu launcher; the floating gesture controller owns one finger at a time.
local createFloating=__bundleRequire("ui/floating_action")
local isMobile=__bundleRequire("ui/mobile_device")
return function(runtime)
    return function(context,window)
        local enabled,dead=true,false
        local button
        local path=context.base..'menu_button_pos.json'
        local function savedPosition()
            local fs=context.env.fs
            if fs and type(fs.read)=='function'then
                local ok,value=pcall(function()return context.S.HttpService:JSONDecode(fs.read(path))end)
                if ok and type(value)=='table' and type(value.x)=='number' and type(value.y)=='number'
                    and value.x==value.x and value.y==value.y and math.abs(value.x)<math.huge and math.abs(value.y)<math.huge then
                    return runtime.UDim2.fromOffset(value.x,value.y)
                end
            end
            return runtime.UDim2.fromOffset(12,120)
        end
        local function save(position)
            local config=context.config
            if not config or type(config.writeSetting)~='function'then return end
            local ok,value=pcall(context.S.HttpService.JSONEncode,context.S.HttpService,{x=position.X.Offset,y=position.Y.Offset})
            if ok then config.writeSetting(path,value)end
        end
        local function create()
            button=createFloating(runtime)(context,{name='MenuButton',text='',color=runtime.Color3.fromRGB(205,205,205),
                background=runtime.Color3.fromRGB(16,16,16),pressedBackground=runtime.Color3.fromRGB(42,42,42),displayOrder=100,
                pos=savedPosition(),onMoved=save,onClick=function()if enabled and not dead then window:Toggle()end end})
            local icon=runtime.Instance.new('Frame',button.face)
            icon.Name='MenuSymbol';icon.BackgroundTransparency=1;icon.Active=false;icon.Size=runtime.UDim2.fromOffset(20,20)
            icon.AnchorPoint=runtime.Vector2.new(.5,.5);icon.Position=runtime.UDim2.fromScale(.5,.5)
            for index,geometry in ipairs({{0,0,9,2},{0,0,2,9},{11,18,9,2},{18,11,2,9}})do
                local stroke=runtime.Instance.new('Frame',icon);stroke.Name='CornerStroke'..index
                stroke.BorderSizePixel=0;stroke.BackgroundColor3=runtime.Color3.fromRGB(245,245,245)
                stroke.Position=runtime.UDim2.fromOffset(geometry[1],geometry[2]);stroke.Size=runtime.UDim2.fromOffset(geometry[3],geometry[4])
                stroke.Active=false
            end
        end
        local function refresh()
            if dead then return end
            local visible=enabled and isMobile(runtime)
            if visible and not button then create()end
            if button then button:SetVisible(visible)end
        end
        local api={}
        function api.SetEnabled(value)enabled=value==true;refresh()end
        function api.Destroy()
            if dead then return end;dead=true
            if button then button:Destroy();button=nil end
        end
        context.maid:Connect(context.S.UserInputService:GetPropertyChangedSignal('TouchEnabled'),refresh)
        context.maid:Connect(context.S.UserInputService:GetPropertyChangedSignal('KeyboardEnabled'),refresh)
        context.maid:Give(api.Destroy)
        return api
    end
end

end

-- Module: ui/mobile_device
modules["ui/mobile_device"]=function(__bundleRequire)
return function(runtime)
    local input=runtime.game:GetService('UserInputService')
    local ok,platform=pcall(function() return input:GetPlatform() end)
    local name=ok and platform and string.lower(platform.Name or tostring(platform)) or ''
    if name:find('android',1,true) or name:find('ios',1,true) then return true end
    if name:find('windows',1,true) or name:find('osx',1,true) or name:find('linux',1,true) or name:find('uwp',1,true) then return false end
    return input.TouchEnabled==true and input.KeyboardEnabled~=true
end

end

-- Module: ui/pointer_drag
modules["ui/pointer_drag"]=function(__bundleRequire)
-- One owned pointer gesture per window. This never sets mouse lock or camera state.
return function(runtime,visible)
    local input=runtime.game:GetService('UserInputService')
    local api={active=nil}
    local dead,shown=false,true
    local focus
    local function shownControl(control)
        if dead or not shown or visible and not visible()then return false end
        if not control then return true end
        if not control.Parent then return false end
        local node=control
        while node do
            if node:IsA('GuiObject') and node.Visible==false or node:IsA('ScreenGui') and node.Enabled==false then return false end
            node=node.Parent
        end
        return true
    end
    function api:Cancel(reason)
        local gesture=self.active;if not gesture then return end
        self.active=nil
        for _,connection in gesture.connections do connection:Disconnect()end
        table.clear(gesture.connections)
        if gesture.finish then
            local ok,message=pcall(gesture.finish,reason or 'cancel')
            if not ok then runtime.warn('[Sterling UI] end drag: '..tostring(message))end
        end
    end
    function api:SetVisible(value)
        shown=value==true
        if not shown then self:Cancel('hidden')end
    end
    function api:Begin(control,event,move,finish)
        local kind=event and event.UserInputType or runtime.Enum.UserInputType.MouseButton1
        if kind~=runtime.Enum.UserInputType.MouseButton1 and kind~=runtime.Enum.UserInputType.Touch then return false end
        if event and (event.UserInputState==runtime.Enum.UserInputState.End or event.UserInputState==runtime.Enum.UserInputState.Cancel)then return false end
        local current=self.active
        if current and current.kind==runtime.Enum.UserInputType.Touch and kind==current.kind and current.input~=event then return false end
        self:Cancel('replaced')
        if not shownControl(control)then return false end
        local gesture={control=control,input=event,kind=kind,move=move,finish=finish,connections={}}
        self.active=gesture
        local function cancel(reason)if self.active==gesture then self:Cancel(reason)end end
        local function update(value)
            if self.active~=gesture then return end
            if not shownControl(control)then cancel('hidden');return end
            if kind==runtime.Enum.UserInputType.MouseButton1 and type(input.IsMouseButtonPressed)=='function'then
                local ok,held=pcall(input.IsMouseButtonPressed,input,kind)
                if ok and not held then cancel('lost_release');return end
            end
            local ok,message=pcall(move,value)
            if not ok then cancel('error');runtime.warn('[Sterling UI] drag: '..tostring(message))end
        end
        local function keep(signal,callback)
            if signal and type(signal.Connect)=='function'then gesture.connections[#gesture.connections+1]=signal:Connect(callback)end
        end
        keep(input.InputChanged,function(changed)
            if kind==runtime.Enum.UserInputType.Touch then
                if changed==event then update(changed)end
            elseif changed.UserInputType==runtime.Enum.UserInputType.MouseMovement then update(changed)end
        end)
        keep(input.InputEnded,function(ended)
            if kind==runtime.Enum.UserInputType.Touch and ended==event
                or kind==runtime.Enum.UserInputType.MouseButton1 and ended.UserInputType==kind then cancel('released')end
        end)
        if event then
            keep(event.Changed,function()
                if event.UserInputState==runtime.Enum.UserInputState.Cancel then cancel('cancel')
                elseif event.UserInputState==runtime.Enum.UserInputState.End then cancel('released')end
            end)
        end
        return true
    end
    function api:Destroy()
        if dead then return end
        dead=true;self:Cancel('unload')
        if focus then focus:Disconnect();focus=nil end
    end
    if input.WindowFocusReleased and type(input.WindowFocusReleased.Connect)=='function'then
        focus=input.WindowFocusReleased:Connect(function()api:Cancel('focus')end)
    end
    return api
end

end

-- Module: ui/sterling_bindings
modules["ui/sterling_bindings"]=function(__bundleRequire)
local create=__bundleRequire("runtime_bindings")
return function()
    local runtime=create()
    runtime.Font=Font;runtime.ColorSequenceKeypoint=ColorSequenceKeypoint
    runtime.NumberSequenceKeypoint=NumberSequenceKeypoint;runtime.UserSettings=UserSettings
    runtime.cloneref=cloneref;runtime.EnableAcrylic=true
    return runtime
end

end

-- Module: ui/sterling_settings
modules["ui/sterling_settings"]=function(__bundleRequire)
-- Keep the current menu; the shared launcher owns mobile visibility and touch gestures.
local createOriginal=__bundleRequire("features/uisettings")
return createOriginal

end

-- Module: ui/winds_control_layout
modules["ui/winds_control_layout"]=function(__bundleRequire)
-- Explicit UI ownership: dependencies never decide which unrelated feature is enabled.
local layout={Parents={},Keybinds={},Buttons={}}
local names={
 dataautospin='Auto Spin',
 hitboxenable='Enable Hitbox',autoreceive='Auto Receive',autocorner='Auto Corner',autocounter='Auto Counter',
 kisukidive='Kisuki Dive',akaridash='Akari Dash',leadfeet='Lead Feet',newspike='Silent Spike',
 autoshiftlock='Auto Shift Lock',airmove='Air Movement',characterlines='Character Enemy/Team Line',ballesp='Ball ESP',
 customprotect='Enable Protect',visuallevel='Change Level (Visual Only)',visualstreak='Streak Change (Visual Only)',
 scoreeffect='ScoreEffect Changer',randomeffect='Random Effect',supernovastick='Anti-Pull',blockslowmo='Block Slow Motion',
 playercard='PlayerCard Changer',randomcard='Random Card',autoapplyball='Auto Apply Ball',randomball='Random Ball',
 autoapplyjersey='Auto Apply Jersey',akarianimation='Akari Dash Animation',
 notif_master='Show Notifications',attributesenable='Attributes',copyavatarenable='Copy Avatar',maxchargeminimum='TSH Barlock Minimum',
}
local function children(parent,ids,editableWhenOff)
 for _,id in ipairs(ids) do layout.Parents[id]={id=parent,name=names[parent],editableWhenOff=editableWhenOff} end
end
children('hitboxenable',{'hitboxsize','hitboxcolor'})
children('autoreceive',{'autoreceivetrigger','autoreceiverange','autoreceiveleadtime','autoreceivepower','autoreceivemove','autoreceiveturn','autoreceivetiming'})
children('dataautospin',{'dataautosearch','dataautotargets','dataautostatus','dataautotimeout','dataautotimeoutseconds'},true)
children('autocorner',{'autocornerreach','autocorneralign','autocornersharpdepth','autocornersharpmargin','autocornersharpcone','autocornerpartial','autocornersharptargets','autocornerstatus'})
children('maxchargeminimum',{'maxchargeminpercent'})
children('autocounter',{'autocountermove','autocounternetrange','autocounterlateral','autocounterdelay','autocounterjump'})
children('kisukidive',{'kisukicharge','kisukiaim'})
children('airmove',{'airspeed'})
children('characterlines',{'linethickness','lineenemycolor','lineteamcolor','linedistance'})
children('ballesp',{'ballespcolor'})
children('customprotect',{'customprotectname'})
children('visuallevel',{'visuallevelvalue'})
children('visualstreak',{'visualstreakvalue'})
children('scoreeffect',{'effectsearch','effectselect'},true)
children('randomeffect',{'randomeffectpool'})
children('supernovastick',{'supernovastickduration'})
children('blockslowmo',{'slowmoduration','slowmodebug'})
children('playercard',{'cardselect','cardsearch'})
children('randomcard',{'randomcardpool','randomcardsearch'})
children('autoapplyball',{'ballskinselect','ballsearch'})
children('randomball',{'randomballpool','randomballsearch'})
children('autoapplyjersey',{'jerseyselect','jerseysearch'})
children('attributesenable',{'divespeed','jumppower','speed'})
children('copyavatarenable',{'copyskinname'})
for id,parent in pairs({autoreceivekey='autoreceive',autocornerbind='autocorner',autocounterbind='autocounter',
 autoshiftlockkey='autoshiftlock',newspikebind='newspike',akaridashbind='akaridash',leadfeetbind='leadfeet',akarianimationbind='akarianimation'}) do
 layout.Keybinds[id]={id=parent,name=names[parent]}
end
-- These keys used to fire an action. Keys now toggle; the original callback remains a native button inside the enabled card.
layout.Keybinds.newspikebind.action='Use Silent Spike'
layout.Keybinds.akaridashbind.action='Use Akari Dash'
layout.Keybinds.leadfeetbind.action='Use Lead Feet'
layout.Keybinds.akarianimationbind.action='Play Dash Animation'
layout.Buttons['Main/Hitbox Settings']={['Remove Hitboxes']='hitboxenable'}
layout.Buttons['Visuals/Custom Protect']={['Apply now']='customprotect'}
layout.Buttons['Visuals/Score Effect']={['Refresh effects']='scoreeffect'}
layout.Buttons['Visuals/Visual Level']={['Apply Visual Level']='visuallevel',['Apply Visual Streak']='visualstreak'}
layout.Buttons['Character/Copy Avatar']={['Copy Avatar']='copyavatarenable',['Restore Original Avatar']='copyavatarenable'}
function layout.owner(group,method,options)
 local id=options.id
 if method=='CreateButton' and group.Tab.Name=='Main' and group.Name=='Data' and options.name=='Data Rollback' then
  return {id='utility:Data Rollback',name='Data Rollback',utility=true,compactHeader=true,cleanActions=true}
 end
 if method=='CreateKeybind' and layout.Keybinds[id] then return layout.Keybinds[id] end
 if layout.Parents[id] then return layout.Parents[id] end
 if type(id)=='string' and id:sub(1,6)=='notif_' and id~='notif_master' then return {id='notif_master',name=names.notif_master} end
 if method=='CreateButton' then
  local buttons=layout.Buttons[group.Tab.Name..'/'..group.Name]
  local parent=buttons and buttons[options.name]
  if parent then return {id=parent,name=names[parent]} end
 end
 if group.Tab.Name=='Configs' and group.Name=='Lag Switch' then return {id='lagswitch',name='Lag Switch'} end
 if group.Tab.Name=='Configs' and group.Name=='Autoexec' then return {id='Autoexec',name='Autoexec',editableWhenOff=true} end
 if method=='CreateToggle' then return {id=id or options.name,name=options.name,editableWhenOff=id=='dataautospin'} end
 return {id='utility:'..group.Name,name=group.Name,utility=true}
end
return layout

end

-- Module: ui/winds_original_menu
modules["ui/winds_original_menu"]=function(__bundleRequire)
-- Data/callback bridge only. All visible controls are constructed by the supplied Winds UI.
local createVendor=__bundleRequire("ui/winds_original_vendor")
local layoutRules=__bundleRequire("ui/winds_control_layout")
local isMobile=__bundleRequire("ui/mobile_device")
local createSpacing=__bundleRequire("ui/control_spacing")
return function(runtime)
 local input=runtime.game:GetService('UserInputService')
 local spacing=createSpacing(runtime)
 local library={Windows={}}
 local function keyName(value)
  if runtime.typeof(value)=='EnumItem' then value=value.Name end
  value=tostring(value or 'None'):gsub('^Enum.KeyCode%.','')
  if value=='' or value=='Unknown' or value=='None' then return 'None' end
  local ok,key=pcall(function() return runtime.Enum.KeyCode[value] end)
  return ok and key and value or 'None'
 end
 local function selected(value)
  local map,list={},{}
  if type(value)=='table' then for key,item in pairs(value) do
   local name=type(key)=='number' and type(item)=='string' and item or item==true and key
   if name and not map[name] then map[name]=true;list[#list+1]=name end
  end end
  table.sort(list);return map,list
 end
 function library:CreateWindow(config)
  local window={MenuKey=keyName(config.menuKey),Width=698,Height=479,ScaleMultiplier=1,Tabs={},TabList={},Controls={},LogicalControls={},_serial=0,_keyControls={},_toggleBindings={},_panelsByTarget={}}
  if window.MenuKey=='None' then window.MenuKey='RightShift' end
  local adapted=table.clone(runtime);local vendor
  if adapted.EnableAcrylic==nil and isMobile(runtime) then adapted.EnableAcrylic=false end
  adapted.MenuKey=function() return runtime.Enum.KeyCode[window.MenuKey] end
  adapted.MenuInputAllowed=function()
   if window._capturing or vendor and vendor._choosing_keybind then return false end
   if vendor then for name,connection in pairs(vendor.NativeConnections) do
    if type(name)=='string' and name:sub(1,14)=='keybind_input_' and runtime.typeof(connection)=='RBXScriptConnection' and connection.Connected then return false end
   end end
   local ok,focused=pcall(function() return input:GetFocusedTextBox() end)
   return not (ok and focused)
  end
  adapted.ToggleInputAllowed=function()
   if window._capturing then window._capturing:CancelCapture() end
   return true
  end
  adapted.OnVisibility=function(_,value) if window.Gui then window:_applyVisibility(value) end end
  local nativeTween=runtime.game:GetService('TweenService')
  adapted.UiTweenService={Create=function(_,target,info,goal)
   local panel=window._panelsByTarget[target]
   if panel and goal.Size then
    return {Play=function() panel:RefreshLayout() end,Cancel=function() end}
   end
   return nativeTween:Create(target,info,goal)
  end}
  vendor=createVendor(adapted);local view=vendor.new()
  window.Vendor=vendor;window.View=view;window.Gui=view._ui;window.Root=view._ui.Container
  window.Connections=vendor.Owner.connections;library.Windows[#library.Windows+1]=window
  local owner=vendor.Owner
  local function find(start,name,class)
   for index=start+1,#owner.instances do local item=owner.instances[index]
    if (not name or item.Name==name) and (not class or item.ClassName==class) then return item end
   end
  end
  function window:_connect(signal,callback)
   local connection=signal:Connect(function(...) if not owner.dead then return callback(...) end end)
   owner.connections[#owner.connections+1]=connection;return connection
  end
  function window:SetMenuKey(value)
   value=keyName(value);if value=='None' then return false end
   self.MenuKey=value;return true
  end
  function window:_applyVisibility(value)
   self.Gui.Enabled=value
   vendor.PointerDrag:SetVisible(value)
   if not value then
    if self._capturing then self._capturing:CancelCapture() end
    local ok,focused=pcall(function() return input:GetFocusedTextBox() end)
    if ok and focused and focused:IsDescendantOf(self.Gui) then focused:ReleaseFocus() end
   end
   local blur=view._acrylic
   if blur then blur._shown=value;blur:change_visiblity(blur._quality_visible~=false) end
  end
  function window:SetVisible(value)
   view._ui_open=value==true;view:change_visiblity(view._ui_open)
  end
  function window:Toggle() self:SetVisible(not view._ui_open) end
  function window:SetNotificationSide(value)
   self.NotificationSide=value=='Left' and 'Left' or 'Right'
   local left=self.NotificationSide=='Left';local holder=vendor.NotificationContainer
   holder.AnchorPoint=runtime.Vector2.new(left and 0 or 1,1)
   holder.Position=runtime.UDim2.new(left and 0 or 1,left and 20 or -20,1,-20)
  end
  function window:Notify(options)
   if not owner.dead then vendor.SendNotification({title=options.title or 'sterling remix',text=options.content,duration=options.duration}) end
  end
  local paintingScale=false
  function window:SetScaleMultiplier(value)
   value=tonumber(value);if not value or value<=0 then return end
   self.ScaleMultiplier=math.clamp(value,.25,3)
   paintingScale=true;self.Root.UIScale.Scale=(view._ui_scale or 1)*self.ScaleMultiplier;paintingScale=false
  end
  function window:Destroy()
   if self._capturing then self._capturing:CancelCapture() end
   self._destroyed=true;vendor:Destroy()
  end
  function window:SelectTab(name)
   local tab=type(name)=='table' and name or self.Tabs[name]
   if tab then self.SelectedTab=tab;view:update_tabs(tab.Button);view:update_sections(tab.Columns.Left,tab.Columns.Right) end
  end
  local function emit(item,value)
   item.Value=value
   if not item._suppress and not owner.dead and type(item.Config.callback)=='function' then item.Config.callback(value) end
  end
  local function bindStyle(frame,label)
   frame.BackgroundColor3=runtime.Color3.fromRGB(25,27,30);frame.BackgroundTransparency=.1
   if label then label.TextColor3=runtime.Color3.fromRGB(235,238,242) end
  end
  function window:CreateTab(cfg)
   local icons={Main='rbxassetid://10734951847',Character='rbxassetid://10734952036',Visuals='rbxassetid://10734887784',Configs='rbxassetid://10734941499',['UI Settings']='rbxassetid://10734950309'}
   local start=#owner.instances;local native=view:create_tab(cfg.name,icons[cfg.name] or '')
   local tab={Name=cfg.name,Description=cfg.description,Native=native,Button=find(start,'Tab','TextButton'),Panels={},Groups={},Window=self,
    Columns={Left=find(start,'LeftSection','ScrollingFrame'),Right=find(start,'RightSection','ScrollingFrame')}}
   self.Tabs[cfg.name]=tab;self.TabList[#self.TabList+1]=tab
   for _,column in pairs(tab.Columns)do
    local list=column:FindFirstChildOfClass('UIListLayout');if list then list.Padding=runtime.UDim.new(0,12)end
   end
   self:_connect(tab.Button.MouseButton1Click,function() self.SelectedTab=tab end)
   if not self.SelectedTab then self:SelectTab(tab) end
   function tab:_CreateCard(cfg)
    window._serial+=1
    local panel={Name=cfg.name,Group=cfg.group,GroupName=cfg.group and cfg.group.Name or cfg.name,Side=cfg.side=='Right' and 'Right' or 'Left',Controls={},Tab=self,Flag='winds_card_'..window._serial}
    local start=#owner.instances
    local native=self.Native:create_module({title=cfg.name,description='',flag=panel.Flag,section=panel.Side:lower(),callback=function(value)
     if panel.Primary then emit(panel.Primary,value) end
    end})
    panel.Native=native;panel.Frame=find(start,'Module','Frame');panel.Header=panel.Frame.Header;panel.Options=panel.Frame.Options
    spacing.Header(panel)
    panel.SearchEntry=vendor._all_modules[#vendor._all_modules]
    panel.SearchEntry.title=panel.SearchEntry.title..' '..string.lower(panel.GroupName)
    window._panelsByTarget[panel.Frame]=panel;window._panelsByTarget[panel.Options]=panel
    function panel:RefreshLayout()
     if self._fitting or owner.dead or not self.Frame.Parent then return end
     self._fitting=true
     local height=spacing.Height(self)
     local open=self.Utility or self.EditableWhenOff or self.Native._state==true
     self.Options.Visible=open and height>0
     local size=self.Options.Size
     self.Options.Size=runtime.UDim2.new(size.X.Scale,size.X.Offset,0,height)
     size=self.Frame.Size
     self.Frame.Size=runtime.UDim2.new(size.X.Scale,size.X.Offset,0,(self.HeaderHeight or 93)+(open and height or 0))
     self._fitting=false
    end
    function panel:CompactUtilityHeader()
     if self.Tab.Name~='UI Settings' and not self.CompactHeader then return end
     self.HeaderHeight=self.CompactHeader and 44 or 58
     self.Header.Size=runtime.UDim2.new(1,0,0,self.HeaderHeight)
     self.Header.ModuleName.Position=runtime.UDim2.new(.073,0,0,22)
     self.Header.Description.Visible=false
     local divider
     for _,child in ipairs(self.Header:GetChildren()) do if child.Name=='Divider' then
      if divider then child.Visible=false else divider=child;child.Position=runtime.UDim2.new(.5,0,1,0) end
     end end
    end
    local layout=panel.Options:FindFirstChildOfClass('UIListLayout')
    if layout then window:_connect(layout:GetPropertyChangedSignal('AbsoluteContentSize'),function() panel:RefreshLayout() end) end
    bindStyle(panel.Header.Keybind,panel.Header.Keybind.TextLabel)
    self.Panels[#self.Panels+1]=panel
    local function control(kind,cfg)
     window._serial+=1
     local item={Kind=kind,Id=cfg.id,Name=cfg.name,Config=cfg,Panel=panel,Flag='winds_control_'..window._serial,_suppress=true}
     panel.SearchEntry.title=panel.SearchEntry.title..' '..string.lower(tostring(cfg.name or ''))
     panel.Controls[#panel.Controls+1]=item;window.Controls[#window.Controls+1]=item;return item
    end
    function panel:CreateToggle(cfg)
     local item=control('Toggle',cfg)
     if not self.Primary and not cfg.derived then
      self.Primary=item;item.IsHeader=true;item.Native=native;item.Frame=panel.Frame;item.Button=panel.Header
      panel.Header.ModuleName.Text=cfg.name;panel.Header.Description.Text=cfg.description or panel.GroupName
     else
      local start=#owner.instances
      item.Native=native:create_checkbox({title=cfg.name,flag=item.Flag,callback=function(value) emit(item,value) end})
      item.Frame=find(start,'Checkbox','TextButton');item.Button=item.Frame
      bindStyle(item.Frame.KeybindBox,item.Frame.KeybindBox.KeybindLabel)
     end
     function item:Set(value) self.Native:change_state(value==true) end
     item:Set(cfg.value);panel:RefreshLayout();item._suppress=false
     window:_bindToggle(item);return item
    end
    function panel:CreateSlider(cfg)
     local item=control('Slider',cfg);local step=cfg.increment or 1;local start=#owner.instances
     local function value(raw)
      local physical=tonumber(string.format('%.9f',raw*step))
      if item.ValueLabel then item.ValueLabel.Text=tostring(physical)..(cfg.suffix or '') end
      emit(item,physical)
     end
     item.Native=native:create_slider({title=cfg.name,flag=item.Flag,minimum_value=cfg.range[1]/step,maximum_value=cfg.range[2]/step,
      value=math.round((cfg.value or cfg.range[1])/step),round_number=true,callback=value})
     item.Frame=find(start,'Slider','TextButton');item.Track=item.Frame.Drag;item.Button=item.Frame;item.ValueLabel=item.Frame.Value
     function item:Set(v)
      v=math.clamp(tonumber(v) or cfg.range[1],cfg.range[1],cfg.range[2]);self.Native:set_percentage(math.round(v/step),true)
     end
     item:Set(cfg.value)
     -- Touch coordinates are converted into the native slider's logical value range.
     window:_connect(item.Frame.InputBegan,function(event)
      if event.UserInputType~=runtime.Enum.UserInputType.Touch then return end
      local function update(touch)
       local width=item.Track.AbsoluteSize.X;if width<=0 then return end
       local fraction=math.clamp((touch.Position.X-item.Track.AbsolutePosition.X)/width,0,1)
       item.Native:set_percentage((cfg.range[1]+(cfg.range[2]-cfg.range[1])*fraction)/step)
      end
      if vendor.PointerDrag:Begin(item.Frame,event,update)then update(event)end
     end)
     panel:RefreshLayout();item._suppress=false;return item
    end
    function panel:CreateInput(cfg)
     local item=control('Input',cfg);local start=#owner.instances
     item.Native=native:create_textbox({title=cfg.name,placeholder=cfg.placeholder,flag=item.Flag,callback=function(value)
      if not cfg.Live or item.Value~=value then emit(item,value)end
     end})
     item.Input=find(start,'Textbox','TextBox');item.Frame=item.Input
     if cfg.Height then
      native._size+=cfg.Height-item.Input.Size.Y.Offset
      item.Input.Size=runtime.UDim2.new(item.Input.Size.X.Scale,item.Input.Size.X.Offset,0,cfg.Height)
     end
     spacing.Input(panel,item,owner,cfg.Height)
     function item:Set(value)
      value=tostring(value or '');self.Input.Text=value;self.Native:update_text(value)
     end
     if cfg.Live then window:_connect(item.Input:GetPropertyChangedSignal('Text'),function()
      if item._suppress or item._liveQueued then return end
      item._liveQueued=true
      runtime.task.defer(function()
       item._liveQueued=false
       if not owner.dead and item.Input.Parent and item.Value~=item.Input.Text then emit(item,item.Input.Text)end
      end)
     end)end
     item:Set(cfg.value);panel:RefreshLayout();item._suppress=false;return item
    end
    function panel:CreateDropdown(cfg)
     local item=control('Dropdown',cfg);local placeholder=cfg.placeholder or 'None';local emptyLabel=cfg.placeholder or 'Label'
     local visible,labels={},{}
     local function display(value)
      if type(cfg.FormatLabel)=='function' then return tostring(cfg.FormatLabel(value)) end
      return value
     end
     local function caption(list)
      local result={};for _,value in ipairs(list) do result[#result+1]=display(value) end
      return table.concat(result,', ')
     end
     local function settings(values)
      values=table.clone(values or {});local empty=#values==0
      if empty then values={cfg.EmptyText or placeholder}end
      visible={};labels={};for _,value in ipairs(values) do visible[value]=true;labels[value]=display(value) end
      return {title=cfg.name,flag=item.Flag,options=values,maximum_options=cfg.MaxOptions or 8,multi_dropdown=cfg.Multi==true,touch_safe=cfg.TouchSafe==true,format_label=cfg.FormatLabel,callback=function(value)
       if empty then
        if cfg.Multi then
         local _,list=selected(item.Value);vendor._config._flags[item.Flag]=list
         if item.Label then item.Label.Text=#list>0 and caption(list)or emptyLabel end
        else
         vendor._config._flags[item.Flag]=item.Value
         if item.Label then item.Label.Text=item.Value and display(item.Value)or emptyLabel end
        end
        return
       end
       if cfg.Multi then
        local map=selected(vendor._config._flags[item.Flag]);map[placeholder]=nil
        if cfg.PreserveSelection then
         if item._requestedSelection then map=table.clone(item._requestedSelection)
         else for name,enabled in pairs(item.Value or {}) do if enabled and not visible[name] then map[name]=true end end end
         local _,list=selected(map);vendor._config._flags[item.Flag]=list
         if item.Label then item.Label.Text=#list>0 and caption(list) or emptyLabel end
        end
        emit(item,map)
       else emit(item,value~=placeholder and value or nil) end
      end}
     end
     local opts=settings(cfg.options)
     local function construct(self,replacing)
      local start=#owner.instances
      if replacing then
       opts.Order=true;opts.OrderValue=self.Frame.LayoutOrder
       self.Native=self.Native:New(opts)
      else self.Native=native:create_dropdown(opts) end
      self.Frame=find(start,'Dropdown','TextButton');self.Button=self.Frame;self.OptionsFrame=self.Frame:FindFirstChild('Box',true).Options
      self.Label=self.Frame:FindFirstChild('CurrentOption',true)
      local unfold=self.Native.unfold_settings
      self.Native.unfold_settings=function(own,...)
       local result=unfold(own,...);panel:RefreshLayout();return result
      end
      if cfg.Scrollbar then
       local rows=0;local rowHeight=cfg.RowHeight or 16
       for _,button in ipairs(self.OptionsFrame:GetChildren()) do if button:IsA('TextButton') then
        rows+=1;button.Size=runtime.UDim2.new(button.Size.X.Scale,button.Size.X.Offset,0,rowHeight);button.LayoutOrder=rows
       end end
       self.Native._size=3+math.min(rows,cfg.MaxOptions or 8)*rowHeight
       self.OptionsFrame.Size=runtime.UDim2.fromOffset(207,self.Native._size)
       self.OptionsFrame.Active=true;self.OptionsFrame.ScrollingEnabled=true;self.OptionsFrame.ClipsDescendants=true
       self.OptionsFrame.ScrollingDirection=runtime.Enum.ScrollingDirection.Y
       self.OptionsFrame.AutomaticCanvasSize=runtime.Enum.AutomaticSize.Y
       self.OptionsFrame.CanvasSize=runtime.UDim2.fromOffset(0,rows*rowHeight+3)
       self.OptionsFrame.ScrollBarThickness=3;self.OptionsFrame.ScrollBarImageTransparency=.25
       self.OptionsFrame.ScrollBarImageColor3=runtime.Color3.fromRGB(184,190,198)
      end
     end
     construct(item,false)
     function item:Set(value)
      if cfg.Multi then
       local map,list=selected(value);self.Value=map;vendor._config._flags[self.Flag]=list
       if cfg.PreserveSelection then self._requestedSelection=map end
      self.Label.Text=#list>0 and caption(list) or emptyLabel
       self.Native:update(list[1] or placeholder)
       self._requestedSelection=nil
      else self.Value=value;self.Native:update(value~=nil and value or placeholder) end
     end
     function item:SetOptions(values)
      if cfg.StableOptions then
       local normalized=values or {};if #normalized==0 then normalized={cfg.EmptyText or placeholder}end
       local same=#opts.options==#normalized
       if same then for index,value in ipairs(normalized) do if opts.options[index]~=value or labels[value]~=display(value) then same=false;break end end end
       if same then return end
      end
      local opened=cfg.StableOptions and self.Native._state
      local scroll=cfg.StableOptions and self.OptionsFrame.CanvasPosition
      local value=self.Value;local suppress=self._suppress;self._suppress=true;opts=settings(values)
      if self.Native._state then self.Native:unfold_settings() end
      construct(self,true);self:Set(value)
      if opened then
       self.Native:unfold_settings()
       if scroll then self.OptionsFrame.CanvasPosition=runtime.Vector2.new(scroll.X,math.clamp(scroll.Y,0,math.max(0,self.OptionsFrame.CanvasSize.Y.Offset-self.Native._size))) end
      end
      self._suppress=suppress;panel:RefreshLayout()
     end
     item:Set(cfg.value);panel:RefreshLayout();item._suppress=false;return item
    end
    local function feature(kind,cfg,action)
     local item=control(kind,cfg)
     item.Frame=native:create_feature({title=cfg.name,flag=item.Flag,disablecheck=true,button_callback=function() if action then action(item) end end})
     item.Button=item.Frame:FindFirstChildWhichIsA('TextButton')
     local right=item.Frame:GetChildren()
     for _,child in ipairs(right) do if child.ClassName=='Frame' and child:FindFirstChildWhichIsA('TextLabel') then
      item.KeyLabel=child:FindFirstChildWhichIsA('TextLabel');item.KeyButton=item.KeyLabel:FindFirstChildWhichIsA('TextButton')
     end end
     if item.KeyLabel then bindStyle(item.KeyLabel,item.KeyLabel) end
     if panel.Tab.Name=='UI Settings' or panel.CleanActions then
      item.Button.BackgroundColor3=runtime.Color3.fromRGB(32,35,40)
      item.Button.TextColor3=runtime.Color3.fromRGB(235,238,242)
      item.Button.TextTransparency=0;item.Button.BorderSizePixel=0;item.Button.BackgroundTransparency=.1
      local corner=runtime.Instance.new('UICorner');owner.instances[#owner.instances+1]=corner
      corner.CornerRadius=runtime.UDim.new(0,4);corner.Parent=item.Button
      local outline=runtime.Instance.new('UIStroke');owner.instances[#owner.instances+1]=outline
      outline.Color=runtime.Color3.fromRGB(184,190,198);outline.Transparency=.65;outline.Thickness=1
      outline.ApplyStrokeMode=runtime.Enum.ApplyStrokeMode.Border;outline.Parent=item.Button
      if item.KeyLabel then
       item.KeyLabel.BackgroundColor3=runtime.Color3.fromRGB(32,35,40)
       local stroke=item.KeyLabel:FindFirstChildOfClass('UIStroke')
       if stroke then stroke.Color=runtime.Color3.fromRGB(184,190,198);stroke.Transparency=.55 end
      end
      local height=panel.CleanActions and 30 or 22
      local extra=height-item.Frame.Size.Y.Offset
      item.Frame.Size=runtime.UDim2.fromOffset(207,height);native._size+=extra
      item.Button.Size=runtime.UDim2.new(1,-28,1,0)
      local right=item.KeyLabel and item.KeyLabel.Parent
      if right then
       right.Size=runtime.UDim2.new(0,28,1,0)
       local list=right:FindFirstChildOfClass('UIListLayout')
       if list then list.VerticalAlignment=runtime.Enum.VerticalAlignment.Center end
      end
     end
     return item
    end
    function panel:CreateButton(cfg)
     local item=feature('Button',cfg,function() if type(cfg.callback)=='function' then runtime.task.spawn(cfg.callback) end end)
     -- Action buttons keep the native appearance; keyboard bindings belong to toggles.
     if item.KeyLabel then item.KeyLabel.Parent.Visible=false end
     if panel.Tab.Name=='UI Settings' or panel.CleanActions then item.Button.Size=runtime.UDim2.fromScale(1,1) end
     function item:SetText(text) self.Button.Text=tostring(text or '') end
     if panel.CleanActions then item:SetText(cfg.text or cfg.name);item.Button.TextXAlignment=runtime.Enum.TextXAlignment.Center end
     if item.KeyButton then for _,entry in ipairs(owner.callbacks[item.KeyButton.MouseButton1Click] or {}) do entry.connection:Disconnect() end end
     local press=vendor.NativeConnections['keybind_press_'..item.Flag]
     if press then press:Disconnect();vendor.NativeConnections['keybind_press_'..item.Flag]=nil end
     panel:RefreshLayout();item._suppress=false;return item
    end
    function panel:CreateKeybind(cfg)
     local item=feature('Keybind',cfg,function(item)
      if cfg.menuKey then item:BeginCapture() elseif type(cfg.callback)=='function' then runtime.task.spawn(cfg.callback,true) end
     end)
     function item:Set(value)
      value=keyName(value);if cfg.menuKey and value=='None' then value=window.MenuKey end
      local stored=value=='None' and 'Unknown' or value
      vendor._config._flags[self.Flag].BIND=stored;self.KeyLabel.Text=stored=='Unknown' and '...' or stored
      if panel.Tab.Name=='UI Settings' then
       local width=math.clamp(#self.KeyLabel.Text*6+8,22,88)
       self.KeyLabel.Size=runtime.UDim2.fromOffset(width,18)
       self.KeyLabel.Parent.Size=runtime.UDim2.new(0,width+8,1,0)
       self.Button.Size=runtime.UDim2.new(1,-width-8,1,0)
      end
      self.Value=value;if cfg.menuKey then window:SetMenuKey(value) end
      if not self._suppress and type(cfg.onChange)=='function' then cfg.onChange(value) end
     end
     function item:BeginCapture()
      if window._capturing then window._capturing:CancelCapture() end
      window._capturing=self
      local capture=owner.keyCaptures and owner.keyCaptures[self.Flag]
      if capture then capture() end
     end
     function item:CancelCapture()
      local connection=vendor.NativeConnections['keybind_input_'..self.Flag]
      if connection then connection:Disconnect();vendor.NativeConnections['keybind_input_'..self.Flag]=nil end
      if window._capturing==self then window._capturing=nil end
      self.KeyLabel.Text=self.Value=='None' and '...' or self.Value
     end
     item:Set(cfg.value);item._suppress=false;window._keyControls[#window._keyControls+1]=item
     window:_connect(item.KeyButton.MouseButton1Click,function() window._capturing=item end)
     if cfg.menuKey then
      window.MenuKeyControl=item
      local press=vendor.NativeConnections['keybind_press_'..item.Flag]
      if press then press:Disconnect();vendor.NativeConnections['keybind_press_'..item.Flag]=nil end
     end
     return item
    end
    function panel:CreateText(cfg)
     local item=control('Text',cfg);local start=#owner.instances
     local compact=cfg.compact==true or panel.Tab.Name=='UI Settings' or panel.GroupName=='Lag Switch'
     local initial=compact and 20 or 50
     item.Native=native:create_text({text=tostring(cfg.name or ''),CustomYSize=initial,customScale=initial})
     item.Frame=find(start,'Text','Frame');item.Label=item.Frame:FindFirstChildWhichIsA('TextLabel')
     item.Height=initial
     local function fit()
      if not compact then return end
      local lines=0
      for line in (tostring(item.Value or '')..'\n'):gmatch('(.-)\n') do lines+=math.max(1,math.ceil(#line/34)) end
      local bounds=item.Label.TextBounds
      local height=math.max(20,lines*14+6,bounds and bounds.Y+6 or 0)
      native._size+=height-item.Height;item.Height=height
      item.Frame.AutomaticSize=runtime.Enum.AutomaticSize.None;item.Frame.BackgroundTransparency=1
      item.Frame.Size=runtime.UDim2.fromOffset(207,height)
      item.Label.AutomaticSize=runtime.Enum.AutomaticSize.None
      item.Label.Position=runtime.UDim2.fromOffset(5,3);item.Label.Size=runtime.UDim2.new(1,-10,0,height-6)
      panel:RefreshLayout()
     end
     function item:Set(value) self.Value=tostring(value or '');self.Native:Set({text=self.Value});fit() end
     if compact then window:_connect(item.Label:GetPropertyChangedSignal('TextBounds'),fit) end
     item:Set(cfg.name);panel:RefreshLayout();item._suppress=false;return item
    end
    function panel:CreateColorPicker(cfg)
     local item=control('ColorPicker',cfg);local channels={};local hex;local painting=false
     local function update(color)
      if runtime.typeof(color)~='Color3' then return end
      item.Value=color;painting=true
      for index,channel in ipairs(channels) do channel:Set(math.round(({color.R,color.G,color.B})[index]*255)) end
      if hex then hex:Set(string.format('#%02X%02X%02X',math.round(color.R*255),math.round(color.G*255),math.round(color.B*255))) end
      painting=false;emit(item,color)
     end
     for index,name in {'R','G','B'} do channels[index]=self:CreateSlider({name=cfg.name..' '..name,range={0,255},increment=1,value=255,callback=function(value)
      if painting or item._suppress then return end
      local color=item.Value;local values={color.R,color.G,color.B};values[index]=value/255;update(runtime.Color3.new(values[1],values[2],values[3]))
     end}) end
     hex=self:CreateInput({name=cfg.name..' HEX',value='',callback=function(value)
      if painting then return end
      local text=tostring(value):gsub('^#','');if #text==6 and text:match('^%x+$') then update(runtime.Color3.fromRGB(tonumber(text:sub(1,2),16),tonumber(text:sub(3,4),16),tonumber(text:sub(5,6),16))) end
     end})
     item.Channels=channels;item.Hex=hex.Input;item.Frame=hex.Frame
     function item:Set(value) update(value) end
     item:Set(cfg.color);panel:RefreshLayout();item._suppress=false;return item
    end
    return panel
   end
   function tab:CreatePanel(cfg)
    local group={Name=cfg.name,Side=cfg.side=='Right' and 'Right' or 'Left',Tab=self,Cards={},CardsById={},Controls={}}
    self.Groups[#self.Groups+1]=group
    for _,method in ipairs({'CreateToggle','CreateSlider','CreateInput','CreateDropdown','CreateButton','CreateKeybind','CreateText','CreateColorPicker'}) do
     group[method]=function(self,options)
      local route=layoutRules.owner(self,method,options)
      local card=self.CardsById[route.id]
      if not card then
       card=self.Tab:_CreateCard({name=route.name,side=self.Side,group=self})
       card.FeatureId=not route.utility and route.id or nil;card.Utility=route.utility==true;card.EditableWhenOff=route.editableWhenOff==true
       card.CompactHeader=route.compactHeader==true;card.CleanActions=route.cleanActions==true
       card.BindingKey=self.Tab.Name..'/'..self.Name..'/'..route.name
       self.CardsById[route.id]=card;self.Cards[#self.Cards+1]=card
       if card.Utility then
        card.Header.Toggle.Visible=false;card.Header.Keybind.Visible=false;card:CompactUtilityHeader()
        local click=vendor.NativeConnections[card.Flag..'_header_click'];if click then click:Disconnect() end
        local connection=vendor.NativeConnections[card.Flag..'_input_began']
        if connection then connection:Disconnect();vendor.NativeConnections[card.Flag..'_input_began']=nil end
        card.Native:change_state(true)
       end
      end
      local item
      local binding=method=='CreateKeybind' and layoutRules.Keybinds[options.id]
      if binding then
       assert(card.Primary,'Feature toggle must precede its keyboard binding: '..tostring(options.id))
       local toggle=card.Primary
       item={Kind='Keybind',Id=options.id,Name=options.name,Config=options,Panel=card,Card=card,Group=self,
        Frame=card.Frame,Button=toggle.KeyButton,KeyButton=toggle.KeyButton,KeyLabel=toggle.KeyLabel,ToggleId=binding.id,_suppress=true}
       toggle.BindingControl=item
       function item:Set(value) toggle:SetBinding(value,self._suppress) end
       function item:BeginCapture() toggle:BeginCapture() end
       function item:CancelCapture() toggle:CancelCapture() end
       item:Set(options.value);item._suppress=false
       if binding.action then
        item.Action=card:CreateButton({name=binding.action,callback=options.callback})
        item.Action.Card=card;item.Action.Group=self
       end
      else
       if method=='CreateToggle' then
        options=table.clone(options);options.derived=card.FeatureId~=(options.id or options.name)
       end
       item=card[method](card,options)
      end
      item.Card=card;item.Group=self
      self.Controls[#self.Controls+1]=item;window.LogicalControls[#window.LogicalControls+1]=item
      if item.IsHeader and not self.FirstToggleCard then self.FirstToggleCard=card end
      card:RefreshLayout();return item
     end
    end
    return group
   end
   return tab
  end
  -- Keep the native switch/checkbox controls and give every binding one guarded on/off handler.
  function window:_bindToggle(item)
   local panel=item.Panel
   item.BindingFlag=item.IsHeader and panel.Flag or item.Flag
   item.BindingKey=panel.Tab.Name..'/'..panel.GroupName..'/'..item.Name
   item.KeyFrame=item.IsHeader and panel.Header.Keybind or item.Frame.KeybindBox
   item.KeyLabel=item.IsHeader and item.KeyFrame.TextLabel or item.KeyFrame.KeybindLabel
   item.BindingValue='None'
   self._toggleBindings[#self._toggleBindings+1]=item
   for _,suffix in ipairs({'_input_began','_keybind','_keypress'}) do
    local connection=vendor.NativeConnections[item.BindingFlag..suffix]
    if connection then connection:Disconnect();vendor.NativeConnections[item.BindingFlag..suffix]=nil end
   end
   function item:SetBinding(value,silent)
    value=keyName(value);local changed=value~=self.BindingValue
    self.BindingValue=value;vendor._config._keybinds[self.BindingFlag]=value~='None' and 'Enum.KeyCode.'..value or nil
    self.KeyLabel.Text=value=='None' and (self.IsHeader and 'None' or '...') or value
    if self.IsHeader then panel.Native:scale_keybind(value=='None') end
    local alias=self.BindingControl
    if alias then
     alias.Value=value
     if not alias._suppress and type(alias.Config.onChange)=='function' then alias.Config.onChange(value) end
    end
    if changed and not silent and owner.onSave then owner.onSave() end
   end
   function item:CancelCapture()
    if window._capturing~=self then return end
    if window._captureConnection then window._captureConnection:Disconnect();window._captureConnection=nil end
    window._capturing=nil
    self.KeyLabel.Text=self.BindingValue=='None' and (self.IsHeader and 'None' or '...') or self.BindingValue
   end
   function item:BeginCapture()
    if window._capturing then window._capturing:CancelCapture() end
    local ok,focused=pcall(function() return input:GetFocusedTextBox() end)
    if ok and focused then focused:ReleaseFocus() end
    window._capturing=self;self.KeyLabel.Text='...'
    window._captureConnection=window:_connect(input.InputBegan,function(event,processed)
     if processed or event.UserInputType~=runtime.Enum.UserInputType.Keyboard or event.KeyCode==runtime.Enum.KeyCode.Unknown then return end
     if event.KeyCode~=runtime.Enum.KeyCode.Escape then self:SetBinding(event.KeyCode==runtime.Enum.KeyCode.Backspace and 'None' or event.KeyCode) end
     self:CancelCapture()
    end)
   end
   local button=runtime.Instance.new('TextButton');owner.instances[#owner.instances+1]=button
   button.Name='CaptureToggleKey';button.Size=runtime.UDim2.fromScale(1,1);button.BackgroundTransparency=1
   button.Text='';button.AutoButtonColor=false;button.Parent=item.KeyFrame;item.KeyButton=button
   window:_connect(button.MouseButton1Click,function() item:BeginCapture() end)
   window:_connect(item.Button.InputBegan,function(event)
    if event.UserInputType==runtime.Enum.UserInputType.MouseButton3 then item:BeginCapture() end
   end)
   -- The original header/checkbox already owns its left click. A real button over the
   -- indicator handles mouse/touch activation without adding a second header handler.
   local switch=runtime.Instance.new('TextButton');owner.instances[#owner.instances+1]=switch
   switch.Name='ToggleButton';switch.Size=runtime.UDim2.fromScale(1,1);switch.BackgroundTransparency=1
   switch.Text='';switch.AutoButtonColor=false;switch.Parent=item.IsHeader and panel.Header.Toggle or item.Frame.Box
   item.SwitchButton=switch
   window:_connect(switch.Activated,function()
    if window._capturing then window._capturing:CancelCapture() end
    item:Set(not item.Value)
   end)
   window:_connect(input.InputBegan,function(event,processed)
    if processed or event.UserInputType~=runtime.Enum.UserInputType.Keyboard or not adapted.MenuInputAllowed() then return end
    if event.KeyCode.Name==window.MenuKey then return end
    if item.BindingValue~='None' and event.KeyCode.Name==item.BindingValue then item:Set(not item.Value) end
   end)
   item:SetBinding('None',true)
  end
  owner.onSave=function()
   for _,item in ipairs(window._keyControls) do
    local state=vendor._config._flags[item.Flag]
    local value=state and keyName(state.BIND) or 'None'
    if value~=item.Value then item:Set(value) end
    if window._capturing==item then item:CancelCapture() end
   end
   if window.BindingOption and not window._applyingBindings then
    local values={}
    for _,item in ipairs(window._toggleBindings) do
     if item.BindingValue~='None' then values[item.BindingKey]='Enum.KeyCode.'..item.BindingValue end
    end
    local option=window.BindingOption;local changed=false
    for key,value in pairs(values) do if option.Value[key]~=value then changed=true end end
    for key,value in pairs(option.Value) do if values[key]~=value then changed=true end end
    if changed then option.Value=values;for _,callback in ipairs(option._listeners) do runtime.task.spawn(callback,values) end end
   end
  end
  function window:GetFeatureBindings()
   local result={}
   for _,item in ipairs(self._toggleBindings) do result[#result+1]={name=item.Name,key=item.BindingValue,enabled=item.Value==true} end
   return result
  end
  function window:ClearFeatureBindings()
   if self._capturing then self._capturing:CancelCapture() end
   self._applyingBindings=true
   for _,item in ipairs(self._toggleBindings) do item:SetBinding('None',true) end
   self._applyingBindings=false;owner.onSave()
  end
  function window:BindContext(context,ui)
   local option={Id='WindsCardKeybinds',Value={},restoreOrder=100,_listeners={}}
   function option:OnChanged(callback) self._listeners[#self._listeners+1]=callback;return self end
   function option:GetValue() return self.Value end
   function option:SetValue(value,silent)
    if type(value)~='table' then value={} end
    self.Value={};window._applyingBindings=true
    for _,item in ipairs(window._toggleBindings) do
     local panel=item.Panel;local saved=value[item.BindingKey]
     if not saved and item.IsHeader and panel.Group.FirstToggleCard==panel then
      saved=value[panel.Tab.Name..'/'..panel.GroupName] or value[panel.Tab.Name..'/'..panel.Name]
     end
     if saved==nil and item.BindingControl then saved=item.BindingControl.Value end
     item:SetBinding(saved,true)
     if item.BindingValue~='None' then self.Value[item.BindingKey]='Enum.KeyCode.'..item.BindingValue end
    end
    window._applyingBindings=false
    if not silent then for _,callback in ipairs(self._listeners) do runtime.task.spawn(callback,self.Value) end end
   end
   self.BindingOption=option;(ui or context.ui).options.WindsCardKeybinds=option
  end
  function window:Finalize()
   for _,tab in ipairs(self.TabList) do for _,panel in ipairs(tab.Panels) do panel:RefreshLayout() end end
  end
  local search=window.Root.Handler.SearchContainer:FindFirstChildWhichIsA('TextBox')
  window:_connect(search:GetPropertyChangedSignal('Text'),function()
   local query=string.lower(tostring(search.Text or ''))
   if query=='' then
    if window._searchOrigin then window:SelectTab(window._searchOrigin);window._searchOrigin=nil end
    return
   end
   if not window._searchOrigin then window._searchOrigin=window.SelectedTab end
   local first,current
   for _,tab in ipairs(window.TabList) do for _,panel in ipairs(tab.Panels) do
    if string.find(panel.SearchEntry.title,query,1,true) then
     first=first or tab;if tab==window.SelectedTab then current=tab end
    end
   end end
   if not current and first then window:SelectTab(first) end
  end)
  view:load()
  window:_applyVisibility(true)
  window:_connect(window.Root.UIScale:GetPropertyChangedSignal('Scale'),function()
   if not paintingScale and window.ScaleMultiplier~=1 then window:SetScaleMultiplier(window.ScaleMultiplier) end
  end)
  return window
 end
 return library
end

end

-- Module: ui/winds_original_vendor
modules["ui/winds_original_vendor"]=function(__bundleRequire)
-- Native Winds UI; component declarations and callback bodies retained.
local createPerformance=__bundleRequire("core/performance")
local createPointerDrag=__bundleRequire("ui/pointer_drag")
return function(runtime)
 local game=runtime.game;local workspace=runtime.workspace or game:GetService('Workspace')
 local Enum,Font,TweenInfo=runtime.Enum,runtime.Font,runtime.TweenInfo
 local Color3,ColorSequence,ColorSequenceKeypoint=runtime.Color3,runtime.ColorSequence,runtime.ColorSequenceKeypoint
 local NumberSequence,NumberSequenceKeypoint=runtime.NumberSequence,runtime.NumberSequenceKeypoint
 local UDim,UDim2,Vector2,Vector3,CFrame=runtime.UDim,runtime.UDim2,runtime.Vector2,runtime.Vector3,runtime.CFrame
 local os,typeof,UserSettings,warn=runtime.os,runtime.typeof,runtime.UserSettings,runtime.warn
 local performance=createPerformance(runtime)
 local private={};local function getgenv() return private end
 local LPH_NO_VIRTUALIZE,convertStringToTable,convertTableToString,optionSkibidi
 local function cloneref(value)
  if type(runtime.cloneref)=='function' then local ok,result=pcall(runtime.cloneref,value);if ok then return result end end
  return value
 end
 local memory,folders={},{}
 local function isfolder(path) return folders[path]==true end
 local function makefolder(path) folders[path]=true end
 local function isfile(path) return memory[path]~=nil end
 local function readfile(path) return memory[path] end
 local owner={connections={},callbacks={},instances={},threads={},tweens={},dead=false}
 local saving
 local function writefile(path,value)
  memory[path]=value
  if not saving and owner.onSave then saving=true;local ok,err=pcall(owner.onSave);saving=false;if not ok then warn(err) end end
 end
 local function ownedConnect(signal,callback)
  local connection=signal:Connect(function(...) if not owner.dead then return callback(...) end end)
  owner.connections[#owner.connections+1]=connection
  local handlers=owner.callbacks[signal] or {};owner.callbacks[signal]=handlers;handlers[#handlers+1]={callback=callback,connection=connection}
  return connection
 end
 local function ownedOnce(signal,callback)
  local connection;connection=ownedConnect(signal,function(...) connection:Disconnect();return callback(...) end);return connection
 end
 local Instance={new=function(class,parent)
  local instance=runtime.Instance.new(class,parent);owner.instances[#owner.instances+1]=instance;return instance
 end}
 local task={wait=runtime.task.wait}
 for _,kind in {'spawn','defer','delay'} do task[kind]=function(...)
  local args=table.pack(...);local index=kind=='delay' and 2 or 1;local callback=args[index]
  args[index]=function(...) if not owner.dead then return callback(...) end end
  local thread=runtime.task[kind](table.unpack(args,1,args.n));owner.threads[#owner.threads+1]=thread;return thread
 end end
 local effects={}
 for _,effect in ipairs(game:GetService('Lighting'):GetChildren()) do
  if effect:IsA('DepthOfFieldEffect') then effects[effect]=effect.Enabled end
 end

if not LPH_NO_VIRTUALIZE then
	getgenv().LPH_NO_VIRTUALIZE = function(f) return f end
end

local GG = {
	Language = {
		CheckboxEnabled = "Enabled",
		CheckboxDisabled = "Disabled",
		SliderValue = "Value",
		DropdownSelect = "Select",
		DropdownNone = "None",
		DropdownSelected = "Selected",
		ButtonClick = "Click",
		TextboxEnter = "Enter",
		ModuleEnabled = "Enabled",
		ModuleDisabled = "Disabled",
		TabGeneral = "General",
		TabSettings = "Settings",
		Loading = "Loading...",
		Error = "Error",
		Success = "Success"
	}
}

local SelectedLanguage = GG.Language

function convertStringToTable(inputString)
	local result = {}
	for value in string.gmatch(inputString, "([^,]+)") do
		local trimmedValue = value:match("^%s*(.-)%s*$")
		table.insert(result, trimmedValue)
	end

	return result
end

function convertTableToString(inputTable)
	return table.concat(inputTable, ", ")
end

if not isfolder then
	function isfolder() return false end
end

if not makefolder then
	function makefolder() end
end

if not writefile then
	function writefile() end
end

if not readfile then
	function readfile() return nil end
end

local UserInputService = cloneref(game:GetService('UserInputService'))
local ContentProvider = cloneref(game:GetService('ContentProvider'))
local TweenService = runtime.UiTweenService or cloneref(game:GetService('TweenService'))
local HttpService = cloneref(game:GetService('HttpService'))
local TextService = cloneref(game:GetService('TextService'))
local RunService = cloneref(game:GetService('RunService'))
local Lighting = cloneref(game:GetService('Lighting'))
local Players = cloneref(game:GetService('Players'))
local LocalPlayer = Players.LocalPlayer
local CoreGui = cloneref(game:GetService('CoreGui'))
local Debris = cloneref(game:GetService('Debris'))
local pointer=createPointerDrag(runtime,function()
 return not owner.dead and (not owner.gui or owner.gui.Parent~=nil and owner.gui.Enabled~=false)
end)

local mouse = Players.LocalPlayer:GetMouse()
local old_winds = CoreGui:FindFirstChild('SterlingRemix_Winds')

if old_winds then
	Debris:AddItem(old_winds, 0)
end

if not isfolder("winds") then
	makefolder("winds")
end

local Connections = setmetatable({
	disconnect = function(self, connection)
		if not self[connection] then
			return
		end

		self[connection]:Disconnect()
		self[connection] = nil
	end,
	disconnect_all = function(self)
		for _, value in self do
			if typeof(value) == 'function' then
				continue
			end

			value:Disconnect()
		end
	end
}, Connections)

local Util = setmetatable({
	map = function(self: any, value: number, in_minimum: number, in_maximum: number, out_minimum: number, out_maximum: number)
		return (value - in_minimum) * (out_maximum - out_minimum) / (in_maximum - in_minimum) + out_minimum
	end,
	viewport_point_to_world = function(self: any, location: any, distance: number)
		local unit_ray = workspace.CurrentCamera:ScreenPointToRay(location.X, location.Y)

		return unit_ray.Origin + unit_ray.Direction * distance
	end,
	get_offset = function(self: any)
		local viewport_size_Y = workspace.CurrentCamera.ViewportSize.Y

		return self:map(viewport_size_Y, 0, 2560, 8, 56)
	end
}, Util)

local AcrylicBlur = {}
AcrylicBlur.__index = AcrylicBlur

function AcrylicBlur.new(object: GuiObject)
	local self = setmetatable({
		_object = object,
		_folder = nil,
		_frame = nil,
		_root = nil
	}, AcrylicBlur)

	self:setup()

	return self
end

function AcrylicBlur:create_folder()
	local old_folder = workspace.CurrentCamera:FindFirstChild('AcrylicBlur')

	if old_folder then
		Debris:AddItem(old_folder, 0)
	end

	local folder = Instance.new('Folder')
	folder.Name = 'AcrylicBlur'
	folder.Parent = workspace.CurrentCamera

	self._folder = folder
end

function AcrylicBlur:create_depth_of_fields()
	local depth_of_fields = Lighting:FindFirstChild('AcrylicBlur') or Instance.new('DepthOfFieldEffect')
	depth_of_fields.FarIntensity = 0
	depth_of_fields.FocusDistance = 0.05
	depth_of_fields.InFocusRadius = 0.1
	depth_of_fields.NearIntensity = 1
	depth_of_fields.Name = 'AcrylicBlur'
	depth_of_fields.Parent = Lighting
    self._effect=depth_of_fields

	for _, object in Lighting:GetChildren() do
		if not object:IsA('DepthOfFieldEffect') then
			continue
		end

		if object == depth_of_fields then
			continue
		end

		Connections[object] = ownedConnect(object:GetPropertyChangedSignal('FarIntensity'),function()
			object.FarIntensity = 0
		end)

		object.FarIntensity = 0
	end
end

function AcrylicBlur:create_frame()
	local frame = Instance.new('Frame')
	frame.Size = UDim2.new(1, 0, 1, 0)
	frame.Position = UDim2.new(0.5, 0, 0.5, 0)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Parent = self._object

	self._frame = frame
end

function AcrylicBlur:create_root()
	local part = Instance.new('Part')
	part.Name = 'Root'
	part.Color = Color3.new(0, 0, 0)
	part.Material = Enum.Material.Glass
	part.Size = Vector3.new(1, 1, 0)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Locked = true
	part.CastShadow = false
	part.Transparency = 0.98
	part.Parent = self._folder

	local specialMesh = Instance.new('SpecialMesh')
	specialMesh.MeshType = Enum.MeshType.Brick
	specialMesh.Offset = Vector3.new(0, 0, -0.000001)
	specialMesh.Parent = part

	self._root = part
end

function AcrylicBlur:setup()
	self:create_depth_of_fields()
	self:create_folder()
	self:create_root()

	self:create_frame()
	self:render(0.001)

	self:check_quality_level()
end

function AcrylicBlur:render(distance: number)
	local positions = {
		top_left = Vector2.new(),
		top_right = Vector2.new(),
		bottom_right = Vector2.new(),
	}

	local function update_positions(size: any, position: any)
		positions.top_left = position
		positions.top_right = position + Vector2.new(size.X, 0)
		positions.bottom_right = position + size
	end

	local function update()
		if self._shown==false or self._quality_visible==false then return end
		local top_left = positions.top_left
		local top_right = positions.top_right
		local bottom_right = positions.bottom_right

		local top_left3D = Util:viewport_point_to_world(top_left, distance)
		local top_right3D = Util:viewport_point_to_world(top_right, distance)
		local bottom_right3D = Util:viewport_point_to_world(bottom_right, distance)

		local width = (top_right3D - top_left3D).Magnitude
		local height = (top_right3D - bottom_right3D).Magnitude

		if not self._root then
			return
		end

		self._root.CFrame = CFrame.fromMatrix((top_left3D + bottom_right3D) / 2, workspace.CurrentCamera.CFrame.XVector, workspace.CurrentCamera.CFrame.YVector, workspace.CurrentCamera.CFrame.ZVector)
		self._root.Mesh.Scale = Vector3.new(width, height, 0)
	end

	local function on_change()
		local offset = Util:get_offset()
		local size = self._frame.AbsoluteSize - Vector2.new(offset, offset)
		local position = self._frame.AbsolutePosition + Vector2.new(offset / 2, offset / 2)

		update_positions(size, position)
		task.spawn(update)
	end

	Connections['cframe_update'] = ownedConnect(workspace.CurrentCamera:GetPropertyChangedSignal('CFrame'),update)
	Connections['viewport_size_update'] = ownedConnect(workspace.CurrentCamera:GetPropertyChangedSignal('ViewportSize'),update)
	Connections['field_of_view_update'] = ownedConnect(workspace.CurrentCamera:GetPropertyChangedSignal('FieldOfView'),update)

	Connections['frame_absolute_position'] = ownedConnect(self._frame:GetPropertyChangedSignal('AbsolutePosition'),on_change)
	Connections['frame_absolute_size'] = ownedConnect(self._frame:GetPropertyChangedSignal('AbsoluteSize'),on_change)

	self._update=on_change
	task.spawn(update)
end

function AcrylicBlur:check_quality_level()
	local game_settings = UserSettings().GameSettings
	local quality_level = game_settings.SavedQualityLevel.Value

	if quality_level < 8 then
		self:change_visiblity(false)
	end

	Connections['quality_level'] = ownedConnect(game_settings:GetPropertyChangedSignal('SavedQualityLevel'),function()
		local game_settings = UserSettings().GameSettings
		local quality_level = game_settings.SavedQualityLevel.Value

		self:change_visiblity(quality_level >= 8)
	end)
end

function AcrylicBlur:change_visiblity(state: boolean)
	self._quality_visible=state
    local visible=self._shown~=false and state
    self._root.Transparency=visible and .98 or 1
    if self._effect then self._effect.Enabled=visible end
    if visible and self._update then self._update() end
end

local Config = setmetatable({
	save = function(self: any, file_name: any, config: any)
		local success_save, result = pcall(function()
			local flags = HttpService:JSONEncode(config)
			writefile('winds/'..file_name..'.json', flags)
		end)

		if not success_save then
			warn('failed to save config', result)
		end
	end,
	load = function(self: any, file_name: any, config: any)
		local success_load, result = pcall(function()
			if not isfile('winds/'..file_name..'.json') then
				self:save(file_name, config)

				return
			end

			local flags = readfile('winds/'..file_name..'.json')

			if not flags then
				self:save(file_name, config)

				return
			end

			return HttpService:JSONDecode(flags)
		end)

		if not success_load then
			warn('failed to load config', result)
		end

		if not result then
			result = {
				_flags = {},
				_keybinds = {},
				_library = {}
			}
		end

		return result
	end
}, Config)

local Library = {
	_config = Config:load(game.GameId),

	_choosing_keybind = false,
	_device = nil,

	_ui_open = true,
	_ui_scale = 1,
	_ui_loaded = false,
	_ui = nil,

	_dragging = false,
	_drag_start = nil,
	_container_position = nil
}
Library.__index = Library

function Library.new()
	local self = setmetatable({
		_loaded = false,
		_tab = 0,
	}, Library)

	self:create_ui()

	return self
end

Library._all_modules = {}

local NotifyGui = Instance.new("ScreenGui")
NotifyGui.Name = "WindsNotifications"
NotifyGui.ResetOnSpawn = false
NotifyGui.IgnoreGuiInset = true
NotifyGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
NotifyGui.Parent = CoreGui

local NotificationContainer = Instance.new("Frame")
NotificationContainer.Name = "AppleNotifications"
NotificationContainer.Size = UDim2.new(0, 340, 1, -40)
NotificationContainer.Position = UDim2.new(0, 20, 1, -20)
NotificationContainer.AnchorPoint = Vector2.new(0, 1)
NotificationContainer.BackgroundTransparency = 1
NotificationContainer.ClipsDescendants = false
NotificationContainer.Parent = NotifyGui

local UIListLayout = Instance.new("UIListLayout")
UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
UIListLayout.Padding = UDim.new(0, 12)
UIListLayout.Parent = NotificationContainer

local BG_CARD   = Color3.fromRGB(20,21,23)
local STROKE    = Color3.fromRGB(58,62,68)
local TEXT_MAIN = Color3.fromRGB(235,238,242)
local TEXT_SUB  = Color3.fromRGB(158,164,172)
local ACCENT_PRIMARY = Color3.fromRGB(184,190,198)
local ACCENT_GLOW = Color3.fromRGB(219,224,230)

function Library.SendNotification(settings)
	local Notification = Instance.new("Frame")
	Notification.Size = UDim2.new(0, 240, 0, 48)
	Notification.BackgroundTransparency = 1
	Notification.Parent = NotificationContainer

	local Card = Instance.new("Frame")
	Card.Size = UDim2.new(1, 0, 1, 0)
	Card.BackgroundColor3 = BG_CARD
	Card.BackgroundTransparency = 0.1
	Card.BorderSizePixel = 0
	Card.Parent = Notification

	local Corner = Instance.new("UICorner")
	Corner.CornerRadius = UDim.new(0, 14)
	Corner.Parent = Card

	local Stroke = Instance.new("UIStroke")
	Stroke.Color = STROKE
	Stroke.Transparency = 0.7
	Stroke.Thickness = 1
	Stroke.Parent = Card

	local Icon = Instance.new("ImageLabel")
	Icon.BackgroundTransparency = 1
	Icon.Size = UDim2.new(0, 16, 0, 16)
	Icon.Position = UDim2.new(0, 14, 0.5, 0)
	Icon.AnchorPoint = Vector2.new(0, 0.5)
	Icon.Image = settings.icon or ""
	Icon.ImageColor3 = settings.iconColor or Color3.fromRGB(200, 200, 200)
	Icon.Parent = Card

	local Title = Instance.new("TextLabel")
	Title.Text = settings.title or "notification"
	Title.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		Enum.FontWeight.Medium
	)
	Title.TextSize = 13
	Title.TextColor3 = TEXT_MAIN
	Title.BackgroundTransparency = 1
	Title.Position = UDim2.new(0, 44, 0, 8)
	Title.Size = UDim2.new(1, -56, 0, 16)
	Title.TextXAlignment = Enum.TextXAlignment.Left
	Title.TextTruncate = Enum.TextTruncate.AtEnd
	Title.Parent = Card

	local Body = Instance.new("TextLabel")
	Body.Text = settings.text or ""
	Body.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		Enum.FontWeight.Regular
	)
	Body.TextSize = 11
	Body.TextColor3 = TEXT_SUB
	Body.BackgroundTransparency = 1
	Body.Position = UDim2.new(0, 44, 0, 24)
	Body.Size = UDim2.new(1, -56, 0, 16)
	Body.TextWrapped = false
	Body.TextTruncate = Enum.TextTruncate.AtEnd
	Body.TextXAlignment = Enum.TextXAlignment.Left
	Body.Parent = Card

	Card.Position = UDim2.new(-1, 0, 0, 0)
	TweenService:Create(
		Card,
		TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0, 0, 0, 0) }
	):Play()

	task.delay(settings.duration or 3, function()
		TweenService:Create(
			Card,
			TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.In),
			{ Position = UDim2.new(-1, 0, 0, 0), BackgroundTransparency = 1 }
		):Play()

		task.delay(0.35, function()
			Notification:Destroy()
		end)
	end)
end

function Library:get_screen_scale()
	local viewport_size_x = workspace.CurrentCamera.ViewportSize.X

	self._ui_scale = viewport_size_x / 1400
end

function Library:get_device()
	local device = 'Unknown'

	if not UserInputService.TouchEnabled and UserInputService.KeyboardEnabled and UserInputService.MouseEnabled then
		device = 'PC'
	elseif UserInputService.TouchEnabled then
		device = 'Mobile'
	elseif UserInputService.GamepadEnabled then
		device = 'Console'
	end

	self._device = device
end

function Library:removed(action: any)
	ownedOnce(self._ui.AncestryChanged,action)
end

function Library:flag_type(flag: any, flag_type: any)
	if not Library._config._flags[flag] then
		return
	end

	return typeof(Library._config._flags[flag]) == flag_type
end

function Library:remove_table_value(__table: any, table_value: string)
	for index, value in __table do
		if value ~= table_value then
			continue
		end

		table.remove(__table, index)
	end
end

function Library:create_ui()
	local old_Winds = CoreGui:FindFirstChild('Winds')

	if old_Winds then
		Debris:AddItem(old_Winds, 0)
	end

	local Winds = Instance.new('ScreenGui')
	Winds.ResetOnSpawn = false
	Winds.Name = 'SterlingRemix_Winds'
	Winds.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Winds.Parent = CoreGui

	local Container = Instance.new('Frame')
	Container.ClipsDescendants = true
	Container.BorderColor3 = Color3.fromRGB(0, 0, 0)
	Container.AnchorPoint = Vector2.new(0.5, 0.5)
	Container.Name = 'Container'
	Container.BackgroundColor3 = Color3.fromRGB(13,14,16)
	Container.Position = UDim2.new(0.5, 0, 0.5, 0)
	Container.Size = UDim2.new(0, 0, 0, 0)
	Container.Active = true
	Container.BorderSizePixel = 0
	Container.Parent = Winds

	local UICorner = Instance.new('UICorner')
	UICorner.CornerRadius = UDim.new(0, 16)
	UICorner.Parent = Container

	local Handler = Instance.new('Frame')
	Handler.BackgroundTransparency = 1
	Handler.Name = 'Handler'
	Handler.BorderColor3 = Color3.fromRGB(0, 0, 0)
	Handler.Size = UDim2.new(0, 698, 0, 479)
	Handler.BorderSizePixel = 0
	Handler.BackgroundColor3 = Color3.fromRGB(235,238,242)
	Handler.Parent = Container

	local SearchContainer = Instance.new("Frame")
	SearchContainer.Name = "SearchContainer"
	SearchContainer.Size = UDim2.new(0, 240, 0, 34)
	SearchContainer.Position = UDim2.new(0, 165, 0, 12)
	SearchContainer.AnchorPoint = Vector2.new(0, 0)
	SearchContainer.BackgroundColor3 = Color3.fromRGB(25,27,30)
	SearchContainer.BackgroundTransparency = 0.1
	SearchContainer.BorderSizePixel = 0
	SearchContainer.Parent = Handler

	local SearchCorner = Instance.new("UICorner")
	SearchCorner.CornerRadius = UDim.new(1, 0)
	SearchCorner.Parent = SearchContainer

	local SearchStroke = Instance.new("UIStroke")
	SearchStroke.Color = Color3.fromRGB(49,53,59)
	SearchStroke.Transparency = 0.5
	SearchStroke.Parent = SearchContainer

	local SearchIcon = Instance.new("ImageButton")
	SearchIcon.Size = UDim2.new(0, 18, 0, 18)
	SearchIcon.Position = UDim2.new(0, 8, 0.5, 0)
	SearchIcon.AnchorPoint = Vector2.new(0, 0.5)
	SearchIcon.ImageColor3 = Color3.fromRGB(184,190,198)
	SearchIcon.BackgroundTransparency = 1
	SearchIcon.Image = "rbxassetid://117707949657765"
	SearchIcon.Parent = SearchContainer

	local SearchBox = Instance.new("TextBox")
	SearchBox.Size = UDim2.new(1, -44, 1, 0)
	SearchBox.Position = UDim2.new(0, 40, 0, 0)
	SearchBox.TextXAlignment = Enum.TextXAlignment.Left
	SearchBox.TextYAlignment = Enum.TextYAlignment.Center
	SearchBox.BackgroundTransparency = 1
	SearchBox.TextTransparency = 0
	SearchBox.PlaceholderText = "Search Functions.."
	SearchBox.PlaceholderColor3 = Color3.fromRGB(140,140,140)
	SearchBox.TextColor3 = Color3.fromRGB(235,238,242)
	SearchBox.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		Enum.FontWeight.Regular
	)
	SearchBox.TextSize = 12
	SearchBox.ClearTextOnFocus = false
	SearchBox.Text = ""
	SearchBox.Parent = SearchContainer

	local SearchPadding = Instance.new("UIPadding")
	SearchPadding.PaddingLeft = UDim.new(0, 2)
	SearchPadding.Parent = SearchBox

	local function FilterModules(text)
		text = string.lower(text)

		for _, data in ipairs(Library._all_modules) do
			if text == "" or string.find(data.title, text, 1, true) then
				data.frame.Visible = true
			else
				data.frame.Visible = false
			end
		end
	end

	ownedConnect(SearchBox:GetPropertyChangedSignal("Text"),function()
		FilterModules(SearchBox.Text)
	end)

	local Tabs = Instance.new('ScrollingFrame')
	Tabs.ScrollBarImageTransparency = 1
	Tabs.ScrollBarThickness = 0
	Tabs.Name = 'Tabs'
	Tabs.Size = UDim2.new(0, 129, 0, 401)
	Tabs.Selectable = false
	Tabs.AutomaticCanvasSize = Enum.AutomaticSize.XY
	Tabs.BackgroundTransparency = 1
	Tabs.Position = UDim2.new(0.026097271591424942, 0, 0.16, 0)
	Tabs.BorderColor3 = Color3.fromRGB(0, 0, 0)
	Tabs.BackgroundColor3 = Color3.fromRGB(235,238,242)
	Tabs.BorderSizePixel = 0
	Tabs.CanvasSize = UDim2.new(0, 0, 0.5, 0)
	Tabs.Parent = Handler

	local Divider = Instance.new("Frame")
	Divider.Name = "Divider"
	Divider.BackgroundTransparency = 0.5
	Divider.BorderSizePixel = 0
	Divider.BackgroundColor3 = Color3.fromRGB(184,190,198)

	Divider.Position = UDim2.new(0.03, 0, 0.125, 0)
	Divider.Size = UDim2.new(0, 650, 0, 1)

	Divider.Parent = Handler

	local Gradient = Instance.new("UIGradient")
	Gradient.Transparency = NumberSequence.new{
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.58, 0),
		NumberSequenceKeypoint.new(1, 1)
	}
	Gradient.Parent = Divider

	local Divider = Instance.new("Frame")
	Divider.Name = "Divider"
	Divider.BackgroundTransparency = 0.5
	Divider.BorderSizePixel = 0
	Divider.BackgroundColor3 = Color3.fromRGB(184,190,198)

	Divider.Position = UDim2.new(0, 0, 0.12, 0)
	Divider.Size = UDim2.new(0, 150, 0, 1)

	Divider.Parent = Handler
	Divider.Visible = false

	local Gradient = Instance.new("UIGradient")
	Gradient.Transparency = NumberSequence.new{
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1)
	}
	Gradient.Parent = Divider

	local UIListLayout = Instance.new('UIListLayout')
	UIListLayout.Padding = UDim.new(0, 4)
	UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	UIListLayout.Parent = Tabs

	local ClientName = Instance.new('TextLabel')
	ClientName.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
	ClientName.TextColor3 = Color3.fromRGB(184,190,198)
	ClientName.TextTransparency = 0.20000000298023224
	ClientName.Text = 'sterling remix'
	ClientName.Name = 'ClientName'
	ClientName.Size = UDim2.new(0, 116, 0, 18)
	ClientName.AnchorPoint = Vector2.new(0, 0.5)
	ClientName.Position = UDim2.new(0.0660000017285347, 0, 0.054999999701976776, 0)
	ClientName.BackgroundTransparency = 1
	ClientName.TextXAlignment = Enum.TextXAlignment.Left
	ClientName.BorderSizePixel = 0
	ClientName.BorderColor3 = Color3.fromRGB(0, 0, 0)
	ClientName.TextSize = 15
	ClientName.BackgroundColor3 = Color3.fromRGB(235,238,242)
	ClientName.Parent = Handler

	local UIGradient = Instance.new("UIGradient")
	UIGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(184,190,198)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 0, 0)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(184,190,198))
	})
	UIGradient.Offset = Vector2.new(-1, 0)
	UIGradient.Parent = ClientName

	local TweenService = runtime.UiTweenService or game:GetService("TweenService")

	local tween = TweenService:Create(
		UIGradient,
		TweenInfo.new(
			1.3,
			Enum.EasingStyle.Linear,
			Enum.EasingDirection.InOut,
			-1
		),
		{ Offset = Vector2.new(1, 0) }
	)

	tween:Play()

	local Pin = Instance.new('Frame')
	Pin.Name = 'Pin'
	Pin.Position = UDim2.new(0.026000000536441803, 0, 0.13600000739097595, 0)
	Pin.BorderColor3 = Color3.fromRGB(0, 0, 0)
	Pin.Size = UDim2.new(0, 2, 0, 16)
	Pin.BorderSizePixel = 0
	Pin.BackgroundColor3 = Color3.fromRGB(184,190,198)
	Pin.Parent = Handler
	Pin.Visible = false

	local UICorner = Instance.new('UICorner')
	UICorner.CornerRadius = UDim.new(0, 12)
	UICorner.Parent = Pin

	local Icon = Instance.new('ImageLabel')
	Icon.ScaleType = Enum.ScaleType.Fit
	Icon.BorderColor3 = Color3.fromRGB(0, 0, 0)
	Icon.AnchorPoint = Vector2.new(0, 0.5)
	Icon.Image = 'rbxassetid://87073625404390'
	Icon.BackgroundTransparency = 1
	Icon.Position = UDim2.new(0.02500000037252903, 0, 0.054999999701976776, 0)
	Icon.Name = 'Icon'
	Icon.Size = UDim2.new(0, 25, 0, 25)
	Icon.BorderSizePixel = 0
	Icon.BackgroundColor3 = Color3.fromRGB(235,238,242)
	Icon.Parent = Handler

	local frame_size = 32
	local frames = 5
	Icon.ImageRectSize = Vector2.new(frame_size, frame_size)
	local frame = 0
	task.spawn(function()
		while not owner.dead and Icon.Parent do
			frame += 1
			if frame > frames then
				frame = 1
			end
			Icon.ImageRectOffset = Vector2.new(
				(frame - 1) * frame_size,
				0
			)
			task.wait(1 / 6)
		end
	end)

	local Sections = Instance.new('Folder')
	Sections.Name = 'Sections'
	Sections.Parent = Handler

	local Minimize = Instance.new('TextButton')
	Minimize.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
	Minimize.TextColor3 = Color3.fromRGB(0, 0, 0)
	Minimize.BorderColor3 = Color3.fromRGB(0, 0, 0)
	Minimize.Text = ''
	Minimize.AutoButtonColor = false
	Minimize.Name = 'Minimize'
	Minimize.BackgroundTransparency = 1
	Minimize.Position = UDim2.new(0.020057305693626404, 0, 0.02922755666077137, 0)
	Minimize.Size = UDim2.new(0, 24, 0, 24)
	Minimize.BorderSizePixel = 0
	Minimize.TextSize = 14
	Minimize.BackgroundColor3 = Color3.fromRGB(235,238,242)
	Minimize.Parent = Handler

	local PlayerSection = Instance.new("Frame")
	PlayerSection.Name = "PlayerCapsule"
	PlayerSection.Size = UDim2.new(0, 140, 0, 40)
	PlayerSection.AnchorPoint = Vector2.new(0, 1)
	PlayerSection.Position = UDim2.new(0, 14, 1, -14)
	PlayerSection.BackgroundColor3 = Color3.fromRGB(25,27,30)
	PlayerSection.BackgroundTransparency = 0.05
	PlayerSection.BorderSizePixel = 0
	PlayerSection.Parent = Handler

	local Corner = Instance.new("UICorner")
	Corner.CornerRadius = UDim.new(1, 0)
	Corner.Parent = PlayerSection

	local Stroke = Instance.new("UIStroke")
	Stroke.Color = Color3.fromRGB(55, 55, 60)
	Stroke.Transparency = 0.65
	Stroke.Thickness = 1
	Stroke.Parent = PlayerSection

	local Avatar = Instance.new("ImageLabel")
	Avatar.Size = UDim2.new(0, 30, 0, 30)
	Avatar.Position = UDim2.new(0, 8, 0.5, 0)
	Avatar.AnchorPoint = Vector2.new(0, 0.5)
	Avatar.BackgroundTransparency = 1
	Avatar.Image = Players:GetUserThumbnailAsync(
		Players.LocalPlayer.UserId,
		Enum.ThumbnailType.HeadShot,
		Enum.ThumbnailSize.Size150x150
	)
	Avatar.Parent = PlayerSection

	local AvatarCorner = Instance.new("UICorner")
	AvatarCorner.CornerRadius = UDim.new(1, 0)
	AvatarCorner.Parent = Avatar

	local TextHolder = Instance.new("Frame")
	TextHolder.Size = UDim2.new(1, -52, 1, 0)
	TextHolder.Position = UDim2.new(0, 46, 0, 0)
	TextHolder.BackgroundTransparency = 1
	TextHolder.Parent = PlayerSection

	local Username = Instance.new("TextLabel")
	Username.Size = UDim2.new(1, 0, 0, 18)
	Username.Position = UDim2.new(0, 0, 0, 4)
	Username.BackgroundTransparency = 1
	Username.Text = Players.LocalPlayer.DisplayName or Players.LocalPlayer.Name
	Username.TextXAlignment = Enum.TextXAlignment.Left
	Username.TextYAlignment = Enum.TextYAlignment.Center
	Username.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		Enum.FontWeight.SemiBold
	)
	Username.TextSize = 13
	Username.TextColor3 = Color3.fromRGB(235,238,242)
	Username.Parent = TextHolder

	local Role = Instance.new("TextLabel")
	Role.Size = UDim2.new(1, 0, 0, 14)
	Role.Position = UDim2.new(0, 0, 0, 20)
	Role.BackgroundTransparency = 1
	Role.Text = "Customer"
	Role.TextXAlignment = Enum.TextXAlignment.Left
	Role.TextYAlignment = Enum.TextYAlignment.Center
	Role.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		Enum.FontWeight.Regular
	)
	Role.TextSize = 11
	Role.TextColor3 = Color3.fromRGB(160, 160, 165)
	Role.Parent = TextHolder

	local RunService = game:GetService("RunService")

	local StatsCapsule = Instance.new("Frame")
	StatsCapsule.Name = "StatsCapsule"
	StatsCapsule.Size = UDim2.new(0, 150, 0, 32)
	StatsCapsule.AnchorPoint = Vector2.new(1, 0)
	StatsCapsule.Position = UDim2.new(1, -14, 0, 13)
	StatsCapsule.BackgroundColor3 = Color3.fromRGB(25,27,30)
	StatsCapsule.BackgroundTransparency = 0.05
	StatsCapsule.BorderSizePixel = 0
	StatsCapsule.Parent = Handler

	local Corner = Instance.new("UICorner", StatsCapsule)
	Corner.CornerRadius = UDim.new(1, 0)

	local Stroke = Instance.new("UIStroke", StatsCapsule)
	Stroke.Color = Color3.fromRGB(55, 55, 60)
	Stroke.Transparency = 0.65
	Stroke.Thickness = 1

	local StatsLabel = Instance.new("TextLabel")
	StatsLabel.BackgroundTransparency = 1
	StatsLabel.Size = UDim2.new(1, -16, 1, 0)
	StatsLabel.Position = UDim2.new(0, 8, 0, 0)
	StatsLabel.TextXAlignment = Enum.TextXAlignment.Left
	StatsLabel.TextYAlignment = Enum.TextYAlignment.Center
	StatsLabel.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		Enum.FontWeight.Medium
	)
	StatsLabel.TextSize = 12
	StatsLabel.TextColor3 = Color3.fromRGB(230, 230, 235)
	StatsLabel.Parent = StatsCapsule

	ownedConnect(RunService.RenderStepped,function(delta)
		performance.frame(delta)
		local now = os.clock()

		if now-(self._statsUpdated or -math.huge)>=.5 and self._ui_open~=false and Winds.Enabled~=false then
			self._statsUpdated=now
			local ping,_,available=performance.network()
			local caption=string.format("FPS: %d  |  Ping: %s",performance.fps,available and (math.floor(ping*1000)..' ms') or '?')
			if StatsLabel.Text~=caption then StatsLabel.Text=caption end
		end
	end)

	local UIScale = Instance.new('UIScale')
	UIScale.Parent = Container    

	self._ui = Winds
	owner.gui=Winds
	ownedConnect(Winds:GetPropertyChangedSignal('Enabled'),function()
		pointer:SetVisible(Winds.Enabled~=false and self._ui_open~=false)
	end)

	local function on_drag(input: InputObject, process: boolean)
		if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
		local start,position=input.Position,Container.Position
		local begun=pointer:Begin(Container,input,function(changed)
			local delta=changed.Position-start
			Container.Position=UDim2.new(position.X.Scale,position.X.Offset+delta.X,position.Y.Scale,position.Y.Offset+delta.Y)
		end,function()self._dragging=false;self._drag_input=nil end)
		if begun then self._dragging=true;self._drag_input=input end
	end

	ClientName.Active=true;StatsCapsule.Active=true
    Connections['container_input_began'] = ownedConnect(ClientName.InputBegan,on_drag)
    Connections['stats_input_began'] = ownedConnect(StatsCapsule.InputBegan,on_drag)

	self:removed(function()
		self._ui = nil
		Connections:disconnect_all()
	end)

	function self:Update1Run(a)
		if a == "nil" then
			Container.BackgroundTransparency = 0.05000000074505806;
		else
			pcall(function()
				Container.BackgroundTransparency = tonumber(a);
			end);
		end;
	end;

	function self:UIVisiblity()
		self._ui_open=not self._ui_open;self:change_visiblity(self._ui_open)
	end;

	function self:change_visiblity(state: boolean)
        self._ui_open=state==true
        pointer:SetVisible(state==true)
        if runtime.OnVisibility then runtime.OnVisibility(self,state==true) end
		if state then
			TweenService:Create(Container, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Size = UDim2.fromOffset(698, 479)
			}):Play()
		else
			TweenService:Create(Container, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Size = UDim2.fromOffset(104.5, 52)
			}):Play()
		end
	end

	function self:load()
		local content = {}

		for _, object in Winds:GetDescendants() do
			if not object:IsA('ImageLabel') then
				continue
			end

			table.insert(content, object)
		end

		task.spawn(function() pcall(function() ContentProvider:PreloadAsync(content) end) end)
		self:get_device()

		if self._device == 'Mobile' or self._device == 'Unknown' then
			self:get_screen_scale()
			UIScale.Scale = self._ui_scale

			Connections['ui_scale'] = ownedConnect(workspace.CurrentCamera:GetPropertyChangedSignal('ViewportSize'),function()
				self:get_screen_scale()
				UIScale.Scale = self._ui_scale
			end)
		end

		TweenService:Create(Container, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(698, 479)
		}):Play()

		if runtime.EnableAcrylic~=false then local ok,blur=pcall(AcrylicBlur.new,Container);if ok then self._acrylic=blur end end
		self._ui_loaded = true
	end

	function self:update_tabs(tab: TextButton)
		pointer:Cancel('tab')
		for index, object in Tabs:GetChildren() do
			if object.Name ~= 'Tab' then
				continue
			end

			if object == tab then
				if object.BackgroundTransparency ~= 0.5 then
					local offset = object.LayoutOrder * (0.113 / 1.3)

					TweenService:Create(Pin, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Position = UDim2.fromScale(0.026, 0.135 + offset)
					}):Play()    

					TweenService:Create(object, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundTransparency = 0.08
					}):Play()

					TweenService:Create(object.TextLabel, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						TextTransparency = 0.2,
						TextColor3 = Color3.fromRGB(184,190,198)
					}):Play()

					TweenService:Create(object.TextLabel.UIGradient, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Offset = Vector2.new(1, 0)
					}):Play()

					TweenService:Create(object.Icon, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						ImageTransparency = 0.2,
						ImageColor3 = Color3.fromRGB(184,190,198)
					}):Play()
				end

				continue
			end

			if object.BackgroundTransparency ~= 1 then
				TweenService:Create(object, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					BackgroundTransparency = 1
				}):Play()

				TweenService:Create(object.TextLabel, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					TextTransparency = 0.35,
					TextColor3 = Color3.fromRGB(235,238,242)
				}):Play()

				TweenService:Create(object.TextLabel.UIGradient, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					Offset = Vector2.new(0, 0)
				}):Play()

				TweenService:Create(object.Icon, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					ImageTransparency = 0.4,
					ImageColor3 = Color3.fromRGB(235,238,242)
				}):Play()
			end
		end
	end

	function self:update_sections(left_section: ScrollingFrame, right_section: ScrollingFrame)
		for _, object in Sections:GetChildren() do
			if object == left_section or object == right_section then
				object.Visible = true

				continue
			end

			object.Visible = false
		end
	end

	function self:create_tab(title: string, icon: string)
		local TabManager = {}

		local LayoutOrder = 0;

		local font_params = Instance.new('GetTextBoundsParams')
		font_params.Text = title
		font_params.Font = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
		font_params.Size = 13
		font_params.Width = 10000

		local font_size = TextService:GetTextBoundsAsync(font_params)
		local first_tab = not Tabs:FindFirstChild('Tab')

		local Tab = Instance.new('TextButton')
		Tab.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
		Tab.TextColor3 = Color3.fromRGB(0, 0, 0)
		Tab.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Tab.Text = ''
		Tab.AutoButtonColor = false
		Tab.BackgroundTransparency = 1
		Tab.Name = 'Tab'
		Tab.Size = UDim2.new(0, 129, 0, 38)
		Tab.BorderSizePixel = 0
		Tab.TextSize = 14
		Tab.BackgroundColor3 = Color3.fromRGB(23,25,28)
		Tab.Parent = Tabs
		Tab.LayoutOrder = self._tab

		local UICorner = Instance.new('UICorner')
		UICorner.CornerRadius = UDim.new(0, 6)
		UICorner.Parent = Tab

		local TextLabel = Instance.new('TextLabel')
		TextLabel.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
		TextLabel.TextColor3 = Color3.fromRGB(235,238,242)
		TextLabel.TextTransparency = 0.35
		TextLabel.Text = title
		TextLabel.Size = UDim2.new(0, font_size.X, 0, 16)
		TextLabel.AnchorPoint = Vector2.new(0, 0.5)
		TextLabel.Position = UDim2.new(0.2400001734495163, 0, 0.5, 0)
		TextLabel.BackgroundTransparency = 1
		TextLabel.TextXAlignment = Enum.TextXAlignment.Left
		TextLabel.BorderSizePixel = 0
		TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TextLabel.TextSize = 13
		TextLabel.BackgroundColor3 = Color3.fromRGB(235,238,242)
		TextLabel.Parent = Tab

		local UIGradient = Instance.new('UIGradient')
		UIGradient.Color = ColorSequence.new{
			ColorSequenceKeypoint.new(0, Color3.fromRGB(235,238,242)),
			ColorSequenceKeypoint.new(0.7, Color3.fromRGB(163,170,180)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(58, 58, 58))
		}
		UIGradient.Parent = TextLabel

		local Icon = Instance.new('ImageLabel')
		Icon.ScaleType = Enum.ScaleType.Fit
		Icon.ImageTransparency = 0.400000011920929
		Icon.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Icon.AnchorPoint = Vector2.new(0, 0.5)
		Icon.BackgroundTransparency = 1
		Icon.Position = UDim2.new(0.10000000149011612, 0, 0.5, 0)
		Icon.Name = 'Icon'
		Icon.Image = icon
		Icon.Size = UDim2.new(0, 12, 0, 12)
		Icon.BorderSizePixel = 0
		Icon.BackgroundColor3 = Color3.fromRGB(235,238,242)
		Icon.Parent = Tab

		local LeftSection = Instance.new('ScrollingFrame')
		LeftSection.Name = 'LeftSection'
		LeftSection.AutomaticCanvasSize = Enum.AutomaticSize.XY
		LeftSection.ScrollBarThickness = 0
		LeftSection.Size = UDim2.new(0, 243, 0, 360)
		LeftSection.Selectable = false
		LeftSection.AnchorPoint = Vector2.new(0, 0)
		LeftSection.ScrollBarImageTransparency = 1
		LeftSection.BackgroundTransparency = 1
		LeftSection.Position = UDim2.new(0.23, 0, 0.16, 0)
		LeftSection.BorderColor3 = Color3.fromRGB(0, 0, 0)
		LeftSection.BackgroundColor3 = Color3.fromRGB(235,238,242)
		LeftSection.BorderSizePixel = 0
		LeftSection.CanvasSize = UDim2.new(0, 0, 0.5, 0)
		LeftSection.Visible = false
		LeftSection.Parent = Sections

		local UIListLayout = Instance.new('UIListLayout')
		UIListLayout.Padding = UDim.new(0, 11)
		UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		UIListLayout.Parent = LeftSection

		local UIPadding = Instance.new('UIPadding')
		UIPadding.PaddingTop = UDim.new(0, 1)
		UIPadding.Parent = LeftSection

		local RightSection = Instance.new('ScrollingFrame')
		RightSection.Name = 'RightSection'
		RightSection.AutomaticCanvasSize = Enum.AutomaticSize.XY
		RightSection.ScrollBarThickness = 0
		RightSection.Size = UDim2.new(0, 243, 0, 360)
		RightSection.Selectable = false
		RightSection.AnchorPoint = Vector2.new(0, 0)
		RightSection.ScrollBarImageTransparency = 1
		RightSection.BackgroundTransparency = 1
		RightSection.Position = UDim2.new(0.6, 0, 0.16, 0)
		RightSection.BorderColor3 = Color3.fromRGB(0, 0, 0)
		RightSection.BackgroundColor3 = Color3.fromRGB(235,238,242)
		RightSection.BorderSizePixel = 0
		RightSection.CanvasSize = UDim2.new(0, 0, 0.5, 0)
		RightSection.Visible = false
		RightSection.Parent = Sections

		local UIListLayout = Instance.new('UIListLayout')
		UIListLayout.Padding = UDim.new(0, 11)
		UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		UIListLayout.Parent = RightSection

		local UIPadding = Instance.new('UIPadding')
		UIPadding.PaddingTop = UDim.new(0, 1)
		UIPadding.Parent = RightSection

		self._tab += 1

		if first_tab then
			self:update_tabs(Tab, LeftSection, RightSection)
			self:update_sections(LeftSection, RightSection)
		end

		ownedConnect(Tab.MouseButton1Click,function()
			self:update_tabs(Tab, LeftSection, RightSection)
			self:update_sections(LeftSection, RightSection)
		end)

		function TabManager:create_module(settings: any)

			local LayoutOrderModule = 0;

			local ModuleManager = {
				_state = false,
				_size = 0,
				_multiplier = 0
			}

			if settings.section == 'right' then
				settings.section = RightSection
			else
				settings.section = LeftSection
			end

			local Module = Instance.new('Frame')
			Module.ClipsDescendants = true
			Module.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Module.BackgroundTransparency = 0.7
			Module.Position = UDim2.new(0.004115226212888956, 0, 0, 0)
			Module.Name = 'Module'
			Module.Size = UDim2.new(1, -8, 0, 93)
			Module.BorderSizePixel = 0
			Module.BackgroundColor3 = Color3.fromRGB(20,21,23)
			Module.Parent = settings.section

			local UIListLayout = Instance.new('UIListLayout')
			UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			UIListLayout.Parent = Module

			local UICorner = Instance.new('UICorner')
			UICorner.CornerRadius = UDim.new(0, 8)
			UICorner.Parent = Module

			local UIStroke = Instance.new('UIStroke')
			UIStroke.Color = Color3.fromRGB(49,53,59)
			UIStroke.Transparency = 0.5
			UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			UIStroke.Parent = Module

			local Header = Instance.new('TextButton')
			Header.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
			Header.TextColor3 = Color3.fromRGB(0, 0, 0)
			Header.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Header.Text = ''
			Header.AutoButtonColor = false
			Header.BackgroundTransparency = 1
			Header.Name = 'Header'
			Header.Size = UDim2.new(1, 0, 0, 93)
			Header.BorderSizePixel = 0
			Header.TextSize = 14
			Header.BackgroundColor3 = Color3.fromRGB(235,238,242)
			Header.Parent = Module

			table.insert(Library._all_modules, {
				frame = Module,
				title = string.lower(settings.title or "")
			})

			local Icon = Instance.new('ImageLabel')
			Icon.ImageColor3 = Color3.fromRGB(195,202,212)
			Icon.ScaleType = Enum.ScaleType.Fit
			Icon.BorderColor3 = Color3.fromRGB(184,190,198)
			Icon.AnchorPoint = Vector2.new(0, 0.5)
			Icon.Image = 'rbxassetid://79095934438045'
			Icon.BackgroundTransparency = 1
			Icon.Position = UDim2.new(0.07100000232458115, 0, 0.8199999928474426, 0)
			Icon.Name = 'Icon'
			Icon.Size = UDim2.new(0, 15, 0, 15)
			Icon.BorderSizePixel = 0
			Icon.BackgroundColor3 = Color3.fromRGB(235,238,242)
			Icon.Parent = Header
			Icon.Visible = false

			local ModuleName = Instance.new('TextLabel')
			ModuleName.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
			ModuleName.TextColor3 = Color3.fromRGB(184,190,198)
			ModuleName.TextTransparency = 0.20000000298023224
			if not settings.rich then
				ModuleName.Text = settings.title or "Skibidi"
			else
				ModuleName.RichText = true
				ModuleName.Text = settings.richtext or "<font color='rgb(255,0,0)'>Winds</font> user"
			end;
			ModuleName.Name = 'ModuleName'
			ModuleName.Size = UDim2.new(0, 205, 0, 13)
			ModuleName.AnchorPoint = Vector2.new(0, 0.5)
			ModuleName.Position = UDim2.new(0.0729999989271164, 0, 0.23999999463558197, 0)
			ModuleName.BackgroundTransparency = 1
			ModuleName.TextXAlignment = Enum.TextXAlignment.Left
			ModuleName.BorderSizePixel = 0
			ModuleName.BorderColor3 = Color3.fromRGB(0, 0, 0)
			ModuleName.TextSize = 13
			ModuleName.BackgroundColor3 = Color3.fromRGB(235,238,242)
			ModuleName.Parent = Header

			local Description = Instance.new('TextLabel')
			Description.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
			Description.TextColor3 = Color3.fromRGB(184,190,198)
			Description.TextTransparency = 0.699999988079071
			Description.Text = settings.description
			Description.Name = 'Description'
			Description.Size = UDim2.new(0, 205, 0, 13)
			Description.AnchorPoint = Vector2.new(0, 0.5)
			Description.Position = UDim2.new(0.0729999989271164, 0, 0.41999998688697815, 0)
			Description.BackgroundTransparency = 1
			Description.TextXAlignment = Enum.TextXAlignment.Left
			Description.BorderSizePixel = 0
			Description.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Description.TextSize = 10
			Description.BackgroundColor3 = Color3.fromRGB(235,238,242)
			Description.Parent = Header

			local Toggle = Instance.new('Frame')
			Toggle.Name = 'Toggle'
			Toggle.BackgroundTransparency = 0.699999988079071
			Toggle.Position = UDim2.new(0.8199999928474426, 0, 0.7570000290870667, 0)
			Toggle.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Toggle.Size = UDim2.new(0, 25, 0, 12)
			Toggle.BorderSizePixel = 0
			Toggle.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			Toggle.Parent = Header

			local UICorner = Instance.new('UICorner')
			UICorner.CornerRadius = UDim.new(0, 12)
			UICorner.Parent = Toggle

			local Circle = Instance.new('Frame')
			Circle.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Circle.AnchorPoint = Vector2.new(0, 0.5)
			Circle.BackgroundTransparency = 0.20000000298023224
			Circle.Position = UDim2.new(0.1, 0, 0.5, 0)
			Circle.Name = 'Circle'
			Circle.Size = UDim2.new(0, 8, 0, 8)
			Circle.BorderSizePixel = 0
			Circle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			Circle.Parent = Toggle

			local UICorner = Instance.new('UICorner')
			UICorner.CornerRadius = UDim.new(0, 12)
			UICorner.Parent = Circle

			local Keybind = Instance.new('Frame')
			Keybind.Name = 'Keybind'
			Keybind.BackgroundTransparency = 0.699999988079071
			Keybind.Position = UDim2.new(0.05190000596046448, 0, 0.7350000143051147, 0)
			Keybind.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Keybind.Size = UDim2.new(0, 33, 0, 15)
			Keybind.BorderSizePixel = 0
			Keybind.BackgroundColor3 = Color3.fromRGB(184,190,198)
			Keybind.Parent = Header

			local UICorner = Instance.new('UICorner')
			UICorner.CornerRadius = UDim.new(0, 3)
			UICorner.Parent = Keybind

			local TextLabel = Instance.new('TextLabel')
			TextLabel.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
			TextLabel.TextColor3 = Color3.fromRGB(223,228,235)
			TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
			TextLabel.Text = 'None'
			TextLabel.AnchorPoint = Vector2.new(0.5, 0.5)
			TextLabel.Size = UDim2.new(0, 25, 0, 13)
			TextLabel.BackgroundTransparency = 1
			TextLabel.TextXAlignment = Enum.TextXAlignment.Left
			TextLabel.Position = UDim2.new(0.5, 0, 0.5, 0)
			TextLabel.BorderSizePixel = 0
			TextLabel.TextSize = 10
			TextLabel.BackgroundColor3 = Color3.fromRGB(235,238,242)
			TextLabel.Parent = Keybind

			local Divider = Instance.new('Frame')
			Divider.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Divider.AnchorPoint = Vector2.new(0.5, 0)
			Divider.BackgroundTransparency = 0.08
			Divider.Position = UDim2.new(0.5, 0, 0.6200000047683716, 0)
			Divider.Name = 'Divider'
			Divider.Size = UDim2.new(0, 241, 0, 1)
			Divider.BorderSizePixel = 0
			Divider.BackgroundColor3 = Color3.fromRGB(49,53,59)
			Divider.Parent = Header

			local Divider = Instance.new('Frame')
			Divider.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Divider.AnchorPoint = Vector2.new(0.5, 0)
			Divider.BackgroundTransparency = 0.08
			Divider.Position = UDim2.new(0.5, 0, 1, 0)
			Divider.Name = 'Divider'
			Divider.Size = UDim2.new(0, 241, 0, 1)
			Divider.BorderSizePixel = 0
			Divider.BackgroundColor3 = Color3.fromRGB(49,53,59)
			Divider.Parent = Header

			local Options = Instance.new('Frame')
			Options.Name = 'Options'
			Options.BackgroundTransparency = 1
			Options.Position = UDim2.new(0, 0, 1, 0)
			Options.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Options.Size = UDim2.new(1, 0, 0, 8)
			Options.BorderSizePixel = 0
			Options.BackgroundColor3 = Color3.fromRGB(235,238,242)
			Options.Parent = Module

			local UIPadding = Instance.new('UIPadding')
			UIPadding.PaddingTop = UDim.new(0, 8)
			UIPadding.Parent = Options

			local UIListLayout = Instance.new('UIListLayout')
			UIListLayout.Padding = UDim.new(0, 6)
			UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			UIListLayout.Parent = Options

			function ModuleManager:change_state(state: boolean)
				self._state = state

				if self._state then
					TweenService:Create(Module, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Size = UDim2.new(1, -8, 0, 93 + self._size + self._multiplier)
					}):Play()

					TweenService:Create(Toggle, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundColor3 = Color3.fromRGB(161,168,178)
					}):Play()

					TweenService:Create(Circle, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Size = UDim2.new(0, 8, 0, 8),
						Position = UDim2.new(1, -11, 0.5, 0),
						BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					}):Play()
				else
					TweenService:Create(Module, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Size = UDim2.new(1, -8, 0, 93)
					}):Play()

					TweenService:Create(Toggle, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					}):Play()

					TweenService:Create(Circle, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Size = UDim2.new(0, 8, 0, 8),
						Position = UDim2.new(0.1, 0, 0.5, 0),
						BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					}):Play()
				end

				Library._config._flags[settings.flag] = self._state
				Config:save(game.GameId, Library._config)

				settings.callback(self._state)
			end

			function ModuleManager:connect_keybind()
				if not Library._config._keybinds[settings.flag] then
					return
				end

				Connections[settings.flag..'_keybind'] = ownedConnect(UserInputService.InputBegan,function(input: InputObject, process: boolean)
					if process then
						return
					end

					if tostring(input.KeyCode) ~= Library._config._keybinds[settings.flag] then
						return
					end

					self:change_state(not self._state)
				end)
			end

			function ModuleManager:scale_keybind(empty: boolean)
				if Library._config._keybinds[settings.flag] and not empty then
					local keybind_string = string.gsub(tostring(Library._config._keybinds[settings.flag]), 'Enum.KeyCode.', '')

					local font_params = Instance.new('GetTextBoundsParams')
					font_params.Text = keybind_string
					font_params.Font = Font.new('rbxasset://fonts/families/Montserrat.json', Enum.FontWeight.Bold)
					font_params.Size = 10
					font_params.Width = 10000

					local font_size = TextService:GetTextBoundsAsync(font_params)

					Keybind.Size = UDim2.fromOffset(font_size.X + 6, 15)
					TextLabel.Size = UDim2.fromOffset(font_size.X, 13)
				else
					Keybind.Size = UDim2.fromOffset(31, 15)
					TextLabel.Size = UDim2.fromOffset(25, 13)
				end
			end

			if Library:flag_type(settings.flag, 'boolean') then
				ModuleManager._state = true
				settings.callback(ModuleManager._state)

				Toggle.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Circle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				Circle.Position = UDim2.new(1, -11, 0.5, 0)
			end

			if Library._config._keybinds[settings.flag] then
				local keybind_string = string.gsub(tostring(Library._config._keybinds[settings.flag]), 'Enum.KeyCode.', '')
				TextLabel.Text = keybind_string

				ModuleManager:connect_keybind()
				ModuleManager:scale_keybind()
			end

			Connections[settings.flag..'_input_began'] = ownedConnect(Header.InputBegan,function(input: InputObject)
				if Library._choosing_keybind then
					return
				end

				if input.UserInputType ~= Enum.UserInputType.MouseButton3 then
					return
				end

				Library._choosing_keybind = true

				Connections['keybind_choose_start'] = ownedConnect(UserInputService.InputBegan,function(input: InputObject, process: boolean)
					if process then
						return
					end

					if input == Enum.UserInputState or input == Enum.UserInputType then
						return
					end

					if input.KeyCode == Enum.KeyCode.Unknown then
						return
					end

					if input.KeyCode == Enum.KeyCode.Backspace then
						ModuleManager:scale_keybind(true)

						Library._config._keybinds[settings.flag] = nil
						Config:save(game.GameId, Library._config)

						TextLabel.Text = 'None'

						if Connections[settings.flag..'_keybind'] then
							Connections[settings.flag..'_keybind']:Disconnect()
							Connections[settings.flag..'_keybind'] = nil
						end

						Connections['keybind_choose_start']:Disconnect()
						Connections['keybind_choose_start'] = nil

						Library._choosing_keybind = false

						return
					end

					Connections['keybind_choose_start']:Disconnect()
					Connections['keybind_choose_start'] = nil

					Library._config._keybinds[settings.flag] = tostring(input.KeyCode)
					Config:save(game.GameId, Library._config)

					if Connections[settings.flag..'_keybind'] then
						Connections[settings.flag..'_keybind']:Disconnect()
						Connections[settings.flag..'_keybind'] = nil
					end

					ModuleManager:connect_keybind()
					ModuleManager:scale_keybind()

					Library._choosing_keybind = false

					local keybind_string = string.gsub(tostring(Library._config._keybinds[settings.flag]), 'Enum.KeyCode.', '')
					TextLabel.Text = keybind_string
				end)
			end)

			Connections[settings.flag..'_header_click'] = ownedConnect(Header.MouseButton1Click,function()
				if runtime.ToggleInputAllowed and not runtime.ToggleInputAllowed() then return end
				ModuleManager:change_state(not ModuleManager._state)
			end)

			function ModuleManager:create_paragraph(settings: any)
				LayoutOrderModule = LayoutOrderModule + 1;

				local ParagraphManager = {}

				if self._size == 0 then
					self._size = 11
				end

				self._size += settings.customScale or 70

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
				end

				Options.Size = UDim2.new(1, -8, 0, self._size)

				local Paragraph = Instance.new('Frame')
				Paragraph.BackgroundColor3 = Color3.fromRGB(25,27,30)
				Paragraph.BackgroundTransparency = 0.1
				Paragraph.Size = UDim2.new(1, -16, 0, 30)
				Paragraph.BorderSizePixel = 0
				Paragraph.Name = "Paragraph"
				Paragraph.AutomaticSize = Enum.AutomaticSize.Y
				Paragraph.Parent = Options
				Paragraph.LayoutOrder = LayoutOrderModule;

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 4)
				UICorner.Parent = Paragraph

				local Title = Instance.new('TextLabel')
				Title.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
				Title.TextColor3 = Color3.fromRGB(224,228,234)
				Title.Text = settings.title or "Title"
				Title.Size = UDim2.new(1, -10, 0, 20)
				Title.Position = UDim2.new(0, 5, 0, 5)
				Title.BackgroundTransparency = 1
				Title.TextXAlignment = Enum.TextXAlignment.Left
				Title.TextYAlignment = Enum.TextYAlignment.Center
				Title.TextSize = 12
				Title.AutomaticSize = Enum.AutomaticSize.XY
				Title.Parent = Paragraph

				local Body = Instance.new('TextLabel')
				Body.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
				Body.TextColor3 = Color3.fromRGB(180, 180, 180)

				if not settings.rich then
					Body.Text = settings.text or "Skibidi"
				else
					Body.RichText = true
					Body.Text = settings.richtext or "<font color='rgb(255,0,0)'>Winds</font> user"
				end

				Body.Size = UDim2.new(1, -10, 0, 20)
				Body.Position = UDim2.new(0, 5, 0, 30)
				Body.BackgroundTransparency = 1
				Body.TextXAlignment = Enum.TextXAlignment.Left
				Body.TextYAlignment = Enum.TextYAlignment.Top
				Body.TextSize = 11
				Body.TextWrapped = true
				Body.AutomaticSize = Enum.AutomaticSize.XY
				Body.Parent = Paragraph

				ownedConnect(Paragraph.MouseEnter,function()
					TweenService:Create(Paragraph, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundColor3 = Color3.fromRGB(63,69,77)
					}):Play()
				end)

				ownedConnect(Paragraph.MouseLeave,function()
					TweenService:Create(Paragraph, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundColor3 = Color3.fromRGB(25,27,30)
					}):Play()
				end)

				return ParagraphManager
			end

			function ModuleManager:create_text(settings: any)
				LayoutOrderModule = LayoutOrderModule + 1

				local TextManager = {}

				if self._size == 0 then
					self._size = 11
				end

				self._size += settings.customScale or 50

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
				end

				Options.Size = UDim2.new(1, -8, 0, self._size)

				local TextFrame = Instance.new('Frame')
				TextFrame.BackgroundColor3 = Color3.fromRGB(25,27,30)
				TextFrame.BackgroundTransparency = 0.1
				TextFrame.Size = UDim2.new(0, 207, 0, settings.CustomYSize)
				TextFrame.BorderSizePixel = 0
				TextFrame.Name = "Text"
				TextFrame.AutomaticSize = Enum.AutomaticSize.Y
				TextFrame.Parent = Options
				TextFrame.LayoutOrder = LayoutOrderModule

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 4)
				UICorner.Parent = TextFrame

				local Body = Instance.new('TextLabel')
				Body.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
				Body.TextColor3 = Color3.fromRGB(180, 180, 180)

				if not settings.rich then
					Body.Text = settings.text or "Skibidi"
				else
					Body.RichText = true
					Body.Text = settings.richtext or "<font color='rgb(255,0,0)'>Winds</font> user"
				end

				Body.Size = UDim2.new(1, -10, 1, 0)
				Body.Position = UDim2.new(0, 5, 0, 5)
				Body.BackgroundTransparency = 1
				Body.TextXAlignment = Enum.TextXAlignment.Left
				Body.TextYAlignment = Enum.TextYAlignment.Top
				Body.TextSize = 10
				Body.TextWrapped = true
				Body.AutomaticSize = Enum.AutomaticSize.XY
				Body.Parent = TextFrame

				ownedConnect(TextFrame.MouseEnter,function()
					TweenService:Create(TextFrame, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundColor3 = Color3.fromRGB(63,69,77)
					}):Play()
				end)

				ownedConnect(TextFrame.MouseLeave,function()
					TweenService:Create(TextFrame, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundColor3 = Color3.fromRGB(25,27,30)
					}):Play()
				end)

				function TextManager:Set(new_settings)
					if not new_settings.rich then
						Body.Text = new_settings.text or "Skibidi"
					else
						Body.RichText = true
						Body.Text = new_settings.richtext or "<font color='rgb(255,0,0)'>Winds</font> user"
					end
				end;

				return TextManager
			end
			function ModuleManager:create_textbox(settings: any)
				LayoutOrderModule = LayoutOrderModule + 1

				local TextboxManager = {
					_text = ""
				}

				if self._size == 0 then
					self._size = 11
				end

				self._size += 32

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
				end

				Options.Size = UDim2.new(1, -8, 0, self._size)

				local Label = Instance.new('TextLabel')
				Label.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
				Label.TextColor3 = Color3.fromRGB(235,238,242)
				Label.TextTransparency = 0.2
				Label.Text = settings.title or "Enter text"
				Label.Size = UDim2.new(0, 207, 0, 13)
				Label.AnchorPoint = Vector2.new(0, 0)
				Label.Position = UDim2.new(0, 0, 0, 0)
				Label.BackgroundTransparency = 1
				Label.TextXAlignment = Enum.TextXAlignment.Left
				Label.BorderSizePixel = 0
				Label.Parent = Options
				Label.TextSize = 10;
				Label.LayoutOrder = LayoutOrderModule

				local Textbox = Instance.new('TextBox')
				Textbox.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
				Textbox.TextColor3 = Color3.fromRGB(235,238,242)
				Textbox.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Textbox.PlaceholderText = settings.placeholder or "Enter text..."
				Textbox.Text = Library._config._flags[settings.flag] or ""
				Textbox.Name = 'Textbox'
				Textbox.Size = UDim2.new(0, 207, 0, 15)
				Textbox.BorderSizePixel = 0
				Textbox.TextSize = 10
				Textbox.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Textbox.BackgroundTransparency = 0.9
				Textbox.ClearTextOnFocus = false
				Textbox.Parent = Options
				Textbox.LayoutOrder = LayoutOrderModule

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 4)
				UICorner.Parent = Textbox

				function TextboxManager:update_text(text: string)
					self._text = text
					Library._config._flags[settings.flag] = self._text
					Config:save(game.GameId, Library._config)
					settings.callback(self._text)
				end

				if Library:flag_type(settings.flag, 'string') then
					TextboxManager:update_text(Library._config._flags[settings.flag])
				end

				ownedConnect(Textbox.FocusLost,function()
					TextboxManager:update_text(Textbox.Text)
				end)

				return TextboxManager
			end   

			function ModuleManager:create_checkbox(settings: any)
				LayoutOrderModule = LayoutOrderModule + 1
				local CheckboxManager = { _state = false }

				if self._size == 0 then
					self._size = 11
				end
				self._size += 20

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
				end
				Options.Size = UDim2.new(1, -8, 0, self._size)

				local Checkbox = Instance.new("TextButton")
				Checkbox.FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal)
				Checkbox.TextColor3 = Color3.fromRGB(0, 0, 0)
				Checkbox.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Checkbox.Text = ""
				Checkbox.AutoButtonColor = false
				Checkbox.BackgroundTransparency = 1
				Checkbox.Name = "Checkbox"
				Checkbox.Size = UDim2.new(0, 207, 0, 15)
				Checkbox.BorderSizePixel = 0
				Checkbox.TextSize = 14
				Checkbox.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
				Checkbox.Parent = Options
				Checkbox.LayoutOrder = LayoutOrderModule

				local TitleLabel = Instance.new("TextLabel")
				TitleLabel.Name = "TitleLabel"
				if SelectedLanguage == "th" then
					TitleLabel.FontFace = Font.new("rbxasset://fonts/families/NotoSansThai.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					TitleLabel.TextSize = 13
				else
					TitleLabel.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					TitleLabel.TextSize = 11
				end
				TitleLabel.TextColor3 = Color3.fromRGB(235,238,242)
				TitleLabel.TextTransparency = 0.2
				TitleLabel.Text = settings.title or "Skibidi"
				TitleLabel.Size = UDim2.new(0, 142, 0, 13)
				TitleLabel.AnchorPoint = Vector2.new(0, 0.5)
				TitleLabel.Position = UDim2.new(0, 0, 0.5, 0)
				TitleLabel.BackgroundTransparency = 1
				TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
				TitleLabel.Parent = Checkbox

				local KeybindBox = Instance.new("Frame")
				KeybindBox.Name = "KeybindBox"
				KeybindBox.Size = UDim2.fromOffset(14, 14)
				KeybindBox.Position = UDim2.new(1, -35, 0.5, 0)
				KeybindBox.AnchorPoint = Vector2.new(0, 0.5)
				KeybindBox.BackgroundColor3 = Color3.fromRGB(184,190,198)
				KeybindBox.BorderSizePixel = 0
				KeybindBox.Parent = Checkbox

				local KeybindCorner = Instance.new("UICorner")
				KeybindCorner.CornerRadius = UDim.new(0, 4)
				KeybindCorner.Parent = KeybindBox

				local KeybindLabel = Instance.new("TextLabel")
				KeybindLabel.Name = "KeybindLabel"
				KeybindLabel.Size = UDim2.new(1, 0, 1, 0)
				KeybindLabel.BackgroundTransparency = 1
				KeybindLabel.TextColor3 = Color3.fromRGB(0, 0, 0)
				KeybindLabel.TextScaled = false
				KeybindLabel.TextSize = 10
				KeybindLabel.Font = Enum.Font.SourceSans
				KeybindLabel.Text = Library._config._keybinds[settings.flag] 
					and string.gsub(tostring(Library._config._keybinds[settings.flag]), "Enum.KeyCode.", "") 
					or "..."
				KeybindLabel.Parent = KeybindBox

				local Box = Instance.new("Frame")
				Box.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Box.AnchorPoint = Vector2.new(1, 0.5)
				Box.BackgroundTransparency = 0.9
				Box.Position = UDim2.new(1, 0, 0.5, 0)
				Box.Name = "Box"
				Box.Size = UDim2.new(0, 15, 0, 15)
				Box.BorderSizePixel = 0
				Box.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Box.Parent = Checkbox

				local BoxCorner = Instance.new("UICorner")
				BoxCorner.CornerRadius = UDim.new(0, 4)
				BoxCorner.Parent = Box

				local Fill = Instance.new("Frame")
				Fill.AnchorPoint = Vector2.new(0.5, 0.5)
				Fill.BackgroundTransparency = 0.2
				Fill.Position = UDim2.new(0.5, 0, 0.5, 0)
				Fill.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Fill.Name = "Fill"
				Fill.BorderSizePixel = 0
				Fill.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Fill.Parent = Box

				local FillCorner = Instance.new("UICorner")
				FillCorner.CornerRadius = UDim.new(0, 3)
				FillCorner.Parent = Fill

				function CheckboxManager:change_state(state: boolean)
					self._state = state
					if self._state then
						TweenService:Create(Box, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							BackgroundTransparency = 0.7
						}):Play()
						TweenService:Create(Fill, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.fromOffset(9, 9)
						}):Play()
					else
						TweenService:Create(Box, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							BackgroundTransparency = 0.9
						}):Play()
						TweenService:Create(Fill, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.fromOffset(0, 0)
						}):Play()
					end
					Library._config._flags[settings.flag] = self._state
					Config:save(game.GameId, Library._config)
					settings.callback(self._state)
				end

				if Library:flag_type(settings.flag, "boolean") then
					CheckboxManager:change_state(Library._config._flags[settings.flag])
				end

				Connections[settings.flag..'_checkbox_click'] = ownedConnect(Checkbox.MouseButton1Click,function()
					if runtime.ToggleInputAllowed and not runtime.ToggleInputAllowed() then return end
					CheckboxManager:change_state(not CheckboxManager._state)
				end)

				Connections[settings.flag..'_input_began'] = ownedConnect(Checkbox.InputBegan,function(input, gameProcessed)
					if gameProcessed then return end
					if input.UserInputType ~= Enum.UserInputType.MouseButton3 then return end
					if Library._choosing_keybind then return end

					Library._choosing_keybind = true
					local chooseConnection
					chooseConnection = ownedConnect(UserInputService.InputBegan,function(keyInput, processed)
						if processed then return end
						if keyInput.UserInputType ~= Enum.UserInputType.Keyboard then return end
						if keyInput.KeyCode == Enum.KeyCode.Unknown then return end

						if keyInput.KeyCode == Enum.KeyCode.Backspace then
							ModuleManager:scale_keybind(true)
							Library._config._keybinds[settings.flag] = nil
							Config:save(game.GameId, Library._config)
							KeybindLabel.Text = "..."
							if Connections[settings.flag .. "_keybind"] then
								Connections[settings.flag .. "_keybind"]:Disconnect()
								Connections[settings.flag .. "_keybind"] = nil
							end
							chooseConnection:Disconnect()
							Library._choosing_keybind = false
							return
						end

						chooseConnection:Disconnect()
						Library._config._keybinds[settings.flag] = tostring(keyInput.KeyCode)
						Config:save(game.GameId, Library._config)
						if Connections[settings.flag .. "_keybind"] then
							Connections[settings.flag .. "_keybind"]:Disconnect()
							Connections[settings.flag .. "_keybind"] = nil
						end
						ModuleManager:connect_keybind()
						ModuleManager:scale_keybind()
						Library._choosing_keybind = false

						local keybind_string = string.gsub(tostring(Library._config._keybinds[settings.flag]), "Enum.KeyCode.", "")
						KeybindLabel.Text = keybind_string
					end)
				end)

				local keyPressConnection = ownedConnect(UserInputService.InputBegan,function(input, gameProcessed)
					if gameProcessed then return end
					if input.UserInputType == Enum.UserInputType.Keyboard then
						local storedKey = Library._config._keybinds[settings.flag]
						if storedKey and tostring(input.KeyCode) == storedKey then
							CheckboxManager:change_state(not CheckboxManager._state)
						end
					end
				end)
				Connections[settings.flag .. "_keypress"] = keyPressConnection

				return CheckboxManager
			end

			function ModuleManager:create_divider(settings: any)

				LayoutOrderModule = LayoutOrderModule + 1;

				if self._size == 0 then
					self._size = 11
				end

				self._size += 27

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
				end

				local dividerHeight = 1
				local dividerWidth = 207

				local OuterFrame = Instance.new('Frame')
				OuterFrame.Size = UDim2.new(0, dividerWidth, 0, 20)
				OuterFrame.BackgroundTransparency = 1
				OuterFrame.Name = 'OuterFrame'
				OuterFrame.Parent = Options
				OuterFrame.LayoutOrder = LayoutOrderModule

				if settings and settings.showtopic then
					local TextLabel = Instance.new('TextLabel')
					TextLabel.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					TextLabel.TextColor3 = Color3.fromRGB(235,238,242)
					TextLabel.TextTransparency = 0
					TextLabel.Text = settings.title
					TextLabel.Size = UDim2.new(0, 153, 0, 13)
					TextLabel.Position = UDim2.new(0.5, 0, 0.501, 0)
					TextLabel.BackgroundTransparency = 1
					TextLabel.TextXAlignment = Enum.TextXAlignment.Center
					TextLabel.BorderSizePixel = 0
					TextLabel.AnchorPoint = Vector2.new(0.5,0.5)
					TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
					TextLabel.TextSize = 11
					TextLabel.BackgroundColor3 = Color3.fromRGB(235,238,242)
					TextLabel.ZIndex = 3;
					TextLabel.TextStrokeTransparency = 0;
					TextLabel.Parent = OuterFrame
				end;

				if not settings or settings and not settings.disableline then

					local Divider = Instance.new('Frame')
					Divider.Size = UDim2.new(1, 0, 0, dividerHeight)
					Divider.BackgroundColor3 = Color3.fromRGB(235,238,242)
					Divider.BorderSizePixel = 0
					Divider.Name = 'Divider'
					Divider.Parent = OuterFrame
					Divider.ZIndex = 2;
					Divider.Position = UDim2.new(0, 0, 0.5, -dividerHeight / 2)

					local Gradient = Instance.new('UIGradient')
					Gradient.Parent = Divider
					Gradient.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(235,238,242)),
						ColorSequenceKeypoint.new(0.5, Color3.fromRGB(235,238,242)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255, 0))
					})
					Gradient.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),   
						NumberSequenceKeypoint.new(0.5, 0),
						NumberSequenceKeypoint.new(1, 1)
					})
					Gradient.Rotation = 0

					local UICorner = Instance.new('UICorner')
					UICorner.CornerRadius = UDim.new(0, 2)
					UICorner.Parent = Divider

				end;

				return true;
			end

			function ModuleManager:create_slider(settings: any)

				LayoutOrderModule = LayoutOrderModule + 1

				local SliderManager = {}

				if self._size == 0 then
					self._size = 11
				end

				self._size += 27

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
				end

				Options.Size = UDim2.new(1, -8, 0, self._size)

				local Slider = Instance.new('TextButton')
				Slider.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal);
				Slider.TextSize = 14;
				Slider.TextColor3 = Color3.fromRGB(0, 0, 0)
				Slider.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Slider.Text = ''
				Slider.AutoButtonColor = false
				Slider.BackgroundTransparency = 1
				Slider.Name = 'Slider'
				Slider.Size = UDim2.new(0, 207, 0, 22)
				Slider.BorderSizePixel = 0
				Slider.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
				Slider.Parent = Options
				Slider.LayoutOrder = LayoutOrderModule

				local TextLabel = Instance.new('TextLabel')
				if GG.SelectedLanguage == "th" then
					TextLabel.FontFace = Font.new("rbxasset://fonts/families/NotoSansThai.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					TextLabel.TextSize = 13;
				else
					TextLabel.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					TextLabel.TextSize = 11;
				end;
				TextLabel.TextColor3 = Color3.fromRGB(235,238,242)
				TextLabel.TextTransparency = 0.20000000298023224
				TextLabel.Text = settings.title
				TextLabel.Size = UDim2.new(0, 153, 0, 13)
				TextLabel.Position = UDim2.new(0, 0, 0.05000000074505806, 0)
				TextLabel.BackgroundTransparency = 1
				TextLabel.TextXAlignment = Enum.TextXAlignment.Left
				TextLabel.BorderSizePixel = 0
				TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
				TextLabel.BackgroundColor3 = Color3.fromRGB(235,238,242)
				TextLabel.Parent = Slider

				local Drag = Instance.new('Frame')
				Drag.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Drag.AnchorPoint = Vector2.new(0.5, 1)
				Drag.BackgroundTransparency = 0.8999999761581421
				Drag.Position = UDim2.new(0.5, 0, 0.949999988079071, 0)
				Drag.Name = 'Drag'
				Drag.Size = UDim2.new(0, 207, 0, 4)
				Drag.BorderSizePixel = 0
				Drag.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Drag.Parent = Slider

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 12)
				UICorner.Parent = Drag

				local Fill = Instance.new('Frame')
				Fill.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Fill.AnchorPoint = Vector2.new(0, 0.5)
				Fill.BackgroundTransparency = 0.08
				Fill.Position = UDim2.new(0, 0, 0.5, 0)
				Fill.Name = 'Fill'
				Fill.Size = UDim2.new(0, 103, 0, 4)
				Fill.BorderSizePixel = 0
				Fill.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Fill.Parent = Drag

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 3)
				UICorner.Parent = Fill

				local UIGradient = Instance.new('UIGradient')
				UIGradient.Color = ColorSequence.new{
					ColorSequenceKeypoint.new(0, Color3.fromRGB(219,224,230)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(122,129,138))
				}
				UIGradient.Parent = Fill

				local Circle = Instance.new('Frame')
				Circle.AnchorPoint = Vector2.new(1, 0.5)
				Circle.Name = 'Circle'
				Circle.Position = UDim2.new(1, 0, 0.5, 0)
				Circle.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Circle.Size = UDim2.new(0, 6, 0, 6)
				Circle.BorderSizePixel = 0
				Circle.BackgroundColor3 = Color3.fromRGB(235,238,242)
				Circle.Parent = Fill

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 12)
				UICorner.Parent = Circle

				local Value = Instance.new('TextLabel')
				Value.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
				Value.TextColor3 = Color3.fromRGB(235,238,242)
				Value.TextTransparency = 0.20000000298023224
				Value.Text = '50'
				Value.Name = 'Value'
				Value.Size = UDim2.new(0, 42, 0, 13)
				Value.AnchorPoint = Vector2.new(1, 0)
				Value.Position = UDim2.new(1, 0, 0, 0)
				Value.BackgroundTransparency = 1
				Value.TextXAlignment = Enum.TextXAlignment.Right
				Value.BorderSizePixel = 0
				Value.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Value.TextSize = 10
				Value.BackgroundColor3 = Color3.fromRGB(235,238,242)
				Value.Parent = Slider

				function SliderManager:set_percentage(percentage: number,force: boolean?)
					local rounded_number = 0

					if settings.round_number then
						rounded_number = math.floor(percentage)
					else
						rounded_number = math.floor(percentage * 10) / 10
					end

					percentage = (percentage - settings.minimum_value) / (settings.maximum_value - settings.minimum_value)

					local slider_size = math.clamp(percentage, 0.02, 1) * Drag.Size.X.Offset
					local number_threshold = math.clamp(rounded_number, settings.minimum_value, settings.maximum_value)
					local changed=self._last_value~=number_threshold
					if not changed and not force then return false end
					self._last_value=number_threshold

					Library._config._flags[settings.flag] = number_threshold
					Value.Text = number_threshold

					if changed then TweenService:Create(Fill, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Size = UDim2.fromOffset(slider_size, Drag.Size.Y.Offset)
					}):Play() end

					settings.callback(number_threshold)
					return changed
				end

				function SliderManager:update(point)
					local width=Drag.AbsoluteSize.X;if width<=0 then width=Drag.Size.X.Offset end
					if width<=0 then return end
					local mouse_position = ((point and point.X or mouse.X) - Drag.AbsolutePosition.X) / width
					local percentage = settings.minimum_value + (settings.maximum_value - settings.minimum_value) * mouse_position

					self:set_percentage(percentage)
				end

				function SliderManager:input(event)
					local initial=self._last_value
					local begun=pointer:Begin(Slider,event,function(changed)self:update(changed.Position)end,function(reason)
						if reason~='unload' and not settings.ignoresaved and self._last_value~=initial then Config:save(game.GameId,Library._config)end
					end)
					if begun then self:update(event and event.Position)end
				end

				if Library:flag_type(settings.flag, 'number') then
					if not settings.ignoresaved then
						SliderManager:set_percentage(Library._config._flags[settings.flag]);
					else
						SliderManager:set_percentage(settings.value);
					end;
				else
					SliderManager:set_percentage(settings.value);
				end;

				ownedConnect(Slider.InputBegan,function(event)
					if event.UserInputType==Enum.UserInputType.MouseButton1 then SliderManager:input(event)end
				end)
				ownedConnect(Slider.MouseButton1Down,function()
					if pointer.active and pointer.active.control==Slider and pointer.active.input then return end
					SliderManager:input(nil)
				end)

				return SliderManager
			end

function ModuleManager:create_range_slider(settings: any)
    LayoutOrderModule = LayoutOrderModule + 1

    local RangeSliderManager = {
        min_value = settings.min_value or 1,
        max_value = settings.max_value or 2,
        min_thumb = nil,
        max_thumb = nil,
        fill = nil,
        drag = nil
    }

    if self._size == 0 then
        self._size = 11
    end

    self._size += 27

    if ModuleManager._state then
        Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
    end

    Options.Size = UDim2.new(1, -8, 0, self._size)

    local Slider = Instance.new('TextButton')
    Slider.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal);
    Slider.TextSize = 14;
    Slider.TextColor3 = Color3.fromRGB(0, 0, 0)
    Slider.BorderColor3 = Color3.fromRGB(0, 0, 0)
    Slider.Text = ''
    Slider.AutoButtonColor = false
    Slider.BackgroundTransparency = 1
    Slider.Name = 'RangeSlider'
    Slider.Size = UDim2.new(0, 207, 0, 22)
    Slider.BorderSizePixel = 0
    Slider.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    Slider.Parent = Options
    Slider.LayoutOrder = LayoutOrderModule

    local TextLabel = Instance.new('TextLabel')
    if GG.SelectedLanguage == "th" then
        TextLabel.FontFace = Font.new("rbxasset://fonts/families/NotoSansThai.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
        TextLabel.TextSize = 13;
    else
        TextLabel.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
        TextLabel.TextSize = 11;
    end;
    TextLabel.TextColor3 = Color3.fromRGB(235,238,242)
    TextLabel.TextTransparency = 0.20000000298023224
    TextLabel.Text = settings.title
    TextLabel.Size = UDim2.new(0, 153, 0, 13)
    TextLabel.Position = UDim2.new(0, 0, 0.05000000074505806, 0)
    TextLabel.BackgroundTransparency = 1
    TextLabel.TextXAlignment = Enum.TextXAlignment.Left
    TextLabel.BorderSizePixel = 0
    TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
    TextLabel.BackgroundColor3 = Color3.fromRGB(235,238,242)
    TextLabel.Parent = Slider

    local Drag = Instance.new('Frame')
    Drag.BorderColor3 = Color3.fromRGB(0, 0, 0)
    Drag.AnchorPoint = Vector2.new(0.5, 1)
    Drag.BackgroundTransparency = 0.8999999761581421
    Drag.Position = UDim2.new(0.5, 0, 0.949999988079071, 0)
    Drag.Name = 'Drag'
    Drag.Size = UDim2.new(0, 207, 0, 4)
    Drag.BorderSizePixel = 0
    Drag.BackgroundColor3 = Color3.fromRGB(184,190,198)
    Drag.Parent = Slider
    RangeSliderManager.drag = Drag

    local UICorner = Instance.new('UICorner')
    UICorner.CornerRadius = UDim.new(0, 12)
    UICorner.Parent = Drag

    local Fill = Instance.new('Frame')
    Fill.BorderColor3 = Color3.fromRGB(0, 0, 0)
    Fill.AnchorPoint = Vector2.new(0, 0.5)
    Fill.BackgroundTransparency = 0.08
    Fill.Position = UDim2.new(0, 0, 0.5, 0)
    Fill.Name = 'Fill'
    Fill.Size = UDim2.new(0, 0, 0, 4)
    Fill.BorderSizePixel = 0
    Fill.BackgroundColor3 = Color3.fromRGB(184,190,198)
    Fill.Parent = Drag
    RangeSliderManager.fill = Fill

    local UICornerFill = Instance.new('UICorner')
    UICornerFill.CornerRadius = UDim.new(0, 3)
    UICornerFill.Parent = Fill

    local UIGradient = Instance.new('UIGradient')
    UIGradient.Color = ColorSequence.new{
        ColorSequenceKeypoint.new(0, Color3.fromRGB(219,224,230)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(122,129,138))
    }
    UIGradient.Parent = Fill

    local MinThumb = Instance.new('Frame')
    MinThumb.AnchorPoint = Vector2.new(0.5, 0.5)
    MinThumb.Name = 'MinThumb'
    MinThumb.Position = UDim2.new(0, 0, 0.5, 0)
    MinThumb.BorderColor3 = Color3.fromRGB(0, 0, 0)
    MinThumb.Size = UDim2.new(0, 6, 0, 6)
    MinThumb.BorderSizePixel = 0
    MinThumb.BackgroundColor3 = Color3.fromRGB(235,238,242)
    MinThumb.Parent = Drag
    RangeSliderManager.min_thumb = MinThumb

    local MinCorner = Instance.new('UICorner')
    MinCorner.CornerRadius = UDim.new(0, 12)
    MinCorner.Parent = MinThumb

    local MaxThumb = Instance.new('Frame')
    MaxThumb.AnchorPoint = Vector2.new(0.5, 0.5)
    MaxThumb.Name = 'MaxThumb'
    MaxThumb.Position = UDim2.new(0, 0, 0.5, 0)
    MaxThumb.BorderColor3 = Color3.fromRGB(0, 0, 0)
    MaxThumb.Size = UDim2.new(0, 6, 0, 6)
    MaxThumb.BorderSizePixel = 0
    MaxThumb.BackgroundColor3 = Color3.fromRGB(235,238,242)
    MaxThumb.Parent = Drag
    RangeSliderManager.max_thumb = MaxThumb

    local MaxCorner = Instance.new('UICorner')
    MaxCorner.CornerRadius = UDim.new(0, 12)
    MaxCorner.Parent = MaxThumb

    local ValueDisplay = Instance.new('TextLabel')
    ValueDisplay.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
    ValueDisplay.TextColor3 = Color3.fromRGB(235,238,242)
    ValueDisplay.TextTransparency = 0.20000000298023224
    ValueDisplay.Text = string.format("%.3f, %.3f", RangeSliderManager.min_value, RangeSliderManager.max_value)
    ValueDisplay.Name = 'Value'
    ValueDisplay.Size = UDim2.new(0, 80, 0, 13)
    ValueDisplay.AnchorPoint = Vector2.new(1, 0)
    ValueDisplay.Position = UDim2.new(1, 0, 0, 0)
    ValueDisplay.BackgroundTransparency = 1
    ValueDisplay.TextXAlignment = Enum.TextXAlignment.Right
    ValueDisplay.BorderSizePixel = 0
    ValueDisplay.BorderColor3 = Color3.fromRGB(0, 0, 0)
    ValueDisplay.TextSize = 10
    ValueDisplay.BackgroundColor3 = Color3.fromRGB(235,238,242)
    ValueDisplay.Parent = Slider

    function RangeSliderManager:update_positions(with_animation)
        local changed=self._last_min~=self.min_value or self._last_max~=self.max_value
        if not changed then return end
        self._last_min,self._last_max=self.min_value,self.max_value

        local min_percent = (self.min_value - settings.minimum_value) / (settings.maximum_value - settings.minimum_value)
        local max_percent = (self.max_value - settings.minimum_value) / (settings.maximum_value - settings.minimum_value)
        
        min_percent = math.clamp(min_percent, 0, 1)
        max_percent = math.clamp(max_percent, 0, 1)
        
        if with_animation then

            TweenService:Create(self.min_thumb, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Position = UDim2.new(min_percent, 0, 0.5, 0)
            }):Play()
            
            TweenService:Create(self.max_thumb, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Position = UDim2.new(max_percent, 0, 0.5, 0)
            }):Play()
            
            TweenService:Create(self.fill, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Size = UDim2.new(max_percent - min_percent, 0, 1, 0),
                Position = UDim2.new(min_percent, 0, 0.5, 0)
            }):Play()
        else

            self.min_thumb.Position = UDim2.new(min_percent, 0, 0.5, 0)
            self.max_thumb.Position = UDim2.new(max_percent, 0, 0.5, 0)
            self.fill.Size = UDim2.new(max_percent - min_percent, 0, 1, 0)
            self.fill.Position = UDim2.new(min_percent, 0, 0.5, 0)
        end
        
        local rounded_min = settings.round_number and math.floor(self.min_value) or self.min_value
        local rounded_max = settings.round_number and math.floor(self.max_value) or self.max_value
        
        if settings.round_number then
            ValueDisplay.Text = string.format("%d, %d", rounded_min, rounded_max)
        else
            ValueDisplay.Text = string.format("%.3f, %.3f", rounded_min, rounded_max)
        end
        
        Library._config._flags[settings.flag.."_min"] = self.min_value
        Library._config._flags[settings.flag.."_max"] = self.max_value
        Config:save(game.GameId, Library._config)
        
        settings.callback(self.min_value, self.max_value)
    end

    local active_thumb = nil
    local is_dragging = false
    
    local on_input_changed
    local function on_input_began(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        
        local mouse_pos = mouse.X - Drag.AbsolutePosition.X
        local total_width = Drag.Size.X.Offset
        
        local min_pixel = (RangeSliderManager.min_value - settings.minimum_value) / (settings.maximum_value - settings.minimum_value) * total_width
        local max_pixel = (RangeSliderManager.max_value - settings.minimum_value) / (settings.maximum_value - settings.minimum_value) * total_width
        
        local min_dist = math.abs(mouse_pos - min_pixel)
        local max_dist = math.abs(mouse_pos - max_pixel)
        
        local chosen
        if min_dist < 15 and min_dist < max_dist then chosen='min'
        elseif max_dist < 15 then chosen='max' end
        if chosen then
            local begun=pointer:Begin(Slider,input,on_input_changed,function()
                active_thumb=nil;is_dragging=false
            end)
            if begun then active_thumb=chosen;is_dragging=true end
        end
    end
    
    on_input_changed=function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
        if not active_thumb then return end
        
        local mouse_pos = math.clamp(input.Position.X - Drag.AbsolutePosition.X, 0, Drag.Size.X.Offset)
        local percentage = mouse_pos / Drag.Size.X.Offset
        local new_value = settings.minimum_value + (settings.maximum_value - settings.minimum_value) * percentage
        
        if active_thumb == "min" then

            new_value = math.min(new_value, RangeSliderManager.max_value)
            new_value = math.max(new_value, settings.minimum_value)
            RangeSliderManager.min_value = new_value
        elseif active_thumb == "max" then

            new_value = math.max(new_value, RangeSliderManager.min_value)
            new_value = math.min(new_value, settings.maximum_value)
            RangeSliderManager.max_value = new_value
        end
        
        RangeSliderManager:update_positions(false)
    end
    
    ownedConnect(Slider.InputBegan,on_input_began)
    
    if Library:flag_type(settings.flag.."_min", 'number') then
        RangeSliderManager.min_value = Library._config._flags[settings.flag.."_min"]
        RangeSliderManager.max_value = Library._config._flags[settings.flag.."_max"] or settings.max_value
    end

    task.spawn(function()
        task.wait()
        RangeSliderManager:update_positions(true)
    end)

    return RangeSliderManager
end

			function ModuleManager:create_dropdown(settings: any)

				if not settings.Order then
					LayoutOrderModule = LayoutOrderModule + 1;
				end;

				local DropdownManager = {
					_state = false,
					_size = 0
				}
				local optionValues={}
				local function caption(value)
					if type(settings.format_label)=='function' then return tostring(settings.format_label(value)) end
					return (typeof(value)=='string' and value) or value.Name
				end

				if not settings.Order then
					if self._size == 0 then
						self._size = 11
					end

					self._size += 44
				end;

				if not settings.Order then
					if ModuleManager._state then
						Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
					end
					Options.Size = UDim2.new(1, -8, 0, self._size)
				end

				local Dropdown = Instance.new('TextButton')
				Dropdown.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
				Dropdown.TextColor3 = Color3.fromRGB(0, 0, 0)
				Dropdown.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Dropdown.Text = ''
				Dropdown.AutoButtonColor = false
				Dropdown.BackgroundTransparency = 1
				Dropdown.Name = 'Dropdown'
				Dropdown.Size = UDim2.new(0, 207, 0, 39)
				Dropdown.BorderSizePixel = 0
				Dropdown.TextSize = 14
				Dropdown.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
				Dropdown.Parent = Options

				if not settings.Order then
					Dropdown.LayoutOrder = LayoutOrderModule;
				else
					Dropdown.LayoutOrder = settings.OrderValue;
				end;

				if not Library._config._flags[settings.flag] then
					Library._config._flags[settings.flag] = {};
				end;

				local TextLabel = Instance.new('TextLabel')
				if GG.SelectedLanguage == "th" then
					TextLabel.FontFace = Font.new("rbxasset://fonts/families/NotoSansThai.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					TextLabel.TextSize = 13;
				else
					TextLabel.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal);
					TextLabel.TextSize = 11;
				end;
				TextLabel.TextColor3 = Color3.fromRGB(235,238,242)
				TextLabel.TextTransparency = 0.20000000298023224
				TextLabel.Text = settings.title
				TextLabel.Size = UDim2.new(0, 207, 0, 13)
				TextLabel.BackgroundTransparency = 1
				TextLabel.TextXAlignment = Enum.TextXAlignment.Left
				TextLabel.BorderSizePixel = 0
				TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
				TextLabel.BackgroundColor3 = Color3.fromRGB(235,238,242)
				TextLabel.Parent = Dropdown

				local Box = Instance.new('Frame')
				Box.ClipsDescendants = true
				Box.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Box.AnchorPoint = Vector2.new(0.5, 0)
				Box.BackgroundTransparency = 0.8999999761581421
				Box.Position = UDim2.new(0.5, 0, 1.2000000476837158, 0)
				Box.Name = 'Box'
				Box.Size = UDim2.new(0, 207, 0, 22)
				Box.BorderSizePixel = 0
				Box.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Box.Parent = TextLabel

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 4)
				UICorner.Parent = Box

				local Header = Instance.new('Frame')
				Header.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Header.AnchorPoint = Vector2.new(0.5, 0)
				Header.BackgroundTransparency = 1
				Header.Position = UDim2.new(0.5, 0, 0, 0)
				Header.Name = 'Header'
				Header.Size = UDim2.new(0, 207, 0, 22)
				Header.BorderSizePixel = 0
				Header.BackgroundColor3 = Color3.fromRGB(235,238,242)
				Header.Parent = Box

				local CurrentOption = Instance.new('TextLabel')
				CurrentOption.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
				CurrentOption.TextColor3 = Color3.fromRGB(235,238,242)
				CurrentOption.TextTransparency = 0.20000000298023224
				CurrentOption.Name = 'CurrentOption'
				CurrentOption.Size = UDim2.new(0, 161, 0, 13)
				CurrentOption.AnchorPoint = Vector2.new(0, 0.5)
				CurrentOption.Position = UDim2.new(0.04999988153576851, 0, 0.5, 0)
				CurrentOption.BackgroundTransparency = 1
				CurrentOption.TextXAlignment = Enum.TextXAlignment.Center
				CurrentOption.BorderSizePixel = 0
				CurrentOption.BorderColor3 = Color3.fromRGB(0, 0, 0)
				CurrentOption.TextSize = 10
				CurrentOption.BackgroundColor3 = Color3.fromRGB(235,238,242)
				CurrentOption.Parent = Header
				local UIGradient = Instance.new('UIGradient')
				UIGradient.Transparency = NumberSequence.new{
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.704, 0),
					NumberSequenceKeypoint.new(0.872, 0.36250001192092896),
					NumberSequenceKeypoint.new(1, 1)
				}
				UIGradient.Parent = CurrentOption

				local Arrow = Instance.new('TextLabel')
				Arrow.Text = "⇅"
				Arrow.FontFace = Font.new(
					'rbxasset://fonts/families/GothamSSm.json',
					Enum.FontWeight.SemiBold
				)
				Arrow.TextSize = 10
				Arrow.TextColor3 = Color3.fromRGB(235,238,242)
				Arrow.BackgroundTransparency = 1
				Arrow.Size = UDim2.new(0, 10, 0, 10)
				Arrow.Position = UDim2.new(0.91, 0, 0.5, 0)
				Arrow.AnchorPoint = Vector2.new(0, 0.5)
				Arrow.Parent = Header

				local Options = Instance.new('ScrollingFrame')
				Options.ScrollBarImageColor3 = Color3.fromRGB(0, 0, 0)
				Options.Active = true
				Options.ScrollBarImageTransparency = 1
				Options.AutomaticCanvasSize = Enum.AutomaticSize.XY
				Options.ScrollBarThickness = 0
				Options.Name = 'Options'
				Options.Size = UDim2.new(0, 207, 0, 0)
				Options.BackgroundTransparency = 1
				Options.Position = UDim2.new(0, 0, 1, 0)
				Options.BackgroundColor3 = Color3.fromRGB(235,238,242)
				Options.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Options.BorderSizePixel = 0
				Options.CanvasSize = UDim2.new(0, 0, 0.5, 0)
				Options.Parent = Box

				local UIListLayout = Instance.new('UIListLayout')
				UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
				UIListLayout.Parent = Options

				local UIPadding = Instance.new('UIPadding')
				UIPadding.PaddingTop = UDim.new(0, -1)
				UIPadding.PaddingLeft = UDim.new(0, 8)
				UIPadding.Parent = Options

				local UIListLayout = Instance.new('UIListLayout')
				UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
				UIListLayout.Parent = Box

				function DropdownManager:update(option: string)
					-- Captions are presentation only. Native callbacks/config keep stable IDs.
					if type(settings.format_label)=='function' then
						local entries=Library._config._flags[settings.flag]
						if settings.multi_dropdown then
							if type(entries)~='table'then entries={}end
							local shown={};for _,id in ipairs(entries)do shown[#shown+1]=caption(id)end
							CurrentOption.Text=table.concat(shown,', ')
							Library._config._flags[settings.flag]=entries
						else CurrentOption.Text=caption(option);Library._config._flags[settings.flag]=option end
						for _,object in Options:GetChildren()do
							if object.Name=='Option'then
								local id=optionValues[object]
								local chosen=settings.multi_dropdown and table.find(entries,id)~=nil or not settings.multi_dropdown and id==option
								object.TextTransparency=chosen and .2 or .6
							end
						end
						Config:save(game.GameId,Library._config);settings.callback(option);return
					end

					if settings.multi_dropdown then
						if settings.touch_safe then
							local entries = Library._config._flags[settings.flag]
							if type(entries) ~= 'table' then entries = {} end
							CurrentOption.Text = table.concat(entries, ', ')
							for _, object in Options:GetChildren() do
								if object.Name == 'Option' then
									object.TextTransparency = table.find(entries, object.Text) and 0.2 or 0.6
								end
							end
							Library._config._flags[settings.flag] = entries
						else

						if not Library._config._flags[settings.flag] then
							Library._config._flags[settings.flag] = {};
						end;

						local CurrentTargetValue = nil;

						if #Library._config._flags[settings.flag] > 0 then

							CurrentTargetValue = convertTableToString(Library._config._flags[settings.flag]);

						end;

						local selected = {}

						if CurrentTargetValue then
							for value in string.gmatch(CurrentTargetValue, "([^,]+)") do

								local trimmedValue = value:match("^%s*(.-)%s*$")

								if trimmedValue ~= "Label" then
									table.insert(selected, trimmedValue)
								end
							end
						else
							for value in string.gmatch(CurrentOption.Text, "([^,]+)") do

								local trimmedValue = value:match("^%s*(.-)%s*$")

								if trimmedValue ~= "Label" then
									table.insert(selected, trimmedValue)
								end
							end
						end;

						local CurrentTextGet = convertStringToTable(CurrentOption.Text);

						optionSkibidi = "nil";
						if typeof(option) ~= 'string' then
							optionSkibidi = option.Name;
						else
							optionSkibidi = option;
						end;

						local found = false
						for i, v in pairs(CurrentTextGet) do
							if v == optionSkibidi then
								table.remove(CurrentTextGet, i);
								break;
							end
						end

						CurrentOption.Text = table.concat(selected, ", ")
						local OptionsChild = {}

						for _, object in Options:GetChildren() do
							if object.Name == "Option" then
								table.insert(OptionsChild, object.Text)
								if table.find(selected, object.Text) then
									object.TextTransparency = 0.2
								else
									object.TextTransparency = 0.6
								end
							end
						end

						CurrentTargetValue = convertStringToTable(CurrentOption.Text);

						for _, v in CurrentTargetValue do
							if not table.find(OptionsChild, v) and table.find(selected, v) then
								table.remove(selected, _)
							end;
						end;

						CurrentOption.Text = table.concat(selected, ", ");

						Library._config._flags[settings.flag] = convertStringToTable(CurrentOption.Text);
						end
					else

						CurrentOption.Text = (typeof(option) == "string" and option) or option.Name
						for _, object in Options:GetChildren() do
							if object.Name == "Option" then

								if object.Text == CurrentOption.Text then
									object.TextTransparency = 0.2
								else
									object.TextTransparency = 0.6
								end
							end
						end
						Library._config._flags[settings.flag] = option
					end

					Config:save(game.GameId, Library._config)

					settings.callback(option)
				end

				local CurrentDropSizeState = 0;

				function DropdownManager:unfold_settings()
					self._state = not self._state

					if self._state then

						ModuleManager._multiplier += self._size
						CurrentDropSizeState = self._size

						TweenService:Create(Module, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.new(1, -8, 0, 93 + ModuleManager._size + ModuleManager._multiplier)
						}):Play()

						TweenService:Create(Module.Options, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.new(1, -8, 0, ModuleManager._size + ModuleManager._multiplier)
						}):Play()

						TweenService:Create(Dropdown, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.fromOffset(207, 39 + self._size)
						}):Play()

						TweenService:Create(Box, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.fromOffset(207, 22 + self._size)
						}):Play()

						TweenService:Create(Arrow, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Rotation = 180
						}):Play()
					else

						ModuleManager._multiplier -= self._size
						CurrentDropSizeState = 0

						TweenService:Create(Module, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.new(1, -8, 0, 93 + ModuleManager._size + ModuleManager._multiplier)
						}):Play()

						TweenService:Create(Module.Options, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.new(1, -8, 0, ModuleManager._size + ModuleManager._multiplier)
						}):Play()

						TweenService:Create(Dropdown, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.fromOffset(207, 39)
						}):Play()

						TweenService:Create(Box, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.fromOffset(207, 22)
						}):Play()

						TweenService:Create(Arrow, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Rotation = 0
						}):Play()
					end
				end

				if #settings.options > 0 then
					DropdownManager._size = 3

					for index, value in settings.options do
						local Option = Instance.new('TextButton')
						Option.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
						Option.Active = settings.touch_safe == true
						Option.TextTransparency = 0.6000000238418579
						Option.AnchorPoint = Vector2.new(0, 0.5)
						Option.TextSize = 10
						Option.Size = UDim2.new(0, 186, 0, 16)
						Option.TextColor3 = Color3.fromRGB(235,238,242)
						Option.BorderColor3 = Color3.fromRGB(0, 0, 0)
						Option.Text = caption(value);optionValues[Option]=value
						Option.AutoButtonColor = false
						Option.Name = 'Option'
						Option.BackgroundTransparency = 1
						Option.TextXAlignment = Enum.TextXAlignment.Left
						Option.Selectable = false
						Option.Position = UDim2.new(0.04999988153576851, 0, 0.34210526943206787, 0)
						Option.BorderSizePixel = 0
						Option.BackgroundColor3 = Color3.fromRGB(235,238,242)
						Option.Parent = Options

						local UIGradient = Instance.new('UIGradient')
						UIGradient.Transparency = NumberSequence.new{
							NumberSequenceKeypoint.new(0, 0),
							NumberSequenceKeypoint.new(0.704, 0),
							NumberSequenceKeypoint.new(0.872, 0.36250001192092896),
							NumberSequenceKeypoint.new(1, 1)
						}
						UIGradient.Parent = Option

						ownedConnect(settings.touch_safe and Option.Activated or Option.MouseButton1Click,function()
							if not Library._config._flags[settings.flag] then
								Library._config._flags[settings.flag] = {};
							end;

							if settings.multi_dropdown then
								if table.find(Library._config._flags[settings.flag], value) then
									Library:remove_table_value(Library._config._flags[settings.flag], value)
								else
									table.insert(Library._config._flags[settings.flag], value)
								end
							end

							DropdownManager:update(value)
						end)

						if index > settings.maximum_options then
							continue
						end

						DropdownManager._size += 16
						Options.Size = UDim2.fromOffset(207, DropdownManager._size)
					end
				end

				function DropdownManager:New(value)
					Dropdown:Destroy(true);
					value.OrderValue = Dropdown.LayoutOrder
					ModuleManager._multiplier -= CurrentDropSizeState
					return ModuleManager:create_dropdown(value)
				end;

				if Library:flag_type(settings.flag, 'string') then
					DropdownManager:update(Library._config._flags[settings.flag])
				else
					DropdownManager:update(settings.options[1])
				end

				ownedConnect(settings.touch_safe and Dropdown.Activated or Dropdown.MouseButton1Click,function()
					DropdownManager:unfold_settings()
				end)

				return DropdownManager
			end

			function ModuleManager:create_feature(settings)

				local checked = false;

				LayoutOrderModule = LayoutOrderModule + 1

				if self._size == 0 then
					self._size = 11
				end

				self._size += 20

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size);
				end

				Options.Size = UDim2.new(1, -8, 0, self._size);

				local FeatureContainer = Instance.new("Frame")
				FeatureContainer.Size = UDim2.new(0, 207, 0, 16)
				FeatureContainer.BackgroundTransparency = 1
				FeatureContainer.Parent = Options
				FeatureContainer.LayoutOrder = LayoutOrderModule

				local UIListLayout = Instance.new("UIListLayout")
				UIListLayout.FillDirection = Enum.FillDirection.Horizontal
				UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
				UIListLayout.Parent = FeatureContainer

				local FeatureButton = Instance.new("TextButton")
				FeatureButton.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal);
				FeatureButton.TextSize = 11;
				FeatureButton.Size = UDim2.new(1, -35, 0, 16)
				FeatureButton.BackgroundColor3 = Color3.fromRGB(25,27,30)
				FeatureButton.TextColor3 = Color3.fromRGB(224,228,234)
				FeatureButton.Text = "    " .. settings.title or "    " .. "Feature"
				FeatureButton.AutoButtonColor = false
				FeatureButton.TextXAlignment = Enum.TextXAlignment.Left
				FeatureButton.TextTransparency = 0.2
				FeatureButton.Parent = FeatureContainer

				local RightContainer = Instance.new("Frame")
				RightContainer.Size = UDim2.new(0, 45, 0, 16)
				RightContainer.BackgroundTransparency = 1
				RightContainer.Parent = FeatureContainer

				local RightLayout = Instance.new("UIListLayout")
				RightLayout.Padding = UDim.new(0.1, 0)
				RightLayout.FillDirection = Enum.FillDirection.Horizontal
				RightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
				RightLayout.SortOrder = Enum.SortOrder.LayoutOrder
				RightLayout.Parent = RightContainer

				local KeybindBox = Instance.new("TextLabel")
				KeybindBox.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal);
				KeybindBox.Size = UDim2.new(0, 15, 0, 15)
				KeybindBox.BackgroundColor3 = Color3.fromRGB(184,190,198)
				KeybindBox.TextColor3 = Color3.fromRGB(235,238,242)
				KeybindBox.TextSize = 11
				KeybindBox.BackgroundTransparency = 1
				KeybindBox.LayoutOrder = 2;
				KeybindBox.Parent = RightContainer

				local KeybindButton = Instance.new("TextButton")
				KeybindButton.Size = UDim2.new(1, 0, 1, 0)
				KeybindButton.BackgroundTransparency = 1
				KeybindButton.TextTransparency = 1
				KeybindButton.Parent = KeybindBox

				local CheckboxCorner = Instance.new("UICorner", KeybindBox)
				CheckboxCorner.CornerRadius = UDim.new(0, 3)

				local UIStroke = Instance.new("UIStroke", KeybindBox)
				UIStroke.Color = Color3.fromRGB(184,190,198)
				UIStroke.Thickness = 1
				UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

				if not Library._config._flags then
					Library._config._flags = {}
				end

				if not Library._config._flags[settings.flag] then
					Library._config._flags[settings.flag] = {
						checked = false,
						BIND = settings.default or "Unknown"
					}
				end

				checked = Library._config._flags[settings.flag].checked
				KeybindBox.Text = Library._config._flags[settings.flag].BIND

				if KeybindBox.Text == "Unknown" then
					KeybindBox.Text = "...";
				end;

				local UseF_Var = nil;

				if not settings.disablecheck then
					local Checkbox = Instance.new("TextButton")
					Checkbox.Size = UDim2.new(0, 15, 0, 15)
					Checkbox.BackgroundColor3 = checked and Color3.fromRGB(184,190,198) or Color3.fromRGB(25,27,30)
					Checkbox.Text = ""
					Checkbox.Parent = RightContainer
					Checkbox.LayoutOrder = 1;

					local UIStroke = Instance.new("UIStroke", Checkbox)
					UIStroke.Color = Color3.fromRGB(184,190,198)
					UIStroke.Thickness = 1
					UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

					local CheckboxCorner = Instance.new("UICorner")
					CheckboxCorner.CornerRadius = UDim.new(0, 3)
					CheckboxCorner.Parent = Checkbox

					local function toggleState()
						checked = not checked
						Checkbox.BackgroundColor3 = checked and Color3.fromRGB(184,190,198) or Color3.fromRGB(25,27,30)
						Library._config._flags[settings.flag].checked = checked
						Config:save(game.GameId, Library._config)
						if settings.callback then
							settings.callback(checked)
						end
					end

					UseF_Var = toggleState

					ownedConnect(Checkbox.MouseButton1Click,toggleState)

				else

					UseF_Var = function()
						settings.button_callback();
					end;

				end;

				local function captureFeatureKey()
					KeybindBox.Text = "..."
					local inputConnection
					inputConnection = ownedConnect(game:GetService("UserInputService").InputBegan,function(input, gameProcessed)
						if gameProcessed then return end
						if input.UserInputType == Enum.UserInputType.Keyboard then
							local newKey = input.KeyCode.Name
							Library._config._flags[settings.flag].BIND = newKey
							if newKey ~= "Unknown" then
								KeybindBox.Text = newKey;
							end;
							Config:save(game.GameId, Library._config)
							inputConnection:Disconnect()
						elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
							Library._config._flags[settings.flag].BIND = "Unknown"
							KeybindBox.Text = "..."
							Config:save(game.GameId, Library._config)
							inputConnection:Disconnect()
						end
					end)
					Connections["keybind_input_" .. settings.flag] = inputConnection
				end

				owner.keyCaptures = owner.keyCaptures or {}
				owner.keyCaptures[settings.flag] = captureFeatureKey
				ownedConnect(KeybindButton.MouseButton1Click,captureFeatureKey)

				local keyPressConnection
				keyPressConnection = ownedConnect(game:GetService("UserInputService").InputBegan,function(input, gameProcessed)
					if gameProcessed then return end
					if input.UserInputType == Enum.UserInputType.Keyboard then
						if input.KeyCode.Name == Library._config._flags[settings.flag].BIND then
							UseF_Var();
						end
					end
				end)
				Connections["keybind_press_" .. settings.flag] = keyPressConnection

				ownedConnect(FeatureButton.MouseButton1Click,function()
					if settings.button_callback then
						settings.button_callback()
					end
				end)

				if not settings.disablecheck then
					settings.callback(checked);
				end;

				return FeatureContainer
			end                    

			return ModuleManager
		end

		return TabManager
	end

	Connections['library_visiblity'] = ownedConnect(UserInputService.InputBegan,function(input: InputObject, process: boolean)
		if process or input.UserInputType~=Enum.UserInputType.Keyboard then return end
        if runtime.MenuInputAllowed and not runtime.MenuInputAllowed() then return end
        if input.KeyCode ~= (runtime.MenuKey and runtime.MenuKey() or Enum.KeyCode.RightControl) then
			return
		end

		self._ui_open = not self._ui_open
		self:change_visiblity(self._ui_open)
	end)

	ownedConnect(self._ui.Container.Handler.Minimize.MouseButton1Click,function()
		self._ui_open = not self._ui_open
		self:change_visiblity(self._ui_open)
	end)

	return self
end

 Library.Owner=owner;Library.NativeConnections=Connections;Library.NotificationContainer=NotificationContainer;Library.PointerDrag=pointer
 function Library:Destroy()
  if owner.dead then return end;owner.dead=true
  pointer:Destroy()
  for _,connection in ipairs(owner.connections) do pcall(function() connection:Disconnect() end) end
  for _,thread in ipairs(owner.threads) do pcall(runtime.task.cancel,thread) end
  for index=#owner.instances,1,-1 do pcall(function() owner.instances[index]:Destroy() end) end
  for effect,value in pairs(effects) do if effect.Parent then pcall(function() effect.Enabled=value end) end end
 end
 return Library
end

end
return {start=requireBundled("sterling_main"),bindings=requireBundled("ui/sterling_bindings")}
end)()
return hub.start(hub.bindings())
