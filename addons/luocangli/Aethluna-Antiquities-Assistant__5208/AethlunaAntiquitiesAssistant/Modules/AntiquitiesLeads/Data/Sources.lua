--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/Data/Sources.lua -- 线索来源读取

    线索来源文本在 Locales/en.lua 和 Locales/zh.lua 的 LEADS_SOURCES
    嵌套表里，以古物 ID 为 key。

    每个 ID 对应的就是一条完整来源文本，界面直接显示，不再拼接区域名。
    这里只负责按当前客户端语言读取，并在当前语言缺少该 ID 时退回英文。
    表里没有的 ID 返回 nil，界面显示「线索来源：暂未收录」。
--]]

local Addon = AethlunaAA
local M = Addon.Modules.AntiquitiesLeads

local Sources = {}
M.RegisterModule("sources", Sources)

local Utils = Addon.Core.utils

local function GetLanguageSources(lang)
    local all = Addon.Strings
    local langTable = all and all[lang]
    return langTable and langTable.LEADS_SOURCES or nil
end

--- 按当前客户端语言取来源文本；当前语言没有该 ID 时退回英文。
---
--- @param id number 古物 ID
--- @return string|nil
function Sources.Get(id)
    if type(id) ~= "number" then return nil end

    local sources = GetLanguageSources(Utils.GetLanguage())
    local text = sources and sources[id]
    if text ~= nil then return text end

    local english = GetLanguageSources("en")
    return english and english[id] or nil
end
