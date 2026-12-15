local fixture=require('./support/pointer_fixture')
local make=require('../luau/ui/pointer_drag')
local checks=0
local function check(value,message)checks+=1;assert(value,message)end
local function world()
    local f,input=fixture('Windows');local gui=f.runtime.Instance.new('ScreenGui',f.services.Players.LocalPlayer.PlayerGui)
    local frame=f.runtime.Instance.new('Frame',gui);local api=make(f.runtime);return f,input,frame,api
end
do
    local f,input,frame,a=world();local moved,ended=0,0
    local p=f.pointer('MouseButton1');f.held.MouseButton1=true
    check(a:Begin(frame,p,function()moved+=1 end,function()ended+=1 end),'mouse gesture begins')
    f.move(p,20,0);check(moved==1,'active mouse move delivered')
    input.InputEnded:Fire(f.pointer('MouseButton2'));check(a.active~=nil,'right-button release does not cancel a left drag')
    check(not a:Begin(frame,f.pointer('MouseButton2'),function()end) and a.active~=nil,'right-button begin is ignored without stealing the active gesture')
    f.release(p);check(not a.active and ended==1,'release finishes exactly once')
    f.move(p,30,0);check(moved==1,'idle mouse movement has no handler')
    check(f.active(input.InputChanged)==0 and f.active(input.InputEnded)==0,'gesture connections released')
    a:Destroy();check(f.active(input.WindowFocusReleased)==0,'focus listener owned by manager')
end
for _,reason in {'hidden','focus','cancel','lost_release','destroy','control_hidden'}do
    local f,input,frame,a=world();local moved,ended=0,0;local p=f.pointer('MouseButton1');f.held.MouseButton1=true
    a:Begin(frame,p,function()moved+=1 end,function()ended+=1 end)
    if reason=='hidden'then a:SetVisible(false)
    elseif reason=='focus'then input.WindowFocusReleased:Fire()
    elseif reason=='cancel'then f.release(p,'Cancel')
    elseif reason=='lost_release'then f.held.MouseButton1=false
    elseif reason=='destroy'then a:Destroy()
    else frame.Visible=false end
    f.move(p,50,0)
    check(not a.active and moved==0 and ended==1,'cancel cleans gesture: '..reason)
    check(f.active(input.InputChanged)==0 and f.active(input.InputEnded)==0,'no move/release listeners after '..reason)
    a:Destroy()
end
do
    local f,input,frame,a=world();local moves,ends=0,0;f.held.MouseButton1=true
    for _=1,100 do a:Begin(frame,f.pointer('MouseButton1'),function()moves+=1 end,function()ends+=1 end)end
    check(f.active(input.InputChanged)==1 and f.active(input.InputEnded)==1,'repeated starts never duplicate handlers')
    f.move(f.pointer('MouseButton1'),30,0);check(moves==1 and ends==99,'only the most recent drag moves')
    input.InputEnded:Fire(f.pointer('MouseButton1'));check(ends==100 and not a.active,'replacement cannot orphan an old gesture')
    a:Destroy()
end
do
    local f,input,frame,a=world();local p=f.pointer('Touch');local other=f.pointer('Touch');local moves=0
    a:Begin(frame,p,function()moves+=1 end)
    f.move(other,50,0);input.InputEnded:Fire(other)
    check(moves==0 and a.active.input==p,'unrelated finger cannot update or release drag')
    check(not a:Begin(frame,other,function()end) and a.active.input==p,'second touch does not take over first')
    f.move(p,50,0);check(moves==1,'tracked finger moves')
    f.release(p,'Cancel');check(not a.active,'touch cancel releases gesture')
    a:SetVisible(false);check(not a:Begin(frame,f.pointer('Touch'),function()end),'hidden window rejects new touch input')
    a:Destroy()
end
print('POINTER_DRAG_V81_CHECKS',checks,'MISMATCH',0)
