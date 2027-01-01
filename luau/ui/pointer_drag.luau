-- One owned pointer gesture per window. This never sets mouse lock or camera state.
return function(runtime,visible)
    local input=runtime.game:GetService('UserInputService')
    local api={active=nil}
    local dead,shown=false,true
    local focus
    local function shownControl(control)
        if dead or not shown or visible and not visible()then return false end
        if not control then return true end
        if not control.Parent then return false end
        local node=control
        while node do
            if node:IsA('GuiObject') and node.Visible==false or node:IsA('ScreenGui') and node.Enabled==false then return false end
            node=node.Parent
        end
        return true
    end
    function api:Cancel(reason)
        local gesture=self.active;if not gesture then return end
        self.active=nil
        for _,connection in gesture.connections do connection:Disconnect()end
        table.clear(gesture.connections)
        if gesture.finish then
            local ok,message=pcall(gesture.finish,reason or 'cancel')
            if not ok then runtime.warn('[Sterling UI] end drag: '..tostring(message))end
        end
    end
    function api:SetVisible(value)
        shown=value==true
        if not shown then self:Cancel('hidden')end
    end
    function api:Begin(control,event,move,finish)
        local kind=event and event.UserInputType or runtime.Enum.UserInputType.MouseButton1
        if kind~=runtime.Enum.UserInputType.MouseButton1 and kind~=runtime.Enum.UserInputType.Touch then return false end
        if event and (event.UserInputState==runtime.Enum.UserInputState.End or event.UserInputState==runtime.Enum.UserInputState.Cancel)then return false end
        local current=self.active
        if current and current.kind==runtime.Enum.UserInputType.Touch and kind==current.kind and current.input~=event then return false end
        self:Cancel('replaced')
        if not shownControl(control)then return false end
        local gesture={control=control,input=event,kind=kind,move=move,finish=finish,connections={}}
        self.active=gesture
        local function cancel(reason)if self.active==gesture then self:Cancel(reason)end end
        local function update(value)
            if self.active~=gesture then return end
            if not shownControl(control)then cancel('hidden');return end
            if kind==runtime.Enum.UserInputType.MouseButton1 and type(input.IsMouseButtonPressed)=='function'then
                local ok,held=pcall(input.IsMouseButtonPressed,input,kind)
                if ok and not held then cancel('lost_release');return end
            end
            local ok,message=pcall(move,value)
            if not ok then cancel('error');runtime.warn('[Sterling UI] drag: '..tostring(message))end
        end
        local function keep(signal,callback)
            if signal and type(signal.Connect)=='function'then gesture.connections[#gesture.connections+1]=signal:Connect(callback)end
        end
        keep(input.InputChanged,function(changed)
            if kind==runtime.Enum.UserInputType.Touch then
                if changed==event then update(changed)end
            elseif changed.UserInputType==runtime.Enum.UserInputType.MouseMovement then update(changed)end
        end)
        keep(input.InputEnded,function(ended)
            if kind==runtime.Enum.UserInputType.Touch and ended==event
                or kind==runtime.Enum.UserInputType.MouseButton1 and ended.UserInputType==kind then cancel('released')end
        end)
        if event then
            keep(event.Changed,function()
                if event.UserInputState==runtime.Enum.UserInputState.Cancel then cancel('cancel')
                elseif event.UserInputState==runtime.Enum.UserInputState.End then cancel('released')end
            end)
        end
        return true
    end
    function api:Destroy()
        if dead then return end
        dead=true;self:Cancel('unload')
        if focus then focus:Disconnect();focus=nil end
    end
    if input.WindowFocusReleased and type(input.WindowFocusReleased.Connect)=='function'then
        focus=input.WindowFocusReleased:Connect(function()api:Cancel('focus')end)
    end
    return api
end
