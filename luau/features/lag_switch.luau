-- V55: real-packet companion bridge. No IncomingReplicationLag writes and no fabricated ping.
return function(runtime)
 return function(context)
  local ui=context.ui;local group=ui.group('Configs','Lag Switch','Left')
  local folder=context.config.folder or 'FalseHub'
  local requestPath=folder..'/lag_switch_request.json';local statusPath=folder..'/lag_switch_status.json'
  local session=context.tag or 'sterling';local enabled,dead=false,false
  local toggle,label,connection;local nextPoll=0;local lastNonce
  local env=context.env
  local read=env.fs and env.fs.read or env.fn and env.fn('readfile')
  local write=env.fs and env.fs.write or env.fn and env.fn('writefile')
  local function finite(value) return type(value)=='number' and value==value and math.abs(value)<math.huge end
  local function decode(path)
   if type(read)~='function' then return nil end
   local ok,result=pcall(function() return context.S.HttpService:JSONDecode(read(path)) end)
   return ok and type(result)=='table' and result or nil
  end
  local function status()
   local value=decode(statusPath)
   if not value or value.version~=1 or value.backend~='windivert' or type(value.nonce)~='string' or #value.nonce<8 then return nil end
   if not finite(value.updated_at) or math.abs(runtime.os.time()-value.updated_at)>3 then return nil end
   return value
  end
  local function ping()
   local ok,value=pcall(function()
    local item=context.S.Stats.Network.ServerStatsItem['Data Ping']
    local good,number=pcall(item.GetValue,item)
    if good and finite(number) then return number end
    return tonumber(tostring(item:GetValueString()):match('[%d]+%.?[%d]*'))
   end)
   return ok and finite(value) and value>=0 and value or nil
  end
  local function publish(value,info,measured)
   if type(write)~='function' then return false end
   if not value then
    local current=decode(requestPath)
    if current and current.session~=session then return true end
   end
   local ok,result=pcall(function()
    local body={version=1,session=session,nonce=info and info.nonce or lastNonce,enabled=value==true,
     ping_ms=measured or 0,threshold_ms=100,target_ms=250,updated_at=runtime.os.time()}
    return write(requestPath,context.S.HttpService:JSONEncode(body))
   end)
   return ok and result~=false
  end
  local function text(value) if label then label:Set(value) end end
  local function stop()
   enabled=false;if connection then connection:Disconnect();connection=nil end
   publish(false,nil,0)
  end
  local function fail(message)
   stop();text(message)
   if toggle and toggle.Value then toggle:SetValue(false,true) end
   ui.notify('Lag Switch: '..message,nil,'config')
  end
  local function step()
   if not enabled or dead or context.unloaded or runtime.os.clock()<nextPoll then return end
   nextPoll=runtime.os.clock()+.25
   local info=status()
   if not info or info.ready~=true then fail(info and tostring(info.message or 'Packet controller is not ready') or 'Start the external Windows packet controller from the ZIP.');return end
   local measured=ping();if not measured then fail('Real Data Ping is unavailable.');return end
   lastNonce=info.nonce
   if not publish(true,info,measured) then fail('Could not communicate with the Windows packet controller.');return end
   local description=tostring(info.message or 'Monitoring network'):sub(1,160)
   text(string.format('Ping: %.0f ms\n%s',measured,description))
  end
  local function setEnabled(value)
   value=value==true;if dead or value==enabled then return end
   if not value then stop();text('Windows packet controller required');return end
   if type(read)~='function' or type(write)~='function' then fail('This executor cannot communicate with the Windows packet controller.');return end
   if type(context.config.ensureFolders)=='function' then context.config.ensureFolders() end
   local info=status()
   if not info or info.ready~=true then fail(info and tostring(info.message or 'Packet controller is not ready') or 'Start the external Windows packet controller from the ZIP.');return end
   enabled=true;nextPoll=0;lastNonce=info.nonce
   connection=context.S.RunService.Heartbeat:Connect(step);step()
  end
  toggle=group:AddToggle('lagswitch',{text='Lag Switch',tip='Real UDP delay through the optional Windows packet controller; requires external setup, not a replication-only delay',default=false,callback=setEnabled})
  label=group:AddLabel('Windows packet controller required')
  context.maid:Give(function() if dead then return end;stop();dead=true end)
 end
end
