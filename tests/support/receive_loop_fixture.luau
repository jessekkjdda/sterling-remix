-- Authored action-loop boundary. No game source, executor or network is used.
return function()
    local f,c=require('./receive_fixture')()
    local orchestrator,client=f.orchestrator,f.client
    local routines={}
    f.loopChecks=0;f.loopCleanup=0
    function orchestrator.processHitboxCollision(state)
        local box=client.new({Hitbox=f.nativeHitbox.get({Special=f.special,MoveId=state.Move}),
            MovementName=state.Move,Ball=f.tagged[1],Charge=state.Charge})
        orchestrator._activeHitbox=box
        local function step()
            f.loopChecks+=1
            if state.Cancelled or state.IsHit or box.isDead() then return true end
            local ball=box.tryCollidingWithBall()
            if not ball then return false end
            state.IsHit=true;state.HitBall=ball
            f.sent[#f.sent+1]={Move=state.Move,Charge=state.Charge,BallId=ball:GetAttribute('ServerId'),
                Key=box.serverHitboxKey and box.serverHitboxKey() or #f.registrations,Timestamp=f.time}
            return true
        end
        while not step() do coroutine.yield() end
        if orchestrator._activeHitbox==box then orchestrator._activeHitbox=nil end
        box.destroy();f.loopCleanup+=1
    end
    local function resume(item)
        if item.finished then return end
        local ok,message=coroutine.resume(item.thread)
        assert(ok,message)
        if coroutine.status(item.thread)=='dead' then
            item.finished=true
            if orchestrator._activeContext==item.state then orchestrator._activeContext=nil;f.flags.busy=false end
            item.promise.done=true
            for _,callback in item.promise.callbacks do callback() end
        end
    end
    function f.controller:DoMove(config)
        f.requests[#f.requests+1]=config
        local promise={callbacks={},done=false}
        function promise:finally(callback)
            if self.done then callback() else self.callbacks[#self.callbacks+1]=callback end
            return self
        end
        function promise:catch()return self end
        local accepted,charge,power=orchestrator.prepare(config)
        if not accepted then promise.done=true;return promise end
        local state=orchestrator.buildContext(config,charge,power)
        local item={state=state,promise=promise}
        item.thread=coroutine.create(function()orchestrator.processHitboxCollision(state)end)
        routines[#routines+1]=item;resume(item)
        return promise
    end
    function f.resumeNative()for _,item in routines do resume(item) end end
    f.originalProcess=orchestrator.processHitboxCollision
    return f,c
end
