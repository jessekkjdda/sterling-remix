-- Public, authored UI/config tests; file transport is isolated in memory.
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local function copy(value)
 if type(value)~='table' then return value end
 local result={};for key,item in pairs(value) do result[key]=copy(item) end;return result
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
  function http:JSONEncode(value) serial+=1;local key='encoded-'..serial;encoded[key]=copy(value);return key end
  function http:JSONDecode(value) assert(encoded[value],'unknown encoded state');return copy(encoded[value]) end
  f.globals.readfile=function(path) assert(files[path],'file missing');return files[path] end
  f.globals.writefile=function(path,value) files[path]=value end
  f.globals.makefolder=function() end;f.globals.isfolder=function() return true end
  f.globals.listfiles=function() return {} end
  local library=require('../luau/sterling_main')(f.runtime)
  return f,library.Context
 end
 local f,ctx=boot();local option=ctx.ui.options.autoreceivepower;local control=option.control
 check(control.Kind=='Slider' and control.Card==ctx.ui.toggles.autoreceive.control.Card,'receive power belongs to Auto Receive card')
 check(control.Config.range[1]==0 and control.Config.range[2]==100 and control.Config.increment==1,'power range is 0..100 percent')
 check(option.Value==100,'new installations default to full native charge')
 option:SetValue(0);check(option.Value==0 and control.ValueLabel.Text=='0','zero is selectable and visible')
 check(ctx.config.serialize().options.autoreceivepower==0,'serialization preserves zero')
 local observed
 ctx.ui.toggles.autoreceive:OnChanged(function(enabled) if enabled then observed=option.Value end end)
 option:SetValue(100)
 check(ctx.config.apply({options={autoreceivepower=0},toggles={autoreceive=true}}),'saved state applies')
 f.drain()
 check(observed==0,'power is restored before enabling Auto Receive')
 ctx.ui.toggles.autoreceive:SetValue(false)
 option:SetValue(-50);check(option.Value==0,'lower bound clamps')
 option:SetValue(200);check(option.Value==100,'upper bound clamps')
 -- Physical input must target the visible, expanded card; hidden controls reject new drags.
 ctx.ui.window:SetVisible(true);ctx.ui.window:SelectTab('Main')
 ctx.ui.toggles.autoreceive:SetValue(true);f.drain()
 control.Track.AbsolutePosition=f.runtime.Vector2.new(100,0);control.Track.AbsoluteSize=f.runtime.Vector2.new(200,10)
 local touch={UserInputType=f.runtime.Enum.UserInputType.Touch,Position=f.runtime.Vector2.new(150,0)}
 control.Frame.InputBegan:Fire(touch);check(option.Value==25,'touch starts at chosen percent')
 touch.Position=f.runtime.Vector2.new(250,0);f.services.UserInputService.InputChanged:Fire(touch)
 check(option.Value==75,'touch drag updates percent')
 f.services.UserInputService.InputEnded:Fire(touch)
 touch.Position=f.runtime.Vector2.new(100,0);f.services.UserInputService.InputChanged:Fire(touch)
 check(option.Value==75,'ended touch stops editing')
 ctx.ui.toggles.autoreceive:SetValue(false)
 option:SetValue(0);check(ctx.config.flush(),'zero can be saved')
 check(encoded[files[ctx.config.stateFile]].options.autoreceivepower==0,'saved file retains zero')
 ctx.unload()
 local _,restored=boot()
 check(restored.ui.options.autoreceivepower.Value==0,'new session restores zero from file')
 check(restored.config.status().restored,'config reports successful restore')
 restored.ui.options.autoreceivepower:SetValue(100);restored.unload()
 local _,maximum=boot()
 check(maximum.ui.options.autoreceivepower.Value==100,'new session restores maximum')
 maximum.unload();print('V60_POWER_UI_PLATFORM',platform)
end
print('RECEIVE_POWER_UI_V60_CHECKS',checks,'MISMATCH',0)
