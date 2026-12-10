local motion=require('../luau/features/receive_motion')
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local function v(x,y,z) return {X=x,Y=y,Z=z} end
local function lerp(a,b,t) return v(a.X+(b.X-a.X)*t,a.Y+(b.Y-a.Y)*t,a.Z+(b.Z-a.Z)*t) end
local function distance(p,h)
    return math.max(0,math.abs(p.X)-h.X)^2+math.max(0,math.abs(p.Y)-h.Y)^2+math.max(0,math.abs(p.Z)-h.Z)^2
end
local half=v(3,4,5)
local entry,exit=motion.segment(v(-10,0,0),v(10,0,0),half,1)
check(math.abs(entry-.3)<1e-9 and math.abs(exit-.7)<1e-9,'known face entry/exit')
check(motion.segment(v(-10,6,0),v(10,6,0),half,1)==nil,'miss above a face')
check(motion.segment(v(4,5,0),v(4,5,0),half,1)==nil,'rounded corners are not an inflated AABB')
check(motion.segment(v(0,0,0),v(0,0,0),half,1)==0,'stationary overlap')
check(motion.segment(v(0,0,0),v(1,0,0),half,0)==nil,'invalid radius')
check(motion.segment(v(0/0,0,0),v(1,0,0),half,1)==nil,'nonfinite motion rejected')
-- Deterministic arithmetic generator independent of runtime engine.
local seed=81257
local function number() seed=(seed*48271)%2147483647;return seed/2147483647 end
for _=1,240 do
    local a=v(number()*24-12,number()*24-12,number()*24-12)
    local b=v(number()*24-12,number()*24-12,number()*24-12)
    local h=v(1+number()*4,1+number()*4,1+number()*4);local radius=.1+number()*3
    local first,last=motion.segment(a,b,h,radius)
    local sampled=false
    for i=0,500 do if distance(lerp(a,b,i/500),h)<=radius*radius then sampled=true;break end end
    if sampled then check(first~=nil,'continuous result contains every independently sampled contact') end
    if first then
        check(first>=0 and last<=1 and first<=last,'ordered bounded contact interval')
        check(distance(lerp(a,b,first),h)<=radius*radius+1e-6,'reported entry lies on actual rounded box')
        check(distance(lerp(a,b,last),h)<=radius*radius+1e-6,'reported exit lies on actual rounded box')
        if first>.0001 then check(distance(lerp(a,b,first-.0001),h)>radius*radius-1e-6,'no earlier contact') end
    end
end
print('RECEIVE_MOTION_V60_CHECKS',checks,'MISMATCH',0)
