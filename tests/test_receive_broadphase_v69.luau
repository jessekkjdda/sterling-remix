local fixture=require('./support/receive_fixture')
local create=require('../luau/features/receive_native')
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local f,c=fixture();local r=f.runtime;local v,cf=r.Vector3.new,r.CFrame.new
local one,part=f.ball(1);local two,part2=f.ball(2);local api=create(r)(c)
local other=r.Instance.new('Part');other.Name='OtherQueryableShape';other.Shape=r.Enum.PartType.Block;other.Size=v(2,9,4);other.Parent=one
local seed=9969
local function number() seed=seed*48271%2147483647;return seed/2147483647 end
for index=1,300 do
    local position=index%2==0 and f.localRoot.Position+v(number()*14-7,number()*14-7,number()*14-7)
        or v(number()*120-60,number()*60-20,number()*100-60)
    f.place(part,position);part.Size=v(.2+number()*16,.2+number()*16,.2+number()*16)
    f.place(other,part.Position+v(number()*8,number()*8,number()*8));other.CanQuery=index%3~=0
    f.place(part2,v(number()*120-60,number()*60-20,number()*100-60))
    f.localRoot.CFrame=cf(f.localRoot.Position)*r.CFrame.Angles(number()*.5,number()*6.2,number()*.3)
    local exact=api.contacts(c.LP.Character,{one,two})
    local current=api.candidates(c.LP.Character,{one,two},1/60)
    local seen={};for _,ball in ipairs(exact) do seen[ball]=true end
    check(#exact==#current,'broad rejection preserves exact current-contact count')
    for _,ball in ipairs(current) do check(seen[ball],'broad rejection cannot manufacture a collision') end
end
f.localRoot.CFrame=cf(f.localRoot.Position);f.place(part,v(0,3,-13));f.place(other,v(0,3,-13));f.place(part2,v(0,3,-13))
api.candidates(c.LP.Character,{one,two},1/60)
local replacement=r.Instance.new('Part');replacement.Shape=r.Enum.PartType.Ball;replacement.Size=v(2,2,2);replacement.Parent=two;f.place(replacement,v(0,3,-13));two.PrimaryPart=replacement
two.DescendantAdded:Fire(replacement)
local current=api.candidates(c.LP.Character,{one,two},1/60)
check(#current==2,'a second ball changing PrimaryPart cannot drop the first ball from the query')
api.close();c.maid:Clean()
print('RECEIVE_BROADPHASE_V69_CHECKS',checks,'MISMATCH',0)
