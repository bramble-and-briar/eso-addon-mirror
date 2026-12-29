-- Communications > Saved messages: the list with its sections on the left, the editor on the right.

local GT = FurysGuildToolset
local GC = GT.Crier
local Tab = {}
GC.Tab = Tab

local SECTION_ROW, MESSAGE_ROW = 1, 2
local SECTION_HEIGHT, MESSAGE_HEIGHT = 36, 32
local EDITOR_WIDTH, BAR_HEIGHT = 420, 38
local ICON_OPEN = "|t20:20:EsoUI/Art/Buttons/tree_open_up.dds|t "
local ICON_CLOSED = "|t20:20:EsoUI/Art/Buttons/tree_closed_up.dds|t "

local CHANNEL_NAMES = {}
for _, channel in ipairs(GC.Editor.CHANNELS) do CHANNEL_NAMES[channel.id] = channel.label end

-- What a section's button can do

local function AskRename(section)
    GT.Actions.AskText(GetString(SI_FURYSGUILDTOOLSET_RENAME_SECTION),
        string.format(GetString(SI_FURYSGUILDTOOLSET_CR_RENAME_ASK), section), section,
        function(text) GC.RenameSection(section, GC.CleanText(text)) end)
end

local function AskPrefix(section)
    GT.Actions.AskText(GetString(SI_FURYSGUILDTOOLSET_ADD_PREFIX),
        string.format(GetString(SI_FURYSGUILDTOOLSET_CR_PREFIX_ASK), section), "",
        function(text) GC.AddPrefix(section, GC.CleanText(text)) end)
end

local function AskDeleteSection(section, count)
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_CR_DELETE_SECTION),
        string.format(GetString(SI_FURYSGUILDTOOLSET_CR_DELETE_SECTION_ASK), section, count),
        GetString(SI_LIBFURY_W_DELETE), function() GC.DeleteSection(section) end, nil, "danger")
end

local function SectionMenu(button)
    local data = button:GetParent().data
    local section = data.section
    ClearMenu()
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_RENAME), function() AskRename(section) end)
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_MOVE_UP), function() GC.MoveSection(section, -1) end)
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_MOVE_DOWN), function() GC.MoveSection(section, 1) end)
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_ADD_PREFIX), function() AskPrefix(section) end)
    AddCustomMenuItem("-")
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_CR_DELETE_SECTION), function() AskDeleteSection(section, data.total) end)
    ShowMenu(button)
end

-- The rows

local function MakeSectionRow(row)
    local T = GT.Theme
    row.made = true
    row.title = row:GetNamedChild("Name")
    row.title:SetFont(T.FONT_HEADER)
    T.Paint(row.title, T.VIOLET)
    T.Paint(row:GetNamedChild("Line"), T.EDGE)
    local menu = T.Button("$(parent)Menu", row, GetString(SI_FURYSGUILDTOOLSET_CR_SECTION) .. T.ARROW, SectionMenu,
        GetString(SI_FURYSGUILDTOOLSET_CR_SECTION_TIP))
    T.FitButton(menu)
    menu:SetAnchor(RIGHT, row, RIGHT, -4, 0)
    local add = T.Button("$(parent)Add", row, GetString(SI_FURYSGUILDTOOLSET_CR_ADD),
        function(button) GC.Editor:New(button:GetParent().data.section) end, GetString(SI_FURYSGUILDTOOLSET_CR_ADD_TIP))
    T.FitButton(add)
    add:SetAnchor(RIGHT, menu, LEFT, -6, 0)
    row.title:SetAnchor(RIGHT, add, LEFT, -8, 0)
end

local function SetupSection(row, data)
    if not row.made then MakeSectionRow(row) end
    row.data = data
    row:SetWidth(Tab.rowWidth)
    row.title:SetText((data.closed and ICON_CLOSED or ICON_OPEN) .. data.section .. " "
        .. GT.Theme.MUTED:Colorize("(" .. data.total .. ")"))
end

local function MakeMessageRow(row)
    local T = GT.Theme
    row.made = true
    for _, part in ipairs({ "Stripe", "Selected", "Highlight" }) do row[part] = row:GetNamedChild(part) end
    T.Paint(row.Stripe, T.STRIPE)
    T.Paint(row.Selected, T.SELECT)
    T.Paint(row.Highlight, T.HOVER)
    row.text, row.channel, row.rotation = row:GetNamedChild("Text"), row:GetNamedChild("Channel"), row:GetNamedChild("Rotation")
    for _, label in ipairs({ row.text, row.channel, row.rotation }) do label:SetFont(T.FONT_BODY) end
    T.Paint(row.channel, T.SUB)
    T.Paint(row.rotation, T.SUB)
    row.text:SetAnchor(RIGHT, row.channel, LEFT, -8, 0)
    local edit = T.Button("$(parent)Edit", row, GetString(SI_FURYSGUILDTOOLSET_EDIT),
        function(button) GC.Editor:Open(button:GetParent().data.msg) end, GetString(SI_FURYSGUILDTOOLSET_CR_EDIT_TIP))
    edit:SetDimensions(84, 26)
    edit:SetAnchor(RIGHT, row, RIGHT, -4, 0)
end

local function SetupMessage(row, data)
    if not row.made then MakeMessageRow(row) end
    row.data = data
    row:SetWidth(Tab.rowWidth)
    local m = data.msg
    local weight = tonumber(m.weight) or 0
    row.text:SetText(m.text)
    GT.Theme.Paint(row.text, #(m.text or "") > GC.MAX_CHAT and GT.Theme.BAD or GT.Theme.TEXT)
    row.channel:SetText(CHANNEL_NAMES[GC.Channel(m)])
    row.rotation:SetText(weight > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_CR_ROTATION_X), weight) or "")
    row.Stripe:SetHidden(not data.stripe)
    row.Selected:SetHidden(GC.Editor.draft.msg ~= m)
    row.Highlight:SetHidden(true)
end

-- The tip hangs on the list, not on the row: rows move and are reused while the list scrolls.
local function RowTip(row, text)
    GT.Theme.ShowTipAt(nil, text, BOTTOM, Tab.list, TOP, 0, row:GetTop() - Tab.list:GetTop() - 4)
end

function Tab.SectionEnter(row)
    GT.Theme.Paint(row.title, GT.Theme.BLUE)
    RowTip(row, GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_OPEN_OR_CLOSE_THIS))
end

function Tab.SectionExit(row)
    GT.Theme.Paint(row.title, GT.Theme.VIOLET)
    GT.Theme.HideTip()
end

function Tab.SectionUp(row, button, upInside)
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    local section = row.data.section
    GC.sv.collapsed[section] = not GC.sv.collapsed[section] or nil
    GC.RefreshRows()
    Tab:Refresh()
end

function Tab.MessageEnter(row)
    row.Highlight:SetHidden(false)
    RowTip(row, row.data.msg.text .. "\n" .. GetString(SI_FURYSGUILDTOOLSET_LOADS_THIS_MESSAGE_INTO_CHAT_PRESS))
end

function Tab.MessageExit(row)
    row.Highlight:SetHidden(true)
    GT.Theme.HideTip()
end

function Tab.MessageUp(row, button, upInside)
    if upInside and button == MOUSE_BUTTON_INDEX_LEFT then GC.SendToChat(row.data.msg) end
end

-- The page

function Tab:BuildBar(root)
    local T, GM = GT.Theme, GT.GuildMail
    self.guild = T.DropDown("$(parent)Guild", root)
    self.guild:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    local label = GM.Label("$(parent)WhisperLabel", root, GetString(SI_FURYSGUILDTOOLSET_WHISPER_TO), T.FONT_BODY, T.SUB)
    label:SetAnchor(LEFT, self.guild, RIGHT, 18, 0)
    local back
    back, self.whisper = GM.EditBox("$(parent)Whisper", root, false, GC.WHISPER_CHARS)
    back:SetDimensions(190, 28)
    back:SetAnchor(LEFT, label, RIGHT, 8, 0)
    self.whisper:SetHandler("OnTextChanged", function(edit) GC.whisperName = edit:GetText() end)
    self.search = T.SearchBox("FurysGuildToolset_CrierTabSearch", root, 250, GetString(SI_FURYSGUILDTOOLSET_CR_SEARCH),
        function() self:Refresh() end)
    self.search:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 0)
end

function Tab:Build(parent)
    local root = WINDOW_MANAGER:CreateControl("FurysGuildToolset_CrierTab", parent, CT_CONTROL)
    self:BuildBar(root)
    local editor = GC.Editor:Build(root)
    editor:SetWidth(EDITOR_WIDTH)
    editor:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, BAR_HEIGHT)
    editor:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, 0)
    local list = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)List", root, "ZO_ScrollList")
    list:SetAnchor(TOPLEFT, root, TOPLEFT, 0, BAR_HEIGHT)
    list:SetAnchor(BOTTOMRIGHT, editor, BOTTOMLEFT, -10, 0)
    ZO_ScrollList_AddDataType(list, SECTION_ROW, "FurysGuildToolset_CrierTabSection", SECTION_HEIGHT, SetupSection)
    ZO_ScrollList_AddDataType(list, MESSAGE_ROW, "FurysGuildToolset_CrierTabMessage", MESSAGE_HEIGHT, SetupMessage)
    Tab.list = list
    self.empty = GT.Theme.EmptyState("FurysGuildToolset_CrierTabEmpty", list)
    self.root = root
    -- The game keeps the height a list had when it was first drawn, measured from the bottom, so in a
    -- lower window the rows ran up behind the bar. They hang from the top now, FitList sets the height.
    self.contents = list:GetNamedChild("Contents")
    self.contents:ClearAnchors()
    self.contents:SetAnchor(TOPLEFT, list, TOPLEFT, 0, 0)
    self.contents:SetAnchor(TOPRIGHT, list, TOPRIGHT, -ZO_SCROLL_BAR_WIDTH, 0)
    list:SetHandler("OnRectHeightChanged", function() self:Refresh() end)
end

function Tab:FitList()
    local height = self.list:GetHeight()
    if height > 0 then self.contents:SetHeight(height) end
end

function Tab:RefreshBar()
    local guilds = {}
    for i = 1, GetNumGuilds() do guilds[i] = { id = i, label = GetGuildName(GetGuildId(i)) } end
    self.guild:SetHidden(#guilds == 0)
    if #guilds > 0 then
        GT.Theme.SetDrop(self.guild, { prefix = GetString(SI_FURYSGUILDTOOLSET_POST_GUILD_MESSAGES_TO) .. " ", choices = guilds,
            value = GC.sv.guild, tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_WHOSE_CHAT_GETS_THE), onPick = function(index)
                GC.sv.guild = index
                GC.RefreshHeader()
            end })
    end
    local name = GC.whisperName or ""
    if self.whisper:GetText() ~= name then self.whisper:SetText(name) end
end

local function Matches(messages, search)
    if search == "" then return messages end
    local found = {}
    for _, m in ipairs(messages) do
        if zo_plainstrfind(zo_strlower(m.text or ""), search) then found[#found + 1] = m end
    end
    return found
end

function Tab:FillList()
    local search, groups = self.search:GetSearch(), GC.Groups()
    ZO_ScrollList_Clear(self.list)
    local rows = ZO_ScrollList_GetDataList(self.list)
    for _, section in ipairs(GC.Categories()) do
        local found = Matches(groups[section], search)
        -- While searching, every section with a hit is open.
        local closed = search == "" and GC.sv.collapsed[section] == true
        if #found > 0 then
            rows[#rows + 1] = ZO_ScrollList_CreateDataEntry(SECTION_ROW, { section = section, total = #groups[section], closed = closed })
        end
        for i, m in ipairs(closed and {} or found) do
            rows[#rows + 1] = ZO_ScrollList_CreateDataEntry(MESSAGE_ROW, { msg = m, stripe = i % 2 == 0 })
        end
    end
    self:FitList()
    ZO_ScrollList_Commit(self.list)
    local nothing
    if #rows == 0 then
        nothing = GetString(search == "" and SI_FURYSGUILDTOOLSET_CR_EMPTY or SI_FURYSGUILDTOOLSET_CR_NONE_FOUND)
    end
    GT.Theme.ShowEmpty(self.empty, nothing)
end

function Tab:Refresh()
    if not self.root or self.root:IsHidden() then return end
    if not GC.Editor:IsCurrent() then return GC.Editor:Reset() end   -- comes back here with a draft
    Tab.rowWidth = self.list:GetWidth() - ZO_SCROLL_BAR_WIDTH
    self:RefreshBar()
    self:FillList()
    GC.Editor:Refresh()
end

function Tab:SetShown(shown, area)
    if not shown then
        if self.root then self.root:SetHidden(true) end
        return
    end
    if not self.root then self:Build(area:GetParent()) end
    self.root:ClearAnchors()
    self.root:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 0)
    self.root:SetAnchor(BOTTOMRIGHT, area, BOTTOMRIGHT, 0, 0)
    self.root:SetHidden(false)
    self:Refresh()
end
