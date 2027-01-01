-- Local engine boundary fixture: no Roblox instance, network or executor is accessed.
return function()
    local f=require('./test_fixture')()
    local ctx=require('./test_feature_fixture')(f)
    require('./test_physics_fixture')(f,ctx)
    local r=f.runtime;local originalVector=r.Vector3.new
    r.Vector3.new=function(x,y,z)return originalVector(x or 0,y or 0,z or 0)end
    local v,cf=r.Vector3.new,r.CFrame.new
    getmetatable(v()).__mul=function(a,b)
        if type(a)=='number' then return v(b.X*a,b.Y*a,b.Z*a)end
        if type(b)=='number' then return v(a.X*b,a.Y*b,a.Z*b)end
        return v(a.X*b.X,a.Y*b.Y,a.Z*b.Z)
    end
    local root=ctx.S.Workspace
    local blue=f.instance('Blue','Team',r.game);blue:SetAttribute('Index',1)
    local red=f.instance('Red','Team',r.game);red:SetAttribute('Index',2)
    f.blue,f.red=blue,red;ctx.LP.Team=blue
    ctx.LP.Character,f.localRoot,f.localHum=f.makeCharacter('LocalCharacter')
    ctx.LP.Character.PrimaryPart=f.localRoot
    function ctx.LP.Character:GetPivot()return self.PrimaryPart.CFrame end
    f.localRoot.CFrame=cf(0,3,-10);f.localRoot.Position=f.localRoot.CFrame.Position
    function ctx.LP:DistanceFromCharacter(position)return (position-self.Character.PrimaryPart.Position).Magnitude end
    f.enemy=f.instance('Enemy','Player',ctx.S.Players);f.enemy.Team=red
    f.teammate=f.instance('Teammate','Player',ctx.S.Players);f.teammate.Team=blue
    f.storage=ctx.S.ReplicatedStorage
    f.storage:SetAttribute('LastHitTeam',red.Name);f.storage:SetAttribute('LastHitter',f.enemy.Name)
    f.storage:SetAttribute('LastHitTimestamp',1);f.storage:SetAttribute('IsBallInPlay',true)
    local map=f.instance('Map','Model',root);local collide=f.instance('BallCollideOnly','Folder',map)
    local net=f.instance('Net','Part',collide);net.Position=v(0,5,0);net.Size=v(40,10,.5)
    f.net=net
    f.tagged={};local collection=ctx.S.CollectionService
    function collection:GetTagged(tag)return tag=='Ball' and table.clone(f.tagged) or {} end
    function root:GetServerTimeNow()return 1000+f.time end
    local function module(parent,name,value)
        local item=f.instance(name,'ModuleScript',parent);item.moduleValue=value;return item
    end
    local tools=f.instance('Tools','Folder',f.storage);local common=f.instance('Common','Folder',f.storage)
    f.flags={busy=false,stunned=false,serving=false,jumping=false,playing=true,cooldown=false,active=false}
    local states={Character=ctx.LP.Character}
    for name,key in pairs({IsBusy='busy',IsStunned='stunned',IsServing='serving',IsJumping='jumping',IsPlaying='playing'})do
        states[name]=function()return f.flags[key] end
    end
    f.handlers={States=states,Values={TiltDirection=v(0,0,0),HitboxParams={}}}
    f.orchestrator={isOnCooldown=function()return f.flags.cooldown end}
    f.definition={Offset=cf(0,0,-3),Size=v(6,6,6),Custom={},DebugColor=r.Color3.fromRGB(255,255,255)}
    f.special=nil;f.usedDefinitions={}
    f.nativeHitbox={get=function(spec)
        f.lastDefinitionRequest=spec
        return spec.Special and f.usedDefinitions[spec.Special.Id] or f.definition
    end}
    f.joint={GetC0=function()return f.c0 or r.CFrame.identity end}
    f.nativeTilt={All={[ctx.LP.Character]=f.joint},get=function()return f.joint end}
    f.nativeState={Id={Special='Special'},get=function()return f.flags.active end}
    f.specialController={Special=function()return f.special end}
    f.controllers.SpecialController=f.specialController
    f.physics={canInteract=function(player,move,position)
        local index=player.Team:GetAttribute('Index')
        return (position-player.Character.PrimaryPart.Position).Magnitude<20
            and (index==1 and position.Z<f.net.Position.Z or index==2 and position.Z>=f.net.Position.Z)
    end}
    f.modules={hitbox=module(tools,'Hitbox',f.nativeHitbox),tilt=module(tools,'TiltJoint',f.nativeTilt),
        physics=module(common,'Physics',f.physics),state=module(common,'State',f.nativeState)}
    local controllers=f.instance('Controllers','Folder',ctx.S.ReplicatedFirst)
    f.gameController=module(controllers,'GameController',{})
    module(f.gameController,'Handlers',f.handlers)
    local actions=f.instance('Actions','Folder',f.gameController)
    local move=f.instance('Move','Folder',actions);local doMove=module(move,'DoMove',{})
    f.nativeClientScript=module(doMove,'ClientHitbox',{})
    module(doMove,'Orchestrator',f.orchestrator)
    local packages=f.instance('Packages','Folder',f.storage)
    f.serverHitboxRequests=0
    f.ballService={CreateHitbox=function()f.serverHitboxRequests+=1 end}
    module(packages,'Knit',{GetService=function()return f.ballService end})
    local config=f.instance('Configuration','Folder',f.storage)
    module(config,'Game',{Ball={Set={CreateServerHitbox=true},DefaultHitboxDuration=.3}})
    local debris=ctx.S.Debris;function debris:AddItem()end
    f.queryCount=0
    r.OverlapParams={new=function()return {} end}
    function f.place(part,position)
        part.Position=position;part.CFrame=cf(position)
    end
    function f.ball(id,position)
        local ball=f.instance('CLIENT_BALL_'..id,'Model',root)
        local part=r.Instance.new('Part');part.Name='Ball';part.Parent=ball;part.Size=v(2,2,2)
        part.Shape=r.Enum.PartType.Ball;part.CanQuery=true;f.place(part,position or v(0,3,-13))
        ball.PrimaryPart=part;ball:SetAttribute('ServerId',id)
        function ball:GetPivot()return self.PrimaryPart.CFrame end
        f.tagged[#f.tagged+1]=ball
        return ball,part
    end
    function root:GetPartsInPart(probe,params)
        f.queryCount+=1;f.lastProbe=probe;f.lastParams=params
        local result={}
        for _,ball in ipairs(params.FilterDescendantsInstances)do if ball.Parent then
            for _,part in ipairs(ball:GetDescendants())do if part:IsA('BasePart') and part.CanQuery~=false then
                local center=part.Position
                if part.Name=='HITBOX.BALL' then center=part.CFrame.Position end
                local p=probe.CFrame:PointToObjectSpace(center);local half=probe.Size/2
                local dx=math.max(0,math.abs(p.X)-half.X);local dy=math.max(0,math.abs(p.Y)-half.Y);local dz=math.max(0,math.abs(p.Z)-half.Z)
                local radius=part.Size.X/2
                if dx*dx+dy*dy+dz*dz<=radius*radius+1e-9 then result[#result+1]=part end
            end end
        end end
        return result
    end
    f.actions={};f.emotes=0
    local remote=f.instance('DoMove','RemoteEvent',f.storage);remote.OnClientEvent=f.signal('DoMove.OnClientEvent')
    remote.OnClientEvent:Connect(function(...)f.actions[#f.actions+1]=table.pack(...)end)
    f.remotes['BallService/RE/DoMove']=remote;f.moveRemote=remote
    local touched=f.instance('BallTouched','RemoteEvent',f.storage);touched.OnClientEvent=f.signal('BallTouched.OnClientEvent')
    f.remotes['BallService/RE/BallTouched']=touched;f.touch=touched.OnClientEvent
    local emotes=f.instance('StopAllEmotes','RemoteEvent',f.storage);emotes.OnClientEvent=f.signal('StopAllEmotes.OnClientEvent')
    emotes.OnClientEvent:Connect(function()f.emotes+=1 end)
    f.remotes['AnimationService/RE/StopAllEmotes']=emotes
    ctx.env.firesignal=function(signal,...)signal:Fire(...)end
    function f.hit(team,actor,kind)
        f.storage:SetAttribute('LastHitTeam',team.Name);f.storage:SetAttribute('LastHitter',actor.Name)
        f.storage:SetAttribute('LastHitType',kind or 'Spike')
        f.storage:SetAttribute('LastHitTimestamp',(f.storage:GetAttribute('LastHitTimestamp') or 0)+1)
    end
    function f.frame(dt)
        f.time+=dt or 1/60;ctx.S.RunService.Heartbeat:Fire(dt or 1/60);ctx.S.RunService.RenderStepped:Fire(dt or 1/60)
    end
    function f.fire(id,value)local option=ctx.ui.options[id] or ctx.ui.toggles[id];assert(option,id);if option.fire then option:fire(value)else option:SetValue(value)end end
    function f.drain()
        local n=0
        while #f.pending>0 do
            n+=1;assert(n<1000,'Unbounded fixture task loop')
            local item=table.remove(f.pending,1)
            if not item.cancelled then item.callback(table.unpack(item.args,1,item.args.n)) end
        end
    end
    f.ctx=ctx
    require('./receive_flow')(f,ctx)
    return f,ctx
end
