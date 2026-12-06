-- Declared input/focus semantics for exercising the real new GUI code offline.
return function(f)
    if not f.runtime.UDim2 then require('./test_gui_fixture')(f) end
    local create=f.runtime.Instance.new
    local input=f.runtime.game:GetService('UserInputService')
    function input:GetFocusedTextBox() return f.focused end
    f.runtime.Instance.new=function(class,parent)
        local instance=create(class,parent)
        if class=='TextBox' then
            instance.FocusLost=f.signal('TextBox.FocusLost');instance.Focused=f.signal('TextBox.Focused')
            function instance:CaptureFocus() f.focused=self;self.Focused:Fire() end
            function instance:ReleaseFocus() if f.focused==self then f.focused=nil;self.FocusLost:Fire(false) end end
        end
        return instance
    end
    function f.key(name,processed)
        input.InputBegan:Fire({UserInputType=f.runtime.Enum.UserInputType.Keyboard,KeyCode=f.runtime.Enum.KeyCode[name]},processed==true)
    end
    return f
end
