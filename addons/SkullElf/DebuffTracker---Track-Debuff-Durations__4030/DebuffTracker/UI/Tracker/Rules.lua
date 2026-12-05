-- The Conditions tab: rules "if <property> <operator> <value> then <action>".

local DT = DebuffTracker
local UI = DT.UI
local W = UI.W
local U = DT.Util
local C = DT.Const
local S = DT.Schema
local P = DT.Profiles
local D_NO_WINDOW = DT.Displays.NO_WINDOW
local L = DT.L
local WM = WINDOW_MANAGER
local TP = UI.TrackerPage
local T, TR, DS, TriggerIndex = TP.T, TP.TR, TP.DS, TP.TriggerIndex

------------------------------------------------------------------------------
-- Conditions editor
------------------------------------------------------------------------------

local function SoundOptions()
    local opts = { { "", L("(none)") } }
    local seen = {}
    for _, n in ipairs(C.FAVORITE_SOUNDS) do
        if SOUNDS[n] then opts[#opts + 1] = { n, "* " .. n }; seen[n] = true end
    end
    for _, n in ipairs(C.SoundNames()) do
        if not seen[n] then opts[#opts + 1] = { n, n } end
    end
    return opts
end
local soundOptionsCache
local function Sounds()
    soundOptionsCache = soundOptionsCache or SoundOptions()
    return soundOptionsCache
end

local function ActionKind(action)
    local a = C.Find(C.CONDITION_ACTIONS, action)
    return a and a[3] or "none"
end

local function PropKind(prop)
    local p = C.Find(C.CONDITION_PROPS, prop)
    return p and p[3] or "number"
end

local function ConditionsEditor(panel, width)
    local container = WM:CreateControl(nil, panel.content, CT_CONTROL)
    container:SetDimensions(width, 10)
    local ROW_H, AND_H = 74, 34
    local function RowH(rule) return ROW_H + (type(rule) == "table" and rule.also and AND_H or 0) end
    local PROP_OPTIONS = {}
    for _, pr in ipairs(C.CONDITION_PROPS) do PROP_OPTIONS[#PROP_OPTIONS + 1] = { pr[1], pr[2] } end
    local list = W.NewList(container, width, RowH, function(p, i)
        local function Rule() return T().conditions[i] end
        local r = {}
        r.control = WM:CreateControl(nil, p, CT_CONTROL)
        r.control:SetDimensions(width, ROW_H - 6)
        local bg = W.Backdrop(r.control, { 0.09, 0.1, 0.11, 0.9 }, { 0.22, 0.24, 0.27, 1 }, 1)
        bg:SetAnchorFill()
        -- "If" / "then" share one fixed-width column so both dropdown rows line up and never overlap
        local LABEL_W = 44
        local num = W.Label(r.control, L("If"), "ZoFontGameBold", C.GOLD)
        num:SetAnchor(TOPLEFT, r.control, TOPLEFT, 8, 6)
        num:SetDimensions(LABEL_W, 26)
        local function get(key, default) local rl = Rule(); if rl and rl[key] ~= nil then return rl[key] end return default end
        local function set(key) return function(v) local rl = Rule(); if rl then rl[key] = v end end end

        local prop = W.Dropdown(r.control, 220, nil, (function()
            local o = {}
            for _, pr in ipairs(C.CONDITION_PROPS) do o[#o + 1] = { pr[1], pr[2] } end
            return o
        end)(), function() return get("prop", "remaining") end, function(v)
            local rl = Rule()
            if not rl then return end
            rl.prop = v
            if PropKind(v) ~= "number" and rl.op ~= "~=" then rl.op = "==" end
        end)
        prop:SetAnchor(LEFT, num, RIGHT, 0, 0)
        -- yes/no and text properties only compare "=" / "not =" (a "<=" there would mean "=")
        local op = W.Dropdown(r.control, 70, nil, function()
            local rl = Rule()
            return (rl and PropKind(rl.prop) ~= "number") and C.EQUALITY_OPERATORS or C.OPERATORS
        end, function() return get("op", "<=") end, set("op"))
        op:SetAnchor(LEFT, prop, RIGHT, 6, 0)
        local value = W.Edit(r.control, 100, nil, function() return tostring(get("value", "")) end, function(v)
            local rl = Rule()
            if rl then rl.value = tonumber(v) or v end
        end, L("A number, true/false, or text depending on the property"))
        value:SetAnchor(LEFT, op, RIGHT, 6, 0)
        -- "and": a second test that must hold too (one per rule)
        local addAnd = W.FlatButton(r.control, 46, 24, L("+ and"), function()
            local rl = Rule()
            if rl and not rl.also then rl.also = { prop = "inCombat", op = "==", value = "true" }; UI.Changed() end
        end, L("Add a second test: the rule then needs both (e.g. \"Progress to the next tick > 75\" and \"Regen per tick = 0\")."))
        addAnd:SetAnchor(LEFT, value, RIGHT, 6, 0)

        local andL = W.Label(r.control, L("and"), "ZoFontGameBold", C.GOLD)
        andL:SetAnchor(TOPLEFT, num, BOTTOMLEFT, 0, 8)
        andL:SetDimensions(LABEL_W, 26)
        local function getA(key, default) local rl = Rule(); local a = rl and rl.also; if a and a[key] ~= nil then return a[key] end return default end
        local prop2 = W.Dropdown(r.control, 220, nil, PROP_OPTIONS, function() return getA("prop", "inCombat") end, function(v)
            local rl = Rule()
            if not (rl and rl.also) then return end
            rl.also.prop = v
            if PropKind(v) ~= "number" and rl.also.op ~= "~=" then rl.also.op = "==" end
        end)
        prop2:SetAnchor(LEFT, andL, RIGHT, 0, 0)
        local op2 = W.Dropdown(r.control, 70, nil, function()
            local rl = Rule()
            return (rl and rl.also and PropKind(rl.also.prop) ~= "number") and C.EQUALITY_OPERATORS or C.OPERATORS
        end, function() return getA("op", "==") end, function(v) local rl = Rule(); if rl and rl.also then rl.also.op = v end end)
        op2:SetAnchor(LEFT, prop2, RIGHT, 6, 0)
        local value2 = W.Edit(r.control, 100, nil, function() return tostring(getA("value", "")) end, function(v)
            local rl = Rule()
            if rl and rl.also then rl.also.value = tonumber(v) or v end
        end, L("A number, true/false, or text depending on the property"))
        value2:SetAnchor(LEFT, op2, RIGHT, 6, 0)
        local delAnd = W.FlatButton(r.control, 26, 24, "x", function()
            local rl = Rule(); if rl then rl.also = nil; UI.Changed() end
        end, L("Remove the second test"), { 1, 0.45, 0.45, 1 })
        delAnd:SetAnchor(LEFT, value2, RIGHT, 6, 0)

        local thenL = W.Label(r.control, L("then"), "ZoFontGameBold", C.GOLD)
        thenL:SetAnchor(TOPLEFT, num, BOTTOMLEFT, 0, 8)
        thenL:SetDimensions(LABEL_W, 26)
        local action = W.Dropdown(r.control, 220, nil, (function()
            local o = {}
            for _, a in ipairs(C.CONDITION_ACTIONS) do o[#o + 1] = { a[1], a[2] } end
            return o
        end)(), function() return get("action", "color") end, function(v)
            local rl = Rule()
            if not rl then return end
            rl.action = v
            local kind = ActionKind(v)
            if kind == "color" and type(rl.arg) ~= "table" then rl.arg = U.Copy(C.RED)
            elseif kind == "sound" and type(rl.arg) ~= "string" then rl.arg = "DUEL_START"
            elseif kind == "text" and type(rl.arg) ~= "string" then rl.arg = "{name}!"
            elseif kind == "number" and (type(rl.arg) ~= "number" or (v == "quickslot" and (rl.arg < 1 or rl.arg > 8))) then
                rl.arg = v == "quickslot" and 4 or 130
            end
        end)
        action:SetAnchor(LEFT, thenL, RIGHT, 0, 0)

        local color = W.Color(r.control, 300, "", function()
            local a = get("arg"); return type(a) == "table" and a or C.RED end, set("arg"))
        color:SetAnchor(LEFT, action, RIGHT, -110, 0)
        local sound = W.Dropdown(r.control, 260, nil, Sounds, function() local a = get("arg"); return type(a) == "string" and a or "" end, set("arg"))
        sound:SetAnchor(LEFT, action, RIGHT, 6, 0)
        local play = W.FlatButton(r.control, 44, 26, L("Play"), function()
            local a = get("arg"); if type(a) == "string" and SOUNDS[a] then PlaySound(SOUNDS[a]) end
        end, L("Preview sound"))
        play:SetAnchor(LEFT, sound, RIGHT, 4, 0)
        local text = W.Edit(r.control, 260, nil, function() local a = get("arg"); return type(a) == "string" and a or "" end,
            set("arg"), L("Alert text. Tokens: {name} {unit} {time} {stacks} {pct}"))
        text:SetAnchor(LEFT, action, RIGHT, 6, 0)
        local number = W.Edit(r.control, 90, nil, function() return tostring(get("arg", 130)) end,
            function(v) local rl = Rule(); if rl then rl.arg = tonumber(v) or 100 end end,
            L("Scale / transparency: percent (130 = 30% bigger). Quickslot: 1-8 around the wheel (1 bottom right, 2 right, 3 top right, 4 top, then on counter-clockwise)."))
        number:SetAnchor(LEFT, action, RIGHT, 6, 0)

        local up = W.IconButton(r.control, 26, 24, W.ARROW_UP, function()
            local list2 = T().conditions
            if i > 1 then list2[i], list2[i - 1] = list2[i - 1], list2[i]; UI.Changed() end
        end, L("Move up (later rules win)"))
        local down = W.IconButton(r.control, 26, 24, W.ARROW_DOWN, function()
            local list2 = T().conditions
            if i < #list2 then list2[i], list2[i + 1] = list2[i + 1], list2[i]; UI.Changed() end
        end, L("Move down"))
        local del = W.FlatButton(r.control, 26, 24, "x", function()
            table.remove(T().conditions, i); UI.Changed()
        end, L("Delete rule"), { 1, 0.45, 0.45, 1 })
        del:SetAnchor(TOPRIGHT, r.control, TOPRIGHT, -6, 6)
        down:SetAnchor(RIGHT, del, LEFT, -4, 0)
        up:SetAnchor(RIGHT, down, LEFT, -4, 0)
        -- on / off without deleting it
        local onOff = W.Checkbox(r.control, 22, "", function() local rl = Rule(); return rl ~= nil and not rl.disabled end,
            function(v) local rl = Rule(); if rl then rl.disabled = not v or nil end end,
            L("Rule on / off. Off: kept here but ignored, so you can try things without deleting it."))
        onOff:SetAnchor(RIGHT, up, LEFT, -6, 0)
        r.bg = bg

        function r.Update()
            local rl = Rule()
            if not rl then return end
            local hasAnd = rl.also ~= nil
            r.control:SetHeight(RowH(rl) - 6)
            addAnd:SetHidden(hasAnd)
            for _, c in ipairs({ andL, prop2, op2, value2, delAnd }) do c:SetHidden(not hasAnd) end
            if hasAnd then op2:SetAlpha(PropKind(rl.also.prop) == "number" and 1 or 0.6) end
            thenL:ClearAnchors()
            thenL:SetAnchor(TOPLEFT, hasAnd and andL or num, BOTTOMLEFT, 0, 8)
            local kind = ActionKind(rl.action)
            color:SetHidden(kind ~= "color")
            sound:SetHidden(kind ~= "sound"); play:SetHidden(kind ~= "sound")
            text:SetHidden(kind ~= "text")
            number:SetHidden(kind ~= "number")
            value:SetHidden(false)
            op:SetAlpha(PropKind(rl.prop) == "number" and 1 or 0.6)
            -- a rule that's off is dimmed (its on/off box stays bright)
            local a = rl.disabled and 0.45 or 1
            for _, c in ipairs({ num, prop, op, value, thenL, action, color, sound, play, text, number, addAnd, andL, prop2, value2, delAnd }) do c:SetAlpha(a) end
        end
        return r
    end)
    list.control:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)

    local quick = WM:CreateControl(nil, container, CT_CONTROL)
    quick:SetDimensions(width, 128)
    local addBtn = W.FlatButton(quick, 120, 28, L("+ Add rule"), function()
        local list2 = T().conditions
        list2[#list2 + 1] = S.NewCondition()
        UI.Changed()
    end)
    addBtn:SetAnchor(TOPLEFT, quick, TOPLEFT, 0, 0)
    local QUICK = {
        { L("Red under 3s"), { prop = "remaining", op = "<=", value = 3, action = "color", arg = U.Copy(C.RED) } },
        { L("Pulse under 3s"), { prop = "remaining", op = "<=", value = 3, action = "pulse" } },
        { L("Sound on apply"), { prop = "active", op = "==", value = "true", action = "sound", arg = "DUEL_START" } },
        { L("Alert when missing"), { prop = "active", op = "==", value = "false", action = "alert", arg = "{name} missing!" } },
        { L("Glow on my target"), { prop = "isTarget", op = "==", value = "true", action = "glow", arg = { 1, 0.88, 0.5, 1 } } },
        { L("Hide others' casts"), { prop = "mine", op = "==", value = "false", action = "hide" } },
        -- one click, the two rules in the right order (green while the buff / first phase is up, red on the
        -- cooldown / second phase)
        { L("Green up, red on cooldown"), {
            { prop = "phase", op = "==", value = 2, action = "color", arg = { 0.886, 0.294, 0.290, 1 } },
            { prop = "buffUp", op = "==", value = "true", action = "color", arg = { 0.251, 0.749, 0.451, 1 } },
        }, L("Two rules: green while the buff (or a cycle's first phase) is up, red during the cooldown (or the second phase). \"Ready\" keeps its own look.") },
    }
    local PER_ROW = 3
    local qW = (width - (PER_ROW - 1) * 6) / PER_ROW
    for qi, q in ipairs(QUICK) do
        local b = W.FlatButton(quick, qW, 26, q[1], function()
            local list2 = T().conditions
            -- one rule, or several (a list of rules)
            local rules = q[2][1] and q[2] or { q[2] }
            for _, rule in ipairs(rules) do list2[#list2 + 1] = S.NewCondition(U.Copy(rule)) end
            UI.Changed()
        end, q[3] or L("Add this rule"))
        local col, row = (qi - 1) % PER_ROW, math.floor((qi - 1) / PER_ROW)
        b:SetAnchor(TOPLEFT, quick, TOPLEFT, col * (qW + 6), 34 + row * 32)
    end

    local function Refresh()
        local rules = T().conditions
        list:Set(rules, function(r) r.Update() end)
        quick:ClearAnchors()
        quick:SetAnchor(TOPLEFT, container, TOPLEFT, 0, list:Height() + 4)
        container:SetHeight(list:Height() + 134)
    end
    W.Register(Refresh, "condition rules")
    Refresh()
    return container, function() return list:Height() + 134 end
end


local function BuildConditionsTab(panel, w)
    panel:Add(W.Section(panel.content, w, L("Conditions")))
    panel:Add(W.Note(panel.content, w, L("Rules run on every entry, top to bottom; later rules win. Sounds and alerts play once when a rule starts matching."), 34), 34)
    local cont, h = ConditionsEditor(panel, w)
    panel:Add(cont, h)
end

TP.Sounds, TP.ConditionsEditor, TP.BuildConditionsTab = Sounds, ConditionsEditor, BuildConditionsTab
