-- Native movement-input adapter. The game owns tilt values, joints and UpdateTilt.
-- No synthetic key events, joint transforms, jump-function replacements or attack writes.
return function(runtime)
    local v=runtime.Vector3.new
    local function valid(p)
        return runtime.typeof(p)=='Vector3'and p.X==p.X and p.Y==p.Y and p.Z==p.Z
            and math.abs(p.X)<math.huge and math.abs(p.Y)<math.huge and math.abs(p.Z)<math.huge
    end
    return function(context)
        local player,input=context.LP,context.S.UserInputService
        local api={applied=0,errors=0,reason='Native input inactive'}
        local enabled,focused,provider=false,true,nil
        local handlers,orchestrator,jumpModule,special,entry,blocked
        local retryAt=0;local listeners={}
        local function child(parent,name)return parent and parent:FindFirstChild(name)end
        local function module(item)
            if not item then return nil end
            local ok,value=pcall(runtime.require,item);return ok and type(value)=='table'and value or nil
        end
        local function release(e,zero)
            if not e or not e.active then return end
            e.active=false;e.held=nil;e.stroke=nil;e.wasSpiking=false;e.skipStroke=nil;e.goal=nil
            if e.controls.moveFunction~=e.wrapper or e.character~=player.Character or not e.humanoid
                or not e.humanoid.Parent or e.humanoid.Health<=0 or not e.user then return end
            local saved=e.user
            local move,relative=saved.move,saved.relative
            if zero then move=v(0,0,0);relative=false end
            pcall(e.original,player,move,relative,table.unpack(saved.args,1,saved.args.n))
        end
        local function uninstall()
            local e=entry;entry=nil
            if not e then return end
            release(e,not focused);e.dead=true
            if e.controls.moveFunction==e.wrapper then pcall(function()e.controls.moveFunction=e.original end)end
        end
        local function state()
            if not enabled or context.unloaded or not focused then return nil,'Native input paused'end
            if not handlers or not handlers.States or not jumpModule then return nil,'Native jump unavailable'end
            if type(input.GetFocusedTextBox)=='function'and input:GetFocusedTextBox()then return nil,'Typing: manual controls'end
            local jump=jumpModule._CachedContext
            local client=type(jump)=='table'and jump.Client
            local flags=type(jump)=='table'and jump.State
            local character=player.Character;local hum=client and client.Humanoid
            local root=client and client.Root
            if not character or not character.Parent or not client or client.Character~=character
                or not hum or not hum.Parent or hum.Health<=0 or hum.Sit or not root or not root.Parent or root.Anchored
                or not flags or flags.HasLanded or not flags.HasLifted or hum.FloorMaterial~=runtime.Enum.Material.Air
                or type(handlers.States.IsJumping)~='function'or not handlers.States.IsJumping()then return nil,'Native airborne jump required'end
            local properties=jump.Properties or {}
            local values=handlers.Values or {}
            local air=context.ui.toggles.airmove
            if properties.IsRedirect or properties.IsStrafe or flags.IsStrafe or hum.AutoRotate==true
                or player:GetAttribute('Ability_Current')=='RedirectionJump'
                or player:GetAttribute('Modifier_RedirectionJump')==true
                or values.Flags and values.Flags.IgnoreJumpVelocity or air and air.Value then return nil,'Manual air/redirection controls'end
            if player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true then return nil,'Native serve controls'end
            if type(handlers.States.IsServing)=='function'and handlers.States.IsServing()
                or type(handlers.States.IsStunned)=='function'and handlers.States.IsStunned()then return nil,'Native jump unavailable'end
            local move=values.CurrentMove
            if move and move~='Spike'then return nil,'Other move: manual controls'end
            local active=orchestrator and orchestrator._activeContext
            if type(handlers.States.IsBusy)=='function'and handlers.States.IsBusy()and move~='Spike'
                and not(active and active.Move=='Spike')then return nil,'Other action: manual controls'end
            return jump,move=='Spike'or active and active.Move=='Spike',active
        end
        local function install()
            if not enabled then return end
            if entry then
                if entry.controls.moveFunction==entry.wrapper then return end
                blocked=entry.controls;uninstall();api.reason='Movement owner changed';return
            end
            if runtime.os.clock()<retryAt then return end
            retryAt=runtime.os.clock()+.5
            local controllers=child(context.S.ReplicatedFirst,'Controllers')
            local game=child(controllers,'GameController')
            local move=child(child(game,'Actions'),'Move')
            handlers=module(child(game,'Handlers'))
            orchestrator=module(child(child(move,'DoMove'),'Orchestrator'))
            jumpModule=module(child(move,'Jump'))
            special=context.knit.controller('SpecialController')
            local scripts=child(player,'PlayerScripts');local playerModule=module(child(scripts,'PlayerModule'))
            local ok,controls=pcall(function()return playerModule and playerModule:GetControls()end)
            if not ok or type(controls)~='table'or type(controls.moveFunction)~='function'or controls==blocked then
                api.reason='Native PlayerModule input unavailable';return
            end
            if not handlers or not handlers.Values or not jumpModule then api.reason='Native jump unavailable';return end
            local e={controls=controls,original=controls.moveFunction,dead=false,active=false}
            e.wrapper=function(who,moveVector,cameraRelative,...)
                if e.dead or not enabled or who~=player then return e.original(who,moveVector,cameraRelative,...)end
                e.user={move=moveVector,relative=cameraRelative,args=table.pack(...)}
                local ok,goal=pcall(function()
                    if controls.controlsEnabled==false or not controls.activeController or controls.activeController.enabled==false
                        then e.held=nil;e.stroke=nil;e.wasSpiking=false;e.skipStroke=nil;e.goal=nil;api.reason='Native controls disabled';return end
                    local jump,spiking,stroke=state()
                    if not jump then api.reason=spiking;e.held=nil;e.stroke=nil;e.jump=nil;e.wasSpiking=false;e.skipStroke=nil;return end
                    if e.jump~=jump then
                        e.jump=jump;e.held=nil;e.stroke=nil;e.wasSpiking=false;e.skipStroke=nil;e.active=false;e.goal=nil
                    end
                    local newStroke=spiking and(not e.wasSpiking or e.stroke and stroke and e.stroke~=stroke)
                    if not spiking then e.held=nil;e.stroke=nil;e.skipStroke=nil end
                    if newStroke then
                        e.held=e.active and e.goal and v(e.goal.X,1,e.goal.Z)or nil
                        e.skipStroke=e.held==nil
                    end
                    e.wasSpiking=spiking
                    if spiking and e.skipStroke then api.reason='Spike already started: native manual tilt';e.stroke=stroke;return end
                    local value
                    if spiking and e.held then value=e.held
                    elseif provider then value=provider(jump)end
                    if not valid(value)or math.abs(value.Y-1)>.001 or v(value.X,0,value.Z).Magnitude>1.001 then
                        api.reason='No native tilt plan';return
                    end
                    if spiking then e.held=value;e.stroke=stroke else e.held=nil;e.stroke=nil end
                    e.character=jump.Client.Character;e.humanoid=jump.Client.Humanoid
                    return v(value.X,0,value.Z)
                end)
                if ok and goal then
                    e.active=false
                    local result=table.pack(e.original(who,goal,false,...))
                    e.active=true;e.appliedAt=runtime.os.clock();e.goal=goal;api.applied+=1;api.reason='Native tilt active'
                    return table.unpack(result,1,result.n)
                end
                if not ok then api.errors+=1;api.reason='Native input calculation unavailable' end
                e.active=false
                return e.original(who,moveVector,cameraRelative,...)
            end
            local assigned=pcall(function()controls.moveFunction=e.wrapper end)
            if assigned then entry=e;api.reason='Native input ready'else e.dead=true;api.reason='Native input is read-only'end
        end
        function api.Ready()return enabled and entry~=nil and not entry.dead and entry.controls.moveFunction==entry.wrapper end
        function api.Active()
            return api.Ready()and entry.active and runtime.os.clock()-(entry.appliedAt or -math.huge)<.2
        end
        function api.Rebase()
            if not entry then return end
            entry.active=false;entry.goal=nil;entry.held=nil;entry.stroke=nil;entry.jump=nil;entry.wasSpiking=false;entry.skipStroke=nil
            api.reason='Body aligned: waiting for fresh native input'
        end
        function api.Preview()
            if not api.Ready()then return nil,api.reason end
            local jump,reason=state()
            if not jump then return nil,reason end
            local active=orchestrator and orchestrator._activeContext
            local charge=active and active.Move=='Spike'and active.Charge
            if charge==nil and type(handlers.States.Charge)=='function'then charge=handlers.States.Charge()end
            if charge==nil then charge=1 end
            if not special or type(special.ChargeSpring)~='function'then return nil,'Native TSH charge unavailable'end
            local direction=jump.Client.Humanoid.MoveDirection
            local tilt=valid(direction)and v(direction.X,1,direction.Z)or handlers.Values.TiltDirection
            return {Charge=charge,SpecialCharge=special.ChargeSpring(),TiltDirection=tilt}
        end
        function api.Step()if enabled then install()end end
        function api.Start(callback)
            if enabled then api.Stop()end
            enabled=true;focused=true;provider=callback;blocked=nil;retryAt=0;install()
            if input.WindowFocusReleased then listeners[#listeners+1]=input.WindowFocusReleased:Connect(function()
                focused=false;release(entry,true);api.reason='Window unfocused: manual controls'
            end)end
            if input.WindowFocused then listeners[#listeners+1]=input.WindowFocused:Connect(function()focused=true end)end
        end
        function api.Stop()
            enabled=false;provider=nil;uninstall()
            for _,connection in ipairs(listeners)do connection:Disconnect()end
            table.clear(listeners);handlers,orchestrator,jumpModule,special=nil,nil,nil,nil;blocked=nil;retryAt=0
            api.reason='Native input inactive'
        end
        context.maid:Give(api.Stop)
        return api
    end
end
