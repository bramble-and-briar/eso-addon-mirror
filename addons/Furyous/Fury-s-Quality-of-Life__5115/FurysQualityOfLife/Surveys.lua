-- Fury's Quality of Life - Survey maps (2026.12.08.20)
-- Moved here from Fury's Inventory Ledger (2026.12.08.17-.19) on Albert's word: "it needs to be in QoL".
-- Idea from Survey Zone List by bulton-fr (credited on the ESOUI page and in the README only).
-- Our own code, with every feature Survey Zone List has:
--   a small list of the zones you hold survey reports and treasure maps for (kinds, surveys, maps),
--   your own line format, sort, current zone first, surveys-only and maps-only filters,
--   shown with the world map too, lock in place, a key and /qol surveys,
--   at a survey spot: a node counter, what is left for the spot,
--   and an alert (on screen and/or a sound) on the first or the last node of your last survey there.
-- Plus a "where" note per zone. Bag only to begin with; the bank and your other characters are
-- switches of their own. The bank is read from the game; other characters are remembered by
-- Quality of Life itself, each time one of them is played with that switch on.
-- Off means off: nothing is made or registered until the switch is first turned on.
--
-- Zone names come from the item names, and survey nodes are told apart by the English names of
-- the game, like Survey Zone List: the list needs the game in English.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Surveys"
local REFRESH_NAME = QOL.name .. "SurveysRefresh"
local MAX_NODES = 6
local ROW_H = 24
local MIN_WIDTH = 200     -- the window fits its longest line (2026.12.08.18, Albert: "a bit wide")
local DEFAULT_FORMAT = "<<1>>: <<2>> - <<3>> / <<4>>"

-- Survey nodes: what you do to them, and how their names start (English game names).
local NODE_ACTIONS = { ["Cut"] = true, ["Collect"] = true, ["Mine"] = true }
local NODE_STARTS = { "^bulging", "^lush", "^plush", "^furrier's trap$", "^protean", "^rich", "^pristine" }

local S                  -- QOL.SV()
local win, title, columns, spotRow, spotText, hud
local rows = {}
local fragment
local made, listening, reticleHooked = false, false, false
local inMap = false

local bagCounts = {}     -- link -> count of survey reports in the bag right now
local elsewhere = {}     -- the bank and other characters: { link, qty, where, alt }
local spot = { known = false, left = 0, zoneLeft = 0, nodes = 0 }
local lastWasNode, nodeTouched, lastNodeLootMs = nil, false, 0

------------------------------------------------------------------------------
-- Reading survey reports and treasure maps
------------------------------------------------------------------------------

-- "survey" or "map" for a link, nil for anything else.
local function Kind(link)
    local itemType, special = GetItemLinkItemType(link)
    if itemType ~= ITEMTYPE_TROPHY then return nil end
    if special == SPECIALIZED_ITEMTYPE_TROPHY_SURVEY_REPORT then return "survey" end
    if special == SPECIALIZED_ITEMTYPE_TROPHY_TREASURE_MAP then return "map" end
    return nil
end

-- "Alchemist Survey: Craglorn" and "Craglorn Treasure Map IV" both give "Craglorn".
local function ZoneOf(link)
    local name = zo_strformat("<<1>>", GetItemLinkName(link))
    local zone = name:match(":%s*(.+)$") or name:match("^(.-)%s+[Tt]reasure [Mm]ap") or name
    zone = zone:gsub("%s+[IVXivx]+$", "")
    zone = zone:gsub("%s+CE$", "")   -- "Glenumbra CE Treasure Map"
    return zone
end

local function Key(text) return zo_strlower(text or "") end

local function NewZone(name)
    return { name = name, kinds = {}, nKinds = 0, surveys = 0, maps = 0, bag = 0, bagSurveys = 0, bank = 0, alts = {} }
end

local function AddTo(zones, link, qty, where, altName)
    local kind = Kind(link)
    if not kind then return end
    local name = ZoneOf(link)
    local key = Key(name)
    local z = zones[key]
    if not z then z = NewZone(name); zones[key] = z end
    if kind == "survey" then
        z.surveys = z.surveys + qty
        if not z.kinds[link] then z.kinds[link] = true; z.nKinds = z.nKinds + 1 end
    else
        z.maps = z.maps + qty
    end
    if where == "bag" then
        z.bag = z.bag + qty
        if kind == "survey" then z.bagSurveys = z.bagSurveys + qty end
    elseif where == "bank" then z.bank = z.bank + qty
    else z.alts[altName] = (z.alts[altName] or 0) + qty end
end

-- 2026.12.23.07 (full review C5): the backpack slots that held a survey report or a treasure map
-- at the last read, so a change to any other slot needs no new read (see OnBagChanged).
local mapSlots = {}

local function ReadBag()
    bagCounts = {}
    mapSlots = {}
    local list = {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local link = GetItemLink(BAG_BACKPACK, slot)
        if link ~= "" and Kind(link) then
            mapSlots[slot] = true
            local _, qty = GetItemInfo(BAG_BACKPACK, slot)
            list[#list + 1] = { link = link, qty = qty }
            if Kind(link) == "survey" then bagCounts[link] = (bagCounts[link] or 0) + qty end
        end
    end
    return list
end

-- The bank, read from the game, and the other characters Quality of Life has seen. Read at
-- login and when the bank closes, only while one of those switches is on.
local function MyKey()
    return GetDisplayName() .. " " .. zo_strformat("<<1>>", GetUnitName("player"))
end

-- This character's survey reports and treasure maps, kept for the other characters' lists.
local function RememberMe(list)
    if not S.surveysAlts then return end
    S.surveyChars = S.surveyChars or {}
    local items = {}
    for _, it in ipairs(list) do items[#items + 1] = { l = it.link, q = it.qty } end
    S.surveyChars[MyKey()] = { name = zo_strformat("<<1>>", GetUnitName("player")), items = items }
end

local function ReadElsewhere()
    elsewhere = {}
    if S.surveysBank then
        for _, bag in ipairs({ BAG_BANK, BAG_SUBSCRIBER_BANK }) do
            for slot = 0, GetBagSize(bag) - 1 do
                local link = GetItemLink(bag, slot)
                if link ~= "" and Kind(link) then
                    local _, qty = GetItemInfo(bag, slot)
                    elsewhere[#elsewhere + 1] = { link = link, qty = qty, where = "bank" }
                end
            end
        end
    end
    if S.surveysAlts and S.surveyChars then
        local me = MyKey()
        for key, char in pairs(S.surveyChars) do
            if key ~= me then
                for _, it in ipairs(char.items) do
                    elsewhere[#elsewhere + 1] = { link = it.l, qty = it.q, where = "alt", alt = char.name }
                end
            end
        end
    end
end

local function Zones()
    local zones = {}
    local bag = ReadBag()
    RememberMe(bag)
    for _, it in ipairs(bag) do AddTo(zones, it.link, it.qty, "bag") end
    for _, it in ipairs(elsewhere) do AddTo(zones, it.link, it.qty, it.where, it.alt) end
    return zones
end

------------------------------------------------------------------------------
-- The list
------------------------------------------------------------------------------
local function CurrentZoneKeys()
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    return Key(zo_strformat("<<1>>", GetZoneNameById(zoneId))),
           Key(zo_strformat("<<1>>", GetZoneNameById(GetParentZoneId(zoneId))))
end

local function SortValue(z, by)
    if by == "kinds" then return z.nKinds end
    if by == "surveys" then return z.surveys end
    if by == "maps" then return z.maps end
    return nil
end

local function Sorted(zones)
    local list = {}
    for _, z in pairs(zones) do
        if (S.surveysShowSurveys and z.surveys > 0) or (S.surveysShowMaps and z.maps > 0) then
            list[#list + 1] = z
        end
    end
    local here, parent = CurrentZoneKeys()
    local function Compare(a, b, by)
        local va, vb = SortValue(a, by), SortValue(b, by)
        if va == nil then
            local ka, kb = Key(a.name), Key(b.name)
            if ka ~= kb then return ka < kb end
            return nil
        end
        if va ~= vb then return va > vb end
        return nil
    end
    table.sort(list, function(a, b)
        if S.surveysHereFirst then
            local ah = Key(a.name) == here or Key(a.name) == parent
            local bh = Key(b.name) == here or Key(b.name) == parent
            if ah ~= bh then return ah end
        end
        local r = Compare(a, b, S.surveysSortBy)
        if r == nil then r = Compare(a, b, S.surveysThenBy) end
        if r == nil then r = Key(a.name) < Key(b.name) end
        return r
    end)
    return list
end

-- "bag", "bag, bank", "bank, Vexating, Furyous"; only when a place other than the bag is on.
local function WhereText(z)
    if not (S.surveysBank or S.surveysAlts) then return "" end
    local parts = {}
    if z.bag > 0 then parts[#parts + 1] = "bag" end
    if z.bank > 0 then parts[#parts + 1] = "bank" end
    local names = {}
    for name in pairs(z.alts) do names[#names + 1] = name end
    table.sort(names)
    for i, name in ipairs(names) do
        if i > 2 then parts[#parts + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_MORE), #names - 2) break end
        parts[#parts + 1] = name
    end
    return "  |c8A86B0(" .. table.concat(parts, ", ") .. ")|r"
end

local function LineText(z)
    -- the user's own format; a broken one falls back to the default
    local text = zo_strformat(S.surveysFormat ~= "" and S.surveysFormat or DEFAULT_FORMAT, z.name, z.nKinds, z.surveys, z.maps)
    return text .. WhereText(z)
end

local function Row(i)
    if rows[i] then return rows[i] end
    local T = QOL.Theme
    local label = WINDOW_MANAGER:CreateControl(EVENT_NAME .. "Row" .. i, win, CT_LABEL)
    label:SetFont(QOL.Theme.Font(LibFury.FONT_17))
    T.Paint(label, T.TEXT)
    label:SetHeight(ROW_H)    -- no width: the label is as wide as its text
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    rows[i] = label
    return label
end

local function SpotText()
    if not spot.known then return "" end
    local nodes = S.surveysCounter and zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_NODES), spot.nodes, MAX_NODES) or ""
    if spot.zoneLeft == 0 then return nodes .. GetString(SI_FURYSQUALITYOFLIFE_LAST_ONE_HERE_NEXT_ZONE) end
    if spot.left == 0 then return nodes .. GetString(SI_FURYSQUALITYOFLIFE_LAST_FOR_THIS_SPOT_NEXT_SPOT) end
    return nodes .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_MORE_FOR_THIS_SPOT), spot.left)
end

local function Refresh()
    EVENT_MANAGER:UnregisterForUpdate(REFRESH_NAME)
    if not made then return end
    local list = Sorted(Zones())
    local y = 34
    local showSpot = spot.known
    spotRow:SetHidden(not showSpot)
    if showSpot then
        spotText:SetText(SpotText())
        spotRow:ClearAnchors()
        spotRow:SetAnchor(TOPLEFT, win, TOPLEFT, 8, y)
        y = y + ROW_H + 2
    end
    for i, z in ipairs(list) do
        local row = Row(i)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, win, TOPLEFT, 8, y)
        row:SetText(LineText(z))
        row:SetHidden(false)
        y = y + ROW_H
    end
    for i = #list + 1, #rows do rows[i]:SetHidden(true) end
    if #list == 0 then
        local row = Row(1)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, win, TOPLEFT, 8, y)
        row:SetText(GetString(SI_FURYSQUALITYOFLIFE_NO_SURVEY_REPORTS_OR_TREASURE_MAPS))
        row:SetHidden(false)
        y = y + ROW_H
    end
    win:SetHeight(y + 6)
    -- Fit the width to the longest line.
    local width = zo_max(MIN_WIDTH, title:GetTextWidth() + columns:GetTextWidth() + 30)
    for _, row in ipairs(rows) do
        if not row:IsHidden() then width = zo_max(width, row:GetTextWidth() + 16) end
    end
    if showSpot then width = zo_max(width, spotText:GetTextWidth() + 16) end
    win:SetWidth(width)
end

local function RefreshSoon()
    EVENT_MANAGER:UnregisterForUpdate(REFRESH_NAME)
    EVENT_MANAGER:RegisterForUpdate(REFRESH_NAME, 250, Refresh)
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------
local function OnMoved()
    local x, y = win:GetLeft(), win:GetTop()
    S.surveysX, S.surveysY = zo_round(x), zo_round(y)
end

local function Anchor()
    win:ClearAnchors()
    if S.surveysY == -200 and S.surveysX == 0 then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 40, 220)
    else
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, S.surveysX, S.surveysY)
    end
end

local function ApplyMove()
    Anchor()   -- 2026.12.12.09: also after Reset places
    win:SetMovable(S.surveysMove)
    win:SetMouseEnabled(true)
    hud.Set(true, S.surveysMove)
end

local function Make()
    if made then return end
    made = true
    local T = QOL.Theme
    win = WINDOW_MANAGER:CreateTopLevelWindow(EVENT_NAME .. "Window")
    win:SetDimensions(MIN_WIDTH, 80)
    win:SetClampedToScreen(true)
    win:ClearAnchors()
    if S.surveysY == -200 and S.surveysX == 0 then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 40, 220)
    else
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, S.surveysX, S.surveysY)
    end
    win:SetHandler("OnMoveStop", OnMoved)
    hud = T.Hud(EVENT_NAME, win)
    title = WINDOW_MANAGER:CreateControl(EVENT_NAME .. "Title", win, CT_LABEL)
    title:SetFont(QOL.Theme.Font(LibFury.FONT_20_THICK))
    T.Paint(title, T.VIOLET)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 8, 6)
    title:SetText(GetString(SI_FURYSQUALITYOFLIFE_SURVEY_MAPS))
    columns = WINDOW_MANAGER:CreateControl(EVENT_NAME .. "Columns", win, CT_LABEL)
    columns:SetFont(QOL.Theme.Font(LibFury.FONT_14))
    T.Paint(columns, T.SUB)
    columns:SetAnchor(BOTTOMRIGHT, win, TOPRIGHT, -8, 30)
    columns:SetText(GetString(SI_FURYSQUALITYOFLIFE_KINDS_SURVEYS_MAPS))
    spotRow = WINDOW_MANAGER:CreateControl(EVENT_NAME .. "Spot", win, CT_CONTROL)
    spotRow:SetHeight(ROW_H)
    spotRow:SetWidth(MIN_WIDTH - 16)
    spotText = WINDOW_MANAGER:CreateControl(EVENT_NAME .. "SpotText", spotRow, CT_LABEL)
    spotText:SetFont(QOL.Theme.Font(LibFury.FONT_17))
    T.Paint(spotText, T.TEXT)
    spotText:SetAnchor(LEFT, spotRow, LEFT, 0, 0)   -- 2026.12.08.22: no red X in the list either (Albert)
    spotRow:SetHidden(true)
    T.Tip(win, function()
        return S.surveysMove and (GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_DRAG))
            or GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_ZONES)
    end)
    fragment = ZO_HUDFadeSceneFragment:New(win)
    ApplyMove()
end

local function ShowIn(scene, on)
    if on then scene:AddFragment(fragment) else scene:RemoveFragment(fragment) end
end

local function ApplyScenes()
    if not made then return end
    local on = S.surveys and S.surveysShown
    ShowIn(HUD_SCENE, on)
    ShowIn(HUD_UI_SCENE, on)
    local map = SCENE_MANAGER:GetScene("worldMap")
    local wantMap = on and S.surveysWorldMap
    if wantMap ~= inMap then
        ShowIn(map, wantMap)
        inMap = wantMap
    end
end

------------------------------------------------------------------------------
-- At a survey spot: the node icon, the counter and the alert
------------------------------------------------------------------------------
local function IsSurveyNode(action, name)
    if not NODE_ACTIONS[action] then return false end
    local lower = zo_strlower(name)
    for _, start in ipairs(NODE_STARTS) do
        if lower:find(start) then return true end
    end
    return false
end

local function OnReticle(_, possible)   -- a method hook: the reticle itself comes first
    if not (S.surveys and possible) then return end
    local action, name, _, _, extra = GetGameCameraInteractableActionInfo()
    if not action or not name or extra ~= ADDITIONAL_INTERACT_INFO_NONE then return end
    if name ~= lastWasNode then
        lastWasNode = name
        nodeTouched = IsSurveyNode(action, name)
    end
end

local pendingNode = false

local function Alert(when)
    if S.surveysAlertWhen ~= when or not spot.known or spot.left > 0 then return end
    if S.surveysAlertScreen then
        QOL.Theme.Alert(spot.zoneLeft == 0 and (GetString(SI_FURYSQUALITYOFLIFE_LAST_SURVEY_HERE_NEXT_ZONE)) or GetString(SI_FURYSQUALITYOFLIFE_LAST_SURVEY_FOR_THIS_SPOT), "info", 3000)
    end
    if S.surveysAlertSound then PlaySound(SOUNDS[S.surveysSound] or SOUNDS.NEW_NOTIFICATION) end
end

local function OnInteract()
    if nodeTouched then pendingNode = true end
end

local function OnLoot(_, _, _, _, _, _, isSelf)
    if not (pendingNode and isSelf) then return end
    pendingNode = false
    lastNodeLootMs = GetGameTimeMilliseconds()
    if spot.known then
        spot.nodes = zo_min(spot.nodes + 1, MAX_NODES)
        Refresh()
        if spot.nodes == MAX_NODES then Alert("last") end
    end
end

-- A survey report left the bag while you were out in the world (not at a bank, store or mail
-- screen): it was used at its spot.
local function InTheWorld()
    return HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()
end

local function OnBagChanged(_, _, slot)
    -- 2026.12.23.07 (full review C5: the whole backpack was read again for every looted, crafted,
    -- sold or mailed item). Only a slot that held a report or map, or holds one now, matters.
    if slot and not mapSlots[slot] then
        local link = GetItemLink(BAG_BACKPACK, slot)
        if link == "" or not Kind(link) then return end
    end
    local before = bagCounts
    local zones = Zones()   -- reads the bag again (bagCounts)
    if InTheWorld() then
        for link, was in pairs(before) do
            local now = bagCounts[link] or 0
            if now < was then
                local z = zones[Key(ZoneOf(link))]
                spot.known = true
                spot.left = now
                spot.zoneLeft = z and z.bagSurveys or 0
                -- the first node's loot can come just before the report goes
                spot.nodes = (GetGameTimeMilliseconds() - lastNodeLootMs < 2000) and 1 or 0
                Alert("first")
                break
            end
        end
    end
    RefreshSoon()
end

local function OnBankClosed()
    ReadElsewhere()
    RefreshSoon()
end

local function OnArrive()
    ReadElsewhere()
    RefreshSoon()
end

local function Listen(on)
    if on == listening then return end
    listening = on
    if on then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnBagChanged)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CLIENT_INTERACT_RESULT, OnInteract)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_LOOT_RECEIVED, OnLoot)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CLOSE_BANK, OnBankClosed)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnArrive)
        if not reticleHooked then
            reticleHooked = true
            -- 2026.12.23.07 (full review C5): the game's own hook. ZO_PostHook wrapped the reticle's
            -- call and made a new table every frame for the rest of the session.
            SecurePostHook(RETICLE, "TryHandlingInteraction", OnReticle)
        end
    else
        for _, event in ipairs({ EVENT_INVENTORY_SINGLE_SLOT_UPDATE, EVENT_CLIENT_INTERACT_RESULT, EVENT_LOOT_RECEIVED,
                                 EVENT_CLOSE_BANK, EVENT_PLAYER_ACTIVATED }) do
            EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, event)
        end
        spot.known = false
    end
end

------------------------------------------------------------------------------
-- Switches, the key and /qol surveys
------------------------------------------------------------------------------
function QOL.RefreshSurveys()
    if S.surveys then
        Make()
        ApplyMove()
        ReadElsewhere()
        bagCounts = {}
        Zones()
        Refresh()
    end
    Listen(S.surveys == true)
    ApplyScenes()
end

-- The key and /qol surveys show or hide the list (the switch stays on).
function QOL.ToggleSurveys()
    if not S.surveys then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_SURVEY_MAPS_IS_TURNED_OFF_TURN))
        return
    end
    S.surveysShown = not S.surveysShown
    ApplyScenes()
end

function QOL.TrySurveyAlert()
    QOL.Theme.Alert(GetString(SI_FURYSQUALITYOFLIFE_LAST_SURVEY_FOR_THIS_SPOT), "info", 3000)
    PlaySound(SOUNDS[S.surveysSound] or SOUNDS.NEW_NOTIFICATION)
end

function QOL.InitSurveys()
    S = QOL.SV()
    if S.surveys then QOL.RefreshSurveys() end
end
