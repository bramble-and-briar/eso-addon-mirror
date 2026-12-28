local ME = AllinOne
local GF = {}
ME.GameFrame = GF

--------------------------------------------------
-- Config
--------------------------------------------------
local FRAME_W     = 1792
local HEADER_H    = 98
local PANE_GAP    = 26
local BODY_H      = 772
local FRAME_H     = HEADER_H + PANE_GAP + BODY_H
local FRAME_TOP   = 34
local SIDE_MARGIN = 32
local FOOTER_GAP  = 25
local CORNER      = 20
local INSET       = 6
local EDGE_ALPHA  = 0.14

GF.WORLD_H   = 680
GF.SCALE     = (BODY_H - INSET * 2) / GF.WORLD_H
GF.WORLD_W   = zo_floor((FRAME_W - INSET * 2) / GF.SCALE)

local SKY_TEXTURE   = "EsoUI/Art/Champion/champion_sky.dds"
local CLOUD_TEXTURE = "EsoUI/Art/Champion/champion_sky_cloud1.dds"

local FONT_TITLE  = "$(GAMEPAD_BOLD_FONT)|36|soft-shadow-thick"
local FONT_CENTER = "$(GAMEPAD_BOLD_FONT)|48|soft-shadow-thick"
local FONT_RIGHT  = "$(GAMEPAD_MEDIUM_FONT)|30|soft-shadow-thick"
local FONT_SUB    = "$(GAMEPAD_MEDIUM_FONT)|24|soft-shadow-thick"
local FONT_CORNER = "$(GAMEPAD_MEDIUM_FONT)|26|soft-shadow-thick"

local SUB_COLOR = { 0.75, 0.78, 0.84 }

GF.TEX_BRICK   = "AllinOne/Textures/Games/gamebrick.dds"
GF.TEX_SPIKES  = "AllinOne/Textures/Games/gamespikes.dds"
GF.TEX_KEEP    = "AllinOne/Textures/Games/gamekeep.dds"
GF.TEX_FLAG    = "AllinOne/Textures/Games/gameflag.dds"
GF.TEX_BANNER  = "AllinOne/Textures/Games/gamebanner.dds"
GF.TEX_MAGNET  = "AllinOne/Textures/Games/gamemagnet.dds"
GF.TEX_CHEST   = "AllinOne/Textures/Games/gamechest.dds"
GF.TEX_WINGS   = "AllinOne/Textures/Games/gamewings.dds"
GF.TEX_ARROW   = "AllinOne/Textures/Games/gamearrow.dds"
GF.TEX_BOULDER = "AllinOne/Textures/Games/gameboulder.dds"
GF.TEX_CRACK   = "AllinOne/Textures/Games/gamecrack.dds"
GF.ICON_GOLD   = "/esoui/art/currency/gold_mipmap.dds"
GF.ICON_POWER  = "/esoui/art/currency/alliancepoints.dds"

GF.ALLIANCES = { ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT }

local ALLIANCE_BADGES = {
    [ALLIANCE_ALDMERI_DOMINION]    = "EsoUI/Art/Stats/allianceBadge_aldmeri.dds",
    [ALLIANCE_EBONHEART_PACT]      = "EsoUI/Art/Stats/allianceBadge_ebonheart.dds",
    [ALLIANCE_DAGGERFALL_COVENANT] = "EsoUI/Art/Stats/allianceBadge_daggerfall.dds",
}

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function Box(name, parent, level, fillAlpha)
    local box = ME:CreateScreenBox(name, parent, level)
    ME:StyleScreenBox(box, fillAlpha)
    box:SetCorner(CORNER)
    return box
end

function GF.NewLabel(name, parent, font, level)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font)
    label:SetDrawLevel(level or 10)
    return label
end
local NewLabel = GF.NewLabel

function GF.MessageBox(name, area, label, noSky)
    local box = Box(name, area, 599, 0.88)
    ME:ClearScreenEdge(box, 0, 0, 0, 0)
    box.control:SetAnchor(TOPLEFT, label, TOPLEFT, -30, -16)
    box.control:SetAnchor(BOTTOMRIGHT, label, BOTTOMRIGHT, 30, 16)
    if noSky then
        ME:LayerScreenBox(box, DL_OVERLAY, 599)
        label:SetDrawLayer(DL_OVERLAY)
    end
    return box
end

function GF.Solid(name, parent, level)
    local c = WINDOW_MANAGER:CreateControl(name, parent, CT_BACKDROP)
    c:SetEdgeTexture("", 1, 1, 1, 0)
    c:SetEdgeColor(0, 0, 0, 0)
    c:SetDrawLevel(level)
    return c
end

function GF.Picture(name, parent, level, texture)
    local c = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    c:SetDrawLevel(level)
    if texture then c:SetTexture(texture) end
    return c
end

function GF.AllianceIcon(alliance)
    return ALLIANCE_BADGES[alliance] or ZO_GetAllianceSymbolIcon(alliance) or ""
end

function GF.AllianceHex(alliance)
    local color = GetAllianceColor and GetAllianceColor(alliance)
    if color and color.ToHex then return color:ToHex() end
    return "FFFFFF"
end

function GF.ButtonIcon(key)
    return ZO_Keybindings_GenerateIconKeyMarkup(key, 100) or ""
end

function GF.Enemies()
    local own = GetUnitAlliance("player")
    local list = {}
    for i = 1, #GF.ALLIANCES do
        if GF.ALLIANCES[i] ~= own then list[#list + 1] = GF.ALLIANCES[i] end
    end
    if #list > 2 then list[3] = nil end
    return list
end

--------------------------------------------------
-- Layout
--------------------------------------------------
function GF:Layout(frame)
    local rootW, rootH = GuiRoot:GetDimensions()
    if type(rootW) ~= "number" or rootW <= 0 then rootW = 1920 end
    if type(rootH) ~= "number" or rootH <= 0 then rootH = 1080 end
    local footer = (tonumber(ZO_KEYBIND_STRIP_GAMEPAD_VISUAL_HEIGHT) or 125) + FOOTER_GAP
    local scale = zo_min(1, (rootW - SIDE_MARGIN * 2) / FRAME_W, (rootH - FRAME_TOP - footer) / FRAME_H)
    frame.panel:SetScale(scale)
    frame.panel:ClearAnchors()
    frame.panel:SetAnchor(TOP, GuiRoot, TOP, 0, FRAME_TOP)
end

--------------------------------------------------
-- Creating
--------------------------------------------------
local shell

local function CreateShell()
    local name = ME.name .. "_Game"
    shell = { areas = {} }
    local panel = WINDOW_MANAGER:CreateTopLevelWindow(name .. "Panel")
    panel:SetDimensions(FRAME_W, FRAME_H)
    panel:SetHidden(true)
    panel:SetDrawTier(DT_HIGH)
    shell.panel = panel

    local header = Box(name .. "Header", panel, 0, 0.88)
    header.control:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 0)
    header.control:SetDimensions(FRAME_W, HEADER_H)

    local body = WINDOW_MANAGER:CreateControl(name .. "Body", panel, CT_CONTROL)
    body:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, HEADER_H + PANE_GAP)
    body:SetDimensions(FRAME_W, BODY_H)
    shell.body = body

    local back = Box(name .. "BodyBack", body, 0, 0.95)
    back.control:SetAnchorFill(body)
    shell.back = back.control

    local sky = GF.Picture(name .. "Sky", body, 1, SKY_TEXTURE)
    sky:SetAnchor(TOPLEFT, body, TOPLEFT, INSET, INSET)
    sky:SetAnchor(BOTTOMRIGHT, body, BOTTOMRIGHT, -INSET, -INSET)
    if sky.SetAddressMode and TEX_MODE_WRAP then sky:SetAddressMode(TEX_MODE_WRAP) end
    sky:SetTextureCoords(0, 2, 0, 2 * BODY_H / FRAME_W)
    shell.sky = sky

    local cloud = GF.Picture(name .. "Cloud", body, 1, CLOUD_TEXTURE)
    cloud:SetAnchor(TOPLEFT, body, TOPLEFT, INSET, INSET)
    cloud:SetAnchor(BOTTOMRIGHT, body, BOTTOMRIGHT, -INSET, -INSET)
    if cloud.SetBlendMode and TEX_BLEND_MODE_ADD then cloud:SetBlendMode(TEX_BLEND_MODE_ADD) end
    shell.cloud = cloud

    local edge = Box(name .. "BodyEdge", body, 30, 0)
    edge.control:SetAnchorFill(body)
    if edge.HideEdge then edge:SetEdgeColor(1, 1, 1, EDGE_ALPHA) end
    shell.edge = edge

    shell.title = NewLabel(name .. "HeadTitle", panel, FONT_TITLE)
    shell.title:SetAnchor(LEFT, panel, TOPLEFT, 30, HEADER_H / 2)

    shell.center = NewLabel(name .. "HeadCenter", panel, FONT_CENTER)
    shell.center:SetAnchor(CENTER, panel, TOP, 0, HEADER_H / 2)

    shell.right = NewLabel(name .. "HeadRight", panel, FONT_RIGHT)
    shell.right:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    shell.rightSub = NewLabel(name .. "HeadRightSub", panel, FONT_SUB)
    shell.rightSub:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    shell.rightSub:SetColor(SUB_COLOR[1], SUB_COLOR[2], SUB_COLOR[3], 1)

    shell.corner = NewLabel(name .. "Corner", body, FONT_CORNER, 40)
    shell.corner:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    shell.corner:SetAnchor(BOTTOMRIGHT, body, BOTTOMRIGHT, -28, -16)

    shell.fragment = ZO_SimpleSceneFragment:New(panel)
    panel:SetHandler("OnEffectivelyShown", function() GF:Layout(shell) end)
end

function GF:Create(name, options)
    if not shell then CreateShell() end
    local area = WINDOW_MANAGER:CreateControl(name .. "Area", shell.body, CT_CONTROL)
    area:SetDimensions(GF.WORLD_W, GF.WORLD_H)
    area:SetAnchor(TOPLEFT, shell.body, TOPLEFT, INSET, INSET)
    area:SetScale(GF.SCALE)
    area:SetDrawLevel(2)
    area:SetHidden(true)
    shell.areas[#shell.areas + 1] = area
    return {
        panel    = shell.panel,
        fragment = shell.fragment,
        area     = area,
        title    = shell.title,
        center   = shell.center,
        right    = shell.right,
        rightSub = shell.rightSub,
        corner   = shell.corner,
        noSky    = options ~= nil and options.noSky == true,
    }
end

function GF:SetSky(r, g, b, cloudR, cloudG, cloudB)
    if not shell then return end
    shell.sky:SetColor(r or 0.7, g or 0.7, b or 0.8, 1)
    shell.cloud:SetColor(cloudR or 0.5, cloudG or 0.45, cloudB or 0.65, 0.35)
end

function GF:Use(frame)
    for i = 1, #shell.areas do shell.areas[i]:SetHidden(shell.areas[i] ~= frame.area) end
    shell.back:SetHidden(frame.noSky)
    if shell.edge.HideEdge then shell.edge:SetHidden(not frame.noSky) end
    shell.sky:SetHidden(frame.noSky)
    shell.cloud:SetHidden(frame.noSky)
    GF:SetSky()
    shell.title:SetText("")
    shell.center:SetText("")
    shell.corner:SetText("")
    GF:SetRight(frame, "", "")
    GF:Layout(shell)
end

function GF:PlaceRight(frame)
    local sub = frame.rightSub:GetText() or ""
    frame.right:ClearAnchors()
    frame.rightSub:ClearAnchors()
    if sub == "" then
        frame.right:SetAnchor(RIGHT, frame.panel, TOPRIGHT, -30, HEADER_H / 2)
    else
        frame.right:SetAnchor(BOTTOMRIGHT, frame.panel, TOPRIGHT, -30, HEADER_H / 2 + 2)
        frame.rightSub:SetAnchor(TOPRIGHT, frame.panel, TOPRIGHT, -30, HEADER_H / 2 + 2)
    end
end

function GF:SetRight(frame, text, sub)
    frame.right:SetText(text or "")
    frame.rightSub:SetText(sub or "")
    GF:PlaceRight(frame)
end
