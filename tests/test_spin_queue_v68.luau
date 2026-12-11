local checks=0
local function check(v,m) assert(v,m);checks+=1 end
for _,flag in {'','1'} do
 local f=require('./support/test_fixture')();local c=require('./support/test_feature_fixture')(f)
 local files={['FalseHub/autoload_exec.txt']=flag};local queued={}
 c.env.genv.FALSEHUB_SOURCE='https://raw.githubusercontent.com/jessekkjdda/sterling-remix/main/loader.lua'
 c.env.fs={read=function(p) return assert(files[p],'file missing') end,write=function(p,v) files[p]=v end}
 c.env.queue_on_teleport=function(code) queued[#queued+1]=code end
 c.config={folder='FalseHub',available=function() return true end,writeSetting=function(p,v) files[p]=v;return true end}
 require('../luau/features/configs')(f.runtime)(c)
 local function drain() local p=f.pending;f.pending={};for _,entry in ipairs(p) do entry.callback(table.unpack(entry.args,1,entry.args.n)) end end
 drain();check(c.queueHubOnTeleport(),'one-shot rejoin can use the hub source')
 check(c.queueHubOnTeleport() and #queued==1,'automatic continuation shares one queued script with Autoexec')
 local toggle,source
 for _,item in ipairs(f.controls) do
  if item.config and item.config.text=='Autoexec' then toggle=item end
  if item.config and item.config.text=='Script source (URL or file)' then source=item end
 end
 check(toggle and source,'existing Autoexec controls remain present')
 toggle:fire(false);toggle:fire(true)
 check(#queued==1 and files['FalseHub/autoload_exec.txt']=='1','enabling Autoexec after Auto Spin does not queue duplicate hub loads')
 source:fire('https://example.com/new.lua');toggle:fire(false);toggle:fire(true)
 check(#queued==2 and queued[2]:find('new.lua',1,true),'an explicit different source still queues its new script')
 c.maid:Clean()
end
print('SPIN_QUEUE_V68_CHECKS',checks,'MISMATCH',0)
