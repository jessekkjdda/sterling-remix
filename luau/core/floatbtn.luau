-- Initializer 604; construction 1271; parent selection 1272; callbacks 5658-5664/7985-7986.
return function(runtime)
    return function(context)
        local services, env = context.S, context.env
        local function parentGui(gui)
            if env.gethui then
                local ok = pcall(function() gui.Parent = env.gethui() end)
                if ok and gui.Parent then return end
            end
            local ok = pcall(function() gui.Parent = services.CoreGui end)
            if ok and gui.Parent then return end
            gui.Parent = context.LP:WaitForChild('PlayerGui')
        end
        local api = {}
        function api.new(config)
            local gui = runtime.Instance.new('ScreenGui')
            gui.Name = context.tag .. '_' .. (config.name or 'Btn')
            gui.ResetOnSpawn = false
            gui.DisplayOrder = 50
            local size = config.size or 50
            local button = runtime.Instance.new('TextButton')
            button.Size = runtime.UDim2.new(0, size, 0, size)
            button.Position = config.pos or runtime.UDim2.new(0.5, -size / 2, 0.8, -size / 2)
            button.BackgroundColor3 = config.color or runtime.Color3.fromRGB(50, 150, 255)
            button.BackgroundTransparency = 0.2
            button.BorderSizePixel = 0
            button.Selectable = false
            button.Text = config.text or ''
            button.TextColor3 = runtime.Color3.new(1, 1, 1)
            button.TextScaled = true
            button.Font = runtime.Enum.Font.GothamBold
            button.Parent = gui
            local corner = runtime.Instance.new('UICorner')
            corner.CornerRadius = runtime.UDim.new(1, 0)
            corner.Parent = button
            local dragging, moved = false, false
            local dragStart, startPosition
            button.InputBegan:Connect(function(input)
                if input.UserInputType ~= runtime.Enum.UserInputType.MouseButton1
                    and input.UserInputType ~= runtime.Enum.UserInputType.Touch then return end
                dragging, moved = true, false
                dragStart, startPosition = input.Position, button.Position
                input.Changed:Connect(function()
                    if input.UserInputState ~= runtime.Enum.UserInputState.End then return end
                    dragging = false
                    if moved then
                        if config.onMoved then pcall(config.onMoved, button.Position) end
                    elseif config.onClick then runtime.task.spawn(config.onClick) end
                end)
            end)
            button.InputChanged:Connect(function(input)
                if not dragging then return end
                if input.UserInputType ~= runtime.Enum.UserInputType.MouseMovement
                    and input.UserInputType ~= runtime.Enum.UserInputType.Touch then return end
                local delta = input.Position - dragStart
                if moved or not (delta.Magnitude < 6) then
                    moved = true
                    button.Position = runtime.UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X,
                        startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
                end
            end)
            parentGui(gui)
            context.maid:Give(gui)
            local result = {gui = gui, button = button, visible = true}
            function result:SetVisible(visible)
                self.visible = visible and true or false
                gui.Enabled = self.visible
            end
            function result:Toggle() self:SetVisible(not self.visible) end
            function result:Destroy() pcall(function() gui:Destroy() end) end
            return result
        end
        return api
    end
end
