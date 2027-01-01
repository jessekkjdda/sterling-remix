-- Shared ownership of AutoRotate. The original value belongs to the humanoid,
-- not to whichever feature happened to observe another feature's temporary lock.
return function(context)
    if context.rotation then return context.rotation end
    local rotation={humanoids={}}
    local function refresh(entry,touched,keepHeading)
        local winner
        for claim in pairs(entry.claims) do
            if claim.active and (not winner or claim.priority>winner.priority) then winner=claim end
        end
        local previous=entry.winner;entry.winner=winner
        if entry.humanoid.Parent then
            if winner then entry.humanoid.AutoRotate=false else entry.humanoid.AutoRotate=entry.original end
        end
        if not keepHeading and winner and winner.orient and (winner~=previous or winner==touched) then winner.orient() end
    end
    function rotation:capture(humanoid,baseline)
        local entry=self.humanoids[humanoid]
        if not entry then
            local original=humanoid.AutoRotate
            if type(baseline)=='boolean'then original=baseline end
            entry={humanoid=humanoid,original=original,claims={}}
            self.humanoids[humanoid]=entry
        end
        local claim={humanoid=humanoid,active=false,released=false,priority=0}
        entry.claims[claim]=true
        function claim:hold(priority,orient)
            if self.released then return end
            self.active=true;self.priority=priority
            if orient then self.orient=orient end
            refresh(entry,orient and self or nil)
        end
        function claim:suspend()
            if self.released then return end
            self.active=false;self.orient=nil
            refresh(entry)
        end
        function claim:release(keepHeading)
            if self.released then return end
            self.released=true;entry.claims[self]=nil
            -- A completed one-shot body turn must not replay an old, preempted camera turn.
            refresh(entry,nil,keepHeading==true)
            if next(entry.claims)==nil then rotation.humanoids[humanoid]=nil end
        end
        return claim
    end
    context.rotation=rotation
    return rotation
end
