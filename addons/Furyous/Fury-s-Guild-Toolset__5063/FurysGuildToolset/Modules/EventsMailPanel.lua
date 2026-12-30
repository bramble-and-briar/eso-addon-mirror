-- Weekly mail: its panel, and the window its look is set in. See EventsMail.lua.

local GT = FurysGuildToolset
local U = GT.Util
local Events = GT.Events
local Trimmed = LibFury.Text.Trimmed
local I = Events.mailInner
local DAY_LONG, PALETTE, MAIL_ICONS = I.DAY_LONG, I.PALETTE, I.MAIL_ICONS

local MAX_PASTE = 12000
local BODY_BOX_CHARS = 2000            -- the box takes more than a mail does, so the counter can say "too long"
local ICON_SIZES = {
    { id = 24, label = GetString(SI_FURYSGUILDTOOLSET_SMALL) },
    { id = 32, label = GetString(SI_FURYSGUILDTOOLSET_MEDIUM) },
    { id = 40, label = GetString(SI_FURYSGUILDTOOLSET_LARGE) },
}

-- Six looks, and empty days shown or skipped.
local LAYOUT_CHOICES = {
    { id = "day", label = GetString(SI_FURYSGUILDTOOLSET_BY_DAY_BRACKETS) },
    { id = "banner", label = GetString(SI_FURYSGUILDTOOLSET_BANNER_DAYS) },
    { id = "agenda", label = GetString(SI_FURYSGUILDTOOLSET_AGENDA) },
    { id = "timefirst", label = GetString(SI_FURYSGUILDTOOLSET_TIME_FIRST) },
    { id = "compact", label = GetString(SI_FURYSGUILDTOOLSET_COMPACT_A_LINE_PER_DAY) },
    { id = "line", label = GetString(SI_FURYSGUILDTOOLSET_ONE_LINE_PER_EVENT) },
}
local EMPTY_CHOICES = {
    { id = "skip", label = GetString(SI_FURYSGUILDTOOLSET_EMPTY_DAYS_SKIP) },
    { id = "show", label = GetString(SI_FURYSGUILDTOOLSET_EMPTY_DAYS_NO_EVENTS) },
}

-- A Trader: line under the heading, off by default. The game's text already says where it is ("Zulgozu
-- in Daggerfall"), as on its Home page.
local TRADER_CHOICES = {
    { id = "off", label = GetString(SI_FURYSGUILDTOOLSET_TRADER_LEAVE_OUT) },
    { id = "show", label = GetString(SI_FURYSGUILDTOOLSET_TRADER_UNDER_THE_HEADING) },
}
local ZONE_CHOICES = {
    { id = "Central", label = "Central" }, { id = "Eastern", label = "Eastern" },
    { id = "Mountain", label = "Mountain" }, { id = "Pacific", label = "Pacific" },
    { id = "UTC", label = "UTC" }, { id = "", label = GetString(SI_FURYSGUILDTOOLSET_NONE_NO_TIME_ZONE_IN_THE) },
}

-- The panel

local Label, EditBox = GT.Label, GT.EditBox

local function Ordinal(n)
    local s = "th"
    if n % 100 < 11 or n % 100 > 13 then
        local last = n % 10
        if last == 1 then
            s = "st"
        elseif last == 2 then
            s = "nd"
        elseif last == 3 then
            s = "rd"
        end
    end
    return n .. s
end

function Events:BuildMailPanel(parent)
    local T = GT.Theme
    -- The root was "FurysGuildToolset_EventsMail", so its "$(parent)Template" button clashed with the
    -- template window FurysGuildToolset_EventsMailTemplate.
    local root = WINDOW_MANAGER:CreateControl("FurysGuildToolset_EventsMailPanel", parent, CT_CONTROL)
    local ui = { root = root }
    self.mailUI = ui
    local LEFT_W = 430

    -- Left: 1. the paste.
    ui.pasteHead = Label("$(parent)PasteHead", root, GetString(SI_FURYSGUILDTOOLSET_N1_PASTE_THE_SESH_CALENDAR), T.FONT_HEADER, T.BLUE)
    ui.pasteHead:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    local pasteHint = Label("$(parent)PasteHint", root, "Ctrl+V", T.FONT_SMALL, T.MUTED)
    pasteHint:SetAnchor(BOTTOMRIGHT, ui.pasteHead, BOTTOMLEFT, LEFT_W, 0)
    ui.pasteBack, ui.paste = EditBox("$(parent)Paste", root, true, MAX_PASTE,
        GetString(SI_FURYSGUILDTOOLSET_ON_THE_SESH_CALENDAR_PAGE_SELECT))
    ui.pasteBack:SetAnchor(TOPLEFT, ui.pasteHead, BOTTOMLEFT, 0, 6)
    ui.pasteBack:SetAnchor(BOTTOMRIGHT, root, BOTTOMLEFT, LEFT_W, -262)
    -- No Read paste button; a changed paste or note writes the mail half a second later. Only a real
    -- change: filling the boxes from the saved text doesn't.
    local function Changed(field, text)
        local m = self:MailSV()
        if (m[field] or "") == text then return end
        m[field] = text
        EVENT_MANAGER:UnregisterForUpdate("FurysGuildToolset_EventsMailRead")
        EVENT_MANAGER:RegisterForUpdate("FurysGuildToolset_EventsMailRead", 500, function()
            EVENT_MANAGER:UnregisterForUpdate("FurysGuildToolset_EventsMailRead")
            self:MailRead(true)
        end)
    end
    ui.paste:SetHandler("OnTextChanged", function(control) Changed("paste", control:GetText()) end)

    ui.show = T.DropDown("$(parent)Show", root)
    ui.show:SetAnchor(TOPLEFT, ui.pasteBack, BOTTOMLEFT, 0, 8)

    -- Left: this week's notes for the top of the mail.
    ui.notesHead = Label("$(parent)NotesHead", root, GetString(SI_FURYSGUILDTOOLSET_NOTES_AT_THE_TOP), T.FONT_BODY, T.SUB)
    ui.notesHead:SetAnchor(TOPLEFT, ui.show, BOTTOMLEFT, 0, 12)
    local notesHint = Label("$(parent)NotesHint", root, GetString(SI_FURYSGUILDTOOLSET_THIS_WEEK_ONLY_ONE_PER_LINE), T.FONT_SMALL, T.MUTED)
    notesHint:SetAnchor(BOTTOMRIGHT, ui.notesHead, BOTTOMLEFT, LEFT_W, 0)
    ui.notesBack, ui.notes = EditBox("$(parent)Notes", root, true, 400,
        GetString(SI_FURYSGUILDTOOLSET_LINES_FOR_THE_TOP_OF_THIS))
    ui.notesBack:SetHeight(64)
    ui.notesBack:SetAnchor(TOPLEFT, ui.notesHead, BOTTOMLEFT, 0, 4)
    ui.notesBack:SetAnchor(TOPRIGHT, ui.notesHead, BOTTOMLEFT, LEFT_W, 4)
    ui.notes:SetHandler("OnTextChanged", function(control) Changed("notes", control:GetText()) end)

    -- Left: 3. the reminder.
    ui.remindHead = Label("$(parent)RemindHead", root, GetString(SI_FURYSGUILDTOOLSET_N3_REMINDER), T.FONT_HEADER, T.BLUE)
    ui.remindHead:SetAnchor(TOPLEFT, ui.notesBack, BOTTOMLEFT, 0, 14)
    local remindHint = Label("$(parent)RemindHint", root, GetString(SI_FURYSGUILDTOOLSET_A_POP_UP_ONLY_NEVER_SENDS), T.FONT_SMALL, T.MUTED)
    remindHint:SetAnchor(BOTTOMRIGHT, ui.remindHead, BOTTOMLEFT, LEFT_W, 0)
    ui.rep = T.DropDown("$(parent)Repeat", root)
    ui.rep:SetAnchor(TOPLEFT, ui.remindHead, BOTTOMLEFT, 0, 8)
    ui.day = T.DropDown("$(parent)Day", root)
    ui.day:SetAnchor(TOPLEFT, ui.rep, BOTTOMLEFT, 0, 6)
    ui.hour = T.DropDown("$(parent)Hour", root)
    ui.hour:SetAnchor(LEFT, ui.day, RIGHT, 8, 0)

    -- Right: 2. the mail.
    ui.mailHead = Label("$(parent)MailHead", root, GetString(SI_FURYSGUILDTOOLSET_N2_THE_GUILD_MAIL), T.FONT_HEADER, T.BLUE)
    ui.mailHead:SetAnchor(TOPLEFT, root, TOPLEFT, LEFT_W + 24, 0)
    ui.count = Label("$(parent)Count", root, "", T.FONT_SMALL, T.SUB)
    ui.count:SetAnchor(BOTTOMRIGHT, root, TOPRIGHT, 0, ui.mailHead:GetTextHeight())
    ui.subjectBack, ui.subject = EditBox("$(parent)Subject", root, false, MAIL_MAX_SUBJECT_CHARACTERS,
        GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_S_SUBJECT_FILLED_FROM))
    ui.subjectBack:SetHeight(30)
    ui.subjectBack:SetAnchor(TOPLEFT, ui.mailHead, BOTTOMLEFT, 0, 6)
    ui.subjectBack:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, ui.mailHead:GetTextHeight() + 6)
    ui.subject:SetHandler("OnTextChanged", function(control) self:MailSV().subject = control:GetText() end)
    ui.bodyBack, ui.body = EditBox("$(parent)Body", root, true, BODY_BOX_CHARS,
        string.format(GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_AS_IT_WILL_GO_OUT_HOLDS), MAIL_MAX_BODY_CHARACTERS))
    ui.bodyBack:SetAnchor(TOPLEFT, ui.subjectBack, BOTTOMLEFT, 0, 8)
    ui.bodyBack:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, -40)
    ui.body:SetHandler("OnTextChanged", function(control)
        self:MailSV().body = control:GetText()
        self:MailCount()
    end)
    ui.tplNote = Label("$(parent)TplNote", root, "", T.FONT_SMALL, T.MUTED)
    ui.tplNote:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, LEFT_W + 24, -6)
    ui.tplButton = T.Button("$(parent)Template", root, GetString(SI_FURYSGUILDTOOLSET_EDIT_TEMPLATE), function() self:OpenMailTemplate(
        ) end,
        GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_TEMPLATE_FOR_THIS_GUILD))
    ui.tplButton:SetDimensions(150, 28)
    ui.tplButton:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, -2)
    ui.preview = T.Button("$(parent)Preview", root, GetString(SI_FURYSGUILDTOOLSET_PREVIEW), function() self:MailPreview() end,
        GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_MAIL_WITH_ITS_COLORS))
    ui.preview:SetDimensions(120, 28)
    ui.preview:SetAnchor(RIGHT, ui.tplButton, LEFT, -10, 0)

    ui.done = true
    return ui
end

function Events:MailCount()
    local ui = self.mailUI
    if not (ui and ui.done) then return end
    local n = ZoUTF8StringLength(ui.body:GetText())
    if n > MAIL_MAX_BODY_CHARACTERS then
        ui.count:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_X_TOO_LONG), n, MAIL_MAX_BODY_CHARACTERS))
    else
        ui.count:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_OK_2), n, MAIL_MAX_BODY_CHARACTERS))
    end
end

-- The mail as the game will show it: a pop-up label shows the colors and the icon.
function Events:MailPreview()
    local m = self:MailSV()
    if Trimmed(m.body) == "" then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NOTHING_TO_PREVIEW_YET_PASTE_THE))
        return
    end
    GT.Theme.Confirm(Trimmed(m.subject) ~= "" and ((m.subject or "") .. "|r") or GetString(SI_FURYSGUILDTOOLSET_PREVIEW), (m.body or "")
        .. "|r", GetString(SI_FURYSGUILDTOOLSET_SEND_2),
        function() self:AskSendMail() end)   -- Cancel closes; one Close button was a twin of Cancel
end

function Events:MailFillBoxes()
    local ui = self.mailUI
    if not (ui and ui.done) then return end
    local m = self:MailSV()
    if ui.paste:GetText() ~= (m.paste or "") then ui.paste:SetText(m.paste or "") end
    if ui.notes:GetText() ~= (m.notes or "") then ui.notes:SetText(m.notes or "") end
    if ui.subject:GetText() ~= (m.subject or "") then ui.subject:SetText(m.subject or "") end
    if ui.body:GetText() ~= (m.body or "") then ui.body:SetText(m.body or "") end
    self:MailCount()
end

function Events:MailRefreshPanel()
    local ui = self.mailUI
    if not (ui and ui.done) then return end
    local T = GT.Theme
    local m = self:MailSV()
    local guildId = self:MailGuild()
    T.SetDrop(ui.show, { prefix = GetString(SI_LIBFURY_W_SHOW), value = m.week and "week" or "all",
        choices = { { id = "week", label = GetString(SI_FURYSGUILDTOOLSET_NEXT_7_DAYS) },
            { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_PASTED) } },
        tip = GetString(SI_FURYSGUILDTOOLSET_NEXT_7_DAYS_ONLY_EVENTS_FROM),
        onPick = function(id) m.week = (id == "week"); self:MailRead(true); self:MailRefreshPanel() end })

    local r = self:MailReminder(guildId)
    local function Changed()
        m.handled[tostring(guildId)] = GetTimeStamp()   -- a new reminder starts with the next due time
        m.later[tostring(guildId)] = nil
        self:RegisterMailReminder()
        self:MailRefreshPanel()
    end
    T.SetDrop(ui.rep, { prefix = GetString(SI_FURYSGUILDTOOLSET_REPEAT), value = r.rep, min = 200,
        choices = { { id = "off", label = GetString(SI_FURYSGUILDTOOLSET_OFF_3) },
            { id = "week", label = GetString(SI_FURYSGUILDTOOLSET_EVERY_WEEK) },
            { id = "month", label = GetString(SI_FURYSGUILDTOOLSET_EVERY_MONTH) } },
        tip = GetString(SI_FURYSGUILDTOOLSET_A_POP_UP_THAT_REMINDS_YOU),
        onPick = function(id) r.rep = id; Changed() end })
    local dayChoices, dayValue = {}
    if r.rep == "month" then
        for d = 1, 28 do dayChoices[#dayChoices + 1] = { id = d, label = Ordinal(d) } end
        dayChoices[#dayChoices + 1] = { id = 0, label = GetString(SI_FURYSGUILDTOOLSET_LAST_DAY) }
        dayValue = r.mday
    else
        for d = 0, 6 do dayChoices[#dayChoices + 1] = { id = d, label = DAY_LONG[d + 1] } end
        dayValue = r.wday
    end
    T.SetDrop(ui.day, { prefix = GetString(SI_FURYSGUILDTOOLSET_ON_3), value = dayValue, choices = dayChoices, allId = false, min = 200,
        tip = r.rep == "month" and (GetString(SI_FURYSGUILDTOOLSET_THE_DATE_EACH_MONTH_THE_28TH))
            or GetString(SI_FURYSGUILDTOOLSET_THE_DAY_EACH_WEEK),
        onPick = function(id)
            if r.rep == "month" then r.mday = id else r.wday = id end
            Changed()
        end })
    T.SetDrop(ui.hour, { prefix = GetString(SI_FURYSGUILDTOOLSET_AT), value = r.hour, choices = U.HourChoices(), allId = false, min = 120,
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_TIME_YOUR_OWN_CLOCK_IF),
        onPick = function(id) r.hour = id; Changed() end })
    ui.day:SetHidden(r.rep == "off")
    ui.hour:SetHidden(r.rep == "off")
    ui.tplNote:SetText(self.mailLeftOut or (GetString(SI_FURYSGUILDTOOLSET_BUILT_FROM_THE_MAIL_TEMPLATE_FOR)
        .. (guildId and U.GuildName(guildId) or GetString(SI_FURYSGUILDTOOLSET_YOUR_GUILD))))
    self:MailFillBoxes()
end

-- Called by the Communications tab (Crier.lua): its Guild mail section shows this panel.
function Events:MailPanelShown(shown, area)
    if not shown then
        if self.mailUI then self.mailUI.root:SetHidden(true) end
        return false
    end
    local ui = self.mailUI or self:BuildMailPanel(area:GetParent())
    if not ui.done then ui.root:SetHidden(true) return false end   -- a failed build: show the list
    ui.root:ClearAnchors()
    ui.root:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 4)
    ui.root:SetAnchor(BOTTOMRIGHT, area, BOTTOMRIGHT, 0, 0)
    ui.root:SetHidden(false)
    self:MailRefreshPanel()
    return true
end

-- The template window

function Events:MailTemplateWindow()
    if self.tplUI then return self.tplUI end
    local T = GT.Theme
    local win = FurysGuildToolset_EventsMailTemplate
    SCENE_MANAGER:RegisterTopLevel(win, false)
    local ui = { win = win }
    local X, LABEL_W, W = 16, 130, 660
    local function Row(name, text, anchorTo, gap)
        local label = Label("$(parent)" .. name .. "Label", win, text, T.FONT_BODY, T.SUB)
        label:SetWidth(LABEL_W)
        if anchorTo then
            label:SetAnchor(TOPLEFT, anchorTo, BOTTOMLEFT, 0, gap or 12)
        else
            label:SetAnchor(TOPLEFT, win, TOPLEFT, X, 54)
        end
        return label
    end
    local subjectLabel = Row("Subject", GetString(SI_FURYSGUILDTOOLSET_SUBJECT_2))
    ui.subjectBack, ui.subject = EditBox("$(parent)Subject", win, false, MAIL_MAX_SUBJECT_CHARACTERS,
        GetString(SI_FURYSGUILDTOOLSET_DATES_BECOMES_THE_WEEK_S_DATES))
    ui.subjectBack:SetDimensions(W - 2 * X - LABEL_W, 30)
    ui.subjectBack:SetAnchor(LEFT, subjectLabel, RIGHT, 0, 0)
    local zoneLabel = Row("Zone", GetString(SI_FURYSGUILDTOOLSET_TIME_ZONE), subjectLabel, 20)
    ui.zone = T.DropDown("$(parent)ZoneDrop", win)
    ui.zone:SetAnchor(LEFT, zoneLabel, RIGHT, 0, 0)
    ui.trader = T.DropDown("$(parent)TraderDrop", win)
    ui.trader:SetAnchor(LEFT, ui.zone, RIGHT, 8, 0)
    local footLabel = Row("Foot", GetString(SI_FURYSGUILDTOOLSET_LAST_LINES), zoneLabel, 20)
    ui.footBack, ui.foot = EditBox("$(parent)Foot", win, true, 400,
        GetString(SI_FURYSGUILDTOOLSET_THE_LINES_AT_THE_END_OF))
    ui.footBack:SetDimensions(W - 2 * X - LABEL_W, 70)
    ui.footBack:SetAnchor(TOPLEFT, footLabel, TOPRIGHT, 0, -4)
    local inviteLabel = Row("Invite", GetString(SI_FURYSGUILDTOOLSET_DISCORD_INVITE), footLabel, 62)
    ui.inviteBack, ui.invite = EditBox("$(parent)Invite", win, false, 100,
        GetString(SI_FURYSGUILDTOOLSET_YOUR_DISCORD_INVITE_LIKE_DISCORD_GG))
    ui.inviteBack:SetDimensions(W - 2 * X - LABEL_W, 30)
    ui.inviteBack:SetAnchor(LEFT, inviteLabel, RIGHT, 0, 0)
    -- The look of the mail.
    local headingLabel = Row("Heading", GetString(SI_FURYSGUILDTOOLSET_HEADING_LINE), inviteLabel, 20)
    ui.headingBack, ui.heading = EditBox("$(parent)Heading", win, false, 80,
        GetString(SI_FURYSGUILDTOOLSET_THE_FIRST_LINE_OF_THE_MAIL))
    ui.headingBack:SetDimensions(W - 2 * X - LABEL_W, 30)
    ui.headingBack:SetAnchor(LEFT, headingLabel, RIGHT, 0, 0)
    local lookLabel = Row("Look", GetString(SI_LIBFURY_W_LOOK), headingLabel, 20)
    ui.layout = T.DropDown("$(parent)LayoutDrop", win)
    ui.layout:SetAnchor(LEFT, lookLabel, RIGHT, 0, 0)
    ui.empty = T.DropDown("$(parent)EmptyDrop", win)
    ui.empty:SetAnchor(LEFT, ui.layout, RIGHT, 8, 0)
    -- Heading color + note color, icon + icon size.
    local colorsLabel = Row("Colors", GetString(SI_FURYSGUILDTOOLSET_COLORS), lookLabel, 20)
    ui.headColor = T.DropDown("$(parent)HeadColorDrop", win)
    ui.headColor:SetAnchor(LEFT, colorsLabel, RIGHT, 0, 0)
    ui.noteColor = T.DropDown("$(parent)NoteColorDrop", win)
    ui.noteColor:SetAnchor(LEFT, ui.headColor, RIGHT, 8, 0)
    local iconLabel = Row("Icon", GetString(SI_FURYSGUILDTOOLSET_ICON), colorsLabel, 20)
    ui.icon = T.DropDown("$(parent)IconDrop", win)
    ui.icon:SetAnchor(LEFT, iconLabel, RIGHT, 0, 0)
    ui.iconSize = T.DropDown("$(parent)IconSizeDrop", win)
    ui.iconSize:SetAnchor(LEFT, ui.icon, RIGHT, 8, 0)
    local hint = Label("$(parent)Hint", win, GetString(SI_FURYSGUILDTOOLSET_DATES_THE_WEEK_S_DATES_GUILD), T.FONT_SMALL, T.MUTED)
    hint:SetWidth(W - 2 * X)
    hint:SetAnchor(TOPLEFT, iconLabel, BOTTOMLEFT, 0, 18)
    ui.save = T.Button("$(parent)Save", win, GetString(SI_SAVE), function() self:SaveMailTemplate() end,
        GetString(SI_FURYSGUILDTOOLSET_SAVES_THE_TEMPLATE_FOR_THIS_GUILD), "main")
    ui.save:SetDimensions(130, 28)
    ui.save:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -X, -14)
    local cancel = T.Button("$(parent)Cancel", win, GetString(SI_CANCEL), function() SCENE_MANAGER:HideTopLevel(win) end,
        GetString(SI_FURYSGUILDTOOLSET_CLOSE_WITHOUT_SAVING))
    cancel:SetDimensions(120, 28)
    cancel:SetAnchor(RIGHT, ui.save, LEFT, -10, 0)
    self.tplUI = ui
    return ui
end

function Events:OpenMailTemplate()
    local guildId = self:MailGuild()
    local ui = self:MailTemplateWindow()
    local t = self:MailTemplate(guildId)
    ui.guildId = guildId
    ui.zoneValue = t.zone
    FurysGuildToolset_EventsMailTemplateTitle:SetText(GetString(SI_FURYSGUILDTOOLSET_MAIL_TEMPLATE)
        .. (guildId and U.GuildName(guildId) or GetString(SI_FURYSGUILDTOOLSET_YOUR_GUILD)))
    ui.subject:SetText(t.subject)
    ui.foot:SetText(t.foot)
    ui.invite:SetText(t.invite)
    ui.heading:SetText(t.heading)
    ui.layoutValue = t.layout
    ui.emptyValue = t.emptyDays or "skip"
    ui.traderValue = t.trader or "off"
    -- Old templates (one Colors choice, icon on/off) open with what they meant.
    ui.headValue = t.headColor or (t.colors == "fury" and "violet") or (t.colors == "none" and "none") or "gold"
    ui.noteValue = t.noteColor or (t.colors == "none" and "none") or "sky"
    ui.iconValue = t.iconId or ((t.icon == false) and "none") or "calendar"
    ui.sizeValue = tonumber(t.iconSize) or 32
    local function ColorChoices(prefix)
        local list = {}
        for _, c in ipairs(PALETTE) do
            list[#list + 1] = { id = c.id, label = prefix .. (c.hex and ("|c" .. c.hex .. c.label .. "|r") or c.label) }
        end
        return list
    end
    local iconChoices = {}
    for _, i in ipairs(MAIL_ICONS) do
        iconChoices[#iconChoices + 1] = { id = i.id, label = i.path and string.format("|t20:20:%s|t %s", i.path, i.label) or i.label }
    end
    local function SetLook()
        local T = GT.Theme
        T.SetDrop(ui.layout, { value = ui.layoutValue, choices = LAYOUT_CHOICES, allId = false, min = 210,
            tip = GetString(SI_FURYSGUILDTOOLSET_HOW_THE_EVENTS_ARE_LAID_OUT),
            onPick = function(id) ui.layoutValue = id; SetLook() end })
        T.SetDrop(ui.empty, { value = ui.emptyValue, choices = EMPTY_CHOICES, allId = false, min = 205,
            tip = GetString(SI_FURYSGUILDTOOLSET_DAYS_WITH_NO_EVENTS_EVERY_DAY),
            onPick = function(id) ui.emptyValue = id; SetLook() end })
        T.SetDrop(ui.trader, { value = ui.traderValue, choices = TRADER_CHOICES, allId = false, min = 230,
            tip = GetString(SI_FURYSGUILDTOOLSET_A_TRADER_LINE_UNDER_THE_HEADING),
            onPick = function(id) ui.traderValue = id; SetLook() end })
        T.SetDrop(ui.headColor,
            { value = ui.headValue, choices = ColorChoices(GetString(SI_FURYSGUILDTOOLSET_HEADING)), allId = false, min = 205,
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_COLOR_OF_THE_HEADING_LINE),
            onPick = function(id) ui.headValue = id; SetLook() end })
        T.SetDrop(ui.noteColor,
            { value = ui.noteValue, choices = ColorChoices(GetString(SI_FURYSGUILDTOOLSET_NOTES)), allId = false, min = 205,
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_COLOR_OF_A_NOTE_S),
            onPick = function(id) ui.noteValue = id; SetLook() end })
        T.SetDrop(ui.icon, { value = ui.iconValue, choices = iconChoices, allId = false, min = 205,
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_PICTURE_IN_FRONT_OF_THE),
            onPick = function(id) ui.iconValue = id; SetLook() end })
        T.SetDrop(ui.iconSize,
            { value = ui.sizeValue, choices = ICON_SIZES, allId = false, min = 140, prefix = GetString(SI_FURYSGUILDTOOLSET_SIZE),
            tip = GetString(SI_FURYSGUILDTOOLSET_HOW_BIG_THE_ICON_IS_DRAWN),
            onPick = function(id) ui.sizeValue = id; SetLook() end })
        ui.iconSize:SetHidden(ui.iconValue == "none")
    end
    SetLook()
    local function SetZone()
        GT.Theme.SetDrop(ui.zone, { value = ui.zoneValue, choices = ZONE_CHOICES, allId = false, min = 180,
            tip = GetString(SI_FURYSGUILDTOOLSET_WRITTEN_AFTER_EACH_TIME_IN_THE),
            onPick = function(id) ui.zoneValue = id; SetZone() end })
    end
    SetZone()
    U.ShowOnTop(ui.win)
end

function Events:SaveMailTemplate()
    local ui = self.tplUI
    if not ui then return end
    local t = self:MailTemplate(ui.guildId)
    t.subject = Trimmed(ui.subject:GetText())
    t.foot = Trimmed(ui.foot:GetText())
    t.invite = Trimmed(ui.invite:GetText())
    t.zone = ui.zoneValue or ""
    t.heading = Trimmed(ui.heading:GetText())
    t.layout = ui.layoutValue or "day"
    t.emptyDays = ui.emptyValue or "skip"
    t.trader = ui.traderValue or "off"
    t.headColor = ui.headValue or "gold"
    t.noteColor = ui.noteValue or "sky"
    t.iconId = ui.iconValue or "calendar"
    t.iconSize = ui.sizeValue or 32
    SCENE_MANAGER:HideTopLevel(ui.win)
    if Trimmed(self:MailSV().paste) ~= "" then self:MailRead() end
end

-- This week's trader for the mail, as the game words it ("Zulgozu in Daggerfall"), or nil.
function Events:MailTraderText(guildId)
    if not guildId then return nil end
    local name = GetGuildOwnedKioskInfo(guildId)
    if not name or name == "" then return nil end
    return zo_strformat("<<1>>", name)
end
