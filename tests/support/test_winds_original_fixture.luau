return function(f,platform)
 require('./test_winds_fixture')(f,platform)
 local create=f.runtime.Instance.new
 f.runtime.Instance.new=function(class,parent)
  local item=create(class,parent)
  if class=='TextLabel' and item.Text==nil then item.Text='Label' end
  if class=='TextButton' and item.Text==nil then item.Text='Button' end
  if class=='TextBox' and item.Text==nil then item.Text='TextBox' end
  return item
 end
 local originalEnum=f.runtime.Enum
 f.runtime.Enum=setmetatable({},{__index=function(self,kind)
  local members=setmetatable({},{__index=function(items,name)
   local item=originalEnum[kind][name];setmetatable(item,{__tostring=function() return 'Enum.'..kind..'.'..name end});rawset(items,name,item);return item
  end});rawset(self,kind,members);return members
 end})
 local http=f.runtime.game:GetService('HttpService')
 if not http.JSONEncode then function http:JSONEncode(value) return value end end
 if not http.JSONDecode then function http:JSONDecode(value) return value end end
 local stats=f.runtime.game:GetService('Stats')
 stats.Network={ServerStatsItem={['Data Ping']={GetValue=function() return 35 end}}}
 return f
end
