local boot=require('./support/spin_hub_fixture')
local checks=0
local function check(value,message)assert(value,message);checks+=1 end
local function row(control,label)
    for _,child in ipairs(control.OptionsFrame:GetChildren()) do if child:IsA('TextButton') and child.Text==label then return child end end
end
for _,platform in {'Windows','Android','IOS','WindowsTouch'} do
    local f,c,state=boot(nil,platform,'server-A')
    local shared=f.shared;local toggle=c.ui.toggles.dataautospin;local targets=c.ui.options.dataautotargets
    local timeout=c.ui.toggles.dataautotimeout;local seconds=c.ui.options.dataautotimeoutseconds
    local card=toggle.control.Card;local search
    for _,control in ipairs(c.ui.window.LogicalControls) do if control.Id=='dataautosearch' then search=control end end
    check(timeout.control.Card==card and seconds.control.Card==card and not timeout.control.IsHeader,'timeout is a normal child toggle in the same Auto Spin card')
    check(not timeout.Value and seconds.Value==60 and seconds.control.Config.range[1]==30 and seconds.control.Config.range[2]==150,'timeout defaults off and supports requested range')
    check(card.Options.Visible and targets.control.Config.TouchSafe and targets.control.Config.StableOptions,'off-state list stays editable and uses scoped touch/stability options')
    targets.control.Button.Activated:Fire();targets.control.Button.MouseButton1Click:Fire();f.drain()
    check(targets.control.Native._state,'header activation opens exactly once even with a compatibility mouse event')
    search.Input.Text='secret';search.Input:GetPropertyChangedSignal('Text'):Fire();f.drain()
    local current=targets.control;local secret=assert(row(current,'Secret Ace [Secret]'))
    check(secret.Active and current.Native._state,'touch row is active and live filtering keeps the list open')
    check(secret.Size.Y.Offset==((platform=='Android' or platform=='IOS') and 32 or 24),'mobile gets a larger tap target while desktop layout is retained')
    local frame=current.Frame
    secret.InputBegan:Fire({UserInputType=f.runtime.Enum.UserInputType.Touch})
    search.Input.FocusLost:Fire();f.drain()
    check(current.Frame==frame and secret.Parent==current.OptionsFrame,'losing search focus cannot destroy the row during the press')
    secret.Activated:Fire();secret.MouseButton1Click:Fire();f.drain()
    check(targets.Value['Secret Ace [Secret]'],'touch release selects a real style exactly once')
    f.styles.S.DisplayName='Secret, Ace';f.styleRefresh.OnClientEvent:Fire();f.drain()
    check(targets.Value['Secret, Ace [Secret]'] and not targets.Value['Secret Ace [Secret]'],'live catalog rename preserves the selected stable ID')
    local renamed=assert(row(current,'Secret, Ace [Secret]'));renamed.Activated:Fire();f.drain()
    check(not targets.Value['Secret, Ace [Secret]'],'literal style label with a comma can be deselected')
    renamed.Activated:Fire();f.drain()
    check(targets.Value['Secret, Ace [Secret]'] and not targets.Value.Secret and not targets.Value['Ace [Secret]'],'literal label cannot be split into invalid targets')
    search.Input.Text='beta';search.Input:GetPropertyChangedSignal('Text'):Fire();search.Input.FocusLost:Fire()
    search.Input.Text='secret';search.Input:GetPropertyChangedSignal('Text'):Fire();f.drain()
    check(row(current,'Secret, Ace [Secret]') and not row(current,'Beta [Rare]'),'delayed focus callback cannot replace a newer live search')
    search.Input.Text='beta';search.Input:GetPropertyChangedSignal('Text'):Fire();f.drain()
    local beta=assert(row(current,'Beta [Rare]'));beta.Activated:Fire();f.drain()
    check(targets.Value['Secret, Ace [Secret]'] and targets.Value['Beta [Rare]'],'second filtered target preserves the hidden first target')
    search.Input.Text='';search.Input:GetPropertyChangedSignal('Text'):Fire();f.drain()
    current.OptionsFrame.CanvasPosition=f.runtime.Vector2.new(0,400);frame=current.Frame
    search.Input.FocusLost:Fire();f.drain()
    check(current.Frame==frame and current.OptionsFrame.CanvasPosition.Y==400 and current.Native._state,'same-result search preserves open state and scroll position')
    timeout.control.Button.MouseButton1Click:Fire();f.drain()
    check(timeout.Value,'timeout checkbox uses the normal hub toggle')
    seconds.control.Track.AbsolutePosition=f.runtime.Vector2.new(100,100);seconds.control.Track.AbsoluteSize=f.runtime.Vector2.new(120,2)
    local touch={UserInputType=f.runtime.Enum.UserInputType.Touch,Position=f.runtime.Vector3.new(130,100,0)}
    seconds.control.Frame.InputBegan:Fire(touch);f.drain();c.S.UserInputService.InputEnded:Fire(touch)
    check(seconds.Value==60 and seconds.control.ValueLabel.Text=='60s','slider accepts a touch coordinate in the requested range')
    c.ui.options.autoreceivepower:SetValue(37);c.ui.options.autoreceivemove:SetValue('Bump');c.ui.options.autoreceivetiming:SetValue('Classic')
    c.ui.options.effectselect:SetValue('GroundHit2');c.ui.toggles.autoreceive:SetValue(true)
    toggle.control.SwitchButton.Activated:Fire({UserInputType=f.runtime.Enum.UserInputType.Touch});f.drain();f.drain()
    check(toggle.Value and state.rolls==1,'real target selection reaches the automation and starts a Lucky spin')
    for _=1,20 do if state.rolls<10 then f.advance()end end
    check(state.rolls==10 and state.teleports==0 and state.rollbacks==0,'full real UI/config flow stops at ten and waits')
    check(state.spins==100 and state.luckySpins==90,'PC/mobile UI batch uses Lucky stock and preserves regular stock')
    f.advance(45)
    check(state.rolls==10 and state.teleports==0 and not c.unloaded,'timeout leaves the hub live without extra RPCs')
    f.advance(20)
    check(state.teleports==1 and state.rollbacks==1 and c.unloaded,'completed timeout performs one rollback/rejoin')
    check(state.teleportAt>=state.lastRollAt+60,'actual teleport callback cannot run before sixty seconds after the tenth response')
    local handoff=c.S.HttpService:JSONDecode(shared.files['FalseHub/style_auto_spin.json'])
    check(handoff.resume and #handoff.resume.targets==2 and not handoff.wait,'handoff is durable before teleport unloads the UI')
    local last=c.S.HttpService:JSONDecode(shared.files['FalseHub/sterling_last_state.json']);last.toggles.dataautospin=false
    shared.files['FalseHub/sterling_last_state.json']=c.S.HttpService:JSONEncode(last)
    shared.absolute+=f.time;shared.secretName='Secret Ace Updated'
    local b,bc,bs=boot(shared,platform,'server-B',2)
    check(not bc.ui.toggles.dataautospin.Value,'reported saved-off flag still restores before handoff recovery')
    for _=1,5 do b.advance()end
    check(bs.rolls==2 and bs.teleports==0 and not bc.ui.toggles.dataautospin.Value,'resumed automation honors both targets and stops at a winner')
    check(bs.spins==100 and bs.luckySpins==98,'resumed PC/mobile batch still uses only Lucky stock')
    check(bc.ui.options.dataautotargets.Value['Secret Ace Updated [Secret]'] and bc.ui.options.dataautotargets.Value['Beta [Rare]'],'stable IDs repair current labels after rejoin')
    check(bc.ui.toggles.dataautotimeout.Value and bc.ui.options.dataautotimeoutseconds.Value==60,'timeout setting persists')
    check(bc.ui.toggles.autoreceive.Value and bc.ui.options.autoreceivepower.Value==37 and bc.ui.options.autoreceivemove.Value=='Bump'
        and bc.ui.options.autoreceivetiming.Value=='Classic' and bc.ui.options.effectselect.Value=='GroundHit2','other feature settings survive UI changes and continuation')
    check(shared.files['FalseHub/autoload_source.txt']=='https://example.com/test.txt' and shared.files['FalseHub/autoload_exec.txt']=='','source and Autoexec preferences remain unchanged')
    check(#shared.queue==2,'continuation still queues only once per server')
    bc.unload()
end
print('SPIN_TOUCH_UI_V75_CHECKS',checks,'MISMATCH',0)
