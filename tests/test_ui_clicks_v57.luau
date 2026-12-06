local checks=0
local function check(value,message) assert(value,message);checks+=1 end
for _,platform in {'Windows','Android','IOS','WindowsTouch'} do
 local f=require('./support/test_fixture')();require('./support/test_gui_fixture')(f);require('./support/test_physics_fixture')(f)
 require('./support/test_winds_original_fixture')(f,platform=='WindowsTouch' and 'Windows' or platform)
 if platform=='WindowsTouch' then f.services.UserInputService.TouchEnabled=true end
 require('./support/test_async_fixture')(f);require('./support/test_gui_signal_identity_fixture')(f)
 local library=require('../luau/sterling_main')(f.runtime);local ctx,w=library.Context,library.Windows[1]
 check(#w.TabList==5 and not w.Tabs.Miscellaneous,'removed tab is absent')
 local before={};for id,option in pairs(ctx.ui.toggles) do before[id]=option.Value end
 for _,id in ipairs({'autoreceive','hitboxenable','maxcharge','sanju','attributesenable','copyavatarenable','notif_master'}) do
  local option=ctx.ui.toggles[id];local control=option.control;local initial=option.Value
  check(control.Button.MouseButton1Click~=control.Button.MouseButton1Click,'test uses distinct event wrappers for '..id)
  control.Button.MouseButton1Click:Fire();check(option.Value~=initial,'one native header click toggles '..id)
  control.Button.MouseButton1Click:Fire();check(option.Value==initial,'second native header click toggles back '..id)
  local button=control.SwitchButton
  check(button and button:IsA('GuiButton') and button.Parent==control.Card.Header.Toggle,'indicator has a real activation target '..id)
  button.MouseButton1Click:Fire();button.Activated:Fire()
  check(option.Value~=initial,'a mouse gesture activates indicator exactly once '..id)
  button.Activated:Fire({UserInputType=f.runtime.Enum.UserInputType.Touch})
  check(option.Value==initial,'a touch gesture activates indicator exactly once '..id)
  for other,value in pairs(before) do check(ctx.ui.toggles[other].Value==value,'click leaves other features unchanged '..id..'/'..other) end
 end
 local jump=ctx.ui.toggles.autocounterjump;local initial=jump.Value
 jump.control.Button.MouseButton1Click:Fire();check(jump.Value~=initial,'derived native checkbox clicks once')
 jump.control.SwitchButton.Activated:Fire();check(jump.Value==initial,'derived indicator clicks once')
 local key=w.MenuKeyControl;key:BeginCapture();f.key('F8')
 check(w.MenuKey=='F8' and not w._capturing,'menu key capture works without event identity lookup')
 f.key('F8');check(not w.Gui.Enabled,'menu key closes')
 f.key('F8');check(w.Gui.Enabled,'menu key opens')
 local c=ctx.ui.toggles.autoreceive.control
 c:BeginCapture();f.key('F9');f.key('F9');check(ctx.ui.toggles.autoreceive.Value,'captured bind toggles once with distinct event wrappers')
 f.key('F9');check(not ctx.ui.toggles.autoreceive.Value,'captured bind toggles off once')
 c:BeginCapture();c.SwitchButton.Activated:Fire()
 check(w._capturing==nil and ctx.ui.toggles.autoreceive.Value,'pointer switch cancels capture and still toggles instead of locking the UI')
 ctx.unload()
 print('V57_CLICK_PLATFORM',platform)
end
print('WINDS_CLICKS_V57_CHECKS',checks,'MISMATCH',0)
