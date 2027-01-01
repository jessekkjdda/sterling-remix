-- V90: both modes share target placement; Back retains its existing trajectory and native tilt.
local createTrajectory=require('./corner_trajectory')
local createSharp=require('./sharp_cut')
local createMarkers=require('./sharp_markers')
local createPose=require('./sharp_pose')
local createBody=require('./corner_body_align')
return function(runtime)
    local vector=runtime.Vector3.new
    local trajectory=createTrajectory(runtime)
    local sharp=createSharp(runtime)
    local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
    local function valid(v) return runtime.typeof(v)=='Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z) end
    local function dot(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
    return function(context)
        local player,ui=context.LP,context.ui
        local world,storage=context.S.Workspace,context.S.ReplicatedStorage
        local enabled,removeHook,render=false,nil,nil
        local mode,depth,margin,cone,partialAssist,showTargets='Sharp cut',10,2,25,60,false
        local markers=createMarkers(runtime)(context)
        local pose=createPose(runtime)(context)
        local body=createBody(runtime)(context)
        local alignOnJump=true
        local prepared,prepare,sharpPlan
        local startBody
        local cache=setmetatable({},{__mode='k'})
        local stats={enabled=false,mode=mode,attempts=0,aimed=0,skipped=0,errors=0,last='Sharp Cut ready'}
        context.autoCornerStats=stats
        local status,lastStatus
        local sharpFirst
        local frameElapsed=0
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
        local function targetPoints(data,locked)
            local sign=data.index==1 and 1 or data.index==2 and -1 or data.root.Position.Z<data.netZ and 1 or -1
            return sharp.targets({center=data.center,half=data.half,floor=data.floor,radius=data.radius,netZ=data.netZ,net=data.net,sign=sign,
                depth=locked and locked.depth or depth,margin=locked and locked.margin or margin}),sign
        end
        local function backTarget(origin,look,targets)
            if not targets then return end
            local left=vector(targets[1].position.X-origin.X,0,targets[1].position.Z-origin.Z)
            local right=vector(targets[2].position.X-origin.X,0,targets[2].position.Z-origin.Z)
            if left.Magnitude<.001 or right.Magnitude<.001 then return end
            local side
            if math.abs(look.X)>.0001 then side=look.X>0 and 1 or -1
            else side=dot(left.Unit,look)>dot(right.Unit,look)and -1 or 1 end
            return targets[side>0 and 2 or 1]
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
            if not root or not center then snapshot=nil;prepared=nil;stats.last='Court or character unavailable';markers.Hide();return end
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
            local data={root=root,center=center,half=half,floor=floor,radius=radius,gravity=gravity,step=step,balls=balls,clock=runtime.os.clock(),
                net=net and {x=net.Position.X,z=net.Position.Z,halfWidth=net.Size.X*.5+radius,halfDepth=net.Size.Z*.5+radius,top=net.Position.Y+net.Size.Y*.5+radius+.01} or nil,
                netZ=net and net.Position.Z or center.Z,index=player.Team and player.Team:GetAttribute('Index'),serving=serving,
                style=tostring(player:GetAttribute('Game_Style')or player:GetAttribute('Gameplay_Style')or ''),spikePower=player:GetAttribute('Multiplier_SpikePower'),serverTime=serverTime,
                lastHit=storage:GetAttribute('LastHitTimestamp'),lastHitter=storage:GetAttribute('LastHitter'),lastType=storage:GetAttribute('LastHitType')}
            snapshot=data;calibrate(data)
            pose.Step()
            if prepare then prepare()end
            stats.nativeTiltReady=pose.Ready();stats.nativeInputFrames=pose.applied;stats.nativeInputErrors=pose.errors;stats.nativeTiltActive=pose.Active()
            stats.alignOnJump=alignOnJump;stats.bodyAligned=body.applied;stats.bodyErrors=body.errors;stats.bodyStatus=body.reason
            if showTargets then
                local selection=alignOnJump and body.Selection()
                local target=selection and selection.target
                local targets,sign=targetPoints(data,target)
                local camera=world.CurrentCamera;local selected
                if camera then
                    if mode=='Sharp cut'then selected=sharp.select(camera.CFrame.Position,camera.CFrame.LookVector,targets,sign,cone,target and target.lane)
                    elseif not alignOnJump or camera.CFrame.LookVector.Z*sign>.025 then
                        if target then selected=target else selected=backTarget(root.Position,camera.CFrame.LookVector,targets)end
                    end
                end
                local sent=mode=='Sharp cut'and selected and stats.sentLane==selected.lane and stats.lastShotClock and runtime.os.clock()-stats.lastShotClock<1.5
                pcall(markers.Show,targets,selected and selected.lane,sent,mode=='Sharp cut'and 'Sharp'or 'Back')
            else markers.Hide()end
        end
        local function sample(delta)
            if mode=='Sharp cut'and finite(delta)and delta>0 then
                frameElapsed+=delta
                if frameElapsed<1/30 then return end
                frameElapsed=0
            end
            local ok,message=pcall(collect,delta)
            if not ok then snapshot=nil;prepared=nil;stats.last='Sharp data unavailable';stats.lastError=tostring(message);pcall(markers.Hide)end
            local message=stats.last
            if mode=='Sharp cut'and stats.lastShotClock and stats.preview and stats.preview~=message then message..='\n'..stats.preview end
            if status and message~=lastStatus then
                local shown=pcall(status.Set,status,message)
                if shown then lastStatus=message end
            end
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
            local selection=alignOnJump and body.Selection()
            if alignOnJump then
                if not selection or selection.root~=data.root or selection.target.mode~=mode or look.Z*sign<=.025 then return nil end
            end
            local targets=targetPoints(data,selection and selection.target)
            local selected=backTarget(origin,look,targets)
            if not selected then return nil end
            local target=selection and selection.target.position or selected.position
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
        sharpPlan=function(payload,preview)
            local data=snapshot
            if not data or data.serving or not data.root.Parent or runtime.os.clock()-data.clock>.2 then return nil,'Court snapshot unavailable'end
            if not preview and(payload.BallId==nil or payload.Key==nil)then return nil,'Waiting for a native Spike contact'end
            if not pose.Ready()or not preview and not pose.Active()then return nil,pose.reason end
            local camera=world.CurrentCamera
            if not camera then return nil,'Camera unavailable'end
            local selection=alignOnJump and body.Selection()
            if alignOnJump and(not selection or selection.root~=data.root or selection.target.mode~=mode)then return nil,body.reason end
            local locked=selection and selection.target
            local ball,distance=nil,math.huge
            for _,candidate in ipairs(data.balls)do
                if candidate.part.Parent and(preview and payload.BallId==nil or tostring(candidate.id)==tostring(payload.BallId))then
                    local d=(candidate.part.Position-data.root.Position).Magnitude
                    if d<distance then ball=candidate;distance=d end
                end
            end
            if not ball then return nil,'Contact ball unavailable'end
            local native=ball.native
            if native and(native.Target or valid(native.Acceleration)and native.Acceleration.Magnitude>.001
                or valid(native.Jerk)and native.Jerk.Magnitude>.001)then return nil,'Native special trajectory'end
            local pivot=data.root.CFrame*(data.root.PivotOffset or runtime.CFrame.identity)
            if not valid(pivot.UpVector)or pivot.UpVector.Y<.95 then return nil,'Unsupported character orientation'end
            local origin=ball.part.Position
            if not valid(origin)then return nil,'Contact position unavailable'end
            local relative=origin-pivot.Position
            local contact=vector(dot(relative,pivot.RightVector),dot(relative,pivot.UpVector),-dot(relative,pivot.LookVector))
            local sign=data.index==1 and 1 or data.index==2 and -1 or pivot.Position.Z<data.netZ and 1 or -1
            if payload.ClientCanRunSpecial==false and finite(payload.SpecialCharge)and payload.SpecialCharge>.03 then return nil,'TSH special not active'end
            return sharp.solve({origin=origin,contact=contact,center=data.center,half=data.half,floor=data.floor,radius=data.radius,
                netZ=data.netZ,net=data.net,sign=sign,depth=locked and locked.depth or depth,margin=locked and locked.margin or margin,cone=cone,partialAssist=partialAssist,
                lockedLane=locked and locked.lane,maxError=alignOnJump and .25 or .6,
                cameraPosition=camera.CFrame.Position,cameraLook=camera.CFrame.LookVector,bodyLook=pivot.LookVector,
                tilt=payload.TiltDirection,style=data.style,spikePower=data.spikePower,gravity=data.gravity,step=data.step,
                normalCharge=payload.Charge,charge=payload.SpecialCharge,fixedTilt=not preview})
        end
        prepare=function()
            prepared=nil
            if not enabled or mode~='Sharp cut'then return end
            local preview,reason=pose.Preview()
            local result
            if preview then result,reason=sharpPlan(preview,true)end
            if result then
                result.root=snapshot.root;result.expires=runtime.os.clock()+.12;prepared=result
            end
            if result then stats.preview=string.format('Ready %s | %s | partial %.1f deg',result.lane,result.tiltName,result.partialDelta)
            else stats.preview=reason or 'Jump and aim at a sharp target'end
            if not stats.lastShotClock then stats.last=stats.preview end
        end
        local function startPose()
            pose.Start(function()
                if prepared and snapshot and prepared.root==snapshot.root and runtime.os.clock()<=prepared.expires
                    and(not alignOnJump or body.Selection())then
                    local look=prepared.root.CFrame.LookVector
                    if dot(look,prepared.modelBodyLook)>.9999 then return prepared.tilt end
                end
            end)
        end
        startBody=function()
            body.Stop()
            if not enabled or not alignOnJump then return end
            body.Start(function()
                collect(0)
                local data=snapshot;local camera=world.CurrentCamera
                if not data or data.serving or not data.root.Parent or runtime.os.clock()-data.clock>.2 or not camera then return end
                local sign=data.index==1 and 1 or data.index==2 and -1 or data.root.Position.Z<data.netZ and 1 or -1
                local target
                if mode=='Sharp cut'then
                    if not sharp.supports(data.style)then return end
                    local targets=sharp.targets({center=data.center,half=data.half,floor=data.floor,radius=data.radius,netZ=data.netZ,net=data.net,sign=sign,depth=depth,margin=margin})
                    target=sharp.select(camera.CFrame.Position,camera.CFrame.LookVector,targets,sign,cone)
                else
                    local look=camera.CFrame.LookVector
                    if not valid(look)or look.Z*sign<=.025 then return end
                    local targets=targetPoints(data)
                    target=targets and targets[look.X>=0 and 2 or 1]
                end
                if not target then return end
                return {position=target.position,lane=target.lane,mode=mode,depth=depth,margin=margin}
            end,function()
                prepared=nil;table.clear(cache);pose.Rebase()
                collect(0)
            end)
        end
        local function signature(payload)
            local data=snapshot;local camera=world.CurrentCamera;local origin
            if data then for _,candidate in ipairs(data.balls)do
                if tostring(candidate.id)==tostring(payload.BallId)then origin=candidate.part.Parent and candidate.part.Position;break end
            end end
            return {snapshot=data,root=data and data.root.CFrame,camera=camera and camera.CFrame,origin=origin,tilt=payload.TiltDirection,
                charge=payload.Charge,special=payload.SpecialCharge,canSpecial=payload.ClientCanRunSpecial,selection=body.Selection()}
        end
        local function sameSignature(a,b)
            if not a then return false end
            for key,value in pairs(b)do if a[key]~=value then return false end end
            for key,value in pairs(a)do if b[key]~=value then return false end end
            return true
        end
        local function intercept(payload)
            if not enabled or type(payload)~='table' or payload.Move~='Spike' then return false end
            if mode~='Sharp cut'then pcall(apply,payload);return false end
            local originalLook,originalDirection,originalTilt=payload.LookVector,payload.Direction,payload.TiltDirection
            local applied=false
            local ok=pcall(function()
                local entry=cache[payload]
                local now=runtime.os.clock()
                local current=signature(payload)
                if not entry or now-entry.clock>.05 or entry.key~=payload.Key or entry.ball~=payload.BallId or not sameSignature(entry.signature,current)then
                    stats.attempts+=1
                    local result,reason=sharpPlan(payload)
                    entry={result=result or false,clock=now,key=payload.Key,ball=payload.BallId,signature=current};cache[payload]=entry
                    if not result then stats.skipped+=1;stats.sentLane=nil;stats.lastShotClock=now;stats.last=reason or 'Native spike'end
                end
                if entry.result and snapshot and snapshot.root.Parent and not snapshot.serving then
                    local result=entry.result
                    payload.LookVector=result.direction;payload.Direction=result.direction;applied=true
                    if not entry.applied then
                        entry.applied=true;stats.aimed+=1;stats.lane=result.lane;stats.partialDelta=result.partialDelta;stats.tiltName=result.tiltName;stats.bodyTiltZ=result.tiltZ;stats.predictedError=result.error
                        stats.contactX=result.modelContact.X;stats.contactY=result.modelContact.Y;stats.contactZ=result.modelContact.Z
                        stats.bodyAimDegrees=result.bodyAimDegrees;stats.predictedX=result.position.X;stats.predictedZ=result.position.Z
                        stats.sentLane=result.lane;stats.lastShotClock=now
                        stats.last=string.format('Applied %s | native tilt retained',result.lane)
                    end
                end
            end)
            if not ok then
                pcall(function()payload.LookVector=originalLook;payload.Direction=originalDirection;payload.TiltDirection=originalTilt end)
                stats.errors+=1;stats.sentLane=nil;stats.lastShotClock=runtime.os.clock();stats.last='Native spike: sharp calculation unavailable'
            end
            return false,applied
        end
        sharpFirst=function(payload)intercept(payload);return enabled and mode=='Sharp cut'and type(payload)=='table'and payload.Move=='Spike'end
        local function setEnabled(value)
            value=value==true
            if value==enabled then return end
            if not value then
                enabled=false;prepared=nil;body.Stop();pose.Stop();snapshot=nil;pendingShot=nil;stats.enabled=false;table.clear(cache);markers.Hide()
                if render then render:Disconnect();render=nil end
                if removeHook then removeHook();removeHook=nil end
                if context.autoCornerAim==intercept then context.autoCornerAim=nil end
                if context.autoSharpAim==sharpFirst then context.autoSharpAim=nil end
                return
            end
            local remote=context.knit.remote('BallService','RF','Interact')
            if remote then removeHook=context.hooks.add(remote,'InvokeServer',intercept) end
            if not removeHook then
                ui.notify('Auto Corner: Interact hook is unavailable',nil,'spikesettings')
                local toggle=ui.toggles.autocorner;if toggle then toggle:SetValue(false,true) end
                return
            end
            enabled=true;stats.enabled=true;frameElapsed=0;if mode=='Sharp cut'then startPose()end;sample();startBody();render=world and context.S.RunService.RenderStepped:Connect(sample)
            context.autoCornerAim=intercept
            context.autoSharpAim=mode=='Sharp cut'and sharpFirst or nil
        end
        for _,name in {'Context_IsServing','Context_IsHitting'} do context.maid:Give(player:GetAttributeChangedSignal(name):Connect(function() if enabled then sample() end end)) end
        context.maid:Give(function() setEnabled(false) end)
        local group=context.spikeGroup or ui.group('Main','Auto Corner','Right')
        group:AddToggle('autocorner',{text='Auto Corner',tip='Sharp coordinates the grounded jump heading, native tilt and partial; camera stays free',callback=setEnabled})
        group:AddToggle('autocorneralign',{text='Align body on jump',tip='Choose a corner before jumping. Turns once before launch and holds the heading in flight; Redirection keeps priority.',default=true,callback=function(value)
            alignOnJump=value==true;prepared=nil;table.clear(cache);pose.Rebase();startBody();if enabled then sample()end
        end})
        local targetOption
        targetOption=group:AddDropdown('autocornerreach',{text='Corner target',values={'Sharp cut','Back corners'},default='Sharp cut',callback=function(value)
            -- Migrate old All/Nearest profiles without changing their saved option ID.
            if value~='Back corners'and value~='Sharp cut'then value='Back corners';if targetOption then targetOption:SetValue(value,true)end end
            mode=value;stats.mode=value;stats.last=value=='Sharp cut'and 'Sharp Cut ready'or 'Back corners active';table.clear(cache);pendingShot=nil;prepared=nil;frameElapsed=0
            if enabled and mode=='Sharp cut'then pose.Stop();startPose()else pose.Stop()end
            startBody()
            context.autoSharpAim=enabled and mode=='Sharp cut'and sharpFirst or nil
            if enabled then sample()end
        end})
        status=group:AddLabel('Sharp Cut ready',{id='autocornerstatus',compact=true})
        local function setting(name,value,lo,hi)
            if not finite(value)then return end
            value=math.clamp(value,lo,hi)
            if name=='depth'then depth=value elseif name=='margin'then margin=value elseif name=='cone'then cone=value else partialAssist=value end
            table.clear(cache);if enabled then sample()end
        end
        group:AddSlider('autocornersharpdepth',{text='Target depth',tip='Both modes: studs beyond the net; targets stay before the first attack line',default=10,min=3,max=12,step=.5,callback=function(value)setting('depth',value,3,12)end})
        group:AddSlider('autocornersharpmargin',{text='Line margin',tip='Both modes: inset from the sidelines; ball size is also respected',default=2,min=1,max=6,step=.5,callback=function(value)setting('margin',value,1,6)end})
        group:AddSlider('autocornersharpcone',{text='Aim cone',tip='Sharp mode: maximum horizontal camera correction toward a target, in degrees',default=25,min=5,max=35,step=1,callback=function(value)setting('cone',value,5,35)end})
        group:AddSlider('autocornerpartial',{text='Partial assist',tip='Sharp mode: maximum partial adjustment around automatic A/D/S+A/S+D tilt; keeps your camera free',default=60,min=0,max=90,step=1,callback=function(value)setting('partial',value,0,90)end})
        group:AddToggle('autocornersharptargets',{text='Show targets',tip='Shared target positions for Sharp and Back; two local, non-collidable guides',default=false,callback=function(value)showTargets=value==true;if enabled then sample()else markers.Hide()end end})
        group:AddKeybind('autocornerbind',{text='Auto Corner bind',default='C',callback=function()
            local toggle=ui.toggles.autocorner;if toggle then toggle:SetValue(not toggle.Value) end
        end})
    end
end
