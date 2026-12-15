return function(platform)
    local f=require('./test_fixture')();require('./test_gui_fixture')(f);require('./test_physics_fixture')(f)
    require('./test_winds_original_fixture')(f,platform=='WindowsTouch' and 'Windows' or platform)
    if platform=='WindowsTouch'then f.services.UserInputService.TouchEnabled=true end
    require('./test_async_fixture')(f);require('./test_gui_signal_identity_fixture')(f)
    local input=f.services.UserInputService
    input.WindowFocusReleased=f.signal('WindowFocusReleased')
    f.held={}
    function input:IsMouseButtonPressed(kind)return f.held[kind.Name]==true end
    function f.pointer(kind,x,y)
        return {UserInputType=f.runtime.Enum.UserInputType[kind],UserInputState=f.runtime.Enum.UserInputState.Begin,
            Position=f.runtime.Vector3.new(x or 0,y or 0,0),Changed=f.signal(kind..'.Changed')}
    end
    function f.move(pointer,x,y)
        local e=pointer
        if pointer.UserInputType==f.runtime.Enum.UserInputType.MouseButton1 then e=f.pointer('MouseMovement',x,y)
        else pointer.Position=f.runtime.Vector3.new(x,y,0)end
        f.mouse.X=x;f.mouse.Y=y;f.mouse.Move:Fire();input.InputChanged:Fire(e)
    end
    function f.release(pointer,state)
        f.held[pointer.UserInputType.Name]=false
        pointer.UserInputState=f.runtime.Enum.UserInputState[state or 'End'];pointer.Changed:Fire('UserInputState')
        input.InputEnded:Fire(pointer)
    end
    function f.active(signal)
        local n=0;for _,entry in signal.callbacks do if entry[2].Connected then n+=1 end end;return n
    end
    return f,input
end
