-- Fury's Account Sync - profiles: the game's own settings saved under a name, switching between them, and back to normal.
-- While any character on this PC has a profile on, all syncing waits, so a profile never reaches the snapshot.

local AS = FurysAccountSync
local I = AS.inner

local ALL_PARTS = { settings = true, keybinds = true, chat = true, layout = true, sound = true }
AS.PROFILE_NAME_MAX = 24

local function OnHere() return AS.SV().profilesOn[GetCurrentCharacterId()] end

-- The name of the profile this character is on, nil for its normal setup.
function AS.ProfileHere()
    local on = OnHere()
    return on and on.name
end

-- Why syncing waits: a profile on this character, or on another one on this PC.
function I.WaitText()
    local here = OnHere()
    if here then return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_P_ON_HERE), here.name) end
    local _, other = next(AS.SV().profilesOn)
    if not other then return nil end
    return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_P_ON_ELSEWHERE), other.name, other.char, other.account)
end

-- True while a profile is on anywhere on this PC. Says so in chat, unless it is asked by something that runs by itself.
function I.SyncWaits(quiet)
    if next(AS.SV().profilesOn) == nil then return false end
    if not quiet then AS.Msg(I.WaitText()) end
    return true
end

-- Window spots, as the game saves them. Read into a copy, so the game's own table is never shared.
local function LayoutNode(part)
    return I.CharacterNode(GetDisplayName(), part.wide and I.WIDE or GetUnitName("player"))
end

local function ReadLayout()
    local layout = {}
    for _, part in ipairs(I.LAYOUT_PARTS) do
        local node = LayoutNode(part)
        if node and type(node[part.key]) == "table" then layout[part.key] = I.CopyCapped(node[part.key]) end
    end
    return layout
end

local function LayoutChanges(layout)
    local list = {}
    for _, part in ipairs(I.LAYOUT_PARTS) do
        local node = LayoutNode(part)
        if node and layout[part.key] and not I.SameData(layout[part.key], node[part.key]) then
            list[#list + 1] = part
        end
    end
    return list
end

local function WriteLayout(layout, list)
    for _, part in ipairs(list) do
        I.PutLayout(LayoutNode(part), part, layout[part.key])
    end
end

-- The chat windows and Loot History of Fury's Quality of Life. It keeps one spot each for the whole PC and
-- moves them without a UI reload.
local function ReadWindows()
    local QOL = rawget(_G, "FurysQualityOfLife")
    return QOL and QOL.WindowSpots and QOL.WindowSpots() or {}
end

function I.SameSpot(a, b)
    return a.x == b.x and a.y == b.y and a.w == b.w and a.h == b.h
end

local function PutWindows(windows)
    local QOL = rawget(_G, "FurysQualityOfLife")
    if QOL and QOL.MoveWindows then QOL.MoveWindows(windows) end
end

-- How the game is set up on this character now.
local function Capture(parts)
    local setup = { time = GetTimeStamp(), parts = {} }
    for part in pairs(ALL_PARTS) do setup.parts[part] = parts[part] == true end
    if parts.settings then setup.settings = I.ReadPages() end
    if parts.keybinds then setup.actions, setup.binds = I.ReadKeybinds() end
    if parts.chat then setup.chat = I.ReadChat() end
    if parts.layout then setup.layout, setup.windows = ReadLayout(), ReadWindows() end
    if parts.sound then setup.sound = I.ReadPage(SETTING_PANEL_AUDIO, SETTING_TYPE_AUDIO) end
    return setup
end

-- The setup to compare with: a saved profile, or the normal one ("").
function I.ProfileSetup(name)
    if name ~= "" then return AS.SV().profiles[name] end
    local on = OnHere()
    return on and on.normal or Capture(ALL_PARTS)
end

-- Another character may be on a profile already. What the game keeps once per PC (or once per account) is then
-- not normal now, so it comes from that character's normal setup.
local function TakeSharedSettings(list, was)
    for _, e in ipairs(list) do
        if I.WholePC(e.s, e.i) then e.v = was[e.s .. ":" .. e.i] or e.v end
    end
end

local function TakeSharedNormal(normal, other)
    if other.touched.settings then
        local was = {}
        for _, p in ipairs(AS.PANELS) do
            for _, e in ipairs(other.normal.settings[p.key]) do was[e.s .. ":" .. e.i] = e.v end
        end
        for _, list in pairs(normal.settings) do TakeSharedSettings(list, was) end
    end
    if other.touched.sound then normal.sound = I.CopyCapped(other.normal.sound) end
    if not other.touched.layout then return end
    normal.windows = I.CopyCapped(other.normal.windows)
    if other.account ~= GetDisplayName() then return end
    for _, part in ipairs(I.LAYOUT_PARTS) do
        if part.wide then normal.layout[part.key] = I.CopyCapped(other.normal.layout[part.key]) end
    end
end

local function NewRecord()
    local on = { normal = Capture(ALL_PARTS), touched = {}, account = GetDisplayName(), char = GetUnitName("player"),
        world = GetWorldName() }
    for _, other in pairs(AS.SV().profilesOn) do TakeSharedNormal(on.normal, other) end
    return on
end

-- sources[part] = the setup that part comes from. A part no setup is named for stays as it is.
local function PlanFrom(sources)
    local plan = I.NewPlan()
    for _, p in ipairs(sources.settings and AS.PANELS or {}) do
        I.PlanSettings(plan, sources.settings.settings[p.key], p.name)
    end
    if sources.sound then I.PlanSettings(plan, sources.sound.sound, "") end
    if sources.keybinds then I.PlanKeys(plan, sources.keybinds) end
    if sources.chat then I.PlanChat(plan, sources.chat.chat) end
    if sources.layout then plan.layout = LayoutChanges(sources.layout.layout) end
    return plan
end

-- Puts everything but the window spots in place, then calls done(finished, plan of what is left).
local function Carry(sources, plan, done)
    AS.busy = true
    if sources.layout then PutWindows(sources.windows) end
    local function finish(finished, secondTry)
        local after = PlanFrom(sources)
        if finished and not secondTry and I.KeyCount(after) > 0 then
            I.SendKeybinds(I.KeyCalls(after), function(ok) finish(ok, true) end)
            return
        end
        AS.busy = false
        done(finished, after)
    end
    I.SetSettingsAndChat(plan, function()
        if I.KeyCount(plan) == 0 then
            finish(true, true)
        else
            I.SendKeybinds(I.KeyCalls(plan), function(ok) finish(ok, false) end)
        end
    end)
end

-- Says which setup this character is on, after a switch.
function AS.SayProfile()
    local name = AS.ProfileHere()
    if name then
        AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_P_SWITCHED), name))
    else
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_P_NORMAL_AGAIN))
    end
end

-- The window spots go last: they are table copies that a UI reload loads. The player said yes to it before.
local function FinishLayout(sources, list)
    WriteLayout(sources.layout.layout, list)
    AS.AccountRecord().reloaded = "profile"
    if IsUnitInCombat("player") then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THEY_SHOW_AFTER_A_RELOADUI_ONCE))
        return
    end
    zo_callLater(function() ReloadUI("ingame") end, 500)   -- the last settings still have to reach the server
end

local function Finish(name, sources, finished, after)
    local id = GetCurrentCharacterId()
    if not finished then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_P_COMBAT_STARTED))
        AS.RefreshWindow()
        return
    end
    if name then AS.SV().profilesOn[id].partial = nil else AS.SV().profilesOn[id] = nil end
    local left = #after.settings + I.KeyCount(after)
    if left > 0 then AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_P_DIDN_T_TAKE), tostring(left))) end
    if #after.layout > 0 then
        FinishLayout(sources, after.layout)
        return
    end
    AS.SayProfile()
    AS.RefreshWindow()
end

-- A window the profile doesn't know goes back to its normal spot.
local function WindowsFrom(setup, on)
    local windows = {}
    if on and on.touched.layout then ZO_ShallowTableCopy(on.normal.windows, windows) end
    return ZO_ShallowTableCopy(setup.windows, windows)
end

-- Where each part comes from: the profile when it holds that part, else the normal setup when a profile changed it.
local function Sources(target, on)
    local sources = {}
    for part in pairs(ALL_PARTS) do
        if target and target.parts[part] then
            sources[part] = target
        elseif on and on.touched[part] then
            sources[part] = on.normal
        end
    end
    if sources.layout then sources.windows = WindowsFrom(sources.layout, on) end
    return sources
end

local function CantStart()
    if AS.busy then return SI_FURYSACCOUNTSYNC_STILL_COPYING_GIVE_IT_A_MOMENT end
    if IsUnitInCombat("player") then return SI_FURYSACCOUNTSYNC_P_NOT_IN_COMBAT end
    return nil
end

-- name: the profile to put on, nil for back to normal.
local function Go(name)
    local why = CantStart()
    if why then
        AS.Msg(GetString(why))
        return
    end
    local sv, id = AS.SV(), GetCurrentCharacterId()
    local target = name and sv.profiles[name]
    local on = sv.profilesOn[id] or NewRecord()
    local sources = Sources(target, on)
    sv.profilesOn[id] = on   -- before anything changes, so a lost connection never loses the normal setup
    if name then
        on.name = name
        for part, held in pairs(target.parts) do on.touched[part] = on.touched[part] or held end
    end
    on.partial = true
    AS.RefreshWindow()
    Carry(sources, PlanFrom(sources), function(finished, after) Finish(name, sources, finished, after) end)
end

local function Ask(name)
    local sources = Sources(name and AS.SV().profiles[name], OnHere())
    local layout = sources.layout and sources.layout.layout
    if not layout or #LayoutChanges(layout) == 0 then
        Go(name)
        return
    end
    I.AskReload(name or GetString(SI_FURYSACCOUNTSYNC_P_MY_NORMAL), GetString(SI_FURYSACCOUNTSYNC_P_ASK_RELOAD),
        GetString(SI_LIBFURY_THEME_RELOAD_NOW), function() Go(name) end)
end

-- Whether the Switch button has something to do for this profile.
function AS.CanSwitch(name)
    local on = OnHere()
    if on and on.partial then return true end
    return name ~= (on and on.name or "")
end

function AS.SwitchProfile(name)
    if not AS.CanSwitch(name) then
        AS.SayProfile()
        return
    end
    Ask(name ~= "" and name or nil)
end

function AS.BackToNormal() AS.SwitchProfile("") end

-- A typed name, in capitals or not. Returns the name as it was saved.
function AS.FindProfile(typed)
    local wanted = zo_strlower(zo_strtrim(typed))
    for name in pairs(AS.SV().profiles) do
        if zo_strlower(name) == wanted then return name end
    end
    return nil
end

function AS.SwitchByName(typed)
    local name = AS.FindProfile(typed)
    if name then
        AS.SwitchProfile(name)
    else
        AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_P_NO_SUCH), zo_strtrim(typed)))
    end
end

local function Keep(name)
    local sv = AS.SV()
    sv.profiles[name] = Capture(sv.profileParts)
    local on = OnHere()
    if not on or on.name ~= name then return end
    for part, held in pairs(sv.profiles[name].parts) do on.touched[part] = on.touched[part] or held end
end

local function AnyPart()
    for _, ticked in pairs(AS.SV().profileParts) do
        if ticked then return true end
    end
    AS.Msg(GetString(SI_FURYSACCOUNTSYNC_P_TICK_ONE))
    return false
end

local function AskOver(name, yes)
    AS.Theme.Confirm(name, zo_strformat(GetString(SI_FURYSACCOUNTSYNC_P_ASK_UPDATE), name),
        GetString(SI_FURYSACCOUNTSYNC_P_UPDATE), yes)
end

-- Saves how the game is now under a name and switches to it: a name that exists already asks first.
-- saved(name) is called in between, so the window can choose the new profile.
function AS.SaveProfile(typed, saved)
    local name = zo_strtrim((typed:gsub("|", "")))
    local why = CantStart()
    if name == "" then
        why = SI_FURYSACCOUNTSYNC_P_TYPE_A_NAME
    elseif zo_strlower(name) == zo_strlower(GetString(SI_FURYSACCOUNTSYNC_P_MY_NORMAL)) then
        why = SI_FURYSACCOUNTSYNC_P_NAME_TAKEN
    end
    if why then
        AS.Msg(GetString(why))
        return
    end
    if not AnyPart() then return end
    local old = AS.FindProfile(name)
    local function save()
        Keep(old or name)
        saved(old or name)
        AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_P_SAVED), old or name))
        AS.SwitchProfile(old or name)
        AS.RefreshWindow()
    end
    if old then AskOver(old, save) else save() end
end

function AS.UpdateProfile(name)
    if AS.busy then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_STILL_COPYING_GIVE_IT_A_MOMENT))
        return
    end
    if not AnyPart() then return end
    AskOver(name, function()
        Keep(name)
        AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_P_SAVED), name))
        AS.RefreshWindow()
    end)
end

function AS.DeleteProfile(name)
    AS.Theme.Confirm(name, GetString(SI_FURYSACCOUNTSYNC_P_ASK_DELETE), GetString(SI_FURYSACCOUNTSYNC_DELETE), function()
        AS.SV().profiles[name] = nil
        AS.RefreshWindow()
    end, nil, "danger")
end

-- Setups saved before they held these windows.
function AS.AddWindowSpots()
    for _, setup in pairs(AS.SV().profiles) do
        if setup.layout and not setup.windows then setup.windows = {} end
    end
    for _, on in pairs(AS.SV().profilesOn) do
        if not on.normal.windows then on.normal.windows = ReadWindows() end
    end
end

-- A deleted character can't go back to normal, and syncing would wait for good. The game lists only the characters
-- of the server you are on.
function AS.DropGoneProfiles()
    local here = {}
    for index = 1, GetNumCharacters() do
        local _, _, _, _, _, _, id = GetCharacterInfo(index)
        here[id] = true
    end
    if not here[GetCurrentCharacterId()] then return end
    local me, world, all = GetDisplayName(), GetWorldName(), AS.SV().profilesOn
    for id, on in pairs(all) do
        if on.account == me and on.world == world and not here[id] then all[id] = nil end
    end
end
