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
    version = "2026.12.23.05",
}
local A = FurysArmory
local sv

function A.SV() return sv end

-- 2026.12.22.05 (Albert Q243 A3, the freeze at login): true while this character's saved data is
-- still packed as text (A.Rest). Unpacking it (A.Wake, inside A.Char) is left out of the load.
function A.CharAsleep()
    local c = sv and sv.chars and sv.chars[GetCurrentCharacterId()]
    return c ~= nil and c.z ~= nil
end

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
    -- 2026.12.21.03 (Albert): ESO-Hub imports saved before go to their build's mundus, once
    if not c.hubBase then
        c.hubBase = true
        for _, var in pairs(c.vars or {}) do
            local s = var.snap
            if s and s.hub and not s.anyBase and s.hubMundus and #s.hubMundus > 0 and A.MundusText(s.mundus) ~= A.MundusText(s.hubMundus) then
                s.mundus = {}
                for i, stone in ipairs(s.hubMundus) do s.mundus[i] = stone end
            end
        end
    end
    c.vars = c.vars or {}
    c.nextId = c.nextId or 1
    c.who = GetUnitName("player")
    return c
end

function A.Msg(text)
    A.Theme.Chat(text)
end

function A.ShowBases()
    A.ShowCopyText(GetString(SI_FURYSARMORY_BASES), GetString(SI_FURYSARMORY_THE_BASES_YOUR_VARIATIONS_NEED_WHERE), A.BasesCopyText())
end

-- 2026.12.21.40 (one-product review, B2): /farmory help, the list every Fury addon has.
local function Help()
    local T = A.Theme
    A.Msg(zo_strformat(GetString(SI_LIBFURY_W_N_VN_COMMANDS), GetString(SI_FURYSARMORY_FURY_S_ARMORY_TOOLSET), A.version))
    T.SlashHelp("/farmory", "open", "start", "settings")
    A.Msg(GetString(SI_FURYSARMORY_SLASH_MORE))
    T.SlashHelp("/farmory", "move", "help")
end

local function Slash(args)
    local word = zo_strlower(zo_strtrim(args or ""))
    -- 2026.12.21.40 (one-product review, B2): the same words after every Fury command: settings,
    -- help and move (LibFury) work here too, also while the addon is turned off.
    if word == "settings" then
        A.OpenSettings()
        return
    elseif word == "help" then
        Help()
        return
    elseif A.Theme.SlashWord(word) then
        return
    end
    if not A.IsOn() then
        A.StartHere()
        return
    end
    if word == "start" then
        A.ShowWalkthrough()
    elseif word == "setup" then
        A.ShowSetup()   -- 2026.12.19.16: Set up my bases
    elseif word == "slots" then
        A.SlotReport()  -- 2026.12.21.19: what Save as a new base thinks of each armory slot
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
    elseif word == "styles" or word == "armorycheck" then
        -- 2026.12.22.02: Armory style lives in Fury's Quality of Life
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_STYLE_IN_QOL), word))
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
                -- 2026.12.21.49: not when a load has started since (the checklist loads the wanted
                -- variation right after its base): the copy would hold that variation's points and gear
                local loads = A.LoadCount()
                zo_callLater(function()
                    if A.IsLoading() or A.LoadCount() ~= loads then return end
                    A.KeepArmoryFull(buildIndex, armoryName)
                end, 3000)
            end
        end)
        -- the game saves on logout, quit and reload, right after this
        EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_DEACTIVATED, A.PackAll)
        A.PrebuildWindow()   -- 2026.12.23.01: made ahead only while the addon is on
    else
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_ARMORY_BUILD_RESTORE_RESPONSE)
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_PLAYER_DEACTIVATED)
    end
    A.StorageListen()   -- Gear storage watches the bank only while both are on
    A.BagSideListen()   -- and the inventory only while its side window is on
    A.AutoBaseListen()  -- 2026.12.17.02: Auto load the base at the armory, only while it is on
    A.ScribeListen(on)  -- 2026.12.19.14: scribing at an altar, only while the addon is on
    A.TransmuteListen() -- 2026.12.21.10: the transmute station window, only once it is ticked
    A.MarksListen()     -- the mark on saved gear, only once that is turned on
    if on then zo_callLater(function() A.LockSaved(true) end, 10000) end
    if on then zo_callLater(function() A.ResumeMaking() end, 6000) end   -- 2026.12.21.37: after a reload
    -- Armory style runs in Fury's Quality of Life. Its look switches rest while Look per variation
    -- is on here (A.LookOn), so it looks again whenever this is turned on or off.
    if FurysQualityOfLife and FurysQualityOfLife.RefreshArmory then FurysQualityOfLife.RefreshArmory() end
    -- after login: the one-time notes, one pop-up per login at most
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
            if not A.StyleGone() and not A.MoveLooks() then A.AutoImportAs() end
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
                A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SAVED_EVERY_PASSIVE_OF_FROM_THE), var.name))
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
    -- 2026.12.21.34 (Command Center review A1-A6): this addon's tiles.
    -- 2026.12.23.02: at load (the Command Center is an optional dependency now, so it has loaded
    -- first). They were added at the first loading screen, where the Command Center could build
    -- its settings before them and leave their check boxes out.
    if FurysCommandCenter then A.RegisterTiles(FurysCommandCenter) end
    -- 2026.12.17.26: a key in Controls > Keybindings > Fury's Armory Toolset
    -- (its name is in lang/en.lua since 2026.12.19.09)
end

-- 2026.12.21.42 (one-product review, C3): the name of the build this character last loaded, or nil. For
-- other Fury addons (the role toolsets stamp a fight report with it). Never errors: nil while the
-- addon is off or its saved data is not read yet.
function A.CurrentBuildName()
    -- 2026.12.21.45: plain checks in place of a protected call (no pcall, a code rule)
    if not sv or sv.on ~= true then return nil end
    local id = A.Char().current
    local var = id and A.Var(id)
    local name = var and var.name
    if type(name) == "string" and name ~= "" then return name end
    return nil
end

-- 2026.12.21.43 (one-product review, C2): the build a saved character last loaded, by its tables.
function A.BuildNameOf(c)
    local id = c.current
    local var
    if A.IsSharedId(id) then
        var = A.Shared().vars[tonumber(id:sub(2))]
    elseif id ~= nil then
        var = (c.vars or {})[id]
    end
    return var and var.name or nil
end

-- { [character id text] = build name } for every character whose last loaded build is known. A
-- character saved by an older version has no name until it logs in once. For other Fury addons.
function A.BuildNames()
    local out = {}
    -- 2026.12.21.45: plain checks in place of a protected call (no pcall, a code rule)
    if not sv or type(sv.chars) ~= "table" then return out end
    for id, c in pairs(sv.chars) do
        if type(c) == "table" then
            local name
            if c.z then name = c.cur else name = A.BuildNameOf(c) end
            if type(name) == "string" and name ~= "" then out[tostring(id)] = name end
        end
    end
    return out
end

-- 2026.12.21.44 (one-product review, C5): "Before the pull" (the role toolsets' Command Center tile) says
-- when your group role is not the role saved with the build you loaded.
if LibFury.Ready and LibFury.Ready.Add then
    LibFury.Ready:Add("FurysArmory.role", function()
        if not A.IsOn() then return nil end
        local id = A.Char().current
        local var = id and A.Var(id)
        local want = var and var.snap and var.snap.role
        if not want or want == LFG_ROLE_INVALID then return nil end
        local have = GetGroupMemberSelectedRole("player")
        if have == want then return nil end
        return zo_strformat(GetString(SI_FURYSARMORY_READY_ROLE), tostring(var.name), A.RoleName(want), A.RoleName(have))
    end)
end

-- The key does what the Fury menu entry does: the window when the addon is on, else its settings.
function A.KeyOpen()
    -- 2026.12.21.57 (Albert: nothing brings Start here up while the addon is still off): the key
    -- opens Start here then (its first step holds the on switch); it opened the settings
    if A.IsOn() then A.ToggleWindow() else A.StartHere() end
end

EVENT_MANAGER:RegisterForEvent(A.name, EVENT_ADD_ON_LOADED, OnLoaded)
