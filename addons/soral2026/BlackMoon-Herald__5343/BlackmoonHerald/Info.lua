-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- The plate on the chat, the pieces of our windows, the progress window (/herald progress) and
-- the warnings about worn gear.
--
-- Plate: frames per second, latency and clock: one more storey on top of the chat frame, in the
-- same rails, corners and stone. Part of the chat window, so it moves and hides with it.
local HUD = BlackmoonHerald
local MEDIA = "BlackmoonHerald/media/"
local HEIGHT, RAIL = 31, 9
local LEFT_OUT, TOP_OUT, RIGHT_OUT = 1, -41, -1 -- the chat frame's edges, as in Chat.lua
local CORNER_W, CORNER_H, OVER = 45, 47.5, 2.5
local GOLD, QUIET = "D8BC80", "9C927F"

-- All of it hangs on one control over the chat window. The chat of gamepad mode is small, fades
-- away and stands at the other side: then the plate is a small window of its own, bottom left.
local ALONE_WIDTH, ALONE_LEFT, ALONE_LOW = 420, 10, 8
local labels, holder, alone, closing
local icons = {}
local function PlacePlate()
    local own = not HUD.KeyboardChat()
    if holder.own == own then return end
    holder.own = own
    if own and not alone then
        alone = WINDOW_MANAGER:CreateTopLevelWindow("BlackmoonHeraldPlate")
        alone:SetMouseEnabled(false)
        alone:SetDimensions(ALONE_WIDTH, HEIGHT)
        alone:SetHidden(true)
        local fragment = ZO_HUDFadeSceneFragment:New(alone)
        for _, name in ipairs({ "hud", "hudui" }) do
            local scene = SCENE_MANAGER:GetScene(name)
            if scene then scene:AddFragment(fragment) end
        end
    end
    holder:SetParent(own and alone or ZO_ChatWindow)
    holder:ClearAnchors()
    if own then
        alone:ClearAnchors()
        alone:SetAnchor(BOTTOMLEFT, GuiRoot, BOTTOMLEFT, ALONE_LEFT + (HUD.layout and HUD.layout.inset or 0), -ALONE_LOW)
        holder:SetAnchor(TOPLEFT, alone, BOTTOMLEFT, 0, -TOP_OUT - RAIL)
        holder:SetAnchor(BOTTOMRIGHT, alone, BOTTOMRIGHT, 0, -TOP_OUT - RAIL + 10)
    else
        holder:SetAnchor(TOPLEFT, ZO_ChatWindow, TOPLEFT, 0, 0)
        holder:SetAnchor(BOTTOMRIGHT, ZO_ChatWindow, BOTTOMRIGHT, 0, 0)
    end
    closing:SetHidden(not own and HUD.sv.chat)
end
local function Piece(name, file, width, height, coords, level)
    local t = WINDOW_MANAGER:CreateControl("BlackmoonHeraldInfo" .. name, holder, CT_TEXTURE)
    t:SetTexture(MEDIA .. file .. ".dds")
    HUD.Tone(t, file)
    t:SetDimensions(width, height)
    t:SetTextureCoords(coords[1], coords[2], coords[3], coords[4])
    t:SetMouseEnabled(false)
    t:SetDrawLayer(DL_BACKGROUND)
    t:SetDrawLevel(level)
    return t
end

local function Create()
    holder = WINDOW_MANAGER:CreateControl("BlackmoonHeraldInfoHolder", ZO_ChatWindow, CT_CONTROL)
    holder:SetMouseEnabled(false)
    local chat, top = holder, TOP_OUT - HEIGHT
    local shade = Piece("Shade", "fr_flat", 10, HEIGHT + 1, { 0, 1, 0, 1 }, 0)
    shade:SetColor(0.03, 0.028, 0.025, 0.72)
    shade:SetAnchor(TOPLEFT, chat, TOPLEFT, LEFT_OUT + 4, top + 4)
    shade:SetAnchor(TOPRIGHT, chat, TOPRIGHT, RIGHT_OUT - 4, top + 4)
    local panel = Piece("Panel", "chat_panel", 10, HEIGHT + 4, { 0, 1, 0, 0.12 }, 1)
    panel:SetAnchor(TOPLEFT, chat, TOPLEFT, LEFT_OUT + 3, top + 3)
    panel:SetAnchor(TOPRIGHT, chat, TOPRIGHT, RIGHT_OUT - 3, top + 3)
    local part, share = 63 / 64, 66 / 128
    local cut = (HEIGHT + OVER + 2) / CORNER_H -- the corner ends where the chat's own begins
    if cut > 1 then cut = 1 end
    Piece("Corner1", "chat_corner", CORNER_W, CORNER_H * cut, { 0, part, 0, share * cut }, 3):SetAnchor(TOPLEFT, chat, TOPLEFT, LEFT_OUT - OVER, top - OVER)
    Piece("Corner2", "chat_corner", CORNER_W, CORNER_H * cut, { part, 0, 0, share * cut }, 3):SetAnchor(TOPRIGHT, chat, TOPRIGHT, RIGHT_OUT + OVER, top - OVER)
    local rail = Piece("Top", "chat_edge_h", 10, RAIL, { 0, 1, 0, 13 / 16 }, 2)
    rail:SetAnchor(TOPLEFT, chat, TOPLEFT, LEFT_OUT + CORNER_W - OVER - 2, top)
    rail:SetAnchor(TOPRIGHT, chat, TOPRIGHT, RIGHT_OUT - CORNER_W + OVER + 2, top)
    closing = Piece("Bottom", "chat_edge_h", 10, RAIL, { 0, 1, 13 / 16, 0 }, 4) -- for when no chat frame is below
    closing:SetAnchor(TOPLEFT, chat, TOPLEFT, LEFT_OUT, TOP_OUT)
    closing:SetAnchor(TOPRIGHT, chat, TOPRIGHT, RIGHT_OUT, TOP_OUT)
    PlacePlate()
    labels = {}
    for i, point in ipairs({ TOPLEFT, TOP, TOPRIGHT }) do
        local l = WINDOW_MANAGER:CreateControl("BlackmoonHeraldInfoText" .. i, chat, CT_LABEL)
        l:SetFont("$(BOLD_FONT)|16|soft-shadow-thin")
        l:SetDimensions(150, 20)
        l:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        l:SetMouseEnabled(false)
        l:SetDrawLayer(DL_TEXT)
        l:SetAnchor(point, chat, point, i == 1 and 48 or i == 3 and -40 or 0, top + RAIL + 1)
        labels[i] = l
        if i < 3 then
            local bar = Piece("Divider" .. i, "chat_edge_v", 4, HEIGHT - RAIL + 1, { 0, 13 / 16, 0, 0.3 }, 1)
            bar:SetAnchor(TOP, chat, TOP, i == 1 and -88 or 88, top + RAIL - 1)
        end
    end
end

-- The small wheel at the left of the plate opens the settings.
local function AddWheel()
    local wheel = WINDOW_MANAGER:CreateControl("BlackmoonHeraldInfoSettings", holder, CT_TEXTURE)
    wheel:SetTexture("EsoUI/Art/SkillsAdvisor/advisor_tabIcon_settings_up.dds")
    wheel:SetDimensions(26, 26)
    wheel:SetAnchor(TOPLEFT, holder, TOPLEFT, 42, TOP_OUT - HEIGHT + RAIL - 2)
    wheel:SetColor(0.75, 0.62, 0.4, 1)
    wheel:SetDrawLayer(DL_OVERLAY)
    wheel:SetMouseEnabled(true)
    wheel:SetHandler("OnMouseEnter", function()
        wheel:SetColor(1, 0.9, 0.65, 1)
        InitializeTooltip(InformationTooltip, wheel, BOTTOM, 0, -6, TOP)
        InformationTooltip:AddLine("Blackmoon Herald settings", "ZoFontGame", 0.95, 0.78, 0.42)
    end)
    wheel:SetHandler("OnMouseExit", function()
        wheel:SetColor(0.75, 0.62, 0.4, 1)
        ClearTooltip(InformationTooltip)
    end)
    wheel:SetHandler("OnMouseUp", function(_, _, inside) if inside then HUD.ToggleSettings(0) end end)
end

local function Update()
    if not ZO_ChatWindow then return end
    if not labels then
        Create()
        AddWheel()
    end
    PlacePlate()
    local latency = GetLatency()
    local colour = latency >= 300 and "E0533B" or latency >= 150 and "E3B341" or GOLD
    labels[1]:SetText(string.format("|c%s%d|r |c%sfps|r", GOLD, zo_round(GetFramerate()), QUIET))
    labels[2]:SetText(string.format("|c%s%d|r |c%sms|r", colour, latency, QUIET))
    local time = HUD.clockOnMap and "" or string.format("|c%s%s|r", GOLD, (GetTimeString():gsub("^(%d+:%d+):%d+", "%1")))
    labels[3]:SetHidden(HUD.sv.icons)
    if HUD.sv.icons then
        if time ~= "" then labels[2]:SetText(string.format("|c%s%d|r |c%sms|r   %s", colour, latency, QUIET, time)) end
        HUD.ShowIcons(holder, TOP_OUT - HEIGHT + RAIL, RIGHT_OUT)
    else
        labels[3]:SetText(time)
    end
end

function HUD.UpdateInfo()
    local ok, message = pcall(Update)
    if not ok then
        HUD.sv.infoError = tostring(message)
        EVENT_MANAGER:UnregisterForUpdate("BlackmoonHeraldInfo")
    end
end

function HUD.InitInfo()
    if not HUD.sv.info then return end
    EVENT_MANAGER:RegisterForUpdate("BlackmoonHeraldInfo", 1000, HUD.UpdateInfo)
    EVENT_MANAGER:RegisterForEvent("BlackmoonHeraldInfo", EVENT_PLAYER_ACTIVATED, function()
        -- The game's own box would show the same numbers again.
        pcall(HUD.SetGameSetting, "fps", SETTING_TYPE_UI, UI_SETTING_SHOW_FRAMERATE, "false")
        pcall(HUD.SetGameSetting, "latency", SETTING_TYPE_UI, UI_SETTING_SHOW_LATENCY, "false")
    end)
end

function HUD.OnInfoCommand()
    HUD.sv.info = not HUD.sv.info
    BlackmoonHerald.Reload()
end

-- Pages ---------------------------------------------------------------------------------------
-- Text and pictures for the addon's own windows, here and in the other files.

local PAGE_WIDTH, COLUMN, MARGIN = 1180, 530, 44
local owner -- the page that is being built

local function PageText(parent, suffix, font, x, y, w, h, align, r, g, b)
    local l = WINDOW_MANAGER:CreateControl(owner:GetName() .. suffix, parent, CT_LABEL)
    l:SetFont(font)
    l:SetDimensions(w, h)
    l:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    l:SetHorizontalAlignment(align)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    l:SetColor(r, g, b, 1)
    l:SetMouseEnabled(false)
    l:SetDrawLayer(DL_TEXT)
    return l
end

local function PageArt(parent, suffix, file, width, height, coords, level)
    local t = WINDOW_MANAGER:CreateControl(owner:GetName() .. suffix, parent, CT_TEXTURE)
    t:SetTexture(MEDIA .. file .. ".dds")
    HUD.Tone(t, file)
    t:SetDimensions(width, height)
    t:SetTextureCoords(coords[1], coords[2], coords[3], coords[4])
    t:SetMouseEnabled(false)
    t:SetDrawLayer(DL_BACKGROUND)
    t:SetDrawLevel(level)
    return t
end

local function FramePage(height)
    local page, w, whole = owner, PAGE_WIDTH, { 0, 1, 0, 1 }
    local ground = PageArt(page, "Ground", "fr_flat", w - 8, height - 8, whole, 0)
    ground:SetColor(0.035, 0.032, 0.028, 0.97)
    ground:SetAnchor(TOPLEFT, page, TOPLEFT, 4, 4)
    PageArt(page, "Stone", "chat_panel", w - 8, height - 8, whole, 1):SetAnchor(TOPLEFT, page, TOPLEFT, 4, 4)
    local cx, cy, rail = 63 / 64, 66 / 128, 13 / 16
    PageArt(page, "Top", "chat_edge_h", w - 80, RAIL, { 0, 1, 0, rail }, 2):SetAnchor(TOP, page, TOP, 0, 0)
    PageArt(page, "Bottom", "chat_edge_h", w - 80, RAIL, { 0, 1, rail, 0 }, 2):SetAnchor(BOTTOM, page, BOTTOM, 0, 0)
    PageArt(page, "Left", "chat_edge_v", RAIL, height - 80, { 0, rail, 0, 1 }, 2):SetAnchor(LEFT, page, LEFT, 0, 0)
    PageArt(page, "Right", "chat_edge_v", RAIL, height - 80, { rail, 0, 0, 1 }, 2):SetAnchor(RIGHT, page, RIGHT, 0, 0)
    for i, c in ipairs({ { TOPLEFT, -OVER, -OVER, 0, cx, 0, cy }, { TOPRIGHT, OVER, -OVER, cx, 0, 0, cy }, { BOTTOMLEFT, -OVER, OVER, 0, cx, cy, 0 }, { BOTTOMRIGHT, OVER, OVER, cx, 0, cy, 0 } }) do
        PageArt(page, "Corner" .. i, "chat_corner", CORNER_W, CORNER_H, { c[4], c[5], c[6], c[7] }, 4):SetAnchor(c[1], page, c[1], c[2], c[3])
    end
    PageArt(page, "Crest", "chat_top", 184, 23, { 0, 192 / 256, 0, 24 / 32 }, 5):SetAnchor(BOTTOM, page, TOP, 0, RAIL)
    PageArt(page, "Foot", "chat_top", 184, 23, { 0, 192 / 256, 24 / 32, 0 }, 5):SetAnchor(TOP, page, BOTTOM, 0, -RAIL)
    PageArt(page, "Rule", "chat_rule", w - 16, 6.5, { 0, 1, 0, 9 / 16 }, 2):SetAnchor(TOP, page, TOP, 0, 84)
    PageArt(page, "RuleMiddle", "chat_mid", 66, 16, { 0, 69 / 128, 0, 17 / 32 }, 3):SetAnchor(TOP, page, TOP, 0, 84)
end

-- For the other windows in Settings.lua.
HUD.Page = { WIDTH = PAGE_WIDTH, Text = PageText, Art = PageArt, Frame = function(window, height)
    owner = window
    FramePage(height)
end, Own = function(window) owner = window end }

-- Progress window -------------------------------------------------------------------------
-- One zone at a time, beginning with the one you are in: delves on the left, public dungeons
-- with their bosses on the right, and what is left of skyshards and Mages Guild books.

local BOOK_HEIGHT, TOP_LINE, COUNTS = 830, 104, 34
local book, zones, zoneAt
local GREEN, OPEN_COLOUR, FAINT = { 0.55, 0.85, 0.5 }, { 0.93, 0.89, 0.8 }, { 0.62, 0.59, 0.53 }

local function HexOf(c) return string.format("%02X%02X%02X", zo_round(c[1] * 255), zo_round(c[2] * 255), zo_round(c[3] * 255)) end
local GREEN_HEX, OPEN_HEX = HexOf(GREEN), HexOf(OPEN_COLOUR)

local function DungeonType(zoneIndex, poiIndex)
    local kind = GetPOIZoneCompletionType(zoneIndex, poiIndex)
    if kind == ZONE_COMPLETION_TYPE_DELVES or kind == ZONE_COMPLETION_TYPE_GROUP_DELVES then return "delve" end
    if kind == ZONE_COMPLETION_TYPE_PUBLIC_DUNGEONS then return "public" end
end

local function LoadZones()
    zones = {}
    for index = 1, GetNumZones() do
        for poi = 1, GetNumPOIs(index) do
            if DungeonType(index, poi) then
                local name = zo_strformat("<<C:1>>", GetZoneNameByIndex(index))
                if name ~= "" then zones[#zones + 1] = { index = index, id = GetZoneId(index), name = name } end
                break
            end
        end
    end
    table.sort(zones, function(a, b) return a.name < b.name end)
end

-- Inside a delve or a city the zone around it counts.
local function CurrentZone()
    local index = GetUnitZoneIndex("player")
    for _ = 1, 4 do
        if not index then break end
        for i, zone in ipairs(zones) do if zone.index == index then return i end end
        local id = GetZoneId(index)
        local parent = GetParentZoneId(id)
        if not parent or parent == 0 or parent == id then break end
        index = GetZoneIndex(parent)
    end
    -- Not on the list, such as the tutorial: nil.
end

-- Controls are kept and used again for the next zone.
local function Put(text, font, x, y, w, h, colour, align)
    book.used = book.used + 1
    local l = book.pool[book.used]
    if not l then
        owner = book
        l = PageText(book, "Text" .. book.used, font, x, y, w, h, align or TEXT_ALIGN_LEFT, 1, 1, 1)
        book.pool[book.used] = l
    end
    l:SetFont(font)
    l:SetDimensions(w, h)
    l:ClearAnchors()
    l:SetAnchor(TOPLEFT, book, TOPLEFT, x, y)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetVerticalAlignment(h > 26 and TEXT_ALIGN_TOP or TEXT_ALIGN_CENTER)
    l:SetColor(colour[1], colour[2], colour[3], 1)
    l:SetText(text)
    l:SetHidden(false)
    return l
end

local HEAD, ROW, SMALL = "$(ANTIQUE_FONT)|22|soft-shadow-thick", "$(BOLD_FONT)|18|soft-shadow-thin", "$(MEDIUM_FONT)|15|soft-shadow-thin"

local function Dungeons(zone)
    local delves, public = {}, {}
    for poi = 1, GetNumPOIs(zone.index) do
        local kind = DungeonType(zone.index, poi)
        if kind then
            local name = zo_strformat("<<C:1>>", (GetPOIInfo(zone.index, poi)))
            local _, _, pin, _, _, _, visited = GetPOIMapInfo(zone.index, poi)
            local shard = GetPOISkyshardId(zone.index, poi)
            local item = { name = name, done = pin == MAP_PIN_TYPE_POI_COMPLETE, visited = visited or pin == MAP_PIN_TYPE_POI_COMPLETE }
            if shard and shard ~= 0 then item.shard = GetSkyshardDiscoveryStatus(shard) == SKYSHARD_DISCOVERY_STATUS_ACQUIRED and "yes" or "no" end
            local bosses, shared = HUD.DungeonBosses(name)
            item.bosses, item.shared = bosses, shared
            if name ~= "" then
                local list = kind == "delve" and delves or public
                list[#list + 1] = item
            end
        end
    end
    local function ByName(a, b) return a.name < b.name end
    table.sort(delves, ByName)
    table.sort(public, ByName)
    return delves, public
end

local function AddDungeon(item, x, y, isPublic)
    Put(item.name, ROW, x, y, 370, 22, item.done and GREEN or OPEN_COLOUR)
    Put(item.done and "Cleared" or item.visited and "Not cleared" or "Not visited", ROW, x + 370, y, COLUMN - 380, 22, item.done and GREEN or FAINT, TEXT_ALIGN_RIGHT)
    local parts = {}
    if item.shard then parts[1] = item.shard == "yes" and "|c" .. GREEN_HEX .. "Skyshard collected|r" or "Skyshard missing" end
    local names, killed = {}, 0
    for _, boss in ipairs(item.bosses) do
        if boss.done then killed = killed + 1 end
        names[#names + 1] = string.format("|c%s%s|r", boss.done and GREEN_HEX or OPEN_HEX, boss.name)
    end
    if #names > 0 and isPublic then
        parts[#parts + 1] = string.format("Bosses %d of %d", killed, #names)
    elseif #names > 0 then
        parts[#parts + 1] = "Boss: " .. table.concat(names, ", ")
    elseif isPublic then
        parts[#parts + 1] = "No boss list for this one"
    end
    Put(table.concat(parts, "     "), SMALL, x + 12, y + 21, COLUMN - 22, 20, FAINT)
    if isPublic and #names > 0 then
        Put(table.concat(names, ", "), SMALL, x + 12, y + 42, COLUMN - 22, 58, FAINT)
        return y + 106
    end
    return y + 47
end

local function CountShards(zone)
    local got, all, missing = 0, GetNumSkyshardsInZone(zone.id) or 0, {}
    for i = 1, all do
        local id = GetZoneSkyshardId(zone.id, i)
        if GetSkyshardDiscoveryStatus(id) == SKYSHARD_DISCOVERY_STATUS_ACQUIRED then got = got + 1 else missing[#missing + 1] = zo_strformat("<<1>>", GetSkyshardHint(id)) end
    end
    return got, all, missing
end

local function CountBooks(zone)
    local story = GetZoneStoryZoneIdForZoneId(zone.id)
    if not story or story == 0 then story = zone.id end
    local all = GetNumZoneActivitiesForZoneCompletionTypeAndIndex(story, ZONE_COMPLETION_TYPE_MAGES_GUILD_BOOKS) or 0
    return all > 0 and GetNumCompletedZoneActivitiesForZoneCompletionTypeAndIndex(story, ZONE_COMPLETION_TYPE_MAGES_GUILD_BOOKS) or 0, all
end

local function CountText(name, got, all)
    if all == 0 then return name .. ": none here" end
    local left = all - got
    return string.format("%s: |c%s%d of %d|r%s", name, left == 0 and GREEN_HEX or "EFCB84", got, all, left == 0 and ", all found" or string.format(", %d left", left))
end

local function FillBook()
    local zone = zones[zoneAt]
    book.used = 0
    book.zone:SetText(zone.name)
    local delves, public = Dungeons(zone)
    local got, all, missing = CountShards(zone)
    local books, allBooks = CountBooks(zone)
    local cleared = 0
    for _, list in ipairs({ delves, public }) do for _, item in ipairs(list) do if item.done then cleared = cleared + 1 end end end
    local third = (PAGE_WIDTH - MARGIN * 2) / 3
    Put(CountText("Dungeons cleared", cleared, #delves + #public), ROW, MARGIN, TOP_LINE, third, 24, OPEN_COLOUR)
    Put(CountText("Skyshards", got, all), ROW, MARGIN + third, TOP_LINE, third, 24, OPEN_COLOUR, TEXT_ALIGN_CENTER)
    Put(CountText("Mages Guild lorebooks", books, allBooks), ROW, MARGIN + third * 2, TOP_LINE, third, 24, OPEN_COLOUR, TEXT_ALIGN_RIGHT)
    local line = 0
    if HUD.CountSkillQuests then
        line = 26
        local points, quests = HUD.CountSkillQuests(zone.id)
        local mainGot, mainAll = HUD.CountSkillQuests(0, true)
        Put(CountText("Skill point quests", points, quests):gsub(", all found", ", all done") .. string.format("     Main quest: %d of %d     (point here for the list)", mainGot, mainAll), ROW, MARGIN, TOP_LINE + line, PAGE_WIDTH - MARGIN * 2, 24, OPEN_COLOUR, TEXT_ALIGN_CENTER)
    end

    local first, bottom, right = TOP_LINE + line + COUNTS + 8, BOOK_HEIGHT - 116, PAGE_WIDTH - MARGIN - COLUMN
    local x, y, shared = MARGIN, first, false
    if #delves > 0 then
        Put("Delves", HEAD, x, y, COLUMN, 28, { 0.96, 0.84, 0.56 })
        y = y + 34
    end
    for _, item in ipairs(delves) do
        if y + 45 > bottom and x == MARGIN then x, y = right, first + 34 end
        y = AddDungeon(item, x, y, false)
        shared = shared or item.shared
    end
    if x == MARGIN then x, y = right, first else y = y + 8 end
    if #public > 0 then
        Put("Public dungeons", HEAD, x, y, COLUMN, 28, { 0.96, 0.84, 0.56 })
        y = y + 34
    end
    for _, item in ipairs(public) do
        y = AddDungeon(item, x, y, true)
        shared = shared or item.shared
    end
    if #missing > 0 and y + 80 < bottom then
        y = y + 8
        Put("Skyshards still to find", HEAD, x, y, COLUMN, 28, { 0.96, 0.84, 0.56 })
        y = y + 32
        for i, hint in ipairs(missing) do
            if y + 42 > bottom and i < #missing then
                Put(string.format("and %d more", #missing - i + 1), SMALL, x + 12, y, COLUMN - 22, 20, FAINT)
                break
            end
            Put(hint, SMALL, x + 12, y, COLUMN - 22, 20, FAINT)
            y = y + 21
        end
    end
    book.note:SetText(shared and "Green is done. Cleared and skyshards count for this character, boss kills for all your characters together." or "Green is done. Cleared and skyshards count for this character.")
    for i = book.used + 1, #book.pool do book.pool[i]:SetHidden(true) end
end

-- Where you are has no dungeons of its own: say so, and show no other zone.
local function ShowNowhere()
    zoneAt = nil
    book.used = 0
    book.zone:SetText(zo_strformat("<<C:1>>", GetUnitZone("player")))
    Put("Nothing to track here", HEAD, MARGIN, 330, PAGE_WIDTH - MARGIN * 2, 30, { 0.96, 0.84, 0.56 }, TEXT_ALIGN_CENTER)
    Put("This place has no delves or public dungeons of its own. Use the buttons to look at another zone.", ROW, MARGIN, 368, PAGE_WIDTH - MARGIN * 2, 24, OPEN_COLOUR, TEXT_ALIGN_CENTER)
    book.note:SetText("")
    for i = book.used + 1, #book.pool do book.pool[i]:SetHidden(true) end
end

local function ShowZone(number)
    if not number then
        local ok, message = pcall(ShowNowhere)
        if not ok then HUD.sv.progressError = tostring(message) end
        return
    end
    zoneAt = (number - 1) % #zones + 1
    local ok, message = pcall(FillBook)
    if not ok then HUD.sv.progressError = tostring(message) end
end

local function BookButton(name, text, width, point, x, y, run)
    local b = WINDOW_MANAGER:CreateControl("BlackmoonHeraldProgress" .. name, book, CT_CONTROL)
    b:SetDimensions(width, 32)
    b:SetAnchor(point, book, point, x, y)
    b:SetMouseEnabled(true)
    PageArt(b, name .. "Art", "chat_tab_on", width, 32, { 0, 104 / 128, 0, 52 / 64 }, 3):SetAnchor(CENTER, b, CENTER, 0, 0)
    local label = PageText(b, name .. "Text", "$(BOLD_FONT)|17|soft-shadow-thin", 0, 4, width, 24, TEXT_ALIGN_CENTER, 0.96, 0.88, 0.7)
    label:SetText(text)
    b:SetHandler("OnMouseEnter", function() label:SetColor(1, 1, 1, 1) end)
    b:SetHandler("OnMouseExit", function() label:SetColor(0.96, 0.88, 0.7, 1) end)
    b:SetHandler("OnMouseUp", function(_, _, upInside) if upInside then run(b) end end)
    return b
end

-- The open quests of this zone, when the mouse is on their count.
local function TellQuests(line)
    local zone = zoneAt and zones[zoneAt]
    if not zone then return end
    InitializeTooltip(InformationTooltip, line, TOP, 0, 6, BOTTOM)
    local function Say(text, r, g, b) InformationTooltip:AddLine(text, "ZoFontGame", r, g, b, TOPLEFT, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_LEFT, true) end
    local function List(head, open)
        if #open == 0 then return end
        Say(head, 0.96, 0.84, 0.56)
        for _, quest in ipairs(open) do
            local after = HUD.SkillQuestAfter(quest)
            local more = HUD.SkillQuestStarted(quest) and "you have it now" or quest.kind == "dungeon" and "in a group dungeon" or after and "comes after " .. after or quest.giver ~= "" and "from " .. quest.giver
            Say(more and string.format("%s  |cB8B2A3%s|r", quest.name, more) or quest.name, 1, 1, 1)
        end
    end
    local _, all, open = HUD.CountSkillQuests(zone.id)
    List("Still open in " .. zone.name, open)
    if #open == 0 then Say(all == 0 and "No quest here gives a skill point." or "All skill point quests here are done.", 0.45, 0.78, 0.45) end
    local _, _, main = HUD.CountSkillQuests(0, true)
    List("Next in the main quest", { main[1] })
end

local function CreateBook()
    LoadZones()
    book = WINDOW_MANAGER:CreateTopLevelWindow("BlackmoonHeraldProgress")
    owner = book
    book.pool, book.used = {}, 0
    book:SetHidden(true)
    book:SetMouseEnabled(true)
    book:SetMovable(true)
    book:SetClampedToScreen(true)
    book:SetDrawTier(DT_HIGH)
    book:SetDimensions(PAGE_WIDTH, BOOK_HEIGHT)
    book:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    book:SetScale(zo_min(1, GuiRoot:GetHeight() * 0.95 / BOOK_HEIGHT))
    FramePage(BOOK_HEIGHT)
    book.zone = PageText(book, "Zone", "$(ANTIQUE_FONT)|32|soft-shadow-thick", 300, 22, PAGE_WIDTH - 600, 44, TEXT_ALIGN_CENTER, 0.96, 0.84, 0.56)
    local line = WINDOW_MANAGER:CreateControl("BlackmoonHeraldProgressQuests", book, CT_CONTROL)
    line:SetDimensions(PAGE_WIDTH - MARGIN * 2, 24)
    line:SetAnchor(TOPLEFT, book, TOPLEFT, MARGIN, TOP_LINE + 26)
    line:SetMouseEnabled(true)
    line:SetHandler("OnMouseEnter", HUD.Guarded("progressError", nil, function() TellQuests(line) end))
    line:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    book.note = PageText(book, "Note", SMALL, MARGIN, BOOK_HEIGHT - 96, PAGE_WIDTH - MARGIN * 2, 22, TEXT_ALIGN_CENTER, FAINT[1], FAINT[2], FAINT[3])
    BookButton("Back", "Previous zone", 180, TOPLEFT, MARGIN, 32, function() ShowZone((zoneAt or 1) - 1) end)
    BookButton("Next", "Next zone", 180, TOPRIGHT, -MARGIN, 32, function() ShowZone((zoneAt or 0) + 1) end)
    BookButton("Here", "Where I am", 170, BOTTOM, -185, -22, function() ShowZone(CurrentZone()) end)
    BookButton("List", "Choose a zone", 170, BOTTOM, 0, -22, function(b)
        local list = {}
        for i, zone in ipairs(zones) do list[i] = { zone.name, function() ShowZone(i) end, i == zoneAt } end
        HUD.ShowMenu(b, list, "Choose a zone")
    end)
    BookButton("Close", "Close", 170, BOTTOM, 185, -22, function() HUD.HideWindow(book) end)
    book.padTurn = function(by) ShowZone((zoneAt or 1) + by) end
    SCENE_MANAGER:RegisterTopLevel(book, false)
end

function HUD.OnProgressCommand()
    HUD.sv.progressError = nil
    local ok, message = pcall(function()
        if not book then CreateBook() end
        if #zones == 0 then return end
        if not book:IsHidden() then HUD.HideWindow(book) return end
        ShowZone(CurrentZone())
        zo_callLater(function() HUD.ShowWindow(book) end, 300) -- as for the help page
    end)
    if not ok then
        HUD.sv.progressError = tostring(message)
        BlackmoonHerald.Print("Blackmoon Herald: the progress window could not open. The reason is saved for the next look at the addon.")
    end
end

-- Gear warnings ---------------------------------------------------------------------------
-- Each situation is told once, also over reloads and other zones, and again only after it was
-- put right. Never in a fight, where nothing can be done about it.

local GEAR_CHECK = "BlackmoonHeraldGear"
local WORN = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_OFF }
local WEAPONS = { [EQUIP_SLOT_MAIN_HAND] = "Main hand", [EQUIP_SLOT_OFF_HAND] = "Off hand", [EQUIP_SLOT_BACKUP_MAIN] = "Second bar, main hand", [EQUIP_SLOT_BACKUP_OFF] = "Second bar, off hand" }
local WEAPON_ORDER = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }
local LOW_CONDITION, LOW_CHARGE, FEW_GEMS, GEMS_FROM = 15, 0.1, 5, 10
local ART = "EsoUI/Art/"

local function Told()
    HUD.sv.told = HUD.sv.told or {}
    local id = GetCurrentCharacterId()
    HUD.sv.told[id] = HUD.sv.told[id] or {}
    return HUD.sv.told[id]
end

-- on: true tells it if it was not told yet, false makes it ready to be told again.
local function Situation(key, on, head, detail, icon)
    local told = Told()
    if on and not told[key] then
        told[key] = true
        HUD.Warn(head, detail, icon)
    elseif on == false and told[key] then
        told[key] = nil
    end
end
HUD.Situation = Situation

local function ItemName(slot) return zo_strformat("<<C:1>>", GetItemName(BAG_WORN, slot)) end

local function CheckGear()
    if not HUD.sv.warnings then return end
    local broken, low, lowest, worst = {}, 0, 101, nil
    for _, slot in ipairs(WORN) do
        if DoesItemHaveDurability(BAG_WORN, slot) then
            local condition = GetItemCondition(BAG_WORN, slot)
            if condition <= 0 then broken[#broken + 1] = ItemName(slot) end
            if condition <= LOW_CONDITION then low = low + 1 end
            if condition < lowest then lowest, worst = condition, slot end
        end
    end
    local armour = ART .. "Inventory/inventory_tabIcon_armor_up.dds"
    if #broken > 0 then
        Situation("broken", true, "Your armour is broken", #broken == 1 and broken[1] .. " gives no protection until repaired" or string.format("%d pieces give no protection until repaired", #broken), armour)
        Told().worn = true -- the smaller warning would say less
    else
        Situation("broken", false)
        if low > 0 then
            Situation("worn", true, "Your armour is nearly worn out", low == 1 and string.format("%s is at %d%%", ItemName(worst), lowest) or string.format("%d pieces are low, the worst at %d%%", low, lowest), armour)
        elseif lowest > LOW_CONDITION + 10 then
            Situation("worn", false)
        end
    end
    for _, slot in ipairs(WEAPON_ORDER) do
        local key = "charge" .. slot
        if IsItemChargeable(BAG_WORN, slot) then
            local charge, full = GetChargeInfoForItem(BAG_WORN, slot)
            if full and full > 0 then
                if charge / full <= LOW_CHARGE then
                    Situation(key, true, charge < 1 and "Weapon enchantment is empty" or "Weapon charge is low", string.format("%s: recharge it with a soul gem", WEAPONS[slot]), ART .. "Inventory/inventory_tabIcon_weapons_up.dds")
                elseif charge / full > 0.3 then
                    Situation(key, false)
                end
            end
        end
    end
    if GetUnitLevel("player") >= GEMS_FROM then -- before that you start with hardly any
        local _, icon, gems = GetSoulGemInfo(SOUL_GEM_TYPE_FILLED, GetUnitEffectiveLevel("player"))
        gems = gems or 0
        if gems == 0 then
            Situation("gemsOut", true, "No filled soul gems", "You need them to get up on the spot and to recharge weapons", armour)
            Told().gemsFew = true
        else
            Situation("gemsOut", false)
            if gems < FEW_GEMS then
                Situation("gemsFew", true, "Few soul gems left", string.format("%d filled soul gem%s in your bag", gems, gems == 1 and "" or "s"), icon ~= "" and icon or armour)
            elseif gems >= FEW_GEMS * 2 then
                Situation("gemsFew", false)
            end
        end
    end
end

-- Quiet icons -----------------------------------------------------------------------------
-- Small icons on the plate of the chat. Dark while all is well, gold when there is something to
-- do, orange when it is urgent. The mouse over one shows the details, other characters included.

local DIM, LIT, URGENT = { 0.42, 0.38, 0.32, 0.9 }, { 1, 0.78, 0.36, 1 }, { 1, 0.42, 0.12, 1 }
local SIZE = 21
local CRAFTS = { { CRAFTING_TYPE_BLACKSMITHING, "black" }, { CRAFTING_TYPE_CLOTHIER, "cloth" }, { CRAFTING_TYPE_WOODWORKING, "wood" }, { CRAFTING_TYPE_JEWELRYCRAFTING, "jewel" },
    { CRAFTING_TYPE_ALCHEMY, "alchem" }, { CRAFTING_TYPE_ENCHANTING, "enchant" }, { CRAFTING_TYPE_PROVISIONING, "provision" } }
local RESEARCH = 4 -- the first four crafts have research
local mine -- what is known about this character, saved for the others to see
local FULL_BAG, NEARLY_FULL = 1, 0.85

local function Span(seconds)
    seconds = zo_max(seconds, 0)
    local days, hours, minutes = zo_floor(seconds / 86400), zo_floor(seconds / 3600) % 24, zo_ceil(seconds / 60) % 60
    if days > 0 then return string.format("%d d %d h", days, hours) end
    if seconds >= 3540 then return string.format("%d h %d min", zo_floor(zo_ceil(seconds / 60) / 60), minutes) end
    return string.format("%d min", zo_max(minutes, 1))
end

local function CraftName(craft) return zo_strformat("<<C:1>>", GetCraftingSkillName(craft)) end

-- "Blacksmith Writ" belongs to blacksmithing. Master writs have other names, so they don't count.
local function CraftOf(questName)
    local name = zo_strlower(questName or "")
    for i, craft in ipairs(CRAFTS) do if name:find(craft[2], 1, true) then return i end end
end

local function Mine()
    HUD.sv.characters = HUD.sv.characters or {}
    local id = GetCurrentCharacterId()
    local entry = HUD.sv.characters[id] or { writs = {}, certified = {} }
    HUD.sv.characters[id] = entry
    entry.name = zo_strformat("<<C:1>>", GetUnitName("player"))
    return entry
end

local function ReadRiding(now)
    local bag, bagMost, stamina, staminaMost, speed, speedMost = GetRidingStats()
    local wait = GetTimeUntilCanBeTrained() or 0
    mine.ridingDone = bag >= bagMost and stamina >= staminaMost and speed >= speedMost or nil
    mine.riding = now + zo_floor(wait / 1000)
    mine.ridingFrom10 = nil -- up to 0.0.3: lessons were thought to begin at level 10
end

-- The price and what a lesson gives, both from the game: updates have changed them.
local function LessonText(cost)
    local upgrades = GetNumUpgradesPerStablemasterTraining() or 1
    local gives = upgrades > 1 and string.format(", %d upgrades", upgrades) or ""
    return cost > 0 and string.format("%s gold at any stable%s", ZO_CommaDelimitNumber(cost), gives) or "At any stable" .. gives
end

local function ReadResearch(now)
    local list = {}
    for i = 1, RESEARCH do
        local craft = CRAFTS[i][1]
        local running, known, open = {}, 0, 0
        for line = 1, GetNumSmithingResearchLines(craft) do
            local name, _, traits = GetSmithingResearchLineInfo(craft, line)
            for trait = 1, traits do
                local length, left = GetSmithingResearchLineTraitTimes(craft, line, trait)
                if length and left then
                    running[#running + 1] = { name = zo_strformat("<<C:1>>", name), ends = now + left }
                elseif select(3, GetSmithingResearchLineTraitInfo(craft, line, trait)) then
                    known = known + 1
                else
                    open = open + 1
                end
            end
        end
        table.sort(running, function(a, b) return a.ends < b.ends end)
        -- A craft that was never studied is not counted as a free slot.
        local used = known > 0 or #running > 0
        list[i] = { running = running, slots = GetMaxSimultaneousSmithingResearch(craft), used = used or nil, free = used and zo_min(GetMaxSimultaneousSmithingResearch(craft) - #running, open) or 0 }
    end
    mine.research = list
end

-- Daily writs: taken when they are in the journal, done when they were handed in since the last
-- daily change. Crafts without a certificate are left out.
local dailyNames = {}
local taken = {}
local function ReadWrits(now)
    if not mine.quests then
        mine.quests = true
        local id = GetNextCompletedQuestId(nil)
        while id do
            local name, kind = GetCompletedQuestInfo(id)
            local craft = kind == QUEST_TYPE_CRAFTING and CraftOf(name)
            if craft then mine.certified[craft] = true end
            id = GetNextCompletedQuestId(id)
        end
    end
    taken = {}
    for i = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(i) and GetJournalQuestType(i) == QUEST_TYPE_CRAFTING and GetJournalQuestRepeatType(i) == QUEST_REPEAT_DAILY then
            local name = GetJournalQuestInfo(i)
            local craft = CraftOf(name)
            if craft then taken[craft], dailyNames[name], mine.certified[craft] = true, craft, true end
        end
    end
    for craft, till in pairs(mine.writs) do if till <= now then mine.writs[craft] = nil end end
end

local function OnQuestComplete(_, name, _, _, _, _, kind)
    local craft = dailyNames[name] or kind == QUEST_TYPE_CRAFTING and zo_strlower(name):find("writ", 1, true) and CraftOf(name)
    if not craft or not mine then return end
    local left = GetTimeUntilNextDailyLoginRewardClaimS()
    mine.writs[craft] = GetTimeStamp() + (left and left > 0 and left or 72000)
    mine.certified[craft] = true
end

-- Food and drink are recognised when they are eaten, and by what the effect does for one that was
-- eaten before the addon knew it.
local eatenAt
local food
local function IsFood(id)
    local known = HUD.sv.foodIds[id]
    if known == nil then
        local text = zo_strlower(GetAbilityDescription(id) or "")
        known = text:find("increase", 1, true) and (text:find("max health", 1, true) or text:find("max magicka", 1, true) or text:find("max stamina", 1, true) or text:find("recovery", 1, true)) and true or false
        if not known then return false end
        HUD.sv.foodIds[id] = known
    end
    return known
end

local function ReadFood()
    HUD.sv.foodIds = HUD.sv.foodIds or {}
    food = nil
    local now = GetGameTimeSeconds()
    for i = 1, GetNumBuffs("player") do
        local name, started, ending, _, _, _, _, effectType, _, _, id = GetUnitBuffInfo("player", i)
        if effectType ~= BUFF_EFFECT_TYPE_DEBUFF and ending - started >= 1500 then
            if eatenAt and zo_abs(started - eatenAt) < 4 then HUD.sv.foodIds[id] = true end
            if IsFood(id) then food = { name = zo_strformat("<<C:1>>", name), left = ending - now } end
        end
    end
end

local ICONS = {
    { "Riding", ART .. "Mounts/tabIcon_ridingSkills_up.dds" }, { "Research", ART .. "Crafting/smithing_tabIcon_research_up.dds" },
    { "Writs", ART .. "Journal/journal_tabIcon_quest_up.dds" }, { "Bag", ART .. "MainMenu/menuBar_inventory_up.dds" },
    { "Gear", ART .. "Inventory/inventory_tabIcon_armor_up.dds" }, { "Food", ART .. "Inventory/inventory_tabIcon_consumables_up.dds" }, { "Mail", ART .. "MainMenu/menuBar_mail_up.dds" },
}
local PICTURE = {}
for _, icon in ipairs(ICONS) do PICTURE[icon[1]] = icon[2] end
local states, details = {}, {}
local GREY, WHITE, YES, WARM = { 0.65, 0.62, 0.55 }, { 0.93, 0.89, 0.8 }, { 0.55, 0.85, 0.5 }, { 1, 0.7, 0.3 }

local function Others(list, line)
    local head = false
    local id = GetCurrentCharacterId()
    for other, entry in pairs(HUD.sv.characters) do
        local text, colour = nil, nil
        if other ~= id then text, colour = line(entry) end
        if text then
            if not head then
                head = true
                list[#list + 1] = { " ", GREY }
            end
            list[#list + 1] = { string.format("%s: %s", entry.name or "?", text), colour or GREY }
        end
    end
end

local function RidingText(entry, now)
    if entry.ridingDone then return "all riding skills are finished", GREY end
    if not entry.riding then return end
    if entry.riding <= now then return "a lesson is ready", WARM end
    return "next lesson in " .. Span(entry.riding - now), WHITE
end

local function ResearchFree(entry, now)
    local free, next = 0, nil
    for i, craft in ipairs(entry.research or {}) do
        free = free + (craft.free or 0)
        for _, item in ipairs(craft.running or {}) do
            if item.ends <= now then free = free + 1 elseif not next or item.ends < next then next = item.ends end
        end
    end
    return free, next
end

local function LookAround()
    local now = GetTimeStamp()
    mine = Mine()
    local quiet = not HUD.sv.reminders
    local function Tell(key, on, head, detail, icon)
        if quiet or HUD.sv.watch[zo_strupper(key:sub(1, 1)) .. key:sub(2)] == false then return end
        Situation(key, on, head, detail, icon)
    end

    ReadRiding(now)
    local text, colour = RidingText(mine, now)
    local ready = not mine.ridingDone and mine.riding <= now
    local cost = GetTrainingCost() or 0
    local rich = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) >= cost
    local lesson = LessonText(cost)
    states.Riding = ready and rich and LIT or DIM
    details.Riding = { { "Riding lesson", nil }, { zo_strupper(text:sub(1, 1)) .. text:sub(2), colour } }
    if ready then details.Riding[3] = { rich and lesson or string.format("It costs %s gold", ZO_CommaDelimitNumber(cost)), GREY } end
    Others(details.Riding, function(entry) return RidingText(entry, now) end)
    if ready and rich then Tell("riding", true, "A riding lesson is ready", lesson, PICTURE.Riding) elseif not ready then Tell("riding", false) end

    ReadResearch(now)
    local free, soonest = ResearchFree(mine, now)
    states.Research = free > 0 and LIT or DIM
    local list = { { "Crafting research" } }
    for i, craft in ipairs(mine.research) do
        if craft.used then
            list[#list + 1] = { string.format("%s: %d of %d slots in use", CraftName(CRAFTS[i][1]), #craft.running, craft.slots), craft.free > 0 and WARM or WHITE }
            for _, item in ipairs(craft.running) do list[#list + 1] = { string.format("%s, %s left", item.name, Span(item.ends - now)), GREY } end
        end
    end
    if #list == 1 then list[2] = { "This character has not studied anything yet", GREY } end
    Others(list, function(entry)
        local slots, first = ResearchFree(entry, now)
        if slots > 0 then return string.format("%d free slot%s", slots, slots == 1 and "" or "s"), WARM end
        if first then return "next one done in " .. Span(first - now), WHITE end
    end)
    details.Research = list
    Tell("research", free > 0, "A research slot is free", free == 1 and "Study another trait at a crafting station" or string.format("%d slots are free at the crafting stations", free), PICTURE.Research)

    ReadWrits(now)
    local open, any = 0, false
    list = { { "Daily crafting writs" } }
    for i, craft in ipairs(CRAFTS) do
        if mine.certified[i] then
            any = true
            local done = mine.writs[i]
            if not done then open = open + 1 end
            list[#list + 1] = { string.format("%s: %s", CraftName(craft[1]), done and "done" or taken[i] and "taken, not handed in" or "to do"), done and YES or taken[i] and WARM or WHITE }
        end
    end
    if any then
        local left = GetTimeUntilNextDailyLoginRewardClaimS()
        if left and left > 0 then list[#list + 1] = { "New ones in " .. Span(left), GREY } end
    else
        list[2] = { "No writ certificate yet. The crafting guilds give it.", GREY }
    end
    states.Writs = open > 0 and LIT or DIM
    details.Writs = list

    local used, room = GetNumBagUsedSlots(BAG_BACKPACK), GetBagSize(BAG_BACKPACK)
    local nearly = room > 0 and used / room >= NEARLY_FULL
    states.Bag = nearly and URGENT or DIM
    details.Bag = { { "Bag space" }, { string.format("%d of %d places used, %d free", used, room, room - used), nearly and WARM or WHITE } }
    if nearly then Tell("bag", true, used >= room and "Your bag is full" or "Your bag is nearly full", string.format("%d of %d places used", used, room), PICTURE.Bag) elseif used / zo_max(room, 1) < NEARLY_FULL - 0.05 then Tell("bag", false) end

    local told, gear = Told(), { { "Gear and soul gems" } }
    for _, slot in ipairs(WORN) do
        if DoesItemHaveDurability(BAG_WORN, slot) then
            local condition = GetItemCondition(BAG_WORN, slot)
            if condition <= 50 then gear[#gear + 1] = { string.format("%s: %d%%", ItemName(slot), condition), condition <= LOW_CONDITION and WARM or WHITE } end
            if condition <= LOW_CONDITION then gear.bad = true end
        end
    end
    if #gear == 1 then gear[2] = { "Armour is in good shape", WHITE } end
    for _, slot in ipairs(WEAPON_ORDER) do
        if IsItemChargeable(BAG_WORN, slot) then
            local charge, full = GetChargeInfoForItem(BAG_WORN, slot)
            if full and full > 0 then
                gear[#gear + 1] = { string.format("%s: charge %d%%", WEAPONS[slot], zo_round(charge / full * 100)), charge / full <= LOW_CHARGE and WARM or WHITE }
                if charge / full <= LOW_CHARGE then gear.bad = true end
            end
        end
    end
    local gems = select(3, GetSoulGemInfo(SOUL_GEM_TYPE_FILLED, GetUnitEffectiveLevel("player"))) or 0
    gear[#gear + 1] = { string.format("Filled soul gems: %d", gems), gems < FEW_GEMS and WARM or WHITE }
    if gems < FEW_GEMS and GetUnitLevel("player") >= GEMS_FROM then gear.bad = true end
    states.Gear, details.Gear = gear.bad and URGENT or DIM, gear

    ReadFood()
    local soon = food and food.left <= 125
    states.Food = soon and URGENT or DIM
    details.Food = { { "Food and drink" }, food and { string.format("%s, %s left", food.name, Span(food.left)), soon and WARM or WHITE } or { "Nothing eaten", GREY } }
    -- One reminder for each meal. If it ran out in a fight, that is said right after it.
    if food then
        told.eaten = true
        if soon then Tell("food", true, "Your food runs out soon", string.format("%s ends in about %s", food.name, Span(food.left)), PICTURE.Food) elseif food.left > 150 then Tell("food", false) end
    elseif told.eaten then
        told.eaten = nil
        Tell("food", true, "Your food has run out", "Eat or drink again to get its bonus back", PICTURE.Food)
    end

    local letters = GetNumUnreadMail() or 0
    states.Mail = letters > 0 and LIT or DIM
    details.Mail = { { "Mail" }, { letters > 0 and string.format("%d unread letter%s", letters, letters == 1 and "" or "s") or "No unread mail", letters > 0 and WARM or GREY }, { "Gold from guild store sales comes by mail too", GREY } }
    Tell("mail", letters > 0, "You have mail", letters == 1 and "One unread letter" or string.format("%d unread letters", letters), PICTURE.Mail)
end

local function ShowDetails(icon)
    local list = details[icon.key]
    if not list then return end
    InitializeTooltip(InformationTooltip, icon, BOTTOM, 0, -6, TOP)
    for i, line in ipairs(list) do
        local c = line[2] or { 0.95, 0.78, 0.42 }
        InformationTooltip:AddLine(line[1], i == 1 and "ZoFontWinH4" or "ZoFontGame", c[1], c[2], c[3])
    end
end

-- Only what is watched has an icon. The others close up.
function HUD.ShowIcons(parent, y, right)
    local place = 0
    for i = #ICONS, 1, -1 do
        local item, icon = ICONS[i], icons[i]
        if not icon then
            icon = WINDOW_MANAGER:CreateControl("BlackmoonHeraldIcon" .. item[1], parent, CT_TEXTURE)
            icon.key = item[1]
            icon:SetTexture(item[2])
            icon:SetDimensions(SIZE, SIZE)
            icon:SetDrawLayer(DL_OVERLAY)
            icon:SetMouseEnabled(true)
            icon:SetHandler("OnMouseEnter", ShowDetails)
            icon:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
            icons[i] = icon
        end
        local watched
        if item[1] == "Gear" then watched = HUD.sv.warnings else watched = HUD.sv.watch[item[1]] ~= false end
        icon:SetHidden(not watched)
        if watched then
            if icon.place ~= place then
                icon.place = place
                icon:ClearAnchors()
                icon:SetAnchor(TOPRIGHT, parent, TOPRIGHT, right - 12 - place * (SIZE + 1), y)
            end
            place = place + 1
            local c = states[item[1]] or DIM
            if icon.colour ~= c then
                icon.colour = c
                icon:SetColor(c[1], c[2], c[3], c[4])
            end
        end
    end
end

-- Junk ------------------------------------------------------------------------------------
-- Only what the game itself calls trash: it has no use but its price. Marked with the game's own
-- junk mark, so it lies in the junk tab and is sold with the merchant's "Sell all junk". What you
-- take back out of the junk stays out for good.

local bagChanged = true
local function MarkJunk()
    if not HUD.sv.junk or not bagChanged then return end
    bagChanged = false
    HUD.sv.junkMarked, HUD.sv.junkKeep = HUD.sv.junkMarked or {}, HUD.sv.junkKeep or {}
    local before, now = HUD.sv.junkMarked, {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetItemType(BAG_BACKPACK, slot) == ITEMTYPE_TRASH then
            local id, kind = Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot)), GetItemId(BAG_BACKPACK, slot)
            local junk = IsItemJunk(BAG_BACKPACK, slot)
            if before[id] and not junk then HUD.sv.junkKeep[kind] = true end
            if not junk and not HUD.sv.junkKeep[kind] and not IsItemPlayerLocked(BAG_BACKPACK, slot) and not IsItemStolen(BAG_BACKPACK, slot) and CanItemBeMarkedAsJunk(BAG_BACKPACK, slot) then
                SetItemIsJunk(BAG_BACKPACK, slot, true)
                junk = true
            end
            if junk then now[id] = true end
        end
    end
    HUD.sv.junkMarked = now
end

function HUD.OnJunkCommand()
    HUD.sv.junk = not HUD.sv.junk
    if HUD.sv.junk then
        HUD.sv.junkKeep, bagChanged = {}, true
        BlackmoonHerald.Print("Blackmoon Herald: worthless trash goes to your junk tab. Nothing is sold until you press the merchant's button.")
        return
    end
    local count = 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetItemType(BAG_BACKPACK, slot) == ITEMTYPE_TRASH and IsItemJunk(BAG_BACKPACK, slot) then
            SetItemIsJunk(BAG_BACKPACK, slot, false)
            count = count + 1
        end
    end
    HUD.sv.junkMarked = {}
    BlackmoonHerald.Print(string.format("Blackmoon Herald: trash is no longer marked as junk, and %d item%s went back to the bag.", count, count == 1 and "" or "s"))
end

function HUD.OnIconsCommand()
    HUD.sv.icons = not HUD.sv.icons
    for _, icon in ipairs(icons) do icon:SetHidden(not HUD.sv.icons) end
    if HUD.sv.info then HUD.UpdateInfo() end
end

local CHECKS = { { CheckGear, "gearError" }, { LookAround, "iconError" }, { MarkJunk, "junkError" } }
local function RunCheck()
    if IsUnitInCombat("player") or IsUnitDead("player") then return end
    for _, check in ipairs(CHECKS) do
        if not check.failed then
            local ok, message = pcall(check[1])
            if not ok then
                HUD.sv[check[2]] = tostring(message)
                check.failed = true
            end
        end
    end
end

function HUD.InitWarnings()
    for _, check in ipairs(CHECKS) do HUD.sv[check[2]] = nil end
    EVENT_MANAGER:RegisterForEvent(GEAR_CHECK, EVENT_QUEST_COMPLETE, OnQuestComplete)
    EVENT_MANAGER:RegisterForEvent(GEAR_CHECK, EVENT_INVENTORY_ITEM_USED, function(_, sound)
        if sound == ITEM_SOUND_CATEGORY_FOOD or sound == ITEM_SOUND_CATEGORY_DRINK then eatenAt = GetGameTimeSeconds() end
    end)
    EVENT_MANAGER:RegisterForEvent(GEAR_CHECK, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function() bagChanged = true end)
    EVENT_MANAGER:AddFilterForEvent(GEAR_CHECK, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    -- Some seconds after a loading screen, when the bag and the condition of the gear are known.
    EVENT_MANAGER:RegisterForEvent(GEAR_CHECK, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForUpdate(GEAR_CHECK)
        EVENT_MANAGER:RegisterForUpdate(GEAR_CHECK, 5000, RunCheck)
    end)
end

function HUD.OnWarningsCommand()
    HUD.sv.warnings = not HUD.sv.warnings
    if HUD.sv.warnings then
        HUD.Warn("Warnings are on", "They look like this, once per situation", ART .. "Inventory/inventory_tabIcon_armor_up.dds")
    else
        BlackmoonHerald.Print("Blackmoon Herald: gear warnings are off.")
    end
end
