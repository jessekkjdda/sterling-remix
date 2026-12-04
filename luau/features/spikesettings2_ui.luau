-- Auto Farm window: 1183, 1170, 5589-5594 and 7971-7972.
return function(r,context,state,setTeleport,mount)
    local colors={bg=r.Color3.fromRGB(18,18,17),inset=r.Color3.fromRGB(10,10,10),line=r.Color3.fromRGB(42,42,39),
        rule=r.Color3.fromRGB(70,69,64),text=r.Color3.fromRGB(232,229,220),mute=r.Color3.fromRGB(98,96,90)}
    local function new(class,properties) local object=r.Instance.new(class);for key,value in pairs(properties) do object[key]=value end;return object end
    local function border(object,radius,color)
        new('UICorner',{CornerRadius=r.UDim.new(0,radius),Parent=object})
        local stroke=new('UIStroke',{Color=color,Thickness=1,ApplyStrokeMode=r.Enum.ApplyStrokeMode.Border,Parent=object})
        return object,stroke
    end
    local gui=r.Instance.new('ScreenGui');gui.Name=context.tag..'_Farm';gui.ResetOnSpawn=false;gui.DisplayOrder=50;mount(gui)
    local panel=border(new('Frame',{Size=r.UDim2.fromOffset(196,196),Position=r.UDim2.new(.05,0,.3,0),BackgroundColor3=colors.bg,BorderSizePixel=0,Active=true,Parent=gui}),5,colors.rule)
    local header=new('Frame',{Size=r.UDim2.new(1,0,0,36),BackgroundTransparency=1,Active=true,Parent=panel})
    new('TextLabel',{Size=r.UDim2.new(1,-28,1,0),Position=r.UDim2.fromOffset(14,0),BackgroundTransparency=1,Text='Auto Farm',TextColor3=colors.text,Font=r.Enum.Font.GothamSemibold,TextSize=13,TextXAlignment=r.Enum.TextXAlignment.Left,Parent=header})
    new('Frame',{Size=r.UDim2.new(1,0,0,1),Position=r.UDim2.fromOffset(0,35),BackgroundColor3=colors.line,BorderSizePixel=0,Parent=panel})
    local dragging,start,position
    header.InputBegan:Connect(function(input)
        if input.UserInputType==r.Enum.UserInputType.MouseButton1 or input.UserInputType==r.Enum.UserInputType.Touch then
            dragging=true;start=input.Position;position=panel.Position
            input.Changed:Connect(function() if input.UserInputState==r.Enum.UserInputState.End then dragging=false end end)
        end
    end)
    header.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType==r.Enum.UserInputType.MouseMovement or input.UserInputType==r.Enum.UserInputType.Touch) then
            local delta=input.Position-start
            panel.Position=r.UDim2.new(position.X.Scale,position.X.Offset+delta.X,position.Y.Scale,position.Y.Offset+delta.Y)
        end
    end)
    local function row(index,text,key)
        local button=new('TextButton',{Size=r.UDim2.new(1,0,0,30),Position=r.UDim2.fromOffset(0,36+(index-1)*30),BackgroundTransparency=1,Text='',AutoButtonColor=false,Parent=panel})
        new('TextLabel',{Size=r.UDim2.new(1,-70,1,0),Position=r.UDim2.fromOffset(14,0),BackgroundTransparency=1,Text=text,TextColor3=colors.text,Font=r.Enum.Font.GothamMedium,TextSize=12,TextXAlignment=r.Enum.TextXAlignment.Left,Parent=button})
        local area,stroke=border(new('Frame',{Size=r.UDim2.fromOffset(32,18),Position=r.UDim2.new(1,-14,.5,0),AnchorPoint=r.Vector2.new(1,.5),BorderSizePixel=0,Parent=button}),3,colors.line)
        local knob=new('Frame',{Size=r.UDim2.fromOffset(12,12),BorderSizePixel=0,ZIndex=3,Parent=area})
        new('UICorner',{CornerRadius=r.UDim.new(0,2),Parent=knob})
        local function update(value)
            area.BackgroundColor3=value and colors.text or colors.inset;stroke.Color=value and colors.text or colors.line
            knob.Position=r.UDim2.fromOffset(value and 17 or 3,3);knob.BackgroundColor3=value and colors.bg or colors.mute
        end
        update(state[key]);button.Activated:Connect(function() local value=not state[key];if key=='tp' then setTeleport(value) else state[key]=value end;update(value) end)
    end
    row(1,'Teleport to ball','tp');row(2,'Auto block','block');row(3,'Auto spike','spike');row(4,'Auto jump','jump')
    new('Frame',{Size=r.UDim2.new(1,0,0,1),Position=r.UDim2.fromOffset(0,158),BackgroundColor3=colors.line,BorderSizePixel=0,Parent=panel})
    new('TextLabel',{Size=r.UDim2.new(1,-100,0,34),Position=r.UDim2.fromOffset(14,159),BackgroundTransparency=1,Text='Interval (s)',TextColor3=colors.text,Font=r.Enum.Font.GothamMedium,TextSize=12,TextXAlignment=r.Enum.TextXAlignment.Left,Parent=panel})
    local input,stroke=border(new('TextBox',{AnchorPoint=r.Vector2.new(1,0),Position=r.UDim2.new(1,-14,0,164),Size=r.UDim2.fromOffset(72,24),BackgroundColor3=colors.inset,BorderSizePixel=0,Text=tostring(state.interval),PlaceholderText='0.05',PlaceholderColor3=colors.mute,TextColor3=colors.text,Font=r.Enum.Font.GothamMedium,TextSize=11,ClearTextOnFocus=false,Parent=panel}),3,colors.line)
    input.Focused:Connect(function() stroke.Color=colors.text end)
    input.FocusLost:Connect(function() stroke.Color=colors.line;state.interval=math.clamp(tonumber(input.Text) or .05,.03,5);input.Text=tostring(state.interval) end)
    return gui
end
