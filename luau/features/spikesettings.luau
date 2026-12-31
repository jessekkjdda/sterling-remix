-- Initializer 588; helpers 1153-1169 and 5552-5566. V42 adds scoped TSH bar control.
local createTshBarLock=require('./tsh_bar_lock')
local createTshBarVisual=require('./tsh_bar_visual')
local createTshBarLegit=require('./tsh_bar_lock_legit')
local createTshMinimum=require('./tsh_bar_minimum')
return function(runtime)
    return function(context)
        local ui,player,services=context.ui,context.LP,context.S
        local workspace,storage=services.Workspace,services.ReplicatedStorage
        ui.registerNotify('spikesettings','Spike Settings')
        local state={redirect=false,silent=false,sanju=false,maxcharge=false}
        local tshBarLock=createTshBarLock(runtime)(context)
        local tshBarVisual=createTshBarVisual(runtime)(context)
        local tshBarLegit=createTshBarLegit(runtime)(context)
        local tshMinimum=createTshMinimum(runtime)(context)
        local target,targetUntil,removeHook,float=nil,0,nil,nil
        local physics;local ballList={};local busy=false
        local muteMaid=context.Maid.new();local connections,sounds,boxes={},{},{}
        local function allBalls()
            table.clear(ballList)
            for _,child in ipairs(workspace:GetChildren()) do if child:IsA('Model') and child.Name:match('^CLIENT_BALL_%d+$') then ballList[#ballList+1]=child end end
            return ballList
        end
        local function ballPart(ball)
            if ball.PrimaryPart then return ball.PrimaryPart end
            for _,part in ipairs(ball:GetChildren()) do if part:IsA('BasePart') and part.Name~='HITBOX.BALL' then return part end end
        end
        local function geometry()
            if physics==nil then local ok,value=pcall(runtime.require,storage.Common.Physics);physics=ok and value or false end
            if physics and physics._getCourtlines then
                local ok,part=pcall(physics._getCourtlines)
                if ok and part and part:IsA('BasePart') then return part.Position,part.Size*.5,part.Position.Y end
            end
            local map=workspace:FindFirstChild('Map');local court=map and map:FindFirstChild('Court')
            if court then return court.Position,court.Size*.5-runtime.Vector3.new(1,0,1),court.Position.Y+court.Size.Y*.5 end
            return nil
        end
        local function aim(root)
            local center,half,floor=geometry()
            if not center then return nil end
            local map=workspace:FindFirstChild('Map');local collide=map and map:FindFirstChild('BallCollideOnly');local net=collide and collide:FindFirstChild('Net')
            local netZ=net and net.Position.Z or center.Z
            local netTop=net and net.Position.Y+net.Size.Y*.5 or floor+8
            local team=player.Team;local index=team and team:GetAttribute('Index')
            local sign=index==1 and 1 or index==2 and -1 or root.Position.Z<netZ and 1 or -1
            local nearest,distance=nil,math.huge
            for _,ball in ipairs(allBalls()) do local part=ballPart(ball);if part then local current=(part.Position-root.Position).Magnitude;if current<distance then distance=current;nearest=part end end end
            local position=nearest and nearest.Position or root.Position+runtime.Vector3.new(0,6,0)
            local slope=math.clamp(.45*(position.Y-netTop)/math.max(math.abs(netZ-position.Z),2),-.05,.3)
            local depth=math.max(half.Z-2,1)
            local goal=runtime.Vector3.new(center.X+(position.X-center.X)*.25,floor,center.Z+sign*depth*.55)
            local flat=runtime.Vector3.new(goal.X-position.X,0,goal.Z-position.Z)
            if flat.Magnitude<.01 then return nil end
            return (flat.Unit-runtime.Vector3.new(0,slope,0)).Unit
        end
        local function restoreMute()
            muteMaid:Clean()
            for _,connection in ipairs(connections) do pcall(function() connection:Enable() end) end
            for _,saved in ipairs(sounds) do if saved.inst.Parent then pcall(function() saved.inst.Volume=saved.level end) end end
            for _,saved in ipairs(boxes) do
                if saved.box.Parent then
                    if saved.made then saved.box:Destroy()
                    else pcall(function() saved.box.Size=saved.size;saved.box.Transparency=saved.trans end) end
                end
            end
            table.clear(connections);table.clear(sounds);table.clear(boxes);busy=false
        end
        local function muteConnections(remote)
            local get=context.env.fn('getconnections')
            if not get or not remote then return end
            local ok,list=pcall(get,remote.OnClientEvent)
            if ok and type(list)=='table' then
                for _,connection in ipairs(list) do pcall(function()
                    if connection.Enabled~=false then connection:Disable();connections[#connections+1]=connection end
                end) end
            end
        end
        local function muteSound(object)
            if not object:IsA('Sound') then return end
            sounds[#sounds+1]={inst=object,level=object.Volume}
            pcall(function() object.Volume=0;object:Stop() end)
        end
        local function beginMute(character)
            muteConnections(context.knit.remote('BallService','RE','Effects'))
            muteConnections(context.knit.remote('GameService','RE','Effect'))
            for _,parent in ipairs({workspace,services.SoundService,character}) do muteMaid:Give(parent.DescendantAdded:Connect(muteSound)) end
            local made=false
            for _,ball in ipairs(allBalls()) do
                local box=ball:FindFirstChild('HITBOX.BALL')
                if box then
                    boxes[#boxes+1]={box=box,size=box.Size,trans=box.Transparency};box.Size=runtime.Vector3.new(2,2,2)*300
                else
                    local part=ballPart(ball)
                    if part then
                        box=runtime.Instance.new('Part');box.Name='HITBOX.BALL';box.Shape=runtime.Enum.PartType.Ball
                        box.Size=runtime.Vector3.new(2,2,2)*300;box.CFrame=part.CFrame;box.Anchored=true;box.CanCollide=false;box.CanQuery=false;box.Transparency=1;box.Parent=ball
                        boxes[#boxes+1]={box=box,part=part,made=true};made=true
                    end
                end
            end
            if made then muteMaid:Give(services.RunService.Heartbeat:Connect(function()
                for _,saved in ipairs(boxes) do if saved.made and saved.box.Parent and saved.part.Parent then saved.box.CFrame=saved.part.CFrame end end
            end)) end
        end
        context.maid:Give(restoreMute)
        local function intercept(payload)
            if type(payload)~='table' then return false end
            local move=payload.Move
            if move~='Spike' and move~='ServeSpike' then return false end
            if move=='Spike' then
                local sharp=context.autoSharpAim
                if type(sharp)=='function'then
                    local ok,applied=pcall(sharp,payload)
                    if ok and applied then return false end
                end
                if state.redirect and(type(context.autoCornerAim)~='function'or type(sharp)=='function')then
                    local camera=workspace.CurrentCamera
                    if camera then local look=camera.CFrame.LookVector;payload.LookVector=look;payload.Direction=look;if payload.MoveDirection then payload.MoveDirection=look end end
                end
                if state.sanju then
                    local tilt,look=payload.TiltDirection,payload.LookVector
                    if runtime.typeof(tilt)=='Vector3' and runtime.typeof(look)=='Vector3' and (math.abs(tilt.X)>.01 or math.abs(tilt.Z)>.01) then
                        local direction=runtime.Vector3.new(look.X+tilt.X*.3,look.Y,look.Z+tilt.Z*.3)
                        if direction.Magnitude>0 then payload.LookVector=direction.Unit end
                        payload.TiltDirection=runtime.Vector3.new(tilt.X*1.35,tilt.Y,tilt.Z*1.35)
                    end
                end
            end
            if target and runtime.os.clock()<targetUntil then
                payload.LookVector=target;payload.Direction=target
                local tilt=payload.TiltDirection;local flat=runtime.Vector3.new(target.X,0,target.Z)
                if runtime.typeof(tilt)=='Vector3' and flat.Magnitude>.01 then
                    local length=runtime.Vector3.new(tilt.X,0,tilt.Z).Magnitude
                    if length>.05 then local value=flat.Unit*length;payload.TiltDirection=runtime.Vector3.new(value.X,tilt.Y,value.Z) end
                end
            end
            -- Corner is an explicit direction mode and must win regardless of hook registration order.
            if type(context.autoCornerAim)=='function' then context.autoCornerAim(payload) end
            return false
        end
        local function updateHook()
            if state.redirect or state.silent or state.sanju then
                if not removeHook then
                    local remote=context.knit.remote('BallService','RF','Interact')
                    if not remote then ui.notify('Spike Settings: Interact remote not found',nil,'spikesettings');return end
                    removeHook=context.hooks.add(remote,'InvokeServer',intercept)
                    if not removeHook then ui.notify('Spike Settings: hooks are not available on this executor',nil,'spikesettings') end
                end
            elseif removeHook then removeHook();removeHook=nil;target=nil end
        end
        local function silentSpike()
            if not state.silent or busy then return end
            local fire=context.env.firesignal or runtime.firesignal
            local remote=context.knit.remote('BallService','RE','DoMove')
            if not fire or not remote then ui.notify('Silent Spike: needs firesignal and the DoMove remote',nil,'spikesettings');return end
            local character=player.Character;local root=character and character:FindFirstChild('HumanoidRootPart')
            if not root then return end
            local camera=workspace.CurrentCamera;local direction=aim(root) or camera and camera.CFrame.LookVector
            if not direction then return end
            busy=true;updateHook();target=direction;targetUntil=runtime.os.clock()+.8
            beginMute(character)
            local ok=pcall(fire,remote.OnClientEvent,'Spike',false,false,direction)
            if not ok then restoreMute();return end
            runtime.task.delay(.3,restoreMute)
        end
        local function showFloat(visible)
            if visible and not float then
                float=context.floatbtn.new({name='SilentSpike',text='Spike',color=runtime.Color3.fromRGB(255,165,0),pos=runtime.UDim2.new(.5,-25,.85,-25),onClick=silentSpike})
            elseif float then float:SetVisible(visible) end
        end
        context.maid:Give(function()
            state.redirect=false;state.silent=false;state.sanju=false;state.maxcharge=false
            if removeHook then removeHook() end
            target=nil
        end)
        local group=ui.group('Main','Spike Settings','Left');context.spikeGroup=group
        group:AddToggle('redirectspike',{text='Redirect Spike',tip='Redirect spike to camera direction',callback=function(value) state.redirect=value;updateHook() end})
        group:AddToggle('newspike',{text='Silent Spike',tip='Spike with no animation or sound',callback=function(value) state.silent=value;showFloat(value);updateHook() end})
        group:AddKeybind('newspikebind',{text='Silent Spike bind',default='R',callback=silentSpike})
        group:AddToggle('sanju',{text='Sanju Tilt',tip='Sanju tilt effect',callback=function(value) state.sanju=value;updateHook() end})
        -- Keep the saved ID so V41 profiles continue to restore the renamed toggle.
        group:AddToggle('maxcharge',{text='TSH Bar Lock',tip='Original ground charging, reduced loss and gradual air charging; HUD animates with normal game rules and can differ from real charge',callback=function(value)
            local own=ui.toggles.maxcharge;if own and own.Value~=value then return end
            if value then
                tshMinimum.SetEnabled(false)
                local minimum=ui.toggles.maxchargeminimum;if minimum and minimum.Value then minimum:SetValue(false)end
                tshBarLegit.SetEnabled(false)
                local other=ui.toggles.maxchargelegit;if other and other.Value then other:SetValue(false) end
            end
            state.maxcharge=value;tshBarLock.SetEnabled(value);tshBarVisual.SetEnabled(value)
        end})
        group:AddToggle('maxchargelegit',{text='TSH Bar Lock Legit',tip='Smooth native charge, small direction loss and gradual air gain above 75%; native serving. Separate mode.',callback=function(value)
            local own=ui.toggles.maxchargelegit;if own and own.Value~=value then return end
            if value then
                tshMinimum.SetEnabled(false)
                local minimum=ui.toggles.maxchargeminimum;if minimum and minimum.Value then minimum:SetValue(false)end
                tshBarVisual.SetEnabled(false)
                tshBarLock.SetEnabled(false)
                local other=ui.toggles.maxcharge;if other and other.Value then other:SetValue(false) end
            end
            tshBarLegit.SetEnabled(value)
        end})
        group:AddToggle('maxchargeminimum',{text='TSH Barlock Minimum',tip='Native charge and loss; use 100% only while the original charge meets your threshold',default=false,callback=function(value)
            local own=ui.toggles.maxchargeminimum;if own and own.Value~=value then return end
            if value then
                tshBarLock.SetEnabled(false);tshBarVisual.SetEnabled(false);tshBarLegit.SetEnabled(false)
                for _,id in {'maxcharge','maxchargelegit'}do local other=ui.toggles[id];if other and other.Value then other:SetValue(false)end end
            end
            tshMinimum.SetEnabled(value)
        end})
        group:AddSlider('maxchargeminpercent',{text='Minimum charge (%)',tip='Native TSH percentage required for 100%; native behavior returns below it',default=95,min=0,max=100,step=1,
            callback=function(value)tshMinimum.SetPercent(value)end})
    end
end
