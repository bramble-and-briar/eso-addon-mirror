-- Fury's Quality of Life - settings page (Settings > Addons > Fury's Quality of Life)
-- Each feature sits in its own box that opens and closes (see Boxes). 1.0.22: the same list
-- also fills the main window (/qol), so both always hold the same settings.

local QOL = FurysQualityOfLife

local panel
QOL.walkSwitches = {}

-- 1.0.49: the features in five groups, on this page, in the main window's menu and in the Start
-- here guide. Inside a group the boxes are sorted A to Z by the shared code. A feature that is
-- in no list lands in the last group.
QOL.GROUPS = {
    { name = "Combat", "Combat log", "Crux counter", "Quickslot picker", "Resource bars", "Skill bars", "Stack tracker", "Who pulled" },
    { name = "Gear and bags", "Armor lock", "Armory style", "Auto confirm", "Containers", "Deconstruct", "Gear check", "Refine all", "Stickerbook bind" },
    { name = "Groups and dungeons", "Auto invite", "Chest and heavy sack", "Cloudrest bar swap", "Dismiss pets and companions", "Dungeon A to Z", "Group @names", "Group companions", "Group frames", "Group notifications", "Queue alert", "Quest tracker in trials", "Stickerbook queue", "Travel to group leader" },
    { name = "Upkeep", "Auto charge weapons", "Auto repair", "Food", "Research reminder", "Riding reminder" },
    { name = "World and game", "Chat windows", "Close books", "Close motif books", "Companion rapport", "Fishing", "Friends notification", "Hidden game settings", "Leads", "Mail notifications", "Side panel", "Skip the first dialog", "Sneak auto loot", "Survey maps", "Tome challenges", "Wayshrine confirmation" },
}

-- Puts the features under their group headings. What comes before the first feature stays on top;
-- a header with fixed = true and everything after it stays at the end, under "About".
local function Grouped(options)
    local top, parts, tail = {}, {}, {}
    local current, inTail = nil, false
    for _, option in ipairs(options) do
        if option.type == "header" and not option.sub then
            if option.fixed then inTail = true end
            if not inTail then
                current = { name = option.name }
                parts[#parts + 1] = current
            end
        end
        if inTail then
            tail[#tail + 1] = option
        elseif current then
            current[#current + 1] = option
        else
            top[#top + 1] = option
        end
    end
    local groupOf = {}
    for index, group in ipairs(QOL.GROUPS) do
        for _, name in ipairs(group) do groupOf[name] = index end
    end
    local out = top
    for index, group in ipairs(QOL.GROUPS) do
        -- 2026.12.12.13: a name, so the Jump to links can scroll the page to it
        out[#out + 1] = { type = "header", name = group.name, group = true, reference = "FurysQualityOfLife_Group" .. index }
        for _, part in ipairs(parts) do
            if (groupOf[part.name] or #QOL.GROUPS) == index then
                for _, option in ipairs(part) do out[#out + 1] = option end
            end
        end
    end
    if #tail > 0 then   -- 2026.12.08.19: credits moved to the ESOUI page, so nothing is fixed now
        out[#out + 1] = { type = "header", name = "About", group = true }
        for _, option in ipairs(tail) do out[#out + 1] = option end
    end
    return out
end

-- 2026.12.12.13: the "Jump to" row at the top of this page: one link per group. A click scrolls the
-- page so that group's heading sits at the top. Each group heading gets a "Back to top" link.
local function ScrollTo(control)
    if panel and panel.container and control then ZO_Scroll_ScrollControlToTop(panel.container, control) end
end

local function TextLink(parent, text, tip, onClick)
    local T = QOL.Theme
    local link = WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON)
    link:SetFont(T.FONT_BODY)
    link:SetText(text)
    link:SetNormalFontColor(T.VIOLET:UnpackRGBA())
    link:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
    link:SetClickSound("Click")
    link:SetDimensions(link:GetLabelControl():GetTextDimensions())
    link:SetHandler("OnClicked", onClick)
    T.Tip(link, tip)
    return link
end

local function JumpRow(control)
    local T = QOL.Theme
    local width = control:GetWidth()
    if width < 100 then width = 510 end   -- LibAddonMenu's full-width row
    local label = WINDOW_MANAGER:CreateControl(nil, control, CT_LABEL)
    label:SetFont(T.FONT_BODY)
    label:SetColor(T.SUB:UnpackRGBA())
    label:SetText("Jump to:")
    label:SetAnchor(TOPLEFT, control, TOPLEFT, 0, 4)
    local x, y, gap = label:GetTextWidth() + 12, 4, 18
    for index, group in ipairs(QOL.GROUPS) do
        local link = TextLink(control, group.name,
            "Scrolls this page to the " .. group.name .. " group.",
            function() ScrollTo(_G["FurysQualityOfLife_Group" .. index]) end)
        local w, h = link:GetDimensions()
        if x + w > width and x > 0 then x, y = 0, y + h + 4 end
        link:SetAnchor(TOPLEFT, control, TOPLEFT, x, y)
        x = x + w + gap
    end
end

local function BackToTopLinks()
    for index = 1, #QOL.GROUPS do
        local header = _G["FurysQualityOfLife_Group" .. index]
        if header and not header.furyTop then
            header.furyTop = TextLink(header, "Back to top", "Scrolls this page back to the top.",
                function() ZO_Scroll_ResetToTop(panel.container) end)
            header.furyTop:SetFont(QOL.Theme.FONT_SMALL)
            header.furyTop:SetDimensions(header.furyTop:GetLabelControl():GetTextDimensions())
            header.furyTop:SetNormalFontColor(QOL.Theme.SUB:UnpackRGBA())
            header.furyTop:SetAnchor(BOTTOMRIGHT, header, BOTTOMRIGHT, 0, -2)
        end
    end
end

-- One on/off switch bound to a saved field.
-- 2026.12.16.05: an Armory style switch is greyed out while Fury's Armory Toolset has taken it over
local function Moved(option)
    option.disabled = function() return QOL.ArmoryMoved() end
    return option
end

-- 2026.12.17.01: the trait names for Traits to keep, A-Z in the game's language
local function TraitChoices()
    local names = {}
    for i, key in ipairs(QOL.TraitKeys()) do names[i] = QOL.TraitName(key) end
    return names
end

local function Switch(field, name, tooltip, refresh)
    local function Get() return QOL.SV()[field] end
    local function Set(value)
        QOL.SV()[field] = value
        if refresh then refresh() end
    end
    -- every switch starts turned off (1.0.27: the @name switches too, again)
    local option = { type = "checkbox", name = name, tooltip = tooltip, getFunc = Get, setFunc = Set, default = false }
    QOL.walkSwitches[field] = option   -- 1.0.49: the Start here guide shows some of these by field
    return option
end

-- 2026.12.12.01: the side panel's "which banker" (and so on) lists.
function QOL.AssistantSetting(key, title)
    local kind
    for _, k in ipairs(QOL.ASSISTANTS) do
        if k.key == key then kind = k end
    end
    local list = QOL.assistantChoices[kind.key]
    local field = "panel_" .. key
    return { type = "dropdown", name = title,
        tooltip = "Which " .. zo_strlower(title) .. " the side panel's Assistant menu summons. Only the ones you own are listed; with one or none, there is nothing to pick.",
        choices = list.names, choicesValues = list.values,
        reference = "FurysQualityOfLife_Assist_" .. key,
        disabled = function() return #list.values <= 2 end,
        getFunc = function() return QOL.SV()[field] or 0 end,
        setFunc = function(value) QOL.SV()[field] = value; QOL.RefreshSidePanel() end,
        default = 0 }
end

local function GetSound() return QOL.SV().fishSound end
local function SetSound(value) QOL.SV().fishSound = value end

local function GetQueueSound() return QOL.SV().queueSound end
local function SetQueueSound(value) QOL.SV().queueSound = value end

local function GetQuality() return QOL.SV().maxQuality end
local function SetQuality(value) QOL.SV().maxQuality = value end

-- 2026.12.13.01: a screen tick for Select all; these start ticked (the buttons showed on every
-- screen before), so unlike Switch their default is on.
local function ScreenTick(field, name, tooltip)
    return { type = "checkbox", name = name, tooltip = tooltip, default = true,
        getFunc = function() return QOL.SV()[field] ~= false end,
        setFunc = function(value) QOL.SV()[field] = value; QOL.RefreshSelectAll() end }
end

-- 2026.12.13.04: a check for auto refine; these start on (the careful choice), so their default is on.
local function CheckOn(field, name, tooltip)
    return { type = "checkbox", name = name, tooltip = tooltip, default = true,
        disabled = function() return not QOL.SV().autoRefine end,
        getFunc = function() return QOL.SV()[field] ~= false end,
        setFunc = function(value) QOL.SV()[field] = value end }
end

-- 2026.12.13.05: the same for auto deconstruct
local function DeconCheck(field, name, tooltip)
    return { type = "checkbox", name = name, tooltip = tooltip, default = true,
        disabled = function() return not QOL.SV().autoDecon end,
        getFunc = function() return QOL.SV()[field] ~= false end,
        setFunc = function(value) QOL.SV()[field] = value end }
end

-- 2026.12.13.01: best quality for jewelry and glyphs; until set they follow armor and weapons.
local function QualityDrop(name, kind, field, tooltip, names)
    return { type = "dropdown", name = name, tooltip = tooltip,
        choices = { names[1] .. " (white)", names[2] .. " (green)", names[3] .. " (blue)", names[4] .. " (purple)", names[5] .. " (gold)" },
        choicesValues = { 1, 2, 3, 4, 5 },
        getFunc = function() return QOL.BestQuality(kind) end,
        setFunc = function(value) QOL.SV()[field] = value end,
        default = ITEM_FUNCTIONAL_QUALITY_ARCANE }
end

-- 1.0.21: "On" when any of these switches is on, "Off" when none is. Shown beside each box's name
-- on this page and in the settings window's menu.
local function On(...)
    local fields = { ... }
    return function()
        for _, field in ipairs(fields) do
            if QOL.SV()[field] then return true end
        end
        return false
    end
end

-- Every feature sits in its own box that opens and closes. 1.0.17: done by the shared file
-- (LibFury, T.Boxes), which also sorts the boxes A to Z.
local function Boxes(options)
    return QOL.Theme.Boxes(options)
end

function QOL.InitSettings()
    local LAM = LibAddonMenu2

    panel = LAM:RegisterAddonPanel("FurysQualityOfLife_Settings", {
        type = "panel",
        name = QOL.title,
        displayName = "|cA08CFF" .. QOL.title .. "|r",
        author = "Furyous",
        version = QOL.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })

    -- 2026.12.11.06: the Chat windows lists read your chat tabs again each time this page opens,
    -- so a tab you just made shows without a reload.
    CALLBACK_MANAGER:RegisterCallback("LAM-BeforePanelControlsCreated", function(opened)
        if opened == panel then
            QOL.FillChatTabChoices()
            QOL.FillAssistantChoices()
        end
    end)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(created)
        if created == panel then BackToTopLinks() end
    end)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(opened)
        if opened ~= panel then return end
        QOL.FillChatTabChoices()
        QOL.FillAssistantChoices()
        for _, kind in ipairs(QOL.ASSISTANTS) do
            local drop = _G["FurysQualityOfLife_Assist_" .. kind.key]
            if drop then
                drop:UpdateChoices()
                drop:UpdateValue()
                drop:UpdateDisabled()
            end
        end
        for slot = 1, 3 do
            local drop = _G["FurysQualityOfLife_ChatWin" .. slot]   -- made with the page's controls
            if drop then
                drop:UpdateChoices()
                drop:UpdateValue()
            end
        end
    end)

    local names = QOL.QUALITY_NAMES
    local soundNames, soundKeys = {}, {}
    for index, choice in ipairs(QOL.ALERT_SOUNDS) do
        soundKeys[index], soundNames[index] = choice[1], choice[2]
    end
    local stackSoundNames, stackSoundKeys = {}, {}
    for index, choice in ipairs(QOL.STACK_SOUNDS) do
        stackSoundKeys[index], stackSoundNames[index] = choice[1], choice[2]
    end
    local options = {
        { type = "description",
          text = "Small comforts for everyday play. /fqol opens the main window. Everything starts turned off: turn on what you want below. " ..
                 "New here? Start here walks you through the features, one step at a time." },
        { type = "button", name = "Start here", width = "half",
          tooltip = "A short guide through the first setup: every feature with its main switch.\n(also /fqol start)",
          func = function() QOL.ShowWalkthrough() end },
        { type = "button", name = "Open the main window", width = "half",
          tooltip = "Opens Quality of Life's main window (/fqol): pick a feature on the left to see what it does, with its settings right under it. It changes the same settings as this page.",
          func = function() QOL.settingsWindow:Show() end },
        { type = "button", name = "Move my windows", width = "half",
          tooltip = "Closes the settings and shows every Quality of Life window you have turned on (action bar, group frames, companions, resource bars, side panel, stack tracker, LOG marker, survey list, quickslot picker), unlocked, so you can place them against each other. The game's prompts (ready checks, votes, invites, revive), revive bar and death panel show as boxes you can drag too. So do the game's own windows from its Edit HUD (compass, quest tracker, buffs, synergy and more): a drop saves through the game's own Edit HUD, right-click puts one back. Windows of your other Fury addons (like Tank Toolset) unlock with them. Game windows on the banner shows or hides the game's boxes. Click Done or press Esc when you are done: they lock where they are and these settings open again.\n(also /fqol move)",
          func = function() QOL.StartMoving() end },
        { type = "button", name = "Reset places", width = "half",
          tooltip = "Puts every Quality of Life window back where it first was, and the game's prompts, revive bar and death panel back where the game had them. Asks first.",
          func = function() QOL.ResetPlaces() end },
        { type = "custom", width = "full", minHeight = 30, createFunc = JumpRow },   -- 2026.12.12.13

        { type = "header", name = "Deconstruct", state = On("selectAll", "autoDecon") },
        { type = "description",
          text = "Adds a Select all button next to the big item slot on every deconstruct screen. One click puts every item of the list you are " ..
                 "looking at into the slot, up to the 100 the game takes at a time. It only selects: nothing is " ..
                 "deconstructed until you press the Deconstruct key yourself. Items you locked, and items your item saver " ..
                 "addon protects, are never selected." },
        Switch("selectAll", "Select all and Select none buttons",
            "Shows the Select all button, and Select none under it, on every deconstruct screen: the Deconstruct tab of blacksmithing, clothing, woodworking and jewelry stations, the Extraction tab of enchanting tables, and the deconstruct-anything screen of Giladil the Ragpicker.", QOL.RefreshSelectAll),
        Switch("keepFilled", "Keep the slot filled",
            "After you click Select all, each deconstruct is followed by the next batch, so you only press the Deconstruct key until the list is empty. It stops when you click Select none or leave the station. The same items are left out as with Select all."),

        { type = "description", title = "Show the buttons at",
          text = "Untick a screen to hide Select all and Select none there; auto deconstruct also skips it. All start ticked." },
        ScreenTick("atBlacksmith", "Blacksmithing", "Select all and Select none on the Deconstruct tab of blacksmithing stations."),
        ScreenTick("atClothier", "Clothing", "Select all and Select none on the Deconstruct tab of clothing stations."),
        ScreenTick("atWoodworking", "Woodworking", "Select all and Select none on the Deconstruct tab of woodworking stations."),
        ScreenTick("atJewelry", "Jewelry", "Select all and Select none on the Deconstruct tab of jewelry stations."),
        ScreenTick("atEnchanting", "Enchanting", "Select all and Select none on the Extraction tab of enchanting tables."),
        ScreenTick("atAssistant", "Deconstruction assistant", "Select all and Select none on the deconstruct-anything screen of Giladil the Ragpicker."),
        Switch("listSelected", "List what was selected in chat",
            "After Select all, chat lines with a link of each item that went into the slot, so you can check them before you press the key."),

        { type = "description", title = "What Select all may pick up",
          text = "Plain gear and glyphs are always picked up. Each switch below adds one more kind of item. " ..
                 "Leave a switch off to keep those items out; you can still add any of them by hand." },
        Switch("takeSets", "Set items",
            "Off: gear that belongs to an item set is left out. On: set gear is picked up like any other gear."),
        Switch("takeUncollected", "Set pieces you have not collected yet",
            "Only matters when Set items is on. Off: a set piece that is not in your Set Collection yet is left out, so you can bind it first. On: it is picked up (deconstructing it also adds it to your collection)."),
        Switch("takeResearch", "Gear with a trait you can still research",
            "Off: gear whose trait this character has not researched yet is left out, so you can research it. On: it is picked up."),
        Switch("takeCrafted", "Crafted gear",
            "Off: gear made by a player is left out. On: it is picked up. Glyphs are not affected."),
        Switch("takeArmory", "Gear in an Armory build",
            "Off: gear saved in one of your Armory builds is left out. On: it is picked up (the game still warns you before it is deconstructed)."),

        { type = "description", title = "Also leave out",
          text = "Each switch keeps one more kind of item out of the slot. All start off, so Select all works as before." },
        Switch("skipTradeable", "Gear you can still trade with your group",
            "On: bind-on-pickup gear that you can still trade to the group you looted it with is left out, so you can give it away first."),
        Switch("skipBound", "Bound gear",
            "On: gear bound to you (picked up or equipped) is left out."),
        Switch("skipRetraited", "Retraited gear",
            "On: gear whose trait was changed at a retrait station is left out."),
        Switch("skipReconstructed", "Reconstructed gear",
            "On: gear made at a reconstruction station is left out."),
        -- 2026.12.17.01: Traits to keep (took over the Intricate gear and Ornate gear switches)
        { type = "dropdown", name = "Traits to keep", multiSelect = true,
          multiSelectTextFormatter = "<<1[$d trait/$d traits]>>", multiSelectNoSelectionText = "None",
          tooltip = "Tick every trait you want to keep: gear with a ticked trait is left out, by Select all and by auto deconstruct. Click a trait to tick or untick it. Right-click the list to tick all or clear all. Armor, weapons and jewelry with the same trait name count as one. Glyphs have no trait. Nothing is ticked to begin with.",
          choices = TraitChoices(), choicesValues = QOL.TraitKeys(),
          getFunc = function()
              local picked = {}
              for _, key in ipairs(QOL.TraitKeys()) do
                  if QOL.SV().keepTraits and QOL.SV().keepTraits[key] then picked[#picked + 1] = key end
              end
              return picked
          end,
          setFunc = function(picked)
              local keep = {}
              for _, key in ipairs(picked or {}) do keep[key] = true end
              QOL.SV().keepTraits = keep
          end,
          default = {} },

        { type = "description", title = "Best quality to pick up",
          text = "Anything better is left out. Jewelry and glyphs follow armor and weapons until you set them." },
        { type = "dropdown", name = "Armor and weapons",
          tooltip = "Armor and weapons better than this are left out. Starts at Superior (blue), so Epic and Legendary items are never selected until you raise it. Jewelry and glyphs follow this until you set them below.",
          choices = { names[1] .. " (white)", names[2] .. " (green)", names[3] .. " (blue)", names[4] .. " (purple)", names[5] .. " (gold)" },
          choicesValues = { 1, 2, 3, 4, 5 },
          getFunc = GetQuality, setFunc = SetQuality,
          default = ITEM_FUNCTIONAL_QUALITY_ARCANE },
        QualityDrop("Jewelry", "jewelry", "maxQualityJewelry",
            "Rings and necklaces better than this are left out. Follows armor and weapons until you set it.", names),
        QualityDrop("Glyphs", "glyph", "maxQualityGlyphs",
            "Glyphs better than this are left out at the enchanting table and the deconstruction assistant. Follows armor and weapons until you set it.", names),

        -- 2026.12.13.05: auto deconstruct
        { type = "description", title = "Auto deconstruct",
          text = "When you open a deconstruct screen ticked above, everything Select all would pick from your bag is deconstructed for you, " ..
                 "a batch at a time, and a chat line says what went. Same leave-outs and locks as Select all. Deconstructing can't be undone, " ..
                 "so the checks below start on. Every visit ends with a chat line saying whether it ran, and if not, why. A writ for that craft always goes first: while it still has items to make, it waits at the station. " ..
                 "If you have an addon that does this, turn it off so they don't conflict." },
        Switch("autoDecon", "Deconstruct by itself when I open a station",
            "Deconstructs at a station, enchanting table or deconstruction assistant you open yourself. Nothing happens anywhere else. Stops when you leave.", QOL.RefreshAutoDecon),
        DeconCheck("deconAsk", "Ask me first with a pop-up",
            "A pop-up lists every item by name, with its type, trait and set. Hover one for its tooltip, untick any you want to keep, then Deconstruct or Not now. Not now leaves everything as it is."),
        { type = "dropdown", name = "Best quality for auto",
          tooltip = "Auto deconstruct leaves out anything better than this, even when Select all's own quality is higher. Starts at Fine (green). It never goes above Select all's best quality.",
          choices = { names[1] .. " (white)", names[2] .. " (green)", names[3] .. " (blue)", names[4] .. " (purple)", names[5] .. " (gold)" },
          choicesValues = { 1, 2, 3, 4, 5 },
          disabled = function() return not QOL.SV().autoDecon end,
          getFunc = function() return QOL.SV().autoDeconQuality or ITEM_FUNCTIONAL_QUALITY_MAGIC end,
          setFunc = function(value) QOL.SV().autoDeconQuality = value end,
          default = ITEM_FUNCTIONAL_QUALITY_MAGIC },
        DeconCheck("deconSkipCrafted", "Leave out gear crafted by a player",
            "Crafted gear is never auto deconstructed, even when Select all is allowed to take it, so items made for a writ survive until you hand them in."),
        { type = "checkbox", name = "Also deconstruct from my bank", default = false,
          tooltip = "Off: only your bag. On: items in your bank (and ESO Plus bank) that pass the same checks are deconstructed too.",
          disabled = function() return not QOL.SV().autoDecon end,
          getFunc = function() return QOL.SV().deconBank end,
          setFunc = function(value) QOL.SV().deconBank = value end },
        DeconCheck("deconNeedMeticulous", "Only with Meticulous Disassembly maxed",
            "Waits unless Meticulous Disassembly (Champion, Craft) has all its points, so you get the extra materials."),
        DeconCheck("deconNeedExtraction", "Only with the extraction passive maxed",
            "Waits unless that craft's extraction passive is at its last rank, for the best chance of improvement materials. Runestone Extraction at enchanting tables; at a deconstruction assistant each item is checked against its own craft."),
        DeconCheck("deconNeedRoom", "Only when my bag has room",
            "Waits when your bag has fewer than 5 free slots. With ESO Plus materials go to the craft bag, so this check is skipped."),
        QOL.Theme.ChatLines("decon", "Auto deconstruct's lines, one per visit: green when it ran (minor), yellow while it waits (minor), red when it didn't run and why. Red is important when it needs you (bag too full, station stuck), minor when your own setting or choice stopped it (passive not maxed, Not now, you left)."),

        -- 2026.12.13.03: Refine all has its own box (it got lost among the deconstruct settings)
        { type = "header", name = "Refine all", state = On("refineAll", "autoRefine") },
        { type = "description",
          text = "Adds a Refine all button on the Refine tab of blacksmithing, clothing, woodworking and jewelry stations. " ..
                 "One click puts every raw material you have 10 or more of into the slot, so one press of Refine does them all. " ..
                 "Nothing is refined until you press Refine yourself. Items you locked are left out." },
        Switch("refineAll", "Refine all and Select none buttons",
            "Shows the Refine all button, and Select none under it, on the Refine tab of every smithing station.", QOL.RefreshSelectAll),

        { type = "description", title = "Auto refine",
          text = "When you open a blacksmithing, clothing, woodworking or jewelry station, the raw materials of that craft are refined for you, " ..
                 "a batch at a time, and a chat line says what was refined. Items you locked are left out. Every visit ends with a chat line saying whether it ran, and if not, why. A writ for that craft always goes first: while it still has items to make, it waits at the station. " ..
                 "If you have an addon that does this, turn it off so they don't conflict." },
        Switch("autoRefine", "Refine by itself when I open a station",
            "Refines the raw materials in your bag and craft bag when you open a smithing station yourself. Nothing happens anywhere else. Stops when you leave the station.", QOL.RefreshAutoRefine),
        CheckOn("refineNeedMeticulous", "Only with Meticulous Disassembly maxed",
            "Waits unless Meticulous Disassembly (Champion, Craft) has all its points, so you get the extra materials."),
        CheckOn("refineNeedExtraction", "Only with the extraction passive maxed",
            "Waits unless that craft's extraction passive (Metallurgy, Unraveling, Wood Graining or the jewelry one) is at its last rank."),
        CheckOn("refineNeedRoom", "Only when my bag has room",
            "Waits when your bag has fewer than 5 free slots. With ESO Plus refined materials go to the craft bag, so this check is skipped."),
        { type = "checkbox", name = "Leave out jewelry grains", default = false,
          tooltip = "Terne, Iridium, Zircon and Chromium grains (the coloured raw jewelry materials) are left for you to refine by hand.",
          disabled = function() return not QOL.SV().autoRefine end,
          getFunc = function() return QOL.SV().refineSkipGrains end,
          setFunc = function(value) QOL.SV().refineSkipGrains = value end },
        QOL.Theme.ChatLines("refine", "Auto refine's lines, one per visit: green when it ran (minor), yellow while it waits (minor), red when it didn't run and why. Red is important when it needs you (bag too full, station stuck), minor when your own setting or choice stopped it (passive not maxed, Not now, you left)."),

        { type = "header", name = "Fishing", state = On("fishAlert", "fishBait", "fishBagWarn", "fishRare", "filletButton", "autoFillet") },
        Switch("fishAlert", "Bite alert",
            "Plays a sound and flashes \"Fish on the line!\" across the screen the moment a fish bites. You still reel in yourself.", QOL.RefreshFishing),
        { type = "dropdown", name = "Bite alert sound",
          tooltip = "The sound the bite alert plays. Pick No sound for the flash alone.",
          choices = soundNames, choicesValues = soundKeys,
          getFunc = GetSound, setFunc = SetSound,
          default = "DUEL_START" },
        { type = "button", name = "Try the alert",
          tooltip = "Plays the sound and shows the flash once, so you know what a bite looks and sounds like. Close the settings to see the flash on the game world.",
          func = QOL.FishAlert },
        Switch("fishBait", "Choose the right bait",
            "When you look at a fishing hole, the bait that fits its water is chosen: foul, river, lake or salt water. If you carry both baits for that water, the one you have the most of is used; with neither, Simple Bait. A bait you pick by hand afterwards stays until you look away. Needs the game in English.", QOL.RefreshFishing),
        Switch("fishBagWarn", "Bag nearly full warning",
            "When a fish bites and your bag has 5 free slots or fewer, a chat line and a short sound say so. Said once, and again only after the bag had room in between.", QOL.RefreshFishing),
        Switch("fishRare", "Rare fish callout",
            "When a rare fish (the kind the fishing achievements count) lands in your bag, its name flashes across the screen with the bite alert sound, and a chat line links it.", QOL.RefreshFishing),
        Switch("filletButton", "Fillet all button",
            "Shows Fillet all under your weapons, on the left of the inventory screen. The number on it says how many fish are in your bag. Press it again to stop.", QOL.RefreshOpenAllButtons),
        Switch("autoFillet", "Auto fillet",
            "Fillets each fish as it lands in your bag, no button needed. Waits until you stop fishing and are out of combat, and stops at the free bag slots set in Containers. Works with or without the button.", QOL.RefreshAutoFillet),
        { type = "button", name = "Fillet all",
          tooltip = "Fillets every fish in your bag now. Also /fqol fillet, and a key you can bind.",
          func = function() QOL.FilletAll() end },
        QOL.Theme.ChatLines("fishing"),

        { type = "header", name = "Queue alert", state = On("queueAlert", "queueAccept") },
        Switch("queueAlert", "Alert when a queue is ready",
            "Plays a sound and flashes \"Your queue is ready!\" across the screen when the dungeon finder, a battleground queue or another group finder queue asks if you are ready. You still accept it yourself, unless Accept the ready check is on.", QOL.RefreshQueueAlert),
        { type = "dropdown", name = "Queue alert sound",
          tooltip = "The sound the queue alert plays. Pick No sound for the flash alone.",
          choices = soundNames, choicesValues = soundKeys,
          getFunc = GetQueueSound, setFunc = SetQueueSound,
          default = "DUEL_START" },
        { type = "button", name = "Try the queue alert",
          tooltip = "Plays the sound and shows the flash once. Close the settings to see the flash on the game world.",
          func = QOL.QueueAlert },
        Switch("queueAccept", "Accept the ready check for me",
            "When the dungeon finder, a battleground queue or another group finder queue asks if you are ready, it is accepted for you after the wait below. Decline it yourself in that time to stay out. It waits while you are in combat, and a chat line says when it accepted. Works with or without the alert. If any other addons have an auto accept turned on, turn it off there so only one of them accepts.", QOL.RefreshQueueAccept),
        { type = "slider", name = "Wait before accepting",
          tooltip = "How many seconds to wait before accepting, so you can decline it yourself first. 0 accepts at once.",
          min = 0, max = 10, step = 1,
          getFunc = function() return QOL.SV().queueAcceptDelay end,
          setFunc = function(value) QOL.SV().queueAcceptDelay = value end,
          disabled = function() return not QOL.SV().queueAccept end,
          default = 3 },
        QOL.Theme.ChatLines("queue"),

        { type = "header", name = "Armor lock", state = On("lockButtons") },
        { type = "description",
          text = "Puts the game's own lock on every piece of gear this character has on, both weapon bars included. A locked " ..
                 "item can't be deconstructed, sold, traded or destroyed, and Select all never picks it up. It locks what is " ..
                 "worn right now, so click it again after you change gear." },
        Switch("lockButtons", "Buttons on the inventory screen",
            "Shows Lock worn gear and Unlock worn gear under your weapons, on the left of the inventory screen.", QOL.RefreshLockButtons),
        { type = "button", name = "Lock what I'm wearing", width = "half",
          tooltip = "Locks every item this character has equipped right now. Also /fqol lock, and a key you can bind.",
          func = QOL.LockWorn },
        { type = "button", name = "Unlock what I'm wearing", width = "half",
          tooltip = "Takes the lock off every item this character has equipped right now. Also /fqol unlock, and a key you can bind.",
          func = QOL.UnlockWorn },

        { type = "header", name = "Dungeon A to Z", state = On("dungeonSort", "dungeonDlcGold", "dungeonDaily") },
        Switch("dungeonSort", "Dungeons in A to Z order",
            "Puts the normal and veteran dungeon lists of the Dungeon Finder (Group menu) in A to Z order, by the game's own names, so it works in every game language. Random dungeon stays at the top. Off: the game's own order.", QOL.RefreshDungeons),
        Switch("dungeonDlcGold", "DLC dungeons in gold",
            "Shows dungeons that come with a DLC or chapter in gold, so they stand out from base game dungeons. Dungeons you can't enter yet keep the game's grey.", QOL.RefreshDungeons),
        Switch("dungeonDaily", "Mark today's pledges",
            "Adds \"(daily)\" after today's three Undaunted pledges in the dungeon lists, so you can see them before you pick them up. The pledges follow a fixed order, so no quest is needed. Also /fqol pledges for today's and tomorrow's. English dungeon names. If another addon of yours marks today's pledges, turn that off so they don't conflict.", QOL.RefreshDungeons),

        -- 2026.12.08.11: idea from Dungeon Queue 4 Stickerbook (Stickerbook.lua)
        { type = "header", name = "Stickerbook queue", state = On("stickerQueue") },
        { type = "description",
          text = "A Stickerbook queue drop-down beside the filter of the Dungeon Finder's dungeon list (Specific Dungeon). Pick one or more lists and the dungeons they cover get ticked: " ..
                 "missing set pieces (normal), missing monster helms (veteran), dungeon quests not done (normal or veteran), or today's pledges (normal or veteran). You press Join yourself. " ..
                 "It reads the game's own Set Collection, finished quests, so new dungeons count without an update. Today's pledges come from the pledge calendar (see Mark today's pledges under Dungeon A to Z)." },
        Switch("stickerQueue", "Stickerbook queue drop-down",
            "Shows the Stickerbook queue drop-down in the Dungeon Finder. Picking a list only ticks dungeons; it never joins the queue for you.", QOL.RefreshStickerbook),
        { type = "description", title = "Other addons", text = "If another addon of yours ticks dungeons in the Dungeon Finder, turn that off so they don't conflict." },

        -- 2026.12.08.11: idea from AdvancedLockWeaponSwap (CloudrestSwap.lua)
        { type = "header", name = "Cloudrest bar swap", state = On("cloudrestSwap") },
        { type = "description",
          text = "In Cloudrest, Voltaic Overload hurts you each time you swap bars while it lasts. When it lands, swap once to your less important bar. " ..
                 "After that one swap, the bar swap is locked until Voltaic Overload ends, so a second swap by habit can't happen. Only inside Cloudrest." },
        Switch("cloudrestSwap", "Lock the bar swap after one swap during Voltaic Overload",
            "Inside Cloudrest only: after your first bar swap while Voltaic Overload is on you, the swap key does nothing until it ends. The game's swap button shows it locked.", QOL.RefreshCloudrestSwap),
        { type = "description", title = "Other addons", text = "If another addon of yours locks the bar swap, turn that off so they don't conflict." },

        { type = "header", name = "Combat log", state = On("logDungeons", "logTrials", "logArenas", "logEndless", "logHouses", "logBGs", "logCyrodiil", "logIC", "logMarker") },
        { type = "description",
          text = "The game's own combat log (/encounterlog) writes every hit, heal and buff of a fight to Documents\\Elder Scrolls Online\\live\\Logs\\Encounter.log, " ..
                 "for combat log websites. Pick the places below: it turns the log on when you arrive and off again when you leave " ..
                 "(only a log this addon started; one you started yourself is left alone). The file grows fast, hundreds of MB over an evening of trials, so delete old logs now and then." },
        { type = "header", name = "When it logs", sub = true },
        Switch("logDungeons", "Log in group dungeons", "Turns the combat log on in group dungeons. Pick normal, veteran or both below.", QOL.RefreshCombatLog),
        { type = "dropdown", name = "   Dungeons: normal or veteran",
          tooltip = "Only matters when the switch above is on. Normal and veteran: the log turns on in both. Veteran only, or normal only: just that one.",
          choices = { "Normal and veteran", "Veteran only", "Normal only" }, choicesValues = { "both", "vet", "normal" },
          getFunc = function() return QOL.SV().logDungeonsMode end,
          setFunc = function(value) QOL.SV().logDungeonsMode = value end,
          default = "both" },
        Switch("logTrials", "Log in trials", "Turns the combat log on in trials. Pick normal, veteran or both below.", QOL.RefreshCombatLog),
        { type = "dropdown", name = "   Trials: normal or veteran",
          tooltip = "Only matters when the switch above is on. Normal and veteran: the log turns on in both. Veteran only, or normal only: just that one.",
          choices = { "Normal and veteran", "Veteran only", "Normal only" }, choicesValues = { "both", "vet", "normal" },
          getFunc = function() return QOL.SV().logTrialsMode end,
          setFunc = function(value) QOL.SV().logTrialsMode = value end,
          default = "both" },
        Switch("logArenas", "Log in arenas", "Turns the combat log on in Dragonstar, Maelstrom, Blackrose Prison and Vateshran Hollows. Pick normal, veteran or both below.", QOL.RefreshCombatLog),
        { type = "dropdown", name = "   Arenas: normal or veteran",
          tooltip = "Only matters when the switch above is on. Normal and veteran: the log turns on in both. Veteran only, or normal only: just that one.",
          choices = { "Normal and veteran", "Veteran only", "Normal only" }, choicesValues = { "both", "vet", "normal" },
          getFunc = function() return QOL.SV().logArenasMode end,
          setFunc = function(value) QOL.SV().logArenasMode = value end,
          default = "both" },
        Switch("logEndless", "Log in the Endless Archive", "Turns the combat log on in the Endless Archive.", QOL.RefreshCombatLog),
        Switch("logHouses", "Log in houses", "Turns the combat log on in houses, for target dummy tests.", QOL.RefreshCombatLog),
        Switch("logBGs", "Log in battlegrounds", "Turns the combat log on in battlegrounds.", QOL.RefreshCombatLog),
        Switch("logCyrodiil", "Log in Cyrodiil", "Turns the combat log on in Cyrodiil.", QOL.RefreshCombatLog),
        Switch("logIC", "Log in Imperial City", "Turns the combat log on in Imperial City and its sewers.", QOL.RefreshCombatLog),
        { type = "dropdown", name = "When you arrive",
          tooltip = "Automatically: the log turns on by itself when you arrive at one of the places above. Ask each time: a small pop-up asks \"Start the combat log here?\" instead. Starts at Automatically.",
          choices = { "Automatically", "Ask each time" }, choicesValues = { "auto", "ask" },
          getFunc = function() return QOL.SV().logAsk and "ask" or "auto" end,
          setFunc = function(value) QOL.SV().logAsk = value == "ask" end,
          default = "auto" },
        { type = "header", name = "Look", sub = true },
        Switch("logMarker", "LOG marker on screen", "Shows a small LOG marker on screen while the combat log records, however it was started: the whole box lights up with dark text.", QOL.RefreshCombatLog),
        { type = "header", name = "By hand", sub = true },
        { type = "checkbox", name = "Appear anonymous in combat logs",
          tooltip = "The game's own setting (Settings > Combat > Encounter log): on, other players' logs show you without your name. Changing it here changes it in the game's settings.",
          getFunc = QOL.GetLogAnonymous, setFunc = QOL.SetLogAnonymous },
        { type = "button", name = "Combat log on/off",
          tooltip = "Turns the combat log on or off by hand. Also /fqol log, and a key you can bind. A log you start this way is left on when you leave.",
          func = QOL.ToggleCombatLog },

        { type = "header", name = "Group @names", state = On("groupNames", "boardNames", "emperorNames") },
        { type = "description",
          text = "Shows @names instead of character names. Hover a name to see the character name. These ignore the game's own name setting." },
        Switch("groupNames", "@names in the group window", "The group window (Group menu) shows each member's @name.", QOL.RefreshGroupNames),
        Switch("boardNames", "@names in the leaderboards", "The leaderboards (trials, arenas, Endless Archive, battlegrounds, Tales of Tribute, Cyrodiil) show @names.", QOL.RefreshGroupNames),
        Switch("emperorNames", "@names in the Emperor list", "The Alliance War Emperor list shows @names.", QOL.RefreshGroupNames),

        { type = "header", name = "Chest and heavy sack", state = On("chestCallout", "sackCallout") },
        { type = "description",
          text = "Addons can't send chat by themselves, so these only fill the group chat box: press Enter to send, or Escape to drop it. Only while you are in a group, never while you are already typing, and never in the middle of a fight." },
        Switch("chestCallout", "Chest callout",
            "When you finish picking a chest's lock in a group dungeon or trial, the group chat box opens with \"Chest found (Advanced)\". It waits for the lockpicking screen to close.", QOL.RefreshCallouts),
        Switch("chestOverland", "Chests outside dungeons too",
            "Only matters when Chest callout is on. Also calls out chests in delves and out in the world while you are in a group."),
        { type = "editbox", name = "Chest text",
          tooltip = "What the chest callout puts in the chat box. %s is replaced by the lock: Simple, Intermediate, Advanced or Master.",
          getFunc = function() return QOL.SV().chestText end,
          setFunc = function(value) QOL.SV().chestText = value end,
          default = "Chest found (%s)" },
        Switch("sackCallout", "Heavy sack callout",
            "When you loot a Heavy Sack while you are in a group, the group chat box opens with \"Heavy sack here\". Nothing happens while you only look at it or run past. Once per sack (the spot is remembered until your next loading screen). A sack looted while you are in a fight is not called out. Reads the English name, so it needs the game in English.", QOL.RefreshCallouts),
        { type = "editbox", name = "Heavy sack text",
          tooltip = "What the heavy sack callout puts in the chat box.",
          getFunc = function() return QOL.SV().sackText end,
          setFunc = function(value) QOL.SV().sackText = value end,
          default = "Heavy sack here" },

        { type = "header", name = "Who pulled", state = On("pullCallout") },
        { type = "description",
          text = "In group dungeons, trials and arenas: when you go into combat, the first damage report a group member shares through LibGroupCombatStats names who pulled. " ..
                 "Needs that library (most trial players run an addon that uses it); turning this on shares your own damage numbers through it too. Close, not a referee." },
        Switch("pullCallout", "Who pulled",
            "When a fight starts, one line in your own chat window says who pulled, their role, and the boss if there is one. \"Couldn't tell\" when no report came in time. Nobody else sees it.", QOL.RefreshWhoPulled),
        Switch("pullSkipTank", "Skip it when a tank pulled",
            "Only matters when Who pulled is on. Says nothing when the puller picked the tank role, you included. Tanks are meant to pull."),
        Switch("pullBossOnly", "Only boss fights",
            "Only matters when Who pulled is on. Says nothing for trash packs, only when a boss is up."),
        Switch("pullHideUnknown", "Hide \"couldn't tell\"",
            "Only matters when Who pulled is on. Says nothing when no damage report came in time."),
        Switch("pullFlash", "Flash it on screen",
            "Only matters when Who pulled is on. Also flashes the line across the screen, without a sound."),
        Switch("pullShare", "Put it in the group chat box",
            "Only matters when Who pulled is on. Also puts the line in the group chat box once the fight is over, for you to send with Enter or drop with Escape. It never opens the chat box while the group is fighting. Careful: in groups of strangers it can start arguments."),
        QOL.Theme.ChatLines("whopulled"),

        { type = "header", name = "Skill bars", state = On("barWidget") },
        { type = "description",
          text = "Our own action bar in two rows: the front bar on top, the back bar under it, a green arrow at the bar you are on (the other bar is dimmed), the quickslot on the left and both ultimates on the right. " ..
                 "Every slot shows how long its effect has left. It only shows: your keys still fire the game's own buttons, so a back-bar skill or the back-bar ultimate needs a bar swap first. " ..
                 "|cFFC857The timers come from the game: keep the game's Settings > Combat > Ability Bars on and Ability Bar Timers on, or every timer stays empty (hiding the game's bar here is fine).|r" },
        Switch("barWidget", "Skill bars", "Shows our two-row action bar on the game screen (never in menus).", QOL.RefreshActionBars),
        Switch("barHideGame", "Hide the game's action bar",
            "Only matters when Skill bars is on. Hides the game's own action bar, so ours is the only one on screen. Your keys work the same. If you also turned on the game's Settings > Combat > Action Bar Back Row, you can turn that off.", QOL.RefreshActionBars),
        { type = "header", name = "What it shows", sub = true },
        Switch("barQuickslot", "Quickslot", "Shows your quickslot on the left, with how many are left and its cooldown.", QOL.RefreshActionBars),
        Switch("barKeys", "Key labels", "Shows your keys under the bottom row, the quickslot and the ultimate. They follow your keybindings.", QOL.RefreshActionBars),
        Switch("barUltPoints", "Ultimate points", "Shows your ultimate points once, to the right of the two ultimates.", QOL.RefreshActionBars),
        Switch("barUltCost", "Points and cost", "Only matters when Ultimate points is on. Shows each ultimate's cost at the bottom right of its icon: green when you have enough for it, yellow at 90%, red below. A ready ultimate also gets a thicker frame, so it shows without the colors.", QOL.RefreshActionBars),
        Switch("barStyles", "Skill styles", "Shows the icon of the skill style you equipped on a skill, the same one the game's Skills window shows. Off: the plain skill icon, like the game's own bar.", QOL.RefreshActionBars),
        Switch("barToggles", "Mark toggles that are on", "A skill you toggle on and off (like a banner or an aura) gets a thick gold frame with a soft glow and the game's own gold swirl, animated, while it is on. Gold, so it never looks like a ready ultimate (green).", QOL.RefreshActionBars),
        Switch("barUltLoop", "Animate a ready ultimate", "A ready ultimate keeps its green frame and also plays the game's own ready-ultimate animation: a green glow that runs around its edge, the same one the game's bar shows.", QOL.RefreshActionBars),
        { type = "header", name = "Look", sub = true },
        { type = "slider", name = "Action bar size", tooltip = "How big our action bar is, in percent.",
          min = 50, max = 200, step = 5,
          getFunc = function() return QOL.SV().barScale end,
          setFunc = function(value) QOL.SV().barScale = value; QOL.RefreshActionBars() end,
          default = 100 },
        { type = "dropdown", name = "Timer look",
          tooltip = "How the time left shows on each slot. Current: white, centered (as it always was). Bright: strong yellow on a small dark pill. Big: the same look, one size up. Small corner: small, top left, so more of the icon shows.",
          choices = { "Current", "Bright", "Big", "Small corner" },
          choicesValues = { "current", "bright", "big", "corner" },
          getFunc = function() return QOL.SV().barTimerLook or "current" end,
          setFunc = function(value) QOL.SV().barTimerLook = value; QOL.RefreshActionBars() end,
          default = "current" },

        { type = "header", name = "Group frames", state = On("groupFrames") },
        { type = "description",
          text = "Our own group frames: tanks first, then healers, then damage, each row with the role icon, @name, CP and health (points and percent). Up to 4 in one column, trials in two columns of 6. A dead member's bar turns black, with a skull and \"Dead\"." },
        Switch("groupFrames", "Group frames", "Shows our group frames on the game screen while you are in a group (never in menus).", QOL.RefreshGroupFrames),
        Switch("groupHideGame", "Hide the game's group frames",
            "Only matters when Group frames is on. Hides the game's own group frames while you are in a group, so ours are the only ones on screen.", QOL.RefreshGroupFrames),
        { type = "header", name = "What it shows", sub = true },
        Switch("groupAlways", "Show when not in a group", "Keeps the group frames on screen all the time: when you are not in a group, your own row shows (role, CP and health).", QOL.RefreshGroupFrames),
        Switch("groupFade", "Fade members out of range", "A member out of support range (too far away for heals and buffs) fades out until they come back. Offline members always fade.", QOL.RefreshGroupFrames),
        Switch("groupDeathSound", "Death sound", "Plays a sound when a group member dies. Not for yourself (the game shows that) and not for companions.", QOL.RefreshGroupFrames),

        { type = "header", name = "Group companions", state = On("groupCompanions") },
        Switch("groupCompanions", "Group companions",
            "Shows every companion in your group (yours too), each with its owner's @name, its level and health. Solo, your own companion. A downed companion's bar turns black, with a skull and \"Down\".", QOL.RefreshGroupFrames),
        Switch("companionHideGame", "Hide the game's companion frame",
            "Only matters when Group companions is on. Hides the game's own frame for your companion, so ours is the only one on screen.", QOL.RefreshGroupFrames),

        { type = "header", name = "Resource bars", state = On("resBars") },
        { type = "description",
          text = "Your own frame: class icon, name and champion points on top; health, magicka and stamina (always in that order) with current and max on the left and the percent on the right; your progress to the next champion point under them." },
        Switch("resBars", "Resource bars", "Shows our resource bars on the game screen (never in menus).", QOL.RefreshResourceBars),
        Switch("resHideGame", "Hide the game's resource bars",
            "Only matters when Resource bars is on. Hides the game's own health, magicka and stamina bars, so ours are the only ones on screen.", QOL.RefreshResourceBars),

        { type = "header", name = "Side panel", state = On("panelOn") },
        { type = "description",
          text = "Six buttons on the game screen, A to Z: Assistant (a menu of the kinds you own: banker, merchant, ragpicker, armorer, smuggler), Companion (a menu of the companions you own), Difficulty (normal or veteran), Emotes (your favorite emotes; add them by right-clicking one in the game's Emotes window), Role (your group finder role) and Tools (a menu of the tools you own from Collections > Tools). Picking the one that is out sends it away. The buttons need the mouse cursor." },
        Switch("panelOn", "Side panel", "Shows the side panel on the game screen (never in menus).", QOL.RefreshSidePanel),
        { type = "header", name = "Which assistant", sub = true },
        QOL.AssistantSetting("armorer", "Armorer"),
        QOL.AssistantSetting("banker", "Banker"),
        QOL.AssistantSetting("merchant", "Merchant"),
        QOL.AssistantSetting("ragpicker", "Ragpicker"),
        QOL.AssistantSetting("smuggler", "Smuggler"),

        { type = "header", name = "Crux counter", state = On("cruxCounter") },
        Switch("cruxCounter", "Crux counter",
            "For Arcanists. Puts the number of crux you have (1 to 3) bottom right on every slotted skill that uses crux, such as Fatecarver and Remedy Cascade, on the game's action bar and on our Skill bars. Green at 3.",
            function() QOL.RefreshCrux(); QOL.RefreshActionBars() end),

        { type = "header", name = "Stack tracker", state = On("stackCrux", "stackBA", "stackMW", "stackGF", "stackFS", "stackFI") },
        { type = "description",
          text = "A small row for each class stack you turn on below: a box per stack that lights up with the skill's icon, filling in from the bottom as it comes in, framed gold when they are all full. " ..
                 "A row shows while its skill is slotted on either bar, or while you have stacks." },
        { type = "header", name = "What it shows", sub = true },
        Switch("stackCrux", "Crux (Arcanist)", "A row of 3 boxes for your crux. It shows while a skill that builds or spends crux is slotted.", QOL.RefreshStacks),
        Switch("stackBA", "Bound Armaments (Sorcerer)", "A row of 4 boxes for your Bound Armaments stacks. It shows while Bound Armaments is slotted.", QOL.RefreshStacks),
        Switch("stackMW", "Molten Whip (Dragonknight)", "A row of 3 boxes for your Seething Fury stacks, which power Molten Whip. It shows while Molten Whip is slotted.", QOL.RefreshStacks),
        Switch("stackGF", "Grim Focus (Nightblade)", "A row of boxes for your Grim Focus stacks: 5 for Grim Focus and Merciless Resolve, 4 for Relentless Focus. It shows while one of them is slotted.", QOL.RefreshStacks),
        Switch("stackFS", "Flame Skull (Necromancer)", "A row of 2 boxes for Flame Skull and its morphs: when both are full, your next cast is the strong third one. It shows while one of them is slotted.", QOL.RefreshStacks),
        Switch("stackFI", "Fetcher Infection (Warden)", "One box that is full when your next Fetcher Infection cast is the strong one. It shows while Fetcher Infection is slotted.", QOL.RefreshStacks),
        Switch("stackTimer", "Time left", "Only matters with a row turned on. Shows how long your stacks have left, to the right of the boxes."),
        Switch("stackBar", "Timer bar", "Only matters with a row turned on. A thin bar under the boxes that shrinks as your stacks run out.", QOL.RefreshStacks),
        { type = "header", name = "Warnings and sounds", sub = true },
        Switch("stackWarn", "Warn before they run out", "Only matters with a row turned on. The time left turns red and the boxes pulse when your stacks are about to run out."),
        { type = "slider", name = "Warn this many seconds before", tooltip = "How early the warning starts, in seconds.",
          min = 1, max = 10, step = 1,
          getFunc = function() return QOL.SV().stackWarnSec end,
          setFunc = function(value) QOL.SV().stackWarnSec = value end,
          default = 3 },
        Switch("stackWarnSound", "Sound before they run out", "Only matters when Warn before they run out is on. Also plays the stack sound once when the warning starts."),
        Switch("stackFullPulse", "Pulse when full", "Only matters with a row turned on. The boxes pulse while all of them are full, so you know to spend them."),
        Switch("stackFullSound", "Sound when full", "Only matters with a row turned on. Plays the stack sound once when the last box fills."),
        { type = "dropdown", name = "Stack sound",
          tooltip = "The sound for Sound when full and Sound before they run out.",
          choices = stackSoundNames, choicesValues = stackSoundKeys,
          getFunc = function() return QOL.SV().stackSound end,
          setFunc = function(value) QOL.SV().stackSound = value end,
          default = "ABILITY_ULTIMATE_READY" },
        { type = "button", name = "Try the sound",
          tooltip = "Plays the stack sound once.",
          func = function() QOL.TryStackSound() end },
        { type = "header", name = "When it shows", sub = true },
        Switch("stackCombat", "Only in combat", "Only matters with a row turned on. Shows the stack tracker only while you are in combat.", QOL.RefreshStacks),
        { type = "header", name = "Look", sub = true },
        { type = "slider", name = "Stack tracker size", tooltip = "How big the stack tracker is, in percent.",
          min = 50, max = 200, step = 5,
          getFunc = function() return QOL.SV().stackScale end,
          setFunc = function(value) QOL.SV().stackScale = value; QOL.RefreshStacks() end,
          default = 100 },

        { type = "header", name = "Armory style", state = function() return not QOL.ArmoryMoved() and On("armoryStyle", "armoryLoaded", "armoryShowLook", "armoryLock", "armorySort", "armoryNames")() end },
        -- 2026.12.16.05: moving to Fury's Armory Toolset; while that is on, the switches here are greyed out
        { type = "description",
          text = function()
              if QOL.ArmoryMoved() then
                  return "|cFFC857Moved to Fury's Armory Toolset.|r It is on, so Armory style now runs there, with your settings and saved looks brought over (Fury's Armory Toolset settings > Armory style). The switches here are greyed out and do nothing while Fury's Armory Toolset is on. Your settings and saved looks stay in Quality of Life's saved file as they were."
              end
              return "|cFFC857Moving to Fury's Armory Toolset.|r Armory style now also lives in its own addon, Fury's Armory Toolset, which does a lot more with builds. Once Fury's Armory Toolset is on, it brings these settings and saved looks over by itself and takes over. In Minion, search for Fury's Armory Toolset."
          end },
        { type = "description",
          text = "The game's Armory saves your gear, skills and champion points, but not your look. With this on, saving a build also saves what you have out " ..
                 "(costume, hat, hair, skin, polymorph, markings, adornments, personality, mount, pet), and loading the build puts it back, one piece at a time and never in combat. " ..
                 "A chat line says what was saved or put back, and two switches below can show the saved look and a lock on the armory screen. Builds saved before you turn this on need saving once more." },
        Moved(Switch("armoryStyle", "Save my look with armory builds",
            "Saving an armory build also saves, for this character, what you have out. Loading the build puts it back.", QOL.RefreshArmory)),
        { type = "header", name = "What it saves", sub = true },
        Moved(Switch("armoryTitle", "The title too",
            "Only matters when Save my look is on. Also saves and puts back your title. It is saved by its name, so unlocking a new title can't change it.")),
        Moved(Switch("armoryRole", "The group finder role too",
            "Only matters when Save my look is on. Also saves and puts back your group finder role (tank, healer or damage).")),
        Moved(Switch("armorySkillStyles", "Skill styles too",
            "Only matters when Save my look is on. Also saves the skill style (or no style) on each skill slotted on both bars, and puts them back when you load the build. Builds saved before you turn this on need saving once more.")),
        { type = "header", name = "On the armory screen", sub = true },
        Moved(Switch("armoryLoaded", "Current build on the armory screen",
            "Shows \"Current build:\" with the icon and name of the build you have on now, at the top of the armory screen. It compares your skills on both bars and your gear (the very same items) with each build; champion points are not compared. If none matches, for example after you changed a skill or a piece of gear by hand, it says UNK. Keyboard mode only. Works without Save my look.", QOL.RefreshArmory)),
        Moved(Switch("armoryShowLook", "Show the saved look on the armory screen",
            "Small icons at the right of the open build's header show what it keeps: costume, hat, mount, pet, personality and the rest, plus the group finder role and skill styles. Hover an icon for its name and the saved title. Keyboard mode only. Needs Save my look to have something to show.", QOL.RefreshArmory)),
        Moved(Switch("armoryLock", "Lock button for armory builds",
            "Adds a lock next to the open build's arrow on the armory screen. Click it to lock that build: Save is greyed out for it so you can't overwrite it by accident; loading still works. Locks are per character. Turning this switch off lifts every lock (they come back if you turn it on again). Works without Save my look.", QOL.RefreshArmory)),
        Moved(Switch("armorySort", "Sort the armory builds",
            "Adds \"Sort:\" at the top right of the armory screen. Click it to list your builds in the game's order, by name, by first saved, last saved, last loaded or group role. Only the order of the list changes: build numbers and what each build holds stay the same. The game keeps no dates for builds, so the times start counting from the first save or load with this on. Keyboard mode only. Works without Save my look.", QOL.RefreshArmory)),
        Moved(Switch("armoryNames", "Suggest build names",
            "Adds \"Suggest a name\" to the armory's build settings window (where you rename a build and pick its icon). Click it to fill in a short name made from what the build holds: role (Tank, Heal or DPS), the classes its slotted skills come from (Arc, DK, NB, Sorc, Plar, Den, Necro), then up to three gear sets by their common nicknames. Example: Tank Arc/DK/NB Null/Spat/Slime. Parts are dropped to fit the game's name limit, and you can edit the name before closing. Keyboard mode only.", QOL.RefreshArmory)),
        { type = "button", name = "Show saved styles",
          tooltip = "Lists in your chat window what each armory build of this character keeps (also /fqol styles).",
          func = function() QOL.ShowArmoryLooks() end, disabled = function() return QOL.ArmoryMoved() end },
        QOL.Theme.ChatLines("armory"),

        { type = "header", name = "Stickerbook bind", state = On("bindOnLoot", "bindAtVendor") },
        { type = "description",
          text = "Gear that binds when equipped only goes into your Set Collection once it is bound. This binds the pieces in your bag that you haven't collected yet. " ..
                 "Bound items can't be traded or sold to other players any more. Locked and stolen items are left alone, and so are items looted in a group that can still be traded, unless you turn on the switch for them below. " ..
                 "Of the same piece only one is bound, the lowest quality." },
        { type = "button", name = "Bind set pieces",
          tooltip = "Finds the uncollected set pieces in your bag and asks before it binds them (also /fqol bind, or a key under Controls > Fury's Addons).",
          func = function() QOL.BindForCollection() end },
        { type = "dropdown", name = "Best quality to bind",
          tooltip = "Pieces better than this are never bound, so you can still sell or trade them. Starts at Epic (purple), so only Legendary pieces are left out.",
          choices = { names[1] .. " (white)", names[2] .. " (green)", names[3] .. " (blue)", names[4] .. " (purple)", names[5] .. " (gold)" },
          choicesValues = { 1, 2, 3, 4, 5 },
          getFunc = function() return QOL.SV().bindQuality end,
          setFunc = function(value) QOL.SV().bindQuality = value end,
          default = ITEM_FUNCTIONAL_QUALITY_ARTIFACT },
        Switch("bindOnLoot", "Bind when looted",
            "Binds new uncollected set pieces as they land in your bag, without asking. Only the same pieces the button would bind, and of the same piece only one.", QOL.RefreshBind),
        Switch("bindAtVendor", "Bind when a vendor opens",
            "Each time you open a merchant, looks through your bag and binds the uncollected set pieces the button would bind, without asking. Catches pieces that were already in your bag. They are bound while the merchant window is open.", QOL.RefreshBind),
        Switch("bindTradeable", "Also bind group loot you could still trade",
            "Dungeon and trial drops bind when you pick them up, but for 2 hours you can still trade them to the group, and they only go into your Set Collection once that time runs out. With this on, the button and \"Bind when looted\" bind them right away, so group mates can't ask you for them any more."),

        { type = "header", name = "Food", state = On("foodEat", "foodWarn") },
        { type = "description", title = "What it does",
          text = "Auto eat keeps your food buff up. Eat a food yourself, and when that buff gets low it eats the same food again. " ..
                 "It never picks a food for you: with no food buff, it reminds you to eat. Addons can only use items outside combat, so it eats when the fight is over. " ..
                 "It knows nearly every food and drink from the first bite, through the library LibFoodDrinkBuff." },
        Switch("foodEat", "Auto eat",
            "When your food or drink buff has the minutes below or less left, or has run out, the food that gives that buff is eaten again from your bag. Eat a different food and it follows the new one. It never guesses: with no food buff, a chat line reminds you to eat, 3 times at most after each load screen. With Instances only, it forgets your food when you leave the dungeon or trial. Never in combat or while dead. A chat line says what it ate, or that the food ran out. If another addon of yours eats food for you, turn that off so they don't conflict.", QOL.RefreshFood),
        { type = "slider", name = "Eat again with this many minutes left",
          tooltip = "Auto eat eats again once the buff has this many minutes or less left. A bigger number means it is less likely to run out in a long fight.",
          min = 1, max = 30, step = 1,
          getFunc = function() return QOL.SV().foodMinutes end,
          setFunc = function(value) QOL.SV().foodMinutes = value end,
          disabled = function() return not QOL.SV().foodEat end,
          default = 5 },
        { type = "dropdown", name = "Where to eat",
          tooltip = "Instances: group dungeons, trials, arenas, the Endless Archive and battlegrounds. Everywhere: it keeps a food buff up wherever you are, until you eat something else.",
          choices = { "Instances only", "Everywhere" }, choicesValues = { "instance", "always" },
          getFunc = function() return QOL.SV().foodWhere end,
          setFunc = function(value) QOL.SV().foodWhere = value end,
          disabled = function() return not QOL.SV().foodEat end,
          default = "instance" },
        { type = "description", title = "Warning", text = "A short flash and a chat line when you arrive without food, and again every few minutes until you eat: 3 times at most after each load screen." },
        Switch("foodWarn", "No food warning",
            "When you arrive in a group dungeon, trial, arena, the Endless Archive or a battleground without a food or drink buff, \"No food buff!\" flashes for a second with the sound below, and a chat line says so. With Auto eat on, it first gets a few seconds to eat.", QOL.RefreshFood),
        { type = "dropdown", name = "No food warning sound",
          tooltip = "The sound the no food warning plays. Pick No sound for the flash alone.",
          choices = soundNames, choicesValues = soundKeys,
          getFunc = function() return QOL.SV().foodWarnSound end,
          setFunc = function(value) QOL.SV().foodWarnSound = value end,
          default = "NEW_NOTIFICATION" },
        { type = "slider", name = "Remind again every this many minutes",
          tooltip = "While you still have no food buff, the reminder comes back this often, 3 times at most after each load screen, until you eat. Never in a fight or while dead: it waits until the fight is over. 0 reminds only once, when you arrive. Used by the No food warning and by Auto eat's chat reminder.",
          min = 0, max = 15, step = 1,
          getFunc = function() return QOL.SV().foodWarnRepeat end,
          setFunc = function(value) QOL.SV().foodWarnRepeat = value end,
          disabled = function() return not QOL.SV().foodWarn and not QOL.SV().foodEat end,
          default = 3 },
        { type = "button", name = "Try the warning",
          tooltip = "Plays the sound and shows the flash once. Close the settings to see the flash on the game world.",
          func = function() QOL.NoFoodAlert() end },
        QOL.Theme.ChatLines("food"),

        { type = "header", name = "Research reminder", state = On("researchRemind") },
        { type = "description",
          text = "Tells you when this character has an empty research slot and still has traits to learn in that craft (blacksmithing, clothing, woodworking, jewelry). A craft with every trait learned is never named. " ..
                 "It checks a few seconds after you log in, and again when a research finishes while you play. Fury's Character Tracker has its own research alerts for all your characters: if both are on, you get two reminders." },
        Switch("researchRemind", "Remind me about empty research slots",
            "At login, and when a research finishes while you play, names each craft with an empty slot and traits still to learn: \"Research: 2 empty slots (Blacksmithing 1, Jewelry Crafting 1).\"", QOL.RefreshReminders),
        { type = "checkbox", name = "Show it on screen as a pop-up",
          tooltip = "On: a small pop-up in the middle of the screen with an OK button. Off: a chat line instead. Never during a fight: it waits until the fight is over. On to begin with.",
          getFunc = function() return QOL.SV().researchPopup end,
          setFunc = function(value) QOL.SV().researchPopup = value end,
          disabled = function() return not QOL.SV().researchRemind end,
          default = true },
        { type = "button", name = "Try it",
          tooltip = "Shows the reminder now with what this character has, even when nothing is due.",
          func = function() QOL.TryResearchReminder() end },
        QOL.Theme.ChatLines("reminders", "Shared by the Research and Riding reminders."),

        { type = "header", name = "Riding reminder", state = On("ridingRemind") },
        { type = "description",
          text = "Tells you when this character can take a riding lesson at a stablemaster. Once speed, stamina and carry are all maxed, it stays quiet for good. " ..
                 "It checks a few seconds after you log in, and again the moment the wait runs out while you play. Fury's Character Tracker has its own riding alerts for all your characters: if both are on, you get two reminders." },
        Switch("ridingRemind", "Remind me when a riding lesson is ready",
            "At login, and when the wait for the next lesson runs out while you play: \"Riding lesson ready.\"", QOL.RefreshReminders),
        { type = "checkbox", name = "Show it on screen as a pop-up",
          tooltip = "On: a small pop-up in the middle of the screen with an OK button. Off: a chat line instead. Never during a fight: it waits until the fight is over. On to begin with.",
          getFunc = function() return QOL.SV().ridingPopup end,
          setFunc = function(value) QOL.SV().ridingPopup = value end,
          disabled = function() return not QOL.SV().ridingRemind end,
          default = true },
        { type = "button", name = "Try it",
          tooltip = "Shows the reminder now: lesson ready, the time until the next one, or all maxed.",
          func = function() QOL.TryRidingReminder() end },
        QOL.Theme.ChatLines("reminders", "Shared by the Research and Riding reminders."),

        { type = "header", name = "Auto repair", state = On("repairKits", "repairMerchant", "repairWarn") },
        { type = "description", title = "What it does",
          text = "Repairs the gear you have on with repair kits from your bag when a piece drops to the durability you pick. " ..
                 "A Crown Repair Kit repairs everything you have on at once; the ordinary kits repair one piece each. Group repair kits are never used. " ..
                 "It waits while you are in combat or dead." },
        Switch("repairKits", "Auto repair with repair kits",
            "When a piece of gear you have on drops to the durability below, it is repaired with a kit from your bag: of the ordinary kits, the cheapest one that brings it back to 100%. A chat line says what was repaired and how many kits are left. If another addon of yours repairs with kits, turn that off so they don't conflict.", QOL.RefreshRepair),
        { type = "slider", name = "Repair at this durability (%)",
          tooltip = "A piece is repaired once its durability is at or below this. Gear at 0% gives none of its armor or stats.",
          min = 1, max = 99, step = 1,
          getFunc = function() return QOL.SV().repairAt end,
          setFunc = function(value) QOL.SV().repairAt = value end,
          disabled = function() return not QOL.SV().repairKits end,
          default = 25 },
        Switch("repairCrownFirst", "Crown Repair Kits first",
            "On: a Crown Repair Kit (from the Crown Store) is used first, repairing everything you have on at once. Off: Crown Repair Kits are used only when your ordinary kits are gone."),
        Switch("repairBag", "Gear in your bag too",
            "Also repairs damaged gear in your backpack (for example gear you took off) once it is at or below the durability above, with ordinary kits. A Crown Repair Kit only repairs what you have on. Uses up kits on spare gear, so leave it off if kits are scarce. Needs Auto repair on.", QOL.RefreshRepair),
        { type = "dropdown", name = "Where to repair",
          tooltip = "Instances: group dungeons, trials, arenas, the Endless Archive and battlegrounds. Everywhere: wherever you are.",
          choices = { "Instances only", "Everywhere" }, choicesValues = { "instance", "always" },
          getFunc = function() return QOL.SV().repairWhere end,
          setFunc = function(value) QOL.SV().repairWhere = value end,
          disabled = function() return not QOL.SV().repairKits end,
          default = "instance" },
        { type = "description", title = "At merchants", text = "Repair with gold instead of kits when you talk to a merchant." },
        Switch("repairMerchant", "Repair at merchants",
            "When you talk to a merchant who repairs, everything you have on and everything in your bag is repaired for gold, at any durability, and a chat line says what it cost. Works with or without Auto repair. If you can't afford it, a chat line says so and nothing is repaired. If another addon of yours repairs at merchants, turn that off so they don't conflict.", QOL.RefreshRepair),
        { type = "description", title = "Warning", text = "A short flash and a chat line when you are out of repair kits." },
        Switch("repairWarn", "Out of kits warning",
            "When gear needs a repair and you have no kits left, or you arrive in a group dungeon, trial, arena, the Endless Archive or a battleground with no kits at all, \"Out of repair kits!\" flashes for a second with the sound below, and a chat line says so. Said once, until you have kits again or change zones. Needs Auto repair on."),
        { type = "dropdown", name = "Out of kits warning sound",
          tooltip = "The sound the out of kits warning plays. Pick No sound for the flash alone.",
          choices = soundNames, choicesValues = soundKeys,
          getFunc = function() return QOL.SV().repairSound end,
          setFunc = function(value) QOL.SV().repairSound = value end,
          default = "NEW_NOTIFICATION" },
        { type = "button", name = "Try the warning",
          tooltip = "Plays the sound and shows the flash once. Close the settings to see the flash on the game world.",
          func = function() QOL.OutOfKitsAlert() end },
        QOL.Theme.ChatLines("repair"),

        { type = "header", name = "Auto charge weapons", state = On("chargeWeapons", "chargeWarn") },
        { type = "description", title = "What it does",
          text = "Charges the enchanted weapons you have on, front bar and back bar, with a filled soul gem from your bag when one drops to the charge you pick. " ..
                 "Ordinary filled soul gems go first unless you pick Crown soul gems first. " ..
                 "To begin with it only works in instances (dungeons, trials, arenas, the Endless Archive and battlegrounds); pick Everywhere under Where to charge for everywhere else too. " ..
                 "It waits while you are in combat or dead." },
        Switch("chargeWeapons", "Auto charge weapons",
            "When an enchanted weapon you have on (front bar or back bar) drops to the charge below, it is charged with a filled soul gem from your bag: of the ordinary ones, the smallest that fills it. A chat line says what was charged and how many soul gems are left. Works in instances only unless you pick Everywhere below. If another addon of yours charges weapons, turn that off so they don't conflict.", QOL.ChargeSwitched),
        { type = "slider", name = "Charge at this weapon charge (%)",
          tooltip = "A weapon is charged once its charge is at or below this. At 0% its enchantment does nothing.",
          min = 1, max = 99, step = 1,
          getFunc = function() return QOL.SV().chargeAt end,
          setFunc = function(value) QOL.SV().chargeAt = value; QOL.ChargeSettingChanged() end,
          disabled = function() return not QOL.SV().chargeWeapons end,
          default = 20 },
        Switch("chargeCrownFirst", "Crown soul gems first",
            "On: Crown soul gems (from the Crown Store, crown crates and rewards) are used first. Off: they are used only when your ordinary filled soul gems are gone."),
        { type = "dropdown", name = "Where to charge",
          tooltip = "Instances only (to begin with): group dungeons, trials, arenas, the Endless Archive and battlegrounds. Everywhere: wherever you are, so also out in the world and in towns.",
          choices = { "Instances only", "Everywhere" }, choicesValues = { "instance", "always" },
          getFunc = function() return QOL.SV().chargeWhere end,
          setFunc = function(value) QOL.SV().chargeWhere = value; QOL.ChargeSettingChanged() end,
          disabled = function() return not QOL.SV().chargeWeapons end,
          default = "instance" },
        { type = "description", title = "Warning", text = "A short flash and a chat line when you are out of filled soul gems." },
        Switch("chargeWarn", "Out of soul gems warning",
            "When a weapon needs a charge and you have no filled soul gems left, or you arrive in a group dungeon, trial, arena, the Endless Archive or a battleground with enchanted weapons and no filled soul gems at all, \"Out of soul gems!\" flashes for a second with the sound below, and a chat line says so. Said once, until you have soul gems again or change zones. Needs Auto charge weapons on."),
        { type = "dropdown", name = "Out of soul gems warning sound",
          tooltip = "The sound the out of soul gems warning plays. Pick No sound for the flash alone.",
          choices = soundNames, choicesValues = soundKeys,
          getFunc = function() return QOL.SV().chargeSound end,
          setFunc = function(value) QOL.SV().chargeSound = value end,
          default = "NEW_NOTIFICATION" },
        { type = "button", name = "Try the warning",
          tooltip = "Plays the sound and shows the flash once. Close the settings to see the flash on the game world.",
          func = function() QOL.OutOfGemsAlert() end },
        QOL.Theme.ChatLines("charge"),

        { type = "header", name = "Dismiss pets and companions", state = On("petsAway", "companionAway") },
        { type = "description", title = "What it does",
          text = "Puts your vanity pet and your companion away when you arrive in the places below. One you summon after that stays out. " ..
                 "In a full group the game only hides your companion, and it pops back out when someone drops (for example goes link dead), then taunts or hits the wrong thing. This really dismisses it, hidden or not, so it can't pop back out. It can only put away your own companion, not other players'. If you arrive during a fight, it waits until the fight is over." },
        Switch("petsAway", "Put my pet away",
            "Puts your vanity pet away when you arrive in the places you tick below, so it doesn't clutter the fight. A chat line says so.", QOL.RefreshPets),
        Switch("companionAway", "Put my companion away",
            "Puts your companion away when you arrive in the places you tick below. One you summon after that stays out. In a full group the game only hides your companion, and it pops back out when someone drops (for example goes link dead), then taunts or hits the wrong thing. This really dismisses it, hidden or not, so it can't pop back out. It can only put away your own companion, not other players'. A chat line says so.", QOL.RefreshPets),
        { type = "description", title = "Where", text = "Trials is ticked to begin with; tick the others you want." },
        (function() local o = Switch("petsTrials", "Trials", "Put them away in trials. Ticked to begin with.", QOL.RefreshPets); o.default = true; return o end)(),
        Switch("petsDungeons", "Group dungeons", "Put them away in group dungeons, normal and veteran.", QOL.RefreshPets),
        Switch("petsArenas", "Arenas", "Put them away in Dragonstar, Maelstrom, Blackrose Prison and Vateshran Hollows.", QOL.RefreshPets),
        Switch("petsEndless", "Endless Archive", "Put them away in the Endless Archive.", QOL.RefreshPets),
        { type = "description", title = "When you leave", text = "When you leave for anywhere else, the pet and companion you had out when you arrived come back out (as soon as you are somewhere they are allowed, and not in combat). One you dismissed yourself stays away." },
        QOL.Theme.ChatLines("pets"),

        -- 1.0.52: ideas from Bandits User Interface ("Automation"), our own code (Automation.lua).
        { type = "header", name = "Mail notifications", state = On("mailNoAsk") },
        { type = "description",
          text = "Deleting a mail with nothing attached happens at once, with no \"Delete this mail?\" box. Mail that still holds items or gold keeps the game's own warning." },
        Switch("mailNoAsk", "Delete empty mail without asking",
            "Deletes a mail with nothing attached at once, without the game's \"Delete this mail?\" box. Mail that still holds items or gold keeps the game's own warning.", QOL.RefreshPopups),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Group notifications", state = On("leaveNoAsk", "largeNoAsk", "largeHideLine") },
        { type = "description", title = "Leave group",
          text = "Leave group, from the group window or a menu, leaves at once without the \"Leave group?\" box. Leaving inside a dungeon, trial or battleground throws you out of it, so there it still asks while \"Still ask inside dungeons, trials and battlegrounds\" is on. " ..
                 "There is also a Leave group key under Controls > Fury's Addons > Fury's Quality of Life." },
        Switch("leaveNoAsk", "Leave group without asking",
            "Leaves the group at once, without the game's \"Leave group?\" box.", QOL.RefreshPopups),
        (function() local o = Switch("leaveAskInstance", "Still ask inside dungeons, trials and battlegrounds",
            "Leaving there throws you out of the dungeon, trial or battleground, so the game's box still asks first. Untick it to leave at once there too. On to begin with.", QOL.RefreshPopups)
            o.default = true
            o.disabled = function() return not QOL.SV().leaveNoAsk end
            return o end)(),
        { type = "description", title = "Large group",
          text = "Inviting a fifth player sends the invite at once, without the \"Large Group Conversion\" box. The chat lines \"Your group is now a large group.\" and \"...a small group.\" can be hidden too." },
        Switch("largeNoAsk", "Invite into a large group without asking",
            "Sends the invite at once, without the game's warning that some dungeons only allow groups of four.", QOL.RefreshPopups),
        Switch("largeHideLine", "Hide the large group and small group chat lines",
            "Hides \"Your group is now a large group.\" and \"Your group is now a small group.\" in chat.", QOL.RefreshChatLines),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Travel to group leader", state = On("leaderNoPrompt") },
        { type = "description",
          text = "When you join a group whose leader is somewhere else, the game asks \"Travel to group leader?\". This hides that prompt. Group finder groups use the game's own jump and are not touched. You can still travel from the group window." },
        Switch("leaderNoPrompt", "No travel to group leader prompt",
            "Hides the game's \"Travel to group leader?\" prompt when you join a group.", QOL.RefreshLeaderPrompt),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Friends notification", state = On("friendLines") },
        { type = "description",
          text = "Hides the chat lines that say a friend has logged on or off. Your friends list still shows who is online." },
        Switch("friendLines", "Hide friend online and offline lines",
            "Hides the chat lines \"has logged on\" and \"has logged off\" for your friends.", QOL.RefreshChatLines),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Wayshrine confirmation", state = On("wayshrineNoAsk") },
        { type = "description",
          text = "At a wayshrine, picking a place on the map takes you there at once, without the \"Travel to ...?\" box. Travel from the map away from a wayshrine costs gold, so it still asks unless you tick the second switch. " ..
                 "With a travel cooldown, or not enough gold, the game's own box shows as always." },
        Switch("wayshrineNoAsk", "Travel at once from a wayshrine",
            "Picking a place on the map at a wayshrine takes you there at once, without the game's box.", QOL.RefreshPopups),
        (function() local o = Switch("wayshrineRecall", "Also from the map anywhere (costs gold)",
            "Travel from the map away from a wayshrine goes at once too, and pays the gold the game shows. Only when there is no cooldown and you have the gold.", QOL.RefreshPopups)
            o.disabled = function() return not QOL.SV().wayshrineNoAsk end
            return o end)(),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Auto confirm", state = On("lockedConfirm") },
        { type = "description",
          text = "When you improve, retrait or enchant a locked item, the game makes you type CONFIRM. This types the word in for you. You still press Accept yourself. Keyboard interface only." },
        Switch("lockedConfirm", "Type CONFIRM for me",
            "Fills in CONFIRM in the game's box for locked items at the improvement, retrait and enchanting screens. You still press Accept.", QOL.RefreshPopups),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Sneak auto loot", state = On("stolenSneak") },
        { type = "description",
          text = "While you are hidden (crouched with the eye closed, or invisible), the game's own \"Auto Loot Stolen\" setting is turned on, so stolen items are looted the way the game auto loots. The moment you are seen or stand up, it is turned off again. It is also turned off at logout and when you turn this off, so it can never stay stuck on. The game's \"Auto Loot\" must be on for it to work. Taking stolen items can earn a bounty if someone sees you." },
        Switch("stolenSneak", "Take stolen items while hidden",
            "Turns the game's Auto Loot Stolen on only while you are hidden, and off again when you are not. While this is on, leave the game's own Auto Loot Stolen to it.", QOL.RefreshStolenLoot),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        -- 2026.12.13.10: Auto invite window (AutoInvite.lua; the work is LibFury's)
        { type = "header", name = "Auto invite", state = On("autoInvite") },
        { type = "description",
          text = "Invite by code: anyone who types your code in a chat you listen in, or whispers it to you, gets a group invite while you lead the group or are solo. " ..
                 "The window has everything: turn it on, the code, Fill to (Dynamic group, IA, Group, Trial), Listen in (your guilds and public chat) and kick offline members. " ..
                 "It starts turned off at every login. If you also use Fury's Guild Toolset, its Auto invite tab is the same thing: one setting for both. " ..
                 "/fautoinvite or a key (Controls > Fury's Addons) opens it; /fautoinvite on and /fautoinvite off turn it on and off." },
        { type = "checkbox", name = "Auto invite",
          tooltip = "Lets the window, /fautoinvite and the key work. Turning this off also turns Auto invite off (unless Fury's Guild Toolset still shows it). Starts turned off.",
          getFunc = function() return QOL.SV().autoInvite end,
          setFunc = function(value) QOL.SV().autoInvite = value; QOL.RefreshAutoInvite() end, default = false },
        { type = "button", name = "Open Auto invite", width = "half",
          tooltip = "Opens the Auto invite window. /fautoinvite does the same.",
          disabled = function() return not QOL.SV().autoInvite end,
          func = function() QOL.ToggleAutoInvite() end },
        { type = "button", name = "Reset place", width = "half",
          tooltip = "Puts the window back in the middle of the screen.",
          disabled = function() return not QOL.SV().autoInvite end,
          func = function() QOL.ResetAutoInviteSpot() end },
        QOL.Theme.ChatLines("autoinvite"),
        { type = "description", title = "Other addons", text = "If you have an addon that does this, turn it off so they don't conflict." },

        -- 2026.12.08.23: Leads window (Leads.lua)
        { type = "header", name = "Leads", state = On("leads") },
        { type = "description",
          text = "A window with every antiquity lead: zone, where to find the lead (from the UESP wiki, English), codex entries still missing, times dug, type, and when the leads you hold run out. " ..
                 "Pick what to show (Can still find, Leads I hold, Never dug, Missing lore, All), one zone or all, and which types to show. " ..
                 "Hide treasure, Hide finished lore and Hide one-time leads already dug are ticks in the window; it remembers your picks. Click a heading to sort. " ..
                 "/fqol leads or a key (Controls > Fury's Addons) opens it." },
        { type = "checkbox", name = "Leads window",
          tooltip = "Lets /fqol leads, the key and the button below open the window. Nothing is built until you open it. Starts turned off.",
          getFunc = function() return QOL.SV().leads end,
          setFunc = function(value) QOL.SV().leads = value end, default = false },
        { type = "button", name = "Open the window", width = "half",
          tooltip = "Opens the Leads window. /fqol leads does the same.",
          disabled = function() return not QOL.SV().leads end,
          func = function() QOL.ToggleLeads() end },
        { type = "button", name = "Reset place and size", width = "half",
          tooltip = "Puts the window back in the middle of the screen at its first size.",
          disabled = function() return not QOL.SV().leads end,
          func = function() QOL.ResetLeadsSpot() end },
        { type = "description", title = "Other addons", text = "If you have an addon that does this, turn it off so they don't conflict." },

        -- 2026.12.08.20: moved here from Inventory Ledger (Surveys.lua)
        { type = "header", name = "Survey maps", state = On("surveys") },
        { type = "description",
          text = "A small list on screen of every zone you hold survey reports or treasure maps for: kinds of survey - survey reports / treasure maps. " ..
                 "At a survey spot it counts the nodes you dig, says how many reports for that spot are left, and can alert you on your last one. " ..
                 "/fqol surveys or a key (Controls > Fury's Addons) hides and shows it. Zone names and survey nodes are read from the game's English names, so it needs the game in English." },
        { type = "checkbox", name = "Show the survey maps list",
          tooltip = "Turns the list on. Bag only to begin with: the bank and your other characters are switches of their own below. Starts turned off.",
          getFunc = function() return QOL.SV().surveys end,
          setFunc = function(value) QOL.SV().surveys = value; QOL.SV().surveysShown = true; QOL.RefreshSurveys() end, default = false },
        { type = "checkbox", name = "Also show it with the world map",
          tooltip = "Shows the list while the world map is open too, to plan the route.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysWorldMap end,
          setFunc = function(value) QOL.SV().surveysWorldMap = value; QOL.RefreshSurveys() end, default = false },
        { type = "header", name = "What it counts", sub = true },
        { type = "checkbox", name = "Count the bank too",
          tooltip = "Adds the survey reports and maps in your bank. Each zone then says where they are: bag, bank. Starts turned off.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysBank end,
          setFunc = function(value) QOL.SV().surveysBank = value; QOL.RefreshSurveys() end, default = false },
        { type = "checkbox", name = "Count my other characters too",
          tooltip = "Adds the survey reports and maps your other characters carry. Quality of Life remembers each character the next time you play it with this on, so a character shows up after you log it in once. Each zone then names who holds them. Starts turned off.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysAlts end,
          setFunc = function(value) QOL.SV().surveysAlts = value; QOL.RefreshSurveys() end, default = false },
        { type = "checkbox", name = "Zones with survey reports",
          tooltip = "Lists zones you hold survey reports for. On to begin with.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysShowSurveys end,
          setFunc = function(value) QOL.SV().surveysShowSurveys = value; QOL.RefreshSurveys() end, default = true },
        { type = "checkbox", name = "Zones with treasure maps",
          tooltip = "Lists zones you hold treasure maps for. On to begin with.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysShowMaps end,
          setFunc = function(value) QOL.SV().surveysShowMaps = value; QOL.RefreshSurveys() end, default = true },
        { type = "header", name = "Order and text", sub = true },
        { type = "checkbox", name = "The zone you are in first",
          tooltip = "Puts the zone you are in at the top of the list. On to begin with.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysHereFirst end,
          setFunc = function(value) QOL.SV().surveysHereFirst = value; QOL.RefreshSurveys() end, default = true },
        { type = "dropdown", name = "Sort by",
          tooltip = "The order of the list. Numbers go from most to fewest.",
          choices = { "Zone name", "Kinds of survey", "Survey reports", "Treasure maps" }, choicesValues = { "name", "kinds", "surveys", "maps" },
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysSortBy end,
          setFunc = function(value) QOL.SV().surveysSortBy = value; QOL.RefreshSurveys() end, default = "name" },
        { type = "dropdown", name = "Then by",
          tooltip = "The order for zones that are the same on the first choice.",
          choices = { "Zone name", "Kinds of survey", "Survey reports", "Treasure maps" }, choicesValues = { "name", "kinds", "surveys", "maps" },
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysThenBy end,
          setFunc = function(value) QOL.SV().surveysThenBy = value; QOL.RefreshSurveys() end, default = "surveys" },
        { type = "editbox", name = "Line format",
          tooltip = "How each zone's line reads. <<1>> zone name, <<2>> kinds of survey, <<3>> survey reports, <<4>> treasure maps. To begin with: <<1>>: <<2>> - <<3>> / <<4>>",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysFormat end,
          setFunc = function(value) QOL.SV().surveysFormat = value; QOL.RefreshSurveys() end },
        { type = "header", name = "At a survey spot", sub = true },
        { type = "checkbox", name = "Node counter",
          tooltip = "After you use a survey report, a line at the top of the list counts the nodes you dig (of 6) and says how many reports for that spot are left. On to begin with.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysCounter end,
          setFunc = function(value) QOL.SV().surveysCounter = value; QOL.RefreshSurveys() end, default = true },
        { type = "dropdown", name = "Alert on your last report for a spot",
          tooltip = "When the alert comes: on the first node (as the report is used) or on the last node (the 6th).",
          choices = { "On the first node", "On the last node" }, choicesValues = { "first", "last" },
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysAlertWhen end,
          setFunc = function(value) QOL.SV().surveysAlertWhen = value end, default = "last" },
        { type = "checkbox", name = "Alert on screen",
          tooltip = "Shows \"Last survey for this spot\" on screen. Starts turned off.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysAlertScreen end,
          setFunc = function(value) QOL.SV().surveysAlertScreen = value end, default = false },
        { type = "checkbox", name = "Alert sound",
          tooltip = "Plays the sound below. Starts turned off.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysAlertSound end,
          setFunc = function(value) QOL.SV().surveysAlertSound = value end, default = false },
        { type = "dropdown", name = "Sound",
          tooltip = "The alert's sound.",
          choices = soundNames, choicesValues = soundKeys,
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysSound end,
          setFunc = function(value) QOL.SV().surveysSound = value end, default = "NEW_NOTIFICATION" },
        { type = "button", name = "Try the alert",
          tooltip = "Shows the on-screen alert and plays the sound once.",
          func = function() QOL.TrySurveyAlert() end },
        { type = "description", title = "Other addons", text = "If another addon of yours shows a survey list or marks survey nodes, turn that off so they don't conflict." },

        -- 2026.12.11.05: Chat windows (ChatWindows.lua)
        { type = "header", name = "Chat windows", state = On("chatWindows") },
        { type = "description",
          text = "Show chat tabs in their own windows that you can move and resize. Each window copies one of your chat tabs and shows the channels you picked for that tab in the game's chat options. The tab stays in your chat too, and nothing in your chat changes. " ..
                 "Links work (items, names, achievements); you type in the main chat as usual. The windows take the look of your main chat (color, opacity, font size); right-click a window's tab for the game's own tab menu." },
        { type = "description", title = "First make the tabs",
          text = "A window can only copy a chat tab you already have. To make one: right-click a tab of your chat > Create New Tab, name it, then right-click it > Options and tick the channels it shows (for example only your guilds). Then pick it below. Later, right-click the window's tab for the same menu." },
        Switch("chatWindows", "Show chat windows",
            "Turns the chat windows on. Pick the tab for each window below.", QOL.RefreshChatWindows),
        { type = "header", name = "What it shows", sub = true },
        { type = "dropdown", name = "Window 1",
          reference = "FurysQualityOfLife_ChatWin1",
          tooltip = "The chat tab this window copies. None hides the window. Your chat tabs, A to Z. Make a tab first in your chat: right-click a tab > Create New Tab.",
          choices = QOL.chatTabChoices, choicesValues = QOL.chatTabValues,
          disabled = function() return not QOL.SV().chatWindows end,
          getFunc = function() return QOL.SV().chatWinTabs[1] end,
          setFunc = function(value) QOL.SV().chatWinTabs[1] = value; QOL.RefreshChatWindows() end, default = "" },
        { type = "dropdown", name = "Window 2",
          reference = "FurysQualityOfLife_ChatWin2",
          tooltip = "The chat tab this window copies. None hides the window. Your chat tabs, A to Z. Make a tab first in your chat: right-click a tab > Create New Tab.",
          choices = QOL.chatTabChoices, choicesValues = QOL.chatTabValues,
          disabled = function() return not QOL.SV().chatWindows end,
          getFunc = function() return QOL.SV().chatWinTabs[2] end,
          setFunc = function(value) QOL.SV().chatWinTabs[2] = value; QOL.RefreshChatWindows() end, default = "" },
        { type = "dropdown", name = "Window 3",
          reference = "FurysQualityOfLife_ChatWin3",
          tooltip = "The chat tab this window copies. None hides the window. Your chat tabs, A to Z. Make a tab first in your chat: right-click a tab > Create New Tab.",
          choices = QOL.chatTabChoices, choicesValues = QOL.chatTabValues,
          disabled = function() return not QOL.SV().chatWindows end,
          getFunc = function() return QOL.SV().chatWinTabs[3] end,
          setFunc = function(value) QOL.SV().chatWinTabs[3] = value; QOL.RefreshChatWindows() end, default = "" },
        { type = "header", name = "When it shows", sub = true },
        { type = "checkbox", name = "Fade when idle",
          tooltip = "Like the game's chat: the background fades when the mouse is away, and lines fade after a while. Hover a window to bring them back. Off: always shown. On to begin with.",
          disabled = function() return not QOL.SV().chatWindows end,
          getFunc = function() return QOL.SV().chatWinFade end,
          setFunc = function(value) QOL.SV().chatWinFade = value; QOL.RefreshChatWindows() end, default = true },
        { type = "header", name = "History", sub = true },
        { type = "slider", name = "Hours to keep",
          tooltip = "Lines from this many hours back come back after a reload or login. Each window's tab keeps 1,000 lines at most, whatever the hours. 0 = no history. 3 to begin with.",
          min = 0, max = 48, step = 1,
          disabled = function() return not QOL.SV().chatWindows end,
          getFunc = function() return QOL.SV().chatWinHours end,
          setFunc = function(value) QOL.SetChatWinHours(value) end, default = 3 },
        { type = "header", name = "Look", sub = true },
        { type = "checkbox", name = "Lock windows",
          tooltip = "Stops moving and resizing the chat windows. Starts turned off.",
          disabled = function() return not QOL.SV().chatWindows end,
          getFunc = function() return QOL.SV().chatWinLock end,
          setFunc = function(value) QOL.SV().chatWinLock = value; QOL.RefreshChatWindows() end, default = false },
        { type = "button", name = "Reset window spots",
          tooltip = "Puts every chat window back in its starting spot and size, on the right of the screen.",
          disabled = function() return not QOL.SV().chatWindows end,
          func = function() QOL.ResetChatWindowSpots() end },
        { type = "description", title = "Other addons", text = "If you have an addon that does this, turn it off so they don't conflict." },

        -- 2026.12.17.13: Loot history (LootHistory.lua)
        { type = "header", name = "Loot history", state = On("lootHist") },
        { type = "description",
          text = "Fury's Loot History: a small window that lists what you get, like a chat tab. Newest at the bottom, the mouse wheel scrolls back, and item names are links (hover for the tooltip). " ..
                 "It lists what the game's own loot list shows: new items, quest items, gold and other currencies. The lines are kept through reloads and logouts." },
        Switch("lootHist", "Show Fury's Loot History",
            "Turns the loot history window on.", QOL.RefreshLootHistory),
        { type = "header", name = "What it shows", sub = true },
        { type = "checkbox", name = "Items I get", default = true,
          tooltip = "New items in your bag or craft bag, and quest items. On to begin with.",
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistMine end,
          setFunc = function(value) QOL.SV().lootHistMine = value; QOL.RefreshLootHistory() end },
        { type = "checkbox", name = "Gold and other currencies", default = true,
          tooltip = "Gold, Tel Var, writ vouchers and the other currencies the game's loot list shows. On to begin with.",
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistMoney end,
          setFunc = function(value) QOL.SV().lootHistMoney = value; QOL.RefreshLootHistory() end },
        { type = "checkbox", name = "What group members loot", default = false,
          tooltip = "Also lists what the people in your group loot, with their @name. Starts turned off.",
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistGroup end,
          setFunc = function(value) QOL.SV().lootHistGroup = value; QOL.RefreshLootHistory() end },
        { type = "header", name = "When it shows", sub = true },
        { type = "dropdown", name = "Show the window",
          tooltip = "Always: up all the time, behind menus like the chat. Out in the world: only on the game screen, hidden in menus.",
          choices = { "Always", "Out in the world" }, choicesValues = { "always", "world" },
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistWhere end,
          setFunc = function(value) QOL.SV().lootHistWhere = value; QOL.RefreshLootHistory() end, default = "always" },
        { type = "checkbox", name = "Hide the game's own loot list", default = false,
          tooltip = "Turns off the game's loot list on the right of the screen. This is the game's own setting (Settings > Gameplay > Items > Loot History), so it stays off even with this addon off. Untick to bring it back.",
          getFunc = function() return QOL.GameLootListHidden() end,
          setFunc = function(value) QOL.HideGameLootList(value) end },
        { type = "header", name = "Look", sub = true },
        { type = "slider", name = "Lines to keep",
          tooltip = "The window and the saved list keep this many lines; older ones drop off. 200 to begin with.",
          min = 50, max = 1000, step = 50,
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistLines end,
          setFunc = function(value) QOL.SetLootHistLines(value) end, default = 200 },
        { type = "slider", name = "Text size",
          tooltip = "The size of the text in the window. 12 to begin with.",
          min = 10, max = 20, step = 1,
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistFont end,
          setFunc = function(value) QOL.SV().lootHistFont = value; QOL.RefreshLootHistory() end, default = 12 },
        { type = "checkbox", name = "Time on each line", default = true,
          tooltip = "Puts the time you got it at the start of each new line. On to begin with.",
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistTime end,
          setFunc = function(value) QOL.SV().lootHistTime = value end },
        { type = "slider", name = "Background",
          tooltip = "How dark the window's background is, in percent. 0 = text only. 70 to begin with.",
          min = 0, max = 100, step = 5,
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistAlpha end,
          setFunc = function(value) QOL.SV().lootHistAlpha = value; QOL.RefreshLootHistory() end, default = 70 },
        { type = "checkbox", name = "Lock the window", default = false,
          tooltip = "Stops moving and resizing the window. Starts turned off.",
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistLock end,
          setFunc = function(value) QOL.SV().lootHistLock = value; QOL.RefreshLootHistory() end },
        { type = "button", name = "Reset window spot",
          tooltip = "Puts the window back in its starting spot and size, on the right of the screen.",
          disabled = function() return not QOL.SV().lootHist end,
          func = function() QOL.ResetLootHistSpot() end },
        { type = "description", title = "Other addons", text = "If you have an addon that does this, turn it off so they don't conflict." },

        { type = "header", name = "Close books", state = On("booksClose") },
        { type = "description",
          text = "Books, notes and letters you open in the world close at once. You still learn them: lore books and skill-line books count the moment they open. Want to read one? Open the same book again within 10 seconds and it stays open. Books you read from the Lore Library or your bag are left alone." },
        Switch("booksClose", "Close books at once",
            "Closes books, notes and letters you open in the world. Open the same one again within 10 seconds to read it.", QOL.RefreshBooks),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Close motif books", state = On("motifBooksClose") },
        { type = "description",
          text = "When you learn a crafting motif from your bag, its book page closes at once and you are back in your bag. You still learn the motif. Every other book you read from your bag still opens, so you can read lore books when you want to." },
        Switch("motifBooksClose", "Close motif books at once",
            "Closes the book page that opens when you learn a crafting motif.", QOL.RefreshMotifBooks),
        { type = "description", title = "Other addons", text = "If you have an addon that does this, turn it off so they don't conflict." },

        { type = "header", name = "Containers", state = On("openAll", "bonusOpen") },
        { type = "description",
          text = "A button on the inventory screen, under your weapons: Open all opens every container in your bag, one after another, and takes what is inside. Press again to stop. " ..
                 "It stops by itself in combat or when your bag is nearly full. Locked items are skipped, and so are runeboxes for collectibles you already have. An item that doesn't open is skipped too and the rest still open. One chat line at the end says what was done and names anything skipped. Also /fqol openall and a key you can bind. " ..
                 "Fillet all and Auto fillet are in the Fishing box." },
        Switch("openAll", "Open all button",
            "Shows Open all under your weapons, on the left of the inventory screen. The number on it says how many containers are in your bag.", QOL.RefreshOpenAllButtons),
        { type = "slider", name = "Stop when free bag slots drop to",
          tooltip = "Open all, Fillet all and Auto fillet stop when your bag has this many free slots or fewer, so loot always has room.",
          min = 0, max = 20, step = 1,
          getFunc = function() return QOL.SV().openAllSlots end,
          setFunc = function(value) QOL.SV().openAllSlots = value end,
          default = 5 },
        { type = "button", name = "Open all",
          tooltip = "Opens every container in your bag now. Also /fqol openall, and a key you can bind.",
          func = function() QOL.OpenAll() end },
        -- 2026.12.14.10: bonus containers as they land (idea from Kyzderp's Derps)
        { type = "header", name = "Bonus containers", sub = true },
        Switch("bonusOpen", "Open bonus containers as they land",
            "Each container ticked below is opened about a second after it lands in your bag, once you are out of combat and not talking to anyone or using a station, and only while your bag has more free slots than \"Stop when free bag slots drop to\". Locked ones are skipped. A chat line says what was opened. Needs the game in English (it knows them by name).", QOL.RefreshAutoBonus),
        { type = "checkbox", name = "Crow-Touched Clockwork Coffer", default = true,
          tooltip = "Opened as it lands while Open bonus containers is on. Untick to keep it in your bag.",
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusCrow ~= false end,
          setFunc = function(value) QOL.SV().bonusCrow = value end },
        { type = "checkbox", name = "Mirri's Hidden Treasure Bag", default = true,
          tooltip = "Opened as it lands while Open bonus containers is on. Untick to keep it in your bag.",
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusMirri ~= false end,
          setFunc = function(value) QOL.SV().bonusMirri = value end },
        { type = "checkbox", name = "Pelinal's Boon Box", default = true,
          tooltip = "Opened as it lands while Open bonus containers is on. Untick to keep it in your bag.",
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusPelinal ~= false end,
          setFunc = function(value) QOL.SV().bonusPelinal = value end },
        { type = "checkbox", name = "Toxin Satchel", default = true,
          tooltip = "Opened as it lands while Open bonus containers is on. Untick to keep it in your bag.",
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusToxin ~= false end,
          setFunc = function(value) QOL.SV().bonusToxin = value end },
        { type = "checkbox", name = "Wet Gunny Sack", default = true,
          tooltip = "Opened as it lands while Open bonus containers is on. Untick to keep it in your bag.",
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusGunny ~= false end,
          setFunc = function(value) QOL.SV().bonusGunny = value end },
        { type = "checkbox", name = "Zenithar's Bounty", default = true,
          tooltip = "Opened as it lands while Open bonus containers is on. Untick to keep it in your bag.",
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusBounty ~= false end,
          setFunc = function(value) QOL.SV().bonusBounty = value end },
        { type = "checkbox", name = "Zenithar's Delightful Parcel", default = true,
          tooltip = "Opened as it lands while Open bonus containers is on. Untick to keep it in your bag.",
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusParcel ~= false end,
          setFunc = function(value) QOL.SV().bonusParcel = value end },
        { type = "button", name = "Open them now",
          tooltip = "Opens the ticked bonus containers in your bag now.",
          func = function() QOL.OpenBonusNow() end },
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        -- 2026.12.18.08: Albert's ask; writ ids as WritWorthy lists them (credited on the ESOUI page only)
        { type = "header", name = "Destroy event writs", state = On("destroyWrits") },
        { type = "description",
          text = "A button on the inventory screen, under your weapons: one press destroys every event writ in your bag (Deep Winter, Imperial, New Life and Witches Festival charity writs). No pop-up asks first, and destroyed is gone for good. Locked items are left alone, and so is your bank. Also /fqol destroywrits." },
        Switch("destroyWrits", "Destroy event writs button",
            "Shows Destroy event writs under your weapons, on the left of the inventory screen. The number on it says how many event writs are in your bag.", QOL.RefreshOpenAllButtons),
        { type = "button", name = "Destroy event writs now",
          tooltip = "Destroys every event writ in your bag now, with no pop-up. Locked items are left alone.",
          func = function() QOL.DestroyEventWrits() end },

        -- 2026.12.14.10: ideas from Kyzderp's Derps by Kyzeragon (credited on the ESOUI page only)
        { type = "header", name = "Companion rapport", state = On("rapportLines") },
        Switch("rapportLines", "Say in chat when rapport changes",
            "One chat line each time your companion likes or dislikes something you did: \"Mirri liked that: rapport up 45 (1,250, Friendly).\"", QOL.RefreshRapport),
        { type = "checkbox", name = "Show the new total and level", default = true,
          tooltip = "Adds your companion's rapport now and its level (Friendly, Close and so on) to the line.",
          disabled = function() return not QOL.SV().rapportLines end,
          getFunc = function() return QOL.SV().rapportTotal end,
          setFunc = function(value) QOL.SV().rapportTotal = value end },

        -- 2026.12.17.04: one switch per service, A to Z
        { type = "header", name = "Skip the first dialog",
          state = On("skipArmory", "skipBank", "skipDecon", "skipFence", "skipLaunder", "skipMerchant", "skipStable") },
        { type = "description",
          text = "Opens what a person offers at once, without their greeting. Hold Shift as you start talking to see the full dialog. Someone with a quest for you always shows it. If you have an addon that does this, turn it off so they don't conflict." },
        Switch("skipArmory", "Armory", "Armory assistants and armory stations open the Armory at once.", QOL.RefreshSkipDialog),
        Switch("skipBank", "Bank", "Bankers (and banker assistants) open your bank at once.", QOL.RefreshSkipDialog),
        Switch("skipDecon", "Deconstruct", "Deconstruction assistants open deconstruction at once.", QOL.RefreshSkipDialog),
        Switch("skipFence", "Fence", "Fences open their store at once, to sell stolen items. With Launder on too, Fence comes first.", QOL.RefreshSkipDialog),
        Switch("skipLaunder", "Launder", "Fences open the launder window at once.", QOL.RefreshSkipDialog),
        Switch("skipMerchant", "Merchant", "Merchants (and merchant assistants) open their shop at once. Fences have their own switches.", QOL.RefreshSkipDialog),
        Switch("skipStable", "Stables", "Stable masters open the stable at once.", QOL.RefreshSkipDialog),

        { type = "header", name = "Tome challenges", state = On("tomeClaim") },
        Switch("tomeClaim", "Claim Tome points at once",
            "When a Tamriel Tomes challenge is done, its Tome Points are claimed at once, so the claim prompt doesn't stay on screen. Also claims anything left over when you log in. One chat line says what was claimed.", QOL.RefreshTome),

        { type = "header", name = "Gear check", state = On("gearCheck") },
        { type = "description",
          text = "When you arrive in a group dungeon, trial or arena, one small pop-up lists anything about your gear that looks wrong. When nothing is wrong, you see nothing. It waits for the end of a fight, and a reload inside doesn't count as arriving. Also /fqol gearcheck." },
        Switch("gearCheck", "Check my gear when I arrive in a group dungeon, trial or arena",
            "Checks what is ticked below a few seconds after you arrive.", QOL.RefreshGearCheck),
        { type = "checkbox", name = "Also when the queue pops", default = true,
          tooltip = "Also checks when the group finder's ready check comes up, so you can still fix it before you go in. The ready check is on screen then, so it says it in chat with a short flash instead of a pop-up.",
          disabled = function() return not QOL.SV().gearCheck end,
          getFunc = function() return QOL.SV().gearOnQueue end,
          setFunc = function(value) QOL.SV().gearOnQueue = value end },
        { type = "header", name = "What it checks", sub = true },
        { type = "checkbox", name = "Empty gear slots", default = true,
          tooltip = "An armor, jewelry or weapon slot with nothing in it. The back bar counts from level 15, and not while you wear the Oakensoul Ring.",
          disabled = function() return not QOL.SV().gearCheck end,
          getFunc = function() return QOL.SV().gearEmpty end,
          setFunc = function(value) QOL.SV().gearEmpty = value end },
        { type = "checkbox", name = "Sets short or over", default = true,
          tooltip = "A set short of its full bonus (2, 3 or 4 of 5, or 1 of 2), or with more pieces than its bonus uses (6 of 5), on the bar where it does best. Checks body, jewelry and both bars' weapons. Perfected and normal pieces count together. With a mythic on, one set one piece short is normal: alone, it shows nothing.",
          disabled = function() return not QOL.SV().gearCheck end,
          getFunc = function() return QOL.SV().gearSets end,
          setFunc = function(value) QOL.SV().gearSets = value end },
        { type = "checkbox", name = "One monster piece is fine", default = false,
          tooltip = "Tick it if you wear a single monster piece on purpose, for its one-piece bonus: 1 of 2 then shows nothing.",
          disabled = function() return not (QOL.SV().gearCheck and QOL.SV().gearSets) end,
          getFunc = function() return QOL.SV().gearOneMonster end,
          setFunc = function(value) QOL.SV().gearOneMonster = value end },
        { type = "checkbox", name = "No mundus stone", default = true,
          tooltip = "No mundus stone boon on you. Needs the game in English.",
          disabled = function() return not QOL.SV().gearCheck end,
          getFunc = function() return QOL.SV().gearMundus end,
          setFunc = function(value) QOL.SV().gearMundus = value end },
        { type = "checkbox", name = "Armor weight for my role", default = false,
          tooltip = "Uses your group finder role. Tank: warns when fewer than 4 of your 7 armor pieces are heavy. Damage or healer: warns when 4 or more are heavy (still in tank gear?). Otherwise, when Stamina is your highest it wants most pieces medium, when Magicka is your highest most pieces light. Starts off.",
          disabled = function() return not QOL.SV().gearCheck end,
          getFunc = function() return QOL.SV().gearWeight end,
          setFunc = function(value) QOL.SV().gearWeight = value end },
        { type = "header", name = "Look", sub = true },
        { type = "checkbox", name = "Show it as a pop-up", default = true,
          tooltip = "On: a small pop-up with an OK button. Off: chat lines.",
          disabled = function() return not QOL.SV().gearCheck end,
          getFunc = function() return QOL.SV().gearPopup end,
          setFunc = function(value) QOL.SV().gearPopup = value end },
        { type = "button", name = "Check now",
          tooltip = "Checks your gear now, wherever you are, and says so when nothing looks wrong. Also /fqol gearcheck.",
          func = function() QOL.GearCheckNow() end },

        { type = "header", name = "Quest tracker in trials", state = On("trackerHide") },
        Switch("trackerHide", "Hide the quest tracker in trials",
            "Hides the quest tracker (top right) while you are in a trial. It comes back the moment you leave. Your tracked quest stays the same.", QOL.RefreshQuestTracker),
        { type = "checkbox", name = "In group dungeons and arenas too", default = false,
          tooltip = "Also hides it in group dungeons and arenas.",
          disabled = function() return not QOL.SV().trackerHide end,
          getFunc = function() return QOL.SV().trackerDungeons end,
          setFunc = function(value) QOL.SV().trackerDungeons = value; QOL.RefreshQuestTracker() end },

        { type = "header", name = "Quickslot picker", state = On("quickPicker") },
        { type = "description",
          text = "Small boxes on the game screen, one for each slot of your quickslot wheel, with the item's icon and count. The current one has a violet frame. Click a box to make it your quickslot: it only picks it, you still use it with your own key. Clicking needs the mouse cursor, like the side panel. Placed with Move my windows." },
        Switch("quickPicker", "Show the quickslot picker", "Shows the quickslot picker on the game screen (never in menus).", QOL.RefreshQuickPicker),
        { type = "dropdown", name = "Direction", tooltip = "Two columns that run up and down, or two rows that run side by side.",
          choices = { "Side by side", "Up and down" }, choicesValues = { "across", "down" },
          disabled = function() return not QOL.SV().quickPicker end,
          getFunc = function() return QOL.SV().quickDirection end,
          setFunc = function(value) QOL.SV().quickDirection = value; QOL.RefreshQuickPicker() end,
          default = "down" },
        { type = "slider", name = "Size", tooltip = "How big each box is, in pixels.",
          min = 28, max = 64, step = 2,
          disabled = function() return not QOL.SV().quickPicker end,
          getFunc = function() return QOL.SV().quickSize end,
          setFunc = function(value) QOL.SV().quickSize = value; QOL.RefreshQuickPicker() end,
          default = 40 },
        { type = "checkbox", name = "Hide empty wheel slots", default = true,
          tooltip = "On: only the slots that hold something get a box.",
          disabled = function() return not QOL.SV().quickPicker end,
          getFunc = function() return QOL.SV().quickHideEmpty end,
          setFunc = function(value) QOL.SV().quickHideEmpty = value; QOL.RefreshQuickPicker() end },
        { type = "checkbox", name = "Only in group dungeons, trials and arenas", default = false,
          tooltip = "On: the boxes only show in group dungeons, trials and arenas.",
          disabled = function() return not QOL.SV().quickPicker end,
          getFunc = function() return QOL.SV().quickInstances end,
          setFunc = function(value) QOL.SV().quickInstances = value; QOL.RefreshQuickPicker() end },
    }
    QOL.GameSettingsOptions(options)
    for _, option in ipairs(QOL.Theme.ChatOptions()) do options[#options + 1] = option end   -- 2026.12.11: Chat messages box
    -- 1.0.48: every feature (a box with On/Off) and its first switch, for the Start here walkthrough.
    QOL.walkFeatures = {}
    local feature
    for _, option in ipairs(options) do
        if option.type == "header" and not option.sub then
            feature = nil
            if option.state then
                feature = { name = option.name, state = option.state }
                QOL.walkFeatures[#QOL.walkFeatures + 1] = feature
            end
        elseif option.type == "checkbox" and feature and not feature.switch then
            feature.switch = option
        end
    end
    options = Boxes(Grouped(options))   -- 1.0.49: in five groups
    QOL.Theme.MoreOptions(options)
    LAM:RegisterOptionControls("FurysQualityOfLife_Settings", options)
    QOL.Theme.StylePanel(panel)   -- 1.0.17: glyph and Prose Antique title
    -- 1.0.22: the main window, Start here and these settings in one (LibFury, T.SettingsWindow).
    -- It is filled from this same list, so both always hold the same settings.
    local about, overview = QOL.StartGuide()
    QOL.settingsWindow = QOL.Theme.SettingsWindow(options, {
        panel = panel, title = QOL.title, version = QOL.version,
        about = about, overview = overview,
        start = function() QOL.ShowWalkthrough() end,   -- 1.0.48: Start here opens the walkthrough (LibFury 1.0.3)
        startTip = "New here? A short guide through the first setup: every feature with its main switch.\n(also /fqol start)",
        gear = function() QOL.OpenSettings() end,
        gearTip = "The same settings in the game's settings page (also /fqol settings)",
    })
end

-- The game's own settings page (Settings > Addons > Fury's Quality of Life): the main window's gear,
-- /qol settings, the Command Center tiles and the sidebar.
function QOL.OpenSettings()
    QOL.HideStart()
    LibAddonMenu2:OpenToPanel(panel)
end
