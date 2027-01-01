return function(options)
    local f,ctx=require('./receive_fixture')()
    local r=f.runtime;local v=r.Vector3.new
    local sign=options and options.team==2 and -1 or 1
    ctx.LP.Team=sign==1 and f.blue or f.red
    ctx.LP:SetAttribute('Gameplay_Style',options and options.style or 'TimeskipShoyo4')
    ctx.LP:SetAttribute('Multiplier_SpikePower',1.3)
    ctx.S.UserInputService.TouchEnabled=options and options.mobile or false
    local lines=f.instance('CourtLines','Part',ctx.S.Workspace);lines.Position=v(0,0,0);lines.Size=v(40,0,80)
    local map=ctx.S.Workspace:FindFirstChild('Map');local court=f.instance('Court','Part',map)
    court.Position=v(0,-1,0);court.Size=v(44,2,84)
    f.physics._getCourtlines=function()return lines end
    f.net.Position=v(0,5,0);f.net.Size=v(40,10,.5)
    f.localRoot.CFrame=r.CFrame.lookAt(v(0,15,-20*sign),v(0,15,20*sign));f.localRoot.Position=f.localRoot.CFrame.Position
    f.localRoot.PivotOffset=r.CFrame.identity
    ctx.S.Workspace.CurrentCamera.CFrame=r.CFrame.lookAt(v(0,20,-30*sign),v(10,20,30*sign))
    local config=ctx.S.ReplicatedStorage:FindFirstChild('Configuration'):FindFirstChild('Game')
    config.moduleValue.Physics={Gravity=17,Radius=1.2835}
    local ball,part=f.ball(7,v(0,20,-20*sign));f.cornerBall=ball
    local ballModule=f.instance('Ball','ModuleScript',ctx.S.ReplicatedFirst.Controllers:FindFirstChild('BallController'))
    -- Install the native Ball class at the path used by the real feature.
    if not ballModule.Parent then
        local parent=f.instance('BallController','ModuleScript',ctx.S.ReplicatedFirst.Controllers)
        ballModule.Parent=parent
    end
    ball:SetAttribute('Id',7)
    f.nativeBall={Ball=ball,Velocity=v(0,0,0)};ballModule.moduleValue={All={[7]=f.nativeBall}}
    f.hooks={};ctx.hooks.add=function(_,_,callback)
        f.hooks[#f.hooks+1]=callback;local index=#f.hooks
        return function() f.hooks[index]=false end
    end
    f.remotes['BallService/RF/Interact']={}
    ctx.S.RunService.PreAnimation=f.signal('PreAnimation');ctx.S.RunService.PostSimulation=f.signal('PostSimulation')
    f.flags.jumping=true
    local move=ctx.S.ReplicatedFirst.Controllers.GameController.Actions.Move
    local jump=f.instance('Jump','ModuleScript',move)
    local physics=f.instance('Physics','ModuleScript',jump)
    f.handlers.States.Charge=function()return 1 end
    f.handlers.Values.JumpDefaultC0=r.CFrame.identity
    f.specialController.ChargeSpring=function()return .98 end
    local torso=f.instance('LowerTorso','Part',ctx.LP.Character)
    f.rigJoint=f.instance('Root',options and options.jointKind or 'Motor6D',torso)
    f.rigJoint.C0=r.CFrame.identity;f.rigJoint.Transform=r.CFrame.identity
    f.nativeC0=r.CFrame.identity
    f.joint={GetC0=function()return f.rigJoint:IsA('Motor6D') and f.rigJoint.C0 or f.nativeC0 end,
        SetC0=function(_,pose)if f.rigJoint:IsA('Motor6D')then f.rigJoint.C0=pose else f.nativeC0=pose end end,
        GetRestC0=function()return r.CFrame.identity end}
    f.nativeTilt.All[ctx.LP.Character]=f.joint
    local nativeFrame=f.frame
    function f.frame(delta)
        delta=delta or 1/60
        ctx.S.RunService.PreAnimation:Fire(delta)
        local animation=f.animationPose or r.CFrame.identity
        f.rigJoint.Transform=f.rigJoint:IsA('Motor6D') and animation or f.joint:GetC0()*animation
        nativeFrame(delta)
        if not f.skipControls then f.controlFrame()end
        if f.flags.jumping then f.tiltPhysics._handleTilt(f.jump,delta,'frame')end
        ctx.S.RunService.PostSimulation:Fire(delta)
    end
    f.jump={Client={Player=ctx.LP,Character=ctx.LP.Character,Humanoid=f.localHum,Root=f.localRoot,Joint=f.joint},State={LastTilt=v(0,1,0),HasLifted=true,HasLanded=false},Properties={}}
    jump.moduleValue={_CachedContext=f.jump};f.nativeJumpModule=jump.moduleValue
    f.nativeJumpEntries=0
    f.nativeEntry=function(frame,tag)
        f.nativeJumpEntries+=1
        if f.nativeEntryError then error('native-jump-entry-error')end
        if f.nativeEntryCallback then f.nativeEntryCallback(frame)end
        f.flags.jumping=true;frame.Client.Humanoid.Jump=true
        frame.Client.Humanoid:GetPropertyChangedSignal('Jump'):Fire()
        frame.Client.Humanoid.AutoRotate=frame.Properties.IsRedirect==true or frame.State.IsStrafe==true
        return 'native-entry',nil,tag,42
    end
    f.validation={enterJumpState=f.nativeEntry}
    f.instance('Validation','ModuleScript',jump).moduleValue=f.validation
    f.localHum.FloorMaterial=r.Enum.Material.Air;f.localHum.AutoRotate=false
    f.controls={controlsEnabled=true,activeController={enabled=true},humanoid=f.localHum,inputMoveVector=v(0,0,0)}
    f.manualWorldInput=v(0,0,0);f.moveCalls={}
    f.nativeMove=function(who,value,relative,tag)
        f.moveCalls[#f.moveCalls+1]={who=who,value=value,relative=relative}
        f.localHum.MoveDirection=value
        return 'native-move',nil,tag,42
    end
    f.controls.moveFunction=f.nativeMove
    function f.controls:GetMoveVector()return f.manualWorldInput end
    function f.controlFrame()
        f.controls.inputMoveVector=f.manualWorldInput
        return f.controls.moveFunction(ctx.LP,f.manualWorldInput,false,'native-frame')
    end
    local pm=f.instance('PlayerModule','ModuleScript',ctx.LP.PlayerScripts)
    pm.moduleValue={GetControls=function()return f.controls end}
    ctx.S.UserInputService.WindowFocusReleased=f.signal('WindowFocusReleased')
    ctx.S.UserInputService.WindowFocused=f.signal('WindowFocused')
    function ctx.S.UserInputService:GetFocusedTextBox()return f.focusedTextBox end
    f.nativeTiltCalls=0
    f.tiltPhysics={_handleTilt=function(frame,delta,tag)
        f.nativeTiltCalls+=1;f.nativeTiltArgument=frame
        local lean=frame.Client.Humanoid.MoveDirection
        f.handlers.Values.TiltDirection=lean+v(0,1,0)
        frame.Client.Joint:SetC0(r.CFrame.Angles(lean.Z*.25,0,lean.X*.25))
        frame.State.LastTilt=f.handlers.Values.TiltDirection
        return 'native',nil,tag
    end}
    f.nativeTiltOriginal=f.tiltPhysics._handleTilt
    physics.moduleValue=f.tiltPhysics
    function f.ground()
        f.jump.State.HasLanded=true;f.flags.jumping=false
        f.localHum.FloorMaterial=r.Enum.Material.Ground;f.localHum.AutoRotate=true;f.localHum.Jump=false
        f.frame(1/30)
    end
    function f.enterGroundJump(properties)
        local old=f.jump
        f.jump={Client=old.Client,State={LastTilt=v(0,1,0),HasLifted=false,HasLanded=false},Properties=properties or {}}
        f.nativeJumpModule._CachedContext=f.jump
        return f.validation.enterJumpState(f.jump,'entry-tag')
    end
    function f.lift()
        f.jump.State.HasLifted=true;f.localHum.FloorMaterial=r.Enum.Material.Air;f.frame(1/30);f.frame(1/30)
    end
    require('../../luau/features/autocorner')(r)(ctx)
    -- Historical tests exercise the pre-alignment path. V89 tests opt in and create a fresh jump.
    f.fire('autocorneralign',options and options.align==true or false)
    f.fire('autocorner',true)
    local function packet()
        return {Move='Spike',BallId='7',Charge=1,SpecialCharge=.98,LookVector=v(0,0,sign),
            TiltDirection=f.handlers.Values.TiltDirection,Timestamp=123,Key='private-native-key',MoveDirection=v(0,0,0),ClientCanRunSpecial=true}
    end
    return f,ctx,packet,part
end
