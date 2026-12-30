-- Settings page (LibAddonMenu; on console it is shown through LibHarvensAddonSettings)
local KFS = KillFeedSeparator

function KFS.CreateSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end -- still works without it, just with default settings

    local sv = KFS.GetSettings()
    local d = KFS.defaults

    local function Check(name, key, tooltip, after)
        return { type = "checkbox", name = name, tooltip = tooltip, default = d[key],
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v; (after or KFS.ApplyStyle)() end }
    end
    local function Slider(name, key, min, max, step, tooltip)
        return { type = "slider", name = name, tooltip = tooltip, min = min, max = max, step = step, default = d[key],
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v; KFS.ApplyStyle() end }
    end
    -- Moving or resizing by hand stops the window following the game chat
    local function Place(name, key, min, max)
        return { type = "slider", name = name, min = min, max = max, step = 5, default = d[key],
            tooltip = "Changing this switches 'Line up with game chat' to Free.",
            getFunc = function() return sv[key] end,
            setFunc = function(v)
                if v == sv[key] then return end
                sv.dock = "free"
                sv[key] = v
                KFS.ApplyLayout()
            end }
    end
    local function Color(name, key)
        local c = d[key]
        return { type = "colorpicker", name = name,
            default = { r = c[1], g = c[2], b = c[3] },
            getFunc = function() return sv[key][1], sv[key][2], sv[key][3] end,
            setFunc = function(r, g, b) sv[key] = { r, g, b }; KFS.ApplyStyle() end }
    end
    local function Edit(name, key, tooltip)
        return { type = "editbox", name = name, tooltip = tooltip, default = d[key], maxChars = 30,
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v; KFS.ApplyStyle() end }
    end
    local function Choice(name, key, tooltip, choices, values, after)
        return { type = "dropdown", name = name, tooltip = tooltip, default = d[key],
            choices = choices, choicesValues = values,
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v; if after then after() end end }
    end

    local screenW, screenH = zo_round(GuiRoot:GetWidth()), zo_round(GuiRoot:GetHeight())

    LAM:RegisterAddonPanel("KillFeedSeparatorPanel", {
        type = "panel", name = "Kill Feed Separator", displayName = "Kill Feed Separator",
        author = "YourNameHere", version = KFS.version,
        registerForRefresh = true, registerForDefaults = true,
        resetFunc = function() KFS.ResetPosition(); KFS.ApplyStyle(); KFS.UpdateVisibility() end,
    })

    LAM:RegisterOptionControls("KillFeedSeparatorPanel", {
        { type = "checkbox", name = "Show window while I change settings",
            tooltip = "Turns itself off when you leave the menu.", default = false,
            getFunc = KFS.IsPreviewing, setFunc = KFS.SetPreview },
        { type = "button", name = "Add test kills", func = KFS.Test },
        { type = "button", name = "Add test bomb", func = KFS.TestBomb },
        { type = "button", name = "Add test Battleground kills", func = KFS.TestBattleground },
        { type = "button", name = "Clear the feed", func = KFS.Clear },

        { type = "header", name = "Separate kill feed and zone chat" },
        { type = "dropdown", name = "Show kill feed in", default = "window",
            tooltip = "Its own box keeps kills out of zone chat. Zone chat puts them back like normal and hides the box.",
            choices = { "Its own box (separate)", "Zone chat (not separate)", "Both" },
            choicesValues = { "window", "chat", "both" },
            getFunc = KFS.GetMode, setFunc = KFS.SetMode },
        Check("Show in Cyrodiil and Imperial City", "showInCyrodiil", "Off leaves kills in normal chat there.", KFS.UpdateVisibility),
        Check("Show in Battlegrounds", "showInBattlegrounds", "Off leaves kills in normal chat there.", KFS.UpdateVisibility),
        Check("Clear feed for each Battleground", "clearInBattlegrounds", "Starts every match with an empty feed."),
        Check("Hide outside PvP", "pvpOnly", nil, KFS.UpdateVisibility),
        Choice("Whose kills", "filter", "Applies to new lines.",
            { "Everyone", "My group and me", "Only me" }, { "all", "group", "me" }),

        { type = "header", name = "Size" },
        { type = "slider", name = "Overall size (%)", min = 20, max = 300, step = 5, default = d.scale,
            tooltip = "Shrinks or grows everything together: box, letters and symbols. 50, 100, 150 and 200 are sharpest.",
            getFunc = function() return sv.scale end, setFunc = KFS.SetScale },
        { type = "button", name = "Smaller", func = function() KFS.SetScale(sv.scale - 10) end },
        { type = "button", name = "Bigger", func = function() KFS.SetScale(sv.scale + 10) end },
        Slider("Text size", "textSize", 5, 40, 1, "Only the letters and symbols, not the box."),
        Slider("Symbol size", "symbolSize", 9, 24, 1, "Alliance symbols next to the names. Letters are 7."),
        Place("Box width", "width", 100, 1200),
        Place("Box height", "height", 40, 900),

        { type = "header", name = "Position" },
        Choice("Line up with game chat", "dock", "Matches the chat size (at 100% overall size) and puts the box next to it.",
            { "Above chat", "Below chat", "Left of chat", "Right of chat", "Free" },
            { "above", "below", "left", "right", "free" }, KFS.ApplyLayout),
        Place("Left / right", "x", 0, screenW),
        Place("Up / down", "y", 0, screenH),
        Check("Lock window", "locked", "Stops it being dragged or resized with the mouse."),

        { type = "header", name = "Title" },
        Check("Show title", "showTitle"),
        Edit("Title text", "title", "Type anything you like, up to 30 letters."),
        Color("Title colour", "titleColor"),
        Slider("Title size (%)", "titleSize", 50, 300, 10, "Only the title. 100 matches the kill lines."),
        Choice("Title position", "titleAlign", nil,
            { "Left", "Centre", "Right" }, { "left", "center", "right" }, KFS.ApplyStyle),
        Check("Show line under title", "titleUnderline"),
        Check("Show skull", "showSkull", "Turn off to show only your title."),
        Color("Skull colour", "skullColor"),

        { type = "header", name = "Box look" },
        Color("Background colour", "bgColor"),
        Slider("Background opacity (%)", "bgOpacity", 0, 100, 5, "0 is fully see-through, 100 is solid."),
        Check("Show pixel border", "showBorder"),
        Color("Border colour", "borderColor"),
        Color("Corner colour", "cornerColor"),
        Slider("Border opacity (%)", "borderOpacity", 0, 100, 5, "Border, corners and the line under the title."),

        { type = "header", name = "Kill lines" },
        Color("Text colour", "textColor"),
        Choice("Icons", "icons", "Battlegrounds use team symbols.",
            { "Alliance and team symbols", "Pixel shields", "None" }, { "symbol", "shield", "none" }, KFS.ApplyStyle),
        Color("EP names and symbols", "epColor"),
        Color("AD names and symbols", "adColor"),
        Color("DC names and symbols", "dcColor"),
        Color("Fire Drakes names and symbols", "fireColor"),
        Color("Pit Daemons names and symbols", "pitColor"),
        Color("Storm Lords names and symbols", "stormColor"),
        Check("Show the @ in names", "showAt"),
        Check("Show location", "showLocation"),
        Check("Show time", "showTime"),
        Slider("Fade lines after (seconds)", "fadeAfter", 0, 120, 5, "0 = never fade."),

        { type = "header", name = "Flicker" },
        Check("Flicker the newest kill", "flickerNewest", "Stops as soon as another kill comes in."),
        Check("Flicker bomb kills", "flickerBombs", "When one player gets several kills almost at once, all of those lines flicker."),
        Slider("Kills that count as a bomb", "bombCount", 2, 12, 1),
        Slider("Bomb time (seconds)", "bombTime", 1, 10, 1, "The kills have to happen within this time."),
        Slider("Flicker length (seconds)", "flickerTime", 1, 3, 1),
    })
end
