-- Initializer 646; helpers 1466-1481 and 5809-5816.
local createDesyncGuard=require('./desync_rotation_guard')
local createAkariDash=require('./akari_dash')
return function(runtime)
    local vector=runtime.Vector3.new
    return function(context)
        local ui,player=context.ui,context.LP
        local storage,workspace=context.S.ReplicatedStorage,context.S.Workspace
        local input=runtime.game:GetService('UserInputService')
        local run=runtime.game:GetService('RunService');local tween=runtime.game:GetService('TweenService')
        local first=runtime.game:GetService('ReplicatedFirst')
        ui.registerNotify('movement','Movement')
        local desyncGuard=createDesyncGuard(runtime)(context)
        local akariDash=createAkariDash(runtime)(context)
        local desyncGeneration=0
        local assets={};local desyncConnection
        local diveState={charge=1,aim=false};local diveController,originalDive,installedDive,metadata
        local lead={on=false};local lastLead=0;local leadConnection,leadController,leadFloat
        local dashState={on=false};local lastDash=0;local dashFloat
        local function asset(name)
            local found=assets[name]
            if found and found.Parent then return found end
            local folder=storage:FindFirstChild('Assets');local effects=folder and folder:FindFirstChild('Effects')
            found=effects and effects:FindFirstChild(name);assets[name]=found;return found
        end
        local function setDesync(value)
            if value and not desyncConnection then
                desyncGeneration+=1;local generation=desyncGeneration
                desyncConnection=input.JumpRequest:Connect(function()
                    local character=player.Character
                    runtime.task.wait(.03)
                    if not desyncConnection or desyncGeneration~=generation or context.unloaded or player.Character~=character then return end
                    local remote=context.knit.remote('BallService','RE','DoMove');local fire=context.env.firesignal or runtime.firesignal
                    if remote and fire then
                        desyncGuard.Mark()
                        pcall(fire,remote.OnClientEvent,'Spike',false,false)
                    end
                end)
            elseif not value and desyncConnection then
                desyncGeneration+=1;desyncConnection:Disconnect();desyncConnection=nil;desyncGuard.Finish()
            end
        end
        local function nearest(position)
            local selected,distance=nil,math.huge
            for _,ball in ipairs(workspace:GetChildren()) do
                if ball:IsA('Model') and ball.Name:match('^CLIENT_BALL_%d+$') then
                    local part=ball.PrimaryPart or ball:FindFirstChildWhichIsA('BasePart',true)
                    if part then local current=(part.Position-position).Magnitude;if current<distance then distance=current;selected=part end end
                end
            end
            return selected
        end
        local function getMetadata()
            if metadata then return metadata end
            local ok,module=pcall(function() return runtime.require(storage.Content.Style.Kimiro.Special) end)
            if ok and type(module)=='table' and type(module.Metadata)=='table' then metadata=module.Metadata end
            return metadata
        end
        local function diveEffect(strong)
            local character=player.Character
            if not character or not character.PrimaryPart then return end
            local module=asset('SuperDive')
            if module then pcall(function() runtime.task.spawn(runtime.require(module),character,{IsStrong=strong}) end) end
        end
        local function dive(self,options,...)
            local charge=math.clamp(diveState.charge,0,1);local info=getMetadata();local aim
            if diveState.aim then
                local character=player.Character;local root=character and character:FindFirstChild('HumanoidRootPart')
                local part=root and nearest(root.Position)
                if part then local delta=vector(part.Position.X-root.Position.X,0,part.Position.Z-root.Position.Z);if delta.Magnitude>.01 then aim=delta.Unit end end
            end
            if info then
                options=type(options)=='table' and options or {}
                options.MaxForce=info.MaxForce;options.TimeScale=info.TimeScale;options.StretchSpeedFactor=info.StretchSpeedFactor
                options.EasingStyle=info.EasingStyle;options.Debounce=info.Debounce
                if runtime.typeof(info.Power)=='NumberRange' then
                    local power=info.Power.Min+(info.Power.Max-info.Power.Min)*charge
                    if aim then options.Target=aim*power
                    elseif not options.Target then
                        local character=player.Character;local humanoid=character and character:FindFirstChildOfClass('Humanoid')
                        local move=humanoid and humanoid.MoveDirection or vector(0,0,0)
                        if move.Magnitude<.5 and character then move=character:GetPivot().LookVector end
                        local flat=vector(move.X,0,move.Z);if flat.Magnitude>.01 then options.Target=flat.Unit*power end
                    end
                end
            elseif aim and type(options)=='table' and runtime.typeof(options.Target)=='Vector3' then options.Target=aim*options.Target.Magnitude end
            local result=originalDive(self,options,...)
            if result~=nil then diveEffect(charge>=.5) end
            return result
        end
        local function setDive(value)
            if value and not installedDive then
                local controller=context.knit.controller('GameController')
                if type(controller)~='table' or type(controller.Dive)~='function' then ui.notify('Kisuki Dive: GameController.Dive not found',nil,'movement');return end
                diveController=controller;originalDive=controller.Dive;installedDive=dive;controller.Dive=dive
            elseif not value and installedDive then
                if diveController.Dive==installedDive then diveController.Dive=originalDive end
                diveController=nil;originalDive=nil;installedDive=nil
            end
        end
        local function stopLead()
            if leadConnection then leadConnection:Disconnect();leadConnection=nil end
            if leadController then pcall(function() leadController.IsBusy:set(false) end);leadController=nil end
        end
        local function leadFeet()
            if not lead.on then return end
            local character=player.Character;local root=character and character.PrimaryPart
            local humanoid=character and character:FindFirstChildOfClass('Humanoid')
            if not root or not humanoid or humanoid.Health<=0 or leadConnection then return end
            if humanoid.FloorMaterial~=runtime.Enum.Material.Air then return end
            local now=runtime.os.clock();if now-lastLead<1.5 then return end;lastLead=now
            local info={Acceleration=-10000,TerminalVelocity=-300,Duration=2};local controller
            pcall(function()
                local module=runtime.require(storage.Content.Ability.LeadFeet)
                if type(module)=='table' and type(module.Metadata)=='table' then info=module.Metadata end
                controller=context.knit.controller('GameController')
                if controller then controller.IsBusy:set(false) end
                runtime.require(storage.Content.Effect):Play('LeadFeetFX')({Player=player})
                runtime.require(first.Controllers.GameController.Actions.Move.Jump).stop()
                if controller then controller.IsBusy:set(true) end
            end)
            leadController=controller
            local expires=runtime.os.clock()+(info.Duration or 2)
            local acceleration,terminal=info.Acceleration or -10000,info.TerminalVelocity or -300
            leadConnection=run.Heartbeat:Connect(function(dt)
                if not root.Parent or humanoid.FloorMaterial~=runtime.Enum.Material.Air or runtime.os.clock()>=expires then stopLead();return end
                local velocity=root.AssemblyLinearVelocity
                root.AssemblyLinearVelocity=vector(velocity.X,math.max(velocity.Y+acceleration*dt,terminal),velocity.Z)
            end)
        end
        local function dash()
            if not dashState.on then return end
            local now=runtime.os.clock();if now-lastDash<.1 then return end;lastDash=now
            local character=player.Character;local root=character and character:FindFirstChild('HumanoidRootPart')
            if not root then return end
            local distance,direction=10,nil;local part=nearest(root.Position)
            if part then
                local delta=vector(part.Position.X-root.Position.X,0,part.Position.Z-root.Position.Z)
                if delta.Magnitude>.01 then direction=delta.Unit;distance=math.clamp(delta.Magnitude-1,0,16) end
            end
            if not direction then
                local camera=workspace.CurrentCamera;local look=camera and camera.CFrame.LookVector or root.CFrame.LookVector
                local flat=vector(look.X,0,look.Z);if flat.Magnitude<.01 then return end;direction=flat.Unit
            end
            pcall(function() runtime.require(storage.Content.Effect):Play('KuraiDashFX')({Player=player,Direction=direction}) end)
            tween:Create(root,runtime.TweenInfo.new(.2,runtime.Enum.EasingStyle.Linear),{
                CFrame=runtime.CFrame.new(root.Position+direction*distance)*runtime.CFrame.Angles(0,math.rad(root.Orientation.Y),0)
            }):Play()
        end
        local function float(button,config,value)
            if value and not button then button=context.floatbtn.new(config)
            elseif button then button:SetVisible(value) end
            return button
        end
        context.maid:Give(function() setDesync(false);setDive(false);stopLead() end)
        local group=ui.group('Main','Movement','Right')
        group:AddToggle('desync',{text='Desync',tip='Desync movement',callback=setDesync})
        group:AddToggle('kisukidive',{text='Kisuki Dive',tip='Kisuki super dive',callback=setDive})
        group:AddSlider('kisukicharge',{text='Dive Charge',tip="Lerps Kimiro's real 19.5-45 power range, past 0.5 the FX go strong",default=1,min=0,max=1,rounding=2,callback=function(value) diveState.charge=value end})
        group:AddToggle('kisukiaim',{text='Auto Aim Dive',tip='Aims the Kisuki dive at the nearest ball (needs Kisuki Dive on)',callback=function(value) diveState.aim=value end})
        group:AddToggle('akaridash',{text='Akari Dash (Legacy)',tip='Legacy custom dash movement',callback=function(value)
            local own=ui.toggles.akaridash;if own and own.Value~=value then return end
            if value then local other=ui.toggles.akarinativedash;if other and other.Value then other:SetValue(false)end end
            dashState.on=value;dashFloat=float(dashFloat,{name='AkariDash',text='Dash',color=runtime.Color3.fromRGB(255,200,0),pos=runtime.UDim2.new(.15,-25,.8,-25),onClick=dash},value)
        end})
        group:AddKeybind('akaridashbind',{text='Akari Dash key',default='F',callback=dash})
        group:AddToggle('akarinativedash',{text='Akari Dash Aim',tip='Show a small draggable AIM button to switch automatic dash aiming ON/OFF; use the normal game ability button to dash',default=false,callback=function(value)
            local own=ui.toggles.akarinativedash;if own and own.Value~=value then return end
            if value then
                local other=ui.toggles.akaridash;if other and other.Value then other:SetValue(false)end
            end
            if not akariDash.SetEnabled(value) and own then own:SetValue(false)end
        end})
        group:AddToggle('leadfeet',{text='Lead Feet',tip="Slams you down at the ability's own -10000 acceleration",callback=function(value)
            lead.on=value;if not value then stopLead() end
            leadFloat=float(leadFloat,{name='LeadFeet',text='LF',color=runtime.Color3.fromRGB(0,255,200),pos=runtime.UDim2.new(.25,-25,.8,-25),onClick=leadFeet},value)
        end})
        group:AddKeybind('leadfeetbind',{text='Lead Feet key',default='G',callback=leadFeet})
    end
end
