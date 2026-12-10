-- Authored HUD and critically damped spring contract. No game source or telemetry.
return function()
    local f,ctx=require('./tsh_loss_fixture')()
    local r=f.runtime
    local vm=getmetatable(r.Vector3.zero);local multiply=vm.__mul
    vm.__mul=function(a,b)
        if type(a)=='table' and type(b)=='table' then return r.Vector3.new(a.X*b.X,a.Y*b.Y,a.Z*b.Z) end
        return multiply(a,b)
    end
    function f.character:GetPivot() return f.root.CFrame end
    local controllers=f.instance('Controllers','Folder',ctx.S.ReplicatedFirst)
    local script=f.instance('SpecialController','ModuleScript',controllers)
    local spring=f.instance('Spring','ModuleScript',script)
    spring.moduleValue={new=function(seed,speed,damping)
        local s={Position=seed,Speed=speed,Damping=damping,velocity=0,goal=seed,origin=seed,originVelocity=0,time=0}
        function s:Step(goal,delta)
            if self.goal~=goal then
                self.goal=goal;self.origin=self.Position;self.originVelocity=self.velocity;self.time=0
            end
            self.time+=delta
            local error=self.origin-goal;local k=self.originVelocity+self.Speed*error
            local decay=math.exp(-self.Speed*self.time)
            self.Position=goal+(error+k*self.time)*decay
            self.velocity=(self.originVelocity-self.Speed*k*self.time)*decay
        end
        return s
    end}
    f.instance('Move','ModuleScript',script).moduleValue={
        angleBetween=function(a,b)
            if a.Magnitude==0 or b.Magnitude==0 then return math.huge end
            return math.deg(math.acos(math.clamp(a:Dot(b)/(a.Magnitude*b.Magnitude),-1,1)))
        end,
        getDirection=function(v)
            if v.Magnitude<.1 then return nil end
            if v.Z>=.1 then return 'Backward' elseif v.Z<=-.1 then return 'Forward'
            elseif v.X>=.1 then return 'Right' elseif v.X<=-.1 then return 'Left' end
        end,
    }
    function f.buildHud(parent)
        local hud=f.instance('Game','ScreenGui',parent or ctx.LP.PlayerGui)
        local ultimate=f.instance('UltimateCharge','Frame',hud)
        local bar=f.instance('SpecialCharge','Frame',ultimate)
        local fill=f.instance('Fill','CanvasGroup',bar)
        local gradient=f.instance('UIGradient','UIGradient',fill)
        local offset=r.Vector2.new(-.5,0);local previous=getmetatable(gradient).__index
        setmetatable(gradient,{__index=function(self,key)
            if key=='Offset' then return offset end
            return previous(self,key)
        end,__newindex=function(self,key,value)
            if key=='Offset' then offset=value;self:GetPropertyChangedSignal('Offset'):Fire();return end
            rawset(self,key,value)
        end})
        return gradient
    end
    f.gradient=f.buildHud()
    function f.frame(dt)
        f.step(dt)
        -- Native reactive HUD can write both before and after the visual render.
        f.gradient.Offset=r.Vector2.new(f.native.ChargeSpring()-.5,0)
        ctx.S.RunService.RenderStepped:Fire(dt)
        f.drain()
        f.gradient.Offset=r.Vector2.new(f.native.ChargeSpring()-.5,0)
    end
    return f,ctx
end
