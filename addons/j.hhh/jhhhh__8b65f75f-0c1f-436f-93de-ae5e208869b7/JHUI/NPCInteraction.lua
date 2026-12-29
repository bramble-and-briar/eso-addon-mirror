MyUIMover.Register(function()
local BUI=MyUIMover
-- Scale and position the NPC interaction prompt (X TALK), separate from player-to-player.
BUI.NPCInteraction = BUI.NPCInteraction or {}
local M=BUI.NPCInteraction
local function getControl()
    local reticle=rawget(_G,'RETICLE')
    return reticle and reticle.interact
end
function M.Apply()
    local c=getControl()
    if not c or not BUI or not BUI.Vars then return end
    if c.SetScale and (not c.GetScale or c:GetScale()~=0.80) then c:SetScale(0.80) end
    local a=BUI.Vars.MyUI_NPCInteraction
    if type(a)=='table' and tonumber(a[3]) and tonumber(a[4]) and c.ClearAnchors then
        local x,y=tonumber(a[3]),tonumber(a[4])
        local valid,p,relative,rp,ax,ay
        if c.GetAnchor then valid,p,relative,rp,ax,ay=c:GetAnchor(0) end
        if not valid or p~=CENTER or relative~=GuiRoot or rp~=CENTER or math.abs((ax or 0)-x)>0.1 or math.abs((ay or 0)-y)>0.1 or not c.GetNumAnchors or c:GetNumAnchors()~=1 then
            c:ClearAnchors()
            c:SetAnchor(CENTER,GuiRoot,CENTER,x,y)
        end
    end
end

end)
