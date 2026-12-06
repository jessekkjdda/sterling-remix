-- Explicit local fixtures. This file never obtains live game instances.
return function()
    local fixture = {events = {}, pending = {}, time = 0, globals = {}, services = {}, instances = {}}
    local function record(name, ...)
        fixture.events[#fixture.events + 1] = {name, ...}
    end
    fixture.record = record
    local function signal(name)
        local result = {name = name, callbacks = {}, __kind = 'RBXScriptSignal'}
        function result:Connect(callback)
            record('Connect', name)
            local connection = {Connected = true, __kind = 'RBXScriptConnection'}
            function connection:Disconnect() self.Connected = false;record('Disconnect', name) end
            self.callbacks[#self.callbacks + 1] = {callback, connection}
            return connection
        end
        function result:Fire(...)
            for _, entry in table.clone(self.callbacks) do
                if entry[2].Connected then entry[1](...) end
            end
        end
        function result:Wait() record('Wait', name) end
        return result
    end
    fixture.signal = signal
    local function instance(name, className, parent)
        local value = {Name = name, ClassName = className or 'Folder', Parent = parent,
            __kind = 'Instance', children = {}, attributes = {}, signals = {}}
        fixture.instances[#fixture.instances + 1] = value
        if parent then parent.children[#parent.children + 1] = value end
        function value:FindFirstChild(childName, recursive)
            record('FindFirstChild', self.Name, childName, recursive)
            for _, child in fixture.instances do if child.Name == childName and child.Parent == self then return child end end
            if recursive then
                for _, child in fixture.instances do if child.Parent == self then
                    local found = child:FindFirstChild(childName, true)
                    if found then return found end
                end end
            end
            return nil
        end
        function value:GetAttributes() record('GetAttributes',self.Name);return table.clone(self.attributes) end
        function value:GetAttributeChangedSignal(attribute)
            self.signals['attr:'..attribute]=self.signals['attr:'..attribute] or signal(self.Name..'.Attribute.'..attribute)
            return self.signals['attr:'..attribute]
        end
        function value:GetFullName()
            local names={self.Name};local parent=self.Parent
            while parent do table.insert(names,1,parent.Name);parent=parent.Parent end
            return table.concat(names,'.')
        end
        function value:WaitForChild(childName)
            record('WaitForChild', self.Name, childName)
            return self:FindFirstChild(childName)
        end
        function value:FindFirstChildOfClass(kind)
            record('FindFirstChildOfClass',self.Name,kind)
            for _,child in fixture.instances do if child.Parent==self and child.ClassName==kind then return child end end
            return nil
        end
        function value:FindFirstChildWhichIsA(kind,recursive)
            record('FindFirstChildWhichIsA',self.Name,kind,recursive)
            local function search(parent)
                for _,child in fixture.instances do if child.Parent==parent and child:IsA(kind) then return child end end
                if recursive then for _,child in fixture.instances do if child.Parent==parent then local found=search(child);if found then return found end end end end
                return nil
            end
            return search(self)
        end
        function value:GetChildren()
            record('GetChildren', self.Name)
            local result = {}
            for _, child in fixture.instances do if child.Parent == self then result[#result + 1] = child end end
            return result
        end
        function value:GetDescendants()
            record('GetDescendants', self.Name)
            local result = {}
            local function walk(node)
                for _, child in fixture.instances do
                    if child.Parent == node then result[#result + 1] = child;walk(child) end
                end
            end
            walk(self)
            return result
        end
        function value:IsA(kind)
            if kind=='Instance' or kind==self.ClassName then return true end
            if kind=='BasePart' then return table.find({'Part','MeshPart','WedgePart','UnionOperation'},self.ClassName)~=nil end
            if kind=='GuiObject' then return table.find({'Frame','TextLabel','TextButton','TextBox','ImageLabel','ImageButton','ScrollingFrame'},self.ClassName)~=nil end
            if kind=='GuiButton' then return self.ClassName=='ImageButton' or self.ClassName=='TextButton' end
            if kind=='Clothing' then return self.ClassName=='Shirt' or self.ClassName=='Pants' end
            if kind=='JointInstance' then return table.find({'Weld','Motor','Motor6D','Snap','Glue','ManualWeld'},self.ClassName)~=nil end
            return false
        end
        function value:GetAttribute(key) return self.attributes[key] end
        function value:SetAttribute(key, item) self.attributes[key] = item;record('SetAttribute',self.Name,key,item) end
        function value:GetPropertyChangedSignal(key)
            self.signals[key] = self.signals[key] or signal(self.Name .. '.' .. key)
            return self.signals[key]
        end
        function value:Destroy() self.Parent = nil;record('Destroy', self.Name) end
        function value:Clone()
            record('Clone',self.Name)
            local mapping={}
            local function copy(source,parent)
                local target=instance(source.Name,source.ClassName,parent)
                mapping[source]=target
                for key,item in source do
                    if type(item)~='function' and key~='Parent' and key~='children' and key~='signals' and key~='attributes'
                        and not (type(item)=='table' and item.__kind=='RBXScriptSignal') then target[key]=item end
                end
                target.attributes=table.clone(source.attributes)
                for _,child in table.clone(fixture.instances) do if child.Parent==source then copy(child,target) end end
                return target
            end
            local target=copy(self,nil)
            for _,cloned in mapping do for key,item in cloned do if mapping[item] then cloned[key]=mapping[item] end end end
            return target
        end
        function value:IsDescendantOf(root)
            local node = self.Parent
            while node do if node == root then return true end;node = node.Parent end
            return false
        end
        function value:IsAncestorOf(other) return other:IsDescendantOf(self) end
        value.DescendantAdded = signal(name .. '.DescendantAdded')
        value.ChildAdded = signal(name .. '.ChildAdded')
        value.ChildRemoved = signal(name .. '.ChildRemoved')
        if className=='Player' then
            value.CharacterAdded=signal(name..'.CharacterAdded')
            value.CharacterRemoving=signal(name..'.CharacterRemoving')
        end
        return setmetatable(value,{__index=function(self,key)
            for _,child in fixture.instances do if child.Name==key and child.Parent==self then return child end end
            return nil
        end})
    end
    fixture.instance = instance
    local runtime = {_G = {}, math = math, __budget = 1000000}
    runtime.getgenv = function() return fixture.globals end
    runtime.typeof = function(value) return type(value) == 'table' and value.__kind or typeof(value) end
    runtime.warn = function(...) record('warn', ...) end
    runtime.print = function(...) record('print', ...) end
    runtime.getfenv = function() return runtime end
    runtime.Color3={new=function(r,g,b) return {__kind='Color3',R=r,G=g,B=b} end,
        fromRGB=function(r,g,b) return {__kind='Color3',R=r/255,G=g/255,B=b/255} end}
    runtime.require = function(module)
        record('require', module and module.Name)
        if not module then error('fixture missing ModuleScript', 0) end
        if module.requireError then error(module.requireError, 0) end
        return module.moduleValue
    end
    runtime.os = {clock = function() return 123.5 + fixture.time end,
        time = function() return 1700000000 + math.floor(fixture.time) end,
        date = function() return '12:34:56' end}
    runtime.task = {
        wait = function(delay) fixture.time += delay or 1 / 60;record('task.wait', delay);return delay or 1 / 60 end,
        spawn = function(callback, ...) local entry = {kind = 'spawn', callback = callback, args = table.pack(...)};fixture.pending[#fixture.pending + 1] = entry;return entry end,
        defer = function(callback, ...) local entry = {kind = 'defer', callback = callback, args = table.pack(...)};fixture.pending[#fixture.pending + 1] = entry;return entry end,
        delay = function(delay, callback, ...) local entry = {kind = 'delay', delay = delay, callback = callback, args = table.pack(...)};fixture.pending[#fixture.pending + 1] = entry;return entry end,
        cancel = function(thread) thread.cancelled = true;record('task.cancel') end,
    }
    local game = instance('game', 'DataModel')
    runtime.game = game
    game.Loaded = signal('game.Loaded')
    function game:IsLoaded() return true end
    function game:GetService(name)
        record('GetService', name)
        if not fixture.services[name] then fixture.services[name] = instance(name, name, game) end
        return fixture.services[name]
    end
    local players = game:GetService('Players')
    players.PlayerAdded = signal('Players.PlayerAdded');players.PlayerRemoving = signal('Players.PlayerRemoving')
    local player = instance('LocalPlayer', 'Player', players)
    players.LocalPlayer = player
    player.OnTeleport = signal('LocalPlayer.OnTeleport')
    player.UserId = 123
    player.DisplayName = 'Fixture Player'
    player.PlayerGui = instance('PlayerGui', 'PlayerGui', player)
    player.PlayerScripts = instance('PlayerScripts', 'PlayerScripts', player)
    function players:GetPlayers()
        record('GetPlayers')
        local result = {}
        for _, child in players.children do if child.ClassName == 'Player' and child.Parent == players then result[#result + 1] = child end end
        return result
    end
    fixture.runtime = runtime
    return fixture
end
