-- Fit the current Winds controls using their real rows, retaining its style and interaction model.
local isMobile=require('./mobile_device')
return function(runtime)
    local mobile=isMobile(runtime)
    local api={}
    function api.Header(panel)
        panel.HeaderHeight=84;panel.Header.Size=runtime.UDim2.new(1,0,0,84)
        panel.Header.ModuleName.Position=runtime.UDim2.new(.073,0,0,22)
        panel.Header.Description.Position=runtime.UDim2.new(.073,0,0,39)
        panel.Header.Keybind.Position=runtime.UDim2.new(.052,0,0,63)
        panel.Header.Toggle.Position=runtime.UDim2.new(.82,0,0,65)
        local first=true
        for _,child in ipairs(panel.Header:GetChildren())do if child.Name=='Divider'then
            child.Position=runtime.UDim2.new(.5,0,0,first and 55 or 84);first=false
        end end
    end
    function api.Input(panel,item,owner,height)
        local field=item.Input;local title
        for _,child in ipairs(panel.Options:GetChildren())do
            if child:IsA('TextLabel') and child.LayoutOrder==field.LayoutOrder then title=child end
        end
        local minimum=height or(mobile and 28 or 24)
        field.Size=runtime.UDim2.new(field.Size.X.Scale,field.Size.X.Offset,0,minimum)
        if not title then return end
        local row=runtime.Instance.new('Frame');row.Name='InputField';row.BackgroundTransparency=1;row.BorderSizePixel=0
        row.LayoutOrder=field.LayoutOrder;row.Size=runtime.UDim2.fromOffset(207,13+4+minimum);row.Parent=panel.Options
        owner.instances[#owner.instances+1]=row
        title.Parent=row;title.Position=runtime.UDim2.fromOffset(0,0)
        field.Parent=row;field.Position=runtime.UDim2.fromOffset(0,17)
        item.Frame=row;item.Title=title
    end
    function api.Height(panel)
        local list=panel.Options:FindFirstChildOfClass('UIListLayout')
        if list then list.Padding=runtime.UDim.new(0,10)end
        local padding=panel.Options:FindFirstChildOfClass('UIPadding')
        if padding then padding.PaddingTop=runtime.UDim.new(0,12);padding.PaddingBottom=runtime.UDim.new(0,12)end
        local total,count=0,0
        for _,child in ipairs(panel.Options:GetChildren())do
            if child:IsA('GuiObject') and child.Visible~=false then
                local minimum=child.Name=='Slider' and(mobile and 40 or 32)or child.Name=='Checkbox' and(mobile and 32 or 24)
                if minimum and child.Size.Y.Offset<minimum then child.Size=runtime.UDim2.new(child.Size.X.Scale,child.Size.X.Offset,0,minimum)end
                total+=child.Size.Y.Offset;count+=1
            end
        end
        return count>0 and total+(count-1)*10+24 or 0
    end
    return api
end
