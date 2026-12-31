-- Empirical normal TSH flight model. Only aggregate coefficients are embedded.
-- Trained on 153 controlled normal contacts; this is not the private server formula.
-- Charge/tilt/contact/net geometry are continuous; key names are never used.
return function(runtime)
    local v=runtime.Vector3.new
    local horizontal={100.47020068676,52.900270087784,13.461184328826,7.0609329810657,9.142421436978,-8.8405615801805,-1.6268112363878,1.5977251908338,-6.8252199842536,4.7199202770799,15.63349034493,2.6554492186485,0.12505907147479,-0.87561398573476,-3.0180066114597}
    local vertical={-44.370197731785,-1.0963245834398,9.5360448622114,0.55737135454685,-3.580256605888,6.2384309973909,5.1692658776155,-5.75342423672,-10.941097993635,1.4360537973392,21.372312477857,1.5913362396518,0.80163647759752,-0.2958089553357,-3.7221211903285}
    local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
    local api={}
    function api.isTsh(style)
        return type(style)=='string' and (style=='TimeskipShoyo' or string.match(style,'^TimeskipShoyo[234]$')~=nil)
    end
    function api.gravity(base,charge)
        if not finite(base) or base<=0 or not finite(charge) then return nil end
        -- The measured domain is base gravity 17; do not extrapolate to modifiers.
        if math.abs(base-17)>.001 or charge<-.1 or charge>1.05 then return nil end
        return 17+61.2*math.clamp(charge,0,1)
    end
    function api.predict(charge,tiltZ,contact,height,netDistance)
        if not finite(charge) or charge<-.1 or charge>1.05 or not finite(tiltZ) or math.abs(tiltZ)>1.001
            or runtime.typeof(contact)~='Vector3' or not finite(contact.X) or not finite(contact.Y) or not finite(contact.Z)
            or math.abs(contact.X)>7.5 or contact.Y<-.5 or contact.Y>8.5 or math.abs(contact.Z)>7.5
            or not finite(height) or height<14 or height>24 or not finite(netDistance) or netDistance<4 or netDistance>52 then return nil end
        local q=math.clamp(charge,0,1)
        local h,d,s=height/30,netDistance/30,height/netDistance
        local terms={1,q,tiltZ,q*tiltZ,s,q*s,s*s,q*s*s,h,q*h,d,q*d,contact.X/6,contact.Y/6,contact.Z/6}
        local x,y=0,0
        for i=1,#terms do x+=terms[i]*horizontal[i];y+=terms[i]*vertical[i] end
        if not finite(x) or not finite(y) or x<50 or x>260 or y< -130 or y>50 then return nil end
        return x,y
    end
    return api
end
