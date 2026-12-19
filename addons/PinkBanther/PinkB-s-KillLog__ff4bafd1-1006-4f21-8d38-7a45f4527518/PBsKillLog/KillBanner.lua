PBsKillLog = PBsKillLog or {}
local ADDON = PBsKillLog
local L = ADDON.L

---------------------------------------------------------------------------------------------------
-- The kill banner
--
-- When the player gets a kill, a banner slides in at the top of the screen for a few seconds:
--
--   [crest]  KILLING BLOW                                   [STREAK 4]
--            @OnlineID                                          2nd KB
--            Character Name / the skill it was done with
--
-- Its frame, glow, crest and tag are tinted with the victim's alliance colour, and the crest holds
-- that alliance's own emblem from the game (the large badge the gamepad UI shows for guilds and keeps,
-- so a console already has it). The header counts up --
-- KILLING BLOW, DOUBLE KILL, TRIPLE KILL ... -- for as long as the kill feed lines that count are the
-- player's own one after the other; any other player's kill in between (the player's own death
-- included) puts it back to KILLING BLOW. STREAK is the kills since the player last died, and the
-- line under it says how many times this player has now been killed in the days that are kept
-- ("first KB" the first time).
--
-- The pictures are the add-on's own (scripts/build_assets.py). On a PS5 a picture the game cannot load
-- is not an error, only a 1 x 1 placeholder, and PB's Janken found its pictures did not load there
-- until they were listed in the manifest (they are). It also found the add-on's folder may not be
-- the one its name suggests, so like PB's Janken this tries the usual folder first and then the one the
-- game's own add-on list reports, and checks each picture came out at its real size. If neither
-- works, the banner is drawn from plain colour plates instead, so it still shows.
--
-- Like every window of this add-on it takes no input, uses named gamepad fonts the console UI has
-- already loaded, and stays off while full-screen menus are up (the sample in the settings excepted).
---------------------------------------------------------------------------------------------------

local banner = {
    chain = 0,      -- the player's own kills in a row in the kill feed
    textureState = "not loaded",
}
ADDON.banner = banner

local NAME = "PBsKillLogBanner"
local WIDTH, HEIGHT = 520, 130

-- Timing, in milliseconds.
local INTRO_MS = 220
local OUTRO_MS = 350
local GLOW_FADE_MS = 700
local SLIDE_IN = 60
local SLIDE_OUT = 30
-- A killing blow that has not been paired with the kill by now is not coming (Records.lua pairs
-- within 3 s): the skill is shown as unknown.
local SKILL_WAIT_MS = 3200
-- Textures load a little after SetTexture: each folder is looked at twice, this far apart.
local TEXTURE_CHECK_MS = 1500

-- The pictures, and the size each is drawn at in the file.
local PICTURES = {
    panel = { file = "banner_panel", width = 512, height = 128 },
    glow = { file = "banner_glow", width = 512, height = 128 },
    frame = { file = "banner_frame", width = 512, height = 128 },
    emblemFrame = { file = "emblem_frame", width = 128, height = 128 },
    emblemIcon = { file = "emblem_icon", width = 128, height = 128 },
    tag = { file = "streak_tag", width = 128, height = 32 },
}
banner.PICTURES = PICTURES

-- The online ID is shown as large as fits beside the right-hand column; smaller faces of the same
-- family follow, and a name too long even for the last ends in "...".
local ONLINE_FONTS = { "ZoFontGamepadBold34", "ZoFontGamepadBold27", "ZoFontGamepadBold22" }
local ONLINE_WIDTH = 250

local HEADERS = { "BANNER_KILLING_BLOW", "BANNER_DOUBLE_KILL", "BANNER_TRIPLE_KILL", "BANNER_QUADRA_KILL", "BANNER_PENTA_KILL" }

-- PB's pink, for a victim with no alliance (and the sample's fallback).
local PINK = { 1, 0.41, 0.71 }

---------------------------------------------------------------------------------------------------
-- Building it
---------------------------------------------------------------------------------------------------

local function Place(control, parent, x, y, width, height)
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    control:SetDimensions(width, height)
    return control
end

local function Texture(parent, suffix, x, y, width, height, level)
    local texture = WINDOW_MANAGER:CreateControl(NAME .. suffix, parent, CT_TEXTURE)
    texture:SetDrawLevel(level)
    return Place(texture, parent, x, y, width, height)
end

-- Held by its centre, so scaling it (the pop as it arrives) grows it from the middle.
local function CentredTexture(parent, suffix, cx, cy, size, level)
    local texture = WINDOW_MANAGER:CreateControl(NAME .. suffix, parent, CT_TEXTURE)
    texture:SetDrawLevel(level)
    texture:SetAnchor(CENTER, parent, TOPLEFT, cx, cy)
    texture:SetDimensions(size, size)
    return texture
end

local function Label(parent, suffix, font, x, y, width, height, align)
    local label = WINDOW_MANAGER:CreateControl(NAME .. suffix, parent, CT_LABEL)
    label:SetFont(font)
    label:SetDrawLevel(8)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetMaxLineCount(1)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    if align then
        label:SetHorizontalAlignment(align)
    end
    return Place(label, parent, x, y, width, height)
end

-- The folders the pictures could be in: the usual one, and the one the game's add-on list reports.
function banner:Roots()
    local roots = { ADDON.name .. "/" }
    local manager = GetAddOnManager and GetAddOnManager()
    if manager and manager.GetAddOnRootDirectoryPath then
        for index = 1, manager:GetNumAddOns() do
            if manager:GetAddOnInfo(index) == ADDON.name then
                local root = manager:GetAddOnRootDirectoryPath(index)
                if type(root) == "string" and root ~= "" then
                    -- the trailing slashes are cut and one is put back ("/*$" -> "/" doubles it in Lua 5.1)
                    root = root:gsub("\\", "/"):gsub("/+$", "") .. "/"
                    if root ~= roots[1] then
                        roots[#roots + 1] = root
                    end
                end
                break
            end
        end
    end
    return roots
end

function banner:Create()
    if self.control then
        return self.control
    end
    if not WINDOW_MANAGER or not GuiRoot then
        return nil
    end

    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    top:SetHidden(true)
    top:SetMouseEnabled(false)
    top:SetDimensions(WIDTH, HEIGHT)
    top:SetDrawLayer(DL_OVERLAY)
    top:SetDrawTier(DT_HIGH)
    self.control = top

    -- back to front
    self.panel = Texture(top, "Panel", 0, 0, WIDTH, HEIGHT, 1)
    self.glow = Texture(top, "Glow", 0, 0, WIDTH, HEIGHT, 2)
    self.glow:SetBlendMode(TEX_BLEND_MODE_ADD)
    self.frame = Texture(top, "Frame", 0, 0, WIDTH, HEIGHT, 3)
    self.emblemFrame = CentredTexture(top, "EmblemFrame", 67, 65, 110, 4)
    self.emblemIcon = CentredTexture(top, "EmblemIcon", 67, 65, 82, 5)
    -- the game's own emblem of the victim's alliance; the add-on's crossed blades stand in when there
    -- is none to show
    self.badge = CentredTexture(top, "Badge", 67, 65, 86, 5)
    self.badge:SetHidden(true)
    self.tag = Texture(top, "Tag", WIDTH - 132, 14, 112, 28, 4)

    -- drawn instead of the pictures if they cannot be loaded: a plate and a bar of colour
    self.fallbackPlate = Texture(top, "FallbackPlate", 4, 4, WIDTH - 8, HEIGHT - 8, 1)
    self.fallbackPlate:SetColor(0.05, 0.06, 0.09, 0.88)
    self.fallbackPlate:SetHidden(true)
    self.fallbackBar = Texture(top, "FallbackBar", 4, 4, 7, HEIGHT - 8, 3)
    self.fallbackBar:SetHidden(true)

    self.header = Label(top, "Header", "ZoFontGamepadBold22", 140, 10, 236, 30)
    self.online = Label(top, "Online", ONLINE_FONTS[1], 140, 38, ONLINE_WIDTH, 48)
    self.sub = Label(top, "Sub", "ZoFontGamepad22", 140, 86, WIDTH - 160, 32)
    self.streak = Label(top, "Streak", "ZoFontGamepadBold20", WIDTH - 132, 14, 112, 28, TEXT_ALIGN_CENTER)
    self.streak:SetColor(0.05, 0.05, 0.08, 1)
    self.nth = Label(top, "Nth", "ZoFontGamepadBold27", WIDTH - 132, 48, 112, 38, TEXT_ALIGN_RIGHT)

    top:SetHandler("OnUpdate", function()
        self:OnUpdate()
    end)

    self.roots = self:Roots()
    self:LoadPictures(1)
    return top
end

---------------------------------------------------------------------------------------------------
-- The pictures
---------------------------------------------------------------------------------------------------

function banner:LoadPictures(rootIndex)
    self.rootIndex = rootIndex
    self.root = self.roots[rootIndex]
    self.textureState = "loading"
    self.checks = 0
    for key, picture in pairs(PICTURES) do
        self[key]:SetTexture(self.root .. "assets/" .. picture.file .. ".dds")
    end
    zo_callLater(function() self:CheckPictures() end, TEXTURE_CHECK_MS)
end

-- Did every picture come out at its real size? A picture that did not load reports 1 x 1.
function banner:PicturesLoaded()
    for key, picture in pairs(PICTURES) do
        local control = self[key]
        if not (control.IsTextureLoaded and control:IsTextureLoaded()) then
            return false
        end
        local width, height = control:GetTextureFileDimensions()
        if width ~= picture.width or height ~= picture.height then
            return false
        end
    end
    return true
end

function banner:CheckPictures()
    if self:PicturesLoaded() then
        self.textureState = "loaded from " .. self.root
        self:UseFallback(false)
        return
    end
    self.checks = self.checks + 1
    if self.checks < 2 then
        zo_callLater(function() self:CheckPictures() end, TEXTURE_CHECK_MS)
        return
    end
    if self.rootIndex < #self.roots then
        self:LoadPictures(self.rootIndex + 1)
        return
    end
    self.textureState = "not loaded: plain plates in use"
    self:UseFallback(true)
end

function banner:UseFallback(on)
    self.fallback = on
    for key in pairs(PICTURES) do
        self[key]:SetHidden(on)
    end
    self.fallbackPlate:SetHidden(not on)
    self.fallbackBar:SetHidden(not on)
    self:UpdateEmblem()
end

-- The game's emblem when there is one (it is the game's own picture, so it shows even when the
-- add-on's do not load), the add-on's crossed blades otherwise.
function banner:UpdateEmblem()
    local badge = self.badgeTexture
    self.badge:SetHidden(badge == nil)
    self.emblemIcon:SetHidden(self.fallback or badge ~= nil)
end

---------------------------------------------------------------------------------------------------
-- What it says
---------------------------------------------------------------------------------------------------

function banner:HeaderText(chain)
    if chain <= 1 then
        return L(HEADERS[1])
    end
    local key = HEADERS[chain]
    if key then
        return L(key)
    end
    return string.format(L("BANNER_MULTI_KILL"), chain)
end

local function Ordinal(n)
    if L("ORDINAL") ~= "en" then
        return tostring(n)
    end
    local lastTwo, last = n % 100, n % 10
    if lastTwo >= 11 and lastTwo <= 13 then
        return n .. "th"
    end
    return n .. (({ "st", "nd", "rd" })[last] or "th")
end

-- "First KB" the first time this player is killed, "2nd KB" ("2回目") after that.
function banner:NthText(n)
    if n <= 1 then
        return L("BANNER_FIRST")
    end
    return string.format(L("BANNER_NTH"), Ordinal(n))
end

local function DisplayText(name)
    name = name or ""
    if ZO_FormatUserFacingDisplayName then
        return ZO_FormatUserFacingDisplayName(name)
    end
    return name
end

-- The raw character name carries a gender mark ("Name^Mx"), which is never shown.
local function CharacterText(name)
    return (tostring(name or ""):gsub("%^.*$", ""))
end

-- The large alliance badge the gamepad UI uses (guild lists, keep summaries).
local function AllianceBadge(alliance)
    if alliance and alliance ~= ALLIANCE_NONE and ZO_GetLargeAllianceSymbolIcon then
        return ZO_GetLargeAllianceSymbolIcon(alliance)
    end
    return nil
end

local function AllianceRGB(alliance)
    if alliance and alliance ~= ALLIANCE_NONE and GetAllianceColor then
        local color = GetAllianceColor(alliance)
        if color then
            if color.GetBright then
                color = color:GetBright()
            end
            local r, g, b = color:UnpackRGB()
            return r, g, b
        end
    end
    return PINK[1], PINK[2], PINK[3]
end

-- The online ID in the largest face that fits beside the right-hand column.
function banner:FitOnline(text)
    for _, font in ipairs(ONLINE_FONTS) do
        self.online:SetFont(font)
        if self.online:GetStringWidth(text) <= ONLINE_WIDTH then
            break
        end
    end
    self.online:SetText(text)
end

function banner:SubText(info)
    local skill = info.skill
    if not skill or skill == "" then
        skill = info.skillUnknown and L("UNKNOWN_ATTACK") or L("BANNER_SKILL_WAIT")
    end
    if info.character == "" then
        return skill
    end
    return info.character .. " / " .. skill
end

function banner:Fill(info)
    local r, g, b = AllianceRGB(info.alliance)
    for _, control in ipairs({ self.frame, self.emblemFrame, self.tag, self.fallbackBar }) do
        control:SetColor(r, g, b, 1)
    end
    self.glow:SetColor(r, g, b, 1)
    self.header:SetColor(r, g, b, 1)
    self.nth:SetColor(r, g, b, 1)
    self.online:SetColor(1, 1, 1, 1)
    self.sub:SetColor(0.80, 0.82, 0.86, 1)

    self.badgeTexture = AllianceBadge(info.alliance)
    if self.badgeTexture then
        self.badge:SetTexture(self.badgeTexture)
        self.badge:SetColor(1, 1, 1, 1)
    end
    self:UpdateEmblem()

    self.header:SetText(self:HeaderText(info.chain))
    self:FitOnline(info.online)
    self.sub:SetText(self:SubText(info))
    self.streak:SetText(string.format(L("BANNER_STREAK"), info.streak))
    self.nth:SetText(self:NthText(info.nth))
end

---------------------------------------------------------------------------------------------------
-- Showing it
---------------------------------------------------------------------------------------------------

local function OnHud()
    return (HUD_SCENE and HUD_SCENE:IsShowing()) or (HUD_UI_SCENE and HUD_UI_SCENE:IsShowing()) or false
end

local function Now()
    return GetFrameTimeMilliseconds and GetFrameTimeMilliseconds() or 0
end

local function EaseOut(p)
    return 1 - (1 - p) ^ 3
end

function banner:Place(dx)
    local sv = ADDON.sv
    local top = self.control
    top:SetScale((sv.bannerScale or 100) / 100)
    top:ClearAnchors()
    top:SetAnchor(TOP, GuiRoot, TOP, (sv.bannerX or 0) + (dx or 0), sv.bannerY or 0)
end

function banner:Show(info)
    if not self:Create() then
        return false
    end
    self.current = info
    self.startMs = Now()
    self.durationMs = math.max(1, ADDON.sv.bannerSeconds or 4) * 1000
    self:Fill(info)
    self.control:SetHidden(false)
    self:OnUpdate()
    return true
end

function banner:Hide()
    self.current = nil
    if self.control then
        self.control:SetHidden(true)
    end
end

function banner:IsShown()
    return self.control ~= nil and not self.control:IsHidden()
end

function banner:OnUpdate()
    local info = self.current
    if not info then
        return
    end
    -- A real kill's banner goes away with the HUD; the sample is shown wherever it was asked for.
    if not info.sample and not OnHud() then
        self:Hide()
        return
    end
    local t = Now() - self.startMs
    local total = self.durationMs
    if t >= total then
        self:Hide()
        return
    end

    local alpha, dx, pop = 1, 0, 1
    if t < INTRO_MS then
        local p = EaseOut(t / INTRO_MS)
        alpha, dx, pop = p, -SLIDE_IN * (1 - p), 1 + 0.3 * (1 - p)
    elseif t > total - OUTRO_MS then
        local p = (t - (total - OUTRO_MS)) / OUTRO_MS
        alpha, dx = 1 - p, SLIDE_OUT * p
    end
    self.control:SetAlpha(alpha)
    self:Place(dx)
    self.emblemFrame:SetScale(pop)
    self.emblemIcon:SetScale(pop)
    self.badge:SetScale(pop)
    -- the glow flares as it arrives and settles
    local glow = 0.3 + 0.6 * math.max(0, 1 - t / GLOW_FADE_MS)
    self.glow:SetAlpha(glow)

    if info.pending and not info.skill and not info.skillUnknown and t > SKILL_WAIT_MS then
        info.skillUnknown = true
        self.sub:SetText(self:SubText(info))
    end
end

---------------------------------------------------------------------------------------------------
-- What it listens to (from PBsKillLog.lua and Records.lua)
---------------------------------------------------------------------------------------------------

-- Every kill feed line that counts -- in Cyrodiil or the Imperial City, and not the twin of one
-- already seen. The player's own kills chain; anybody else's kill breaks the chain.
function banner:OnFeedLine(playerIsKiller)
    if playerIsKiller then
        self.chain = self.chain + 1
    else
        self.chain = 0
    end
end

-- The player got a kill, already counted by Records.lua (pending is its record of the kill).
function banner:OnPlayerKill(pending, victimDisplayName, victimCharacterName, victimAlliance)
    if not ADDON.sv.bannerEnabled or not OnHud() then
        return
    end
    local records = ADDON.records
    self:Show({
        chain = math.max(1, self.chain),
        online = DisplayText(victimDisplayName),
        character = CharacterText(victimCharacterName),
        skill = pending and pending.abilityName or nil,
        pending = pending,
        streak = records:Streak(),
        nth = records:KillCountOf(victimDisplayName, victimCharacterName),
        alliance = victimAlliance,
    })
end

-- The killing blow arrived after the kill feed line: the banner showing that kill learns its skill.
function banner:OnKillAttributed(pending)
    local info = self.current
    if info and info.pending == pending and self:IsShown() then
        info.skill = pending.abilityName
        self.sub:SetText(self:SubText(info))
    end
end

local SAMPLE_ALLIANCES = { ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT }

-- A made-up kill, for the settings panel and /pbkl banner, in the next alliance's colour each time.
-- While a sample is already up (a slider being moved) it is only moved, not started again.
function banner:ShowSample()
    if self.current and self.current.sample and self:IsShown() then
        self.startMs = Now() - INTRO_MS
        self.durationMs = math.max(1, ADDON.sv.bannerSeconds or 4) * 1000
        self:OnUpdate()
        return true
    end
    self.sampleIndex = (self.sampleIndex or 0) % #SAMPLE_ALLIANCES + 1
    return self:Show({
        sample = true,
        chain = self.sampleIndex,
        online = "@" .. L("TEST_VICTIM"),
        character = L("TEST_VICTIM"),
        skill = L("BANNER_SAMPLE_SKILL"),
        streak = 2 + self.sampleIndex,
        nth = self.sampleIndex,
        alliance = SAMPLE_ALLIANCES[self.sampleIndex],
    })
end
