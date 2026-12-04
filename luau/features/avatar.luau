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
