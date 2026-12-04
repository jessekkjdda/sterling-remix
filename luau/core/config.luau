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
