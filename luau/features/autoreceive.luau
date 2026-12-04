-- Initializer 608; helpers 1306-1317 and 5686.
return function(runtime)
    return function(context)
        local services,ui,player=context.S,context.ui,context.LP
        local workspace,run=services.Workspace,services.RunService
        ui.registerNotify('autoreceive','Auto Receive')
        local state={enabled=false,radius=20,leadTime=.3,nearRadius=7,rearmDelta=30,cooldown=.35,lastFire=0}
        local balls={};local maid=context.Maid.new()
        local function part(ball) return ball.PrimaryPart or ball:FindFirstChildWhichIsA('BasePart',true) end
        local function track(ball)
            if balls[ball] or not ball:IsA('Model') or not ball.Name:match('^CLIENT_BALL_%d+$') then return end
            balls[ball]={part=nil,pos=nil,t=0,vel=runtime.Vector3.zero,handled=false}
        end
        local function reset() for _,entry in pairs(balls) do entry.handled=false end end
        local function grounded(character)
            local hum=character and character:FindFirstChildOfClass('Humanoid')
            if not hum then return false end
            local current=hum:GetState()
            if current==runtime.Enum.HumanoidStateType.Jumping or current==runtime.Enum.HumanoidStateType.Freefall or hum.Jump then return false end
            return hum.FloorMaterial~=runtime.Enum.Material.Air
        end
        local function receive()
            local move=context.knit.remote('BallService','RE','DoMove')
            local emotes=context.knit.remote('AnimationService','RE','StopAllEmotes')
            local fire=context.env.firesignal
            if not fire then return false end
            if move then fire(move.OnClientEvent,'Set',false,false) end
            if emotes then fire(emotes.OnClientEvent) end
            return true
        end
        local function step()
            if not state.enabled or next(balls)==nil then return end
            local character=player.Character
            local root=character and character:FindFirstChild('HumanoidRootPart')
            if not root then return end
            if not grounded(character) then reset();return end
            local now=runtime.os.clock();local position=root.Position;local ready
            for ball,entry in pairs(balls) do
                local current=entry.part
                if not current or not current.Parent then current=part(ball);entry.part=current;entry.pos=nil end
                if current then
                    local pos=current.Position;local difference=position-pos;local distance=difference.Magnitude;local velocity=entry.vel
                    if entry.pos then
                        local dt=now-entry.t
                        if dt>.0005 then
                            velocity=(pos-entry.pos)/dt
                            if (velocity-entry.vel).Magnitude>state.rearmDelta then entry.handled=false end
                        end
                    end
                    entry.pos=pos;entry.t=now;entry.vel=velocity
                    local closing=distance>.01 and velocity:Dot(difference/distance) or 0
                    if distance>state.radius then entry.handled=false
                    else
                        if closing < -2 then entry.handled=false end
                        if not entry.handled and (distance<=state.nearRadius or closing>1 and distance/closing<=state.leadTime) then
                            ready=ready or {};ready[#ready+1]=entry
                        end
                    end
                end
            end
            if not ready or now-state.lastFire<state.cooldown then return end
            if receive() then
                state.lastFire=runtime.os.clock()
                for _,entry in ipairs(ready) do entry.handled=true end
            end
        end
        local function stop() state.enabled=false;maid:Clean();table.clear(balls) end
        local function start()
            if state.enabled then return end
            state.enabled=true;state.lastFire=0
            for _,child in ipairs(workspace:GetChildren()) do track(child) end
            maid:Give(workspace.ChildAdded:Connect(track))
            maid:Give(workspace.ChildRemoved:Connect(function(ball) balls[ball]=nil end))
            maid:Give(player.CharacterAdded:Connect(reset))
            maid:Give(run.Heartbeat:Connect(step))
            if not context.env.firesignal then ui.notify('Your executor has no firesignal, so Auto Receive cannot fire.',5,'autoreceive') end
        end
        context.maid:Give(stop)
        local group=ui.group('Main','Auto Receive','Left')
        local toggle=group:AddToggle('autoreceive',{text='Auto Receive',tip='Receive the ball automatically when you are grounded and it is about to reach you',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddSlider('autoreceiverange',{text='Receive Range',tip='Only balls inside this distance (studs) are considered',default=20,min=3,max=50,step=1,callback=function(value) state.radius=value end})
        group:AddSlider('autoreceiveleadtime',{text='Receive Lead Time',tip='Seconds before arrival to receive. Raise if slow balls are late, lower if you receive too early',default=.3,min=.1,max=.8,step=.01,suffix='s',callback=function(value) state.leadTime=value end})
        group:AddKeybind('autoreceivekey',{text='Toggle key',tip='Press to switch Auto Receive on or off',default='X',callback=function()
            toggle:SetValue(not toggle.Value);ui.notify('Auto Receive '..(toggle.Value and 'ON' or 'OFF'),2,'autoreceive')
        end})
    end
end
