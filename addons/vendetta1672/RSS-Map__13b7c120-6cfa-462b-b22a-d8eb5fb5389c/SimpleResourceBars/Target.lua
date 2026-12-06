-- Target frame (LUI-style): name + champion points / level, class icon,
-- health bar with current / max and %, and Alliance War rank (players) or caption (NPCs).

local SRB = SimpleResourceBars
local Target = {}
SRB.Target = Target

local UNIT = "reticleover"
local HEALTH = COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH

local NEUTRAL_COLOR  = { 0.72, 0.58, 0.10, 1 }
local FRIENDLY_COLOR = { 0.20, 0.52, 0.13, 1 }
local ALLY_COLOR     = { 0.13, 0.40, 0.66, 1 }

local function FormatNumber(n)
    return ZO_CommaDelimitNumber(zo_round(n or 0))
end

local function Font(size)
    return string.format("$(BOLD_FONT)|%d|soft-shadow-thick", size)
end

local function BarColor()
    local sv = SRB.sv
    if not sv.targetColorByReaction then return sv.colors.health end
    local reaction = GetUnitReaction(UNIT)
    if reaction == UNIT_REACTION_HOSTILE then
        return sv.colors.health
    elseif reaction == UNIT_REACTION_NEUTRAL then
        return NEUTRAL_COLOR
    elseif reaction == UNIT_REACTION_PLAYER_ALLY then
        return ALLY_COLOR
    end
    return FRIENDLY_COLOR
end

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local function Label(name, parent, align)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetColor(1, 1, 1, 1)
    label:SetHorizontalAlignment(align)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetMaxLineCount(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetDrawLevel(5)
    return label
end

function Target.CreateUI()
    local wm = WINDOW_MANAGER
    local p = "SimpleResourceBars_Target"

    local win = wm:CreateTopLevelWindow(p)
    win:SetClampedToScreen(true)
    win:SetHandler("OnMoveStop", function(control)
        local x, y = control:GetCenter()
        local cx, cy = GuiRoot:GetCenter()
        SRB.sv.targetOffsetX = zo_round(x - cx)
        SRB.sv.targetOffsetY = zo_round(y - cy)
    end)
    Target.window = win

    local content = wm:CreateControl(p .. "Content", win, CT_CONTROL)
    content:SetAnchorFill(win)
    Target.content = content

    -- Top row: name (+ CP/level) and class icon
    local classIcon = wm:CreateControl(p .. "ClassIcon", content, CT_TEXTURE)
    classIcon:SetAnchor(TOPRIGHT, content, TOPRIGHT, 0, 0)
    Target.classIcon = classIcon

    local name = Label(p .. "Name", content, TEXT_ALIGN_LEFT)
    name:SetAnchor(TOPLEFT, content, TOPLEFT, 2, 0)
    name:SetAnchor(BOTTOMRIGHT, classIcon, BOTTOMLEFT, -6, 0)
    Target.nameLabel = name

    -- Health bar
    local bg = wm:CreateControl(p .. "BG", content, CT_BACKDROP)
    bg:SetEdgeTexture("", 1, 1, 1, 0)
    Target.bg = bg

    local fill = wm:CreateControl(p .. "Fill", bg, CT_STATUSBAR)
    fill:SetAnchor(TOPLEFT, bg, TOPLEFT, 1, 1)
    fill:SetAnchor(BOTTOMRIGHT, bg, BOTTOMRIGHT, -1, -1)
    fill:SetMinMax(0, 1)
    fill:SetDrawLevel(1)
    Target.fill = fill

    local shield = wm:CreateControl(p .. "Shield", bg, CT_STATUSBAR)
    shield:SetAnchor(TOPLEFT, bg, TOPLEFT, 1, 1)
    shield:SetAnchor(BOTTOMRIGHT, bg, BOTTOMRIGHT, -1, -1)
    shield:SetMinMax(0, 1)
    shield:SetValue(0)
    shield:SetDrawLevel(2)
    Target.shield = shield

    Target.valueLabel = Label(p .. "Value", bg, TEXT_ALIGN_LEFT)
    Target.valueLabel:SetAnchor(LEFT, bg, LEFT, 8, 0)
    Target.percentLabel = Label(p .. "Percent", bg, TEXT_ALIGN_RIGHT)
    Target.percentLabel:SetAnchor(RIGHT, bg, RIGHT, -8, 0)

    -- Bottom row: rank name / caption on the left, rank number + icon on the right
    local rankIcon = wm:CreateControl(p .. "RankIcon", content, CT_TEXTURE)
    rankIcon:SetAnchor(TOPRIGHT, bg, BOTTOMRIGHT, 0, 3)
    Target.rankIcon = rankIcon

    local rankLabel = Label(p .. "Rank", content, TEXT_ALIGN_RIGHT)
    rankLabel:SetAnchor(RIGHT, rankIcon, LEFT, -4, 0)
    Target.rankLabel = rankLabel

    local caption = Label(p .. "Caption", content, TEXT_ALIGN_LEFT)
    caption:SetAnchor(TOPLEFT, bg, BOTTOMLEFT, 2, 3)
    caption:SetAnchor(TOPRIGHT, rankLabel, TOPLEFT, -8, 0)
    Target.captionLabel = caption

    -- Outline while unlocked
    local moveBox = wm:CreateControl(p .. "MoveBox", win, CT_BACKDROP)
    moveBox:SetAnchorFill(win)
    moveBox:SetCenterColor(1, 1, 1, 0.08)
    moveBox:SetEdgeColor(1, 0.8, 0, 1)
    moveBox:SetEdgeTexture("", 1, 1, 2, 0)
    moveBox:SetDrawLevel(10)
    Target.moveBox = moveBox

    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    Target.fragment = fragment
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------
function Target.ApplyLayout()
    if not Target.window then return end
    local sv = SRB.sv
    local w, h, fs = sv.targetWidth, sv.height, sv.fontSize
    local rowH = fs + 8
    local iconSize = fs + 6

    local win = Target.window
    win:SetDimensions(w, rowH + h + 3 + rowH)
    win:ClearAnchors()
    win:SetAnchor(CENTER, GuiRoot, CENTER, sv.targetOffsetX, sv.targetOffsetY)
    win:SetMouseEnabled(sv.unlocked)
    win:SetMovable(sv.unlocked)
    Target.moveBox:SetHidden(not sv.unlocked)

    Target.classIcon:SetDimensions(iconSize, iconSize)
    Target.rankIcon:SetDimensions(iconSize, iconSize)

    local bg = Target.bg
    bg:ClearAnchors()
    bg:SetAnchor(TOPLEFT, Target.content, TOPLEFT, 0, rowH)
    bg:SetDimensions(w, h)
    bg:SetCenterColor(unpack(sv.colors.background))
    bg:SetEdgeColor(unpack(sv.colors.border))
    Target.shield:SetColor(unpack(sv.colors.shield))

    local font = Font(fs)
    Target.nameLabel:SetFont(Font(fs + 2))
    Target.nameLabel:SetHeight(rowH)
    for _, label in ipairs({ Target.valueLabel, Target.percentLabel, Target.captionLabel, Target.rankLabel }) do
        label:SetFont(font)
    end
    Target.captionLabel:SetHeight(rowH - 4)

    Target.ApplyDefaultFrameVisibility()
    Target.Refresh(true)
end

function Target.ApplyDefaultFrameVisibility()
    local frame = UNIT_FRAMES and UNIT_FRAMES:GetFrame(UNIT)
    if frame and frame.SetHiddenForReason then
        local hide = SRB.sv.showTarget and SRB.sv.hideDefaultTarget
        frame:SetHiddenForReason("SimpleResourceBars", hide)
    end
end

---------------------------------------------------------------------------
-- Updating
---------------------------------------------------------------------------
function Target.UpdateHealth(instant)
    local current, max = GetUnitPower(UNIT, HEALTH)
    if not max or max <= 0 then max = 1 end
    current = current or 0

    ZO_StatusBar_SmoothTransition(Target.fill, current, max, instant)

    local shieldValue = 0
    if SRB.sv.showShield then
        shieldValue = GetUnitAttributeVisualizerEffectInfo(UNIT, ATTRIBUTE_VISUAL_POWER_SHIELDING, STAT_MITIGATION, ATTRIBUTE_HEALTH, HEALTH) or 0
    end
    Target.shield:SetMinMax(0, max)
    Target.shield:SetValue(zo_min(shieldValue, max))

    local text = FormatNumber(current) .. " / " .. FormatNumber(max)
    if shieldValue > 0 then
        text = text .. "  (+" .. FormatNumber(shieldValue) .. ")"
    end
    Target.valueLabel:SetText(text)
    Target.valueLabel:SetHidden(not SRB.sv.showValues)

    if IsUnitDead(UNIT) then
        Target.percentLabel:SetText(GetString(SI_UNIT_FRAME_STATUS_DEAD))
    else
        Target.percentLabel:SetText(zo_round(current / max * 100) .. "%")
    end
    Target.percentLabel:SetHidden(not SRB.sv.showPercent)
end

local function ShowPreview()
    Target.content:SetHidden(false)
    Target.nameLabel:SetText("Target")
    Target.classIcon:SetHidden(true)
    Target.rankIcon:SetHidden(true)
    Target.rankLabel:SetText("")
    Target.captionLabel:SetText("(move me)")
    Target.fill:SetColor(unpack(SRB.sv.colors.health))
    ZO_StatusBar_SmoothTransition(Target.fill, 1, 1, true)
    Target.shield:SetValue(0)
    Target.valueLabel:SetText("10,000 / 10,000")
    Target.percentLabel:SetText("100%")
end

function Target.Refresh(instant)
    if not Target.window then return end
    local sv = SRB.sv

    if not sv.showTarget then
        Target.content:SetHidden(true)
        return
    end
    if not DoesUnitExist(UNIT) then
        if sv.unlocked then
            ShowPreview()
        else
            Target.content:SetHidden(true)
        end
        return
    end
    Target.content:SetHidden(false)

    local isPlayer = IsUnitPlayer(UNIT)

    -- Name + champion points / level
    local name
    if isPlayer then
        name = ZO_GetPrimaryPlayerNameFromUnitTag(UNIT)
    else
        name = zo_strformat("<<1>>", GetUnitName(UNIT))
    end
    local level = ""
    if IsUnitChampion(UNIT) then
        level = ZO_GetChampionIconMarkupString(sv.fontSize + 2) .. " " .. GetUnitEffectiveChampionPoints(UNIT)
    else
        local lvl = GetUnitLevel(UNIT)
        local reaction = GetUnitReaction(UNIT)
        if lvl and lvl > 0 and (isPlayer or reaction == UNIT_REACTION_HOSTILE or reaction == UNIT_REACTION_NEUTRAL) then
            level = tostring(lvl)
        end
    end
    Target.nameLabel:SetText(level ~= "" and (name .. "   " .. level) or name)

    -- Class icon
    local classId = isPlayer and GetUnitClassId(UNIT) or 0
    local showClass = sv.targetShowClass and isPlayer and classId and classId > 0
    if showClass then
        Target.classIcon:SetTexture(ZO_GetClassIcon(classId))
    end
    Target.classIcon:SetHidden(not showClass)

    -- Rank (players) or caption (NPCs)
    if isPlayer then
        local rank = GetUnitAvARank(UNIT)
        if sv.targetShowRank then
            Target.captionLabel:SetText(zo_strformat("<<1>>", GetAvARankName(GetUnitGender(UNIT), rank)))
            Target.rankLabel:SetText(tostring(rank))
            Target.rankIcon:SetTexture(GetAvARankIcon(rank))
            Target.rankIcon:SetColor(GetAllianceColor(GetUnitAlliance(UNIT)):UnpackRGBA())
            Target.rankIcon:SetHidden(false)
        else
            Target.captionLabel:SetText("")
            Target.rankLabel:SetText("")
            Target.rankIcon:SetHidden(true)
        end
    else
        local caption = GetUnitCaption(UNIT)
        Target.captionLabel:SetText(caption and caption ~= "" and zo_strformat("<<1>>", caption) or "")
        Target.rankLabel:SetText("")
        Target.rankIcon:SetHidden(true)
    end

    Target.fill:SetColor(unpack(BarColor()))
    Target.UpdateHealth(instant)
end

---------------------------------------------------------------------------
-- Events / setup
---------------------------------------------------------------------------
function Target.Initialize()
    Target.CreateUI()

    local ns = SRB.name .. "_Target"
    local em = EVENT_MANAGER

    em:RegisterForEvent(ns, EVENT_RETICLE_TARGET_CHANGED, function() Target.Refresh(true) end)

    em:RegisterForEvent(ns, EVENT_POWER_UPDATE, function(_, unitTag, _, powerType)
        if unitTag == UNIT and powerType == HEALTH and SRB.sv.showTarget then
            Target.UpdateHealth(false)
        end
    end)
    em:AddFilterForEvent(ns, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, UNIT)

    for _, event in ipairs({
        EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED,
        EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED,
        EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED,
    }) do
        em:RegisterForEvent(ns, event, function(_, unitTag, visual)
            if unitTag == UNIT and visual == ATTRIBUTE_VISUAL_POWER_SHIELDING and SRB.sv.showTarget then
                Target.UpdateHealth(false)
            end
        end)
        em:AddFilterForEvent(ns, event, REGISTER_FILTER_UNIT_TAG, UNIT)
    end

    em:RegisterForEvent(ns, EVENT_UNIT_DEATH_STATE_CHANGED, function(_, unitTag)
        if unitTag == UNIT then Target.Refresh(true) end
    end)
    em:AddFilterForEvent(ns, EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG, UNIT)

    em:RegisterForEvent(ns, EVENT_PLAYER_ACTIVATED, function()
        Target.ApplyDefaultFrameVisibility()
        Target.Refresh(true)
    end)
end

function Target.AddSettings(panel, LHAS)
    local sv = SRB.sv
    local d = SRB.defaults
    local function refresh() Target.ApplyLayout() end

    panel:AddSetting({ type = LHAS.ST_SECTION, label = "Target Frame" })

    local function Checkbox(label, key)
        panel:AddSetting({
            type = LHAS.ST_CHECKBOX, label = label, default = d[key],
            getFunction = function() return sv[key] end,
            setFunction = function(v) sv[key] = v; refresh() end,
        })
    end
    local function Slider(label, key, min, max, step)
        panel:AddSetting({
            type = LHAS.ST_SLIDER, label = label, min = min, max = max, step = step, default = d[key],
            getFunction = function() return sv[key] end,
            setFunction = function(v) sv[key] = v; refresh() end,
        })
    end

    Checkbox("Show target frame", "showTarget")
    Checkbox("Hide default target frame", "hideDefaultTarget")
    Checkbox("Color bar by reaction (hostile / neutral / friendly)", "targetColorByReaction")
    Checkbox("Show class icon", "targetShowClass")
    Checkbox("Show Alliance War rank", "targetShowRank")
    Slider("Target horizontal position", "targetOffsetX", -1200, 1200, 5)
    Slider("Target vertical position", "targetOffsetY", -700, 700, 5)
    Slider("Target width", "targetWidth", 150, 700, 5)
end
