-- Presentation only: highlight the existing Game HUD's mouse-lock artwork.
-- Native input, lock state, camera, handlers and button contents stay untouched.
return function(runtime)
    return function(context)
        local player,run=context.LP,context.S.RunService
        local blue=runtime.Color3.fromRGB(0,166,255)
        local white=runtime.Color3.new(1,1,1)
        local enabled,dead=false,false
        local gui,added,heartbeat;local scanAt=0
        local tracked={};local api={}
        local function same(a,b)
            return runtime.typeof(a)=='Color3' and runtime.typeof(b)=='Color3'
                and math.abs(a.R-b.R)<1e-6 and math.abs(a.G-b.G)<1e-6 and math.abs(a.B-b.B)<1e-6
        end
        local function nativeColor()
            -- A native write of blue while already blue emits no property signal.
            -- Read its source when restoring; never set or wrap this controller.
            local ok,value=pcall(function()
                local controller=context.knit.controller('MouseLockController')
                return controller and type(controller.Enabled)=='function' and controller.Enabled()
            end)
            if ok and type(value)=='boolean' then return value and blue or white end
            return nil
        end
        local function target(button)
            if not gui or not button:IsA('ImageButton')
                or (button.Name~='MouseLockComputer' and button.Name~='MouseLock') then return false end
            local game=button.Parent;local interface=game and game.Parent
            if not game or game.Name~='Game' or not game:IsA('Frame')
                or not interface or interface.Name~='Interface' or not interface:IsA('ScreenGui')
                or interface.Parent~=gui then return false end
            local icon,key=button:FindFirstChild('Icon'),button:FindFirstChild('Key')
            local actions=game:FindFirstChild('InGameActionsBar')
            return icon and icon:IsA('ImageLabel') and key and key:IsA('ImageLabel')
                and actions and actions:IsA('Frame') or false
        end
        local function forget(button,restore)
            local entry=tracked[button];if not entry then return end
            tracked[button]=nil
            for _,connection in ipairs(entry.connections) do connection:Disconnect() end
            if restore then pcall(function()
                if same(button.ImageColor3,blue) then
                    local color=nativeColor() or entry.native
                    if color then button.ImageColor3=color end
                end
            end) end
        end
        local function paint(button)
            local entry=tracked[button]
            if not enabled or not entry or entry.writing then return end
            if not target(button) then forget(button,true);return end
            if same(button.ImageColor3,blue) then return end
            entry.writing=true
            pcall(function() button.ImageColor3=blue end)
            entry.writing=false
        end
        local function track(button)
            if tracked[button] or not target(button) then return end
            local entry={native=button.ImageColor3,writing=false,connections={}}
            tracked[button]=entry
            entry.connections[#entry.connections+1]=button:GetPropertyChangedSignal('ImageColor3'):Connect(function()
                if entry.writing or tracked[button]~=entry then return end
                local value=button.ImageColor3
                -- Ignore our own blue, including deferred property notifications.
                if not same(value,blue) then entry.native=value end
                paint(button)
            end)
            entry.connections[#entry.connections+1]=button.AncestryChanged:Connect(function()
                if tracked[button]==entry and not target(button) then forget(button,true) end
            end)
            entry.connections[#entry.connections+1]=button:GetPropertyChangedSignal('Name'):Connect(function()
                if tracked[button]==entry and not target(button) then forget(button,true) end
            end)
            paint(button)
        end
        local function release()
            local buttons={};for button in pairs(tracked) do buttons[#buttons+1]=button end
            for _,button in ipairs(buttons) do forget(button,true) end
        end
        local function scan(force)
            if not enabled or dead then return end
            local nextGui=player:FindFirstChildOfClass('PlayerGui')
            if nextGui~=gui then
                release()
                if added then added:Disconnect();added=nil end
                gui=nextGui;scanAt=0
                if gui then
                    added=gui.DescendantAdded:Connect(function(child)
                        if not enabled or dead then return end
                        track(child)
                        if child.Parent then track(child.Parent) end
                    end)
                end
            end
            if not force and runtime.os.clock()<scanAt then return end
            scanAt=runtime.os.clock()+1
            for button in pairs(tracked) do if not target(button) then forget(button,true) end end
            if gui then for _,child in ipairs(gui:GetDescendants()) do track(child) end end
        end
        function api.SetEnabled(value)
            value=value==true
            if dead or value==enabled then return end
            enabled=value
            if enabled then
                scanAt=0;scan(true)
                heartbeat=run.Heartbeat:Connect(function() scan(false) end)
            else
                if heartbeat then heartbeat:Disconnect();heartbeat=nil end
                if added then added:Disconnect();added=nil end
                release();gui=nil;scanAt=0
            end
        end
        function api.Destroy()
            if dead then return end
            api.SetEnabled(false);dead=true
        end
        context.maid:Give(api.Destroy)
        return api
    end
end
