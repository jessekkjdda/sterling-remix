local fixture=require('./support/akari_fixture')
local create=require('../luau/features/akari_dash')
local movement=require('../luau/features/movement')
local checks=0
local function check(value,message)checks+=1;assert(value,message)end
local function equal(a,b)return (a-b).Magnitude<1e-6 end
do
    local f,c=fixture();local r=f.runtime;local v=r.Vector3.new
    local ball,part=f.ball(1,v(10,20,-10));local api=create(r)(c)
    local camera=c.S.Workspace.CurrentCamera.CFrame;local rootFrame=f.localRoot.CFrame
    check(api.SetEnabled(true),'native aim can enable when context and hook API exist')
    check(f.hookInstalls==1 and f.active(c.S.RunService.RenderStepped)==0,'one activation hook with no background targeting loop')
    local data,extra,hole,last=f.invoke({InputBegan=true})
    check(equal(data.Values.TiltDirection,v(1,0,0)),'dash direction uses the horizontal ball position')
    check(data~=f.lastBuilt and data.Values~=f.nativeValues and equal(f.nativeValues.TiltDirection,v(-1,0,0)),'aim clones only per-action data without mutating global native tilt')
    check(data.Flags==f.nativeFlags and data.Values.Charge==.73 and data.External==f.lastBuilt.External,'native flags, charge and callbacks stay intact')
    check(extra=='extra' and hole==nil and last==11,'all original return values, including nil gaps, survive the hook')
    local gui
    for _,item in ipairs(f.created)do if item.Name=='fixture_AkariNativeDash' then gui=item end end
    local button=gui:FindFirstChild('TouchTarget',true);local caption=gui:FindFirstChild('Caption',true)
    local function tap()
        local input={UserInputType=r.Enum.UserInputType.Touch,UserInputState=r.Enum.UserInputState.Begin,
            Position=v(10,10,0),Changed=f.signal('TouchChanged')}
        button.InputBegan:Fire(input);input.UserInputState=r.Enum.UserInputState.End;input.Changed:Fire()
        c.S.UserInputService.InputEnded:Fire(input);f.drain()
    end
    check(api.IsAiming() and caption.Text=='AIM\nON','floating button starts with visible ON state')
    tap();check(not api.IsAiming() and caption.Text=='AIM\nOFF','touch switches aim off with visible feedback')
    check(#f.inputs==0 and #f.dashes==0,'floating button never dispatches Special input or activates dash')
    data=f.invoke({InputBegan=true});check(data==f.lastBuilt,'floating OFF state preserves manual direction')
    tap();check(api.IsAiming() and caption.Text=='AIM\nON' and #f.inputs==0,'touch re-enables aim without issuing gameplay input')
    f.controllers.InputController:PerformAction('Special',r.Enum.UserInputState.Begin)
    check(#f.dashes==1,'only the normal game ability button starts a dash')
    local dash=f.dashes[1]
    check(equal(dash.localDirection,dash.animationDirection) and equal(dash.localDirection,dash.sentDirection),'movement, animation and server direction agree')
    check(f.localRoot.CFrame==rootFrame and c.S.Workspace.CurrentCamera.CFrame==camera,'assist itself does not move body or camera')
    f.place(part,v(-10,8,-10));f.controllers.InputController:PerformAction('Special',r.Enum.UserInputState.Begin)
    check(#f.dashes==2 and equal(f.dashes[2].localDirection,v(-1,0,0)),'normal in-game ability input gets the same aim assist')
    local before=#f.dashes;f.cooldown=true;f.nativeDash()
    check(#f.dashes==before,'native cooldown still rejects the action')
    f.cooldown=false;f.nativeFlags.IsStunned=true;f.nativeDash();check(#f.dashes==before,'native stun rejection stays intact')
    f.nativeFlags.IsStunned=false;f.nativeFlags.IsServing=true;f.nativeDash();check(#f.dashes==before,'native serving rejection stays intact')
    f.nativeFlags.IsServing=false;f.allow=false;f.nativeDash();check(#f.dashes==before,'native action permission is not bypassed')
    f.allow=true;f.advanced=true
    f.controllers.InputController:PerformAction('Special',r.Enum.UserInputState.Begin)
    check(f.charging and #f.dashes==before,'native advanced hold does not get prematurely released by assist')
    f.nativeValues.Charge=.31
    f.controllers.InputController:PerformAction('Special',r.Enum.UserInputState.End)
    check(#f.dashes==before+1 and f.dashes[#f.dashes].charge==.31 and not f.charging,'native release owns the charge and timing')
    f.special={Id='Other'}
    local untouched=f.invoke({InputBegan=true})
    check(untouched==f.lastBuilt,'other style contexts pass through unchanged')
    f.special={Id='Kurai'};f.place(part,v(10,20,-10));api.SetEnabled(false)
    untouched=f.invoke({InputBegan=true});check(untouched==f.lastBuilt and not api.IsAiming(),'disable preserves original native aiming and hides assist state')
    api.SetEnabled(true);check(f.hookInstalls==1,'re-enabling reuses one owned hook')
    api.Destroy();untouched=f.invoke({InputBegan=true})
    check(untouched==f.lastBuilt and not api.SetEnabled(true),'destroyed hook becomes an inert pass-through')
    c.maid:Clean()
end
for _,situation in {'missing_ball','no_root','foreign_primary','helper_primary','same_xz','nan','input_end','other_character','other_player'}do
    local f,c=fixture();local r=f.runtime;local v=r.Vector3.new;local ball,part=f.ball(1,v(10,20,-10));local api=create(r)(c)
    api.SetEnabled(true)
    if situation=='missing_ball'then ball:Destroy()
    elseif situation=='no_root'then ball.PrimaryPart=nil
    elseif situation=='foreign_primary'then part.Parent=c.S.Workspace
    elseif situation=='helper_primary'then part.Name='HITBOX.BALL'
    elseif situation=='same_xz'then f.place(part,v(f.localRoot.Position.X,30,f.localRoot.Position.Z))
    elseif situation=='nan'then f.place(part,v(0/0,10,-10))
    elseif situation=='other_character'then f.contextCharacter=f.instance('OtherCharacter','Model',c.S.Workspace)
    elseif situation=='other_player'then f.contextPlayer=f.enemy
    end
    local data=f.invoke({InputBegan=situation~='input_end'})
    check(equal(data.Values.TiltDirection,f.nativeValues.TiltDirection),'invalid or irrelevant target/context preserves original: '..situation)
    c.maid:Clean()
end
do
    local f,c=fixture();local r=f.runtime;local v=r.Vector3.new;local ball,part=f.ball(1,v(20,5,-10))
    f.ball(2,v(-5,12,-10));local fake=r.Instance.new('Part',ball);fake.Name='HITBOX.BALL';f.place(fake,v(0,3,-10))
    local api=create(r)(c);api.SetEnabled(true);local data=f.invoke({InputBegan=true})
    check(equal(data.Values.TiltDirection,v(-1,0,0)),'nearest actual center wins; oversized helper cannot hijack target choice')
    local wrapped=f.hookMap[f.build];local later=function(...)return wrapped(...)end;f.hookMap[f.build]=later
    api.Destroy();check(f.hookMap[f.build]==later and f.invoke({InputBegan=true})==f.lastBuilt,'unload does not remove a later function-hook owner')
    c.maid:Clean()
end
for _,failure in {'missing_hook','rejected_hook','missing_module'}do
    local f,c=fixture()
    if failure=='missing_hook'then f.globals.hookfunction=nil
    elseif failure=='rejected_hook'then f.globals.hookfunction=function()error('unsupported')end
    else c.S.ReplicatedStorage:FindFirstChild('Content'):Destroy()end
    local api=create(f.runtime)(c)
    check(not api.SetEnabled(true) and not api.IsAiming(),'unsupported capability fails closed: '..failure)
    c.maid:Clean()
end
do
    local f,c=fixture();f.ball(1);movement(f.runtime)(c)
    f.fire('akarinativedash',true);check(c.ui.toggles.akarinativedash.Value,'native toggle exists in the Movement card')
    local legacy=c.ui.toggles.akaridash;check(legacy.config.text=='Akari Dash (Legacy)','old custom dash remains explicitly labeled with its saved ID')
    f.fire('akaridash',true);f.drain();check(not c.ui.toggles.akarinativedash.Value,'legacy mode disables native aim mode')
    f.fire('akarinativedash',true);f.drain();check(not legacy.Value and c.ui.toggles.akarinativedash.Value,'native aim disables legacy custom movement')
    c.maid:Clean()
end
print('AKARI_DASH_V87_CHECKS',checks,'MISMATCH',0)
