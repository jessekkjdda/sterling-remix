-- Closed numeric value types for exercising original feature callbacks.
return function(f,ctx)
    local r=f.runtime;local v=r.Vector3.new
    local vm=getmetatable(v(0,0,0));local previous=vm.__index
    vm.__div=function(a,b) return v(a.X/b,a.Y/b,a.Z and a.Z/b) end
    vm.__unm=function(a) return v(-a.X,-a.Y,a.Z and -a.Z) end
    vm.__index=function(a,key)
        if key=='Unit' then return a/a.Magnitude end
        if key=='Dot' then return function(x,y) return x.X*y.X+x.Y*y.Y+(x.Z or 0)*(y.Z or 0) end end
        if key=='Cross' then return function(x,y) return v(x.Y*y.Z-x.Z*y.Y,x.Z*y.X-x.X*y.Z,x.X*y.Y-x.Y*y.X) end end
        if key=='Lerp' then return function(x,y,t) return x+(y-x)*t end end
        return previous(a,key)
    end
    r.Vector3.zero=v(0,0,0);r.Vector3.one=v(1,1,1);r.Vector3.xAxis=v(1,0,0);r.Vector3.yAxis=v(0,1,0);r.Vector3.zAxis=v(0,0,1)
    local cm={};local identity={1,0,0,0,1,0,0,0,1}
    local function cf(position,rotation) return setmetatable({__kind='CFrame',position=position,matrix=rotation or table.clone(identity)},cm) end
    local function transform(a,b)
        local m=a.matrix;return v(m[1]*b.X+m[2]*b.Y+m[3]*b.Z,m[4]*b.X+m[5]*b.Y+m[6]*b.Z,m[7]*b.X+m[8]*b.Y+m[9]*b.Z)
    end
    local function lookAt(from,to,up)
        local backward=(from-to).Unit;local right=(up or v(0,1,0)):Cross(backward).Unit;local upward=backward:Cross(right)
        return cf(from,{right.X,upward.X,backward.X,right.Y,upward.Y,backward.Y,right.Z,upward.Z,backward.Z})
    end
    cm.__mul=function(a,b)
        if b.__kind=='Vector3' then return a.position+transform(a,b) end
        local matrix={}
        for i=0,2 do for j=0,2 do matrix[i*3+j+1]=a.matrix[i*3+1]*b.matrix[j+1]+a.matrix[i*3+2]*b.matrix[j+4]+a.matrix[i*3+3]*b.matrix[j+7] end end
        return cf(a.position+transform(a,b.position),matrix)
    end
    cm.__add=function(a,b) return cf(a.position+b,table.clone(a.matrix)) end
    cm.__sub=function(a,b) return cf(a.position-b,table.clone(a.matrix)) end
    cm.__index=function(a,key)
        if key=='Position' or key=='p' then return a.position end
        if key=='X' or key=='Y' or key=='Z' then return a.position[key] end
        if key=='LookVector' then return v(-a.matrix[3],-a.matrix[6],-a.matrix[9]) end
        if key=='RightVector' then return v(a.matrix[1],a.matrix[4],a.matrix[7]) end
        if key=='UpVector' then return v(a.matrix[2],a.matrix[5],a.matrix[8]) end
        if key=='Rotation' then return cf(v(0,0,0),table.clone(a.matrix)) end
        if key=='VectorToWorldSpace' then return transform end
        if key=='PointToWorldSpace' then return function(self,p) return self.position+transform(self,p) end end
        if key=='Inverse' then return function(self)
            local m=self.matrix;local inverse=cf(v(0,0,0),{m[1],m[4],m[7],m[2],m[5],m[8],m[3],m[6],m[9]})
            inverse.position=-transform(inverse,self.position);return inverse
        end end
        if key=='VectorToObjectSpace' then return function(self,p) return transform(self:Inverse(),p) end end
        if key=='ToObjectSpace' then return function(self,other) return self:Inverse()*other end end
        if key=='ToWorldSpace' then return function(self,other) return self*other end end
        if key=='PointToObjectSpace' then return function(self,p) return self:Inverse()*p end end
        return nil
    end
    local function new(x,y,z,...)
        if type(x)=='table' then if y then return lookAt(x,y) end;return cf(x) end
        if select('#',...)==9 then return cf(v(x,y,z),{...}) end
        return cf(v(x or 0,y or 0,z or 0))
    end
    r.CFrame={new=new,lookAt=lookAt,fromMatrix=function(p,right,up,back) back=back or right:Cross(up);return cf(p,{right.X,up.X,back.X,right.Y,up.Y,back.Y,right.Z,up.Z,back.Z}) end}
    r.CFrame.Angles=function(x,y,z)
        local sx,cx,sy,cy,sz,cz=math.sin(x),math.cos(x),math.sin(y),math.cos(y),math.sin(z),math.cos(z)
        return cf(v(0,0,0),{cy*cz,-cy*sz,sy,cx*sz+sx*sy*cz,cx*cz-sx*sy*sz,-sx*cy,sx*sz-cx*sy*cz,sx*cz+cx*sy*sz,cx*cy})
    end
    r.CFrame.fromEulerAnglesXYZ=r.CFrame.Angles;r.CFrame.identity=new()
    for _,kind in {'NumberSequence','ColorSequence','NumberSequenceKeypoint','ColorSequenceKeypoint'} do
        r[kind]={new=function(...) return {__kind=kind,...} end}
    end
    local oldNew=r.Instance.new
    r.Instance.new=function(class,parent)
        local item=oldNew(class,parent)
        if item:IsA('BasePart') then item.Position=v(0,0,0);item.Size=v(1,1,1);item.CFrame=new() end
        if class=='BodyVelocity' then item.Velocity=v(0,0,0);item.MaxForce=v(0,0,0) end
        return item
    end
    f.makeCharacter=function(name,parent)
        local char=f.instance(name or 'Character','Model',parent or r.workspace)
        local root=f.instance('HumanoidRootPart','Part',char);root.Position=v(0,0,0);root.CFrame=new();root.AssemblyLinearVelocity=v(0,0,0)
        local hum=f.instance('Humanoid','Humanoid',char);hum.Health=100;hum.FloorMaterial=r.Enum.Material.Ground;hum.AutoRotate=true;hum.MoveDirection=v(0,0,0)
        hum.StateChanged=f.signal(char.Name..'.Humanoid.StateChanged');hum.Jumping=f.signal(char.Name..'.Humanoid.Jumping');hum.Died=f.signal(char.Name..'.Humanoid.Died')
        hum.state=r.Enum.HumanoidStateType.Running
        function hum:GetState() f.record('Humanoid.GetState');return self.state end
        function hum:ChangeState(state) f.record('Humanoid.ChangeState',state);self.state=state end
        return char,root,hum
    end
    if ctx then ctx.S.Workspace.CurrentCamera.CFrame=new();ctx.S.Workspace.CurrentCamera.ViewportSize=r.Vector2.new(800,600) end
    return f
end
