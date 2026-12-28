-- The page in the game's Add-Ons settings. Needs LibHarvensAddonSettings (or its twin, LibVotans).
local PW = PullWarning

function PW.InitSettings()
    local LIB = LibHarvensAddonSettings or LibVotans
    if not LIB or not LIB.AddAddon then return end
    local page = LIB:AddAddon("Pull Warning", { allowDefaults = true, allowRefresh = true })
    if not page then return end
    local sv, D, rows = PW.sv, PW.DEFAULTS, {}

    local function Add(row) rows[#rows + 1] = row end
    local function Section(label) Add({ type = LIB.ST_SECTION, label = label }) end
    local function Button(label, text, tooltip, fn)
        Add({ type = LIB.ST_BUTTON, label = label, buttonText = text, tooltip = tooltip, clickHandler = fn })
    end
    local function Check(label, tooltip, t, key, default, changed)
        Add({ type = LIB.ST_CHECKBOX, label = label, tooltip = tooltip, default = default,
            getFunction = function() return t[key] and true or false end,
            setFunction = function(on)
                t[key] = on
                if changed then changed(on) end
            end })
    end
    local function Slider(label, tooltip, t, key, default, min, max, step, unit, changed)
        Add({ type = LIB.ST_SLIDER, label = label, tooltip = tooltip, default = default,
            min = min, max = max, step = step, unit = unit, format = "%.0f",
            getFunction = function() return t[key] end,
            setFunction = function(value)
                t[key] = math.floor(value + 0.5)
                if changed then changed() end
            end })
    end
    local function Color(c)
        Add({ type = LIB.ST_COLOR, label = c.name, tooltip = "Colour of this text.",
            default = { c[1] / 255, c[2] / 255, c[3] / 255, 1 },
            getFunction = function()
                local r, g, b = PW.Color(c.key)
                return r, g, b, 1
            end,
            setFunction = function(r, g, b)
                local saved = sv.color[c.key]
                saved[1], saved[2], saved[3] = math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5)
            end })
    end

    Button("Move things on screen", "Open", "Drag, resize and recolour with the controller while you see the result.",
        function() SCENE_MANAGER:Show("PullWarningPanel") end)

    Section("Pull warnings")
    Check("Warn for nearby group members", "Also warn when a group member within 15 metres is caught.", sv, "group", D.group)
    Check("Early warning on gap closers", "Rush Of Agony starts with a gap closer. Shows BLOCK? the moment one hits you in PvP. This is the fastest warning, but not every gap closer is a pull.", sv, "gap", D.gap)
    Check("Gap closers on people near you", "Shows BLOCK? when a gap closer hits a GROUP member close to you. The game does not share where other players are, so it cannot do this for people outside your group.", sv, "gapGroup", D.gapGroup)
    Slider("How close", "Distance in metres. Rush Of Agony itself reaches 12.", sv, "gapRange", D.gapRange, 3, 15, 1, "m")
    Check("Also Rush Of Agony on anyone", "Warns on everything the game reports about these sets, even when nobody in your group is hit. Can include pulls by your own alliance.", sv, "wide", D.wide)
    Check("Instant Dark Convergence", "Warns on the first sign of one near you, even if it caught somebody else. The game often hides whose it is, so your own side's can set it off too.", sv, "instantDC", D.instantDC)
    Check("Leap warning", "Warns for Dragon Leap, Take Flight and Ferocious Leap while they are in the air, if the game reports them in time.", sv, "leap", D.leap)
    Check("Charm warning", "Warns for charm coming in, and when you are charmed.", sv, "charm", D.charm)
    Check("Sounds", nil, sv, "sound", D.sound)

    Section("Ground danger ring")
    Check("Show the red rainbow ring", "Marks the area to get out of. The centre is a best guess from who was hit.", sv, "marker", D.marker)
    Slider("Ring strength", nil, sv, "markerStrength", D.markerStrength, 10, 100, 5, "%")

    Section("Enemy AOE colour")
    local MODES = { { name = "Standard (your colour)", data = "off" }, { name = "Pulsing during pulls", data = "pull" }, { name = "Pulsing always in PvP", data = "always" } }
    Add({ type = LIB.ST_DROPDOWN, label = "Enemy AOEs", items = MODES, default = "Standard (your colour)",
        tooltip = "Standard uses the enemy colour you picked in the game's own Gameplay settings. Pulsing cycles a red rainbow. The game has one colour for all enemy AOEs, so every enemy AOE changes, not only the pull. Your own colour comes back afterwards. Flashing colours: pick Standard if you are sensitive to them.",
        getFunction = function()
            for _, m in ipairs(MODES) do if m.data == sv.aoeMode then return m.name end end
        end,
        setFunction = function(_, _, item)
            sv.aoeMode = item.data
            PW.RefreshRainbow()
        end })
    Check("Red rainbow", "Keeps coming back to red. Off gives a plain rainbow.", sv, "aoeRed", D.aoeRed)
    Slider("Seconds per pulse cycle", "Higher is slower and gentler.", sv, "aoeSeconds", D.aoeSeconds, 1, 10, 1, "")

    Section("Colours")
    for _, c in ipairs(PW.COLORS) do Color(c) end

    Section("Position and size")
    local w, h = math.floor(GuiRoot:GetWidth() / 2) - 40, math.floor(GuiRoot:GetHeight() / 2) - 40
    for _, e in ipairs(PW.ELEMENTS) do
        local function Moved() PW.Place(e.key) end
        Slider(e.name .. ": left / right", "0 is the middle of the screen.", sv.pos[e.key], "x", e.x, -w, w, 10, "", Moved)
        Slider(e.name .. ": up / down", "0 is the middle. Lower numbers are higher up.", sv.pos[e.key], "y", e.y, -h, h, 10, "", Moved)
        Slider(e.name .. ": size", nil, sv.size, e.key, 100, 50, 250, 5, "%", Moved)
    end

    Section("Crowd control tracker")
    local function CCChanged() PW.Clear("cc") end
    Check("Show crowd control on you", nil, sv.show, "cc", D.show.cc, CCChanged)
    for _, k in ipairs({ { "stun", "Stuns" }, { "fear", "Fears" }, { "charm", "Charms" }, { "silence", "Silences" },
        { "stagger", "Staggers" }, { "root", "Roots" }, { "snare", "Snares" } }) do
        Check(k[2], nil, sv.control, k[1], D.control[k[1]], CCChanged)
    end

    Section("Hide these stuns")
    for _, m in ipairs(PW.MUTES) do
        Check("Hide " .. m.name, "Turn on to leave this skill out of the tracker.", sv.mute, m.key, false, CCChanged)
    end
    Button("Hide the last one shown", "Hide", "For any skill not listed here: get hit by it, then press this.", function()
        local name = PW.HideLast()
        PW.Print(name and ("Now hiding " .. name) or "Nothing has been shown yet.")
    end)
    Button("Show all of those again", "Reset", "Brings back everything hidden with the button above.", function()
        for id in pairs(sv.hidden) do sv.hidden[id] = nil end
        PW.Print("Hidden skills are back.")
    end)

    Section("Other alerts")
    Check("Blocking indicator", nil, sv.show, "blocking", D.show.blocking)
    Check("CC immunity timer", nil, sv.show, "immune", D.show.immune)
    Check("Immovable timer", "Counts down Immovable potions and the heavy armour skill.", sv.show, "potion", D.show.potion)
    Check("Your set cooldowns", nil, sv.show, "ready", D.show.ready)
    Check("Heal over time count", nil, sv.show, "hots", D.show.hots)
    Check("Enemy Negate warning", nil, sv, "negate", D.negate)
    Check("Vigor ended reminder", nil, sv, "vigor", D.vigor)
    Check("Mount up reminder in Cyrodiil", nil, sv, "mount", D.mount)
    Check("Extras in PvP only", "Pull and charm warnings always work. This covers the rest.", sv, "pvpOnly", D.pvpOnly)

    page:AddSettings(rows)
end
