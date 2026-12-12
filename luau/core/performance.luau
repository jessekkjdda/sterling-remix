-- Shared, bounded sampling. Network statistics are read at most twice per second.
local shared=setmetatable({},{__mode='k'})
return function(runtime)
    local key=runtime.game
    if shared[key] then return shared[key] end
    local api={fps=0,frameTime=1/60,rtt=0,jitter=0,networkValid=false,networkSource='unavailable'}
    local frames,lastFrame,nextNetwork=0,runtime.os.clock(),0
    local stats,player
    local function finite(value) return type(value)=='number' and value==value and math.abs(value)<math.huge end
    function api.frame(delta)
        frames+=1
        if finite(delta) and delta>0 and delta<1 then api.frameTime=api.frameTime*.8+delta*.2 end
        local now=runtime.os.clock();local elapsed=now-lastFrame
        if elapsed>=.5 then api.fps=math.floor(frames/elapsed+.5);frames=0;lastFrame=now end
    end
    function api.network()
        local now=runtime.os.clock()
        if now<nextNetwork then return api.rtt,api.jitter,api.networkValid end
        nextNetwork=now+.5
        local ok,value=pcall(function()
            stats=stats or runtime.game:GetService('Stats')
            return stats.Network.ServerStatsItem['Data Ping']:GetValue()/1000
        end)
        local source='Data Ping'
        if not ok or not finite(value) or value<0 or value>5 then
            ok,value=pcall(function()
                player=player or runtime.game:GetService('Players').LocalPlayer
                return player:GetNetworkPing()*2
            end)
            source='GetNetworkPing estimate'
        end
        if ok and finite(value) and value>=0 and value<=5 then
            if api.networkValid then api.jitter=api.jitter*.75+math.abs(value-api.rtt)*.25 end
            api.rtt=value;api.networkValid=true;api.networkSource=source
        end
        return api.rtt,api.jitter,api.networkValid
    end
    function api.lead(delta,duration)
        local rtt,jitter,valid=api.network()
        local step=finite(delta) and delta>0 and math.clamp(delta,1/240,.1) or api.frameTime
        duration=finite(duration) and duration>0 and duration or .3
        -- Budget observed-state age plus delivery and a frame margin. This is not
        -- a promise of exact one-way latency, and never lengthens the native action.
        local maximum=math.max(.01,math.min(.25,duration*.65,duration-math.max(.05,step)))
        return math.min(maximum,math.max(.04,(valid and rtt or 0)+2*jitter+step*1.5+.02))
    end
    function api.snapshot()
        api.network()
        return {fps=api.fps,frame_ms=api.frameTime*1000,ping_ms=api.rtt*1000,jitter_ms=api.jitter*1000,
            network_available=api.networkValid,network_source=api.networkSource}
    end
    shared[key]=api;return api
end
