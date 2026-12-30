-- Guild tab. The first tab: the guild as a whole, the parts of the game's Guild home, Guild listing
-- and Ranks screens that the Toolset didn't have.

local GT = FurysGuildToolset
local U = GT.Util

local GI = GT:RegisterModule("guildinfo", { defaults = { view = "about" } })
GI.inner = {}   -- what the Guild info files share
local I = GI.inner

GT.GuildInfo = GI

local EVENT_NS = "FurysGuildToolset_GuildInfo"
local CHAT_MAX = 350   -- what the chat box takes
local DIM, WARN = "|c" .. GT.Theme.HEX.MUTED, "|c" .. GT.Theme.HEX.ORANGE

local GUILD_CHANNELS = {
    CHAT_CHANNEL_GUILD_1, CHAT_CHANNEL_GUILD_2, CHAT_CHANNEL_GUILD_3,
    CHAT_CHANNEL_GUILD_4, CHAT_CHANNEL_GUILD_5,
}

local VIEWS = {
    { id = "about", label = GetString(SI_FURYSGUILDTOOLSET_ABOUT_US_AND_MOTD),
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_MESSAGE_OF_THE_DAY_AND) },
    { id = "finder", label = GetString(SI_FURYSGUILDTOOLSET_GUILD_FINDER_LISTING),
        tip = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_IN_THE_GAME_S_GUILD) },
    { id = "ranks", label = GetString(SI_FURYSGUILDTOOLSET_RANKS_AND_PERMISSIONS),
        tip = GetString(SI_FURYSGUILDTOOLSET_PICK_A_RANK_THEN_SEE_EVERY) },
}
local VIEW_BY_ID = {}
for _, v in ipairs(VIEWS) do VIEW_BY_ID[v.id] = v end

-- Helpers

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
        text = zo_strtrim(LibFury.Cut(text, CHAT_MAX - 3)) .. "..."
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

-- Panel building blocks

local Label, EditBox = GT.Label, GT.EditBox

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

-- View: About us and MOTD

function GI:BuildAbout(parent)
    local T = GT.Theme
    local root = WINDOW_MANAGER:CreateControl("FurysGuildToolset_GuildAbout", parent, CT_CONTROL)
    local ui = { root = root }
    self.aboutUI = ui

    -- Fix: every part is placed from the top of the page with a TOP anchor on both sides. A RIGHT
    -- anchor also pins the vertical middle, which put both boxes in the middle of the page on top of
    -- each other.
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
    if campaignId and campaignId ~= 0 then
        text = text .. " (" .. zo_strformat("<<1>>", GetCampaignName(campaignId)) .. ")"
    end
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
        string.format(GetString(SI_FURYSGUILDTOOLSET_MEMBERS_ONLINE), members, MAX_GUILD_MEMBERS, online, (invitees or 0) > 0
            and string.format(GetString(SI_FURYSGUILDTOOLSET_N_INVITED), invitees) or ""),
        GetString(SI_FURYSGUILDTOOLSET_TRADER_2)
            .. ((trader and trader ~= "") and zo_strformat("<<1>>", trader) or GetString(SI_FURYSGUILDTOOLSET_NONE_THIS_WEEK)),
        GetString(SI_FURYSGUILDTOOLSET_KEEP) .. self:KeepText(guildId),
        GetString(SI_FURYSGUILDTOOLSET_PENDING_APPLICATIONS) .. GetGuildFinderNumGuildApplications(guildId),
    }
    ui.info:SetText(table.concat(parts, "     "))
    local notes = {}
    if not Can(guildId, GUILD_PERMISSION_SET_MOTD) then
        notes[#notes + 1] = GetString(SI_FURYSGUILDTOOLSET_MESSAGE_OF_THE_DAY_IS_READ)
    end
    if not Can(guildId, GUILD_PERMISSION_DESCRIPTION_EDIT) then
        notes[#notes + 1] = GetString(SI_FURYSGUILDTOOLSET_ABOUT_US_IS_READ_ONLY_YOUR)
    end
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
    GT.Theme.Confirm(string.format(GetString(SI_FURYSGUILDTOOLSET_SAVE_WHAT), U.Lower(title)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_FOR_AS_EVERYONE_WILL_SEE_IT), title, U.GuildName(guildId),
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
    -- A to Z.
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_POST_MOTD_IN_GUILD_CHAT),
        tip = string.format(GetString(SI_FURYSGUILDTOOLSET_PUTS_THE_MESSAGE_OF_THE_DAY_IN_CHAT), CHAT_MAX),
        fn = function() self:PutInChat(guildId, self.aboutUI and self.aboutUI.motd.edit:GetText() or GetGuildMotD(guildId)) end }
    if guildId and DoesGuildHaveClaimedKeep(guildId) and Can(guildId, GUILD_PERMISSION_RELEASE_AVA_RESOURCE) then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_RELEASE_KEEP_OWNERSHIP),
            tip = GetString(SI_FURYSGUILDTOOLSET_GIVES_UP_THE_KEEP_YOUR_GUILD),
            fn = function() self:AskReleaseKeep() end }
    end
    if Can(guildId, GUILD_PERMISSION_DESCRIPTION_EDIT) then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SAVE_ABOUT_US), main = dirtyAbout,
            tip = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SAVES_ABOUT_US),
            fn = function() self:AskSaveText("about") end }
    end
    if Can(guildId, GUILD_PERMISSION_SET_MOTD) then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SAVE_MOTD), main = dirtyMotd,
            tip = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SAVES_THE_MESSAGE),
            fn = function() self:AskSaveText("motd") end }
    end
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_UNDO_CHANGES),
        tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_BACK_THE_TEXT_THE_GAME),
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

-- The tab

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
    local ui = view == "about" and (self.aboutUI or self:BuildAbout(area:GetParent()))
        or (self.finderUI or self:BuildFinder(area:GetParent()))
    if not ui.done then ui.root:SetHidden(true) return false end
    ui.root:ClearAnchors()
    ui.root:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 4)
    ui.root:SetAnchor(BOTTOMRIGHT, area, BOTTOMRIGHT, 0, 0)
    ui.root:SetHidden(false)
    if view == "about" then
        if ui.guildId ~= self:Guild() then self:LoadAbout(true) end
        self:RefreshAbout()
    else
        if self.draftGuild ~= self:Guild() or not self.draft then
            self:LoadListing(true)
        else
            self:FillListing()
        end
    end
    return true
end

function GI:Summary()
    local guildId = self:Guild()
    if not guildId then return GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD) end
    local view = self:View()
    local text = VIEW_BY_ID[view].tip
    if view == "ranks" then text = self:RanksSummary(guildId) end
    if view == "finder" and self:ListingDirty() then
        text = text .. GetString(SI_FURYSGUILDTOOLSET_CHANGES_NOT_SAVED_YET)
    end
    if view == "about" and (self:AboutDirty("motd") or self:AboutDirty("about")) then
        text = text .. GetString(SI_FURYSGUILDTOOLSET_CHANGES_NOT_SAVED_YET)
    end
    return text
end

function GI:Footer()
    local footer = {
        GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_VIEW_2), VIEWS, self:View(),
            GetString(SI_FURYSGUILDTOOLSET_PICK_WHAT_TO_SHOW_ABOUT_US),
            function(id) self.sv.view = id end),
    }
    local guilds = {}
    for _, id in ipairs(U.GetGuildIds()) do guilds[#guilds + 1] = { id = id, label = U.GuildName(id) } end
    table.sort(guilds, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
    if #guilds > 0 then
        local current = self:Guild()
        footer[#footer + 1] = GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_GUILD_3), guilds, current,
            GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_TO_SHOW_ONE_GUILD),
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
            if self:View() == "ranks" and zo_strtrim(sv.search or "") ~= "" then
                return GetString(SI_FURYSGUILDTOOLSET_NO_PERMISSION_MATCHES_THE_SEARCH_BOX)
            end
            return nil
        end,
        footer = function() return self:Footer() end,
        GetExportLines = function() return self:ExportLines() end,
    })
end

I.DIM, I.WARN, I.Can, I.PermName, I.Count, I.SetEditable, I.Fill = DIM, WARN, Can, PermName, Count, SetEditable, Fill
