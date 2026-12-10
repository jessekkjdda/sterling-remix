-- Remove only the native Shift's lateral camera offset during an owned auto jump.
-- Camera CFrame, pitch, yaw, zoom and the normal mouse lock remain native.
return function(runtime)
    return function(context)
        local api={};local active
        local function near(a,b)
            return runtime.typeof(a)=='Vector3' and runtime.typeof(b)=='Vector3' and (a-b).Magnitude<1e-5
        end
        local function refresh(cameras)
            if type(cameras.OnMouseLockToggled)=='function' then pcall(cameras.OnMouseLockToggled,cameras) end
        end
        function api.close()
            local layer=active;active=nil
            if not layer then return end
            layer.dead=true
            if layer.mouse.GetMouseLockOffset==layer.wrapper then layer.mouse.GetMouseLockOffset=layer.original end
            if layer.humanoid.Parent and near(layer.humanoid.CameraOffset,layer.written) then
                layer.humanoid.CameraOffset=layer.previous
            end
            refresh(layer.cameras)
        end
        function api.apply()
            local layer=active
            if not layer or context.LP.Character~=layer.character or not layer.humanoid.Parent then return end
            layer.humanoid.CameraOffset=layer.centered;layer.written=layer.centered
            refresh(layer.cameras)
        end
        function api.begin(jump,cameras)
            api.close()
            local mouse=cameras.activeMouseLockController
            local humanoid=jump.Client.Humanoid
            local previous=humanoid.CameraOffset
            if not mouse or type(mouse.GetMouseLockOffset)~='function' or runtime.typeof(previous)~='Vector3' then return false end
            local original=mouse.GetMouseLockOffset
            local layer={mouse=mouse,cameras=cameras,original=original,humanoid=humanoid,
                character=jump.Client.Character,previous=previous,centered=runtime.Vector3.new(0,previous.Y,previous.Z)}
            layer.wrapper=function(self,...)
                local value=original(self,...)
                if not layer.dead and self==mouse and context.LP.Character==layer.character
                    and runtime.typeof(value)=='Vector3' then return runtime.Vector3.new(0,value.Y,value.Z) end
                return value
            end
            mouse.GetMouseLockOffset=layer.wrapper;active=layer;api.apply()
            return true
        end
        return api
    end
end
