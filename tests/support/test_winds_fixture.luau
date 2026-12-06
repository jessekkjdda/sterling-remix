return function(f,platform)
    require('./test_black_fixture')(f)
    local r=f.runtime
    r.EnableAcrylic=false
    r.Font={new=function(...) return {__kind='Font',...} end}
    r.ColorSequenceKeypoint={new=function(...) return {__kind='ColorSequenceKeypoint',...} end}
    r.NumberSequenceKeypoint={new=function(...) return {__kind='NumberSequenceKeypoint',...} end}
    r.ColorSequence=r.ColorSequence or {new=function(...) return {__kind='ColorSequence',...} end}
    r.NumberSequence=r.NumberSequence or {new=function(...) return {__kind='NumberSequence',...} end}
    local player=f.services.Players.LocalPlayer
    f.mouse={X=100,Y=100,Move=f.signal('Mouse.Move')}
    function player:GetMouse() return f.mouse end
    function f.services.Players:GetUserThumbnailAsync() return 'fixture-avatar',true end
    local text=r.game:GetService('TextService')
    function text:GetTextBoundsAsync(params) return r.Vector2.new(#tostring(params.Text)*params.Size*.55,params.Size) end
    local content=r.game:GetService('ContentProvider');function content:PreloadAsync() f.record('UI.Preload') end
    local debris=r.game:GetService('Debris');function debris:AddItem(object) object:Destroy() end
    local input=r.game:GetService('UserInputService')
    input.KeyboardEnabled=platform~='Android' and platform~='IOS';input.MouseEnabled=input.KeyboardEnabled
    input.TouchEnabled=not input.KeyboardEnabled;input.GamepadEnabled=false
    function input:GetPlatform() return r.Enum.Platform[platform or 'Windows'] end
    r.game.GameId=123
    local run=r.game:GetService('RunService');run.RenderStepped=run.RenderStepped or f.signal('RunService.RenderStepped')
    local create=r.Instance.new
    r.Instance.new=function(class,parent)
        local value=create(class,parent)
        value.AncestryChanged=f.signal(class..'.AncestryChanged')
        value.MouseButton1Down=f.signal(class..'.MouseButton1Down')
        if value.BackgroundTransparency==nil then value.BackgroundTransparency=0 end
        if value.Visible==nil then value.Visible=true end
        if value.Enabled==nil and class=='ScreenGui' then value.Enabled=true end
        return value
    end
    local workspace=r.workspace or r.game:GetService('Workspace');r.workspace=workspace
    if not workspace.CurrentCamera then
        workspace.CurrentCamera=f.instance('Camera','Camera',workspace)
        workspace.CurrentCamera.ViewportSize=r.Vector2.new(1280,800)
    end
    return f
end
