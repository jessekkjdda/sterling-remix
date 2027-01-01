local createVisualSelector=require('./visual_selector')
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
