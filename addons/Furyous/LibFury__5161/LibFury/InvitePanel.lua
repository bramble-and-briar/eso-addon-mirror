-- Auto invite: the panel every Fury addon shows, and the pop-up that adds and edits a code ad. See Invite.lua.

local I = LibFury.Invite
local N = I.inner
local MAX_GROUP, AD_DEFAULT, AD_MAX_COUNT, PUBLIC, ALL, run = N.MAX_GROUP, N.AD_DEFAULT, N.AD_MAX_COUNT, N.PUBLIC, N.ALL, N.run

local CODE_MAX_CHARS = 30
local AD_MAX_CHARS = 350   -- a chat line's limit

-- Code ad pop-up: Add and Edit open it. A bigger text box, the letter count, Default, Cancel and Save.
-- Enter saves, Esc cancels. Made the first time it is needed, with the look of the addon whose panel
-- opened it.
local ED_W, ED_PAD, ED_BOX_H = 520, 20, 96
local editor

local function AdEditor(T)
    if editor then return editor end
    local name = "LibFury_InviteAdEditor"
    local win = T.PopupWindow(name, ED_W, -80)
    local e = { win = win }
    e.title = WINDOW_MANAGER:CreateControl(name .. "Title", win, CT_LABEL)
    e.title:SetFont(T.FONT_SECTION)
    e.title:SetWidth(ED_W - 2 * ED_PAD)
    T.Paint(e.title, T.BLUE)
    e.title:SetAnchor(TOPLEFT, win, TOPLEFT, ED_PAD, 16)

    e.back = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Text", win, "ZO_MultiLineEditBackdrop_Keyboard")
    e.back:SetDimensions(ED_W - 2 * ED_PAD, ED_BOX_H)
    e.back:SetAnchor(TOPLEFT, e.title, BOTTOMLEFT, 0, 12)
    e.box = WINDOW_MANAGER:CreateControlFromVirtual(name .. "TextBox", e.back, "ZO_DefaultEditMultiLineForBackdrop")
    e.box:SetMaxInputChars(AD_MAX_CHARS)
    T.SkinEdit(e.back, e.box)
    T.Tip(e.back, GetString(SI_LIBFURY_THE_LINE_COPY_PUTS_IN_THE))

    e.count = WINDOW_MANAGER:CreateControl(name .. "Count", win, CT_LABEL)
    e.count:SetFont(T.FONT_SMALL)
    T.Paint(e.count, T.MUTED)
    e.count:SetAnchor(TOPLEFT, e.back, BOTTOMLEFT, 0, 10)
    e.default = T.Button(name .. "Default", win, GetString(SI_LIBFURY_DEFAULT), function()
        e.box:SetText(AD_DEFAULT)
    end, string.format(GetString(SI_LIBFURY_PUTS_THE_FIRST_LINE_IN_THE_BOX), AD_DEFAULT))
    e.default:SetWidth(110)
    e.default:SetAnchor(TOPRIGHT, e.back, BOTTOMRIGHT, 0, 6)

    local function Close()
        e.index = nil
        e.box:LoseFocus()
        win:SetHidden(true)
        T.HideTip()
    end
    local function Save()
        if win:IsHidden() then return end
        local text = string.gsub(e.box:GetText() or "", "[\r\n]+", " ")
        local index = e.index
        if index == "new" then
            if not I:AddAd() then Close() return end
            index = I:AdPick()
        end
        I:SetAd(text, index)
        Close()
    end
    e.save = T.Button(name .. "Save", win, GetString(SI_SAVE), Save, GetString(SI_LIBFURY_SAVES_THIS_CODE_AD_ENTER), "main")
    e.save:SetDimensions(150, 30)
    e.save:SetAnchor(TOPRIGHT, e.default, BOTTOMRIGHT, 0, 16)
    e.cancel = T.Button(name .. "Cancel", win, GetString(SI_DIALOG_CANCEL), Close,
        GetString(SI_LIBFURY_CLOSES_THIS_AND_CHANGES_NOTHING_ESC))
    e.cancel:SetDimensions(120, 30)
    e.cancel:SetAnchor(RIGHT, e.save, LEFT, -10, 0)
    win:SetHeight(16 + 30 + 12 + ED_BOX_H + 6 + 30 + 16 + 30 + 16)

    e.box:SetHandler("OnTextChanged", function(control)
        e.count:SetText(string.format(GetString(SI_LIBFURY_CODE_IS_YOUR_CODE_OF_LETTERS), #I:AdText(control:GetText()), AD_MAX_CHARS))
    end)
    e.box:SetHandler("OnEnter", Save)
    e.box:SetHandler("OnEscape", Close)
    win:SetHandler("OnMouseUp", function() e.box:TakeFocus() end)
    T.FadeIn(win)

    -- index: a saved ad's number, or "new" for Add.
    function e:Open(index)
        self.index = index
        if index == "new" then
            self.title:SetText(GetString(SI_LIBFURY_NEW_CODE_AD))
            self.box:SetText(AD_DEFAULT)
        else
            self.title:SetText(string.format(GetString(SI_LIBFURY_EDIT_CODE_AD), index))
            self.box:SetText(I:Ad(index))
        end
        self.win:SetHidden(false)
        self.box:TakeFocus()
    end
    editor = e
    return e
end

-- The panel, the same in every addon. T is that addon's look (LibFury:New); name the first part of its control
-- names. opts.wide puts How it works beside the settings (else under them); opts.buttons adds Turn on at the
-- bottom (Copy code ad moved up into the Code ad row) (a window without a footer of its own).
local LEFT_W, ROW_LABEL, AD_BUTTON_W = 540, 150, 90

local function DrawFill(p, T, ev)
    local choices = {}
    if ev then
        choices[#choices + 1] = { id = "event",
            label = string.format(GetString(SI_LIBFURY_THE_EVENT_S_GROUP_THEN_OFF), ev.size or MAX_GROUP),
            tip = string.format(GetString(SI_LIBFURY_FILLS_EVENT_S_GROUP), tostring(ev.title)) }
    end
    choices[#choices + 1] = { id = "dynamic", label = GetString(SI_LIBFURY_DYNAMIC_GROUP_KEEP_IT_FULL) }
    choices[#choices + 1] = { id = "ia", label = GetString(SI_LIBFURY_IA_2_THEN_OFF) }
    choices[#choices + 1] = { id = "group", label = GetString(SI_LIBFURY_GROUP_4_THEN_OFF) }
    choices[#choices + 1] = { id = "trial", label = GetString(SI_LIBFURY_TRIAL_12_THEN_OFF) }
    T.SetDrop(p.fill, { value = I:Fill(), choices = choices, allId = false, min = 280,
        tip = GetString(SI_LIBFURY_HOW_FAR_AUTO_INVITE_GOES_WHEN),
        onPick = function(id) I:SetFill(id) end })
end

local function DrawListen(p, T)
    local guilds = {}
    for i = 1, GetNumGuilds() do
        local id = GetGuildId(i)
        guilds[#guilds + 1] = { id = id, label = GetGuildName(id) }
    end
    T.SortChoices(guilds)
    local listen = { { id = ALL, label = GetString(SI_BUFFS_OPTIONS_ALL_ENABLED) },
        { id = PUBLIC, label = GetString(SI_LIBFURY_PUBLIC_CHAT_SAY_YELL_ZONE) } }
    for _, c in ipairs(guilds) do listen[#listen + 1] = c end
    T.SetDrop(p.listen, { value = I:Listen(), choices = listen, allId = ALL, multi = true, min = 240,
        tip = GetString(SI_LIBFURY_THE_CHATS_WHERE_TYPING_THE_CODE),
        onPick = function(value) I:SetListen(value) end })
end

local function DrawAds(p, T)
    local ads = {}
    for i = 1, I:AdCount() do ads[#ads + 1] = { id = i, label = I:AdLabel(i) } end
    T.SetDrop(p.adPick, { value = I:AdPick(), choices = ads, allId = false, min = LEFT_W - ROW_LABEL,
        tip = string.format(GetString(SI_LIBFURY_YOUR_SAVED_CODE_ADS_UP_TO), AD_MAX_COUNT),
        onPick = function(id) I:PickAd(id) end })
    p.adAdd:SetHidden(#ads >= AD_MAX_COUNT)
    p.adDelete:SetHidden(#ads <= 1)
    T.LayoutBar(p.adBar, { p.adAdd, p.adEdit, p.adCopy, p.adDelete }, {}, 8)
end

-- Kick offline members: on or off, and after how many minutes.
local function AddKickRow(p, T, root, Label, Box, kickLabel)
    p.kick = T.Button("$(parent)Kick", root, "", function() I:SetKick(not I:Kick()) end,
        GetString(SI_LIBFURY_KICK_OFFLINE_MEMBERS_WHILE_AUTO_INVITE))
    p.kick:SetWidth(170)
    p.kick:SetAnchor(LEFT, kickLabel, RIGHT, 0, 0)
    local after = Label("KickAfter", GetString(SI_LIBFURY_AFTER))
    after:SetAnchor(LEFT, p.kick, RIGHT, 10, 0)
    p.minutesBack, p.minutesBox = Box("Minutes", 50, 2, GetString(SI_LIBFURY_MINUTES_SOMEONE_HAS_TO_BE_OFFLINE))
    p.minutesBack:SetAnchor(LEFT, after, RIGHT, 8, 0)
    p.minutesBox:SetTextType(TEXT_TYPE_NUMERIC_UNSIGNED_INT)
    p.minutesBox:SetHandler("OnFocusLost", function(control) I:SetMinutes(control:GetText()) end)
    local minutes = Label("KickMinutes", GetString(SI_LIBFURY_MINUTES))
    minutes:SetAnchor(LEFT, p.minutesBack, RIGHT, 8, 0)
end

local function AddAdButtons(p, T, root)
    p.adAdd = T.Button("$(parent)AdAdd", root, GetString(SI_GAMEPAD_TRADE_ADD), function() AdEditor(T):Open("new") end,
        string.format(GetString(SI_LIBFURY_ADDS_A_NEW_CODE_AD_UP), AD_MAX_COUNT))
    p.adAdd:SetWidth(AD_BUTTON_W)
    p.adEdit = T.Button("$(parent)AdEdit", root, GetString(SI_GROUP_FINDER_EDIT_GROUP), function() AdEditor(T):Open(I:AdPick()) end,
        GetString(SI_LIBFURY_CHANGES_THE_PICKED_CODE_AD_IN))
    p.adEdit:SetWidth(AD_BUTTON_W)
    p.adCopy = T.Button("$(parent)AdCopy", root, GetString(SI_UI_ERROR_COPY), function() I:CopyAd() end,
        GetString(SI_LIBFURY_PUTS_THE_PICKED_CODE_AD_IN))
    p.adCopy:SetWidth(AD_BUTTON_W)
    p.adDelete = T.Button("$(parent)AdDelete", root, GetString(SI_MAIL_READ_DELETE), function()
        local index = I:AdPick()
        T.Confirm(GetString(SI_LIBFURY_DELETE_THIS_CODE_AD), I:AdLabel(index), GetString(SI_MAIL_READ_DELETE),
            function() I:DeleteAd(index) end, nil, "danger")
    end, GetString(SI_LIBFURY_DELETES_THE_PICKED_CODE_AD_ASKS))
    p.adDelete:SetWidth(AD_BUTTON_W)
end

function I:Panel(T, parent, name, opts)
    opts = opts or {}
    self.noteT = self.noteT or T
    local root = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    local p = { root = root, T = T }
    local function Label(key, text, font, color)
        local label = WINDOW_MANAGER:CreateControl("$(parent)" .. key, root, CT_LABEL)
        label:SetFont(font or T.FONT_BODY)
        label:SetText(text or "")
        T.Paint(label, color or T.TEXT)
        return label
    end
    local function Box(key, width, maxChars, tip)
        local back = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)" .. key, root, "ZO_SingleLineEditBackdrop_Keyboard")
        back:SetDimensions(width, 28)
        local box = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Box", back, "ZO_DefaultEditForBackdrop")
        box:SetMaxInputChars(maxChars)
        box:SetHandler("OnEnter", function(control) control:LoseFocus() end)
        T.SkinEdit(back, box)
        T.Tip(back, tip)
        return back, box
    end
    local function Row(key, text, above, gap)
        local label = Label(key, text, nil, T.SUB)
        label:SetWidth(ROW_LABEL)
        label:SetAnchor(TOPLEFT, above, BOTTOMLEFT, 0, gap)
        return label
    end

    p.head = Label("Head", GetString(SI_LIBFURY_INVITE_BY_CODE), T.FONT_HEADER, T.BLUE)
    p.head:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    p.state = Label("State", "")
    p.state:SetAnchor(LEFT, p.head, RIGHT, 14, 0)
    p.onOff = T.Button("$(parent)OnOff", root, GetString(SI_LIBFURY_TURN_ON), function() I:Toggle() end, function()
        return string.format(GetString(SI_LIBFURY_TURNS_AUTO_INVITE_ON_AS_FILL), I:Code())
    end)
    p.onOff:SetAnchor(LEFT, p.state, RIGHT, 14, 0)
    p.status = Label("Status", "", T.FONT_SMALL, T.MUTED)
    p.status:SetWidth(LEFT_W)
    p.status:SetAnchor(TOPLEFT, p.head, BOTTOMLEFT, 0, 8)

    local codeLabel = Row("CodeLabel", "Code", p.status, 16)
    p.codeBack, p.codeBox = Box("Code", 160, CODE_MAX_CHARS, GetString(SI_LIBFURY_THE_INVITE_CODE_THE_WHOLE_CHAT))
    p.codeBack:SetAnchor(LEFT, codeLabel, RIGHT, 0, 0)
    p.codeBox:SetHandler("OnEscape", function(control)
        control:SetText(I:Code())
        control:LoseFocus()
    end)
    p.codeBox:SetHandler("OnFocusLost", function(control) I:SetCode(control:GetText()) end)

    local fillLabel = Row("FillLabel", GetString(SI_LIBFURY_FILL_TO), codeLabel, 20)
    p.fill = T.DropDown("$(parent)Fill", root)
    p.fill:SetAnchor(LEFT, fillLabel, RIGHT, 0, 0)

    local listenLabel = Row("ListenLabel", GetString(SI_LIBFURY_LISTEN_IN), fillLabel, 20)
    p.listen = T.DropDown("$(parent)Listen", root)
    p.listen:SetAnchor(LEFT, listenLabel, RIGHT, 0, 0)

    local kickLabel = Row("KickLabel", GetString(SI_LIBFURY_OFFLINE_MEMBERS), listenLabel, 20)
    AddKickRow(p, T, root, Label, Box, kickLabel)

    local adLabel = Row("AdLabel", GetString(SI_LIBFURY_CODE_AD), kickLabel, 20)
    -- A drop-down of saved ads, and under it Add, Edit, Copy, Delete. Add and Edit open the Code ad
    -- pop-up. Copy moved here from the bottom of the window.
    p.adPick = T.DropDown("$(parent)AdPick", root)
    p.adPick:SetAnchor(LEFT, adLabel, RIGHT, 0, 0)
    AddAdButtons(p, T, root)
    p.adBar = WINDOW_MANAGER:CreateControl("$(parent)AdBar", root, CT_CONTROL)
    p.adBar:SetDimensions(LEFT_W - ROW_LABEL, 30)
    p.adBar:SetAnchor(TOPLEFT, p.adPick, BOTTOMLEFT, 0, 8)
    p.adNote = Label("AdNote", GetString(SI_LIBFURY_COPY_PUTS_THE_PICKED_AD_IN), T.FONT_SMALL, T.MUTED)
    p.adNote:SetAnchor(TOPLEFT, p.adBar, BOTTOMLEFT, 0, 6)

    p.how = Label("How", "", T.FONT_SMALL, T.MUTED)
    if opts.wide then
        p.how:SetAnchor(TOPLEFT, root, TOPLEFT, LEFT_W + 40, 4)
        p.how:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 4)
    else
        p.how:SetAnchor(TOPLEFT, adLabel, BOTTOMLEFT, 0, 90)
        p.how:SetWidth(LEFT_W)
    end

    if opts.buttons then
        p.turn = T.Button("$(parent)Turn", root, GetString(SI_LIBFURY_TURN_ON), function() I:Toggle() end,
            GetString(SI_LIBFURY_TURNS_AUTO_INVITE_ON_AS_FILL_2), "main")
        p.turn:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 0, 0)
    end

    function p:Update()
        local state = I:StateText()
        local color = (state == "ON" and "5EE6A0") or (state == "OFF" and "FFA45C") or "FFC857"
        self.state:SetText(string.format("|c%s%s|r", color, state))
        self.status:SetText(run.on and I:Status() or string.format(GetString(SI_LIBFURY_OFF_TURN_ON_STATUS), I:Status()))
        self.onOff:SetText(run.on and (GetString(SI_LIBFURY_TURN_OFF)) or GetString(SI_LIBFURY_TURN_ON))
        if self.turn then
            self.turn:SetText(run.on and (GetString(SI_LIBFURY_TURN_OFF)) or GetString(SI_LIBFURY_TURN_ON))
        end
        if not self.codeBox:HasFocus() then self.codeBox:SetText(I:Code()) end
        local ev = I:Event()
        DrawFill(self, T, ev)
        DrawListen(self, T)
        self.kick:SetText(I:Kick() and (GetString(SI_LIBFURY_KICK_OFFLINE_ON)) or GetString(SI_LIBFURY_KICK_OFFLINE_OFF))
        if not self.minutesBox:HasFocus() then self.minutesBox:SetText(tostring(I:Minutes())) end
        DrawAds(self, T)
        self.how:SetText(GetString(ev and SI_LIBFURY_HOW_IT_WORKS_TEXT_EVENT or SI_LIBFURY_HOW_IT_WORKS_TEXT))
    end

    self.panels[#self.panels + 1] = p
    p:Update()
    return p
end
