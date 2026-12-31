local fixture=require('./support/receive_fixture')
local initialize=require('../luau/features/autoreceive')
local native=require('../luau/features/receive_native')
local layout=require('../luau/ui/winds_control_layout')
local checks=0
local function check(v,m) assert(v,m);checks+=1 end
local function world()
 local f,c=fixture();local r=f.runtime
 f.bump={Offset=r.CFrame.new(0,-1,-4),Size=r.Vector3.new(10,6,8),Custom={}}
 local get=f.nativeHitbox.get
 f.nativeHitbox.get=function(spec)
  if spec.MoveId=='Bump' then f.lastDefinitionRequest=spec;return f.bump end
  return get(spec)
 end
 f.model,f.part=f.ball(1)
 return f,c
end
for _,power in {0,1,25,100} do
 local f,c=world();local r=f.runtime;initialize(r)(c);f.fire('autoreceivetrigger','Hitbox')
 check(c.ui.options.autoreceivemove.Value=='Set' and c.ui.toggles.autoreceiveturn.Value,'Set and short turn prediction are defaults')
 f.fire('autoreceivepower',power);f.fire('autoreceivemove','Bump')
 f.place(f.part,r.Vector3.new(4.5,2,-14));f.fire('autoreceive',true);f.frame()
 check(#f.sent==1 and f.sent[1].Move=='Bump' and f.sent[1].Charge==0,'Bump uses zero native charge regardless of Set slider')
 check(f.registrations[1].Move=='Bump' and f.registrations[1].Charge==0,'Bump server key is also registered at minimum charge')
 check(f.lastDefinitionRequest.MoveId=='Bump','Bump uses its own registry definition')
 f.fire('autoreceivemove','Set');f.place(f.part,r.Vector3.new(0,3,-13));f.hit(f.red,f.enemy);f.frame()
 check(#f.sent==2 and f.sent[2].Move=='Set' and f.sent[2].Charge==power/100,'returning to Set restores the previous slider value')
 check(c.ui.options.autoreceivepower.Value==power,'mode switch never rewrites saved Set power')
 f.controller:DoMove({ActionName='Bump'})
 check(f.sent[#f.sent].Charge==f.manualCharge,'manual Bump retains its own native charge')
 c.maid:Clean();f.progress()
end
do
 local f,c=world();initialize(f.runtime)(c);f.fire('autoreceivetrigger','Hitbox');f.delayDispatch=true
 f.fire('autoreceive',true);f.frame();check(#f.queuedActions==1,'Set action can still be queued')
 f.fire('autoreceivemove','Bump');f.frame();f.dispatch()
 check(#f.sent==1 and f.sent[1].Move=='Bump' and f.sent[1].Charge==0,'mode switch cancels the queued old action before registration')
 check(#f.registrations==1 and f.registrations[1].Move=='Bump','old Set cannot register a key for the new mode')
 c.maid:Clean();f.progress()
end
do
 local f,c=world();local r=f.runtime;f.delayConstruction=true
 f.place(f.part,r.Vector3.new(4.5,2,-14))
 local adapter=native(r)(c);adapter.move='Bump'
 local ticket=adapter.begin(c.LP.Character,f.model,1,function() return true end)
 check(ticket.move=='Bump' and ticket.charge==0,'move and charge are captured in each ticket')
 adapter.move='Set';f.delayConstruction=false;f.progress()
 check(#f.sent==1 and f.sent[1].Move=='Bump' and f.sent[1].Charge==0,'later mutable selection cannot reinterpret a pending Bump ticket')
 check(f.lastDefinitionRequest.MoveId=='Bump','pending Bump retains its geometry after selection changes')
 adapter.close();c.maid:Clean();f.progress()
end
for _,flag in {'busy','stunned','serving','jumping','cooldown','playing'} do
 local f,c=world();initialize(f.runtime)(c);f.fire('autoreceivetrigger','Hitbox');f.fire('autoreceivemove','Bump')
 f.flags[flag]=flag~='playing';f.fire('autoreceive',true);f.frame()
 check(#f.sent==0,'Bump preserves native state gate: '..flag)
 f.flags[flag]=not f.flags[flag];f.frame()
 check(#f.sent==1 and f.sent[1].Charge==0,'Bump recovers at minimum power after native state gate')
 c.maid:Clean();f.progress()
end
for _,id in {'autoreceivepower','autoreceivemove','autoreceiveturn'} do
 check(layout.Parents[id].id=='autoreceive','new controls are nested inside the existing Auto Receive card')
end
print('RECEIVE_MODES_V67_CHECKS',checks,'MISMATCH',0)
