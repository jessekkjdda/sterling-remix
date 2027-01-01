local fixture=require('./support/receive_fixture')
local initialize=require('../luau/features/hitbox')
local checks=0
local function check(value,message)checks+=1;assert(value,message)end
local function world()
    local f,c=fixture();initialize(f.runtime)(c)
    return f,c
end
local function box(ball)return ball:FindFirstChild('HITBOX.BALL')end
local function center(box,root)return (box.CFrame.Position-root.CFrame.Position).Magnitude<1e-6 end
do
    local f,c=world();local r=f.runtime;local v=r.Vector3.new
    local ball=f.instance('CLIENT_BALL_1','Model',c.S.Workspace)
    local crust=r.Instance.new('Part',ball);crust.Name='Crust_1';f.place(crust,v(2,12,0))
    local root=r.Instance.new('Part',ball);root.Name='Core';f.place(root,v(0,12,0));ball.PrimaryPart=root
    f.fire('hitboxenable',true)
    check(box(ball) and center(box(ball),root),'off-center decoration does not displace helper from real center')
    check(box(ball).Size.X==10 and box(ball).Size.Y==10 and box(ball).Size.Z==10,'default radius stays symmetric on all axes')
    local effects=f.instance('Effects','Folder',c.S.Workspace);crust.Parent=effects;crust.Anchored=false
    f.place(crust,v(2,0,0));f.place(root,v(5,18,2));f.frame()
    check(center(box(ball),root) and box(ball).CFrame.Position.Y==18,'falling detached crust cannot take helper to floor')
    check(box(ball).Anchored and not box(ball).CanCollide and not box(ball).CanTouch and box(ball).CanQuery,'helper keeps local query behavior without physical collision')
    local old=box(ball);root:Destroy();ball.PrimaryPart=nil;f.frame()
    check(old.Parent==nil and not box(ball),'missing center removes stale helper immediately')
    local replacement=r.Instance.new('Part',ball);replacement.Name='NewCore';f.place(replacement,v(10,16,-2));ball.PrimaryPart=replacement
    f.frame();check(box(ball) and center(box(ball),replacement),'center reappearing in same model automatically reacquires')
    local newer=r.Instance.new('Part',ball);newer.Name='NewerCore';f.place(newer,v(-7,20,-3));ball.PrimaryPart=newer
    f.frame();check(center(box(ball),newer),'PrimaryPart identity changes while old part lives are followed')
    box(ball).Anchored=false;f.frame();check(box(ball).Anchored,'external unanchoring cannot leave owned helper falling')
    f.fire('hitboxsize',7.5);f.fire('hitboxcolor','Invisible')
    check(box(ball).Size.X==15 and box(ball).Transparency==1 and box(ball).CanQuery,'live size/color settings preserve invisible interaction helper')
    f.fire('hitboxenable',false);check(not box(ball),'disable removes owned helper')
    local n=0;for _,entry in c.S.RunService.RenderStepped.callbacks do if entry[2].Connected then n+=1 end end
    check(n==0,'no follow callback remains with all owners disabled')
    c.maid:Clean()
end
do
    local f,c=world();local ball,root=f.ball(1);local r=f.runtime;local v=r.Vector3.new
    local existing=r.Instance.new('Part',ball);existing.Name='HITBOX.BALL';existing.Size=v(4,4,4)
    existing.Color=r.Color3.fromRGB(20,30,40);existing.Transparency=.65;existing.Shape=r.Enum.PartType.Block
    existing.Anchored=false;existing.CanQuery=false;existing.CanCollide=true;existing.CanTouch=true
    f.place(existing,root.Position+v(2,0,0));local savedColor=existing.Color
    f.fire('hitboxenable',true)
    check(box(ball)==existing and center(existing,root) and existing.Anchored,'existing helper is adopted, anchored and centered')
    f.place(root,v(8,12,-3));f.frame();check(center(existing,root),'adopted helper follows the current center')
    f.fire('hitboxenable',false)
    check(existing.Parent==ball and existing.Size.X==4 and existing.Color==savedColor and existing.Transparency==.65,'adopted style restored without destroying foreign helper')
    check(not existing.Anchored and not existing.CanQuery and existing.CanCollide and existing.CanTouch,'adopted physical flags restored')
    check((existing.CFrame.Position-(root.Position+v(2,0,0))).Magnitude<1e-6,'restoration uses relative offset after the ball has moved')
    c.maid:Clean()
end
do
    local f,c=world();f.fire('hitboxenable',true)
    local ball=f.instance('TemplateBall','Model',c.S.Workspace)
    c.S.Workspace.ChildAdded:Fire(ball);ball.Name='CLIENT_BALL_8';ball:GetPropertyChangedSignal('Name'):Fire()
    check(not box(ball),'parent-before-name spawn waits safely for native root')
    local part=f.runtime.Instance.new('Part',ball);part.Name='Core';ball.PrimaryPart=part;f.frame()
    check(box(ball) and center(box(ball),part),'late native name/root assignment is discovered without retoggling')
    local stray=f.instance('OtherRoot','Part',c.S.Workspace);ball.PrimaryPart=stray;f.frame()
    check(not box(ball),'a PrimaryPart outside ball ancestry is rejected')
    ball.PrimaryPart=part;f.frame();check(box(ball)~=nil,'valid center can recover after invalid assignment')
    ball.Parent=nil;c.S.Workspace.ChildRemoved:Fire(ball)
    check(not box(ball),'native ball removal releases helper')
    c.maid:Clean()
end
for _,normal in {false,true}do
    local f,c=world();local ball,root=f.ball(1)
    if normal then f.fire('hitboxenable',true)end
    local release=c.ballHitbox.Push(ball,{radius=300});local helper=box(ball)
    check(helper.Size.X==600,'temporary Silent Spike size is applied')
    check(helper.CanQuery==normal,'temporary-only helper retains old nonquery behavior')
    f.fire('hitboxenable',true)
    check(helper.CanQuery and helper.Transparency==.3,'enabling normal mode during a temporary lease immediately applies normal query/appearance')
    f.fire('hitboxsize',8)
    check(helper.Size.X==600 and helper.CanQuery,'normal changes cannot erase active temporary override')
    f.place(root,f.runtime.Vector3.new(5,15,-3));f.frame();check(center(helper,root),'temporary helper uses stable central tracking too')
    release();release();check(box(ball)==helper and helper.Size.X==16,'override release restores CURRENT normal size exactly once')
    local a=c.ballHitbox.Push(ball,{radius=100});local b=c.ballHitbox.Push(ball,{radius=200})
    a();check(helper.Size.X==400,'releasing older lease preserves latest override')
    f.fire('hitboxenable',false);check(box(ball)==helper and helper.Size.X==400 and not helper.CanQuery,'disable keeps only active temporary owner')
    b();check(not box(ball),'last temporary release removes helper when normal mode is off')
    c.maid:Clean()
end
print('BALL_HITBOX_V87_CHECKS',checks,'MISMATCH',0)
