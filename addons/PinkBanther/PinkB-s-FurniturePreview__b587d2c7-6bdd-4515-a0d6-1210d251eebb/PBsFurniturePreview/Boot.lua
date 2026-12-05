-- PB's FurniturePreview: the first file in the manifest. It depends on nothing, so that "the game did not run the
-- files" and "the files ran but start-up failed" can be told apart (PB's other add-ons do the same).
--
-- Every file marks itself on its LAST line (A.MARK("File")), so a file that stopped half way is not counted. The
-- slash command is registered right here, at file load, before EVENT_ADD_ON_LOADED: it answers even if everything
-- after this file failed, and says which files ran.
PBS_FURNITURE_PREVIEW = PBS_FURNITURE_PREVIEW or {}
local A = PBS_FURNITURE_PREVIEW

A.name = "PBsFurniturePreview"
A.slash = "/pbfurniturepreview"
A.shortSlash = "/pbfp"
A.fileOrder = {}

function A.MARK(file)
	A.fileOrder[#A.fileOrder + 1] = file
end

function A:Say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then
		CHAT_SYSTEM:AddMessage(text)
	elseif d then
		d(text)
	end
end

local function command(text)
	if A.started and A.Command then
		A:Command(text)
	else
		A:Say(string.format("PBsFurniturePreview: start-up has not run. Files that ran: %s. Last error: %s", table.concat(A.fileOrder, ", "), tostring(A.startError or "-")))
	end
end
SLASH_COMMANDS[A.slash] = command
SLASH_COMMANDS[A.shortSlash] = command

A.MARK("Boot")
