local ArcanumGuildHall = _G['ArcanumGuildHall']
local res = ArcanumGuildHallMediaRes
local zo_strformat = zo_strformat

function ArcanumGuildHall:ToggleChangelog(visible)
    ArcanumGuildHall_Changelog:SetHidden(not visible)

    if visible then
        ArcanumGuildHall_Changelog:BringWindowToTop()
    end
end

local function initializeChangelogWindow(self)
    ArcanumGuildHall_Changelog:SetHandler("OnMoveStop", function()
        self.db.changelogX = zo_floor(ArcanumGuildHall_Changelog:GetLeft())
        self.db.changelogY = zo_floor(ArcanumGuildHall_Changelog:GetTop())
    end)

    if self.db.changelogX ~= nil and self.db.changelogY ~= nil then
        ArcanumGuildHall_Changelog:ClearAnchors()
        ArcanumGuildHall_Changelog:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, self.db.changelogX, self.db.changelogY)
    end

    self:CreateGuideHelp(ArcanumGuildHall_Changelog, ArcanumGuildHall_Changelog_Close, "START_UPDATES")
end

function ArcanumGuildHall:ChangelogScreen()
    initializeChangelogWindow(self)

    local messages = self.GetDefaultLocaleString("changelog_message") or {}
    local changelog = table.concat(messages, "\n")

    local replacements = {
        ["%[%*%]"] = "|t12:12:esoui/art/miscellaneous/bullet.dds|t",
        ["%[%+%]"] = "|t12:12:esoui/art/miscellaneous/spinnerplus_up.dds|t",
        ["%[%-%]"] = "|t12:12:esoui/art/miscellaneous/spinnerminus_up.dds|t",
        ["%[%=%]"] = "|t12:12:esoui/art/miscellaneous/check.dds|t",
    }

    for pattern, replacement in pairs(replacements) do
        changelog = string.gsub(changelog, pattern, replacement)
    end

    ArcanumGuildHall_Changelog_Title:SetText(res.IconAA .. " " .. zo_strformat(self.GetDefaultLocaleString("CHANGELOG_TITLE"), self.addonName))
    ArcanumGuildHall_Changelog_About:SetText(zo_strformat(self.GetDefaultLocaleString("CHANGELOG_FROM"), self.version, self.author))
    ArcanumGuildHall_Changelog_Text:SetText(changelog)

    if not self.db.showChangelog then
        return
    end

    self:ToggleChangelog(self.db.welcomeVersion ~= self.version)
    self.db.welcomeVersion = self.version
end