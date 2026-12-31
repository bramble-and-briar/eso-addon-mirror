-- KMarkers: personal 3D world markers with export / import
local ADDON  = "KMarkers"
local PREFIX = "KM5"   -- KM1 to KM4 strings can still be imported
local WM     = WINDOW_MANAGER
local ROWS   = 8
local ROW_H  = 30
local WIN_W  = 470

-- Built-in game textures. If one shows up blank in game, just swap its path here.
local ICONS = {
    { key = "boss",    tex = "/esoui/art/icons/poi/poi_groupboss_complete.dds" },
    { key = "tank",    tex = "/esoui/art/lfg/gamepad/lfg_roleicon_tank.dds" },
    { key = "dps",     tex = "/esoui/art/lfg/gamepad/lfg_roleicon_dps.dds" },
	{ key = "healer",  tex = "/esoui/art/lfg/gamepad/lfg_roleicon_healer.dds" },
    { key = "shrine",  tex = "/esoui/art/icons/poi/poi_wayshrine_complete.dds" },
    { key = "craft",   tex = "/esoui/art/icons/poi/poi_crafting_complete.dds" },
    { key = "camp",    tex = "/esoui/art/icons/poi/poi_camp_complete.dds" },
    { key = "ruin",    tex = "/esoui/art/icons/poi/poi_ayleidruin_complete.dds" },
    { key = "quest",   tex = "/esoui/art/compass/quest_icon_assisted.dds" },
    { key = "ok",      tex = "/esoui/art/buttons/accept_up.dds" },
    { key = "stop",    tex = "/esoui/art/buttons/decline_up.dds" },
}
local ICON_BY_KEY = {}
for _, ic in ipairs(ICONS) do ICON_BY_KEY[ic.key] = ic.tex end
-- not in the picker anymore, but older markers and import strings may still use them
ICON_BY_KEY.dungeon = "/esoui/art/icons/poi/poi_dungeon_complete.dds"
ICON_BY_KEY.trial   = "/esoui/art/icons/poi/poi_raiddungeon_complete.dds"
ICON_BY_KEY.delve   = "/esoui/art/icons/poi/poi_delve_complete.dds"
local function IconTex(key) return ICON_BY_KEY[key] or ICONS[1].tex end

-- Colors are stored as "RRGGBB" text. White = the texture's original look.
local WHITE = "FFFFFF"
local COLORS = { WHITE, "FF3333", "FF9922", "FFE633", "44DD44", "33DDEE", "4488FF", "CC55FF" }

local function HexToRGB(hex)
    hex = hex or WHITE
    return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
        tonumber(hex:sub(5, 6), 16) / 255
end

local function RGBToHex(r, g, b)
    return string.format("%02X%02X%02X", zo_round(r * 255), zo_round(g * 255), zo_round(b * 255))
end

-- returns nil for white or anything invalid, so markers only store real colors
local function CleanColor(hex)
    if type(hex) ~= "string" or not hex:match("^%x%x%x%x%x%x$") then return nil end
    hex = hex:upper()
    if hex == WHITE then return nil end
    return hex
end

local defaults = {
    markers     = {},     -- { zone, x, y, z, icon, name, hidden }
    show        = true,
    size        = 1.2,    -- icon size in meters for markers without their own
    markSize    = 0.5,    -- size picked for new markers
    maxDist     = 150,    -- meters, visibility radius for markers without their own
    markText    = 20,     -- text size picked for new markers
    markRadius  = 60,     -- visibility radius (meters) picked for new markers
    icon        = "boss",
    color       = "FFFFFF", -- color picked for new markers
    markLift    = 0,      -- height offset in meters for new markers
    collapsed   = {},     -- [zoneId] = true
    iconEnabled = true,
    locked      = false,
    autoClose   = true,   -- close the panel when the player moves
    iconX       = 350,
    iconY       = 300,
}

-- Known instances. Any other zone uses the game's own zone name.
local INSTANCES = {
    [636]  = "HRC", [638]  = "AA",  [639]  = "SO",
    [725]  = "MoL", [975]  = "HoF", [1000] = "AS",
    [1051] = "CR",  [1121] = "SS",  [1196] = "KA",
    [1263] = "RG",  [1344] = "DSR", [1427] = "SE",
    [1478] = "LC",  [1548] = "OC",  [1565] = "OO",
    [635]  = "DSA", [677]  = "MA",  [1082] = "BRP",
}

local function InstanceName(zone)
    local name = zo_strformat("<<1>>", GetZoneNameById(zone))
    if name == "" then name = "Zone " .. zone end
    if INSTANCES[zone] then name = name .. " (" .. INSTANCES[zone] .. ")" end
    return name
end

local sv, world, cam
local pool, lastShown = {}, 0
local win, nameEdit, ioEdit, statusLabel, countLabel, listBox, shareBox, slider, emptyLabel
local iconButtons, rows = {}, {}
local showCheck, autoCloseCheck, iconControl, panelFragment, iconFragment
local iconFragmentActive, panelOpen = false, false
local offset, entries = 0, {}
local settingScroll = false -- true while the code itself moves the list slider
local ctlId = 0
local labelRoot, textEdit, markButton, moveButton, cancelButton
local copyButton
local labelPool, lastLabels = {}, 0
local sliders = {}          -- size / text / lift / radius
local draftText, draftRadius
local settingSize = false -- true while the code itself moves the slider
local editing, draftIcon, draftSize   -- marker being edited and its unsaved picks
local draftColor
local draftPos          -- unsaved position from "Move here"
local IO_MAX = 30000    -- size of the export / import box
local colorButtons, customButton = {}, nil

-- Size slider. The number is in tenths of a meter: 20 = 2 m, 100 = 10 m.
local SIZE_MIN, SIZE_MAX = 5, 100
local LIFT_MIN, LIFT_MAX = -50, 200 -- tenths of a meter: -5 m to +20 m
local draftLift
local TEXT_MIN, TEXT_MAX = 10, 60
local RADIUS_MIN, RADIUS_MAX = 5, 500 -- meters
local NO_ICON = "none"

local function Clamp(v, lo, hi) return math.min(math.max(zo_round(v), lo), hi) end

-- cut to at most max bytes without splitting a letter such as "ã" or "ç"
local function CutText(s, max)
    if #s <= max then return s end
    local cut = max
    while cut > 0 do
        local nextByte = s:byte(cut + 1)
        if nextByte < 128 or nextByte >= 192 then break end -- a new character starts here
        cut = cut - 1
    end
    return s:sub(1, cut)
end

local function Clean(s, max)
    s = tostring(s or "")
    s = (s:gsub("[;:|%c]", " "))
    s = (s:gsub("^%s+", ""):gsub("%s+$", ""))
    s = CutText(s, max or 40)
    return (s:gsub("%s+$", "")) -- the cut can leave a space at the end
end

local function SetStatus(msg)
    if statusLabel then statusLabel:SetText(msg or "") end
end

---------------------------------------------------------------------
-- 3D rendering
---------------------------------------------------------------------
local function GetTex(i)
    local t = pool[i]
    if not t then
        t = WM:CreateControl(ADDON .. "Tex" .. i, world, CT_TEXTURE)
        t:Create3DRenderSpace()
        t:Set3DRenderSpaceUsesDepthBuffer(false) -- visible through walls
        t:SetHidden(true)
        pool[i] = t
    end
    return t
end

local function GetWorldLabel(i)
    local l = labelPool[i]
    if not l then
        l = WM:CreateControl(ADDON .. "Text" .. i, labelRoot, CT_LABEL)
        l:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        l:SetColor(1, 0.95, 0.75, 1)
        l:SetHidden(true)
        labelPool[i] = l
    end
    return l
end

-- joined "name + text" for markers without an icon, rebuilt only when either changes.
-- Kept outside the marker so it never ends up in SavedVariables.
local joinedCache = setmetatable({}, { __mode = "k" })

local function JoinedText(m)
    local name, text = m.name or "", m.text
    if not text or text == "" then return name end
    local c = joinedCache[m]
    if not c then
        c = {}
        joinedCache[m] = c
    end
    if c.name ~= name or c.text ~= text then
        c.name, c.text, c.joined = name, text, name .. "\n" .. text
    end
    return c.joined
end

-- Temporary list of the markers in the current zone, in the same order as sv.markers.
-- It holds references to the saved markers (not copies) and is never saved.
local zoneCache = {}
local cacheZone -- zone ID the cache was built for; nil = rebuild needed

-- call after adding, removing or reordering markers, or changing a marker's zone
local function InvalidateZoneCache()
    cacheZone = nil
    zoneCache = {} -- also drops references to deleted markers
end

local function RebuildZoneCache(zone)
    zoneCache = {}
    for _, m in ipairs(sv.markers) do
        if m.zone == zone then zoneCache[#zoneCache + 1] = m end
    end
    cacheZone = zone
end

local function OnUpdate()
    if world:IsHidden() then return end -- menus: nothing is visible
    local shown, labels = 0, 0
    local camX, camY, camZ, uiW, uiH
    if sv.show and #sv.markers > 0 then
        local zone, px, py, pz = GetUnitWorldPosition("player")
        if zone ~= cacheZone then RebuildZoneCache(zone) end
        local camReady = false
        local fx, fy, fz, rx, ry, rz, ux, uy, uz
        for _, m in ipairs(zoneCache) do
            if not m.hidden then
                local x, y, z = m.x, m.y, m.z
                if m == editing and draftPos then x, y, z = draftPos.x, draftPos.y, draftPos.z end
                local dx, dy, dz = x - px, y - py, z - pz
                local dist = math.sqrt(dx * dx + dy * dy + dz * dz) / 100
                local radius = m.radius or sv.maxDist
                if m == editing then radius = draftRadius end -- live preview
                if dist <= radius then
                    if not camReady then
                        Set3DRenderSpaceToCurrentCamera(cam:GetName())
                        fx, fy, fz = cam:Get3DRenderSpaceForward()
                        rx, ry, rz = cam:Get3DRenderSpaceRight()
                        ux, uy, uz = cam:Get3DRenderSpaceUp()
                        camX, camY, camZ = GuiRender3DPositionToWorldPosition(cam:Get3DRenderSpaceOrigin())
                        uiW, uiH = GuiRoot:GetDimensions()
                        camReady = true
                    end
                    local icon, textSize, lift = m.icon, m.textSize or defaults.markText, m.lift or 0
                    local size = m.size or sv.size
                    if m == editing then -- live preview
                        icon, textSize, lift, size = draftIcon, draftText, draftLift, draftSize
                    end
                    local my = y + 150 + zo_round(lift * 100)
                    local textY, msg = my, nil

                    if icon == NO_ICON then
                        -- no icon: show name + text at the marker position
                        msg = JoinedText(m)
                    else
                        shown = shown + 1
                        local t = GetTex(shown)
                        local tex = IconTex(icon)
                        if t.kmTex ~= tex then t:SetTexture(tex) t.kmTex = tex end
                        local color = m.color or WHITE
                        if t.kmColor ~= color then
                            local r, g, b = HexToRGB(color)
                            t:SetColor(r, g, b, 1)
                            t.kmColor = color
                        end
                        local s = size * math.max(1, dist / 15) -- keeps far markers readable
                        t:Set3DLocalDimensions(s, s)
                        t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(x, my, z))
                        t:Set3DRenderSpaceForward(fx, fy, fz)
                        t:Set3DRenderSpaceRight(rx, ry, rz)
                        t:Set3DRenderSpaceUp(ux, uy, uz)
                        t:SetHidden(false)
                        msg = m.text
                        textY = my - s * 50 -- just under the icon
                    end

                    -- text: project the world point onto the screen
                    if msg and msg ~= "" then
                        local ox, oy, oz = x - camX, textY - camY, z - camZ
                        local depth = ox * fx + oy * fy + oz * fz
                        if depth > 0 then
                            local w, h = GetWorldDimensionsOfViewFrustumAtDepth(depth)
                            local sx = (ox * rx + oy * ry + oz * rz) * uiW / w
                            local sy = -(ox * ux + oy * uy + oz * uz) * uiH / h
                            labels = labels + 1
                            local l = GetWorldLabel(labels)
                            if l.kmSize ~= textSize then
                                l:SetFont("$(BOLD_FONT)|" .. textSize .. "|soft-shadow-thick")
                                l.kmSize = textSize
                            end
                            if l.kmText ~= msg then
                                l:SetText(msg)
                                l.kmText = msg
                            end
                            local color = m.color or "" -- "" = default label color
                            if l.kmColor ~= color then
                                if m.color then
                                    local r, g, b = HexToRGB(color)
                                    l:SetColor(r, g, b, 1)
                                else
                                    l:SetColor(1, 0.95, 0.75, 1)
                                end
                                l.kmColor = color
                            end
                            l:ClearAnchors()
                            l:SetAnchor(icon == NO_ICON and CENTER or TOP, GuiRoot, CENTER, sx, sy)
                            l:SetHidden(false)
                        end
                    end
                end
            end
        end
    end
    for i = shown + 1, lastShown do
        if pool[i] then pool[i]:SetHidden(true) end
    end
    lastShown = shown
    for i = labels + 1, lastLabels do
        labelPool[i]:SetHidden(true)
    end
    lastLabels = labels
end

---------------------------------------------------------------------
-- Data: mark / export / import
---------------------------------------------------------------------
local Refresh -- forward declaration

local function MarkHere(customName, text)
    local zone, x, y, z = GetUnitWorldPosition("player")
    local name = Clean(customName)
    if name == "" then name = Clean(zo_strformat("<<1>>", GetPlayerLocationName())) end
    if name == "" then name = "Marker " .. (#sv.markers + 1) end
    table.insert(sv.markers, { zone = zone, x = x, y = y, z = z, icon = sv.icon,
        size = sv.markSize, color = CleanColor(sv.color), name = name,
        lift = sv.markLift ~= 0 and sv.markLift or nil, text = Clean(text, 60),
        textSize = sv.markText, radius = sv.markRadius })
    InvalidateZoneCache()
    sv.collapsed[zone] = nil -- open the group so the new marker is visible
    SetStatus("Marker added: " .. name)
    if Refresh then Refresh() end
end

-- give missing or wrong optional fields safe values; valid data is not changed
local function RepairMarker(m)
    if type(m.name) ~= "string" then
        m.name = type(m.name) == "number" and tostring(m.name) or "Marker"
    end
    if type(m.icon) ~= "string" or not m.icon:match("^[%w_]+$") then m.icon = "boss" end
    if m.color ~= nil then m.color = CleanColor(m.color) end
    if m.text ~= nil and type(m.text) ~= "string" then m.text = nil end
    for _, key in ipairs({ "size", "lift", "textSize", "radius" }) do
        if m[key] ~= nil and type(m[key]) ~= "number" then m[key] = nil end
    end
end

-- set damaged entries aside (not deleted) so they cannot raise errors every frame
-- returns how many were set aside this time
local function SetAsideDamaged()
    local count = 0
    for i = #sv.markers, 1, -1 do
        local m = sv.markers[i]
        if type(m) ~= "table" or type(m.zone) ~= "number" or type(m.x) ~= "number"
                or type(m.y) ~= "number" or type(m.z) ~= "number" then
            sv.damaged = sv.damaged or {}
            table.insert(sv.damaged, table.remove(sv.markers, i))
            count = count + 1
        else
            RepairMarker(m)
        end
    end
    return count
end

-- zoneFilter = nil exports everything
local function Export(zoneFilter)
    local parts = { PREFIX }
    for _, m in ipairs(sv.markers) do
        if not zoneFilter or m.zone == zoneFilter then
            parts[#parts + 1] = string.format("%d:%d:%d:%d:%s:%d:%s:%d:%d:%d:%s:%s",
                m.zone, m.x, m.y, m.z, m.icon, math.floor((m.size or sv.size) * 10 + 0.5),
                m.color or WHITE, zo_round((m.lift or 0) * 10), m.textSize or defaults.markText,
                m.radius or sv.maxDist, Clean(m.name), Clean(m.text, 60))
        end
    end
    return table.concat(parts, ";"), #parts - 1
end

local function Import(text)
    text = (tostring(text or ""):gsub("[\r\n]", ""))
    local version
    local added, updated, skipped = 0, 0, 0
    local incoming = {}
    for chunk in string.gmatch(text, "[^;]+") do
        chunk = chunk:gsub("^%s+", ""):gsub("%s+$", "")
        if not version then
            if chunk ~= "KM1" and chunk ~= "KM2" and chunk ~= "KM3" and chunk ~= "KM4"
                and chunk ~= "KM5" then
                return nil, "Invalid string (must start with KM1 to KM5)"
            end
            version = chunk
        else
            local zone, x, y, z, icon, rest = chunk:match("^(%-?%d+):(%-?%d+):(%-?%d+):(%-?%d+):([%w_]+):?(.*)$")
            local size, name, note, color, lift, textSize, radius
            if zone and version == "KM5" then
                size, color, lift, textSize, radius, name, note =
                    rest:match("^(%d+):(%x*):(%-?%d+):(%d+):(%d+):([^:]*):?(.*)$")
                if not size then zone = nil end
            elseif zone and version == "KM4" then
                size, color, lift, name, note = rest:match("^(%d+):(%x*):(%-?%d+):([^:]*):?(.*)$")
                if not size then zone = nil end
            elseif zone and version == "KM3" then
                size, color, name, note = rest:match("^(%d+):(%x*):([^:]*):?(.*)$")
                if not size then zone = nil end
            elseif zone and version == "KM2" then
                size, name, note = rest:match("^(%d+):([^:]*):?(.*)$")
                if not size then zone = nil end
            else
                name = rest
            end
            if zone then
                -- reject absurd numbers (10,000,000 cm = 100 km)
                for _, v in ipairs({ zone, x, y, z }) do
                    if math.abs(tonumber(v)) > 10000000 then zone = nil break end
                end
            end

            if zone then
                zone, x, y, z = tonumber(zone), tonumber(x), tonumber(y), tonumber(z)
                if icon ~= NO_ICON and not ICON_BY_KEY[icon] then icon = "boss" end
                local new = { zone = zone, x = x, y = y, z = z, icon = icon, name = Clean(name) }
                if size then
                    new.size = math.min(math.max(tonumber(size) / 10, 0.5), SIZE_MAX / 10)
                    new.text = Clean(note, 60)
                    new.color = CleanColor(color)
                end
                if lift then
                    local v = math.min(math.max(tonumber(lift), LIFT_MIN), LIFT_MAX)
                    if v ~= 0 then new.lift = v / 10 end
                end
                if textSize then
                    new.textSize = Clamp(tonumber(textSize), TEXT_MIN, TEXT_MAX)
                    new.radius = Clamp(tonumber(radius), RADIUS_MIN, RADIUS_MAX)
                end
                incoming[#incoming + 1] = { new = new, size = size, lift = lift, textSize = textSize }
            else
                skipped = skipped + 1
            end
        end
    end
    if not version then return nil, "Empty string" end

    -- each saved marker can match only one imported entry
    local claimed = {}
    local function Match(entry, sameName)
        local new = entry.new
        for _, m in ipairs(sv.markers) do
            if not claimed[m] and m.zone == new.zone and m.x == new.x and m.y == new.y
                    and m.z == new.z and (not sameName or m.name == new.name) then
                claimed[m] = true
                entry.old = m
                return
            end
        end
    end
    -- same name first, so stacked markers keep their own settings
    for _, entry in ipairs(incoming) do Match(entry, true) end
    for _, entry in ipairs(incoming) do
        if not entry.old then Match(entry, false) end
    end

    local hasColor = version == "KM3" or version == "KM4" or version == "KM5"
    for _, entry in ipairs(incoming) do
        local new, old = entry.new, entry.old
        local size, lift, textSize = entry.size, entry.lift, entry.textSize
        -- an empty name keeps the saved one; a new or still blank marker gets "Marker"
        if new.name == "" then
            new.name = old and old.name ~= "" and old.name or "Marker"
        end
        -- a missing saved value means the default that Export writes for it
        local textChanged = textSize and old and (old.textSize or defaults.markText) ~= new.textSize
        local radiusChanged = textSize and old and (old.radius or sv.maxDist) ~= new.radius
        if not old then
            table.insert(sv.markers, new)
            sv.collapsed[new.zone] = nil
            claimed[new] = true
            added = added + 1
        elseif size and ((hasColor and old.color ~= new.color) or (lift and old.lift ~= new.lift)
                or textChanged or radiusChanged or old.icon ~= new.icon or old.name ~= new.name
                or (old.text or "") ~= new.text or (old.size or sv.size) ~= new.size) then
            old.icon, old.name, old.text, old.size = new.icon, new.name, new.text, new.size
            if hasColor then old.color = new.color end -- older strings keep your color
            if lift then old.lift = new.lift end       -- and your height
            if textChanged then old.textSize = new.textSize end
            if radiusChanged then old.radius = new.radius end
            updated = updated + 1
        else
            skipped = skipped + 1
        end
    end
    -- updated entries keep their zone, so only new ones change what is cached
    if added > 0 then InvalidateZoneCache() end
    return added, skipped, updated
end

---------------------------------------------------------------------
-- UI helpers
---------------------------------------------------------------------
local GOLD  = { 0.77, 0.72, 0.55 }
local TAN   = { 0.42, 0.37, 0.27, 1 }
local HOVER = { 0.62, 0.54, 0.37, 1 }

local function NextName(prefix)
    ctlId = ctlId + 1
    return ADDON .. prefix .. ctlId
end

-- solid colour rectangle
local function MakeBox(parent, x, y, w, h, r, g, b, a)
    local c = WM:CreateControl(NextName("Box"), parent, CT_TEXTURE)
    c:SetDimensions(w, h)
    c:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    c:SetColor(r, g, b, a)
    return c
end

-- native ESO button with a coloured fill behind it
local function MakeHit(parent, x, y, w, h, level, color)
    local b = WM:CreateControl(NextName("Hit"), parent, CT_BUTTON)
    b:SetDimensions(w, h)
    b:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    b:SetMouseEnabled(true)
    b:SetDrawLevel(level)
    b.fill = WM:CreateControl(NextName("Fill"), b, CT_TEXTURE)
    b.fill:SetAnchorFill(b)
    b.fill:SetColor(unpack(color))
    b.fill:SetDrawLevel(level - 1)
    return b
end

local function MakeLabel(parent, text, x, y, w, h, font)
    local l = WM:CreateControl(NextName("Lbl"), parent, CT_LABEL)
    l:SetFont(font or "ZoFontGame")
    l:SetText(text)
    l:SetDimensions(w, h)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    l:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    return l
end

-- tooltip texts, looked up by the button's current label
local TIPS = {
    ["Import"]        = "Import markers from a string",
    ["Export"]        = "Export this group's markers",
    ["Back"]          = "Show all your markers",
    ["Delete all"]    = "Delete every marker",
    ["Click again"]   = "Click to confirm delete",
    ["+ Mark here"]   = "Add a marker where you stand",
    ["Save changes"]  = "Save your edits",
    ["Move here"]     = "Move this marker to your position",
    ["Copy"]          = "New marker here with these settings",
    ["Cancel"]        = "Stop editing without saving",
    ["Reset"]         = "Back to the default value",
    ["Custom"]        = "Pick any color",
    ["Export all"]    = "Export every marker",
    ["On"]            = "Hide this marker",
    ["Off"]           = "Show this marker",
    ["X"]             = "Delete this marker",
    ["?"]             = "Click again to delete",
}

-- text can be a string or a function returning one; keeps existing handlers
local function AddTip(ctrl, text)
    ZO_PreHookHandler(ctrl, "OnMouseEnter", function()
        local msg = text
        if type(msg) == "function" then msg = msg() end
        if not msg then return end
        InitializeTooltip(InformationTooltip, ctrl, BOTTOM, 0, -5, TOP)
        SetTooltipText(InformationTooltip, msg)
    end)
    local function Hide() ClearTooltip(InformationTooltip) end
    ZO_PreHookHandler(ctrl, "OnMouseExit", Hide)
    ZO_PreHookHandler(ctrl, "OnEffectivelyHidden", Hide)
end

-- flat tan button, like the reference panel
local function MakeButton(parent, text, x, y, w, h, fn)
    local b = MakeHit(parent, x, y, w, h, 6, TAN)
    b.base = TAN
    b.label = MakeLabel(b, text, 0, 0, w, h, "ZoFontGameBold")
    b.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    b.label:SetColor(1, 1, 1, 1)
    b.label:SetDrawLevel(7)
    b:SetHandler("OnMouseEnter", function() b.fill:SetColor(unpack(HOVER)) end)
    b:SetHandler("OnMouseExit", function() b.fill:SetColor(unpack(b.base)) end)
    b:SetHandler("OnClicked", function()
        PlaySound(SOUNDS.DEFAULT_CLICK)
        fn(b)
    end)
    AddTip(b, function() return TIPS[b.label:GetText()] end)
    return b
end

local function MakeEdit(parent, multiline, x, y, w, h)
    local bg = WM:CreateControlFromVirtual(NextName("EditBG"), parent, "ZO_EditBackdrop")
    bg:SetDimensions(w, h)
    bg:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    local eb = WM:CreateControlFromVirtual(NextName("Edit"), bg,
        multiline and "ZO_DefaultEditMultiLineForBackdrop" or "ZO_DefaultEditForBackdrop")
    eb:SetMaxInputChars(multiline and IO_MAX or 40)
    eb:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    return eb
end

local function UpdateIconSelection()
    for key, b in pairs(iconButtons) do
        b:SetAlpha(key == (editing and draftIcon or sv.icon) and 1 or 0.35)
    end
    local size, text, lift, radius = sv.markSize, sv.markText, sv.markLift, sv.markRadius
    if editing then size, text, lift, radius = draftSize, draftText, draftLift, draftRadius end
    local function Show(key, value, lo, hi)
        sliders[key].ctrl:SetValue(math.min(math.max(value, lo), hi))
        sliders[key].value:SetText(value) -- older markers show their real value
    end
    settingSize = true
    Show("size", zo_round(size * 10), SIZE_MIN, SIZE_MAX)
    Show("text", text, TEXT_MIN, TEXT_MAX)
    Show("lift", zo_round(lift * 10), LIFT_MIN, LIFT_MAX)
    Show("radius", radius, RADIUS_MIN, RADIUS_MAX)
    settingSize = false
end

local function SetSizePick(value)
    value = Clamp(value, SIZE_MIN, SIZE_MAX)
    if editing then draftSize = value / 10 else sv.markSize = value / 10 end
    sliders.size.value:SetText(value)
end

local function SetTextPick(value)
    value = Clamp(value, TEXT_MIN, TEXT_MAX)
    if editing then draftText = value else sv.markText = value end
    sliders.text.value:SetText(value)
end

local function SetLiftPick(value)
    value = Clamp(value, LIFT_MIN, LIFT_MAX)
    if editing then draftLift = value / 10 else sv.markLift = value / 10 end
    sliders.lift.value:SetText(value)
end

local function SetRadiusPick(value)
    value = Clamp(value, RADIUS_MIN, RADIUS_MAX)
    if editing then draftRadius = value else sv.markRadius = value end
    sliders.radius.value:SetText(value)
end

local function UpdateColorSelection()
    local current = sv.color
    if editing then current = draftColor end
    local preset = false
    for hex, b in pairs(colorButtons) do
        b:SetAlpha(hex == current and 1 or 0.35)
        if hex == current then preset = true end
    end
    if preset then
        customButton.label:SetColor(1, 1, 1, 1)
    else
        local r, g, b = HexToRGB(current)
        customButton.label:SetColor(r, g, b, 1)
    end
end

local function SetColorPick(hex)
    if editing then draftColor = hex else sv.color = hex end
    UpdateColorSelection()
end

local function UpdateEditButtons()
    markButton.label:SetText(editing and "Save changes" or "+ Mark here")
    moveButton:SetHidden(editing == nil)
    copyButton:SetHidden(editing == nil)
    cancelButton:SetHidden(editing == nil)
end

local function StopEdit()
    editing, draftPos = nil, nil
    nameEdit:SetText("")
    textEdit:SetText("")
    nameEdit:LoseFocus()
    textEdit:LoseFocus()
end

local function StartEdit(m)
    editing, draftIcon, draftSize = m, m.icon, m.size or sv.size
    draftPos = nil
    draftColor = m.color or WHITE
    draftLift = m.lift or 0
    draftText = m.textSize or defaults.markText
    draftRadius = m.radius or sv.maxDist
    nameEdit:SetText(m.name)
    textEdit:SetText(m.text or "")
    if m.icon ~= NO_ICON and not iconButtons[m.icon] then
        SetStatus("Old icon: pick a new one to replace it.")
    else
        SetStatus("Editing: " .. m.name)
    end
end

local function MarkOrSave()
    if editing then
        local name = Clean(nameEdit:GetText())
        if name ~= "" then editing.name = name end
        editing.text = Clean(textEdit:GetText(), 60)
        editing.icon, editing.size = draftIcon, draftSize
        editing.color = CleanColor(draftColor)
        editing.lift = draftLift ~= 0 and draftLift or nil
        editing.textSize, editing.radius = draftText, draftRadius
        if draftPos then editing.x, editing.y, editing.z = draftPos.x, draftPos.y, draftPos.z end
        SetStatus("Saved: " .. editing.name)
        StopEdit()
        Refresh()
    else
        local name, text = nameEdit:GetText(), textEdit:GetText()
        StopEdit()
        MarkHere(name, text)
    end
end

-- new marker where you stand, using the settings shown in the panel.
-- The marker being edited is not changed, so you can keep pressing Copy.
local function CopyHere()
    if not editing then return end
    local zone, x, y, z = GetUnitWorldPosition("player")
    local name = Clean(nameEdit:GetText())
    if name == "" then name = editing.name end
    table.insert(sv.markers, { zone = zone, x = x, y = y, z = z, icon = draftIcon,
        size = draftSize, color = CleanColor(draftColor), name = name,
        lift = draftLift ~= 0 and draftLift or nil, text = Clean(textEdit:GetText(), 60),
        textSize = draftText, radius = draftRadius })
    InvalidateZoneCache()
    sv.collapsed[zone] = nil
    SetStatus("Copy added: " .. name)
    Refresh()
end

---------------------------------------------------------------------
-- List
---------------------------------------------------------------------
local Render

-- the marker whose X was clicked once; a second click deletes it
local confirmDel
local CONFIRM_UPDATE = ADDON .. "ConfirmDelete"

local function StopConfirm()
    confirmDel = nil
    EVENT_MANAGER:UnregisterForUpdate(CONFIRM_UPDATE)
end

-- entries = instance headers, each followed by its markers
local function BuildEntries()
    local here = GetUnitWorldPosition("player")
    local groups, zones = {}, {}
    for _, m in ipairs(sv.markers) do
        if not groups[m.zone] then
            groups[m.zone] = {}
            zones[#zones + 1] = m.zone
        end
        table.insert(groups[m.zone], m)
    end
    -- the zone you are in comes first, the others by name
    table.sort(zones, function(a, b)
        if a == b then return false end
        if a == here then return true end
        if b == here then return false end
        return InstanceName(a) < InstanceName(b)
    end)

    entries = {}
    for _, zone in ipairs(zones) do
        entries[#entries + 1] = { header = zone, count = #groups[zone] }
        if not sv.collapsed[zone] then
            for _, m in ipairs(groups[zone]) do
                entries[#entries + 1] = { marker = m }
            end
        end
    end
end

---------------------------------------------------------------------
-- Drag and drop: reorder markers inside their zone
---------------------------------------------------------------------
local DRAG_UPDATE = ADDON .. "DragUpdate"
local DRAG_START = 6 -- pixels the mouse must move before it counts as a drag
local drag           -- { marker, startY, active, nextScroll }
local dropLine

local function StopDrag()
    drag = nil
    EVENT_MANAGER:UnregisterForUpdate(DRAG_UPDATE)
    if dropLine then dropLine:SetHidden(true) end
end

local function IndexOf(m)
    for i, v in ipairs(sv.markers) do
        if v == m then return i end
    end
end

-- where the dragged marker would land: target index, row number, going down?
local function DropTarget()
    local mx, my = GetUIMousePosition()
    if mx < listBox:GetLeft() or mx > listBox:GetRight() then return end
    local r = math.floor((my - listBox:GetTop()) / ROW_H) + 1
    if r < 1 or r > ROWS then return end
    local e = entries[offset + r]
    if not e then return end
    local from, to = IndexOf(drag.marker), nil
    if e.marker then
        if e.marker == drag.marker or e.marker.zone ~= drag.marker.zone then return end
        to = IndexOf(e.marker)
    elseif e.header == drag.marker.zone then -- on its own header: move to the top
        for i, v in ipairs(sv.markers) do
            if v.zone == e.header then to = i break end
        end
        if to == from then return end
    end
    if not (from and to) then return end
    return to, r, e.marker ~= nil and to > from, from
end

local function UpdateDrag()
    if not drag then return end
    if win:IsHidden() then -- a menu opened: the mouse release may never arrive
        StopDrag()
        SetStatus("")
        return
    end
    local _, my = GetUIMousePosition()
    if not drag.active then
        if math.abs(my - drag.startY) < DRAG_START then return end
        drag.active = true
        ClearTooltip(InformationTooltip)
        SetStatus("Moving: " .. drag.marker.name)
        Render()
    end
    -- scroll the list when dragging above or below it
    local now = GetFrameTimeMilliseconds()
    if now >= drag.nextScroll then
        local step = 0
        if my < listBox:GetTop() then step = -1
        elseif my > listBox:GetBottom() then step = 1 end
        if step ~= 0 then
            offset = offset + step
            Render()
            drag.nextScroll = now + 120
        end
    end
    -- gold line shows where it will be dropped
    local to, r, down = DropTarget()
    dropLine:SetHidden(to == nil)
    if to then
        local y = (r - 1) * ROW_H
        local e = entries[offset + r]
        if down or e.header then y = y + ROW_H - 3 end
        dropLine:ClearAnchors()
        dropLine:SetAnchor(TOPLEFT, listBox, TOPLEFT, 0, y)
    end
end

local function StartDrag(m)
    local _, my = GetUIMousePosition()
    drag = { marker = m, startY = my, active = false, nextScroll = 0 }
    EVENT_MANAGER:RegisterForUpdate(DRAG_UPDATE, 20, UpdateDrag)
end

-- returns true if this mouse release ended a drag (so it is not a click)
local function FinishDrag()
    if not drag then return false end
    local wasActive, m = drag.active, drag.marker
    if wasActive then
        local to, _, _, from = DropTarget()
        if to then
            table.remove(sv.markers, from)
            table.insert(sv.markers, to, m)
            InvalidateZoneCache() -- keeps the drawing order in step
            SetStatus("Moved: " .. m.name)
        else
            SetStatus("")
        end
    end
    StopDrag()
    if wasActive then
        BuildEntries()
        Render()
    end
    return wasActive
end

local function ShowExport(zone)
    local text, count = Export(zone)
    listBox:SetHidden(true)
    shareBox:SetHidden(false)
    if #text > IO_MAX then
        ioEdit:SetText("") -- a cut string would import incompletely
        if zone then
            SetStatus("Not exported: " .. count .. " markers here are too many for one box.")
        else
            SetStatus("Too long for one box. Export one instance at a time.")
        end
    else
        ioEdit:SetText(text)
        ioEdit:TakeFocus()
        ioEdit:SelectAll()
        SetStatus("Exported " .. count .. " markers. Press Ctrl+C to copy.")
    end
end

Render = function()
    local here, px, py, pz = GetUnitWorldPosition("player")
    local maxOffset = math.max(0, #entries - ROWS)
    offset = math.min(math.max(offset, 0), maxOffset)
    settingScroll = true -- SetMinMax can clamp the old value and fire OnValueChanged
    slider:SetMinMax(0, maxOffset)
    slider:SetValue(offset)
    settingScroll = false
    slider:SetHidden(maxOffset == 0)
    emptyLabel:SetHidden(#entries > 0)

    for r = 1, ROWS do
        local row, e = rows[r], entries[offset + r]
        row.entry = e
        row.root:SetHidden(e == nil)
        if e and e.header then
            local closed = sv.collapsed[e.header]
            row.base = { 0.30, 0.27, 0.20, 1 }
            row.icon:SetHidden(true)
            row.PlaceName(8, 0)
            row.name:SetText((closed and "+  " or "-  ") .. InstanceName(e.header))
            row.name:SetColor(1, 0.9, 0.65, 1)
            row.info:SetText(e.count .. (e.count == 1 and " marker" or " markers"))
            row.toggle.label:SetText("Export")
            row.del:SetHidden(true)
        elseif e then
            local m = e.marker
            row.base = (m == editing or (drag and drag.active and m == drag.marker)) and HOVER
                or (r % 2 == 0) and { 0.24, 0.24, 0.28, 1 } or { 0.19, 0.19, 0.23, 1 }
            row.icon:SetHidden(m.icon == NO_ICON)
            row.icon:SetTexture(IconTex(m.icon))
            local r, g, b = HexToRGB(m.color)
            row.icon:SetColor(r, g, b, 1)
            row.PlaceName(34, 0)
            row.name:SetText(m.name)
            row.name:SetColor(1, 1, 1, m.hidden and 0.4 or 1)
            if m.zone == here then
                local dx, dy, dz = m.x - px, m.y - py, m.z - pz
                row.info:SetText(string.format("%dm", math.sqrt(dx * dx + dy * dy + dz * dz) / 100))
            else
                row.info:SetText("")
            end
            row.toggle.label:SetText(m.hidden and "Off" or "On")
            row.del:SetHidden(false)
            row.del.label:SetText(m == confirmDel and "?" or "X")
            row.del.label:SetColor(1, m == confirmDel and 0.3 or 1, m == confirmDel and 0.3 or 1, 1)
        end
        if e then
            -- the periodic redraw must not wipe the mouse-over highlight
            local hovered = row.hover and not (drag and drag.active)
            row.root.fill:SetColor(unpack(hovered and TAN or row.base))
        else
            row.hover = false
        end
    end
end

local function Scroll(delta)
    offset = offset - delta
    Render()
end

Refresh = function()
    if not win then return end
    if editing then
        local found = false
        for _, m in ipairs(sv.markers) do
            if m == editing then found = true break end
        end
        if not found then
            StopEdit()
            SetStatus("") -- drop the old "Editing: ..." text
        end
    end
    UpdateEditButtons()
    BuildEntries()
    Render()
    countLabel:SetText("Saved markers  |c999999(" .. #sv.markers .. " total)|r")
    ZO_CheckButton_SetCheckState(showCheck, sv.show)
    ZO_CheckButton_SetCheckState(autoCloseCheck, sv.autoClose)
    UpdateIconSelection()
    UpdateColorSelection()
end

local function BuildRow(r)
    local root = MakeHit(listBox, 0, (r - 1) * ROW_H, WIN_W - 46, ROW_H - 2, 3, { 0.19, 0.19, 0.23, 1 })
    local row = { root = root }

    row.icon = WM:CreateControl(NextName("RowIcon"), root, CT_TEXTURE)
    row.icon:SetDimensions(26, 26)
    row.icon:SetAnchor(LEFT, root, LEFT, 2, 0)

    row.name = WM:CreateControl(NextName("RowName"), root, CT_LABEL)
    row.name:SetFont("ZoFontGame")
    row.name:SetDimensions(220, 24)
    row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.name:SetAnchor(LEFT, root, LEFT, 34, 0)
    local function PlaceName(x, y)
        row.name:ClearAnchors()
        row.name:SetAnchor(LEFT, root, LEFT, x, y)
    end
    row.PlaceName = PlaceName

    row.icon:SetDrawLevel(4)
    row.name:SetDrawLevel(4)

    row.info = MakeLabel(root, "", 262, 0, 68, ROW_H - 2, "ZoFontGameSmall")
    row.info:SetColor(0.65, 0.9, 1, 1)
    row.info:SetDrawLevel(4)

    row.toggle = MakeButton(root, "", 336, 0, 58, ROW_H - 2, function()
        local e = row.entry
        if not e then return end
        if e.header then
            ShowExport(e.header)
        else
            e.marker.hidden = not e.marker.hidden or nil
            Render()
        end
    end)
    row.del = MakeButton(root, "X", 398, 0, 26, ROW_H - 2, function()
        local e = row.entry
        if not (e and e.marker) then return end
        if confirmDel ~= e.marker then
            StopConfirm() -- restart the 4 seconds
            confirmDel = e.marker
            EVENT_MANAGER:RegisterForUpdate(CONFIRM_UPDATE, 4000, function()
                StopConfirm()
                Render()
            end)
            Render()
            return
        end
        StopConfirm()
        for i, m in ipairs(sv.markers) do
            if m == e.marker then table.remove(sv.markers, i) break end
        end
        InvalidateZoneCache()
        Refresh()
    end)

    root:SetHandler("OnMouseEnter", function()
        row.hover = true
        root.fill:SetColor(unpack(TAN))
    end)
    root:SetHandler("OnMouseExit", function()
        row.hover = false
        root.fill:SetColor(unpack(row.base))
    end)
    root:SetHandler("OnEffectivelyHidden", function() row.hover = false end) -- AddTip keeps this
    root:SetHandler("OnMouseDown", function(_, button)
        local e = row.entry
        if button == MOUSE_BUTTON_INDEX_LEFT and e and e.marker then StartDrag(e.marker) end
    end)
    root:SetHandler("OnMouseUp", function(_, button, upInside)
        if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        if FinishDrag() or not upInside then return end
        local e = row.entry
        if not e then return end
        if e.marker then
            StartEdit(e.marker)
            Refresh()
        else
            sv.collapsed[e.header] = not sv.collapsed[e.header] or nil
            Refresh()
        end
    end)
    AddTip(root, function()
        local e = row.entry
        if not e then return end
        if e.marker then return "Click to edit, drag to reorder" end
        return "Click to open or close"
    end)
    for _, c in ipairs({ root, row.toggle, row.del }) do
        c:SetHandler("OnMouseWheel", function(_, delta) Scroll(delta) end)
    end
    rows[r] = row
end

---------------------------------------------------------------------
-- Panel and HUD icon
---------------------------------------------------------------------
local PANEL_UPDATE = ADDON .. "PanelUpdate"

local MOVE_UPDATE = ADDON .. "MoveUpdate"
local MOVE_LIMIT = 50 -- world units (cm) before the panel closes
local openX, openZ, openedCursor
local SetPanelOpen -- forward declaration

local function CheckMovement()
    local _, x, _, z = GetUnitWorldPosition("player")
    if not sv.autoClose then
        openX, openZ = x, z -- so ticking the box later does not close the panel at once
        return
    end
    local dx, dz = x - openX, z - openZ
    if dx * dx + dz * dz > MOVE_LIMIT * MOVE_LIMIT then
        local restoreCursor = openedCursor
        SetPanelOpen(false)
        if restoreCursor then SCENE_MANAGER:SetInUIMode(false) end
    end
end

SetPanelOpen = function(open)
    if open == panelOpen then return end
    panelOpen = open
    if open then
        local _, x, _, z = GetUnitWorldPosition("player")
        openX, openZ = x, z
        openedCursor = false
        EVENT_MANAGER:RegisterForUpdate(MOVE_UPDATE, 100, CheckMovement)
        HUD_SCENE:AddFragment(panelFragment)
        HUD_UI_SCENE:AddFragment(panelFragment)
        if SCENE_MANAGER:GetCurrentScene() == HUD_SCENE then
            SCENE_MANAGER:Show("hudui")
            openedCursor = true
        end
        Refresh()
        -- keep distances current while the panel is open
        EVENT_MANAGER:RegisterForUpdate(PANEL_UPDATE, 500, function()
            if not win:IsHidden() then Render() end
        end)
    else
        EVENT_MANAGER:UnregisterForUpdate(PANEL_UPDATE)
        EVENT_MANAGER:UnregisterForUpdate(MOVE_UPDATE)
        StopDrag()
        StopConfirm()
        nameEdit:LoseFocus()
        ioEdit:LoseFocus()
        HUD_SCENE:RemoveFragment(panelFragment)
        HUD_UI_SCENE:RemoveFragment(panelFragment)
        ClearTooltip(InformationTooltip)
        if editing and draftPos then
            local msg = "Not saved: new position of " .. editing.name .. ". Open the panel and Save changes."
            SetStatus(msg)
            d("[KMarkers] " .. msg)
        end
    end
end

local function DoImport()
    local text = ioEdit:GetText()
    -- a full box means the game may have cut the pasted string
    local full = #text >= IO_MAX - 3
    local added, skipped, updated = Import(text)
    if full then d("[KMarkers] Warning: the text filled the box and may be cut off. Check your markers.") end
    if added then
        if updated > 0 then StopEdit() end -- old drafts must not overwrite imported values
        Refresh()
        local msg = string.format("Imported %d, updated %d, skipped %d.", added, updated, skipped)
        SetStatus(full and (msg .. " Text may be cut!") or msg)
        if added + updated > 0 then
            d("[KMarkers] " .. msg) -- the panel closes, so report it in chat
            shareBox:SetHidden(true) -- next time the panel opens on the list
            listBox:SetHidden(false)
            local restoreCursor = openedCursor
            SetPanelOpen(false)
            if restoreCursor then SCENE_MANAGER:SetInUIMode(false) end
        end
    else
        SetStatus(skipped) -- on failure the second value is the error message
    end
end

local function BuildSliders()
    -- sliders, each with its own Reset button
    local knob = "EsoUI/Art/Miscellaneous/scrollbox_elevator.dds"
    local function MakeSlider(key, title, y, lo, hi, pick, default)
        MakeLabel(win, title, 16, y, 88, 28)
        MakeBox(win, 108, y + 11, 232, 6, TAN[1], TAN[2], TAN[3], 1) -- slider track
        local c = WM:CreateControl(NextName("Slide"), win, CT_SLIDER)
        c:SetDimensions(232, 24)
        c:SetAnchor(TOPLEFT, win, TOPLEFT, 108, y + 2)
        c:SetMouseEnabled(true)
        c:SetOrientation(ORIENTATION_HORIZONTAL)
        c:SetDrawLevel(6)
        c:SetThumbTexture(knob, knob, knob, 12, 24)
        c:SetMinMax(lo, hi)
        c:SetValueStep(1)
        local v = MakeLabel(win, "", 346, y, 40, 28, "ZoFontGameBold")
        v:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        sliders[key] = { ctrl = c, value = v }
        c:SetHandler("OnValueChanged", function(_, value)
            if not settingSize then pick(value) end
        end)
        c:SetHandler("OnMouseWheel", function(self, delta)
            self:SetValue(self:GetValue() + delta * (key == "text" and 1 or 5))
        end)
        MakeButton(win, "Reset", 394, y + 2, 60, 24, function()
            pick(default)
            UpdateIconSelection() -- moves the slider knob
        end)
    end
    MakeSlider("size", "Icon Size", 178, SIZE_MIN, SIZE_MAX, SetSizePick, defaults.markSize * 10)
    MakeSlider("text", "Text Size", 214, TEXT_MIN, TEXT_MAX, SetTextPick, defaults.markText)
    MakeSlider("lift", "Height", 250, LIFT_MIN, LIFT_MAX, SetLiftPick, defaults.markLift * 10)
    MakeSlider("radius", "Visibility", 286, RADIUS_MIN, RADIUS_MAX, SetRadiusPick, defaults.markRadius)
end

-- The panel is built in small parts: Lua 5.1 allows at most 60 outer locals
-- (upvalues) per function.
-- back to the marker list
local function ShowList()
    offset = 0
    listBox:SetHidden(false)
    shareBox:SetHidden(true)
    Refresh()
end

local function BuildHeader(height)
    win = WM:CreateTopLevelWindow(ADDON .. "Window")
    win:SetDimensions(WIN_W, height)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)

    MakeBox(win, 0, 0, WIN_W, height, 0.11, 0.11, 0.14, 0.95)

    -- header
    local logo = WM:CreateControl(NextName("Logo"), win, CT_TEXTURE)
    logo:SetTexture("/esoui/art/mainmenu/menubar_map_up.dds")
    logo:SetDimensions(44, 44)
    logo:SetAnchor(TOPLEFT, win, TOPLEFT, 8, 8)
    MakeLabel(win, "KMARKERS", 56, 12, 180, 36, "ZoFontWinH2")
    MakeButton(win, "Export all", 238, 16, 84, 28, function() ShowExport(nil) end)
    MakeButton(win, "Import", 330, 16, 84, 28, function()
        if shareBox:IsHidden() then
            listBox:SetHidden(true)
            shareBox:SetHidden(false)
            ioEdit:SetText("")
            ioEdit:TakeFocus()
            SetStatus("Paste a string with Ctrl+V, then press Import.")
        else
            DoImport() -- box already open: import what is in it
        end
    end)
    local close = WM:CreateControlFromVirtual(NextName("Close"), win, "ZO_CloseButton")
    close:SetDimensions(28, 28)
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 16)
    close:SetHandler("OnClicked", function() SetPanelOpen(false) end)
    AddTip(close, "Close panel")
    MakeBox(win, 12, 56, WIN_W - 24, 2, GOLD[1], GOLD[2], GOLD[3], 1)

end

local function BuildFields()
    -- name and world text
    MakeLabel(win, "Name", 16, 68, 60, 28)
    nameEdit = MakeEdit(win, false, 80, 68, WIN_W - 96, 28)
    MakeLabel(win, "Text", 16, 102, 60, 28)
    textEdit = MakeEdit(win, false, 80, 102, WIN_W - 96, 28)
    textEdit:SetMaxInputChars(60)
    nameEdit:SetHandler("OnEnter", MarkOrSave)
    textEdit:SetHandler("OnEnter", MarkOrSave)

end

local function BuildIconPicker()
    -- icon picker
    for i, ic in ipairs(ICONS) do
        local b = WM:CreateControl(NextName("Icon"), win, CT_BUTTON)
        b:SetDimensions(32, 32)
        b:SetNormalTexture(ic.tex)
        b:SetMouseOverTexture(ic.tex)
        b:SetAnchor(TOPLEFT, win, TOPLEFT, 16 + (i - 1) * 37, 138)
        b:SetHandler("OnClicked", function()
            if editing then draftIcon = ic.key else sv.icon = ic.key end
            UpdateIconSelection()
        end)
        AddTip(b, "Icon: " .. ic.key)
        iconButtons[ic.key] = b
    end

    local none = MakeHit(win, 16 + #ICONS * 37, 140, 32, 28, 6, TAN)
    local noneText = MakeLabel(none, "Aa", 0, 0, 32, 28, "ZoFontGameBold")
    noneText:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    noneText:SetDrawLevel(7)
    none:SetHandler("OnClicked", function()
        PlaySound(SOUNDS.DEFAULT_CLICK)
        if editing then draftIcon = NO_ICON else sv.icon = NO_ICON end
        UpdateIconSelection()
    end)
    AddTip(none, "No icon: name + text only")
    iconButtons[NO_ICON] = none
end

local function BuildColorPicker()
    -- color picker
    MakeLabel(win, "Color", 16, 322, 60, 28)
    local names = { "White", "Red", "Orange", "Yellow", "Green", "Cyan", "Blue", "Purple" }
    for i, hex in ipairs(COLORS) do
        local r, g, b = HexToRGB(hex)
        local swatch = MakeHit(win, 80 + (i - 1) * 34, 322, 28, 28, 6, { r, g, b, 1 })
        swatch:SetHandler("OnClicked", function()
            PlaySound(SOUNDS.DEFAULT_CLICK)
            SetColorPick(hex)
        end)
        AddTip(swatch, names[i])
        colorButtons[hex] = swatch
    end
    customButton = MakeButton(win, "Custom", 360, 322, 94, 28, function()
        local current = sv.color
        if editing then current = draftColor end
        local r, g, b = HexToRGB(current)
        -- the game's own color picker window
        COLOR_PICKER:Show(function(nr, ng, nb) SetColorPick(RGBToHex(nr, ng, nb)) end, r, g, b) -- no alpha slider
    end)

end

local function BuildActions()
    -- actions
    markButton = MakeButton(win, "", 16, 358, 140, 28, MarkOrSave)
    moveButton = MakeButton(win, "Move here", 164, 358, 120, 28, function()
        if not editing then return end
        local zone, x, y, z = GetUnitWorldPosition("player")
        if zone ~= editing.zone then
            SetStatus("You are in a different zone than this marker.")
            return
        end
        draftPos = { x = x, y = y, z = z }
        SetStatus("New position set. Press Save changes to keep it.")
        Render()
    end)
    copyButton = MakeButton(win, "Copy", 292, 358, 74, 28, CopyHere)
    cancelButton = MakeButton(win, "Cancel", 374, 358, 80, 28, function()
        StopEdit()
        SetStatus("")
        Refresh()
    end)

end

local function BuildListHeader()
    showCheck = WM:CreateControlFromVirtual(NextName("Check"), win, "ZO_CheckButton")
    showCheck:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 396)
    ZO_CheckButton_SetLabelText(showCheck, "Show markers in the world")
    ZO_CheckButton_SetToggleFunction(showCheck, function(_, checked) sv.show = checked end)

    autoCloseCheck = WM:CreateControlFromVirtual(NextName("Check"), win, "ZO_CheckButton")
    autoCloseCheck:SetAnchor(TOPLEFT, win, TOPLEFT, 260, 396)
    ZO_CheckButton_SetLabelText(autoCloseCheck, "Close panel on move")
    ZO_CheckButton_SetToggleFunction(autoCloseCheck, function(_, checked) sv.autoClose = checked end)

    MakeBox(win, 12, 422, WIN_W - 24, 2, GOLD[1], GOLD[2], GOLD[3], 1)
    countLabel = MakeLabel(win, "", 16, 430, WIN_W - 32, 26, "ZoFontGameBold")

end

local function BuildList()
    -- list view
    local listH = ROWS * ROW_H
    listBox = WM:CreateControl(NextName("List"), win, CT_CONTROL)
    listBox:SetDimensions(WIN_W - 32, listH)
    listBox:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 462)
    listBox:SetMouseEnabled(true)
    listBox:SetHandler("OnMouseWheel", function(_, delta) Scroll(delta) end)
    for r = 1, ROWS do BuildRow(r) end
    dropLine = MakeBox(listBox, 0, 0, WIN_W - 46, 3, 1, 0.85, 0.3, 1)
    dropLine:SetDrawLevel(8)
    dropLine:SetHidden(true)
    emptyLabel = MakeLabel(listBox, "No markers yet.", 8, 8, 300, 28)

    slider = WM:CreateControl(NextName("Slider"), listBox, CT_SLIDER)
    slider:SetDimensions(8, listH - 2)
    slider:SetAnchor(TOPRIGHT, listBox, TOPRIGHT, 0, 0)
    slider:SetMouseEnabled(true)
    slider:SetOrientation(ORIENTATION_VERTICAL)
    slider:SetValueStep(1)
    local thumb = "EsoUI/Art/Miscellaneous/scrollbox_elevator.dds"
    slider:SetThumbTexture(thumb, thumb, thumb, 8, 40)
    slider:SetHandler("OnValueChanged", function(_, value)
        if settingScroll then return end
        value = zo_round(value)
        if value ~= offset then offset = value Render() end
    end)

end

local function BuildShareView()
    local listH = ROWS * ROW_H
    -- share view (same area as the list)
    shareBox = WM:CreateControl(NextName("Share"), win, CT_CONTROL)
    shareBox:SetDimensions(WIN_W - 32, listH)
    shareBox:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 462)
    shareBox:SetHidden(true)
    MakeLabel(shareBox, "Export / import string:", 0, 0, 300, 24)
    ioEdit = MakeEdit(shareBox, true, 0, 28, WIN_W - 32, listH - 68)
    MakeButton(shareBox, "Back", 0, listH - 30, 100, 28, ShowList)
    local confirmDelete, deleteClicks = false, 0 -- only the latest timer may reset the button
    MakeButton(shareBox, "Delete all", WIN_W - 142, listH - 30, 110, 28, function(b)
        if not confirmDelete then
            confirmDelete = true
            deleteClicks = deleteClicks + 1
            local thisClick = deleteClicks
            b.label:SetText("Click again")
            zo_callLater(function()
                if thisClick ~= deleteClicks then return end
                confirmDelete = false
                b.label:SetText("Delete all")
            end, 4000)
        else
            confirmDelete = false
            b.label:SetText("Delete all")
            sv.markers = {}
            InvalidateZoneCache()
            Refresh()
            SetStatus("All markers deleted.")
        end
    end)

end

local function BuildWindow()
    local height = 506 + ROWS * ROW_H
    BuildHeader(height)
    BuildFields()
    BuildIconPicker()
    BuildSliders()
    BuildColorPicker()
    BuildActions()
    BuildListHeader()
    BuildList()
    BuildShareView()
    statusLabel = MakeLabel(win, "", 16, height - 36, WIN_W - 32, 28)
    panelFragment = ZO_HUDFadeSceneFragment:New(win, nil, 0)
end

local ICON_SIZE = 40
local ICON_UP   = "/esoui/art/mainmenu/menubar_map_up.dds"
local ICON_OVER = "/esoui/art/mainmenu/menubar_map_over.dds"
local ICON_DOWN = "/esoui/art/mainmenu/menubar_map_down.dds"

local function UpdateIconLockVisual()
    iconControl:SetMovable(not sv.locked)
    if sv.locked then
        iconControl.frame:SetEdgeColor(0.5, 0.5, 0.5, 0.6)
    else
        iconControl.frame:SetEdgeColor(1, 0.85, 0.3, 0.9)
    end
end

local function ShowIconTooltip(ctrl)
    InitializeTooltip(InformationTooltip, ctrl, BOTTOM, 0, -10)
    SetTooltipText(InformationTooltip, string.format(
        "KMarkers\nLeft-click: open/close panel\nRight-click: lock/unlock position (%s)\nDrag to move%s",
        sv.locked and "Locked" or "Unlocked",
        sv.locked and " (unlock first)" or ""))
end

local function CreateIcon()
    local icon = WM:CreateTopLevelWindow(ADDON .. "Icon")
    icon:SetDimensions(ICON_SIZE, ICON_SIZE)
    icon:SetHidden(true)
    icon:SetMouseEnabled(true)
    icon:SetClampedToScreen(true)
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetDrawTier(DT_MEDIUM)
    icon:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.iconX, sv.iconY)

    local frame = WM:CreateControl(ADDON .. "IconFrame", icon, CT_BACKDROP)
    frame:SetAnchorFill(icon)
    frame:SetCenterColor(0, 0, 0, 0.55)
    frame:SetEdgeTexture("", 1, 1, 1)
    icon.frame = frame

    local tex = WM:CreateControl(ADDON .. "IconTexture", icon, CT_TEXTURE)
    tex:SetTexture(ICON_UP)
    tex:SetDimensions(ICON_SIZE - 6, ICON_SIZE - 6)
    tex:SetAnchor(CENTER, icon, CENTER, 0, 0)

    local downX, downY
    icon:SetHandler("OnMouseEnter", function(ctrl)
        tex:SetTexture(ICON_OVER)
        ShowIconTooltip(ctrl)
    end)
    icon:SetHandler("OnMouseExit", function()
        tex:SetTexture(ICON_UP)
        ClearTooltip(InformationTooltip)
    end)
    icon:SetHandler("OnMouseDown", function(ctrl)
        downX, downY = ctrl:GetLeft(), ctrl:GetTop()
        tex:SetTexture(ICON_DOWN)
        ClearTooltip(InformationTooltip)
    end)
    icon:SetHandler("OnMoveStop", function(ctrl)
        sv.iconX, sv.iconY = ctrl:GetLeft(), ctrl:GetTop()
    end)
    icon:SetHandler("OnMouseUp", function(ctrl, button, upInside)
        tex:SetTexture(upInside and ICON_OVER or ICON_UP)
        if not upInside then return end
        if button == MOUSE_BUTTON_INDEX_LEFT then
            local moved = downX and (math.abs(ctrl:GetLeft() - downX) > 2 or math.abs(ctrl:GetTop() - downY) > 2)
            if not moved then SetPanelOpen(not panelOpen) end
        elseif button == MOUSE_BUTTON_INDEX_RIGHT then
            sv.locked = not sv.locked
            UpdateIconLockVisual()
            ShowIconTooltip(ctrl)
        end
    end)

    iconControl = icon
    iconFragment = ZO_HUDFadeSceneFragment:New(icon, nil, 0)
    UpdateIconLockVisual()
end

local function UpdateIconVisibility()
    if sv.iconEnabled and not iconFragmentActive then
        HUD_SCENE:AddFragment(iconFragment)
        HUD_UI_SCENE:AddFragment(iconFragment)
        iconFragmentActive = true
    elseif not sv.iconEnabled and iconFragmentActive then
        HUD_SCENE:RemoveFragment(iconFragment)
        HUD_UI_SCENE:RemoveFragment(iconFragment)
        iconFragmentActive = false
        iconControl:SetHidden(true)
    end
end

---------------------------------------------------------------------
-- Public API / init
---------------------------------------------------------------------
KMarkers = KMarkers or {}

function KMarkers.Toggle()
    SetPanelOpen(not panelOpen)
end

local function OnSlashCommand(args)
    if zo_strlower(zo_strtrim(args or "")) == "icon" then
        sv.iconEnabled = not sv.iconEnabled
        UpdateIconVisibility()
    else
        KMarkers.Toggle()
    end
end

local function OnLoaded(_, addonName)
    if addonName ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("KMarkers_SV", 1, nil, defaults)
    local damaged = SetAsideDamaged()

    world = WM:CreateTopLevelWindow(ADDON .. "World")
    world:SetDimensions(1, 1)
    world:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    cam = WM:CreateControl(ADDON .. "Camera", GuiRoot, CT_CONTROL)
    cam:Create3DRenderSpace()

    -- markers only render during gameplay, not in menus
    local frag = ZO_SimpleSceneFragment:New(world)
    HUD_SCENE:AddFragment(frag)
    HUD_UI_SCENE:AddFragment(frag)

    labelRoot = WM:CreateTopLevelWindow(ADDON .. "Labels")
    labelRoot:SetAnchorFill(GuiRoot)
    local labelFrag = ZO_SimpleSceneFragment:New(labelRoot)
    HUD_SCENE:AddFragment(labelFrag)
    HUD_UI_SCENE:AddFragment(labelFrag)

    -- bring a size saved by the old S/M/L/XL buttons into the slider range
    sv.markSize = math.min(math.max(sv.markSize, SIZE_MIN / 10), SIZE_MAX / 10)

    BuildWindow()
    CreateIcon()
    UpdateIconVisibility()

    SLASH_COMMANDS["/kmarkers"] = OnSlashCommand
    SLASH_COMMANDS["/kmark"] = function(arg) MarkHere(arg) end

    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_ACTIVATED, function()
        offset = 0
        Refresh()
        if damaged > 0 then -- chat is ready now; report only once
            -- d("[KMarkers] " .. damaged .. " damaged marker(s) set aside (not deleted).")
            damaged = 0
        end
    end)
    EVENT_MANAGER:RegisterForUpdate(ADDON, 0, OnUpdate)
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, OnLoaded)