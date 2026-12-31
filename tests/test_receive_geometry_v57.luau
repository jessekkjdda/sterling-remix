local fixture=require('./support/receive_fixture')
local initialize=require('../luau/features/autoreceive')
local checks=0
local function check(ok,message)checks+=1;assert(ok,message)end
local function world()
 local f,c=fixture();f.model,f.part=f.ball(1);initialize(f.runtime)(c);f.fire('autoreceivetrigger','Hitbox');f.fire('autoreceive',true)
 return f,c
end
local f,c=world();local v,cf=f.runtime.Vector3.new,f.runtime.CFrame.new
f.place(f.part,v(0,3,-7));f.frame()
check(#f.actions==0,'A ball behind the native forward volume does not use a spherical root range')
f.localRoot.CFrame=cf(0,3,-10)*f.runtime.CFrame.Angles(0,math.pi,0);f.frame(0)
check(#f.actions==1,'Rotating the player rotates the native receive volume')
c.maid:Clean()

f,c=world();v,cf=f.runtime.Vector3.new,f.runtime.CFrame.new
f.place(f.part,v(6,3,-13));f.frame();check(#f.actions==0,'Outside current native template')
f.definition.Size=v(12,6,6);f.frame(0);check(#f.actions==1,'Game template size is read live')
c.maid:Clean()

f,c=world();v,cf=f.runtime.Vector3.new,f.runtime.CFrame.new
f.place(f.part,v(8,3,-13));f.frame();check(#f.actions==0,'Default template remains normal')
f.special={Id='Wide',Type='Charge'}
f.usedDefinitions.Wide={Offset=cf(0,0,-3),Size=v(16,6,6),Custom={}}
f.frame(0);check(#f.actions==1,'Special-specific native hitbox template is honored')
check(f.lastDefinitionRequest.Special==f.special and f.lastDefinitionRequest.MoveId=='Set','Native registry uses current special and receive action')
c.maid:Clean()

for _,kind in ipairs({'Action','ActionActivatable'})do
 f,c=world();v,cf=f.runtime.Vector3.new,f.runtime.CFrame.new
 f.special={Id='Default',Type=kind,ActionMove='Set',Metadata={HitboxSize=v(14,6,6),HitboxOffset=v(2,0,0)}}
 f.usedDefinitions.Default=f.definition
 f.place(f.part,v(8,3,-13));f.frame();check(#f.actions==0,'Inactive action does not apply metadata bounds: '..kind)
 f.flags.active=true;f.frame(0);check(#f.actions==1,'Native action activation applies its size and offset: '..kind)
 c.maid:Clean()
end

f,c=world();v,cf=f.runtime.Vector3.new,f.runtime.CFrame.new
f.special={Id='Default',Type='Action',ActionMove='Spike',Metadata={HitboxSize=v(30,30,30)}}
f.usedDefinitions.Default=f.definition;f.flags.active=true
f.place(f.part,v(8,3,-13));f.frame();check(#f.actions==0,'Another move special never expands receive geometry')
c.maid:Clean()

f,c=world();v,cf=f.runtime.Vector3.new,f.runtime.CFrame.new
f.definition.Custom.AdjustBoundsLocal=function(offset,size)return offset+v(5,0,0),size end
f.place(f.part,v(7,3,-13));f.frame();check(#f.actions==1,'Native local bounds customizer is honored')
c.maid:Clean()

f,c=world();v,cf=f.runtime.Vector3.new,f.runtime.CFrame.new
f.c0=cf(0,50,0);f.frame();check(#f.actions==1,'Native root-joint translation is removed while retaining its rotation')
c.maid:Clean()

f,c=world();local before=f.localHum.AutoRotate;local root=f.localRoot.CFrame
for _=1,20 do f.frame(0)end
check(f.localHum.AutoRotate==before and f.localRoot.CFrame==root,'Probing has no shift-lock or body-rotation side effect')
check(f.lastProbe.Transparency==1 and not f.lastProbe.CanCollide and not f.lastProbe.CanQuery and not f.lastProbe.CanTouch,'Owned query part is invisible and does not interfere with collisions')
check(f.serverHitboxRequests==#f.actions,'Only accepted native actions register hitboxes')
local adapter=require('../luau/features/receive_native')(f.runtime)(c)
local before=f.serverHitboxRequests;adapter.contacts(c.LP.Character,{f.model})
check(f.serverHitboxRequests==before,'A bounds query alone does not create a native action or server key')
adapter.close()
c.maid:Clean()
print('RECEIVE_GEOMETRY_V57_CHECKS',checks,'MISMATCH',0)
