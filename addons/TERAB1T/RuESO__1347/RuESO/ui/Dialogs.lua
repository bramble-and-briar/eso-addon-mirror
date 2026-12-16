--[[
    Dialog offering to update the names database.
]]

local RuESO = RuESO

local Dialogs = {}
RuESO.Dialogs = Dialogs

local UPDATE_DIALOG = "RUESO_UPDATE_DATABASE"

local UPDATE_TITLE = "Требуется обновление базы"
local UPDATE_TEXT = "\n\n\n|ac|t256:256:RuESO/Textures/logo.dds|t\n\n\n\n\n|alБаза оригинальных названий устарела. Обновление займет не больше нескольких минут, и игра может ненадолго зависать в процессе. Если вы не хотите обновлять базу сейчас, в дальнейшем это можно будет сделать в меню:\nESC -> Настройки -> Дополнения (или Модификации) -> RuESO\n\nВ том же разделе вы сможете изменить настройки. Сейчас модификация позволяет отображать оригинальные названия локаций, имена персонажей, информацию о предметах (названия, зачарования, особенности и наборы) и названия способностей."

function Dialogs:Initialize()
    ZO_Dialogs_RegisterCustomDialog(UPDATE_DIALOG, {
        canQueue = true,
        onlyQueueOnce = true,
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = UPDATE_TITLE },
        mainText = { text = UPDATE_TEXT },
        buttons = {
            {
                keybind = "DIALOG_PRIMARY",
                text = "Обновить базу",
                callback = function()
                    RuESO.Database:Start()
                end,
                clickSound = SOUNDS.DIALOG_ACCEPT,
            },
            {
                keybind = "DIALOG_NEGATIVE",
                text = "Отмена",
                callback = function()
                    RuESO.sv.IsUpdateNeeded = false
                end,
                clickSound = SOUNDS.DIALOG_DECLINE,
            },
        },
    })
end

function Dialogs:ShowUpdatePrompt()
    ZO_Dialogs_ShowPlatformDialog(UPDATE_DIALOG)
end
