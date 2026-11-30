---@meta SnipersFriendTypes
-- SnipersFriendTypes.lua: Centralized type definitions for SnipersFriend

---@class SnipersFriend
---@field name string
---@field displayName string
---@field version string
---@field savedVarsName string
---@field savedVarsVersion number
---@field state SnipersFriendState|nil
---@field State? SnipersFriendStateModule
---@field ReticleUtils? SnipersFriendReticleUtils
---@field ReticleActions? SnipersFriendReticleActions
---@field CameraUtils? SnipersFriendCameraUtils
---@field CameraActions? SnipersFriendCameraActions
---@field SettingsUtils? SnipersFriendSettingsUtils
---@field SettingsActions? SnipersFriendSettingsActions
---@field SlashUtils? SnipersFriendSlashUtils
---@field SlashActions? SnipersFriendSlashActions

---@class SnipersFriendRGBA
---@field r number
---@field g number
---@field b number
---@field a number

---@class SnipersFriendReticleSettings
---@field enabled boolean           Replace the native crosshair with the dot
---@field style string              Key into SnipersFriendReticleUtils.STYLES
---@field size number               Dot control size in UI units (px at 1x scale)
---@field color SnipersFriendRGBA   Base tint
---@field hostileColor SnipersFriendRGBA Tint while aiming at an attackable target
---@field hostileTint boolean       Recolor on hostile target
---@field hitFlash boolean          Flash red on impactful hit (mirrors native behaviour)
---@field offsetY number            Vertical nudge of the dot (px)

---@class SnipersFriendCameraSettings
---@field applyOnLoad boolean       Push the stored camera values to the game on every load
---@field synced boolean            False until the first snapshot of the engine's values has been taken
---@field heightLimitsMigrated boolean|nil
---@field sensitivityX number       Gamepad look sensitivity X (native slider 0.65..1.05)
---@field sensitivityY number       Gamepad look sensitivity Y
---@field sensitivityFirstPersonX number
---@field sensitivityFirstPersonY number
---@field syncFirstPerson boolean   Use third person values for first person as well
---@field distance number           Third person camera zoom distance (weapons out)
---@field distanceSheathed number   Third person camera zoom distance (weapons sheathed)
---@field distanceSiege number      Siege camera zoom distance
---@field syncDistances boolean     Keep both weapon states on one distance
---@field lockDistance boolean      Periodically re-push the zoom distance so stick zoom can't drift it
---@field height number             Third person vertical offset (native -0.3..0.5)
---@field horizontalOffset number   Third person horizontal offset (native -1..1)
---@field fov number                Third person field of view (native 35..65)
---@field unlockNativeSliders boolean Widen the ranges of the game's own camera sliders
---@field limits SnipersFriendCameraLimits

---@class SnipersFriendCameraLimits  Bounds applied to the native Settings > Camera sliders
---@field sensitivityMax number
---@field distanceMax number
---@field heightMin number
---@field heightMax number
---@field offsetMax number
---@field fovMin number
---@field fovMax number

---@class SnipersFriendSavedVars
---@field reticle SnipersFriendReticleSettings
---@field camera SnipersFriendCameraSettings
---@field groundTarget nil  Removed in 0.9.0; cleared on load
---@field aimLine nil       Removed in 0.9.0; cleared on load
---@field debug boolean

---@class SnipersFriendState
---@field savedVars SnipersFriendSavedVars
---@field dotControl TextureControl|nil
---@field nativeReticle TextureControl|nil
---@field nativeReticleAlpha number|nil
---@field hitTimeline AnimationTimeline|nil
---@field hitAnimation AnimationObjectColor|nil
---@field hooksInstalled boolean
---@field isHostile boolean
---@field lockTimerRegistered boolean
---@field settingsPanel any|nil
---@field nativeRanges table<string, {min: number, max: number}>
---@field canQueryHostile boolean
---@field distanceInjected boolean

---@class SnipersFriendStateModule
---@field Create fun(): SnipersFriendState
---@field Defaults fun(): SnipersFriendSavedVars

---@class SnipersFriendReticleStyle
---@field label string
---@field texture string

---@class SnipersFriendReticleUtils
---@field STYLES table<string, SnipersFriendReticleStyle>
---@field STYLE_ORDER string[]
---@field GetStyle fun(key: string): SnipersFriendReticleStyle
---@field StyleItems fun(): {name: string, data: string}[]
---@field StyleKeyFromLabel fun(label: string): string|nil
---@field Clamp fun(v: number, lo: number, hi: number): number
---@field UnpackColor fun(c: SnipersFriendRGBA): number, number, number, number

---@class SnipersFriendReticleActions
---@field Initialize fun(): boolean
---@field Apply fun()
---@field SetEnabled fun(enabled: boolean)
---@field RefreshStyle fun()
---@field RefreshColor fun()
---@field OnNativeHiddenUpdate fun()
---@field OnImpactfulHit fun()
---@field OnReticleUpdate fun()

---@class SnipersFriendCameraUtils
---@field CVARS table<string, string>
---@field NATIVE table<string, {min: number, max: number}>
---@field LIMIT_RANGES table<string, {min: number, max: number, step: number}>
---@field RANGES table<string, {min: number, max: number, step: number, default: number}>
---@field API_NAMES string[]
---@field FormatCVar fun(v: number): string
---@field ReadCVarNumber fun(name: string): number|nil
---@field Clamp fun(v: number, lo: number, hi: number): number
---@field CanSetSetting fun(): boolean
---@field CanSetCVar fun(): boolean
---@field SetSettingIsProtected fun(): boolean
---@field IsCallable fun(name: string): boolean
---@field IsProtected fun(name: string): boolean
---@field NativeSliderKey fun(system: number, settingId: number): string
---@field BuildSliderOverrides fun(limits: SnipersFriendCameraLimits): {system: number, settingId: number, min: number, max: number}[]
---@field BuildInjectedCameraEntries fun(limits: SnipersFriendCameraLimits): table<number, table>
---@field BuildInjectedGamepadRows fun(): {panel: number, system: number, settingId: number}[]
---@field ProbeApi fun(): string[]

---@class SnipersFriendCameraActions
---@field ApplyAll fun()
---@field ApplySensitivity fun(): boolean
---@field ApplyDistance fun(): boolean
---@field ApplyHeight fun(): boolean
---@field ApplyHorizontalOffset fun(): boolean
---@field ApplyFov fun(): boolean
---@field SnapshotFromEngine fun(): boolean
---@field PushValues fun()
---@field OnPlayerActivated fun()
---@field OnPlayerDeactivated fun()
---@field OnOptionsClosed fun()
---@field InjectDistanceSettings fun(): number
---@field ApplySliderLimits fun()
---@field UnlockNativeSliders fun()
---@field RestoreNativeSliders fun()
---@field UpdateDistanceLock fun()
---@field ReadBackStatus fun(): string[]

---@class SnipersFriendSettingsUtils
---@field SliderParams fun(label: string, tooltip: string|nil, range: {min: number, max: number, step: number}, fmt: string, getFn: fun(): number, setFn: fun(v: number)): table

---@class SnipersFriendSettingsActions
---@field Initialize fun(): boolean

---@class SnipersFriendSlashUtils
---@field ParseCommand fun(args: string|nil): string, string
---@field SplitWords fun(s: string): string[]
---@field Log fun(fmt: string, ...: any)
---@field Debug fun(fmt: string, ...: any)

---@class SnipersFriendSlashActions
---@field HandleCommand fun(args: string)
