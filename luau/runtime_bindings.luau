-- Real Roblox/executor globals. Local module imports are bundled separately;
-- runtime.require remains Roblox's require for the game's own ModuleScripts.
return function()
    return {
        game=game,workspace=workspace,task=task,os=os,math=math,debug=debug,_G=_G,
        typeof=typeof,getfenv=getfenv,getgenv=getgenv,require=require,
        Instance=Instance,Enum=Enum,Color3=Color3,ColorSequence=ColorSequence,
        NumberSequence=NumberSequence,NumberRange=NumberRange,CFrame=CFrame,
        Vector2=Vector2,Vector3=Vector3,UDim=UDim,UDim2=UDim2,TweenInfo=TweenInfo,
        settings=settings,tick=tick,warn=warn,print=print,loadstring=loadstring,readfile=readfile,appendfile=appendfile,
        gethui=gethui,firesignal=firesignal,queue_on_teleport=queue_on_teleport,syn=syn,
    }
end
