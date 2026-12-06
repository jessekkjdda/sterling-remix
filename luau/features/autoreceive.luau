-- Hitbox-driven receive. The game owns the receive animation, cooldown and Interact call.
local createNative=require('./receive_native')
return function(runtime)
    return function(context)
        local services,ui,player=context.S,context.ui,context.LP
        local storage,run,collection=services.ReplicatedStorage,services.RunService,services.CollectionService
        local native=createNative(runtime)(context)
        local enabled,stepping,warned,generation=false,false,false,0
        local entries,hits={},{};local serial=0;local hitConnection
        local maid=context.Maid.new()
        ui.registerNotify('autoreceive','Auto Receive')
        local function notify(message) ui.notify(message,5,'autoreceive') end
        local function grounded(character)
            local hum=character and character:FindFirstChildOfClass('Humanoid')
            if not hum or hum.Health<=0 or hum.Jump then return false end
            local state=hum:GetState()
            return hum.FloorMaterial~=runtime.Enum.Material.Air
                and state~=runtime.Enum.HumanoidStateType.Jumping and state~=runtime.Enum.HumanoidStateType.Freefall
        end
        local function collect()
            local balls,seen={},{}
            -- The native controller tags a ball before parenting/naming it. Sampling its
            -- live collection also catches spawns renamed after Workspace.ChildAdded.
            for _,ball in ipairs(collection:GetTagged('Ball')) do
                if ball:IsA('Model') and ball.Parent and ball.Name:match('^CLIENT_BALL_%d+$') then
                    balls[#balls+1]=ball;seen[ball]=true
                    if not entries[ball] then entries[ball]={handled=false,id=ball:GetAttribute('ServerId')} end
                end
            end
            for ball,entry in pairs(entries) do
                if not seen[ball] then
                    if entry.id~=nil then hits[entry.id]=nil end
                    entries[ball]=nil
                end
            end
            return balls
        end
        local function hit(ball,count)
            local id=ball:GetAttribute('ServerId');local event=id~=nil and hits[id] or nil
            -- LastHitTeam is the game's authoritative rally field. It is global,
            -- so only apply it directly when exactly one native ball is present.
            if count==1 then
                local team=storage:GetAttribute('LastHitTeam')
                local hitter=storage:GetAttribute('LastHitter')
                local timestamp=storage:GetAttribute('LastHitTimestamp')
                if type(team)=='string' and team~='' then
                    local actor=type(hitter)=='string' and services.Players:FindFirstChild(hitter) or nil
                    -- Attribute replication is not atomic. Wait if the hitter and team
                    -- describe different teams instead of acting on a stale enemy flag.
                    if actor and actor.Team and actor.Team.Name~=team then return nil end
                    if event and event.pending then
                        if team==event.team and hitter==event.hitter then event.pending=false
                        elseif event.team==player.Team.Name then return event.team,event.serial,event.hitter end
                    end
                    if event and timestamp==event.observedStamp and hitter~=event.hitter then
                        return event.team,event.serial,event.hitter
                    end
                    return team,timestamp,hitter
                end
                local serving=storage:GetAttribute('ServedByTeam')
                if type(serving)=='string' and serving~='' then
                    return serving,timestamp,storage:GetAttribute('ServedByPlayer')
                end
                if event then return event.team,event.serial,event.hitter end
                return nil
            end
            -- Multiple balls must be associated with the actual BallTouched ServerId;
            -- never copy another ball's global team attribute onto them.
            if event then return event.team,event.serial,event.hitter end
            return nil
        end
        local function touched(hitter,ballId)
            if ballId==nil then return end
            serial+=1
            local team,name
            local ok=pcall(function()
                if hitter and hitter:IsA('Player') then team=hitter.Team;name=hitter.Name end
            end)
            hits[ballId]={team=ok and team and team.Name or nil,hitter=name,serial=serial,observedStamp=storage:GetAttribute('LastHitTimestamp'),pending=true}
        end
        local function bindHits()
            if hitConnection and hitConnection.Connected then return end
            local remote=context.knit.remote('BallService','RE','BallTouched')
            if remote and remote.Parent and remote.OnClientEvent then
                hitConnection=remote.OnClientEvent:Connect(touched);maid:Give(hitConnection)
            end
        end
        local function receive()
            local remote=context.knit.remote('BallService','RE','DoMove')
            local fire=context.env.firesignal
            if not remote or not remote.Parent or type(fire)~='function' then return false end
            -- IsAlreadyHit=false and IgnoreServer=false preserve the native server send.
            fire(remote.OnClientEvent,native.move,false,false)
            local emotes=context.knit.remote('AnimationService','RE','StopAllEmotes')
            if emotes and emotes.Parent then pcall(fire,emotes.OnClientEvent) end
            return true
        end
        local function frame()
            local cycle=generation;bindHits()
            local character,team=player.Character,player.Team
            if not team or not grounded(character) then return end
            if storage:GetAttribute('IsBallInPlay')==false then return end
            local balls=collect();if #balls==0 then return end
            if not native.ready(character) or not enabled or cycle~=generation then return end
            local contacts=native.contacts(character,balls)
            if not contacts or not enabled or cycle~=generation then return end
            local inside={};for _,ball in ipairs(contacts) do inside[ball]=true end
            for _,ball in ipairs(balls) do
                local entry=entries[ball]
                local lastTeam,stamp,lastHitter=hit(ball,#balls)
                local id=ball:GetAttribute('ServerId')
                if entry.id~=id or entry.team~=lastTeam or entry.stamp~=stamp or entry.hitter~=lastHitter then
                    entry.id=id;entry.team=lastTeam;entry.stamp=stamp;entry.hitter=lastHitter;entry.handled=false
                end
                if not inside[ball] then entry.handled=false
                elseif lastTeam==nil or lastTeam==team.Name or lastHitter==player.Name then
                    -- An ambiguous/own ball in the same volume could be selected first by
                    -- the game's native query. Do not start an action that might hit it.
                    return
                end
            end
            -- One native action selects the first contact, not every ball in the volume.
            local target=contacts[1];local entry=target and entries[target]
            if not entry or entry.handled or not enabled or cycle~=generation or not native.canInteract(target) then return end
            if receive() then entry.handled=true end
        end
        local function step()
            if not enabled or stepping then return end
            stepping=true;local ok,message=pcall(frame);stepping=false
            if not ok and not warned and enabled then warned=true;notify('Auto Receive: '..tostring(message)) end
        end
        local function reset() generation+=1;table.clear(entries);table.clear(hits);native.close() end
        local function stop()
            enabled=false;generation+=1;maid:Clean();hitConnection=nil;reset()
        end
        local function start()
            if enabled then return end
            enabled=true;generation+=1;warned=false
            bindHits()
            maid:Give(player.CharacterAdded:Connect(reset))
            maid:Give(run.Heartbeat:Connect(step))
            if type(context.env.firesignal)~='function' then notify('Your executor has no firesignal, so Auto Receive cannot fire.') end
        end
        context.maid:Give(stop)
        local group=ui.group('Main','Auto Receive','Left')
        local toggle=group:AddToggle('autoreceive',{text='Auto Receive',tip='Receive opposing-team balls when they enter the current hitbox',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddKeybind('autoreceivekey',{text='Toggle key',tip='Press to switch Auto Receive on or off',default='X',callback=function()
            toggle:SetValue(not toggle.Value);ui.notify('Auto Receive '..(toggle.Value and 'ON' or 'OFF'),2,'autoreceive')
        end})
    end
end
