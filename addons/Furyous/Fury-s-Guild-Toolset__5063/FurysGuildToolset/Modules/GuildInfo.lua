-- Guild tab (2026.12.17.05, Albert: "Track down everything the in game guild management interface
-- does ... show me how we can fill those holes", then "C3/J2 I want it ... do it"). The first tab:
-- the guild as a whole, the parts of the game's Guild home, Guild listing and Ranks screens that
-- the Toolset didn't have. One guild at a time (Guild drop-down), three views:
--   About us and MOTD       the message of the day and About us, read and edit (Save asks first);
--                           Post in guild chat; a line with members, trader, keep and applications;
--                           Release keep ownership (the game's own dialog asks).
--   Guild finder listing    every field of the game's Guild listing screen; Save listing (asks
--                           first) saves them all at once; Copy listing from another guild; Put
--                           guild link in chat.
--   Ranks and permissions   pick a rank (Rank drop-down), then every permission with a check box
--                           (2026.12.17.06, Albert). Rank editing (Albert J2): click a permission to
--                           turn it on or off; Edit rank renames, moves, adds, deletes or changes
--                           the rank's icon. Each change asks first, then saves all ranks
--                           at once, the way the game's Ranks screen saves.
-- Every call here is a public game call (ESOUI API list), gated by the same rank permissions as
-- the game's own screens. Nothing changes without a click and a confirm.

local GT = FurysGuildToolset
local U = GT.Util

local GI = GT:RegisterModule("guildinfo", { defaults = { view = "about" } })
GT.GuildInfo = GI

local EVENT_NS = "FurysGuildToolset_GuildInfo"
local RANK_DIALOG = "FURYSGUILDTOOLSET_RANKNAME"
local CHAT_MAX = 350   -- what the chat box takes
local DIM, WARN = "|c" .. GT.Theme.HEX.MUTED, "|c" .. GT.Theme.HEX.ORANGE

local GUILD_CHANNELS = {
    CHAT_CHANNEL_GUILD_1, CHAT_CHANNEL_GUILD_2, CHAT_CHANNEL_GUILD_3,
    CHAT_CHANNEL_GUILD_4, CHAT_CHANNEL_GUILD_5,
}

local VIEWS = {
    { id = "about", label = GetString(SI_FURYSGUILDTOOLSET_ABOUT_US_AND_MOTD), tip = GetString(SI_FURYSGUILDTOOLSET_THE_MESSAGE_OF_THE_DAY_AND) },
    { id = "finder", label = GetString(SI_FURYSGUILDTOOLSET_GUILD_FINDER_LISTING), tip = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_IN_THE_GAME_S_GUILD) },
    { id = "ranks", label = GetString(SI_FURYSGUILDTOOLSET_RANKS_AND_PERMISSIONS), tip = GetString(SI_FURYSGUILDTOOLSET_PICK_A_RANK_THEN_SEE_EVERY) },
}
local VIEW_BY_ID = {}
for _, v in ipairs(VIEWS) do VIEW_BY_ID[v.id] = v end

-- Helpers --------------------------------------------------------------------------------------

local function GuildChannel(guildId)
    for i = 1, GetNumGuilds() do
        if GetGuildId(i) == guildId then return GUILD_CHANNELS[i] end
    end
end

local function Can(guildId, permission)
    return guildId ~= nil and DoesPlayerHaveGuildPermission(guildId, permission)
end

local function PermName(permission)
    return GetString("SI_GUILDPERMISSION", permission)
end

local function Count(text, max)
    local n = ZoUTF8StringLength(text or "")
    if n > max then return string.format("|c" .. GT.Theme.HEX.BAD .. "%d / %d|r", n, max) end
    return string.format("%d / %d", n, max)
end

-- The chat box takes one line: newlines become spaces, and past the chat limit the text is cut.
function GI:PutInChat(guildId, text)
    local channel = GuildChannel(guildId)
    if not channel then return end
    text = zo_strtrim(tostring(text or ""):gsub("[\r\n]+", " "))
    if text == "" then U.Print(GetString(SI_FURYSGUILDTOOLSET_THERE_S_NOTHING_TO_POST)) return end
    if ZoUTF8StringLength(text) > CHAT_MAX then
        text = zo_strtrim(text:sub(1, CHAT_MAX - 3)) .. "..."
        U.Print(GetString(SI_FURYSGUILDTOOLSET_TOO_LONG_FOR_ONE_CHAT_LINE), CHAT_MAX)
    end
    StartChatInput(text, channel)
end

function GI:Guild()
    local ids = U.GetGuildIds()
    for _, id in ipairs(ids) do if id == self.sv.guild then return id end end
    return ids[1]
end

function GI:View()
    return VIEW_BY_ID[self.sv.view] and self.sv.view or "about"
end

-- Game events, registered the first time the tab is shown (nothing runs before that).
function GI:Listen()
    if self.listening then return end
    self.listening = true
    local function Changed(_, guildId)
        if guildId ~= self:Guild() then return end
        self:Reload(false)
        GT.Report:RefreshIfShown()
    end
    for _, event in ipairs({ EVENT_GUILD_MOTD_CHANGED, EVENT_GUILD_DESCRIPTION_CHANGED, EVENT_GUILD_RECRUITMENT_INFO_UPDATED,
        EVENT_GUILD_RANKS_CHANGED, EVENT_GUILD_KEEP_CLAIM_UPDATED }) do
        EVENT_MANAGER:RegisterForEvent(EVENT_NS .. event, event, Changed)
    end
    EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_SAVE_GUILD_RANKS_RESPONSE, function(_, guildId, result)
        if not self.rankSave or self.rankSave.guildId ~= guildId then return end
        local what = self.rankSave.what
        self.rankSave = nil
        if result == SOCIAL_RESULT_NO_ERROR then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_RANKS_SAVED_IN), U.GuildName(guildId), what)
        else
            local why = GetString("SI_SOCIALACTIONRESULT", result)
            U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_RANKS_IN_WEREN_T_SAVED), U.GuildName(guildId), why ~= "" and why or tostring(result))
        end
        GT.Report:RefreshIfShown()
    end)
end

-- Panel building blocks --------------------------------------------------------------------------

local function Label(name, parent, text, font, color)
    local T = GT.Theme
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font or T.FONT_BODY)
    label:SetText(text or "")
    T.Paint(label, color or T.TEXT)
    return label
end

local function EditBox(name, parent, multi, maxChars, tip)
    local T = GT.Theme
    local back = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, multi and "ZO_MultiLineEditBackdrop_Keyboard" or "ZO_SingleLineEditBackdrop_Keyboard")
    local edit = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Box", back, multi and "ZO_DefaultEditMultiLineForBackdrop" or "ZO_DefaultEditForBackdrop")
    edit:SetMaxInputChars(maxChars)
    if multi then
        edit:SetMultiLine(true)
        edit:SetNewLineEnabled(true)
    else
        edit:SetHandler("OnEnter", function(control) control:LoseFocus() end)
    end
    edit:SetHandler("OnEscape", function(control) control:LoseFocus() end)
    T.SkinEdit(back, edit)
    if tip then GT.Report.SetTip(back, tip) end
    return back, edit
end

-- A box that may be read-only: you can still select and copy its text.
local function SetEditable(edit, on)
    edit:SetEditEnabled(on)
    edit:SetAlpha(on and 1 or 0.75)
end

-- Fills a box without counting it as your change.
local function Fill(ui, edit, text)
    ui.filling = true
    if edit:GetText() ~= text then edit:SetText(text) end
    ui.filling = false
end

-- View: About us and MOTD ------------------------------------------------------------------------

function GI:BuildAbout(parent)
    local T = GT.Theme
    local root = WINDOW_MANAGER:CreateControl("FurysGuildToolset_GuildAbout", parent, CT_CONTROL)
    local ui = { root = root }
    self.aboutUI = ui

    -- 2026.12.17.05 fix (Albert's screenshot): every part is placed from the top of the page with
    -- a TOP anchor on both sides. A RIGHT anchor also pins the vertical middle, which put both
    -- boxes in the middle of the page on top of each other.
    local function Box(key, title, maxChars, tip, y, bottom)
        local head = Label("$(parent)" .. key .. "Head", root, title, T.FONT_HEADER, T.BLUE)
        head:SetAnchor(TOPLEFT, root, TOPLEFT, 0, y)
        local count = Label("$(parent)" .. key .. "Count", root, "", T.FONT_SMALL, T.SUB)
        count:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, y + 4)
        local back, edit = EditBox("$(parent)" .. key, root, true, maxChars, tip)
        back:SetAnchor(TOPLEFT, root, TOPLEFT, 0, y + 30)
        if bottom then
            back:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, bottom)
        else
            back:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, y + 30)
            back:SetHeight(150)
        end
        edit:SetHandler("OnTextChanged", function(control)
            count:SetText(Count(control:GetText(), maxChars))
            if not ui.filling then GT.Report:RefreshIfShown() end   -- the Save button lights up
        end)
        return { head = head, count = count, back = back, edit = edit, max = maxChars }
    end
    ui.motd = Box("Motd", GetString(SI_FURYSGUILDTOOLSET_MESSAGE_OF_THE_DAY), MAX_GUILD_MOTD_LENGTH,
        GetString(SI_FURYSGUILDTOOLSET_WHAT_MEMBERS_SEE_AT_THE_TOP), 0)
    ui.about = Box("About", GetString(SI_FURYSGUILDTOOLSET_ABOUT_US), MAX_GUILD_DESCRIPTION_LENGTH,
        GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_ABOUT_US_THE), 198, -66)
    -- The info line and the read-only note sit under the About us box.
    ui.info = Label("$(parent)Info", root, "", T.FONT_BODY, T.SUB)
    ui.info:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 0, -32)
    ui.note = Label("$(parent)Note", root, "", T.FONT_SMALL, T.MUTED)
    ui.note:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 0, -6)
    ui.done = true
    return ui
end

function GI:AboutDirty(which)
    local ui = self.aboutUI
    if not (ui and ui.done) then return false end
    local box = ui[which]
    return box.edit:GetText() ~= (box.loaded or "")
end

-- Reads the game's text into the boxes: always on a guild change or force (Undo), otherwise
-- only into a box you haven't changed (another officer saved while you looked).
function GI:LoadAbout(force)
    local ui = self.aboutUI
    if not (ui and ui.done) then return end
    local guildId = self:Guild()
    local newGuild = ui.guildId ~= guildId
    ui.guildId = guildId
    for which, read in pairs({ motd = GetGuildMotD, about = GetGuildDescription }) do
        local box = ui[which]
        local text = guildId and read(guildId) or ""
        if force or newGuild or box.edit:GetText() == (box.loaded or "") then
            box.loaded = text
            Fill(ui, box.edit, text)
            box.count:SetText(Count(text, box.max))
        else
            box.loaded = text
        end
    end
    SetEditable(ui.motd.edit, Can(guildId, GUILD_PERMISSION_SET_MOTD))
    SetEditable(ui.about.edit, Can(guildId, GUILD_PERMISSION_DESCRIPTION_EDIT))
end

function GI:KeepText(guildId)
    if not DoesGuildHaveClaimedKeep(guildId) then return GetString(SI_FURYSGUILDTOOLSET_NONE_CLAIMED) end
    local keepId, campaignId = GetGuildClaimedKeep(guildId)
    local text = zo_strformat("<<1>>", GetKeepName(keepId))
    if campaignId and campaignId ~= 0 then text = text .. " (" .. zo_strformat("<<1>>", GetCampaignName(campaignId)) .. ")" end
    return text
end

function GI:RefreshAbout()
    local ui = self.aboutUI
    if not (ui and ui.done) then return end
    local guildId = self:Guild()
    if ui.guildId ~= guildId then self:LoadAbout(true) end
    if not guildId then ui.info:SetText(GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD)) return end
    local members, online, _, invitees = GetGuildInfo(guildId)
    local trader = GetGuildOwnedKioskInfo(guildId)
    local parts = {
        string.format(GetString(SI_FURYSGUILDTOOLSET_MEMBERS_ONLINE), members, MAX_GUILD_MEMBERS, online, (invitees or 0) > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_N_INVITED), invitees) or ""),
        GetString(SI_FURYSGUILDTOOLSET_TRADER_2) .. ((trader and trader ~= "") and zo_strformat("<<1>>", trader) or GetString(SI_FURYSGUILDTOOLSET_NONE_THIS_WEEK)),
        GetString(SI_FURYSGUILDTOOLSET_KEEP) .. self:KeepText(guildId),
        GetString(SI_FURYSGUILDTOOLSET_PENDING_APPLICATIONS) .. GetGuildFinderNumGuildApplications(guildId),
    }
    ui.info:SetText(table.concat(parts, "     "))
    local notes = {}
    if not Can(guildId, GUILD_PERMISSION_SET_MOTD) then notes[#notes + 1] = GetString(SI_FURYSGUILDTOOLSET_MESSAGE_OF_THE_DAY_IS_READ) end
    if not Can(guildId, GUILD_PERMISSION_DESCRIPTION_EDIT) then notes[#notes + 1] = GetString(SI_FURYSGUILDTOOLSET_ABOUT_US_IS_READ_ONLY_YOUR) end
    ui.note:SetText(table.concat(notes, " "))
end

function GI:AskSaveText(which)
    local ui = self.aboutUI
    if not (ui and ui.done) then return end
    local guildId = self:Guild()
    local box = ui[which]
    local text = box.edit:GetText()
    local isMotd = which == "motd"
    local permission = isMotd and GUILD_PERMISSION_SET_MOTD or GUILD_PERMISSION_DESCRIPTION_EDIT
    if not Can(guildId, permission) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_CHANGE), U.GuildName(guildId), PermName(permission))
        return
    end
    if not self:AboutDirty(which) then U.Print(GetString(SI_FURYSGUILDTOOLSET_NOTHING_CHANGED)) return end
    local title = isMotd and (GetString(SI_FURYSGUILDTOOLSET_MESSAGE_OF_THE_DAY)) or GetString(SI_FURYSGUILDTOOLSET_ABOUT_US)
    GT.Theme.Confirm(string.format(GetString(SI_FURYSGUILDTOOLSET_SAVE_WHAT), U.Lower(title)), string.format(GetString(SI_FURYSGUILDTOOLSET_FOR_AS_EVERYONE_WILL_SEE_IT), title, U.GuildName(guildId),
        text ~= "" and text or GetString(SI_LIBFURY_W_EMPTY)), GetString(SI_SAVE), function()
        if isMotd then SetGuildMotD(guildId, text) else SetGuildDescription(guildId, text) end
        box.loaded = text
        U.Print(GetString(SI_FURYSGUILDTOOLSET_SAVED_FOR), title, U.GuildName(guildId))
        GT.Report:RefreshIfShown()
    end)
end

function GI:AskReleaseKeep()
    local guildId = self:Guild()
    if not (guildId and DoesGuildHaveClaimedKeep(guildId)) then return end
    local keepId = GetGuildClaimedKeep(guildId)
    -- The game's own dialog, the one its Release Ownership button opens: it asks first.
    ZO_Dialogs_ShowDialog("CONFIRM_RELEASE_KEEP_OWNERSHIP", { release = function() ReleaseKeepForGuild(guildId) end, keepId = keepId })
end

function GI:AboutFooter()
    local guildId = self:Guild()
    local footer = {}
    local dirtyMotd, dirtyAbout = self:AboutDirty("motd"), self:AboutDirty("about")
    -- A to Z (Albert: buttons with no better order go A to Z).
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_POST_MOTD_IN_GUILD_CHAT),
        tip = string.format(GetString(SI_FURYSGUILDTOOLSET_PUTS_THE_MESSAGE_OF_THE_DAY_IN_CHAT), CHAT_MAX),
        fn = function() self:PutInChat(guildId, self.aboutUI and self.aboutUI.motd.edit:GetText() or GetGuildMotD(guildId)) end }
    if guildId and DoesGuildHaveClaimedKeep(guildId) and Can(guildId, GUILD_PERMISSION_RELEASE_AVA_RESOURCE) then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_RELEASE_KEEP_OWNERSHIP), tip = GetString(SI_FURYSGUILDTOOLSET_GIVES_UP_THE_KEEP_YOUR_GUILD),
            fn = function() self:AskReleaseKeep() end }
    end
    if Can(guildId, GUILD_PERMISSION_DESCRIPTION_EDIT) then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SAVE_ABOUT_US), main = dirtyAbout, tip = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SAVES_ABOUT_US),
            fn = function() self:AskSaveText("about") end }
    end
    if Can(guildId, GUILD_PERMISSION_SET_MOTD) then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SAVE_MOTD), main = dirtyMotd, tip = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SAVES_THE_MESSAGE),
            fn = function() self:AskSaveText("motd") end }
    end
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_UNDO_CHANGES), tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_BACK_THE_TEXT_THE_GAME),
        fn = function() self:LoadAbout(true); GT.Report:Refresh() end }
    return footer
end

function GI:AboutExportLines()
    local guildId = self:Guild()
    if not guildId then return {} end
    local lines = { "Message of the day" }
    for line in (GetGuildMotD(guildId) .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "About us"
    for line in (GetGuildDescription(guildId) .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
    return lines
end

-- View: Guild finder listing ---------------------------------------------------------------------

local ROLES = { LFG_ROLE_TANK, LFG_ROLE_HEAL, LFG_ROLE_DPS }

-- The activities the game ticks for a focus (and won't let you untick while it is the focus).
local FOCUS_ACTIVITY = {
    [GUILD_FOCUS_ATTRIBUTE_VALUE_TRADING] = GUILD_ACTIVITY_ATTRIBUTE_VALUE_TRADING,
    [GUILD_FOCUS_ATTRIBUTE_VALUE_ROLEPLAYING] = GUILD_ACTIVITY_ATTRIBUTE_VALUE_ROLEPLAYING,
    [GUILD_FOCUS_ATTRIBUTE_VALUE_PVP] = GUILD_ACTIVITY_ATTRIBUTE_VALUE_PVP,
    [GUILD_FOCUS_ATTRIBUTE_VALUE_QUESTING] = GUILD_ACTIVITY_ATTRIBUTE_VALUE_QUESTING,
    [GUILD_FOCUS_ATTRIBUTE_VALUE_CRAFTING] = GUILD_ACTIVITY_ATTRIBUTE_VALUE_CRAFTING,
}

local function Choices(first, last, prefix, extra, skip)
    local list = {}
    for v = first, last do
        if v ~= skip then list[#list + 1] = { id = v, label = GetString(prefix, v) } end
    end
    for _, v in ipairs(extra or {}) do list[#list + 1] = { id = v, label = GetString(prefix, v) } end
    return list
end

local function HourChoices()
    local list = {}
    for h = 0, 23 do
        local h12 = h % 12
        if h12 == 0 then h12 = 12 end
        list[#list + 1] = { id = h, label = string.format("%d %s", h12, h < 12 and "AM" or "PM") }
    end
    return list
end

-- The listing as the game has it now.
function GI:ReadListing(guildId)
    local message, headline, status, primary, secondary, personality, language, minCP = GetGuildRecruitmentInfo(guildId)
    local d = { message = message or "", headline = headline or "", status = status, primary = primary, secondary = secondary,
        personality = personality, language = language, minCP = minCP or 0,
        startH = GetGuildRecruitmentStartTime(guildId), endH = GetGuildRecruitmentEndTime(guildId), activities = {}, roles = {} }
    for a = GUILD_ACTIVITY_ATTRIBUTE_VALUE_ITERATION_BEGIN, GUILD_ACTIVITY_ATTRIBUTE_VALUE_ITERATION_END do
        if GetGuildRecruitmentActivityValue(guildId, a) then d.activities[a] = true end
    end
    for _, role in ipairs(ROLES) do
        if GetGuildRecruitmentRoleValue(guildId, role) then d.roles[role] = true end
    end
    return d
end

local function SameListing(a, b)
    for _, key in ipairs({ "message", "headline", "status", "primary", "secondary", "personality", "language", "minCP", "startH", "endH" }) do
        if a[key] ~= b[key] then return false end
    end
    for _, key in ipairs({ "activities", "roles" }) do
        for k in pairs(a[key]) do if not b[key][k] then return false end end
        for k in pairs(b[key]) do if not a[key][k] then return false end end
    end
    return true
end

function GI:LoadListing(force)
    local guildId = self:Guild()
    if not guildId then self.draft = nil return end
    local game = self:ReadListing(guildId)
    if force or not self.draft or self.draftGuild ~= guildId or SameListing(self.draft, self.draftBase or game) then
        self.draft = self:ReadListing(guildId)
    end
    self.draftGuild, self.draftBase = guildId, game
    self:FillListing()
end

function GI:ListingDirty()
    return self.draft ~= nil and self.draftBase ~= nil and not SameListing(self.draft, self.draftBase)
end

function GI:BuildFinder(parent)
    local T = GT.Theme
    local root = WINDOW_MANAGER:CreateControl("FurysGuildToolset_GuildFinder", parent, CT_CONTROL)
    local ui = { root = root }
    self.finderUI = ui
    local LEFT_W = 440

    ui.leftHead = Label("$(parent)LeftHead", root, GetString(SI_FURYSGUILDTOOLSET_LISTING), T.FONT_HEADER, T.BLUE)
    ui.leftHead:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    local previous = ui.leftHead
    local function Drop(key)
        local drop = T.DropDown("$(parent)" .. key, root)
        drop:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, previous == ui.leftHead and 8 or 6)
        previous = drop
        ui[key] = drop
        return drop
    end
    Drop("status")
    Drop("primary")
    Drop("secondary")
    Drop("activities")
    Drop("roles")
    Drop("personality")
    Drop("language")
    Drop("startH")
    ui.endH = T.DropDown("$(parent)EndH", root)
    ui.endH:SetAnchor(LEFT, ui.startH, RIGHT, 8, 0)
    ui.cpLabel = Label("$(parent)CpLabel", root, GetString(SI_FURYSGUILDTOOLSET_MINIMUM_CP), T.FONT_BODY, T.SUB)
    ui.cpLabel:SetAnchor(TOPLEFT, ui.startH, BOTTOMLEFT, 0, 12)
    ui.cpBack, ui.cp = EditBox("$(parent)Cp", root, false, 5, GetString(SI_FURYSGUILDTOOLSET_THE_LOWEST_CHAMPION_POINTS_AN_APPLICANT))
    ui.cp:SetTextType(TEXT_TYPE_NUMERIC_UNSIGNED_INT)
    ui.cpBack:SetDimensions(90, 30)
    ui.cpBack:SetAnchor(LEFT, ui.cpLabel, RIGHT, 12, 0)
    ui.cp:SetHandler("OnTextChanged", function(control)
        if ui.filling or not self.draft then return end
        self.draft.minCP = math.min(tonumber(control:GetText()) or 0, ZO_GuildFinder_Manager.GetMaxCPAllowedForInput())
        GT.Report:RefreshIfShown()
    end)
    ui.note = Label("$(parent)Note", root, "", T.FONT_SMALL, T.MUTED)
    ui.note:SetAnchor(TOPLEFT, ui.cpLabel, BOTTOMLEFT, 0, 18)
    ui.note:SetWidth(LEFT_W)

    ui.headHead = Label("$(parent)HeadHead", root, GetString(SI_FURYSGUILDTOOLSET_HEADLINE), T.FONT_HEADER, T.BLUE)
    ui.headHead:SetAnchor(TOPLEFT, root, TOPLEFT, LEFT_W + 24, 0)
    ui.headCount = Label("$(parent)HeadCount", root, "", T.FONT_SMALL, T.SUB)
    ui.headCount:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 4)
    ui.headBack, ui.headline = EditBox("$(parent)Headline", root, true, MAX_GUILD_HEADER_MESSAGE_LENGTH,
        GetString(SI_FURYSGUILDTOOLSET_THE_SHORT_LINE_UNDER_THE_GUILD))
    ui.headBack:SetAnchor(TOPLEFT, root, TOPLEFT, LEFT_W + 24, 30)
    ui.headBack:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 30)
    ui.headBack:SetHeight(70)
    ui.headline:SetHandler("OnTextChanged", function(control)
        ui.headCount:SetText(Count(control:GetText(), MAX_GUILD_HEADER_MESSAGE_LENGTH))
        if ui.filling or not self.draft then return end
        self.draft.headline = control:GetText()
        GT.Report:RefreshIfShown()
    end)
    ui.msgHead = Label("$(parent)MsgHead", root, GetString(SI_FURYSGUILDTOOLSET_RECRUITMENT_MESSAGE), T.FONT_HEADER, T.BLUE)
    ui.msgHead:SetAnchor(TOPLEFT, root, TOPLEFT, LEFT_W + 24, 118)
    ui.msgCount = Label("$(parent)MsgCount", root, "", T.FONT_SMALL, T.SUB)
    ui.msgCount:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 122)
    ui.msgBack, ui.message = EditBox("$(parent)Message", root, true, MAX_GUILD_RECRUITMENT_MESSAGE_LENGTH,
        GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_DESCRIPTION_IN_THE))
    ui.msgBack:SetAnchor(TOPLEFT, root, TOPLEFT, LEFT_W + 24, 148)
    ui.msgBack:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, -6)
    ui.message:SetHandler("OnTextChanged", function(control)
        ui.msgCount:SetText(Count(control:GetText(), MAX_GUILD_RECRUITMENT_MESSAGE_LENGTH))
        if ui.filling or not self.draft then return end
        self.draft.message = control:GetText()
        GT.Report:RefreshIfShown()
    end)
    ui.done = true
    return ui
end

-- A set { [id] = true } as a multi pick for T.SetDrop ("none" when empty), and back.
local function AsPick(set)
    if next(set) == nil then return "none" end
    local copy = {}
    for k in pairs(set) do copy[k] = true end
    return copy
end
local function FromPick(value)
    local set = {}
    if type(value) == "table" then for k in pairs(value) do set[k] = true end end
    return set
end

function GI:FillListing()
    local ui = self.finderUI
    if not (ui and ui.done) then return end
    local T = GT.Theme
    local d = self.draft
    local guildId = self:Guild()
    local editable = Can(guildId, GUILD_PERMISSION_RECRUITMENT_EDIT)
    for _, key in ipairs({ "status", "primary", "secondary", "activities", "roles", "personality", "language", "startH", "endH" }) do
        ui[key]:SetHidden(d == nil)
        ui[key]:SetEnabled(editable)
    end
    ui.cpBack:SetHidden(d == nil)
    if not d then return end
    local function Set(key, value)
        d[key] = value
        GT.Report:Refresh()
    end
    T.SetDrop(ui.status, { prefix = GetString(SI_FURYSGUILDTOOLSET_LISTED), value = d.status, allId = false, min = 300,
        choices = Choices(GUILD_RECRUITMENT_STATUS_ATTRIBUTE_VALUE_ITERATION_BEGIN, GUILD_RECRUITMENT_STATUS_ATTRIBUTE_VALUE_ITERATION_END, "SI_GUILDRECRUITMENTSTATUSATTRIBUTEVALUE"),
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_GAME_S_RECRUITMENT_STATUS_LISTED),
        onPick = function(id) Set("status", id) end })
    T.SetDrop(ui.primary, { prefix = GetString(SI_FURYSGUILDTOOLSET_MAIN_FOCUS), value = d.primary, allId = false, min = 300,
        choices = Choices(GUILD_FOCUS_ATTRIBUTE_VALUE_TRADING, GUILD_FOCUS_ATTRIBUTE_VALUE_ITERATION_END, "SI_GUILDFOCUSATTRIBUTEVALUE", nil, d.secondary),
        tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_THE_GUILD_IS_MAINLY_ABOUT),
        onPick = function(id) Set("primary", id) end })
    T.SetDrop(ui.secondary, { prefix = GetString(SI_FURYSGUILDTOOLSET_SECOND_FOCUS), value = d.secondary, allId = false, min = 300,
        choices = Choices(GUILD_FOCUS_ATTRIBUTE_VALUE_ITERATION_BEGIN, GUILD_FOCUS_ATTRIBUTE_VALUE_ITERATION_END, "SI_GUILDFOCUSATTRIBUTEVALUE", nil, d.primary),
        tip = GetString(SI_FURYSGUILDTOOLSET_A_SECOND_FOCUS_OR_NONE),
        onPick = function(id) Set("secondary", id) end })
    local activities = Choices(GUILD_ACTIVITY_ATTRIBUTE_VALUE_ITERATION_BEGIN, GUILD_ACTIVITY_ATTRIBUTE_VALUE_ITERATION_END, "SI_GUILDACTIVITYATTRIBUTEVALUE")
    T.SortChoices(activities)
    table.insert(activities, 1, { id = "none", label = GetString(SI_FURYSGUILDTOOLSET_NONE_2) })
    T.SetDrop(ui.activities, { prefix = GetString(SI_FURYSGUILDTOOLSET_ACTIVITIES), value = AsPick(d.activities), multi = true, allId = "none", min = 300, choices = activities,
        tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_THE_GUILD_DOES_THE_ACTIVITY),
        onPick = function(value) d.activities = FromPick(value); GT.Report:RefreshIfShown() end })
    local roles = { { id = "none", label = GetString(SI_FURYSGUILDTOOLSET_NONE_2) } }
    for _, role in ipairs(ROLES) do roles[#roles + 1] = { id = role, label = GetString("SI_LFGROLE", role) } end
    T.SetDrop(ui.roles, { prefix = GetString(SI_FURYSGUILDTOOLSET_ROLES_WANTED), value = AsPick(d.roles), multi = true, allId = "none", min = 300, choices = roles,
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_ROLES_THE_GUILD_IS_LOOKING),
        onPick = function(value) d.roles = FromPick(value); GT.Report:RefreshIfShown() end })
    T.SetDrop(ui.personality, { prefix = GetString(SI_FURYSGUILDTOOLSET_PERSONALITY), value = d.personality, allId = false, min = 300,
        choices = Choices(GUILD_PERSONALITY_ATTRIBUTE_VALUE_ITERATION_BEGIN, GUILD_PERSONALITY_ATTRIBUTE_VALUE_ITERATION_END, "SI_GUILDPERSONALITYATTRIBUTEVALUE"),
        tip = GetString(SI_FURYSGUILDTOOLSET_HOW_THE_GUILD_PLAYS), onPick = function(id) Set("personality", id) end })
    T.SetDrop(ui.language, { prefix = GetString(SI_FURYSGUILDTOOLSET_LANGUAGE), value = d.language, allId = false, min = 300,
        choices = Choices(GUILD_LANGUAGE_ATTRIBUTE_VALUE_ITERATION_BEGIN, GUILD_LANGUAGE_ATTRIBUTE_VALUE_ITERATION_END, "SI_GUILDLANGUAGEATTRIBUTEVALUE", { GUILD_LANGUAGE_ATTRIBUTE_VALUE_OTHER }),
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_LANGUAGE), onPick = function(id) Set("language", id) end })
    T.SetDrop(ui.startH, { prefix = GetString(SI_FURYSGUILDTOOLSET_PLAY_HOURS_FROM), value = d.startH, allId = false, min = 216, choices = HourChoices(),
        tip = GetString(SI_FURYSGUILDTOOLSET_WHEN_THE_GUILD_MOSTLY_PLAYS_ON), onPick = function(id) Set("startH", id) end })
    T.SetDrop(ui.endH, { prefix = GetString(SI_FURYSGUILDTOOLSET_TO_4), value = d.endH, allId = false, min = 120, choices = HourChoices(),
        tip = GetString(SI_FURYSGUILDTOOLSET_WHEN_THE_GUILD_S_PLAY_HOURS), onPick = function(id) Set("endH", id) end })
    Fill(ui, ui.cp, tostring(d.minCP or 0))
    Fill(ui, ui.headline, d.headline or "")
    Fill(ui, ui.message, d.message or "")
    ui.headCount:SetText(Count(d.headline, MAX_GUILD_HEADER_MESSAGE_LENGTH))
    ui.msgCount:SetText(Count(d.message, MAX_GUILD_RECRUITMENT_MESSAGE_LENGTH))
    SetEditable(ui.cp, editable)
    SetEditable(ui.headline, editable)
    SetEditable(ui.message, editable)
    local notes = {}
    if not editable then notes[#notes + 1] = WARN .. string.format(GetString(SI_FURYSGUILDTOOLSET_READ_ONLY_YOUR_RANK_NEEDS_EDIT_RECRUITMENT), U.GuildName(guildId)) end
    if self:ListingDirty() then notes[#notes + 1] = GetString(SI_FURYSGUILDTOOLSET_YOU_HAVE_CHANGES_THAT_AREN_T) end
    ui.note:SetText(table.concat(notes, "\n"))
end

function GI:AskSaveListing()
    local guildId = self:Guild()
    local d = self.draft
    if not (guildId and d) then return end
    if not Can(guildId, GUILD_PERMISSION_RECRUITMENT_EDIT) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_CHANGE_2), U.GuildName(guildId))
        return
    end
    if not self:ListingDirty() then U.Print(GetString(SI_FURYSGUILDTOOLSET_NOTHING_CHANGED)) return end
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_SAVE_GUILD_FINDER_LISTING), string.format(GetString(SI_FURYSGUILDTOOLSET_SAVE_THE_GUILD_FINDER_LISTING_OF),
        U.GuildName(guildId), GetString("SI_GUILDRECRUITMENTSTATUSATTRIBUTEVALUE", d.status), d.headline ~= "" and d.headline or GetString(SI_LIBFURY_W_EMPTY)), GetString(SI_SAVE), function()
        self:SaveListing(guildId, d)
    end)
end

function GI:SaveListing(guildId, d)
    for focus, activity in pairs(FOCUS_ACTIVITY) do
        if d.primary == focus or d.secondary == focus then d.activities[activity] = true end
    end
    SetGuildRecruitmentPrimaryFocus(guildId, d.primary)
    SetGuildRecruitmentSecondaryFocus(guildId, d.secondary)
    SetGuildRecruitmentPersonality(guildId, d.personality)
    SetGuildRecruitmentLanguage(guildId, d.language)
    SetGuildRecruitmentMinimumCP(guildId, d.minCP or 0)
    SetGuildRecruitmentStartTime(guildId, d.startH)
    SetGuildRecruitmentEndTime(guildId, d.endH)
    for a = GUILD_ACTIVITY_ATTRIBUTE_VALUE_ITERATION_BEGIN, GUILD_ACTIVITY_ATTRIBUTE_VALUE_ITERATION_END do
        SetGuildRecruitmentActivityValue(guildId, a, d.activities[a] == true)
    end
    for _, role in ipairs(ROLES) do SetGuildRecruitmentRoleValue(guildId, role, d.roles[role] == true) end
    local problems = {}
    if SetGuildRecruitmentHeaderMessage(guildId, d.headline or "") == UPDATE_GUILD_META_DATA_TEXT_TOO_LONG then problems[#problems + 1] = GetString(SI_FURYSGUILDTOOLSET_THE_HEADLINE_IS_TOO_LONG) end
    if SetGuildRecruitmentRecruitmentMessage(guildId, d.message or "") == UPDATE_GUILD_META_DATA_TEXT_TOO_LONG then problems[#problems + 1] = GetString(SI_FURYSGUILDTOOLSET_THE_MESSAGE_IS_TOO_LONG) end
    SetGuildRecruitmentRecruitmentStatus(guildId, d.status)
    local missing = { SaveGuildRecruitmentPendingChanges(guildId) }
    if #problems > 0 then U.Print(GetString(SI_FURYSGUILDTOOLSET_GUILD_FINDER_LISTING_OF), U.GuildName(guildId), table.concat(problems, ", ")) end
    if d.status == GUILD_RECRUITMENT_STATUS_ATTRIBUTE_VALUE_LISTED and #missing > 0 then
        local names = {}
        for _, attribute in ipairs(missing) do names[#names + 1] = GetString("SI_GUILDMETADATAATTRIBUTE", attribute) end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_SAVED_BUT_CAN_T_BE_LISTED), U.GuildName(guildId), table.concat(names, ", "))
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_GUILD_FINDER_LISTING_SAVED_FOR), U.GuildName(guildId))
    end
    self.draft = nil
    self:LoadListing(true)
    GT.Report:RefreshIfShown()
end

function GI:CopyListingFrom(fromId)
    local guildId = self:Guild()
    if not self.draft then return end
    local from = self:ReadListing(fromId)
    from.status = self.draft.status   -- listed or not stays as it is
    self.draft = from
    if self.draft.primary == self.draft.secondary then self.draft.secondary = GUILD_FOCUS_ATTRIBUTE_VALUE_NONE end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_LISTING_OF_IS_COPIED_INTO), U.GuildName(fromId), U.GuildName(guildId))
    self:FillListing()
    GT.Report:Refresh()
end

function GI:FinderFooter()
    local guildId = self:Guild()
    local footer = {}
    local others = {}
    for _, id in ipairs(U.GetGuildIds()) do
        if id ~= guildId then others[#others + 1] = id end
    end
    if #others > 0 and Can(guildId, GUILD_PERMISSION_RECRUITMENT_EDIT) then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_COPY_LISTING_FROM), menu = true,
            tip = GetString(SI_FURYSGUILDTOOLSET_FILLS_THE_FORM_FROM_ANOTHER_OF),
            fn = function(button)
                ClearMenu()
                for _, id in ipairs(others) do AddCustomMenuItem(U.GuildName(id), function() self:CopyListingFrom(id) end) end
                ShowMenu(button)
            end }
    end
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_PUT_GUILD_LINK_IN_CHAT),
        tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_THE_GAME_S_CLICKABLE_GUILD),
        fn = function()
            if GetGuildRecruitmentStatus(guildId) ~= GUILD_RECRUITMENT_STATUS_ATTRIBUTE_VALUE_LISTED then
                U.Print(GetString(SI_FURYSGUILDTOOLSET_ISN_T_LISTED_IN_THE_GUILD), U.GuildName(guildId))
                return
            end
            local members, _, _, invitees = GetGuildInfo(guildId)
            if members + (invitees or 0) >= MAX_GUILD_MEMBERS then
                U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_FULL_SO_THE_GAME_MAKES), U.GuildName(guildId))
                return
            end
            ZO_LinkHandler_InsertLink(GetGuildRecruitmentLink(guildId, LINK_STYLE_BRACKETS))
        end }
    if Can(guildId, GUILD_PERMISSION_RECRUITMENT_EDIT) then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SAVE_LISTING), main = self:ListingDirty(), tip = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SAVES_EVERY_FIELD),
            fn = function() self:AskSaveListing() end }
    end
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_UNDO_CHANGES), tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_BACK_THE_LISTING_THE_GAME),
        fn = function() self:LoadListing(true); GT.Report:Refresh() end }
    return footer
end

function GI:FinderExportLines()
    local guildId = self:Guild()
    if not guildId then return {} end
    local d = self:ReadListing(guildId)
    local function Names(set, prefix)
        local list = {}
        for k in pairs(set) do list[#list + 1] = GetString(prefix, k) end
        table.sort(list)
        return table.concat(list, ", ")
    end
    return {
        "Field\tValue",
        "Listed\t" .. GetString("SI_GUILDRECRUITMENTSTATUSATTRIBUTEVALUE", d.status),
        "Main focus\t" .. GetString("SI_GUILDFOCUSATTRIBUTEVALUE", d.primary),
        "Second focus\t" .. GetString("SI_GUILDFOCUSATTRIBUTEVALUE", d.secondary),
        "Activities\t" .. Names(d.activities, "SI_GUILDACTIVITYATTRIBUTEVALUE"),
        "Roles wanted\t" .. Names(d.roles, "SI_LFGROLE"),
        "Personality\t" .. GetString("SI_GUILDPERSONALITYATTRIBUTEVALUE", d.personality),
        "Language\t" .. GetString("SI_GUILDLANGUAGEATTRIBUTEVALUE", d.language),
        "Minimum CP\t" .. tostring(d.minCP),
        "Play hours\t" .. d.startH .. ":00 - " .. d.endH .. ":00",
        "Headline\t" .. d.headline:gsub("[\r\n]+", " "),
        "Recruitment message\t" .. d.message:gsub("[\r\n]+", " "),
    }
end

-- View: Ranks and permissions --------------------------------------------------------------------

-- The ranks as the game has them, in order (1 = guild master).
function GI:ReadRanks(guildId)
    local ranks = {}
    for i = 1, GetNumGuildRanks(guildId) do
        local r = { id = GetGuildRankId(guildId, i), index = i, custom = GetGuildRankCustomName(guildId, i),
            name = GetFinalGuildRankName(guildId, i), icon = GetGuildRankIconIndex(guildId, i), perms = {}, members = 0 }
        for p = GUILD_PERMISSION_ITERATION_BEGIN, GUILD_PERMISSION_ITERATION_END do
            r.perms[p] = DoesGuildRankHavePermission(guildId, i, p)
        end
        ranks[i] = r
    end
    for m = 1, GetNumGuildMembers(guildId) do
        local _, _, rankIndex = GetGuildMemberInfo(guildId, m)
        if ranks[rankIndex] then ranks[rankIndex].members = ranks[rankIndex].members + 1 end
    end
    return ranks
end

-- Turning a permission on also turns on what it needs, and View Gold goes with the bank history
-- permissions, as in the game (ZO_GuildRank_Shared:SetPermission).
local function SetPermission(r, permission, on, added)
    if on and not r.perms[permission] and added then added[#added + 1] = permission end
    r.perms[permission] = on
    if on then
        for i = 1, GetNumGuildPermissionDependencies(permission) do
            local need = GetGuildPermissionDependency(permission, i)
            if need >= GUILD_PERMISSION_ITERATION_BEGIN and need <= GUILD_PERMISSION_ITERATION_END then SetPermission(r, need, true, added) end
        end
    end
    if permission == GUILD_PERMISSION_BANK_VIEW_GOLD then
        r.perms[GUILD_PERMISSION_BANK_VIEW_WITHDRAW_HISTORY] = on
        r.perms[GUILD_PERMISSION_BANK_VIEW_DEPOSIT_HISTORY] = on
    end
end

-- A permission that something else this rank has needs (so it can't be turned off first).
local function NeededBy(r, permission)
    for i = 1, GetNumGuildPermissionRequisites(permission) do
        local other = GetGuildPermissionRequisite(permission, i)
        if r.perms[other] then return other end
    end
    return nil
end

local function PermissionBits(r)
    local bits = 0
    for p = GUILD_PERMISSION_ITERATION_BEGIN, GUILD_PERMISSION_ITERATION_END do
        bits = ComposeGuildRankPermissions(bits, p, r.perms[p] == true)
    end
    return bits
end

-- Saves every rank at once, in order (the game's ranks screen does the same).
function GI:SaveRanks(guildId, ranks, what)
    if not Can(guildId, GUILD_PERMISSION_PERMISSION_EDIT) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_EDIT), U.GuildName(guildId))
        return
    end
    if self.rankSave then U.Print(GetString(SI_FURYSGUILDTOOLSET_STILL_WAITING_FOR_THE_GAME_S_2)) return end
    self:Listen()
    InitializePendingGuildRanks(guildId)
    for _, r in ipairs(ranks) do AddPendingGuildRank(r.id, r.custom or "", PermissionBits(r), r.icon) end
    if SavePendingGuildRanks() then
        local job = { guildId = guildId, what = what }
        self.rankSave = job
        zo_callLater(function()
            if self.rankSave == job then   -- this save, not a newer one for the same guild
                self.rankSave = nil
                U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_ANSWER_FROM_THE_GAME_ABOUT_2), U.GuildName(guildId))
                GT.Report:RefreshIfShown()
            end
        end, 15000)
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_DIDN_T_TAKE_THE_2), U.GuildName(guildId))
    end
end

function GI:AskToggle(guildId, rankId, permission, on)
    local ranks = self:ReadRanks(guildId)
    local target
    for _, r in ipairs(ranks) do if r.id == rankId then target = r end end
    if not target then U.Print(GetString(SI_FURYSGUILDTOOLSET_THAT_RANK_IS_GONE)) return end
    local added = {}
    SetPermission(target, permission, on, added)
    local text = string.format(GetString(SI_FURYSGUILDTOOLSET_FOR_IN), on and (GetString(SI_LIBFURY_TURN_ON)) or GetString(SI_LIBFURY_TURN_OFF), PermName(permission), target.name, U.GuildName(guildId))
    if #added > 1 then
        local names = {}
        for i = 2, #added do names[#names + 1] = PermName(added[i]) end
        text = text .. string.format(GetString(SI_FURYSGUILDTOOLSET_IT_NEEDS_THESE_SO_THEY_ARE_TURNED_ON), table.concat(names, ", "))
    end
    if permission == GUILD_PERMISSION_BANK_VIEW_GOLD then text = text .. GetString(SI_FURYSGUILDTOOLSET_THE_BANK_HISTORY_PERMISSIONS_GO_WITH) end
    text = text .. GetString(SI_FURYSGUILDTOOLSET_EVERYONE_AT_THIS_RANK_GETS_THE)
    GT.Theme.Confirm(on and (GetString(SI_FURYSGUILDTOOLSET_TURN_PERMISSION_ON)) or GetString(SI_FURYSGUILDTOOLSET_TURN_PERMISSION_OFF), text, on and (GetString(SI_LIBFURY_TURN_ON)) or GetString(SI_LIBFURY_TURN_OFF), function()
        self:SaveRanks(guildId, ranks, string.format(GetString(on and SI_FURYSGUILDTOOLSET_PERMISSION_ON_FOR_RANK or SI_FURYSGUILDTOOLSET_PERMISSION_OFF_FOR_RANK), PermName(permission), target.name))
    end)
end

-- A text box pop-up for a rank name (the game's own dialog parts).
function GI:AskRankName(title, body, initial, onName)
    if not self.rankDialog then
        self.rankDialog = true
        ZO_Dialogs_RegisterCustomDialog(RANK_DIALOG, {
            title = { text = "<<1>>" },
            mainText = { text = "<<1>>" },
            editBox = { defaultText = GetString(SI_FURYSGUILDTOOLSET_RANK_NAME), maxInputCharacters = MAX_GUILD_RANK_NAME_LENGTH },
            buttons = {
                { text = SI_DIALOG_CONFIRM, requiresTextInput = true, callback = function(dialog)
                    local name = zo_strtrim(ZO_Dialogs_GetEditBoxText(dialog) or "")
                    if name ~= "" then dialog.data.onName(name) end
                end },
                { text = SI_DIALOG_CANCEL },
            },
        })
    end
    ZO_Dialogs_ShowDialog(RANK_DIALOG, { onName = onName }, { titleParams = { title }, mainTextParams = { body }, initialEditText = initial or "" })
end

local function FindRank(ranks, rankId)
    for i, r in ipairs(ranks) do if r.id == rankId then return r, i end end
    return nil
end

function GI:RankEditEntries(guildId, rankId)
    local entries = {}
    local ranks = self:ReadRanks(guildId)
    local r, i = FindRank(ranks, rankId)
    if not r then return entries end
    local isGM = IsGuildRankGuildMaster(guildId, i)
    entries[#entries + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_RENAME), callback = function()
        self:AskRankName(GetString(SI_FURYSGUILDTOOLSET_RENAME_RANK), string.format(GetString(SI_FURYSGUILDTOOLSET_A_NEW_NAME_FOR_RANK_IN), r.name, U.GuildName(guildId)), r.name, function(name)
            local fresh = self:ReadRanks(guildId)
            local rank = FindRank(fresh, rankId)
            if not rank then return end
            local old = rank.name
            rank.custom = (name == GetDefaultGuildRankName(guildId, rank.index)) and "" or name
            GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_RENAME_RANK_2), string.format(GetString(SI_FURYSGUILDTOOLSET_RENAME_TO_IN), old, name, U.GuildName(guildId)), GetString(SI_FURYSGUILDTOOLSET_RENAME_2), function()
                self:SaveRanks(guildId, fresh, string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_IS_NOW_NAME), old, name))
            end)
        end)
    end }
    -- 2026.12.17.09 (Albert: "change icon does nothing"): a second menu opened from a menu item's
    -- click closed again at once. The icons are a submenu now.
    entries[#entries + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CHANGE_ICON), entries = self:IconEntries(guildId, rankId) }
    if not isGM and i > 2 then
        entries[#entries + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MOVE_UP_ASKS_FIRST), callback = function() self:AskMove(guildId, rankId, -1) end }
    end
    if not isGM and i < #ranks then
        entries[#entries + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MOVE_DOWN_ASKS_FIRST), callback = function() self:AskMove(guildId, rankId, 1) end }
    end
    if #ranks < MAX_GUILD_RANKS then
        entries[#entries + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ADD_A_RANK_BELOW), callback = function() self:AskAddRank(guildId, rankId) end }
    end
    if not isGM then
        entries[#entries + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_DELETE_RANK_ASKS_FIRST), callback = function() self:AskDelete(guildId, rankId) end }
    end
    return entries
end

function GI:IconEntries(guildId, rankId)
    local entries = {}
    local ranks = self:ReadRanks(guildId)
    local r = FindRank(ranks, rankId)
    if not r then return entries end
    for icon = 1, GetNumGuildRankIcons() do
        local used
        for _, other in ipairs(ranks) do if other.icon == icon and other.id ~= rankId then used = other.name end end
        local label = string.format("|t28:28:%s|t  %s%s", GetGuildRankLargeIcon(icon), icon == r.icon and (GetString(SI_FURYSGUILDTOOLSET_THIS_RANK_S_ICON)) or string.format(GetString(SI_FURYSGUILDTOOLSET_ICON_N), icon),
            used and (" " .. DIM .. "(" .. used .. ")|r") or "")
        entries[#entries + 1] = { label = label, callback = function()
            if icon == r.icon then return end
            GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_CHANGE_RANK_ICON), string.format(GetString(SI_FURYSGUILDTOOLSET_GIVE_IN_THIS_ICON), r.name, U.GuildName(guildId), GetGuildRankLargeIcon(icon)), GetString(SI_FURYSGUILDTOOLSET_CHANGE), function()
                local fresh = self:ReadRanks(guildId)
                local rank = FindRank(fresh, rankId)
                if not rank then return end
                rank.icon = icon
                self:SaveRanks(guildId, fresh, string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_HAS_A_NEW_ICON), r.name))
            end)
        end }
    end
    return entries
end

-- Ranks without a name of their own are named by their place, so a move keeps the names you see.
local function KeepNames(ranks)
    for _, r in ipairs(ranks) do
        if r.custom == "" then r.custom = r.name end
    end
end

function GI:AskMove(guildId, rankId, step)
    local ranks = self:ReadRanks(guildId)
    local r, i = FindRank(ranks, rankId)
    local j = i and i + step
    if not r or j < 2 or j > #ranks then return end
    local other = ranks[j]
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_MOVE_RANK), string.format(GetString(SI_FURYSGUILDTOOLSET_MOVE_IN_MEMBERS_KEEP_THEIR_RANK),
        r.name, step < 0 and (GetString(SI_FURYSGUILDTOOLSET_ABOVE)) or GetString(SI_FURYSGUILDTOOLSET_BELOW), other.name, U.GuildName(guildId)), GetString(SI_FURYSGUILDTOOLSET_MOVE), function()
        local fresh = self:ReadRanks(guildId)
        local a, ai = FindRank(fresh, rankId)
        if not a or not fresh[ai + step] or ai + step < 2 then return end
        KeepNames(fresh)
        fresh[ai], fresh[ai + step] = fresh[ai + step], fresh[ai]
        self:SaveRanks(guildId, fresh, string.format(GetString(SI_FURYSGUILDTOOLSET_MOVED), a.name, step < 0 and (GetString(SI_FURYSGUILDTOOLSET_UP)) or GetString(SI_FURYSGUILDTOOLSET_DOWN)))
    end)
end

function GI:AskAddRank(guildId, belowId)
    local ranks = self:ReadRanks(guildId)
    local below = FindRank(ranks, belowId)
    if not below then return end
    self:AskRankName(GetString(SI_FURYSGUILDTOOLSET_ADD_RANK), string.format(GetString(SI_FURYSGUILDTOOLSET_THE_NEW_RANK_GOES_BELOW_IN), below.name, U.GuildName(guildId)), "", function(name)
        local fresh = self:ReadRanks(guildId)
        local b, bi = FindRank(fresh, belowId)
        if not b or #fresh >= MAX_GUILD_RANKS then return end
        local usedIds, usedIcons = {}, {}
        for _, r in ipairs(fresh) do usedIds[r.id], usedIcons[r.icon] = true, true end
        local id, icon = 1, 1
        while usedIds[id] and id < 255 do id = id + 1 end
        while usedIcons[icon] and icon < GetNumGuildRankIcons() do icon = icon + 1 end
        local perms = {}
        for p, on in pairs(b.perms) do perms[p] = on end
        if IsGuildRankGuildMaster(guildId, bi) then
            perms = {}   -- never copy the guild master's rights
        end
        KeepNames(fresh)
        table.insert(fresh, bi + 1, { id = id, custom = name, name = name, icon = icon, perms = perms })
        GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_ADD_RANK_2), string.format(GetString(SI_FURYSGUILDTOOLSET_ADD_THE_RANK_BELOW_IN), name, b.name, U.GuildName(guildId),
            IsGuildRankGuildMaster(guildId, bi) and (GetString(SI_FURYSGUILDTOOLSET_IT_STARTS_WITH_NO_PERMISSIONS)) or string.format(GetString(SI_FURYSGUILDTOOLSET_IT_STARTS_WITH_THE_PERMISSIONS_OF_RANK), b.name)), GetString(SI_FURYSGUILDTOOLSET_ADD), function()
            self:SaveRanks(guildId, fresh, string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_ADDED), name))
        end)
    end)
end

function GI:AskDelete(guildId, rankId)
    local ranks = self:ReadRanks(guildId)
    local r, i = FindRank(ranks, rankId)
    if not r or IsGuildRankGuildMaster(guildId, i) then return end
    if r.members > 0 then
        U.Print(GetString(r.members == 1 and SI_FURYSGUILDTOOLSET_STILL_HAS_PROMOTE_OR_DEMOTE_1_MEMBER or SI_FURYSGUILDTOOLSET_STILL_HAS_PROMOTE_OR_DEMOTE_N_MEMBERS),
            r.name, r.members)
        return
    end
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_DELETE_RANK), string.format(GetString(SI_FURYSGUILDTOOLSET_DELETE_THE_RANK_IN_NOBODY_HOLDS), r.name, U.GuildName(guildId)), GetString(SI_LIBFURY_W_DELETE), function()
        local fresh = self:ReadRanks(guildId)
        local _, fi = FindRank(fresh, rankId)
        if not fi or fresh[fi].members > 0 then return end
        KeepNames(fresh)
        table.remove(fresh, fi)
        self:SaveRanks(guildId, fresh, string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_DELETED), r.name))
    end)
end

-- 2026.12.17.06 (Albert: "pick a rank and then see all the permissions it has with check boxes"):
-- a Rank drop-down, then one row per permission with a check box. Click a row (or right-click it)
-- to turn that permission on or off for the rank; it asks first.
local BOX_ON = "|t24:24:EsoUI/Art/Buttons/checkbox_checked.dds|t"
local BOX_OFF = "|t24:24:EsoUI/Art/Buttons/checkbox_unchecked.dds|t"
local BOX_ON_LOCKED = "|t24:24:EsoUI/Art/Buttons/checkbox_checked_disabled.dds|t"
local BOX_OFF_LOCKED = "|t24:24:EsoUI/Art/Buttons/checkbox_disabled.dds|t"

-- The rank picked in the Rank drop-down: the saved one while it still exists, else the rank
-- under the guild master (the one most often changed), else the guild master.
function GI:PickedRank(guildId, ranks)
    for _, r in ipairs(ranks) do if r.id == self.sv.rankId then return r end end
    return ranks[2] or ranks[1]
end

GI.RANK_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_ON_5), width = 60, tip = GetString(SI_FURYSGUILDTOOLSET_TICKED_THIS_RANK_HAS_THE_PERMISSION) },
    { title = GetString(SI_FURYSGUILDTOOLSET_PERMISSION), width = 340 },
    { title = GetString(SI_FURYSGUILDTOOLSET_AREA), width = 200, tip = GetString(SI_FURYSGUILDTOOLSET_THE_GAME_S_GROUP_FOR_THE) },
    { title = GetString(SI_FURYSGUILDTOOLSET_NOTE), width = 420, tip = GetString(SI_FURYSGUILDTOOLSET_WHY_A_BOX_CAN_T_BE) },
}

-- The permission's own words plus what the game says about it (what it needs, what it does).
local function PermissionTip(permission)
    local tip = PermName(permission)
    local more = ZO_GuildRanks_Shared.GetToolTipInfoForPermission(permission)
    if more and more ~= "" then tip = tip .. "\n" .. more end
    return tip
end

-- Can this box be changed? Returns true, or false and the reason.
function GI:CanToggle(guildId, r, permission)
    if not Can(guildId, GUILD_PERMISSION_PERMISSION_EDIT) then return false, GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_CAN_T_EDIT_RANKS) end
    if IsGuildRankGuildMaster(guildId, r.index) then return false, GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_MASTER_ALWAYS_HAS_EVERY) end
    if not CanEditGuildRankPermission(r.id, permission) then return false, GetString(SI_FURYSGUILDTOOLSET_THE_GAME_DOESN_T_LET_THIS) end
    local blocker = r.perms[permission] and NeededBy(r, permission)
    if blocker then return false, string.format(GetString(SI_FURYSGUILDTOOLSET_NEEDED_BY_PERMISSION_TURN_THAT_OFF), PermName(blocker)) end
    return true
end

function GI:RankRows()
    local guildId = self:Guild()
    if not guildId then return {} end
    local ranks = self:ReadRanks(guildId)
    local r = self:PickedRank(guildId, ranks)
    if not r then return {} end
    local area = self.sv.area or "all"
    local search = zo_strlower(zo_strtrim(self.sv.search or ""))
    local rows = {}
    for c, category in ipairs(GUILD_RANKS_MANAGER:GetPermissionsLayout()) do
        if area == "all" or area == c then
            for _, permission in ipairs(category.permissions) do
                if search == "" or zo_strlower(PermName(permission)):find(search, 1, true) then
                    local on = r.perms[permission] == true
                    local ok, why = self:CanToggle(guildId, r, permission)
                    local note = why or ""
                    if ok and not on and GetNumGuildPermissionDependencies(permission) > 0 then
                        local needs = {}
                        for i = 1, GetNumGuildPermissionDependencies(permission) do needs[#needs + 1] = PermName(GetGuildPermissionDependency(permission, i)) end
                        note = string.format(GetString(SI_FURYSGUILDTOOLSET_TURNS_ON_PERMISSIONS_TOO), table.concat(needs, ", "))
                    end
                    local box = ok and (on and BOX_ON or BOX_OFF) or (on and BOX_ON_LOCKED or BOX_OFF_LOCKED)
                    local row = { cells = { box, on and PermName(permission) or (DIM .. PermName(permission) .. "|r"), category.header, DIM .. note .. "|r" },
                        tooltip = PermissionTip(permission) .. (ok and string.format(GetString(on and SI_FURYSGUILDTOOLSET_CLICK_TO_TURN_IT_OFF_FOR_RANK or SI_FURYSGUILDTOOLSET_CLICK_TO_TURN_IT_ON_FOR_RANK), r.name) or "") }
                    if ok then
                        row.OnClick = function() self:AskToggle(guildId, r.id, permission, not on) end
                        GT.Report.AddMenu(row, { { label = string.format(GetString(on and SI_FURYSGUILDTOOLSET_TURN_OFF_FOR_RANK_ASKS_FIRST or SI_FURYSGUILDTOOLSET_TURN_ON_FOR_RANK_ASKS_FIRST), r.name),
                            fn = function() self:AskToggle(guildId, r.id, permission, not on) end } })
                    end
                    rows[#rows + 1] = row
                end
            end
        end
    end
    return rows
end

function GI:RanksFooter()
    local guildId = self:Guild()
    local footer = {}
    if not guildId then return footer end
    local ranks = self:ReadRanks(guildId)
    local picked = self:PickedRank(guildId, ranks)
    local choices = {}
    for _, r in ipairs(ranks) do
        choices[#choices + 1] = { id = r.id, label = r.name, text = string.format("|t24:24:%s|t %s %s(%d)|r", GetGuildRankLargeIcon(r.icon), r.name, DIM, r.members) }
    end
    if #choices > 0 then
        -- The game's rank order (top rank first), not A to Z: the order is what ranks mean.
        local button = GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_RANK_3), choices, picked and picked.id, GetString(SI_FURYSGUILDTOOLSET_THE_RANK_WHOSE_PERMISSIONS_YOU_SEE),
            function(id) self.sv.rankId = id end)
        footer[#footer + 1] = button
    end
    local areas = { { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL) } }
    for c, category in ipairs(GUILD_RANKS_MANAGER:GetPermissionsLayout()) do areas[#areas + 1] = { id = c, label = category.header } end
    footer[#footer + 1] = GT.Report.ChoiceButton(GetString(SI_LIBFURY_W_SHOW), areas, self.sv.area or "all", GetString(SI_FURYSGUILDTOOLSET_ALL_PERMISSIONS_OR_ONE_AREA_OF),
        function(id) self.sv.area = id end)
    if picked and Can(guildId, GUILD_PERMISSION_PERMISSION_EDIT) then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_EDIT_RANK), menu = true,
            tip = GetString(SI_FURYSGUILDTOOLSET_FOR_THE_RANK_PICKED_RENAME_IT),
            fn = function(button)
                ClearMenu()
                for _, entry in ipairs(self:RankEditEntries(guildId, picked.id)) do
                    if entry.entries then
                        AddCustomSubMenuItem(entry.label, entry.entries)
                    else
                        AddCustomMenuItem(entry.label, entry.callback)
                    end
                end
                ShowMenu(button)
            end }
    end
    return footer
end

function GI:RanksSummary(guildId)
    local ranks = self:ReadRanks(guildId)
    local r = self:PickedRank(guildId, ranks)
    local parts = {}
    if r then
        parts[#parts + 1] = string.format(GetString(r.members == 1 and SI_FURYSGUILDTOOLSET_RANK_OF_1_MEMBER or SI_FURYSGUILDTOOLSET_RANK_OF_N_MEMBERS), GetGuildRankLargeIcon(r.icon), r.name, r.members,
            r.index, #ranks)
    end
    if Can(guildId, GUILD_PERMISSION_PERMISSION_EDIT) then
        parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_CLICK_A_PERMISSION_TO_TURN_IT)
    else
        parts[#parts + 1] = WARN .. string.format(GetString(SI_FURYSGUILDTOOLSET_READ_ONLY_YOUR_RANK_NEEDS_EDIT_GUILD_PERMISSIONS), U.GuildName(guildId))
    end
    if self.rankSave then parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_SAVING) end
    return table.concat(parts, "  ")
end

-- Export: every rank against every permission (the whole picture, for a spreadsheet).
function GI:RanksExportLines()
    local guildId = self:Guild()
    if not guildId then return {} end
    local ranks = self:ReadRanks(guildId)
    local head = { "Permission" }
    local count = { "Members at rank" }
    for _, r in ipairs(ranks) do head[#head + 1] = r.name; count[#count + 1] = tostring(r.members) end
    local lines = { table.concat(head, "\t"), table.concat(count, "\t") }
    for _, category in ipairs(GUILD_RANKS_MANAGER:GetPermissionsLayout()) do
        for _, permission in ipairs(category.permissions) do
            local cells = { category.header .. ": " .. PermName(permission) }
            for _, r in ipairs(ranks) do cells[#cells + 1] = r.perms[permission] and "Yes" or "No" end
            lines[#lines + 1] = table.concat(cells, "\t")
        end
    end
    return lines
end

-- The tab ----------------------------------------------------------------------------------------

-- Called on every redraw while the tab is shown, and on events: reads the game into the boxes.
function GI:Reload(force)
    local view = self:View()
    if view == "about" then self:LoadAbout(force) end
    if view == "finder" then self:LoadListing(force) end
end

function GI:PanelShown(shown, area)
    local view = shown and self:View() or nil
    if self.aboutUI then self.aboutUI.root:SetHidden(view ~= "about") end
    if self.finderUI then self.finderUI.root:SetHidden(view ~= "finder") end
    if not view or view == "ranks" then return false end
    self:Listen()
    local ui = view == "about" and (self.aboutUI or self:BuildAbout(area:GetParent())) or (self.finderUI or self:BuildFinder(area:GetParent()))
    if not ui.done then ui.root:SetHidden(true) return false end
    ui.root:ClearAnchors()
    ui.root:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 4)
    ui.root:SetAnchor(BOTTOMRIGHT, area, BOTTOMRIGHT, 0, 0)
    ui.root:SetHidden(false)
    if view == "about" then
        if ui.guildId ~= self:Guild() then self:LoadAbout(true) end
        self:RefreshAbout()
    else
        if self.draftGuild ~= self:Guild() or not self.draft then self:LoadListing(true) else self:FillListing() end
    end
    return true
end

function GI:Summary()
    local guildId = self:Guild()
    if not guildId then return GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD) end
    local view = self:View()
    local text = VIEW_BY_ID[view].tip
    if view == "ranks" then text = self:RanksSummary(guildId) end
    if view == "finder" and self:ListingDirty() then text = text .. GetString(SI_FURYSGUILDTOOLSET_CHANGES_NOT_SAVED_YET) end
    if view == "about" and (self:AboutDirty("motd") or self:AboutDirty("about")) then text = text .. GetString(SI_FURYSGUILDTOOLSET_CHANGES_NOT_SAVED_YET) end
    return text
end

function GI:Footer()
    local footer = {
        GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_VIEW_2), VIEWS, self:View(), GetString(SI_FURYSGUILDTOOLSET_PICK_WHAT_TO_SHOW_ABOUT_US),
            function(id) self.sv.view = id end),
    }
    local guilds = {}
    for _, id in ipairs(U.GetGuildIds()) do guilds[#guilds + 1] = { id = id, label = U.GuildName(id) } end
    table.sort(guilds, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
    if #guilds > 0 then
        local current = self:Guild()
        footer[#footer + 1] = GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_GUILD_3), guilds, current, GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_TO_SHOW_ONE_GUILD),
            function(id)
                if id ~= current and (self:ListingDirty() or self:AboutDirty("motd") or self:AboutDirty("about")) then
                    U.Print(GetString(SI_FURYSGUILDTOOLSET_CHANGES_YOU_DIDN_T_SAVE_FOR), U.GuildName(current))
                end
                self.sv.guild = id
                self.sv.rankId = nil   -- rank ids belong to one guild
                self.draft = nil
            end)
    end
    local view = self:View()
    local own = view == "about" and self:AboutFooter() or view == "finder" and self:FinderFooter() or self:RanksFooter()
    for _, button in ipairs(own) do footer[#footer + 1] = button end
    return footer
end

function GI:ExportLines()
    local view = self:View()
    if view == "about" then return self:AboutExportLines() end
    if view == "finder" then return self:FinderExportLines() end
    return self:RanksExportLines()
end

function GI:Initialize(sv)
    self.sv = sv
    if not VIEW_BY_ID[sv.view] then sv.view = "about" end
    sv.search = ""
    local function TabRows()
        self:Listen()
        if self:View() == "ranks" then return self:RankRows() end
        return {}
    end
    GT.Report:RegisterTab({
        id = "guild",
        title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2),
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_AS_A_WHOLE_LIKE),
        GetSummary = function() return self:Summary() end,
        SetPanelShown = function(shown, area) return self:PanelShown(shown, area) end,
        GetRows = TabRows,
        columns = function() if self:View() == "ranks" then return GI.RANK_COLUMNS end return nil end,
        noSort = true,
        noMenuHint = true,
        searchable = true,
        searchText = "",
        OnSearchChanged = function(text) sv.search = text end,
        emptyText = function()
            if self:View() == "ranks" and zo_strtrim(sv.search or "") ~= "" then return GetString(SI_FURYSGUILDTOOLSET_NO_PERMISSION_MATCHES_THE_SEARCH_BOX) end
            return nil
        end,
        footer = function() return self:Footer() end,
        GetExportLines = function() return self:ExportLines() end,
    })
end
