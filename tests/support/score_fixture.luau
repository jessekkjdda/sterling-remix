-- Authored native score-rendering contract; no extracted game source here.
return function(ready)
    local f=require('./test_fixture')()
    local c=require('./test_feature_fixture')(f)
    require('./test_physics_fixture')(f,c)
    local r=f.runtime
    c.LP.Character=f.makeCharacter(c.LP.Name)
    f.other=f.makeCharacter('OtherPlayer')
    c.items.lists.ScoreEffect={'zetaScoreEffect','alphaScoreEffect','BetaScoreEffect','AlphaScoreEffect',
        'GroundHit2','GroundHit1','alphaScoreEffect','100%ScoreEffect'}
    f.originalNames=table.clone(c.items.lists.ScoreEffect)
    f.originalScoreList=c.items.lists.ScoreEffect
    require('./score_catalog_fixture')(f,c,f.originalNames)
    local node=c.S.ReplicatedFirst
    for _,name in ipairs({'Controllers','GameController','Effects','Registry'}) do node=f.instance(name,'Folder',node) end
    f.nativeParent=node;local parent=node;if ready==false then parent=nil end
    f.nativeScript=f.instance('HitGround','ModuleScript',parent)
    f.played={};f.synthetic=0;f.returned={}
    f.originalPlay=function(payload,...)
        f.played[#f.played+1]=payload
        return f.returned,'original-return',...
    end
    f.native={play=f.originalPlay};f.nativeScript.moduleValue=f.native
    c.env.firesignal=function() f.synthetic+=1 end
    c.inventory.painter=function(kind,callback) c.inventory.painters[kind]=callback end
    function f.payload(effect,character)
        return {Position=r.Vector3.new(1,0,-5),IsHardHit=false,IsOutOfBounds=false,Duration=2,
            ScoreEffect=effect or 'EquippedScoreEffect',Character=character or c.LP.Character,
            Normal=r.Vector3.new(0,1,0),Ball={},EffectDuration=7,Extra='untouched'}
    end
    function f.control(id)
        for _,control in ipairs(f.controls) do if control.Id==id then return control end end
        error('Missing control '..id)
    end
    function f.fire(id,value) f.control(id):fire(value) end
    function f.values(id) local control=f.control(id);return control.values or control.config.values end
    return f,c
end
