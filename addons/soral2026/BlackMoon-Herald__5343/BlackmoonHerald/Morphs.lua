-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Advice beside the game's own choice between two morphs: what each one does, when it is the better
-- one, and which fits the build of this character. It only explains; the player chooses and pays.
-- The texts are in MorphsData.lua.
local HUD = BlackmoonHerald
local WM = WINDOW_MANAGER
local NAME = "BlackmoonHeraldMorphs"

local WIDTH, EDGE, GAP = 680, 34, 24
local ROOM = WIDTH - 2 * EDGE
local GOLD, CREAM, QUIET, GREEN = { 0.96, 0.84, 0.56 }, { 0.93, 0.9, 0.82 }, { 0.68, 0.63, 0.54 }, { 0.6, 0.86, 0.5 }
local BIG, NORMAL, SMALL = "$(BOLD_FONT)|22|soft-shadow-thick", "$(MEDIUM_FONT)|18|soft-shadow-thin", "$(BOLD_FONT)|15|soft-shadow-thin"
local BUILDS = {
    stamina = { at = 9, name = "stamina build" }, magicka = { at = 11, name = "magicka build" }, health = { at = 13, name = "health build (tank)" },
}

local function Guard(run)
    return function(...)
        local ok, message = pcall(run, ...)
        if not ok then HUD.sv.morphError = tostring(message):sub(1, 1000) end
    end
end

-- The build of this character ----------------------------------------------------------------
-- The same choice as in the champion point window. Without one: the attribute points, then the
-- larger of magicka and stamina. Health is always high, so it only counts by attribute points.

function HUD.GetMorphBuild() return HUD.sv.championBuild and HUD.sv.championBuild[GetCurrentCharacterId()] or "auto" end

function HUD.SetMorphBuild(build)
    HUD.sv.championBuild = HUD.sv.championBuild or {}
    HUD.sv.championBuild[GetCurrentCharacterId()] = BUILDS[build] and build or nil
end

-- plain: without the way of playing that was chosen in the skill advisor, which itself asks here.
-- The third answer is true for a healer.
local function Build(plain)
    if not plain and HUD.AdvisorBuild then
        local build, reason, heals = HUD.AdvisorBuild((Build(true)))
        if build then return build, reason, heals end
    end
    local chosen = HUD.GetMorphBuild()
    if BUILDS[chosen] then return chosen, "your choice for this character" end
    local points = {
        { "stamina", GetAttributeSpentPoints(ATTRIBUTE_STAMINA) }, { "magicka", GetAttributeSpentPoints(ATTRIBUTE_MAGICKA) },
        { "health", GetAttributeSpentPoints(ATTRIBUTE_HEALTH) },
    }
    table.sort(points, function(a, b) return a[2] > b[2] end)
    if points[1][2] >= 5 and points[1][2] >= 1.5 * points[2][2] then return points[1][1], "seen from your attribute points" end
    local _, stamina = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_STAMINA)
    local _, magicka = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MAGICKA)
    if stamina > magicka * 1.15 then return "stamina", "your stamina is higher than your magicka" end
    if magicka > stamina * 1.15 then return "magicka", "your magicka is higher than your stamina" end
end
HUD.MorphBuild = Build

-- The advice for two morphs ------------------------------------------------------------------

local byId, byName
local function Plain(name) return zo_strlower(zo_strformat("<<1>>", name)) end

-- The entry, and whether its first morph is the game's second one. The number decides; the English
-- name only helps when the game gave a morph a new number.
local function Find(one, two)
    if not byId then
        byId, byName = {}, {}
        for _, entry in ipairs(HUD.MORPHS or {}) do
            byId[entry[1]], byId[entry[5]] = entry, entry
            byName[Plain(entry[2])], byName[Plain(entry[6])] = entry, entry
        end
    end
    local a, b = one:GetAbilityId(), two:GetAbilityId()
    local entry = byId[a]
    if entry and entry == byId[b] then return entry, entry[1] ~= a end
    entry = byName[Plain(one:GetName())]
    if entry and entry == byName[Plain(two:GetName())] then return entry, Plain(entry[2]) ~= Plain(one:GetName()) end
end

-- The panel ----------------------------------------------------------------------------------

local panel

local function Text(suffix, font, colour, width)
    HUD.Page.Own(panel)
    local label = HUD.Page.Text(panel, suffix, font, 0, 0, width or ROOM, 24, TEXT_ALIGN_LEFT, colour[1], colour[2], colour[3])
    label:SetVerticalAlignment(TEXT_ALIGN_TOP)
    return label
end

local function Create()
    panel = WM:CreateTopLevelWindow(NAME)
    panel:SetHidden(true)
    panel:SetMouseEnabled(false)
    panel:SetDrawTier(DT_HIGH) -- the game darkens everything behind its question
    panel:SetDimensions(WIDTH, 400)
    panel.spot = WM:CreateControl(NAME .. "Spot", GuiRoot, CT_CONTROL) -- where it hangs: a distance would grow with the scale of the panel
    panel.spot:SetDimensions(2, 2)
    HUD.Page.Own(panel)
    if HUD.Look then
        local at = { layer = DL_BACKGROUND, level = 0 }
        local border = HUD.Look.Border(NAME .. "Look", panel, at, 0.7)
        border:SetAnchorFill(panel)
        HUD.Look.Ground(border, NAME .. "LookGround", at, 0, 4)
    else
        local ground = HUD.Page.Art(panel, "Ground", "fr_flat", WIDTH, 400, { 0, 1, 0, 1 }, 0)
        ground:SetColor(0.035, 0.032, 0.028, 0.97)
        ground:ClearAnchors()
        ground:SetAnchorFill(panel)
    end
    panel.title = Text("Title", "$(ANTIQUE_FONT)|28|soft-shadow-thick", GOLD)
    panel.title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    panel.hint = Text("Hint", SMALL, QUIET)
    panel.hint:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    panel.morphs = {}
    for i = 1, 2 do
        local m = { icon = WM:CreateControl(NAME .. "Icon" .. i, panel, CT_TEXTURE) }
        m.icon:SetDimensions(44, 44)
        m.icon:SetMouseEnabled(false)
        m.icon:SetDrawLayer(DL_CONTROLS)
        m.name = Text("Name" .. i, BIG, GOLD, ROOM - 56)
        m.what = Text("What" .. i, NORMAL, CREAM, ROOM - 56)
        m.label = Text("Label" .. i, SMALL, GOLD, ROOM - 56)
        m.when = Text("When" .. i, NORMAL, CREAM, ROOM - 56)
        panel.morphs[i] = m
    end
    HUD.Page.Own(panel)
    panel.back = HUD.Page.Art(panel, "Back", "fr_flat", ROOM + 24, 40, { 0, 1, 0, 1 }, 3)
    panel.back:SetColor(0.85, 0.62, 0.3, 0.14)
    panel.advice = {}
    for i = 1, 3 do panel.advice[i] = { head = Text("Advice" .. i, BIG, GREEN), why = Text("Why" .. i, NORMAL, CREAM) } end
    panel.foot = Text("Foot", SMALL, QUIET)
end

-- Puts the texts under each other. A label is as high as its text, so the panel is never longer
-- than what it says.
local function Fill(skill)
    local one, two = skill:GetMorphData(MORPH_SLOT_MORPH_1), skill:GetMorphData(MORPH_SLOT_MORPH_2)
    local entry, turned = Find(one, two)
    local names = { zo_strformat("<<1>>", one:GetName()), zo_strformat("<<1>>", two:GetName()) }
    local function Words(text) return (text:gsub("{(%d)}", function(n) return names[turned and 3 - n or tonumber(n)] end)) end
    local y = 26
    local function Put(label, x, text, after)
        label:SetHidden(text == nil)
        if not text then return end
        label:SetHeight(0) -- free, so that the text decides
        label:SetText(text)
        local high = zo_ceil(label:GetTextHeight())
        label:SetHeight(high + 2)
        label:ClearAnchors()
        label:SetAnchor(TOPLEFT, panel, TOPLEFT, x, y)
        y = y + high + after
    end
    Put(panel.title, EDGE, zo_strformat("<<1>>", skill:GetMorphData(MORPH_SLOT_BASE):GetName()), 4)
    Put(panel.hint, EDGE, entry and "Two ways to improve it. This is advice only, you choose in the game's window." or "We have no advice for this one yet. Point at each picture to read what the game says.", 16)
    for i, morph in ipairs({ one, two }) do
        local m, at = panel.morphs[i], turned and (i == 1 and 5 or 1) or (i == 1 and 1 or 5)
        m.icon:SetTexture(morph:GetIcon())
        m.icon:ClearAnchors()
        m.icon:SetAnchor(TOPLEFT, panel, TOPLEFT, EDGE, y + 3)
        local top = y
        Put(m.name, EDGE + 56, names[i], 3)
        Put(m.what, EDGE + 56, entry and Words(entry[at + 2]), 7)
        Put(m.label, EDGE + 56, entry and "When it is better", 1)
        Put(m.when, EDGE + 56, entry and Words(entry[at + 3]), 0)
        y = zo_max(y, top + 50) + 18
    end
    for _, a in ipairs(panel.advice) do
        a.head:SetHidden(true)
        a.why:SetHidden(true)
    end
    panel.back:SetHidden(not entry)
    if entry then
        local build, reason, heals = Build()
        local healer = heals and HUD.AdvisorHeals(entry[1]) -- what the skill advisor says for a healer
        local top = y
        y = y + 10
        for i, key in ipairs(build and { build } or { "stamina", "magicka", "health" }) do
            local b, a = BUILDS[key], panel.advice[i]
            local pick, why = entry[b.at], entry[b.at + 1]
            if healer then pick, why = healer[1] == entry[1] and 1 or 2, healer[2] end
            if turned and pick > 0 then pick = 3 - pick end
            local name = pick == 0 and "both are good" or names[pick]
            Put(a.head, EDGE, string.format("For %s %s: %s", build and "your" or "a", heals and "healer" or b.name, name), 3)
            Put(a.why, EDGE, Words(why), 10)
        end
        panel.back:ClearAnchors()
        panel.back:SetAnchor(TOPLEFT, panel, TOPLEFT, EDGE - 12, top)
        panel.back:SetHeight(y - top)
        y = y + 10
        local foot = build and string.format("Build: %s, %s. You can change it in our settings, under Skill advice.", build, reason)
            or "Your build is not clear yet. You can set it in our settings, under Skill advice."
        if GetAPIVersion() > HUD.MORPHS_API then foot = foot .. " This advice was written for Update 51, and the game has changed since." end
        Put(panel.foot, EDGE, foot, 0)
    else
        panel.foot:SetHidden(true)
        HUD.sv.morphMissing = HUD.sv.morphMissing or {}
        HUD.sv.morphMissing[one:GetAbilityId()] = one:GetName()
    end
    panel:SetHeight(y + 24)
end

-- With the mouse: at the left of the game's window, because its own explanations open at the right.
-- With a controller: at the right of the game's explanation, which stands beside the list.
local function Place(dialog, pad)
    local wide, high = GuiRoot:GetDimensions()
    local left, right, top, bottom = 12, dialog:GetLeft() - GAP, 12, 12
    if pad then
        left, right = (ZO_GAMEPAD_QUADRANT_2_RIGHT_OFFSET or 1006) + GAP, wide - 40
        top, bottom = 54, 130
    end
    local size = zo_min(pad and 1.2 or 1, (right - left) / WIDTH, (high - top - bottom) / (panel:GetHeight() + 34)) -- the crest stands above it
    panel:SetScale(size)
    panel.spot:ClearAnchors()
    panel.spot:SetAnchor(CENTER, GuiRoot, LEFT, pad and left or right, (top - bottom) / 2)
    panel:ClearAnchors()
    panel:SetAnchor(pad and LEFT or RIGHT, panel.spot, CENTER, 0, 0)
end

local QUESTIONS = { { "MORPH_ABILITY_CONFIRM", function(data) return data end }, { "GAMEPAD_SKILLS_MORPH_CONFIRMATION", function(data) return data and data.morphSkillData end, true } }

local function Hide() if panel then panel:SetHidden(true) end end

local function Look()
    Hide()
    if HUD.sv.morphHelp == false then return end
    for _, q in ipairs(QUESTIONS) do
        local dialog = ZO_Dialogs_FindDialog(q[1])
        local skill = dialog and not dialog:IsHidden() and q[2](dialog.data)
        if skill and skill.GetMorphData and skill:GetMorphData(MORPH_SLOT_MORPH_1) then
            if not panel then Create() end
            Fill(skill)
            Place(dialog, q[3])
            panel:SetHidden(false)
            return
        end
    end
end
HUD.LookForMorphs = Guard(Look)

-- Called at the start, and safe to call twice.
function HUD.InitMorphs()
    if HUD.morphsReady or not HUD.MORPHS then return end
    HUD.morphsReady = true
    for _, dialog in ipairs({ ZO_SkillsMorphDialog, ZO_GamepadDialogPara }) do
        -- The game notes which question is open only after it has shown the window, so we wait a moment.
        dialog:SetHandler("OnEffectivelyShown", function() zo_callLater(HUD.LookForMorphs, 30) end, NAME)
        dialog:SetHandler("OnEffectivelyHidden", Guard(Hide), NAME)
    end
end
