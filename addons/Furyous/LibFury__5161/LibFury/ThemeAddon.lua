-- What each addon needs beside its windows: the Theme box, slash commands, saved settings, the way back to the
-- game, and its place in Fury's Command Center.

local L = LibFury
local Inner = L.inner

Inner.AddPart(function(T, K)
    local CHAT, MENU_NAME = K.CHAT, K.MENU_NAME

    -- The "Theme" box, the same in every Fury addon (made like the Chat messages box): one drop-down
    -- for all Fury addons and one for this addon only. A change asks to reload the UI, because a theme
    -- is read while an addon loads.
    local function AskReload()
        T.Confirm(GetString(SI_LIBFURY_THEME_RELOAD_TITLE), GetString(SI_LIBFURY_THEME_RELOAD_TEXT),
            GetString(SI_LIBFURY_THEME_RELOAD_NOW), function() ReloadUI("ingame") end)
    end

    function T.ThemeOptions()
        local names = { GetString(SI_LIBFURY_THEME_FURY), GetString(SI_LIBFURY_THEME_ESO) }
        local winNames = { GetString(SI_LIBFURY_WINDOWS_KEEP), GetString(SI_LIBFURY_WINDOWS_CLOSE) }
        return {
            { type = "header", name = GetString(SI_LIBFURY_THEME), tip = GetString(SI_LIBFURY_THEME_TIP) },
            { type = "dropdown", name = GetString(SI_LIBFURY_ALL_MY_ADDONS), choices = names, choicesValues = { "fury", "eso" },
              getFunc = function() return L:GetAllTheme() end,
              setFunc = function(v)
                  if v == L:GetAllTheme() then return end
                  L:SetAllTheme(v)
                  AskReload()
              end,
              tooltip = GetString(SI_LIBFURY_THEME_ALL_TIP) },
            { type = "dropdown", name = CHAT,
              choices = { GetString(SI_LIBFURY_SAME_AS_ALL_ADDONS), names[1], names[2] },
              choicesValues = { "same", "fury", "eso" },
              getFunc = function() return L:GetOwnTheme(MENU_NAME) or "same" end,
              setFunc = function(v)
                  if v == (L:GetOwnTheme(MENU_NAME) or "same") then return end
                  L:SetOwnTheme(MENU_NAME, v)
                  AskReload()
              end,
              tooltip = string.format(GetString(SI_LIBFURY_ONLY_ADDON_SAME_AS_ALL_ADDONS), MENU_NAME) },
            { type = "description", text = GetString(SI_LIBFURY_THEME_NOTE) },
            -- The "One window at a time" box comes with the Theme box, so every Fury addon has it
            -- without a change of its own.
            { type = "header", name = GetString(SI_LIBFURY_WINDOWS), tip = GetString(SI_LIBFURY_WINDOWS_TIP) },
            { type = "dropdown", name = GetString(SI_LIBFURY_ALL_MY_ADDONS), choices = winNames, choicesValues = { "keep", "close" },
              getFunc = function() return L:GetAllWindows() end,
              setFunc = function(v) L:SetAllWindows(v) end,
              tooltip = GetString(SI_LIBFURY_WINDOWS_ALL_TIP) },
            { type = "dropdown", name = CHAT,
              choices = { GetString(SI_LIBFURY_SAME_AS_ALL_ADDONS), winNames[1], winNames[2] },
              choicesValues = { "same", "keep", "close" },
              getFunc = function() return L:GetOwnWindows(MENU_NAME) or "same" end,
              setFunc = function(v) L:SetOwnWindows(MENU_NAME, v) end,
              tooltip = string.format(GetString(SI_LIBFURY_ONLY_ADDON_SAME_AS_ALL_ADDONS), MENU_NAME) },
            { type = "description", text = GetString(SI_LIBFURY_WINDOWS_NOTE) },
        }
    end
end)

-- The help lines for those words, worded the same in every addon. `command` is the addon's
-- command ("/farmory"); then the words to list: "open", "start", "settings", "move", "help".
local SLASH_LINES = { open = SI_LIBFURY_SLASH_OPEN, start = SI_LIBFURY_SLASH_START, settings = SI_LIBFURY_SLASH_SETTINGS,
                      move = SI_LIBFURY_SLASH_MOVE, help = SI_LIBFURY_SLASH_HELP }

Inner.AddPart(function(T, K)
    local cfg = K.cfg

    -- Slash commands. `long` is the addon's own command ("/furygt"): no other addon uses it, so it is
    -- always set. Each short one ("/gt") is only set when no other addon has taken it already, so this
    -- addon never takes a command away from another one.
    function T.Slash(fn, long, ...)
        SLASH_COMMANDS[long] = fn
        for i = 1, select("#", ...) do
            local short = select(i, ...)
            if SLASH_COMMANDS[short] == nil then SLASH_COMMANDS[short] = fn end
        end
    end

    -- The same words after every Fury command: settings, start, help, move. An addon calls T.SlashWord
    -- for a word it doesn't know itself: `if T.SlashWord(word) then return end`.
    function T.SlashWord(word)
        word = zo_strlower(zo_strtrim(word or ""))
        if word == "move" then
            T.StartMoving()
            return true
        end
        if (word == "settings" or word == "options" or word == "config") and cfg.settings then
            cfg.settings()
            return true
        end
        return false
    end

    function T.SlashHelp(command, ...)
        for i = 1, select("#", ...) do
            local id = SLASH_LINES[select(i, ...)]
            if id then T.Chat(string.format(GetString(id), command)) end
        end
    end

    -- Saved settings, the standard way: call it in the addon's EVENT_ADD_ON_LOADED (never before) with
    -- the name from the manifest's ## SavedVariables line. One set for the whole PC, as before.
    function T.SavedVars(svName)
        local old = _G[svName]
        local newInstall = old == nil or next(old) == nil
        -- check-ok saved-data-servers: one set for both servers, on purpose
        local saved = ZO_SavedVars:NewAccountWide(svName, 1, nil, nil, nil, "$AllAccounts")
        for key, value in pairs(old or {}) do
            if key ~= "Default" then
                if key == "version" then saved.dataVersion = value else saved[key] = value end
                old[key] = nil
            end
        end
        T.saved = saved
        return saved, newInstall
    end

    -- For an addon that makes its saved settings another way: hands them to these helpers, which keep
    -- the "Command Center isn't installed" panel's "Don't show again" in them.
    function T.UseSaved(saved)
        T.saved = saved
    end
end)

Inner.AddPart(function(T, K)
    local ADDON_NAME = K.ADDON_NAME

    -- The Command Center gets these helpers too. notWhileTyping: an open chat box keeps the cursor.
    function T.BackToGame(notWhileTyping)
        zo_callLater(function()
            if notWhileTyping and CHAT_SYSTEM:IsTextEntryOpen() then return end
            if T.ConfirmOpen and T.ConfirmOpen() then return end   -- a pop-up keeps it
            if SCENE_MANAGER:IsShowing("hudui") and not SCENE_MANAGER:GetNextScene() then
                SCENE_MANAGER:ConsiderExitingUIMode(true)
            end
        end, 100)
    end

    -- StartChatInput, then back to the game once the box closes (Enter sends it, Esc drops it).
    local CHAT_WATCH = ADDON_NAME .. "BackToGame"
    function T.ChatThenGame(text, channel, target)
        StartChatInput(text, channel, target)
        EVENT_MANAGER:UnregisterForUpdate(CHAT_WATCH)
        if not CHAT_SYSTEM:IsTextEntryOpen() then return end
        EVENT_MANAGER:RegisterForUpdate(CHAT_WATCH, 200, function()
            if CHAT_SYSTEM:IsTextEntryOpen() then return end
            EVENT_MANAGER:UnregisterForUpdate(CHAT_WATCH)
            T.BackToGame(true)   -- the next message may be in the box already
        end)
    end

    -- A helper window of your addon (not its main window) for One window at a time.
    function T.NotMain(win) L:NotMain(win) end

    -- Move my windows: one screen for every Fury window on the game screen, shared by all Fury addons.
    -- See LibFury:AddMover in MoveWindows.lua.
    function T.AddMover(set) L:AddMover(ADDON_NAME, set) end
    function T.StartMoving(back) L:StartMoving(T, back) end
    function T.IsMoving() return L:IsMoving() end
    function T.StopMoving() L:StopMoving() end
    -- A button of this addon's own on the move banner; onClick(button)
    function T.AddMoveButton(text, onClick, tip, width) L:AddMoveButton(ADDON_NAME .. text, text, onClick, tip, width) end
end)

Inner.AddPart(function(T, K)
    local MENU_NAME, GLYPH, MenuOpen, MenuSettings = K.MENU_NAME, K.GLYPH, K.MenuOpen, K.MenuSettings

    if K.cfg.isMenu then
        -- Fury's Command Center is that menu itself, so it lists itself nowhere and draws no
        -- title-bar icons or "isn't installed" panel of its own.
        T.MenuOpen, T.MenuSettings, T.GLYPH, T.NAME = MenuOpen, MenuSettings, GLYPH, MENU_NAME
        function T.TitleIcons() end   -- so a shared window (the settings window) can be made for it too
        return
    end

    -- Fury's Command Center (FurysCommandCenter) lists the installed Fury addons. It is optional:
    --  this addon puts itself on it when it is installed, and nothing here runs when it
    -- is not. The retired Fury's Addons Menu is no longer looked for.
    local MENU_ENTRY = { name = MENU_NAME, glyph = GLYPH, open = MenuOpen, settings = MenuSettings, private = K.PRIVATE or nil }
    L.entries[#L.entries + 1] = MENU_ENTRY
    local host = L:Host()
    if host then host:Register(MENU_ENTRY) end
    T.MENU_NAME = MENU_NAME

    -- The other installed Fury addons as a row of small icons in a window's title bar. Call it after
    -- T.SetTitle. The Command Center draws them when it is installed; without it the library does.
    function T.TitleIcons(win, rightOf, start, reserve)
        T.CommandCenterPanel(win)
        L:MarkMain(MENU_NAME, win)   -- one window at a time (Windows box)
        local menuLib = L:Host()
        local info = win.furyTitle
        if not info then return end
        local opts = {
            skip = MENU_NAME,
            label = info.label,
            version = info.versionLabel,
            rightOf = rightOf,
            reserve = reserve,
            start = start,
        }
        -- Without a host the library draws the same row itself (LibFury:JumpIcons)
        if menuLib then menuLib:TitleIcons(win, opts) else L:JumpIcons(T, win, opts) end
    end
end)
