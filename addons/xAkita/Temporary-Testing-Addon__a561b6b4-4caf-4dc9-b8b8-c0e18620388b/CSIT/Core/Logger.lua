-- Opt-in debug logger. Output is controlled by the saved Debug Mode setting.

CSIT = CSIT or {}
CSIT.Logger = CSIT.Logger or {}

function CSIT.Logger.Debug(message)
    if not CSIT.Settings or not CSIT.Settings.IsDebugEnabled()
        or type(d) ~= "function" then
        return
    end

    d(string.format("[CSIT] %s", tostring(message)))
end
