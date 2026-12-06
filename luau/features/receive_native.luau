-- Native receive geometry/state adapter. No prediction radius, lead time or server payload edits.
-- Bounds/query follow GameController.Actions.Move.DoMove.ClientHitbox in both supplied places.
return function(runtime)
    return function(context)
        local services,player=context.S,context.LP
        local workspace,storage=services.Workspace,services.ReplicatedStorage
        local api={move='Set'}
        local dependencies,loading,nextTry,epoch=nil,false,0,0
        local probe,params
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
                }
                result.special=context.knit.controller('SpecialController')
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
        function api.bounds(character)
            local d=resolve();local root=aliveRoot(character)
            if not d or not root then return nil end
            local special=d.special.Special()
            local definition=d.hitbox.get({Special=special,MoveId=api.move})
            if not definition then return nil end
            local offset,size=definition.Offset,definition.Size
            local extraOffset,tiltFactor
            if d.state.get(player,d.state.Id.Special,'ActivationState')==true and special
                and (special.Type=='Action' or special.Type=='ActionActivatable')
                and special.ActionMove==api.move and special.Metadata and special.Metadata.HitboxSize then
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
        function api.contacts(character,balls)
            local generation=epoch
            local frame,size=api.bounds(character)
            if generation~=epoch or not frame or not size then return nil end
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
        function api.canInteract(ball)
            local d=resolve();local root=ball and ball.PrimaryPart
            if not d or not root or not root.Parent then return false end
            local ok,value=pcall(d.physics.canInteract,player,api.move,root.Position)
            return ok and value==true
        end
        function api.close()
            epoch+=1
            if probe then probe:Destroy();probe=nil end
            params=nil
        end
        return api
    end
end
