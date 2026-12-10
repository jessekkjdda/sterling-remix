local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local function same(a,b) return math.abs(a.R-b.R)<1e-6 and math.abs(a.G-b.G)<1e-6 and math.abs(a.B-b.B)<1e-6 end
local create=require('../luau/features/shift_indicator')
local function fixture(deferred)
 local f=require('./support/test_fixture')();local c=require('./support/test_feature_fixture')(f)
 local r=f.runtime;f.ctx=c;f.white=r.Color3.new(1,1,1);f.blue=r.Color3.fromRGB(0,166,255)
 f.native=false;f.nativeWrites=0;f.queue={};f.imageWrites=0
 local controller={Enabled=function() return f.native end,Set=function() f.nativeWrites+=1;error('indicator must not set native lock') end}
 f.controllers.MouseLockController=controller;f.nativeController=controller
 function f.flush()
  local turns=0
  while #f.queue>0 do
   turns+=1;assert(turns<50,'property observer recursion')
   local pending=f.queue;f.queue={};for _,signal in ipairs(pending) do signal:Fire() end
  end
 end
 function f.button(parent,name,color)
  local button=r.Instance.new('ImageButton',parent);button.Name=name or 'MouseLockComputer'
  button.AncestryChanged=f.signal('button.AncestryChanged')
  local key=f.instance('Key','ImageLabel',button);local icon=f.instance('Icon','ImageLabel',button)
  key.Image='key-art';icon.Image='lock-art';key.ImageColor3=f.white;icon.ImageColor3=f.white
  button.Image='native-art';button.ImageTransparency=.1;button.Visible=true;button.Active=true
  button.Size=r.UDim2.fromOffset(75,60);button.Position=r.UDim2.fromScale(.95,.92)
  local value=color or f.white;local original=getmetatable(button).__index
  setmetatable(button,{__index=function(self,k)
   if k=='ImageColor3' then return value end
   return original(self,k)
  end,__newindex=function(self,k,nextValue)
   if k~='ImageColor3' then rawset(self,k,nextValue);return end
   if same(value,nextValue) then return end
   value=nextValue;f.imageWrites+=1
   local signal=self:GetPropertyChangedSignal('ImageColor3')
   if deferred then f.queue[#f.queue+1]=signal else signal:Fire() end
  end})
  return button,key,icon
 end
 function f.hud(parent)
  local interface=f.instance('Interface','ScreenGui',parent or c.LP.PlayerGui)
  local game=f.instance('Game','Frame',interface);f.instance('InGameActionsBar','Frame',game)
  local desktop,key,icon=f.button(game);local touch=f.button(game,'MouseLock')
  return {interface=interface,game=game,desktop=desktop,touch=touch,key=key,icon=icon}
 end
 function f.frame(delta) f.time+=delta or 1.1;c.S.RunService.Heartbeat:Fire(delta or 1.1);f.flush() end
 f.indicator=create(r)(c)
 return f
end
for _,deferred in {false,true} do
 local f=fixture(deferred);local c=f.ctx;local hud=f.hud();local desktop,touch=hud.desktop,hud.touch
 local camera={marker='native-camera'};c.S.Workspace.CurrentCamera=camera
 local humanoid={CameraOffset='native-offset'};c.LP.Character={Humanoid=humanoid}
 local getter=f.nativeController.Enabled;local clicked=0;desktop.Activated:Connect(function() clicked+=1 end)
 local size,position=desktop.Size,desktop.Position
 check(same(desktop.ImageColor3,f.white),'disabled creation leaves native color alone')
 f.indicator.SetEnabled(true);f.flush()
 check(same(desktop.ImageColor3,f.blue) and same(touch.ImageColor3,f.blue),'desktop and touch artwork become blue')
 check(desktop.Size==size and desktop.Position==position and desktop.Image=='native-art','layout and artwork remain native')
 check(desktop.Visible and desktop.Active and desktop.ImageTransparency==.1,'visibility and interaction props remain native')
 check(hud.key.Image=='key-art' and hud.icon.Image=='lock-art' and same(hud.icon.ImageColor3,f.white),'Key and Icon children remain unchanged')
 desktop.Activated:Fire();check(clicked==1,'native button handler remains connected')
 check(f.native==false and f.nativeWrites==0 and f.nativeController.Enabled==getter,'preview does not enable or wrap native lock')
 check(c.S.Workspace.CurrentCamera==camera and humanoid.CameraOffset=='native-offset','preview never rewrites camera state')
 local red=f.runtime.Color3.fromRGB(170,40,60)
 desktop.ImageColor3=red;f.flush();check(same(desktop.ImageColor3,f.blue),'native reactive recoloring remains visually overridden')
 local writes=f.imageWrites;f.flush();f.frame(.1)
 check(f.imageWrites==writes,'own blue notifications never create a feedback loop')
 -- Same-value native blue produces no property event, so restore reads Enabled.
 f.native=true;desktop.ImageColor3=f.blue;touch.ImageColor3=f.blue;f.flush()
 f.indicator.SetEnabled(false);f.flush()
 check(same(desktop.ImageColor3,f.blue) and same(touch.ImageColor3,f.blue),'disable preserves current native-on blue despite same-value write')
 f.native=false;desktop.ImageColor3=f.white;touch.ImageColor3=f.white;f.flush()
 f.indicator.SetEnabled(true);f.flush();f.indicator.SetEnabled(false);f.flush()
 check(same(desktop.ImageColor3,f.white) and same(touch.ImageColor3,f.white),'disable restores native-off white')
 desktop.ImageColor3=red;f.flush();check(same(desktop.ImageColor3,red),'disabled listeners no longer repaint')
 f.indicator.SetEnabled(true);f.flush();c.maid:Clean();f.flush()
 check(same(desktop.ImageColor3,f.white) and f.nativeWrites==0,'unload restores native color without changing lock')
 f.indicator.SetEnabled(true);f.frame();check(same(desktop.ImageColor3,f.white),'destroyed indicator cannot reactivate')
end
do
 local f=fixture();local c=f.ctx;f.controllers.MouseLockController=nil
 local hud=f.hud();local custom=f.runtime.Color3.fromRGB(80,110,140)
 hud.desktop.ImageColor3=custom;f.indicator.SetEnabled(true)
 f.indicator.SetEnabled(false);check(same(hud.desktop.ImageColor3,custom),'missing source restores captured color')
 f.indicator.SetEnabled(true);local newer=f.runtime.Color3.fromRGB(140,110,80)
 hud.desktop.ImageColor3=newer;check(same(hud.desktop.ImageColor3,f.blue),'fallback tracks reactive native color before repaint')
 f.indicator.SetEnabled(false);check(same(hud.desktop.ImageColor3,newer),'fallback restores latest observed native color')
 f.nativeController.Enabled=function() error('source unavailable') end;f.controllers.MouseLockController=f.nativeController
 f.indicator.SetEnabled(true);f.indicator.Destroy();check(same(hud.desktop.ImageColor3,newer),'source error safely falls back to captured color')
 c.maid:Clean()
end
do
 local f=fixture();local c=f.ctx;local hud=f.hud()
 local otherGui=f.instance('OtherGui','ScreenGui',c.LP.PlayerGui);local otherGame=f.instance('Game','Frame',otherGui)
 f.instance('InGameActionsBar','Frame',otherGame);local wrongGui=f.button(otherGame)
 local outer=f.instance('Nested','Frame',hud.game);local nested=f.button(outer)
 local wrongName=f.button(hud.game,'OtherButton')
 local wrongClass=f.instance('MouseLock','ImageLabel',hud.game);wrongClass.ImageColor3=f.white
 local missingKey=f.button(hud.game);missingKey:FindFirstChild('Key').Parent=nil
 local badGame=f.instance('Game','Frame',hud.interface);local missingActions=f.button(badGame)
 f.indicator.SetEnabled(true)
 for _,button in {wrongGui,nested,wrongName,wrongClass,missingKey,missingActions} do
  check(same(button.ImageColor3,f.white),'same-name unrelated artwork is excluded')
 end
 local late=f.button(hud.game,'MouseLock');c.LP.PlayerGui.DescendantAdded:Fire(late)
 check(same(late.ImageColor3,f.blue),'new complete native button is found immediately')
 local parent=late.Parent;late.Parent=otherGame;late.AncestryChanged:Fire()
 check(same(late.ImageColor3,f.white),'reparenting out of the native HUD releases override')
 late.Parent=parent;c.LP.PlayerGui.DescendantAdded:Fire(late)
 check(same(late.ImageColor3,f.blue),'button reentering native HUD can be tracked again')
 late.Name='Renamed';late:GetPropertyChangedSignal('Name'):Fire()
 check(same(late.ImageColor3,f.white),'renaming away from native target restores color')
 hud.game.Parent=otherGui;hud.desktop.AncestryChanged:Fire();hud.touch.AncestryChanged:Fire()
 check(same(hud.desktop.ImageColor3,f.white) and same(hud.touch.ImageColor3,f.white),'ancestor reparent cleanup releases both buttons')
 c.maid:Clean()
end
do
 local f=fixture();local c=f.ctx;local old=f.hud();f.indicator.SetEnabled(true)
 local oldGui=c.LP.PlayerGui;oldGui.Parent=nil
 local newGui=f.instance('PlayerGui','PlayerGui',c.LP);c.LP.PlayerGui=newGui
 local newest=f.hud(newGui);f.frame()
 check(same(old.desktop.ImageColor3,f.white),'PlayerGui replacement restores old artwork')
 check(same(newest.desktop.ImageColor3,f.blue),'PlayerGui replacement discovers new artwork')
 old.desktop.ImageColor3=f.runtime.Color3.fromRGB(120,10,10)
 check(not same(old.desktop.ImageColor3,f.blue),'old GUI listeners are disconnected')
 newest.desktop.Parent=nil;newest.desktop.AncestryChanged:Fire()
 check(same(newest.desktop.ImageColor3,f.white),'unparented retained button also restores its native color')
 f.indicator.SetEnabled(false);check(same(newest.touch.ImageColor3,f.white),'destroyed target does not prevent other cleanup')
 c.maid:Clean()
end
do
 local f=fixture();local c=f.ctx;local original=c.LP.PlayerGui;original.Parent=nil;c.LP.PlayerGui=nil
 f.indicator.SetEnabled(true);f.frame()
 local gui=f.instance('PlayerGui','PlayerGui',c.LP);c.LP.PlayerGui=gui;local hud=f.hud(gui);f.frame()
 check(same(hud.desktop.ImageColor3,f.blue),'missing PlayerGui recovers without waits')
 f.indicator.Destroy();f.indicator.Destroy();check(same(hud.desktop.ImageColor3,f.white),'Destroy is idempotent')
 c.maid:Clean()
end
print('SHIFT_INDICATOR_V66_CHECKS',checks,'MISMATCH',0)
