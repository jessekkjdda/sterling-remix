return function(options)
    options=options or {}
    local f,c,packet,part=require('./sharp_fixture')(options)
    local r=f.runtime;local v=r.Vector3.new;local sign=options.team==2 and -1 or 1
    local side=options.lane=='Right'and -sign or sign
    f.localRoot.Position=v(-32*side,13,-2*sign)
    f.localRoot.CFrame=r.CFrame.lookAt(f.localRoot.Position,f.localRoot.Position+v(0,0,sign))
    f.place(part,v(-32*side,18,-2*sign))
    c.S.Workspace.CurrentCamera.CFrame=r.CFrame.lookAt(v(-32*side,25,-12*sign),v(18*side,1.2835,10*sign))
    local originalPacket=packet
    packet=function()local p=originalPacket();p.TiltDirection=v(side,1,0);return p end
    f.fire('autocorner',false)
    local meta={};f.wire={};f.method='InvokeServer'
    meta.__namecall=function(object,payload,tag)
        assert(f.method=='InvokeServer','RPC method changed inside an aim callback')
        f.wire[#f.wire+1]={object=object,payload=table.clone(payload)}
        if f.serverError then error('native-server-error')end
        return 'native-server',nil,tag,42
    end
    c.env.getrawmetatable=function()return meta end;c.env.setreadonly=function()end
    c.env.getnamecallmethod=function()return f.method end;c.env.newcclosure=function(callback)return callback end
    c.hooks=require('../../luau/core/hooks')(r)(c);f.meta=meta
    local vm=getmetatable(v());local vi=vm.__index
    vm.__index=function(value,key)
        if f.inRpc and(key=='Dot'or key=='Cross')then f.method=key end
        return vi(value,key)
    end
    local cm=getmetatable(r.CFrame.identity);local ci=cm.__index
    cm.__index=function(value,key)
        if f.inRpc and table.find({'PointToObjectSpace','VectorToObjectSpace','Inverse','Lerp'},key)then f.method=key end
        return ci(value,key)
    end
    function f.invoke(payload)
        f.method='InvokeServer';f.inRpc=true
        local result=table.pack(pcall(meta.__namecall,f.remotes['BallService/RF/Interact'],payload,'native-tag'))
        f.inRpc=false;return table.unpack(result,1,result.n)
    end
    f.fire('autocorner',true);f.frame(1/30)
    return f,c,packet,part
end
