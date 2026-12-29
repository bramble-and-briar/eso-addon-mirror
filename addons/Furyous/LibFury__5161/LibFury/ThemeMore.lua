-- More from Fury: the other public Fury addons, in the same words everywhere, and what they do together. Shown at
-- the end of a Start here page and of the settings page; the addon you are in is left out.

local L = LibFury
local Inner = L.inner
local Paint = Inner.Paint

local MORE = {
    { global = "FurysAccountSync", name = "Fury's Account Sync", short = "Account Sync",
      about = GetString(SI_LIBFURY_MAKE_YOUR_OTHER_ACCOUNTS_ON_THIS),
      url = "https://www.esoui.com/downloads/info5106.html", page = "accountsync" },
    { global = "FurysArmory", name = "Fury's Armory Toolset", short = "Armory Toolset",
      about = GetString(SI_LIBFURY_MORE_BUILDS_THAN_THE_ARMORY_HAS),
      url = "https://www.esoui.com/downloads/info5236-FurysArmory.html", page = "armory" },
    { global = "FurysCharacterTracker", name = "Fury's Character Toolset", short = "Character Toolset",
      about = GetString(SI_LIBFURY_EVERY_CHARACTER_ON_ONE_BOARD_SKILL),
      url = "https://www.esoui.com/downloads/info5078.html", page = "character" },
    { global = "FurysCommandCenter", name = "Fury's Command Center", short = "Command Center",
      about = GetString(SI_LIBFURY_ONE_SMALL_STRIP_AND_ONE_PAGE),
      url = "https://www.esoui.com/downloads/info5131-FurysCommandCenter.html", page = "commandcenter" },
    { global = "FurysDPSToolset", name = "Fury's DPS Toolset", short = "DPS Toolset",
      about = GetString(SI_LIBFURY_FOR_DAMAGE_DEALERS),
      url = "https://www.esoui.com/downloads/info5271-FurysDPSToolset.html", page = "dps" },
    { global = "FurysGuildToolset", name = "Fury's Guild Toolset", short = "Guild Toolset",
      about = GetString(SI_LIBFURY_AN_OFFICER_S_TOOLKIT_BANK_ALERTS),
      url = "https://www.esoui.com/downloads/info5063.html", page = "guild" },
    { global = "FurysHealerToolset", name = "Fury's Healer Toolset", short = "Healer Toolset",
      about = GetString(SI_LIBFURY_FOR_HEALERS_WHAT_YOU_KEEP_UP),
      url = "https://www.esoui.com/downloads/info5265.html", page = "healer" },
    { global = "FurysInventoryLedger", name = "Fury's Inventory Toolset", short = "Inventory Toolset",
      about = GetString(SI_LIBFURY_EVERY_ITEM_YOU_OWN_IN_ONE),
      url = "https://www.esoui.com/downloads/info5099.html", page = "inventory" },
    { global = "FurysQualityOfLife", name = "Fury's Quality of Life", short = "Quality of Life",
      about = GetString(SI_LIBFURY_SMALL_COMFORTS_FOR_EVERYDAY_PLAY_SELECT),
      url = "https://www.esoui.com/downloads/info5115.html", page = "qol" },
    { global = "FurysTankTools", name = "Fury's Tank Toolset", short = "Tank Toolset",
      about = GetString(SI_LIBFURY_FOR_TANKS_A_WARNING_WHEN_YOUR),
      url = "https://www.esoui.com/downloads/info5134-FurysTankTools.html", page = "tank" },
}

local TOGETHER = {
    { "Fury's Account Sync", "Fury's Armory Toolset", SI_LIBFURY_BT_FA_AS },
    { "Fury's Armory Toolset", "Fury's Quality of Life", SI_LIBFURY_BT_FA_QOL },
    { "Fury's Guild Toolset", "Fury's Quality of Life", SI_LIBFURY_BT_GT_QOL },
    { "Fury's Healer Toolset", "Fury's Tank Toolset", SI_LIBFURY_BT_TT_HT },
    { "Fury's DPS Toolset", "Fury's Tank Toolset", SI_LIBFURY_BT_TT_HT },
    { "Fury's DPS Toolset", "Fury's Healer Toolset", SI_LIBFURY_BT_TT_HT },
    { "Fury's Armory Toolset", "Fury's Inventory Toolset", SI_LIBFURY_BT_FA_IL },
    { "Fury's Armory Toolset", "Fury's Character Toolset", SI_LIBFURY_BT_FA_CT },
    { "Fury's Armory Toolset", "Fury's Healer Toolset", SI_LIBFURY_BT_FA_PULL },
    { "Fury's Armory Toolset", "Fury's Tank Toolset", SI_LIBFURY_BT_FA_PULL },
    { "Fury's Guild Toolset", "Fury's Healer Toolset", SI_LIBFURY_BT_GT_PULL },
    { "Fury's Guild Toolset", "Fury's Tank Toolset", SI_LIBFURY_BT_GT_PULL },
    { "Fury's Armory Toolset", "Fury's DPS Toolset", SI_LIBFURY_BT_FA_PULL },
    { "Fury's DPS Toolset", "Fury's Guild Toolset", SI_LIBFURY_BT_GT_PULL },
}
local HOST_NAME = "Fury's Command Center"
local SITE_URL = "https://toolset.furyous.me/"

Inner.AddPart(function(T, K)
    local MENU_NAME = K.MENU_NAME

    T.MORE_TITLE = GetString(SI_LIBFURY_MORE_FROM_FURY)
    T.MORE_FOOT = GetString(SI_LIBFURY_ALL_FREE_ON_ESOUI_AND_IN)

    -- The other addons: { global, name, short, about, url } each. `global` is the addon's own global
    -- table; Fury's Command Center uses it to tell which ones are installed. Keep it.
    function T.More()
        local list = {}
        for _, entry in ipairs(MORE) do
            if entry.name ~= MENU_NAME then list[#list + 1] = entry end
        end
        return list
    end

    -- Opens the website at this addon's own page; an addon without one gets the home page.
    function T.OpenSite()
        local url = SITE_URL
        for _, entry in ipairs(MORE) do
            if entry.name == MENU_NAME then url = SITE_URL .. "addons/" .. entry.page .. ".html" end
        end
        RequestOpenUnsafeURL(url)
    end

    -- One "Name: what it does" line per addon, then where to get them and the website.
    function T.MoreLines()
        local lines = {}
        for _, entry in ipairs(T.More()) do
            lines[#lines + 1] = entry.name .. ": " .. entry.about
        end
        lines[#lines + 1] = T.MORE_FOOT
        lines[#lines + 1] = GetString(SI_LIBFURY_SITE_LINE)
        return lines
    end

    function T.TogetherLines()
        local rows = {}
        local function Row(name, text)
            local global
            for _, entry in ipairs(MORE) do
                if entry.name == name then global = entry.global end
            end
            local on = global ~= nil and rawget(_G, global) ~= nil
            rows[#rows + 1] = { name = name, line = (on and "|t16:16:EsoUI/Art/Buttons/checkbox_checked.dds|t "
                or "|t16:16:EsoUI/Art/Buttons/checkbox_unchecked.dds|t ") .. "|c" .. T.HEX.VIOLET .. name .. "|r  "
                .. GetString(text) .. (on and "" or ("  |c" .. T.HEX.MUTED .. GetString(SI_LIBFURY_BT_NONE) .. "|r")) }
        end
        for _, pair in ipairs(TOGETHER) do
            if pair[1] == MENU_NAME then
                Row(pair[2], pair[3])
            elseif pair[2] == MENU_NAME then
                Row(pair[1], pair[3])
            end
        end
        if MENU_NAME == HOST_NAME then
            for _, entry in ipairs(MORE) do
                if entry.name ~= HOST_NAME then Row(entry.name, SI_LIBFURY_BT_CC_ADDS) end
            end
        else
            Row(HOST_NAME, SI_LIBFURY_BT_CC_HAS)
        end
        table.sort(rows, function(a, b) return a.name < b.name end)
        local lines = { GetString(SI_LIBFURY_BT_INTRO) }
        for i, row in ipairs(rows) do lines[i + 1] = row.line end
        return lines
    end

    -- Adds the section to the end of a LibAddonMenu options list: the lines, a button for the website, and one
    -- per addon that opens its ESOUI page (the game asks before it opens a web page).
    function T.MoreOptions(options)
        options[#options + 1] = { type = "header", name = GetString(SI_LIBFURY_BT_TITLE) }
        -- read when the page is drawn: by then every addon has loaded
        options[#options + 1] = { type = "description", text = function() return table.concat(T.TogetherLines(), "\n") end }
        options[#options + 1] = { type = "header", name = T.MORE_TITLE }
        options[#options + 1] = { type = "description", text = table.concat(T.MoreLines(), "\n") }
        options[#options + 1] = { type = "button", name = GetString(SI_LIBFURY_SITE), func = T.OpenSite,
            tooltip = GetString(SI_LIBFURY_SITE_TIP) }
        for _, entry in ipairs(T.More()) do
            local function Open() RequestOpenUnsafeURL(entry.url) end
            options[#options + 1] = { type = "button", name = entry.short, width = "half", func = Open,
                tooltip = string.format(GetString(SI_LIBFURY_OPENS_THE_ESOUI_PAGE_OF_ADDON), entry.name) }
        end
    end
end)

Inner.AddPart(function(T)
    -- Start here page: a window (from the addon's StartHere.xml) with numbered sections.
    -- sections = { { title = "1. ...", lines = { "...", "..." } }, ... }
    function T.FillStartPage(win, intro, sections)
        local child = win:GetNamedChild("Body"):GetNamedChild("ScrollChild")
        local width = win:GetWidth() - 64
        local prefix = win:GetName() .. "Line"
        local index, previous = 0, nil
        local function Add(text, font, color, gap)
            index = index + 1
            local label = WINDOW_MANAGER:GetControlByName(prefix .. index) or WINDOW_MANAGER:CreateControl(prefix .. index, child, CT_LABEL)
            label:SetWidth(width)
            label:SetFont(font)
            Paint(label, color)
            label:SetText(text)
            label:ClearAnchors()
            if previous then
                label:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, gap)
            else
                label:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
            end
            previous = label
        end
        if intro then Add(intro, T.Font(L.FONT_18), T.SUB, 0) end
        for _, section in ipairs(sections) do
            Add(section.title, T.FONT_SECTION, T.BLUE, previous and 16 or 0)
            for _, line in ipairs(section.lines) do
                Add(line, T.Font(L.FONT_18), T.TEXT, 6)
            end
        end
        Add(T.MORE_TITLE, T.FONT_SECTION, T.BLUE, 16)
        for _, line in ipairs(T.MoreLines()) do
            Add(line, T.Font(L.FONT_18), T.SUB, 6)
        end
    end

    -- Opens a Start here page. The first time, it is painted, filled and registered so Esc closes it.
    function T.StartPage(win, intro, sections)
        if not win.furyReady then
            win.furyReady = true
            L:NotMain(win)   -- a guide is a helper window (One window at a time)
            T.Window(win)
            T.CloseTip(win:GetNamedChild("Close"))
            T.FillStartPage(win, intro, sections)
            SCENE_MANAGER:RegisterTopLevel(win, false)
        end
        SCENE_MANAGER:ShowTopLevel(win)
    end
end)
