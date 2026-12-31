local setup=require('./support/sharp_fixture')
local create=require('../luau/features/sharp_pose')
local checks=0
local function check(v,m)assert(v,m);checks+=1 end
local function equal(a,b)return(a-b).Magnitude<1e-9 end
local function world(options)
    local f,c=setup(options);f.fire('autocorner',false);f.frame(1/60)
    local goal=f.runtime.Vector3.new(.6,1,.8)
    local api=create(f.runtime)(c)
    api.Start(function()return goal end)
    return f,c,api,function(value)goal=value end
end
for _,mobile in {false,true}do
    local f,c,api,set=world({mobile=mobile});local r=f.runtime;local v=r.Vector3.new
    local camera,root,c0,transform,tilt=c.S.Workspace.CurrentCamera.CFrame,f.localRoot.CFrame,f.joint:GetC0(),f.rigJoint.Transform,f.handlers.Values.TiltDirection
    local before=#f.moveCalls
    local a,b,tag,last=f.controls.moveFunction(c.LP,v(-1,0,0),false,'probe')
    check(a=='native-move'and b==nil and tag=='probe'and last==42,'movement callback preserves original return tuple')
    check(#f.moveCalls==before+1 and equal(f.localHum.MoveDirection,v(.6,0,.8)),'one original native movement call receives the continuous target')
    check(f.joint:GetC0()==c0 and f.rigJoint.Transform==transform and f.handlers.Values.TiltDirection==tilt,'input adapter does not manufacture a pose or tilt cell before game processing')
    f.tiltPhysics._handleTilt(f.jump,1/60,'native')
    check(equal(f.handlers.Values.TiltDirection,v(.6,1,.8)),'unchanged game tilt routine produces the real tilt from movement')
    check(f.tiltPhysics._handleTilt==f.nativeTiltOriginal and c.S.Workspace.CurrentCamera.CFrame==camera and f.localRoot.CFrame==root,'input adapter leaves native jump, camera and root alone')
    f.handlers.Values.CurrentMove='Spike';f.orchestrator._activeContext={Move='Spike',Charge=1}
    set(v(-.8,1,.6));f.controlFrame()
    check(equal(f.localHum.MoveDirection,v(.6,0,.8)),'start of swing locks the input actually applied before windup')
    set(v(0,1,-1));f.controlFrame()
    check(equal(f.localHum.MoveDirection,v(.6,0,.8)),'mid-swing plan changes cannot move the native hitbox to a new tilt')
    f.handlers.Values.CurrentMove=nil;f.orchestrator._activeContext=nil;f.controlFrame()
    check(equal(f.localHum.MoveDirection,v(0,0,-1)),'new tilt becomes available after the swing ends')
    f.manualWorldInput=v(1,0,0);f.controlFrame();api.Stop()
    check(f.controls.moveFunction==f.nativeMove and equal(f.localHum.MoveDirection,v(1,0,0)),'stop restores latest manual input rather than sticking an automatic direction')
    check(f.tiltPhysics._handleTilt==f.nativeTiltOriginal,'native tilt function ownership survives cleanup')
    c.maid:Clean()
end
-- Preview the next native input without waiting for an old tilt cell to initialize.
do
    local f,c,api=world();local original=f.handlers.Values.TiltDirection
    f.handlers.Values.TiltDirection=f.runtime.Vector3.new(0,0,0)
    local empty=f.handlers.Values.TiltDirection;local preview=api.Preview()
    check(preview and preview.TiltDirection.Y==1,'first airborne input can plan before the first native tilt tick')
    check(f.handlers.Values.TiltDirection==empty,'preview never writes the native tilt source')
    f.handlers.Values.TiltDirection=original;api.Stop();c.maid:Clean()
end
-- Entering while the player is already swinging never injects a new tilt into that hitbox.
do
    local f,c=setup();f.fire('autocorner',false);f.frame(1/60)
    local v=f.runtime.Vector3.new;f.manualWorldInput=v(1,0,0)
    f.handlers.Values.CurrentMove='Spike';f.orchestrator._activeContext={Move='Spike',Charge=1}
    local api=create(f.runtime)(c);api.Start(function()return v(0,1,-1)end)
    f.controlFrame();check(equal(f.localHum.MoveDirection,v(1,0,0)),'already active swing keeps manual input')
    f.handlers.Values.CurrentMove=nil;f.orchestrator._activeContext=nil;f.controlFrame()
    check(equal(f.localHum.MoveDirection,v(0,0,-1)),'automatic native input begins only after the old swing ends')
    api.Stop();c.maid:Clean()
end
-- Pausing controls during a swing cannot resume an old held auto direction mid-swing.
do
    local f,c,api=world();local v=f.runtime.Vector3.new
    f.controlFrame();f.handlers.Values.CurrentMove='Spike';f.orchestrator._activeContext={Move='Spike'};f.controlFrame()
    f.controls.controlsEnabled=false;f.manualWorldInput=v(1,0,0);f.controlFrame()
    check(not api.Active()and equal(f.localHum.MoveDirection,v(1,0,0)),'disabled controller passes manual movement even during windup')
    f.controls.controlsEnabled=true;f.controlFrame()
    check(not api.Active()and equal(f.localHum.MoveDirection,v(1,0,0)),'re-enable does not re-inject a stale tilt into the same swing')
    f.handlers.Values.CurrentMove=nil;f.orchestrator._activeContext=nil;f.controlFrame()
    check(api.Active(),'fresh native input can resume after the paused swing ends')
    api.Stop();c.maid:Clean()
end
do
    local f,c,api=world();api.Stop()
    local broken=function()error('native-movement-error')end;f.controls.moveFunction=broken
    api=create(f.runtime)(c);api.Start(function()return f.runtime.Vector3.new(1,1,0)end)
    local ok,message=pcall(f.controlFrame)
    check(not ok and tostring(message):find('native%-movement%-error')~=nil,'original native movement errors propagate unchanged')
    check(not api.Active(),'a failed native call is never reported as applied input')
    api.Stop();c.maid:Clean()
end
for _,reason in {'ground','dead','seated','anchored','notLifted','landed','serve','hitting','receive','busy','stunned','typing','disabled','controllerDisabled','rotate','redirect','strafe','ability','modifier','ignoreVelocity','airmove','unloaded','unfocused'}do
    local f,c,api=world();local v=f.runtime.Vector3.new
    f.manualWorldInput=v(-1,0,0);f.controlFrame();check(api.Active(),'eligible native input activates before suspension: '..reason)
    if reason=='ground'then f.localHum.FloorMaterial=f.runtime.Enum.Material.Ground
    elseif reason=='dead'then f.localHum.Health=0
    elseif reason=='seated'then f.localHum.Sit=true
    elseif reason=='anchored'then f.localRoot.Anchored=true
    elseif reason=='notLifted'then f.jump.State.HasLifted=false
    elseif reason=='landed'then f.jump.State.HasLanded=true
    elseif reason=='serve'then c.LP:SetAttribute('Context_IsServing',true)
    elseif reason=='hitting'then c.LP:SetAttribute('Context_IsHitting',true)
    elseif reason=='receive'then f.handlers.Values.CurrentMove='Receive'
    elseif reason=='busy'then f.handlers.States.IsBusy=function()return true end
    elseif reason=='stunned'then f.handlers.States.IsStunned=function()return true end
    elseif reason=='typing'then f.focusedTextBox={}
    elseif reason=='disabled'then f.controls.controlsEnabled=false
    elseif reason=='controllerDisabled'then f.controls.activeController.enabled=false
    elseif reason=='rotate'then f.localHum.AutoRotate=true
    elseif reason=='redirect'then f.jump.Properties.IsRedirect=true
    elseif reason=='strafe'then f.jump.Properties.IsStrafe=true
    elseif reason=='ability'then c.LP:SetAttribute('Ability_Current','RedirectionJump')
    elseif reason=='modifier'then c.LP:SetAttribute('Modifier_RedirectionJump',true)
    elseif reason=='ignoreVelocity'then f.handlers.Values.Flags={IgnoreJumpVelocity=true}
    elseif reason=='airmove'then c.ui.toggles.airmove={Value=true}
    elseif reason=='unloaded'then c.unloaded=true
    else c.S.UserInputService.WindowFocusReleased:Fire()end
    f.controlFrame()
    check(not api.Active()and equal(f.localHum.MoveDirection,f.manualWorldInput),'manual movement passes unchanged when suspended: '..reason)
    api.Stop();c.maid:Clean()
end
do
    local f,c,api=world();local v=f.runtime.Vector3.new
    f.controlFrame();c.S.UserInputService.WindowFocusReleased:Fire()
    check(f.localHum.MoveDirection.Magnitude==0 and not api.Active(),'focus loss immediately releases automatic movement')
    c.S.UserInputService.WindowFocused:Fire();f.controlFrame();check(api.Active(),'focus return can resume a valid native jump')
    local wrapper=f.controls.moveFunction;local later=function(...)return 'later',...end
    f.controls.moveFunction=later;api.Step();api.Stop()
    check(f.controls.moveFunction==later,'later movement owner survives step and cleanup')
    local before=#f.moveCalls;wrapper(c.LP,v(1,0,0),false,'old')
    check(#f.moveCalls==before+1 and equal(f.localHum.MoveDirection,v(1,0,0)),'retained wrapper becomes a harmless pass-through after ownership loss')
    c.maid:Clean()
end
do
    local f,c=setup();f.fire('autocorner',false);f.frame(1/60)
    table.freeze(f.controls)
    local api=create(f.runtime)(c);api.Start(function()return f.runtime.Vector3.new(1,1,0)end)
    check(not api.Ready()and f.controls.moveFunction==f.nativeMove,'read-only input capability fails without a fake-pose fallback')
    api.Stop();c.maid:Clean()
end
-- RPC aim must use what the game actually produced; it cannot replace native TiltDirection.
for _,order in {'sharpFirst','settingsFirst'}do
    local f,c,packet=require('./support/sharp_wire_fixture')();f.fire('autocorner',false)
    require('../luau/features/spikesettings')(f.runtime)(c)
    if order=='sharpFirst'then f.fire('autocorner',true)end
    f.fire('sanju',true);f.fire('redirectspike',true)
    if order=='settingsFirst'then f.fire('autocorner',true)end
    f.frame(1/30);f.frame(1/30)
    local p=packet();local tilt=p.TiltDirection
    check(f.invoke(p)and p.TiltDirection==tilt and #f.wire==1,'both hook orders keep actual native tilt and one original RPC')
    local bad=packet();bad.SpecialCharge=.5;local native=bad.TiltDirection
    check(f.invoke(bad)and bad.TiltDirection==native,'failed Sharp calculation cannot fall back to a Sanju tilt rewrite')
    c.maid:Clean()
end
print('NATIVE_TILT_V86_CHECKS',checks,'MISMATCH',0)
