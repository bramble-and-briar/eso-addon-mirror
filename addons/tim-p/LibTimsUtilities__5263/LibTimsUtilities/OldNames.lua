-- Old names, kept for now for addons made for version 1.1.0 or older. New code uses the groups.
-- Temporary: they go in the first release after QuestBlocker has been released with the new names.
-- Each old name is the same function as the new one. New functions get no old name.
local lib = LibTimsUtilities

lib.UserMessage = lib.Messages.UserMessage
lib.UserError = lib.Messages.UserError
lib.UserWarning = lib.Messages.UserWarning
lib.DebugMessage = lib.Messages.DebugMessage
lib.ShowAlertLarge = lib.Messages.ShowAlertLarge
lib.ShowAlertMedium = lib.Messages.ShowAlertMedium
lib.ShowAlertSmall = lib.Messages.ShowAlertSmall
lib.BeginMessageCapture = lib.Messages.BeginMessageCapture
lib.EndMessageCapture = lib.Messages.EndMessageCapture
lib.GetRateLimitHitCount = lib.Messages.GetRateLimitHitCount

lib.FormatTime = lib.Text.FormatTime
lib.FormatBigNumber = lib.Text.FormatBigNumber
lib.EscapeEsoMarkup = lib.Text.EscapeEsoMarkup
lib.UnCamelCase = lib.Text.UnCamelCase

lib.Intersects = lib.Geometry.Intersects
lib.Clamp = lib.Geometry.Clamp
