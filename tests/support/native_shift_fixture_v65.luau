-- Authored native API model for V65 transition tests; no extracted game source.
return function()
 local f=require('./native_shift_fixture')();local r=f.runtime
 function f.character:GetPivot() return f.root.CFrame end
 local previousContext=f.context
 f.context=function(...)
  local jump=previousContext(...)
  jump.State.IsStrafe=false;jump.State.MoveDirection=r.Vector3.new(.6,0,-.8)
  jump.State.CameraDirection=r.CFrame.Angles(0,.3,0)
  return jump
 end
 function f.mouse:ToggleMouseLock(value)
  f.locked=value;f.cameras:OnMouseLockToggled()
 end
 -- The public boundary models a direction converted between camera/body bases.
 -- Integration with unchanged extracted native code is checked privately.
 f.originalEvaluate=function(jump)
  f.evaluatedEnabled=f.controller.Enabled();f.evaluatedJump=jump
  if f.evaluateError then error('native evaluate failed') end
  local input=jump.State.MoveDirection
  if jump.Properties.IsRedirect then input=jump.Client.Humanoid.MoveDirection;jump.State.MoveDirection=input end
  jump.State.IsStrafe=jump.State.IsStrafe and not jump.Properties.IsRedirect and input.Magnitude>0 and f.evaluatedEnabled
  local world=input
  if jump.State.IsStrafe then world=jump.Client.Character:GetPivot():VectorToWorldSpace(jump.State.CameraDirection:VectorToObjectSpace(input)) end
  return r.Vector3.new(world.X*16,jump.Client.Root.AssemblyLinearVelocity.Y,world.Z*16)
 end
 f.physics._evaluateJumpVelocity=f.originalEvaluate
 f.originalStep=function(jump,delta,...)
  f.stepCount=(f.stepCount or 0)+1
  if f.evaluateDuringStep then
   if jump.State.IsStrafe or jump.Properties.IsRedirect then jump.Client.Humanoid.AutoRotate=true end
   f.root.AssemblyLinearVelocity=f.physics._evaluateJumpVelocity(jump)
  end
  return 'step',nil,delta,...
 end
 f.jump._step=f.originalStep
 local exit=f.originalExit
 f.originalExit=function(jump,...)
  jump.Client.Humanoid.AutoRotate=true
  return exit(jump,...)
 end
 f.validation.exitJumpState=f.originalExit
 function f.descend(distance,speed)
  f.humanoid.FloorMaterial=r.Enum.Material.Air
  f.root.AssemblyLinearVelocity=r.Vector3.new(0,-(speed or 30),0)
  f.groundDistance=distance or 3.2
 end
 return f
end
