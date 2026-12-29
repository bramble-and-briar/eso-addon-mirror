-- Pixel Kills: settings menu (works with a controller)
local PK = PixelKills

function PK.CreateSettings()
    local L = LibHarvensAddonSettings
    if not L then return end
    local sv, D = PK.sv, PK.defaults
    local panel = L:AddAddon("Pixel Kills", { allowDefaults = true, allowRefresh = true })

    local function Changed(hype) PK.Preview(hype) end
    local function Section(label) panel:AddSetting({ type = L.ST_SECTION, label = label }) end
    local function Check(key, label, tip, hype, off, after)
        panel:AddSetting({ type = L.ST_CHECKBOX, label = label, tooltip = tip, default = D[key], disable = off,
            getFunction = function() return sv[key] end,
            setFunction = function(v) sv[key] = v if after then after(v) end Changed(hype) end })
    end
    local function Slide(key, label, tip, min, max, step, unit, hype, off)
        panel:AddSetting({ type = L.ST_SLIDER, label = label, tooltip = tip, default = D[key], disable = off,
            min = min, max = max, step = step, unit = unit, format = step < 1 and "%.1f" or "%.0f",
            getFunction = function() return sv[key] end,
            setFunction = function(v) sv[key] = v Changed(hype) end })
    end
    local function Color(key, label, hype, off)
        panel:AddSetting({ type = L.ST_COLOR, label = label, default = D[key], disable = off,
            getFunction = function() return unpack(sv[key]) end,
            setFunction = function(r, g, b, a) sv[key] = { r, g, b, a or 1 } Changed(hype) end })
    end
    local function Choose(key, label, tip, items, off, after)
        local function NameOf(data)
            for _, it in ipairs(items) do if it.data == data then return it.name end end
            return items[1].name
        end
        panel:AddSetting({ type = L.ST_DROPDOWN, label = label, tooltip = tip, items = items, disable = off,
            default = NameOf(D[key]),
            getFunction = function() return NameOf(sv[key]) end,
            setFunction = function(_, name, item)
                if type(item) == "table" then name = item.name or name end
                for _, it in ipairs(items) do if it.name == name then sv[key] = it.data end end
                if after then after() end
            end })
    end
    local function Button(label, text, tip, fn, off)
        panel:AddSetting({ type = L.ST_BUTTON, label = label, buttonText = text, tooltip = tip, clickHandler = fn, disable = off })
    end
    local function noCounter() return not sv.showCounter end
    local function noHype() return not sv.hype end

    Section("Hype words")
    Check("hype", "Show hype words", "Double kill, triple kill and so on. Turn off to keep only the counter.", true, nil,
        function(v) if not v then PK.StopHype() end end)
    Button("Test hype words", "Test", "Press again and again to climb from first blood to the top. Does not change your score.",
        function() PK.Test() end, noHype)
    Choose("pack", "Word style", "Pick a set of words, or Custom to write your own.", {
        { name = "Classic", data = "classic" }, { name = "Savage", data = "savage" },
        { name = "Tamriel", data = "tamriel" }, { name = "Custom", data = "custom" },
    }, noHype, function() PK.Preview(true) end)
    for i, label in ipairs({ "2 kills", "3 kills", "4 kills", "5 kills", "6 or more" }) do
        panel:AddSetting({ type = L.ST_EDIT, label = "Custom: " .. label, maxChars = 20, default = D.custom[i],
            tooltip = "Letters, numbers and simple punctuation. Used when Word style is Custom.",
            disable = function() return noHype() or sv.pack ~= "custom" end,
            getFunction = function() return sv.custom[i] end,
            setFunction = function(v) sv.custom[i] = v or "" end })
    end
    Slide("window", "Time to chain kills", "How long you have to land the next kill for a double, triple and so on.", 5, 60, 1, " sec", false)
    Check("hypeSingle", "Words for single kills", "Also show words when the kill is not part of a chain.", true, noHype)
    Check("hypeSub", "Small second line", "Shows the next goal or a push to keep going.", true, noHype)
    Check("hypeDeath", "Streak ended message", "Shows when you die after 3 or more kills.", true, noHype)
    Check("hypeFx", "Pop, shake and sparks", "Turn off for still words.", true, noHype)
    Slide("hypeSize", "Word size", nil, 1, 8, 0.5, "", true, noHype)
    Slide("hypeTime", "Time on screen", nil, 0.5, 5, 0.5, " sec", true, noHype)
    Slide("hypeX", "Left / right", nil, 0, 100, 1, "%", true, noHype)
    Slide("hypeY", "Up / down", nil, 0, 100, 1, "%", true, noHype)
    Check("hypeHeat", "Colour heats up", "Words go from white to gold, orange, red and beyond as you chain kills.", true, noHype)
    Color("colHype", "Word colour", true, function() return noHype() or sv.hypeHeat end)
    Choose("sound", "Sound", "Plays with the hype words.", {
        { name = "Off", data = "none" }, { name = "Killing blow", data = "BATTLEGROUND_KILL_KILLING_BLOW" },
        { name = "Medal", data = "BATTLEGROUND_MEDAL_RECEIVED" }, { name = "Duel won", data = "DUEL_WON" },
        { name = "Ultimate ready", data = "ABILITY_ULTIMATE_READY" }, { name = "Boss killed", data = "SKILL_XP_BOSS_KILLED" },
    }, noHype, PK.PlayHypeSound)

    Section("Counter")
    Check("showCounter", "Show counter")
    Choose("counterWhere", "Where to show it", nil, {
        { name = "Everywhere", data = "always" }, { name = "PvP only", data = "pvp" },
    }, noCounter, PK.RefreshVisibility)
    Slide("counterSize", "Counter size", nil, 1, 6, 0.5, "", false, noCounter)
    Slide("counterX", "Left / right", nil, 0, 100, 0.5, "%", false, noCounter)
    Slide("counterY", "Up / down", nil, 0, 100, 0.5, "%", false, noCounter)
    if not IsConsoleUI() then
        Check("unlocked", "Drag with mouse", "Unlock, then drag the counter.", false, noCounter, PK.SetUnlocked)
    end
    Check("showKD", "Show K/D ratio", nil, false, noCounter)
    Check("showStreak", "Show streak", "Kills since your last death.", false, noCounter)
    Check("showCombo", "Show chain timer bar", "Drains as your time to chain the next kill runs out.", false, noCounter)
    Check("showFrame", "Show frame", nil, false, noCounter)
    Color("colKills", "Kills colour", false, noCounter)
    Color("colDeaths", "Deaths colour", false, noCounter)
    Color("colText", "K/D colour", false, noCounter)
    Color("colStreak", "Streak and timer colour", false, noCounter)
    Color("colFrame", "Frame colour", false, noCounter)
    Color("colBack", "Background colour", false, noCounter)

    Section("Counting")
    Check("countNPC", "Count monsters too", "Off: only players you land the killing blow on. On: monsters as well.", false, nil, PK.WatchMonsters)
    Button("Reset counter", "Reset", "Back to zero now. It also resets by itself when you log in or swap character.", function() PK.Reset() end)
end
