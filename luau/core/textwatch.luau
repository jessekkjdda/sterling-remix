-- core/textwatch: initializer 641; class methods 1421-1429.
-- transform receives (instance, originalText).
return function(runtime)
    return function(context)
        local Maid = context.Maid
        local TextWatch = {}
        TextWatch.__index = TextWatch

        local function isText(object)
            return object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")
        end

        function TextWatch.new(transform)
            return setmetatable({transform = transform, records = {}, sub = Maid.new(),
                running = false, added = 0}, TextWatch)
        end

        function TextWatch:_apply(object, record)
            local ok, text = pcall(self.transform, object, record.orig)
            if ok and type(text) == "string" and text ~= record.orig then
                record.masked = text
                if object.Text ~= text then object.Text = text end
            else
                record.masked = nil
                if object.Text ~= record.orig then object.Text = record.orig end
            end
        end

        function TextWatch:_prune()
            for object, record in pairs(self.records) do
                if not object.Parent then
                    if record.conn then record.conn:Disconnect() end
                    self.records[object] = nil
                end
            end
        end

        function TextWatch:Watch(object)
            if not self.running or self.records[object] or not isText(object) then return end
            local record = {orig = object.Text}
            self.records[object] = record
            record.conn = object:GetPropertyChangedSignal("Text"):Connect(function()
                local current = object.Text
                if record.masked and current == record.masked then return end
                record.orig = current
                self:_apply(object, record)
            end)
            self.added += 1
            if self.added % 250 == 0 then self:_prune() end
            self:_apply(object, record)
        end

        function TextWatch:AddRoot(root)
            if not root or not self.running then return end
            for _, object in ipairs(root:GetDescendants()) do self:Watch(object) end
            self:Watch(root)
            self.sub:Give(root.DescendantAdded:Connect(function(object) self:Watch(object) end))
        end

        function TextWatch:Start()
            self.running = true
        end

        function TextWatch:Refresh()
            for object, record in pairs(self.records) do self:_apply(object, record) end
        end

        function TextWatch:Stop()
            self.running = false
            self.sub:Clean()
            for object, record in pairs(self.records) do
                if record.conn then record.conn:Disconnect() end
                if record.masked then pcall(function() object.Text = record.orig end) end
            end
            self.records = {}
        end

        return TextWatch
    end
end
