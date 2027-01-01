-- Native game/executor boundary simulator; no private game source is included.
return function()
    local f,c=require('./receive_fixture')()
    local r=f.runtime;local v=r.Vector3.new
    f.special={Id='Kurai'};f.hookMap={};f.hookInstalls=0;f.dashes={};f.inputs={}
    f.nativeValues={Charge=.73,TiltDirection=v(-1,0,0),MovementDirection=v(0,0,1)}
    f.nativeFlags={IsBusy=false,IsJumping=false,IsStunned=false,IsServing=false}
    f.allow=true;f.cooldown=false;f.advanced=false
    local function module(parent,name,value)
        local child=f.instance(name,'ModuleScript',parent);child.moduleValue=value;return child
    end
    local content=f.instance('Content','Folder',c.S.ReplicatedStorage)
    local special=f.instance('Special','ModuleScript',content)
    local kurai=f.instance('Kurai','ModuleScript',special)
    local callback=f.instance('Callback','ModuleScript',kurai)
    local plugin=f.instance('ClientPlugin','ModuleScript',callback)
    local perform=f.instance('Perform','ModuleScript',plugin)
    f.build=function(input)
        local data={Input=input,User={Player=f.contextPlayer or c.LP,Character=f.contextCharacter or c.LP.Character,Special=f.special},
            Flags=f.nativeFlags,Values=f.nativeValues,External={SetBusy=function()end}}
        f.lastBuilt=data
        return data,'extra',nil,11
    end
    module(perform,'BuildContext',f.build)
    function f.invoke(...)
        return (f.hookMap[f.build] or f.build)(...)
    end
    f.globals.hookfunction=function(target,replacement)
        f.hookInstalls+=1
        local previous=f.hookMap[target] or target;f.hookMap[target]=replacement
        return previous
    end
    function f.nativeDash()
        local data=f.invoke({InputBegan=true})
        if not f.allow or f.cooldown or data.Flags.IsServing or data.Flags.IsStunned then return false end
        local tilt=data.Values.TiltDirection;local flat=v(tilt.X,0,tilt.Z)
        local direction=flat.Magnitude>=.01 and flat.Unit or f.localRoot.CFrame.LookVector
        f.dashes[#f.dashes+1]={localDirection=direction,animationDirection=direction,sentDirection=direction,
            charge=data.Values.Charge,flags=data.Flags,context=data}
        return true
    end
    local controller={}
    function controller:PerformAction(action,state,input,metadata)
        f.inputs[#f.inputs+1]={action=action,state=state,input=input,metadata=metadata}
        if not f.allow then return end
        if state==r.Enum.UserInputState.Begin then
            if f.advanced then f.charging=true else return f.nativeDash()end
        elseif state==r.Enum.UserInputState.End and f.charging then
            f.charging=false;return f.nativeDash()
        elseif state==r.Enum.UserInputState.Cancel then f.charging=false end
    end
    f.controllers.InputController=controller
    c.S.UserInputService.GetFocusedTextBox=function()return f.focused end
    function f.active(signal)
        local n=0;for _,entry in signal.callbacks do if entry[2].Connected then n+=1 end end;return n
    end
    return f,c
end
