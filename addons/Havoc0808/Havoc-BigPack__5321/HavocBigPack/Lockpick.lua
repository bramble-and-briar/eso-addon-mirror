local HavocBigPack = HavocBigPack
-- Havoc BigPack: visual in-game lockpicking indicators, never automates input.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local cfg,marks,watch
local function update()
    if not marks then return end
    local active=cfg.lockpick~=false and LOCK_PICK and not LOCK_PICK.control:IsHidden() and (SCENE_MANAGER:IsShowing("lockpickKeyboard") or SCENE_MANAGER:IsShowing("lockpickGamepad"))
    for i,mark in ipairs(marks) do
        local solved=active and IsChamberSolved(i)
        local release=active and not solved and LOCK_PICK.settingChamberIndex==i and GetSettingChamberStress()>.2
        mark.frame:SetHidden(not (solved or release))
        if solved or release then
            mark.frame:SetCenterColor(solved and .10 or .45,solved and .025 or .01,.025,.94)
            mark.icon:SetColor(1,.82,.42,1)
        end
    end
end
local function initialize()
    if marks or not LOCK_PICK or not LOCK_PICK.springs then return end
    marks={}
    for i=1,NUM_LOCKPICK_CHAMBERS do
        local spring=LOCK_PICK.springs[i]
        local frame=WM:CreateControl(nil,LOCK_PICK.control,CT_BACKDROP)
        frame:SetDimensions(28,28);frame:SetAnchor(BOTTOM,spring.pin,TOP,0,-6);frame:SetDrawTier(DT_HIGH);frame:SetDrawLayer(DL_OVERLAY);frame:SetEdgeTexture("",1,1,1,0);frame:SetEdgeColor(.94,.76,.39,1);frame:SetMouseEnabled(false);frame:SetHidden(true)
        local icon=WM:CreateControl(nil,frame,CT_TEXTURE);icon:SetAnchorFill(frame);icon:SetTexture("EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_equipped.dds");icon:SetMouseEnabled(false)
        marks[i]={frame=frame,icon=icon}
    end
    watch=WM:CreateControl(nil,LOCK_PICK.control,CT_CONTROL);watch:SetDimensions(1,1);watch:SetAnchor(TOPLEFT,LOCK_PICK.control,TOPLEFT);watch:SetMouseEnabled(false)
    local nextUpdate=0
    watch:SetHandler("OnUpdate",function()local now=GetFrameTimeMilliseconds();if now>=nextUpdate then nextUpdate=now+30;update() end end)
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."Lockpick",EVENT_ADD_ON_LOADED)
    cfg=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Skin",{lockpick=true})
    SLASH_COMMANDS["/havocbigpacklockpick"]=function(arg)cfg.lockpick=arg=="an" or (arg~="aus" and not cfg.lockpick);update()end
    EM:RegisterForEvent(ADDON.."Lockpick",EVENT_PLAYER_ACTIVATED,initialize)
end
EM:RegisterForEvent(ADDON.."Lockpick",EVENT_ADD_ON_LOADED,loaded)
