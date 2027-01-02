-- Fury's Account Sync - what is different between two profiles, as rows for the list on the Profiles tab.

local AS = FurysAccountSync
local I = AS.inner

-- Setting groups the game keeps once per PC (UserSettings.txt), so a switch changes them for every account here.
-- The settings listed inside a group are the ones it keeps per character all the same.
local WHOLE_PC = {
    [SETTING_TYPE_AUDIO] = {},
    [SETTING_TYPE_GAMEPAD] = {},
    [SETTING_TYPE_ACCESSIBILITY] = {
        [ACCESSIBILITY_SETTING_GAMEPAD_AIM_ASSIST_INTENSITY] = true,
        [ACCESSIBILITY_SETTING_MOUSE_AIM_ASSIST_INTENSITY] = true,
    },
    [SETTING_TYPE_CAMERA] = {
        [CAMERA_SETTING_FIRST_PERSON_FIELD_OF_VIEW] = true,
        [CAMERA_SETTING_FIRST_PERSON_HEAD_BOB] = true,
        [CAMERA_SETTING_THIRD_PERSON_FIELD_OF_VIEW] = true,
        [CAMERA_SETTING_THIRD_PERSON_HORIZONTAL_OFFSET] = true,
        [CAMERA_SETTING_THIRD_PERSON_HORIZONTAL_POSITION_MULTIPLIER] = true,
        [CAMERA_SETTING_THIRD_PERSON_VERTICAL_OFFSET] = true,
    },
    [SETTING_TYPE_COMBAT] = {
        [COMBAT_SETTING_ALLOW_COMPANION_AUTO_ULTIMATE] = true,
        [COMBAT_SETTING_DAMAGE_SHIELD_VISIBILITY] = true,
        [COMBAT_SETTING_ENCOUNTER_LOG_APPEAR_ANONYMOUS] = true,
        [COMBAT_SETTING_PREVENT_ATTACKING_INNOCENTS] = true,
        [COMBAT_SETTING_QUICK_CAST_GROUND_ABILITIES] = true,
    },
}

function I.WholePC(system, settingId)
    if system == SETTING_TYPE_IN_WORLD then
        return settingId == IN_WORLD_UI_SETTING_FOOT_INVERSE_KINEMATICS
    end
    local own = WHOLE_PC[system]
    return own ~= nil and not own[settingId]
end

-- The heading a setting stands under in the game's menu for gamepads, the only place that says it. Names repeat
-- ("Friendly NPCs" under nameplates and under healthbars), so the list shows the heading and the hover tip explains.
local headings
local function NoteHeadings(page)
    local last
    for _, entry in ipairs(page) do
        last = entry.header or last
        if entry.system and entry.settingId then
            headings[entry.system .. ":" .. entry.settingId] = last
        end
    end
end

local function Heading(system, settingId)
    if not headings then
        headings = {}
        for _, page in pairs(GAMEPAD_SETTINGS_DATA) do NoteHeadings(page) end
    end
    local id = headings[system .. ":" .. settingId]
    if type(id) == "number" then return GetString(id) end
    return type(id) == "string" and id or ""
end

local NOTHING = "-"

local function AddSettings(rows, listA, listB, pageName)
    local was = {}
    for _, e in ipairs(listA) do was[e.s .. ":" .. e.i] = e.v end
    for _, e in ipairs(listB) do
        local old = was[e.s .. ":" .. e.i]
        if old ~= nil and tostring(old) ~= tostring(e.v) then
            local heading = Heading(e.s, e.i)
            rows[#rows + 1] = {
                name = e.t, section = heading ~= "" and (pageName .. ", " .. heading) or pageName,
                a = I.ValueText(e.s, e.i, old), b = I.ValueText(e.s, e.i, e.v),
                shared = I.WholePC(e.s, e.i), tip = I.SettingTip(e.s, e.i),
            }
        end
    end
end

local function KeysBySlot(setup)
    local keys = {}
    for _, k in ipairs(setup.binds) do keys[k[1] .. "#" .. k[2]] = k end
    return keys
end

local function KeyText(k)
    return k and ZO_Keybindings_GetBindingStringFromKeys(k[3], k[4], k[5], k[6], k[7]) or NOTHING
end

local function AddKeys(rows, a, b)
    local keysA, keysB = KeysBySlot(a), KeysBySlot(b)
    local function add(k, old, new)
        rows[#rows + 1] = { name = I.KeyLabel({ [4] = k[2], [10] = k[1] }), a = KeyText(old), b = KeyText(new),
            section = GetString(SI_FURYSACCOUNTSYNC_P_KEYBINDS) }
    end
    for slot, k in pairs(keysB) do
        if not I.SameData(keysA[slot], k) then add(k, keysA[slot], k) end
    end
    for slot, k in pairs(keysA) do
        if not keysB[slot] then add(k, k, nil) end
    end
end

local function AddChat(rows, a, b)
    local section = GetString(SI_FURYSACCOUNTSYNC_P_CHAT)
    local function add(name, old, new)
        rows[#rows + 1] = { name = name, section = section, a = old, b = new }
    end
    if a.fontSize ~= b.fontSize then
        add(GetString(SI_CHAT_OPTIONS_FONT_SIZE), tostring(a.fontSize), tostring(b.fontSize))
    end
    if not I.SameData(a.minAlpha, b.minAlpha) then
        add(GetString(SI_FURYSACCOUNTSYNC_P_CHAT_FADE), zo_round(a.minAlpha * 100) .. "%", zo_round(b.minAlpha * 100) .. "%")
    end
    for category, rgb in pairs(b.colors) do
        local old = a.colors[category]
        local name = GetString("SI_CHATCHANNELCATEGORIES", category)
        if old and name ~= "" and not I.SameData(old, rgb) then
            add(name, ZO_ColorDef:New(unpack(old)):Colorize(name), ZO_ColorDef:New(unpack(rgb)):Colorize(name))
        end
    end
end

-- What a column says about a window that sits elsewhere in the other setup. "" is the normal setup.
local function SpotText(name, other)
    if name == "" then return GetString(SI_FURYSACCOUNTSYNC_P_SPOT_NORMAL) end
    return GetString(other == "" and SI_FURYSACCOUNTSYNC_P_SPOT_MOVED or SI_FURYSACCOUNTSYNC_P_SPOT_OWN)
end

local function AddLayout(rows, a, b, spotA, spotB)
    for _, part in ipairs(I.LAYOUT_PARTS) do
        if not I.SameData(a[part.key], b[part.key]) then
            rows[#rows + 1] = { name = zo_strformat("<<C:1>>", part.name), section = GetString(SI_FURYSACCOUNTSYNC_P_LAYOUT),
                a = spotA, b = spotB }
        end
    end
end

local function AddWindows(rows, a, b, spotA, spotB)
    for id, spot in pairs(b) do
        if a[id] and not I.SameSpot(a[id], spot) then
            rows[#rows + 1] = { name = spot.name, section = GetString(SI_FURYSACCOUNTSYNC_P_LAYOUT), a = spotA, b = spotB,
                shared = true }
        end
    end
end

-- Every difference between two setups, for the parts both of them hold. "" is the normal setup.
function I.ProfileRows(nameA, nameB)
    local a, b = I.ProfileSetup(nameA), I.ProfileSetup(nameB)
    local rows = {}
    local function both(part) return a.parts[part] and b.parts[part] end
    if both("settings") then
        for _, p in ipairs(AS.PANELS) do AddSettings(rows, a.settings[p.key], b.settings[p.key], p.name) end
    end
    if both("sound") then AddSettings(rows, a.sound, b.sound, GetString(SI_FURYSACCOUNTSYNC_P_SOUND)) end
    if both("keybinds") then AddKeys(rows, a, b) end
    if both("chat") then AddChat(rows, a.chat, b.chat) end
    if both("layout") then
        local spotA, spotB = SpotText(nameA, nameB), SpotText(nameB, nameA)
        AddLayout(rows, a.layout, b.layout, spotA, spotB)
        AddWindows(rows, a.windows, b.windows, spotA, spotB)
    end
    return rows
end
