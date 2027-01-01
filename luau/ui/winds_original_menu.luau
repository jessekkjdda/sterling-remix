-- Data/callback bridge only. All visible controls are constructed by the supplied Winds UI.
local createVendor=require('./winds_original_vendor')
local layoutRules=require('./winds_control_layout')
local isMobile=require('./mobile_device')
local createSpacing=require('./control_spacing')
return function(runtime)
 local input=runtime.game:GetService('UserInputService')
 local spacing=createSpacing(runtime)
 local library={Windows={}}
 local function keyName(value)
  if runtime.typeof(value)=='EnumItem' then value=value.Name end
  value=tostring(value or 'None'):gsub('^Enum.KeyCode%.','')
  if value=='' or value=='Unknown' or value=='None' then return 'None' end
  local ok,key=pcall(function() return runtime.Enum.KeyCode[value] end)
  return ok and key and value or 'None'
 end
 local function selected(value)
  local map,list={},{}
  if type(value)=='table' then for key,item in pairs(value) do
   local name=type(key)=='number' and type(item)=='string' and item or item==true and key
   if name and not map[name] then map[name]=true;list[#list+1]=name end
  end end
  table.sort(list);return map,list
 end
 function library:CreateWindow(config)
  local window={MenuKey=keyName(config.menuKey),Width=698,Height=479,ScaleMultiplier=1,Tabs={},TabList={},Controls={},LogicalControls={},_serial=0,_keyControls={},_toggleBindings={},_panelsByTarget={}}
  if window.MenuKey=='None' then window.MenuKey='RightShift' end
  local adapted=table.clone(runtime);local vendor
  if adapted.EnableAcrylic==nil and isMobile(runtime) then adapted.EnableAcrylic=false end
  adapted.MenuKey=function() return runtime.Enum.KeyCode[window.MenuKey] end
  adapted.MenuInputAllowed=function()
   if window._capturing or vendor and vendor._choosing_keybind then return false end
   if vendor then for name,connection in pairs(vendor.NativeConnections) do
    if type(name)=='string' and name:sub(1,14)=='keybind_input_' and runtime.typeof(connection)=='RBXScriptConnection' and connection.Connected then return false end
   end end
   local ok,focused=pcall(function() return input:GetFocusedTextBox() end)
   return not (ok and focused)
  end
  adapted.ToggleInputAllowed=function()
   if window._capturing then window._capturing:CancelCapture() end
   return true
  end
  adapted.OnVisibility=function(_,value) if window.Gui then window:_applyVisibility(value) end end
  local nativeTween=runtime.game:GetService('TweenService')
  adapted.UiTweenService={Create=function(_,target,info,goal)
   local panel=window._panelsByTarget[target]
   if panel and goal.Size then
    return {Play=function() panel:RefreshLayout() end,Cancel=function() end}
   end
   return nativeTween:Create(target,info,goal)
  end}
  vendor=createVendor(adapted);local view=vendor.new()
  window.Vendor=vendor;window.View=view;window.Gui=view._ui;window.Root=view._ui.Container
  window.Connections=vendor.Owner.connections;library.Windows[#library.Windows+1]=window
  local owner=vendor.Owner
  local function find(start,name,class)
   for index=start+1,#owner.instances do local item=owner.instances[index]
    if (not name or item.Name==name) and (not class or item.ClassName==class) then return item end
   end
  end
  function window:_connect(signal,callback)
   local connection=signal:Connect(function(...) if not owner.dead then return callback(...) end end)
   owner.connections[#owner.connections+1]=connection;return connection
  end
  function window:SetMenuKey(value)
   value=keyName(value);if value=='None' then return false end
   self.MenuKey=value;return true
  end
  function window:_applyVisibility(value)
   self.Gui.Enabled=value
   vendor.PointerDrag:SetVisible(value)
   if not value then
    if self._capturing then self._capturing:CancelCapture() end
    local ok,focused=pcall(function() return input:GetFocusedTextBox() end)
    if ok and focused and focused:IsDescendantOf(self.Gui) then focused:ReleaseFocus() end
   end
   local blur=view._acrylic
   if blur then blur._shown=value;blur:change_visiblity(blur._quality_visible~=false) end
  end
  function window:SetVisible(value)
   view._ui_open=value==true;view:change_visiblity(view._ui_open)
  end
  function window:Toggle() self:SetVisible(not view._ui_open) end
  function window:SetNotificationSide(value)
   self.NotificationSide=value=='Left' and 'Left' or 'Right'
   local left=self.NotificationSide=='Left';local holder=vendor.NotificationContainer
   holder.AnchorPoint=runtime.Vector2.new(left and 0 or 1,1)
   holder.Position=runtime.UDim2.new(left and 0 or 1,left and 20 or -20,1,-20)
  end
  function window:Notify(options)
   if not owner.dead then vendor.SendNotification({title=options.title or 'sterling remix',text=options.content,duration=options.duration}) end
  end
  local paintingScale=false
  function window:SetScaleMultiplier(value)
   value=tonumber(value);if not value or value<=0 then return end
   self.ScaleMultiplier=math.clamp(value,.25,3)
   paintingScale=true;self.Root.UIScale.Scale=(view._ui_scale or 1)*self.ScaleMultiplier;paintingScale=false
  end
  function window:Destroy()
   if self._capturing then self._capturing:CancelCapture() end
   self._destroyed=true;vendor:Destroy()
  end
  function window:SelectTab(name)
   local tab=type(name)=='table' and name or self.Tabs[name]
   if tab then self.SelectedTab=tab;view:update_tabs(tab.Button);view:update_sections(tab.Columns.Left,tab.Columns.Right) end
  end
  local function emit(item,value)
   item.Value=value
   if not item._suppress and not owner.dead and type(item.Config.callback)=='function' then item.Config.callback(value) end
  end
  local function bindStyle(frame,label)
   frame.BackgroundColor3=runtime.Color3.fromRGB(25,27,30);frame.BackgroundTransparency=.1
   if label then label.TextColor3=runtime.Color3.fromRGB(235,238,242) end
  end
  function window:CreateTab(cfg)
   local icons={Main='rbxassetid://10734951847',Character='rbxassetid://10734952036',Visuals='rbxassetid://10734887784',Configs='rbxassetid://10734941499',['UI Settings']='rbxassetid://10734950309'}
   local start=#owner.instances;local native=view:create_tab(cfg.name,icons[cfg.name] or '')
   local tab={Name=cfg.name,Description=cfg.description,Native=native,Button=find(start,'Tab','TextButton'),Panels={},Groups={},Window=self,
    Columns={Left=find(start,'LeftSection','ScrollingFrame'),Right=find(start,'RightSection','ScrollingFrame')}}
   self.Tabs[cfg.name]=tab;self.TabList[#self.TabList+1]=tab
   for _,column in pairs(tab.Columns)do
    local list=column:FindFirstChildOfClass('UIListLayout');if list then list.Padding=runtime.UDim.new(0,12)end
   end
   self:_connect(tab.Button.MouseButton1Click,function() self.SelectedTab=tab end)
   if not self.SelectedTab then self:SelectTab(tab) end
   function tab:_CreateCard(cfg)
    window._serial+=1
    local panel={Name=cfg.name,Group=cfg.group,GroupName=cfg.group and cfg.group.Name or cfg.name,Side=cfg.side=='Right' and 'Right' or 'Left',Controls={},Tab=self,Flag='winds_card_'..window._serial}
    local start=#owner.instances
    local native=self.Native:create_module({title=cfg.name,description='',flag=panel.Flag,section=panel.Side:lower(),callback=function(value)
     if panel.Primary then emit(panel.Primary,value) end
    end})
    panel.Native=native;panel.Frame=find(start,'Module','Frame');panel.Header=panel.Frame.Header;panel.Options=panel.Frame.Options
    spacing.Header(panel)
    panel.SearchEntry=vendor._all_modules[#vendor._all_modules]
    panel.SearchEntry.title=panel.SearchEntry.title..' '..string.lower(panel.GroupName)
    window._panelsByTarget[panel.Frame]=panel;window._panelsByTarget[panel.Options]=panel
    function panel:RefreshLayout()
     if self._fitting or owner.dead or not self.Frame.Parent then return end
     self._fitting=true
     local height=spacing.Height(self)
     local open=self.Utility or self.EditableWhenOff or self.Native._state==true
     self.Options.Visible=open and height>0
     local size=self.Options.Size
     self.Options.Size=runtime.UDim2.new(size.X.Scale,size.X.Offset,0,height)
     size=self.Frame.Size
     self.Frame.Size=runtime.UDim2.new(size.X.Scale,size.X.Offset,0,(self.HeaderHeight or 93)+(open and height or 0))
     self._fitting=false
    end
    function panel:CompactUtilityHeader()
     if self.Tab.Name~='UI Settings' and not self.CompactHeader then return end
     self.HeaderHeight=self.CompactHeader and 44 or 58
     self.Header.Size=runtime.UDim2.new(1,0,0,self.HeaderHeight)
     self.Header.ModuleName.Position=runtime.UDim2.new(.073,0,0,22)
     self.Header.Description.Visible=false
     local divider
     for _,child in ipairs(self.Header:GetChildren()) do if child.Name=='Divider' then
      if divider then child.Visible=false else divider=child;child.Position=runtime.UDim2.new(.5,0,1,0) end
     end end
    end
    local layout=panel.Options:FindFirstChildOfClass('UIListLayout')
    if layout then window:_connect(layout:GetPropertyChangedSignal('AbsoluteContentSize'),function() panel:RefreshLayout() end) end
    bindStyle(panel.Header.Keybind,panel.Header.Keybind.TextLabel)
    self.Panels[#self.Panels+1]=panel
    local function control(kind,cfg)
     window._serial+=1
     local item={Kind=kind,Id=cfg.id,Name=cfg.name,Config=cfg,Panel=panel,Flag='winds_control_'..window._serial,_suppress=true}
     panel.SearchEntry.title=panel.SearchEntry.title..' '..string.lower(tostring(cfg.name or ''))
     panel.Controls[#panel.Controls+1]=item;window.Controls[#window.Controls+1]=item;return item
    end
    function panel:CreateToggle(cfg)
     local item=control('Toggle',cfg)
     if not self.Primary and not cfg.derived then
      self.Primary=item;item.IsHeader=true;item.Native=native;item.Frame=panel.Frame;item.Button=panel.Header
      panel.Header.ModuleName.Text=cfg.name;panel.Header.Description.Text=cfg.description or panel.GroupName
     else
      local start=#owner.instances
      item.Native=native:create_checkbox({title=cfg.name,flag=item.Flag,callback=function(value) emit(item,value) end})
      item.Frame=find(start,'Checkbox','TextButton');item.Button=item.Frame
      bindStyle(item.Frame.KeybindBox,item.Frame.KeybindBox.KeybindLabel)
     end
     function item:Set(value) self.Native:change_state(value==true) end
     item:Set(cfg.value);panel:RefreshLayout();item._suppress=false
     window:_bindToggle(item);return item
    end
    function panel:CreateSlider(cfg)
     local item=control('Slider',cfg);local step=cfg.increment or 1;local start=#owner.instances
     local function value(raw)
      local physical=tonumber(string.format('%.9f',raw*step))
      if item.ValueLabel then item.ValueLabel.Text=tostring(physical)..(cfg.suffix or '') end
      emit(item,physical)
     end
     item.Native=native:create_slider({title=cfg.name,flag=item.Flag,minimum_value=cfg.range[1]/step,maximum_value=cfg.range[2]/step,
      value=math.round((cfg.value or cfg.range[1])/step),round_number=true,callback=value})
     item.Frame=find(start,'Slider','TextButton');item.Track=item.Frame.Drag;item.Button=item.Frame;item.ValueLabel=item.Frame.Value
     function item:Set(v)
      v=math.clamp(tonumber(v) or cfg.range[1],cfg.range[1],cfg.range[2]);self.Native:set_percentage(math.round(v/step),true)
     end
     item:Set(cfg.value)
     -- Touch coordinates are converted into the native slider's logical value range.
     window:_connect(item.Frame.InputBegan,function(event)
      if event.UserInputType~=runtime.Enum.UserInputType.Touch then return end
      local function update(touch)
       local width=item.Track.AbsoluteSize.X;if width<=0 then return end
       local fraction=math.clamp((touch.Position.X-item.Track.AbsolutePosition.X)/width,0,1)
       item.Native:set_percentage((cfg.range[1]+(cfg.range[2]-cfg.range[1])*fraction)/step)
      end
      if vendor.PointerDrag:Begin(item.Frame,event,update)then update(event)end
     end)
     panel:RefreshLayout();item._suppress=false;return item
    end
    function panel:CreateInput(cfg)
     local item=control('Input',cfg);local start=#owner.instances
     item.Native=native:create_textbox({title=cfg.name,placeholder=cfg.placeholder,flag=item.Flag,callback=function(value)
      if not cfg.Live or item.Value~=value then emit(item,value)end
     end})
     item.Input=find(start,'Textbox','TextBox');item.Frame=item.Input
     if cfg.Height then
      native._size+=cfg.Height-item.Input.Size.Y.Offset
      item.Input.Size=runtime.UDim2.new(item.Input.Size.X.Scale,item.Input.Size.X.Offset,0,cfg.Height)
     end
     spacing.Input(panel,item,owner,cfg.Height)
     function item:Set(value)
      value=tostring(value or '');self.Input.Text=value;self.Native:update_text(value)
     end
     if cfg.Live then window:_connect(item.Input:GetPropertyChangedSignal('Text'),function()
      if item._suppress or item._liveQueued then return end
      item._liveQueued=true
      runtime.task.defer(function()
       item._liveQueued=false
       if not owner.dead and item.Input.Parent and item.Value~=item.Input.Text then emit(item,item.Input.Text)end
      end)
     end)end
     item:Set(cfg.value);panel:RefreshLayout();item._suppress=false;return item
    end
    function panel:CreateDropdown(cfg)
     local item=control('Dropdown',cfg);local placeholder=cfg.placeholder or 'None';local emptyLabel=cfg.placeholder or 'Label'
     local visible,labels={},{}
     local function display(value)
      if type(cfg.FormatLabel)=='function' then return tostring(cfg.FormatLabel(value)) end
      return value
     end
     local function caption(list)
      local result={};for _,value in ipairs(list) do result[#result+1]=display(value) end
      return table.concat(result,', ')
     end
     local function settings(values)
      values=table.clone(values or {});local empty=#values==0
      if empty then values={cfg.EmptyText or placeholder}end
      visible={};labels={};for _,value in ipairs(values) do visible[value]=true;labels[value]=display(value) end
      return {title=cfg.name,flag=item.Flag,options=values,maximum_options=cfg.MaxOptions or 8,multi_dropdown=cfg.Multi==true,touch_safe=cfg.TouchSafe==true,format_label=cfg.FormatLabel,callback=function(value)
       if empty then
        if cfg.Multi then
         local _,list=selected(item.Value);vendor._config._flags[item.Flag]=list
         if item.Label then item.Label.Text=#list>0 and caption(list)or emptyLabel end
        else
         vendor._config._flags[item.Flag]=item.Value
         if item.Label then item.Label.Text=item.Value and display(item.Value)or emptyLabel end
        end
        return
       end
       if cfg.Multi then
        local map=selected(vendor._config._flags[item.Flag]);map[placeholder]=nil
        if cfg.PreserveSelection then
         if item._requestedSelection then map=table.clone(item._requestedSelection)
         else for name,enabled in pairs(item.Value or {}) do if enabled and not visible[name] then map[name]=true end end end
         local _,list=selected(map);vendor._config._flags[item.Flag]=list
         if item.Label then item.Label.Text=#list>0 and caption(list) or emptyLabel end
        end
        emit(item,map)
       else emit(item,value~=placeholder and value or nil) end
      end}
     end
     local opts=settings(cfg.options)
     local function construct(self,replacing)
      local start=#owner.instances
      if replacing then
       opts.Order=true;opts.OrderValue=self.Frame.LayoutOrder
       self.Native=self.Native:New(opts)
      else self.Native=native:create_dropdown(opts) end
      self.Frame=find(start,'Dropdown','TextButton');self.Button=self.Frame;self.OptionsFrame=self.Frame:FindFirstChild('Box',true).Options
      self.Label=self.Frame:FindFirstChild('CurrentOption',true)
      local unfold=self.Native.unfold_settings
      self.Native.unfold_settings=function(own,...)
       local result=unfold(own,...);panel:RefreshLayout();return result
      end
      if cfg.Scrollbar then
       local rows=0;local rowHeight=cfg.RowHeight or 16
       for _,button in ipairs(self.OptionsFrame:GetChildren()) do if button:IsA('TextButton') then
        rows+=1;button.Size=runtime.UDim2.new(button.Size.X.Scale,button.Size.X.Offset,0,rowHeight);button.LayoutOrder=rows
       end end
       self.Native._size=3+math.min(rows,cfg.MaxOptions or 8)*rowHeight
       self.OptionsFrame.Size=runtime.UDim2.fromOffset(207,self.Native._size)
       self.OptionsFrame.Active=true;self.OptionsFrame.ScrollingEnabled=true;self.OptionsFrame.ClipsDescendants=true
       self.OptionsFrame.ScrollingDirection=runtime.Enum.ScrollingDirection.Y
       self.OptionsFrame.AutomaticCanvasSize=runtime.Enum.AutomaticSize.Y
       self.OptionsFrame.CanvasSize=runtime.UDim2.fromOffset(0,rows*rowHeight+3)
       self.OptionsFrame.ScrollBarThickness=3;self.OptionsFrame.ScrollBarImageTransparency=.25
       self.OptionsFrame.ScrollBarImageColor3=runtime.Color3.fromRGB(184,190,198)
      end
     end
     construct(item,false)
     function item:Set(value)
      if cfg.Multi then
       local map,list=selected(value);self.Value=map;vendor._config._flags[self.Flag]=list
       if cfg.PreserveSelection then self._requestedSelection=map end
      self.Label.Text=#list>0 and caption(list) or emptyLabel
       self.Native:update(list[1] or placeholder)
       self._requestedSelection=nil
      else self.Value=value;self.Native:update(value~=nil and value or placeholder) end
     end
     function item:SetOptions(values)
      if cfg.StableOptions then
       local normalized=values or {};if #normalized==0 then normalized={cfg.EmptyText or placeholder}end
       local same=#opts.options==#normalized
       if same then for index,value in ipairs(normalized) do if opts.options[index]~=value or labels[value]~=display(value) then same=false;break end end end
       if same then return end
      end
      local opened=cfg.StableOptions and self.Native._state
      local scroll=cfg.StableOptions and self.OptionsFrame.CanvasPosition
      local value=self.Value;local suppress=self._suppress;self._suppress=true;opts=settings(values)
      if self.Native._state then self.Native:unfold_settings() end
      construct(self,true);self:Set(value)
      if opened then
       self.Native:unfold_settings()
       if scroll then self.OptionsFrame.CanvasPosition=runtime.Vector2.new(scroll.X,math.clamp(scroll.Y,0,math.max(0,self.OptionsFrame.CanvasSize.Y.Offset-self.Native._size))) end
      end
      self._suppress=suppress;panel:RefreshLayout()
     end
     item:Set(cfg.value);panel:RefreshLayout();item._suppress=false;return item
    end
    local function feature(kind,cfg,action)
     local item=control(kind,cfg)
     item.Frame=native:create_feature({title=cfg.name,flag=item.Flag,disablecheck=true,button_callback=function() if action then action(item) end end})
     item.Button=item.Frame:FindFirstChildWhichIsA('TextButton')
     local right=item.Frame:GetChildren()
     for _,child in ipairs(right) do if child.ClassName=='Frame' and child:FindFirstChildWhichIsA('TextLabel') then
      item.KeyLabel=child:FindFirstChildWhichIsA('TextLabel');item.KeyButton=item.KeyLabel:FindFirstChildWhichIsA('TextButton')
     end end
     if item.KeyLabel then bindStyle(item.KeyLabel,item.KeyLabel) end
     if panel.Tab.Name=='UI Settings' or panel.CleanActions then
      item.Button.BackgroundColor3=runtime.Color3.fromRGB(32,35,40)
      item.Button.TextColor3=runtime.Color3.fromRGB(235,238,242)
      item.Button.TextTransparency=0;item.Button.BorderSizePixel=0;item.Button.BackgroundTransparency=.1
      local corner=runtime.Instance.new('UICorner');owner.instances[#owner.instances+1]=corner
      corner.CornerRadius=runtime.UDim.new(0,4);corner.Parent=item.Button
      local outline=runtime.Instance.new('UIStroke');owner.instances[#owner.instances+1]=outline
      outline.Color=runtime.Color3.fromRGB(184,190,198);outline.Transparency=.65;outline.Thickness=1
      outline.ApplyStrokeMode=runtime.Enum.ApplyStrokeMode.Border;outline.Parent=item.Button
      if item.KeyLabel then
       item.KeyLabel.BackgroundColor3=runtime.Color3.fromRGB(32,35,40)
       local stroke=item.KeyLabel:FindFirstChildOfClass('UIStroke')
       if stroke then stroke.Color=runtime.Color3.fromRGB(184,190,198);stroke.Transparency=.55 end
      end
      local height=panel.CleanActions and 30 or 22
      local extra=height-item.Frame.Size.Y.Offset
      item.Frame.Size=runtime.UDim2.fromOffset(207,height);native._size+=extra
      item.Button.Size=runtime.UDim2.new(1,-28,1,0)
      local right=item.KeyLabel and item.KeyLabel.Parent
      if right then
       right.Size=runtime.UDim2.new(0,28,1,0)
       local list=right:FindFirstChildOfClass('UIListLayout')
       if list then list.VerticalAlignment=runtime.Enum.VerticalAlignment.Center end
      end
     end
     return item
    end
    function panel:CreateButton(cfg)
     local item=feature('Button',cfg,function() if type(cfg.callback)=='function' then runtime.task.spawn(cfg.callback) end end)
     -- Action buttons keep the native appearance; keyboard bindings belong to toggles.
     if item.KeyLabel then item.KeyLabel.Parent.Visible=false end
     if panel.Tab.Name=='UI Settings' or panel.CleanActions then item.Button.Size=runtime.UDim2.fromScale(1,1) end
     function item:SetText(text) self.Button.Text=tostring(text or '') end
     if panel.CleanActions then item:SetText(cfg.text or cfg.name);item.Button.TextXAlignment=runtime.Enum.TextXAlignment.Center end
     if item.KeyButton then for _,entry in ipairs(owner.callbacks[item.KeyButton.MouseButton1Click] or {}) do entry.connection:Disconnect() end end
     local press=vendor.NativeConnections['keybind_press_'..item.Flag]
     if press then press:Disconnect();vendor.NativeConnections['keybind_press_'..item.Flag]=nil end
     panel:RefreshLayout();item._suppress=false;return item
    end
    function panel:CreateKeybind(cfg)
     local item=feature('Keybind',cfg,function(item)
      if cfg.menuKey then item:BeginCapture() elseif type(cfg.callback)=='function' then runtime.task.spawn(cfg.callback,true) end
     end)
     function item:Set(value)
      value=keyName(value);if cfg.menuKey and value=='None' then value=window.MenuKey end
      local stored=value=='None' and 'Unknown' or value
      vendor._config._flags[self.Flag].BIND=stored;self.KeyLabel.Text=stored=='Unknown' and '...' or stored
      if panel.Tab.Name=='UI Settings' then
       local width=math.clamp(#self.KeyLabel.Text*6+8,22,88)
       self.KeyLabel.Size=runtime.UDim2.fromOffset(width,18)
       self.KeyLabel.Parent.Size=runtime.UDim2.new(0,width+8,1,0)
       self.Button.Size=runtime.UDim2.new(1,-width-8,1,0)
      end
      self.Value=value;if cfg.menuKey then window:SetMenuKey(value) end
      if not self._suppress and type(cfg.onChange)=='function' then cfg.onChange(value) end
     end
     function item:BeginCapture()
      if window._capturing then window._capturing:CancelCapture() end
      window._capturing=self
      local capture=owner.keyCaptures and owner.keyCaptures[self.Flag]
      if capture then capture() end
     end
     function item:CancelCapture()
      local connection=vendor.NativeConnections['keybind_input_'..self.Flag]
      if connection then connection:Disconnect();vendor.NativeConnections['keybind_input_'..self.Flag]=nil end
      if window._capturing==self then window._capturing=nil end
      self.KeyLabel.Text=self.Value=='None' and '...' or self.Value
     end
     item:Set(cfg.value);item._suppress=false;window._keyControls[#window._keyControls+1]=item
     window:_connect(item.KeyButton.MouseButton1Click,function() window._capturing=item end)
     if cfg.menuKey then
      window.MenuKeyControl=item
      local press=vendor.NativeConnections['keybind_press_'..item.Flag]
      if press then press:Disconnect();vendor.NativeConnections['keybind_press_'..item.Flag]=nil end
     end
     return item
    end
    function panel:CreateText(cfg)
     local item=control('Text',cfg);local start=#owner.instances
     local compact=cfg.compact==true or panel.Tab.Name=='UI Settings' or panel.GroupName=='Lag Switch'
     local initial=compact and 20 or 50
     item.Native=native:create_text({text=tostring(cfg.name or ''),CustomYSize=initial,customScale=initial})
     item.Frame=find(start,'Text','Frame');item.Label=item.Frame:FindFirstChildWhichIsA('TextLabel')
     item.Height=initial
     local function fit()
      if not compact then return end
      local lines=0
      for line in (tostring(item.Value or '')..'\n'):gmatch('(.-)\n') do lines+=math.max(1,math.ceil(#line/34)) end
      local bounds=item.Label.TextBounds
      local height=math.max(20,lines*14+6,bounds and bounds.Y+6 or 0)
      native._size+=height-item.Height;item.Height=height
      item.Frame.AutomaticSize=runtime.Enum.AutomaticSize.None;item.Frame.BackgroundTransparency=1
      item.Frame.Size=runtime.UDim2.fromOffset(207,height)
      item.Label.AutomaticSize=runtime.Enum.AutomaticSize.None
      item.Label.Position=runtime.UDim2.fromOffset(5,3);item.Label.Size=runtime.UDim2.new(1,-10,0,height-6)
      panel:RefreshLayout()
     end
     function item:Set(value) self.Value=tostring(value or '');self.Native:Set({text=self.Value});fit() end
     if compact then window:_connect(item.Label:GetPropertyChangedSignal('TextBounds'),fit) end
     item:Set(cfg.name);panel:RefreshLayout();item._suppress=false;return item
    end
    function panel:CreateColorPicker(cfg)
     local item=control('ColorPicker',cfg);local channels={};local hex;local painting=false
     local function update(color)
      if runtime.typeof(color)~='Color3' then return end
      item.Value=color;painting=true
      for index,channel in ipairs(channels) do channel:Set(math.round(({color.R,color.G,color.B})[index]*255)) end
      if hex then hex:Set(string.format('#%02X%02X%02X',math.round(color.R*255),math.round(color.G*255),math.round(color.B*255))) end
      painting=false;emit(item,color)
     end
     for index,name in {'R','G','B'} do channels[index]=self:CreateSlider({name=cfg.name..' '..name,range={0,255},increment=1,value=255,callback=function(value)
      if painting or item._suppress then return end
      local color=item.Value;local values={color.R,color.G,color.B};values[index]=value/255;update(runtime.Color3.new(values[1],values[2],values[3]))
     end}) end
     hex=self:CreateInput({name=cfg.name..' HEX',value='',callback=function(value)
      if painting then return end
      local text=tostring(value):gsub('^#','');if #text==6 and text:match('^%x+$') then update(runtime.Color3.fromRGB(tonumber(text:sub(1,2),16),tonumber(text:sub(3,4),16),tonumber(text:sub(5,6),16))) end
     end})
     item.Channels=channels;item.Hex=hex.Input;item.Frame=hex.Frame
     function item:Set(value) update(value) end
     item:Set(cfg.color);panel:RefreshLayout();item._suppress=false;return item
    end
    return panel
   end
   function tab:CreatePanel(cfg)
    local group={Name=cfg.name,Side=cfg.side=='Right' and 'Right' or 'Left',Tab=self,Cards={},CardsById={},Controls={}}
    self.Groups[#self.Groups+1]=group
    for _,method in ipairs({'CreateToggle','CreateSlider','CreateInput','CreateDropdown','CreateButton','CreateKeybind','CreateText','CreateColorPicker'}) do
     group[method]=function(self,options)
      local route=layoutRules.owner(self,method,options)
      local card=self.CardsById[route.id]
      if not card then
       card=self.Tab:_CreateCard({name=route.name,side=self.Side,group=self})
       card.FeatureId=not route.utility and route.id or nil;card.Utility=route.utility==true;card.EditableWhenOff=route.editableWhenOff==true
       card.CompactHeader=route.compactHeader==true;card.CleanActions=route.cleanActions==true
       card.BindingKey=self.Tab.Name..'/'..self.Name..'/'..route.name
       self.CardsById[route.id]=card;self.Cards[#self.Cards+1]=card
       if card.Utility then
        card.Header.Toggle.Visible=false;card.Header.Keybind.Visible=false;card:CompactUtilityHeader()
        local click=vendor.NativeConnections[card.Flag..'_header_click'];if click then click:Disconnect() end
        local connection=vendor.NativeConnections[card.Flag..'_input_began']
        if connection then connection:Disconnect();vendor.NativeConnections[card.Flag..'_input_began']=nil end
        card.Native:change_state(true)
       end
      end
      local item
      local binding=method=='CreateKeybind' and layoutRules.Keybinds[options.id]
      if binding then
       assert(card.Primary,'Feature toggle must precede its keyboard binding: '..tostring(options.id))
       local toggle=card.Primary
       item={Kind='Keybind',Id=options.id,Name=options.name,Config=options,Panel=card,Card=card,Group=self,
        Frame=card.Frame,Button=toggle.KeyButton,KeyButton=toggle.KeyButton,KeyLabel=toggle.KeyLabel,ToggleId=binding.id,_suppress=true}
       toggle.BindingControl=item
       function item:Set(value) toggle:SetBinding(value,self._suppress) end
       function item:BeginCapture() toggle:BeginCapture() end
       function item:CancelCapture() toggle:CancelCapture() end
       item:Set(options.value);item._suppress=false
       if binding.action then
        item.Action=card:CreateButton({name=binding.action,callback=options.callback})
        item.Action.Card=card;item.Action.Group=self
       end
      else
       if method=='CreateToggle' then
        options=table.clone(options);options.derived=card.FeatureId~=(options.id or options.name)
       end
       item=card[method](card,options)
      end
      item.Card=card;item.Group=self
      self.Controls[#self.Controls+1]=item;window.LogicalControls[#window.LogicalControls+1]=item
      if item.IsHeader and not self.FirstToggleCard then self.FirstToggleCard=card end
      card:RefreshLayout();return item
     end
    end
    return group
   end
   return tab
  end
  -- Keep the native switch/checkbox controls and give every binding one guarded on/off handler.
  function window:_bindToggle(item)
   local panel=item.Panel
   item.BindingFlag=item.IsHeader and panel.Flag or item.Flag
   item.BindingKey=panel.Tab.Name..'/'..panel.GroupName..'/'..item.Name
   item.KeyFrame=item.IsHeader and panel.Header.Keybind or item.Frame.KeybindBox
   item.KeyLabel=item.IsHeader and item.KeyFrame.TextLabel or item.KeyFrame.KeybindLabel
   item.BindingValue='None'
   self._toggleBindings[#self._toggleBindings+1]=item
   for _,suffix in ipairs({'_input_began','_keybind','_keypress'}) do
    local connection=vendor.NativeConnections[item.BindingFlag..suffix]
    if connection then connection:Disconnect();vendor.NativeConnections[item.BindingFlag..suffix]=nil end
   end
   function item:SetBinding(value,silent)
    value=keyName(value);local changed=value~=self.BindingValue
    self.BindingValue=value;vendor._config._keybinds[self.BindingFlag]=value~='None' and 'Enum.KeyCode.'..value or nil
    self.KeyLabel.Text=value=='None' and (self.IsHeader and 'None' or '...') or value
    if self.IsHeader then panel.Native:scale_keybind(value=='None') end
    local alias=self.BindingControl
    if alias then
     alias.Value=value
     if not alias._suppress and type(alias.Config.onChange)=='function' then alias.Config.onChange(value) end
    end
    if changed and not silent and owner.onSave then owner.onSave() end
   end
   function item:CancelCapture()
    if window._capturing~=self then return end
    if window._captureConnection then window._captureConnection:Disconnect();window._captureConnection=nil end
    window._capturing=nil
    self.KeyLabel.Text=self.BindingValue=='None' and (self.IsHeader and 'None' or '...') or self.BindingValue
   end
   function item:BeginCapture()
    if window._capturing then window._capturing:CancelCapture() end
    local ok,focused=pcall(function() return input:GetFocusedTextBox() end)
    if ok and focused then focused:ReleaseFocus() end
    window._capturing=self;self.KeyLabel.Text='...'
    window._captureConnection=window:_connect(input.InputBegan,function(event,processed)
     if processed or event.UserInputType~=runtime.Enum.UserInputType.Keyboard or event.KeyCode==runtime.Enum.KeyCode.Unknown then return end
     if event.KeyCode~=runtime.Enum.KeyCode.Escape then self:SetBinding(event.KeyCode==runtime.Enum.KeyCode.Backspace and 'None' or event.KeyCode) end
     self:CancelCapture()
    end)
   end
   local button=runtime.Instance.new('TextButton');owner.instances[#owner.instances+1]=button
   button.Name='CaptureToggleKey';button.Size=runtime.UDim2.fromScale(1,1);button.BackgroundTransparency=1
   button.Text='';button.AutoButtonColor=false;button.Parent=item.KeyFrame;item.KeyButton=button
   window:_connect(button.MouseButton1Click,function() item:BeginCapture() end)
   window:_connect(item.Button.InputBegan,function(event)
    if event.UserInputType==runtime.Enum.UserInputType.MouseButton3 then item:BeginCapture() end
   end)
   -- The original header/checkbox already owns its left click. A real button over the
   -- indicator handles mouse/touch activation without adding a second header handler.
   local switch=runtime.Instance.new('TextButton');owner.instances[#owner.instances+1]=switch
   switch.Name='ToggleButton';switch.Size=runtime.UDim2.fromScale(1,1);switch.BackgroundTransparency=1
   switch.Text='';switch.AutoButtonColor=false;switch.Parent=item.IsHeader and panel.Header.Toggle or item.Frame.Box
   item.SwitchButton=switch
   window:_connect(switch.Activated,function()
    if window._capturing then window._capturing:CancelCapture() end
    item:Set(not item.Value)
   end)
   window:_connect(input.InputBegan,function(event,processed)
    if processed or event.UserInputType~=runtime.Enum.UserInputType.Keyboard or not adapted.MenuInputAllowed() then return end
    if event.KeyCode.Name==window.MenuKey then return end
    if item.BindingValue~='None' and event.KeyCode.Name==item.BindingValue then item:Set(not item.Value) end
   end)
   item:SetBinding('None',true)
  end
  owner.onSave=function()
   for _,item in ipairs(window._keyControls) do
    local state=vendor._config._flags[item.Flag]
    local value=state and keyName(state.BIND) or 'None'
    if value~=item.Value then item:Set(value) end
    if window._capturing==item then item:CancelCapture() end
   end
   if window.BindingOption and not window._applyingBindings then
    local values={}
    for _,item in ipairs(window._toggleBindings) do
     if item.BindingValue~='None' then values[item.BindingKey]='Enum.KeyCode.'..item.BindingValue end
    end
    local option=window.BindingOption;local changed=false
    for key,value in pairs(values) do if option.Value[key]~=value then changed=true end end
    for key,value in pairs(option.Value) do if values[key]~=value then changed=true end end
    if changed then option.Value=values;for _,callback in ipairs(option._listeners) do runtime.task.spawn(callback,values) end end
   end
  end
  function window:GetFeatureBindings()
   local result={}
   for _,item in ipairs(self._toggleBindings) do result[#result+1]={name=item.Name,key=item.BindingValue,enabled=item.Value==true} end
   return result
  end
  function window:ClearFeatureBindings()
   if self._capturing then self._capturing:CancelCapture() end
   self._applyingBindings=true
   for _,item in ipairs(self._toggleBindings) do item:SetBinding('None',true) end
   self._applyingBindings=false;owner.onSave()
  end
  function window:BindContext(context,ui)
   local option={Id='WindsCardKeybinds',Value={},restoreOrder=100,_listeners={}}
   function option:OnChanged(callback) self._listeners[#self._listeners+1]=callback;return self end
   function option:GetValue() return self.Value end
   function option:SetValue(value,silent)
    if type(value)~='table' then value={} end
    self.Value={};window._applyingBindings=true
    for _,item in ipairs(window._toggleBindings) do
     local panel=item.Panel;local saved=value[item.BindingKey]
     if not saved and item.IsHeader and panel.Group.FirstToggleCard==panel then
      saved=value[panel.Tab.Name..'/'..panel.GroupName] or value[panel.Tab.Name..'/'..panel.Name]
     end
     if saved==nil and item.BindingControl then saved=item.BindingControl.Value end
     item:SetBinding(saved,true)
     if item.BindingValue~='None' then self.Value[item.BindingKey]='Enum.KeyCode.'..item.BindingValue end
    end
    window._applyingBindings=false
    if not silent then for _,callback in ipairs(self._listeners) do runtime.task.spawn(callback,self.Value) end end
   end
   self.BindingOption=option;(ui or context.ui).options.WindsCardKeybinds=option
  end
  function window:Finalize()
   for _,tab in ipairs(self.TabList) do for _,panel in ipairs(tab.Panels) do panel:RefreshLayout() end end
  end
  local search=window.Root.Handler.SearchContainer:FindFirstChildWhichIsA('TextBox')
  window:_connect(search:GetPropertyChangedSignal('Text'),function()
   local query=string.lower(tostring(search.Text or ''))
   if query=='' then
    if window._searchOrigin then window:SelectTab(window._searchOrigin);window._searchOrigin=nil end
    return
   end
   if not window._searchOrigin then window._searchOrigin=window.SelectedTab end
   local first,current
   for _,tab in ipairs(window.TabList) do for _,panel in ipairs(tab.Panels) do
    if string.find(panel.SearchEntry.title,query,1,true) then
     first=first or tab;if tab==window.SelectedTab then current=tab end
    end
   end end
   if not current and first then window:SelectTab(first) end
  end)
  view:load()
  window:_applyVisibility(true)
  window:_connect(window.Root.UIScale:GetPropertyChangedSignal('Scale'),function()
   if not paintingScale and window.ScaleMultiplier~=1 then window:SetScaleMultiplier(window.ScaleMultiplier) end
  end)
  return window
 end
 return library
end
