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
