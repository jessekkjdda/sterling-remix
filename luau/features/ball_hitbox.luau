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
