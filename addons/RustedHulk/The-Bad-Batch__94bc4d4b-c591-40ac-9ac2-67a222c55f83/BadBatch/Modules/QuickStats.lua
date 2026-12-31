--[[
    Quick Stats
    Part of "The Bad Batch" PvP suite for The Elder Scrolls Online (PS5 / console), by RustedHulk.

    Six of your live stats on screen, two per row, each in its own box: a small
    name over the number. All white; the numbers just change as buffs come and
    go. Stats you turn off leave no gap: the rest move up in the same order, and
    a last one on its own takes the whole row.

    The numbers are the game's own (GetPlayerStat with bonuses applied, the same
    as the character sheet). Text is only made again when a number changes.
]]

local ADDON_NAME = "BadBatch_QuickStats"

QuickStats = QuickStats or {}
local QS = QuickStats

QS.name        = ADDON_NAME
QS.displayName = "Quick Stats"
QS.version     = "1.8.7"

local SV_VERSION = 1

-- In screen order: left, right, next row.
local STATS = {
    { key = "sd",   name = "Spell Damage",        stat = "STAT_SPELL_POWER",         sample = 5840,
      tip = "Your live Spell Damage. The number changes as your buffs come and go." },
    { key = "pen",  name = "Spell Penetration",   stat = "STAT_SPELL_PENETRATION",   sample = 8240,
      tip = "How much of an enemy's Spell Resistance you ignore." },
    { key = "crit", name = "Crit Chance",         stat = "STAT_SPELL_CRITICAL",      sample = 6880, percent = true,
      tip = "Your live chance for a spell to crit." },
    { key = "cres", name = "Crit Resistance",     stat = "STAT_CRITICAL_RESISTANCE", sample = 2914,
      tip = "Lowers the extra damage you take from enemy crits." },
    { key = "sres", name = "Spell Resistance",    stat = "STAT_SPELL_RESIST",        sample = 28610,
      tip = "Lowers the magic damage you take." },
    { key = "pres", name = "Physical Resistance", stat = "STAT_PHYSICAL_RESIST",     sample = 27980,
      tip = "Lowers the physical damage you take." },
}

QS.defaults = {
    enabled = true,
    align   = "right",
    posX    = 98,
    posY    = 47,     -- top edge: just under Gear Timers
    width   = 100,
    scale   = 100,
    pvpOnly = true,
    sd = true, pen = true, crit = true, cres = true, sres = true, pres = true,
}

local BASE_W = 440
local MIN_WIDTH = 70 -- %: below this "Physical Resistance" no longer fits its box
local BOX_H, GAP_X, GAP_Y, PAD = 60, 6, 3, 10
local PREVIEW_SECONDS = 20
local TICK_MS = 250

local wm = WINDOW_MANAGER
local TEX_WHITE = "BadBatch/textures/bb_white.dds"
local TEX_ICON  = "BadBatch/textures/bb_stats.dds"

---------------------------------------------------------------------------
-- On screen
---------------------------------------------------------------------------

local function Label(name, parent, font, col)
    local l = wm:CreateControl(name, parent, CT_LABEL)
    l:SetFont(font)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetDrawLevel(3)
    l:SetMaxLineCount(1)
    l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    l:SetColor(col[1], col[2], col[3], 1)
    return l
end

function QS:CreateDisplay()
    local Hex = BadBatch.style.Hex
    local back, text, soft = Hex("0B0706", 0.82), Hex("F4EFEA"), Hex("E6DCD4")
    self.tlw = BadBatch.hud.Panel(ADDON_NAME .. "_TLW")
    self.boxes = {}
    for i, def in ipairs(STATS) do
        local name = ADDON_NAME .. "Box" .. i
        local b = wm:CreateControl(name, self.tlw.root, CT_CONTROL)
        b.back = wm:CreateControl(name .. "Back", b, CT_TEXTURE)
        b.back:SetTexture(TEX_WHITE)
        b.back:SetColor(back[1], back[2], back[3], back[4])
        b.back:SetDrawLevel(1)
        b.back:SetAnchorFill(b)
        b.name = Label(name .. "Name", b, "ZoFontGamepad18", soft)
        b.name:SetAnchor(TOPLEFT, b, TOPLEFT, PAD, 4)
        b.name:SetText(def.name)
        b.value = Label(name .. "Value", b, "ZoFontGamepad27", text)
        b.value:SetAnchor(BOTTOMLEFT, b, BOTTOMLEFT, PAD, -3)
        b.stat = _G[def.stat]
        self.boxes[i] = b
    end
    self:ApplyLayout()
end

function QS:ShownCount()
    local n = 0
    for _, def in ipairs(STATS) do if self.sv[def.key] then n = n + 1 end end
    return n
end

function QS:Size()
    local w = math.floor(BASE_W * zo_clamp(tonumber(self.sv.width) or 100, MIN_WIDTH, 200) / 100)
    local rows = math.max(math.ceil(self:ShownCount() / 2), 1)
    return w, rows * (BOX_H + GAP_Y) - GAP_Y
end

function QS:ApplyLayout()
    local w, h = self:Size()
    local half = (w - GAP_X) / 2
    local total, k = self:ShownCount(), 0
    for i, def in ipairs(STATS) do
        local b = self.boxes[i]
        local on = self.sv[def.key]
        b:SetHidden(not on)
        b.shown = nil
        if on then
            local col, row = k % 2, math.floor(k / 2)
            local boxW = (k == total - 1 and col == 0) and w or half -- alone in its row
            b:SetDimensions(boxW, BOX_H)
            b.name:SetDimensions(boxW - 2 * PAD, 22)
            b.value:SetDimensions(boxW - 2 * PAD, 32)
            b:ClearAnchors()
            b:SetAnchor(TOPLEFT, self.tlw.root, TOPLEFT, col * (half + GAP_X), row * (BOX_H + GAP_Y))
            k = k + 1
        end
    end
    self.total = total
    BadBatch.hud.Place(self.tlw, self.sv, w, h, false)
    self:Tick()
end

function QS:IsPreview()
    if not self.preview then return false end
    local now = GetFrameTimeSeconds()
    if self.previewStart and now > self.previewStart + PREVIEW_SECONDS then
        self.preview, self.previewStart = nil, nil
        return false
    end
    return true
end

function QS:Active()
    if BadBatch.IsEnabled and not BadBatch:IsEnabled() then return false end
    return self.sv.enabled
end

function QS:TickInner()
    local up = BadBatch.hud.Up()
    local preview = self:Active() and self:IsPreview()
    if preview and up and not self.previewStart then self.previewStart = GetFrameTimeSeconds() end
    local show = up and self:Active() and (self.total or 0) > 0
        and (preview or not self.sv.pvpOnly or BadBatch.hud.InPvP())
    if self.tlw:IsHidden() == show then self.tlw:SetHidden(not show) end
    if not show then return end
    for i, def in ipairs(STATS) do
        local b = self.boxes[i]
        if self.sv[def.key] then
            -- Your own numbers in the preview too; samples only if the game gives none.
            local v = b.stat and GetPlayerStat(b.stat, STAT_BONUS_OPTION_APPLY_BONUS) or def.sample
            if v ~= b.shown then
                b.shown = v
                if def.percent then
                    b.value:SetText(string.format("%.1f%%", GetCriticalStrikeChance(v)))
                else
                    b.value:SetText(ZO_CommaDelimitNumber(v))
                end
            end
        end
    end
end

function QS:Tick()
    if not self.tlw then return end
    local ok, err = pcall(self.TickInner, self)
    if not ok then
        self.lastError = tostring(err)
        self.errorCount = (self.errorCount or 0) + 1
    end
end

---------------------------------------------------------------------------
-- Settings (Bad Batch menu)
---------------------------------------------------------------------------

function QS:RegisterBadBatchMenu()
    local sv, def = self.sv, self.defaults
    local function Off() return not sv.enabled end
    local function Apply() self:ApplyLayout() end
    local options = {
        { type = "toggle", label = "Enabled", default = def.enabled,
          tooltip = "Shows your live stats on screen.",
          get = function() return sv.enabled end, set = function(v) sv.enabled = v; self:Tick() end },
    }
    for i, s in ipairs(STATS) do
        options[#options + 1] = { type = "toggle", label = s.name, section = i == 1 and "ON SCREEN" or nil, default = def[s.key],
            tooltip = s.tip .. " Turn it off and the rest move up to fill the gap.",
            get = function() return sv[s.key] end,
            set = function(v) sv[s.key] = v; Apply() end,
            disabled = Off }
    end
    options[#options + 1] = { type = "info", label = "Errors", diag = true, value = function()
        return self.lastError and (self.errorCount .. ": " .. self.lastError) or "none" end }

    BadBatch:RegisterTool({
        id = "quickstats",
        icon = TEX_ICON,
        name = "Quick Stats",
        isOn = function() return sv.enabled end,
        description = "Your live damage, penetration, crit and resistances on screen while you play.",
        pages = {
            { name = "Stats", options = options },
            { name = "Display", map = "quickstats",
              options = BadBatch.hud.DisplayOptions(sv, def, Apply, Off, "Quick Stats", nil, function()
                  self.preview, self.previewStart = true, nil
              end, MIN_WIDTH) },
        },
    })
    BadBatch:RegisterMapBox("quickstats", "Stats", function()
        if not sv.enabled or self:ShownCount() == 0 then return nil end
        local w, h = self:Size()
        return BadBatch.hud.Rect(sv, w, h, false)
    end)
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

function QS:Initialize()
    self.sv = ZO_SavedVars:NewAccountWide("QuickStats_SV", SV_VERSION, nil, self.defaults)
    self:RegisterBadBatchMenu()
    self:CreateDisplay()
    if SCENE_MANAGER and SCENE_MANAGER.RegisterCallback then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", function() self:Tick() end)
    end
    EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_Tick", TICK_MS, function() self:Tick() end)
    BadBatch:OnEnabledChanged(function() self:Tick() end)
end

-- Bundled in the Bad Batch add-on: wait for "BadBatch" to load.
EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Load", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= "BadBatch" then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_Load", EVENT_ADD_ON_LOADED)
    QS:Initialize()
end)
