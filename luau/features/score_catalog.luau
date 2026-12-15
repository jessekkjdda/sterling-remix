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
