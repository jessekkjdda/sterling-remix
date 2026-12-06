-- GUI value types and declared signals for offline comparisons only.
return function(f)
    local runtime=f.runtime
    local enumTypes={}
    runtime.Enum=setmetatable({},{__index=function(_,kind)
        if not enumTypes[kind] then enumTypes[kind]=setmetatable({},{__index=function(self,name)
            local item={__kind='EnumItem',EnumType=kind,Name=name};rawset(self,name,item);return item
        end}) end
        return enumTypes[kind]
    end})
    local vectorMeta={}
    local function vector(x,y,z) return setmetatable({X=x,Y=y,Z=z,__kind=z and 'Vector3' or 'Vector2'},vectorMeta) end
    vectorMeta.__add=function(a,b) return vector(a.X+b.X,a.Y+b.Y,a.Z and a.Z+b.Z) end
    vectorMeta.__sub=function(a,b) return vector(a.X-b.X,a.Y-b.Y,a.Z and a.Z-b.Z) end
    vectorMeta.__mul=function(a,b) if type(a)=='number' then a,b=b,a end;return vector(a.X*b,a.Y*b,a.Z and a.Z*b) end
    vectorMeta.__index=function(a,key)
        if key=='Magnitude' then return math.sqrt(a.X*a.X+a.Y*a.Y+(a.Z or 0)^2) end
        return nil
    end
    runtime.Vector2={new=function(x,y) return vector(x,y) end}
    runtime.Vector3={new=vector}
    runtime.UDim={new=function(scale,offset) return {Scale=scale,Offset=offset,__kind='UDim'} end}
    local function udim2(xs,xo,ys,yo) return {X=runtime.UDim.new(xs,xo),Y=runtime.UDim.new(ys,yo),__kind='UDim2'} end
    runtime.UDim2={new=udim2,fromOffset=function(x,y) return udim2(0,x,0,y) end,fromScale=function(x,y) return udim2(x,0,y,0) end}
    f.created={}
    runtime.Instance={new=function(class,parent)
        f.record('Instance.new',class,parent)
        local item=f.instance(class,class,parent);f.created[#f.created+1]=item
        for _,name in {'Activated','InputBegan','InputChanged','InputEnded','MouseButton1Click','MouseEnter','MouseLeave','Changed'} do item[name]=f.signal(class..'.'..name) end
        item.AbsolutePosition=vector(0,0);item.AbsoluteSize=vector(50,50);item.Position=udim2(0,0,0,0)
        return item
    end}
    local input=runtime.game:GetService('UserInputService')
    input.InputBegan=f.signal('UserInputService.InputBegan');input.InputChanged=f.signal('UserInputService.InputChanged');input.InputEnded=f.signal('UserInputService.InputEnded')
    input.TouchEnabled=false
    local tween=runtime.game:GetService('TweenService')
    function tween:Create(item,info,properties)
        f.record('TweenService.Create',item,info,properties)
        return {Play=function() f.record('Tween.Play');for key,value in properties do item[key]=value end end,Cancel=function() f.record('Tween.Cancel') end}
    end
    runtime.TweenInfo={new=function(...) return {__kind='TweenInfo',...} end}
    return f
end
