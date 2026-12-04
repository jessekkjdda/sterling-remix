-- Shared spin worker: original prototypes 1392, 5707-5710, 7997, 9165-9166.
return function(runtime,context,config)
    local active,generation=false,0
    local cachedLabel
    local function findLabel()
        if cachedLabel and cachedLabel.Parent then return cachedLabel end
        local current=context.LP:FindFirstChild('PlayerGui')
        for _,name in ipairs(config.path) do current=current and current:FindFirstChild(name) end
        cachedLabel=current
        return current
    end
    local function finish(token,message)
        if generation~=token or not active then return end
        active=false
        if message then context.ui.notify(message,nil,config.notify) end
        local toggle=context.ui.toggles[config.toggle]
        if toggle and toggle.Value then toggle:SetValue(false,true) end
    end
    local function stop() active=false;generation+=1 end
    local function start()
        if active then return end
        active=true;generation+=1
        local token=generation
        runtime.task.spawn(function()
            local remote=context.knit.remote(config.service,'RF','Roll')
            if not remote then finish(token,config.tag..' Roll remote not found');return end
            local didRoll=false
            local function check()
                local label=findLabel()
                return label and config.check(label.Text,didRoll) or nil
            end
            while active and generation==token do
                if not findLabel() then finish(token,config.tag..' Lobby UI not found, open the lobby first');return end
                local message=check()
                if message then finish(token,message);return end
                local ok,result,reason=pcall(remote.InvokeServer,remote,config.lucky())
                if not active or generation~=token then return end
                if not ok then finish(token,config.tag..' Roll error: '..tostring(result));return end
                if result==true then
                    didRoll=true
                elseif result==false and type(reason)=='string' then
                    local lower=reason:lower()
                    if lower:find('enough',1,true) and lower:find('spin',1,true) then
                        local rollback=config.rollback
                        local attempts=(rollback and rollback.enabled()) and 40 or 8
                        for _=1,attempts do
                            runtime.task.wait(.25)
                            if not active or generation~=token then return end
                            message=check()
                            if message then break end
                        end
                        if message then finish(token,message);return end
                        if rollback and rollback.enabled() then
                            finish(token,rollback.run(function() return active and generation==token end))
                        else
                            finish(token,config.tag..' Out of spins')
                        end
                        return
                    else
                        runtime.task.wait(.25)
                    end
                end
                runtime.task.wait(.05)
            end
        end)
    end
    context.maid:Give(stop)
    return start,stop
end
