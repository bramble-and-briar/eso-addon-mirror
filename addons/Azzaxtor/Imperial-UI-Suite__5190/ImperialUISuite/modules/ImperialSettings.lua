-- ImperialSettings (deo Imperial UI Suite)
if ImperialUI.Use("ImperialSettings") then
-- Imperial Settings
-- Jedan meni (Settings > Addons > Imperial Addons) za podesavanja svih Imperial addona.
-- Menja ista podesavanja kao komande i odmah ih primenjuje. Deo za addon koji nije
-- ukljucen se ne prikazuje.

local IS = {}
IS.name = "ImperialSettings"

local EM = EVENT_MANAGER

local function Print(msg)
    d("|cC9A55A[Imperial Settings]|r " .. msg)
end

-- pozovi funkciju ako postoji
local function Call(fn, ...)
    if fn then return fn(...) end
end

-- pokreni komandu addona (npr. "/ibars", "reset")
local function Slash(cmd, args)
    local f = SLASH_COMMANDS and SLASH_COMMANDS[cmd]
    if f then Call(f, args or "") end
end

local function Loaded(addon)
    return type(addon) == "table" and type(addon.sv) == "table"
end

------------------------------------------------------------
-- Pravljenje kontrola
------------------------------------------------------------
local function Check(name, addon, key, apply, tooltip, needsReload)
    return {
        type = "checkbox", name = name, tooltip = tooltip,
        getFunc = function() return addon.sv[key] == true end,
        setFunc = function(v) addon.sv[key] = v; Call(apply, v) end,
        requiresReload = needsReload,
    }
end

local function Slider(name, addon, key, min, max, step, apply, tooltip, decimals)
    return {
        type = "slider", name = name, tooltip = tooltip, min = min, max = max, step = step or 1,
        decimals = decimals or 0,
        getFunc = function() return addon.sv[key] end,
        setFunc = function(v) addon.sv[key] = v; Call(apply, v) end,
    }
end

-- providnost: u podesavanjima 0-1, u meniju 0-100
local function Alpha(name, addon, key, apply)
    return {
        type = "slider", name = name, min = 0, max = 100, step = 5,
        getFunc = function() return math.floor((addon.sv[key] or 0) * 100 + 0.5) end,
        setFunc = function(v) addon.sv[key] = v / 100; Call(apply) end,
    }
end

local function Drop(name, addon, key, choices, values, apply, tooltip)
    return {
        type = "dropdown", name = name, tooltip = tooltip, choices = choices, choicesValues = values,
        getFunc = function() return addon.sv[key] end,
        setFunc = function(v) addon.sv[key] = v; Call(apply, v) end,
    }
end

local function Button(name, func, tooltip)
    return { type = "button", name = name, func = func, tooltip = tooltip, width = "half" }
end

local function Header(name)
    return { type = "header", name = name }
end

local function Text(text)
    return { type = "description", text = text }
end

------------------------------------------------------------
-- Delovi za svaki addon
------------------------------------------------------------
local function BarsSection(IB)
    local layout = function() IB.Layout() end
    local target = function() IB.LayoutTarget(); IB.UpdateTarget() end
    return {
        type = "submenu", name = "|cC9A55ABars|r (health, magicka, stamina, target)",
        controls = {
            Header("Your bars"),
            Slider("Bar width", IB, "width", 150, 900, 10, layout),
            Drop("Numbers on bars", IB, "format", { "Value only", "Value / max", "Value / max (%)" }, { "cur", "curmax", "full" }, layout),
            Check("Show numbers", IB, "showText", layout),
            Check("Smooth bar filling", IB, "smooth", function() IB.RefreshAll() end),
            Check("Red crosshair in combat", IB, "combatReticle", function() IB.UpdateReticle() end),
            Check("Damage shield over the health bar", IB, "shield", function() Slash("/ibars", IB.sv.shield and "shield on" or "shield off") end),
            Check("Locked (can't be moved)", IB, "locked", function(v) IB.SetLocked(v) end),
            Check("Hide the default game bars", IB, "hideDefault", nil, "Applies after /reloadui.", "UI"),
            Button("Reset bars", function() Slash("/ibars", "reset") end),

            Header("Target bar"),
            Check("Show the target bar", IB, "target", target),
            Slider("Target bar width", IB, "targetWidth", 150, 900, 10, target),
            Slider("Target name size", IB, "targetNameSize", 10, 48, 1, target),
            Slider("Size of the line under the name", IB, "targetInfoSize", 8, 36, 1, target),
            Check("Target bar locked", IB, "targetLocked", target),
            Check("Hide the default target frame", IB, "targetHideDefault", nil, "Applies after /reloadui.", "UI"),
            Button("Reset the target bar", function() Slash("/ibars", "target reset") end),

            Header("Companion"),
            Check("Show the companion bar (name and health)", IB, "companion", function() IB.LayoutCompanion() end),
            Slider("Companion bar width", IB, "compWidth", 120, 600, 10, function() IB.LayoutCompanion() end),
            Check("Companion bar locked", IB, "compLocked", function() IB.LayoutCompanion() end,
                "When unlocked, the bar is shown even without a companion so you can place it."),
            Button("Reset the companion bar", function() Slash("/ibars", "companion reset") end),

            Header("DoTs, taunt and merchants"),
            Check("Show your DoTs", IB, "dots", function() IB.UpdateDots() end),
            Drop("DoT icon position", IB, "dotPos", { "Below the target bar", "Above the target name" }, { "below", "above" }, function() IB.UpdateDots() end),
            Slider("DoT icon size", IB, "dotSize", 16, 64, 1, function() IB.UpdateDots() end),
            Slider("Max DoT icons", IB, "dotMax", 1, 16, 1, function() IB.UpdateDots() end),
            Check("Taunt on you (with countdown)", IB, "taunt", function() IB.UpdateTaunt() end),
            Check("\"Merchant\" tag next to vendor names", IB, "merchant", target),
        },
    }
end

local function MinimapSection(IM)
    local draw = function() IM.Draw() end
    return {
        type = "submenu", name = "|cC9A55AMinimap|r",
        controls = {
            Slider("Minimap size", IM, "size", 120, 700, 10, function() IM.Layout() end),
            {
                type = "slider", name = "Zoom (for your current place)", min = 0.3, max = 6, step = 0.05, decimals = 2,
                tooltip = "Zoom is saved separately for overland, city, delve, public and group dungeon.",
                getFunc = function() return IM.GetZoom() end,
                setFunc = function(v) IM.SetZoom(v); Call(draw) end,
            },
            Check("Map rotates", IM, "rotate", draw),
            Drop("Map follows", IM, "follow", { "Camera (mouse)", "Character" }, { "camera", "player" }, draw),
            Check("Pins from the world map", IM, "pois", function() IM.SafeCollectPins(); IM.Draw() end),
            Slider("Pin size", IM, "pinScale", 0.4, 3, 0.1, draw, nil, 1),
            Check("Antiquity dig sites", IM, "digsites", function() IM.SafeCollectPins(); IM.Draw() end),
            Slider("Dig site marker size", IM, "digScale", 0.3, 3, 0.1, draw, nil, 1),
            Check("Group members", IM, "group", draw),
            Check("Map name under the frame", IM, "showZone", function() IM.Layout() end),
            Check("Gold frame around the world map (M)", IM, "worldFrame", function() IM.UpdateWorldFrame() end),
            Check("Locked (can't be moved)", IM, "locked", function(v) IM.SetLocked(v) end),
            Button("Fix rotation direction", function() Slash("/imap", "fix") end, "If map tiles drift apart while you turn."),
            Button("Reset", function() Slash("/imap", "reset") end),
        },
    }
end

local function BossSection(IBT)
    return {
        type = "submenu", name = "|cC9A55AWorld Boss Timer|r",
        controls = {
            {
                type = "checkbox", name = "Show the window",
                getFunc = function() return not IBT.sv.hidden end,
                setFunc = function(v) Call(IBT.SetShown, v) end,
            },
            Slider("Respawn time (seconds)", IBT, "respawn", 30, 900, 1, nil, "Default 306 (5:06)."),
            Check("Alerts before a respawn", IBT, "alerts"),
            Check("Circles on the map", IBT, "mapPins", function() IBT.RefreshPins() end),
            Alpha("Background opacity", IBT, "bgAlpha", function() if IBT.bg then IBT.bg:SetAlpha(IBT.sv.bgAlpha) end end),
            Check("Locked (can't be moved)", IBT, "locked", function() IBT.ApplyLock() end),
            Button("Clear zone timers", function() Slash("/wbt", "clear") end),
            Button("Reset the window", function() Slash("/wbt", "reset") end),
        },
    }
end

local function SkillSection(IST)
    local layout = function() IST.Layout() end
    local dps = function() IST.ApplyDps() end
    return {
        type = "submenu", name = "|cC9A55ASkill Timer & DPS Meter|r",
        controls = {
            Header("Skill timer"),
            Drop("Number position", IST, "pos", { "On the skill icon", "Above the slot" }, { "inside", "above" }, layout,
                "On the icon: the number sits in the middle of the icon, the back bar number small above the slot."),
            Slider("Number size", IST, "fontSize", 10, 48, 1, layout),
            {
                type = "slider", name = "Number height (up +, down -)", min = -100, max = 100, step = 1,
                getFunc = function() return -(IST.sv.offsetY or 0) end,
                setFunc = function(v) IST.sv.offsetY = -v; Call(layout) end,
            },
            Check("Small number for the back bar", IST, "backBar"),
            Check("Dim the slot while active", IST, "dim"),
            Check("Draining gold bar", IST, "progress"),
            Slider("Orange in the last (seconds)", IST, "soonSec", 0, 30, 1),
            Button("Test timers", function() Slash("/ist", "test") end),

            Header("DPS meter"),
            Check("Show the DPS meter", IST, "dps", dps),
            Slider("DPS window size", IST, "dpsScale", 0.5, 3, 0.1, dps, nil, 1),
            Check("DPS window locked", IST, "dpsLocked", dps),
            Button("Center the DPS window", function() Slash("/ist", "dps center") end),
            Button("Clear the DPS result", function() Slash("/ist", "dps reset") end),
        },
    }
end

local function ChatSection(IC)
    local apply = function() IC.lastAlpha = nil; IC.Apply(); IC.UpdateFade() end
    return {
        type = "submenu", name = "|cC9A55AChat|r",
        controls = {
            Check("Imperial chat look", IC, "enabled", apply),
            Alpha("Background opacity", IC, "bgAlpha", apply),
            Slider("Gold frame thickness", IC, "thick", 6, 24, 1, apply),
            Check("Frame fades with the chat", IC, "fade", apply),
            Check("Gold line under the tabs", IC, "tabLine", apply),
            Slider("Tab line height", IC, "tabLineY", 10, 80, 1, apply),
            Check("Frame around the text entry", IC, "entry", apply),
        },
    }
end

local function PriceSection(IP)
    return {
        type = "submenu", name = "|cC9A55APrices (TTC)|r",
        controls = {
            Check("Set the price automatically at the trader", IP, "enabled"),
            Slider("Price adjustment (%)", IP, "adjust", -50, 50, 1, nil, "-5 = 5% below the golden middle, 0 = exactly the middle."),
            Check("Chat line with the price", IP, "chat"),
            Check("\"Imperial price\" in item tooltips", IP, "tooltip"),
        },
    }
end

local function LootSection(IL)
    local apply = function() IL.Apply() end
    return {
        type = "submenu", name = "|cC9A55ALoot|r",
        controls = {
            Check("Show the loot window", IL, "enabled", apply),
            Slider("Minutes an item stays", IL, "keepMin", 1, 120, 1, apply),
            Drop("Lowest quality shown", IL, "minQuality",
                { "All", "White and better", "Green and better", "Blue and better", "Purple and better", "Gold" },
                { 0, 1, 2, 3, 4, 5 }, apply),
            Alpha("Background opacity", IL, "bgAlpha", apply),
            Check("Locked (can't be moved)", IL, "locked", apply),
            Button("New session", function() Slash("/iloot", "reset") end),
        },
    }
end

local function GroupSection(IG)
    local apply = function() IG.Apply() end
    return {
        type = "submenu", name = "|cC9A55AGroup|r",
        controls = {
            Check("Show group frames", IG, "enabled", apply),
            Slider("Size", IG, "scale", 0.5, 3, 0.1, apply, nil, 1),
            Slider("Width", IG, "width", 180, 600, 10, apply),
            Check("Show yourself too", IG, "showSelf", apply),
            Alpha("Background opacity", IG, "bgAlpha", apply),
            Check("Locked (can't be moved)", IG, "locked", apply),
            Check("Hide the default group frames", IG, "hideDefault", nil, "Applies after /reloadui.", "UI"),
            Button("Test group (on/off)", function() Slash("/igroup", "test") end),
            Button("Reset", function() Slash("/igroup", "reset") end),
        },
    }
end

------------------------------------------------------------
-- Pravljenje menija
------------------------------------------------------------
-- Imperial UI Suite (svi delovi u jednom addonu): ukljuci / iskljuci pojedine delove
local function ModulesSection(UI)
    local controls = {
        Text("Turn off the parts you don't use. Takes effect after /reloadui."),
    }
    for _, m in ipairs(UI.modules) do
        local name, label = m[1], m[2]
        if UI.standalone[name] then
            table.insert(controls, Text("|c888888" .. label .. ": the separate add-on is used: " .. name .. ".|r"))
        else
            table.insert(controls, {
                type = "checkbox", name = label,
                getFunc = function() return UI.IsOn(name) end,
                setFunc = function(v) UI.SetOn(name, v) end,
                requiresReload = true,
            })
        end
    end
    table.insert(controls, { type = "button", name = "Apply (/reloadui)", func = function() ReloadUI() end, width = "half" })
    return { type = "submenu", name = "|cC9A55AImperial UI Suite parts|r", controls = controls }
end

function IS.BuildOptions()
    local options = {
        Text("Settings for all Imperial add-ons in one place. Changes apply instantly. "
            .. "To move a window, turn off \"Locked\", close the menu, press . (period) and drag the window."),
    }
    if type(ImperialUI) == "table" and ImperialUI.modules then
        table.insert(options, ModulesSection(ImperialUI))
    end
    local sections = {
        { ImperialBars, BarsSection },
        { ImperialMinimap, MinimapSection },
        { ImperialBossTimer, BossSection },
        { ImperialSkillTimer, SkillSection },
        { ImperialChat, ChatSection },
        { ImperialPrice, PriceSection },
        { ImperialLoot, LootSection },
        { ImperialGroupFrames, GroupSection },
    }
    local count = 0
    for _, s in ipairs(sections) do
        local addon, make = s[1], s[2]
        if Loaded(addon) then
            table.insert(options, make(addon))
            count = count + 1
        end
    end
    if count == 0 then
        table.insert(options, Text("No Imperial add-on is enabled."))
    end
    return options, count
end

local function Register()
    local LAM = LibAddonMenu2
    if not LAM then
        Print("LibAddonMenu-2.0 is missing. Install it (e.g. with Minion).")
        return
    end
    local panel = {
        type = "panel",
        name = "Imperial Addons",
        displayName = "|cC9A55AImperial|r Addons",
        author = "Azzaxtor",
        version = "1.0.1",
        registerForRefresh = true,
    }
    IS.panel = LAM:RegisterAddonPanel("ImperialSettingsPanel", panel)
    local options = IS.BuildOptions()
    LAM:RegisterOptionControls("ImperialSettingsPanel", options)
end

local function OnPlayerActivated()
    EM:UnregisterForEvent(IS.name, EVENT_PLAYER_ACTIVATED)
    Register()
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= "ImperialUISuite" or not ImperialUI.IsOn("ImperialSettings") then return end
    EM:UnregisterForEvent(IS.name, EVENT_ADD_ON_LOADED)
    -- meni pravimo kad si u igri, kad su svi Imperial addoni sigurno spremni
    EM:RegisterForEvent(IS.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    SLASH_COMMANDS["/imperial"] = function()
        if LibAddonMenu2 and IS.panel then
            LibAddonMenu2:OpenToPanel(IS.panel)
        else
            Print("Menu not ready. Check that LibAddonMenu-2.0 is installed.")
        end
    end
end

EM:RegisterForEvent(IS.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

end
