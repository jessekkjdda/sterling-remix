-- Authored style/RPC/file boundaries; no live game or native source bodies.
return function(shared,job)
 local f=require('./test_fixture')();local c=require('./test_feature_fixture')(f)
 f.ctx=c;local r=f.runtime;r.game.JobId=job or 'server-A';r.game.PlaceId=123
 shared=shared or {files={},encoded={},serial=0};f.shared=shared
 local function copy(v) if type(v)~='table' then return v end;local out={};for k,x in pairs(v) do out[k]=copy(x) end;return out end
 function c.S.HttpService:JSONEncode(v) shared.serial+=1;local s='json-'..shared.serial;shared.encoded[s]=copy(v);return s end
 function c.S.HttpService:JSONDecode(s) return copy(assert(shared.encoded[s],'invalid json')) end
 c.env.fs={read=function(p) return assert(shared.files[p],'file missing') end,
  write=function(p,v) if f.writeFail then error('write failed') end;shared.files[p]=v end}
 c.config={folder='FalseHub',applying=false,ensureFolders=function() return true end,flush=function()
  if f.flushFail then return false,'flush failed' end
  local saved={options={},toggles={}}
  for k,v in pairs(c.ui.options) do saved.options[k]=copy(v.Value) end
  for k,v in pairs(c.ui.toggles) do saved.toggles[k]=v.Value end
  shared.saved=saved;return true
 end}
 f.styles={A={Id='A',DisplayName='Alpha',Rarity=5},B={Id='B',DisplayName='Beta',Rarity=5},S={Id='S',DisplayName='Secret Ace',Rarity=0},
  G={Id='G',DisplayName='Godly Ace',Rarity=1},U={Id='U',DisplayName='Ultra',Rarity=-1},E={Id='E',DisplayName='Evo',Rarity=-2}}
 f.available={A=true,B=true,S=true,G=true,U=true,E=true}
 local registry={Rarity={Type={Common=5,Rare=4,Epic=3,Legendary=2,Godly=1,Secret=0,Ultra=-1,Evo=-2}}}
 function registry:GetActiveIds() local list={};for id,v in pairs(f.available) do if v then list[#list+1]=id end end;return list end
 function registry:Get(id) return f.styles[id] end
 function registry:GetAll() return f.styles end
 function registry.isActive(data) return f.available[data.Id]==true end
 f.registry=registry
 local content=f.instance('Content','Folder',c.S.ReplicatedStorage)
 f.instance('Style','ModuleScript',content).moduleValue=registry
 f.slots={'A'};f.spins=100;f.luckySpins=100;f.slot=1;f.locked={};f.rolls=0;f.accepted=0;f.results={};f.rpcArgs={};f.queued=0;f.teleports=0;f.rollbacks=0
 f.controller={Styles=function() return f.slots end,CurrentStyleSlot=function() return f.slot end,
  Spins=function() return f.spins end,LuckySpins=function() return f.luckySpins end,LockedSlots=function() return f.locked end,IsSpinning=function() return f.manualRolling==true end}
 f.controllers.StyleController=f.controller
 local remote=f.instance('Roll','RemoteFunction',c.S.ReplicatedStorage)
 function remote:InvokeServer(lucky)
  f.rolls+=1;f.rpcArgs[#f.rpcArgs+1]=lucky
  if f.onRoll then return f.onRoll(f.rolls) end
  local entry=f.results[f.rolls] or {'A'}
  if type(entry)=='string' then return false,entry end
  f.accepted+=1;if lucky==true then f.luckySpins-=1 else f.spins-=1 end;f.slots[f.slot]=entry[#entry]
  return true,copy(entry)
 end
 f.remotes['StyleService/RF/Roll']=remote;f.rollRemote=remote
 local refresh=f.instance('RefreshStyles','RemoteEvent',c.S.ReplicatedStorage);refresh.OnClientEvent=f.signal('RefreshStyles')
 f.remotes['StyleService/RE/RefreshStyles']=refresh
 c.S.TeleportService.TeleportInitFailed=f.signal('TeleportInitFailed')
 c.queueHubOnTeleport=function() if f.queueFail then return false end;if f.queued==0 then f.queued=1 end;return true end
 function f.rollback(allowed)
  if allowed and not allowed() then return false,'cancelled' end
  f.rollbacks+=1;if f.teleportFail then return false,'teleport failed' end
  if f.onRollback then f.onRollback() end
  if allowed and not allowed() then return false,'cancelled' end
  f.teleports+=1;if f.onTeleport then f.onTeleport() end;return true
 end
 local group=c.ui.group('Main','Data','Right')
 f.api=require('../../luau/features/data_auto_spin')(r)(c,group,f.rollback)
 function f.drain()
  local pending=f.pending;f.pending={}
  for _,item in ipairs(pending) do if not item.cancelled then item.callback(table.unpack(item.args,1,item.args.n)) end end
 end
 function f.advance(dt) f.time+=dt or .6;c.S.RunService.Heartbeat:Fire(dt or .6);f.drain() end
 function f.fire(id,v)
  local item=c.ui.options[id] or c.ui.toggles[id]
  if not item then for _,entry in ipairs(f.controls) do if entry.Id==id then item=entry;break end end end
  assert(item,id);item:fire(v)
 end
 function f.select(ids)
  f.api.catalog.refresh();local values={}
  for _,id in ipairs(ids) do values[assert(f.api.catalog.byId[id],id).label]=true end
  f.fire('dataautotargets',values)
 end
 function f.enable() f.fire('dataautospin',true);f.drain() end
 function f.restore()
  local saved=assert(shared.saved)
  for id,value in pairs(saved.options) do if c.ui.options[id] then f.fire(id,copy(value)) end end
  for id,value in pairs(saved.toggles) do if c.ui.toggles[id] then f.fire(id,value) end end
  f.drain()
 end
 function f.ledger() return c.S.HttpService:JSONDecode(assert(shared.files['FalseHub/style_auto_spin.json'])) end
 return f,c
end
