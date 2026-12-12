local world=require('./support/auto_spin_fixture')
local checks=0
local function check(v,m) assert(v,m);checks+=1 end
do
 local f,c=world();f.select({'S'});f.enable()
 for _=1,35 do f.advance() end
 check(f.accepted==10 and f.rolls==10,'a batch never submits an eleventh accepted spin')
 check(f.rollbacks==1 and f.teleports==1,'ten misses cause exactly one rollback and rejoin')
 check(f.ledger().active and f.ledger().count==10 and f.ledger().phase=='teleporting','continuation is checkpointed before leaving')
 check(f.queued==1 and c.ui.toggles.dataautospin.Value,'resume is queued while the feature remains enabled')
 for _,lucky in ipairs(f.rpcArgs) do check(lucky==true,'only Lucky spins are used') end
 c.maid:Clean()
end
for _,nth in {1,5,10} do
 local f,c=world();f.select({'S','B'});f.results[nth]={'G','S','B'};f.enable()
 for _=1,20 do f.advance() end
 check(f.rolls==nth and f.accepted==nth,'stop immediately on any selected result at spin '..nth)
 check(not c.ui.toggles.dataautospin.Value and not f.ledger().active,'target disables toggle and persistent continuation')
 check(f.ledger().found=='B' and f.rollbacks==0 and f.teleports==0,'a winning tenth spin is never rolled back')
 c.maid:Clean()
end
do
 local f,c=world();f.select({'S'});f.results[1]={'S','G','A'};f.results[2]={'A','S'};f.enable()
 check(f.rolls==1 and c.ui.toggles.dataautospin.Value,'animation filler targets do not cause false success')
 f.advance();check(f.rolls==2 and not c.ui.toggles.dataautospin.Value,'only the final server-sequence ID wins')
 c.maid:Clean()
end
do
 local f,c=world();f.select({'S'});f.slots[2]='S';f.enable()
 check(f.rolls==0 and f.queued==0 and not c.ui.toggles.dataautospin.Value,'already-owned target stops before spending or queuing')
 c.maid:Clean()
end
do
 local shared={files={},encoded={},serial=0}
 local a,ac=world(shared,'server-A');a.select({'S'});a.enable();for _=1,11 do a.advance() end
 check(a.rolls==10 and a.teleports==1,'first lobby completes its bounded batch')
 ac.maid:Clean()
 local b,bc=world(shared,'server-B');b.results[3]={'A','S'};b.restore();for _=1,15 do b.advance() end
 check(b.rolls==3 and not bc.ui.toggles.dataautospin.Value,'new lobby restores targets and continues until success')
 check(a.rolls+b.rolls==13 and b.rollbacks==0,'new server starts a fresh batch without rolling back its winner')
 bc.maid:Clean()
end
for _,condition in {'queue','write','flush','locked','empty_targets','empty_spins'} do
 local f,c=world();if condition~='empty_targets' then f.select({'S'}) end
 if condition=='queue' then f.queueFail=true elseif condition=='write' then f.writeFail=true
 elseif condition=='flush' then f.flushFail=true elseif condition=='locked' then f.locked[1]=true
 elseif condition=='empty_spins' then f.luckySpins=0 end
 f.enable();for _=1,3 do f.advance() end
 check(f.rolls==0 and f.rollbacks==0 and not c.ui.toggles.dataautospin.Value,'preflight failure spends no spins: '..condition)
 c.maid:Clean()
end
do
 local f,c=world();f.select({'S'});f.enable();f.fire('dataautospin',false)
 for _=1,20 do f.advance() end
 check(f.rolls==1 and f.rollbacks==0 and not f.ledger().active,'manual stop prevents further RPCs and rollback')
 c.maid:Clean()
end
do
 local f,c=world();f.select({'S'});f.enable();f.slot=2;f.slots[2]='A';f.advance()
 check(f.rolls==1 and not c.ui.toggles.dataautospin.Value,'slot changes stop the loop')
 c.maid:Clean()
end
do
 local f,c=world();f.select({'S'});f.luckySpins=3;f.enable();for _=1,15 do f.advance() end
 check(f.rolls==3 and f.rollbacks==1 and f.teleports==1,'an exhausted smaller balance ends the batch without exceeding ten')
 c.maid:Clean()
end
do
 local f,c=world();f.select({'S'});f.results[1]='too fast';f.results[3]={'S'};f.enable();for _=1,15 do f.advance() end
 check(f.rolls==3 and f.accepted==2 and f.ledger().count==2,'rejected RPCs do not count as consumed spins')
 check(not c.ui.toggles.dataautospin.Value and f.rollbacks==0,'success after a retry still stops correctly')
 c.maid:Clean()
end
do
 local f,c=world();f.select({'S'});f.onRoll=function() return true,{} end;f.enable();for _=1,20 do f.advance() end
 check(f.rolls==1 and f.rollbacks==0 and not c.ui.toggles.dataautospin.Value,'ambiguous success stops without discarding an unknown result')
 c.maid:Clean()
end
for _,consumed in {false,true} do
 local f,c=world();f.select({'S'})
 local state={version=1,active=true,job='server-A',place=123,count=3,spinType='Lucky',pending=true,balanceBefore=100,beforeId='A',phase='rolling'}
 c.env.fs.write('FalseHub/style_auto_spin.json',c.S.HttpService:JSONEncode(state))
 if consumed then f.luckySpins=99 end
 f.enable();for _=1,20 do f.advance() end
 check(consumed and f.rolls==7 or not consumed and f.rolls==0,'same-server pending checkpoint cannot create an eleventh spin')
 check(consumed and f.rollbacks==1 or not consumed and f.rollbacks==0,'uncertain pending RPC does not trigger rollback')
 c.maid:Clean()
end
do
 local f,c=world();f.select({'S'});f.enable();for _=1,12 do f.advance() end
 c.S.TeleportService.TeleportInitFailed:Fire(c.LP,nil,'test failure')
 check(not c.ui.toggles.dataautospin.Value and not f.ledger().active,'teleport failure disables automatic retries')
 c.maid:Clean()
end
do
 local shared={files={},encoded={},serial=0}
 local a,ac=world(shared,'server-A');a.select({'S'});a.enable();for _=1,12 do a.advance() end;ac.maid:Clean()
 local b,bc=world(shared,'server-A');b.restore();for _=1,15 do b.advance() end
 check(b.rolls==0 and b.rollbacks==0 and not bc.ui.toggles.dataautospin.Value,'returning to the same server cannot create a rollback/rejoin storm')
 bc.maid:Clean()
end
print('AUTO_SPIN_V68_CHECKS',checks,'MISMATCH',0)
