-- V56 TEST: back-line corners, variable trajectory, observed-speed calibration.
local createTrajectory=require('./corner_trajectory')
return function(runtime)
    local vector=runtime.Vector3.new
    local trajectory=createTrajectory(runtime)
    local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
    local function valid(v) return runtime.typeof(v)=='Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z) end
    local function dot(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
    return function(context)
        local player,ui=context.LP,context.ui
        local world,storage=context.S.Workspace,context.S.ReplicatedStorage
        local enabled,removeHook,render=false,nil,nil
        local snapshot,physics,state,gameConfig,ballClass
        local step=1/60
        local pendingShot
        local learnedSpeeds={}
        -- Bootstrap only: the full server spike-to-velocity formula is absent from the dumps.
        -- A verified outgoing local spike replaces this estimate for its charge/style key.
        local bootstrapSpeed=100

        local function load(module)
            if not module then return nil end
            local ok,result=pcall(runtime.require,module)
            return ok and type(result)=='table' and result or nil
        end
        local function dependencies()
            if physics==nil then physics=load(storage.Common and storage.Common.Physics) or false end
            if state==nil then state=load(storage.Common and storage.Common.State) or false end
            if gameConfig==nil then gameConfig=load(storage.Configuration and storage.Configuration.Game) or false end
            if ballClass==nil then
                local first=context.S.ReplicatedFirst
                local controllers=first and first:FindFirstChild('Controllers')
                local controller=controllers and controllers:FindFirstChild('BallController')
                ballClass=load(controller and controller:FindFirstChild('Ball')) or false
            end
        end
        local function modifier(name,default)
            if state and state.Id and state.Id.Modifier and type(state.get)=='function' then
                local ok,value=pcall(state.get,storage,state.Id.Modifier,name,default)
                if ok and finite(value) then return value end
            end
            local value=storage:GetAttribute('Modifier_'..name)
            return finite(value) and value or default
        end
        local function geometry()
            local lines=physics and type(physics._getCourtlines)=='function' and physics._getCourtlines()
            local map=world:FindFirstChild('Map')
            local court=map and map:FindFirstChild('Court')
            if lines and lines:IsA('BasePart') then
                return lines.Position,lines.Size*.5,court and court.Position.Y+court.Size.Y*.5 or lines.Position.Y+lines.Size.Y*.5,map
            end
            if court and court:IsA('BasePart') then
                return court.Position,court.Size*.5-vector(1,0,1),court.Position.Y+court.Size.Y*.5,map
            end
        end
        local function nativeBall(model,controller)
            local all=ballClass and ballClass.All
            if type(all)=='table' then
                local id=model:GetAttribute('Id') or tonumber(model.Name:match('(%d+)$'))
                local candidate=id and all[id]
                if candidate and candidate.Ball==model then return candidate end
            end
            local active=controller and (controller.ActiveBalls or controller.Balls)
            if type(active)=='table' then
                for _,candidate in pairs(active) do
                    if type(candidate)=='table' and (candidate.Ball==model or candidate.Model==model or candidate.Instance==model) then return candidate end
                end
            end
        end
        local function calibrate(data)
            local shot=pendingShot
            if not shot then return end
            if runtime.os.clock()-shot.clock>1.5 then pendingShot=nil;return end
            if not finite(data.lastHit) or finite(shot.lastHit) and data.lastHit<=shot.lastHit
                or data.lastHitter~=player.Name or data.lastType~='Spike' then return end
            for _,ball in ipairs(data.balls) do
                if ball.model==shot.model and ball.native and valid(ball.native.Velocity) then
                    local velocity=ball.native.Velocity
                    local elapsed=finite(data.serverTime) and finite(data.lastHit) and math.clamp(data.serverTime-data.lastHit,0,.5) or 0
                    local multiplier=finite(ball.native.GravityMultiplier) and ball.native.GravityMultiplier>0 and ball.native.GravityMultiplier or 1
                    local launch=velocity+vector(0,data.gravity*multiplier*elapsed,0)
                    local horizontal=vector(launch.X,0,launch.Z)
                    if horizontal.Magnitude>1 and dot(horizontal.Unit,shot.flat)>.85 and launch.Magnitude>=20 and launch.Magnitude<=400 then
                        local prior=learnedSpeeds[shot.key]
                        learnedSpeeds[shot.key]={speed=prior and prior.speed*.35+launch.Magnitude*.65 or launch.Magnitude,gravityMultiplier=multiplier}
                    end
                    pendingShot=nil;return
                end
            end
        end
        local function collect(delta)
            dependencies()
            if finite(delta) and delta>0 then
                local scale=storage:GetAttribute('GlobalTimeScale')
                step=math.clamp(delta*(finite(scale) and scale>0 and scale or 1),1/240,1/15)
            end
            local character=player.Character
            local root=character and (character.PrimaryPart or character:FindFirstChild('HumanoidRootPart'))
            local center,half,floor,map=geometry()
            if not root or not center then snapshot=nil;return end
            local serving=player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true
            local controller=context.knit.controller('GameController')
            local cell=controller and (controller.IsServing or controller.States and controller.States.IsServing)
            if type(cell)=='function' then local ok,value=pcall(cell);serving=serving or ok and value==true end
            local cfg=gameConfig and gameConfig.Physics or {}
            local gravity=modifier('BallGravity',finite(cfg.Gravity) and cfg.Gravity or 17)
            local radius=(finite(cfg.Radius) and cfg.Radius or 1.2835)*modifier('BallSizeMultiplier',1)
            local collision=map and map:FindFirstChild('BallCollideOnly')
            local net=collision and collision:FindFirstChild('Net')
            local balls={};local ballController=context.knit.controller('BallController')
            for _,model in ipairs(world:GetChildren()) do
                if model:IsA('Model') and model.Name:match('^CLIENT_BALL_%d+$') then
                    local part=model.PrimaryPart
                    if not part then for _,child in ipairs(model:GetChildren()) do if child:IsA('BasePart') and child.Name~='HITBOX.BALL' then part=child;break end end end
                    if part then balls[#balls+1]={model=model,part=part,id=model:GetAttribute('ServerId'),native=nativeBall(model,ballController)} end
                end
            end
            local serverTime
            if type(world.GetServerTimeNow)=='function' then local ok,value=pcall(world.GetServerTimeNow,world);serverTime=ok and value or nil end
            local data={root=root,center=center,half=half,floor=floor,radius=radius,gravity=gravity,step=step,balls=balls,
                net=net and {x=net.Position.X,z=net.Position.Z,halfWidth=net.Size.X*.5+radius,halfDepth=net.Size.Z*.5+radius,top=net.Position.Y+net.Size.Y*.5+radius+.01} or nil,
                netZ=net and net.Position.Z or center.Z,index=player.Team and player.Team:GetAttribute('Index'),serving=serving,
                style=tostring(player:GetAttribute('Gameplay_Style') or ''),serverTime=serverTime,
                lastHit=storage:GetAttribute('LastHitTimestamp'),lastHitter=storage:GetAttribute('LastHitter'),lastType=storage:GetAttribute('LastHitType')}
            snapshot=data;calibrate(data)
        end
        local function sample(delta)
            local ok=pcall(collect,delta)
            if not ok then snapshot=nil end
        end
        local function plan(payload)
            local data=snapshot
            if not data or data.serving or not data.root.Parent then return nil end
            local ball,distance=nil,math.huge
            for _,candidate in ipairs(data.balls) do
                if candidate.part.Parent and (payload.BallId==nil or candidate.id==payload.BallId) then
                    local d=(candidate.part.Position-data.root.Position).Magnitude
                    if d<distance then ball,distance=candidate,d end
                end
            end
            if not ball then return nil end
            local origin=ball.part.Position
            if not valid(origin) then return nil end
            local camera=world.CurrentCamera
            local look=camera and camera.CFrame.LookVector or data.root.CFrame.LookVector
            if not valid(look) then return nil end
            local sign=data.index==1 and 1 or data.index==2 and -1 or data.root.Position.Z<data.netZ and 1 or -1
            local z=data.center.Z+sign*data.half.Z
            local left=vector(data.center.X-data.half.X-origin.X,0,z-origin.Z)
            local right=vector(data.center.X+data.half.X-origin.X,0,z-origin.Z)
            if left.Magnitude<.001 or right.Magnitude<.001 then return nil end
            local side
            if math.abs(look.X)>.0001 then side=look.X>0 and 1 or -1
            else side=dot(left.Unit,look)>dot(right.Unit,look) and -1 or 1 end
            local target=vector(data.center.X+side*data.half.X,data.floor+data.radius,z)
            local charge=finite(payload.Power) and payload.Power or finite(payload.Charge) and payload.Charge or 1
            local special=finite(payload.SpecialCharge) and payload.SpecialCharge or 0
            local key=string.format('%s:%.0f:%.0f',data.style,charge*20,special*10)
            local learned=learnedSpeeds[key]
            local speed=learned and learned.speed or bootstrapSpeed
            local gravity=data.gravity
            local native=ball.native
            if native then
                -- Curved/homing shots have a different model: preserve their native packet.
                if native.Target or valid(native.Acceleration) and native.Acceleration.Magnitude>.001 or valid(native.Jerk) and native.Jerk.Magnitude>.001 then return nil end
                if finite(native.GravityMultiplier) and native.GravityMultiplier>0 then gravity*=native.GravityMultiplier end
            end
            if learned then gravity=data.gravity*learned.gravityMultiplier end
            local result=trajectory.solve(origin,target,speed,gravity,data.step,data.net)
            if not result then return nil end
            result.key=key;result.ball=ball;result.lastHit=data.lastHit
            return result
        end
        local function apply(payload)
            local result=plan(payload)
            if not result then return end
            payload.LookVector=result.direction;payload.Direction=result.direction
            pendingShot={clock=runtime.os.clock(),model=result.ball.model,key=result.key,lastHit=result.lastHit,
                flat=vector(result.direction.X,0,result.direction.Z).Unit}
        end
        local function intercept(payload)
            if not enabled or type(payload)~='table' or payload.Move~='Spike' then return false end
            -- Prediction errors must not escape into the native InvokeServer dispatcher.
            pcall(apply,payload)
            return false
        end
        local function setEnabled(value)
            value=value==true
            if value==enabled then return end
            if not value then
                enabled=false;snapshot=nil;pendingShot=nil
                if render then render:Disconnect();render=nil end
                if removeHook then removeHook();removeHook=nil end
                if context.autoCornerAim==intercept then context.autoCornerAim=nil end
                return
            end
            local remote=context.knit.remote('BallService','RF','Interact')
            if remote then removeHook=context.hooks.add(remote,'InvokeServer',intercept) end
            if not removeHook then
                ui.notify('Auto Corner: Interact hook is unavailable',nil,'spikesettings')
                local toggle=ui.toggles.autocorner;if toggle then toggle:SetValue(false,true) end
                return
            end
            enabled=true;sample();render=world and context.S.RunService.RenderStepped:Connect(sample)
            context.autoCornerAim=intercept
        end
        for _,name in {'Context_IsServing','Context_IsHitting'} do context.maid:Give(player:GetAttributeChangedSignal(name):Connect(function() if enabled then sample() end end)) end
        context.maid:Give(function() setEnabled(false) end)
        local group=context.spikeGroup or ui.group('Main','Auto Corner','Right')
        group:AddToggle('autocorner',{text='Auto Corner',tip='Experimental back-line corner trajectory; camera chooses left/right; no fixed downward angle',callback=setEnabled})
        local targetOption
        targetOption=group:AddDropdown('autocornerreach',{text='Corner target',values={'Back corners'},default='Back corners',callback=function(value)
            -- Migrate old All/Nearest profiles without changing their saved option ID.
            if value~='Back corners' and targetOption then targetOption:SetValue('Back corners',true) end
        end})
        group:AddKeybind('autocornerbind',{text='Auto Corner bind',default='C',callback=function()
            local toggle=ui.toggles.autocorner;if toggle then toggle:SetValue(not toggle.Value) end
        end})
    end
end
