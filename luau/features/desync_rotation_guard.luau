return function(runtime)
 return function(context)
  local pending,connection;local api={}
  local function grounded(hum)
   if hum.FloorMaterial==runtime.Enum.Material.Air then return false end
   if type(hum.GetState)=='function' then
    local ok,state=pcall(hum.GetState,hum)
    if ok and (state==runtime.Enum.HumanoidStateType.Jumping or state==runtime.Enum.HumanoidStateType.Freefall) then return false end
   end
   return true
  end
  local function stop()
   pending=nil;if connection then connection:Disconnect();connection=nil end
  end
  local function repair()
   local job=pending;if not job then return end
   local character=context.LP.Character
   if not job.humanoid.Parent or character~=job.character then stop();return end
   if runtime.os.clock()<job.after or not grounded(job.humanoid) then return end
   local rotation=context.rotation;local entry=rotation and rotation.humanoids[job.humanoid]
   if entry then
    for claim in pairs(entry.claims) do if claim.active and not claim.released then return end end
   end
   -- This mirrors the supplied native exitJumpState. Manual mouse/shift state is untouched.
   job.humanoid.AutoRotate=entry and entry.original or job.baseline
   stop()
  end
  function api.Mark()
   local character=context.LP.Character;local hum=character and character:FindFirstChildOfClass('Humanoid')
   if not hum or not hum.Parent then return end
   local entry=context.rotation and context.rotation.humanoids[hum]
   local baseline=entry and entry.original
   if baseline==nil then
    -- A native jump temporarily forces false. Normal grounded exit restores true.
    baseline=hum.AutoRotate~=false or not grounded(hum)
   end
   pending={character=character,humanoid=hum,baseline=baseline,after=runtime.os.clock()+.1}
   if not connection then connection=context.S.RunService.Heartbeat:Connect(repair) end
  end
  function api.Finish()
   if pending then pending.after=0;repair() end
  end
  function api.Destroy() api.Finish();stop() end
  context.maid:Give(api.Destroy)
  return api
 end
end
