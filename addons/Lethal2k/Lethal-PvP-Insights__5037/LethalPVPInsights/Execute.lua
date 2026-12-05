-- Lethal PVP Insights - Execute indicator
-- An icon above the crosshair when the enemy player you're aiming at is at or below the execute
-- threshold (25% by default). The game only gives an addon the health of the target under the
-- crosshair, so this works one target at a time.
local PDI = PVPDataInsight
local X = {}
PDI.Execute = X

local EM = EVENT_MANAGER
local NS = "LPIExecute"
local HEALTH = COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH
local ICON = "EsoUI/Art/DeathRecap/deathRecap_killingBlow_icon.dds"
local UNIT = "reticleover"

local function cfg()
    local s = PDI.sv.settings
    s.execute = s.execute or {}
    local c = s.execute
    if c.mode == nil then c.mode = "off" end         -- off | pvp | all (off by default)
    if c.threshold == nil then c.threshold = 25 end   -- percent
    if c.showPct == nil then c.showPct = true end
    if c.sound == nil then c.sound = false end
    if c.npcs == nil then c.npcs = false end
    if c.y == nil then c.y = 110 end                   -- pixels above the crosshair
    if c.iconSize == nil then c.iconSize = 64 end      -- pixels
    if c.textSize == nil then c.textSize = 28 end      -- font size
    if not c.v2 then c.v2 = true; if c.y == 70 then c.y = 110 end end   -- 1.12.5: the old default moved higher
    return c
end

local function activeHere()
    local m = cfg().mode
    if m == "off" then return false end
    if m == "pvp" then return PDI.InPvPArea() end
    return true
end

function X.Font(size)
    return "$(BOLD_FONT)|" .. math.floor(size) .. "|soft-shadow-thick"
end

-- the window grows upwards from its bottom edge: text at the bottom, icon above it
function X:ApplySize()
    if not self.win then return end
    local c = cfg()
    self.icon:SetDimensions(c.iconSize, c.iconSize)
    self.text:SetFont(X.Font(c.textSize))
end

function X:CreateWindow()
    if self.win then return end
    local WM = WINDOW_MANAGER
    local win = WM:CreateTopLevelWindow("LPI_Execute")
    win:SetDimensions(400, 260)
    win:SetAnchor(BOTTOM, GuiRoot, CENTER, 0, -cfg().y)
    win:SetMouseEnabled(false)
    local icon = WM:CreateControl("LPI_ExecuteIcon", win, CT_TEXTURE)
    icon:SetDimensions(cfg().iconSize, cfg().iconSize)
    icon:SetTexture(ICON)
    icon:SetColor(1, 0.4, 0.75, 1)          -- pink
    local text = WM:CreateControl("LPI_ExecuteText", win, CT_LABEL)
    text:SetFont(X.Font(cfg().textSize))
    text:SetAnchor(BOTTOM, win, BOTTOM, 0, -8)
    icon:SetAnchor(BOTTOM, text, TOP, 0, 0)       -- grows upwards, so the distance to the crosshair stays the same
    text:SetColor(1, 0.45, 0.78, 1)
    self.win, self.icon, self.text = win, icon, text
    win:SetHidden(true)
end

function X:Hide()
    if self.previewUntil and GetFrameTimeSeconds() < self.previewUntil then return end
    if self.win then self.win:SetHidden(true) end
    self.shownFor = nil
end

-- Settings button: shows the icon for 4 seconds (to check it's visible and where it sits)
function X:Preview()
    self:CreateWindow()
    self.previewUntil = GetFrameTimeSeconds() + 4
    self.text:SetText("EXECUTE  20%")
    self.win:SetHidden(false)
    zo_callLater(function() X.previewUntil = nil; X:Hide(); X:Check() end, 4100)
end

-- /lpi execute : what the indicator sees right now (aim at a target first)
function X:Diagnose()
    local c = cfg()
    local exists = DoesUnitExist(UNIT)
    local cur, max = GetUnitPower(UNIT, HEALTH)
    PDI.Msg(string.format("Execute: mode=%s in PvP=%s threshold=%d%% npcs=%s | target=%s exists=%s player=%s attackable=%s dead=%s health=%s/%s | window=%s",
        tostring(c.mode), tostring(PDI.InPvPArea()), c.threshold, tostring(c.npcs),
        tostring(exists and GetUnitName(UNIT) or "-"), tostring(exists), tostring(IsUnitPlayer(UNIT)),
        tostring(IsUnitAttackable(UNIT)), tostring(IsUnitDead(UNIT)), tostring(cur), tostring(max),
        self.win and (self.win:IsHidden() and "hidden" or "shown") or "not created"))
end

-- the target under the crosshair: is it an enemy at or below the threshold?
function X:Check()
    if not activeHere() or not DoesUnitExist(UNIT) or IsUnitDead(UNIT) or not IsUnitAttackable(UNIT) then
        return self:Hide()
    end
    local c = cfg()
    if not IsUnitPlayer(UNIT) and not c.npcs then return self:Hide() end
    local cur, max = GetUnitPower(UNIT, HEALTH)
    if not max or max <= 0 then return self:Hide() end
    local pct = cur / max * 100
    if pct > c.threshold then return self:Hide() end
    self:CreateWindow()
    self.text:SetText(c.showPct and string.format("EXECUTE  %d%%", math.max(1, math.floor(pct + 0.5))) or "EXECUTE")
    self.win:SetHidden(false)
    local who = GetUnitName(UNIT)
    if self.shownFor ~= who then
        self.shownFor = who
        if c.sound and SOUNDS then PlaySound(SOUNDS.ABILITY_ULTIMATE_READY or SOUNDS.GENERAL_ALERT_ERROR) end
    end
end

function X:Init()
    cfg()
    local check = function() X:Check() end
    EM:RegisterForEvent(NS .. "Target", EVENT_RETICLE_TARGET_CHANGED, check)
    EM:RegisterForEvent(NS .. "Power", EVENT_POWER_UPDATE, check)
    EM:AddFilterForEvent(NS .. "Power", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, UNIT)
    EM:RegisterForEvent(NS .. "Death", EVENT_UNIT_DEATH_STATE_CHANGED, check)
    EM:RegisterForEvent(NS .. "Activated", EVENT_PLAYER_ACTIVATED, function() X:Hide() end)
    -- also checked 5 times a second (health changes are not always reported for the target)
    EM:RegisterForUpdate(NS .. "Tick", 200, function()
        if cfg().mode ~= "off" then
            -- not in menus: only with the normal HUD
            local hud = (HUD_SCENE and HUD_SCENE:IsShowing()) or (HUD_UI_SCENE and HUD_UI_SCENE:IsShowing())
            if hud then X:Check() else X:Hide() end
        elseif X.win and not X.win:IsHidden() then
            X:Hide()
        end
    end)
end

function X:GetOptions()
    local c = cfg
    return {
        { type = "header", name = "Execute Indicator" },
        {
            type = "description",
            text = "Shows an icon above the crosshair when the enemy you're aiming at is at or below the execute threshold. " ..
                "The game only lets addons see the health of the target under the crosshair, so it works one target at a time.",
        },
        {
            type = "dropdown", name = "Execute indicator",
            choices = { "Off", "On", "On only in PvP areas" }, choicesValues = { "off", "all", "pvp" },
            getFunc = function() return c().mode end,
            setFunc = function(v) c().mode = v; X:Check() end,
        },
        {
            type = "slider", name = "Execute threshold (% health)", min = 10, max = 50, step = 5,
            tooltip = "25% suits most executes; some work from 50% (Radiant Destruction, for example).",
            getFunc = function() return c().threshold end,
            setFunc = function(v) c().threshold = v end,
            disabled = function() return c().mode == "off" end,
        },
        {
            type = "slider", name = "Icon size", min = 24, max = 160, step = 4,
            getFunc = function() return c().iconSize end,
            setFunc = function(v) c().iconSize = v; X:ApplySize() end,
            disabled = function() return c().mode == "off" end,
        },
        {
            type = "slider", name = "Text size", min = 14, max = 60, step = 2,
            getFunc = function() return c().textSize end,
            setFunc = function(v) c().textSize = v; X:ApplySize() end,
            disabled = function() return c().mode == "off" end,
        },
        {
            type = "slider", name = "Distance above the crosshair", min = 20, max = 300, step = 10,
            getFunc = function() return c().y end,
            setFunc = function(v)
                c().y = v
                if X.win then X.win:ClearAnchors(); X.win:SetAnchor(BOTTOM, GuiRoot, CENTER, 0, -v) end
            end,
            disabled = function() return c().mode == "off" end,
        },
        {
            type = "checkbox", name = "Show the target's health %",
            getFunc = function() return c().showPct end,
            setFunc = function(v) c().showPct = v end,
            disabled = function() return c().mode == "off" end,
        },
        {
            type = "checkbox", name = "Play a sound",
            tooltip = "Once per target, when they drop into execute range.",
            getFunc = function() return c().sound end,
            setFunc = function(v) c().sound = v end,
            disabled = function() return c().mode == "off" end,
        },
        {
            type = "button", name = "Show a preview",
            tooltip = "Shows the indicator for 4 seconds (close the menu quickly to see it under the crosshair).",
            func = function() X:Preview() end,
        },
        {
            type = "checkbox", name = "Also for monsters and NPCs",
            getFunc = function() return c().npcs end,
            setFunc = function(v) c().npcs = v end,
            disabled = function() return c().mode == "off" end,
        },
    }
end
