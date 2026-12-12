local world=require('./support/auto_spin_fixture')
local checks=0
local function check(value,message)assert(value,message);checks+=1 end
local function setup(seconds)
    local f,c=world();f.select({'S','B'});f.fire('dataautotimeout',true);f.fire('dataautotimeoutseconds',seconds or 60)
    f.runtime.os.time=function()return 1700000000+math.floor(f.time)end
    f.onTeleport=function()f.teleportAt=f.time end
    f.enable()
    for _=1,12 do if f.rolls<10 then f.advance() end end
    check(f.rolls==10 and f.accepted==10,'timeout starts after a strict ten-spin batch')
    check(f.teleports==0 and f.rollbacks==0 and f.ledger().phase=='waiting','completed batch waits before rollback RPC and teleport')
    check(not f.ledger().resume,'waiting alone does not grant a rejoin handoff')
    return f,c,f.time
end
for _,seconds in {30,60,150} do
    local f,c,ended=setup(seconds)
    f.advance(seconds-.1)
    check(f.rolls==10 and f.teleports==0,'no early teleport or eleventh spin at '..seconds..'s')
    f.advance(.2)
    check(f.rollbacks==1 and f.teleports==1 and f.teleportAt>=ended+seconds,'rejoin starts only after requested timeout')
    check(f.ledger().resume and not f.ledger().wait and f.ledger().phase=='teleporting','handoff is written only for actual departure')
    for _=1,5 do f.advance(20) end
    check(f.rolls==10 and f.teleports==1,'waiting/departing cannot duplicate a batch or teleport')
    c.maid:Clean()
end
for _,input in {0,999,0/0} do
    local expected=input~=input and 60 or input==0 and 30 or 150
    local f,c,ended=setup(input)
    check(f.ledger().wait.seconds==expected,'timeout clamps malformed values to a finite supported duration')
    f.advance(expected-.1);check(f.teleports==0,'clamped timeout is honored')
    f.advance(.2);check(f.teleports==1 and f.teleportAt>=ended+expected,'clamped timeout expires once')
    c.maid:Clean()
end
for _,reason in {'manual_stop','late_target','selection_change','slot_change','locked_slot'} do
    local f,c=setup(60)
    f.advance(10)
    if reason=='manual_stop' then f.fire('dataautospin',false)
    elseif reason=='late_target' then f.slots[1]='S'
    elseif reason=='selection_change' then f.select({'A'})
    elseif reason=='slot_change' then f.slot=2;f.slots[2]='A'
    else f.locked[1]=true end
    f.advance(61)
    check(f.teleports==0 and f.rollbacks==0 and f.rolls==10,'cancellation/target/state still protects a waiting batch: '..reason)
    check(not c.ui.toggles.dataautospin.Value and not f.ledger().active and not f.ledger().wait,'waiting checkpoint is cleared: '..reason)
    c.maid:Clean()
end
do
    local f,c=setup(60);f.advance(10);f.fire('dataautotimeout',false);f.advance()
    check(f.teleports==1 and f.rolls==10,'disabling timeout releases only the completed batch')
    c.maid:Clean()
end
do
    local f,c,ended=setup(60);f.advance(20);f.fire('dataautotimeoutseconds',120)
    f.advance(40);check(f.teleports==0 and f.rolls==10,'increasing timeout keeps the original batch anchor')
    f.advance(59.9);check(f.teleports==0,'increased timeout does not expire early')
    f.advance(.2);check(f.teleports==1 and f.teleportAt>=ended+120,'new duration is counted from batch completion')
    c.maid:Clean()
end
do
    local f,c=setup(120);f.advance(40);f.fire('dataautotimeoutseconds',30);f.advance()
    check(f.teleports==1,'shortening below elapsed time releases the completed batch on the next step')
    c.maid:Clean()
end
do
    local a,ac,ended=setup(60);a.advance(20);local shared=a.shared;ac.maid:Clean()
    local b,bc=world(shared,'server-A');b.time=a.time;b.runtime.os.time=function()return 1700000000+math.floor(b.time)end
    b.restore();b.advance(39.9)
    check(b.rolls==0 and b.teleports==0 and b.ledger().count==10,'same-server hub reload preserves the spent batch and remaining timeout')
    b.advance(.2);check(b.teleports==1 and b.rolls==0,'reload cannot reset the full timeout or submit another spin')
    bc.maid:Clean()
end
do
    local a,ac=setup(30);a.advance(30.1);local shared=a.shared
    shared.saved.toggles.dataautospin=false;ac.maid:Clean()
    local b,bc=world(shared,'server-B');b.time=a.time;b.results[2]={'B'};b.restore()
    for _=1,5 do b.advance()end
    check(b.rolls==2 and b.ledger().found=='B' and not bc.ui.toggles.dataautospin.Value,'timeout departure still resumes and stops on any selected result')
    check(bc.ui.toggles.dataautotimeout.Value and bc.ui.options.dataautotimeoutseconds.Value==30,'timeout preference persists across rejoin')
    bc.maid:Clean()
end
do
    local f,c=world();f.api.catalog.refresh()
    c.ui.options.dataautotargets:SetValue({['Secret Ace [Secret]']=true},true)
    f.enable();check(f.rolls==1,'automation reads current UI selection even without a completed callback')
    c.ui.toggles.dataautospin:SetValue(false);f.api.step()
    check(f.rolls==1,'pending off callback cannot permit another spin')
    f.drain();c.maid:Clean()
end
do
    local shared={files={},encoded={},serial=0}
    local a,ac=world(shared,'server-A');a.select({'S','B'});a.enable();for _=1,12 do a.advance()end
    shared.saved.toggles.dataautospin=false;ac.maid:Clean()
    local b,bc=world(shared,'server-B');b.time=a.time;b.styles.S.DisplayName='Secret Ace Updated';b.results[1]={'S'};b.restore()
    for _=1,5 do b.advance()end
    check(b.rolls==1 and b.ledger().found=='S','stable IDs recover a renamed target beside another valid selected style')
    check(bc.ui.options.dataautotargets.Value['Secret Ace Updated [Secret]'] and bc.ui.options.dataautotargets.Value['Beta [Common]'],'recovered labels match the current registry')
    bc.maid:Clean()
end
do
    local f,c=world();f.select({'S','B'});f.enable()
    f.styles.S.DisplayName='Secret Name Updated';f.remotes['StyleService/RE/RefreshStyles'].OnClientEvent:Fire();f.drain()
    check(c.ui.options.dataautotargets.Value['Secret Name Updated [Secret]'] and c.ui.options.dataautotargets.Value['Beta [Common]'],'live registry rename updates labels without changing target IDs')
    f.results[2]={'S'};f.advance()
    check(f.rolls==2 and f.ledger().found=='S','renamed selected style is still detected by ID')
    c.maid:Clean()
end
for _,mode in {'partial_registry','new_selection'}do
    local shared={files={},encoded={},serial=0}
    local a,ac=world(shared,'server-A');a.select({'S','B'});a.enable();for _=1,12 do a.advance()end
    shared.saved.toggles.dataautospin=false
    if mode=='new_selection'then shared.saved.options.dataautotargets={['Godly Ace [Godly]']=true}end
    ac.maid:Clean()
    local b,bc=world(shared,'server-B');b.time=a.time
    if mode=='partial_registry'then
        b.available.S=false;b.restore();for _=1,4 do b.advance()end
        check(b.rolls==0,'partial registry cannot silently discard a selected handoff target')
        b.available.S=true;b.results[1]={'S'};for _=1,5 do b.advance()end
        check(b.rolls==1 and b.ledger().found=='S','the complete restored target set resumes after registration')
    else
        b.results[1]={'G'};b.restore();for _=1,5 do b.advance()end
        check(b.rolls==1 and b.ledger().found=='G','valid changed current selection wins over the old handoff selection')
        check(bc.ui.options.dataautotargets.Value['Godly Ace [Godly]'] and not bc.ui.options.dataautotargets.Value['Beta [Common]'],'recovery does not replace a valid new choice')
    end
    bc.maid:Clean()
end
print('SPIN_TIMEOUT_V75_CHECKS',checks,'MISMATCH',0)
