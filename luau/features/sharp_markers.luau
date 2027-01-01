-- Two optional, non-collidable client markers. They never become game balls.
return function(runtime)
    return function(context)
        local api={};local folder;local entries={}
        function api.Hide()
            if folder then folder:Destroy();folder=nil end
            table.clear(entries)
        end
        function api.Show(targets,selected,sent,prefix)
            if not targets then api.Hide();return end
            prefix=prefix or 'Sharp'
            if not folder or not folder.Parent then
                api.Hide();folder=runtime.Instance.new('Folder');folder.Name=context.tag..'_SharpTargets';folder.Parent=context.S.Workspace
            end
            for _,target in ipairs(targets)do
                local entry=entries[target.lane]
                if not entry then
                    local part=runtime.Instance.new('Part');part.Name='Sharp'..target.lane
                    part.Shape=runtime.Enum.PartType.Ball;part.Size=runtime.Vector3.new(.5,.5,.5)
                    part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false;part.CastShadow=false
                    part.Material=runtime.Enum.Material.Neon;part.Parent=folder
                    local gui=runtime.Instance.new('BillboardGui');gui.Name='Label';gui.Size=runtime.UDim2.fromOffset(100,22)
                    gui.StudsOffset=runtime.Vector3.new(0,1.5,0);gui.AlwaysOnTop=true;gui.MaxDistance=180;gui.Parent=part
                    local text=runtime.Instance.new('TextLabel');text.BackgroundTransparency=1;text.Size=runtime.UDim2.fromScale(1,1)
                    text.Font=runtime.Enum.Font.GothamSemibold;text.TextSize=12;text.Text='Sharp '..target.lane;text.TextStrokeTransparency=.4;text.Parent=gui
                    entry={part=part,text=text};entries[target.lane]=entry
                end
                entry.part.Position=target.position
                local chosen=target.lane==selected
                local color=chosen and(sent and runtime.Color3.fromRGB(98,232,156)or runtime.Color3.fromRGB(255,201,105))or runtime.Color3.fromRGB(119,177,255)
                entry.text.Text=prefix..' '..target.lane..(chosen and(sent and ' | assisted'or ' | selected')or '')
                entry.part.Color=color;entry.part.Transparency=chosen and .1 or .35;entry.text.TextColor3=color
            end
        end
        context.maid:Give(api.Hide)
        return api
    end
end
