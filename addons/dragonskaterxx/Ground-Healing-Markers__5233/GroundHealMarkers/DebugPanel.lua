GroundHealMarkers = GroundHealMarkers or {}
local GHM = GroundHealMarkers

--[[
  Small movable on-screen panel showing:
   - every tracked heal currently ticking on you (yours or an ally's)
   - tracked buffs/HoTs on you with time left
   - every circle being drawn, and whether you are inside it
  Lets you check that "standing inside the outline" matches "receiving the heal".
]]

local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER
local UPDATE_NAME = "GroundHealMarkers_DebugPanel"
local MAX_LINES = 18
local LINE_HEIGHT = 18
local WIDTH = 480
local ACTIVE_MS = 1300 -- a heal counts as "receiving now" if it ticked this recently

local panel, lines

local function ColorHex(c)
    return string.format("%02X%02X%02X", zo_round(c[1] * 255), zo_round(c[2] * 255), zo_round(c[3] * 255))
end

local function SkillColor(skill)
    return ColorHex(GHM.sv.skills[skill.key].color)
end

function GHM.CreateDebugPanel()
    local sv = GHM.sv
    panel = WM:CreateTopLevelWindow("GroundHealMarkersDebugPanel")
    panel:SetDimensions(WIDTH, 40)
    panel:SetClampedToScreen(true)
    panel:SetMouseEnabled(true)
    panel:SetMovable(true)
    panel:SetHidden(true)
    if sv.debugPanelPos then
        panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.debugPanelPos.x, sv.debugPanelPos.y)
    else
        panel:SetAnchor(RIGHT, GuiRoot, RIGHT, -40, -120)
    end
    panel:SetHandler("OnMoveStop", function(self)
        sv.debugPanelPos = { x = self:GetLeft(), y = self:GetTop() }
    end)

    local bg = WM:CreateControlFromVirtual(nil, panel, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(panel)
    bg:SetAlpha(0.8)

    local title = WM:CreateControl(nil, panel, CT_LABEL)
    title:SetFont("ZoFontGameBold")
    title:SetAnchor(TOPLEFT, panel, TOPLEFT, 10, 6)
    title:SetText("|c33FF55Ground Heal Markers|r  debug")

    lines = {}
    for i = 1, MAX_LINES do
        local l = WM:CreateControl(nil, panel, CT_LABEL)
        l:SetFont("ZoFontGameSmall")
        l:SetDimensions(WIDTH - 20, LINE_HEIGHT)
        l:SetAnchor(TOPLEFT, panel, TOPLEFT, 10, 8 + i * LINE_HEIGHT)
        l:SetHidden(true)
        lines[i] = l
    end

    -- only in the normal HUD, like the circles
    GHM.debugFragment = ZO_SimpleSceneFragment:New(panel)
    GHM.UpdateDebugPanelVisibility()
end

function GHM.UpdateDebugPanelVisibility()
    -- the heals and buffs on you are only listened to while the panel is shown
    if GHM.RefreshListeners then GHM.RefreshListeners() end
    if not panel then return end
    local show = GHM.sv.debugPanel
    if show then
        HUD_SCENE:AddFragment(GHM.debugFragment)
        HUD_UI_SCENE:AddFragment(GHM.debugFragment)
        EM:RegisterForUpdate(UPDATE_NAME, 100, GHM.RefreshDebugPanel)
        GHM.RefreshDebugPanel()
    else
        HUD_SCENE:RemoveFragment(GHM.debugFragment)
        HUD_UI_SCENE:RemoveFragment(GHM.debugFragment)
        EM:UnregisterForUpdate(UPDATE_NAME)
        panel:SetHidden(true)
    end
end

local function BuildLines()
    local out = {}
    local now = GetGameTimeMilliseconds()
    local nowSec = GetFrameTimeSeconds()

    -- heals ticking on you
    out[#out + 1] = "|cAAAAAAReceiving:|r"
    local any = false
    local expired = {}
    for key, e in pairs(GHM.receiving) do
        local ago = now - e.last
        if ago > 3000 then
            expired[#expired + 1] = key
        else
            any = true
            local status = ago <= ACTIVE_MS and "|c33FF55ON |r" or "|cFF6644off|r"
            out[#out + 1] = string.format("  %s |c%s%s|r from %s  · %d ticks · %.1fs ago",
                status, SkillColor(e.skill), e.abilityName, e.source, e.ticks, ago / 1000)
        end
    end
    for _, key in ipairs(expired) do GHM.receiving[key] = nil end

    for id, b in pairs(GHM.buffs) do
        local left = b.endTime - nowSec
        if left > 0 then
            any = true
            out[#out + 1] = string.format("  |c33FF55BUFF|r |c%s%s|r%s  · %.1fs left",
                SkillColor(b.skill), b.name, b.fromPlayer and " (yours)" or "", left)
        else
            GHM.buffs[id] = nil
        end
    end
    if not any then out[#out + 1] = "  |c777777nothing tracked on you|r" end

    -- circles being drawn
    out[#out + 1] = "|cAAAAAACircles:|r"
    if #GHM.markers == 0 then
        out[#out + 1] = "  |c777777none|r"
    else
        for _, m in ipairs(GHM.markers) do
            local who = m.isAlly and ((m.shared and "shared by " or "guess, ") .. zo_strformat(SI_UNIT_NAME, m.sourceName or "?")) or "yours"
            local where = m.inside and "|c33FF55INSIDE|r" or "|cFF6644outside|r"
            local size
            if m.shape == "rect" then
                size = string.format("%.0fx%.0fm area", m.width, m.length)
            else
                size = string.format("%.1f / %.0fm", m.dist, m.radius)
            end
            -- how it is laid on the ground: one slope, or bent over bumps (by up to this much)
            local ground = ""
            if m.meshMode == "bent" then
                ground = string.format(" · slope %.0f° |cFFCC66±%.0f cm|r", math.deg(math.atan(m.meshSlope or 0)), (m.meshResid or 0) * 100)
            elseif m.meshMode == "plane" then
                ground = string.format(" · slope %.0f°", math.deg(math.atan(m.meshSlope or 0)))
            end
            out[#out + 1] = string.format("  |c%s%s|r (%s)  %s  %s%s  · %.1fs",
                SkillColor(m.skill), m.skill.name, who, where, size, ground, (m.expires - now) / 1000)
        end
    end

    -- what the addon knows about the ground around you
    local T = GHM.Terrain
    if T and T.GetStats then
        local s = T.GetStats()
        local px, _, pz = GHM.GetPlayerWorldPos()
        local _, _, _, grounded = GHM.GetPlayerGround()
        out[#out + 1] = string.format("|cAAAAAAGround:|r %d points within 10 m · %.0f/s · %s%s",
            T.CountNear(px, pz, 10), s.rate, grounded and "on ground" or "|cFFCC66in the air|r",
            GHM.sv.terrainFollow and "" or " · |cFF6644slopes off|r")
    end

    out[#out + 1] = string.format("|c777777zone %d · 3D rebuilt %dx (last: %s) · %s · /ghm ui to hide|r",
        GetZoneId(GetUnitZoneIndex("player")), GHM.renderSpaceRebuilds or 0, GHM.lastRepair or "load",
        GHM.Mesh and GHM.Mesh.probeInfo or "")
    return out
end

function GHM.RefreshDebugPanel()
    if not panel or not GHM.sv.debugPanel then return end
    local text = BuildLines()
    local count = zo_min(#text, MAX_LINES)
    for i = 1, MAX_LINES do
        if i <= count then
            lines[i]:SetText(text[i])
            lines[i]:SetHidden(false)
        else
            lines[i]:SetHidden(true)
        end
    end
    panel:SetHeight(16 + (count + 1) * LINE_HEIGHT)
end
