-- One list of options, shown through whichever settings library is installed:
-- LibHarvensAddonSettings (PS5, Xbox and PC) or LibAddonMenu-2.0 (PC).
local P = PixelChatLog

local function Options()
    local layout, standard = P.Layout, function() P.Layout(); P.ApplyStandardChat() end
    local list = {}
    local function add(o) list[#list + 1] = o end
    local function section(t) add { kind = "section", label = t } end
    local function check(key, label, tip, after) add { kind = "check", key = key, label = label, tip = tip, after = after } end
    local function slider(key, label, lo, hi, step, tip, unit)
        add { kind = "slider", key = key, label = label, min = lo, max = hi, step = step, tip = tip, unit = unit, after = layout }
    end
    local function color(key, label, tip) add { kind = "color", key = key, label = label, tip = tip, after = layout } end
    local function drop(key, label, items, tip) add { kind = "drop", key = key, label = label, items = items, tip = tip, after = layout } end

    section("Pixel Chat Log")
    check("enabled", "Show the pixel chat", "Turning this off does not bring the standard chat back. The typing bar still appears when you type.", standard)
    check("hideStandard", "Hide the standard chat", "Keeps ESO's own chat window away for good, also while you type. It only returns if you turn this off. Its mail, friends and notification buttons are hidden with it.", standard)
    check("showInMenus", "Keep it on screen in menus", nil, layout)
    add { kind = "button", label = "Add test messages", button = "Test", run = P.TestLines }

    check("allianceIcons", "Faction icons", "The lion, eagle and dragon in front of names.", layout)

    check("smallLetters", "Small letters", "Shows messages as they were typed. Off makes everything capitals.", layout)

    drop("shape", "Box shape", P.SHAPE_NAMES, "The typing bar and hovering messages match it. Colours are under Look.")

    section("Player names")
    add { kind = "drop", key = "nameColor", label = "Name colour", after = layout,
        items = { "Alliance", "My own colour", "Each player", "Channel", "White" },
        names = { "Faction", "My own colour", "Different for each player", "Same as the chat tag", "Same as the message" },
        tip = "Faction only works for players whose alliance the game shares: you, your group, guilds and friends, and players you have looked at or seen in the kill feed. Everyone else gets the chat's colour." }
    color("nameCustom", "My own colour", "Used when Name colour is set to My own colour.")
    check("myNameOn", "Separate colour for my name", "Makes your own messages easy to spot.", layout)
    color("myNameColor", "My name's colour")
    drop("nameStyle", "Names shown", { "Game setting", "Character", "@Name" })

    section("Hovering messages")
    check("pins", "Keep important messages hovering", "A copy shows in a box above the title for a while. The message itself always stays in the chat log. On PC, click the X to clear one, or its name to reply. Answering a whisper clears it too.", layout)
    check("pinWhispers", "Whispers to me")
    check("pinInvites", "Group invites", "Goes away when you answer the invite.")
    check("pinLFG", "LFG messages", "LFG, LFM, LF1M and looking for, in any chat.")
    check("pinName", "Messages with my name")
    check("pinOfficer", "Officer chat")
    add { kind = "edit", key = "pinWords", label = "My own words", tip = "Any words or phrases, with commas between them. For example: scroll, need heals, trebs" }
    add { kind = "slider", key = "pinSeconds", label = "Hover for", min = 0, max = 300, step = 5, unit = "s", tip = "How long a message stays, in seconds. 0 keeps it until you clear it or answer.", after = layout }
    check("pinTimer", "Show time left", "A thin line under the message that shrinks as its time runs out.", layout)
    drop("pinStyle", "Boxes", { "One box", "Separate boxes" }, "One box holds every hovering message together. Separate boxes gives each its own, outlined in its chat's colour.")
    slider("pinMax", "Most at once", 1, 5, 1)
    drop("pinPlace", "Where", { "Above the chat", "Below the chat", "Top of the screen", "Upper middle" })
    add { kind = "button", label = "Clear hovering messages", button = "Clear", run = function() P.Unpin() end }

    section("Position and size")
    slider("textScale", "Text size", P.MIN_TEXT, P.MAX_TEXT, 5, "Makes only the messages and what you type bigger or smaller. The box stays the same size, so bigger words mean fewer lines fit. With a mouse you can also hold Shift and scroll over the box.", "%")
    slider("size", "Box size", P.MIN_SIZE, P.MAX_SIZE, 5, "Makes the whole box and its letters bigger or smaller together. 100 suits most screens. With a mouse you can also hold Ctrl and scroll over the box.", "%")
    check("unlocked", "Unlock (mouse)", "Drag the box to move it, or drag an edge to resize it. With a controller, use the sliders below.", layout)
    slider("x", "Left / right", 0, 100, 0.5, nil, "%")
    slider("y", "Up / down", 0, 100, 0.5, nil, "%")
    slider("letters", "Width", 26, 90, 1, "How many letters fit on a line at 100% text size.")
    slider("rows", "Height", 3, 25, 1, "How many lines are shown at 100% text size.")
    slider("lineHeight", "Line spacing", 10, 20, 1)
    slider("fadeAfter", "Fade when quiet", 0, 120, 5, "Seconds without a message before the box fades out. 0 keeps it on screen.", "s")

    section("Split chat")
    check("split", "Split the box in two", "One chat gets the top part to itself, and all your other chats go below it. The tabs change the bottom part.", layout)
    add { kind = "drop", key = "splitTop", label = "Chat on top", after = layout,
        items = { "group", "whisper", "zone", "guild1", "guild2", "guild3", "guild4", "guild5" },
        names = { "Group", "Whispers", "Zone", "Guild 1", "Guild 2", "Guild 3", "Guild 4", "Guild 5" } }
    slider("splitShare", "Size of the top part", 20, 80, 5, "50 is half and half. Raise Height to fit more lines in both parts.", "%")
    check("splitGrouped", "Only split while in a group", "The box goes back to one chat when you leave your group.", layout)

    section("Tabs and typing")
    check("showTabs", "Show the tabs", "All, zone, group, whispers and one for each of your guilds. A tab lights up when it has something new.", layout)
    add { kind = "drop", key = "tab", label = "Chat on screen", tip = "The same as clicking a tab. Handy with a controller.",
        items = { "all", "zone", "group", "whisper", "guild1", "guild2", "guild3", "guild4", "guild5" },
        names = { "All", "Zone", "Group", "Whispers", "Guild 1", "Guild 2", "Guild 3", "Guild 4", "Guild 5" },
        after = function() P.SelectTab(P.sv.tab, true) end }
    check("whispersEverywhere", "Show whispers in every tab", nil, P.Rewrap)
    check("pixelTyping", "Type in pixel letters", "Turn off to type in the game's normal font.", standard)
    check("typingBar", "Always show the typing bar", "When off, the bar only appears while you type.", layout)
    check("keepHistory", "Keep messages after /reloadui")

    section("Title")
    check("showTitle", "Show the title", nil, layout)
    add { kind = "edit", key = "titleText", label = "Title words", after = layout }
    check("titleIcon", "Speech bubble", nil, layout)
    drop("titleAlign", "Title position", { "Left", "Center", "Right" })
    slider("titleScale", "Title size", 1, 2, 0.25)
    color("titleColor", "Title colour")

    local function opacity(key, label, tip)
        add { kind = "slider", key = key .. "Opacity", label = label, min = 0, max = 100, step = 5, unit = "%", tip = tip, after = layout,
            default = P.defaults[key][4] * 100,
            read = function() return zo_round((P.sv[key][4] or 1) * 100) end,
            write = function(v) local c = P.sv[key]; P.sv[key] = { c[1], c[2], c[3], v / 100 } end }
    end
    section("Backgrounds")
    color("background", "Box background")
    opacity("background", "Box background strength", "0 is fully see-through, 100 is solid.")
    drop("textBack", "Strip behind the words", { "Off", "Fit the words", "Full width" }, "Puts a colour behind each line so it is easier to read.")
    color("textBackColor", "Strip colour")
    opacity("textBackColor", "Strip strength")
    check("whisperTint", "Glow behind whispers to you", nil, layout)
    color("glowColor", "Whisper glow colour")
    opacity("glowColor", "Whisper glow strength")

    color("pinBack", "Hovering message background")
    opacity("pinBack", "Hovering message strength")

    section("New message flash")
    local function replay() P.Layout(); P.ReplayFlash() end
    add { kind = "drop", key = "newEffect", label = "Flash style", items = { "Glow and slide", "Glow", "Slide", "Off" }, tip = "What a new message does when it arrives.", after = replay }
    add { kind = "drop", key = "newColorFrom", label = "Flash colour", items = { "My own colour", "Match the chat", "Rainbow" }, tip = "Match the chat uses the zone, group, guild or whisper colour of the message.", after = replay }
    add { kind = "color", key = "newColor", label = "My own flash colour", after = replay }
    opacity("newColor", "Flash strength")
    slider("newSeconds", "Flash lasts", 0.5, 6, 0.5, nil, "s")
    add { kind = "button", label = "Show the flash", button = "Play", run = P.ReplayFlash }

    section("Look")
    color("border", "Border")
    color("corners", "Corners")
    color("messageColor", "Message words")
    drop("messageStyle", "Colour the words of", { "Whispers only", "Guilds and whispers", "All chats", "Nothing" }, "Everything else uses the Message words colour, which starts white.")
    color("systemColor", "Game and add-on messages")
    for _, c in ipairs({ { "say", "Say", CHAT_CHANNEL_SAY }, { "yell", "Yell", CHAT_CHANNEL_YELL }, { "zone", "Zone", CHAT_CHANNEL_ZONE }, { "group", "Group", CHAT_CHANNEL_PARTY }, { "emote", "Emote", CHAT_CHANNEL_EMOTE }, { "npc", "NPC", CHAT_CHANNEL_MONSTER_SAY } }) do
        add { kind = "color", key = "chatColor_" .. c[1], label = c[2] .. " colour", tip = "For this chat's tag and tab. Starts with the colour from the game's social settings.",
            read = function() return P.ChannelColor(c[3]) end, after = layout }
    end
    color("whisperColor", "Whisper colour")
    for i = 1, 5 do
        add { kind = "color", key = "guildColor" .. i, label = "Guild " .. i .. " colour", tip = "Starts with the colour you picked in the game's social settings. If you never picked one, the guild gets its own colour.",
            read = function() return P.GuildColor(i) end, after = layout }
    end
    add { kind = "drop", key = "tags", label = "Chat tags", items = { "Names", "Full", "Short", "Off" },
        names = { "Guild names", "Guild numbers", "Short", "Off" }, after = layout,
        tip = "Guild names looks like [Zerglings R Us] and [Zerglings R Us Officer Chat]." }
    check("guildTags", "Guild tags", "The guild name or number in front of guild messages.", layout)
    check("guildTabs", "Guild tabs", "G1 to G5 at the top of the box.", layout)
    check("timestamps", "Show the time", nil, layout)

    section("What to show")
    check("say", "Say")
    check("yell", "Yell")
    check("zone", "Zone")
    check("group", "Group")
    check("groupNotes", "Group invites, joins and leaves", "For example: Luna has invited you to a group. They show in the All and Group tabs.")
    check("whisper", "Whispers")
    check("emote", "Emotes")
    for i = 1, 5 do check("guild" .. i, "Guild " .. i, "Includes officer chat.") end
    check("npc", "NPC talk")
    check("system", "Game and add-on messages")
    check("systemTags", "Say who printed a message", "Puts [Game] or the add-on's name in front of messages that no player wrote.", layout)
    check("hideNumbers", "Hide number-only add-on messages", "Some add-ons print bare numbers while they work. Messages from players are never hidden by this.")
    check("kills", "PvP kill feed", "Off by default when Kill Feed Separator is running, so kills stay in their own box.")
    return list
end

function P.BuildSettings()
    local sv = P.sv
    local function get(o) return o.read or function() return P.sv[o.key] end end
    local function set(o)
        return function(v)
            if o.write then o.write(v) else sv[o.key] = v end
            if o.after then o.after() end
        end
    end
    local function getColor(o) return function() local c = o.read and o.read() or P.sv[o.key]; return c[1], c[2], c[3], c[4] or 1 end end
    local function setColor(o) return function(r, g, b, a) sv[o.key] = { r, g, b, a or 1 }; if o.after then o.after() end end end

    local LH, LAM = LibHarvensAddonSettings, LibAddonMenu2
    if LH and (IsConsoleUI() or not LAM) then
        local panel = LH:AddAddon("Pixel Chat Log", { allowDefaults = true, allowRefresh = true, defaultsFunction = P.Reset })
        for _, o in ipairs(Options()) do
            local s = { label = o.label, tooltip = o.tip, default = o.default or o.key and P.defaults[o.key] }
            if o.kind == "section" then s.type = LH.ST_SECTION
            elseif o.kind == "check" then s.type, s.getFunction, s.setFunction = LH.ST_CHECKBOX, get(o), set(o)
            elseif o.kind == "slider" then
                s.type, s.getFunction, s.setFunction = LH.ST_SLIDER, get(o), set(o)
                s.min, s.max, s.step, s.unit = o.min, o.max, o.step, o.unit or ""
                s.format = o.step < 0.5 and "%.2f" or o.step < 1 and "%.1f" or "%d"
            elseif o.kind == "edit" then s.type, s.getFunction, s.setFunction = LH.ST_EDIT, get(o), set(o)
            elseif o.kind == "drop" then
                s.type, s.getFunction, s.items = LH.ST_DROPDOWN, get(o), {}
                for i, value in ipairs(o.items) do
                    s.items[i] = { name = (o.names or o.items)[i], data = value }
                    if o.names and value == s.default then s.default = o.names[i] end
                end
                local apply = set(o)
                if o.names then
                    s.getFunction = function()
                        for i, value in ipairs(o.items) do if value == P.sv[o.key] then return o.names[i] end end
                    end
                end
                s.setFunction = function(_, name)
                    for i, shown in ipairs(o.names or o.items) do if shown == name then apply(o.items[i]) end end
                end
            elseif o.kind == "color" then s.type, s.getFunction, s.setFunction = LH.ST_COLOR, getColor(o), setColor(o)
                s.default = s.default or { getColor(o)() }
            elseif o.kind == "button" then s.type, s.buttonText, s.clickHandler = LH.ST_BUTTON, o.button, function() o.run() end
            end
            panel:AddSetting(s)
        end
    elseif LAM then
        LAM:RegisterAddonPanel("PixelChatLogPanel", {
            type = "panel", name = "Pixel Chat Log", version = "2.4.2", registerForRefresh = true,
        })
        local data = {}
        for _, o in ipairs(Options()) do
            local s = { name = o.label, tooltip = o.tip }
            if o.kind == "section" then s.type = "header"
            elseif o.kind == "check" then s.type, s.getFunc, s.setFunc = "checkbox", get(o), set(o)
            elseif o.kind == "slider" then
                s.type, s.getFunc, s.setFunc = "slider", get(o), set(o)
                s.min, s.max, s.step, s.decimals = o.min, o.max, o.step, o.step < 0.5 and 2 or o.step < 1 and 1 or 0
            elseif o.kind == "edit" then s.type, s.getFunc, s.setFunc, s.isMultiline = "editbox", get(o), set(o), false
            elseif o.kind == "drop" then s.type, s.getFunc, s.setFunc, s.choices = "dropdown", get(o), set(o), o.names or o.items
                if o.names then s.choicesValues = o.items end
            elseif o.kind == "color" then s.type, s.getFunc, s.setFunc = "colorpicker", getColor(o), setColor(o)
            elseif o.kind == "button" then s.type, s.func, s.name = "button", function() o.run() end, o.label
            end
            data[#data + 1] = s
        end
        data[#data + 1] = { type = "button", name = "Reset everything", func = P.Reset, isDangerous = true, warning = "Puts every Pixel Chat Log setting back to how it started." }
        LAM:RegisterOptionControls("PixelChatLogPanel", data)
    end
end
