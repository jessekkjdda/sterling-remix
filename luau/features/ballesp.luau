-- Initializer 600; helpers 1249-1256 and 5652-5653.
return function(runtime)
    return function(context)
        local ui=context.ui;ui.registerNotify('ballesp','Ball ESP')
        local name=context.util.randomName()
        local values={'Red','Green','Blue','Yellow','Purple','Orange','Pink','Cyan','White'}
        local colors={Red=runtime.Color3.fromRGB(255,0,0),Green=runtime.Color3.fromRGB(0,255,0),Blue=runtime.Color3.fromRGB(0,0,255),
            Yellow=runtime.Color3.fromRGB(255,255,0),Purple=runtime.Color3.fromRGB(128,0,128),Orange=runtime.Color3.fromRGB(255,165,0),
            Pink=runtime.Color3.fromRGB(255,105,180),Cyan=runtime.Color3.fromRGB(0,255,255),White=runtime.Color3.fromRGB(255,255,255)}
        local color=colors.Red;local running=false
        local maid,playerMaid=context.Maid.new(),context.Maid.new()
        local player,highlight
        local function clear()
            if highlight then pcall(function() highlight:Destroy() end);highlight=nil end
        end
        local function refresh()
            clear()
            local character=player and player.Character
            if not character then return end
            highlight=runtime.Instance.new('Highlight')
            highlight.Name=name;highlight.Adornee=character;highlight.FillColor=color;highlight.FillTransparency=.25
            highlight.OutlineColor=color;highlight.OutlineTransparency=0;highlight.DepthMode=runtime.Enum.HighlightDepthMode.AlwaysOnTop;highlight.Parent=character
        end
        local function select(nextPlayer)
            playerMaid:Clean();player=nextPlayer;refresh()
            if nextPlayer then
                playerMaid:Give(nextPlayer.CharacterAdded:Connect(function()
                    if running and player==nextPlayer then runtime.task.defer(refresh) end
                end))
            end
        end
        local function touched(value)
            if running and runtime.typeof(value)=='Instance' and value:IsA('Player') and player~=value then select(value) end
        end
        local function start()
            if running then return end
            local remote=context.knit.remote('BallService','RE','BallTouched')
            if not remote then ui.notify('Ball ESP: BallTouched remote not found',nil,'ballesp');return end
            running=true;maid:Give(remote.OnClientEvent:Connect(touched))
        end
        local function stop()
            running=false;maid:Clean();playerMaid:Clean();player=nil;clear()
        end
        context.maid:Give(stop)
        local group=ui.group('Character','Ball ESP','Left')
        group:AddToggle('ballesp',{text='Ball ESP',tip='Highlights the player who last touched the ball',default=false,
            callback=function(value) if value then start() else stop() end end})
        group:AddDropdown('ballespcolor',{text='ESP Color',values=values,default='Red',callback=function(value)
            color=colors[value] or colors.Red
            if highlight then highlight.FillColor=color;highlight.OutlineColor=color end
        end})
    end
end
