-- Search changes only visible choices; selections and callbacks continue to use native item IDs.
local isMobile=require('../ui/mobile_device')
return function(runtime)
    return function(context,group,id,config)
        local items=context.items
        local query=''
        local selected
        local values=config.values or {}
        local folds={['á']='a',['à']='a',['ã']='a',['â']='a',['ä']='a',['Á']='a',['À']='a',['Ã']='a',['Â']='a',['Ä']='a',
            ['é']='e',['è']='e',['ê']='e',['ë']='e',['É']='e',['È']='e',['Ê']='e',['Ë']='e',
            ['í']='i',['ì']='i',['î']='i',['ï']='i',['Í']='i',['Ì']='i',['Î']='i',['Ï']='i',
            ['ó']='o',['ò']='o',['õ']='o',['ô']='o',['ö']='o',['Ó']='o',['Ò']='o',['Õ']='o',['Ô']='o',['Ö']='o',
            ['ú']='u',['ù']='u',['û']='u',['ü']='u',['Ú']='u',['Ù']='u',['Û']='u',['Ü']='u',['ç']='c',['Ç']='c'}
        local function normalize(value)
            value=string.lower(tostring(value or ''):gsub('<.->',''))
            for from,to in pairs(folds)do value=value:gsub(from,to)end
            return value:match('^%s*(.-)%s*$')
        end
        local function label(value)
            if type(items.name)=='function'then return items.name(value)end
            return tostring(value)
        end
        local ordered,keys={},{}
        local function rebuild()
            ordered=table.clone(values);table.clear(keys)
            for _,value in ipairs(ordered)do keys[value]={name=normalize(label(value)),id=normalize(value)}end
            table.sort(ordered,function(a,b)
                local x,y=keys[a].name,keys[b].name
                return x==y and tostring(a)<tostring(b)or x<y
            end)
        end
        local function filtered()
            local result={}
            for _,value in ipairs(ordered)do
                local key=keys[value]
                if query=='' or key.name:find(query,1,true)or key.id:find(query,1,true)then result[#result+1]=value end
            end
            return result
        end
        rebuild()
        group:AddInput(config.searchId,{text=config.searchText or 'Search by name',placeholder='Item name',default='',noSave=true,live=true,
            height=isMobile(runtime) and 28 or 24,callback=function(value)
                if context.unloaded then return end
                query=normalize(value);if selected then selected:SetValues(filtered())end
            end})
        local options=table.clone(config);options.searchId=nil;options.searchText=nil
        options.values=filtered();options.formatLabel=label;options.stableOptions=true;options.scrollbar=true
        options.touchSafe=true;options.preserveSelection=true;options.maxOptions=5;options.rowHeight=isMobile(runtime) and 32 or 24
        options.placeholder=config.multi and 'All items' or 'Select an item';options.emptyText='No matches'
        selected=group:AddDropdown(id,options)
        items.onReady(function()if context.unloaded then return end;rebuild();selected:SetValues(filtered())end)
        return selected
    end
end
