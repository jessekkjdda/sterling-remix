local createVisualSelector=require('./visual_selector')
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
