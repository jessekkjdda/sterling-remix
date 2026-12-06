-- Explicit dependencies for inspecting feature bodies, without a live game.
return function(f)
    require('./test_gui_fixture')(f)
    local runtime=f.runtime
    runtime.workspace=f.instance('Workspace','Workspace',runtime.game)
    f.services.Workspace=runtime.workspace
    runtime.workspace.CurrentCamera=f.instance('Camera','Camera',runtime.workspace)
    runtime.shared={}
    runtime.game.PlaceId=123;runtime.game.JobId='fixture-job'
    local Maid=require('../../luau/core/maid')(runtime)
    local env=require('../../luau/core/env')(runtime)
    local context={S=env.S,env=env,LP=f.services.Players.LocalPlayer,Maid=Maid,maid=Maid.new(),tag='fixture',session={}}
    context.util=require('../../luau/core/util')(runtime)
    context.unload=function() f.record('unload');context.unloaded=true end
    local ui={toggles={},options={},categories={},categoryList={},tabs={},window={}}
    context.ui=ui
    f.controls={};f.controllers={};f.remotes={}
    function ui.registerNotify(id,label) f.record('registerNotify',id,label);ui.categories[id]=label;ui.categoryList[#ui.categoryList+1]={id=id,label=label} end
    function ui.notify(...) f.record('notify',...) end
    for _,name in {'SetScale','SetMenuKey','SetVisible','Toggle','Destroy'} do ui.window[name]=function(_,...) f.record('window.'..name,...) end end
    function ui.group(tab,name,side)
        f.record('group',tab,name,side)
        local group={}
        for _,kind in {'Toggle','Slider','Dropdown','Input','ColorPicker','Keybind'} do
            group['Add'..kind]=function(_,id,cfg)
                f.record('Add'..kind,id,cfg)
                local option={Id=id,Value=cfg.default,_listeners={},config=cfg,kind=kind}
                if kind=='Toggle' then option.Value=cfg.default==true end
                function option:OnChanged(callback) self._listeners[#self._listeners+1]=callback;return self end
                function option:SetValue(value,silent)
                    self.Value=value;f.record('SetValue',id,value,silent)
                    if not silent then
                        if cfg.callback then runtime.task.spawn(cfg.callback,value) end
                        for _,cb in self._listeners do runtime.task.spawn(cb,value) end
                    end
                end
                function option:GetValue() return self.Value end
                function option:SetValues(values) f.record('SetValues',id,values);self.values=values end
                function option:fire(value) self.Value=value;if cfg.callback then return cfg.callback(value) end end
                f.controls[#f.controls+1]=option
                if not cfg.noSave then (kind=='Toggle' and ui.toggles or ui.options)[id]=option end
                return option
            end
        end
        function group:AddButton(cfg)
            f.record('AddButton',cfg);local button={config=cfg,kind='Button'};f.controls[#f.controls+1]=button
            return button
        end
        function group:AddLabel(text)
            f.record('AddLabel',text)
            return {Set=function(_,value) f.record('Label.Set',value) end}
        end
        return group
    end
    context.knit={controller=function(name) f.record('controller',name);return f.controllers[name] end,
        remote=function(service,kind,name) f.record('remote',service,kind,name);return f.remotes[service..'/'..kind..'/'..name] end,
        service=function(name) f.record('service',name);return nil end}
    context.hooks={add=function(object,method,callback) f.record('hooks.add',object,method,callback);return function() f.record('hook.remove') end end}
    context.items={lists={Ball={'Default','Blue'},Jersey={'Default','Red'},ScoreEffect={'Default','Fire'},PlayerCard={'Default','Ace'}},kindOf={}}
    function context.items.onReady(callback) f.record('items.onReady',callback);f.itemReady=callback end
    context.inventory={realEquipped={},want={},painters={}}
    for _,name in {'mark','unlock','painter','refresh'} do context.inventory[name]=function(...) f.record('inventory.'..name,...) end end
    context.TextWatch=require('../../luau/core/textwatch')(runtime)(context)
    context.roster={others=function() f.record('roster.others');return {} end,parts=function() return nil end}
    context.floatbtn={new=function(config)
        f.record('floatbtn.new',config)
        return {button=f.instance('FloatButton','TextButton'),SetVisible=function(_,value) f.record('floatbtn.SetVisible',value) end,
            Toggle=function() f.record('floatbtn.Toggle') end,Destroy=function() f.record('floatbtn.Destroy') end}
    end}
    context.config={folder='FalseHub',available=function() return false end}
    local run=env.S.RunService
    run.Heartbeat=f.signal('RunService.Heartbeat');run.RenderStepped=f.signal('RunService.RenderStepped');run.Stepped=f.signal('RunService.Stepped')
    return context
end
