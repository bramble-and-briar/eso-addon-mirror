-- The saved messages as a list: every change to it (save, move, rename, delete, import) is made here.

local GT = FurysGuildToolset
local GC = GT.Crier

function GC.Section(m) return m.cat or "Messages" end

function GC.Channel(m)
    local channel = (m.chan or ""):lower()
    if channel == "zone" or channel == "whisper" then return channel end
    return "guild"
end

function GC.CleanText(text)
    return zo_strtrim(((text or ""):gsub("[\r\n]+", " ")))
end

-- section name -> its messages, in list order
function GC.Groups()
    local groups = {}
    for _, m in ipairs(GC.Messages()) do
        local section = GC.Section(m)
        groups[section] = groups[section] or {}
        table.insert(groups[section], m)
    end
    return groups
end

local function Changed()
    GC.MessagesChanged()
    -- Written to disk soon, so a crash doesn't lose the change.
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(GT.name)
end

-- Keeps the messages of a section together, with the sections in the given order.
local function Store(order, groups)
    local list = {}
    for _, section in ipairs(order) do
        for _, m in ipairs(groups[section]) do list[#list + 1] = m end
    end
    GC.sv.messages = list
    Changed()
end

local function Swap(list, item, delta)
    local at = ZO_IndexOfElementInNumericallyIndexedTable(list, item)
    local to = at and at + delta
    if not to or not list[to] then return end
    list[at], list[to] = list[to], list[at]
end

-- new = { text =, cat =, chan =, weight = }. m = the message it replaces, or nil to add one. Returns the message.
function GC.SaveMessage(m, new)
    local list = GC.Messages()
    if m then
        GC.TextChanged(m.text, new.text)
        if GC.Section(m) ~= new.cat then
            table.remove(list, ZO_IndexOfElementInNumericallyIndexedTable(list, m))
            table.insert(list, m)
        end
    else
        m = {}
        table.insert(list, m)
    end
    m.text, m.cat = new.text, new.cat
    m.chan = new.chan ~= "guild" and new.chan or nil
    m.weight = new.weight > 0 and new.weight or nil
    Store(GC.Categories(), GC.Groups())
    return m
end

function GC.MoveMessage(m, delta)
    local groups = GC.Groups()
    Swap(groups[GC.Section(m)], m, delta)
    Store(GC.Categories(), groups)
end

function GC.DeleteMessage(m)
    local at = ZO_IndexOfElementInNumericallyIndexedTable(GC.Messages(), m)
    if at then table.remove(GC.Messages(), at) end
    Changed()
end

function GC.MoveSection(section, delta)
    local order = GC.Categories()
    Swap(order, section, delta)
    Store(order, GC.Groups())
end

function GC.RenameSection(old, new)
    if new == "" or new == old then return end
    for _, m in ipairs(GC.Groups()[old] or {}) do m.cat = new end
    GC.sv.collapsed[new], GC.sv.collapsed[old] = GC.sv.collapsed[old], nil
    Store(GC.Categories(), GC.Groups())
end

function GC.DeleteSection(section)
    local groups, order = GC.Groups(), {}
    for _, name in ipairs(GC.Categories()) do
        if name ~= section then order[#order + 1] = name end
    end
    GC.sv.collapsed[section] = nil
    Store(order, groups)
end

-- Puts one text, for example "PSA -", in front of every message of a section. Messages that already
-- start with it are left alone. Asks first.
function GC.AddPrefix(section, typed)
    local prefix = typed .. " "
    local todo, tooLong = {}, 0
    for _, m in ipairs(GC.Groups()[section] or {}) do
        if not zo_plainstrfind(m.text:sub(1, #prefix), prefix) then
            todo[#todo + 1] = m
            if #m.text + #prefix > GC.MAX_CHAT then tooLong = tooLong + 1 end
        end
    end
    if #todo == 0 then
        GC.Say(string.format(GetString(SI_FURYSGUILDTOOLSET_EVERY_MESSAGE_IN_ALREADY_STARTS_WITH), section, typed))
        return
    end
    local body = string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_IN_FRONT_OF_MESSAGE_S), typed, #todo, section)
    if tooLong > 0 then
        body = body .. string.format(GetString(SI_FURYSGUILDTOOLSET_OF_THEM_WILL_BE_LONGER_THAN), tooLong, GC.MAX_CHAT)
    end
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_ADD_PREFIX), body, function()
        for _, m in ipairs(todo) do
            GC.TextChanged(m.text, prefix .. m.text)
            m.text = prefix .. m.text
        end
        Changed()
    end)
end

-- Adds the messages of Messages.lua that aren't in the list yet (matched by text), each at the end of
-- its section. onlySection limits it to one section. Returns how many were added.
function GC.ImportDefaults(onlySection)
    local have, list, added = {}, GC.Messages(), 0
    for _, m in ipairs(list) do have[m.text or ""] = true end
    for _, m in ipairs(GC.CopyDefaults()) do
        if not have[m.text] and (not onlySection or m.cat == onlySection) then
            list[#list + 1] = m
            added = added + 1
        end
    end
    Store(GC.Categories(), GC.Groups())
    return added
end

function GC.ResetToDefaults()
    GC.sv.messages = GC.CopyDefaults()
    GC.ResetRotation()
    Changed()
end
