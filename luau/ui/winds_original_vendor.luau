-- Native Winds UI; component declarations and callback bodies retained.
local createPerformance=require('../core/performance')
local createPointerDrag=require('./pointer_drag')
return function(runtime)
 local game=runtime.game;local workspace=runtime.workspace or game:GetService('Workspace')
 local Enum,Font,TweenInfo=runtime.Enum,runtime.Font,runtime.TweenInfo
 local Color3,ColorSequence,ColorSequenceKeypoint=runtime.Color3,runtime.ColorSequence,runtime.ColorSequenceKeypoint
 local NumberSequence,NumberSequenceKeypoint=runtime.NumberSequence,runtime.NumberSequenceKeypoint
 local UDim,UDim2,Vector2,Vector3,CFrame=runtime.UDim,runtime.UDim2,runtime.Vector2,runtime.Vector3,runtime.CFrame
 local os,typeof,UserSettings,warn=runtime.os,runtime.typeof,runtime.UserSettings,runtime.warn
 local performance=createPerformance(runtime)
 local private={};local function getgenv() return private end
 local LPH_NO_VIRTUALIZE,convertStringToTable,convertTableToString,optionSkibidi
 local function cloneref(value)
  if type(runtime.cloneref)=='function' then local ok,result=pcall(runtime.cloneref,value);if ok then return result end end
  return value
 end
 local memory,folders={},{}
 local function isfolder(path) return folders[path]==true end
 local function makefolder(path) folders[path]=true end
 local function isfile(path) return memory[path]~=nil end
 local function readfile(path) return memory[path] end
 local owner={connections={},callbacks={},instances={},threads={},tweens={},dead=false}
 local saving
 local function writefile(path,value)
  memory[path]=value
  if not saving and owner.onSave then saving=true;local ok,err=pcall(owner.onSave);saving=false;if not ok then warn(err) end end
 end
 local function ownedConnect(signal,callback)
  local connection=signal:Connect(function(...) if not owner.dead then return callback(...) end end)
  owner.connections[#owner.connections+1]=connection
  local handlers=owner.callbacks[signal] or {};owner.callbacks[signal]=handlers;handlers[#handlers+1]={callback=callback,connection=connection}
  return connection
 end
 local function ownedOnce(signal,callback)
  local connection;connection=ownedConnect(signal,function(...) connection:Disconnect();return callback(...) end);return connection
 end
 local Instance={new=function(class,parent)
  local instance=runtime.Instance.new(class,parent);owner.instances[#owner.instances+1]=instance;return instance
 end}
 local task={wait=runtime.task.wait}
 for _,kind in {'spawn','defer','delay'} do task[kind]=function(...)
  local args=table.pack(...);local index=kind=='delay' and 2 or 1;local callback=args[index]
  args[index]=function(...) if not owner.dead then return callback(...) end end
  local thread=runtime.task[kind](table.unpack(args,1,args.n));owner.threads[#owner.threads+1]=thread;return thread
 end end
 local effects={}
 for _,effect in ipairs(game:GetService('Lighting'):GetChildren()) do
  if effect:IsA('DepthOfFieldEffect') then effects[effect]=effect.Enabled end
 end

if not LPH_NO_VIRTUALIZE then
	getgenv().LPH_NO_VIRTUALIZE = function(f) return f end
end

local GG = {
	Language = {
		CheckboxEnabled = "Enabled",
		CheckboxDisabled = "Disabled",
		SliderValue = "Value",
		DropdownSelect = "Select",
		DropdownNone = "None",
		DropdownSelected = "Selected",
		ButtonClick = "Click",
		TextboxEnter = "Enter",
		ModuleEnabled = "Enabled",
		ModuleDisabled = "Disabled",
		TabGeneral = "General",
		TabSettings = "Settings",
		Loading = "Loading...",
		Error = "Error",
		Success = "Success"
	}
}

local SelectedLanguage = GG.Language

function convertStringToTable(inputString)
	local result = {}
	for value in string.gmatch(inputString, "([^,]+)") do
		local trimmedValue = value:match("^%s*(.-)%s*$")
		table.insert(result, trimmedValue)
	end

	return result
end

function convertTableToString(inputTable)
	return table.concat(inputTable, ", ")
end

if not isfolder then
	function isfolder() return false end
end

if not makefolder then
	function makefolder() end
end

if not writefile then
	function writefile() end
end

if not readfile then
	function readfile() return nil end
end

local UserInputService = cloneref(game:GetService('UserInputService'))
local ContentProvider = cloneref(game:GetService('ContentProvider'))
local TweenService = runtime.UiTweenService or cloneref(game:GetService('TweenService'))
local HttpService = cloneref(game:GetService('HttpService'))
local TextService = cloneref(game:GetService('TextService'))
local RunService = cloneref(game:GetService('RunService'))
local Lighting = cloneref(game:GetService('Lighting'))
local Players = cloneref(game:GetService('Players'))
local LocalPlayer = Players.LocalPlayer
local CoreGui = cloneref(game:GetService('CoreGui'))
local Debris = cloneref(game:GetService('Debris'))
local pointer=createPointerDrag(runtime,function()
 return not owner.dead and (not owner.gui or owner.gui.Parent~=nil and owner.gui.Enabled~=false)
end)

local mouse = Players.LocalPlayer:GetMouse()
local old_winds = CoreGui:FindFirstChild('SterlingRemix_Winds')

if old_winds then
	Debris:AddItem(old_winds, 0)
end

if not isfolder("winds") then
	makefolder("winds")
end

local Connections = setmetatable({
	disconnect = function(self, connection)
		if not self[connection] then
			return
		end

		self[connection]:Disconnect()
		self[connection] = nil
	end,
	disconnect_all = function(self)
		for _, value in self do
			if typeof(value) == 'function' then
				continue
			end

			value:Disconnect()
		end
	end
}, Connections)

local Util = setmetatable({
	map = function(self: any, value: number, in_minimum: number, in_maximum: number, out_minimum: number, out_maximum: number)
		return (value - in_minimum) * (out_maximum - out_minimum) / (in_maximum - in_minimum) + out_minimum
	end,
	viewport_point_to_world = function(self: any, location: any, distance: number)
		local unit_ray = workspace.CurrentCamera:ScreenPointToRay(location.X, location.Y)

		return unit_ray.Origin + unit_ray.Direction * distance
	end,
	get_offset = function(self: any)
		local viewport_size_Y = workspace.CurrentCamera.ViewportSize.Y

		return self:map(viewport_size_Y, 0, 2560, 8, 56)
	end
}, Util)

local AcrylicBlur = {}
AcrylicBlur.__index = AcrylicBlur

function AcrylicBlur.new(object: GuiObject)
	local self = setmetatable({
		_object = object,
		_folder = nil,
		_frame = nil,
		_root = nil
	}, AcrylicBlur)

	self:setup()

	return self
end

function AcrylicBlur:create_folder()
	local old_folder = workspace.CurrentCamera:FindFirstChild('AcrylicBlur')

	if old_folder then
		Debris:AddItem(old_folder, 0)
	end

	local folder = Instance.new('Folder')
	folder.Name = 'AcrylicBlur'
	folder.Parent = workspace.CurrentCamera

	self._folder = folder
end

function AcrylicBlur:create_depth_of_fields()
	local depth_of_fields = Lighting:FindFirstChild('AcrylicBlur') or Instance.new('DepthOfFieldEffect')
	depth_of_fields.FarIntensity = 0
	depth_of_fields.FocusDistance = 0.05
	depth_of_fields.InFocusRadius = 0.1
	depth_of_fields.NearIntensity = 1
	depth_of_fields.Name = 'AcrylicBlur'
	depth_of_fields.Parent = Lighting
    self._effect=depth_of_fields

	for _, object in Lighting:GetChildren() do
		if not object:IsA('DepthOfFieldEffect') then
			continue
		end

		if object == depth_of_fields then
			continue
		end

		Connections[object] = ownedConnect(object:GetPropertyChangedSignal('FarIntensity'),function()
			object.FarIntensity = 0
		end)

		object.FarIntensity = 0
	end
end

function AcrylicBlur:create_frame()
	local frame = Instance.new('Frame')
	frame.Size = UDim2.new(1, 0, 1, 0)
	frame.Position = UDim2.new(0.5, 0, 0.5, 0)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Parent = self._object

	self._frame = frame
end

function AcrylicBlur:create_root()
	local part = Instance.new('Part')
	part.Name = 'Root'
	part.Color = Color3.new(0, 0, 0)
	part.Material = Enum.Material.Glass
	part.Size = Vector3.new(1, 1, 0)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Locked = true
	part.CastShadow = false
	part.Transparency = 0.98
	part.Parent = self._folder

	local specialMesh = Instance.new('SpecialMesh')
	specialMesh.MeshType = Enum.MeshType.Brick
	specialMesh.Offset = Vector3.new(0, 0, -0.000001)
	specialMesh.Parent = part

	self._root = part
end

function AcrylicBlur:setup()
	self:create_depth_of_fields()
	self:create_folder()
	self:create_root()

	self:create_frame()
	self:render(0.001)

	self:check_quality_level()
end

function AcrylicBlur:render(distance: number)
	local positions = {
		top_left = Vector2.new(),
		top_right = Vector2.new(),
		bottom_right = Vector2.new(),
	}

	local function update_positions(size: any, position: any)
		positions.top_left = position
		positions.top_right = position + Vector2.new(size.X, 0)
		positions.bottom_right = position + size
	end

	local function update()
		if self._shown==false or self._quality_visible==false then return end
		local top_left = positions.top_left
		local top_right = positions.top_right
		local bottom_right = positions.bottom_right

		local top_left3D = Util:viewport_point_to_world(top_left, distance)
		local top_right3D = Util:viewport_point_to_world(top_right, distance)
		local bottom_right3D = Util:viewport_point_to_world(bottom_right, distance)

		local width = (top_right3D - top_left3D).Magnitude
		local height = (top_right3D - bottom_right3D).Magnitude

		if not self._root then
			return
		end

		self._root.CFrame = CFrame.fromMatrix((top_left3D + bottom_right3D) / 2, workspace.CurrentCamera.CFrame.XVector, workspace.CurrentCamera.CFrame.YVector, workspace.CurrentCamera.CFrame.ZVector)
		self._root.Mesh.Scale = Vector3.new(width, height, 0)
	end

	local function on_change()
		local offset = Util:get_offset()
		local size = self._frame.AbsoluteSize - Vector2.new(offset, offset)
		local position = self._frame.AbsolutePosition + Vector2.new(offset / 2, offset / 2)

		update_positions(size, position)
		task.spawn(update)
	end

	Connections['cframe_update'] = ownedConnect(workspace.CurrentCamera:GetPropertyChangedSignal('CFrame'),update)
	Connections['viewport_size_update'] = ownedConnect(workspace.CurrentCamera:GetPropertyChangedSignal('ViewportSize'),update)
	Connections['field_of_view_update'] = ownedConnect(workspace.CurrentCamera:GetPropertyChangedSignal('FieldOfView'),update)

	Connections['frame_absolute_position'] = ownedConnect(self._frame:GetPropertyChangedSignal('AbsolutePosition'),on_change)
	Connections['frame_absolute_size'] = ownedConnect(self._frame:GetPropertyChangedSignal('AbsoluteSize'),on_change)

	self._update=on_change
	task.spawn(update)
end

function AcrylicBlur:check_quality_level()
	local game_settings = UserSettings().GameSettings
	local quality_level = game_settings.SavedQualityLevel.Value

	if quality_level < 8 then
		self:change_visiblity(false)
	end

	Connections['quality_level'] = ownedConnect(game_settings:GetPropertyChangedSignal('SavedQualityLevel'),function()
		local game_settings = UserSettings().GameSettings
		local quality_level = game_settings.SavedQualityLevel.Value

		self:change_visiblity(quality_level >= 8)
	end)
end

function AcrylicBlur:change_visiblity(state: boolean)
	self._quality_visible=state
    local visible=self._shown~=false and state
    self._root.Transparency=visible and .98 or 1
    if self._effect then self._effect.Enabled=visible end
    if visible and self._update then self._update() end
end

local Config = setmetatable({
	save = function(self: any, file_name: any, config: any)
		local success_save, result = pcall(function()
			local flags = HttpService:JSONEncode(config)
			writefile('winds/'..file_name..'.json', flags)
		end)

		if not success_save then
			warn('failed to save config', result)
		end
	end,
	load = function(self: any, file_name: any, config: any)
		local success_load, result = pcall(function()
			if not isfile('winds/'..file_name..'.json') then
				self:save(file_name, config)

				return
			end

			local flags = readfile('winds/'..file_name..'.json')

			if not flags then
				self:save(file_name, config)

				return
			end

			return HttpService:JSONDecode(flags)
		end)

		if not success_load then
			warn('failed to load config', result)
		end

		if not result then
			result = {
				_flags = {},
				_keybinds = {},
				_library = {}
			}
		end

		return result
	end
}, Config)

local Library = {
	_config = Config:load(game.GameId),

	_choosing_keybind = false,
	_device = nil,

	_ui_open = true,
	_ui_scale = 1,
	_ui_loaded = false,
	_ui = nil,

	_dragging = false,
	_drag_start = nil,
	_container_position = nil
}
Library.__index = Library

function Library.new()
	local self = setmetatable({
		_loaded = false,
		_tab = 0,
	}, Library)

	self:create_ui()

	return self
end

Library._all_modules = {}

local NotifyGui = Instance.new("ScreenGui")
NotifyGui.Name = "WindsNotifications"
NotifyGui.ResetOnSpawn = false
NotifyGui.IgnoreGuiInset = true
NotifyGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
NotifyGui.Parent = CoreGui

local NotificationContainer = Instance.new("Frame")
NotificationContainer.Name = "AppleNotifications"
NotificationContainer.Size = UDim2.new(0, 340, 1, -40)
NotificationContainer.Position = UDim2.new(0, 20, 1, -20)
NotificationContainer.AnchorPoint = Vector2.new(0, 1)
NotificationContainer.BackgroundTransparency = 1
NotificationContainer.ClipsDescendants = false
NotificationContainer.Parent = NotifyGui

local UIListLayout = Instance.new("UIListLayout")
UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
UIListLayout.Padding = UDim.new(0, 12)
UIListLayout.Parent = NotificationContainer

local BG_CARD   = Color3.fromRGB(20,21,23)
local STROKE    = Color3.fromRGB(58,62,68)
local TEXT_MAIN = Color3.fromRGB(235,238,242)
local TEXT_SUB  = Color3.fromRGB(158,164,172)
local ACCENT_PRIMARY = Color3.fromRGB(184,190,198)
local ACCENT_GLOW = Color3.fromRGB(219,224,230)

function Library.SendNotification(settings)
	local Notification = Instance.new("Frame")
	Notification.Size = UDim2.new(0, 240, 0, 48)
	Notification.BackgroundTransparency = 1
	Notification.Parent = NotificationContainer

	local Card = Instance.new("Frame")
	Card.Size = UDim2.new(1, 0, 1, 0)
	Card.BackgroundColor3 = BG_CARD
	Card.BackgroundTransparency = 0.1
	Card.BorderSizePixel = 0
	Card.Parent = Notification

	local Corner = Instance.new("UICorner")
	Corner.CornerRadius = UDim.new(0, 14)
	Corner.Parent = Card

	local Stroke = Instance.new("UIStroke")
	Stroke.Color = STROKE
	Stroke.Transparency = 0.7
	Stroke.Thickness = 1
	Stroke.Parent = Card

	local Icon = Instance.new("ImageLabel")
	Icon.BackgroundTransparency = 1
	Icon.Size = UDim2.new(0, 16, 0, 16)
	Icon.Position = UDim2.new(0, 14, 0.5, 0)
	Icon.AnchorPoint = Vector2.new(0, 0.5)
	Icon.Image = settings.icon or ""
	Icon.ImageColor3 = settings.iconColor or Color3.fromRGB(200, 200, 200)
	Icon.Parent = Card

	local Title = Instance.new("TextLabel")
	Title.Text = settings.title or "notification"
	Title.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		Enum.FontWeight.Medium
	)
	Title.TextSize = 13
	Title.TextColor3 = TEXT_MAIN
	Title.BackgroundTransparency = 1
	Title.Position = UDim2.new(0, 44, 0, 8)
	Title.Size = UDim2.new(1, -56, 0, 16)
	Title.TextXAlignment = Enum.TextXAlignment.Left
	Title.TextTruncate = Enum.TextTruncate.AtEnd
	Title.Parent = Card

	local Body = Instance.new("TextLabel")
	Body.Text = settings.text or ""
	Body.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		Enum.FontWeight.Regular
	)
	Body.TextSize = 11
	Body.TextColor3 = TEXT_SUB
	Body.BackgroundTransparency = 1
	Body.Position = UDim2.new(0, 44, 0, 24)
	Body.Size = UDim2.new(1, -56, 0, 16)
	Body.TextWrapped = false
	Body.TextTruncate = Enum.TextTruncate.AtEnd
	Body.TextXAlignment = Enum.TextXAlignment.Left
	Body.Parent = Card

	Card.Position = UDim2.new(-1, 0, 0, 0)
	TweenService:Create(
		Card,
		TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0, 0, 0, 0) }
	):Play()

	task.delay(settings.duration or 3, function()
		TweenService:Create(
			Card,
			TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.In),
			{ Position = UDim2.new(-1, 0, 0, 0), BackgroundTransparency = 1 }
		):Play()

		task.delay(0.35, function()
			Notification:Destroy()
		end)
	end)
end

function Library:get_screen_scale()
	local viewport_size_x = workspace.CurrentCamera.ViewportSize.X

	self._ui_scale = viewport_size_x / 1400
end

function Library:get_device()
	local device = 'Unknown'

	if not UserInputService.TouchEnabled and UserInputService.KeyboardEnabled and UserInputService.MouseEnabled then
		device = 'PC'
	elseif UserInputService.TouchEnabled then
		device = 'Mobile'
	elseif UserInputService.GamepadEnabled then
		device = 'Console'
	end

	self._device = device
end

function Library:removed(action: any)
	ownedOnce(self._ui.AncestryChanged,action)
end

function Library:flag_type(flag: any, flag_type: any)
	if not Library._config._flags[flag] then
		return
	end

	return typeof(Library._config._flags[flag]) == flag_type
end

function Library:remove_table_value(__table: any, table_value: string)
	for index, value in __table do
		if value ~= table_value then
			continue
		end

		table.remove(__table, index)
	end
end

function Library:create_ui()
	local old_Winds = CoreGui:FindFirstChild('Winds')

	if old_Winds then
		Debris:AddItem(old_Winds, 0)
	end

	local Winds = Instance.new('ScreenGui')
	Winds.ResetOnSpawn = false
	Winds.Name = 'SterlingRemix_Winds'
	Winds.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Winds.Parent = CoreGui

	local Container = Instance.new('Frame')
	Container.ClipsDescendants = true
	Container.BorderColor3 = Color3.fromRGB(0, 0, 0)
	Container.AnchorPoint = Vector2.new(0.5, 0.5)
	Container.Name = 'Container'
	Container.BackgroundColor3 = Color3.fromRGB(13,14,16)
	Container.Position = UDim2.new(0.5, 0, 0.5, 0)
	Container.Size = UDim2.new(0, 0, 0, 0)
	Container.Active = true
	Container.BorderSizePixel = 0
	Container.Parent = Winds

	local UICorner = Instance.new('UICorner')
	UICorner.CornerRadius = UDim.new(0, 16)
	UICorner.Parent = Container

	local Handler = Instance.new('Frame')
	Handler.BackgroundTransparency = 1
	Handler.Name = 'Handler'
	Handler.BorderColor3 = Color3.fromRGB(0, 0, 0)
	Handler.Size = UDim2.new(0, 698, 0, 479)
	Handler.BorderSizePixel = 0
	Handler.BackgroundColor3 = Color3.fromRGB(235,238,242)
	Handler.Parent = Container

	local SearchContainer = Instance.new("Frame")
	SearchContainer.Name = "SearchContainer"
	SearchContainer.Size = UDim2.new(0, 240, 0, 34)
	SearchContainer.Position = UDim2.new(0, 165, 0, 12)
	SearchContainer.AnchorPoint = Vector2.new(0, 0)
	SearchContainer.BackgroundColor3 = Color3.fromRGB(25,27,30)
	SearchContainer.BackgroundTransparency = 0.1
	SearchContainer.BorderSizePixel = 0
	SearchContainer.Parent = Handler

	local SearchCorner = Instance.new("UICorner")
	SearchCorner.CornerRadius = UDim.new(1, 0)
	SearchCorner.Parent = SearchContainer

	local SearchStroke = Instance.new("UIStroke")
	SearchStroke.Color = Color3.fromRGB(49,53,59)
	SearchStroke.Transparency = 0.5
	SearchStroke.Parent = SearchContainer

	local SearchIcon = Instance.new("ImageButton")
	SearchIcon.Size = UDim2.new(0, 18, 0, 18)
	SearchIcon.Position = UDim2.new(0, 8, 0.5, 0)
	SearchIcon.AnchorPoint = Vector2.new(0, 0.5)
	SearchIcon.ImageColor3 = Color3.fromRGB(184,190,198)
	SearchIcon.BackgroundTransparency = 1
	SearchIcon.Image = "rbxassetid://117707949657765"
	SearchIcon.Parent = SearchContainer

	local SearchBox = Instance.new("TextBox")
	SearchBox.Size = UDim2.new(1, -44, 1, 0)
	SearchBox.Position = UDim2.new(0, 40, 0, 0)
	SearchBox.TextXAlignment = Enum.TextXAlignment.Left
	SearchBox.TextYAlignment = Enum.TextYAlignment.Center
	SearchBox.BackgroundTransparency = 1
	SearchBox.TextTransparency = 0
	SearchBox.PlaceholderText = "Search Functions.."
	SearchBox.PlaceholderColor3 = Color3.fromRGB(140,140,140)
	SearchBox.TextColor3 = Color3.fromRGB(235,238,242)
	SearchBox.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		Enum.FontWeight.Regular
	)
	SearchBox.TextSize = 12
	SearchBox.ClearTextOnFocus = false
	SearchBox.Text = ""
	SearchBox.Parent = SearchContainer

	local SearchPadding = Instance.new("UIPadding")
	SearchPadding.PaddingLeft = UDim.new(0, 2)
	SearchPadding.Parent = SearchBox

	local function FilterModules(text)
		text = string.lower(text)

		for _, data in ipairs(Library._all_modules) do
			if text == "" or string.find(data.title, text, 1, true) then
				data.frame.Visible = true
			else
				data.frame.Visible = false
			end
		end
	end

	ownedConnect(SearchBox:GetPropertyChangedSignal("Text"),function()
		FilterModules(SearchBox.Text)
	end)

	local Tabs = Instance.new('ScrollingFrame')
	Tabs.ScrollBarImageTransparency = 1
	Tabs.ScrollBarThickness = 0
	Tabs.Name = 'Tabs'
	Tabs.Size = UDim2.new(0, 129, 0, 401)
	Tabs.Selectable = false
	Tabs.AutomaticCanvasSize = Enum.AutomaticSize.XY
	Tabs.BackgroundTransparency = 1
	Tabs.Position = UDim2.new(0.026097271591424942, 0, 0.16, 0)
	Tabs.BorderColor3 = Color3.fromRGB(0, 0, 0)
	Tabs.BackgroundColor3 = Color3.fromRGB(235,238,242)
	Tabs.BorderSizePixel = 0
	Tabs.CanvasSize = UDim2.new(0, 0, 0.5, 0)
	Tabs.Parent = Handler

	local Divider = Instance.new("Frame")
	Divider.Name = "Divider"
	Divider.BackgroundTransparency = 0.5
	Divider.BorderSizePixel = 0
	Divider.BackgroundColor3 = Color3.fromRGB(184,190,198)

	Divider.Position = UDim2.new(0.03, 0, 0.125, 0)
	Divider.Size = UDim2.new(0, 650, 0, 1)

	Divider.Parent = Handler

	local Gradient = Instance.new("UIGradient")
	Gradient.Transparency = NumberSequence.new{
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.58, 0),
		NumberSequenceKeypoint.new(1, 1)
	}
	Gradient.Parent = Divider

	local Divider = Instance.new("Frame")
	Divider.Name = "Divider"
	Divider.BackgroundTransparency = 0.5
	Divider.BorderSizePixel = 0
	Divider.BackgroundColor3 = Color3.fromRGB(184,190,198)

	Divider.Position = UDim2.new(0, 0, 0.12, 0)
	Divider.Size = UDim2.new(0, 150, 0, 1)

	Divider.Parent = Handler
	Divider.Visible = false

	local Gradient = Instance.new("UIGradient")
	Gradient.Transparency = NumberSequence.new{
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1)
	}
	Gradient.Parent = Divider

	local UIListLayout = Instance.new('UIListLayout')
	UIListLayout.Padding = UDim.new(0, 4)
	UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	UIListLayout.Parent = Tabs

	local ClientName = Instance.new('TextLabel')
	ClientName.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
	ClientName.TextColor3 = Color3.fromRGB(184,190,198)
	ClientName.TextTransparency = 0.20000000298023224
	ClientName.Text = 'sterling remix'
	ClientName.Name = 'ClientName'
	ClientName.Size = UDim2.new(0, 116, 0, 18)
	ClientName.AnchorPoint = Vector2.new(0, 0.5)
	ClientName.Position = UDim2.new(0.0660000017285347, 0, 0.054999999701976776, 0)
	ClientName.BackgroundTransparency = 1
	ClientName.TextXAlignment = Enum.TextXAlignment.Left
	ClientName.BorderSizePixel = 0
	ClientName.BorderColor3 = Color3.fromRGB(0, 0, 0)
	ClientName.TextSize = 15
	ClientName.BackgroundColor3 = Color3.fromRGB(235,238,242)
	ClientName.Parent = Handler

	local UIGradient = Instance.new("UIGradient")
	UIGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(184,190,198)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(0, 0, 0)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(184,190,198))
	})
	UIGradient.Offset = Vector2.new(-1, 0)
	UIGradient.Parent = ClientName

	local TweenService = runtime.UiTweenService or game:GetService("TweenService")

	local tween = TweenService:Create(
		UIGradient,
		TweenInfo.new(
			1.3,
			Enum.EasingStyle.Linear,
			Enum.EasingDirection.InOut,
			-1
		),
		{ Offset = Vector2.new(1, 0) }
	)

	tween:Play()

	local Pin = Instance.new('Frame')
	Pin.Name = 'Pin'
	Pin.Position = UDim2.new(0.026000000536441803, 0, 0.13600000739097595, 0)
	Pin.BorderColor3 = Color3.fromRGB(0, 0, 0)
	Pin.Size = UDim2.new(0, 2, 0, 16)
	Pin.BorderSizePixel = 0
	Pin.BackgroundColor3 = Color3.fromRGB(184,190,198)
	Pin.Parent = Handler
	Pin.Visible = false

	local UICorner = Instance.new('UICorner')
	UICorner.CornerRadius = UDim.new(0, 12)
	UICorner.Parent = Pin

	local Icon = Instance.new('ImageLabel')
	Icon.ScaleType = Enum.ScaleType.Fit
	Icon.BorderColor3 = Color3.fromRGB(0, 0, 0)
	Icon.AnchorPoint = Vector2.new(0, 0.5)
	Icon.Image = 'rbxassetid://87073625404390'
	Icon.BackgroundTransparency = 1
	Icon.Position = UDim2.new(0.02500000037252903, 0, 0.054999999701976776, 0)
	Icon.Name = 'Icon'
	Icon.Size = UDim2.new(0, 25, 0, 25)
	Icon.BorderSizePixel = 0
	Icon.BackgroundColor3 = Color3.fromRGB(235,238,242)
	Icon.Parent = Handler

	local frame_size = 32
	local frames = 5
	Icon.ImageRectSize = Vector2.new(frame_size, frame_size)
	local frame = 0
	task.spawn(function()
		while not owner.dead and Icon.Parent do
			frame += 1
			if frame > frames then
				frame = 1
			end
			Icon.ImageRectOffset = Vector2.new(
				(frame - 1) * frame_size,
				0
			)
			task.wait(1 / 6)
		end
	end)

	local Sections = Instance.new('Folder')
	Sections.Name = 'Sections'
	Sections.Parent = Handler

	local Minimize = Instance.new('TextButton')
	Minimize.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
	Minimize.TextColor3 = Color3.fromRGB(0, 0, 0)
	Minimize.BorderColor3 = Color3.fromRGB(0, 0, 0)
	Minimize.Text = ''
	Minimize.AutoButtonColor = false
	Minimize.Name = 'Minimize'
	Minimize.BackgroundTransparency = 1
	Minimize.Position = UDim2.new(0.020057305693626404, 0, 0.02922755666077137, 0)
	Minimize.Size = UDim2.new(0, 24, 0, 24)
	Minimize.BorderSizePixel = 0
	Minimize.TextSize = 14
	Minimize.BackgroundColor3 = Color3.fromRGB(235,238,242)
	Minimize.Parent = Handler

	local PlayerSection = Instance.new("Frame")
	PlayerSection.Name = "PlayerCapsule"
	PlayerSection.Size = UDim2.new(0, 140, 0, 40)
	PlayerSection.AnchorPoint = Vector2.new(0, 1)
	PlayerSection.Position = UDim2.new(0, 14, 1, -14)
	PlayerSection.BackgroundColor3 = Color3.fromRGB(25,27,30)
	PlayerSection.BackgroundTransparency = 0.05
	PlayerSection.BorderSizePixel = 0
	PlayerSection.Parent = Handler

	local Corner = Instance.new("UICorner")
	Corner.CornerRadius = UDim.new(1, 0)
	Corner.Parent = PlayerSection

	local Stroke = Instance.new("UIStroke")
	Stroke.Color = Color3.fromRGB(55, 55, 60)
	Stroke.Transparency = 0.65
	Stroke.Thickness = 1
	Stroke.Parent = PlayerSection

	local Avatar = Instance.new("ImageLabel")
	Avatar.Size = UDim2.new(0, 30, 0, 30)
	Avatar.Position = UDim2.new(0, 8, 0.5, 0)
	Avatar.AnchorPoint = Vector2.new(0, 0.5)
	Avatar.BackgroundTransparency = 1
	Avatar.Image = Players:GetUserThumbnailAsync(
		Players.LocalPlayer.UserId,
		Enum.ThumbnailType.HeadShot,
		Enum.ThumbnailSize.Size150x150
	)
	Avatar.Parent = PlayerSection

	local AvatarCorner = Instance.new("UICorner")
	AvatarCorner.CornerRadius = UDim.new(1, 0)
	AvatarCorner.Parent = Avatar

	local TextHolder = Instance.new("Frame")
	TextHolder.Size = UDim2.new(1, -52, 1, 0)
	TextHolder.Position = UDim2.new(0, 46, 0, 0)
	TextHolder.BackgroundTransparency = 1
	TextHolder.Parent = PlayerSection

	local Username = Instance.new("TextLabel")
	Username.Size = UDim2.new(1, 0, 0, 18)
	Username.Position = UDim2.new(0, 0, 0, 4)
	Username.BackgroundTransparency = 1
	Username.Text = Players.LocalPlayer.DisplayName or Players.LocalPlayer.Name
	Username.TextXAlignment = Enum.TextXAlignment.Left
	Username.TextYAlignment = Enum.TextYAlignment.Center
	Username.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		Enum.FontWeight.SemiBold
	)
	Username.TextSize = 13
	Username.TextColor3 = Color3.fromRGB(235,238,242)
	Username.Parent = TextHolder

	local Role = Instance.new("TextLabel")
	Role.Size = UDim2.new(1, 0, 0, 14)
	Role.Position = UDim2.new(0, 0, 0, 20)
	Role.BackgroundTransparency = 1
	Role.Text = "Customer"
	Role.TextXAlignment = Enum.TextXAlignment.Left
	Role.TextYAlignment = Enum.TextYAlignment.Center
	Role.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		Enum.FontWeight.Regular
	)
	Role.TextSize = 11
	Role.TextColor3 = Color3.fromRGB(160, 160, 165)
	Role.Parent = TextHolder

	local RunService = game:GetService("RunService")

	local StatsCapsule = Instance.new("Frame")
	StatsCapsule.Name = "StatsCapsule"
	StatsCapsule.Size = UDim2.new(0, 150, 0, 32)
	StatsCapsule.AnchorPoint = Vector2.new(1, 0)
	StatsCapsule.Position = UDim2.new(1, -14, 0, 13)
	StatsCapsule.BackgroundColor3 = Color3.fromRGB(25,27,30)
	StatsCapsule.BackgroundTransparency = 0.05
	StatsCapsule.BorderSizePixel = 0
	StatsCapsule.Parent = Handler

	local Corner = Instance.new("UICorner", StatsCapsule)
	Corner.CornerRadius = UDim.new(1, 0)

	local Stroke = Instance.new("UIStroke", StatsCapsule)
	Stroke.Color = Color3.fromRGB(55, 55, 60)
	Stroke.Transparency = 0.65
	Stroke.Thickness = 1

	local StatsLabel = Instance.new("TextLabel")
	StatsLabel.BackgroundTransparency = 1
	StatsLabel.Size = UDim2.new(1, -16, 1, 0)
	StatsLabel.Position = UDim2.new(0, 8, 0, 0)
	StatsLabel.TextXAlignment = Enum.TextXAlignment.Left
	StatsLabel.TextYAlignment = Enum.TextYAlignment.Center
	StatsLabel.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		Enum.FontWeight.Medium
	)
	StatsLabel.TextSize = 12
	StatsLabel.TextColor3 = Color3.fromRGB(230, 230, 235)
	StatsLabel.Parent = StatsCapsule

	ownedConnect(RunService.RenderStepped,function(delta)
		performance.frame(delta)
		local now = os.clock()

		if now-(self._statsUpdated or -math.huge)>=.5 and self._ui_open~=false and Winds.Enabled~=false then
			self._statsUpdated=now
			local ping,_,available=performance.network()
			local caption=string.format("FPS: %d  |  Ping: %s",performance.fps,available and (math.floor(ping*1000)..' ms') or '?')
			if StatsLabel.Text~=caption then StatsLabel.Text=caption end
		end
	end)

	local UIScale = Instance.new('UIScale')
	UIScale.Parent = Container    

	self._ui = Winds
	owner.gui=Winds
	ownedConnect(Winds:GetPropertyChangedSignal('Enabled'),function()
		pointer:SetVisible(Winds.Enabled~=false and self._ui_open~=false)
	end)

	local function on_drag(input: InputObject, process: boolean)
		if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
		local start,position=input.Position,Container.Position
		local begun=pointer:Begin(Container,input,function(changed)
			local delta=changed.Position-start
			Container.Position=UDim2.new(position.X.Scale,position.X.Offset+delta.X,position.Y.Scale,position.Y.Offset+delta.Y)
		end,function()self._dragging=false;self._drag_input=nil end)
		if begun then self._dragging=true;self._drag_input=input end
	end

	ClientName.Active=true;StatsCapsule.Active=true
    Connections['container_input_began'] = ownedConnect(ClientName.InputBegan,on_drag)
    Connections['stats_input_began'] = ownedConnect(StatsCapsule.InputBegan,on_drag)

	self:removed(function()
		self._ui = nil
		Connections:disconnect_all()
	end)

	function self:Update1Run(a)
		if a == "nil" then
			Container.BackgroundTransparency = 0.05000000074505806;
		else
			pcall(function()
				Container.BackgroundTransparency = tonumber(a);
			end);
		end;
	end;

	function self:UIVisiblity()
		self._ui_open=not self._ui_open;self:change_visiblity(self._ui_open)
	end;

	function self:change_visiblity(state: boolean)
        self._ui_open=state==true
        pointer:SetVisible(state==true)
        if runtime.OnVisibility then runtime.OnVisibility(self,state==true) end
		if state then
			TweenService:Create(Container, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Size = UDim2.fromOffset(698, 479)
			}):Play()
		else
			TweenService:Create(Container, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Size = UDim2.fromOffset(104.5, 52)
			}):Play()
		end
	end

	function self:load()
		local content = {}

		for _, object in Winds:GetDescendants() do
			if not object:IsA('ImageLabel') then
				continue
			end

			table.insert(content, object)
		end

		task.spawn(function() pcall(function() ContentProvider:PreloadAsync(content) end) end)
		self:get_device()

		if self._device == 'Mobile' or self._device == 'Unknown' then
			self:get_screen_scale()
			UIScale.Scale = self._ui_scale

			Connections['ui_scale'] = ownedConnect(workspace.CurrentCamera:GetPropertyChangedSignal('ViewportSize'),function()
				self:get_screen_scale()
				UIScale.Scale = self._ui_scale
			end)
		end

		TweenService:Create(Container, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(698, 479)
		}):Play()

		if runtime.EnableAcrylic~=false then local ok,blur=pcall(AcrylicBlur.new,Container);if ok then self._acrylic=blur end end
		self._ui_loaded = true
	end

	function self:update_tabs(tab: TextButton)
		pointer:Cancel('tab')
		for index, object in Tabs:GetChildren() do
			if object.Name ~= 'Tab' then
				continue
			end

			if object == tab then
				if object.BackgroundTransparency ~= 0.5 then
					local offset = object.LayoutOrder * (0.113 / 1.3)

					TweenService:Create(Pin, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Position = UDim2.fromScale(0.026, 0.135 + offset)
					}):Play()    

					TweenService:Create(object, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundTransparency = 0.08
					}):Play()

					TweenService:Create(object.TextLabel, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						TextTransparency = 0.2,
						TextColor3 = Color3.fromRGB(184,190,198)
					}):Play()

					TweenService:Create(object.TextLabel.UIGradient, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Offset = Vector2.new(1, 0)
					}):Play()

					TweenService:Create(object.Icon, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						ImageTransparency = 0.2,
						ImageColor3 = Color3.fromRGB(184,190,198)
					}):Play()
				end

				continue
			end

			if object.BackgroundTransparency ~= 1 then
				TweenService:Create(object, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					BackgroundTransparency = 1
				}):Play()

				TweenService:Create(object.TextLabel, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					TextTransparency = 0.35,
					TextColor3 = Color3.fromRGB(235,238,242)
				}):Play()

				TweenService:Create(object.TextLabel.UIGradient, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					Offset = Vector2.new(0, 0)
				}):Play()

				TweenService:Create(object.Icon, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					ImageTransparency = 0.4,
					ImageColor3 = Color3.fromRGB(235,238,242)
				}):Play()
			end
		end
	end

	function self:update_sections(left_section: ScrollingFrame, right_section: ScrollingFrame)
		for _, object in Sections:GetChildren() do
			if object == left_section or object == right_section then
				object.Visible = true

				continue
			end

			object.Visible = false
		end
	end

	function self:create_tab(title: string, icon: string)
		local TabManager = {}

		local LayoutOrder = 0;

		local font_params = Instance.new('GetTextBoundsParams')
		font_params.Text = title
		font_params.Font = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
		font_params.Size = 13
		font_params.Width = 10000

		local font_size = TextService:GetTextBoundsAsync(font_params)
		local first_tab = not Tabs:FindFirstChild('Tab')

		local Tab = Instance.new('TextButton')
		Tab.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
		Tab.TextColor3 = Color3.fromRGB(0, 0, 0)
		Tab.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Tab.Text = ''
		Tab.AutoButtonColor = false
		Tab.BackgroundTransparency = 1
		Tab.Name = 'Tab'
		Tab.Size = UDim2.new(0, 129, 0, 38)
		Tab.BorderSizePixel = 0
		Tab.TextSize = 14
		Tab.BackgroundColor3 = Color3.fromRGB(23,25,28)
		Tab.Parent = Tabs
		Tab.LayoutOrder = self._tab

		local UICorner = Instance.new('UICorner')
		UICorner.CornerRadius = UDim.new(0, 6)
		UICorner.Parent = Tab

		local TextLabel = Instance.new('TextLabel')
		TextLabel.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
		TextLabel.TextColor3 = Color3.fromRGB(235,238,242)
		TextLabel.TextTransparency = 0.35
		TextLabel.Text = title
		TextLabel.Size = UDim2.new(0, font_size.X, 0, 16)
		TextLabel.AnchorPoint = Vector2.new(0, 0.5)
		TextLabel.Position = UDim2.new(0.2400001734495163, 0, 0.5, 0)
		TextLabel.BackgroundTransparency = 1
		TextLabel.TextXAlignment = Enum.TextXAlignment.Left
		TextLabel.BorderSizePixel = 0
		TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TextLabel.TextSize = 13
		TextLabel.BackgroundColor3 = Color3.fromRGB(235,238,242)
		TextLabel.Parent = Tab

		local UIGradient = Instance.new('UIGradient')
		UIGradient.Color = ColorSequence.new{
			ColorSequenceKeypoint.new(0, Color3.fromRGB(235,238,242)),
			ColorSequenceKeypoint.new(0.7, Color3.fromRGB(163,170,180)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(58, 58, 58))
		}
		UIGradient.Parent = TextLabel

		local Icon = Instance.new('ImageLabel')
		Icon.ScaleType = Enum.ScaleType.Fit
		Icon.ImageTransparency = 0.400000011920929
		Icon.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Icon.AnchorPoint = Vector2.new(0, 0.5)
		Icon.BackgroundTransparency = 1
		Icon.Position = UDim2.new(0.10000000149011612, 0, 0.5, 0)
		Icon.Name = 'Icon'
		Icon.Image = icon
		Icon.Size = UDim2.new(0, 12, 0, 12)
		Icon.BorderSizePixel = 0
		Icon.BackgroundColor3 = Color3.fromRGB(235,238,242)
		Icon.Parent = Tab

		local LeftSection = Instance.new('ScrollingFrame')
		LeftSection.Name = 'LeftSection'
		LeftSection.AutomaticCanvasSize = Enum.AutomaticSize.XY
		LeftSection.ScrollBarThickness = 0
		LeftSection.Size = UDim2.new(0, 243, 0, 360)
		LeftSection.Selectable = false
		LeftSection.AnchorPoint = Vector2.new(0, 0)
		LeftSection.ScrollBarImageTransparency = 1
		LeftSection.BackgroundTransparency = 1
		LeftSection.Position = UDim2.new(0.23, 0, 0.16, 0)
		LeftSection.BorderColor3 = Color3.fromRGB(0, 0, 0)
		LeftSection.BackgroundColor3 = Color3.fromRGB(235,238,242)
		LeftSection.BorderSizePixel = 0
		LeftSection.CanvasSize = UDim2.new(0, 0, 0.5, 0)
		LeftSection.Visible = false
		LeftSection.Parent = Sections

		local UIListLayout = Instance.new('UIListLayout')
		UIListLayout.Padding = UDim.new(0, 11)
		UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		UIListLayout.Parent = LeftSection

		local UIPadding = Instance.new('UIPadding')
		UIPadding.PaddingTop = UDim.new(0, 1)
		UIPadding.Parent = LeftSection

		local RightSection = Instance.new('ScrollingFrame')
		RightSection.Name = 'RightSection'
		RightSection.AutomaticCanvasSize = Enum.AutomaticSize.XY
		RightSection.ScrollBarThickness = 0
		RightSection.Size = UDim2.new(0, 243, 0, 360)
		RightSection.Selectable = false
		RightSection.AnchorPoint = Vector2.new(0, 0)
		RightSection.ScrollBarImageTransparency = 1
		RightSection.BackgroundTransparency = 1
		RightSection.Position = UDim2.new(0.6, 0, 0.16, 0)
		RightSection.BorderColor3 = Color3.fromRGB(0, 0, 0)
		RightSection.BackgroundColor3 = Color3.fromRGB(235,238,242)
		RightSection.BorderSizePixel = 0
		RightSection.CanvasSize = UDim2.new(0, 0, 0.5, 0)
		RightSection.Visible = false
		RightSection.Parent = Sections

		local UIListLayout = Instance.new('UIListLayout')
		UIListLayout.Padding = UDim.new(0, 11)
		UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		UIListLayout.Parent = RightSection

		local UIPadding = Instance.new('UIPadding')
		UIPadding.PaddingTop = UDim.new(0, 1)
		UIPadding.Parent = RightSection

		self._tab += 1

		if first_tab then
			self:update_tabs(Tab, LeftSection, RightSection)
			self:update_sections(LeftSection, RightSection)
		end

		ownedConnect(Tab.MouseButton1Click,function()
			self:update_tabs(Tab, LeftSection, RightSection)
			self:update_sections(LeftSection, RightSection)
		end)

		function TabManager:create_module(settings: any)

			local LayoutOrderModule = 0;

			local ModuleManager = {
				_state = false,
				_size = 0,
				_multiplier = 0
			}

			if settings.section == 'right' then
				settings.section = RightSection
			else
				settings.section = LeftSection
			end

			local Module = Instance.new('Frame')
			Module.ClipsDescendants = true
			Module.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Module.BackgroundTransparency = 0.7
			Module.Position = UDim2.new(0.004115226212888956, 0, 0, 0)
			Module.Name = 'Module'
			Module.Size = UDim2.new(1, -8, 0, 93)
			Module.BorderSizePixel = 0
			Module.BackgroundColor3 = Color3.fromRGB(20,21,23)
			Module.Parent = settings.section

			local UIListLayout = Instance.new('UIListLayout')
			UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			UIListLayout.Parent = Module

			local UICorner = Instance.new('UICorner')
			UICorner.CornerRadius = UDim.new(0, 8)
			UICorner.Parent = Module

			local UIStroke = Instance.new('UIStroke')
			UIStroke.Color = Color3.fromRGB(49,53,59)
			UIStroke.Transparency = 0.5
			UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			UIStroke.Parent = Module

			local Header = Instance.new('TextButton')
			Header.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
			Header.TextColor3 = Color3.fromRGB(0, 0, 0)
			Header.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Header.Text = ''
			Header.AutoButtonColor = false
			Header.BackgroundTransparency = 1
			Header.Name = 'Header'
			Header.Size = UDim2.new(1, 0, 0, 93)
			Header.BorderSizePixel = 0
			Header.TextSize = 14
			Header.BackgroundColor3 = Color3.fromRGB(235,238,242)
			Header.Parent = Module

			table.insert(Library._all_modules, {
				frame = Module,
				title = string.lower(settings.title or "")
			})

			local Icon = Instance.new('ImageLabel')
			Icon.ImageColor3 = Color3.fromRGB(195,202,212)
			Icon.ScaleType = Enum.ScaleType.Fit
			Icon.BorderColor3 = Color3.fromRGB(184,190,198)
			Icon.AnchorPoint = Vector2.new(0, 0.5)
			Icon.Image = 'rbxassetid://79095934438045'
			Icon.BackgroundTransparency = 1
			Icon.Position = UDim2.new(0.07100000232458115, 0, 0.8199999928474426, 0)
			Icon.Name = 'Icon'
			Icon.Size = UDim2.new(0, 15, 0, 15)
			Icon.BorderSizePixel = 0
			Icon.BackgroundColor3 = Color3.fromRGB(235,238,242)
			Icon.Parent = Header
			Icon.Visible = false

			local ModuleName = Instance.new('TextLabel')
			ModuleName.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
			ModuleName.TextColor3 = Color3.fromRGB(184,190,198)
			ModuleName.TextTransparency = 0.20000000298023224
			if not settings.rich then
				ModuleName.Text = settings.title or "Skibidi"
			else
				ModuleName.RichText = true
				ModuleName.Text = settings.richtext or "<font color='rgb(255,0,0)'>Winds</font> user"
			end;
			ModuleName.Name = 'ModuleName'
			ModuleName.Size = UDim2.new(0, 205, 0, 13)
			ModuleName.AnchorPoint = Vector2.new(0, 0.5)
			ModuleName.Position = UDim2.new(0.0729999989271164, 0, 0.23999999463558197, 0)
			ModuleName.BackgroundTransparency = 1
			ModuleName.TextXAlignment = Enum.TextXAlignment.Left
			ModuleName.BorderSizePixel = 0
			ModuleName.BorderColor3 = Color3.fromRGB(0, 0, 0)
			ModuleName.TextSize = 13
			ModuleName.BackgroundColor3 = Color3.fromRGB(235,238,242)
			ModuleName.Parent = Header

			local Description = Instance.new('TextLabel')
			Description.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
			Description.TextColor3 = Color3.fromRGB(184,190,198)
			Description.TextTransparency = 0.699999988079071
			Description.Text = settings.description
			Description.Name = 'Description'
			Description.Size = UDim2.new(0, 205, 0, 13)
			Description.AnchorPoint = Vector2.new(0, 0.5)
			Description.Position = UDim2.new(0.0729999989271164, 0, 0.41999998688697815, 0)
			Description.BackgroundTransparency = 1
			Description.TextXAlignment = Enum.TextXAlignment.Left
			Description.BorderSizePixel = 0
			Description.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Description.TextSize = 10
			Description.BackgroundColor3 = Color3.fromRGB(235,238,242)
			Description.Parent = Header

			local Toggle = Instance.new('Frame')
			Toggle.Name = 'Toggle'
			Toggle.BackgroundTransparency = 0.699999988079071
			Toggle.Position = UDim2.new(0.8199999928474426, 0, 0.7570000290870667, 0)
			Toggle.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Toggle.Size = UDim2.new(0, 25, 0, 12)
			Toggle.BorderSizePixel = 0
			Toggle.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			Toggle.Parent = Header

			local UICorner = Instance.new('UICorner')
			UICorner.CornerRadius = UDim.new(0, 12)
			UICorner.Parent = Toggle

			local Circle = Instance.new('Frame')
			Circle.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Circle.AnchorPoint = Vector2.new(0, 0.5)
			Circle.BackgroundTransparency = 0.20000000298023224
			Circle.Position = UDim2.new(0.1, 0, 0.5, 0)
			Circle.Name = 'Circle'
			Circle.Size = UDim2.new(0, 8, 0, 8)
			Circle.BorderSizePixel = 0
			Circle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			Circle.Parent = Toggle

			local UICorner = Instance.new('UICorner')
			UICorner.CornerRadius = UDim.new(0, 12)
			UICorner.Parent = Circle

			local Keybind = Instance.new('Frame')
			Keybind.Name = 'Keybind'
			Keybind.BackgroundTransparency = 0.699999988079071
			Keybind.Position = UDim2.new(0.05190000596046448, 0, 0.7350000143051147, 0)
			Keybind.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Keybind.Size = UDim2.new(0, 33, 0, 15)
			Keybind.BorderSizePixel = 0
			Keybind.BackgroundColor3 = Color3.fromRGB(184,190,198)
			Keybind.Parent = Header

			local UICorner = Instance.new('UICorner')
			UICorner.CornerRadius = UDim.new(0, 3)
			UICorner.Parent = Keybind

			local TextLabel = Instance.new('TextLabel')
			TextLabel.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
			TextLabel.TextColor3 = Color3.fromRGB(223,228,235)
			TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
			TextLabel.Text = 'None'
			TextLabel.AnchorPoint = Vector2.new(0.5, 0.5)
			TextLabel.Size = UDim2.new(0, 25, 0, 13)
			TextLabel.BackgroundTransparency = 1
			TextLabel.TextXAlignment = Enum.TextXAlignment.Left
			TextLabel.Position = UDim2.new(0.5, 0, 0.5, 0)
			TextLabel.BorderSizePixel = 0
			TextLabel.TextSize = 10
			TextLabel.BackgroundColor3 = Color3.fromRGB(235,238,242)
			TextLabel.Parent = Keybind

			local Divider = Instance.new('Frame')
			Divider.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Divider.AnchorPoint = Vector2.new(0.5, 0)
			Divider.BackgroundTransparency = 0.08
			Divider.Position = UDim2.new(0.5, 0, 0.6200000047683716, 0)
			Divider.Name = 'Divider'
			Divider.Size = UDim2.new(0, 241, 0, 1)
			Divider.BorderSizePixel = 0
			Divider.BackgroundColor3 = Color3.fromRGB(49,53,59)
			Divider.Parent = Header

			local Divider = Instance.new('Frame')
			Divider.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Divider.AnchorPoint = Vector2.new(0.5, 0)
			Divider.BackgroundTransparency = 0.08
			Divider.Position = UDim2.new(0.5, 0, 1, 0)
			Divider.Name = 'Divider'
			Divider.Size = UDim2.new(0, 241, 0, 1)
			Divider.BorderSizePixel = 0
			Divider.BackgroundColor3 = Color3.fromRGB(49,53,59)
			Divider.Parent = Header

			local Options = Instance.new('Frame')
			Options.Name = 'Options'
			Options.BackgroundTransparency = 1
			Options.Position = UDim2.new(0, 0, 1, 0)
			Options.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Options.Size = UDim2.new(1, 0, 0, 8)
			Options.BorderSizePixel = 0
			Options.BackgroundColor3 = Color3.fromRGB(235,238,242)
			Options.Parent = Module

			local UIPadding = Instance.new('UIPadding')
			UIPadding.PaddingTop = UDim.new(0, 8)
			UIPadding.Parent = Options

			local UIListLayout = Instance.new('UIListLayout')
			UIListLayout.Padding = UDim.new(0, 6)
			UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			UIListLayout.Parent = Options

			function ModuleManager:change_state(state: boolean)
				self._state = state

				if self._state then
					TweenService:Create(Module, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Size = UDim2.new(1, -8, 0, 93 + self._size + self._multiplier)
					}):Play()

					TweenService:Create(Toggle, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundColor3 = Color3.fromRGB(161,168,178)
					}):Play()

					TweenService:Create(Circle, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Size = UDim2.new(0, 8, 0, 8),
						Position = UDim2.new(1, -11, 0.5, 0),
						BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					}):Play()
				else
					TweenService:Create(Module, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Size = UDim2.new(1, -8, 0, 93)
					}):Play()

					TweenService:Create(Toggle, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundColor3 = Color3.fromRGB(0, 0, 0)
					}):Play()

					TweenService:Create(Circle, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Size = UDim2.new(0, 8, 0, 8),
						Position = UDim2.new(0.1, 0, 0.5, 0),
						BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					}):Play()
				end

				Library._config._flags[settings.flag] = self._state
				Config:save(game.GameId, Library._config)

				settings.callback(self._state)
			end

			function ModuleManager:connect_keybind()
				if not Library._config._keybinds[settings.flag] then
					return
				end

				Connections[settings.flag..'_keybind'] = ownedConnect(UserInputService.InputBegan,function(input: InputObject, process: boolean)
					if process then
						return
					end

					if tostring(input.KeyCode) ~= Library._config._keybinds[settings.flag] then
						return
					end

					self:change_state(not self._state)
				end)
			end

			function ModuleManager:scale_keybind(empty: boolean)
				if Library._config._keybinds[settings.flag] and not empty then
					local keybind_string = string.gsub(tostring(Library._config._keybinds[settings.flag]), 'Enum.KeyCode.', '')

					local font_params = Instance.new('GetTextBoundsParams')
					font_params.Text = keybind_string
					font_params.Font = Font.new('rbxasset://fonts/families/Montserrat.json', Enum.FontWeight.Bold)
					font_params.Size = 10
					font_params.Width = 10000

					local font_size = TextService:GetTextBoundsAsync(font_params)

					Keybind.Size = UDim2.fromOffset(font_size.X + 6, 15)
					TextLabel.Size = UDim2.fromOffset(font_size.X, 13)
				else
					Keybind.Size = UDim2.fromOffset(31, 15)
					TextLabel.Size = UDim2.fromOffset(25, 13)
				end
			end

			if Library:flag_type(settings.flag, 'boolean') then
				ModuleManager._state = true
				settings.callback(ModuleManager._state)

				Toggle.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Circle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				Circle.Position = UDim2.new(1, -11, 0.5, 0)
			end

			if Library._config._keybinds[settings.flag] then
				local keybind_string = string.gsub(tostring(Library._config._keybinds[settings.flag]), 'Enum.KeyCode.', '')
				TextLabel.Text = keybind_string

				ModuleManager:connect_keybind()
				ModuleManager:scale_keybind()
			end

			Connections[settings.flag..'_input_began'] = ownedConnect(Header.InputBegan,function(input: InputObject)
				if Library._choosing_keybind then
					return
				end

				if input.UserInputType ~= Enum.UserInputType.MouseButton3 then
					return
				end

				Library._choosing_keybind = true

				Connections['keybind_choose_start'] = ownedConnect(UserInputService.InputBegan,function(input: InputObject, process: boolean)
					if process then
						return
					end

					if input == Enum.UserInputState or input == Enum.UserInputType then
						return
					end

					if input.KeyCode == Enum.KeyCode.Unknown then
						return
					end

					if input.KeyCode == Enum.KeyCode.Backspace then
						ModuleManager:scale_keybind(true)

						Library._config._keybinds[settings.flag] = nil
						Config:save(game.GameId, Library._config)

						TextLabel.Text = 'None'

						if Connections[settings.flag..'_keybind'] then
							Connections[settings.flag..'_keybind']:Disconnect()
							Connections[settings.flag..'_keybind'] = nil
						end

						Connections['keybind_choose_start']:Disconnect()
						Connections['keybind_choose_start'] = nil

						Library._choosing_keybind = false

						return
					end

					Connections['keybind_choose_start']:Disconnect()
					Connections['keybind_choose_start'] = nil

					Library._config._keybinds[settings.flag] = tostring(input.KeyCode)
					Config:save(game.GameId, Library._config)

					if Connections[settings.flag..'_keybind'] then
						Connections[settings.flag..'_keybind']:Disconnect()
						Connections[settings.flag..'_keybind'] = nil
					end

					ModuleManager:connect_keybind()
					ModuleManager:scale_keybind()

					Library._choosing_keybind = false

					local keybind_string = string.gsub(tostring(Library._config._keybinds[settings.flag]), 'Enum.KeyCode.', '')
					TextLabel.Text = keybind_string
				end)
			end)

			Connections[settings.flag..'_header_click'] = ownedConnect(Header.MouseButton1Click,function()
				if runtime.ToggleInputAllowed and not runtime.ToggleInputAllowed() then return end
				ModuleManager:change_state(not ModuleManager._state)
			end)

			function ModuleManager:create_paragraph(settings: any)
				LayoutOrderModule = LayoutOrderModule + 1;

				local ParagraphManager = {}

				if self._size == 0 then
					self._size = 11
				end

				self._size += settings.customScale or 70

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
				end

				Options.Size = UDim2.new(1, -8, 0, self._size)

				local Paragraph = Instance.new('Frame')
				Paragraph.BackgroundColor3 = Color3.fromRGB(25,27,30)
				Paragraph.BackgroundTransparency = 0.1
				Paragraph.Size = UDim2.new(1, -16, 0, 30)
				Paragraph.BorderSizePixel = 0
				Paragraph.Name = "Paragraph"
				Paragraph.AutomaticSize = Enum.AutomaticSize.Y
				Paragraph.Parent = Options
				Paragraph.LayoutOrder = LayoutOrderModule;

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 4)
				UICorner.Parent = Paragraph

				local Title = Instance.new('TextLabel')
				Title.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
				Title.TextColor3 = Color3.fromRGB(224,228,234)
				Title.Text = settings.title or "Title"
				Title.Size = UDim2.new(1, -10, 0, 20)
				Title.Position = UDim2.new(0, 5, 0, 5)
				Title.BackgroundTransparency = 1
				Title.TextXAlignment = Enum.TextXAlignment.Left
				Title.TextYAlignment = Enum.TextYAlignment.Center
				Title.TextSize = 12
				Title.AutomaticSize = Enum.AutomaticSize.XY
				Title.Parent = Paragraph

				local Body = Instance.new('TextLabel')
				Body.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
				Body.TextColor3 = Color3.fromRGB(180, 180, 180)

				if not settings.rich then
					Body.Text = settings.text or "Skibidi"
				else
					Body.RichText = true
					Body.Text = settings.richtext or "<font color='rgb(255,0,0)'>Winds</font> user"
				end

				Body.Size = UDim2.new(1, -10, 0, 20)
				Body.Position = UDim2.new(0, 5, 0, 30)
				Body.BackgroundTransparency = 1
				Body.TextXAlignment = Enum.TextXAlignment.Left
				Body.TextYAlignment = Enum.TextYAlignment.Top
				Body.TextSize = 11
				Body.TextWrapped = true
				Body.AutomaticSize = Enum.AutomaticSize.XY
				Body.Parent = Paragraph

				ownedConnect(Paragraph.MouseEnter,function()
					TweenService:Create(Paragraph, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundColor3 = Color3.fromRGB(63,69,77)
					}):Play()
				end)

				ownedConnect(Paragraph.MouseLeave,function()
					TweenService:Create(Paragraph, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundColor3 = Color3.fromRGB(25,27,30)
					}):Play()
				end)

				return ParagraphManager
			end

			function ModuleManager:create_text(settings: any)
				LayoutOrderModule = LayoutOrderModule + 1

				local TextManager = {}

				if self._size == 0 then
					self._size = 11
				end

				self._size += settings.customScale or 50

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
				end

				Options.Size = UDim2.new(1, -8, 0, self._size)

				local TextFrame = Instance.new('Frame')
				TextFrame.BackgroundColor3 = Color3.fromRGB(25,27,30)
				TextFrame.BackgroundTransparency = 0.1
				TextFrame.Size = UDim2.new(0, 207, 0, settings.CustomYSize)
				TextFrame.BorderSizePixel = 0
				TextFrame.Name = "Text"
				TextFrame.AutomaticSize = Enum.AutomaticSize.Y
				TextFrame.Parent = Options
				TextFrame.LayoutOrder = LayoutOrderModule

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 4)
				UICorner.Parent = TextFrame

				local Body = Instance.new('TextLabel')
				Body.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
				Body.TextColor3 = Color3.fromRGB(180, 180, 180)

				if not settings.rich then
					Body.Text = settings.text or "Skibidi"
				else
					Body.RichText = true
					Body.Text = settings.richtext or "<font color='rgb(255,0,0)'>Winds</font> user"
				end

				Body.Size = UDim2.new(1, -10, 1, 0)
				Body.Position = UDim2.new(0, 5, 0, 5)
				Body.BackgroundTransparency = 1
				Body.TextXAlignment = Enum.TextXAlignment.Left
				Body.TextYAlignment = Enum.TextYAlignment.Top
				Body.TextSize = 10
				Body.TextWrapped = true
				Body.AutomaticSize = Enum.AutomaticSize.XY
				Body.Parent = TextFrame

				ownedConnect(TextFrame.MouseEnter,function()
					TweenService:Create(TextFrame, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundColor3 = Color3.fromRGB(63,69,77)
					}):Play()
				end)

				ownedConnect(TextFrame.MouseLeave,function()
					TweenService:Create(TextFrame, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						BackgroundColor3 = Color3.fromRGB(25,27,30)
					}):Play()
				end)

				function TextManager:Set(new_settings)
					if not new_settings.rich then
						Body.Text = new_settings.text or "Skibidi"
					else
						Body.RichText = true
						Body.Text = new_settings.richtext or "<font color='rgb(255,0,0)'>Winds</font> user"
					end
				end;

				return TextManager
			end
			function ModuleManager:create_textbox(settings: any)
				LayoutOrderModule = LayoutOrderModule + 1

				local TextboxManager = {
					_text = ""
				}

				if self._size == 0 then
					self._size = 11
				end

				self._size += 32

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
				end

				Options.Size = UDim2.new(1, -8, 0, self._size)

				local Label = Instance.new('TextLabel')
				Label.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
				Label.TextColor3 = Color3.fromRGB(235,238,242)
				Label.TextTransparency = 0.2
				Label.Text = settings.title or "Enter text"
				Label.Size = UDim2.new(0, 207, 0, 13)
				Label.AnchorPoint = Vector2.new(0, 0)
				Label.Position = UDim2.new(0, 0, 0, 0)
				Label.BackgroundTransparency = 1
				Label.TextXAlignment = Enum.TextXAlignment.Left
				Label.BorderSizePixel = 0
				Label.Parent = Options
				Label.TextSize = 10;
				Label.LayoutOrder = LayoutOrderModule

				local Textbox = Instance.new('TextBox')
				Textbox.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
				Textbox.TextColor3 = Color3.fromRGB(235,238,242)
				Textbox.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Textbox.PlaceholderText = settings.placeholder or "Enter text..."
				Textbox.Text = Library._config._flags[settings.flag] or ""
				Textbox.Name = 'Textbox'
				Textbox.Size = UDim2.new(0, 207, 0, 15)
				Textbox.BorderSizePixel = 0
				Textbox.TextSize = 10
				Textbox.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Textbox.BackgroundTransparency = 0.9
				Textbox.ClearTextOnFocus = false
				Textbox.Parent = Options
				Textbox.LayoutOrder = LayoutOrderModule

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 4)
				UICorner.Parent = Textbox

				function TextboxManager:update_text(text: string)
					self._text = text
					Library._config._flags[settings.flag] = self._text
					Config:save(game.GameId, Library._config)
					settings.callback(self._text)
				end

				if Library:flag_type(settings.flag, 'string') then
					TextboxManager:update_text(Library._config._flags[settings.flag])
				end

				ownedConnect(Textbox.FocusLost,function()
					TextboxManager:update_text(Textbox.Text)
				end)

				return TextboxManager
			end   

			function ModuleManager:create_checkbox(settings: any)
				LayoutOrderModule = LayoutOrderModule + 1
				local CheckboxManager = { _state = false }

				if self._size == 0 then
					self._size = 11
				end
				self._size += 20

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
				end
				Options.Size = UDim2.new(1, -8, 0, self._size)

				local Checkbox = Instance.new("TextButton")
				Checkbox.FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal)
				Checkbox.TextColor3 = Color3.fromRGB(0, 0, 0)
				Checkbox.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Checkbox.Text = ""
				Checkbox.AutoButtonColor = false
				Checkbox.BackgroundTransparency = 1
				Checkbox.Name = "Checkbox"
				Checkbox.Size = UDim2.new(0, 207, 0, 15)
				Checkbox.BorderSizePixel = 0
				Checkbox.TextSize = 14
				Checkbox.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
				Checkbox.Parent = Options
				Checkbox.LayoutOrder = LayoutOrderModule

				local TitleLabel = Instance.new("TextLabel")
				TitleLabel.Name = "TitleLabel"
				if SelectedLanguage == "th" then
					TitleLabel.FontFace = Font.new("rbxasset://fonts/families/NotoSansThai.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					TitleLabel.TextSize = 13
				else
					TitleLabel.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					TitleLabel.TextSize = 11
				end
				TitleLabel.TextColor3 = Color3.fromRGB(235,238,242)
				TitleLabel.TextTransparency = 0.2
				TitleLabel.Text = settings.title or "Skibidi"
				TitleLabel.Size = UDim2.new(0, 142, 0, 13)
				TitleLabel.AnchorPoint = Vector2.new(0, 0.5)
				TitleLabel.Position = UDim2.new(0, 0, 0.5, 0)
				TitleLabel.BackgroundTransparency = 1
				TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
				TitleLabel.Parent = Checkbox

				local KeybindBox = Instance.new("Frame")
				KeybindBox.Name = "KeybindBox"
				KeybindBox.Size = UDim2.fromOffset(14, 14)
				KeybindBox.Position = UDim2.new(1, -35, 0.5, 0)
				KeybindBox.AnchorPoint = Vector2.new(0, 0.5)
				KeybindBox.BackgroundColor3 = Color3.fromRGB(184,190,198)
				KeybindBox.BorderSizePixel = 0
				KeybindBox.Parent = Checkbox

				local KeybindCorner = Instance.new("UICorner")
				KeybindCorner.CornerRadius = UDim.new(0, 4)
				KeybindCorner.Parent = KeybindBox

				local KeybindLabel = Instance.new("TextLabel")
				KeybindLabel.Name = "KeybindLabel"
				KeybindLabel.Size = UDim2.new(1, 0, 1, 0)
				KeybindLabel.BackgroundTransparency = 1
				KeybindLabel.TextColor3 = Color3.fromRGB(0, 0, 0)
				KeybindLabel.TextScaled = false
				KeybindLabel.TextSize = 10
				KeybindLabel.Font = Enum.Font.SourceSans
				KeybindLabel.Text = Library._config._keybinds[settings.flag] 
					and string.gsub(tostring(Library._config._keybinds[settings.flag]), "Enum.KeyCode.", "") 
					or "..."
				KeybindLabel.Parent = KeybindBox

				local Box = Instance.new("Frame")
				Box.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Box.AnchorPoint = Vector2.new(1, 0.5)
				Box.BackgroundTransparency = 0.9
				Box.Position = UDim2.new(1, 0, 0.5, 0)
				Box.Name = "Box"
				Box.Size = UDim2.new(0, 15, 0, 15)
				Box.BorderSizePixel = 0
				Box.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Box.Parent = Checkbox

				local BoxCorner = Instance.new("UICorner")
				BoxCorner.CornerRadius = UDim.new(0, 4)
				BoxCorner.Parent = Box

				local Fill = Instance.new("Frame")
				Fill.AnchorPoint = Vector2.new(0.5, 0.5)
				Fill.BackgroundTransparency = 0.2
				Fill.Position = UDim2.new(0.5, 0, 0.5, 0)
				Fill.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Fill.Name = "Fill"
				Fill.BorderSizePixel = 0
				Fill.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Fill.Parent = Box

				local FillCorner = Instance.new("UICorner")
				FillCorner.CornerRadius = UDim.new(0, 3)
				FillCorner.Parent = Fill

				function CheckboxManager:change_state(state: boolean)
					self._state = state
					if self._state then
						TweenService:Create(Box, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							BackgroundTransparency = 0.7
						}):Play()
						TweenService:Create(Fill, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.fromOffset(9, 9)
						}):Play()
					else
						TweenService:Create(Box, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							BackgroundTransparency = 0.9
						}):Play()
						TweenService:Create(Fill, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.fromOffset(0, 0)
						}):Play()
					end
					Library._config._flags[settings.flag] = self._state
					Config:save(game.GameId, Library._config)
					settings.callback(self._state)
				end

				if Library:flag_type(settings.flag, "boolean") then
					CheckboxManager:change_state(Library._config._flags[settings.flag])
				end

				Connections[settings.flag..'_checkbox_click'] = ownedConnect(Checkbox.MouseButton1Click,function()
					if runtime.ToggleInputAllowed and not runtime.ToggleInputAllowed() then return end
					CheckboxManager:change_state(not CheckboxManager._state)
				end)

				Connections[settings.flag..'_input_began'] = ownedConnect(Checkbox.InputBegan,function(input, gameProcessed)
					if gameProcessed then return end
					if input.UserInputType ~= Enum.UserInputType.MouseButton3 then return end
					if Library._choosing_keybind then return end

					Library._choosing_keybind = true
					local chooseConnection
					chooseConnection = ownedConnect(UserInputService.InputBegan,function(keyInput, processed)
						if processed then return end
						if keyInput.UserInputType ~= Enum.UserInputType.Keyboard then return end
						if keyInput.KeyCode == Enum.KeyCode.Unknown then return end

						if keyInput.KeyCode == Enum.KeyCode.Backspace then
							ModuleManager:scale_keybind(true)
							Library._config._keybinds[settings.flag] = nil
							Config:save(game.GameId, Library._config)
							KeybindLabel.Text = "..."
							if Connections[settings.flag .. "_keybind"] then
								Connections[settings.flag .. "_keybind"]:Disconnect()
								Connections[settings.flag .. "_keybind"] = nil
							end
							chooseConnection:Disconnect()
							Library._choosing_keybind = false
							return
						end

						chooseConnection:Disconnect()
						Library._config._keybinds[settings.flag] = tostring(keyInput.KeyCode)
						Config:save(game.GameId, Library._config)
						if Connections[settings.flag .. "_keybind"] then
							Connections[settings.flag .. "_keybind"]:Disconnect()
							Connections[settings.flag .. "_keybind"] = nil
						end
						ModuleManager:connect_keybind()
						ModuleManager:scale_keybind()
						Library._choosing_keybind = false

						local keybind_string = string.gsub(tostring(Library._config._keybinds[settings.flag]), "Enum.KeyCode.", "")
						KeybindLabel.Text = keybind_string
					end)
				end)

				local keyPressConnection = ownedConnect(UserInputService.InputBegan,function(input, gameProcessed)
					if gameProcessed then return end
					if input.UserInputType == Enum.UserInputType.Keyboard then
						local storedKey = Library._config._keybinds[settings.flag]
						if storedKey and tostring(input.KeyCode) == storedKey then
							CheckboxManager:change_state(not CheckboxManager._state)
						end
					end
				end)
				Connections[settings.flag .. "_keypress"] = keyPressConnection

				return CheckboxManager
			end

			function ModuleManager:create_divider(settings: any)

				LayoutOrderModule = LayoutOrderModule + 1;

				if self._size == 0 then
					self._size = 11
				end

				self._size += 27

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
				end

				local dividerHeight = 1
				local dividerWidth = 207

				local OuterFrame = Instance.new('Frame')
				OuterFrame.Size = UDim2.new(0, dividerWidth, 0, 20)
				OuterFrame.BackgroundTransparency = 1
				OuterFrame.Name = 'OuterFrame'
				OuterFrame.Parent = Options
				OuterFrame.LayoutOrder = LayoutOrderModule

				if settings and settings.showtopic then
					local TextLabel = Instance.new('TextLabel')
					TextLabel.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					TextLabel.TextColor3 = Color3.fromRGB(235,238,242)
					TextLabel.TextTransparency = 0
					TextLabel.Text = settings.title
					TextLabel.Size = UDim2.new(0, 153, 0, 13)
					TextLabel.Position = UDim2.new(0.5, 0, 0.501, 0)
					TextLabel.BackgroundTransparency = 1
					TextLabel.TextXAlignment = Enum.TextXAlignment.Center
					TextLabel.BorderSizePixel = 0
					TextLabel.AnchorPoint = Vector2.new(0.5,0.5)
					TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
					TextLabel.TextSize = 11
					TextLabel.BackgroundColor3 = Color3.fromRGB(235,238,242)
					TextLabel.ZIndex = 3;
					TextLabel.TextStrokeTransparency = 0;
					TextLabel.Parent = OuterFrame
				end;

				if not settings or settings and not settings.disableline then

					local Divider = Instance.new('Frame')
					Divider.Size = UDim2.new(1, 0, 0, dividerHeight)
					Divider.BackgroundColor3 = Color3.fromRGB(235,238,242)
					Divider.BorderSizePixel = 0
					Divider.Name = 'Divider'
					Divider.Parent = OuterFrame
					Divider.ZIndex = 2;
					Divider.Position = UDim2.new(0, 0, 0.5, -dividerHeight / 2)

					local Gradient = Instance.new('UIGradient')
					Gradient.Parent = Divider
					Gradient.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(235,238,242)),
						ColorSequenceKeypoint.new(0.5, Color3.fromRGB(235,238,242)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255, 0))
					})
					Gradient.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),   
						NumberSequenceKeypoint.new(0.5, 0),
						NumberSequenceKeypoint.new(1, 1)
					})
					Gradient.Rotation = 0

					local UICorner = Instance.new('UICorner')
					UICorner.CornerRadius = UDim.new(0, 2)
					UICorner.Parent = Divider

				end;

				return true;
			end

			function ModuleManager:create_slider(settings: any)

				LayoutOrderModule = LayoutOrderModule + 1

				local SliderManager = {}

				if self._size == 0 then
					self._size = 11
				end

				self._size += 27

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
				end

				Options.Size = UDim2.new(1, -8, 0, self._size)

				local Slider = Instance.new('TextButton')
				Slider.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal);
				Slider.TextSize = 14;
				Slider.TextColor3 = Color3.fromRGB(0, 0, 0)
				Slider.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Slider.Text = ''
				Slider.AutoButtonColor = false
				Slider.BackgroundTransparency = 1
				Slider.Name = 'Slider'
				Slider.Size = UDim2.new(0, 207, 0, 22)
				Slider.BorderSizePixel = 0
				Slider.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
				Slider.Parent = Options
				Slider.LayoutOrder = LayoutOrderModule

				local TextLabel = Instance.new('TextLabel')
				if GG.SelectedLanguage == "th" then
					TextLabel.FontFace = Font.new("rbxasset://fonts/families/NotoSansThai.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					TextLabel.TextSize = 13;
				else
					TextLabel.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					TextLabel.TextSize = 11;
				end;
				TextLabel.TextColor3 = Color3.fromRGB(235,238,242)
				TextLabel.TextTransparency = 0.20000000298023224
				TextLabel.Text = settings.title
				TextLabel.Size = UDim2.new(0, 153, 0, 13)
				TextLabel.Position = UDim2.new(0, 0, 0.05000000074505806, 0)
				TextLabel.BackgroundTransparency = 1
				TextLabel.TextXAlignment = Enum.TextXAlignment.Left
				TextLabel.BorderSizePixel = 0
				TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
				TextLabel.BackgroundColor3 = Color3.fromRGB(235,238,242)
				TextLabel.Parent = Slider

				local Drag = Instance.new('Frame')
				Drag.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Drag.AnchorPoint = Vector2.new(0.5, 1)
				Drag.BackgroundTransparency = 0.8999999761581421
				Drag.Position = UDim2.new(0.5, 0, 0.949999988079071, 0)
				Drag.Name = 'Drag'
				Drag.Size = UDim2.new(0, 207, 0, 4)
				Drag.BorderSizePixel = 0
				Drag.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Drag.Parent = Slider

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 12)
				UICorner.Parent = Drag

				local Fill = Instance.new('Frame')
				Fill.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Fill.AnchorPoint = Vector2.new(0, 0.5)
				Fill.BackgroundTransparency = 0.08
				Fill.Position = UDim2.new(0, 0, 0.5, 0)
				Fill.Name = 'Fill'
				Fill.Size = UDim2.new(0, 103, 0, 4)
				Fill.BorderSizePixel = 0
				Fill.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Fill.Parent = Drag

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 3)
				UICorner.Parent = Fill

				local UIGradient = Instance.new('UIGradient')
				UIGradient.Color = ColorSequence.new{
					ColorSequenceKeypoint.new(0, Color3.fromRGB(219,224,230)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(122,129,138))
				}
				UIGradient.Parent = Fill

				local Circle = Instance.new('Frame')
				Circle.AnchorPoint = Vector2.new(1, 0.5)
				Circle.Name = 'Circle'
				Circle.Position = UDim2.new(1, 0, 0.5, 0)
				Circle.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Circle.Size = UDim2.new(0, 6, 0, 6)
				Circle.BorderSizePixel = 0
				Circle.BackgroundColor3 = Color3.fromRGB(235,238,242)
				Circle.Parent = Fill

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 12)
				UICorner.Parent = Circle

				local Value = Instance.new('TextLabel')
				Value.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
				Value.TextColor3 = Color3.fromRGB(235,238,242)
				Value.TextTransparency = 0.20000000298023224
				Value.Text = '50'
				Value.Name = 'Value'
				Value.Size = UDim2.new(0, 42, 0, 13)
				Value.AnchorPoint = Vector2.new(1, 0)
				Value.Position = UDim2.new(1, 0, 0, 0)
				Value.BackgroundTransparency = 1
				Value.TextXAlignment = Enum.TextXAlignment.Right
				Value.BorderSizePixel = 0
				Value.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Value.TextSize = 10
				Value.BackgroundColor3 = Color3.fromRGB(235,238,242)
				Value.Parent = Slider

				function SliderManager:set_percentage(percentage: number,force: boolean?)
					local rounded_number = 0

					if settings.round_number then
						rounded_number = math.floor(percentage)
					else
						rounded_number = math.floor(percentage * 10) / 10
					end

					percentage = (percentage - settings.minimum_value) / (settings.maximum_value - settings.minimum_value)

					local slider_size = math.clamp(percentage, 0.02, 1) * Drag.Size.X.Offset
					local number_threshold = math.clamp(rounded_number, settings.minimum_value, settings.maximum_value)
					local changed=self._last_value~=number_threshold
					if not changed and not force then return false end
					self._last_value=number_threshold

					Library._config._flags[settings.flag] = number_threshold
					Value.Text = number_threshold

					if changed then TweenService:Create(Fill, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Size = UDim2.fromOffset(slider_size, Drag.Size.Y.Offset)
					}):Play() end

					settings.callback(number_threshold)
					return changed
				end

				function SliderManager:update(point)
					local width=Drag.AbsoluteSize.X;if width<=0 then width=Drag.Size.X.Offset end
					if width<=0 then return end
					local mouse_position = ((point and point.X or mouse.X) - Drag.AbsolutePosition.X) / width
					local percentage = settings.minimum_value + (settings.maximum_value - settings.minimum_value) * mouse_position

					self:set_percentage(percentage)
				end

				function SliderManager:input(event)
					local initial=self._last_value
					local begun=pointer:Begin(Slider,event,function(changed)self:update(changed.Position)end,function(reason)
						if reason~='unload' and not settings.ignoresaved and self._last_value~=initial then Config:save(game.GameId,Library._config)end
					end)
					if begun then self:update(event and event.Position)end
				end

				if Library:flag_type(settings.flag, 'number') then
					if not settings.ignoresaved then
						SliderManager:set_percentage(Library._config._flags[settings.flag]);
					else
						SliderManager:set_percentage(settings.value);
					end;
				else
					SliderManager:set_percentage(settings.value);
				end;

				ownedConnect(Slider.InputBegan,function(event)
					if event.UserInputType==Enum.UserInputType.MouseButton1 then SliderManager:input(event)end
				end)
				ownedConnect(Slider.MouseButton1Down,function()
					if pointer.active and pointer.active.control==Slider and pointer.active.input then return end
					SliderManager:input(nil)
				end)

				return SliderManager
			end

function ModuleManager:create_range_slider(settings: any)
    LayoutOrderModule = LayoutOrderModule + 1

    local RangeSliderManager = {
        min_value = settings.min_value or 1,
        max_value = settings.max_value or 2,
        min_thumb = nil,
        max_thumb = nil,
        fill = nil,
        drag = nil
    }

    if self._size == 0 then
        self._size = 11
    end

    self._size += 27

    if ModuleManager._state then
        Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
    end

    Options.Size = UDim2.new(1, -8, 0, self._size)

    local Slider = Instance.new('TextButton')
    Slider.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal);
    Slider.TextSize = 14;
    Slider.TextColor3 = Color3.fromRGB(0, 0, 0)
    Slider.BorderColor3 = Color3.fromRGB(0, 0, 0)
    Slider.Text = ''
    Slider.AutoButtonColor = false
    Slider.BackgroundTransparency = 1
    Slider.Name = 'RangeSlider'
    Slider.Size = UDim2.new(0, 207, 0, 22)
    Slider.BorderSizePixel = 0
    Slider.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    Slider.Parent = Options
    Slider.LayoutOrder = LayoutOrderModule

    local TextLabel = Instance.new('TextLabel')
    if GG.SelectedLanguage == "th" then
        TextLabel.FontFace = Font.new("rbxasset://fonts/families/NotoSansThai.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
        TextLabel.TextSize = 13;
    else
        TextLabel.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
        TextLabel.TextSize = 11;
    end;
    TextLabel.TextColor3 = Color3.fromRGB(235,238,242)
    TextLabel.TextTransparency = 0.20000000298023224
    TextLabel.Text = settings.title
    TextLabel.Size = UDim2.new(0, 153, 0, 13)
    TextLabel.Position = UDim2.new(0, 0, 0.05000000074505806, 0)
    TextLabel.BackgroundTransparency = 1
    TextLabel.TextXAlignment = Enum.TextXAlignment.Left
    TextLabel.BorderSizePixel = 0
    TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
    TextLabel.BackgroundColor3 = Color3.fromRGB(235,238,242)
    TextLabel.Parent = Slider

    local Drag = Instance.new('Frame')
    Drag.BorderColor3 = Color3.fromRGB(0, 0, 0)
    Drag.AnchorPoint = Vector2.new(0.5, 1)
    Drag.BackgroundTransparency = 0.8999999761581421
    Drag.Position = UDim2.new(0.5, 0, 0.949999988079071, 0)
    Drag.Name = 'Drag'
    Drag.Size = UDim2.new(0, 207, 0, 4)
    Drag.BorderSizePixel = 0
    Drag.BackgroundColor3 = Color3.fromRGB(184,190,198)
    Drag.Parent = Slider
    RangeSliderManager.drag = Drag

    local UICorner = Instance.new('UICorner')
    UICorner.CornerRadius = UDim.new(0, 12)
    UICorner.Parent = Drag

    local Fill = Instance.new('Frame')
    Fill.BorderColor3 = Color3.fromRGB(0, 0, 0)
    Fill.AnchorPoint = Vector2.new(0, 0.5)
    Fill.BackgroundTransparency = 0.08
    Fill.Position = UDim2.new(0, 0, 0.5, 0)
    Fill.Name = 'Fill'
    Fill.Size = UDim2.new(0, 0, 0, 4)
    Fill.BorderSizePixel = 0
    Fill.BackgroundColor3 = Color3.fromRGB(184,190,198)
    Fill.Parent = Drag
    RangeSliderManager.fill = Fill

    local UICornerFill = Instance.new('UICorner')
    UICornerFill.CornerRadius = UDim.new(0, 3)
    UICornerFill.Parent = Fill

    local UIGradient = Instance.new('UIGradient')
    UIGradient.Color = ColorSequence.new{
        ColorSequenceKeypoint.new(0, Color3.fromRGB(219,224,230)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(122,129,138))
    }
    UIGradient.Parent = Fill

    local MinThumb = Instance.new('Frame')
    MinThumb.AnchorPoint = Vector2.new(0.5, 0.5)
    MinThumb.Name = 'MinThumb'
    MinThumb.Position = UDim2.new(0, 0, 0.5, 0)
    MinThumb.BorderColor3 = Color3.fromRGB(0, 0, 0)
    MinThumb.Size = UDim2.new(0, 6, 0, 6)
    MinThumb.BorderSizePixel = 0
    MinThumb.BackgroundColor3 = Color3.fromRGB(235,238,242)
    MinThumb.Parent = Drag
    RangeSliderManager.min_thumb = MinThumb

    local MinCorner = Instance.new('UICorner')
    MinCorner.CornerRadius = UDim.new(0, 12)
    MinCorner.Parent = MinThumb

    local MaxThumb = Instance.new('Frame')
    MaxThumb.AnchorPoint = Vector2.new(0.5, 0.5)
    MaxThumb.Name = 'MaxThumb'
    MaxThumb.Position = UDim2.new(0, 0, 0.5, 0)
    MaxThumb.BorderColor3 = Color3.fromRGB(0, 0, 0)
    MaxThumb.Size = UDim2.new(0, 6, 0, 6)
    MaxThumb.BorderSizePixel = 0
    MaxThumb.BackgroundColor3 = Color3.fromRGB(235,238,242)
    MaxThumb.Parent = Drag
    RangeSliderManager.max_thumb = MaxThumb

    local MaxCorner = Instance.new('UICorner')
    MaxCorner.CornerRadius = UDim.new(0, 12)
    MaxCorner.Parent = MaxThumb

    local ValueDisplay = Instance.new('TextLabel')
    ValueDisplay.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
    ValueDisplay.TextColor3 = Color3.fromRGB(235,238,242)
    ValueDisplay.TextTransparency = 0.20000000298023224
    ValueDisplay.Text = string.format("%.3f, %.3f", RangeSliderManager.min_value, RangeSliderManager.max_value)
    ValueDisplay.Name = 'Value'
    ValueDisplay.Size = UDim2.new(0, 80, 0, 13)
    ValueDisplay.AnchorPoint = Vector2.new(1, 0)
    ValueDisplay.Position = UDim2.new(1, 0, 0, 0)
    ValueDisplay.BackgroundTransparency = 1
    ValueDisplay.TextXAlignment = Enum.TextXAlignment.Right
    ValueDisplay.BorderSizePixel = 0
    ValueDisplay.BorderColor3 = Color3.fromRGB(0, 0, 0)
    ValueDisplay.TextSize = 10
    ValueDisplay.BackgroundColor3 = Color3.fromRGB(235,238,242)
    ValueDisplay.Parent = Slider

    function RangeSliderManager:update_positions(with_animation)
        local changed=self._last_min~=self.min_value or self._last_max~=self.max_value
        if not changed then return end
        self._last_min,self._last_max=self.min_value,self.max_value

        local min_percent = (self.min_value - settings.minimum_value) / (settings.maximum_value - settings.minimum_value)
        local max_percent = (self.max_value - settings.minimum_value) / (settings.maximum_value - settings.minimum_value)
        
        min_percent = math.clamp(min_percent, 0, 1)
        max_percent = math.clamp(max_percent, 0, 1)
        
        if with_animation then

            TweenService:Create(self.min_thumb, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Position = UDim2.new(min_percent, 0, 0.5, 0)
            }):Play()
            
            TweenService:Create(self.max_thumb, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Position = UDim2.new(max_percent, 0, 0.5, 0)
            }):Play()
            
            TweenService:Create(self.fill, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Size = UDim2.new(max_percent - min_percent, 0, 1, 0),
                Position = UDim2.new(min_percent, 0, 0.5, 0)
            }):Play()
        else

            self.min_thumb.Position = UDim2.new(min_percent, 0, 0.5, 0)
            self.max_thumb.Position = UDim2.new(max_percent, 0, 0.5, 0)
            self.fill.Size = UDim2.new(max_percent - min_percent, 0, 1, 0)
            self.fill.Position = UDim2.new(min_percent, 0, 0.5, 0)
        end
        
        local rounded_min = settings.round_number and math.floor(self.min_value) or self.min_value
        local rounded_max = settings.round_number and math.floor(self.max_value) or self.max_value
        
        if settings.round_number then
            ValueDisplay.Text = string.format("%d, %d", rounded_min, rounded_max)
        else
            ValueDisplay.Text = string.format("%.3f, %.3f", rounded_min, rounded_max)
        end
        
        Library._config._flags[settings.flag.."_min"] = self.min_value
        Library._config._flags[settings.flag.."_max"] = self.max_value
        Config:save(game.GameId, Library._config)
        
        settings.callback(self.min_value, self.max_value)
    end

    local active_thumb = nil
    local is_dragging = false
    
    local on_input_changed
    local function on_input_began(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        
        local mouse_pos = mouse.X - Drag.AbsolutePosition.X
        local total_width = Drag.Size.X.Offset
        
        local min_pixel = (RangeSliderManager.min_value - settings.minimum_value) / (settings.maximum_value - settings.minimum_value) * total_width
        local max_pixel = (RangeSliderManager.max_value - settings.minimum_value) / (settings.maximum_value - settings.minimum_value) * total_width
        
        local min_dist = math.abs(mouse_pos - min_pixel)
        local max_dist = math.abs(mouse_pos - max_pixel)
        
        local chosen
        if min_dist < 15 and min_dist < max_dist then chosen='min'
        elseif max_dist < 15 then chosen='max' end
        if chosen then
            local begun=pointer:Begin(Slider,input,on_input_changed,function()
                active_thumb=nil;is_dragging=false
            end)
            if begun then active_thumb=chosen;is_dragging=true end
        end
    end
    
    on_input_changed=function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
        if not active_thumb then return end
        
        local mouse_pos = math.clamp(input.Position.X - Drag.AbsolutePosition.X, 0, Drag.Size.X.Offset)
        local percentage = mouse_pos / Drag.Size.X.Offset
        local new_value = settings.minimum_value + (settings.maximum_value - settings.minimum_value) * percentage
        
        if active_thumb == "min" then

            new_value = math.min(new_value, RangeSliderManager.max_value)
            new_value = math.max(new_value, settings.minimum_value)
            RangeSliderManager.min_value = new_value
        elseif active_thumb == "max" then

            new_value = math.max(new_value, RangeSliderManager.min_value)
            new_value = math.min(new_value, settings.maximum_value)
            RangeSliderManager.max_value = new_value
        end
        
        RangeSliderManager:update_positions(false)
    end
    
    ownedConnect(Slider.InputBegan,on_input_began)
    
    if Library:flag_type(settings.flag.."_min", 'number') then
        RangeSliderManager.min_value = Library._config._flags[settings.flag.."_min"]
        RangeSliderManager.max_value = Library._config._flags[settings.flag.."_max"] or settings.max_value
    end

    task.spawn(function()
        task.wait()
        RangeSliderManager:update_positions(true)
    end)

    return RangeSliderManager
end

			function ModuleManager:create_dropdown(settings: any)

				if not settings.Order then
					LayoutOrderModule = LayoutOrderModule + 1;
				end;

				local DropdownManager = {
					_state = false,
					_size = 0
				}
				local optionValues={}
				local function caption(value)
					if type(settings.format_label)=='function' then return tostring(settings.format_label(value)) end
					return (typeof(value)=='string' and value) or value.Name
				end

				if not settings.Order then
					if self._size == 0 then
						self._size = 11
					end

					self._size += 44
				end;

				if not settings.Order then
					if ModuleManager._state then
						Module.Size = UDim2.new(1, -8, 0, 93 + self._size)
					end
					Options.Size = UDim2.new(1, -8, 0, self._size)
				end

				local Dropdown = Instance.new('TextButton')
				Dropdown.FontFace = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.Regular, Enum.FontStyle.Normal)
				Dropdown.TextColor3 = Color3.fromRGB(0, 0, 0)
				Dropdown.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Dropdown.Text = ''
				Dropdown.AutoButtonColor = false
				Dropdown.BackgroundTransparency = 1
				Dropdown.Name = 'Dropdown'
				Dropdown.Size = UDim2.new(0, 207, 0, 39)
				Dropdown.BorderSizePixel = 0
				Dropdown.TextSize = 14
				Dropdown.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
				Dropdown.Parent = Options

				if not settings.Order then
					Dropdown.LayoutOrder = LayoutOrderModule;
				else
					Dropdown.LayoutOrder = settings.OrderValue;
				end;

				if not Library._config._flags[settings.flag] then
					Library._config._flags[settings.flag] = {};
				end;

				local TextLabel = Instance.new('TextLabel')
				if GG.SelectedLanguage == "th" then
					TextLabel.FontFace = Font.new("rbxasset://fonts/families/NotoSansThai.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
					TextLabel.TextSize = 13;
				else
					TextLabel.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal);
					TextLabel.TextSize = 11;
				end;
				TextLabel.TextColor3 = Color3.fromRGB(235,238,242)
				TextLabel.TextTransparency = 0.20000000298023224
				TextLabel.Text = settings.title
				TextLabel.Size = UDim2.new(0, 207, 0, 13)
				TextLabel.BackgroundTransparency = 1
				TextLabel.TextXAlignment = Enum.TextXAlignment.Left
				TextLabel.BorderSizePixel = 0
				TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
				TextLabel.BackgroundColor3 = Color3.fromRGB(235,238,242)
				TextLabel.Parent = Dropdown

				local Box = Instance.new('Frame')
				Box.ClipsDescendants = true
				Box.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Box.AnchorPoint = Vector2.new(0.5, 0)
				Box.BackgroundTransparency = 0.8999999761581421
				Box.Position = UDim2.new(0.5, 0, 1.2000000476837158, 0)
				Box.Name = 'Box'
				Box.Size = UDim2.new(0, 207, 0, 22)
				Box.BorderSizePixel = 0
				Box.BackgroundColor3 = Color3.fromRGB(184,190,198)
				Box.Parent = TextLabel

				local UICorner = Instance.new('UICorner')
				UICorner.CornerRadius = UDim.new(0, 4)
				UICorner.Parent = Box

				local Header = Instance.new('Frame')
				Header.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Header.AnchorPoint = Vector2.new(0.5, 0)
				Header.BackgroundTransparency = 1
				Header.Position = UDim2.new(0.5, 0, 0, 0)
				Header.Name = 'Header'
				Header.Size = UDim2.new(0, 207, 0, 22)
				Header.BorderSizePixel = 0
				Header.BackgroundColor3 = Color3.fromRGB(235,238,242)
				Header.Parent = Box

				local CurrentOption = Instance.new('TextLabel')
				CurrentOption.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
				CurrentOption.TextColor3 = Color3.fromRGB(235,238,242)
				CurrentOption.TextTransparency = 0.20000000298023224
				CurrentOption.Name = 'CurrentOption'
				CurrentOption.Size = UDim2.new(0, 161, 0, 13)
				CurrentOption.AnchorPoint = Vector2.new(0, 0.5)
				CurrentOption.Position = UDim2.new(0.04999988153576851, 0, 0.5, 0)
				CurrentOption.BackgroundTransparency = 1
				CurrentOption.TextXAlignment = Enum.TextXAlignment.Center
				CurrentOption.BorderSizePixel = 0
				CurrentOption.BorderColor3 = Color3.fromRGB(0, 0, 0)
				CurrentOption.TextSize = 10
				CurrentOption.BackgroundColor3 = Color3.fromRGB(235,238,242)
				CurrentOption.Parent = Header
				local UIGradient = Instance.new('UIGradient')
				UIGradient.Transparency = NumberSequence.new{
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.704, 0),
					NumberSequenceKeypoint.new(0.872, 0.36250001192092896),
					NumberSequenceKeypoint.new(1, 1)
				}
				UIGradient.Parent = CurrentOption

				local Arrow = Instance.new('TextLabel')
				Arrow.Text = "⇅"
				Arrow.FontFace = Font.new(
					'rbxasset://fonts/families/GothamSSm.json',
					Enum.FontWeight.SemiBold
				)
				Arrow.TextSize = 10
				Arrow.TextColor3 = Color3.fromRGB(235,238,242)
				Arrow.BackgroundTransparency = 1
				Arrow.Size = UDim2.new(0, 10, 0, 10)
				Arrow.Position = UDim2.new(0.91, 0, 0.5, 0)
				Arrow.AnchorPoint = Vector2.new(0, 0.5)
				Arrow.Parent = Header

				local Options = Instance.new('ScrollingFrame')
				Options.ScrollBarImageColor3 = Color3.fromRGB(0, 0, 0)
				Options.Active = true
				Options.ScrollBarImageTransparency = 1
				Options.AutomaticCanvasSize = Enum.AutomaticSize.XY
				Options.ScrollBarThickness = 0
				Options.Name = 'Options'
				Options.Size = UDim2.new(0, 207, 0, 0)
				Options.BackgroundTransparency = 1
				Options.Position = UDim2.new(0, 0, 1, 0)
				Options.BackgroundColor3 = Color3.fromRGB(235,238,242)
				Options.BorderColor3 = Color3.fromRGB(0, 0, 0)
				Options.BorderSizePixel = 0
				Options.CanvasSize = UDim2.new(0, 0, 0.5, 0)
				Options.Parent = Box

				local UIListLayout = Instance.new('UIListLayout')
				UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
				UIListLayout.Parent = Options

				local UIPadding = Instance.new('UIPadding')
				UIPadding.PaddingTop = UDim.new(0, -1)
				UIPadding.PaddingLeft = UDim.new(0, 8)
				UIPadding.Parent = Options

				local UIListLayout = Instance.new('UIListLayout')
				UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
				UIListLayout.Parent = Box

				function DropdownManager:update(option: string)
					-- Captions are presentation only. Native callbacks/config keep stable IDs.
					if type(settings.format_label)=='function' then
						local entries=Library._config._flags[settings.flag]
						if settings.multi_dropdown then
							if type(entries)~='table'then entries={}end
							local shown={};for _,id in ipairs(entries)do shown[#shown+1]=caption(id)end
							CurrentOption.Text=table.concat(shown,', ')
							Library._config._flags[settings.flag]=entries
						else CurrentOption.Text=caption(option);Library._config._flags[settings.flag]=option end
						for _,object in Options:GetChildren()do
							if object.Name=='Option'then
								local id=optionValues[object]
								local chosen=settings.multi_dropdown and table.find(entries,id)~=nil or not settings.multi_dropdown and id==option
								object.TextTransparency=chosen and .2 or .6
							end
						end
						Config:save(game.GameId,Library._config);settings.callback(option);return
					end

					if settings.multi_dropdown then
						if settings.touch_safe then
							local entries = Library._config._flags[settings.flag]
							if type(entries) ~= 'table' then entries = {} end
							CurrentOption.Text = table.concat(entries, ', ')
							for _, object in Options:GetChildren() do
								if object.Name == 'Option' then
									object.TextTransparency = table.find(entries, object.Text) and 0.2 or 0.6
								end
							end
							Library._config._flags[settings.flag] = entries
						else

						if not Library._config._flags[settings.flag] then
							Library._config._flags[settings.flag] = {};
						end;

						local CurrentTargetValue = nil;

						if #Library._config._flags[settings.flag] > 0 then

							CurrentTargetValue = convertTableToString(Library._config._flags[settings.flag]);

						end;

						local selected = {}

						if CurrentTargetValue then
							for value in string.gmatch(CurrentTargetValue, "([^,]+)") do

								local trimmedValue = value:match("^%s*(.-)%s*$")

								if trimmedValue ~= "Label" then
									table.insert(selected, trimmedValue)
								end
							end
						else
							for value in string.gmatch(CurrentOption.Text, "([^,]+)") do

								local trimmedValue = value:match("^%s*(.-)%s*$")

								if trimmedValue ~= "Label" then
									table.insert(selected, trimmedValue)
								end
							end
						end;

						local CurrentTextGet = convertStringToTable(CurrentOption.Text);

						optionSkibidi = "nil";
						if typeof(option) ~= 'string' then
							optionSkibidi = option.Name;
						else
							optionSkibidi = option;
						end;

						local found = false
						for i, v in pairs(CurrentTextGet) do
							if v == optionSkibidi then
								table.remove(CurrentTextGet, i);
								break;
							end
						end

						CurrentOption.Text = table.concat(selected, ", ")
						local OptionsChild = {}

						for _, object in Options:GetChildren() do
							if object.Name == "Option" then
								table.insert(OptionsChild, object.Text)
								if table.find(selected, object.Text) then
									object.TextTransparency = 0.2
								else
									object.TextTransparency = 0.6
								end
							end
						end

						CurrentTargetValue = convertStringToTable(CurrentOption.Text);

						for _, v in CurrentTargetValue do
							if not table.find(OptionsChild, v) and table.find(selected, v) then
								table.remove(selected, _)
							end;
						end;

						CurrentOption.Text = table.concat(selected, ", ");

						Library._config._flags[settings.flag] = convertStringToTable(CurrentOption.Text);
						end
					else

						CurrentOption.Text = (typeof(option) == "string" and option) or option.Name
						for _, object in Options:GetChildren() do
							if object.Name == "Option" then

								if object.Text == CurrentOption.Text then
									object.TextTransparency = 0.2
								else
									object.TextTransparency = 0.6
								end
							end
						end
						Library._config._flags[settings.flag] = option
					end

					Config:save(game.GameId, Library._config)

					settings.callback(option)
				end

				local CurrentDropSizeState = 0;

				function DropdownManager:unfold_settings()
					self._state = not self._state

					if self._state then

						ModuleManager._multiplier += self._size
						CurrentDropSizeState = self._size

						TweenService:Create(Module, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.new(1, -8, 0, 93 + ModuleManager._size + ModuleManager._multiplier)
						}):Play()

						TweenService:Create(Module.Options, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.new(1, -8, 0, ModuleManager._size + ModuleManager._multiplier)
						}):Play()

						TweenService:Create(Dropdown, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.fromOffset(207, 39 + self._size)
						}):Play()

						TweenService:Create(Box, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.fromOffset(207, 22 + self._size)
						}):Play()

						TweenService:Create(Arrow, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Rotation = 180
						}):Play()
					else

						ModuleManager._multiplier -= self._size
						CurrentDropSizeState = 0

						TweenService:Create(Module, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.new(1, -8, 0, 93 + ModuleManager._size + ModuleManager._multiplier)
						}):Play()

						TweenService:Create(Module.Options, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.new(1, -8, 0, ModuleManager._size + ModuleManager._multiplier)
						}):Play()

						TweenService:Create(Dropdown, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.fromOffset(207, 39)
						}):Play()

						TweenService:Create(Box, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Size = UDim2.fromOffset(207, 22)
						}):Play()

						TweenService:Create(Arrow, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
							Rotation = 0
						}):Play()
					end
				end

				if #settings.options > 0 then
					DropdownManager._size = 3

					for index, value in settings.options do
						local Option = Instance.new('TextButton')
						Option.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
						Option.Active = settings.touch_safe == true
						Option.TextTransparency = 0.6000000238418579
						Option.AnchorPoint = Vector2.new(0, 0.5)
						Option.TextSize = 10
						Option.Size = UDim2.new(0, 186, 0, 16)
						Option.TextColor3 = Color3.fromRGB(235,238,242)
						Option.BorderColor3 = Color3.fromRGB(0, 0, 0)
						Option.Text = caption(value);optionValues[Option]=value
						Option.AutoButtonColor = false
						Option.Name = 'Option'
						Option.BackgroundTransparency = 1
						Option.TextXAlignment = Enum.TextXAlignment.Left
						Option.Selectable = false
						Option.Position = UDim2.new(0.04999988153576851, 0, 0.34210526943206787, 0)
						Option.BorderSizePixel = 0
						Option.BackgroundColor3 = Color3.fromRGB(235,238,242)
						Option.Parent = Options

						local UIGradient = Instance.new('UIGradient')
						UIGradient.Transparency = NumberSequence.new{
							NumberSequenceKeypoint.new(0, 0),
							NumberSequenceKeypoint.new(0.704, 0),
							NumberSequenceKeypoint.new(0.872, 0.36250001192092896),
							NumberSequenceKeypoint.new(1, 1)
						}
						UIGradient.Parent = Option

						ownedConnect(settings.touch_safe and Option.Activated or Option.MouseButton1Click,function()
							if not Library._config._flags[settings.flag] then
								Library._config._flags[settings.flag] = {};
							end;

							if settings.multi_dropdown then
								if table.find(Library._config._flags[settings.flag], value) then
									Library:remove_table_value(Library._config._flags[settings.flag], value)
								else
									table.insert(Library._config._flags[settings.flag], value)
								end
							end

							DropdownManager:update(value)
						end)

						if index > settings.maximum_options then
							continue
						end

						DropdownManager._size += 16
						Options.Size = UDim2.fromOffset(207, DropdownManager._size)
					end
				end

				function DropdownManager:New(value)
					Dropdown:Destroy(true);
					value.OrderValue = Dropdown.LayoutOrder
					ModuleManager._multiplier -= CurrentDropSizeState
					return ModuleManager:create_dropdown(value)
				end;

				if Library:flag_type(settings.flag, 'string') then
					DropdownManager:update(Library._config._flags[settings.flag])
				else
					DropdownManager:update(settings.options[1])
				end

				ownedConnect(settings.touch_safe and Dropdown.Activated or Dropdown.MouseButton1Click,function()
					DropdownManager:unfold_settings()
				end)

				return DropdownManager
			end

			function ModuleManager:create_feature(settings)

				local checked = false;

				LayoutOrderModule = LayoutOrderModule + 1

				if self._size == 0 then
					self._size = 11
				end

				self._size += 20

				if ModuleManager._state then
					Module.Size = UDim2.new(1, -8, 0, 93 + self._size);
				end

				Options.Size = UDim2.new(1, -8, 0, self._size);

				local FeatureContainer = Instance.new("Frame")
				FeatureContainer.Size = UDim2.new(0, 207, 0, 16)
				FeatureContainer.BackgroundTransparency = 1
				FeatureContainer.Parent = Options
				FeatureContainer.LayoutOrder = LayoutOrderModule

				local UIListLayout = Instance.new("UIListLayout")
				UIListLayout.FillDirection = Enum.FillDirection.Horizontal
				UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
				UIListLayout.Parent = FeatureContainer

				local FeatureButton = Instance.new("TextButton")
				FeatureButton.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal);
				FeatureButton.TextSize = 11;
				FeatureButton.Size = UDim2.new(1, -35, 0, 16)
				FeatureButton.BackgroundColor3 = Color3.fromRGB(25,27,30)
				FeatureButton.TextColor3 = Color3.fromRGB(224,228,234)
				FeatureButton.Text = "    " .. settings.title or "    " .. "Feature"
				FeatureButton.AutoButtonColor = false
				FeatureButton.TextXAlignment = Enum.TextXAlignment.Left
				FeatureButton.TextTransparency = 0.2
				FeatureButton.Parent = FeatureContainer

				local RightContainer = Instance.new("Frame")
				RightContainer.Size = UDim2.new(0, 45, 0, 16)
				RightContainer.BackgroundTransparency = 1
				RightContainer.Parent = FeatureContainer

				local RightLayout = Instance.new("UIListLayout")
				RightLayout.Padding = UDim.new(0.1, 0)
				RightLayout.FillDirection = Enum.FillDirection.Horizontal
				RightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
				RightLayout.SortOrder = Enum.SortOrder.LayoutOrder
				RightLayout.Parent = RightContainer

				local KeybindBox = Instance.new("TextLabel")
				KeybindBox.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.SemiBold, Enum.FontStyle.Normal);
				KeybindBox.Size = UDim2.new(0, 15, 0, 15)
				KeybindBox.BackgroundColor3 = Color3.fromRGB(184,190,198)
				KeybindBox.TextColor3 = Color3.fromRGB(235,238,242)
				KeybindBox.TextSize = 11
				KeybindBox.BackgroundTransparency = 1
				KeybindBox.LayoutOrder = 2;
				KeybindBox.Parent = RightContainer

				local KeybindButton = Instance.new("TextButton")
				KeybindButton.Size = UDim2.new(1, 0, 1, 0)
				KeybindButton.BackgroundTransparency = 1
				KeybindButton.TextTransparency = 1
				KeybindButton.Parent = KeybindBox

				local CheckboxCorner = Instance.new("UICorner", KeybindBox)
				CheckboxCorner.CornerRadius = UDim.new(0, 3)

				local UIStroke = Instance.new("UIStroke", KeybindBox)
				UIStroke.Color = Color3.fromRGB(184,190,198)
				UIStroke.Thickness = 1
				UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

				if not Library._config._flags then
					Library._config._flags = {}
				end

				if not Library._config._flags[settings.flag] then
					Library._config._flags[settings.flag] = {
						checked = false,
						BIND = settings.default or "Unknown"
					}
				end

				checked = Library._config._flags[settings.flag].checked
				KeybindBox.Text = Library._config._flags[settings.flag].BIND

				if KeybindBox.Text == "Unknown" then
					KeybindBox.Text = "...";
				end;

				local UseF_Var = nil;

				if not settings.disablecheck then
					local Checkbox = Instance.new("TextButton")
					Checkbox.Size = UDim2.new(0, 15, 0, 15)
					Checkbox.BackgroundColor3 = checked and Color3.fromRGB(184,190,198) or Color3.fromRGB(25,27,30)
					Checkbox.Text = ""
					Checkbox.Parent = RightContainer
					Checkbox.LayoutOrder = 1;

					local UIStroke = Instance.new("UIStroke", Checkbox)
					UIStroke.Color = Color3.fromRGB(184,190,198)
					UIStroke.Thickness = 1
					UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

					local CheckboxCorner = Instance.new("UICorner")
					CheckboxCorner.CornerRadius = UDim.new(0, 3)
					CheckboxCorner.Parent = Checkbox

					local function toggleState()
						checked = not checked
						Checkbox.BackgroundColor3 = checked and Color3.fromRGB(184,190,198) or Color3.fromRGB(25,27,30)
						Library._config._flags[settings.flag].checked = checked
						Config:save(game.GameId, Library._config)
						if settings.callback then
							settings.callback(checked)
						end
					end

					UseF_Var = toggleState

					ownedConnect(Checkbox.MouseButton1Click,toggleState)

				else

					UseF_Var = function()
						settings.button_callback();
					end;

				end;

				local function captureFeatureKey()
					KeybindBox.Text = "..."
					local inputConnection
					inputConnection = ownedConnect(game:GetService("UserInputService").InputBegan,function(input, gameProcessed)
						if gameProcessed then return end
						if input.UserInputType == Enum.UserInputType.Keyboard then
							local newKey = input.KeyCode.Name
							Library._config._flags[settings.flag].BIND = newKey
							if newKey ~= "Unknown" then
								KeybindBox.Text = newKey;
							end;
							Config:save(game.GameId, Library._config)
							inputConnection:Disconnect()
						elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
							Library._config._flags[settings.flag].BIND = "Unknown"
							KeybindBox.Text = "..."
							Config:save(game.GameId, Library._config)
							inputConnection:Disconnect()
						end
					end)
					Connections["keybind_input_" .. settings.flag] = inputConnection
				end

				owner.keyCaptures = owner.keyCaptures or {}
				owner.keyCaptures[settings.flag] = captureFeatureKey
				ownedConnect(KeybindButton.MouseButton1Click,captureFeatureKey)

				local keyPressConnection
				keyPressConnection = ownedConnect(game:GetService("UserInputService").InputBegan,function(input, gameProcessed)
					if gameProcessed then return end
					if input.UserInputType == Enum.UserInputType.Keyboard then
						if input.KeyCode.Name == Library._config._flags[settings.flag].BIND then
							UseF_Var();
						end
					end
				end)
				Connections["keybind_press_" .. settings.flag] = keyPressConnection

				ownedConnect(FeatureButton.MouseButton1Click,function()
					if settings.button_callback then
						settings.button_callback()
					end
				end)

				if not settings.disablecheck then
					settings.callback(checked);
				end;

				return FeatureContainer
			end                    

			return ModuleManager
		end

		return TabManager
	end

	Connections['library_visiblity'] = ownedConnect(UserInputService.InputBegan,function(input: InputObject, process: boolean)
		if process or input.UserInputType~=Enum.UserInputType.Keyboard then return end
        if runtime.MenuInputAllowed and not runtime.MenuInputAllowed() then return end
        if input.KeyCode ~= (runtime.MenuKey and runtime.MenuKey() or Enum.KeyCode.RightControl) then
			return
		end

		self._ui_open = not self._ui_open
		self:change_visiblity(self._ui_open)
	end)

	ownedConnect(self._ui.Container.Handler.Minimize.MouseButton1Click,function()
		self._ui_open = not self._ui_open
		self:change_visiblity(self._ui_open)
	end)

	return self
end

 Library.Owner=owner;Library.NativeConnections=Connections;Library.NotificationContainer=NotificationContainer;Library.PointerDrag=pointer
 function Library:Destroy()
  if owner.dead then return end;owner.dead=true
  pointer:Destroy()
  for _,connection in ipairs(owner.connections) do pcall(function() connection:Disconnect() end) end
  for _,thread in ipairs(owner.threads) do pcall(runtime.task.cancel,thread) end
  for index=#owner.instances,1,-1 do pcall(function() owner.instances[index]:Destroy() end) end
  for effect,value in pairs(effects) do if effect.Parent then pcall(function() effect.Enabled=value end) end end
 end
 return Library
end
