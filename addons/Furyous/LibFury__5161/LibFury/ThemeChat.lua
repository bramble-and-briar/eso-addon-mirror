-- Chat lines and notices: what an addon prints, how much of it (the Chat messages box), and what Stealth mode
-- hides.

local L = LibFury
local Inner = L.inner

Inner.AddPart(function(T, K)
    local CHAT, PRIVATE, MENU_NAME = K.CHAT, K.PRIVATE, K.MENU_NAME

    -- Stealth mode, the same in every addon. All of it does nothing while Stealth is off.
    T.PRIVATE = PRIVATE
    function T.Stealth() return L:IsStealth() end
    function T.HiddenAccount(name) return L:IsHiddenAccount(name) end
    function T.Account(name)
        if L:IsHiddenAccount(name) then return L.HIDDEN end
        return name
    end
    function T.Scrub(text) return L:Scrub(text) end
    function T.Secret(text)
        if L:HidesGold() then return L.MASK_TEXT end
        return text
    end
    function T.OnStealth(fn) L:OnStealth(fn) end

    -- Chat: every line an addon prints starts with its name in violet, "[Guild Toolset] text".
    function T.ChatLevel(feature)
        return L:ChatLevel(CHAT, feature)
    end

    function T.ChatShows(feature, kind)
        if not kind then return true end
        local level = L:ChatLevel(CHAT, feature)
        if level == "none" then return false end
        if level == "imp" then return kind ~= "minor" end
        return true
    end

    -- An important notice as a pop-up. In combat it waits until the fight ends; several held in one
    -- fight show as the newest, with "and N more" under it.
    local held = {}
    local HELD_EVENT = K.ADDON_NAME .. "FuryHeldNotices"

    local function ShowHeld()
        EVENT_MANAGER:UnregisterForEvent(HELD_EVENT, EVENT_PLAYER_COMBAT_STATE)
        local count = #held
        if count == 0 then return end
        local last = held[count]
        held = {}
        local sub = last.name
        if count > 1 then sub = string.format(GetString(SI_LIBFURY_NAME_AND_N_MORE), sub, count - 1) end
        T.Alert(last.text, "warn", 6000, sub)
    end

    function T.Notice(text, name)
        if not IsUnitInCombat("player") then
            T.Alert(text, "warn", 6000, name)
            return
        end
        held[#held + 1] = { text = text, name = name }
        EVENT_MANAGER:RegisterForEvent(HELD_EVENT, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
            if not inCombat then ShowHeld() end
        end)
    end

    -- A line under another name (the Guild Crier inside the Guild Toolset).
    function T.ChatAs(name, text, feature, kind)
        if PRIVATE and L:IsStealth() then return end   -- quiet in Stealth mode
        text = L:Scrub(text)
        if kind == "imp" and L:ChatPopups() then T.Notice(text, name) end
        if not T.ChatShows(feature, kind) then return end
        CHAT_ROUTER:AddSystemMessage(T.TAG .. "[" .. name .. "]|r " .. text)
    end

    function T.Chat(text, feature, kind)
        T.ChatAs(CHAT, text, feature, kind)
    end

    -- The one-time welcome line. `saved` is the addon's saved table and `field` the flag in it that
    -- remembers the line was shown. Returns true the one time it prints. (A minor line.)
    function T.Welcome(saved, field, text)
        if saved[field] then return false end
        saved[field] = true
        -- Several new addons in one login share one line (LibFury:QueueWelcome)
        L:QueueWelcome(T, MENU_NAME, text)
        return true
    end
end)

-- Settings for the levels. T.ChatOptions() gives the "Chat messages" box (a header that T.Boxes
-- turns into a box); T.ChatLines(feature) gives one feature's "Chat lines" drop-down, for that
-- feature's own box. Both save in LibFury_Saved, once per PC.
local LEVEL_NAMES = { GetString(SI_BUFFS_OPTIONS_ALL_ENABLED), GetString(SI_LIBFURY_IMPORTANT_ONLY),
    GetString(SI_GUILDFOCUSATTRIBUTEVALUE0) }
local LEVEL_IDS = { "all", "imp", "none" }

Inner.AddPart(function(T, K)
    local CHAT, MENU_NAME = K.CHAT, K.MENU_NAME

    function T.ChatOptions()
        return {
            { type = "header", name = GetString(SI_LIBFURY_CHAT_MESSAGES), tip = GetString(SI_LIBFURY_WHICH_CHAT_LINES_FURY_S_ADDONS) },
            { type = "dropdown", name = GetString(SI_LIBFURY_ALL_MY_ADDONS), choices = LEVEL_NAMES, choicesValues = LEVEL_IDS,
              getFunc = function() return L:GetChatLevel() end,
              setFunc = function(v) L:SetChatLevel(nil, nil, v) end,
              tooltip = GetString(SI_LIBFURY_FOR_EVERY_FURY_ADDON_AT_ONCE) },
            { type = "dropdown", name = CHAT,
                choices = { GetString(SI_LIBFURY_SAME_AS_ALL_ADDONS), GetString(SI_BUFFS_OPTIONS_ALL_ENABLED),
                    GetString(SI_LIBFURY_IMPORTANT_ONLY), GetString(SI_GUILDFOCUSATTRIBUTEVALUE0) },
              choicesValues = { "same", "all", "imp", "none" },
              getFunc = function() return L:GetChatLevel(CHAT) or "same" end,
              setFunc = function(v) L:SetChatLevel(CHAT, nil, v) end,
              tooltip = string.format(GetString(SI_LIBFURY_ONLY_ADDON_SAME_AS_ALL_ADDONS), MENU_NAME) },
            { type = "checkbox", name = GetString(SI_LIBFURY_IMPORTANT_NOTICES_AS_POP_UPS),
              getFunc = function() return L:ChatPopups() end,
              setFunc = function(v) L:SetChatPopups(v) end,
              tooltip = GetString(SI_LIBFURY_FOR_EVERY_FURY_ADDON_AT_ONCE_2) },
            { type = "description", text = GetString(SI_LIBFURY_ANSWERS_TO_A_COMMAND_YOU_TYPE) },
        }
    end

    function T.ChatLines(feature, tip)
        return { type = "dropdown", name = GetString(SI_LIBFURY_CHAT_LINES),
            choices = { string.format(GetString(SI_LIBFURY_SAME_AS_ADDON), CHAT), GetString(SI_BUFFS_OPTIONS_ALL_ENABLED),
                GetString(SI_LIBFURY_IMPORTANT_ONLY), GetString(SI_GUILDFOCUSATTRIBUTEVALUE0) },
            choicesValues = { "same", "all", "imp", "none" },
            getFunc = function() return L:GetChatLevel(CHAT, feature) or "same" end,
            setFunc = function(v) L:SetChatLevel(CHAT, feature, v) end,
            -- for a small Chat button on a settings row (T.ToggleOf): lines or no lines
            furyChatOn = function() return L:ChatLevel(CHAT, feature) ~= "none" end,
            furySetChatOn = function(on)
                L:SetChatLevel(CHAT, feature, on and "same" or "none")
                if on and L:ChatLevel(CHAT, feature) == "none" then L:SetChatLevel(CHAT, feature, "all") end
            end,
            tooltip = (tip and (tip .. "\n\n") or "") .. string.format(GetString(SI_LIBFURY_SAME_AS_ADDON_FOLLOWS_THE_CHAT), CHAT) }
    end
end)
