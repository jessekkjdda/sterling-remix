local createBallHitbox=require('./ball_hitbox')
return function(runtime)
    return function(context)
        local ui=context.ui
        local controller=createBallHitbox(runtime)(context)
        local palette={}
        for _,entry in {{'Invisible',255,255,255,1},{'White',255,255,255,.3},{'Green',0,255,0,.3},{'Blue',0,0,255,.3},
            {'Red',255,0,0,.3},{'Yellow',255,255,0,.3},{'Purple',128,0,128,.3},{'Orange',255,165,0,.3},{'Pink',255,105,180,.3}}do
            palette[entry[1]]={runtime.Color3.fromRGB(entry[2],entry[3],entry[4]),entry[5]}
        end
        local radius,color=5,'Blue'
        local function restyle()
            local value=palette[color] or palette.Blue;controller.SetStyle(radius,value[1],value[2])
        end
        local group=ui.group('Main','Hitbox Settings','Right')
        local toggle=group:AddToggle('hitboxenable',{text='Enable Hitbox',tip='Keep the helper centered on the native ball',default=false,
            callback=function(value)controller.SetEnabled(value)end})
        group:AddSlider('hitboxsize',{text='Hitbox Size',tip='Reach in studs, the server refuses anything past 20',default=5,min=0,max=20,step=.1,
            callback=function(value)radius=value;restyle()end})
        group:AddDropdown('hitboxcolor',{text='Hitbox Color',values={'Invisible','White','Green','Blue','Red','Yellow','Purple','Orange','Pink'},default='Blue',
            callback=function(value)color=value;restyle()end})
        group:AddButton({text='Remove Hitboxes',label='Remove Hitboxes',callback=function()toggle:SetValue(false)end})
    end
end
