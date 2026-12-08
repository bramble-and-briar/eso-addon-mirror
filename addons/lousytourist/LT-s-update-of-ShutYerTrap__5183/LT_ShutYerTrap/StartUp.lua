SYT = SYT or {}
local SYT = SYT

SYT.name = "LT_ShutYerTrap"
SYT.version = "38"

SYT.Chatter = {}

SYT.DropDown = {}
SYT.CurrentChoice = 1

SYT.UnmuteNPC_DropDown = {}
SYT.UnmuteNPC_CurrentChoice = nil

SYT.UnmuteDialogue_DropDown = {}
SYT.UnmuteDialogue_CurrentChoice = nil

SYT.Volume = GetSetting(SETTING_TYPE_AUDIO, AUDIO_SETTING_VO_VOLUME)

SYT.Debug = false
