-- Initializer 613; movement helpers 1318-1324, 5687-5688.
return function(runtime)
    local task,Vector3,Enum=runtime.task,runtime.Vector3,runtime.Enum
    return function(context)
        local ui,player=context.ui,context.LP
        local run,workspace=context.S.RunService,context.S.Workspace
        local name=context.util.randomName()
        local air=Enum.Material.Air
        local force=Vector3.new(math.huge,0,math.huge)
        local speed,running=16,false
        local maid=context.Maid.new()
        local body,active,character,humanoid,root,controls=nil,false,nil,nil,nil,nil
        local nextAttempt=0
        local function getControls(now)
            if controls~=nil then return controls end
            if now<nextAttempt then return nil end
            nextAttempt=now+2
            local ok,value=pcall(function() return runtime.require(player.PlayerScripts.PlayerModule):GetControls() end)
            if ok and value then controls=value end
            return controls
        end
        local function release()
            if body and active then
                body.MaxForce=Vector3.zero
                body.Velocity=Vector3.zero
                active=false
            end
        end
        local function step()
            local current=player.Character
            if current~=character or not humanoid or not humanoid.Parent or not root or not root.Parent then
                character=current
                humanoid=current and current:FindFirstChildOfClass('Humanoid') or nil
                root=current and current:FindFirstChild('HumanoidRootPart') or nil
            end
            if not humanoid or not root then return end
            if body and body.Parent~=root then body:Destroy();body=nil end
            if not body then
                body=runtime.Instance.new('BodyVelocity')
                body.Name=name;body.MaxForce=Vector3.zero;body.Velocity=Vector3.zero;body.P=12500;body.Parent=root
                active=false
            end
            if humanoid.FloorMaterial~=air then release();return end
            local direction=humanoid.MoveDirection
            if direction.Magnitude==0 then
                local input=getControls(runtime.os.clock())
                if input then
                    local ok,value=pcall(input.GetMoveVector,input)
                    if ok and runtime.typeof(value)=='Vector3' and value.Magnitude>0 then
                        local camera=workspace.CurrentCamera
                        if camera then value=camera.CFrame:VectorToWorldSpace(value) end
                        direction=Vector3.new(value.X,0,value.Z)
                    end
                end
            end
            if direction.Magnitude>0 then
                if not active then body.MaxForce=force;active=true end
                body.Velocity=direction.Unit*speed
            else release() end
        end
        local function stop()
            running=false;maid:Clean()
            if body then pcall(function() body:Destroy() end) end
            body=nil;active=false;character=nil;humanoid=nil;root=nil
        end
        local function start()
            if running then return end
            running=true;maid:Give(run.Heartbeat:Connect(step))
        end
        context.maid:Give(stop)
        local group=ui.group('Character','Movement','Right')
        group:AddToggle('airmove',{text='Air Movement',tip='Move in the air',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddSlider('airspeed',{text='Air Movement Speed',default=16,min=0,max=100,step=1,
            callback=function(value) speed=tonumber(value) or 16 end})
    end
end
