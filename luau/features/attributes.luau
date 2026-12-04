-- Attributes are a reversible feature; saved values are separate from its enable switch.
return function(runtime)
    return function(context)
        local ui,player=context.ui,context.LP
        local enabled=false
        local changed,original,desired={},{},{}
        local entries={{'divespeed','Dive Speed','0.95','Multiplier_DiveSpeed'},
            {'jumppower','Jump Power','1.1','Multiplier_JumpPower'},{'speed','Speed','0.85','Multiplier_Speed'}}
        local function restore(name)
            if changed[name] then player:SetAttribute(name,original[name]);changed[name]=nil;original[name]=nil end
        end
        local function apply(name,text)
            local number=tonumber(text)
            if not enabled or not number or number~=number or math.abs(number)==math.huge then restore(name);return end
            if not changed[name] then changed[name]=true;original[name]=player:GetAttribute(name) end
            player:SetAttribute(name,number)
        end
        local function setEnabled(value)
            enabled=value==true and not context.unloaded
            for _,entry in ipairs(entries) do apply(entry[4],desired[entry[4]]) end
        end
        local group=ui.group('Character','Attributes','Left')
        group:AddToggle('attributesenable',{text='Attributes',tip='Enable the edited multipliers; disabling restores the original values',default=false,callback=setEnabled})
        for _,entry in ipairs(entries) do
            group:AddInput(entry[1],{text=entry[2],default='',placeholder=entry[3],callback=function(value)
                desired[entry[4]]=value;apply(entry[4],value)
            end})
        end
        context.maid:Give(function() setEnabled(false) end)
    end
end
