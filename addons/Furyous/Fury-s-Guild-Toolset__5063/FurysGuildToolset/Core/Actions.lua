-- Officer actions shared by every module. Nothing here runs without a click from the player, and
-- anything that changes the roster asks for confirmation first, except the opt-in auto-demote and its
-- mail (see below).

local GT = FurysGuildToolset
local U = GT.Util
local Actions = {}
Actions.inner = {}   -- what the Actions files share
local I = Actions.inner

GT.Actions = Actions

local BLACKLIST_NOTE_MAX = 150

-- The confirm pop-up is the shared one (LibFury), the same in every Fury addon.
function Actions.Confirm(title, body, onConfirm)
    GT.Theme.Confirm(title, body, nil, onConfirm)
end

-- A small box that asks for a whole number (1 or more), then calls onNumber(n). Used for adding and
-- removing raffle tickets by hand. Confirm stays greyed out until something is typed; Cancel changes
-- nothing.
local NUMBER_DIALOG = "FURYSGUILDTOOLSET_NUMBER"
local numberDialogRegistered = false

local function NumberEntered(dialog)
    local n = tonumber(ZO_Dialogs_GetEditBoxText(dialog))
    if n and n >= 1 then dialog.data.onNumber(math.floor(n)) end
end

local function EnsureNumberDialog()
    if numberDialogRegistered then return end
    numberDialogRegistered = true
    ZO_Dialogs_RegisterCustomDialog(NUMBER_DIALOG, {
        title = { text = "<<1>>" },
        mainText = { text = "<<1>>" },
        editBox = { defaultText = GetString(SI_FURYSGUILDTOOLSET_TYPE_A_NUMBER), maxInputCharacters = 5,
            textType = TEXT_TYPE_NUMERIC_UNSIGNED_INT },
        buttons = {
            { text = SI_DIALOG_CONFIRM, requiresTextInput = true, callback = NumberEntered },
            { text = SI_DIALOG_CANCEL },
        },
    })
end

function Actions.AskNumber(title, body, onNumber)
    EnsureNumberDialog()
    ZO_Dialogs_ShowDialog(NUMBER_DIALOG, { onNumber = onNumber }, {
        titleParams = { title },
        mainTextParams = { body },
    })
end

-- A small box that asks for a text, starting with `initial`, then calls onText(text).
local TEXT_DIALOG = "FURYSGUILDTOOLSET_TEXT"
local TEXT_CHARS = 60
local textDialogRegistered = false

local function TextEntered(dialog)
    local text = zo_strtrim(ZO_Dialogs_GetEditBoxText(dialog) or "")
    if text ~= "" then dialog.data.onText(text) end
end

function Actions.AskText(title, body, initial, onText)
    if not textDialogRegistered then
        textDialogRegistered = true
        ZO_Dialogs_RegisterCustomDialog(TEXT_DIALOG, {
            title = { text = "<<1>>" },
            mainText = { text = "<<1>>" },
            editBox = { maxInputCharacters = TEXT_CHARS },
            buttons = {
                { text = SI_DIALOG_CONFIRM, requiresTextInput = true, callback = TextEntered },
                { text = SI_DIALOG_CANCEL },
            },
        })
    end
    ZO_Dialogs_ShowDialog(TEXT_DIALOG, { onText = onText },
        { titleParams = { title }, mainTextParams = { body }, initialEditText = initial })
end

-- textId: the whole chat line for the missing permission ("Your rank in %s can't ...").
local function Need(guildId, permission, textId)
    if U.HasPermission(guildId, permission) then return true end
    U.Print(GetString(textId), U.GuildName(guildId))
    return false
end

local function NeedMember(guildId, displayName)
    if U.IsMember(guildId, displayName) then return true end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_IN), displayName, U.GuildName(guildId))
    return false
end

-- A member's guild note, trimmed, or "" when there is none. Every kick confirm shows it.
function Actions.MemberNote(guildId, displayName)
    local index = GetGuildMemberIndexFromDisplayName(guildId, displayName)
    if not index then return "" end
    local _, note = GetGuildMemberInfo(guildId, index)
    return LibFury.Cut(zo_strtrim(note or ""), 300, "...")
end

-- The warning line added to a kick confirm, or "" when they have no note.
function Actions.NoteWarning(guildId, displayName)
    local note = Actions.MemberNote(guildId, displayName)
    if note == "" then return "" end
    return GetString(SI_FURYSGUILDTOOLSET_THEY_HAVE_A_MEMBER_NOTE_READ) .. note
end

-- Fills the mail compose window. Works whether or not it's already open
-- (ComposeMailTo alone does nothing useful when the window is already showing).
local function FillMail(displayName, subject, body)
    MAIL_SEND.to:SetText(displayName)
    MAIL_SEND.subject:SetText(subject)
    MAIL_SEND.body:SetText(body)
end

-- method: "whisper" or "mail"
function Actions.Warn(displayName, subject, body, method)
    if method == "mail" then
        local reportWasOpen = FurysGuildToolset_Report and not FurysGuildToolset_Report:IsHidden()
        if SCENE_MANAGER:IsShowing("mailSend") then
            FillMail(displayName, subject, body)
        else
            MAIL_SEND:ComposeMailTo(displayName, subject)
            SCENE_MANAGER:CallWhen("mailSend", SCENE_SHOWN, function()
                FillMail(displayName, subject, body)
                -- Opening the mail scene can close the report window; bring it back.
                if reportWasOpen and FurysGuildToolset_Report:IsHidden() then GT.Report:Show() end
            end)
        end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_MAIL_TO_IS_READY_REVIEW_IT), displayName)
    else
        StartChatInput(body, CHAT_CHANNEL_WHISPER, displayName)
        U.Print(GetString(SI_FURYSGUILDTOOLSET_WHISPER_TO_IS_READY_IN_THE), displayName)
    end
end

-- targetRankIndex: nil or 0 demotes one step; otherwise sets that rank (larger = lower).
-- note: optional extra line for the confirm dialog (e.g. that a mail will open).
function Actions.Demote(guildId, displayName, targetRankIndex, onDone, note)
    if not NeedMember(guildId, displayName) then return end
    if not Need(guildId, GUILD_PERMISSION_DEMOTE, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_DEMOTE_MEMBERS) then
        return
    end
    local currentRank = U.GetMemberRank(guildId, displayName)
    local numRanks = GetNumGuildRanks(guildId)
    local useSetRank = targetRankIndex and targetRankIndex > 0 and targetRankIndex <= numRanks
    if useSetRank and currentRank and currentRank >= targetRankIndex then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_ALREADY_AT_OR_BELOW), displayName, GetFinalGuildRankName(guildId, targetRankIndex))
        return
    end
    -- the same two checks the automatic demote makes: nothing to demote means no "Demoted" line
    local myRank = U.GetMemberRank(guildId, GetDisplayName()) or 1
    if currentRank and currentRank <= myRank then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NAME_IS_AT_OR_ABOVE_YOUR_RANK), displayName)
        return
    end
    if not useSetRank and currentRank and currentRank >= numRanks then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_ALREADY_AT_OR_BELOW), displayName, GetFinalGuildRankName(guildId, numRanks))
        return
    end
    local question = useSetRank
        and zo_strformat(GetString(SI_FURYSGUILDTOOLSET_DEMOTE_IN_TO), displayName, U.GuildName(guildId),
            GetFinalGuildRankName(guildId, targetRankIndex))
        or zo_strformat(GetString(SI_FURYSGUILDTOOLSET_DEMOTE_IN_ONE_RANK_LOWER), displayName, U.GuildName(guildId))
    Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_DEMOTE_MEMBER),
        question .. (note and ("\n\n" .. note) or ""),
        function()
            if useSetRank then
                GuildSetRank(guildId, displayName, targetRankIndex)
            else
                GuildDemote(guildId, displayName)
            end
            U.Print(GetString(SI_FURYSGUILDTOOLSET_DEMOTED_IN), displayName, U.GuildName(guildId))
            if onDone then onDone() end
        end)
end

-- Demotes without a dialog. Used only by the opt-in "Auto-demote" bank setting.
-- Refuses anyone at or above your own rank.
-- Returns true, newRankName, newRankIndex, oldRankName on success, or false, reason.
function Actions.DemoteNow(guildId, displayName, targetRankIndex)
    if not U.IsMember(guildId, displayName) then return false, "no longer in the guild" end
    if not U.HasPermission(guildId, GUILD_PERMISSION_DEMOTE) then return false, "your rank can't demote" end
    local currentRank = U.GetMemberRank(guildId, displayName)
    local myRank = U.GetMemberRank(guildId, GetDisplayName()) or 1
    if not currentRank or currentRank <= myRank then return false, "at or above your rank" end
    local numRanks = GetNumGuildRanks(guildId)
    if targetRankIndex and targetRankIndex > 0 and targetRankIndex <= numRanks then
        if currentRank >= targetRankIndex then return false, "already at or below that rank" end
        GuildSetRank(guildId, displayName, targetRankIndex)
        return true, GetFinalGuildRankName(guildId, targetRankIndex), targetRankIndex, GetFinalGuildRankName(guildId, currentRank)
    end
    if currentRank >= numRanks then return false, "already the lowest rank" end
    GuildDemote(guildId, displayName)
    return true, GetFinalGuildRankName(guildId, currentRank + 1), currentRank + 1, GetFinalGuildRankName(guildId, currentRank)
end

-- The ranks you may give someone, as menu entries { label, callback, disabled }; picking one asks for
-- confirmation.
function Actions.RankEntries(guildId, displayName, onDone, demoteNote)
    if not U.IsMember(guildId, displayName) then
        return { { label = string.format(GetString(SI_FURYSGUILDTOOLSET_NAME_IS_NOT_IN_GUILD_ANY_MORE), displayName, U.GuildName(guildId)),
            disabled = true } }
    end
    local currentRank = U.GetMemberRank(guildId, displayName)
    local myRank = U.GetMemberRank(guildId, GetDisplayName()) or 1
    if currentRank and currentRank <= myRank then
        return { { label = string.format(GetString(SI_FURYSGUILDTOOLSET_NAME_IS_AT_OR_ABOVE_YOUR_RANK), displayName), disabled = true } }
    end
    -- Only the ranks you may set are listed: higher ones need the right to promote, lower ones the
    -- right to demote. Their current rank stays in the list, as a marker.
    local canPromote = U.HasPermission(guildId, GUILD_PERMISSION_PROMOTE)
    local canDemote = U.HasPermission(guildId, GUILD_PERMISSION_DEMOTE)
    local entries = {}
    for rankIndex = myRank + 1, GetNumGuildRanks(guildId) do
        local allowed = rankIndex == currentRank or (currentRank ~= nil and rankIndex < currentRank and canPromote)
            or (currentRank ~= nil and rankIndex > currentRank and canDemote)
        if allowed then
            local rankName = GetFinalGuildRankName(guildId, rankIndex)
            local label = rankName
            if rankIndex == currentRank then
                label = string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_CURRENT), label)
            end
            if not DoesGuildRankHavePermission(guildId, rankIndex, GUILD_PERMISSION_BANK_WITHDRAW) then
                label = string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_NO_BANK), label)
            end
            local index = rankIndex
            entries[#entries + 1] = { label = label, disabled = index == currentRank, callback = function()
                if index == currentRank then return end
                Actions.SetRank(guildId, displayName, index, onDone, demoteNote)
            end }
        end
    end
    if #entries == 0 then
        entries[1] = { label = GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_MAY_NOT_PROMOTE_OR), disabled = true }
    end
    return entries
end

-- demoteNote: extra confirm line shown only when this lowers the rank. A promotion has its own (PromotionMail).
-- onDone(rankName, lowered)
function Actions.SetRank(guildId, displayName, rankIndex, onDone, demoteNote)
    if not NeedMember(guildId, displayName) then return end
    local currentRank = U.GetMemberRank(guildId, displayName)
    local promoting = currentRank and rankIndex < currentRank
    if promoting then
        if not Need(guildId, GUILD_PERMISSION_PROMOTE, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_PROMOTE_MEMBERS) then
            return
        end
    elseif not Need(guildId, GUILD_PERMISSION_DEMOTE, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_DEMOTE_MEMBERS) then
        return
    end
    local rankName = GetFinalGuildRankName(guildId, rankIndex)
    local extra = demoteNote
    if promoting then extra = GT.PromotionMail:ConfirmLine(guildId, { displayName }, rankIndex) end
    Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_SET_GUILD_RANK),
        zo_strformat(GetString(SI_FURYSGUILDTOOLSET_SET_S_RANK_IN_FROM_TO), displayName, U.GuildName(guildId),
            currentRank and GetFinalGuildRankName(guildId, currentRank) or "?", rankName)
            .. (extra and ("\n\n" .. extra) or ""),
        function()
            if promoting then GT.PromotionMail:Expect(guildId, displayName, rankIndex) end
            GuildSetRank(guildId, displayName, rankIndex)
            U.Print(GetString(SI_FURYSGUILDTOOLSET_SET_TO_IN), displayName, rankName, U.GuildName(guildId))
            if onDone then onDone(rankName, not promoting) end
        end)
end

function Actions.Blacklist(guildId, displayName, note, silent)
    if not Need(guildId, GUILD_PERMISSION_MANAGE_BLACKLIST, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_MANAGE_THE_BLACKLIST) then
        return false
    end
    note = (note or ""):sub(1, BLACKLIST_NOTE_MAX)
    local result = AddToGuildBlacklistByDisplayName(guildId, displayName, note)
    if result == GUILD_BLACKLIST_RESPONSE_BLACKLIST_SUCCESSFULLY_ADDED then
        if not silent then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_IN), displayName, U.GuildName(guildId))
        end
        GT:GetModule("blacklistby"):NoteOwn(guildId, displayName)   -- Bad Guys "Blacklisted by"
        -- Blacklisting moves someone up from Watch, so their watch entry goes.
        local hoppers = GT:GetModule("hoppers")
        if hoppers.sv and hoppers:GetWatch(displayName) then
            hoppers:RemoveWatch(displayName)
            -- The game's blacklist fills in after the server answers: redraw again so they show as Blacklisted.
            zo_callLater(function() GT.Report:RefreshIfShown() end, 2000)
        end
        return true
    elseif result == GUILD_BLACKLIST_RESPONSE_ALREADY_BLACKLISTED then
        if not silent then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_ALREADY_ON_THE_BLACKLIST), displayName, U.GuildName(guildId))
        end
        return true
    end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_BLACKLIST_IN), displayName, U.GuildName(guildId),
        GetString("SI_GUILDBLACKLISTRESPONSE", result))
    return false
end

-- Adds a line to the end of a member's guild note (their existing note is kept).
-- Asks first and shows the line. Refuses when the note would go over the game's limit.
local GUILD_NOTE_MAX = 254

-- Adds one line to a member's guild note right away, with no dialog (used after an
-- auto-demote). Returns true, or false and the reason. A line already in the note is not
-- added twice, and a note that would go over the game's limit is left as it is.
function Actions.AppendNoteNow(guildId, displayName, line)
    if not U.HasPermission(guildId, GUILD_PERMISSION_NOTE_EDIT) then
        return false, "your rank can't edit member notes"
    end
    local index = GetGuildMemberIndexFromDisplayName(guildId, displayName)
    if not index then return false, "no longer in the guild" end
    local _, current = GetGuildMemberInfo(guildId, index)
    current = current or ""
    if current:find(line, 1, true) then return false, "the note already has this line" end
    local note = (current == "") and line or (current .. "\n" .. line)
    if #note > GUILD_NOTE_MAX then
        return false,
            string.format("their note has %d characters and the line needs %d more (limit %d)", #current, #note - #current, GUILD_NOTE_MAX)
    end
    SetGuildMemberNote(guildId, index, note)
    return true
end

-- Puts a new line in the place of one the addon wrote earlier. False when that line isn't there any
-- more (you changed the note), or when the note would get too long.
function Actions.ReplaceNoteLine(guildId, displayName, oldLine, newLine)
    if not U.HasPermission(guildId, GUILD_PERMISSION_NOTE_EDIT) then return false end
    local index = GetGuildMemberIndexFromDisplayName(guildId, displayName)
    if not index then return false end
    local _, current = GetGuildMemberInfo(guildId, index)
    local from, to = (current or ""):find(oldLine, 1, true)
    if not from or oldLine == newLine then return false end
    local note = current:sub(1, from - 1) .. newLine .. current:sub(to + 1)
    if #note > GUILD_NOTE_MAX then return false end
    SetGuildMemberNote(guildId, index, note)
    return true
end

function Actions.AppendNote(guildId, displayName, line, onDone)
    if not NeedMember(guildId, displayName) then return end
    if not Need(guildId, GUILD_PERMISSION_NOTE_EDIT, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_EDIT_MEMBER_NOTES) then
        return
    end
    local memberIndex = GetGuildMemberIndexFromDisplayName(guildId, displayName)
    local _, oldNote = GetGuildMemberInfo(guildId, memberIndex)
    oldNote = oldNote or ""
    if oldNote:find(line, 1, true) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_S_NOTE_IN_ALREADY_HAS_THIS), displayName, U.GuildName(guildId))
        return
    end
    local newNote = (oldNote == "") and line or (oldNote .. "\n" .. line)
    if #newNote > GUILD_NOTE_MAX then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_S_NOTE_IN_HAS_CHARACTERS_AND),
            displayName, U.GuildName(guildId), #oldNote, #newNote - #oldNote, GUILD_NOTE_MAX)
        return
    end
    Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_ADD_TO_GUILD_NOTE),
        zo_strformat(GetString(SI_FURYSGUILDTOOLSET_ADD_THIS_LINE_TO_S_NOTE), displayName, U.GuildName(guildId))
        .. "\n\n" .. line .. GetString(SI_FURYSGUILDTOOLSET_THEIR_CURRENT_NOTE_IS_KEPT), function()
        -- Look the member up again: the roster can change while the dialog is open.
        local index = GetGuildMemberIndexFromDisplayName(guildId, displayName)
        if not index then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_IN), displayName, U.GuildName(guildId))
            return
        end
        local _, current = GetGuildMemberInfo(guildId, index)
        current = current or ""
        local note = (current == "") and line or (current .. "\n" .. line)
        if #note > GUILD_NOTE_MAX then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_S_NOTE_CHANGED_AND_THE_LINE), displayName)
            return
        end
        SetGuildMemberNote(guildId, index, note)
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ADDED_TO_S_NOTE_IN), displayName, U.GuildName(guildId), line)
        if onDone then onDone() end
    end)
end

I.BLACKLIST_NOTE_MAX, I.Need, I.NeedMember = BLACKLIST_NOTE_MAX, Need, NeedMember
