local boot=require('./support/ui_v88_fixture')
local checks=0
local function check(value,message)checks+=1;assert(value,message)end
for _,platform in {'Windows','Android','IOS','WindowsTouch'}do
    local f,c,w,input=boot(platform);local gui=f.menu();local mobile=platform=='Android'or platform=='IOS'
    check((gui~=nil)==mobile,'launcher visibility follows real mobile platform rather than touch hardware alone: '..platform)
    if mobile then
        local button=gui:FindFirstChild('TouchTarget',true);local face=gui:FindFirstChild('Face',true);local symbol=gui:FindFirstChild('MenuSymbol',true)
        check(button.Size.X.Offset==48 and face.Size.X.Offset==40,'compact symbol keeps a larger touch target')
        check(#symbol:GetChildren()==4 and gui:FindFirstChild('Caption',true).Text=='','native geometric icon replaces the hub-name rectangle')
        local shown=w.Gui.Enabled;local finger=f.pointer('Touch',100,100);button.InputBegan:Fire(finger);f.release(finger);f.drain()
        check(w.Gui.Enabled~=shown,'one clean tap toggles the current menu once')
        local before=w.Gui.Enabled;local own=f.pointer('Touch',100,100);local other=f.pointer('Touch',100,100)
        button.InputBegan:Fire(own);button.InputBegan:Fire(other);local old=button.Position
        f.move(other,700,500);f.release(other);f.drain()
        check(button.Position==old and w.Gui.Enabled==before,'joystick/second finger cannot move or activate launcher')
        f.move(own,150,130);f.release(own);f.drain()
        check(w.Gui.Enabled==before and button.Position~=old,'dragging with the owning finger repositions without opening or closing')
        local file=c.base..'menu_button_pos.json'
        local saved=c.S.HttpService:JSONDecode(assert(f.store.files[file]))
        check(saved.x==button.Position.X.Offset and saved.y==button.Position.Y.Offset,'drag writes position using the existing verified settings API')
        local press=f.pointer('Touch',100,100);button.InputBegan:Fire(press);f.release(press,'Cancel');f.drain()
        check(w.Gui.Enabled==before,'canceled touch does not toggle menu')
        local focus=f.active(input.WindowFocusReleased);local moves=f.active(input.InputChanged)
        for _=1,20 do c.ui.toggles.MobileMenuButton:SetValue(false);f.drain();c.ui.toggles.MobileMenuButton:SetValue(true);f.drain()end
        check(f.menu()==gui and f.active(input.WindowFocusReleased)==focus and f.active(input.InputChanged)==moves,'repeated toggles reuse one launcher without accumulating input listeners')
        local own=f.pointer('Touch',100,100);button.InputBegan:Fire(own)
        c.ui.toggles.MobileMenuButton:SetValue(false);f.drain();f.release(own);f.drain()
        check(gui.Enabled==false and w.Gui.Enabled==before,'hiding during a gesture cancels it without changing the menu')
        c.ui.toggles.MobileMenuButton:SetValue(true);f.drain()
        local far=f.pointer('Touch',100,100);button.InputBegan:Fire(far);f.move(far,10000,10000);f.release(far);f.drain()
        check(button.Position.X.Offset<=752 and button.Position.Y.Offset<=552,'launcher stays within usable bounds')
        local x,y=button.Position.X.Offset,button.Position.Y.Offset
        c.unload();f.drain()
        local nextF,nextC=boot(platform,f.store)
        local restored=nextF.menu():FindFirstChild('TouchTarget',true)
        check(restored.Position.X.Offset==x and restored.Position.Y.Offset==y,'next session restores the compact launcher position')
        nextC.unload();nextF.drain()
    end
    c.unload();f.drain()
    check(not f.menu(),'unload removes launcher and native menu safely')
end
print('MENU_LAUNCHER_V88_CHECKS',checks,'MISMATCH',0)
