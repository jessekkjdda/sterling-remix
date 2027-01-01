local fixture=require('./support/pointer_fixture')
local create=require('../luau/ui/floating_action')
local Maid=require('../luau/core/maid')
local checks=0
local function check(value,message)checks+=1;assert(value,message)end
local function world(platform)
    local f,input=fixture(platform);local r=f.runtime
    local c={S=f.services,LP=f.services.Players.LocalPlayer,env={},tag='test',Maid=Maid(r)};c.maid=c.Maid.new()
    c.S.Workspace=r.workspace or r.game:GetService('Workspace')
    c.S.Workspace.CurrentCamera={ViewportSize=r.Vector2.new(800,600)}
    local clicks,moves=0,0
    local a=create(r)(c,{name='Akari',onClick=function()clicks+=1 end,onMoved=function()moves+=1 end})
    function f.drainClicks()f.drain();return clicks,moves end
    return f,input,c,a
end
for _,platform in {'Android','IOS','Windows'}do
    local f,input,c,a=world(platform);local kind=platform~='Windows' and 'Touch' or 'MouseButton1'
    local p=f.pointer(kind,100,100);f.held.MouseButton1=true;a.button.InputBegan:Fire(p)
    f.release(p);local clicks=f.drainClicks()
    check(clicks==1,'tap fires exactly once on '..platform)
    check(a.face.Size.X.Offset==40 and a.button.Size.X.Offset==48,'compact visible face has a larger touch target')
    p=f.pointer(kind,100,100);f.held.MouseButton1=true;a.button.InputBegan:Fire(p)
    f.move(p,102,102);f.release(p);clicks=f.drainClicks()
    check(clicks==2,'small finger jitter remains a tap on '..platform)
    p=f.pointer(kind,100,100);f.held.MouseButton1=true;a.button.InputBegan:Fire(p)
    f.move(p,500,500);f.release(p);local after,moves=f.drainClicks()
    check(after==2 and moves==1,'drag moves once without activating dash on '..platform)
    check(a.button.Position.X.Offset<=752 and a.button.Position.Y.Offset<=552,'drag is clamped inside viewport on '..platform)
    check(f.active(input.InputChanged)==0 and f.active(input.InputEnded)==0,'no global move listeners after gesture on '..platform)
    c.maid:Clean();check(f.active(input.WindowFocusReleased)==0,'focus listener cleaned on '..platform)
end
for _,reason in {'cancel','hidden','focus','resize','destroy'}do
    local f,input,c,a=world('Android');local p=f.pointer('Touch',100,100);a.button.InputBegan:Fire(p)
    if reason=='cancel'then f.release(p,'Cancel')
    elseif reason=='hidden'then a:SetVisible(false)
    elseif reason=='focus'then input.WindowFocusReleased:Fire()
    elseif reason=='resize'then a.button.Parent:GetPropertyChangedSignal('AbsoluteSize'):Fire()
    else a:Destroy()end
    f.release(p);check(f.drainClicks()==0,'canceled gesture never activates: '..reason)
    check(f.active(input.InputChanged)==0 and f.active(input.InputEnded)==0,'gesture listeners released: '..reason)
    c.maid:Clean()
end
do
    local f,input,c,a=world('Android');local first=f.pointer('Touch',100,100);local second=f.pointer('Touch',100,100)
    a.button.InputBegan:Fire(first);a.button.InputBegan:Fire(second)
    local before=a.button.Position;f.move(second,700,500);f.release(second)
    check(a.button.Position==before and f.drainClicks()==0,'joystick/second finger cannot drag or release button')
    f.move(first,130,120);check(a.button.Position~=before,'owning finger moves after another finger released')
    f.release(first);local clicks,moves=f.drainClicks();check(clicks==0 and moves==1,'only owning finger finalizes drag')
    for _=1,100 do local p=f.pointer('Touch',100,100);a.button.InputBegan:Fire(p);f.release(p)end
    check(f.drainClicks()==100,'repeated taps neither duplicate nor lose actions')
    check(f.active(input.InputChanged)==0 and f.active(input.InputEnded)==0,'repeated taps leave no global handlers')
    local p=f.pointer('Touch',100,100);a.button.InputBegan:Fire(p)
    f.move(p,140,100);f.move(p,100,100);f.release(p)
    check(f.drainClicks()==100,'dragging away and back still cannot become a tap')
    c.maid:Clean()
end
do
    local f,input,c,a=world('Windows');local p=f.pointer('MouseButton1',100,100);f.held.MouseButton1=true
    a.button.InputBegan:Fire(p);f.held.MouseButton1=false;f.move(p,200,200)
    check(f.drainClicks()==0,'lost mouse release cancels instead of clicking')
    c.maid:Clean()
end
print('FLOATING_ACTION_V87_CHECKS',checks,'MISMATCH',0)
