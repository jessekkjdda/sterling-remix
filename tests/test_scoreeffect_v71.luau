local fixture=require('./support/score_fixture')
local initialize=require('../luau/features/scoreeffect')
local checks=0
local function check(value,message) assert(value,message);checks+=1 end
local function world(ready) local f,c=fixture(ready);initialize(f.runtime)(c);f.flushCatalog();return f,c end
do
    local f,c=world();local payload=f.payload()
    check(f.native.play==f.originalPlay,'disabled changer leaves the native function intact')
    f.native.play(payload);check(f.played[1]==payload,'equipped effect is unchanged while disabled')
    f.fire('effectselect','BetaScoreEffect');f.fire('scoreeffect',true)
    local a,b,extra=f.native.play(payload,42)
    check(#f.played==2 and f.synthetic==0,'one native play per score, without a synthetic remote event')
    local replacement=f.played[2]
    check(replacement~=payload and replacement.ScoreEffect=='BetaScoreEffect','chosen effect replaces rather than layers onto the equipped effect')
    check(payload.ScoreEffect=='EquippedScoreEffect' and not payload.IsHardHit,'original payload is not mutated')
    for _,key in ipairs({'Position','Character','Normal','Ball','Duration','EffectDuration','Extra','IsOutOfBounds'}) do
        check(replacement[key]==payload[key],'native field retained: '..key)
    end
    check(a==f.returned and b=='original-return' and extra==42,'native return values and extra arguments survive the wrapper')
    f.fire('scoreeffect',false)
    check(f.native.play==f.originalPlay,'disabling restores the actual prior renderer')
    local changed=f.payload('NewlyEquippedScoreEffect');f.native.play(changed)
    check(f.played[#f.played]==changed,'latest equipped effect resumes; no stale equipment snapshot')
    c.maid:Clean()
end
for _,kind in ipairs({'other','out','unknown_bounds','replay','preview','no_character'}) do
    local f,c=world();f.fire('effectselect','BetaScoreEffect');f.fire('scoreeffect',true)
    local payload=f.payload()
    if kind=='other' then payload.Character=f.other elseif kind=='out' then payload.IsOutOfBounds=true
    elseif kind=='unknown_bounds' then payload.IsOutOfBounds=nil elseif kind=='replay' then payload.IsReplay=true
    elseif kind=='preview' then payload.IsPreview=true else payload.Character=nil end
    f.native.play(payload)
    check(f.played[1]==payload and f.synthetic==0,'unrelated native rendering passes through: '..kind)
    c.maid:Clean()
end
for _,effect in ipairs({'GroundHit1','GroundHit2','AlphaScoreEffect'}) do
    local f,c=world();f.fire('effectselect',effect);f.fire('scoreeffect',true);f.native.play(f.payload())
    local payload=f.played[1]
    check(payload.IsHardHit==(effect~='GroundHit1'),'normal/hard ground effect remains native: '..effect)
    check(payload.ScoreEffect==(effect=='AlphaScoreEffect' and effect or nil),'ground effects do not also request an equipped item')
    c.maid:Clean()
end
do
    local f,c=world()
    check(table.concat(f.values('effectselect'),',')=='100%ScoreEffect,AlphaScoreEffect,alphaScoreEffect,BetaScoreEffect,GroundHit1,GroundHit2,zetaScoreEffect','names are deduplicated and alphabetical ignoring case')
    check(c.items.lists.ScoreEffect==f.originalScoreList and #c.items.lists.ScoreEffect==7,'catalog preserves the shared ID-list identity while deduplicating')
    f.fire('effectselect','zetaScoreEffect');f.fire('randomeffectpool',{zetaScoreEffect=true,BetaScoreEffect=true})
    f.fire('effectsearch',' ALPHA ')
    check(table.concat(f.values('effectselect'),',')=='AlphaScoreEffect,alphaScoreEffect','search ignores case and trims edge spaces')
    check(table.concat(f.values('randomeffectpool'),',')=='AlphaScoreEffect,alphaScoreEffect','random pool follows the same alphabetical filter')
    check(f.control('effectselect').Value=='zetaScoreEffect' and f.control('randomeffectpool').Value.zetaScoreEffect,'filtering retains selected hidden effects')
    check(f.control('randomeffectpool').config.preserveSelection,'native multi-select retains hidden pool choices on clicks')
    f.fire('effectsearch','%');check(#f.values('effectselect')==1 and f.values('effectselect')[1]=='100%ScoreEffect','search uses literal text, not Lua patterns')
    f.fire('effectsearch','[');check(#f.values('effectselect')==0,'no-match and pattern characters are safe')
    f.fire('effectsearch','');check(#f.values('effectselect')==7,'clearing search restores the whole list')
    for _,module in f.catalogEntities:GetChildren()do module.Parent=nil end
    for _,id in {'ZebraScoreEffect','appleScoreEffect','BetaScoreEffect'}do f.addScoreDefinition(id)end
    f.itemReady();f.flushCatalog()
    check(table.concat(f.values('effectselect'),',')=='appleScoreEffect,BetaScoreEffect,GroundHit1,GroundHit2,ZebraScoreEffect','late catalog readiness reapplies alphabetical ordering and retains ground presets')
    check(f.control('effectselect').Value=='zetaScoreEffect','catalog refresh does not replace the current selection')
    check(f.control('effectsearch').config.noSave and not c.ui.options.effectsearch,'temporary search is not saved as a configuration option')
    c.maid:Clean()
end
do
    local f,c=world();f.fire('effectselect','AlphaScoreEffect');f.fire('randomeffectpool',{zetaScoreEffect=true})
    f.fire('effectsearch','alpha');f.fire('randomeffect',true);f.native.play(f.payload())
    check(#f.played==1 and f.played[1].ScoreEffect=='zetaScoreEffect','random selection uses the full pool even while search hides it')
    f.fire('scoreeffect',true);f.fire('randomeffect',false);f.native.play(f.payload())
    check(f.played[2].ScoreEffect=='AlphaScoreEffect','turning off random keeps the chosen non-random changer active')
    f.fire('scoreeffect',false);check(f.native.play==f.originalPlay,'both controls off restore the native renderer')
    c.maid:Clean()
end
do
    local f,c=world();f.fire('scoreeffect',true);local oldWrapper=f.native.play
    local external=function(...) return oldWrapper(...) end;f.native.play=external
    f.fire('scoreeffect',false);check(f.native.play==external,'disable does not overwrite a newer external wrapper')
    local payload=f.payload();f.native.play(payload);check(f.played[1]==payload,'detached wrapper becomes a harmless pass-through')
    f.fire('effectselect','BetaScoreEffect');f.fire('scoreeffect',true);f.native.play(payload)
    check(#f.played==2 and f.played[2].ScoreEffect=='BetaScoreEffect','reactivation through an external wrapper still renders only once')
    c.maid:Clean();check(f.native.play==external,'unload restores the last renderer without clobbering another owner')
end
do
    local f,c=world(false);f.fire('scoreeffect',true)
    check(#f.pending==1 and f.native.play==f.originalPlay,'late native handler is retried without a scene or frame scan')
    f.nativeScript.Parent=f.nativeParent;local pending=table.remove(f.pending,1);pending.callback()
    check(f.native.play~=f.originalPlay,'late handler is attached once ready')
    c.maid:Clean();check(f.native.play==f.originalPlay,'unload restores a late-loaded handler')
end
do
    local f,c=world(false);f.fire('scoreeffect',true);local pending=f.pending[1]
    f.fire('scoreeffect',false);f.nativeScript.Parent=f.nativeParent;pending.callback()
    check(pending.cancelled and f.native.play==f.originalPlay,'disabled generation cannot attach a delayed wrapper')
    c.maid:Clean()
end
print('SCOREEFFECT_V71_CHECKS',checks,'MISMATCH',0)
