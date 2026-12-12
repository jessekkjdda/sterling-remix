-- Initializer 598; helpers 1232-1248 and 5643-5651.
local isMobile=require('../ui/mobile_device')
return function(runtime)
    return function(context)
        local ui,player,services=context.ui,context.LP,context.S
        local workspace,run,storage=services.Workspace,services.RunService,services.ReplicatedStorage
        local name=context.util.randomName()
        local green=runtime.Color3.fromRGB(60,220,90);local red=runtime.Color3.fromRGB(235,60,60);local orange=runtime.Color3.fromRGB(250,180,40)
        local rotation=runtime.CFrame.Angles(0,0,math.rad(90));local offset=runtime.Vector3.new(0,.1,0)
        local enabled=false;local maid=context.Maid.new();local balls={}
        local interval=isMobile(runtime) and .1 or .05
        local physics,controller,marker,label,lastPart,lastPosition,lastColor,lastText,net
        local lastTime,nextLoad,nextGravity,nextNet=0,0,0,0
        local lastVelocity=runtime.Vector3.zero;local gravity=17
        local function dependencies(now)
            if physics and controller then return end
            if now<nextLoad then return end
            nextLoad=now+2
            if not physics then
                local ok,value=pcall(runtime.require,storage.Common.Physics)
                if ok and type(value)=='table' then physics=value end
            end
            if not controller then controller=context.knit.controller('BallController') end
        end
        local function getGravity()
            local ok,value=pcall(function()
                local config=runtime.require(storage.Configuration.Game)
                local state=runtime.require(storage.Common.State)
                return state.get(storage,state.Id.Modifier,'BallGravity',config.Physics.Gravity)
            end)
            if ok and type(value)=='number' and value>0 then return value end
            return 17
        end
        local function findNet()
            local map=workspace:FindFirstChild('Map')
            local collide=map and map:FindFirstChild('BallCollideOnly')
            local found=collide and collide:FindFirstChild('Net')
            return found or nil
        end
        local function root(ball)
            if ball.PrimaryPart then return ball.PrimaryPart end
            for _,part in ipairs(ball:GetChildren()) do if part:IsA('BasePart') and part.Name~='HITBOX.BALL' then return part end end
        end
        local function track(ball)
            if ball:IsA('Model') and ball.Name:match('^CLIENT_BALL_%d+$') and balls[ball]==nil then balls[ball]=false end
        end
        local function nearest(position)
            local selected;local distance=math.huge
            for ball,part in pairs(balls) do
                if ball.Parent then
                    if not part or not part.Parent then part=root(ball);balls[ball]=part or false end
                    if part then local current=(part.Position-position).Magnitude;if current<distance then distance=current;selected=part end end
                end
            end
            return selected
        end
        local function flightTime(position,velocity,acceleration,floor)
            local height=position.Y-floor
            if height<0 then return nil end
            local discriminant=velocity.Y*velocity.Y+2*acceleration*height
            if discriminant<0 then return nil end
            local time=(velocity.Y+math.sqrt(discriminant))/acceleration
            if time~=time or time<=0 or time>15 then return nil end
            return time
        end
        local function hitsNet(position,velocity,acceleration,time)
            if not net or not net.Parent or math.abs(velocity.Z)<.01 then return false end
            local crossing=(net.Position.Z-position.Z)/velocity.Z
            if crossing<=0 or time<=crossing then return false end
            local y=position.Y+velocity.Y*crossing-.5*acceleration*crossing*crossing
            local x=position.X+velocity.X*crossing;local center,size=net.Position,net.Size
            if center.Y+size.Y*.5<y or y<center.Y-size.Y*.5 then return false end
            return math.abs(x-center.X)<=size.X*.5
        end
        local function velocity(part)
            local active=controller and controller.ActiveBalls
            if type(active)=='table' then
                for _,entry in pairs(active) do
                    local ball=entry.Ball
                    if ball and ball.Parent and ball:IsAncestorOf(part) and runtime.typeof(entry.Velocity)=='Vector3' then return entry.Velocity end
                end
            end
            return lastVelocity
        end
        local function predict(part)
            local position=part.Position;local speed=velocity(part)
            local floor=physics.LastFloorHeight
            if not floor then
                local ok,value=pcall(physics.calculateFloorHeight,position,true)
                floor=ok and value or nil
            end
            if not floor then return nil end
            local time=flightTime(position,speed,gravity,floor)
            if not time then return nil end
            local point=runtime.Vector3.new(position.X+speed.X*time,floor,position.Z+speed.Z*time)
            local ok,height=pcall(physics.calculateFloorHeight,runtime.Vector3.new(point.X,position.Y,point.Z),true)
            if ok and type(height)=='number' and math.abs(height-floor)>.05 then
                local refined=flightTime(position,speed,gravity,height)
                if refined then time=refined;point=runtime.Vector3.new(position.X+speed.X*time,height,position.Z+speed.Z*time) end
            end
            return point,time,hitsNet(position,speed,gravity,time)
        end
        local function createMarker()
            local part=runtime.Instance.new('Part');part.Name=name;part.Shape=runtime.Enum.PartType.Cylinder
            part.Size=runtime.Vector3.new(.2,7,7);part.Anchored=true;part.CanCollide=false;part.CanQuery=false;part.CanTouch=false
            part.Material=runtime.Enum.Material.Neon;part.Transparency=1;part.CastShadow=false;part.Parent=workspace.CurrentCamera or workspace
            local gui=runtime.Instance.new('BillboardGui');gui.Size=runtime.UDim2.new(0,90,0,30);gui.StudsOffset=runtime.Vector3.new(0,4,0);gui.AlwaysOnTop=true;gui.Parent=part
            local text=runtime.Instance.new('TextLabel');text.Size=runtime.UDim2.fromScale(1,1);text.BackgroundTransparency=1;text.TextScaled=true
            text.Font=runtime.Enum.Font.GothamBold;text.TextStrokeTransparency=0;text.Parent=gui
            marker=part;label=text;lastColor=nil;lastText=nil
        end
        local function hide() if marker and marker.Parent and marker.Transparency~=1 then marker.Transparency=1 end end
        local function destroyMarker()
            if marker then pcall(function() marker:Destroy() end) end
            marker=nil;label=nil;lastColor=nil;lastText=nil
        end
        local function step()
            local now=runtime.os.clock();dependencies(now)
            if not physics then hide();return end
            if nextGravity<=now then nextGravity=now+1;gravity=getGravity() end
            if (not net or not net.Parent) and nextNet<=now then nextNet=now+2;net=findNet() end
            local character=player.Character;local playerRoot=character and character:FindFirstChild('HumanoidRootPart')
            local part=playerRoot and nearest(playerRoot.Position)
            if not part then hide();lastPart=nil;lastPosition=nil;return end
            if lastPart==part and lastPosition and lastTime<now then lastVelocity=(part.Position-lastPosition)/(now-lastTime) end
            lastPart=part;lastPosition=part.Position;lastTime=now
            local point,time,blocked=predict(part)
            if not point then hide();return end
            if not marker or not marker.Parent then destroyMarker();createMarker() end
            local color,text
            if blocked then color=orange;text='NET'
            else
                local inside=true
                if physics._getCourtlines and physics._getCourtlines() and physics.isPositionInCourt then
                    local ok,result=pcall(physics.isPositionInCourt,point,nil,part.Size.X*.5,nil)
                    inside=not ok or result
                end
                if inside then color=green;text='IN' else color=red;text='OUT' end
            end
            local urgency=math.clamp(1-time/2,0,1);local size=6+urgency*3
            marker.Size=runtime.Vector3.new(.2,size,size);marker.Transparency=.35-urgency*.15;marker.CFrame=runtime.CFrame.new(point+offset)*rotation
            if color~=lastColor then lastColor=color;marker.Color=color;label.TextColor3=color end
            local caption=text..'  '..string.format('%.1fs',time)
            if caption~=lastText then lastText=caption;label.Text=caption end
        end
        local function start()
            if enabled then return end
            enabled=true
            for _,child in ipairs(workspace:GetChildren()) do track(child) end
            maid:Give(workspace.ChildAdded:Connect(track))
            maid:Give(workspace.ChildRemoved:Connect(function(ball) balls[ball]=nil end))
            local elapsed=0
            maid:Give(run.Heartbeat:Connect(function(dt) elapsed+=dt;if elapsed<interval then return end;elapsed=0;step() end))
        end
        local function stop()
            enabled=false;maid:Clean();table.clear(balls);destroyMarker()
            lastPart=nil;lastPosition=nil;lastTime=0;lastVelocity=runtime.Vector3.zero
            nextGravity=0;nextNet=0;net=nil
        end
        context.maid:Give(stop)
        ui.group('Visuals','Ball Prediction','Right'):AddToggle('ballmarker',{text='Landing Marker',tip="Predict where the ball land and say if it's out or not",default=false,
            callback=function(value) if value then start() else stop() end end})
    end
end
