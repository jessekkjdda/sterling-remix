local boot=require('./support/ui_v88_fixture')
local checks=0
local function check(value,message)checks+=1;assert(value,message)end
for _,platform in {'Windows','Android','IOS','WindowsTouch'}do
    local f,c,w=boot(platform);local mobile=platform=='Android'or platform=='IOS'
    check(#w.TabList==5 and w.Width==698 and w.Height==479,'current window/navigation dimensions remain intact: '..platform)
    local receive=c.ui.toggles.autoreceive.control.Card;local toggle=c.ui.toggles.autoreceive
    check(receive.HeaderHeight==84 and receive.Header.ModuleName.Text=='Auto Receive','current card anatomy is retained with a slightly shorter header')
    toggle:SetValue(true);f.drain()
    for _,panel in ipairs({receive,c.ui.options.ballskinselect.control.Card,c.ui.toggles.dataautospin.control.Card})do
        local list=panel.Options:FindFirstChildOfClass('UIListLayout')
        local padding=panel.Options:FindFirstChildOfClass('UIPadding')
        check(list.Padding.Offset==10 and padding.PaddingTop.Offset==12 and padding.PaddingBottom.Offset==12,'controls have consistent internal gaps and edge clearance')
        local rows={}
        for _,child in ipairs(panel.Options:GetChildren())do if child:IsA('GuiObject')and child.Visible~=false then rows[#rows+1]=child end end
        table.sort(rows,function(a,b)return a.LayoutOrder<b.LayoutOrder end)
        local y=padding.PaddingTop.Offset
        for _,row in ipairs(rows)do
            check(y>=12 and row.Size.Y.Offset>0,'visible control occupies a real layout row')
            y+=row.Size.Y.Offset+list.Padding.Offset
        end
        local bottom=#rows>0 and y-list.Padding.Offset or 0
        check(panel.Options.Size.Y.Offset>=bottom+padding.PaddingBottom.Offset,'last row fits inside its own card with bottom padding')
    end
    local slider=c.ui.options.autoreceiverange.control
    check(slider.Frame.Size.Y.Offset>=(mobile and 40 or 32),'slider has more separation between its title and track')
    local checkbox=c.ui.toggles.autoreceiveturn.control
    check(checkbox.Frame.Size.Y.Offset>=(mobile and 32 or 24),'derived toggle has a distinct click/touch row')
    local search=f.control('ballsearch')
    check(search.Input.Parent==search.Frame and search.Title.Parent==search.Frame,'label and textbox remain one layout unit')
    check(search.Input.Position.Y.Offset>=search.Title.Size.Y.Offset+4,'label cannot collide with its textbox')
    check(search.Input.Size.Y.Offset==(mobile and 28 or 24),'new search fields retain platform-appropriate input height')
    local card=c.ui.options.ballskinselect.control.Card;local select=c.ui.options.ballskinselect.control
    c.ui.toggles.autoapplyball:SetValue(true);f.drain()
    local closed=card.Frame.Size.Y.Offset
    select.Button.Activated:Fire();check(select.Native._state and card.Frame.Size.Y.Offset>closed,'opening native dropdown expands the containing card')
    f.query('ballsearch','unmatched');check(select.Native._state,'live filter preserves the open dropdown state')
    select.Button.Activated:Fire();check(not select.Native._state,'filtered native dropdown can still close')
    f.query('ballsearch','');check(card.Frame.Size.Y.Offset==closed,'closing/clearing returns to the correct current row height')
    check(c.ui.toggles.dataautospin.control.Card.HeaderHeight==84 and w.Tabs['UI Settings'].Panels[1].HeaderHeight==58,'existing special utility header style is preserved')
    c.unload();f.drain()
end
print('UI_SPACING_V88_CHECKS',checks,'MISMATCH',0)
