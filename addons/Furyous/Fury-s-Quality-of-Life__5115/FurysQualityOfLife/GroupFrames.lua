-- Fury's Quality of Life - group frames and group companions (2026.12.12.01)
-- Idea from Bandits User Interface by secretrob and Hoft (credited on the ESOUI page and in the
-- README). Our own code.
--
-- Group frames: one row per group member, tanks first, then healers, then damage. Each row has
-- the role icon (in the role's color, so it never depends on color alone), the @name, CP or
-- level, and health in points and percent; the bar is filled in the role's color. Out of support range the
-- row fades; a dead member's bar turns black with a skull and "Dead", with an optional sound.
-- Up to 4 members: one column with two lines per row. 5 to 12 (trials): two columns of 6.
--
-- Group companions: every companion in your group (yours too), with its owner's @name beside
-- its name, level and health. Solo, your own companion. A downed companion's bar turns black.
--
-- Nothing runs while both are off: no events, no controls are made until one is turned on.

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "Group"
local PREFIX = "FurysQualityOfLife_Group"
local COMPANION_PREFIX = "FurysQualityOfLife_Companions"

local SMALL_MAX = 4              -- up to this many: one column, two lines per row
local PER_COLUMN = 6             -- trials: two columns of 6
local SMALL_W, SMALL_H = 240, 40
-- 2026.12.12.20 (Albert: "things getting cut off in group frames"): every row has two lines now,
-- the name on top and CP, health points and percent under it, so nothing is cut or overlaps.
local LARGE_W, LARGE_H = 240, 40
local COMPANION_W, COMPANION_H = 240, 40
local INFO_W = 140                       -- one-line rows: level, health points and percent
local ICON_W = 24
local ROW_GAP = 4
local COL_GAP = 14
local FAR_ALPHA = 0.4            -- out of support range, or offline
local LATER_MS = 200             -- group changes come in bursts; lay out once they settle
local SKULL = "EsoUI/Art/TargetMarkers/Target_White_Skull_64.dds"
local DEATH_SOUND = SOUNDS.DEATH_RECAP_KILLING_BLOW_SHOWN

local ROLE_ORDER = { [LFG_ROLE_TANK] = 1, [LFG_ROLE_HEAL] = 2, [LFG_ROLE_DPS] = 3 }
local ROLE_COLOR = {
    [LFG_ROLE_TANK] = ZO_ColorDef:New("5CC2FF"),
    [LFG_ROLE_HEAL] = ZO_ColorDef:New("5EE6A0"),
    [LFG_ROLE_DPS]  = ZO_ColorDef:New("F09A5C"),
}
local ROLE_FILL = {
    [LFG_ROLE_TANK] = { ZO_ColorDef:New("6FB8E6"), ZO_ColorDef:New("245A86") },
    [LFG_ROLE_HEAL] = { ZO_ColorDef:New("7FD8A8"), ZO_ColorDef:New("2F7F55") },
    [LFG_ROLE_DPS]  = { ZO_ColorDef:New("E89A6A"), ZO_ColorDef:New("8C4320") },
}
local NO_ROLE_FILL = { QOL.Theme.VIOLET, QOL.Theme.EDGE }   -- 2026.12.19.05: the theme's accent
local COMPANION_FILL = { ZO_ColorDef:New("7FD8A8"), ZO_ColorDef:New("3F9A6C") }
local BLACK = ZO_ColorDef:New("000000")

local groupPiece, companionPiece
local memberRows, companionRows = {}, {}
local rowOfTag = {}              -- unit tag -> the row showing it (members and companions)

-- 2026.12.12.27 (Albert: "the recipients of horn, so I know not to cast it"): a horn icon on
-- every member who has a horn buff right now.
-- 2026.12.13.17 (Albert picked A2): it looks for the horn buffs themselves. Before, any raised max
-- magicka or stamina lit it (sets, other buffs), so it showed with no horn up. Buff ids: War Horn
-- 38564, Sturdy Horn 40221, Aggressive Horn 40224 (cast 38563/40220/40223), the same ids
-- LibCombat and Hodor's Reflexes use.
-- Idea from Bandits User Interface's group buff icons (credited on the ESOUI page).
local HORN_ICON = "esoui/art/icons/ability_ava_003_a.dds"
local HORN = NAME .. "Horn"
local HORN_BUFFS = { [38564] = true, [40221] = true, [40224] = true }

-- skip: a buff id that is fading right now (it may still be listed while the event runs)
local function HasHorn(tag, skip)
    if not tag or tag == "" then return false end
    for i = 1, GetNumBuffs(tag) do
        local abilityId = select(11, GetUnitBuffInfo(tag, i))
        if HORN_BUFFS[abilityId] and abilityId ~= skip then return true end
    end
    return false
end
local listening = false
local gameGroupHidden, gameCompanionHidden = false, false

------------------------------------------------------------------------------
-- One row
------------------------------------------------------------------------------
local function Label(name, parent, size)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|" .. size .. "|soft-shadow-thick"))
    label:SetDrawLevel(5)
    label:SetMaxLineCount(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    QOL.Theme.Paint(label, QOL.Theme.TEXT)
    return label
end

local MemberTip   -- defined below
local MemberMenu  -- defined below

local function MakeRow(name, parent, piece, withIcon)
    local T = QOL.Theme
    local row = {}
    row.control = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    piece.DragFrom(row.control)   -- drags only while unlocked
    row.withIcon = withIcon
    -- 2026.12.12.21 (Albert: "more information when I hover over their names"): member rows
    -- take the mouse for their tip; clicks still only drag while you move your windows.
    if withIcon then QOL.Theme.Tip(row.control, function() return MemberTip(row) end) end
    -- 2026.12.14.18 (Albert: "right clicking a name should give you the standard group member
    -- options"): right-click opens the game's own group member menu (see MemberMenu).
    if withIcon then
        row.control:SetHandler("OnMouseUp", function(control, button, upInside)
            if button == MOUSE_BUTTON_INDEX_RIGHT and upInside and not piece.Moving() then
                MemberMenu(row, control)
            end
        end, "FuryMenu")
    end
    if withIcon then
        row.icon = WINDOW_MANAGER:CreateControl(name .. "Role", row.control, CT_TEXTURE)
        row.icon:SetDimensions(20, 20)
        row.icon:SetAnchor(LEFT, row.control, LEFT, 2, 0)
        row.icon:SetDrawLevel(3)
    end
    row.bar = WINDOW_MANAGER:CreateControl(name .. "Bar", row.control, CT_CONTROL)
    row.bar:SetAnchor(TOPLEFT, row.control, TOPLEFT, withIcon and ICON_W + 2 or 0, 0)
    row.bar:SetAnchor(BOTTOMRIGHT, row.control, BOTTOMRIGHT, 0, 0)
    local frame = T.Rect(name .. "Frame", row.bar, T.EDGE, DL_BACKGROUND, 1)
    frame:SetAnchorFill(row.bar)
    row.back = T.Rect(name .. "Back", row.bar, T.VOID, DL_BACKGROUND, 2)
    row.back:SetAnchor(TOPLEFT, row.bar, TOPLEFT, 1, 1)
    row.back:SetAnchor(BOTTOMRIGHT, row.bar, BOTTOMRIGHT, -1, -1)
    row.fill = WINDOW_MANAGER:CreateControl(name .. "Fill", row.bar, CT_TEXTURE)
    row.fill:SetDrawLayer(DL_BACKGROUND)
    row.fill:SetDrawLevel(3)
    row.skull = WINDOW_MANAGER:CreateControl(name .. "Skull", row.bar, CT_TEXTURE)
    row.skull:SetTexture(SKULL)
    row.skull:SetDimensions(18, 18)
    row.skull:SetDrawLevel(6)
    row.skull:SetHidden(true)
    -- 2026.12.12.22 (Albert: "need a leader star"): the game's own leader star, top right.
    if withIcon then
        row.leader = WINDOW_MANAGER:CreateControl(name .. "Leader", row.bar, CT_TEXTURE)
        row.leader:SetTexture("EsoUI/Art/UnitFrames/groupIcon_leader.dds")
        row.leader:SetDimensions(18, 18)
        row.leader:SetAnchor(TOPRIGHT, row.bar, TOPRIGHT, -4, 1)
        row.leader:SetDrawLevel(6)
        row.leader:SetHidden(true)
        row.horn = WINDOW_MANAGER:CreateControl(name .. "Horn", row.bar, CT_TEXTURE)
        row.horn:SetTexture(HORN_ICON)
        row.horn:SetDimensions(18, 18)
        row.horn:SetAnchor(TOPRIGHT, row.bar, TOPRIGHT, -24, 1)
        row.horn:SetDrawLevel(6)
        row.horn:SetHidden(true)
    end
    row.name = Label(name .. "Name", row.bar, 16)
    row.info = Label(name .. "Info", row.bar, 14)
    QOL.Theme.Paint(row.info, QOL.Theme.SUB)
    return row
end

-- Two lines (small group) or one line with the info on the right (trials, companions).
local function SizeRow(row, w, h, twoLines)
    if row.w == w and row.h == h and row.twoLines == twoLines then return end
    row.w, row.h, row.twoLines = w, h, twoLines
    row.control:SetDimensions(w, h)
    local barW = w - (row.withIcon and ICON_W + 2 or 0)
    row.barW = barW - 2
    row.fill:ClearAnchors()
    row.fill:SetAnchor(TOPLEFT, row.back, TOPLEFT, 0, 0)
    row.fill:SetHeight(h - 2)
    row.name:ClearAnchors()
    row.info:ClearAnchors()
    row.info:SetHorizontalAlignment(twoLines and TEXT_ALIGN_LEFT or TEXT_ALIGN_RIGHT)
    if twoLines then
        row.name:SetAnchor(TOPLEFT, row.bar, TOPLEFT, 8, 1)
        row.name:SetWidth(barW - 52)   -- room for the horn and the leader star
        row.info:SetAnchor(BOTTOMLEFT, row.bar, BOTTOMLEFT, 8, -1)
        row.info:SetWidth(barW - 40)
        row.skull:ClearAnchors()
        row.skull:SetAnchor(RIGHT, row.bar, RIGHT, -6, 0)
    else
        row.info:SetAnchor(RIGHT, row.bar, RIGHT, -7, 0)
        row.info:SetWidth(INFO_W)
        row.name:SetAnchor(LEFT, row.bar, LEFT, 7, 0)
        row.name:SetWidth(barW - INFO_W - 14)
        row.skull:ClearAnchors()
        row.skull:SetAnchor(RIGHT, row.info, LEFT, -2, 0)
    end
end

local function Percent(tag)
    local current, max = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
    if not max or max <= 0 then return 0 end
    return zo_clamp(current / max, 0, 1)
end

-- The hover tip: character and @name, class and role, CP or level, exact health, zone.
function MemberTip(row)
    local tag = row.tag
    if not tag then return GetString(SI_FURYSQUALITYOFLIFE_A_SAMPLE_ROW_SHOWN_WHILE_YOU) end
    local display = GetUnitDisplayName(tag)
    local character = zo_strformat("<<1>>", GetUnitName(tag))
    local lines = { "|cFFFFFF" .. ((display and display ~= "") and display or character) .. "|r" }
    if display and display ~= "" then lines[#lines + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CHARACTER_NAME_LINE), character) end
    local class = zo_strformat("<<1>>", GetUnitClass(tag))
    local role = GetString("SI_LFGROLE", GetGroupMemberSelectedRole(tag))
    lines[#lines + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CLASS_ROLE_LINE), class, role)
    local cp = GetUnitChampionPoints(tag)
    lines[#lines + 1] = (cp and cp > 0) and zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CHAMPION_POINTS_LINE), tostring(cp)) or zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_LEVEL_LINE), tostring(GetUnitLevel(tag)))
    local current, max = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
    if max and max > 0 then
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_HEALTH_LINE), LibFury.Num(current or 0), LibFury.Num(max))
    end
    local zone = GetUnitZone(tag)
    if zone and zone ~= "" then lines[#lines + 1] = GetString(SI_FURYSQUALITYOFLIFE_ZONE) .. zo_strformat("<<1>>", zone) end
    if IsUnitGrouped("player") and IsUnitGroupLeader(tag) then lines[#lines + 1] = GetString(SI_FURYSQUALITYOFLIFE_GROUP_LEADER) end
    if HasHorn(tag) then lines[#lines + 1] = GetString(SI_FURYSQUALITYOFLIFE_HAS_HORN_RIGHT_NOW) end
    if row.offline then lines[#lines + 1] = GetString(SI_FURYSQUALITYOFLIFE_OFFLINE) end
    return table.concat(lines, "\n")
end

-- The right-click menu: the same items, in the same order, with the same game dialogs as the
-- game's own Group window (ZO_GroupList_Keyboard:GroupListRow_OnMouseUp in the game's
-- ingame/group/keyboard/zo_grouplist_keyboard.lua). Only the row data is read from the unit tag.
function MemberMenu(row, control)
    local tag = row.tag
    if not tag or not IsUnitGrouped("player") then return end
    QOL.Theme.HideTip()
    local data = {
        unitTag = tag,
        displayName = GetUnitDisplayName(tag),
        characterName = GetUnitName(tag),
        isPlayer = AreUnitsEqual(tag, "player"),
        online = IsUnitOnline(tag),
    }
    local playerIsLeader = IsUnitGroupLeader("player")
    ClearMenu()
    if data.isPlayer then
        AddMenuItem(GetString(SI_GROUP_LIST_MENU_LEAVE_GROUP), function() ZO_Dialogs_ShowDialog("GROUP_LEAVE_DIALOG") end)
    elseif data.online then
        if IsChatSystemAvailableForCurrentPlatform() then
            AddMenuItem(GetString(SI_SOCIAL_LIST_PANEL_WHISPER), function() StartChatInput("", CHAT_CHANNEL_WHISPER, data.characterName) end)
        end
        AddMenuItem(GetString(SI_SOCIAL_MENU_VISIT_HOUSE), function() JumpToHouse(data.displayName) end)
        if not ZO_IsTributeLocked() then
            AddMenuItem(GetString(SI_SOCIAL_MENU_TRIBUTE_INVITE), function() InviteToTributeByDisplayName(data.displayName) end)
        end
        AddMenuItem(GetString(SI_SOCIAL_MENU_JUMP_TO_PLAYER), function() JumpToGroupMember(data.characterName) end)
    end
    if not data.isPlayer and not IsFriend(data.displayName) and not IsIgnored(data.displayName) then
        AddMenuItem(GetString(SI_SOCIAL_MENU_ADD_FRIEND), function() ZO_Dialogs_ShowDialog("REQUEST_FRIEND", { name = data.displayName }) end)
    end
    if IsGroupModificationAvailable() then
        local needsVote = DoesGroupModificationRequireVote()
        if playerIsLeader and not needsVote then
            if data.isPlayer then
                AddMenuItem(GetString(SI_GROUP_LIST_MENU_DISBAND_GROUP), function() ZO_Dialogs_ShowDialog("GROUP_DISBAND_DIALOG") end)
            else
                AddMenuItem(GetString(SI_GROUP_LIST_MENU_KICK_FROM_GROUP), function() GroupKick(data.unitTag) end)
            end
        end
        if needsVote and not data.isPlayer then
            AddMenuItem(GetString(SI_GROUP_LIST_MENU_VOTE_KICK_FROM_GROUP), function()
                BeginGroupElection(GROUP_ELECTION_TYPE_KICK_MEMBER, ZO_GROUP_ELECTION_DESCRIPTORS.NONE, data.unitTag)
            end)
        end
    end
    if playerIsLeader and not data.isPlayer and data.online then
        AddMenuItem(GetString(SI_GROUP_LIST_MENU_PROMOTE_TO_LEADER), function()
            ZO_Dialogs_ShowDialog("GROUP_PROMOTE_LEADER", data, { mainTextParams = { data.characterName, data.displayName } })
        end)
    end
    ShowMenu(control)
end

local function LevelText(tag)
    local cp = GetUnitChampionPoints(tag)
    if cp and cp > 0 then return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CP_N), tostring(cp)) end
    return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_LV_N), tostring(GetUnitLevel(tag)))
end

-- 2026.12.12.19 (Albert: "I need to see the members health points"): health points, short:
-- 950, 32.5k, 1.2M.
local function Points(n)
    if n >= 1000000 then return (zo_round(n / 100000) / 10) .. "M" end
    if n >= 1000 then return (zo_round(n / 100) / 10) .. "k" end
    return tostring(zo_round(n))
end

local function InfoText(level, points, pct)
    return level .. "  " .. Points(points) .. "  " .. zo_round(pct * 100) .. "%"
end

-- Health only: the fill, the points and the percent (called on every health change).
local function PaintHealth(row)
    local tag = row.tag
    if row.dead or row.offline then return end
    -- 2026.12.12.23 (Albert): the number is their MAX health; the percent is how full it is.
    local _, max = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
    local pct = Percent(tag)
    row.fill:SetWidth(zo_max(row.barW * pct, 0.01))
    local text = InfoText(row.levelText, max or 0, pct)
    if text ~= row.shownText then
        row.shownText = text
        row.info:SetText(text)
    end
end

local function PaintRange(row)
    local far = row.offline or (QOL.SV().groupFade and row.tag ~= "player" and row.tag ~= "companion"
        and not IsUnitInGroupSupportRange(row.tag))
    row.control:SetAlpha(far and FAR_ALPHA or 1)
end

-- Everything on the row.
local function PaintRow(row)
    local tag = row.tag
    row.offline = not row.isCompanion and tag ~= "player" and not IsUnitOnline(tag)
    row.dead = not row.offline and IsUnitDead(tag)
    row.levelText = LevelText(tag)
    row.shownText = nil
    if row.isCompanion then
        row.name:SetText(GetUnitName(tag) .. "  |cB4B0D8" .. (row.owner or "") .. "|r")
    else
        local name = GetUnitDisplayName(tag)
        if not name or name == "" then name = GetUnitName(tag) end
        row.name:SetText(name)
    end
    local fillColors
    if row.icon then
        local role = GetGroupMemberSelectedRole(tag)
        if tag == "player" and not IsUnitGrouped("player") then role = GetSelectedLFGRole() end
        local icon = ZO_GetKeyboardRoleIcon(role)
        row.icon:SetHidden(icon == nil)
        if icon then
            row.icon:SetTexture(icon)
            QOL.Theme.Paint(row.icon, (row.dead or row.offline) and QOL.Theme.SUB or ROLE_COLOR[role])
        end
        fillColors = ROLE_FILL[role] or NO_ROLE_FILL
    else
        fillColors = COMPANION_FILL
    end
    row.skull:SetHidden(not row.dead)
    if row.leader then row.leader:SetHidden(not (IsUnitGrouped("player") and IsUnitGroupLeader(tag))) end
    if row.horn then row.horn:SetHidden(not HasHorn(tag)) end
    if row.dead then
        -- dead: the whole bar black (no color), a skull and the word, never color alone
        row.fill:SetWidth(row.barW)
        row.fill:SetColor(1, 1, 1, 1)
        QOL.Theme.Fade(row.fill, BLACK, BLACK)
        row.info:SetText(row.isCompanion and (GetString(SI_FURYSQUALITYOFLIFE_DOWN)) or GetString(SI_UNIT_FRAME_STATUS_DEAD))
    elseif row.offline then
        row.fill:SetWidth(0.01)
        row.info:SetText(GetString(SI_UNIT_FRAME_STATUS_OFFLINE))
    else
        QOL.Theme.Fade(row.fill, fillColors[1], fillColors[2])
        PaintHealth(row)
    end
    PaintRange(row)
end

-- 2026.12.12.12 (Albert: "when doing a move my windows mock up 12 players in the group and a few
-- companions"): while you move your windows, sample rows fill the frames like a full trial, so you
-- can place them at their real size. Nothing here reads the game; the rows take no events.
local SAMPLE_MEMBERS, SAMPLE_COMPANIONS = {}, {}
do
    local roles = { { LFG_ROLE_TANK, "Tank", 2 }, { LFG_ROLE_HEAL, "Healer", 2 }, { LFG_ROLE_DPS, "Damage", 8 } }
    local health = { 1, 0.85, 0.62, 1, 0.4, 0.93, 1, 0.71, 0, 0.55, 1, 0.88 }
    for _, kind in ipairs(roles) do
        for n = 1, kind[3] do
            local k = #SAMPLE_MEMBERS + 1
            SAMPLE_MEMBERS[k] = { sample = true, role = kind[1], name = "@Sample" .. kind[2] .. n,
                level = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CP_N), tostring(2400 - k * 37)), pct = health[k], dead = health[k] == 0, leader = k == 1, horn = k == 2 or k == 6,
                max = kind[1] == LFG_ROLE_TANK and 46800 or kind[1] == LFG_ROLE_HEAL and 27400 or 23900 }
        end
    end
    local companions = { { "Bastian", "@SampleTank1", 0.9 }, { "Mirri", "@SampleDamage3", 0.6 }, { "Isobel", "@SampleHealer2", 1 } }
    for k, c in ipairs(companions) do
        SAMPLE_COMPANIONS[k] = { sample = true, name = c[1], owner = c[2], level = GetString(SI_FURYSQUALITYOFLIFE_LV_20), pct = c[3], max = 15200 }
    end
end

local function PaintSample(row, sample)
    row.dead, row.offline = sample.dead, false
    if row.isCompanion then
        row.name:SetText(sample.name .. "  |cB4B0D8" .. sample.owner .. "|r")
    else
        row.name:SetText(sample.name)
    end
    local fillColors = COMPANION_FILL
    if row.icon then
        local icon = ZO_GetKeyboardRoleIcon(sample.role)
        row.icon:SetHidden(icon == nil)
        if icon then
            row.icon:SetTexture(icon)
            QOL.Theme.Paint(row.icon, sample.dead and QOL.Theme.SUB or ROLE_COLOR[sample.role])
        end
        fillColors = ROLE_FILL[sample.role] or NO_ROLE_FILL
    end
    row.skull:SetHidden(not sample.dead)
    if row.leader then row.leader:SetHidden(not sample.leader) end
    if row.horn then row.horn:SetHidden(not sample.horn) end
    if sample.dead then
        row.fill:SetWidth(row.barW)
        row.fill:SetColor(1, 1, 1, 1)
        QOL.Theme.Fade(row.fill, BLACK, BLACK)
        row.info:SetText(row.isCompanion and (GetString(SI_FURYSQUALITYOFLIFE_DOWN)) or GetString(SI_UNIT_FRAME_STATUS_DEAD))
    else
        QOL.Theme.Fade(row.fill, fillColors[1], fillColors[2])
        row.fill:SetWidth(zo_max(row.barW * sample.pct, 0.01))
        row.info:SetText(InfoText(sample.level, sample.max, sample.pct))
    end
    row.control:SetAlpha(1)
end

------------------------------------------------------------------------------
-- Who is in the group, and where each row goes
------------------------------------------------------------------------------
local function Members()
    local list = {}
    local size = GetGroupSize()
    for i = 1, size do
        local tag = GetGroupUnitTagByIndex(i)
        if tag then
            list[#list + 1] = { tag = tag, index = i, order = ROLE_ORDER[GetGroupMemberSelectedRole(tag)] or 4 }
        end
    end
    table.sort(list, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.index < b.index
    end)
    return list
end

local function Companions()
    local list = {}
    if IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            local companionTag = tag and GetCompanionUnitTagByGroupUnitTag(tag)
            if companionTag and DoesUnitExist(companionTag) then
                list[#list + 1] = { tag = companionTag, owner = GetUnitDisplayName(tag) }
            end
        end
    elseif HasActiveCompanion() and DoesUnitExist("companion") then
        list[#list + 1] = { tag = "companion", owner = GetUnitDisplayName("player") }
    end
    return list
end

local function HideUnused(rows, from)
    for i = from, #rows do
        rows[i].control:SetHidden(true)
        rows[i].tag = nil
    end
end

local function LayoutGroup()
    local sv = QOL.SV()
    if not sv.groupFrames then return end
    if not groupPiece then
        groupPiece = QOL.HudPiece(PREFIX, { x = "groupX", y = "groupY", move = "groupMove" }, { TOPLEFT, TOPLEFT, 20, 220 })
        QOL.Theme.Tip(groupPiece.win, GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_GROUP))
    end
    local list = Members()
    -- solo: show yourself with "Show when solo" on (2026.12.12.04); while moving, a full trial of samples
    if groupPiece.Moving() then
        list = SAMPLE_MEMBERS
    elseif #list == 0 and sv.groupAlways then
        list = { { tag = "player" } }
    end
    local large = #list > SMALL_MAX
    local w, h = large and LARGE_W or SMALL_W, large and LARGE_H or SMALL_H
    for k, member in ipairs(list) do
        local row = memberRows[k]
        if not row then
            row = MakeRow(PREFIX .. "Row" .. k, groupPiece.body, groupPiece, true)
            memberRows[k] = row
        end
        SizeRow(row, w, h, true)
        local column, line = 0, k - 1
        if large then column, line = zo_floor((k - 1) / PER_COLUMN), (k - 1) % PER_COLUMN end
        row.control:ClearAnchors()
        row.control:SetAnchor(TOPLEFT, groupPiece.body, TOPLEFT, column * (w + COL_GAP), line * (h + ROW_GAP))
        row.control:SetHidden(false)
        row.control:SetMouseEnabled(true)   -- for the hover tip (2026.12.12.21)
        if member.sample then
            row.tag = nil
            PaintSample(row, member)
        else
            row.tag = member.tag
            rowOfTag[member.tag] = row
            PaintRow(row)
        end
    end
    HideUnused(memberRows, #list + 1)
    local columns = large and 2 or 1
    local lines = large and zo_min(#list, PER_COLUMN) or zo_max(#list, 1)
    groupPiece.win:SetDimensions(columns * w + (columns - 1) * COL_GAP, lines * (h + ROW_GAP) - ROW_GAP)
    groupPiece.Place()
    groupPiece.Show(#list > 0)
end

local function LayoutCompanions()
    local sv = QOL.SV()
    if not sv.groupCompanions then return end
    if not companionPiece then
        companionPiece = QOL.HudPiece(COMPANION_PREFIX, { x = "companionX", y = "companionY", move = "companionMove" }, { TOPLEFT, TOPLEFT, 20, 560 })
        QOL.Theme.Tip(companionPiece.win, GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_GROUP_2))
    end
    local list = Companions()
    if companionPiece.Moving() then list = SAMPLE_COMPANIONS end
    for k, companion in ipairs(list) do
        local row = companionRows[k]
        if not row then
            row = MakeRow(COMPANION_PREFIX .. "Row" .. k, companionPiece.body, companionPiece, false)
            row.isCompanion = true
            companionRows[k] = row
        end
        SizeRow(row, COMPANION_W, COMPANION_H, true)
        row.control:ClearAnchors()
        row.control:SetAnchor(TOPLEFT, companionPiece.body, TOPLEFT, 0, (k - 1) * (COMPANION_H + ROW_GAP))
        row.control:SetHidden(false)
        row.control:SetMouseEnabled(companionPiece.Moving())
        if companion.sample then
            row.tag = nil
            PaintSample(row, companion)
        else
            row.tag, row.owner = companion.tag, companion.owner
            rowOfTag[companion.tag] = row
            PaintRow(row)
        end
    end
    HideUnused(companionRows, #list + 1)
    companionPiece.win:SetDimensions(COMPANION_W, zo_max(#list, 1) * (COMPANION_H + ROW_GAP) - ROW_GAP)
    companionPiece.Place()
    companionPiece.Show(#list > 0)
end

-- The game's own frames: group frames only while you are in a group (the game's solo companion
-- frame lives in the same place), the solo companion frame through the game's own hide reasons.
local function HideGameFrames()
    local sv = QOL.SV()
    local hideGroup = sv.groupFrames and sv.groupHideGame and IsUnitGrouped("player")
    if hideGroup or gameGroupHidden then
        ZO_UnitFramesGroups:SetHidden(hideGroup)
        gameGroupHidden = hideGroup
    end
    local hideCompanion = sv.groupCompanions and sv.companionHideGame
    if hideCompanion or gameCompanionHidden then
        UNIT_FRAMES:SetFrameHiddenForReason("companion", QOL.name, hideCompanion)
        gameCompanionHidden = hideCompanion
    end
end

local function Layout()
    ZO_ClearTable(rowOfTag)
    LayoutGroup()
    LayoutCompanions()
    HideGameFrames()
end

local function LayoutLater()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Later")
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Later", LATER_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Later")
        Layout()
    end)
end

------------------------------------------------------------------------------
-- Events (only while one of the two is on)
------------------------------------------------------------------------------
local function OnPower(_, tag, _, _, _, _)
    local row = rowOfTag[tag]
    if row and row.tag == tag then PaintHealth(row) end
end

-- A horn buff came, was renewed or went on a unit: look again at that unit's row.
local function OnHornEffect(_, changeType, _, _, tag, _, _, _, _, _, _, _, _, _, _, abilityId)
    if tag == "player" then tag = GetLocalPlayerGroupUnitTag() end
    if not tag or tag == "" then tag = "player" end
    local row = rowOfTag[tag]
    if not row or row.tag ~= tag or not row.horn then return end
    row.horn:SetHidden(not HasHorn(tag, changeType == EFFECT_RESULT_FADED and abilityId or nil))
end

local function OnDeath(_, tag, isDead)
    local row = rowOfTag[tag]
    if not row or row.tag ~= tag then return end
    local wasDead = row.dead
    PaintRow(row)
    if isDead and not wasDead and not row.isCompanion and QOL.SV().groupDeathSound
       and not AreUnitsEqual(tag, "player") then
        PlaySound(DEATH_SOUND)
    end
end

local function OnRange(_, tag)
    local row = rowOfTag[tag]
    if row and row.tag == tag then PaintRange(row) end
end

local function OnUnitChanged(_, tag)
    local row = rowOfTag[tag]
    if row and row.tag == tag then PaintRow(row) end
end

local function OnUnitCreatedOrDestroyed(_, tag)
    if tag == "companion" or IsGroupCompanionUnitTag(tag) or ZO_Group_IsGroupUnitTag(tag) then LayoutLater() end
end

-- 2026.12.12.08: the game has no event when you change your own role while not in a group, so
-- the call that changes it is watched (once, the first time this turns on; it does nothing while off).
local roleHooked = false

-- 2026.12.17.07: the unit events, each with the tags it is filtered to
local UNIT_EVENTS = {
    { event = EVENT_GROUP_SUPPORT_RANGE_UPDATE,       suffix = "Range",   callback = OnRange,       tags = { "group" } },
    { event = EVENT_GROUP_MEMBER_CONNECTED_STATUS,    suffix = "Online",  callback = OnUnitChanged, tags = { "group" } },
    { event = EVENT_GROUP_MEMBER_ACCOUNT_NAME_UPDATED, suffix = "Account", callback = OnUnitChanged, tags = { "group" } },
    { event = EVENT_LEVEL_UPDATE,          suffix = "Level", callback = OnUnitChanged, tags = { "group", "player", "companion" } },
    { event = EVENT_CHAMPION_POINT_UPDATE, suffix = "CP",    callback = OnUnitChanged, tags = { "group", "player" } },
    { event = EVENT_UNIT_CREATED,   suffix = "Created",   callback = OnUnitCreatedOrDestroyed, tags = { "group", "companion" } },
    { event = EVENT_UNIT_DESTROYED, suffix = "Destroyed", callback = OnUnitCreatedOrDestroyed, tags = { "group", "companion" } },
}

local function Listen(on)
    if on == listening then return end
    listening = on
    local E = EVENT_MANAGER
    if on and not roleHooked then
        roleHooked = true
        SecurePostHook(_G, "UpdateSelectedLFGRole", function()
            if listening then LayoutLater() end
        end)
    end
    if on then
        E:RegisterForEvent(NAME .. "Power", EVENT_POWER_UPDATE, OnPower)
        E:AddFilterForEvent(NAME .. "Power", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
        E:AddFilterForEvent(NAME .. "Power", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
        E:RegisterForEvent(NAME .. "PowerC", EVENT_POWER_UPDATE, OnPower)
        E:AddFilterForEvent(NAME .. "PowerC", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "companion")
        E:AddFilterForEvent(NAME .. "PowerC", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
        -- solo, your own row is "player" (in a group it is your group tag)
        E:RegisterForEvent(NAME .. "PowerP", EVENT_POWER_UPDATE, OnPower)
        E:AddFilterForEvent(NAME .. "PowerP", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
        E:AddFilterForEvent(NAME .. "PowerP", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
        E:RegisterForEvent(NAME .. "DeathP", EVENT_UNIT_DEATH_STATE_CHANGED, OnDeath)
        E:AddFilterForEvent(NAME .. "DeathP", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
        E:RegisterForEvent(NAME .. "Death", EVENT_UNIT_DEATH_STATE_CHANGED, OnDeath)
        E:AddFilterForEvent(NAME .. "Death", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
        E:RegisterForEvent(NAME .. "DeathC", EVENT_UNIT_DEATH_STATE_CHANGED, OnDeath)
        E:AddFilterForEvent(NAME .. "DeathC", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG, "companion")
        -- 2026.12.17.07: unit-tag filters (Baertram checker); "player" and "companion" get their own
        -- registrations where a solo row or a companion row can use the event
        for _, entry in ipairs(UNIT_EVENTS) do
            for _, tag in ipairs(entry.tags) do
                local name = NAME .. entry.suffix .. tag
                E:RegisterForEvent(name, entry.event, entry.callback)
                if tag == "group" then
                    E:AddFilterForEvent(name, entry.event, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
                else
                    E:AddFilterForEvent(name, entry.event, REGISTER_FILTER_UNIT_TAG, tag)
                end
            end
        end
        E:RegisterForEvent(NAME, EVENT_GROUP_MEMBER_ROLE_CHANGED, LayoutLater)
        E:RegisterForEvent(NAME, EVENT_GROUP_UPDATE, LayoutLater)
        E:RegisterForEvent(NAME, EVENT_LEADER_UPDATE, LayoutLater)
        for id in pairs(HORN_BUFFS) do
            E:RegisterForEvent(HORN .. id, EVENT_EFFECT_CHANGED, OnHornEffect)
            E:AddFilterForEvent(HORN .. id, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, id,
                REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
            E:RegisterForEvent(HORN .. "P" .. id, EVENT_EFFECT_CHANGED, OnHornEffect)
            E:AddFilterForEvent(HORN .. "P" .. id, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, id,
                REGISTER_FILTER_UNIT_TAG, "player")
        end
        E:RegisterForEvent(NAME, EVENT_GROUP_MEMBER_JOINED, LayoutLater)
        E:RegisterForEvent(NAME, EVENT_GROUP_MEMBER_LEFT, LayoutLater)
        E:RegisterForEvent(NAME, EVENT_ACTIVE_COMPANION_STATE_CHANGED, LayoutLater)
        E:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, LayoutLater)
    else
        for _, entry in ipairs(UNIT_EVENTS) do
            for _, tag in ipairs(entry.tags) do E:UnregisterForEvent(NAME .. entry.suffix .. tag, entry.event) end
        end
        E:UnregisterForEvent(NAME .. "Power", EVENT_POWER_UPDATE)
        E:UnregisterForEvent(NAME .. "PowerC", EVENT_POWER_UPDATE)
        E:UnregisterForEvent(NAME .. "PowerP", EVENT_POWER_UPDATE)
        E:UnregisterForEvent(NAME .. "DeathP", EVENT_UNIT_DEATH_STATE_CHANGED)
        E:UnregisterForEvent(NAME .. "Death", EVENT_UNIT_DEATH_STATE_CHANGED)
        E:UnregisterForEvent(NAME .. "DeathC", EVENT_UNIT_DEATH_STATE_CHANGED)
        for id in pairs(HORN_BUFFS) do
            E:UnregisterForEvent(HORN .. id, EVENT_EFFECT_CHANGED)
            E:UnregisterForEvent(HORN .. "P" .. id, EVENT_EFFECT_CHANGED)
        end
        for _, event in ipairs({ EVENT_GROUP_SUPPORT_RANGE_UPDATE, EVENT_GROUP_MEMBER_CONNECTED_STATUS,
            EVENT_LEVEL_UPDATE, EVENT_CHAMPION_POINT_UPDATE, EVENT_GROUP_MEMBER_ACCOUNT_NAME_UPDATED,
            EVENT_GROUP_MEMBER_ROLE_CHANGED, EVENT_GROUP_UPDATE, EVENT_LEADER_UPDATE, EVENT_GROUP_MEMBER_JOINED,
            EVENT_GROUP_MEMBER_LEFT, EVENT_UNIT_CREATED, EVENT_UNIT_DESTROYED,
            EVENT_ACTIVE_COMPANION_STATE_CHANGED, EVENT_PLAYER_ACTIVATED }) do
            E:UnregisterForEvent(NAME, event)
        end
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Later")
    end
end

-- Called by the settings whenever a switch of either box changes.
function QOL.RefreshGroupFrames()
    local sv = QOL.SV()
    if not sv.groupFrames and groupPiece then
        groupPiece.Show(false)
        HideUnused(memberRows, 1)
    end
    if not sv.groupCompanions and companionPiece then
        companionPiece.Show(false)
        HideUnused(companionRows, 1)
    end
    Listen(sv.groupFrames or sv.groupCompanions)
    Layout()
end

function QOL.InitGroupFrames()
    local sv = QOL.SV()
    if sv.groupFrames or sv.groupCompanions then QOL.RefreshGroupFrames() end
end
