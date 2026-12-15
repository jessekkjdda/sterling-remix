local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local function buttons(option)
    local result={}
    for _,child in ipairs(option.control.OptionsFrame:GetChildren()) do
        if child:IsA('TextButton') then result[#result+1]=child.Text end
    end
    return result
end
for _,platform in ipairs({'Windows','Android','IOS','WindowsTouch'}) do
    local f=require('./support/test_fixture')();require('./support/test_gui_fixture')(f);require('./support/test_physics_fixture')(f)
    require('./support/test_winds_original_fixture')(f,platform=='WindowsTouch' and 'Windows' or platform)
    if platform=='WindowsTouch' then f.services.UserInputService.TouchEnabled=true end
    require('./support/test_async_fixture')(f);require('./support/test_gui_signal_identity_fixture')(f)
    f.services.RunService.Heartbeat=f.signal('Heartbeat')
    local storage=f.runtime.game:GetService('ReplicatedStorage')
    local assets=f.instance('Assets','Folder',storage);local effects=f.instance('ScoreEffect','Folder',assets)
    for _,name in ipairs({'ZuluScoreEffect','alphaScoreEffect','BetaScoreEffect'}) do f.instance(name,'ModuleScript',effects) end
    require('./support/score_catalog_fixture')(f,{S={ReplicatedStorage=storage}},{'ZuluScoreEffect','alphaScoreEffect','BetaScoreEffect'})
    local library=require('../luau/sterling_main')(f.runtime);f.drain();f.drain()
    local c=library.Context;local selected,pool=c.ui.options.effectselect,c.ui.options.randomeffectpool;local search
    for _,control in ipairs(c.ui.window.Controls) do if control.Id=='effectsearch' then search=control end end
    check(search and search.Card==c.ui.toggles.scoreeffect.control.Card and selected.control.Card==search.Card,'search shares the existing Score Effect Changer card on '..platform)
    check(table.concat(buttons(selected),',')=='alphaScoreEffect,BetaScoreEffect,Default Ground Hit,Hard Ground Hit,ZuluScoreEffect','native dropdown displays alphabetical effect names: '..table.concat(buttons(selected),','))
    check(table.concat(buttons(pool),',')=='alphaScoreEffect,BetaScoreEffect,Default Ground Hit,Hard Ground Hit,ZuluScoreEffect','random pool is also alphabetical')
    selected:SetValue('ZuluScoreEffect');pool:SetValue({ZuluScoreEffect=true,BetaScoreEffect=true});f.drain()
    search.Input.Text=' BETA ';search.Input.FocusLost:Fire();f.drain()
    check(table.concat(buttons(selected),',')=='BetaScoreEffect' and table.concat(buttons(pool),',')=='BetaScoreEffect','native textbox filters both dropdowns literally and ignores case')
    check(selected.Value=='ZuluScoreEffect' and selected.control.Label.Text=='ZuluScoreEffect','single selection stays visible when hidden by the filter')
    check(pool.Value.ZuluScoreEffect and pool.Value.BetaScoreEffect,'pool retains hidden selections after rebuild')
    local visible
    for _,child in ipairs(pool.control.OptionsFrame:GetChildren()) do if child:IsA('TextButton') then visible=child end end
    visible.MouseButton1Click:Fire();f.drain()
    check(not pool.Value.BetaScoreEffect and pool.Value.ZuluScoreEffect,'filtered native click changes only the visible pool entry')
    search.Input.Text='[';search.Input.FocusLost:Fire();f.drain()
    check(selected.Value=='ZuluScoreEffect' and pool.Value.ZuluScoreEffect,'empty search results retain both current selections')
    search.Input.Text='';search.Input.FocusLost:Fire();f.drain()
    check(table.concat(buttons(selected),',')=='alphaScoreEffect,BetaScoreEffect,Default Ground Hit,Hard Ground Hit,ZuluScoreEffect','clearing native search restores alphabetical choices')
    local saved=c.config.serialize()
    check(saved.options.effectselect=='ZuluScoreEffect' and saved.options.randomeffectpool.ZuluScoreEffect and saved.options.effectsearch==nil,'settings retain effects but omit the temporary search')
    c.unload()
end
print('SCOREEFFECT_UI_V71_CHECKS',checks,'MISMATCH',0)
