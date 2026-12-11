local checks=0
local function check(v,m) assert(v,m);checks+=1 end
for _,reject in {false,true} do
 local f=require('./support/test_fixture')();local c=require('./support/test_feature_fixture')(f)
 local calls,teleports={},0
 local remote=f.instance('UpdateKeybind','RemoteFunction',c.S.ReplicatedStorage)
 function remote:InvokeServer(...) calls[#calls+1]=table.pack(...);if reject then error('native rejection') end end
 f.remotes['SettingsService/RF/UpdateKeybind']=remote
 function c.S.TeleportService:Teleport(place) check(place==f.runtime.game.PlaceId,'rollback rejoins the current place');teleports+=1 end
 require('../luau/features/data')(f.runtime)(c)
 local button
 for _,item in ipairs(f.controls) do if item.kind=='Button' and item.config.label=='Data Rollback' then button=item end end
 button.config.callback();check(#calls==0 and teleports==0,'first manual press still only confirms')
 f.time+=6;button.config.callback();check(#calls==0,'expired confirmation needs a new confirmation')
 button.config.callback()
 local args=assert(calls[1]);check(args.n==3 and args[1]=='MouseButton1' and args[2]==true and args[3]=='Spike'..string.char(143),'the working rollback payload is preserved byte for byte')
 check(teleports==1 and not c.ui.toggles.dataautospin.Value,'manual rollback still rejoins after the RPC result and disables Auto Spin')
 c.maid:Clean()
end
print('DATA_ROLLBACK_V68_CHECKS',checks,'MISMATCH',0)
