-- Behavioral jump/RPC boundaries; engine, devices and server are simulated.
local setup=require('./support/sharp_wire_fixture')
local checks=0
local function check(value,message)assert(value,message);checks+=1 end
local function same(a,b)return(a-b).Magnitude<1e-8 end
for _,team in {1,2}do for _,lane in {'Left','Right'}do for _,mobile in {false,true}do
    local f,c,packet=setup({align=true,team=team,lane=lane,mobile=mobile})
    local r=f.runtime;local v=r.Vector3.new;local sign=team==1 and 1 or -1
    local side=lane=='Right'and -sign or sign
    local camera=c.S.Workspace.CurrentCamera.CFrame;local position=f.localRoot.Position
    local before=f.localRoot.CFrame
    check(c.ui.toggles.autocorneralign.Value==true,'alignment is selectable on desktop/mobile')
    f.frame(1/30)
    check(f.localRoot.CFrame==before and c.autoCornerStats.bodyAligned==0,'enabling in midair waits for a grounded native jump')
    f.ground()
    local a,b,tag,last=f.enterGroundJump()
    check(a=='native-entry'and b==nil and tag=='entry-tag'and last==42 and f.nativeJumpEntries==1,'native entry executes once and preserves its complete return tuple')
    local heading=v(18*side-position.X,0,10*sign-position.Z).Unit
    local aligned=f.localRoot.CFrame
    check(same(aligned.LookVector,heading)and same(aligned.Position,position),'grounded jump aligns only body yaw toward the selected corner')
    check(f.localHum.FloorMaterial~=r.Enum.Material.Air and not f.jump.State.HasLifted,'the body write happens before the native lift')
    check(c.S.Workspace.CurrentCamera.CFrame==camera and not f.localHum.AutoRotate,'camera stays free while the grounded heading is held')
    f.lift()
    local p=packet();local nativeTilt=p.TiltDirection
    local ok,out,empty,nativeTag,nativeLast=f.invoke(p)
    check(ok and out=='native-server'and empty==nil and nativeTag=='native-tag'and nativeLast==42 and #f.wire==1,'aligned attack keeps one real native RPC and its return values')
    check(p.TiltDirection==nativeTilt and f.tiltPhysics._handleTilt==f.nativeTiltOriginal,'Sharp uses the game-produced tilt without rewriting the attack tilt or jump physics')
    check(c.autoCornerStats.aimed==1 and c.autoCornerStats.lane==lane and c.autoCornerStats.predictedError<=.25,'aligned body/tilt has a feasible bounded Sharp solution')
    check(c.autoCornerStats.bodyAimDegrees<1e-5,'centered contact aims along the heading chosen at takeoff')
    local sentTarget=c.autoCornerStats.predictedZ
    f.fire('autocornersharpdepth',3)
    for _=1,20 do f.frame(1/60)end
    local second=packet();f.invoke(second)
    check(f.localRoot.CFrame==aligned and c.autoCornerStats.bodyAligned==1,'flying player is never rotated again by planning or contact')
    check(c.autoCornerStats.lane==lane and math.abs(c.autoCornerStats.predictedZ-sentTarget)<.25,'changing depth in flight takes effect on the next jump, not the locked shot')
    c.S.Workspace.CurrentCamera.CFrame=r.CFrame.lookAt(camera.Position,camera.Position-v(0,0,sign))
    local backwards=packet();local nativeLook=backwards.LookVector;local aimed=c.autoCornerStats.aimed
    f.invoke(backwards)
    check(c.autoCornerStats.aimed==aimed and backwards.LookVector==nativeLook and f.localRoot.CFrame==aligned,'looking away cannot force a new side or a front shot while facing backward')
    f.ground()
    check(f.localHum.AutoRotate,'landing releases Sharp rotation ownership')
    c.S.Workspace.CurrentCamera.CFrame=camera
    f.fire('autocorner',false)
    check(f.validation.enterJumpState==f.nativeEntry and f.controls.moveFunction==f.nativeMove,'disable restores native jump entry and movement adapter')
    c.maid:Clean()
end end end
-- Suppression before entry, late entry, external ownership and cleanup must never rotate in flight.
for _,reason in {'redirect','strafe','stateStrafe','ability','modifier','airmove','ignoreVelocity','typing','serve','hitting','busy','stunned','action','dead','seated','anchored','alreadyAir','lifted','late','unfocused','higherOwner','entryError','ownerChanged'}do
    local f,c=setup({align=true});local r=f.runtime;local v=r.Vector3.new
    f.ground();local before=f.localRoot.CFrame;local extra
    if reason=='ability'then c.LP:SetAttribute('Ability_Current','RedirectionJump')
    elseif reason=='modifier'then c.LP:SetAttribute('Modifier_RedirectionJump',true)
    elseif reason=='airmove'then c.ui.toggles.airmove={Value=true}
    elseif reason=='ignoreVelocity'then f.handlers.Values.Flags={IgnoreJumpVelocity=true}
    elseif reason=='typing'then f.focusedTextBox={}
    elseif reason=='serve'then c.LP:SetAttribute('Context_IsServing',true)
    elseif reason=='hitting'then c.LP:SetAttribute('Context_IsHitting',true)
    elseif reason=='busy'then f.flags.busy=true
    elseif reason=='stunned'then f.flags.stunned=true
    elseif reason=='action'then f.handlers.Values.CurrentMove='Spike'
    elseif reason=='dead'then f.localHum.Health=0
    elseif reason=='seated'then f.localHum.Sit=true
    elseif reason=='anchored'then f.localRoot.Anchored=true
    elseif reason=='alreadyAir'then f.localHum.FloorMaterial=r.Enum.Material.Air
    elseif reason=='lifted'then f.nativeEntryCallback=function(jump)jump.State.HasLifted=true end
    elseif reason=='late'then f.nativeEntryCallback=function()f.localRoot.Position+=v(0,1,0)end
    elseif reason=='unfocused'then c.S.UserInputService.WindowFocusReleased:Fire()
    elseif reason=='higherOwner'then extra=c.rotation:capture(f.localHum);extra:hold(30)
    elseif reason=='entryError'then f.nativeEntryError=true
    elseif reason=='ownerChanged'then f.validation.enterJumpState=f.nativeEntry;f.frame(1/30)end
    if reason=='stateStrafe'then f.nativeEntryCallback=function(jump)jump.State.IsStrafe=true end end
    local properties={IsRedirect=reason=='redirect',IsStrafe=reason=='strafe'}
    local ok,message=pcall(f.enterGroundJump,properties)
    check(reason=='entryError'and not ok and tostring(message):find('native%-jump%-entry%-error')~=nil or reason~='entryError'and ok,'native entry errors/returns stay native: '..reason)
    check(f.localRoot.CFrame==before,'ineligible jump does not turn the body: '..reason)
    f.jump.State.HasLifted=true;f.localHum.FloorMaterial=r.Enum.Material.Air
    if extra then extra:release()end
    f.flags.busy=false;f.flags.stunned=false;f.handlers.Values.CurrentMove=nil;f.focusedTextBox=nil
    for _=1,3 do f.frame(1/30)end
    check(f.localRoot.CFrame==before and c.autoCornerStats.bodyAligned==0,'late eligibility cannot turn an airborne player: '..reason)
    c.maid:Clean()
end
-- Original Auto Shift's delayed camera heading must neither overwrite Sharp nor replay on landing.
do
    local f,c=setup({align=true});local r=f.runtime;local v=r.Vector3.new
    f.ground();require('../luau/features/autoshiftlock')(r)(c);f.fire('autoshiftlock',true);f.drain()
    f.enterGroundJump();local heading=f.localRoot.CFrame;f.lift();f.drain()
    check(f.localRoot.CFrame==heading,'Auto Shift remains enabled without overwriting the chosen Sharp heading after 30ms')
    f.ground()
    check(f.localRoot.CFrame==heading,'releasing a finished Sharp cannot replay an old Auto Shift camera turn')
    f.fire('autocorner',false);c.S.Workspace.CurrentCamera.CFrame=r.CFrame.lookAt(v(0,20,-20),v(10,20,20))
    f.enterGroundJump();f.drain()
    local look=c.S.Workspace.CurrentCamera.CFrame.LookVector;look=v(look.X,0,look.Z).Unit
    check(same(f.localRoot.CFrame.LookVector,look),'original Auto Shift still aligns a subsequent jump when Sharp is disabled')
    f.fire('autoshiftlock',false);c.maid:Clean()
end
-- A consumed native Redirection token keeps ownership for the remainder of this jump.
do
    local f,c,packet=setup({align=true});local r=f.runtime;local v=r.Vector3.new
    f.ground();f.enterGroundJump();f.lift();local heading=f.localRoot.CFrame
    f.jump.Properties.IsRedirect=true;f.localHum.AutoRotate=true
    local p=packet();local look=p.LookVector;f.invoke(p)
    check(p.LookVector==look and c.autoCornerStats.aimed==0,'native redirection flag is honored even between heartbeat and RPC')
    f.frame(1/30);f.jump.Properties.IsRedirect=false;f.localHum.AutoRotate=false;f.frame(1/30)
    check(f.localRoot.CFrame==heading and c.autoCornerStats.bodyAligned==1,'Redirection release never schedules a second airborne body turn')
    c.maid:Clean()
end
for _,event in {'disable','mode','focus','death','remove','nativeTurn'}do
    local f,c=setup({align=true});local r=f.runtime;local v=r.Vector3.new
    f.ground();f.enterGroundJump();f.lift();local heading=f.localRoot.CFrame
    if event=='disable'then f.fire('autocorneralign',false)
    elseif event=='mode'then f.fire('autocornerreach','Back corners')
    elseif event=='focus'then c.S.UserInputService.WindowFocusReleased:Fire();c.S.UserInputService.WindowFocused:Fire()
    elseif event=='death'then f.localHum.Health=0
    elseif event=='remove'then c.LP.Character=nil
    else f.localRoot.CFrame=r.CFrame.lookAt(f.localRoot.Position,f.localRoot.Position+v(0,0,-1));heading=f.localRoot.CFrame end
    for _=1,3 do f.frame(1/30)end
    check(f.localRoot.CFrame==heading,'cleanup/control loss never tries to steer the body again in flight: '..event)
    c.maid:Clean()
    check(f.validation.enterJumpState==f.nativeEntry,'jump-entry wrapper is restored after cleanup: '..event)
end
do
    local f,c=setup({align=true});f.fire('autocorner',false);f.ground()
    table.freeze(f.validation);f.fire('autocorner',true);local heading=f.localRoot.CFrame
    f.enterGroundJump();f.lift()
    check(f.localRoot.CFrame==heading and c.autoCornerStats.bodyAligned==0,'read-only native capability keeps the natural jump without an airborne fallback')
    check(f.validation.enterJumpState==f.nativeEntry,'read-only native function is left intact')
    c.maid:Clean()
end
do
    local f,c=setup({align=true});f.ground()
    local old=f.validation.enterJumpState
    local later=function(...)return old(...)end
    f.validation.enterJumpState=later;f.frame(1/30);f.fire('autocorner',false)
    check(f.validation.enterJumpState==later,'later native-entry owner survives cleanup')
    local heading=f.localRoot.CFrame;local before=f.nativeJumpEntries
    f.enterGroundJump()
    check(f.nativeJumpEntries==before+1 and f.localRoot.CFrame==heading,'retained old wrapper becomes a native pass-through')
    c.maid:Clean()
end
print('CORNER_ALIGNMENT_V89_CHECKS',checks,'MISMATCH',0)
