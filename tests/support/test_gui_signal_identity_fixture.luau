-- Separate wrappers may refer to one event; correctness must not depend on wrapper table identity.
return function(f)
 local create=f.runtime.Instance.new
 f.runtime.Instance.new=function(...)
  local item=create(...);local signals={}
  for key,value in pairs(item) do
   if type(value)=='table' and value.__kind=='RBXScriptSignal' then signals[key]=value;rawset(item,key,nil) end
  end
  local meta=table.clone(getmetatable(item) or {});local oldIndex=meta.__index
  meta.__index=function(self,key)
   local source=signals[key]
   if source then
    return {__kind='RBXScriptSignal',Connect=function(_,callback) return source:Connect(callback) end,
     Fire=function(_,...) return source:Fire(...) end,Wait=function() return source:Wait() end}
   end
   if type(oldIndex)=='function' then return oldIndex(self,key) end
   return oldIndex and oldIndex[key]
  end
  return setmetatable(item,meta)
 end
end
