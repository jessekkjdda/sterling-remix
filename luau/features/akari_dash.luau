-- Aim only Akari's per-activation native context. Never write movement or camera state.
local createFloatingAction=require('../ui/floating_action')
return function(runtime)
    return function(context)
        local player,workspace=context.LP,context.S.Workspace
        local enabled,aiming,dead=false,true,false
        local bridge,float
        local api={}
        local function finite(value)return type(value)=='number' and value==value and math.abs(value)<math.huge end
        local function vector(value)
            return runtime.typeof(value)=='Vector3' and finite(value.X) and finite(value.Y) and finite(value.Z)
        end
        local function moduleAt(parent,path)
            for _,name in ipairs(path)do parent=parent and parent:FindFirstChild(name)end
            if parent then return runtime.require(parent)end
        end
        local function localRoot(character)
            local root=character and character:FindFirstChild('HumanoidRootPart')
            if root and root:IsA('BasePart') and root:IsDescendantOf(character) and vector(root.Position)then return root end
        end
        local function aim(data)
            if not enabled or not aiming or dead or context.unloaded or type(data)~='table' then return data end
            local user,values=data.User,data.Values
            if type(user)~='table' or type(values)~='table' or user.Player~=player
                or user.Character~=player.Character or not user.Special or user.Special.Id~='Kurai'
                or type(data.Input)~='table' or data.Input.InputBegan~=true then return data end
            local root=localRoot(user.Character);if not root then return data end
            local direction,distance=nil,math.huge
            for _,ball in ipairs(workspace:GetChildren())do
                if ball:IsA('Model') and ball.Name:match('^CLIENT_BALL_%d+$')then
                    local part=ball.PrimaryPart
                    if part and part:IsA('BasePart') and part.Name~='HITBOX.BALL' and part:IsDescendantOf(ball) and vector(part.Position)then
                        local delta=part.Position-root.Position
                        local flat=runtime.Vector3.new(delta.X,0,delta.Z)
                        if flat.Magnitude>.01 and delta.Magnitude<distance then distance=delta.Magnitude;direction=flat.Unit end
                    end
                end
            end
            if not direction then return data end
            local adjusted=table.clone(data);adjusted.Values=table.clone(values)
            adjusted.Values.TiltDirection=direction
            return adjusted
        end
        local function install()
            if bridge then bridge.adjust=aim;return true end
            local hook=context.env.fn('hookfunction') or context.env.fn('replaceclosure')
            if type(hook)~='function' then return false,'this executor does not support native function hooks' end
            local ok,target=pcall(moduleAt,context.S.ReplicatedStorage,{'Content','Special','Kurai','Callback','ClientPlugin','Perform','BuildContext'})
            if not ok or type(target)~='function'then return false,'the native Akari dash context was not found' end
            local own={adjust=aim}
            local clone=context.env.fn('clonefunction') or context.env.fn('clonefunc')
            if clone then local worked,value=pcall(clone,target);if worked and type(value)=='function'then own.original=value end end
            local wrapped=function(...)
                local result=table.pack(own.original(...))
                if own.adjust then
                    local worked,value=pcall(own.adjust,result[1])
                    if worked then result[1]=value end
                end
                return table.unpack(result,1,result.n)
            end
            local worked,original=pcall(hook,target,wrapped)
            if not worked then return false,'the executor refused the native Akari hook' end
            if type(original)=='function'then own.original=original end
            if not own.original then
                local restore=context.env.fn('restorefunction')
                if restore then pcall(restore,target)end
                own.adjust=nil
                return false,'the executor did not return a callable original function'
            end
            bridge=own
            return true
        end
        local function showState()
            if float then float:SetText(aiming and 'AIM\nON' or 'AIM\nOFF');float:SetActive(aiming)end
        end
        function api.IsAiming()return enabled and aiming and not dead end
        function api.ToggleAim()
            if not enabled or dead or context.unloaded then return false end
            aiming=not aiming;showState()
            return aiming
        end
        function api.SetEnabled(value)
            if dead then return false end
            if value~=true then
                enabled=false;if bridge then bridge.adjust=nil end
                if float then float:SetVisible(false)end
                return true
            end
            local ok,message=install()
            if not ok then
                context.ui.notify('Akari Dash Aim: '..message,nil,'movement');return false
            end
            if not enabled then aiming=true end
            enabled=true
            if not float then
                float=createFloatingAction(runtime)(context,{name='AkariNativeDash',text='AIM\nON',onClick=api.ToggleAim})
            else float:SetVisible(true)end
            showState()
            return true
        end
        function api.Destroy()
            if dead then return end
            enabled=false;dead=true
            -- Dormant pass-through protects a later hook owner that retained this wrapper.
            if bridge then bridge.adjust=nil end
            if float then float:Destroy();float=nil end
        end
        context.maid:Give(api.Destroy)
        return api
    end
end
