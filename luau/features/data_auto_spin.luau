-- Sequential Lucky spins, a strict ten-spin checkpoint, and verified continuation.
local createCatalog=require('./style_catalog')
local isMobile=require('../ui/mobile_device')
return function(runtime)
    return function(context,group,rollback)
        local ui,player=context.ui,context.LP
        local catalog=createCatalog(runtime)(context)
        local active,busy,departing,generation=false,false,false,0
        local toggle,targets,status,timeoutToggle,timeoutAmount;local search=''
        local ledger,slot,deadline,pendingDeadline,nextAt,failures,queued
        local worker;local nextCatalog=0;local catalogSignature
        local resumeChecked=false;local resumeAt=runtime.os.clock()+.25;local resumeDeadline
        local waitAnchor,waitStamp
        local statusText
        local file=(context.config.folder or 'FalseHub')..'/style_auto_spin.json'
        local function text(value) if status and statusText~=value then statusText=value;status:Set(value) end end
        local function fs()
            local files=context.env.fs
            if files and files.read and files.write then return files.read,files.write end
            if type(context.env.fn)=='function' then return context.env.fn('readfile'),context.env.fn('writefile') end
        end
        local function readLedger()
            local read=fs();if type(read)~='function' then return nil end
            local ok,value=pcall(function() return context.S.HttpService:JSONDecode(read(file)) end)
            return ok and type(value)=='table' and value.version==1 and value or nil
        end
        local function save()
            local read,write=fs()
            if type(read)~='function' or type(write)~='function' then return false,'File read/write unavailable' end
            if type(context.config.ensureFolders)=='function' then
                local ok,message=context.config.ensureFolders();if not ok then return false,message end
            end
            local ok,message=pcall(function()
                local body=context.S.HttpService:JSONEncode(ledger)
                assert(write(file,body)~=false,'Checkpoint write failed')
                assert(read(file)==body,'Checkpoint read-back failed')
            end)
            return ok,message
        end
        local function disconnect()
            if worker then worker:Disconnect();worker=nil end
        end
        local function finish(message,found)
            active=false;departing=false;generation+=1;disconnect()
            if ledger then ledger.active=false;ledger.phase=found and 'found' or 'stopped';ledger.found=found;ledger.resume=nil;ledger.wait=nil end
            waitAnchor=nil;waitStamp=nil
            if toggle and toggle.Value then toggle:SetValue(false) end
            if ledger then save() end
            if type(context.config.flush)=='function' then context.config.flush() end
            text(message);ui.notify('Auto Spin: '..message,6,'data')
        end
        local function selection() return targets and type(targets.Value)=='table' and targets.Value or {} end
        local function targetIds() return catalog.targets(selection()) end
        local function timeoutSeconds()
            if not timeoutToggle or timeoutToggle.Value~=true then return 0 end
            local seconds=timeoutAmount and tonumber(timeoutAmount.Value) or 60
            if not seconds or seconds~=seconds or math.abs(seconds)==math.huge then seconds=60 end
            return math.clamp(math.floor(seconds+.5),30,150)
        end
        local function completedBatch()
            waitAnchor=runtime.os.clock();waitStamp=runtime.os.time()
            local seconds=timeoutSeconds()
            ledger.phase=seconds>0 and 'waiting' or 'rollback'
            ledger.wait=seconds>0 and {at=waitStamp,seconds=seconds} or nil
            return save()
        end
        local function waiting(now)
            local seconds=timeoutSeconds()
            if seconds==0 then ledger.wait=nil;ledger.phase='rollback';return false end
            if not waitAnchor then
                local stored=type(ledger.wait)=='table' and ledger.wait.at
                local wall=runtime.os.time()
                local valid=type(stored)=='number' and stored==stored and math.abs(stored)<math.huge and stored<=wall+5
                waitStamp=valid and stored or wall
                waitAnchor=now-math.max(0,wall-waitStamp)
            end
            local remaining=seconds-(now-waitAnchor)
            if remaining<=0 then ledger.wait=nil;ledger.phase='rollback';return false end
            if ledger.phase~='waiting' or type(ledger.wait)~='table' or ledger.wait.seconds~=seconds then
                ledger.phase='waiting';ledger.wait={at=waitStamp,seconds=seconds}
                local ok,message=save();if not ok then finish('Could not save timeout: '..tostring(message));return true end
            end
            text(ledger.count..'/10 — rejoin in '..math.ceil(remaining)..'s...')
            return true
        end
        local function snapshot()
            local controller=context.knit.controller('StyleController')
            if not controller or type(controller.Styles)~='function' or type(controller.CurrentStyleSlot)~='function'
                or type(controller.LuckySpins)~='function' then return nil end
            local ok,value=pcall(function()
                local styles,index,spins=controller.Styles(),controller.CurrentStyleSlot(),controller.LuckySpins()
                if type(styles)~='table' or type(index)~='number' or index<1 or index%1~=0
                    or type(spins)~='number' or spins<0 or spins%1~=0 then return nil end
                if type(styles[index])~='string' or styles[index]=='' then return nil end
                local locks=type(controller.LockedSlots)=='function' and controller.LockedSlots() or {}
                local pending=type(controller.PendingRoll)=='function' and controller.PendingRoll() or nil
                return {styles=styles,index=index,spins=spins,locked=locks and locks[index]==true,
                    pending=type(pending)=='table' and pending.Slot==index and type(pending.Name)=='string' and pending.Name or nil,
                    rolling=controller.IsRolling==true or type(controller.IsSpinning)=='function' and controller.IsSpinning()==true}
            end)
            return ok and value or nil
        end
        local function owned(data,ids)
            for _,id in pairs(data.styles) do if type(id)=='string' and ids[id] then return id end end
            if data.pending and ids[data.pending] then return data.pending end
        end
        local function found(id,source)
            if ledger then ledger.pending=false;ledger.lastResult=id;ledger.foundSource=source or 'game_state' end
            local entry=catalog.byId[id]
            finish('Found '..(entry and entry.name or id)..'. Auto Spin stopped.',id)
        end
        local function finalResult(result)
            if type(result)=='string' then return result~='' and result or nil end
            if type(result)~='table' or #result==0 then return nil end
            local length,count=#result,0
            for key,value in pairs(result) do
                if type(key)~='number' or key<1 or key>length or key%1~=0 or type(value)~='string' or value=='' then return nil end
                count+=1
            end
            return count==length and result[length] or nil
        end
        local function flush()
            if type(context.config.flush)~='function' then return false,'Config persistence unavailable' end
            return context.config.flush()
        end
        local function refresh()
            local remapped={};local rename=false
            for key,value in pairs(selection()) do
                local name=type(key)=='string' and value==true and key or type(value)=='string' and value or nil
                local entry=name and (catalog.byLabel[name] or catalog.byId[name])
                if name then remapped[#remapped+1]={name=name,id=entry and entry.id} end
            end
            local ok=catalog.refresh()
            if ok and targets then
                local signature=table.concat(catalog.labels,'\0')
                if signature~=catalogSignature then
                    catalogSignature=signature;targets:SetValues(catalog.search(search))
                    local values={}
                    for _,saved in ipairs(remapped) do
                        local current=saved.id and catalog.byId[saved.id]
                        local label=current and current.label or saved.name
                        values[label]=true;if label~=saved.name then rename=true end
                    end
                    if rename then targets:SetValue(values) end
                end
            end
            return ok
        end
        local function live(token) return active and toggle.Value==true and generation==token and not context.unloaded end
        local function step()
            if not active or toggle.Value~=true or departing or context.unloaded or context.config.applying then return end
            if context.env.genv and context.env.genv.FALSEHUB_BOOTING then return end
            local token=generation
            local now=runtime.os.clock()
            if now<nextAt then return end
            nextAt=now+.15
            if not catalog.ready then refresh() end
            local data=snapshot()
            if not catalog.ready or not data or type(context.queueHubOnTeleport)~='function' then
                if now>deadline then finish('Style data or rejoin continuation is not ready.')
                else text('Waiting for style data...') end
                return
            end
            local ids=targetIds()
            if not next(ids) then
                -- A restored selection can precede the game's weekly style registry.
                if next(selection()) and now<=deadline then refresh();text('Waiting for selected styles...');return end
                finish('Select at least one available target style.');return
            end
            local existing=owned(data,ids);if existing then found(existing);return end
            if slot and slot~=data.index then finish('Active style slot changed; stopped.');return end
            slot=data.index
            if data.locked then finish('The current style slot is locked.');return end
            if data.rolling then
                if now>deadline then finish('Finish the current manual spin first.') end
                return
            end
            if not queued then
                local ok,message=flush()
                if not ok then finish('Could not save settings: '..tostring(message));return end
                ok=context.queueHubOnTeleport()
                if not ok then finish('Automatic rejoin needs a working teleport queue.');return end
                queued=true
            end
            if not live(token) then return end
            if ledger.pending then
                if data.spins<(ledger.balanceBefore or -1) or data.styles[slot]~=ledger.beforeId then
                    ledger.pending=false
                    local ok,message=save();if not ok then finish(tostring(message));return end
                elseif now>pendingDeadline then
                    finish('Previous spin result is uncertain; stopped without rollback.');return
                else text('Waiting for the previous spin result...');return end
            end
            if ledger.count>=10 or ledger.phase=='rollback' or ledger.phase=='waiting' then
                if waiting(now) then return end
                local ok,message=flush();if not ok then finish('Could not save continuation: '..tostring(message));return end
                local targetList={};for id in pairs(ids) do targetList[#targetList+1]=id end;table.sort(targetList)
                -- Save intent and targets before Teleport can unload this context.
                ledger.phase='rollback';ledger.resume={at=runtime.os.time(),targets=targetList,user=player.UserId}
                ok,message=save();if not ok then finish(tostring(message));return end
                if not live(token) then return end
                departing=true;text(tostring(ledger.count)..'/10 — rollback and rejoin...')
                local worked,result,reason=pcall(rollback,function()
                    if not live(token) then return false end
                    local latest=snapshot()
                    if not latest then finish('Style verification unavailable; rejoin stopped.');return false end
                    local current=targetIds()
                    if not next(current) then finish('No valid targets; rejoin stopped.');return false end
                    local match=owned(latest,ids) or owned(latest,current)
                    if match then found(match);return false end
                    return true
                end)
                if not live(token) then return end
                if not worked or result==false then finish('Rejoin failed: '..tostring(worked and reason or result));return end
                departing=true;ledger.phase='teleporting';save();return
            end
            local remote=context.knit.remote('StyleService','RF','Roll')
            if not remote or not remote.Parent then
                if now>deadline then finish('Style Roll remote is not ready.') end
                return
            end
            if data.spins<=0 then
                if ledger.count>0 then
                    local ok,message=completedBatch();if not ok then finish(tostring(message)) end;return
                end
                finish('No Lucky spins available.');return
            end
            -- Reserve before invoking: reloads cannot submit an eleventh spin in this batch.
            ledger.count+=1;ledger.pending=true;ledger.balanceBefore=data.spins;ledger.beforeId=data.styles[slot]
            local stored,message=save();if not stored then finish('Could not save spin checkpoint: '..tostring(message));return end
            if not live(token) then return end
            text('Lucky spin '..ledger.count..'/10...')
            local before=snapshot();local current=targetIds()
            if not before then finish('Style verification unavailable; stopped without spinning.');return end
            if not next(current) then finish('No valid targets; stopped without spinning.');return end
            local match=owned(before,ids) or owned(before,current)
            if match then ledger.count-=1;found(match);return end
            if before.index~=slot or before.locked or before.rolling then finish('Style state changed; stopped without spinning.');return end
            if before.spins<=0 then
                ledger.count-=1;ledger.pending=false
                if ledger.count>0 then
                    local ok,message=completedBatch();if not ok then finish(tostring(message)) end
                else finish('No Lucky spins available.') end
                return
            end
            local requestIds=ids
            for id in pairs(current) do requestIds[id]=true end
            if not live(token) then return end
            local ok,accepted,result=pcall(remote.InvokeServer,remote,true)
            if not live(token) then return end
            if not ok then finish('Spin result is uncertain: '..tostring(accepted));return end
            if accepted~=true then
                ledger.count-=1;ledger.pending=false
                local saved,errorMessage=save();if not saved then finish(tostring(errorMessage));return end
                local reason=tostring(result or 'Spin rejected')
                local lower=string.lower(reason)
                if lower:find('enough',1,true) and lower:find('spin',1,true) then
                    if ledger.count>0 then
                        local ok,message=completedBatch();if not ok then finish(tostring(message)) end
                    else finish(reason) end
                    return
                end
                failures+=1
                if failures>=5 then finish(reason) else text(reason);nextAt=runtime.os.clock()+.75 end
                return
            end
            failures=0
            -- Native Roll returns an animation sequence. Only its final ID is the result.
            local id=finalResult(result)
            if not id then finish('Unknown spin result; stopped without rollback.');return end
            ledger.pending=false;ledger.lastResult=id
            if requestIds[id] or targetIds()[id] then found(id,'server_result');return end
            if not catalog.get(id) then finish('Unrecognized style result; stopped without rollback.');return end
            local latest=snapshot();local match=latest and (owned(latest,requestIds) or owned(latest,targetIds()))
            if match then found(match);return end
            local saved,errorMessage=save();if not saved then finish(tostring(errorMessage));return end
            if ledger.count==10 then
                local ok,message=completedBatch();if not ok then finish(tostring(message));return end
            end
            nextAt=runtime.os.clock()+.55
            text(ledger.count..'/10 — '..catalog.name(id))
        end
        local function safeStep()
            if busy then return end
            busy=true
            local ok,message=pcall(step)
            busy=false
            if not ok and active then finish('Stopped: '..tostring(message)) end
        end
        local function stop()
            if not active then return end
            active=false;departing=false;generation+=1;disconnect()
            if ledger then ledger.active=false;ledger.phase='stopped';ledger.resume=nil;ledger.wait=nil;save() end
            waitAnchor=nil;waitStamp=nil
            text('Auto Spin stopped.')
        end
        local function start()
            if active or context.unloaded or not toggle or not toggle.Value then return end
            resumeChecked=true
            if busy then
                if toggle then toggle:SetValue(false,true) end
                ui.notify('Auto Spin: wait for the pending result before restarting.',5,'data');return
            end
            local job=tostring(runtime.game.JobId or '')
            if job=='' then finish('Server identity is unavailable; cannot track rejoin batches.');return end
            local previous=readLedger()
            if previous and previous.active==true and previous.job==job and previous.place==runtime.game.PlaceId
                and (previous.phase=='teleporting' or previous.phase=='rollback' and previous.resume~=nil) then
                ledger=previous;finish('Rejoin returned to the same server; stopped to avoid a rejoin loop.');return
            end
            if previous and previous.active==true and previous.job==job and previous.place==runtime.game.PlaceId
                and previous.spinType~='Lucky' and previous.pending then
                ledger=previous;finish('Previous regular spin is uncertain; stopped without rollback.');return
            end
            ledger=previous and previous.active==true and previous.job==job and previous.place==runtime.game.PlaceId and previous or
                {version=1,job=job,place=runtime.game.PlaceId,count=0,pending=false,phase='rolling',spinType='Lucky'}
            if type(ledger.count)~='number' or ledger.count<0 or ledger.count>10 or ledger.count%1~=0 then ledger.count=0;ledger.pending=false end
            if ledger.spinType~='Lucky' then ledger.carriedRegular=ledger.count;ledger.spinType='Lucky' end
            ledger.active=true
            local stored,message=save()
            if not stored then finish('File checkpoint unavailable: '..tostring(message));return end
            active=true;generation+=1;departing=false;slot=nil;failures=0;queued=false
            waitAnchor=nil;waitStamp=nil
            deadline=runtime.os.clock()+20;pendingDeadline=runtime.os.clock()+4;nextAt=0
            worker=context.S.RunService.Heartbeat:Connect(safeStep)
            runtime.task.defer(safeStep)
        end
        toggle=group:AddToggle('dataautospin',{text='Auto Spin',tip='Up to 10 Lucky spins, then rollback/rejoin.',default=false,
            callback=function(value) if value then start() else stop() end end})
        local searchInput,input
        searchInput=group:AddInput('dataautosearch',{text='Search styles',placeholder='Name, ID or rarity',height=24,default='',noSave=true,
            callback=function(value) search=tostring(input and input.Text or value or '');if targets then targets:SetValues(catalog.search(search)) end end})
        targets=group:AddDropdown('dataautotargets',{text='Target styles',placeholder='Select styles',values={},default={},multi=true,preserveSelection=true,
            maxOptions=5,rowHeight=isMobile(runtime) and 32 or 24,scrollbar=true,touchSafe=true,stableOptions=true})
        input=searchInput.control and searchInput.control.Input
        if input then context.maid:Give(input:GetPropertyChangedSignal('Text'):Connect(function()
            search=tostring(input.Text or '');targets:SetValues(catalog.search(search))
        end)) end
        timeoutToggle=group:AddToggle('dataautotimeout',{text='Rejoin timeout',tip='Wait after a batch before rollback/rejoin.',default=false})
        timeoutAmount=group:AddSlider('dataautotimeoutseconds',{text='Timeout (s)',default=60,min=30,max=150,step=1,suffix='s'})
        status=group:AddLabel('Choose styles before enabling.\nUp to 10 Lucky spins per batch.',{id='dataautostatus',compact=true})
        local function resumeAfterRejoin()
            if resumeChecked or context.unloaded or context.config.applying then return end
            if context.env.genv and context.env.genv.FALSEHUB_BOOTING then return end
            local now=runtime.os.clock();if now<resumeAt then return end
            if active or toggle.Value then resumeChecked=true;return end
            local previous=readLedger();local handoff=previous and previous.resume
            if not previous or previous.active~=true or type(handoff)~='table'
                or previous.place~=runtime.game.PlaceId or type(previous.job)~='string' or handoff.user~=player.UserId
                or previous.pending==true or type(previous.count)~='number' or previous.count<1 or previous.count>10 or previous.count%1~=0
                or (previous.phase~='rollback' and previous.phase~='teleporting')
                or type(handoff.at)~='number' or handoff.at~=handoff.at or handoff.at>runtime.os.time()+5
                or runtime.os.time()-handoff.at>3600 or type(handoff.targets)~='table' or #handoff.targets==0 then
                resumeChecked=true;return
            end
            local job=tostring(runtime.game.JobId or '')
            if job=='' then return end
            if job==previous.job then
                resumeChecked=true;ledger=previous;finish('Rejoin returned to the same server; stopped to avoid a rejoin loop.');return
            end
            resumeAt=now+.5;resumeDeadline=resumeDeadline or now+20
            if not refresh() or #catalog.entries==0 then
                if now>resumeDeadline then resumeChecked=true;ledger=previous;finish('Style data is not ready for Auto Spin continuation.') end
                return
            end
            local values=selection();local ids=catalog.targets(values)
            local handoffIds={};for _,id in ipairs(handoff.targets) do if type(id)=='string' then handoffIds[id]=true end end
            local unresolved=false
            for key,value in pairs(values) do
                local name=type(key)=='string' and value==true and key or type(value)=='string' and value or nil
                if name and not catalog.byLabel[name] and not catalog.byId[name] then unresolved=true end
            end
            local compatible=true;for id in pairs(ids) do if not handoffIds[id] then compatible=false;break end end
            local recover=not next(values) or unresolved and compatible
            local complete=true
            if recover then
                values={}
                for _,id in ipairs(handoff.targets) do
                    local entry=type(id)=='string' and catalog.byId[id]
                    if entry then values[entry.label]=true else complete=false end
                end
            end
            if not complete or not next(catalog.targets(values)) then
                if now>resumeDeadline then resumeChecked=true;ledger=previous;finish('Saved target styles are unavailable; Auto Spin stopped.') end
                return
            end
            resumeChecked=true
            -- Touch only this feature's controls, after general config restoration.
            if recover then targets:SetValue(values) end
            text('Resuming Auto Spin after rejoin...');toggle:SetValue(true)
            if type(context.config.flush)=='function' then context.config.flush() end
        end
        context.maid:Give(context.S.RunService.Heartbeat:Connect(function()
            local now=runtime.os.clock()
            if now>=nextCatalog then nextCatalog=now+15;refresh() end
            if not resumeChecked then resumeAfterRejoin() end
        end))
        local remote=context.knit.remote('StyleService','RE','RefreshStyles')
        if remote and remote.Parent and remote.OnClientEvent then context.maid:Give(remote.OnClientEvent:Connect(refresh)) end
        local failed=context.S.TeleportService.TeleportInitFailed
        if failed and type(failed.Connect)=='function' then
            context.maid:Give(failed:Connect(function(who,_,message)
                if who==player and active and departing then finish('Teleport failed: '..tostring(message)) end
            end))
        end
        context.maid:Give(function() active=false;generation+=1;disconnect() end)
        runtime.task.defer(refresh)
        return {catalog=catalog,step=safeStep,cancel=function()
            stop();if toggle.Value then toggle:SetValue(false) end
            if type(context.config.flush)=='function' then context.config.flush() end
        end}
    end
end
