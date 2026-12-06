-- UI-only skin + mobile visibility. Original gameplay modules stay unchanged.
local createOriginal=require('../features/uisettings')
local isMobile=require('./mobile_device')
return function(runtime)
    return function(context)
        local scoped=table.clone(context);scoped.env=table.clone(context.env)
        scoped.env.fn=function(name)
            if name=='getcustomasset' or name=='getsynasset' then return nil end
            return context.env.fn(name)
        end
        local localRuntime=table.clone(runtime);local guis,buttons,tracked={},{},{}
        localRuntime.Instance={new=function(class,parent)
            local node=runtime.Instance.new(class,parent)
            if class=='ScreenGui' then node.Enabled=isMobile(runtime);guis[#guis+1]=node end
            if class=='ImageButton' then buttons[#buttons+1]=node end
            return node
        end}
        local function paint()
            local mobile=isMobile(runtime)
            for _,gui in ipairs(guis) do if gui.Parent then gui.Enabled=mobile end end
            for _,button in ipairs(buttons) do if button.Parent then
                button.Visible=mobile;button.BackgroundColor3=runtime.Color3.fromRGB(25,27,30)
                button.Size=runtime.UDim2.fromOffset(180,44)
                button.BackgroundTransparency=.05;button.Image=''
                for _,child in ipairs(button:GetChildren()) do
                    if child:IsA('TextLabel') then
                        child.Text='sterling remix';child.TextColor3=runtime.Color3.fromRGB(235,238,242)
                        child.Size=runtime.UDim2.new(1,-16,1,0);child.Position=runtime.UDim2.fromOffset(8,0)
                        child.TextSize=13;child.TextScaled=false;child.TextWrapped=false;child.TextTruncate=runtime.Enum.TextTruncate.None
                    end
                    if child:IsA('UICorner') then child.CornerRadius=runtime.UDim.new(0,12) end
                    if child:IsA('UIStroke') then child.Color=runtime.Color3.fromRGB(184,190,198) end
                end
                if not tracked[button] then
                    tracked[button]=true
                    local fitting=false;local gui=button.Parent
                    local function bounds()
                        if fitting or not button.Parent then return end
                        local available=gui.AbsoluteSize
                        if not available or available.X<=0 or available.Y<=0 then return end
                        local old=button.Position
                        local x=math.clamp(old.X.Offset,0,math.max(0,available.X-button.Size.X.Offset))
                        local y=math.clamp(old.Y.Offset,0,math.max(0,available.Y-button.Size.Y.Offset))
                        if old.X.Scale==0 and old.Y.Scale==0 and old.X.Offset==x and old.Y.Offset==y then return end
                        fitting=true;button.Position=runtime.UDim2.fromOffset(x,y);fitting=false
                    end
                    context.maid:Connect(button:GetPropertyChangedSignal('Position'),bounds)
                    context.maid:Connect(gui:GetPropertyChangedSignal('AbsoluteSize'),bounds)
                    bounds()
                end
            end end
        end
        createOriginal(localRuntime)(scoped);paint()
        local option=context.ui.toggles.MobileMenuButton
        if option then option:OnChanged(function() runtime.task.defer(paint) end) end
        local input=context.S.UserInputService
        context.maid:Connect(input:GetPropertyChangedSignal('TouchEnabled'),paint)
        context.maid:Connect(input:GetPropertyChangedSignal('KeyboardEnabled'),paint)
    end
end
