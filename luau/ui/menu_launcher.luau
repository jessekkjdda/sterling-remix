-- Compact native menu launcher; the floating gesture controller owns one finger at a time.
local createFloating=require('./floating_action')
local isMobile=require('./mobile_device')
return function(runtime)
    return function(context,window)
        local enabled,dead=true,false
        local button
        local path=context.base..'menu_button_pos.json'
        local function savedPosition()
            local fs=context.env.fs
            if fs and type(fs.read)=='function'then
                local ok,value=pcall(function()return context.S.HttpService:JSONDecode(fs.read(path))end)
                if ok and type(value)=='table' and type(value.x)=='number' and type(value.y)=='number'
                    and value.x==value.x and value.y==value.y and math.abs(value.x)<math.huge and math.abs(value.y)<math.huge then
                    return runtime.UDim2.fromOffset(value.x,value.y)
                end
            end
            return runtime.UDim2.fromOffset(12,120)
        end
        local function save(position)
            local config=context.config
            if not config or type(config.writeSetting)~='function'then return end
            local ok,value=pcall(context.S.HttpService.JSONEncode,context.S.HttpService,{x=position.X.Offset,y=position.Y.Offset})
            if ok then config.writeSetting(path,value)end
        end
        local function create()
            button=createFloating(runtime)(context,{name='MenuButton',text='',color=runtime.Color3.fromRGB(205,205,205),
                background=runtime.Color3.fromRGB(16,16,16),pressedBackground=runtime.Color3.fromRGB(42,42,42),displayOrder=100,
                pos=savedPosition(),onMoved=save,onClick=function()if enabled and not dead then window:Toggle()end end})
            local icon=runtime.Instance.new('Frame',button.face)
            icon.Name='MenuSymbol';icon.BackgroundTransparency=1;icon.Active=false;icon.Size=runtime.UDim2.fromOffset(20,20)
            icon.AnchorPoint=runtime.Vector2.new(.5,.5);icon.Position=runtime.UDim2.fromScale(.5,.5)
            for index,geometry in ipairs({{0,0,9,2},{0,0,2,9},{11,18,9,2},{18,11,2,9}})do
                local stroke=runtime.Instance.new('Frame',icon);stroke.Name='CornerStroke'..index
                stroke.BorderSizePixel=0;stroke.BackgroundColor3=runtime.Color3.fromRGB(245,245,245)
                stroke.Position=runtime.UDim2.fromOffset(geometry[1],geometry[2]);stroke.Size=runtime.UDim2.fromOffset(geometry[3],geometry[4])
                stroke.Active=false
            end
        end
        local function refresh()
            if dead then return end
            local visible=enabled and isMobile(runtime)
            if visible and not button then create()end
            if button then button:SetVisible(visible)end
        end
        local api={}
        function api.SetEnabled(value)enabled=value==true;refresh()end
        function api.Destroy()
            if dead then return end;dead=true
            if button then button:Destroy();button=nil end
        end
        context.maid:Connect(context.S.UserInputService:GetPropertyChangedSignal('TouchEnabled'),refresh)
        context.maid:Connect(context.S.UserInputService:GetPropertyChangedSignal('KeyboardEnabled'),refresh)
        context.maid:Give(api.Destroy)
        return api
    end
end
