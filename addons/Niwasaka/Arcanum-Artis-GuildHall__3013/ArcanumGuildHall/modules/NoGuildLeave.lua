local ArcanumGuildHall = _G["ArcanumGuildHall"]

function ArcanumGuildHall:CheckNoGuildLeave()
    local leaveKeybind = GUILD_HOME.keybindStripDescriptor[1]

    if not self.originalGuildLeaveVisible then
        self.originalGuildLeaveVisible = leaveKeybind.visible
    end

    leaveKeybind.visible = function(...)
        if not self.originalGuildLeaveVisible(...) then
            return false
        end

        if self.db.noGuildLeave == 1 and GUILD_HOME.guildId == self.guildId then
            return false
        elseif self.db.noGuildLeave == 2 then
            return false
        end

        return true
    end
end

function ArcanumGuildHall:InitializeNoGuildLeave()
    ZO_PreHook(GUILD_HOME, "RefreshAll", function()
        self:CheckNoGuildLeave()
    end)
end