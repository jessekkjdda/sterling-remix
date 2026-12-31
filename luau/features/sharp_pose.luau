-- Display the automatic Sharp tilt. Native C0, Values.TiltDirection and the
-- jump/collision routines stay owned by the game until its contact is confirmed.
return function(runtime)
    local v,cf=runtime.Vector3.new,runtime.CFrame
    local function valid(value)
        return runtime.typeof(value)=='Vector3' and value.X==value.X and value.Y==value.Y and value.Z==value.Z
            and math.abs(value.Y-1)<.001 and v(value.X,0,value.Z).Magnitude<=1.001
    end
    local function dot(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
    return function(context)
        local api={applied=0,errors=0};local enabled,provider=false,nil
        local handlers,orchestrator,special,tiltClass
        local character,root,humanoid,joint,nativeTilt
        local beforeAnimation,afterSimulation,last
        local pitch,roll,resolveAt=0,0,0
        local function module(item)
            if not item then return nil end
            local ok,value=pcall(runtime.require,item)
            return ok and type(value)=='table' and value or nil
        end
        local function child(parent,name) return parent and parent:FindFirstChild(name) end
        local function restore()
            local entry=last;last=nil
            if entry then pcall(function()
                if entry.joint.Parent and entry.joint.Transform==entry.written then entry.joint.Transform=entry.base end
            end) end
        end
        local function resolve()
            local nextCharacter=context.LP.Character
            if joint and joint.Parent and character==nextCharacter and root and root.Parent then return true end
            restore();joint=nil;pitch,roll=0,0
            if runtime.os.clock()<resolveAt then return false end
            resolveAt=runtime.os.clock()+.25
            local controllers=child(context.S.ReplicatedFirst,'Controllers')
            local game=child(controllers,'GameController')
            local move=child(child(game,'Actions'),'Move')
            handlers=module(child(game,'Handlers'))
            orchestrator=module(child(child(move,'DoMove'),'Orchestrator'))
            special=context.knit.controller('SpecialController')
            tiltClass=module(child(child(context.S.ReplicatedStorage,'Tools'),'TiltJoint'))
            character=nextCharacter
            root=character and (character.PrimaryPart or child(character,'HumanoidRootPart'))
            humanoid=character and character:FindFirstChildOfClass('Humanoid')
            local lower=child(character,'LowerTorso')
            local candidate=child(lower,'Root')
            if not handlers or type(handlers.Values)~='table' or not root or not humanoid or not candidate then return false end
            if not candidate:IsA('Motor6D') and not candidate:IsA('AnimationConstraint') then return false end
            nativeTilt=tiltClass and tiltClass.All and tiltClass.All[character]
            if candidate:IsA('AnimationConstraint') and not nativeTilt then return false end
            joint=candidate
            return true
        end
        function api.Ready() return enabled and beforeAnimation~=nil and afterSimulation~=nil and joint~=nil and joint.Parent~=nil end
        function api.Preview()
            if not enabled or not handlers or not handlers.States or type(handlers.States.IsJumping)~='function' or not handlers.States.IsJumping() then return nil end
            local move=handlers.Values.CurrentMove
            if move and move~='Spike' then return nil end
            if type(handlers.States.IsServing)=='function' and handlers.States.IsServing() then return nil end
            if type(handlers.States.IsStunned)=='function' and handlers.States.IsStunned() then return nil end
            local active=orchestrator and orchestrator._activeContext
            if type(handlers.States.IsBusy)=='function' and handlers.States.IsBusy() and move~='Spike'
                and not (active and active.Move=='Spike') then return nil end
            local charge=active and active.Move=='Spike' and active.Charge
            if charge==nil and type(handlers.States.Charge)=='function' then charge=handlers.States.Charge() end
            if charge==nil then charge=1 end
            if not special then special=context.knit.controller('SpecialController') end
            if not special or type(special.ChargeSpring)~='function' then return nil end
            return {Charge=charge,SpecialCharge=special.ChargeSpring(),TiltDirection=handlers.Values.TiltDirection}
        end
        local function paint(delta)
            if not enabled or not resolve() or not provider or humanoid.Health<=0 then restore();return end
            local state=api.Preview()
            if not state then restore();pitch,roll=0,0;return end
            local goal=provider({Client={Player=context.LP,Character=character,Root=root,Humanoid=humanoid}})
            if not valid(goal) then restore();pitch,roll=0,0;return end
            local unit=goal.Unit
            local forward=dot(root.CFrame.LookVector,unit)
            if forward>0 then forward*=2 end
            local side=dot(root.CFrame.RightVector,unit)
            local dt=type(delta)=='number' and delta==delta and math.clamp(delta,0,.1) or 1/60
            local alpha=1-math.exp(-15*dt)
            pitch+=(math.rad(-25*forward)-pitch)*alpha
            roll+=(math.rad(-25*side)-roll)*alpha
            local baseline=handlers.Values.JumpDefaultC0
            if runtime.typeof(baseline)~='CFrame' then
                baseline=nativeTilt and type(nativeTilt.GetRestC0)=='function' and nativeTilt:GetRestC0() or cf.identity
            end
            local natural=joint:IsA('Motor6D') and joint.C0 or nativeTilt:GetC0()
            local wanted=baseline*cf.Angles(pitch,0,roll)
            local source=joint.Transform
            if last and last.joint==joint and source==last.written then source=last.base end
            -- Motor C0 is outside Transform; AnimationConstraint's native adapter
            -- folds its C0 into Transform. Compensate each without writing C0.
            local correction=joint:IsA('Motor6D') and natural:Inverse()*wanted or wanted*natural:Inverse()
            local written=correction*source
            local entry={joint=joint,base=source,written=written}
            last=entry
            joint.Transform=written
            api.applied+=1
        end
        function api.Step() if enabled then pcall(resolve) end end
        function api.Start(callback)
            enabled=true;provider=callback;resolveAt=0;api.Step()
            -- Restore before the native animator/TiltJoint reads Transform again.
            -- Painting after simulation never changes the native collision basis.
            local ok=pcall(function()
                local run=context.S.RunService
                beforeAnimation=run.PreAnimation:Connect(restore)
                afterSimulation=run.PostSimulation:Connect(function(delta)
                    local painted=pcall(paint,delta)
                    if not painted then api.errors+=1;restore() end
                end)
            end)
            if not ok then
                if beforeAnimation then beforeAnimation:Disconnect();beforeAnimation=nil end
                if afterSimulation then afterSimulation:Disconnect();afterSimulation=nil end
                api.errors+=1
            end
        end
        function api.Stop()
            enabled=false;provider=nil;restore();pitch,roll=0,0
            if beforeAnimation then beforeAnimation:Disconnect();beforeAnimation=nil end
            if afterSimulation then afterSimulation:Disconnect();afterSimulation=nil end
            character,root,humanoid,joint,nativeTilt=nil,nil,nil,nil,nil
            resolveAt=0
        end
        context.maid:Give(api.Stop)
        return api
    end
end
