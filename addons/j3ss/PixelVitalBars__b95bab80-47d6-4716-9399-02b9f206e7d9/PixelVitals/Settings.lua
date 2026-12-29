local PV = PixelVitals

function PV.CreateSettings()
    local LHAS = LibHarvensAddonSettings
    if not LHAS then return end -- the bars still work without the menu

    local sv, defaults = PV.sv, PV.defaults
    local panel = LHAS:AddAddon("Pixel Vitals", { allowDefaults = true, allowRefresh = true })

    local function Section(label)
        panel:AddSetting({ type = LHAS.ST_SECTION, label = label })
    end

    local function Slider(label, key, min, max, step, tooltip)
        panel:AddSetting({
            type = LHAS.ST_SLIDER, label = label, tooltip = tooltip,
            min = min, max = max, step = step, format = "%d",
            default = defaults[key],
            getFunction = function() return sv[key] end,
            setFunction = function(value)
                -- Land exactly on a step, so everything stays on whole pixels.
                sv[key] = zo_clamp(zo_floor((value - min) / step + 0.5) * step + min, min, max)
                PV.ApplyLayout()
            end,
        })
    end

    local function Check(label, key, tooltip)
        panel:AddSetting({
            type = LHAS.ST_CHECKBOX, label = label, tooltip = tooltip,
            default = defaults[key],
            getFunction = function() return sv[key] end,
            setFunction = function(value) sv[key] = value PV.ApplyLayout() end,
        })
    end

    local function Choice(label, key, items, tooltip)
        local function NameOf(data)
            for _, item in ipairs(items) do
                if item.data == data then return item.name end
            end
            return items[1].name
        end
        panel:AddSetting({
            type = LHAS.ST_DROPDOWN, label = label, tooltip = tooltip, items = items,
            default = NameOf(defaults[key]),
            getFunction = function() return NameOf(sv[key]) end,
            -- Go by the name, which is always sent, even by Reset to Defaults.
            setFunction = function(_, name)
                for _, item in ipairs(items) do
                    if item.name == name then
                        sv[key] = item.data
                        PV.ApplyLayout()
                        return
                    end
                end
            end,
        })
    end

    local function Color(label, key)
        panel:AddSetting({
            type = LHAS.ST_COLOR, label = label,
            default = { unpack(defaults[key]) },
            getFunction = function() return unpack(sv[key]) end,
            setFunction = function(r, g, b) sv[key] = { r, g, b, 1 } PV.ApplyLayout() end,
        })
    end

    panel:AddSetting({
        type = LHAS.ST_CHECKBOX,
        label = "Preview bars",
        tooltip = "Shows the bars moving on screen while you change settings. Turns itself off when you leave the menu.",
        default = false,
        getFunction = function() return PV.preview end,
        setFunction = function(value) PV.SetPreview(value) end,
    })

    Section("Position")
    Slider("Left / right", "offsetX", -960, 960, 2, "0 is the middle of the screen.")
    Slider("Up / down", "offsetY", -540, 540, 2, "0 is the middle of the screen. Higher numbers move it down.")

    Section("Size")
    Slider("Health width", "healthWidth", 120, 700, 4)
    Slider("Health height", "healthHeight", 16, 60, 2)
    Slider("Magicka and stamina width", "powerWidth", 100, 500, 4, "Width of each bar.")
    Slider("Magicka and stamina height", "powerHeight", 16, 60, 2)
    Slider("Pixel size", "pixel", 1, 4, 1, "Bigger numbers give chunkier pixels.")
    Slider("Roundness", "roundness", 0, 100, 10, "100 is fully round, 0 is square.")

    Section("Bars")
    Check("Show health", "showHealth", "Turn off to hide this health bar.")
    Check("Show magicka", "showMagicka", "Turn off to hide this magicka bar.")
    Check("Show stamina", "showStamina", "Turn off to hide this stamina bar.")
    Choice("Drain direction", "direction", {
        { name = "Like the game", data = "game" },
        { name = "Left to right", data = "left" },
    }, "Like the game: health drains in to the middle, magicka and stamina drain towards each other.")
    Check("Show damage shields", "showShield", "Shields add on to the end of your health, like the game shows them.")
    Check("Show trauma", "showTrauma", "The part of your health covered by trauma, which must be healed through first.")
    Check("Show healing blocked", "showNoHeal", "Darkens health and turns its outline red while you can't be healed.")
    Check("Hide the game's bars", "hideStock", "Hides the default health, magicka and stamina. Werewolf, mount and siege bars stay.")
    Check("Hide when full", "hideWhenFull", "Fades the bars out when everything is full and you are out of combat.")

    Section("Numbers and icons")
    local styles = {
        { name = "24.6K", data = "short" },
        { name = "24,613", data = "full" },
        { name = "87%", data = "percent" },
        { name = "24.6K 87%", data = "shortPercent" },
        { name = "24,613 87%", data = "fullPercent" },
        { name = "87% 24.6K", data = "percentShort" },
        { name = "Off", data = "off" },
    }
    Choice("Health numbers", "healthText", styles)
    Choice("Magicka numbers", "magickaText", styles)
    Choice("Stamina numbers", "staminaText", styles)
    Check("Cute icons", "showIcons", "A heart, stars and a lightning bolt beside the numbers.")
    Slider("Icon size", "iconSize", 12, 60, 2)
    Slider("Number size", "textPixel", 1, 5, 1)

    Section("Colours")
    Color("Health", "health")
    Color("Magicka", "magicka")
    Color("Stamina", "stamina")
    Color("Damage shield", "shield")
    Color("Trauma", "trauma")
    Color("Outline", "outline")
    Color("Numbers", "text")
end
