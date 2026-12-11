-- Native Set/Bump adapter; continuous contacts and charge apply only to owned auto actions.
local motion=require('./receive_motion')
local createTurn=require('./receive_turn')
return function(runtime)
    return function(context)
        local services,player=context.S,context.LP
        local workspace,storage=services.Workspace,services.ReplicatedStorage
        local api={move='Set',predictTurns=true}
        local turns=createTurn(runtime)
        local dependencies,loading,nextTry,epoch=nil,false,0,0
        local probe,params
        local history={}
        local configs=setmetatable({},{__mode='k'})
        local contexts=setmetatable({},{__mode='k'})
        local tickets={}
        local installation,closed=nil,false
        local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
        local function vector(v) return runtime.typeof(v)=='Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z) end
        local function find(root,names)
            local node=root
            for _,name in ipairs(names) do node=node and node:FindFirstChild(name) end
            return node
        end
        local function requireAt(root,names)
            local node=find(root,names)
            assert(node,'Native receive dependency is not ready')
            return runtime.require(node)
        end
        local function resolve()
            if dependencies then return dependencies end
            local now=runtime.os.clock()
            if loading or now<nextTry then return nil end
            loading=true;nextTry=now+1
            local ok,value=pcall(function()
                local controller=find(services.ReplicatedFirst,{'Controllers','GameController'})
                assert(controller,'GameController is not ready')
                local result={
                    hitbox=requireAt(storage,{'Tools','Hitbox'}),
                    tilt=requireAt(storage,{'Tools','TiltJoint'}),
                    physics=requireAt(storage,{'Common','Physics'}),
                    state=requireAt(storage,{'Common','State'}),
                    handlers=requireAt(controller,{'Handlers'}),
                    orchestrator=requireAt(controller,{'Actions','Move','DoMove','Orchestrator'}),
                    client=requireAt(controller,{'Actions','Move','DoMove','ClientHitbox'}),
                }
                result.special=context.knit.controller('SpecialController')
                result.controller=context.knit.controller('GameController')
                result.balls=context.knit.controller('BallController')
                assert(result.special and type(result.hitbox.get)=='function'
                    and type(result.physics.canInteract)=='function'
                    and type(result.orchestrator.isOnCooldown)=='function','Native receive is not ready')
                return result
            end)
            loading=false
            if ok then dependencies=value end
            return dependencies
        end
        local function aliveRoot(character)
            local root=character and character.PrimaryPart
            return root and root.Parent and root or nil
        end
        function api.ready(character)
            local d=resolve();if not d or not aliveRoot(character) then return false end
            local ok,value=pcall(function()
                local states=d.handlers.States
                return states.Character==character and states.IsPlaying() and not states.IsBusy()
                    and not states.IsStunned() and not states.IsServing() and not states.IsJumping()
                    and not d.orchestrator.isOnCooldown()
            end)
            return ok and value==true
        end
        function api.allowed(character)
            local d=resolve();if not d or not aliveRoot(character) then return false end
            local ok,value=pcall(function()
                local states=d.handlers.States
                return states.Character==character and states.IsPlaying() and not states.IsStunned()
                    and not states.IsServing() and not states.IsJumping()
            end)
            return ok and value==true
        end
        function api.bounds(character,options,move)
            local d=resolve();local root=aliveRoot(character)
            if not d or not root then return nil end
            move=move or options and options.MovementName or api.move
            local special=d.special.Special()
            local definition=options and options.Hitbox or d.hitbox.get({Special=special,MoveId=move})
            if not definition then return nil end
            local offset,size=definition.Offset,definition.Size
            local extraOffset,tiltFactor
            if options then
                size=options.HitboxSize or size;extraOffset=options.HitboxOffset;tiltFactor=options.TiltFactor
            elseif d.state.get(player,d.state.Id.Special,'ActivationState')==true and special
                and (special.Type=='Action' or special.Type=='ActionActivatable')
                and special.ActionMove==move and special.Metadata and special.Metadata.HitboxSize then
                size=special.Metadata.HitboxSize;extraOffset=special.Metadata.HitboxOffset
                tiltFactor=special.Metadata.TiltHitboxFactor
            end
            offset=offset+(extraOffset or runtime.Vector3.zero)
            if definition.Custom and definition.Custom.AdjustBoundsLocal then
                offset,size=definition.Custom.AdjustBoundsLocal(offset,size)
            end
            local c0=runtime.CFrame.identity
            local joint=d.tilt.All and d.tilt.All[character]
            if joint then c0=joint:GetC0()
            else
                local torso=character:FindFirstChild('LowerTorso');local motor=torso and torso:FindFirstChild('Root')
                if motor and motor:IsA('Motor6D') then c0=motor.C0 end
            end
            local frame=root.CFrame*(runtime.CFrame.new(runtime.Vector3.zero)*c0-c0.Position)*offset
            if tiltFactor and tiltFactor>0 then
                local direction=d.handlers.Values.TiltDirection*runtime.Vector3.new(1,0,1)
                if direction.Magnitude>0 then
                    local look=character:GetPivot().LookVector
                    local flat=runtime.Vector3.new(look.X,0,look.Z)
                    if flat.Magnitude>0 then
                        local forward=flat.Unit;local right=runtime.Vector3.new(forward.Z,0,-forward.X)
                        local unit=direction.Unit
                        local shift=forward*math.max(0,unit:Dot(forward))+right*unit:Dot(right)
                        if shift.Magnitude>.1 then frame+=shift.Unit*tiltFactor end
                    end
                end
            end
            return frame,size
        end
        local function query(frame,size,balls)
            if not probe or not probe.Parent then
                probe=runtime.Instance.new('Part');probe.Name=context.tag..'_receive_query'
                probe.Anchored=true;probe.CanCollide=false;probe.CanTouch=false;probe.CanQuery=false
                probe.Transparency=1;probe.CastShadow=false;probe.Parent=workspace
            end
            if not params then
                local class=runtime.OverlapParams or OverlapParams
                params=class.new();params.FilterType=runtime.Enum.RaycastFilterType.Include
                params.MaxParts=0
            end
            probe.CFrame=frame;probe.Size=size;params.FilterDescendantsInstances=balls
            local parts=workspace:GetPartsInPart(probe,params)
            local set,seen,result={},{},{}
            for _,ball in ipairs(balls) do set[ball]=true end
            for _,part in ipairs(parts) do
                local node=part
                while node and not set[node] do node=node.Parent end
                if node and not seen[node] then seen[node]=true;result[#result+1]=node end
            end
            return result
        end
        function api.contacts(character,balls)
            local generation=epoch
            local frame,size=api.bounds(character)
            if generation~=epoch or not frame or not size then return nil end
            return query(frame,size,balls)
        end
        local function ballPosition(ball)
            local root=ball and ball.PrimaryPart
            return root and root.Parent and root.Position or nil
        end
        local function velocity(ball,d)
            local active=d.balls and d.balls.ActiveBalls
            if type(active)=='table' then
                local candidate=active[ball:GetAttribute('ServerId')]
                if candidate and candidate.Ball==ball and vector(candidate.Velocity) then return candidate.Velocity end
                for _,item in pairs(active) do
                    if type(item)=='table' and item.Ball==ball and vector(item.Velocity) then return item.Velocity end
                end
            end
        end
        local function snapshot(ball,frame,size,d,move)
            local root=ball.PrimaryPart
            if not root or not root.Parent then return nil end
            local parts={}
            for _,part in ipairs(ball:GetDescendants()) do
                if part:IsA('BasePart') and part.CanQuery~=false then
                    local shape=part:IsA('Part') and part.Shape==runtime.Enum.PartType.Ball
                    -- The game simulates native ball roots as spheres even for mesh skins.
                    -- Cosmetic meshes do not become additional continuous hitboxes.
                    local mesh=part==root and part:IsA('MeshPart')
                    if shape or mesh then
                        local radius=math.min(part.Size.X,part.Size.Y,part.Size.Z)*.5
                        if finite(radius) and radius>0 then parts[part]={position=part.CFrame.Position,radius=radius} end
                    end
                end
            end
            return {time=runtime.os.clock(),frame=frame,size=size,parts=parts,position=root.Position,
                id=ball:GetAttribute('ServerId'),velocity=velocity(ball,d),character=player.Character,move=move or api.move}
        end
        local function compatible(a,b)
            if not a or not b or a.id~=b.id or a.character~=b.character or a.move~=b.move then return false end
            local dt=b.time-a.time
            if dt<=1e-5 or dt>.15 or (a.size-b.size).Magnitude>.001 then return false end
            if a.frame.LookVector:Dot(b.frame.LookVector)<.9659 or a.frame.UpVector:Dot(b.frame.UpVector)<.9659 then return false end
            if (a.frame.Position-b.frame.Position).Magnitude>8 then return false end
            local speed=math.max(a.velocity and a.velocity.Magnitude or 0,b.velocity and b.velocity.Magnitude or 0)
            return (b.position-a.position).Magnitude/dt<=math.max(600,speed*2+50)
        end
        function api.candidates(character,balls,delta)
            local generation=epoch
            local d=resolve();local frame,size=api.bounds(character)
            if not d or not frame or generation~=epoch then return nil end
            local current=query(frame,size,balls)
            local present={};for _,ball in ipairs(current) do present[ball]=true end
            local forecasts={};local live={}
            local dt=finite(delta) and delta>0 and math.clamp(delta,1/240,1/15) or 1/60
            local horizon=math.min(.1,dt*2)
            local turn
            if api.predictTurns then turn=turns.observe(character,aliveRoot(character),frame,size,runtime.os.clock(),delta)
            else turns.reset() end
            local scale=storage:GetAttribute('GlobalTimeScale')
            scale=finite(scale) and scale>0 and scale or 1
            for _,ball in ipairs(balls) do
                live[ball]=true
                local sample=snapshot(ball,frame,size,d);local previous=history[ball]
                if sample then
                    local forecasted=false
                    local speed=sample.velocity and sample.velocity*scale
                    local frameSpeed=runtime.Vector3.zero
                    if compatible(previous,sample) then
                        local elapsed=sample.time-previous.time
                        speed=(sample.position-previous.position)/elapsed
                        frameSpeed=(sample.frame.Position-previous.frame.Position)/elapsed
                    end
                    if not previous or sample.time-previous.time>.1 or (sample.position-previous.position).Magnitude>1e-5
                        or (sample.frame.Position-previous.frame.Position).Magnitude>1e-5
                        or sample.frame.LookVector:Dot(previous.frame.LookVector)<.99999 then history[ball]=sample end
                    if not present[ball] and vector(speed) and speed.Magnitude>.01 then
                        local first
                        for _,part in pairs(sample.parts) do
                            local start=frame:PointToObjectSpace(part.position)
                            local finish=frame:PointToObjectSpace(part.position+(speed-frameSpeed)*horizon)
                            local entry,exit=motion.segment(start,finish,size*.5,part.radius)
                            if entry and entry>1e-6 and exit>entry and (not first or entry<first) then first=entry end
                        end
                        if first then forecasts[#forecasts+1]={ball=ball,time=first*horizon};forecasted=true end
                    end
                    if turn and not present[ball] and not forecasted then
                        local ballVelocity=sample.velocity and sample.velocity*scale or speed
                        local time=turns.contact(turn,sample,size,ballVelocity)
                        if time then forecasts[#forecasts+1]={ball=ball,time=time,kind='turn'} end
                    end
                end
            end
            for ball in pairs(history) do if not live[ball] then history[ball]=nil end end
            table.sort(forecasts,function(a,b) return a.time<b.time end)
            return current,forecasts
        end
        function api.canInteractAt(ball,position,move)
            local d=resolve()
            if not d or not vector(position) or not ball or not ball.Parent then return false end
            local ok,value=pcall(d.physics.canInteract,player,move or api.move,position)
            return ok and value==true
        end
        function api.canInteract(ball,move)
            local position=ballPosition(ball)
            return position and api.canInteractAt(ball,position,move) or false
        end
        local function valid(ticket)
            if ticket.cancelled or ticket.epoch~=epoch or closed or player.Character~=ticket.character
                or not ticket.ball.Parent or ticket.ball:GetAttribute('ServerId')~=ticket.id then return false end
            if ticket.context and dependencies.orchestrator._activeContext~=ticket.context and not ticket.context.IsHit then return false end
            local ok,value=pcall(ticket.eligible)
            return ok and value==true
        end
        local function restore()
            if not installation or not closed or next(tickets) then return end
            local installed=installation;installation=nil;installed.dead=true
            local d=installed.dependencies
            if d.orchestrator.prepare==installed.prepare then d.orchestrator.prepare=installed.oldPrepare end
            if d.orchestrator.buildContext==installed.build then d.orchestrator.buildContext=installed.oldBuild end
            if d.client.new==installed.new then d.client.new=installed.oldNew end
        end
        local function install(d)
            if installation then return true end
            if type(d.orchestrator.prepare)~='function' or type(d.orchestrator.buildContext)~='function'
                or type(d.client.new)~='function' then return false end
            local state={dependencies=d,oldPrepare=d.orchestrator.prepare,oldBuild=d.orchestrator.buildContext,oldNew=d.client.new}
            local oldPrepare,oldBuild,oldNew=state.oldPrepare,state.oldBuild,state.oldNew
            state.prepare=function(config,...)
                local ticket=not state.dead and configs[config]
                if not ticket then return oldPrepare(config,...) end
                if not valid(ticket) then ticket.rejected=true;return false,nil,nil end
                local values=table.pack(oldPrepare(config,...))
                ticket.accepted=values[1]==true;ticket.rejected=not ticket.accepted
                return table.unpack(values,1,values.n)
            end
            state.build=function(config,charge,power,...)
                local ticket=not state.dead and configs[config]
                if not ticket then return oldBuild(config,charge,power,...) end
                local nativeContext=oldBuild(config,ticket.charge,power,...)
                ticket.context=nativeContext;contexts[nativeContext]=ticket
                if not valid(ticket) then nativeContext.Cancelled=true end
                return nativeContext
            end
            state.new=function(options,...)
                local ticket=not state.dead and contexts[d.orchestrator._activeContext]
                if not ticket or options.MovementName~=ticket.move then return oldNew(options,...) end
                -- Register the key for precisely the ball this auto action may receive.
                local owned=table.clone(options);owned.Ball=ticket.ball
                local frame,size=api.bounds(ticket.character,owned,ticket.move)
                local previous=frame and snapshot(ticket.ball,frame,size,d,ticket.move)
                local hitbox=oldNew(owned,...);ticket.hitbox=hitbox
                local originalTry=hitbox.tryCollidingWithBall
                hitbox.tryCollidingWithBall=function(...)
                    if not valid(ticket) or ticket.context.Cancelled or ticket.context.IsHit then return nil end
                    local result=originalTry(...)
                    if not valid(ticket) or not api.canInteract(ticket.ball,ticket.move) or hitbox.isDead() then return nil end
                    if result==ticket.ball then ticket.contact='native';return result end
                    local transform=hitbox.getTransform()
                    local now=snapshot(ticket.ball,transform.CFrame,transform.Size,d,ticket.move)
                    if ticket.motionChanged then previous=nil;ticket.motionChanged=nil end
                    -- Exact current query first, restricted to the registered target.
                    if query(transform.CFrame,transform.Size,{ticket.ball})[1] then
                        ticket.contact='native_target';return ticket.ball
                    end
                    local past=previous
                    if now and (not previous or now.time>previous.time+1e-5) then previous=now end
                    if compatible(past,now) then
                        for part,current in pairs(now.parts) do
                            local before=past.parts[part]
                            if before and math.abs(before.radius-current.radius)<.001 then
                                local a=past.frame:PointToObjectSpace(before.position)
                                local b=now.frame:PointToObjectSpace(current.position)
                                local entry=motion.segment(a,b,now.size*.5,current.radius)
                                if entry then
                                    local contactPosition=past.position:Lerp(now.position,entry)
                                    if api.canInteractAt(ticket.ball,contactPosition,ticket.move) then
                                        ticket.contact='continuous';return ticket.ball
                                    end
                                end
                            end
                        end
                    end
                    return nil
                end
                return hitbox
            end
            d.orchestrator.prepare=state.prepare;d.orchestrator.buildContext=state.build;d.client.new=state.new
            installation=state
            return true
        end
        function api.begin(character,ball,charge,eligible)
            local generation=epoch
            local d=resolve()
            if not d or generation~=epoch or type(eligible)~='function' then return nil end
            d.controller=d.controller or context.knit.controller('GameController')
            if not d.controller or type(d.controller.DoMove)~='function' or not install(d) then return nil end
            closed=false
            local move=api.move=='Bump' and 'Bump' or 'Set'
            local config={ActionName=move,IsAlreadyHit=false,IgnoreServer=false}
            local ticket={character=character,ball=ball,id=ball:GetAttribute('ServerId'),eligible=eligible,
                move=move,charge=move=='Bump' and 0 or math.clamp(finite(charge) and charge or 1,0,1),epoch=epoch,started=runtime.os.clock(),config=config}
            if not valid(ticket) then return nil end
            configs[config]=ticket;tickets[ticket]=true
            local function settled()
                ticket.done=true;tickets[ticket]=nil;configs[config]=nil
                if ticket.context then contexts[ticket.context]=nil end
                restore()
            end
            local ok,result=pcall(d.controller.DoMove,d.controller,config)
            if not ok then ticket.error=tostring(result);settled();return ticket end
            if type(result)=='table' and type(result.finally)=='function' then
                local attached,chain=pcall(result.finally,result,settled)
                if not attached then ticket.error=tostring(chain);settled()
                elseif type(chain)=='table' and type(chain.catch)=='function' then
                    chain:catch(function(message) ticket.error=tostring(message) end)
                end
            else
                -- A missing action promise must not leave a permanently occupied ticket.
                settled()
            end
            return ticket
        end
        function api.cancel(ticket)
            if not ticket then return end
            ticket.cancelled=true
            if ticket.context then ticket.context.Cancelled=true end
            if ticket.hitbox and type(ticket.hitbox.destroy)=='function' then pcall(ticket.hitbox.destroy) end
        end
        function api.invalidate(ball)
            history[ball]=nil
            -- A new touch/identity must not draw a chord across the old trajectory.
            for ticket in pairs(tickets) do
                if ticket.ball==ball then ticket.motionChanged=true end
            end
        end
        function api.close()
            epoch+=1;closed=true
            turns.reset()
            for ticket in pairs(tickets) do api.cancel(ticket) end
            table.clear(history)
            if probe then probe:Destroy();probe=nil end
            params=nil
            restore()
        end
        return api
    end
end
