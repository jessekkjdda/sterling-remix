-- Explicit UI ownership: dependencies never decide which unrelated feature is enabled.
local layout={Parents={},Keybinds={},Buttons={}}
local names={
 dataautospin='Auto Spin',
 hitboxenable='Enable Hitbox',autoreceive='Auto Receive',autocorner='Auto Corner',autocounter='Auto Counter',
 kisukidive='Kisuki Dive',akaridash='Akari Dash',leadfeet='Lead Feet',newspike='Silent Spike',
 autoshiftlock='Auto Shift Lock',airmove='Air Movement',characterlines='Character Enemy/Team Line',ballesp='Ball ESP',
 customprotect='Enable Protect',visuallevel='Change Level (Visual Only)',visualstreak='Streak Change (Visual Only)',
 scoreeffect='ScoreEffect Changer',randomeffect='Random Effect',supernovastick='Anti-Pull',blockslowmo='Block Slow Motion',
 playercard='PlayerCard Changer',randomcard='Random Card',autoapplyball='Auto Apply Ball',randomball='Random Ball',
 autoapplyjersey='Auto Apply Jersey',akarianimation='Akari Dash Animation',
 notif_master='Show Notifications',attributesenable='Attributes',copyavatarenable='Copy Avatar',maxchargeminimum='TSH Barlock Minimum',
}
local function children(parent,ids,editableWhenOff)
 for _,id in ipairs(ids) do layout.Parents[id]={id=parent,name=names[parent],editableWhenOff=editableWhenOff} end
end
children('hitboxenable',{'hitboxsize','hitboxcolor'})
children('autoreceive',{'autoreceivetrigger','autoreceiverange','autoreceiveleadtime','autoreceivepower','autoreceivemove','autoreceiveturn','autoreceivetiming'})
children('dataautospin',{'dataautosearch','dataautotargets','dataautostatus','dataautotimeout','dataautotimeoutseconds'},true)
children('autocorner',{'autocornerreach','autocorneralign','autocornersharpdepth','autocornerbackinset','autocornersharpmargin','autocornersharpcone','autocornerpartial','autocornersharptargets','autocornerstatus'})
children('maxchargeminimum',{'maxchargeminpercent'})
children('autocounter',{'autocountermove','autocounternetrange','autocounterlateral','autocounterdelay','autocounterjump'})
children('kisukidive',{'kisukicharge','kisukiaim'})
children('airmove',{'airspeed'})
children('characterlines',{'linethickness','lineenemycolor','lineteamcolor','linedistance'})
children('ballesp',{'ballespcolor'})
children('customprotect',{'customprotectname'})
children('visuallevel',{'visuallevelvalue'})
children('visualstreak',{'visualstreakvalue'})
children('scoreeffect',{'effectsearch','effectselect'},true)
children('randomeffect',{'randomeffectpool'})
children('supernovastick',{'supernovastickduration'})
children('blockslowmo',{'slowmoduration','slowmodebug'})
children('playercard',{'cardselect','cardsearch'})
children('randomcard',{'randomcardpool','randomcardsearch'})
children('autoapplyball',{'ballskinselect','ballsearch'})
children('randomball',{'randomballpool','randomballsearch'})
children('autoapplyjersey',{'jerseyselect','jerseysearch'})
children('attributesenable',{'divespeed','jumppower','speed'})
children('copyavatarenable',{'copyskinname'})
for id,parent in pairs({autoreceivekey='autoreceive',autocornerbind='autocorner',autocounterbind='autocounter',
 autoshiftlockkey='autoshiftlock',newspikebind='newspike',akaridashbind='akaridash',leadfeetbind='leadfeet',akarianimationbind='akarianimation'}) do
 layout.Keybinds[id]={id=parent,name=names[parent]}
end
-- These keys used to fire an action. Keys now toggle; the original callback remains a native button inside the enabled card.
layout.Keybinds.newspikebind.action='Use Silent Spike'
layout.Keybinds.akaridashbind.action='Use Akari Dash'
layout.Keybinds.leadfeetbind.action='Use Lead Feet'
layout.Keybinds.akarianimationbind.action='Play Dash Animation'
layout.Buttons['Main/Hitbox Settings']={['Remove Hitboxes']='hitboxenable'}
layout.Buttons['Visuals/Custom Protect']={['Apply now']='customprotect'}
layout.Buttons['Visuals/Score Effect']={['Refresh effects']='scoreeffect'}
layout.Buttons['Visuals/Visual Level']={['Apply Visual Level']='visuallevel',['Apply Visual Streak']='visualstreak'}
layout.Buttons['Character/Copy Avatar']={['Copy Avatar']='copyavatarenable',['Restore Original Avatar']='copyavatarenable'}
function layout.owner(group,method,options)
 local id=options.id
 if method=='CreateButton' and group.Tab.Name=='Main' and group.Name=='Data' and options.name=='Data Rollback' then
  return {id='utility:Data Rollback',name='Data Rollback',utility=true,compactHeader=true,cleanActions=true}
 end
 if method=='CreateKeybind' and layout.Keybinds[id] then return layout.Keybinds[id] end
 if layout.Parents[id] then return layout.Parents[id] end
 if type(id)=='string' and id:sub(1,6)=='notif_' and id~='notif_master' then return {id='notif_master',name=names.notif_master} end
 if method=='CreateButton' then
  local buttons=layout.Buttons[group.Tab.Name..'/'..group.Name]
  local parent=buttons and buttons[options.name]
  if parent then return {id=parent,name=names[parent]} end
 end
 if group.Tab.Name=='Configs' and group.Name=='Lag Switch' then return {id='lagswitch',name='Lag Switch'} end
 if group.Tab.Name=='Configs' and group.Name=='Autoexec' then return {id='Autoexec',name='Autoexec',editableWhenOff=true} end
 if method=='CreateToggle' then return {id=id or options.name,name=options.name,editableWhenOff=id=='dataautospin'} end
 return {id='utility:'..group.Name,name=group.Name,utility=true}
end
return layout
