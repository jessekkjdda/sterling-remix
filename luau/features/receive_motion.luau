-- Continuous sphere contact with a box, in the box's own coordinates.
-- Each interval between face crossings has a quadratic squared distance.
local motion={}
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
function motion.segment(a,b,half,radius)
    if not finite(radius) or radius<=0 then return nil end
    -- Conservative slab rejection avoids allocations and quadratic work for
    -- trajectories that cannot reach even the rounded box's bounding volume.
    if not finite(a.X) or not finite(a.Y) or not finite(a.Z) or not finite(b.X) or not finite(b.Y) or not finite(b.Z)
        or not finite(half.X) or not finite(half.Y) or not finite(half.Z) or half.X<=0 or half.Y<=0 or half.Z<=0 then return nil end
    if math.min(a.X,b.X)>half.X+radius or math.max(a.X,b.X)<-half.X-radius
        or math.min(a.Y,b.Y)>half.Y+radius or math.max(a.Y,b.Y)<-half.Y-radius
        or math.min(a.Z,b.Z)>half.Z+radius or math.max(a.Z,b.Z)<-half.Z-radius then return nil end
    local p={a.X,a.Y,a.Z};local q={b.X,b.Y,b.Z};local h={half.X,half.Y,half.Z}
    local d={};local cuts={0,1}
    for i=1,3 do
        if not finite(p[i]) or not finite(q[i]) or not finite(h[i]) or h[i]<=0 then return nil end
        d[i]=q[i]-p[i]
        if math.abs(d[i])>1e-10 then
            for _,side in {-1,1} do
                local t=(h[i]*side-p[i])/d[i]
                if t>0 and t<1 then cuts[#cuts+1]=t end
            end
        end
    end
    table.sort(cuts)
    local enter,leave
    for index=1,#cuts-1 do
        local lo,hi=cuts[index],cuts[index+1]
        local middle=(lo+hi)*.5
        local aa,bb,cc=0,0,-radius*radius
        for axis=1,3 do
            local value=p[axis]+d[axis]*middle
            if math.abs(value)>h[axis] then
                local offset=p[axis]-(value>0 and h[axis] or -h[axis])
                aa+=d[axis]*d[axis];bb+=2*d[axis]*offset;cc+=offset*offset
            end
        end
        local first,last
        if aa<1e-16 then
            if cc<=1e-9 then first,last=lo,hi end
        else
            local discriminant=bb*bb-4*aa*cc
            if discriminant>=-1e-9 then
                local root=math.sqrt(math.max(0,discriminant))
                first=math.max(lo,(-bb-root)/(2*aa));last=math.min(hi,(-bb+root)/(2*aa))
                if first>last+1e-9 then first,last=nil,nil end
            end
        end
        if first then enter=enter or math.clamp(first,0,1);leave=math.clamp(last,0,1) end
    end
    return enter,leave
end
return motion
