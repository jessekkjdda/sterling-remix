local world=require('./support/auto_spin_fixture')
local checks=0
local function check(v,m) assert(v,m);checks+=1 end
local f,c=world();local catalog=f.api.catalog
check(catalog.refresh() and #catalog.labels==4,'live registry includes Common through Secret and excludes Ultra/Evo')
check(catalog.entries[1].rarity=='Common' and catalog.entries[#catalog.entries].rarity=='Secret','rarities are ordered Common to Secret')
check(#catalog.search('SECRET')==1 and catalog.search('secret')[1]:find('Secret Ace',1,true),'search is case-insensitive')
check(catalog.targets({[catalog.byId.B.label]=true,[catalog.byId.S.label]=true}).S,'multiple labels resolve to distinct canonical IDs')
f.styles.New={Id='New',DisplayName='Saturday New',Rarity=4};f.available.New=true
catalog.refresh();check(catalog.byId.New and #catalog.labels==5,'new game styles appear without changing a hard-coded list')
f.styles.Dup={Id='Dup',DisplayName='Saturday New',Rarity=4};f.available.Dup=true
catalog.refresh();check(catalog.byId.New.label~=catalog.byId.Dup.label,'duplicate display names remain separately selectable')
f.available.New=false;catalog.refresh();check(not catalog.byId.New,'inactive styles leave the available list')
f.registry.GetActiveIds=nil;catalog.refresh();check(not catalog.byId.New and catalog.byId.B,'registry fallback respects the game active predicate')
f.select({'B','S'});f.fire('dataautosearch','Beta')
check(#c.ui.options.dataautotargets.values==1,'native search field filters the target list')
check(catalog.targets(c.ui.options.dataautotargets.Value).S,'filtering does not remove hidden selected targets')
c.maid:Clean()
print('STYLE_CATALOG_V68_CHECKS',checks,'MISMATCH',0)
