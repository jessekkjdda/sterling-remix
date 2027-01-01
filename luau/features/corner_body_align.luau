-- The Sharp coordinator chooses once at the native jump entry, before launch.
-- Heartbeat only releases ownership; it never turns a character already in flight.
local getRotation=require('../core/rotation')
return function(runtime)
    local v=runtime.Vector3.new
    local function finite(n)return type(n)=='number'and n==n and math.abs(n)<math.huge end
    local function vector(p)return runtime.typeof(p)=='Vector3'and finite(p.X)and finite(p.Y)and finite(p.Z)end
    local function flat(p)
        if not vector(p)then return end
        local result=v(p.X,0,p.Z);if result.Magnitude>.001 then return result.Unit end
    end
    local function dot(a,b)return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
    return function(context)
        local player,input=context.LP,context.S.UserInputService
        local rotation=getRotation(context)
        local api={applied=0,errors=0,reason='Body alignment inactive'}
        local enabled,focused=false,true
        local provider,onAligned,handlers,jumpModule,entry,blockedOwner
        local claim,locked
        local nextTry=0;local listeners={}
        local function release()
            locked=nil
            local old=claim;claim=nil
            if old then
                local observed=old.humanoid.AutoRotate
                old:release(true)
                local shared=rotation.humanoids[old.humanoid]
                if observed==true and old.humanoid.Parent and(not shared or not shared.winner)then old.humanoid.AutoRotate=true end
            end
        end
        local function blocked(jump)
            if not focused or context.unloaded then return 'Body alignment paused'end
            if type(input.GetFocusedTextBox)=='function'and input:GetFocusedTextBox()then return 'Typing: native body control'end
            local properties=jump.Properties or {};local values=handlers and handlers.Values or {}
            if properties.IsRedirect or properties.IsStrafe or jump.State.IsStrafe
                or player:GetAttribute('Ability_Current')=='RedirectionJump'
                or player:GetAttribute('Modifier_RedirectionJump')==true then return 'Redirection owns this jump'end
            local air=context.ui.toggles.airmove
            if air and air.Value or values.Flags and values.Flags.IgnoreJumpVelocity then return 'Native air ability owns this jump'end
            if player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true then return 'Native serving body control'end
            local states=handlers and handlers.States or {}
            if type(states.IsServing)=='function'and states.IsServing()
                or type(states.IsStunned)=='function'and states.IsStunned()then return 'Native jump unavailable'end
            if values.CurrentMove then return 'Action already started: native body control'end
            if type(states.IsBusy)=='function'and states.IsBusy()then return 'Other action owns this jump'end
        end
        local function enter(jump,baseline,entryPosition)
            release()
            if not enabled or type(jump)~='table'or type(jump.State)~='table'or not jump.Client then return end
            local client=jump.Client;local character=player.Character;local hum,root=client.Humanoid,client.Root
            if client.Character~=character or client.Player~=player or not character or not character.Parent
                or not hum or not hum.Parent or hum.Health<=0 or hum.Sit or not root or not root.Parent or root.Anchored then return end
            -- Run after native validation (including its real Shift alignment), before applyLaunchVelocity.
            -- A yielded/late entry, double jump or already-lifted context cannot turn the body in the air.
            if jumpModule._CachedContext~=jump or jump.State.HasLifted or jump.State.HasLanded
                or hum.FloorMaterial==runtime.Enum.Material.Air or not vector(entryPosition)
                or (root.Position-entryPosition).Magnitude>.05 then api.reason='Airborne entry: wait for next grounded jump';return end
            local reason=blocked(jump)
            if reason then api.reason=reason;return end
            if root.CFrame.UpVector.Y<.95 then api.reason='Unsupported body orientation';return end
            local target=provider and provider()
            local direction=type(target)=='table'and vector(target.position)and flat(target.position-root.Position)
            if not direction then api.reason='Aim at a corner before jumping';return end
            claim=rotation:capture(hum,baseline)
            locked={root=root,humanoid=hum,character=character,jump=jump,target=table.clone(target),direction=direction,clock=runtime.os.clock(),applied=false}
            local ticket=locked
            claim:hold(20,function()
                if not enabled or locked~=ticket or ticket.applied then return end
                -- A retained callback cannot turn the character after a late ownership handoff.
                if jump.State.HasLifted or hum.FloorMaterial==runtime.Enum.Material.Air or blocked(jump)then return end
                root.CFrame=runtime.CFrame.lookAt(root.Position,root.Position+direction)
                ticket.applied=true;api.applied+=1;api.reason='Body aligned '..tostring(target.lane or 'corner')
                if onAligned then onAligned(ticket)end
            end)
            if not ticket.applied then release();api.reason='Another rotation owner has priority'end
        end
        local function uninstall()
            local e=entry;entry=nil
            if not e then return end
            e.dead=true
            if e.module.enterJumpState==e.wrapper then pcall(function()e.module.enterJumpState=e.original end)end
        end
        local function install()
            if entry then
                if entry.module.enterJumpState~=entry.wrapper then
                    blockedOwner=entry.module;uninstall();release();api.reason='Native jump entry owner changed'
                end
                return
            end
            if runtime.os.clock()<nextTry then return end
            nextTry=runtime.os.clock()+.5
            local node=context.S.ReplicatedFirst
            for _,name in {'Controllers','GameController'}do node=node and node:FindFirstChild(name)end
            local function load(module)
                if not module then return end
                local ok,value=pcall(runtime.require,module)
                if ok and type(value)=='table'then return value end
            end
            handlers=load(node and node:FindFirstChild('Handlers'))
            local move=node and node:FindFirstChild('Actions');move=move and move:FindFirstChild('Move')
            local jump=move and move:FindFirstChild('Jump');jumpModule=load(jump)
            local validation=load(jump and jump:FindFirstChild('Validation'))
            if not handlers or not jumpModule or not validation or validation==blockedOwner or type(validation.enterJumpState)~='function'then
                api.reason='Native jump entry unavailable';return
            end
            local e={module=validation,original=validation.enterJumpState,dead=false}
            e.wrapper=function(jump,...)
                if e.dead or not enabled then return e.original(jump,...)end
                local hum=type(jump)=='table'and jump.Client and jump.Client.Humanoid
                local root=type(jump)=='table'and jump.Client and jump.Client.Root
                local shared=hum and rotation.humanoids[hum]
                local baseline=shared and shared.original
                if baseline==nil and hum then baseline=hum.AutoRotate end
                local position=root and root.Position
                local result=table.pack(e.original(jump,...))
                local ok,message=pcall(enter,jump,baseline,position)
                if not ok then api.errors+=1;api.lastError=tostring(message);release();api.reason='Body alignment unavailable'end
                return table.unpack(result,1,result.n)
            end
            local ok=pcall(function()validation.enterJumpState=e.wrapper end)
            if ok then entry=e;api.reason='Aim at a corner before the next jump'
            else e.dead=true;api.reason='Native jump entry is read-only'end
        end
        function api.Selection()
            if not enabled or context.unloaded or not focused or not locked or not locked.applied or not entry or entry.dead or entry.module.enterJumpState~=entry.wrapper then return end
            -- Passive checks only: this is also called from the native RPC hook.
            local jump=locked.jump;local properties=jump.Properties or {};local values=handlers and handlers.Values or {}
            local air=context.ui.toggles.airmove;local hum,root=locked.humanoid,locked.root
            if jumpModule._CachedContext~=jump or jump.State.HasLanded or properties.IsRedirect or properties.IsStrafe or jump.State.IsStrafe
                or values.Flags and values.Flags.IgnoreJumpVelocity or values.CurrentMove and values.CurrentMove~='Spike'
                or air and air.Value or hum.AutoRotate==true or hum.Health<=0 or hum.Sit
                or not root.Parent or root.Anchored or player.Character~=locked.character then return end
            local shared=rotation.humanoids[hum];local look=flat(root.CFrame.LookVector)
            if not shared or shared.winner~=claim or not look or dot(look,locked.direction)<math.cos(math.rad(5))then return end
            return locked
        end
        function api.Step()
            if not enabled then return end
            local ok,message=pcall(function()
                install()
                if locked and(not api.Selection()or not focused or context.unloaded or runtime.os.clock()-locked.clock>4)then
                    release();api.reason='Native body control: wait for next jump'
                end
            end)
            if not ok then api.errors+=1;api.lastError=tostring(message);release();api.reason='Body alignment unavailable'end
        end
        function api.Start(callback,aligned)
            api.Stop();enabled=true;focused=true;provider=callback;onAligned=aligned;nextTry=0;install()
            listeners[#listeners+1]=context.S.RunService.Heartbeat:Connect(api.Step)
            if input.WindowFocusReleased then listeners[#listeners+1]=input.WindowFocusReleased:Connect(function()
                focused=false;release();api.reason='Window unfocused: wait for next jump'
            end)end
            if input.WindowFocused then listeners[#listeners+1]=input.WindowFocused:Connect(function()focused=true end)end
            for _,name in {'Ability_Current','Modifier_RedirectionJump'}do
                listeners[#listeners+1]=player:GetAttributeChangedSignal(name):Connect(function()
                    if player:GetAttribute('Ability_Current')=='RedirectionJump'or player:GetAttribute('Modifier_RedirectionJump')==true then
                        release();api.reason='Redirection owns this jump'
                    end
                end)
            end
        end
        function api.Stop()
            enabled=false;release();uninstall();provider=nil;onAligned=nil
            for _,connection in ipairs(listeners)do connection:Disconnect()end;table.clear(listeners)
            handlers=nil;jumpModule=nil;blockedOwner=nil;nextTry=0;api.reason='Body alignment inactive'
        end
        context.maid:Give(api.Stop)
        return api
    end
end
