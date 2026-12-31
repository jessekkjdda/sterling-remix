-- Configurable legacy range trigger or hitbox prediction; actual contacts stay native.
local createNative=require('./receive_native')
local createPerformance=require('../core/performance')
local createRange=require('./receive_range')
return function(runtime)
    return function(context)
        local services,ui,player=context.S,context.ui,context.LP
        local storage,run,collection=services.ReplicatedStorage,services.RunService,services.CollectionService
        local native=createNative(runtime)(context)
        local performance=createPerformance(runtime)
        local ranges=createRange(runtime)
        local trigger,lastRangeFire='Range',nil
        local enabled,stepping,warned,generation=false,false,false,0
        local entries,hits={},{};local serial=0;local hitConnection
        local tracked,balls,seen={},{},{};local tagSignals=false
        local metrics={steps=0,cpu_total=0,cpu_max=0,own_touch_ack=0}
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
            table.clear(balls);table.clear(seen)
            -- The native controller tags a ball before parenting/naming it. Sampling its
            -- live collection also catches spawns renamed after Workspace.ChildAdded.
            if not tagSignals then
                table.clear(tracked);for _,ball in ipairs(collection:GetTagged('Ball')) do tracked[ball]=true end
            end
            for ball in pairs(tracked) do
                if ball:IsA('Model') and ball.Parent and ball.Name:match('^CLIENT_BALL_%d+$') then
                    balls[#balls+1]=ball;seen[ball]=true
                    if not entries[ball] then entries[ball]={handled=false,id=ball:GetAttribute('ServerId'),revision=0} end
                end
            end
            for ball,entry in pairs(entries) do
                if not seen[ball] then
                    if entry.id~=nil then hits[entry.id]=nil end
                    native.releaseBall(ball)
                    ranges.invalidate(ball)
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
                -- A per-ball server touch can arrive before the replicated global
                -- attributes. Trust that identified touch only while the observed
                -- global timestamp is still unchanged; a newer rally invalidates it.
                if event and event.pending and type(event.team)=='string' and event.team~='' and event.hitter
                    and timestamp==event.observedStamp and (team~=event.team or hitter~=event.hitter) then
                    return event.team,event.serial,event.hitter
                end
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
                    entry.handled=false;entry.revision+=1;native.invalidate(ball);ranges.invalidate(ball)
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
                    ranges.invalidate(ball)
                    if name==player.Name then
                        entry.handled=true
                        if active and active.ball==ball then active.confirmed=true;metrics.own_touch_ack+=1 end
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
            -- An owned action already samples its native hitbox. Do not run a
            -- second full candidate/trajectory pass while that action is pending.
            if active then
                stopEmotes(active)
                local entry=entries[active.ball]
                native.poll(active)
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
            if not native.ready(character) or not enabled or cycle~=generation then return end
            local opponent=false
            for _,ball in ipairs(balls) do local entry=entries[ball];if entry.team and entry.team~=team.Name and entry.hitter~=player.Name then opponent=true;break end end
            if not opponent then return end
            local target,preparation,canPrepare
            if trigger=='Range'then
                local candidates,inside,rearm=ranges.candidates(character,balls)
                for _,ball in ipairs(balls)do
                    if not inside[ball]or rearm[ball]then entries[ball].handled=false end
                end
                local now=runtime.os.clock()
                if lastRangeFire and now-lastRangeFire<.35 then return end
                for _,candidate in ipairs(candidates)do
                    local entry=entries[candidate.ball]
                    if entry and not entry.handled and entry.team and entry.team~=team.Name and entry.hitter~=player.Name then
                        target=candidate.ball;preparation=candidate;canPrepare=true;break
                    end
                end
            else
                local contacts,forecasts=native.candidates(character,balls,delta)
                if not contacts or not enabled or cycle~=generation then return end
                local inside={};for _,ball in ipairs(contacts) do inside[ball]=true end
                local blocked=false
                for _,ball in ipairs(balls) do
                    local entry=entries[ball]
                    if not inside[ball] then entry.handled=false
                    elseif entry.team==nil or entry.team==team.Name or entry.hitter==player.Name then blocked=true end
                end
                if blocked then return end
                for _,ball in ipairs(contacts) do
                    local entry=entries[ball]
                    if entry and not entry.handled and entry.team and entry.team~=team.Name
                        and entry.hitter~=player.Name and native.canInteract(ball) then target=ball;canPrepare=true;break end
                end
                if not target then
                    for _,candidate in ipairs(forecasts or {}) do
                        local entry=entries[candidate.ball]
                        if entry and not entry.handled and entry.team and entry.team~=team.Name and entry.hitter~=player.Name then
                            local allowed
                            if native.timingMode~='Classic' and candidate.position then allowed=native.canInteractAt(candidate.ball,candidate.position)
                            else allowed=native.canInteract(candidate.ball) end
                            if allowed then target=candidate.ball;preparation=candidate;canPrepare=true;break end
                        end
                    end
                end
            end
            local entry=target and entries[target]
            if not entry or entry.handled then return end
            -- Future position is considered only for opening the receive. The
            -- native collision wrapper still requires real current/observed contact.
            if not canPrepare then return end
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
                if trigger=='Range'then lastRangeFire=runtime.os.clock()end
                ticket.revision=entry.revision;ticket.predicted_time=preparation and preparation.time;active=ticket
                metrics.last_requested_lead_ms=preparation and preparation.time*1000 or 0
                if ticket.context and ticket.context.IsHit then entry.handled=true;ticket.observedHit=true end
                stopEmotes(ticket)
            elseif not warned then warned=true;notify('Auto Receive: native '..native.move..' action is not ready') end
        end
        local function step(delta)
            if not enabled or stepping then return end
            local began=runtime.os.clock();stepping=true;local ok,message=pcall(frame,delta);stepping=false
            local elapsed=math.max(0,runtime.os.clock()-began);metrics.steps+=1;metrics.cpu_total+=elapsed;metrics.cpu_max=math.max(metrics.cpu_max,elapsed)
            if not ok and not warned and enabled then warned=true;notify('Auto Receive: '..tostring(message)) end
        end
        local function reset() generation+=1;cancelActive();table.clear(entries);table.clear(hits);native.close();ranges.reset();lastRangeFire=nil end
        local function stop()
            enabled=false;generation+=1;maid:Clean();hitConnection=nil;tagSignals=false;table.clear(tracked);table.clear(balls);reset()
        end
        local function start()
            if enabled then return end
            enabled=true;generation+=1;warned=false
            bindHits()
            maid:Give(player.CharacterAdded:Connect(reset))
            if type(collection.GetInstanceAddedSignal)=='function' and type(collection.GetInstanceRemovedSignal)=='function' then
                local ok,added,removed=pcall(function() return collection:GetInstanceAddedSignal('Ball'),collection:GetInstanceRemovedSignal('Ball') end)
                if ok and added and removed then
                    tagSignals=true
                    maid:Give(added:Connect(function(ball) tracked[ball]=true end))
                    maid:Give(removed:Connect(function(ball) tracked[ball]=nil end))
                    for _,ball in ipairs(collection:GetTagged('Ball')) do tracked[ball]=true end
                end
            end
            -- Preserve both V68 opportunities: new network/touch data can become
            -- available between rendered ball updates. Keep V69 caches/fast paths.
            maid:Give(run.Heartbeat:Connect(step))
            maid:Give(run.RenderStepped:Connect(step))
        end
        context.receivePerformance=function()
            local out=table.clone(native.stats);out.enabled=enabled;out.mode=trigger=='Range' and 'Range' or native.timingMode;out.move=native.move
            out.trigger=trigger;out.range=ranges.radius;out.anticipation_ms=ranges.leadTime*1000
            out.steps=metrics.steps;out.callback_mean_ms=metrics.steps>0 and metrics.cpu_total*1000/metrics.steps or 0
            out.callback_max_ms=metrics.cpu_max*1000;out.last_requested_lead_ms=metrics.last_requested_lead_ms
            out.own_touch_ack=metrics.own_touch_ack;out.environment=performance.snapshot()
            return out
        end
        context.maid:Give(stop)
        local group=ui.group('Main','Auto Receive','Left')
        local toggle=group:AddToggle('autoreceive',{text='Auto Receive',tip='Open native receives by configurable range and anticipation, or compare the hitbox trigger',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddDropdown('autoreceivetrigger',{text='Receive trigger',values={'Range','Hitbox'},default='Range',callback=function(value)
            if (value=='Range'or value=='Hitbox')and trigger~=value then reset();trigger=value end
        end})
        group:AddSlider('autoreceiverange',{text='Receive Range',tip='Range trigger: maximum 3D distance from your character, in studs',default=20,min=3,max=50,step=1,
            callback=function(value)if type(value)=='number'and value==value then ranges.radius=math.clamp(value,3,50)end end})
        group:AddSlider('autoreceiveleadtime',{text='Anticipation',tip='Range trigger: seconds before estimated arrival. Within 7 studs, receive can open immediately',default=.3,min=0,max=.8,step=.01,suffix='s',
            callback=function(value)if type(value)=='number'and value==value then ranges.leadTime=math.clamp(value,0,.8)end end})
        group:AddDropdown('autoreceivemove',{text='Receive type',values={'Set','Bump'},default='Set',callback=function(value)
            if (value=='Set' or value=='Bump') and native.move~=value then reset();native.move=value end
        end})
        group:AddToggle('autoreceiveturn',{text='Predict turns (Hitbox)',tip='Hitbox trigger: short prediction for an ongoing body turn; real contact is still required',default=true,
            callback=function(value) native.predictTurns=value==true end})
        group:AddDropdown('autoreceivetiming',{text='Hitbox timing',values={'Adaptive','Classic'},default='Adaptive',
            tip='Hitbox trigger only: Adaptive uses ping/frame time; Classic keeps its shorter prediction. Range uses the Anticipation slider.',
            callback=function(value) if (value=='Adaptive' or value=='Classic') and native.timingMode~=value then reset();native.timingMode=value end end})
        group:AddSlider('autoreceivepower',{text='Receive Power (%)',tip='Set charge; Bump always uses minimum charge. Manual moves keep their own charge',
            default=100,min=0,max=100,step=1,callback=function(value)
                if type(value)=='number' and value==value then power=math.clamp(value,0,100)/100 end
            end})
        group:AddKeybind('autoreceivekey',{text='Toggle key',tip='Press to switch Auto Receive on or off',default='X',callback=function()
            toggle:SetValue(not toggle.Value);ui.notify('Auto Receive '..(toggle.Value and 'ON' or 'OFF'),2,'autoreceive')
        end})
    end
end
