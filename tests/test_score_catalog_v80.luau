local fixture=require('./support/test_fixture')
local context=require('./support/test_feature_fixture')
local setup=require('./support/score_catalog_fixture')
local create=require('../luau/features/score_catalog')
local checks=0
local function check(value,message)checks+=1;assert(value,message)end
local function world(definitions)
    local f=fixture();local c=context(f);setup(f,c,definitions);local a=create(f.runtime)(c);f.flushCatalog();return f,c,a
end
do
    local f,c,a=world({{id='HakkaScoreEffect',name='Get Hacked'},{id='DynamiteScoreEffect',name='Season 20 Pro'},
        {id='CommaScoreEffect',name='Pop, Pop'},{id='LiteralScoreEffect',name='100% [Fun]'},{id='MarkupScoreEffect',name='<b>Blue Wave</b>'}})
    check(a.ready and #a.ids==7,'all valid metadata plus two ground presets')
    check(a.name('HakkaScoreEffect')=='Get Hacked' and a.name('DynamiteScoreEffect')=='Season 20 Pro','native display names are authoritative')
    check(a.name('MarkupScoreEffect')=='Blue Wave','rich text is presented as plain text')
    check(a.search(' GET HACKED ')[1]=='HakkaScoreEffect' and a.search('hakka')[1]=='HakkaScoreEffect','search display name or legacy ID')
    check(a.search('% [')[1]=='LiteralScoreEffect','literal punctuation search')
    local balls=c.items.lists.Ball
    check(c.items.lists.ScoreEffect[1]=='LiteralScoreEffect' and c.items.lists.Ball==balls,'only score kind is reordered')
    local count=0;for _,e in f.events do if e[1]=='require' and e[2]=='HakkaScoreEffect'then count+=1 end end
    a.refresh();f.flushCatalog()
    local after=0;for _,e in f.events do if e[1]=='require' and e[2]=='HakkaScoreEffect'then after+=1 end end
    check(count==1 and after==count,'successful requires cached across refresh')
    local new=f.addScoreDefinition('LateScoreEffect','A New Effect');f.catalogEntities.ChildAdded:Fire(new);f.flushCatalog()
    check(a.byId.LateScoreEffect and table.find(a.ids,'LateScoreEffect')<table.find(a.ids,'MarkupScoreEffect'),'late definitions added and sorted by visible name')
    new.moduleValue.DisplayName='Z New Effect';a.refresh();f.flushCatalog()
    check(a.name('LateScoreEffect')=='Z New Effect','metadata rename keeps the item ID')
    new.Parent=nil;f.catalogEntities.ChildRemoved:Fire(new);f.flushCatalog()
    check(a.byId.LateScoreEffect==nil,'removed metadata no longer offered')
    c.maid:Clean();local revision=a.revision;f.catalogEntities.ChildAdded:Fire(f.addScoreDefinition('AfterUnload','No'));f.flushCatalog()
    check(a.revision==revision,'unload disconnects discovery')
end
do
    local f,c,a=world({{id='HakkaScoreEffect',name='Get Hacked',fail=true}})
    check(not a.byId.HakkaScoreEffect and a.pending==1 and #f.pending==1,'failure isolated and retry scheduled')
    local delayed=f.pending[1];local m=f.catalogEntities:FindFirstChild('HakkaScoreEffect');m.requireError=nil
    local handler=f.instance('Handler','ModuleScript',m);f.catalogEntities.DescendantAdded:Fire(handler);f.flushCatalog()
    check(delayed.cancelled and a.byId.HakkaScoreEffect and a.pending==0,'late dependency retries without restarting hub')
    c.maid:Clean()
end
do
    local f,c,a=world({{id='RetryScoreEffect',name='Recovered',fail=true}})
    local m=f.catalogEntities:FindFirstChild('RetryScoreEffect');m.requireError=nil
    local delayed=table.remove(f.pending,1);delayed.callback();f.flushCatalog()
    check(a.byId.RetryScoreEffect and a.pending==0,'backoff recovers external dependencies without a tree event')
    c.maid:Clean()
end
do
    local f=fixture();local c=context(f)
    local a=create(f.runtime)(c)
    -- Set up only the fixture drain helper, then remove the as-yet-unreplicated subtree.
    setup(f,c,{});local content=c.S.ReplicatedStorage:FindFirstChild('Content');content.Parent=nil
    f.flushCatalog();check(#a.ids==2 and not a.ready,'waiting for catalog is explicit')
    content.Parent=c.S.ReplicatedStorage;f.addScoreDefinition('LateScoreEffect','Late Name')
    c.S.ReplicatedStorage.ChildAdded:Fire(content);f.flushCatalog()
    check(a.ready and a.byId.LateScoreEffect,'whole late catalog discovered')
    c.maid:Clean()
end
do
    local f,c,a=world({'ValidScoreEffect'})
    local assets=f.instance('Assets','Folder',c.S.ReplicatedStorage);local scores=f.instance('ScoreEffect','Folder',assets)
    f.instance('FishExplosionScoreEffect','ModuleScript',scores);f.instance('SnowMeteorsScoreEffect','Folder',scores)
    a.refresh();f.flushCatalog()
    check(#a.ids==3 and not a.byId.FishExplosionScoreEffect and not a.byId.SnowMeteorsScoreEffect,'assets without an item definition are not selectable')
    c.maid:Clean()
end
do
    local f,c,a=world({{id='BrokenScoreEffect',fail=true}})
    local delayed=f.pending[1];local revision=a.revision;c.maid:Clean();delayed.callback();f.flushCatalog()
    check(delayed.cancelled and a.revision==revision,'unload cancels retries and ignores queued callbacks')
end
do
    local f,c,a=world({'ValidScoreEffect'})
    local refreshed=0;c.inventory.want={ScoreEffect=true};c.inventory.refresh=function()refreshed+=1 end
    c.items.lists.ScoreEffect={'InvalidAssetOnly'};local revision=a.revision
    a.refresh();f.flushCatalog()
    check(#c.items.lists.ScoreEffect==3 and refreshed==1 and a.revision==revision,'late generic scan is corrected in inventory even without a label change')
    local node=f.catalogEntities:FindFirstChild('ValidScoreEffect')
    for _=1,100 do f.catalogEntities.ChildAdded:Fire(node)end
    check(#f.pending==1,'event bursts coalesce into one refresh')
    f.flushCatalog();c.maid:Clean()
end
do
    local f,c,a=world({})
    f.catalogEntities.Parent=nil
    f.catalogItem.moduleValue={Type={ScoreEffect='NativeScore'},GetAllFromType=function(_,kind)
        assert(kind=='NativeScore');return {{Id='RegistryOnly',Type='NativeScore',DisplayName='API Effect'}}
    end}
    -- Replace the root so the native registry reference is deliberately refreshed.
    local old=f.catalogItem;old.Parent=nil
    local new=f.instance('Item','ModuleScript',nil)
    new.Parent=c.S.ReplicatedStorage.Content;new.moduleValue=old.moduleValue
    c.S.ReplicatedStorage.Content.ChildAdded:Fire(new);f.flushCatalog()
    check(a.ready and a.byId.RegistryOnly and a.name('RegistryOnly')=='API Effect','native API and enum support a registry without exposed entity instances')
    c.maid:Clean()
end
do
    local f=fixture();local c=context(f);local definitions={}
    for i=1,60 do definitions[#definitions+1]='Effect'..i end
    setup(f,c,definitions);require('./support/test_async_fixture')(f)
    local before=table.concat(c.items.lists.ScoreEffect,',');local a=create(f.runtime)(c)
    f.drain();check(#a.ids==0,'large catalog scan yields instead of blocking the frame')
    c.maid:Clean();f.drain()
    check(a.revision==0 and table.concat(c.items.lists.ScoreEffect,',')==before,'unload during a yielding scan cannot mutate inventory afterward')
end
print('SCORE_CATALOG_V80_CHECKS',checks,'MISMATCH',0)
