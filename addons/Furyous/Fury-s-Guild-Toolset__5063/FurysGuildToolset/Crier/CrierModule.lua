-- Guild Crier as a part of the Guild Toolset: start-up, the Communications tab and its sections. See Crier.lua.

local GT = FurysGuildToolset
local GC = GT.Crier
local I = GC.inner
local Say, Messages, Weight, Slash = I.Say, I.Messages, I.Weight, I.Slash

local defaults = {
    guild = 1,
    round = nil,           -- your place in the rotation (State, kept between sessions)
    winX = nil,
    winY = nil,
    messages = nil,        -- your editable message list (seeded from Messages.lua)
    closeOnClick = false,  -- close the menu after clicking a message
    timerMinutes = 0,      -- rotation reminder interval, 0 = off
    timerAutoLoad = false, -- reminder loads the next rotation message into chat
    timerLastAt = nil,     -- GetTimeStamp() of the last reminder, kept between sessions
    collapsed = {},        -- section name -> true when closed in the menu
}

-- module wiring
-- Settings live in the toolset's saved variables (sv.modules.crier).

local module = GT:RegisterModule("crier", {})
module.defaults = defaults

local IMPORT_KEYS = { "guild", "current", "signature", "winX", "winY", "messages", "closeOnClick",
    "timerMinutes", "timerAutoLoad", "collapsed" }

-- The standalone addon defines a global FurysGuildCrier with its own saved variables.
local function StandaloneActive()
    return FurysGuildCrier ~= nil and FurysGuildCrier.sv ~= nil
end

local function OnMemberAdded(_, guildId, displayName)
    GC.newest[guildId] = displayName
end

function module:Initialize(sv)
    GC.sv = sv
    sv.collapsed = sv.collapsed or {}
    -- The "Reminders" section is called "Tips" now. Rename it once in saved lists,
    -- keeping the messages, weights and rotation position (the rotation ignores section names).
    if not sv.tipsRenamed then
        for _, m in ipairs(sv.messages or {}) do
            if m.cat == "Reminders" then m.cat = "Tips" end
        end
        if sv.collapsed["Reminders"] ~= nil then
            sv.collapsed["Tips"] = sv.collapsed["Reminders"]
            sv.collapsed["Reminders"] = nil
        end
        sv.tipsRenamed = true
    end
    self:RegisterTab()
end

local PAUSED_TEXT = GetString(SI_FURYSGUILDTOOLSET_PAUSED_THE_OLD_STANDALONE_FURY_S)

-- The list and the editor are on their own panel (CrierTab.lua); rows are only for the paused Crier.
function module:TabRows()
    if GC.active then return {} end
    return { { text = GetString(SI_FURYSGUILDTOOLSET_FURY_S_GUILD_CRIER_IS_PART) } }
end

function module:TabExportLines()
    local lines = { "Category\tChannel\tRotation weight\tMessage" }
    for _, m in ipairs(Messages()) do
        lines[#lines + 1] = table.concat({ m.cat or "Messages", m.chan or "guild", Weight(m), m.text or "" }, "\t")
    end
    return lines
end

function module:TabSummary()
    if not GC.active then return "|c" .. GT.Theme.HEX.WARN .. PAUSED_TEXT .. "|r" end
    if (GC.sv.timerMinutes or 0) > 0 then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_CR_SUMMARY_ON), GC.sv.timerMinutes)
    end
    return GetString(SI_FURYSGUILDTOOLSET_CR_SUMMARY_OFF)
end

function module:TabSetPanelShown(shown, area)
    if not GC.active then return false end
    GC.Tab:SetShown(shown, area)
    return true
end

-- The Crier tab is now
-- Communications, with two sections picked by buttons under the tabs: Saved messages (CrierTab.lua) and
-- Guild mail (GuildMail.lua; the weekly mail is GT.Events in EventsMail.lua).
local SECTIONS = {
    { id = "messages", label = GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES), width = 170,
        tip = GetString(SI_FURYSGUILDTOOLSET_YOUR_GUILD_ZONE_AND_WHISPER_MESSAGES) },
    { id = "mail", label = GetString(SI_FURYSGUILDTOOLSET_GUILD_MAIL), width = 150,
        tip = GetString(SI_FURYSGUILDTOOLSET_GUILD_MAIL_EVERY_MAIL_STILL_OUT) },
}

local function Section() return GT.sv.commSection == "mail" and "mail" or "messages" end
-- The Guild mail section has views (Modules/GuildMail.lua): Active mails, Any message, Weekly events
-- (the sesh calendar mail, EventsMail.lua).
local function MailView() return Section() == "mail" and GT.GuildMail:View() or nil end

function module:SectionBar()
    if self.sectionBar then return self.sectionBar end
    local bar = WINDOW_MANAGER:CreateControl("FurysGuildToolset_CommSections", FurysGuildToolset_Report, CT_CONTROL)
    bar:SetDimensions(330, 30)
    bar:SetHidden(true)
    local buttons, previous = {}, nil
    for _, section in ipairs(SECTIONS) do
        local id = section.id
        -- Drawn like the tabs above (words with a violet line under the one you're on).
        local button = GT.Theme.Tab("FurysGuildToolset_CommSection_" .. id, bar, { OnClicked = function()
            GT.sv.commSection = id
            GT.Report:Refresh()
        end })
        button:SetDimensions(section.width, 28)
        if previous then
            button:SetAnchor(LEFT, previous, RIGHT, 4, 0)
        else
            button:SetAnchor(LEFT, bar, LEFT, 0, 0)
        end
        button:SetText(section.label)
        GT.Report.SetTip(button, section.tip)
        buttons[id] = button
        previous = button
    end
    self.sectionBar, self.sectionButtons = bar, buttons
    return bar
end

function module:UpdateSectionBar()
    local current = Section()
    for id, button in pairs(self.sectionButtons or {}) do GT.Theme.TabActive(button, id == current) end
end

function module:CommPanelShown(shown, area)
    local view = shown and MailView() or nil
    if view then
        GC.Tab:SetShown(false)
        -- Only hide the panel that is NOT shown. Hiding the shown one for a moment at every redraw
        -- took the cursor out of its text box half a second after each key.
        if view ~= "weekly" then GT.Events:MailPanelShown(false) end
        if view ~= "any" then GT.GuildMail:PanelShown(false) end
        if view == "weekly" then return GT.Events:MailPanelShown(true, area) end
        if view == "any" then return GT.GuildMail:PanelShown(true, area) end
        return false   -- Active mails: the window's own list
    end
    GT.Events:MailPanelShown(false)
    GT.GuildMail:PanelShown(false)
    return self:TabSetPanelShown(shown, area)
end

function module:RegisterTab()
    -- Named local functions (the ESOUI checker reads `UpperCaseName = function(` lines as globals).
    local function CommGetSummary()
        local view = MailView()
        if view == "active" then return GT.GuildMail:ActiveSummary() end
        if view == "any" then return GT.GuildMail:AnySummary() end
        if view then return GT.Events:MailSummary() end
        return self:TabSummary()
    end
    local function CommGetRows()
        local view = MailView()
        if view == "active" then return GT.GuildMail:ActiveRows() end
        if view then return {} end
        return self:TabRows()
    end
    local function CommGetExportLines()
        local view = MailView()
        if view == "active" then return GT.GuildMail:ActiveExportLines() end
        if view == "any" then return GT.GuildMail:AnyExportLines() end
        if view then return GT.Events:MailExportLines() end
        return self:TabExportLines()
    end
    GT.Report:RegisterTab({
        id = "crier",
        title = GetString(SI_FURYSGUILDTOOLSET_COMMUNICATIONS),
        tip = GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES_YOUR_GUILD_ZONE_AND),
        GetSummary = CommGetSummary,
        -- Saved messages and most views of Guild mail show their own page instead of the row list.
        SetPanelShown = function(shown, area) return self:CommPanelShown(shown, area) end,
        GetRows = CommGetRows,
        columns = function() if MailView() == "active" then return GT.GuildMail.COLUMNS end return nil end,
        emptyText = function() if MailView() == "active" then return GetString(
            SI_FURYSGUILDTOOLSET_NO_GUILD_MAIL_OUT_IN_THIS) end return nil end,
        sectionBar = function() return self:SectionBar() end,
        UpdateSectionBar = function() self:UpdateSectionBar() end,
        footer = function()
            local view = MailView()
            if view == "active" then return GT.GuildMail:ActiveFooter() end
            if view == "any" then return GT.GuildMail:AnyFooter() end
            if view then
                local footer = GT.Events:MailFooter()
                table.insert(footer, 1, GT.GuildMail:ViewButton())
                return footer
            end
            if not GC.active then return {} end
            return {
                { label = GetString(SI_FURYSGUILDTOOLSET_CR_NEW), main = true, tip = GetString(SI_FURYSGUILDTOOLSET_CR_NEW_TIP),
                  fn = function() GC.Editor:New() end },
                { label = GetString(SI_FURYSGUILDTOOLSET_POST_NEXT_ROTATION),
                    tip = GetString(SI_FURYSGUILDTOOLSET_LOADS_THE_NEXT_MESSAGE_IN_THE),
                  fn = function() GC.Post() end },
                { label = GetString(SI_FURYSGUILDTOOLSET_POP_OUT_MENU), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_CRIER_MENU_IN_ITS),
                  fn = function() GC.ToggleMenu() end },
                { label = GetString(SI_FURYSGUILDTOOLSET_CRIER_SETTINGS),
                    tip = GetString(SI_FURYSGUILDTOOLSET_EDIT_THE_MESSAGES_ROTATION_AND_REMINDER),
                  fn = function() GC.OpenSettings() end },
            }
        end,
        GetExportLines = CommGetExportLines,
    })
end

-- A "Guild Crier" section in the main toolset settings that points to the crier's own panel.
function module:BuildSettings(options)
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES), controls = {
        { type = "description", text = function()
            if not GC.active then return PAUSED_TEXT end
            return GetString(SI_FURYSGUILDTOOLSET_THE_CRIER_S_MESSAGES_ROTATION_AND)
        end },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_CRIER_SETTINGS), width = "half",
          tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_CRIER_S_OWN_SETTINGS),
          disabled = function() return not GC.active end,
          func = function() GC.OpenPage() end },
    } }
end

local function ImportStandalone(sv)
    if sv.importedFromStandalone then return end
    local old = FurysGuildCrier.sv
    for _, key in ipairs(IMPORT_KEYS) do
        if type(old[key]) == "table" then
            sv[key] = ZO_DeepTableCopy(old[key])
        elseif old[key] ~= nil then
            sv[key] = old[key]
        end
    end
    sv.importedFromStandalone = GetTimeStamp()
    Say(GetString(SI_FURYSGUILDTOOLSET_COPIED_YOUR_MESSAGES_AND_SETTINGS_FROM))
end

function module:OnPlayerActivated()
    local sv = GC.sv
    if StandaloneActive() then
        ImportStandalone(sv)
        Say(GetString(SI_FURYSGUILDTOOLSET_THE_STANDALONE_FURY_S_GUILD_CRIER))
        return
    end
    sv.messages = sv.messages or GC.CopyDefaults()
    GC.active = true
    EVENT_MANAGER:RegisterForEvent(GC.name, EVENT_GUILD_MEMBER_ADDED, OnMemberAdded)
    EVENT_MANAGER:RegisterForEvent(GC.name, EVENT_CHAT_MESSAGE_CHANNEL, GC.OnChatMessage)
    GT.Theme.Slash(Slash, "/furycrier", "/fcrier", "/crier")   -- /crier only when it is free
    GC.InitSettings()
    GC.StartTimer()
end
