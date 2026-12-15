local checks=0
local function check(value,message)checks+=1;assert(value,message)end
local definitions={{id='HakkaScoreEffect',name='Get Hacked'},{id='DynamiteScoreEffect',name='Season 20 Pro'},
    {id='CommaScoreEffect',name='Pop, Pop'},{id='TwinScoreEffect',name='Get Hacked'}}
for _,platform in {'Windows','Android','IOS','WindowsTouch'}do
    local f=require('./support/test_fixture')();require('./support/test_gui_fixture')(f);require('./support/test_physics_fixture')(f)
    require('./support/test_winds_original_fixture')(f,platform=='WindowsTouch' and 'Windows' or platform)
    if platform=='WindowsTouch'then f.services.UserInputService.TouchEnabled=true end
    local storage=f.runtime.game:GetService('ReplicatedStorage')
    require('./support/score_catalog_fixture')(f,{S={ReplicatedStorage=storage}},definitions)
    require('./support/test_async_fixture')(f);require('./support/test_gui_signal_identity_fixture')(f)
    f.services.RunService.Heartbeat=f.signal('Heartbeat')
    local lib=require('../luau/sterling_main')(f.runtime);for _=1,5 do f.drain()end
    local c=lib.Context;local selected,pool=c.ui.options.effectselect,c.ui.options.randomeffectpool
    local function rows(option)
        local list={};for _,button in option.control.OptionsFrame:GetChildren()do if button:IsA('TextButton')then list[#list+1]=button end end;return list
    end
    local function captions(option)local list={};for _,button in rows(option)do list[#list+1]=button.Text end;return table.concat(list,'|')end
    check(captions(selected)=='Default Ground Hit|Get Hacked|Get Hacked|Hard Ground Hit|Pop, Pop|Season 20 Pro','visible names sorted alphabetically on '..platform)
    check(selected.control.OptionsFrame.ScrollBarThickness==3 and selected.control.OptionsFrame.ScrollingEnabled,'visible scroll list')
    selected:SetValue('HakkaScoreEffect');pool:SetValue({HakkaScoreEffect=true,CommaScoreEffect=true});f.drain()
    check(selected.Value=='HakkaScoreEffect' and selected.control.Label.Text=='Get Hacked','single visible label keeps raw ID')
    check(pool.Value.HakkaScoreEffect and pool.Value.CommaScoreEffect and pool.control.Label.Text=='Pop, Pop, Get Hacked','comma in a display name does not split stored IDs')
    local search
    for _,item in c.ui.window.Controls do if item.Id=='effectsearch'then search=item end end
    search.Input.Text='season 20';search.Input.FocusLost:Fire();f.drain()
    check(captions(selected)=='Season 20 Pro' and captions(pool)=='Season 20 Pro','search uses in-game display name')
    rows(selected)[1].MouseButton1Click:Fire();f.drain()
    check(selected.Value=='DynamiteScoreEffect' and selected.control.Label.Text=='Season 20 Pro','native click submits exact corresponding ID')
    check(pool.Value.HakkaScoreEffect and pool.Value.CommaScoreEffect,'search preserves hidden pool selections')
    local saved=c.config.serialize()
    check(saved.options.effectselect=='DynamiteScoreEffect' and saved.options.randomeffectpool.HakkaScoreEffect and saved.options.randomeffectpool.CommaScoreEffect,'saved profile contains IDs only')
    selected:SetValue(saved.options.effectselect);pool:SetValue(saved.options.randomeffectpool);f.drain()
    search.Input.Text='hakka';search.Input.FocusLost:Fire();f.drain()
    check(captions(selected)=='Get Hacked','old ID remains searchable')
    local renamed=f.catalogEntities:FindFirstChild('HakkaScoreEffect');renamed.moduleValue.DisplayName='Hacked Again'
    c.scoreCatalog.refresh();for _=1,3 do f.drain()end
    check(captions(selected)=='Hacked Again' and pool.Value.HakkaScoreEffect,'label changes do not replace saved identities')
    local new=f.addScoreDefinition('LateScoreEffect','Newest Explosion');f.catalogEntities.ChildAdded:Fire(new)
    for _=1,3 do f.drain()end
    search.Input.Text='newest';search.Input.FocusLost:Fire();f.drain()
    check(captions(selected)=='Newest Explosion','late item appears in the live UI')
    search.Input.Text='';search.Input.FocusLost:Fire();f.drain()
    check(#rows(selected)==7 and captions(selected):find('Hacked Again',1,true),'clearing search restores all live choices')
    check(selected.Value=='DynamiteScoreEffect' and pool.Value.CommaScoreEffect,'refresh preserves selected effect and pool')
    c.unload();f.drain()
    print('SCORE_UI_PLATFORM',platform)
end
print('SCOREEFFECT_UI_V80_CHECKS',checks,'MISMATCH',0)
