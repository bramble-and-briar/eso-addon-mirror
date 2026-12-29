-- The right side of the Saved messages page: one message, with everything that can be set on it.
-- It works on a draft; the saved message changes only on Save.

local GT = FurysGuildToolset
local GC = GT.Crier
local Editor = {}
GC.Editor = Editor

local TEXT_BOX_CHARS = 1000   -- more than chat takes, so the counter can say "too long"
local SECTION_NAME_CHARS = 40
local TOP_WEIGHT = 5
local DROP_MAX_WIDTH = 230
local NEW_SECTION = "\n"      -- a typed name never holds a line break

Editor.CHANNELS = {
    { id = "guild", label = GetString(SI_FURYSGUILDTOOLSET_GUILD_2) },
    { id = "zone", label = GetString(SI_LIBFURY_W_ZONE) },
    { id = "whisper", label = GetString(SI_FURYSGUILDTOOLSET_WHISPER) },
}

local WEIGHTS = { { id = 0, label = GetString(SI_FURYSGUILDTOOLSET_CR_ROTATION_OFF) } }
for weight = 1, TOP_WEIGHT do WEIGHTS[weight + 1] = { id = weight, label = tostring(weight) } end

-- The draft

local function DraftOf(m)
    return { msg = m, text = m.text or "", cat = GC.Section(m), newName = "", chan = GC.Channel(m), weight = tonumber(m.weight) or 0 }
end

local function NewDraft(section)
    local first = GC.Groups()[section]
    return { text = "", cat = first and section or NEW_SECTION, newName = "", chan = first and GC.Channel(first[1]) or "guild", weight = 0 }
end

function Editor:SectionName()
    local d = self.draft
    if d.cat == NEW_SECTION then return GC.CleanText(d.newName) end
    return d.cat
end

function Editor:IsDirty()
    local d = self.draft
    if not d then return false end
    local text = GC.CleanText(d.text)
    if not d.msg then return text ~= "" end
    local saved = DraftOf(d.msg)
    return text ~= GC.CleanText(saved.text) or d.cat ~= saved.cat or d.chan ~= saved.chan or d.weight ~= saved.weight
end

function Editor:CanSave()
    local text = GC.CleanText(self.draft.text)
    return self:IsDirty() and text ~= "" and #text <= GC.MAX_CHAT and self:SectionName() ~= ""
end

-- Runs fn, after a question when the draft has changes that aren't saved.
function Editor:Leave(fn)
    if not self:IsDirty() then return fn() end
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_CR_UNSAVED), GetString(SI_FURYSGUILDTOOLSET_CR_UNSAVED_ASK),
        GetString(SI_FURYSGUILDTOOLSET_CR_THROW_AWAY), fn)
end

function Editor:Load(draft)
    self.draft = draft
    if self.root then
        self.text:SetText(draft.text)
        self.newName:SetText(draft.newName)
    end
    GC.Tab:Refresh()
end

function Editor:Open(m)
    if self.draft and self.draft.msg == m then return end
    self:Leave(function() self:Load(DraftOf(m)) end)
end

function Editor:New(section)
    self:Leave(function()
        self:Load(NewDraft(section or GC.Categories()[1]))
        self.text:TakeFocus()
    end)
end

function Editor:Save()
    if not self:CanSave() then return end
    local d, section = self.draft, self:SectionName()
    GC.sv.collapsed[section] = nil
    local m = GC.SaveMessage(d.msg, { text = GC.CleanText(d.text), cat = section, chan = d.chan, weight = d.weight })
    self:Load(DraftOf(m))
end

function Editor:Undo()
    local m = self.draft.msg
    if m then self:Load(DraftOf(m)) else self:Reset() end
end

function Editor:Copy()
    self:Leave(function()
        local draft = DraftOf(self.draft.msg)
        draft.msg = nil
        self:Load(draft)
    end)
end

function Editor:AskDelete()
    local m = self.draft.msg
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_DELETE_MESSAGE),
        string.format(GetString(SI_FURYSGUILDTOOLSET_CR_DELETE_ASK), LibFury.Cut(m.text or "", 100, "...")),
        GetString(SI_LIBFURY_W_DELETE), function() GC.DeleteMessage(m) end, nil, "danger")
end

-- The first message of the list, or an empty draft when there is none.
function Editor:Reset()
    local first = GC.Categories()[1]
    self:Load(first and DraftOf(GC.Groups()[first][1]) or NewDraft())
end

-- True when the draft still belongs to a message in the list and to a section that exists.
function Editor:IsCurrent()
    local d = self.draft
    if not d then return false end
    if d.msg and not ZO_IsElementInNumericallyIndexedTable(GC.Messages(), d.msg) then return false end
    if d.cat ~= NEW_SECTION and not GC.Groups()[d.cat] then
        -- Its section was renamed or deleted meanwhile; the typed text stays.
        d.cat = d.msg and GC.Section(d.msg) or NEW_SECTION
    end
    return true
end

-- How often the draft would come up in the rotation.
function Editor:OftenText()
    local d = self.draft
    if d.weight == 0 then return GetString(SI_FURYSGUILDTOOLSET_CR_NEVER) end
    local others = 0
    for _, m in ipairs(GC.Messages()) do
        if m ~= d.msg then others = others + (tonumber(m.weight) or 0) end
    end
    if others == 0 then return GetString(SI_FURYSGUILDTOOLSET_CR_ONLY_ONE) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_CR_EVERY), zo_round((others + d.weight) / d.weight))
end

-- The controls

function Editor:Button(name, text, tip, fn, kind)
    return GT.Theme.Button("$(parent)" .. name, self.root, text, function() fn(self) end, tip, kind)
end

local function Row(root, bottom, buttons)
    local previous
    for _, button in ipairs(buttons) do
        GT.Theme.FitButton(button)
        if previous then
            button:SetAnchor(LEFT, previous, RIGHT, 6, 0)
        else
            button:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 10, bottom)
        end
        previous = button
    end
end

function Editor:BuildText(root)
    local T, GM = GT.Theme, GT.GuildMail
    self.title = GM.Label("$(parent)Title", root, "", T.FONT_HEADER, T.VIOLET)
    self.title:SetAnchor(TOPLEFT, root, TOPLEFT, 10, 6)
    self.count = GM.Label("$(parent)Count", root, "", T.FONT_SMALL, T.SUB)
    self.count:SetAnchor(TOPRIGHT, root, TOPRIGHT, -10, 9)
    local back
    back, self.text = GM.EditBox("$(parent)Text", root, true, TEXT_BOX_CHARS)
    back:SetAnchor(TOPLEFT, root, TOPLEFT, 10, 34)
    back:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, -10, -208)
    self.text:SetHandler("OnTextChanged", function(edit)
        self.draft.text = edit:GetText()
        self:Update()
    end)
    self.nameBack, self.newName = GM.EditBox("$(parent)NewName", root, false, SECTION_NAME_CHARS,
        GetString(SI_FURYSGUILDTOOLSET_CR_NEW_SECTION_TIP))
    self.nameBack:SetHeight(28)
    self.newName:SetHandler("OnTextChanged", function(edit)
        self.draft.newName = edit:GetText()
        self:Update()
    end)
end

function Editor:BuildButtons(root)
    local function Insert(placeholder)
        return function() self.text:InsertText(placeholder) end
    end
    Row(root, -174, {
        self:Button("PutGuild", GetString(SI_FURYSGUILDTOOLSET_CR_PUT_GUILD), GetString(SI_FURYSGUILDTOOLSET_CR_PUT_GUILD_TIP),
            Insert("{guild}")),
        self:Button("PutNewest", GetString(SI_FURYSGUILDTOOLSET_CR_PUT_NEWEST), GetString(SI_FURYSGUILDTOOLSET_CR_PUT_NEWEST_TIP),
            Insert("{new}")),
    })
    self.save = self:Button("Save", GetString(SI_FURYSGUILDTOOLSET_CR_SAVE), GetString(SI_FURYSGUILDTOOLSET_CR_SAVE_TIP), self.Save, "main")
    self.undo = self:Button("Undo", GetString(SI_FURYSGUILDTOOLSET_CR_UNDO), GetString(SI_FURYSGUILDTOOLSET_CR_UNDO_TIP), self.Undo)
    Row(root, -44, { self.save, self.undo })
    self.own = {
        self:Button("Up", GetString(SI_FURYSGUILDTOOLSET_MOVE_UP), GetString(SI_FURYSGUILDTOOLSET_CR_UP_TIP),
            function() GC.MoveMessage(self.draft.msg, -1) end),
        self:Button("Down", GetString(SI_FURYSGUILDTOOLSET_MOVE_DOWN), GetString(SI_FURYSGUILDTOOLSET_CR_DOWN_TIP),
            function() GC.MoveMessage(self.draft.msg, 1) end),
        self:Button("Copy", GetString(SI_LIBFURY_W_COPY), GetString(SI_FURYSGUILDTOOLSET_CR_COPY_TIP), self.Copy),
        self:Button("Delete", GetString(SI_LIBFURY_W_DELETE), GetString(SI_FURYSGUILDTOOLSET_CR_DELETE_TIP), self.AskDelete, "danger"),
    }
    Row(root, -10, self.own)
end

function Editor:Build(parent)
    local T = GT.Theme
    local root = WINDOW_MANAGER:CreateControl("FurysGuildToolset_CrierEditor", parent, CT_CONTROL)
    self.root = root
    T.Rect("$(parent)Back", root, T.STRIPE, DL_BACKGROUND, 2):SetAnchorFill(root)
    self:BuildText(root)
    self:BuildButtons(root)
    self.section = T.DropDown("$(parent)Section", root)
    self.section:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 10, -140)
    self.nameBack:SetAnchor(TOPLEFT, self.section, TOPRIGHT, 6, 0)
    self.nameBack:SetAnchor(TOPRIGHT, root, BOTTOMRIGHT, -10, -168)
    self.channel = T.DropDown("$(parent)Channel", root)
    self.channel:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 10, -106)
    self.weight = T.DropDown("$(parent)Weight", root)
    self.weight:SetAnchor(LEFT, self.channel, RIGHT, 6, 0)
    self.often = GT.GuildMail.Label("$(parent)Often", root, "", T.FONT_SMALL, T.SUB)
    self.often:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 10, -80)
    return root
end

function Editor:SetDrop(button, field, choices, prefix, tip)
    GT.Theme.SetDrop(button, { prefix = prefix, choices = choices, value = self.draft[field], tip = tip, onPick = function(value)
        self.draft[field] = value
        self:Refresh()
    end })
    if button:GetWidth() > DROP_MAX_WIDTH then button:SetWidth(DROP_MAX_WIDTH) end
end

-- What follows from the typed text: the counter and the two buttons.
function Editor:Update()
    if not self.often then return end
    local length = #GC.CleanText(self.draft.text)
    self.count:SetText(string.format(GetString(length > GC.MAX_CHAT and SI_FURYSGUILDTOOLSET_CHARACTERS_TOO_LONG
        or SI_FURYSGUILDTOOLSET_CHARACTERS), length, GC.MAX_CHAT))
    local canSave = self:CanSave()
    self.save:SetEnabled(canSave)
    -- Bright only when it can be clicked: grey words can't be read on the bright fill.
    GT.Theme.SkinButton(self.save, canSave and "main" or nil)
    self.undo:SetEnabled(self:IsDirty())
end

function Editor:Refresh()
    local d = self.draft
    local sections = {}
    for _, name in ipairs(GC.Categories()) do sections[#sections + 1] = { id = name, label = name } end
    sections[#sections + 1] = { id = NEW_SECTION, label = GetString(SI_FURYSGUILDTOOLSET_CR_NEW_SECTION) }
    self:SetDrop(self.section, "cat", sections, GetString(SI_FURYSGUILDTOOLSET_CR_SECTION_DROP),
        GetString(SI_FURYSGUILDTOOLSET_CR_SECTION_DROP_TIP))
    self:SetDrop(self.channel, "chan", self.CHANNELS, GetString(SI_FURYSGUILDTOOLSET_CR_CHANNEL_DROP),
        GetString(SI_FURYSGUILDTOOLSET_GUILD_POSTS_TO_THE_GUILD_PICKED))
    self:SetDrop(self.weight, "weight", WEIGHTS, GetString(SI_FURYSGUILDTOOLSET_CR_ROTATION_DROP),
        GetString(SI_FURYSGUILDTOOLSET_N0_MENU_ONLY_HIGHER_NUMBERS_COME))
    self.nameBack:SetHidden(d.cat ~= NEW_SECTION)
    self.title:SetText(GetString(d.msg and SI_FURYSGUILDTOOLSET_CR_EDIT_MESSAGE or SI_FURYSGUILDTOOLSET_CR_NEW))
    self.often:SetText(self:OftenText())
    for _, button in ipairs(self.own) do button:SetHidden(d.msg == nil) end
    self:Update()
end
