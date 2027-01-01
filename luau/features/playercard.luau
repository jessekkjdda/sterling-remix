local createVisualSelector=require('./visual_selector')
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
