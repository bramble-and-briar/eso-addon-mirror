local ME = AllinOne
local Lib = LibUser562

--------------------------------------------------
-- Whats New
--------------------------------------------------
local function Message()
    return "Xbox: " .. Lib.CONTACT.xbox .. "\nDiscord: " .. Lib.CONTACT.discord .. " (the period is part of the name)"
end

ME.whatsNew = {
    version = ME.version,
    heading = "What's New",
    message = Message,
    onlyConfirm = true,
}
