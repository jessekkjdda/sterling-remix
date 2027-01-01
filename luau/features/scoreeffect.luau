-- Initializer 605; helpers 1273-1291, 5666-5681 and 7987-7992.
local createCatalog=require('./score_catalog')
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
