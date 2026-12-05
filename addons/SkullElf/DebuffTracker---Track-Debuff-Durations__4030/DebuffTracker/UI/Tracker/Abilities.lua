-- The ability list editor (effect / ability timer triggers): IDs, names, variants, own icons.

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
-- Ability list editor (used by effect and combat triggers)
------------------------------------------------------------------------------

local function AbilityListEditor(panel, width)
    local items
    local container = WM:CreateControl(nil, panel.content, CT_CONTROL)
    container:SetDimensions(width, 10)
    local list = W.NewList(container, width, 34, function(p)
        local r = {}
        r.control = WM:CreateControl(nil, p, CT_CONTROL)
        r.control:SetDimensions(width, 32)
        r.bg = W.Backdrop(r.control, { 0.09, 0.1, 0.11, 0.9 }, { 0.22, 0.24, 0.27, 1 }, 1)
        r.bg:SetAnchorFill()
        r.icon = W.Texture(r.control, nil, 26, 26)
        r.icon:SetAnchor(LEFT, r.control, LEFT, 4, 0)
        r.label = W.Label(r.control, "", "ZoFontGame")
        r.label:SetAnchor(LEFT, r.icon, RIGHT, 8, 0)
        r.label:SetDimensions(width - 226, 26)
        r.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        r.remove = W.FlatButton(r.control, 26, 24, "x", function()
            local tr = TR()
            if r.kind == "id" then U.RemoveValue(tr.abilityIds, r.value) else U.RemoveValue(tr.names, r.value) end
            tr.abilityIcons[U.Lower(tostring(r.value))] = nil
            tr.variants[U.Lower(tostring(r.value))] = nil
            tr.noCopies[U.Lower(tostring(r.value))] = nil
            UI.Changed()
        end, L("Remove"), { 1, 0.45, 0.45, 1 })
        r.remove:SetAnchor(RIGHT, r.control, RIGHT, -4, 0)
        -- the player's own icon for this ability: an ability ID or a texture path
        r.iconBtn = W.FlatButton(r.control, 50, 24, L("Icon"), function()
            local tr = TR()
            local key = U.Lower(tostring(r.value))
            UI.Prompt(L("Icon for <<1>>", tostring(r.value)),
                L("The icon to show for this one, active or missing: an ability ID (its icon is used, e.g. 61687) or a texture path (e.g. /esoui/art/icons/ability_buff_major_sorcery.dds). Empty = automatic."),
                tr.abilityIcons[key] or "", function(v)
                    v = U.Trim(v or "")
                    tr.abilityIcons[key] = v ~= "" and v or nil
                    UI.Changed()
                end)
        end, L("Choose the icon shown for this ability"))
        r.iconBtn:SetAnchor(RIGHT, r.remove, LEFT, -4, 0)
        -- variants: other IDs that count as this one -- the built-in ones (an ID's other ranks / sources) and the
        -- player's own. All of them are in the box, so a built-in one can be taken out too.
        r.variantBtn = W.FlatButton(r.control, 70, 24, L("Variants"), function()
            local tr = TR()
            local key = U.Lower(tostring(r.value))
            local builtIn = r.kind == "id" and DT.Effects.Copies(r.value) or {}
            local cur = {}
            if not tr.noCopies[key] then for _, id in ipairs(builtIn) do cur[#cur + 1] = tostring(id) end end
            for _, id in ipairs(tr.variants[key] or {}) do
                if not U.Contains(cur, tostring(id)) then cur[#cur + 1] = tostring(id) end
            end
            UI.Prompt(L("Variants of <<1>>", tostring(r.value)),
                L("Other ability IDs that count as this one -- the same effect from another rank, skill or set -- separated by commas. They show as this one entry. The ones DebuffTracker knows are already listed: delete any you don't want, or add your own (Search... or Record... finds IDs). Empty = only this ID."),
                table.concat(cur, ", "), function(v)
                    local ids = {}
                    for _, id in ipairs(U.ParseIds(v or "")) do
                        if tostring(id) ~= key and not U.Contains(ids, id) then ids[#ids + 1] = id end
                    end
                    -- every built-in one still there: they stay built-in (and follow DebuffTracker's list); one taken
                    -- out: the box is the whole list from now on
                    local allKept = true
                    for _, id in ipairs(builtIn) do if not U.Contains(ids, id) then allKept = false end end
                    if allKept then
                        local own = {}
                        for _, id in ipairs(ids) do if not U.Contains(builtIn, id) then own[#own + 1] = id end end
                        tr.variants[key] = #own > 0 and own or nil
                        tr.noCopies[key] = nil
                    else
                        tr.variants[key] = #ids > 0 and ids or nil
                        tr.noCopies[key] = true
                    end
                    UI.Changed()
                end)
        end, L("Other ability IDs that count as this one: remove the built-in ones or add your own"))
        r.variantBtn:SetAnchor(RIGHT, r.iconBtn, LEFT, -4, 0)
        return r
    end)
    list.control:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)

    local addRow = WM:CreateControl(nil, container, CT_CONTROL)
    addRow:SetDimensions(width, 30)
    local pending = ""
    local add = W.Edit(addRow, width - 250, nil, function() return pending end, function(v) pending = v end,
        L("Ability ID(s) like 62787, or effect name(s) like Major Breach (matched by name)."), { noRefresh = true })
    add:SetAnchor(TOPLEFT, addRow, TOPLEFT, 0, 0)
    local function DoAdd()
        local text = add.edit:GetText()
        local tr = TR()
        for _, id in ipairs(U.ParseIds(text)) do
            if not U.Contains(tr.abilityIds, id) then tr.abilityIds[#tr.abilityIds + 1] = id end
        end
        if tr.type == "effect" or tr.type == "toggle" then
            for _, n in ipairs(U.ParseNames(text)) do
                if not U.Contains(tr.names, n) then tr.names[#tr.names + 1] = n end
            end
        else
            -- the other trigger types listen for IDs only: a name typed here becomes every ID with that name, as
            -- one entry (the first ID, the rest its variants) -- like Srendarr's "add by name".
            for _, n in ipairs(U.ParseNames(text)) do
                local ids = DT.AbilitySearch.IdsForName(n)
                if ids == nil then
                    UI.Message(L("One moment"), L("DebuffTracker is still building its list of abilities (a few seconds, once per session). Add \"<<1>>\" again in a moment.", n))
                elseif #ids == 0 then
                    UI.Message(L("Not found"), L("No ability is called \"<<1>>\". Check the spelling (the name in your game's language), or use Search...", n))
                else
                    local first = ids[1]
                    if not U.Contains(tr.abilityIds, first) then tr.abilityIds[#tr.abilityIds + 1] = first end
                    local rest = {}
                    for i = 2, #ids do rest[#rest + 1] = ids[i] end
                    if #rest > 0 then tr.variants[tostring(first)] = rest end
                end
            end
        end
        pending = ""
        add.edit:SetText("")
        UI.Changed()
    end
    add.edit:SetHandler("OnEnter", function() add.edit:LoseFocus(); DoAdd() end)
    local addBtn = W.FlatButton(addRow, 70, 28, L("Add"), DoAdd)
    addBtn:SetAnchor(LEFT, add, RIGHT, 6, 0)
    local searchBtn = W.FlatButton(addRow, 80, 28, L("Search..."), function() UI.SelectPage(4) end, L("Find ability IDs by name"))
    searchBtn:SetAnchor(LEFT, addBtn, RIGHT, 6, 0)
    local recBtn = W.FlatButton(addRow, 80, 28, L("Record..."), function() UI.SelectPage(3) end, L("Log effects as they happen and pick one"))
    recBtn:SetAnchor(LEFT, searchBtn, RIGHT, 6, 0)

    local function Refresh()
        local tr = TR()
        items = {}
        for _, id in ipairs(tr.abilityIds) do items[#items + 1] = { kind = "id", value = id } end
        if tr.type == "effect" or tr.type == "toggle" then
            for _, n in ipairs(tr.names) do items[#items + 1] = { kind = "name", value = n } end
        end
        list:Set(items, function(r, it)
            r.kind, r.value = it.kind, it.value
            if it.kind == "id" then
                local name = U.CleanName(GetAbilityName(it.value))
                local copies = (TR().noCopies[tostring(it.value)] and 0 or #DT.Effects.Copies(it.value)) + #DT.Triggers.Variants(TR(), it.value)
                r.icon:SetTexture(DT.Triggers.CustomIcon(TR(), it.value) or GetAbilityIcon(it.value))
                r.label:SetText(string.format("%s  |c888888%d%s|r", name ~= "" and name or L("Unknown ability"), it.value,
                    copies > 0 and L(" (+<<1>> variants)", copies) or ""))
            else
                r.icon:SetTexture(DT.Triggers.CustomIcon(TR(), it.value) or DT.Triggers.NameIcon(it.value) or C.DEFAULT_ICON)
                -- by name every ID with that name counts: say how many
                local own = #DT.Triggers.Variants(TR(), it.value)
                local all = DT.AbilitySearch.IdsForName(it.value)
                local count = all and #all > 0 and L(" - matches all <<1>> IDs with this name", #all) or ""
                r.label:SetText(string.format("\"%s\"  |c888888%s%s%s|r", it.value, L("by name"), count,
                    own > 0 and L(" (+<<1>> variants)", own) or ""))
            end
        end)
        addRow:ClearAnchors()
        addRow:SetAnchor(TOPLEFT, container, TOPLEFT, 0, list:Height() + (#items > 0 and 4 or 0))
        container:SetHeight(list:Height() + 36)
    end
    W.Register(Refresh, "ability list")
    Refresh()
    UI.AddAbilityToCurrent = function(id)
        local t = UI.Current()
        if not t then return false end
        local tr = TR()
        if not U.Contains(tr.abilityIds, id) then tr.abilityIds[#tr.abilityIds + 1] = id end
        UI.Changed()
        return true
    end
    return container, function() return list:Height() + 36 end
end

TP.AbilityListEditor = AbilityListEditor
