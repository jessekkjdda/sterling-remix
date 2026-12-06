-- Deterministic cooperative scheduler; a wait yields only inside managed tasks.
return function(f)
    local task=f.runtime.task
    local active={}
    local wait=task.wait
    task.wait=function(delay)
        local result=wait(delay)
        if active[coroutine.running()] then coroutine.yield(result) end
        return result
    end
    f.drain=function(limit)
        local pending=f.pending;f.pending={}
        for index,entry in pending do
            if entry.cancelled then continue end
            if index>(limit or #pending) then f.pending[#f.pending+1]=entry;continue end
            if not entry.thread then entry.thread=coroutine.create(entry.callback);active[entry.thread]=true end
            local ok,delay=coroutine.resume(entry.thread,table.unpack(entry.args,1,entry.args.n))
            if not ok then active[entry.thread]=nil;error(delay,0) end
            if coroutine.status(entry.thread)=='suspended' then
                entry.kind='resume';entry.delay=delay;entry.args=table.pack();f.pending[#f.pending+1]=entry
            else active[entry.thread]=nil end
        end
    end
    return f
end
