MyUIMover = { modules = {}, extraOptions = {}, DefaultFrames = {}, Menu = {} }
local M = MyUIMover
function M.Register(fn) M.modules[#M.modules+1]=fn end
function M.Menu:SaveAnchor(control, unused, name, point)
    name=name or control:GetName()
    local x,y=control:GetCenter()
    local gx,gy=GuiRoot:GetCenter()
    if name and x and y and gx and gy then M.Vars[name]={CENTER,CENTER,x-gx,y-gy} end
end
function M.IsGamepad() return (IsConsoleUI and IsConsoleUI()) or (IsInGamepadPreferredMode and IsInGamepadPreferredMode()) end
