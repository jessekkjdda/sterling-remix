-- Initializer 602; helpers 1257-1270, 5654-5657, 7984 and 9163.
return function(runtime)
    local task=runtime.task
    return function(context)
        local ui,players,localPlayer=context.ui,context.S.Players,context.LP
        local settings={Distance=50,Thickness=.09,Enemy=runtime.Color3.fromRGB(255,70,70),Team=runtime.Color3.fromRGB(70,170,255)}
        local enabled,generation=false,0
        local lines,watchers={},{}
        local maid=context.Maid.new()
        local function color(player)
            local ours,theirs=localPlayer.Team,player.Team
            if ours and theirs and ours==theirs then return settings.Team end
            return settings.Enemy
        end
        local function removeLine(player)
            local line=lines[player]
            if not line then return end
            lines[player]=nil
            for _,object in ipairs({line.beam,line.start,line.finish}) do pcall(function() object:Destroy() end) end
        end
        local function createLine(player)
            removeLine(player)
            if not enabled or player==localPlayer then return end
            local character=player.Character
            local root=character and character:FindFirstChild('HumanoidRootPart')
            local humanoid=character and character:FindFirstChildOfClass('Humanoid')
            if not root or not humanoid or humanoid.Health<=0 then return end
            local start=runtime.Instance.new('Attachment');start.Name='HUB_CharacterLineStart';start.Parent=root
            local finish=runtime.Instance.new('Attachment');finish.Name='HUB_CharacterLineEnd';finish.Position=runtime.Vector3.new(0,0,-settings.Distance);finish.Parent=root
            local beam=runtime.Instance.new('Beam');beam.Name='HUB_CharacterAimLine';beam.Attachment0=start;beam.Attachment1=finish
            beam.FaceCamera=true;beam.Width0=settings.Thickness;beam.Width1=settings.Thickness*.5;beam.LightEmission=.7
            beam.Transparency=runtime.NumberSequence.new(.12);beam.Color=runtime.ColorSequence.new(color(player));beam.Parent=root
            lines[player]={root=root,start=start,finish=finish,beam=beam}
        end
        local function refreshColors()
            for player,line in pairs(lines) do line.beam.Color=runtime.ColorSequence.new(color(player)) end
        end
        local function refreshGeometry()
            for _,line in pairs(lines) do
                line.finish.Position=runtime.Vector3.new(0,0,-settings.Distance)
                line.beam.Width0=settings.Thickness;line.beam.Width1=settings.Thickness*.5
            end
        end
        local function watch(player)
            if player==localPlayer or watchers[player] then return end
            local playerMaid,characterMaid=context.Maid.new(),context.Maid.new()
            watchers[player]=playerMaid;playerMaid:Give(characterMaid)
            local function bind(character)
                characterMaid:Clean()
                task.spawn(function()
                    local root=character:WaitForChild('HumanoidRootPart',10)
                    local humanoid=character:WaitForChild('Humanoid',10)
                    if not enabled or player.Character~=character or not root or not humanoid then return end
                    createLine(player)
                    characterMaid:Give(humanoid.Died:Connect(function() removeLine(player) end))
                end)
            end
            playerMaid:Give(player.CharacterAdded:Connect(bind))
            playerMaid:Give(player.CharacterRemoving:Connect(function() removeLine(player) end))
            playerMaid:Give(player:GetPropertyChangedSignal('Team'):Connect(refreshColors))
            if player.Character then bind(player.Character) end
        end
        local function unwatch(player)
            local playerMaid=watchers[player];watchers[player]=nil
            if playerMaid then playerMaid:Clean() end
            removeLine(player)
        end
        local function start()
            if enabled then return end
            enabled=true;generation+=1;local current=generation
            for _,player in ipairs(players:GetPlayers()) do watch(player) end
            maid:Give(players.PlayerAdded:Connect(watch));maid:Give(players.PlayerRemoving:Connect(unwatch))
            maid:Give(localPlayer:GetPropertyChangedSignal('Team'):Connect(refreshColors))
            task.spawn(function()
                while enabled and generation==current do
                    task.wait(1)
                    if not enabled or generation~=current then break end
                    for player in pairs(watchers) do
                        local line=lines[player]
                        if not line or not line.beam.Parent then createLine(player) end
                    end
                end
            end)
        end
        local function stop()
            if not enabled then return end
            enabled=false;generation+=1;maid:Clean()
            for player,playerMaid in pairs(watchers) do watchers[player]=nil;playerMaid:Clean() end
            for player in pairs(lines) do removeLine(player) end
        end
        context.maid:Give(stop)
        local group=ui.group('Character','Character Lines','Right')
        group:AddToggle('characterlines',{text='Character Enemy/Team Line',tip='Show colored beams to enemies',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddSlider('linethickness',{text='Line Thickness',default=.09,min=.01,max=.5,step=.01,callback=function(value)
            settings.Thickness=tonumber(value) or .09;refreshGeometry()
        end})
        group:AddColorPicker('lineenemycolor',{text='Enemy Line Color',default=settings.Enemy,callback=function(value)
            if runtime.typeof(value)=='Color3' then settings.Enemy=value;refreshColors() end
        end})
        group:AddColorPicker('lineteamcolor',{text='Team Line Color',default=settings.Team,callback=function(value)
            if runtime.typeof(value)=='Color3' then settings.Team=value;refreshColors() end
        end})
        group:AddSlider('linedistance',{text='Line Distance',default=50,min=10,max=200,step=1,callback=function(value)
            settings.Distance=tonumber(value) or 50;refreshGeometry()
        end})
    end
end
