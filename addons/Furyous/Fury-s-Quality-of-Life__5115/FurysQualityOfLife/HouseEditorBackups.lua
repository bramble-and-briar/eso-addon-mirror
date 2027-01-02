-- Fury's Quality of Life - House editor, Backups tab: save where everything stands, put it back later.

local QOL = FurysQualityOfLife
local HE = QOL.HE
local U = HE.UI
local Text = GetString
local S = QOL.SV
local Btn, Label, Num, Row, YesNo = U.Btn, U.Label, U.Num, U.Row, U.YesNo

local NAME = U.NAME

-- Backups tab
local function BackupText(b)
    local e = b.entry
    local name = b.auto and Text(SI_FURYSQUALITYOFLIFE_HE_AUTO) or e.name
    return zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_BACKUP_LINE), name, QOL.Theme.DateTime(e.t), e.n)
end

local function FillBackups()
    local T = QOL.Theme
    local tab = U.win.tabs.backups
    local list = HE.Backups()
    local choices = {}
    for i, b in ipairs(list) do choices[i] = { id = i, label = BackupText(b) } end
    if #choices == 0 then choices[1] = { id = 0, label = Text(SI_FURYSQUALITYOFLIFE_HE_NO_BACKUPS) } end
    if not tab.pick or tab.pick > #list then tab.pick = #list > 0 and 1 or 0 end
    tab.list = list
    T.SetDrop(tab.drop, { choices = choices, value = tab.pick, tip = Text(SI_FURYSQUALITYOFLIFE_HE_PICK_BACKUP_TIP),
        onPick = function(v) tab.pick = v; FillBackups() end })
    T.SetDrop(tab.bags, { choices = YesNo(), value = S().heRestoreBags ~= false, tip = Text(SI_FURYSQUALITYOFLIFE_HE_R_USE_BAGS_TIP),
        onPick = function(v) S().heRestoreBags = v; FillBackups() end })
end

local function Picked()
    local tab = U.win.tabs.backups
    return tab.list and tab.list[tab.pick]
end

local function SaveBackup()
    local tab = U.win.tabs.backups
    local name = zo_strtrim(tab.name:GetText())
    if name == "" then name = QOL.Theme.DateTime(GetTimeStamp()) end
    local entry = HE.SaveBackup(name)
    if entry then U.Status(zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_SAVED), entry.n)) end
    tab.name:SetText("")
    tab.pick = 1
    FillBackups()
end

-- What a restore will do, for the question before it.
local function RestoreText(b, plan)
    local lines = { zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_RESTORE_ASK), BackupText(b)), "",
        zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_R_BACK), plan.back) }
    if plan.again > 0 then
        lines[#lines + 1] = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_R_AGAIN), plan.again)
    end
    if plan.fromBags > 0 then
        lines[#lines + 1] = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_R_BAGS), plan.fromBags)
    end
    if plan.lost > 0 then
        lines[#lines + 1] = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_R_SKIPPED), plan.lost)
    end
    if plan.lostNames ~= "" then
        lines[#lines + 1] = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_R_NOWHERE), plan.lostNames)
    end
    return table.concat(lines, "\n")
end

local function AskRestore()
    local b = Picked()
    if not b then return end
    local plan = HE.RestorePlan(b.entry, S().heRestoreBags ~= false)
    QOL.Theme.Confirm(Text(SI_FURYSQUALITYOFLIFE_HE_RESTORE), RestoreText(b, plan),
        Text(SI_FURYSQUALITYOFLIFE_HE_RESTORE), function() U.Start(plan.moves, true) end)
end

local function AskDelete()
    local b = Picked()
    if not b then return end
    QOL.Theme.Confirm(Text(SI_FURYSQUALITYOFLIFE_HE_DELETE), zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_DELETE_ASK), BackupText(b)),
        Text(SI_FURYSQUALITYOFLIFE_HE_DELETE), function() HE.DeleteBackup(b.entry); FillBackups() end)
end

function U.makers.backups(tab)
    local T = QOL.Theme
    local p = tab.control
    U.WideLabel(NAME .. "BakIntro", p, 0, T.FONT_BODY, T.SUB, Text(SI_FURYSQUALITYOFLIFE_HE_BACKUPS_INTRO))
    tab.name = Num(NAME .. "BakName", p, 220, Text(SI_FURYSQUALITYOFLIFE_HE_BACKUP_NAME_TIP))
    tab.name:SetMaxInputChars(40)
    local save = Btn(NAME .. "BakSave", p, Text(SI_FURYSQUALITYOFLIFE_HE_SAVE), Text(SI_FURYSQUALITYOFLIFE_HE_SAVE_TIP), SaveBackup)
    Row(p, 0, 120, save, tab.name)
    tab.drop = T.DropDown(NAME .. "BakDrop", p)
    tab.drop:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 170)
    local restore = Btn(NAME .. "BakRestore", p, Text(SI_FURYSQUALITYOFLIFE_HE_RESTORE),
        Text(SI_FURYSQUALITYOFLIFE_HE_RESTORE_TIP), AskRestore)
    local delete = Btn(NAME .. "BakDelete", p, Text(SI_FURYSQUALITYOFLIFE_HE_DELETE), Text(SI_FURYSQUALITYOFLIFE_HE_DELETE_TIP), AskDelete)
    Row(p, 0, 210, restore, delete)
    local bagsLabel = Label(NAME .. "BakBagsL", p, T.FONT_BODY, T.SUB, Text(SI_FURYSQUALITYOFLIFE_HE_R_USE_BAGS))
    tab.bags = T.DropDown(NAME .. "BakBags", p)
    Row(p, 0, 254, bagsLabel, tab.bags)
    tab.Fill = FillBackups
end
