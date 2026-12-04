-- V55 Legit: progressive native charge, small turn loss, conditional gradual air gain.
-- Serve handoff switches only the movement connection; it never refreshes the entire special mid-serve.
return function(runtime)
 return function(context)
  local player,run=context.LP,context.S.RunService
  local enabled,dead=false,false
  local controller,binding,active,character
  local heartbeat,render,pendingResume
  local listeners={};local retryAt=0;local resumeAfter=0
  local progress,lastAt,lastDirection,wasAir,airGain
  local stillFor,nextTurn=0,0
  local api={};local step
  local function target(value)
   if not value or type(value.Special)~='function' then return nil end
   local ok,special=pcall(value.Special)
   return ok and type(special)=='table' and special.Id=='TimeskipShoyo' and special or nil
  end
  local function serving()
   if player:GetAttribute('Context_IsServing')==true or player:GetAttribute('Context_IsHitting')==true then return true end
   local game=context.knit.controller('GameController')
   local cell=game and (game.IsServing or game.States and game.States.IsServing)
   if type(cell)=='function' then local ok,value=pcall(cell);if ok and value==true then return true end end
   return false
  end
  local function reset(clear)
   progress=nil;lastAt=nil;lastDirection=nil;wasAir=nil;airGain=false;stillFor=0;nextTurn=0
   if active and target(active) then
    pcall(function()
     local metadata=target(active).Metadata or {};local spring=metadata.Spring or {}
     if active.Debounce then active:UpdateSpring({Speed=(spring.Speed or 30)*.2,Damping=spring.Damping or 1})
     else active:UpdateSpring() end
     if clear then active.Charge(0) end
    end)
   end
   active=nil
  end
  local function disconnect(cycle)
   if cycle and cycle.connection then cycle.connection:Disconnect();cycle.connection=nil end
  end
  local function configure(owned,cycle,stock)
   disconnect(cycle)
   cycle.controlled=not stock and not owned.closed and enabled and not dead and not context.unloaded and target(owned.controller)~=nil and not serving() and runtime.os.clock()>=resumeAfter
   owned.controlled=cycle.controlled
   if cycle.controlled then
    cycle.connection=run.Heartbeat:Connect(function() if cycle.live and binding==owned then step() end end)
   else cycle.connection=owned.original(owned.controller) end
  end
  local function restoreBinding()
   local owned=binding;binding=nil
   if not owned then return end
   owned.closed=true;owned.controlled=false
   if owned.controller.BindToMovement==owned.wrapper then
    owned.controller.BindToMovement=owned.original
    if owned.cycle and owned.cycle.live then configure(owned,owned.cycle,true) end
   elseif owned.cycle then owned.cycle.dispose() end
   -- The native release(t1) supports cleanup functions in both supplied places.
   -- It still owns the cycle's cleanup, including the restored stock connection.
  end
  local function controlBinding(current)
   if binding and binding.controller~=current then restoreBinding() end
   if not binding then
    if type(current.BindToMovement)~='function' or type(current.RefreshSpecial)~='function' then return false end
    local owned={controller=current,original=current.BindToMovement}
    owned.wrapper=function(self,...)
     if owned.cycle then owned.cycle.dispose() end
     local cycle={live=true};owned.cycle=cycle
     cycle.dispose=function()
      if not cycle.live then return end
      cycle.live=false;disconnect(cycle)
      if owned.cycle==cycle then owned.cycle=nil;owned.controlled=false end
     end
     configure(owned,cycle,false)
     return cycle.dispose
    end
    current.BindToMovement=owned.wrapper;binding=owned
    -- Install once outside serving; subsequent phase changes do not call RefreshSpecial.
    local ok=pcall(current.RefreshSpecial)
    if not ok then restoreBinding();return false end
   elseif binding.cycle and binding.cycle.live and not binding.controlled then
    configure(binding,binding.cycle,false)
   end
   return binding and binding.controlled==true
  end
  local function resolve()
   if controller then return controller end
   if runtime.os.clock()<retryAt then return nil end
   retryAt=runtime.os.clock()+.5;controller=context.knit.controller('SpecialController')
   return controller
  end
  local function nativeValue(current)
   local ok,value=pcall(current.ChargeSpring)
   return ok and type(value)=='number' and value==value and math.clamp(value,0,1) or 0
  end
  local function setDirection(current,velocity)
   local name
   if velocity and velocity.Magnitude>.001 then
    local flat=velocity.Unit;local camera=context.S.Workspace.CurrentCamera
    if camera then flat=camera.CFrame:VectorToObjectSpace(flat) end
    if flat.Z>=.1 then name='Backward' elseif flat.Z<=-.1 then name='Forward'
    elseif flat.X>=.1 then name='Right' elseif flat.X<=-.1 then name='Left' end
   end
   if type(current.CurrentDirection)=='function' then current.CurrentDirection(name) end
   if type(current.Direction)=='function' then current.Direction(name) end
  end
  step=function()
   if dead or not enabled or context.unloaded then return end
   local now=runtime.os.clock()
   if serving() or now<resumeAfter then
    reset(false)
    if binding and binding.controlled and binding.cycle then configure(binding,binding.cycle,true) end
    return
   end
   local current=resolve()
   if not target(current) then reset(false);restoreBinding();character=nil;return end
   if type(current.Charge)~='function' or type(current.ChargeSpring)~='function' or type(current.UpdateSpring)~='function' then return end
   local char=player.Character;local hum=char and char:FindFirstChildOfClass('Humanoid')
   local root=char and (char.PrimaryPart or char:FindFirstChild('HumanoidRootPart'))
   if not char or not char.Parent or not root or not hum or not hum.Parent or hum.Health<=0 then reset(true);return end
   if type(current.ChargeVisibility)=='function' then local ok,visible=pcall(current.ChargeVisibility);if ok and visible==false then reset(true);return end end
   if character~=char then reset(true);character=char end
   if not controlBinding(current) then reset(false);return end
   active=current
   local elapsed=lastAt and math.clamp(now-lastAt,0,.1) or 0;lastAt=now
   local observed=nativeValue(current)
   if progress==nil then progress=observed end
   local airborne=hum.FloorMaterial==runtime.Enum.Material.Air
   if type(hum.GetState)=='function' then
    local ok,kind=pcall(hum.GetState,hum)
    airborne=airborne or ok and (kind==runtime.Enum.HumanoidStateType.Jumping or kind==runtime.Enum.HumanoidStateType.Freefall)
   end
   local velocity=root.AssemblyLinearVelocity;local flat=runtime.Vector3.new(velocity.X,0,velocity.Z)
   local speed=flat.Magnitude
   if airborne then
    stillFor=0;lastDirection=nil
    if not wasAir then
     progress=observed;airGain=observed>=.75
    end
    if airGain then progress=math.min(1,progress+.22*elapsed) end
   elseif speed>.25 then
    stillFor=0
    local direction=flat.Unit
    if lastDirection and lastDirection:Dot(direction)<.7 then
     if now>=nextTurn then progress=math.max(0,progress-math.min(.10,progress*.18));nextTurn=now+.2 end
     lastDirection=direction
    elseif not lastDirection then lastDirection=direction end
    progress=math.min(1,progress+.9*math.clamp(speed/16,.5,1.5)*elapsed)
   else
    lastDirection=nil;stillFor+=elapsed
    if stillFor>.12 then progress=math.max(0,progress-.9*elapsed) end
   end
   wasAir=airborne
   local ok=pcall(function()
    current:UpdateSpring({Speed=8,Damping=1});current.Charge(progress);setDirection(current,flat)
   end)
   if not ok then reset(false);restoreBinding();controller=nil;retryAt=now+.5 end
  end
  local function cancelResume()
   if pendingResume then pcall(runtime.task.cancel,pendingResume);pendingResume=nil end
  end
  local function phaseChanged()
   cancelResume()
   if serving() then step();return end
   resumeAfter=runtime.os.clock()+.1
   pendingResume=runtime.task.defer(function() pendingResume=nil;if enabled and not dead then step() end end)
  end
  function api.SetEnabled(value)
   value=value==true;if dead or value==enabled then return end
   enabled=value
   if value then
    retryAt=0;resumeAfter=0;controller=nil;character=nil
    heartbeat=run.Heartbeat:Connect(function() if not binding or not binding.controlled then step() end end)
    render=run.RenderStepped:Connect(step)
    for _,name in {'Context_IsServing','Context_IsHitting'} do listeners[#listeners+1]=player:GetAttributeChangedSignal(name):Connect(phaseChanged) end
    step()
   else
    cancelResume();for _,connection in ipairs(listeners) do connection:Disconnect() end;table.clear(listeners)
    if heartbeat then heartbeat:Disconnect();heartbeat=nil end
    if render then render:Disconnect();render=nil end
    reset(true);restoreBinding();controller=nil;character=nil
   end
  end
  function api.Destroy() if dead then return end;api.SetEnabled(false);dead=true end
  context.maid:Give(api.Destroy)
  return api
 end
end
