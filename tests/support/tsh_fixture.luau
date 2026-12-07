-- Authored controller contract and analytic critically damped spring, without game dumps.
-- Comparisons with the original place modules are run separately in the private harness.
return function()
    local f=require('./test_fixture')()
    local context=require('./test_feature_fixture')(f)
    require('./test_physics_fixture')(f,context)
    require('./test_async_fixture')(f)
    local r=f.runtime
    local char,root,hum=f.makeCharacter('Character',r.workspace)
    char.PrimaryPart=root;hum.WalkSpeed=16;context.LP.Character=char
    function char:GetPivot() return root.CFrame end
    local function cell(value)
        return function(...) if select('#',...)>0 then value=... end;return value end
    end
    local output=cell(0)
    local controller={Character=char,Humanoid=hum,Debounce=false,
        Special=cell({Id='TimeskipShoyo',Metadata={Spring={Speed=4,Damping=1}}}),
        Charge=cell(0),ChargeVisibility=cell(true),Direction=cell(nil),CurrentDirection=cell(nil)}
    f.outputWrites=0
    controller.ChargeSpring=function(...)
        if select('#',...)>0 then f.outputWrites+=1 end
        return output(...)
    end
    local spring={Speed=4,Damping=1,position=0,velocity=0,goal=0,origin=0,originVelocity=0,time=0}
    function controller:UpdateSpring(options)
        local defaults=self.Special().Metadata.Spring
        spring.Speed=options and options.Speed or defaults.Speed
        spring.Damping=options and options.Damping or defaults.Damping
    end
    f.stockSteps,f.refreshes=0,0
    function controller:BindToMovement()
        return context.S.RunService.Heartbeat:Connect(function() f.stockSteps+=1 end)
    end
    local cleanup
    function controller.RefreshSpecial()
        f.refreshes+=1
        if type(cleanup)=='function' then cleanup() elseif cleanup then cleanup:Disconnect() end
        cleanup=controller:BindToMovement()
    end
    controller.RefreshSpecial()
    f.controllers.SpecialController=controller
    local setAttribute=context.LP.SetAttribute
    function context.LP:SetAttribute(name,value)
        local previous=self:GetAttribute(name);setAttribute(self,name,value)
        if previous~=value then self:GetAttributeChangedSignal(name):Fire() end
    end
    function f.step(delta)
        f.time+=delta;f.drain()
        context.S.RunService.Heartbeat:Fire(delta)
        context.S.RunService.RenderStepped:Fire(delta)
        local goal=controller.Charge()
        if spring.goal~=goal then
            spring.goal=goal;spring.origin=spring.position;spring.originVelocity=spring.velocity;spring.time=0
        end
        spring.time+=delta
        local error=spring.origin-goal
        local coefficient=spring.originVelocity+spring.Speed*error
        local decay=math.exp(-spring.Speed*spring.time)
        spring.position=goal+(error+coefficient*spring.time)*decay
        spring.velocity=(spring.originVelocity-spring.Speed*coefficient*spring.time)*decay
        output(spring.position)
    end
    f.native=controller;f.root=root;f.character=char;f.humanoid=hum;f.spring=spring
    return f,context
end
