-- Initializer 590; helpers 1197-1203 and 5616-5617.
return function(runtime)
    return function(context)
        local ui,player,roster=context.ui,context.LP,context.roster
        local run,players=context.S.RunService,context.S.Players
        local jumping,falling=runtime.Enum.HumanoidStateType.Jumping,runtime.Enum.HumanoidStateType.Freefall
        local name=context.util.randomName();local color=runtime.Color3.fromRGB(255,72,72)
        local entries={};local maid=context.Maid.new();local running=false
        local function remove(player)
            local entry=entries[player]
            if not entry then return end
            entries[player]=nil;pcall(function() entry.hl:Destroy() end)
        end
        local function hide(player)
            local entry=entries[player]
            if entry and entry.hl.Parent and entry.hl.Enabled then entry.hl.Enabled=false end
        end
        local function show(player,character)
            local entry=entries[player]
            if not entry or entry.char~=character or not entry.hl.Parent then
                remove(player)
                local hl=runtime.Instance.new('Highlight')
                hl.Name=name;hl.Adornee=character;hl.FillColor=color;hl.FillTransparency=.72
                hl.OutlineColor=color;hl.OutlineTransparency=0;hl.DepthMode=runtime.Enum.HighlightDepthMode.AlwaysOnTop;hl.Parent=character
                entry={hl=hl,char=character};entries[player]=entry
            end
            if not entry.hl.Enabled then entry.hl.Enabled=true end
        end
        local function step()
            local team=player.Team;local others=roster.others()
            for index=1,#others do
                local other=others[index];local otherTeam=other.Team;local humanoid
                if team and otherTeam and team~=otherTeam then
                    local root,hum=roster.parts(other)
                    if root then humanoid=hum end
                end
                if humanoid then
                    local state=humanoid:GetState()
                    if state==jumping or state==falling then show(other,other.Character) else hide(other) end
                else hide(other) end
            end
        end
        local function stop()
            running=false;maid:Clean()
            for player in pairs(entries) do remove(player) end
        end
        local function start()
            if running then return end
            running=true;local elapsed=0
            maid:Give(run.Heartbeat:Connect(function(dt)
                elapsed+=dt
                if elapsed<1/15 then return end
                elapsed=0;step()
            end))
            maid:Give(players.PlayerRemoving:Connect(remove))
        end
        context.maid:Give(stop)
        ui.group('Main','Jump ESP','Left'):AddToggle('jumpesp',{text='Jump ESP',tip='Highlight enemies while they are jumping',
            callback=function(value) if value then start() else stop() end end})
    end
end
