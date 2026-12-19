-- Fury's Armory Toolset (was Fury's Armory; renamed 2026.12.18.16, Albert: "Fury's armory is too confusing with the game's armory").
-- Folder, saved data (FurysArmory_SV), globals and /farmory stay the same, so nobody loses anything.
--   The game's armory keeps only what nothing else can change: your curse and your mundus (the
--   "base"). Everything else is a "variation" kept by this addon: skills and morphs, both bars,
--   attributes, gear and the champion bar. Loading a variation uses the game's own free respec.
--   Alpha 1: variations (save, load, undo), a backup of every armory build, the window.
--
-- This addon's code was written with the assistance of an AI coding assistant (Claude by
-- Anthropic), working from my designs and instructions. License: PolyForm Noncommercial 1.0.0.

FurysArmory = {
    name    = "FurysArmory",
    version = "2026.12.18.23",
}
local A = FurysArmory
local sv

function A.SV() return sv end

-- This character's own saved data: its variations, the "Before last load" copy and the armory backup.
function A.Char()
    local id = GetCurrentCharacterId()
    sv.chars = sv.chars or {}
    local c = sv.chars[id]
    if not c then
        c = { vars = {}, nextId = 1, form = 48 }
        sv.chars[id] = c
    end
    A.Wake(c)   -- 2026.12.15.48: a character is kept as text while it is not in use
    c.vars = c.vars or {}
    c.nextId = c.nextId or 1
    c.who = GetUnitName("player")
    return c
end

function A.Msg(text)
    A.Theme.Chat(text)
end

function A.ShowBases()
    A.ShowCopyText("Bases", "The bases your variations need, where each one is, and the champion stars still to buy. Press Select all, then Ctrl+C. Each line is part and value with a tab between them, so it pastes into two spreadsheet columns.", A.BasesCopyText())
end

local function Slash(args)
    if not A.IsOn() then
        A.StartHere()
        return
    end
    local word = zo_strlower(zo_strtrim(args or ""))
    if word == "start" then
        A.ShowWalkthrough()
    elseif word == "backup" then
        A.BackupArmory()
    elseif word == "first" then
        A.ShowFirstBackup()
    elseif word == "fromarmory" then
        A.ConfirmArmoryToVariations()
    elseif word == "bases" then
        A.ShowBases()
    elseif word == "copy" then
        A.ShowCopy("latest")
    elseif word == "copyfirst" then
        A.ShowCopy("first")
    elseif word == "undo" then
        A.Undo()
    elseif word == "styles" then
        A.ShowStyleLooks()        -- 2026.12.16.10: Armory style, moved from Quality of Life
    elseif word == "armorycheck" then
        A.StyleCheck()
    else
        A.ToggleWindow()
    end
end

-- Only while Fury's Armory Toolset is on: remembers the armory build you load last, so "Save new" can
-- offer its name. Off means off: no events at all.
function A.Listen(on)
    local name = A.name .. "Restore"
    if on then
        EVENT_MANAGER:RegisterForEvent(name, EVENT_ARMORY_BUILD_RESTORE_RESPONSE, function(_, result, buildIndex)
            if result == ARMORY_BUILD_RESTORE_RESULT_SUCCESS then
                -- 2026.12.15.21: an armory load counts as a respec, so the next load waits out the cooldown
                A.SV().lastRespecMs = GetGameTimeMilliseconds()
                local armoryName = zo_strformat("<<1>>", GetArmoryBuildName(buildIndex))
                A.Char().lastArmory = armoryName
                A.RefreshWindow()
                -- 2026.12.15.10 (Albert lost a build's passives when he saved over its armory slot):
                -- the armory can't tell an addon which passives a build bought, but once you load it
                -- they are on you. A few seconds later every passive is copied: the variation made
                -- from this build becomes a full one.
                zo_callLater(function() A.KeepArmoryFull(buildIndex, armoryName) end, 3000)
            end
        end)
        -- the game saves on logout, quit and reload, right after this
        EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_DEACTIVATED, A.PackAll)
    else
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_ARMORY_BUILD_RESTORE_RESPONSE)
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_PLAYER_DEACTIVATED)
    end
    A.StorageListen()   -- Gear storage watches the bank only while both are on
    A.BagSideListen()   -- and the inventory only while its side window is on
    A.AutoBaseListen()  -- 2026.12.17.02: Auto load the base at the armory, only while it is on
    A.MarksListen()     -- the mark on saved gear, only once that is turned on
    if on then zo_callLater(function() A.LockSaved(true) end, 10000) end
    -- 2026.12.16.10: Armory style (moved from Quality of Life) runs only while this is on, and
    -- Quality of Life's own copy steps aside while it is
    A.RefreshStyle()
    if FurysQualityOfLife and FurysQualityOfLife.RefreshArmory then FurysQualityOfLife.RefreshArmory() end
    -- the first time on: bring over Quality of Life's Armory style, once the game is ready for a pop-up
    local importName = A.name .. "StyleImport"
    EVENT_MANAGER:UnregisterForEvent(importName, EVENT_PLAYER_ACTIVATED)
    -- 2026.12.16.13: always after login has finished (at addon load the game can already answer
    -- "activated" after /reloadui, and Quality of Life's settings may not be there yet). Turning it
    -- on in the settings imports right away (A.SetOn).
    -- 2026.12.16.14: then each character moves its armory looks to its variations, once
    if on then
        EVENT_MANAGER:RegisterForEvent(importName, EVENT_PLAYER_ACTIVATED, function()
            EVENT_MANAGER:UnregisterForEvent(importName, EVENT_PLAYER_ACTIVATED)
            -- 2026.12.17.23: then Account Sync's builds, once (one pop-up per login at most)
            if not A.AutoImportStyle() and not A.MoveLooks() then A.AutoImportAs() end
        end)
    end
end

-- Right after you load an armory build (see A.Listen): the variation made from it gets every
-- passive. (2026.12.15.48: no second copy by slot any more; nothing ever read it.)
function A.KeepArmoryFull(buildIndex, armoryName)
    local c = A.Char()
    local snap = A.Capture()
    local low = zo_strlower(armoryName)
    for _, var in pairs(c.vars) do
        if var.fromArmory and (zo_strlower(var.name) == low or zo_strlower(var.name) == low .. " (armory)") then
            if var.snap.partial then
                var.snap, var.at = snap, os.time()
                A.Msg(zo_strformat("Saved every passive of <<1>> (from the armory build you just loaded).", var.name))
            end
        end
    end
    A.RefreshWindow()
end

local function OnLoaded(_, name)
    if name ~= A.name then return end
    EVENT_MANAGER:UnregisterForEvent(A.name, EVENT_ADD_ON_LOADED)
    sv = A.Theme.SavedVars("FurysArmory_SV")
    A.TidySaved()
    A.Theme.Slash(Slash, "/furyarmory", "/farmory")
    A.InitSettings()
    A.Listen(A.IsOn())
    -- 2026.12.17.26: a key in Controls > Keybindings > Fury's Armory Toolset
    ZO_CreateStringId("SI_BINDING_NAME_FURYSARMORY_WINDOW", "Open/close Fury's Armory Toolset")
end

-- The key does what the Fury menu entry does: the window when the addon is on, else its settings.
function A.KeyOpen()
    if A.IsOn() then A.ToggleWindow() else A.OpenSettings() end
end

EVENT_MANAGER:RegisterForEvent(A.name, EVENT_ADD_ON_LOADED, OnLoaded)
