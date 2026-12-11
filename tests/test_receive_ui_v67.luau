local checks=0
local function check(v,m) assert(v,m);checks+=1 end
local function copy(v)
 if type(v)~='table' then return v end
 local c={};for k,item in pairs(v) do c[k]=copy(item) end;return c
end
for _,platform in {'Windows','Android','IOS','WindowsTouch'} do
 local files,encoded,serial={},{},0
 local function boot()
  local f=require('./support/test_fixture')();require('./support/test_gui_fixture')(f);require('./support/test_physics_fixture')(f)
  require('./support/test_winds_original_fixture')(f,platform=='WindowsTouch' and 'Windows' or platform)
  if platform=='WindowsTouch' then f.services.UserInputService.TouchEnabled=true end
  require('./support/test_async_fixture')(f);require('./support/test_gui_signal_identity_fixture')(f)
  f.services.RunService.Heartbeat=f.signal('RunService.Heartbeat')
  local http=f.services.HttpService
  function http:JSONEncode(v) serial+=1;local k='saved-'..serial;encoded[k]=copy(v);return k end
  function http:JSONDecode(v) return copy(assert(encoded[v])) end
  f.globals.readfile=function(p) return assert(files[p]) end
  f.globals.writefile=function(p,v) files[p]=v end
  f.globals.makefolder=function() end;f.globals.isfolder=function() return true end;f.globals.listfiles=function() return {} end
  local library=require('../luau/sterling_main')(f.runtime)
  return f,library.Context
 end
 local f,c=boot();local card=c.ui.toggles.autoreceive.control.Card
 check(c.ui.options.autoreceivemove.control.Card==card,'mode is inside the existing Auto Receive card')
 check(c.ui.toggles.autoreceiveturn.control.Card==card,'turn prediction is inside the existing Auto Receive card')
 check(c.ui.options.autoreceivemove.Value=='Set' and c.ui.toggles.autoreceiveturn.Value,'new controls have the intended defaults')
 local observed
 c.ui.toggles.autoreceive:OnChanged(function(value) if value then observed=c.ui.options.autoreceivemove.Value end end)
 c.config.apply({options={autoreceivemove='Bump',autoreceivepower=25},toggles={autoreceive=true,autoreceiveturn=false}});f.drain()
 check(observed=='Bump','saved mode is restored before automatic receiving starts')
 local saved=c.config.serialize()
 check(saved.options.autoreceivemove=='Bump' and saved.options.autoreceivepower==25,'mode and Set power are saved separately')
 check(saved.toggles.autoreceiveturn==false,'disabled turn prediction is persisted')
 c.ui.toggles.autoreceive:SetValue(false);c.config.flush();c.unload()
 local _,restored=boot()
 check(restored.ui.options.autoreceivemove.Value=='Bump' and restored.ui.options.autoreceivepower.Value==25,'new session restores Bump selection and retained Set power')
 check(not restored.ui.toggles.autoreceiveturn.Value,'new session restores turn prediction off')
 restored.unload()
end
print('RECEIVE_UI_V67_CHECKS',checks,'MISMATCH',0)
