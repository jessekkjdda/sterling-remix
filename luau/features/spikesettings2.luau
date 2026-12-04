local createFarmGui=require('./spikesettings2_ui')
-- Initializer 589; shared ball tracking, Fake Spike, Auto Counter and Auto Farm.
return function(runtime)
    local vector=runtime.Vector3.new
    return function(context)
        local ui,player,services=context.ui,context.LP,context.S
        local workspace,run=services.Workspace,services.RunService
        local input=runtime.game:GetService('UserInputService');local collection=runtime.game:GetService('CollectionService');local first=runtime.game:GetService('ReplicatedFirst')
        ui.registerNotify('spikesettings','Spike Settings')
        local balls={};local users=0;local ballMaid=context.Maid.new()
        local function track(ball) if ball:IsA('Model') and ball.Name:match('^CLIENT_BALL_%d+$') and not balls[ball] then balls[ball]={} end end
        local function acquire()
            users+=1;if users~=1 then return end
            for _,ball in ipairs(workspace:GetChildren()) do track(ball) end
            ballMaid:Give(workspace.ChildAdded:Connect(track));ballMaid:Give(workspace.ChildRemoved:Connect(function(ball) balls[ball]=nil end))
        end
        local function release() if users==0 then return end;users-=1;if users==0 then ballMaid:Clean();table.clear(balls) end end
        local function ballInfo(ball,entry)
            local part=entry.part
            if not part or not part.Parent then
                part=ball.PrimaryPart
                if not part then for _,child in ipairs(ball:GetChildren()) do if child:IsA('BasePart') and child.Name~='HITBOX.BALL' then part=child;break end end end
                entry.part=part;entry.id=nil
            end
            if part and not entry.id then entry.id=ball:GetAttribute('ServerId') or part:GetAttribute('ServerId') or ball:GetAttribute('Id') or part:GetAttribute('Id') or tonumber(ball.Name:sub(13)) end
            return entry.part,entry.id
        end
        local function nearest(position)
            local selected,id,distance=nil,nil,math.huge
            for ball,entry in pairs(balls) do if ball.Parent then
                local part,ballId=ballInfo(ball,entry)
                if part and ballId then local current=(part.Position-position).Magnitude;if current<distance then selected=part;id=ballId;distance=current end end
            end end
            return selected,id
        end
        local counter={on=false,move='Auto',netRange=9,lateral=14,reach=16,delay=.05,cooldown=.5,autoJump=true}
        local counterMaid=context.Maid.new();local executing,lastCounter,accumulator=false,0,0
        local net,nextNet=nil,0;local handlers,controller
        local function getNet()
            if net and net.Parent then return net end
            local now=runtime.os.clock();if now<nextNet then return nil end;nextNet=now+1
            local tagged=collection:GetTagged('Net')
            if tagged and tagged[1] then net=tagged[1];return net end
            local map=workspace:FindFirstChild('Map');local collide=map and map:FindFirstChild('BallCollideOnly');net=collide and collide:FindFirstChild('Net') or nil
            return net
        end
        local function loadCounter()
            if handlers and controller then return true end
            pcall(function() handlers=runtime.require(first.Controllers.GameController.Handlers);controller=context.knit.controller('GameController') end)
            return handlers~=nil and controller~=nil
        end
        local function executeCounter(move)
            if not loadCounter() then return end
            local states=handlers.States
            if states.IsBusy:get() or states.IsStunned:get() or states.IsServing:get() or not states.IsPlaying:get() or services.ReplicatedStorage:GetAttribute('ServedByTeam') then return end
            executing=true
            runtime.task.spawn(function()
                if counter.autoJump and not states.IsJumping:get() then pcall(function() controller:PerformJump() end) end
                if counter.delay>0 then runtime.task.wait(counter.delay) end
                pcall(function() controller:DoMove({ActionName=move,IsAerial=true,InputState=runtime.Enum.UserInputState.Begin,Metadata={}}) end)
                lastCounter=runtime.os.clock();executing=false
            end)
        end
        local function chooseMove(part,netZ,side) if counter.move~='Auto' then return counter.move end;return (part.Position.Z-netZ)*side>0 and 'Spike' or 'Block' end
        local function counterStep(dt)
            accumulator+=dt;if accumulator<.05 then return end;accumulator=0
            if executing or runtime.os.clock()-lastCounter<counter.cooldown then return end
            local character=player.Character;local root=character and character:FindFirstChild('HumanoidRootPart');if not root then return end
            local currentNet=getNet();if not currentNet then return end
            local netZ,top=currentNet.Position.Z,currentNet.Position.Y+currentNet.Size.Y*.5
            local team=player.Team;local index=team and team:GetAttribute('Index');local side=index==1 and -1 or index==2 and 1 or root.Position.Z>=netZ and 1 or -1
            local depth=(root.Position.Z-netZ)*side;if depth<0 or counter.netRange<depth then return end
            local part=nearest(root.Position);if not part then return end;local position=part.Position
            if position.Y<top-3 or math.abs(position.Z-netZ)>counter.netRange+6 or math.abs(position.X-root.Position.X)>counter.lateral then return end
            local roster=context.roster;local others=roster.others()
            for index=1,#others do local other=others[index]
                if team==nil or other.Team~=team then
                    local otherRoot=roster.parts(other)
                    if otherRoot and other.Character:GetAttribute('Jumping') then
                        local otherDepth=(otherRoot.Position.Z-netZ)*side
                        if otherDepth<0 and -otherDepth<=counter.netRange+4 and (position-otherRoot.Position).Magnitude<=counter.reach and math.abs(otherRoot.Position.X-root.Position.X)<=counter.lateral then
                            executeCounter(chooseMove(part,netZ,side));return
                        end
                    end
                end
            end
        end
        local function setCounter(value)
            if value and not counter.on then counter.on=true;accumulator=0;lastCounter=0;executing=false;acquire();counterMaid:Give(run.Heartbeat:Connect(counterStep))
            elseif not value and counter.on then counter.on=false;counterMaid:Clean();release() end
        end
        local fakeConnection,nextFake,animation=nil,0,nil
        local function fakeSpike()
            local now=runtime.os.clock();if now<nextFake then return end
            local character=player.Character;local humanoid=character and character:FindFirstChildOfClass('Humanoid');if not humanoid then return end
            if not animation then local ok,module=pcall(function() return runtime.require(first.Controllers.AnimationController) end);animation=ok and module or false end
            if not animation or not animation.PlayAnimation then return end
            nextFake=now+.3;humanoid.Jump=true;animation:PlayAnimation('SpikeJump')
            runtime.task.delay(.28,function() pcall(function() animation:PlayAnimation('Spike') end) end)
        end
        local function setFake(value) if value and not fakeConnection then fakeConnection=input.JumpRequest:Connect(fakeSpike) elseif not value and fakeConnection then fakeConnection:Disconnect();fakeConnection=nil end end
        local farm={running=false,tp=false,block=false,spike=false,jump=false,interval=.05,jumpState=false}
        local farmGui,tpConnection,remotes
        local function setTeleport(value)
            farm.tp=value
            if value and farm.running and not tpConnection then
                tpConnection=run.Heartbeat:Connect(function()
                    local character=player.Character;local root=character and character:FindFirstChild('HumanoidRootPart');if not root then return end
                    local part=nearest(root.Position);if part then pcall(function() root.CFrame=part.CFrame end) end
                end)
            elseif not value and tpConnection then tpConnection:Disconnect();tpConnection=nil end
        end
        local function serverTime() local ok,value=pcall(workspace.GetServerTimeNow,workspace);return ok and value or runtime.tick() end
        local function farmLoop()
            local blockTilt=vector(0,1,0)
            while farm.running do
                if not farm.block and not farm.spike and not farm.jump then runtime.task.wait(.25)
                else
                    local character=player.Character;local root=character and character:FindFirstChild('HumanoidRootPart');local part,id
                    if root and (farm.block or farm.spike) then part,id=nearest(root.Position) end
                    local camera=workspace.CurrentCamera;local look=camera and camera.CFrame.LookVector or root and root.CFrame.LookVector or vector(0,0,-1)
                    local move=root and root.CFrame.LookVector or vector(0,0,-1)
                    local now=serverTime();local remote=remotes
                    if farm.block and part and id and remote.CreateHitbox and remote.Interact then
                        local key='Block'..runtime.math.random(1000000,9999999)
                        pcall(function() remote.CreateHitbox:InvokeServer({BallId=id,Charge=1,Key=key,ClientTimestamp=now,Move='Block'}) end)
                        pcall(function() remote.Interact:InvokeServer({Charge=1,Move='Block',SpecialCharge=0,TiltDirection=blockTilt,BallId=id,MoveDirection=move,Key=key,From='Client',LookVector=look,Timestamp=now,ClientCanRunSpecial=false,CustomClient={}}) end)
                        if remote.UpdateTilt then pcall(function() remote.UpdateTilt:InvokeServer(blockTilt) end) end
                    end
                    if farm.spike and part and id and remote.Interact then
                        local tilt=vector(look.X,1,look.Z)
                        pcall(function() remote.Interact:InvokeServer({Charge=1,Move='Spike',SpecialCharge=0,TiltDirection=tilt,LookVector=look,MoveDirection=move,ClientCanRunSpecial=false,From='Client',Timestamp=now,BallId=id,CustomClient={}}) end)
                        if remote.UpdateTilt then pcall(function() remote.UpdateTilt:InvokeServer(tilt) end) end
                    end
                    if farm.jump and remote.Jump then farm.jumpState=not farm.jumpState;pcall(function() remote.Jump:InvokeServer(farm.jumpState) end) end
                    runtime.task.wait(math.max(farm.interval,.03))
                end
            end
        end
        local function mount(gui)
            if context.env.gethui then local ok=pcall(function() gui.Parent=context.env.gethui() end);if ok and gui.Parent then return end end
            local ok=pcall(function() gui.Parent=services.CoreGui end);if ok and gui.Parent then return end
            gui.Parent=player:WaitForChild('PlayerGui')
        end
        local function setFarm(value)
            if value and not farm.running then
                local knit=context.knit;remotes={CreateHitbox=knit.remote('BallService','RF','CreateHitbox'),Interact=knit.remote('BallService','RF','Interact'),Jump=knit.remote('BallService','RF','Jump'),UpdateTilt=knit.remote('BallService','RF','UpdateTilt')}
                farm.running=true;acquire();if not farmGui then farmGui=createFarmGui(runtime,context,farm,setTeleport,mount) end;runtime.task.spawn(farmLoop)
            elseif not value and farm.running then
                farm.running=false;setTeleport(false);farm.block=false;farm.spike=false;farm.jump=false;farm.jumpState=false
                if farmGui then farmGui:Destroy();farmGui=nil end;release()
            end
        end
        context.maid:Give(function() setFarm(false);setCounter(false);setFake(false);ballMaid:Clean();table.clear(balls) end)
        local group=context.spikeGroup or ui.group('Main','Spike Settings','Left')
        group:AddToggle('autofarm',{text='Auto Farm',tip='Spike/Block/Jump/TP farm loop with its own GUI',callback=setFarm})
        group:AddToggle('fakespike',{text='Fake Spike',tip='Auto fake spike when jumping',callback=setFake})
        group:AddToggle('autocounter',{text='Auto Counter',tip='Counters an enemy spike when both of you are at the net',callback=setCounter})
        group:AddDropdown('autocountermove',{text='Counter Move',tip='Auto: block while the ball is still on their half, spike once it crosses',values={'Auto','Block','Spike'},default='Auto',callback=function(value) counter.move=value end})
        group:AddSlider('autocounternetrange',{text='Counter Net Range',default=9,min=3,max=20,step=.1,rounding=1,callback=function(value) counter.netRange=value end})
        group:AddSlider('autocounterlateral',{text='Counter Width',default=14,min=4,max=30,step=.1,rounding=1,callback=function(value) counter.lateral=value end})
        group:AddSlider('autocounterdelay',{text='Counter Delay',default=.05,min=0,max=.5,step=.01,rounding=2,callback=function(value) counter.delay=value end})
        group:AddToggle('autocounterjump',{text='Counter Auto Jump',tip='Jump before the counter, the block hitbox dies the moment you land',default=true,callback=function(value) counter.autoJump=value end})
        group:AddKeybind('autocounterbind',{text='Auto Counter bind',default='N',callback=function() local toggle=ui.toggles.autocounter;if toggle then toggle:SetValue(not toggle.Value) end end})
    end
end
