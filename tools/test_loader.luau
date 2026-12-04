-- The production loader is embedded verbatim into a controlled executor fixture.
local function runLoader(game, loadstring, getgenv, _G)
-- sterling remix: stable GitHub entrypoint. Feature code stays in remix.lua.
local base = "https://raw.githubusercontent.com/jessekkjdda/sterling-remix/main/"
local loaderUrl = base .. "loader.lua"
if type(loadstring) ~= "function" then
    error("[sterling remix] Este executor não oferece loadstring.", 0)
end
local environment = _G
if type(getgenv) == "function" then
    local ok, value = pcall(getgenv)
    if ok and type(value) == "table" then environment = value end
end
if type(environment) == "table" and (environment.FALSEHUB_SOURCE == nil or environment.FALSEHUB_SOURCE == "") then
    environment.FALSEHUB_SOURCE = loaderUrl
end
local ok, body = pcall(function() return game:HttpGet(base .. "remix.lua") end)
if not ok then error("[sterling remix] Não foi possível baixar a hub: " .. tostring(body), 0) end
if type(body) ~= "string" or body == "" then error("[sterling remix] O GitHub retornou um arquivo vazio ou inválido.", 0) end
local compiled, chunk, reason = pcall(loadstring, body, "sterling remix")
if not compiled then error("[sterling remix] Falha ao preparar a hub: " .. tostring(chunk), 0) end
if type(chunk) ~= "function" then error("[sterling remix] Falha ao preparar a hub: " .. tostring(reason), 0) end
return chunk()

end
local count=0
local function check(value,label) count+=1;assert(value,label) end
local url="https://raw.githubusercontent.com/jessekkjdda/sterling-remix/main/"
local function world()
 local w={getCount=0,compileCount=0,startCount=0,body="exact payload",environment={},fallback={}}
 w.game={HttpGet=function(_,source)
  w.getCount+=1;check(source==url.."remix.lua","Fetch only the intended public bundle")
  if w.networkFailure then error("fixture network failure",0) end
  return w.body
 end}
 w.compile=function(source,name)
  w.compileCount+=1;check(source=="exact payload","Original fetched bytes reach compiler unchanged");check(name=="sterling remix","Named chunk")
  if w.compileThrows then error("fixture compiler failure",0) end
  if w.syntaxFailure then return nil,"fixture syntax failure" end
  return function()w.startCount+=1;if w.startFailure then error("fixture feature failure",0) end;return "started",42 end
 end
 w.getgenv=function()return w.environment end
 return w
end
local function execute(w,compiler,environment)
 return table.pack(pcall(runLoader,w.game,compiler,w.getgenv,environment))
end
local w=world();local result=execute(w,w.compile,w.fallback)
check(result[1] and result[2]=="started" and result[3]==42,"Successful initializer and multiple return values preserved")
check(w.getCount==1 and w.compileCount==1 and w.startCount==1,"Exactly one request, compile and initialization")
check(w.environment.FALSEHUB_SOURCE==url.."loader.lua","New Autoexec source defaults to stable loader")
w=world();w.environment.FALSEHUB_SOURCE="keep-existing.lua";execute(w,w.compile,w.fallback)
check(w.environment.FALSEHUB_SOURCE=="keep-existing.lua","Existing source preference preserved")
w=world();w.getgenv=nil;execute(w,w.compile,w.fallback)
check(w.fallback.FALSEHUB_SOURCE==url.."loader.lua","Executor without getgenv uses available global table")
w=world();w.getgenv=function()error("unsupported getgenv",0)end;result=execute(w,w.compile,w.fallback)
check(result[1] and w.fallback.FALSEHUB_SOURCE==url.."loader.lua","Throwing getgenv does not break mobile fallback")
w=world();w.getgenv=function()return false end;result=execute(w,w.compile,w.fallback)
check(result[1] and w.startCount==1,"Unexpected environment result uses fallback")
w=world();w.getgenv=nil;result=execute(w,w.compile,nil)
check(result[1] and w.startCount==1,"Missing global tables do not prevent initialization")
w=world();result=execute(w,nil,w.fallback)
check(not result[1] and tostring(result[2]):find("loadstring",1,true)~=nil and w.getCount==0,"Unsupported executor diagnosed before download")
w=world();w.networkFailure=true;result=execute(w,w.compile,w.fallback)
check(not result[1] and tostring(result[2]):find("fixture network failure",1,true)~=nil,"Download failure diagnosed")
check(w.compileCount==0 and w.startCount==0,"Failed download never initializes a partial hub")
for _,body in {"",27,false} do
 w=world();w.body=body;result=execute(w,w.compile,w.fallback)
 check(not result[1] and w.compileCount==0 and w.startCount==0,"Empty or invalid response rejected")
end
w=world();w.syntaxFailure=true;result=execute(w,w.compile,w.fallback)
check(not result[1] and tostring(result[2]):find("fixture syntax failure",1,true)~=nil and w.startCount==0,"Invalid Luau diagnosed before initialization")
w=world();w.compileThrows=true;result=execute(w,w.compile,w.fallback)
check(not result[1] and tostring(result[2]):find("fixture compiler failure",1,true)~=nil,"Executor compiler exception diagnosed")
w=world();w.startFailure=true;result=execute(w,w.compile,w.fallback)
check(not result[1] and result[2]=="fixture feature failure" and w.startCount==1,"Original feature errors propagate unchanged")
print("GITHUB_LOADER_CHECKS",count,"MISMATCH",0)
