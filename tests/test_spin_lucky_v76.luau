local world=require('./support/auto_spin_fixture')
local checks,worlds=0,0
local function check(value,message)assert(value,message);checks+=1 end
local function advance(f,n)for _=1,n or 20 do f.advance()end end
for _,winner in {'B','S'}do
for nth=1,10 do
for _,timeout in {false,true}do
    worlds+=1
    local f,c=world();f.select({'B','S'});f.fire('dataautotimeout',timeout)
    f.controller.Spins=function()error('regular balance must never be read')end
    f.onRoll=function(n)
        f.accepted+=1;f.luckySpins-=1
        -- The replicated style intentionally lags the response. Animation filler
        -- includes both targets even on a losing result.
        return true,{'B','S',n==nth and winner or 'A'}
    end
    f.enable();advance(f,20)
    check(f.rolls==nth and f.accepted==nth,'winning RPC stops at every position, including the tenth')
    check(f.spins==100 and f.luckySpins==100-nth,'only Lucky balance is consumed')
    for _,flag in ipairs(f.rpcArgs)do check(flag==true,'every request explicitly asks for Lucky')end
    local record=f.ledger()
    check(record.spinType=='Lucky' and record.found==winner and record.foundSource=='server_result','exact final ID wins without waiting for profile replication')
    check(not record.active and not record.pending and not record.resume and not record.wait,'win clears pending, countdown and continuation')
    check(not c.ui.toggles.dataautospin.Value and f.rollbacks==0 and f.teleports==0,'win turns off and cannot enter rollback/rejoin')
    advance(f,10);check(f.rolls==nth,'further heartbeats cannot submit another request after a win')
    c.maid:Clean()
end end end
do
    local f,c=world();f.select({'S'});f.spins=999;f.luckySpins=0;f.enable();advance(f,3)
    check(f.rolls==0 and f.rollbacks==0 and not c.ui.toggles.dataautospin.Value,'regular stock cannot substitute for empty Lucky balance')
    c.maid:Clean()
end
do
    local f,c=world();f.select({'S'});f.spins=0;f.results[1]={'S'};f.enable()
    check(f.rolls==1 and f.ledger().found=='S' and f.spins==0 and f.luckySpins==99,'Lucky works even with zero regular spins')
    c.maid:Clean()
end
for _,shape in {'empty','nil','sparse','metadata','bad_entry','unknown'}do
    local f,c=world();f.select({'S'})
    f.onRoll=function()
        f.luckySpins-=1
        if shape=='empty'then return true,{}
        elseif shape=='nil'then return true,nil
        elseif shape=='sparse'then return true,{[1]='A',[3]='S'}
        elseif shape=='metadata'then return true,{[1]='A',result='S'}
        elseif shape=='bad_entry'then return true,{'A',{Id='S'}}
        else return true,{'unregistered-id'}end
    end
    f.enable();advance(f,25)
    check(f.rolls==1 and f.rollbacks==0 and f.teleports==0,'ambiguous/unknown result fails closed: '..shape)
    check(not c.ui.toggles.dataautospin.Value and not f.ledger().active,'ambiguous result cannot continue: '..shape)
    c.maid:Clean()
end
for _,source in {'owned','native_pending'}do
    local f,c=world();f.select({'S'})
    if source=='owned'then f.slots[2]='S'
    else f.controller.PendingRoll=function()return {Slot=1,Name='S'}end end
    f.enable();advance(f,3)
    check(f.rolls==0 and f.ledger().found=='S' and f.rollbacks==0,'target already reported by game prevents spending: '..source)
    c.maid:Clean()
end
do
    local f,c=world();f.select({'S'})
    f.onRoll=function()
        f.luckySpins-=1;f.select({'B'})
        return true,{'A','S'}
    end
    f.enable();advance(f,10)
    check(f.rolls==1 and f.ledger().found=='S' and f.rollbacks==0,'request-time targets remain protected if selection changes during an RPC')
    c.maid:Clean()
end
for _,failure in {'reentrant_save','write_failure'}do
    local f,c=world();f.select({'S'})
    f.onRoll=function()f.luckySpins-=1;if failure=='write_failure'then f.writeFail=true end;return true,{'A','S'}end
    local write=c.env.fs.write;local fired=false
    c.env.fs.write=function(path,body)
        local record=c.S.HttpService:JSONDecode(body)
        if record.lastResult=='S'and not fired then fired=true;f.time+=1;f.api.step()end
        return write(path,body)
    end
    f.enable();advance(f,20)
    check(f.rolls==1 and f.rollbacks==0 and f.teleports==0 and not c.ui.toggles.dataautospin.Value,'win disables action before persistence/reentrant work: '..failure)
    c.maid:Clean()
end
do
    local f,c=world();f.select({'S'});local entered=false
    f.onRoll=function()
        if not entered then entered=true;f.time+=1;f.api.step()end
        f.luckySpins-=1;return true,{'S'}
    end
    f.enable();advance(f,5)
    check(f.rolls==1 and f.ledger().found=='S','an in-flight invocation cannot be reentered by Heartbeat')
    c.maid:Clean()
end
for _,moment in {'before_rollback','inside_rollback','timeout'}do
    local f,c=world();f.select({'S'});if moment=='timeout'then f.fire('dataautotimeout',true)end
    if moment=='before_rollback'then
        local write=c.env.fs.write;local injected=false
        c.env.fs.write=function(path,body)
            local record=c.S.HttpService:JSONDecode(body)
            if record.resume and not injected then injected=true;f.slots[1]='S'end
            return write(path,body)
        end
    elseif moment=='inside_rollback'then f.onRollback=function()f.slots[1]='S'end end
    f.enable();for _=1,12 do if f.rolls<10 then f.advance()end end
    if moment=='timeout'then f.slots[1]='S'end
    advance(f,20)
    check(f.rolls==10 and f.ledger().found=='S' and f.teleports==0,'late target cancels continuation: '..moment)
    check(not f.ledger().resume and not c.ui.toggles.dataautospin.Value,'late win remains stopped: '..moment)
    if moment~='inside_rollback'then check(f.rollbacks==0,'known target prevents rollback invocation: '..moment)end
    c.maid:Clean()
end
do
    local f,c=world();f.select({'S'});local write=c.env.fs.write;local stopped=false
    c.env.fs.write=function(path,body)
        local result=write(path,body)
        local record=c.S.HttpService:JSONDecode(body)
        if record.pending and not stopped then stopped=true;f.fire('dataautospin',false)end
        return result
    end
    f.enable();advance(f,5)
    check(f.rolls==0,'manual stop during checkpoint persistence prevents a later invocation')
    c.maid:Clean()
end
for _,pending in {false,true}do
    local f,c=world();f.select({'S'})
    local previous={version=1,active=true,job='server-A',place=123,count=7,pending=pending,phase='rolling',balanceBefore=100,beforeId='A'}
    c.env.fs.write('FalseHub/style_auto_spin.json',c.S.HttpService:JSONEncode(previous))
    f.enable();advance(f,20)
    check(pending and f.rolls==0 and f.rollbacks==0 or not pending and f.rolls==3 and f.rollbacks==1,'legacy migration preserves confirmed cap and rejects an uncertain regular request')
    check(f.spins==100,'migration never issues a new regular spin')
    c.maid:Clean()
end
do
    local shared={files={},encoded={},serial=0}
    local a,ac=world(shared,'server-A');a.select({'S'});a.enable();advance(a,12)
    local record=a.ledger();record.spinType=nil
    ac.env.fs.write('FalseHub/style_auto_spin.json',ac.S.HttpService:JSONEncode(record))
    shared.saved.toggles.dataautospin=false;ac.maid:Clean()
    local b,bc=world(shared,'server-B');b.time=a.time;b.results[1]={'S'};b.restore();advance(b,5)
    check(b.rolls==1 and b.rpcArgs[1]==true and b.ledger().found=='S','legacy rejoin handoff starts a fresh Lucky batch')
    check(b.spins==100 and b.luckySpins==99,'legacy handoff cannot spend a regular spin')
    bc.maid:Clean()
end
for _,failure in {'missing_lucky_balance','missing_slot'}do
    local f,c=world();f.select({'S'})
    if failure=='missing_lucky_balance'then f.controller.LuckySpins=nil else f.slots={}end
    f.enable();advance(f,40)
    check(f.rolls==0 and f.rollbacks==0 and not c.ui.toggles.dataautospin.Value,'unavailable game state cannot be treated as a verified losing style: '..failure)
    c.maid:Clean()
end
print('SPIN_LUCKY_V76_WORLDS',worlds)
print('SPIN_LUCKY_V76_CHECKS',checks,'MISMATCH',0)
