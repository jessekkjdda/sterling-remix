local boot=require('./support/ui_v88_fixture')
local checks=0
local function check(value,message)checks+=1;assert(value,message)end
local function captions(f,option)
    local names={};for _,row in ipairs(f.rows(option))do names[#names+1]=row.Text end;return table.concat(names,'|')
end
for _,platform in {'Windows','Android','IOS','WindowsTouch'}do
    local f,c,w=boot(platform)
    local ball,pool,jersey,card=c.ui.options.ballskinselect,c.ui.options.randomballpool,c.ui.options.jerseyselect,c.ui.options.cardselect
    check(captions(f,ball)=='Água|Beach Ball|Classic|Coconut Ball','display names are cleaned and sorted without replacing IDs: '..platform)
    check(c.items.name('DragonTuxedoJersey')=='Dragon Tuxedo Jersey','existing item scan supplies official display names')
    check(f.control('ballsearch').Card==ball.control.Card and f.control('jerseysearch').Card==jersey.control.Card
        and f.control('cardsearch').Card==card.control.Card,'search lives in the current selector card')
    check(f.control('randomballsearch').Card==pool.control.Card,'random pool has its own local search')
    ball:SetValue('ClassicBall');pool:SetValue({ClassicBall=true,BeachBall=true});f.drain()
    f.query('ballsearch',' AGUA ')
    check(captions(f,ball)=='Água' and ball.Value=='ClassicBall','live search trims spaces/folds accents and keeps hidden selection')
    local row=f.rows(ball)[1];row.Activated:Fire();f.drain()
    check(ball.Value=='WaterId' and ball.control.Label.Text=='Água','native selection passes the real ID rather than display text')
    f.query('ballsearch','%%%')
    check(captions(f,ball)=='No matches','search is literal with a visible empty-result row')
    f.rows(ball)[1].Activated:Fire();f.drain()
    check(ball.Value=='WaterId' and ball.control.Label.Text=='Água','empty-result row cannot clear a chosen item')
    ball:SetValue('ClassicBall');f.drain()
    check(ball.Value=='ClassicBall' and ball.control.Value=='ClassicBall' and ball.control.Label.Text=='Classic','profile/API selection can change while the filter has no matches')
    f.query('ballsearch','classicball');check(captions(f,ball)=='Classic','internal IDs remain searchable too')
    f.query('ballsearch','');check(#f.rows(ball)==4,'clear search restores current catalog')
    f.query('randomballsearch','beach');f.rows(pool)[1].Activated:Fire();f.drain()
    check(pool.Value.ClassicBall and not pool.Value.BeachBall,'filtered multi-select edits only the visible item')
    f.query('randomballsearch','unmatched');f.rows(pool)[1].Activated:Fire();f.drain()
    check(pool.Value.ClassicBall and not pool.Value['No matches'],'empty pool result does not erase hidden selected IDs')
    pool:SetValue({ClassicBall=true,CoconutBall=true});f.drain()
    check(pool.control.Value.CoconutBall and pool.Value.ClassicBall,'hidden API pool updates remain in sync with the native selector')
    f.query('jerseysearch','tuxedo');check(captions(f,jersey)=='Dragon Tuxedo Jersey','jersey filters by the displayed name')
    f.query('cardsearch','content creator');check(captions(f,card)=='Content Creator','player cards use the same search behavior')
    local saved=c.config.serialize()
    check(saved.options.ballskinselect=='ClassicBall' and saved.options.randomballpool.ClassicBall and saved.options.randomballpool.CoconutBall,'profiles keep exact native identities')
    check(saved.options.ballsearch==nil and saved.options.randomballsearch==nil and saved.options.jerseysearch==nil,'temporary queries stay out of saved profiles')
    check(not c.ui.toggles.autoapplyball.Value and not c.ui.toggles.randomball.Value and not c.ui.toggles.autoapplyjersey.Value,'typing/selecting never turns on visual automation')
    local native=ball.control.Native
    f.query('ballsearch','classic');local after=ball.control.Native
    f.query('ballsearch','classic');check(ball.control.Native==after,'unchanged results do not rebuild controls on repeated input')
    check(after~=native,'changed filter uses the current native dropdown constructor')
    c.unload();f.drain()
end
do
    local f=require('./support/test_fixture')();local c=require('./support/test_feature_fixture')(f)
    local ready;c.items.onReady=function(callback)ready=callback end
    require('../luau/features/visual_selector')(f.runtime)(c,c.ui.group('Visuals','Ball','Left'),'testselect',
        {values={'ClassicBall'},searchId='testsearch'})
    local before=#f.events;c.unloaded=true;ready()
    check(#f.events==before,'late item discovery cannot rebuild UI belonging to an unloaded hub')
    c.maid:Clean()
end
print('VISUAL_SEARCH_V88_CHECKS',checks,'MISMATCH',0)
