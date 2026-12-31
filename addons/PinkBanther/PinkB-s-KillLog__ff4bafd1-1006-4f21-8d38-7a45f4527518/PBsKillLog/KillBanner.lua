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
-- line under it says how many times this player has now been killed in all the recorded days
-- ("first KB" the first time).
--
-- The pictures are the add-on's own (scripts/build_assets.py). On a PS5 a picture the game cannot load
-- is not an error, only a 1 x 1 placeholder, and PB's Janken found its pictures did not load there
-- until they were listed in the manifest (they are). It also found the add-on's folder may not be
-- the one its name suggests, so like PB's Janken this tries the usual folder first and then the one the
-- game's own add-on list reports, and checks each picture came out at its real size. If neither
-- works, the banner is drawn from plain colour plates instead, so it still shows.
--
-- Kills that follow one another quickly each get a banner of their own: the newest takes the place set
-- in the settings and the ones before it slide down out of its way (or up, when there is more room
-- above). When the screen is full the next kill waits until the oldest banner has been up long
-- enough to be read, so none is skipped.
--
-- Like every window of this add-on it takes no input, uses named gamepad fonts the console UI has
-- already loaded, and stays off while full-screen menus are up (controlling a siege weapon is no menu:
-- see ADDON.IsOnHud) (the sample in the settings excepted).
---------------------------------------------------------------------------------------------------

local banner = {
    chain = 0,      -- the player's own kills in a row in the kill feed
    textureState = "not loaded",
    items = {},     -- the banners on the screen, newest first
    waiting = {},   -- kills with no room yet, oldest first
    views = {},     -- the controls: one set for each banner that was ever up at once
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
-- How long the older banners take to make room, and the space between two banners.
local MOVE_MS = 250
local GAP = 8
-- At most this many at once, fewer if the screen has no room for them.
local MAX_BANNERS = 6
-- With kills waiting, the oldest banner gives up its place once it has been up this long.
local MIN_SHOW_MS = 1200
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

local function Texture(view, suffix, x, y, width, height, level)
    local parent = view.control
    local texture = WINDOW_MANAGER:CreateControl(view.name .. suffix, parent, CT_TEXTURE)
    texture:SetDrawLevel(level)
    return Place(texture, parent, x, y, width, height)
end

-- Held by its centre, so scaling it (the pop as it arrives) grows it from the middle.
local function CentredTexture(view, suffix, cx, cy, size, level)
    local parent = view.control
    local texture = WINDOW_MANAGER:CreateControl(view.name .. suffix, parent, CT_TEXTURE)
    texture:SetDrawLevel(level)
    texture:SetAnchor(CENTER, parent, TOPLEFT, cx, cy)
    texture:SetDimensions(size, size)
    return texture
end

local function Label(view, suffix, font, x, y, width, height, align)
    local parent = view.control
    local label = WINDOW_MANAGER:CreateControl(view.name .. suffix, parent, CT_LABEL)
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

-- The window all the banners are in. It holds the place and the size set in the settings, and the banners
-- are children placed inside it, so the size applies to the distances between them as well.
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
    top:SetHandler("OnUpdate", function()
        self:OnUpdate()
    end)
    self.control = top

    self.roots = self:Roots()
    self.root = self.roots[1]
    self:NewView()
    self:LoadPictures(1)
    return top
end

-- The controls of one banner.
function banner:NewView()
    local index = #self.views + 1
    local view = { name = NAME .. index }
    local control = WINDOW_MANAGER:CreateControl(view.name, self.control, CT_CONTROL)
    control:SetHidden(true)
    control:SetDimensions(WIDTH, HEIGHT)
    view.control = control

    -- back to front
    view.panel = Texture(view, "Panel", 0, 0, WIDTH, HEIGHT, 1)
    view.glow = Texture(view, "Glow", 0, 0, WIDTH, HEIGHT, 2)
    view.glow:SetBlendMode(TEX_BLEND_MODE_ADD)
    view.frame = Texture(view, "Frame", 0, 0, WIDTH, HEIGHT, 3)
    view.emblemFrame = CentredTexture(view, "EmblemFrame", 67, 65, 110, 4)
    view.emblemIcon = CentredTexture(view, "EmblemIcon", 67, 65, 82, 5)
    -- the game's own emblem of the victim's alliance; the add-on's crossed blades stand in when there
    -- is none to show
    view.badge = CentredTexture(view, "Badge", 67, 65, 86, 5)
    view.badge:SetHidden(true)
    view.tag = Texture(view, "Tag", WIDTH - 132, 14, 112, 28, 4)

    -- drawn instead of the pictures if they cannot be loaded: a plate and a bar of colour
    view.fallbackPlate = Texture(view, "FallbackPlate", 4, 4, WIDTH - 8, HEIGHT - 8, 1)
    view.fallbackPlate:SetColor(0.05, 0.06, 0.09, 0.88)
    view.fallbackPlate:SetHidden(true)
    view.fallbackBar = Texture(view, "FallbackBar", 4, 4, 7, HEIGHT - 8, 3)
    view.fallbackBar:SetHidden(true)

    view.header = Label(view, "Header", "ZoFontGamepadBold22", 140, 10, 236, 30)
    view.online = Label(view, "Online", ONLINE_FONTS[1], 140, 38, ONLINE_WIDTH, 48)
    view.sub = Label(view, "Sub", "ZoFontGamepad22", 140, 86, WIDTH - 160, 32)
    view.streak = Label(view, "Streak", "ZoFontGamepadBold20", WIDTH - 132, 14, 112, 28, TEXT_ALIGN_CENTER)
    view.streak:SetColor(0.05, 0.05, 0.08, 1)
    view.nth = Label(view, "Nth", "ZoFontGamepadBold27", WIDTH - 132, 48, 112, 38, TEXT_ALIGN_RIGHT)

    self.views[index] = view
    self:SetPictures(view)
    self:ApplyFallback(view)
    return view
end

-- A set of controls no banner is using.
function banner:FreeView()
    for _, view in ipairs(self.views) do
        if not view.item then
            return view
        end
    end
    return self:NewView()
end

---------------------------------------------------------------------------------------------------
-- The pictures
---------------------------------------------------------------------------------------------------

function banner:SetPictures(view)
    for key, picture in pairs(PICTURES) do
        view[key]:SetTexture(self.root .. "assets/" .. picture.file .. ".dds")
    end
end

function banner:LoadPictures(rootIndex)
    self.rootIndex = rootIndex
    self.root = self.roots[rootIndex]
    self.textureState = "loading"
    self.checks = 0
    for _, view in ipairs(self.views) do
        self:SetPictures(view)
    end
    zo_callLater(function() self:CheckPictures() end, TEXTURE_CHECK_MS)
end

-- Did every picture come out at its real size? A picture that did not load reports 1 x 1. Every banner
-- uses the same files, so the first one answers for all.
function banner:PicturesLoaded()
    local view = self.views[1]
    for key, picture in pairs(PICTURES) do
        local control = view[key]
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
    for _, view in ipairs(self.views) do
        self:ApplyFallback(view)
    end
end

function banner:ApplyFallback(view)
    local on = self.fallback or false
    for key in pairs(PICTURES) do
        view[key]:SetHidden(on)
    end
    view.fallbackPlate:SetHidden(not on)
    view.fallbackBar:SetHidden(not on)
    self:UpdateEmblem(view)
end

-- The game's emblem when there is one (it is the game's own picture, so it shows even when the
-- add-on's do not load), the add-on's crossed blades otherwise.
function banner:UpdateEmblem(view)
    local badge = view.badgeTexture
    view.badge:SetHidden(badge == nil)
    view.emblemIcon:SetHidden(self.fallback or badge ~= nil)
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
function banner:FitOnline(view, text)
    for _, font in ipairs(ONLINE_FONTS) do
        view.online:SetFont(font)
        if view.online:GetStringWidth(text) <= ONLINE_WIDTH then
            break
        end
    end
    view.online:SetText(text)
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

function banner:Fill(view, info)
    local r, g, b = AllianceRGB(info.alliance)
    for _, control in ipairs({ view.frame, view.emblemFrame, view.tag, view.fallbackBar }) do
        control:SetColor(r, g, b, 1)
    end
    view.glow:SetColor(r, g, b, 1)
    view.header:SetColor(r, g, b, 1)
    view.nth:SetColor(r, g, b, 1)
    view.online:SetColor(1, 1, 1, 1)
    view.sub:SetColor(0.80, 0.82, 0.86, 1)

    view.badgeTexture = AllianceBadge(info.alliance)
    if view.badgeTexture then
        view.badge:SetTexture(view.badgeTexture)
        view.badge:SetColor(1, 1, 1, 1)
    end
    self:UpdateEmblem(view)

    view.header:SetText(self:HeaderText(info.chain))
    self:FitOnline(view, info.online)
    view.sub:SetText(self:SubText(info))
    view.streak:SetText(string.format(L("BANNER_STREAK"), info.streak))
    view.nth:SetText(self:NthText(info.nth))
end

---------------------------------------------------------------------------------------------------
-- Showing it
---------------------------------------------------------------------------------------------------

local function Now()
    return GetFrameTimeMilliseconds and GetFrameTimeMilliseconds() or 0
end

local function EaseOut(p)
    return 1 - (1 - p) ^ 3
end

local function Scale()
    return (ADDON.sv.bannerScale or 100) / 100
end

local function DurationMs()
    return math.max(1, ADDON.sv.bannerSeconds or 4) * 1000
end

-- Which way the older banners go (1 down, -1 up: wherever there is more room) and how many banners
-- fit that way. Whether a window's own scale also stretches its distance from the edge of the screen
-- is not documented, so the less favourable reading is taken.
function banner:Room()
    local scale = Scale()
    local y = ADDON.sv.bannerY or 0
    local height = HEIGHT * scale
    local below = GuiRoot:GetHeight() - math.max(y, y * scale)
    local above = math.min(y, y * scale) + height
    local direction, room = 1, below
    if above > below then
        direction, room = -1, above
    end
    local fits = math.floor((room + GAP * scale) / (height + GAP * scale))
    return direction, math.max(1, math.min(MAX_BANNERS, fits))
end

-- How far down the stack a banner is, 0 being the place of the newest; in between while it moves.
local function SlotAt(item, now)
    local p = math.min(1, (now - item.moveMs) / MOVE_MS)
    return item.slotFrom + (item.slot - item.slotFrom) * EaseOut(p)
end

local function IsLeaving(item, now)
    return now - item.startMs > item.durationMs - OUTRO_MS
end

-- Puts a banner on the screen, in the first place; the others move on by one.
function banner:Insert(info, now)
    local view = self:FreeView()
    local item = { info = info, view = view, startMs = now, durationMs = DurationMs(), slot = 0, slotFrom = 0, moveMs = now }
    view.item = item
    for index, other in ipairs(self.items) do
        other.slotFrom = SlotAt(other, now)
        other.slot = index
        other.moveMs = now
    end
    table.insert(self.items, 1, item)
    self:Fill(view, info)
    view.control:SetHidden(false)
end

function banner:Remove(index)
    local item = table.remove(self.items, index)
    item.view.item = nil
    item.view.control:SetHidden(true)
end

-- Lets the waiting kills in, oldest first, as far as there is room. If there is none, the oldest
-- banner starts to leave as soon as it has had its time.
function banner:Admit(now)
    while #self.waiting > 0 do
        local _, fits = self:Room()
        local staying, oldest = 0, nil
        for _, item in ipairs(self.items) do
            if not IsLeaving(item, now) then
                staying = staying + 1
                oldest = item
            end
        end
        if staying >= fits then
            if now - oldest.startMs < MIN_SHOW_MS then
                return
            end
            -- it fades from this moment on
            oldest.durationMs = now - oldest.startMs + OUTRO_MS - 1
        end
        self:Insert(table.remove(self.waiting, 1), now)
    end
end

function banner:Show(info)
    if not self:Create() then
        return false
    end
    info.time = Now()
    self.waiting[#self.waiting + 1] = info
    self.control:SetHidden(false)
    self:OnUpdate()
    return true
end

-- Everything off, at once.
function banner:Hide()
    self.waiting = {}
    for index = #self.items, 1, -1 do
        self:Remove(index)
    end
    if self.control then
        self.control:SetHidden(true)
    end
end

function banner:IsShown()
    return #self.items > 0
end

-- A real kill's banner goes away with the HUD; the sample is shown wherever it was asked for.
function banner:DropRealKills()
    for index = #self.items, 1, -1 do
        if not self.items[index].info.sample then
            self:Remove(index)
        end
    end
    for index = #self.waiting, 1, -1 do
        if not self.waiting[index].sample then
            table.remove(self.waiting, index)
        end
    end
end

function banner:OnUpdate()
    if not self.control then
        return
    end
    local now = Now()
    if not ADDON.IsOnHud() then
        self:DropRealKills()
    end
    for index = #self.items, 1, -1 do
        local item = self.items[index]
        if now - item.startMs >= item.durationMs then
            self:Remove(index)
        end
    end
    self:Admit(now)
    if #self.items == 0 then
        self.control:SetHidden(true)
        return
    end

    local sv = ADDON.sv
    self.control:SetScale(Scale())
    self.control:ClearAnchors()
    self.control:SetAnchor(TOP, GuiRoot, TOP, sv.bannerX or 0, sv.bannerY or 0)
    local direction = self:Room()
    for _, item in ipairs(self.items) do
        self:Draw(item, now, direction)
    end
end

function banner:Draw(item, now, direction)
    local view, info = item.view, item.info
    local t = now - item.startMs
    local total = item.durationMs

    local alpha, dx, pop = 1, 0, 1
    if t < INTRO_MS then
        local p = EaseOut(t / INTRO_MS)
        alpha, dx, pop = p, -SLIDE_IN * (1 - p), 1 + 0.3 * (1 - p)
    elseif t > total - OUTRO_MS then
        local p = (t - (total - OUTRO_MS)) / OUTRO_MS
        alpha, dx = 1 - p, SLIDE_OUT * p
    end
    view.control:SetAlpha(alpha)
    view.control:ClearAnchors()
    view.control:SetAnchor(TOPLEFT, self.control, TOPLEFT, dx, direction * SlotAt(item, now) * (HEIGHT + GAP))
    view.emblemFrame:SetScale(pop)
    view.emblemIcon:SetScale(pop)
    view.badge:SetScale(pop)
    -- the glow flares as it arrives and settles
    view.glow:SetAlpha(0.3 + 0.6 * math.max(0, 1 - t / GLOW_FADE_MS))

    if info.pending and not info.skill and not info.skillUnknown and now - info.time > SKILL_WAIT_MS then
        info.skillUnknown = true
        view.sub:SetText(self:SubText(info))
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
    if not ADDON.sv.bannerEnabled or not ADDON.IsOnHud() then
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

-- The killing blow arrived after the kill feed line: the banner of that kill learns its skill, on the
-- screen or still waiting for room.
function banner:OnKillAttributed(pending)
    for _, item in ipairs(self.items) do
        if item.info.pending == pending then
            item.info.skill = pending.abilityName
            item.view.sub:SetText(self:SubText(item.info))
            return
        end
    end
    for _, info in ipairs(self.waiting) do
        if info.pending == pending then
            info.skill = pending.abilityName
            return
        end
    end
end

local SAMPLE_ALLIANCES = { ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT }

-- A made-up kill, for the settings panel and /pbkl banner, in the next alliance's colour each time.
-- Asked for again while one is up, it joins it, the way quick kills do.
function banner:AddSample()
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

-- For the sliders: samples already up are only moved and kept up, not started again; with none up, one
-- is shown.
function banner:ShowSample()
    local found = false
    for _, item in ipairs(self.items) do
        if item.info.sample then
            found = true
            item.startMs = Now() - INTRO_MS
            item.durationMs = DurationMs()
        end
    end
    if not found then
        return self:AddSample()
    end
    self:OnUpdate()
    return true
end
