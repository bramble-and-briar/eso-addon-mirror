SkillGuard = { name = "SkillGuard", version = "0.1.1" }
local SG = SkillGuard

-- Pure decision function. All times are milliseconds, supplied live by ESO.
-- A timer is not proof that the main skill should be blocked (e.g. Off Balance).
function SG.Decide(state)
    if not state.enabled or state.paused or state.dead or not state.normalBar then
        return false, "inaktiv"
    end
    if not state.protect then return false, "Ausnahme" end
    if not state.timersEnabled then return false, "Fähigkeitstimer ausgeschaltet" end
    if state.transformed then return false, "Proc/Folgefähigkeit freigegeben" end

    local stacks = state.stacks or 0
    local goal = state.stackGoal or 0
    if goal > 0 then
        if stacks >= goal then return false, "Stacks bereit" end
        -- Allow initial activation when no running effect or stacks exist.
        if stacks > 0 or state.remainingMs > state.releaseMs then
            return true, "Stacks noch nicht bereit"
        end
        return false, "Erstaktivierung erlaubt"
    end
    -- Unknown stack skills are allowed rather than accidentally suppressing procs.
    if stacks > 0 then return false, "Stack-Fähigkeit freigegeben" end
    if state.remainingMs > state.releaseMs then return true, "Effekt läuft" end
    return false, "Timer abgelaufen/Freigabefenster"
end
