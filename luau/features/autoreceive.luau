-- Predictive preparation and continuous contacts through the selected native receive action.
local createNative=require('./receive_native')
return function(runtime)
    return function(context)
        local services,ui,player=context.S,context.ui,context.LP
        local storage,run,collection=services.ReplicatedStorage,services.RunService,services.CollectionService
        local native=createNative(runtime)(context)
        local enabled,stepping,warned,generation=false,false,false,0
        local entries,hits={},{};local serial=0;local hitConnection
        local power=1;local active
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
                    if not entries[ball] then entries[ball]={handled=false,id=ball:GetAttribute('ServerId'),revision=0} end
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
        local function refresh(ball,count)
            local entry=entries[ball];if not entry then return nil end
            local lastTeam,stamp,lastHitter=hit(ball,count)
            local id=ball:GetAttribute('ServerId');local event=id~=nil and hits[id] or nil
            local eventSerial=event and event.serial
            local changed=entry.id~=id or entry.team~=lastTeam or entry.stamp~=stamp or entry.hitter~=lastHitter
            local newEvent=entry.eventSerial~=eventSerial
            local acknowledgment=not newEvent and entry.awaitingStamp and event
                and lastTeam==event.team and lastHitter==event.hitter
            if newEvent then entry.eventSerial=eventSerial;entry.awaitingStamp=event~=nil end
            if acknowledgment and stamp~=event.serial and stamp~=event.observedStamp then entry.awaitingStamp=false end
            if changed or newEvent then
                entry.id=id;entry.team=lastTeam;entry.stamp=stamp;entry.hitter=lastHitter
                if not acknowledgment then
                    entry.handled=false;entry.revision+=1;native.invalidate(ball)
                end
            end
            return entry
        end
        local function touched(hitter,ballId)
            if ballId==nil then return end
            serial+=1
            local team,name
            local ok=pcall(function()
                if hitter and hitter:IsA('Player') then team=hitter.Team;name=hitter.Name end
            end)
            hits[ballId]={team=ok and team and team.Name or nil,hitter=name,serial=serial,observedStamp=storage:GetAttribute('LastHitTimestamp'),pending=true}
            for ball,entry in pairs(entries) do
                if entry.id==ballId then
                    native.invalidate(ball)
                    if name==player.Name then
                        entry.handled=true
                        if active and active.ball==ball then active.confirmed=true end
                    end
                end
            end
        end
        local function bindHits()
            if hitConnection and hitConnection.Connected then return end
            local remote=context.knit.remote('BallService','RE','BallTouched')
            if remote and remote.Parent and remote.OnClientEvent then
                hitConnection=remote.OnClientEvent:Connect(touched);maid:Give(hitConnection)
            end
        end
        local function cancelActive()
            if active then native.cancel(active);active=nil end
        end
        local function stopEmotes(ticket)
            if not ticket.accepted or ticket.emotesStopped then return end
            ticket.emotesStopped=true
            local fire=context.env.firesignal
            local emotes=context.knit.remote('AnimationService','RE','StopAllEmotes')
            if type(fire)=='function' and emotes and emotes.Parent then pcall(fire,emotes.OnClientEvent) end
        end
        local function frame(delta)
            local cycle=generation;bindHits()
            local character,team=player.Character,player.Team
            if not team or not grounded(character) or storage:GetAttribute('IsBallInPlay')==false then cancelActive();return end
            local balls=collect();if #balls==0 then cancelActive();return end
            if not enabled or cycle~=generation then return end
            for _,ball in ipairs(balls) do refresh(ball,#balls) end
            local contacts,forecasts=native.candidates(character,balls,delta)
            if not contacts or not enabled or cycle~=generation then return end
            local inside={};for _,ball in ipairs(contacts) do inside[ball]=true end
            local blocked=false
            for _,ball in ipairs(balls) do
                local entry=entries[ball]
                if not inside[ball] then entry.handled=false
                elseif entry.team==nil or entry.team==team.Name or entry.hitter==player.Name then
                    blocked=true
                end
            end
            if active then
                stopEmotes(active)
                local entry=entries[active.ball]
                if active.context and active.context.IsHit and not active.observedHit then
                    active.observedHit=true
                    if entry and entry.revision==active.revision then entry.handled=true end
                end
                if not entry or entry.team==team.Name or entry.hitter==player.Name then native.cancel(active) end
                if active.done then
                    if active.error and not warned then warned=true;notify('Auto Receive: '..active.error) end
                    active=nil
                else return end
            end
            if blocked or not native.ready(character) or not enabled or cycle~=generation then return end
            local target
            for _,ball in ipairs(contacts) do
                local entry=entries[ball]
                if entry and not entry.handled and entry.team and entry.team~=team.Name
                    and entry.hitter~=player.Name and native.canInteract(ball) then target=ball;break end
            end
            if not target then
                for _,candidate in ipairs(forecasts or {}) do
                    local entry=entries[candidate.ball]
                    if entry and entry.team and entry.team~=team.Name and entry.hitter~=player.Name
                        and native.canInteract(candidate.ball) then target=candidate.ball;break end
                end
            end
            local entry=target and entries[target]
            if not entry or entry.handled or not native.canInteract(target) then return end
            local function eligible()
                if not enabled or cycle~=generation or player.Character~=character or not player.Team
                    or not grounded(character) or storage:GetAttribute('IsBallInPlay')==false
                    or not target.Parent or not native.allowed(character) then return false end
                local current=collect()
                local present=refresh(target,#current)
                return present~=nil and present.team~=nil and present.team~=player.Team.Name and present.hitter~=player.Name
            end
            local ticket=native.begin(character,target,power,eligible)
            if ticket then
                ticket.revision=entry.revision;active=ticket
                if ticket.context and ticket.context.IsHit then entry.handled=true;ticket.observedHit=true end
                stopEmotes(ticket)
            elseif not warned then warned=true;notify('Auto Receive: native '..native.move..' action is not ready') end
        end
        local function step(delta)
            if not enabled or stepping then return end
            stepping=true;local ok,message=pcall(frame,delta);stepping=false
            if not ok and not warned and enabled then warned=true;notify('Auto Receive: '..tostring(message)) end
        end
        local function reset() generation+=1;cancelActive();table.clear(entries);table.clear(hits);native.close() end
        local function stop()
            enabled=false;generation+=1;maid:Clean();hitConnection=nil;reset()
        end
        local function start()
            if enabled then return end
            enabled=true;generation+=1;warned=false
            bindHits()
            maid:Give(player.CharacterAdded:Connect(reset))
            maid:Give(run.Heartbeat:Connect(step))
            maid:Give(run.RenderStepped:Connect(step))
        end
        context.maid:Give(stop)
        local group=ui.group('Main','Auto Receive','Left')
        local toggle=group:AddToggle('autoreceive',{text='Auto Receive',tip='Prepare native receives for incoming enemy balls and track contacts between frames',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddDropdown('autoreceivemove',{text='Receive type',values={'Set','Bump'},default='Set',callback=function(value)
            if (value=='Set' or value=='Bump') and native.move~=value then reset();native.move=value end
        end})
        group:AddToggle('autoreceiveturn',{text='Predict turns',tip='Short prediction for an ongoing body turn; real contact is still required',default=true,
            callback=function(value) native.predictTurns=value==true end})
        group:AddSlider('autoreceivepower',{text='Receive Power (%)',tip='Set charge; Bump always uses minimum charge. Manual moves keep their own charge',
            default=100,min=0,max=100,step=1,callback=function(value)
                if type(value)=='number' and value==value then power=math.clamp(value,0,100)/100 end
            end})
        group:AddKeybind('autoreceivekey',{text='Toggle key',tip='Press to switch Auto Receive on or off',default='X',callback=function()
            toggle:SetValue(not toggle.Value);ui.notify('Auto Receive '..(toggle.Value and 'ON' or 'OFF'),2,'autoreceive')
        end})
    end
end
