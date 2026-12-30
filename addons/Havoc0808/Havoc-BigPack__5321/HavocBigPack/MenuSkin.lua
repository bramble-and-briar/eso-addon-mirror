local HavocBigPack, ORIENTATION_VERTICAL, ipairs = HavocBigPack, ORIENTATION_VERTICAL, ipairs
-- Havoc BigPack: fixed native menu background skin; no input or layout changes.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local cfg,patches
local names={"ZO_WorldMapInfoFootPrintBackground","ZO_SharedRightPanelBackground","ZO_SharedLeftPanelBackground","ZO_SharedThinRightPanelBackground","ZO_SharedThinLeftPanelBackground","ZO_SharedThinTallRightPanelBackground","ZO_SharedMediumRightPanelBackground","ZO_SharedMediumLeftPanelBackground","ZO_SharedMediumShortRightPanelBackground","ZO_SharedMediumShortLeftPanelBackground","ZO_SharedMediumTallLeftPanelBackground","ZO_SharedWideRightPanelBackground","ZO_SharedWideLeftPanelBackground","ZO_SharedWideTallLeftPanelBackground","ZO_SharedRightBackground","ZO_SharedThinRightBackground","ZO_SharedWideRightBackground"}
local function overlay(parent,originals,anchor,vertical,reverse,chat)
    if not parent or not anchor then return end
    local layer=WM:CreateControl(nil,parent,chat and CT_BACKDROP or CT_TEXTURE)
    layer:SetAnchorFill(anchor);layer:SetMouseEnabled(false);layer:SetDrawLayer(DL_BACKGROUND);layer:SetDrawLevel(2)
    if chat then
        layer:SetCenterColor(.14,.018,.032,.52);layer:SetEdgeTexture("",1,1,1,0);layer:SetEdgeColor(.86,.64,.34,.95)
    else
        local r,g,b=.28,.035,.055
        if vertical then
            layer:ClearAnchors();local edge=reverse and BOTTOMLEFT or TOPLEFT;local right=reverse and BOTTOMRIGHT or TOPRIGHT;layer:SetAnchor(edge,anchor,edge);layer:SetAnchor(right,anchor,right);layer:SetHeight(68)
            if reverse then layer:SetGradientColors(ORIENTATION_VERTICAL,r,g,b,0,r,g,b,.56)
            else layer:SetGradientColors(ORIENTATION_VERTICAL,r,g,b,.56,r,g,b,0) end
        else
            if reverse then layer:SetGradientColors(ORIENTATION_HORIZONTAL,r,g,b,.52,r,g,b,.035)
            else layer:SetGradientColors(ORIENTATION_HORIZONTAL,r,g,b,.035,r,g,b,.52) end
        end
    end
    local old={}
    for _,c in ipairs(originals) do old[#old+1]={c,c:GetAlpha()} end
    patches[#patches+1]={layer=layer,old=old,chat=chat}
end
local function apply()
    for _,p in ipairs(patches or {}) do
        p.layer:SetHidden(not cfg.enabled);p.layer:SetAlpha(p.chat and 1 or (tonumber(cfg.opacity) or 40)/100)
        for _,entry in ipairs(p.old) do entry[1]:SetAlpha(cfg.enabled and 0 or entry[2]) end
    end
end
local held,oldLineFade
local function applyChat()
    local c=KEYBOARD_CHAT_SYSTEM and KEYBOARD_CHAT_SYSTEM.primaryContainer
    if not c then return end
    if cfg.keepChat and held~=c then
        c:AddFadeInReference();held=c;oldLineFade={}
        for _,w in ipairs(c.windows or {}) do
            if w.buffer and w.buffer.GetLineFade then
                local a,b=w.buffer:GetLineFade()
                oldLineFade[w.buffer]={a,b}
                w.buffer:SetLineFade(864000,864000);w.buffer:ShowFadedLines()
            end
        end
    elseif not cfg.keepChat and held then
        for buffer,values in pairs(oldLineFade or {}) do
            if values[1] and values[2] then buffer:SetLineFade(values[1],values[2]) end
        end
        held:RemoveFadeInReference();held=nil;oldLineFade=nil
    end
end

local function initialize()
    if patches then return end
    patches={}
    local top=ZO_TopBarBackground
    if top then overlay(ZO_TopBar,{top},top,true,false,false) end
    local bottom=ZO_KeybindStripMungeBackgroundTexture
    if bottom then overlay(ZO_KeybindStripMungeBackground,{bottom},bottom,true,true,false) end
    for _,n in ipairs(names) do
        local p=_G[n]
        if p then
            local originals={}
            for _,suffix in ipairs({"Left","Right","BG"}) do local c=p:GetNamedChild(suffix);if c then originals[#originals+1]=c end end
            if #originals>0 then overlay(p,originals,p,false,n:find("Left",1,true)~=nil,false) end
        end
    end
    if ZO_ChatWindow and ZO_ChatWindowBg then overlay(ZO_ChatWindow,{ZO_ChatWindowBg},ZO_ChatWindowBg,false,false,true) end
    if ZO_InteractWindow then
        for _,name in ipairs({"TopBG","BottomBG"}) do
            local original=ZO_InteractWindow:GetNamedChild(name)
            if original then
                local layer=WM:CreateControl(nil,ZO_InteractWindow,CT_TEXTURE)
                layer:SetAnchorFill(original);layer:SetMouseEnabled(false);layer:SetDrawLayer(DL_BACKGROUND);layer:SetDrawLevel(2)
                if name=="TopBG" then layer:SetGradientColors(ORIENTATION_VERTICAL,.28,.035,.055,0,.28,.035,.055,.85)
                else layer:SetGradientColors(ORIENTATION_VERTICAL,.28,.035,.055,.85,.28,.035,.055,0) end
                patches[#patches+1]={layer=layer,old={{original,original:GetAlpha()}}}
            end
        end
    end
    apply();applyChat()
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."Skin",EVENT_ADD_ON_LOADED)
    cfg=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Skin",{enabled=true,keepChat=true,lockpick=true,opacity=40})
    SLASH_COMMANDS["/havocbigpackskin"]=function(arg) cfg.enabled=arg=="an" or (arg~="aus" and not cfg.enabled);apply() end
    SLASH_COMMANDS["/havocbigpackopacity"]=function(arg)local n=tonumber(arg);if n then cfg.opacity=math.max(10,math.min(90,n));apply()end end
    SLASH_COMMANDS["/havocbigpackchat"]=function(arg)cfg.keepChat=arg=="an" or (arg~="aus" and not cfg.keepChat);applyChat()end
    EM:RegisterForEvent(ADDON.."Skin",EVENT_PLAYER_ACTIVATED,initialize)
end
EM:RegisterForEvent(ADDON.."Skin",EVENT_ADD_ON_LOADED,loaded)
