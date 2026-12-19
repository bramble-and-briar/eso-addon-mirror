--[[
    Aethluna Antiquities Assistant
    Core/Namespace.lua -- 全局命名空间

    ══════════════════════════════════════════════════════════════
    为什么单独一个文件，而且必须是 manifest 里第一个 Lua
    ══════════════════════════════════════════════════════════════

    插件里所有东西都挂在 AethlunaAA 这一个全局表下：

        AethlunaAA.Config            构建期配置（Core/Config.lua）
        AethlunaAA.Strings           本地化字符串（Locales/*.lua）
        AethlunaAA.MergedMapData     云端点位数据（Data/MergedMapData.lua）

    这三个文件都在 Core/Init.lua 之前加载，那时 AethlunaAA 还不存在。
    所以必须有一个最早执行的文件先把表建出来，否则：

        Locales/en.lua  里写 AethlunaAA.Strings = {...}
        → attempt to index global 'AethlunaAA' (a nil value)

    ══════════════════════════════════════════════════════════════
    为什么名字是 AethlunaAA 而不是插件全名
    ══════════════════════════════════════════════════════════════

    全局表名与插件名完全相同时，会和 ESO 的 _G 保护机制冲突
    （详见 Core/Init.lua 的说明）。所以 Lua 侧的命名空间叫 AethlunaAA，
    插件标识（ADDON_NAME）仍然是全名。
--]]

-- 本文件是第一个加载的 Lua 文件，在这里初始化全局命名空间。
-- 后续文件统一用 AethlunaAA = AethlunaAA or {} 兜底。
AethlunaAA = {}

return AethlunaAA
