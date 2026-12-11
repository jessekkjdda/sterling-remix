-- Authored native-action contract model; proprietary place bodies stay in private tests.
return function(f,c)
    local r=f.runtime;local v,cf=r.Vector3.new,r.CFrame.new
    local orchestrator=f.orchestrator
    local function cell(flag)
        return function(...) if select('#',...)>0 then f.flags[flag]=... end;return f.flags[flag] end
    end
    f.handlers.States.IsBusy=cell('busy')
    f.requests={};f.sent={};f.registrations={};f.nativeContexts={};f.runningActions={};f.queuedActions={}
    f.manualCharge=.37;f.actionDuration=.3
    function orchestrator.prepare(config)
        if f.rejectNext then f.rejectNext=false;return false end
        if f.flags.busy or f.flags.cooldown then return false end
        f.flags.busy=true;return true,f.manualCharge,.42
    end
    function orchestrator.buildContext(config,charge,power)
        local state={Move=config.ActionName,Charge=charge,Power=power,IsHit=false}
        orchestrator._activeContext=state;f.nativeContexts[#f.nativeContexts+1]=state;return state
    end
    local function bounds(options)
        local offset=options.Hitbox.Offset+(options.HitboxOffset or r.Vector3.zero)
        local size=options.HitboxSize or options.Hitbox.Size
        if options.Hitbox.Custom.AdjustBoundsLocal then offset,size=options.Hitbox.Custom.AdjustBoundsLocal(offset,size) end
        local joint=f.joint:GetC0()
        local frame=f.localRoot.CFrame*(cf(r.Vector3.zero)*joint-joint.Position)*offset
        if options.TiltFactor and options.TiltFactor>0 then
            local direction=f.handlers.Values.TiltDirection*v(1,0,1)
            if direction.Magnitude>0 then
                local look=c.LP.Character:GetPivot().LookVector
                local forward=v(look.X,0,look.Z).Unit;local right=v(forward.Z,0,-forward.X)
                local shift=forward*math.max(0,direction.Unit:Dot(forward))+right*direction.Unit:Dot(right)
                if shift.Magnitude>.1 then frame+=shift.Unit*options.TiltFactor end
            end
        end
        return frame,size
    end
    local client={}
    f.nativeClientScript.moduleValue=client;f.client=client
    function client.new(options)
        f.serverHitboxRequests+=1
        f.registrations[#f.registrations+1]={BallId=options.Ball and options.Ball:GetAttribute('ServerId'),Charge=options.Charge,Move=options.MovementName}
        local part=r.Instance.new('Part');part.Name='NativeSetFixture';part.CanQuery=false;part.CanTouch=false;part.CanCollide=false;part.Transparency=1;part.Parent=c.S.Workspace
        local created=f.time
        local result={}
        function result.tryCollidingWithBall()
            part.CFrame,part.Size=bounds(options)
            local parts=c.S.Workspace:GetPartsInPart(part,{FilterDescendantsInstances=c.S.CollectionService:GetTagged('Ball')})
            local ball=parts[1] and parts[1].Parent
            if ball and f.modules.physics.moduleValue.canInteract(c.LP,options.MovementName,ball:GetPivot().Position) then return ball end
        end
        function result.getTransform() return {CFrame=part.CFrame,Size=part.Size} end
        function result.isDead() return not part.Parent or f.time-created>=f.actionDuration end
        function result.destroy() part:Destroy() end
        part.CFrame,part.Size=bounds(options)
        return result
    end
    local function promise()
        local p={callbacks={},handlers={}}
        function p:finally(callback)
            self.callbacks[#self.callbacks+1]=callback;if self.done then callback() end;return self
        end
        function p:catch(handler) self.handlers[#self.handlers+1]=handler;if self.error then handler(self.error) end;return self end
        function p:finish()
            if self.done then return end;self.done=true
            for _,callback in self.callbacks do callback() end
            if self.error then for _,handler in self.handlers do handler(self.error) end end
        end
        return p
    end
    local function finish(action)
        action.done=true
        if orchestrator._activeContext==action.context then orchestrator._activeContext=nil;f.flags.busy=false end
        if action.hitbox then action.hitbox.destroy() end
        action.promise:finish()
    end
    local function progress(action)
        if action.done then return end
        if action.context.Cancelled then finish(action);return end
        if not action.hitbox then
            if f.delayConstruction then return end
            local special=f.special
            local move=action.context.Move
            local active=f.flags.active and special and (special.Type=='Action' or special.Type=='ActionActivatable') and special.ActionMove==move
            action.hitbox=client.new({MovementName=move,Hitbox=f.nativeHitbox.get({Special=special,MoveId=move}),
                Ball=f.tagged[1],Charge=action.context.Charge,
                HitboxSize=active and special.Metadata.HitboxSize or nil,
                HitboxOffset=active and special.Metadata.HitboxOffset or nil,
                TiltFactor=active and special.Metadata.TiltHitboxFactor or nil})
        end
        if action.hitbox.isDead() then finish(action);return end
        local ball=action.hitbox.tryCollidingWithBall()
        if ball then
            action.context.IsHit=true
            f.sent[#f.sent+1]={Move=action.context.Move,Charge=action.context.Charge,Power=action.context.Power,
                BallId=ball:GetAttribute('ServerId'),Key=f.serverHitboxRequests,MoveDirection=v(0,0,0),SpecialCharge=.61}
            finish(action)
        end
    end
    local controller={}
    function controller:DoMove(config)
        local p=promise();f.requests[#f.requests+1]=config
        local function dispatch()
            if f.throwNext then f.throwNext=false;p.error='native fixture error';p:finish();return end
            local accepted,charge,power=orchestrator.prepare(config)
            if not accepted then p:finish();return end
            local state=orchestrator.buildContext(config,charge,power)
            f.actions[#f.actions+1]=table.pack(config.ActionName,config.IsAlreadyHit==true,config.IgnoreServer==true)
            local action={context=state,promise=p};f.runningActions[#f.runningActions+1]=action;progress(action)
        end
        if f.delayDispatch then f.queuedActions[#f.queuedActions+1]=dispatch else dispatch() end
        return p
    end
    f.controllers.GameController=controller;f.controller=controller
    f.controllers.BallController={ActiveBalls={}}
    local originalBall=f.ball
    f.ball=function(...)
        local ball,part=originalBall(...)
        f.controllers.BallController.ActiveBalls[ball:GetAttribute('ServerId')]={Ball=ball,Velocity=v(0,0,0)}
        return ball,part
    end
    function f.progress()
        for _,action in table.clone(f.runningActions) do progress(action) end
        for index=#f.runningActions,1,-1 do if f.runningActions[index].done then table.remove(f.runningActions,index) end end
    end
    function f.dispatch()
        local queued=f.queuedActions;f.queuedActions={}
        for _,callback in queued do callback() end
    end
    local frame=f.frame
    f.frame=function(dt) f.progress();frame(dt);f.progress() end
    function f.render(dt) c.S.RunService.RenderStepped:Fire(dt or 1/60);f.progress() end
    return f,c
end
