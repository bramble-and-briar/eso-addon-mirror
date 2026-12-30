-- Guild info tab, the guild finder listing. See GuildInfo.lua.

local GT = FurysGuildToolset
local U = GT.Util
local Label, EditBox = GT.Label, GT.EditBox
local GI = GT.GuildInfo
local I = GI.inner
local WARN, Can, Count, SetEditable, Fill = I.WARN, I.Can, I.Count, I.SetEditable, I.Fill

-- View: Guild finder listing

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
    for _,
            key in ipairs({ "message", "headline", "status", "primary", "secondary", "personality", "language", "minCP", "startH",
                "endH" }) do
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
        choices = Choices(GUILD_RECRUITMENT_STATUS_ATTRIBUTE_VALUE_ITERATION_BEGIN, GUILD_RECRUITMENT_STATUS_ATTRIBUTE_VALUE_ITERATION_END,
            "SI_GUILDRECRUITMENTSTATUSATTRIBUTEVALUE"),
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_GAME_S_RECRUITMENT_STATUS_LISTED),
        onPick = function(id) Set("status", id) end })
    T.SetDrop(ui.primary, { prefix = GetString(SI_FURYSGUILDTOOLSET_MAIN_FOCUS), value = d.primary, allId = false, min = 300,
        choices = Choices(GUILD_FOCUS_ATTRIBUTE_VALUE_TRADING, GUILD_FOCUS_ATTRIBUTE_VALUE_ITERATION_END, "SI_GUILDFOCUSATTRIBUTEVALUE",
            nil,
            d.secondary),
        tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_THE_GUILD_IS_MAINLY_ABOUT),
        onPick = function(id) Set("primary", id) end })
    T.SetDrop(ui.secondary, { prefix = GetString(SI_FURYSGUILDTOOLSET_SECOND_FOCUS), value = d.secondary, allId = false, min = 300,
        choices = Choices(GUILD_FOCUS_ATTRIBUTE_VALUE_ITERATION_BEGIN, GUILD_FOCUS_ATTRIBUTE_VALUE_ITERATION_END,
            "SI_GUILDFOCUSATTRIBUTEVALUE", nil, d.primary),
        tip = GetString(SI_FURYSGUILDTOOLSET_A_SECOND_FOCUS_OR_NONE),
        onPick = function(id) Set("secondary", id) end })
    local activities = Choices(GUILD_ACTIVITY_ATTRIBUTE_VALUE_ITERATION_BEGIN, GUILD_ACTIVITY_ATTRIBUTE_VALUE_ITERATION_END,
        "SI_GUILDACTIVITYATTRIBUTEVALUE")
    T.SortChoices(activities)
    table.insert(activities, 1, { id = "none", label = GetString(SI_FURYSGUILDTOOLSET_NONE_2) })
    T.SetDrop(ui.activities,
        { prefix = GetString(SI_FURYSGUILDTOOLSET_ACTIVITIES), value = AsPick(d.activities), multi = true, allId = "none", min = 300,
            choices = activities,
        tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_THE_GUILD_DOES_THE_ACTIVITY),
        onPick = function(value) d.activities = FromPick(value); GT.Report:RefreshIfShown() end })
    local roles = { { id = "none", label = GetString(SI_FURYSGUILDTOOLSET_NONE_2) } }
    for _, role in ipairs(ROLES) do roles[#roles + 1] = { id = role, label = GetString("SI_LFGROLE", role) } end
    T.SetDrop(ui.roles,
        { prefix = GetString(SI_FURYSGUILDTOOLSET_ROLES_WANTED), value = AsPick(d.roles), multi = true, allId = "none", min = 300,
            choices = roles,
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_ROLES_THE_GUILD_IS_LOOKING),
        onPick = function(value) d.roles = FromPick(value); GT.Report:RefreshIfShown() end })
    T.SetDrop(ui.personality, { prefix = GetString(SI_FURYSGUILDTOOLSET_PERSONALITY), value = d.personality, allId = false, min = 300,
        choices = Choices(GUILD_PERSONALITY_ATTRIBUTE_VALUE_ITERATION_BEGIN, GUILD_PERSONALITY_ATTRIBUTE_VALUE_ITERATION_END,
            "SI_GUILDPERSONALITYATTRIBUTEVALUE"),
        tip = GetString(SI_FURYSGUILDTOOLSET_HOW_THE_GUILD_PLAYS), onPick = function(id) Set("personality", id) end })
    T.SetDrop(ui.language, { prefix = GetString(SI_FURYSGUILDTOOLSET_LANGUAGE), value = d.language, allId = false, min = 300,
        choices = Choices(GUILD_LANGUAGE_ATTRIBUTE_VALUE_ITERATION_BEGIN, GUILD_LANGUAGE_ATTRIBUTE_VALUE_ITERATION_END,
            "SI_GUILDLANGUAGEATTRIBUTEVALUE", { GUILD_LANGUAGE_ATTRIBUTE_VALUE_OTHER }),
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_LANGUAGE), onPick = function(id) Set("language", id) end })
    T.SetDrop(ui.startH,
        { prefix = GetString(SI_FURYSGUILDTOOLSET_PLAY_HOURS_FROM), value = d.startH, allId = false, min = 216, choices = U.HourChoices(),
        tip = GetString(SI_FURYSGUILDTOOLSET_WHEN_THE_GUILD_MOSTLY_PLAYS_ON), onPick = function(id) Set("startH", id) end })
    T.SetDrop(ui.endH, { prefix = GetString(SI_FURYSGUILDTOOLSET_TO_4), value = d.endH, allId = false, min = 120, choices = U.HourChoices(),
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
    if not editable then
        notes[#notes + 1] = WARN
            .. string.format(GetString(SI_FURYSGUILDTOOLSET_READ_ONLY_YOUR_RANK_NEEDS_EDIT_RECRUITMENT), U.GuildName(guildId))
    end
    if self:ListingDirty() then
        notes[#notes + 1] = GetString(SI_FURYSGUILDTOOLSET_YOU_HAVE_CHANGES_THAT_AREN_T)
    end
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
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_SAVE_GUILD_FINDER_LISTING),
        string.format(GetString(SI_FURYSGUILDTOOLSET_SAVE_THE_GUILD_FINDER_LISTING_OF),
        U.GuildName(guildId), GetString("SI_GUILDRECRUITMENTSTATUSATTRIBUTEVALUE", d.status), d.headline ~= "" and d.headline
                or GetString(SI_LIBFURY_W_EMPTY)),
            GetString(SI_SAVE), function()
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
    if SetGuildRecruitmentHeaderMessage(guildId, d.headline or "") == UPDATE_GUILD_META_DATA_TEXT_TOO_LONG then
        problems[#problems + 1] = GetString(SI_FURYSGUILDTOOLSET_THE_HEADLINE_IS_TOO_LONG)
    end
    if SetGuildRecruitmentRecruitmentMessage(guildId, d.message or "") == UPDATE_GUILD_META_DATA_TEXT_TOO_LONG then
        problems[#problems + 1] = GetString(SI_FURYSGUILDTOOLSET_THE_MESSAGE_IS_TOO_LONG)
    end
    SetGuildRecruitmentRecruitmentStatus(guildId, d.status)
    local missing = { SaveGuildRecruitmentPendingChanges(guildId) }
    if #problems > 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_GUILD_FINDER_LISTING_OF), U.GuildName(guildId), table.concat(problems, ", "))
    end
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
    if self.draft.primary == self.draft.secondary then
        self.draft.secondary = GUILD_FOCUS_ATTRIBUTE_VALUE_NONE
    end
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
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SAVE_LISTING), main = self:ListingDirty(),
            tip = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SAVES_EVERY_FIELD),
            fn = function() self:AskSaveListing() end }
    end
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_UNDO_CHANGES),
        tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_BACK_THE_LISTING_THE_GAME),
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
