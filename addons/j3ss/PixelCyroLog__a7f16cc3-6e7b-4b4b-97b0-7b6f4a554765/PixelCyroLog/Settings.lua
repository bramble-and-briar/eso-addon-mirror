-- Pixel Cyro Log: settings menu, made for a controller. Changing anything shows the preview until
-- you leave the menu. One long list is a lot of scrolling, so it is split over short pages. The
-- first page has what you change most, and nothing ever needs typing.
local P = PixelCyroLog

function P.InitSettings()
    local L = LibHarvensAddonSettings
    if not L and type(LibVotans) == "table" and LibVotans.AddAddon then L = LibVotans end
    if not L then return end
    local sv, D = P.sv, P.defaults

    local function Show()
        P.menuPreview = true
        P.SetPreview(true)
    end

    local pages, panel = {}, nil
    -- They sort by name, so the numbers keep them together and in order
    local function Page(name)
        local page = L:AddAddon(name, { allowDefaults = true, allowRefresh = true })
        if page then
            panel = page
            pages[#pages + 1] = page
        end
    end
    local function Refresh()
        for _, page in ipairs(pages) do
            if page.UpdateControls then page:UpdateControls() end
        end
    end
    Page("Pixel Cyro Log")
    if not panel then return end

    -- Options that do nothing right now are greyed out. "needed" is the switch (or question) they depend on.
    local needed
    local function Needs(key) needed = key end
    local function Disabled(key)
        local switch = needed
        if type(switch) == "function" then return function() return not switch() end end
        if not switch or switch == key then return nil end
        return function() return not sv[switch] end
    end
    local function Section(label)
        needed = nil
        panel:AddSetting({ type = L.ST_SECTION, label = label })
    end
    local function Check(key, label, tooltip, after)
        panel:AddSetting({
            type = L.ST_CHECKBOX, label = label, tooltip = tooltip, default = D[key], disable = Disabled(key),
            getFunction = function() return sv[key] end,
            setFunction = function(value)
                sv[key] = value
                if after then after() end
                Show()
            end,
        })
    end
    local function Slider(key, label, tooltip, min, max, step, format, unit, after)
        panel:AddSetting({
            type = L.ST_SLIDER, label = label, tooltip = tooltip, default = D[key], disable = Disabled(key),
            min = min, max = max, step = step, format = format or "%d", unit = unit or "",
            getFunction = function() return sv[key] end,
            setFunction = function(value)
                sv[key] = value
                if after then after() end
                Show()
            end,
        })
    end
    local function Color(key, label)
        panel:AddSetting({
            type = L.ST_COLOR, label = label, tooltip = "Pick any colour.", default = { D[key][1], D[key][2], D[key][3], 1 },
            getFunction = function() return sv[key][1], sv[key][2], sv[key][3], 1 end,
            setFunction = function(r, g, b)
                -- the same table is kept so lines already in the log change too
                sv[key][1], sv[key][2], sv[key][3] = r, g, b
                Show()
            end,
        })
    end

    local function Button(label, text, tooltip, click)
        panel:AddSetting({ type = L.ST_BUTTON, label = label, buttonText = text, tooltip = tooltip, clickHandler = click })
    end
    -- "names" is the list to pick from, "get" and "set" work with the place in that list
    local function Pick(label, tooltip, names, default, get, set)
        local items = {}
        for i, name in ipairs(names) do items[i] = { name = name, data = i } end
        panel:AddSetting({
            type = L.ST_DROPDOWN, label = label, tooltip = tooltip, items = items, default = names[default],
            getFunction = function() return names[get()] end,
            setFunction = function(_, picked, item)
                for i, name in ipairs(names) do
                    if name == picked or (item and item.data == i) then set(i) end
                end
                Show()
            end,
        })
    end

    local AD, EP, DC = P.ALLIANCE[ALLIANCE_ALDMERI_DOMINION].color, P.ALLIANCE[ALLIANCE_EBONHEART_PACT].color, P.ALLIANCE[ALLIANCE_DAGGERFALL_COVENANT].color
    local function TestDrop() P.Alert("alertDrop", { { "@METRO", EP }, { " DROPPED ", sv.colText }, { "", AD, icon = "scroll" }, { "MNEM", AD } }, true) end
    local function TestPlaced() P.Alert("alertPlaced", { { "DC", DC }, { " PLACED ", sv.colText }, { "", EP, icon = "scroll" }, { "GHARTOK", EP }, { " AT ASH", sv.colText } }, true) end
    local function TestHammer() P.Alert("hammerAlert", P.HammerParts("HAMMER HAS SPAWNED!"), true) end
    local function TestAlert()
        if sv.hammerAlert then TestHammer() elseif sv.alertDrop then TestDrop() else TestPlaced() end
    end

    -- Everything you can show or hide
    local ALL = {}
    local function Toggle(key, label, tooltip, after)
        ALL[#ALL + 1] = key
        Check(key, label, tooltip, after)
    end
    local function SetAll(value)
        for _, key in ipairs(ALL) do sv[key] = value end
        P.WatchChat()
        Show()
        Refresh()
    end

    -- Ready made choices for what is on the panel. Warnings stay how you set them.
    local LOOKS = { "Normal", "Everything", "Only fights", "Only the log", "My own" }
    local FIGHT_KEYS = { showTitle = true, rowKills = true, showField = true, showFights = true }
    local function LookValue(look, key)
        if key:find("^alert") or key == "hammerAlert" then return sv[key] end
        if look == 1 then return D[key] end
        if look == 2 then return true end
        local top = key:find("^row") or key == "showTitle" or key == "showField" or key == "showFights" or key == "showLog"
        if not top then return D[key] end
        if look == 3 then return FIGHT_KEYS[key] or false end
        return key == "showTitle" or key == "showLog"
    end
    local function GetLook()
        for look = 1, 4 do
            local same = true
            for _, key in ipairs(ALL) do same = same and sv[key] == LookValue(look, key) end
            if same then return look end
        end
        return 5
    end
    local function SetLook(look)
        if look == 5 then return end
        for _, key in ipairs(ALL) do sv[key] = LookValue(look, key) end
        P.WatchChat()
    end

    local SPOTS = {
        { "Normal", D.x, D.y }, { "Top left", 2, 2 }, { "Top middle", 50, 2 }, { "Top right", 98, 2 },
        { "Left side", 2, 35 }, { "Middle", 50, 35 }, { "Right side", 98, 35 },
        { "Bottom left", 2, 98 }, { "Bottom middle", 50, 98 }, { "Bottom right", 98, 98 }, { "My own" },
    }
    local spotNames = {}
    for i, spot in ipairs(SPOTS) do spotNames[i] = spot[1] end
    local function GetSpot()
        for i, spot in ipairs(SPOTS) do
            if spot[2] == sv.x and spot[3] == sv.y then return i end
        end
        return #SPOTS
    end

    ------------------------------------------------------------------ page 1
    Section("Quick settings")
    Check("enabled", "Turn on", "Shows only in Cyrodiil.", function() P.CheckZone() end)
    panel:AddSetting({
        type = L.ST_CHECKBOX, label = "Preview", tooltip = "Shows an example fight. Goes away when you leave the menu.", default = false,
        getFunction = function() return P.preview end,
        setFunction = function(value)
            P.menuPreview = value
            P.SetPreview(value)
        end,
    })
    Pick("What it shows", "A ready made choice. The other pages have a switch for every single thing.", LOOKS, 1, GetLook, SetLook)
    Pick("Where it is", "Pick a spot. Page 5 can move it exactly.", spotNames, 1, GetSpot, function(i)
        if SPOTS[i][2] then sv.x, sv.y = SPOTS[i][2], SPOTS[i][3] end
    end)
    Slider("scale", "Size", "Makes everything smaller or bigger together. Page 5 can set it exactly.", 30, 400, 5, "%d", "%")
    Slider("bgOpacity", "Background", "0 is fully see-through.", 0, 100, 5, "%d", "%")
    Slider("lines", "Log lines", "How many lines you see.", 1, 15, 1)
    Button("Clear log", "Clear", "Empties the log, the tick totals and the kills.", function() P.Clear() end)

    Section("Compact mode")
    Check("compact", "Compact mode", "A much smaller box: icons and numbers, short words, thin flag bars. Your normal look is kept for when you turn it off.")
    Needs("compact")
    Slider("compactWidth", "Compact: width", "Only used in compact mode.", 22, 60, 1)
    Slider("compactCards", "Compact: fights shown", "Only used in compact mode.", 0, 3, 1)
    Slider("compactFields", "Compact: map fights shown", "Only used in compact mode.", 0, 3, 1)
    Slider("compactLines", "Compact: log lines", "Only used in compact mode. 0 hides the log.", 0, 10, 1)

    ------------------------------------------------------------------ page 2
    Page("Pixel Cyro Log 2: Panel")
    Section("Everything at once")
    Button("Show everything", "Show all", "Turns on every switch on pages 2, 3 and 4.", function() SetAll(true) end)
    Button("Hide everything", "Hide all", "Turns off every switch on pages 2, 3 and 4, so you can turn on only what you want.", function() SetAll(false) end)

    Section("Top part")
    Toggle("showTitle", "Title", "The word at the top.")
    Toggle("rowDef", "D-tick total", "Your defense tick AP since you logged in.")
    Toggle("rowOff", "O-tick total", "Your offense tick AP since you logged in.")
    Toggle("rowHammer", "Hammer", "Who has the hammer.")
    Toggle("hammerTimer", "Hammer timer", "How long it has been up, or about when it comes back.")
    Toggle("hammerLife", "Hammer time left bar", "About how long until it leaves. A guess, because the game does not share it.")
    Toggle("hammerEnergy", "Hammer energy bar", "The real energy. Always works when you hold it, for others only when the game shares it.")
    Toggle("rowScrolls", "Scrolls", "The six scrolls, two for each alliance.")
    Toggle("scrollNames", "Scroll names", "Off shows only the six icons, on one line.")
    Toggle("scrollAway", "Who took a scroll", "A line for each scroll that is carried, taken or on the ground.")
    Toggle("rowLowPop", "Low population", "An icon next to each alliance that has the low population bonus. Hidden while nobody has it.")
    Toggle("rowPop", "Population bars", "The same bars as the campaign list, checked once a minute.")
    Toggle("rowActive", "Players seen", "Different players seen in the last 10 minutes. The real number is higher, because the game does not share it.")

    Section("Live fights")
    Toggle("showFights", "The whole fight part", "Off hides everything about live fights.")
    Needs("showFights")
    Toggle("showFlags", "Flag bars", "Smooth bars that fill as each flag flips.")
    Toggle("showPercent", "Flag percent", "The number on the bar. ABOUT means you are too far away for the exact one.")
    Toggle("showWords", "Flag words", "First flag flipping, first flag complete, keep flipped.")
    Toggle("showSiege", "Siege", "Siege on each side, in alliance colours.")
    Toggle("showPeople", "Players at the keep", "Players seen there in the last 2 minutes.")
    Toggle("showOnFlag", "Players on your flag", "How many are on the flag you are standing at.")
    Toggle("showKills", "Kills in this fight", "Kills by each alliance at that keep.")
    Toggle("showResources", "Resource fights", "Also show a farm, mine or mill when you are at it.")
    Slider("cards", "Fights shown", "How many keeps under attack you see at once. 0 hides them.", 0, 3, 1)

    Section("Fights on the map")
    Toggle("showField", "Fights on the map", "Every fight on the map, at keeps and in open fields: who, how big and where.")
    Needs("showField")
    Slider("fieldCount", "Map fights shown", "How many you see at once, the biggest first.", 0, 6, 1)
    Slider("fieldMin", "Smallest map fight", "By deaths: 1 small (4 to 7), 2 average (8 to 9), 3 big (10 to 13), 4 huge (14 to 20), 5 zerg (21 and up).", 1, 5, 1)

    Section("Kills")
    Toggle("rowKills", "Kills right now", "Kills by each alliance in the fights going on now. Fades when they end.")
    Slider("killFade", "Kills fade after", "Seconds without a kill before a fight counts as over and its kills fade.", 20, 300, 10, "%d", " s")

    ------------------------------------------------------------------ page 3
    Page("Pixel Cyro Log 3: Log")
    Section("Log lines")
    Toggle("showLog", "The whole log", "Off hides every log line.")
    Needs("showLog")
    Toggle("logDef", "D-ticks", "Your defense ticks, with the AP and the keep.")
    Toggle("logOff", "O-ticks", "Your offense ticks, with the AP and the keep.")
    Toggle("logAttack", "Under attack", "When a fight starts at a keep.")
    Toggle("logHeld", "Keep held", "When a fight ends and the keep did not flip.")
    Toggle("logFight", "Fight result", "The kill count of each side when a fight is over.")
    Toggle("logKeeps", "Keep flips", "Keeps changing alliance.")
    Toggle("logOutposts", "Outpost flips", "Outposts changing alliance.")
    Toggle("logResources", "Resource flips", "Farms, mines and mills changing alliance.")
    Toggle("logTowns", "Town and bridge flips", "Towns, bridges and milegates.")
    Toggle("logScrolls", "Scroll grabbed or dropped", "Who picked it up or dropped it.")
    Toggle("logScrollCaps", "Scroll capped or returned", "Where it ended up.")
    Toggle("logHammer", "Hammer", "Spawned, picked up, dropped and gone.")
    Toggle("logEmperor", "Emperor", "Crowned and dethroned.")
    Toggle("logField", "Big fights on the map", "When a fight on the map becomes big, huge or a zerg fight, and where.")
    Toggle("logPop", "Population bar changes", "When an alliance gains or loses a bar and it stays that way for about a minute.")
    Toggle("logCallouts", "Zone chat callouts", "Lines like 3 ep fd glade or ad ballgroup glade from zone chat. Off means chat is not read at all.", function() P.WatchChat() end)
    Toggle("logCrossings", "Milegates and bridges", "When one is destroyed or repaired.")
    Toggle("logCamps", "Camps", "When a camp is placed, being destroyed, burnt or gone. You only see the camps that are on your own map.", function() P.WatchChat() end)
    Toggle("logLowPop", "Low population", "When an alliance gets or loses the bonus.")
    Toggle("logSiege", "Siege", "A siege line that updates itself. The live fights already show siege.")
    Toggle("logGates", "Scroll gates", "Gates opening and closing.")

    Section("Flips and holds by alliance")
    Needs("showLog")
    Toggle("logAD", "Aldmeri Dominion", "Lines about AD taking or holding something.")
    Toggle("logEP", "Ebonheart Pact", "Lines about EP taking or holding something.")
    Toggle("logDC", "Daggerfall Covenant", "Lines about DC taking or holding something.")

    Section("Log style")
    Needs("showLog")
    Check("newestTop", "Newest on top", "Off puts new lines at the bottom.")
    Check("showIcons", "Icons", "Small pixel icon on each line.")
    Check("showAge", "Time", "How long ago it happened.")
    Check("blink", "Blink new lines", "New lines blink for a moment.")
    Slider("fadeMinutes", "Hide old lines", "Minutes until a line goes away. 0 keeps them.", 0, 30, 1, "%d", " min")
    Slider("siegeMin", "Siege needed", "The siege line only shows once a keep has this much siege.", 1, 20, 1)

    ------------------------------------------------------------------ page 4
    Page("Pixel Cyro Log 4: Warnings")
    Section("What gives a warning")
    Toggle("hammerAlert", "Hammer spawned", "Warns you when the hammer spawns or shows on the map.", TestHammer)
    Toggle("alertEmperor", "Emperor", "Warns you when someone is crowned emperor or dethroned.", function()
        P.Alert("alertEmperor", { { "", EP, icon = "crown" }, { "BURRITO633", EP }, { " CROWNED EMP! GGS", sv.colFlag } }, true)
    end)
    Toggle("alertCrossings", "Milegate or bridge", "Warns you when a milegate or bridge is destroyed or repaired.", function()
        P.Alert("alertCrossings", { { "", sv.colAttack, icon = "bridge" }, { "ALESSIA BRIDGE", sv.colText }, { " HAS BEEN DESTROYED!", sv.colAttack } }, true)
    end)
    Toggle("alertTaken", "Scroll picked up", "Warns you when someone takes a scroll.", function()
        P.Alert("alertTaken", { { "@METRO", EP }, { " TOOK ", sv.colText }, { "", AD, icon = "scroll" }, { "MNEM", AD } }, true)
    end)
    Toggle("alertDrop", "Scroll dropped", "Warns you when someone drops a scroll.", TestDrop)
    Toggle("alertPlaced", "Scroll placed", "Warns you when a scroll is placed in a keep or returned home.", TestPlaced)
    Toggle("alertField", "Huge or zerg fight", "Warns you when a fight on the map becomes huge or a zerg fight.", function()
        P.Alert("alertField", { { "", sv.colFlag, icon = P.previewFields[1].icon }, { "HUGE FIGHT ", sv.colFlag }, { "BRUMA OUTSKIRTS", sv.colText } }, true)
    end)
    Toggle("alertCallouts", "Zone chat callout", "Also shows callouts from zone chat as a warning.", function()
        P.WatchChat()
        P.Alert("alertCallouts", { { "", EP, icon = "callout" }, { "@MINA", sv.colValue }, { " HAS SPOTTED", sv.colAge }, { " 3 EP", EP }, { " FD", sv.colFlag }, { " GLADE!", sv.colText } }, true)
    end)

    Section("Where and how big")
    local places = {}
    for i, name in ipairs(P.ALERT_PLACES) do places[i] = { name = name, data = i } end
    panel:AddSetting({
        type = L.ST_DROPDOWN, label = "Where warnings show", tooltip = "In the box, outside it, or both.", items = places, default = P.ALERT_PLACES[D.alertPlace],
        getFunction = function() return P.ALERT_PLACES[sv.alertPlace] end,
        setFunction = function(_, name, item)
            for i, place in ipairs(P.ALERT_PLACES) do
                if place == name or (item and item.data == i) then sv.alertPlace = i end
            end
            TestAlert()
            Show()
        end,
    })
    Needs(function() return sv.alertPlace ~= 3 end)
    Slider("sizeAlert", "Size in the box", "Shrinks by itself if a warning would not fit.", 40, 300, 5, "%d", "%", TestAlert)
    Needs(function() return sv.alertPlace >= 3 end)
    Slider("alertSize", "Size outside", "How big it is outside the box.", 1, 14, 0.5, "%.1f", nil, TestAlert)
    Slider("alertX", "Outside: left / right", "50 is the middle.", 0, 100, 1, "%d", nil, TestAlert)
    Slider("alertY", "Outside: up / down", "0 is the top of the screen.", 0, 100, 1, "%d", nil, TestAlert)

    Section("Hammer times")
    Slider("hammerHours", "Hours until it comes back", "A guess, because the game does not share it. Changes by itself when you see the hammer leave and come back.", 2, 8, 0.5, "%.1f", " h")
    Slider("lifeMinutes", "Minutes it stays", "Used for the time left bar.", 10, 90, 5, "%d", " min")

    ------------------------------------------------------------------ page 5
    Page("Pixel Cyro Log 5: Size and look")
    Section("Exact place")
    Slider("x", "Left / right", "0 is the left side, 100 is the right side.", 0, 100, 1)
    Slider("y", "Up / down", "Where the top of the box is. 0 is the top of the screen.", 0, 100, 1)

    Section("Exact size")
    Slider("scale", "Whole box", "The same as Size on the first page, in small steps.", 30, 400, 1, "%d", "%")
    Slider("width", "Box width", "Narrower or wider without changing the words.", 22, 80, 1)
    Slider("spacing", "Space between lines", "Below 0 pulls the lines closer together.", -2, 12, 0.5, "%.1f")
    Slider("sizeTitle", "Title size", "Only the title.", 40, 300, 5, "%d", "%")
    Slider("sizeTop", "Top part size", "Ticks, hammer and scrolls.", 40, 300, 5, "%d", "%")
    Slider("sizeFight", "Fight part size", "Keeps, flag bars, siege and players.", 40, 300, 5, "%d", "%")
    Slider("barHeight", "Flag bar height", "Thinner or thicker flag bars.", 6, 40, 1)
    Slider("siegeSize", "Siege icon size", "Only the siege icons.", 10, 50, 1)
    Slider("sizeLog", "Log part size", "The log lines at the bottom.", 40, 300, 5, "%d", "%")
    panel:AddSetting({
        type = L.ST_BUTTON, label = "Normal sizes", buttonText = "Reset", tooltip = "Puts every size back to normal. Colours and switches stay.",
        clickHandler = function()
            for _, key in ipairs({ "scale", "width", "spacing", "sizeTitle", "sizeTop", "sizeFight", "barHeight", "siegeSize", "sizeLog", "sizeAlert", "alertSize" }) do sv[key] = D[key] end
            Show()
            Refresh()
        end,
    })

    Section("Background and frame")
    Color("colBg", "Background colour")
    Check("showBorder", "Frame", "Pixel frame and the lines between parts.")
    Color("colBorder", "Frame colour")
    Color("colCorner", "Corner colour")
    Color("colBarFrame", "Flag bar frame when nobody is pushing")

    Section("Title")
    local titles = {}
    for i, name in ipairs(P.TITLES) do titles[i] = { name = name, data = i } end
    panel:AddSetting({
        type = L.ST_DROPDOWN, label = "Title word", tooltip = "Pick what it says.", items = titles, default = P.TITLES[D.title],
        getFunction = function() return P.TITLES[sv.title] end,
        setFunction = function(_, name, item)
            for i, title in ipairs(P.TITLES) do
                if title == name or (item and item.data == i) then sv.title = i end
            end
            Show()
        end,
    })
    Color("colTitle", "Title colour")

    Section("Word colours")
    Color("colFlag", "Keep flipped words")
    Color("colText", "Names and text")
    Color("colValue", "Numbers")
    Color("colAge", "Time and small words")
    Color("colDef", "D-tick")
    Color("colOff", "O-tick")
    Color("colAttack", "Under attack")
    Color("colSiege", "Siege")
    Color("colHammer", "Hammer")
    Color("colScroll", "Scrolls")
    Color("colLowPop", "Low population")
end
