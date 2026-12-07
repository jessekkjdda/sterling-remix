-- Authored source/effect and movement-controller contract; contains no game dump.
return function()
    local f=require('./test_fixture')()
    local ctx=require('./test_feature_fixture')(f)
    require('./test_physics_fixture')(f,ctx)
    require('./test_async_fixture')(f)
    local r=f.runtime;local effect,scope
    local vide={}
    local function detach(entry)
        for listeners in pairs(entry.dependencies) do listeners[entry]=nil end
        table.clear(entry.dependencies)
    end
    local function evaluate(entry)
        if not entry.live then return end
        detach(entry);local previous=effect;effect=entry;entry.callback();effect=previous
    end
    function vide.source(value)
        local listeners={}
        return function(...)
            if select('#',...)==0 then
                if effect then listeners[effect]=true;effect.dependencies[listeners]=true end
                return value
            end
            local nextValue=...
            if nextValue==value then return value end
            value=nextValue;local pending={}
            for entry in pairs(listeners) do pending[#pending+1]=entry end
            for _,entry in ipairs(pending) do evaluate(entry) end
            return value
        end
    end
    function vide.effect(callback)
        local entry={callback=callback,dependencies={},live=true}
        scope[#scope+1]=entry;evaluate(entry)
    end
    function vide.root(callback)
        local previous=scope;local entries={};scope=entries;callback();scope=previous
        return function() for _,entry in ipairs(entries) do entry.live=false;detach(entry) end end
    end
    function vide.untrack(callback)
        local previous=effect;effect=nil;callback();effect=previous
    end
    local packages=ctx.S.ReplicatedStorage:FindFirstChild('Packages') or f.instance('Packages','Folder',ctx.S.ReplicatedStorage)
    f.instance('Vide','ModuleScript',packages).moduleValue=vide
    local char,root,hum=f.makeCharacter('Character',r.workspace)
    char.PrimaryPart=root;hum.WalkSpeed=16;ctx.LP.Character=char
    local goal=vide.source(0);local output=vide.source(0)
    local n={Character=char,Humanoid=hum,Debounce=false,
        Special=vide.source({Id='TimeskipShoyo',Metadata={Spring={Speed=4,Damping=1}}}),
        Direction=vide.source(nil),CurrentDirection=vide.source(nil),ChargeVisibility=vide.source(true)}
    f.inputWrites,f.groundWrites,f.outputWrites,f.nativeSteps,f.refreshes=0,0,0,0,0
    n.Charge=function(...)
        if select('#',...)>0 then
            f.inputWrites+=1
            if not char:GetAttribute('Jumping') and hum.FloorMaterial~=r.Enum.Material.Air then f.groundWrites+=1 end
        end
        return goal(...)
    end
    n.ChargeSpring=function(...) if select('#',...)>0 then f.outputWrites+=1 end;return output(...) end
    local spring={Speed=4,Damping=1,position=0,velocity=0,goal=0,origin=0,originVelocity=0,time=0}
    function n:UpdateSpring(options)
        local defaults=self.Special().Metadata.Spring
        spring.Speed=options and options.Speed or defaults.Speed
        spring.Damping=options and options.Damping or defaults.Damping
    end
    local function direction(vector)
        if vector.Magnitude<.1 then return nil end
        if vector.Z>=.1 then return 'Backward' elseif vector.Z<=-.1 then return 'Forward'
        elseif vector.X>=.1 then return 'Right' elseif vector.X<=-.1 then return 'Left' end
    end
    function n:BindToMovement()
        return ctx.S.RunService.Heartbeat:Connect(function()
            f.nativeSteps+=1
            if self.Debounce then return end
            if char:GetAttribute('Jumping') or hum.FloorMaterial==r.Enum.Material.Air then goal(output());return end
            if f.bodyTurning or hum.WalkSpeed<=0 then goal(0);return end
            local velocity=root.AssemblyLinearVelocity
            local vector=ctx.S.Workspace.CurrentCamera.CFrame:VectorToObjectSpace(r.Vector3.new(velocity.X,0,velocity.Z)/hum.WalkSpeed)
            local current=direction(vector);self.CurrentDirection(current)
            if current~=self.Direction() and output()>.05 then self:UpdateSpring({Speed=20});goal(0)
            else self.Direction(current);self:UpdateSpring();goal(vector.Magnitude) end
        end)
    end
    local movement
    function n.RefreshSpecial()
        f.refreshes+=1
        if movement then movement:Disconnect() end
        movement=n:BindToMovement()
    end
    n.RefreshSpecial();f.controllers.SpecialController=n
    function f.step(dt)
        f.time+=dt;f.drain();ctx.S.RunService.Heartbeat:Fire(dt);f.drain()
        local target=goal()
        if spring.goal~=target then
            spring.goal=target;spring.origin=spring.position;spring.originVelocity=spring.velocity;spring.time=0
        end
        spring.time+=dt
        local error=spring.origin-target;local coefficient=spring.originVelocity+spring.Speed*error
        local decay=math.exp(-spring.Speed*spring.time)
        spring.position=target+(error+coefficient*spring.time)*decay
        spring.velocity=(spring.originVelocity-spring.Speed*coefficient*spring.time)*decay
        output(spring.position)
    end
    f.native=n;f.root=root;f.character=char;f.humanoid=hum;f.spring=spring;f.gameCharge=goal
    return f,ctx
end
