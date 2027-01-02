-- Fury's Quality of Life - Gear check. Idea from Kyzderp's Derps by Kyzeragon ("Anti-Spud"; credited
-- on the ESOUI page only). Our own code. When you arrive in a group dungeon, trial or arena (and, with
-- its own tick, when the queue pops), one small pop-up lists anything about your gear that looks
-- wrong. Nothing wrong: nothing shows.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "GearCheck"
local DIALOG = "FURYSQUALITYOFLIFE_GEARCHECK"
local ARRIVE_WAIT_MS = 3000          -- let the game finish loading gear and buffs first

-- Places it checks on arrival (CombatLog.lua's place switches)
local PLACES = { logDungeons = true, logTrials = true, logArenas = true }

local ARMOR = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET,
}
local JEWELRY = { EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2 }
local FRONT = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND }
local BACK = { EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }
local BACK_BAR_LEVEL = 15            -- the back bar unlocks at level 15

local registered = false
local pending = nil                  -- lines waiting for the end of a fight
local pendingChat = false

-- What it finds
local function Link(slot)
    local link = GetItemLink(BAG_WORN, slot)
    if link == "" then return nil end
    return link
end

local function SlotName(slot)
    return zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", slot))
end

local function TwoHanded(slot)
    return GetItemEquipType(BAG_WORN, slot) == EQUIP_TYPE_TWO_HAND
end

-- "Perfected Pillar of Nirn" counts with "Pillar of Nirn". By the game's set id, so it works in every
-- client language (it went by the English word "Perfected" before).
local function SetKey(setId, setName)
    local base = GetItemSetUnperfectedSetId(setId)
    if base > 0 then return base, zo_strformat("<<1>>", GetItemSetName(base)) end
    return setId, zo_strformat("<<1>>", setName)
end

-- By the ring's item id, so it works in every client language; the English name stays as a second
-- check.
local OAKENSOUL_RING = 187658

local function WearsOakensoul()
    for _, slot in ipairs(JEWELRY) do
        local link = Link(slot)
        if link and (GetItemLinkItemId(link) == OAKENSOUL_RING
            or string.find(zo_strformat("<<1>>", GetItemLinkName(link)), "Oakensoul", 1, true)) then
            return true
        end
    end
    return false
end

local function EmptySlots(lines)
    local empty = {}
    for _, slot in ipairs(ARMOR) do if not Link(slot) then empty[#empty + 1] = SlotName(slot) end end
    for _, slot in ipairs(JEWELRY) do if not Link(slot) then empty[#empty + 1] = SlotName(slot) end end
    if not Link(EQUIP_SLOT_MAIN_HAND) then empty[#empty + 1] = SlotName(EQUIP_SLOT_MAIN_HAND) end
    if Link(EQUIP_SLOT_MAIN_HAND) and not TwoHanded(EQUIP_SLOT_MAIN_HAND) and not Link(EQUIP_SLOT_OFF_HAND) then
        empty[#empty + 1] = SlotName(EQUIP_SLOT_OFF_HAND)
    end
    local backBar = GetUnitLevel("player") >= BACK_BAR_LEVEL and not WearsOakensoul()
    if backBar then
        if not Link(EQUIP_SLOT_BACKUP_MAIN) then
            empty[#empty + 1] = SlotName(EQUIP_SLOT_BACKUP_MAIN)
        elseif not TwoHanded(EQUIP_SLOT_BACKUP_MAIN) and not Link(EQUIP_SLOT_BACKUP_OFF) then
            empty[#empty + 1] = SlotName(EQUIP_SLOT_BACKUP_OFF)
        end
    end
    if #empty == 1 then
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_GEAR_SLOT_IS_EMPTY), empty[1])
    elseif #empty > 1 then
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_EMPTY_SLOTS_LIST), table.concat(empty, ", "))
    end
end

-- Pieces of each set on one bar: body and jewelry, plus that bar's weapons (a two-hander is 2).
local function CountBar(weapons)
    local sets = {}
    local function Add(slot, pieces)
        local link = Link(slot)
        if not link then return end
        local hasSet, setName, _, _, maxEquipped, setId = GetItemLinkSetInfo(link, false)
        if not hasSet then return end
        local key, name = SetKey(setId, setName)
        local set = sets[key] or { name = name, count = 0, max = maxEquipped }
        set.count = set.count + pieces
        if maxEquipped > set.max then set.max = maxEquipped end
        sets[key] = set
    end
    for _, slot in ipairs(ARMOR) do Add(slot, 1) end
    for _, slot in ipairs(JEWELRY) do Add(slot, 1) end
    for _, slot in ipairs(weapons) do Add(slot, TwoHanded(slot) and 2 or 1) end
    return sets
end

local function SetCounts(lines)
    local front, back = CountBar(FRONT), CountBar(BACK)
    local names = {}
    for key in pairs(front) do names[key] = true end
    for key in pairs(back) do names[key] = true end
    local found, oneShort, mythic = {}, 0, false
    for key in pairs(names) do
        local f, b = front[key], back[key]
        local max, name = (f or b).max, (f or b).name
        local best = zo_max(f and f.count or 0, b and b.count or 0)
        if max == 1 then mythic = true end
        -- Short sets: 2 to 4 of 5 (one stray piece of a big set is left alone), and 1 of 2
        -- (monster, arena weapons) unless "one monster piece is fine" is ticked.
        -- Mythics are 1 of 1, so they are always complete.
        local short = best < max and ((max >= 3 and best >= 2) or (max == 2 and not QOL.SV().gearOneMonster))
        if short then
            found[#found + 1] = string.format(GetString(SI_FURYSQUALITYOFLIFE_OF_PIECES), name, best, max)
            if best == max - 1 then oneShort = oneShort + 1 end
        elseif best > max then
            found[#found + 1] = string.format(GetString(SI_FURYSQUALITYOFLIFE_PIECES_THE_BONUS_STOPS_AT), name, best, max)
        end
    end
    -- A mythic takes a slot, so one set one piece short is normal with it. Only that one: nothing
    -- shows. More than that: all show, with a note.
    if mythic and oneShort == 1 and #found == 1 then return end
    table.sort(found)
    for _, line in ipairs(found) do lines[#lines + 1] = line end
    if mythic and oneShort >= 1 then
        lines[#lines + 1] = GetString(SI_FURYSQUALITYOFLIFE_WITH_A_MYTHIC_ON_ONE_SET)
    end
end

local function Mundus(lines)
    -- asked from the game, so it works in every client language
    if select("#", GetUnitActiveMundusStoneBuffIndices("player")) > 0 then return end
    lines[#lines + 1] = GetString(SI_FURYSQUALITYOFLIFE_NO_MUNDUS_STONE)
end

local function ArmorWeight(lines)
    local heavy, medium, light, worn = 0, 0, 0, 0
    for _, slot in ipairs(ARMOR) do
        if Link(slot) then
            worn = worn + 1
            local kind = GetItemArmorType(BAG_WORN, slot)
            if kind == ARMORTYPE_HEAVY then heavy = heavy + 1
            elseif kind == ARMORTYPE_MEDIUM then medium = medium + 1
            elseif kind == ARMORTYPE_LIGHT then light = light + 1 end
        end
    end
    if worn == 0 then return end
    local role = GetSelectedLFGRole()
    if role == LFG_ROLE_TANK then
        if heavy < 4 then
            lines[#lines + 1] = string.format(GetString(SI_FURYSQUALITYOFLIFE_ONLY_OF_7_ARMOR_PIECES_ARE), heavy)
        end
        return
    end
    if heavy >= 4 then
        lines[#lines + 1] = string.format(GetString(role == LFG_ROLE_HEAL and SI_FURYSQUALITYOFLIFE_OF_7_ARMOR_PIECES_ARE_HEAVY_HEALER
                or SI_FURYSQUALITYOFLIFE_OF_7_ARMOR_PIECES_ARE_HEAVY_DAMAGE_DEALER),
            heavy)
        return
    end
    local _, maxMagicka = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MAGICKA)
    local _, maxStamina = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_STAMINA)
    if maxStamina > maxMagicka and medium < 4 then
        lines[#lines + 1] = string.format(GetString(SI_FURYSQUALITYOFLIFE_STAMINA_IS_YOUR_HIGHEST_BUT_ONLY), medium)
    elseif maxMagicka > maxStamina and light < 4 then
        lines[#lines + 1] = string.format(GetString(SI_FURYSQUALITYOFLIFE_MAGICKA_IS_YOUR_HIGHEST_BUT_ONLY), light)
    end
end

local function Findings()
    local sv, lines = QOL.SV(), {}
    if sv.gearEmpty then EmptySlots(lines) end
    if sv.gearSets then SetCounts(lines) end
    if sv.gearMundus then Mundus(lines) end
    if sv.gearWeight then ArmorWeight(lines) end
    return lines
end

-- Showing it
local function Dialog()
    if not ESO_Dialogs[DIALOG] then
        ZO_Dialogs_RegisterCustomDialog(DIALOG, {
            gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
            title = { text = GetString(SI_FURYSQUALITYOFLIFE_GEAR_CHECK) },
            mainText = { text = "<<1>>" },
            buttons = { { text = SI_OK } },
        })
    end
    return DIALOG
end

local function Show(lines, chatOnly, quietWhenFine)
    if #lines == 0 then
        if not quietWhenFine then QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_GEAR_CHECK_NOTHING_LOOKS_WRONG)) end
        return
    end
    if QOL.SV().gearPopup and not chatOnly then
        local text = #lines == 1 and lines[1] or ("- " .. table.concat(lines, "\n- "))
        ZO_Dialogs_ReleaseDialog(Dialog())
        ZO_Dialogs_ShowPlatformDialog(Dialog(), nil, { mainTextParams = { text } })
    else
        for _, line in ipairs(lines) do
            QOL.Msg(string.format(GetString(SI_FURYSQUALITYOFLIFE_GEAR_CHECK_LINE), line), "gearcheck", "imp")
        end
        if chatOnly then
            QOL.Alert(#lines == 1 and (GetString(SI_FURYSQUALITYOFLIFE_GEAR_CHECK_1_THING_SEE_CHAT))
                or string.format(GetString(SI_FURYSQUALITYOFLIFE_GEAR_CHECK_THINGS_SEE_CHAT), #lines), "NONE", 2500, "warn")
        end
    end
end

local function Flush()
    if IsUnitInCombat("player") or IsUnitDead("player") then return end
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Combat", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Alive", EVENT_PLAYER_ALIVE)
    if pending then
        local lines, chat = pending, pendingChat
        pending, pendingChat = nil, false
        Show(lines, chat, true)
    end
end

local function Check(chatOnly)
    pending, pendingChat = Findings(), chatOnly
    if IsUnitInCombat("player") or IsUnitDead("player") then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Combat", EVENT_PLAYER_COMBAT_STATE, Flush)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Alive", EVENT_PLAYER_ALIVE, Flush)
        return
    end
    Flush()
end

-- When
local function OnActivated()
    local sv = QOL.SV()
    local place = QOL.PlaceSwitch()
    if not PLACES[place] then
        sv.gearCheckedZone = nil      -- left: the next arrival counts again
        return
    end
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    if sv.gearCheckedZone == zoneId then return end   -- a reload or a port inside the same place
    sv.gearCheckedZone = zoneId
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Arrive", ARRIVE_WAIT_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Arrive")
        Check(false)
    end)
end

local wasReady = false
local function OnFinderStatus(_, status)
    local ready = status == ACTIVITY_FINDER_STATUS_READY_CHECK
    if ready and not wasReady and QOL.SV().gearOnQueue then Check(true) end
    wasReady = ready
end

function QOL.RefreshGearCheck()
    local on = QOL.SV().gearCheck
    if on and not registered then
        registered = true
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnActivated)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ACTIVITY_FINDER_STATUS_UPDATE, OnFinderStatus)
        wasReady = false
    elseif not on and registered then
        registered = false
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_ACTIVITY_FINDER_STATUS_UPDATE)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Combat", EVENT_PLAYER_COMBAT_STATE)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Alive", EVENT_PLAYER_ALIVE)
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Arrive")
        pending = nil
    end
end

-- Check now (settings button, /fqol gearcheck): what it finds now, wherever you are.
function QOL.GearCheckNow()
    Show(Findings(), false, false)
end

-- The Group finder window, after you join a group you applied to: waits out a fight, says nothing when
-- all is fine.
function QOL.GearCheckOnJoin()
    Check(false)
end

-- Link my gear: one worn piece of every set, both weapon bars, as links in the chat box on the channel you
-- are on. Addons can't send chat: you press Enter. A message holds about four links: once you send it, the
-- rest is in the box for the next Enter, until every set is posted. A link is never cut.
local CHAT_MAX = 350
local GO_ON_S = 60           -- a message you drop (Escape) ends it: after this long nothing comes anymore
local TYPING_MS = 200        -- while you type something else, it looks again this often
local LINK_EVENT = QOL.name .. "LinkGear"
local rest = nil             -- { links, needs, till }: links still to post, what the sent message must hold

-- The set with the most pieces first; body before jewelry before weapons.
local function OnePerSet()
    local front, back = CountBar(FRONT), CountBar(BACK)
    local found, seen = {}, {}
    for _, slots in ipairs({ ARMOR, JEWELRY, FRONT, BACK }) do
        for _, slot in ipairs(slots) do
            local link = GetItemLink(BAG_WORN, slot, LINK_STYLE_BRACKETS)
            local hasSet, setName, _, _, _, setId = GetItemLinkSetInfo(link, false)
            local key = hasSet and SetKey(setId, setName)
            if key and not seen[key] then
                seen[key] = true
                local count = zo_max(front[key] and front[key].count or 0, back[key] and back[key].count or 0)
                found[#found + 1] = { link = link, count = count, order = #found }
            end
        end
    end
    table.sort(found, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.order < b.order
    end)
    local links = {}
    for i, piece in ipairs(found) do links[i] = piece.link end
    return links
end

local function StopLinking()
    rest = nil
    EVENT_MANAGER:UnregisterForEvent(LINK_EVENT, EVENT_CHAT_MESSAGE_CHANNEL)
end

local FillLinks

-- Your message is out: the next links. While you type something else, they wait.
local function GoOn(mine)
    if rest ~= mine then return end
    if GetFrameTimeSeconds() > mine.till then
        StopLinking()
    elseif CHAT_SYSTEM:IsTextEntryOpen() then
        zo_callLater(function() GoOn(mine) end, TYPING_MS)
    else
        FillLinks(mine.links)
    end
end

-- A whisper you sent carries the other player's name.
local function OnChat(_, channel, _, text, _, fromDisplayName)
    local mine = rest
    if not mine or mine.sent then return end
    if channel ~= CHAT_CHANNEL_WHISPER_SENT and fromDisplayName ~= GetDisplayName() then return end
    if not string.find(text, mine.needs, 1, true) then return end
    mine.sent = true
    GoOn(mine)
end

function FillLinks(links)
    StopLinking()
    local typing = CHAT_SYSTEM:IsTextEntryOpen()
    local room = CHAT_MAX - (typing and #CHAT_SYSTEM.textEntry:GetText() or 0)
    local fits, left = {}, {}
    for _, link in ipairs(links) do
        room = room - #link - 1
        if room < -1 or #left > 0 then   -- the last link needs no space after it
            left[#left + 1] = link
        else
            fits[#fits + 1] = link
        end
    end
    if #left > 0 then
        rest = { links = left, needs = #fits > 0 and "|H" or "", till = GetFrameTimeSeconds() + GO_ON_S }
        EVENT_MANAGER:RegisterForEvent(LINK_EVENT, EVENT_CHAT_MESSAGE_CHANNEL, OnChat)
    end
    if typing then
        for _, link in ipairs(fits) do ZO_LinkHandler_InsertLink(link) end   -- keeps what you were typing
    else
        QOL.Theme.ChatThenGame(table.concat(fits, " "))
    end
end

function QOL.LinkGear()
    local links = OnePerSet()
    if #links == 0 then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_LINK_GEAR_NONE))
    else
        FillLinks(links)
    end
end

function QOL.InitGearCheck()
    QOL.RefreshGearCheck()
    -- The command itself was typed in the chat box: open it again once it has closed
    QOL.Theme.Slash(function() zo_callLater(function() QOL.LinkGear() end, 100) end, "/flinkgear")
end
