local fixture=require('./support/receive_fixture')
local create=require('../luau/features/receive_turn')
local initialize=require('../luau/features/autoreceive')
local checks=0
local function check(v,m) assert(v,m);checks+=1 end
for _,fps in {30,60,144,240} do for _,sign in {-1,1} do
 local f,c=fixture();local r=f.runtime;local helper=create(r);local root=f.localRoot
 local dt=1/fps;local rate=3*sign;local size=r.Vector3.new(6,6,2);local turn
 local function observe(angle)
  root.CFrame=r.CFrame.new(root.Position)*r.CFrame.Angles(0,angle,0);f.time+=dt
  return helper.observe(c.LP.Character,root,root.CFrame,size,f.time,dt)
 end
 check(not observe(-2*rate*dt) and not observe(-rate*dt),'one interval alone never predicts a turn')
 turn=observe(0);check(turn and turn.rate*sign>0,'consistent observed yaw enables short prediction')
 check(turn.horizon<=.04+1e-9 and math.abs(turn.rate*turn.horizon)<=math.rad(15)+1e-9,'time and angular lookahead stay bounded')
 local radius=.25;local distance=math.sqrt(10)+radius-.0001
 local angle=math.atan(1/3)+math.abs(rate)*dt*.5
 local point=root.Position+r.Vector3.new(distance*math.cos(angle),0,-sign*distance*math.sin(angle))
 local contact=helper.contact(turn,{parts={{position=point,radius=radius}}},size,r.Vector3.zero)
 check(contact and contact<=turn.horizon,'rotation reaches a currently blind corner')
 local reversal=observe(-rate*dt)
 check(not reversal,'a reversal discards the turn estimate immediately')
 helper.reset();check(not observe(1.7),'snap or reset has no inherited prediction')
end end
-- A 60 Hz pose stream sampled by a 240 Hz renderer retains its real angular rate.
do
 local f,c=fixture();local r=f.runtime;local helper=create(r);local size=r.Vector3.new(6,6,2)
 local function sample(angle,time)
  f.localRoot.CFrame=r.CFrame.new(f.localRoot.Position)*r.CFrame.Angles(0,angle,0)
  return helper.observe(c.LP.Character,f.localRoot,f.localRoot.CFrame,size,time,1/240)
 end
 local turn
 for pose=0,3 do
  for phase=0,3 do turn=sample(pose*.05,pose/60+phase/240) end
 end
 check(turn and math.abs(turn.rate-3)<1e-7,'duplicate render poses do not create false angular acceleration')
 check(not sample(.15,.2),'stale rotation stops extrapolating')
 helper.reset();sample(0,1);sample(.05,1+1/60)
 check(not sample(1,1+2/60),'a single snap is never treated as a stable spin')
end
-- A real rounded-corner crossing shorter than one frame. The old path has no translational forecast.
for _,fps in {30,60,144,240} do
 local worlds={}
 for _,predict in {false,true} do
  local f,c=fixture();local r=f.runtime;local dt=1/fps;local rate=3
  f.definition.Offset=r.CFrame.identity;f.definition.Size=r.Vector3.new(6,6,2)
  local radius=.25;local distance=math.sqrt(10)+radius-.0001
  local angle=math.atan(1/3)+rate*dt*.5
  f.model,f.part=f.ball(1,f.localRoot.Position+r.Vector3.new(distance*math.cos(angle),0,-distance*math.sin(angle)))
  f.part.Size=r.Vector3.new(radius*2,radius*2,radius*2)
  initialize(r)(c);f.fire('autoreceivetrigger','Hitbox');f.fire('autoreceiveturn',predict);f.fire('autoreceive',true)
  for _,heading in {-2*rate*dt,-rate*dt,0} do
   f.localRoot.CFrame=r.CFrame.new(f.localRoot.Position)*r.CFrame.Angles(0,heading,0);f.frame(dt)
  end
  if predict then check(#f.actions==1 and #f.sent==0,'turn prepares action while ball is still outside: '..fps)
  else check(#f.actions==0 and #f.sent==0,'disabled turn forecast preserves the old stationary-ball path') end
  f.localRoot.CFrame=r.CFrame.new(f.localRoot.Position)*r.CFrame.Angles(0,rate*dt,0);f.frame(dt)
  worlds[#worlds+1]=#f.sent
  if predict then check(#f.sent==1,'observed corner crossing is received after preparation: '..fps) end
  c.maid:Clean();f.progress()
 end
 check(worlds[1]==0 and worlds[2]==1,'new turn anticipation closes the reproduced blind spot')
end
print('RECEIVE_TURN_V67_CHECKS',checks,'MISMATCH',0)
