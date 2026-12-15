local f,input=require('./support/pointer_fixture')('Windows')
local library=require('../luau/ui/winds_original_vendor')(f.runtime)
local view=library.new()
local tab=view:create_tab('Range test','')
local module=tab:create_module({title='Range test',description='',flag='range_module',section='left',callback=function()end})
module:change_state(true)
local checks,calls=0,0
local function check(value,message)checks+=1;assert(value,message)end
local range=module:create_range_slider({title='Range',flag='range',minimum_value=0,maximum_value=10,min_value=2,max_value=8,round_number=true,
    callback=function()calls+=1 end})
for _=1,5 do f.drain()end
local frame=range.drag.Parent
local function begin(value)
    local x=value/10*range.drag.Size.X.Offset;local p=f.pointer('MouseButton1',x,0)
    f.held.MouseButton1=true;f.mouse.X=x;frame.InputBegan:Fire(p);return p
end
local function move(p,value)f.move(p,value/10*range.drag.Size.X.Offset,0)end
local p=begin(2);check(library.PointerDrag.active~=nil,'range thumb drag begins')
move(p,4);check(math.abs(range.min_value-4)<1e-8 and range.max_value==8,'minimum thumb moves without changing maximum')
local count=calls;for _=1,100 do move(p,4)end
check(calls==count,'unchanged range movement does not save or emit again')
input.WindowFocusReleased:Fire();move(p,6)
check(math.abs(range.min_value-4)<1e-8 and not library.PointerDrag.active,'focus loss stops range drag')
p=begin(8);move(p,7);f.release(p);move(p,9)
check(math.abs(range.max_value-7)<1e-8 and not library.PointerDrag.active,'maximum thumb and normal release work')
p=begin(4);p=begin(4);move(p,5)
check(math.abs(range.min_value-5)<1e-8,'restarting a thumb retains the new drag')
view:change_visiblity(false);move(p,1)
check(math.abs(range.min_value-5)<1e-8 and not library.PointerDrag.active,'menu close stops range drag')
library:Destroy()
check(f.active(input.WindowFocusReleased)==0 and f.active(input.InputChanged)==0,'range unload disconnects all pointer listeners')
print('RANGE_UI_V81_CHECKS',checks,'MISMATCH',0)
