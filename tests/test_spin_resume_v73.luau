local world=require('./support/auto_spin_fixture')
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local function firstBatch(abrupt)
    local shared={files={},encoded={},serial=0}
    local a,c=world(shared,'server-A');a.select({'S','B'})
    if abrupt then a.onTeleport=function() c.unloaded=true;c.maid:Clean() end end
    a.enable();for _=1,12 do a.advance() end
    local record=a.ledger()
    check(a.rolls==10 and a.teleports==1 and record.active,'first server completes exactly ten Lucky spins')
    check(record.resume and #record.resume.targets==2 and record.resume.targets[1]=='B' and record.resume.targets[2]=='S','own checkpoint stores stable target IDs before rejoin')
    check(record.phase==(abrupt and 'rollback' or 'teleporting'),'checkpoint survives both immediate unload and normal return')
    shared.saved.toggles.dataautospin=false -- Reproduce the user report: targets retained, toggle off.
    if not abrupt then c.maid:Clean() end
    return shared,a.time,record
end
local function nextServer(shared,time,job)
    local b,c=world(shared,job or 'server-B');b.time=time;b.restore();return b,c
end
for _,abrupt in ipairs({false,true}) do
    local shared,time=firstBatch(abrupt);local b,c=nextServer(shared,time)
    check(not c.ui.toggles.dataautospin.Value and c.ui.options.dataautotargets.Value['Secret Ace [Secret]'],'new lobby starts with the reported off flag and retained selection')
    b.results[3]={'S'};for _=1,12 do b.advance() end
    check(b.rolls==3 and not c.ui.toggles.dataautospin.Value and b.ledger().found=='S','checkpoint re-enables after rejoin and still stops at the target')
    check(not b.ledger().resume and b.rollbacks==0,'handoff is consumed; winning batch does not rollback')
    for _=1,5 do b.advance() end
    check(b.rolls==3,'a consumed continuation cannot rearm itself')
    c.maid:Clean()
end
do
    local shared,time=firstBatch();local b,c=nextServer(shared,time)
    for _=1,15 do b.advance() end
    check(b.rolls==10 and b.teleports==1 and b.ledger().resume,'a resumed miss batch creates a fresh handoff')
    shared.saved.toggles.dataautospin=false;c.maid:Clean()
    local d,dc=nextServer(shared,b.time,'server-C');d.results[1]={'B'}
    for _=1,5 do d.advance() end
    check(d.rolls==1 and d.ledger().found=='B' and not dc.ui.toggles.dataautospin.Value,'second rejoin resumes again and accepts any selected target')
    dc.maid:Clean()
end
do
    local shared,time=firstBatch();shared.saved.options.dataautotargets={}
    local b,c=nextServer(shared,time);b.results[1]={'B'}
    for _=1,5 do b.advance() end
    check(c.ui.options.dataautotargets.Value['Beta [Common]'] and c.ui.options.dataautotargets.Value['Secret Ace [Secret]'],'target IDs recover a missing selection without replacing other options')
    check(b.rolls==1 and b.ledger().found=='B','recovered selection is applied before the auto toggle starts')
    c.maid:Clean()
end
do
    local shared,time=firstBatch();local b,c=nextServer(shared,time)
    c.ui.group('Main','Other test feature','Left'):AddToggle('otherfeature',{default=true})
    c.ui.group('Main','Other test feature','Left'):AddInput('otheroption',{default='preserve me'})
    c.config.applying=true;c.env.genv.FALSEHUB_BOOTING=1
    b.advance();check(not c.ui.toggles.dataautospin.Value and b.rolls==0,'resume waits for general config and hub boot')
    c.config.applying=false;b.advance();check(not c.ui.toggles.dataautospin.Value,'boot barrier is independent from config application')
    c.env.genv.FALSEHUB_BOOTING=nil;b.advance()
    check(c.ui.toggles.dataautospin.Value and c.ui.toggles.otherfeature.Value and c.ui.options.otheroption.Value=='preserve me','only Auto Spin is re-enabled after both barriers')
    b.fire('dataautospin',false);local count=b.rolls
    for _=1,20 do b.advance() end
    check(b.rolls==count and b.teleports==0 and not b.ledger().resume and not b.ledger().active,'manual stop clears continuation and prevents later re-enabling')
    c.maid:Clean()
end
do
    local shared,time=firstBatch();local b,c=nextServer(shared,time);b.available={}
    for _=1,4 do b.advance() end
    check(not c.ui.toggles.dataautospin.Value and b.rolls==0 and b.ledger().resume,'empty early registry does not consume or cancel a valid continuation')
    b.available={A=true,B=true,S=true};b.results[1]={'S'}
    for _=1,5 do b.advance() end
    check(b.rolls==1 and b.ledger().found=='S','continuation waits for the selected styles to load')
    c.maid:Clean()
end
do
    local shared,time=firstBatch();local b,c=nextServer(shared,time);b.slots[2]='S'
    for _=1,5 do b.advance() end
    check(b.rolls==0 and b.ledger().found=='S' and not c.ui.toggles.dataautospin.Value,'already-owned target stops before spending after rejoin')
    c.maid:Clean()
end
for _,condition in ipairs({'inactive','found','pending','wrong_place','wrong_user','same_server','expired','no_marker','bad_count'}) do
    local shared,time,record=firstBatch()
    if condition=='inactive' then record.active=false
    elseif condition=='found' then record.active=false;record.phase='found';record.found='S'
    elseif condition=='pending' then record.pending=true
    elseif condition=='wrong_place' then record.place=999
    elseif condition=='wrong_user' then record.resume.user=999
    elseif condition=='expired' then record.resume.at-=3601
    elseif condition=='no_marker' then record.resume=nil
    elseif condition=='bad_count' then record.count=11 end
    local b,c=world(shared,condition=='same_server' and 'server-A' or 'server-B');b.time=time
    c.env.fs.write('FalseHub/style_auto_spin.json',c.S.HttpService:JSONEncode(record));b.restore()
    for _=1,5 do b.advance() end
    check(b.rolls==0 and b.teleports==0 and not c.ui.toggles.dataautospin.Value,'does not revive an invalid or stopped continuation: '..condition)
    c.maid:Clean()
end
do
    local f,c=world();for _=1,8 do f.advance() end
    check(f.rolls==0 and not c.ui.toggles.dataautospin.Value,'ordinary saved-off sessions without a handoff remain off')
    c.maid:Clean()
end
do
    local f,c=world();f.select({'S'});f.onTeleport=function() c.S.TeleportService.TeleportInitFailed:Fire(c.LP,nil,'immediate failure') end
    f.enable();for _=1,15 do f.advance() end
    check(not c.ui.toggles.dataautospin.Value and not f.ledger().active and not f.ledger().resume,'failure during the actual teleport clears the prewritten marker')
    c.maid:Clean()
end
print('SPIN_RESUME_V73_CHECKS',checks,'MISMATCH',0)
