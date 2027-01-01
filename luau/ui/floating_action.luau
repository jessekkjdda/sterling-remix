-- Compact action button. Only the owning finger can drag/release; a drag never taps.
local createPointer=require('./pointer_drag')
return function(runtime)
    return function(context,config)
        local maid=context.Maid.new()
        local gui=runtime.Instance.new('ScreenGui')
        gui.Name=context.tag..'_'..(config.name or 'Action');gui.ResetOnSpawn=false;gui.DisplayOrder=config.displayOrder or 55
        gui.IgnoreGuiInset=false;gui.ZIndexBehavior=runtime.Enum.ZIndexBehavior.Sibling
        local root=runtime.Instance.new('Frame',gui)
        root.Name='Bounds';root.Size=runtime.UDim2.new(1,0,1,0);root.BackgroundTransparency=1
        root.Active=false;root.Selectable=false
        local button=runtime.Instance.new('TextButton',root)
        local hitSize=48
        button.Name='TouchTarget';button.Size=runtime.UDim2.new(0,hitSize,0,hitSize)
        button.Position=config.pos or runtime.UDim2.new(.72,-24,.7,-24)
        button.BackgroundTransparency=1;button.BorderSizePixel=0;button.Text=''
        button.AutoButtonColor=false;button.Selectable=false;button.Active=true
        local face=runtime.Instance.new('Frame',button)
        face.Name='Face';face.Size=runtime.UDim2.new(0,40,0,40);face.AnchorPoint=runtime.Vector2.new(.5,.5)
        face.Position=runtime.UDim2.new(.5,0,.5,0);face.BackgroundColor3=config.background or runtime.Color3.fromRGB(22,23,28)
        face.BackgroundTransparency=.08;face.BorderSizePixel=0;face.Active=false
        local corner=runtime.Instance.new('UICorner',face);corner.CornerRadius=runtime.UDim.new(1,0)
        local stroke=runtime.Instance.new('UIStroke',face)
        stroke.Color=config.color or runtime.Color3.fromRGB(255,202,80);stroke.Thickness=1.5;stroke.Transparency=.12
        local text=runtime.Instance.new('TextLabel',face)
        text.Name='Caption';text.Size=runtime.UDim2.new(1,0,1,0);text.BackgroundTransparency=1
        text.Text=config.text or 'Dash';text.TextColor3=runtime.Color3.fromRGB(249,244,226)
        text.TextSize=11;text.Font=runtime.Enum.Font.GothamBold;text.Active=false;text.Selectable=false
        local visible,dead,active,isPressed=true,false,true,false
        local pointer=createPointer(runtime,function()return visible and not dead end)
        maid:Give(function()pointer:Destroy()end)
        local function dimensions()
            local size=root.AbsoluteSize
            if size and size.X>0 and size.Y>0 then return size.X,size.Y end
            local camera=context.S.Workspace.CurrentCamera
            size=camera and camera.ViewportSize
            return size and size.X or 800,size and size.Y or 600
        end
        local function coordinates()
            local width,height=dimensions();local position=button.Position
            return width*position.X.Scale+position.X.Offset,height*position.Y.Scale+position.Y.Offset
        end
        local function place(x,y)
            local width,height=dimensions()
            button.Position=runtime.UDim2.new(0,math.clamp(x,0,math.max(0,width-hitSize)),0,math.clamp(y,0,math.max(0,height-hitSize)))
        end
        local function pressed(value)
            isPressed=value
            face.BackgroundColor3=value and(config.pressedBackground or runtime.Color3.fromRGB(54,47,29))or(config.background or runtime.Color3.fromRGB(22,23,28))
            stroke.Transparency=value and 0 or .12
        end
        maid:Give(button.InputBegan:Connect(function(input)
            if dead or not visible or pointer.active then return end
            local start=input.Position;if not start then return end
            local x,y=coordinates();local moved=false
            local threshold=input.UserInputType==runtime.Enum.UserInputType.Touch and 8 or 6
            local accepted=pointer:Begin(button,input,function(changed)
                local delta=changed.Position-start
                if not moved and delta.X*delta.X+delta.Y*delta.Y>=threshold*threshold then moved=true end
                if moved then place(x+delta.X,y+delta.Y)end
            end,function(reason)
                if dead then return end
                pressed(false)
                if not visible or reason~='released' then return end
                if moved then
                    if config.onMoved then pcall(config.onMoved,button.Position)end
                elseif config.onClick then runtime.task.spawn(config.onClick,input)end
            end)
            if accepted then pressed(true)end
        end))
        maid:Give(root:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
            pointer:Cancel('resize');place(coordinates())
        end))
        local function parent()
            if context.env.gethui then
                local ok=pcall(function()gui.Parent=context.env.gethui()end)
                if ok and gui.Parent then return end
            end
            local ok=pcall(function()gui.Parent=context.S.CoreGui end)
            if not ok or not gui.Parent then gui.Parent=context.LP:WaitForChild('PlayerGui')end
        end
        parent();place(coordinates());maid:Give(gui)
        local api={gui=gui,button=button,face=face}
        function api:SetVisible(value)
            if dead then return end
            visible=value==true;pointer:SetVisible(visible);gui.Enabled=visible
        end
        function api:SetText(value)if not dead then text.Text=value end end
        function api:SetActive(value)
            if dead then return end;active=value==true
            stroke.Color=active and(config.color or runtime.Color3.fromRGB(255,202,80))or runtime.Color3.fromRGB(112,116,128)
            text.TextColor3=active and runtime.Color3.fromRGB(249,244,226)or runtime.Color3.fromRGB(173,177,188)
            pressed(isPressed)
        end
        function api:Destroy()
            if dead then return end;dead=true;visible=false;maid:Clean()
        end
        context.maid:Give(function()api:Destroy()end)
        return api
    end
end
