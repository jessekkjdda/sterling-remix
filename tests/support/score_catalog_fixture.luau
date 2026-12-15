-- Synthetic metadata; no extracted game code is executed.
return function(f,c,definitions)
    local storage=c.S.ReplicatedStorage
    local content=storage:FindFirstChild('Content') or f.instance('Content','Folder',storage)
    local item=content:FindFirstChild('Item') or f.instance('Item','ModuleScript',content)
    item.moduleValue={Type={ScoreEffect='ScoreEffect'}}
    local entities=item:FindFirstChild('Entities') or f.instance('Entities','Folder',item)
    f.catalogItem=item;f.catalogEntities=entities
    function f.addScoreDefinition(id,label,fail)
        local module=f.instance(id,'ModuleScript',entities)
        module.moduleValue={Type='ScoreEffect',Id=id,DisplayName=label or id}
        if fail then module.requireError='declared dependency missing' end
        return module
    end
    for _,entry in definitions or {}do
        if type(entry)=='string'then f.addScoreDefinition(entry)else f.addScoreDefinition(entry.id,entry.name,entry.fail)end
    end
    function f.flushCatalog()
        for _=1,30 do
            local q=f.pending;f.pending={};local work=false
            for _,entry in q do
                if entry.cancelled then continue end
                if entry.kind=='delay'then f.pending[#f.pending+1]=entry
                else work=true;entry.callback(table.unpack(entry.args,1,entry.args.n))end
            end
            if not work then return end
        end
        error('unbounded catalog work')
    end
    return item,entities
end
