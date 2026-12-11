local checks=0
local function check(v,m) assert(v,m);checks+=1 end
local function copy(v)
 if type(v)~='table' then return v end
 local out={};for k,x in pairs(v) do out[k]=copy(x) end;return out
end
for _,platform in {'Windows','Android','IOS','WindowsTouch'} do
 local files,encoded,serial={},{},0
 local function boot()
  local f=require('./support/test_fixture')();require('./support/test_gui_fixture')(f);require('./support/test_physics_fixture')(f)
  require('./support/test_winds_original_fixture')(f,platform=='WindowsTouch' and 'Windows' or platform)
  if platform=='WindowsTouch' then f.services.UserInputService.TouchEnabled=true end
  require('./support/test_async_fixture')(f);require('./support/test_gui_signal_identity_fixture')(f)
  f.runtime.game.JobId='ui-server';f.services.RunService.Heartbeat=f.signal('RunService.Heartbeat')
  local http=f.services.HttpService
  function http:JSONEncode(v) serial+=1;local key='saved-'..serial;encoded[key]=copy(v);return key end
  function http:JSONDecode(v) return copy(assert(encoded[v])) end
  f.globals.readfile=function(p) return assert(files[p]) end
  f.globals.writefile=function(p,v) files[p]=v end
  f.globals.makefolder=function() end;f.globals.isfolder=function() return true end;f.globals.listfiles=function() return {} end
  local styles={A={Id='A',DisplayName='Alpha',Rarity='Common'},S={Id='S',DisplayName='Secret Ace',Rarity='Secret'}}
  local content=f.instance('Content','Folder',f.runtime.game:GetService('ReplicatedStorage'))
  f.instance('Style','ModuleScript',content).moduleValue={GetActiveIds=function() return {'A','S'} end,Get=function(_,id) return styles[id] end}
  local library=require('../luau/sterling_main')(f.runtime);f.drain()
  return f,library.Context
 end
 local f,c=boot();local toggle=c.ui.toggles.dataautospin;local targets=c.ui.options.dataautotargets;local search
 for _,control in ipairs(c.ui.window.Controls) do if control.Id=='dataautosearch' then search=control end end
 check(toggle.control.IsHeader and targets.control.Card==toggle.control.Card and search.Card==toggle.control.Card,'all controls share the native Auto Spin card')
 check(targets.control.Config.Multi and not toggle.Value,'targets allow multiple selections and Auto Spin defaults off')
 check(#targets.control.OptionsFrame:GetChildren()>1,'live catalog populates the native dropdown')
 local values={['Alpha [Common]']=true,['Secret Ace [Secret]']=true};targets:SetValue(values)
 search.Input.Text='alpha';search.Input.FocusLost:Fire();f.drain()
 local labels={}
 for _,child in ipairs(targets.control.OptionsFrame:GetChildren()) do if child:IsA('TextButton') then labels[#labels+1]=child.Text end end
 check(#labels==1 and labels[1]=='Alpha [Common]','native search filters the visible target buttons: '..table.concat(labels,', '))
 check(targets.Value['Secret Ace [Secret]'],'search retains a selected hidden target')
 local button
 for _,child in ipairs(targets.control.OptionsFrame:GetChildren()) do if child:IsA('TextButton') then button=child end end
 button.MouseButton1Click:Fire();f.drain()
 check(not targets.Value['Alpha [Common]'] and targets.Value['Secret Ace [Secret]'],'a real filtered click deselects only the visible style')
 button.MouseButton1Click:Fire();f.drain()
 check(targets.Value['Alpha [Common]'] and targets.Value['Secret Ace [Secret]'],'a second filtered click restores it without dropping hidden targets')
 local observed
 toggle:OnChanged(function(value) if value then observed=copy(targets.Value) end end)
 c.config.apply({options={dataautotargets=values},toggles={dataautospin=true}});f.drain()
 check(observed and observed['Alpha [Common]'] and observed['Secret Ace [Secret]'],'targets restore before Auto Spin is enabled')
 local saved=c.config.serialize()
 check(saved.toggles.dataautospin and saved.options.dataautotargets['Secret Ace [Secret]'] and saved.options.dataautosearch==nil,'continuation persists multiple targets and enabled state without the search filter')
 c.config.flush();c.unload()
 local _,restored=boot()
 check(restored.ui.toggles.dataautospin.Value and restored.ui.options.dataautotargets.Value['Alpha [Common]'] and restored.ui.options.dataautotargets.Value['Secret Ace [Secret]'],'new hub session restores enabled Auto Spin and every selected target')
 restored.ui.toggles.dataautospin:SetValue(false);restored.unload()
end
print('SPIN_UI_V68_CHECKS',checks,'MISMATCH',0)
