-- Initializer 662; helpers 1560-1571 and 5840-5844.
return function(runtime)
    return function(context)
        local ui,workspace,run=context.ui,context.S.Workspace,context.S.RunService
        local pattern,boxName='^CLIENT_BALL_%d+$','HITBOX.BALL'
        local palette={}
        for _,entry in {{'Invisible',255,255,255,1},{'White',255,255,255,.3},{'Green',0,255,0,.3},{'Blue',0,0,255,.3},
            {'Red',255,0,0,.3},{'Yellow',255,255,0,.3},{'Purple',128,0,128,.3},{'Orange',255,165,0,.3},{'Pink',255,105,180,.3}} do
            palette[entry[1]]={runtime.Color3.fromRGB(entry[2],entry[3],entry[4]),entry[5]}
        end
        local state={enabled=false,size=5,color='Blue'};local entries={};local maid=context.Maid.new()
        local function style(box)
            local value=palette[state.color] or palette.Blue
            box.Color=value[1];box.Transparency=value[2];box.Size=runtime.Vector3.new(2,2,2)*state.size
        end
        local function remove(model)
            local entry=entries[model]
            if not entry then return end
            entries[model]=nil
            if entry.box and entry.box.Parent then
                if entry.adopted then pcall(function()
                    entry.box.Size=entry.orig.Size;entry.box.Color=entry.orig.Color;entry.box.Transparency=entry.orig.Transparency
                end) else entry.box:Destroy() end
            end
        end
        local function firstPart(model)
            for _,object in ipairs(model:GetDescendants()) do if object:IsA('BasePart') and object.Name~=boxName then return object end end
            return nil
        end
        local function attach(model)
            if entries[model] or not model.Parent then return end
            local existing=model:FindFirstChild(boxName)
            if existing then
                entries[model]={box=existing,adopted=true,orig={Size=existing.Size,Color=existing.Color,Transparency=existing.Transparency}}
                style(existing);return
            end
            local part=firstPart(model)
            if not part then return end
            local box=runtime.Instance.new('Part');box.Name=boxName;box.Shape=runtime.Enum.PartType.Ball
            box.Anchored=true;box.CanCollide=false;box.Material=runtime.Enum.Material.ForceField;box.CFrame=part.CFrame
            style(box);box.Parent=model;entries[model]={box=box,part=part}
        end
        local function retry(model)
            runtime.task.spawn(function()
                for _=1,20 do
                    if not model.Parent or not state.enabled then break end
                    attach(model)
                    if entries[model] then break end
                    runtime.task.wait(.05)
                end
            end)
        end
        local function restyle()
            for _,entry in pairs(entries) do if entry.box and entry.box.Parent then style(entry.box) end end
        end
        local function stop()
            state.enabled=false;maid:Clean();for model in pairs(entries) do remove(model) end
        end
        local function start()
            if state.enabled then return end
            state.enabled=true
            for _,model in ipairs(workspace:GetChildren()) do if model:IsA('Model') and model.Name:match(pattern) then retry(model) end end
            maid:Give(workspace.ChildAdded:Connect(function(model) if model:IsA('Model') and model.Name:match(pattern) then retry(model) end end))
            maid:Give(workspace.ChildRemoved:Connect(function(model) if entries[model] then remove(model) end end))
            maid:Give(run.RenderStepped:Connect(function()
                if next(entries)==nil then return end
                for model,entry in pairs(entries) do
                    local part,box=entry.part,entry.box
                    if part and box then
                        if part.Parent and box.Parent then if box.CFrame~=part.CFrame then box.CFrame=part.CFrame end else remove(model) end
                    end
                end
            end))
        end
        context.maid:Give(stop)
        local group=ui.group('Main','Hitbox Settings','Right')
        local toggle=group:AddToggle('hitboxenable',{text='Enable Hitbox',tip='Turn Hitbox ON/OFF',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddSlider('hitboxsize',{text='Hitbox Size',tip='Reach in studs, the server refuses anything past 20',default=5,min=0,max=20,step=.1,
            callback=function(value) state.size=value;restyle() end})
        group:AddDropdown('hitboxcolor',{text='Hitbox Color',values={'Invisible','White','Green','Blue','Red','Yellow','Purple','Orange','Pink'},default='Blue',
            callback=function(value) state.color=value;restyle() end})
        group:AddButton({text='Remove Hitboxes',label='Remove Hitboxes',callback=function() toggle:SetValue(false) end})
    end
end
