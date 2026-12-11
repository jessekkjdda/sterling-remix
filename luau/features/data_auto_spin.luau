-- Sequential regular spins, a strict ten-spin checkpoint, and verified continuation.
local createCatalog=require('./style_catalog')
return function(runtime)
    return function(context,group,rollback)
        local ui,player=context.ui,context.LP
        local catalog=createCatalog(runtime)(context)
        local active,busy,departing,generation=false,false,false,0
        local toggle,targets,status;local selected,search={},''
        local ledger,slot,deadline,pendingDeadline,nextAt,failures,queued
        local worker;local nextCatalog=0;local catalogSignature
        local file=(context.config.folder or 'FalseHub')..'/style_auto_spin.json'
        local function text(value) if status then status:Set(value) end end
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
            if ledger then ledger.active=false;ledger.phase=found and 'found' or 'stopped';ledger.found=found;save() end
            if toggle and toggle.Value then toggle:SetValue(false) end
            if type(context.config.flush)=='function' then context.config.flush() end
            text(message);ui.notify('Auto Spin: '..message,6,'data')
        end
        local function targetIds() return catalog.targets(selected) end
        local function snapshot()
            local controller=context.knit.controller('StyleController')
            if not controller or type(controller.Styles)~='function' or type(controller.CurrentStyleSlot)~='function'
                or type(controller.Spins)~='function' then return nil end
            local ok,value=pcall(function()
                local styles,index,spins=controller.Styles(),controller.CurrentStyleSlot(),controller.Spins()
                if type(styles)~='table' or type(index)~='number' or type(spins)~='number' then return nil end
                local locks=type(controller.LockedSlots)=='function' and controller.LockedSlots() or {}
                return {styles=styles,index=index,spins=spins,locked=locks and locks[index]==true,
                    rolling=controller.IsRolling==true or type(controller.IsSpinning)=='function' and controller.IsSpinning()==true}
            end)
            return ok and value or nil
        end
        local function owned(data,ids)
            for _,id in pairs(data.styles) do if type(id)=='string' and ids[id] then return id end end
        end
        local function found(id)
            if ledger then ledger.pending=false;ledger.lastResult=id end
            finish('Found '..catalog.name(id)..'. Auto Spin stopped.',id)
        end
        local function flush()
            if type(context.config.flush)~='function' then return false,'Config persistence unavailable' end
            return context.config.flush()
        end
        local function refresh()
            local ok=catalog.refresh()
            if ok and targets then
                local signature=table.concat(catalog.labels,'\0')
                if signature~=catalogSignature then catalogSignature=signature;targets:SetValues(catalog.search(search)) end
            end
            return ok
        end
        local function live(token) return active and generation==token and not context.unloaded end
        local function step()
            if not active or busy or departing or context.unloaded or context.config.applying then return end
            if context.env.genv and context.env.genv.FALSEHUB_BOOTING then return end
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
            if not next(ids) then finish('Select at least one available target style.');return end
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
            if ledger.pending then
                if data.spins<(ledger.balanceBefore or -1) or data.styles[slot]~=ledger.beforeId then
                    ledger.pending=false
                    local ok,message=save();if not ok then finish(tostring(message));return end
                elseif now>pendingDeadline then
                    finish('Previous spin result is uncertain; stopped without rollback.');return
                else text('Waiting for the previous spin result...');return end
            end
            if ledger.count>=10 or ledger.phase=='rollback' then
                local ok,message=flush();if not ok then finish('Could not save continuation: '..tostring(message));return end
                ledger.phase='rollback';ok,message=save();if not ok then finish(tostring(message));return end
                local token=generation;busy=true;text(tostring(ledger.count)..'/10 — rollback and rejoin...')
                local worked,result,reason=pcall(rollback,function()
                    if not live(token) then return false end
                    local latest=snapshot();local match=latest and owned(latest,targetIds())
                    if match then found(match);return false end
                    return true
                end)
                busy=false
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
                if ledger.count>0 then ledger.phase='rollback';save();return end
                finish('No regular spins available.');return
            end
            -- Reserve before invoking: reloads cannot submit an eleventh spin in this batch.
            ledger.count+=1;ledger.pending=true;ledger.balanceBefore=data.spins;ledger.beforeId=data.styles[slot]
            local stored,message=save();if not stored then finish('Could not save spin checkpoint: '..tostring(message));return end
            local token=generation;busy=true;text('Spinning '..ledger.count..'/10...')
            local ok,accepted,result=pcall(remote.InvokeServer,remote,false)
            busy=false
            if not live(token) then return end
            if not ok then finish('Spin result is uncertain: '..tostring(accepted));return end
            if accepted~=true then
                ledger.count-=1;ledger.pending=false
                local saved,errorMessage=save();if not saved then finish(tostring(errorMessage));return end
                local reason=tostring(result or 'Spin rejected')
                local lower=string.lower(reason)
                if lower:find('enough',1,true) and lower:find('spin',1,true) then
                    if ledger.count>0 then ledger.phase='rollback';save() else finish(reason) end
                    return
                end
                failures+=1
                if failures>=5 then finish(reason) else text(reason);nextAt=runtime.os.clock()+.75 end
                return
            end
            failures=0
            -- Native Roll returns an animation sequence. Only its final ID is the result.
            local id=type(result)=='table' and result[#result] or type(result)=='string' and result or nil
            if type(id)~='string' or id=='' then finish('Unknown spin result; stopped without rollback.');return end
            ledger.pending=false;ledger.lastResult=id
            local saved,errorMessage=save();if not saved then finish(tostring(errorMessage));return end
            if targetIds()[id] then found(id);return end
            local latest=snapshot();local match=latest and owned(latest,targetIds())
            if match then found(match);return end
            if ledger.count==10 then ledger.phase='rollback';save() end
            nextAt=runtime.os.clock()+.55
            text(ledger.count..'/10 — '..catalog.name(id))
        end
        local function safeStep()
            local ok,message=pcall(step)
            if not ok and active then busy=false;finish('Stopped: '..tostring(message)) end
        end
        local function stop()
            if not active then return end
            active=false;departing=false;generation+=1;disconnect()
            if ledger then ledger.active=false;ledger.phase='stopped';save() end
            text('Auto Spin stopped.')
        end
        local function start()
            if active then return end
            if busy then
                if toggle then toggle:SetValue(false,true) end
                ui.notify('Auto Spin: wait for the pending result before restarting.',5,'data');return
            end
            local job=tostring(runtime.game.JobId or '')
            if job=='' then finish('Server identity is unavailable; cannot track rejoin batches.');return end
            local previous=readLedger()
            if previous and previous.active==true and previous.job==job and previous.place==runtime.game.PlaceId and previous.phase=='teleporting' then
                ledger=previous;finish('Rejoin returned to the same server; stopped to avoid a rejoin loop.');return
            end
            ledger=previous and previous.active==true and previous.job==job and previous.place==runtime.game.PlaceId and previous or
                {version=1,job=job,place=runtime.game.PlaceId,count=0,pending=false,phase='rolling'}
            if type(ledger.count)~='number' or ledger.count<0 or ledger.count>10 or ledger.count%1~=0 then ledger.count=0;ledger.pending=false end
            ledger.active=true
            local stored,message=save()
            if not stored then finish('File checkpoint unavailable: '..tostring(message));return end
            active=true;generation+=1;departing=false;slot=nil;failures=0;queued=false
            deadline=runtime.os.clock()+20;pendingDeadline=runtime.os.clock()+4;nextAt=0
            worker=context.S.RunService.Heartbeat:Connect(safeStep)
            runtime.task.defer(safeStep)
        end
        toggle=group:AddToggle('dataautospin',{text='Auto Spin',tip='Up to 10 regular spins, then rollback/rejoin. Stop on any selected target.',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddInput('dataautosearch',{text='Search styles',placeholder='Name, ID or rarity',default='',noSave=true,
            callback=function(value) search=tostring(value or '');if targets then targets:SetValues(catalog.search(search)) end end})
        targets=group:AddDropdown('dataautotargets',{text='Target styles',values={},default={},multi=true,preserveSelection=true,
            callback=function(value) selected=type(value)=='table' and value or {} end})
        status=group:AddLabel('Select targets, then enable Auto Spin.\nMaximum 10 regular spins per batch.')
        context.maid:Give(context.S.RunService.Heartbeat:Connect(function()
            local now=runtime.os.clock()
            if now>=nextCatalog then nextCatalog=now+15;refresh() end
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
