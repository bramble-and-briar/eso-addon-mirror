local PS = PixelSquad

PS.name = "PixelSquad"
PS.version = "1.5.0"
PS.MAX_MEMBERS = 12

-- Sizes are in "pixels" of the add-on's own art; "size" says how big one of them is on screen.
PS.defaults = {
    x = 40,
    y = 260,
    size = 2,
    snapSize = false,
    nameScale = 1,
    numberScale = 1,
    barWidth = 160,
    barHeight = 20,
    lineHeight = 2,
    rowGap = 2,
    compact = true,
    fillGaps = true,
    perColumn = 6,

    locked = true,
    opacity = 100,
    barBackOpacity = 100,
    hideAt = false,
    showReady = true,
    readyText = "x ULTS READY!",
    readyScale = 1.2,
    readyFrom = 1,
    readyAlign = "center",

    showSelf = true,
    leaderFirst = false,
    hideGameFrames = false,
    showCrown = true,
    crownScale = 1,
    showLines = true,
    showUlts = true,
    showGlow = true,
    glowStyle = "flicker",
    flicker = 50,
    showUlted = true,
    showDied = true,
    showShield = true,
    barShine = true,
    healthText = "value",
    ultText = "percent",
    ultedText = "ULTED!",
    ultedSeconds = 3,
    diedText = "DIED!",
    offlineText = "OFFLINE",
    glide = 150,
    lowHealth = 30,
    rangeFade = 50,

    colors = {
        bar         = { 0.68, 0.30, 0.80, 1 },
        barLow      = { 0.90, 0.16, 0.20, 1 },
        shield      = { 0.50, 0.86, 1, 1 },
        barBack     = { 0.02, 0.01, 0.03, 0.92 },
        barBorder   = { 0.68, 0.30, 0.80, 1 },
        outline     = { 0, 0, 0, 1 },
        healthText  = { 1, 1, 1, 1 },
        magicka     = { 0.24, 0.56, 1, 1 },
        stamina     = { 0.30, 0.86, 0.32, 1 },
        lineBack    = { 0.13, 0.12, 0.16, 1 },
        nameSelf    = { 0.05, 0.95, 0.10, 1 },
        nameLeader  = { 1, 0.90, 0.05, 1 },
        nameOther   = { 1, 1, 1, 1 },
        textOutline = { 0, 0, 0, 1 },
        crownTint   = { 1, 1, 1, 1 },
        ultBorder   = { 0.68, 0.30, 0.80, 1 },
        ultReady    = { 1, 0.84, 0.25, 1 },
        glow        = { 1, 0.78, 0.20, 0.9 },
        ultText     = { 1, 1, 1, 1 },
        readyCount  = { 1, 0.84, 0.25, 1 },
        ulted       = { 1, 0.80, 0.10, 1 },
        ultedFlash  = { 1, 1, 1, 1 },
        died        = { 1, 0.20, 0.22, 1 },
        diedFlash   = { 1, 1, 1, 1 },
        dead        = { 0.90, 0.16, 0.20, 1 },
        offline     = { 0.62, 0.62, 0.62, 1 },
        offlineText = { 0.62, 0.62, 0.62, 1 },
    },
}

-- Order and wording used by the settings menu.
PS.colorGroups = {
    { "Health bar colours", {
        { "bar", "Health bar" }, { "barLow", "Health bar when low" }, { "shield", "Shield" }, { "barBack", "Health bar background" },
        { "barBorder", "Health bar border" }, { "healthText", "Health number colour" }, { "outline", "Outer outline" },
    } },
    { "Magicka and stamina colours", {
        { "magicka", "Magicka line" }, { "stamina", "Stamina line" }, { "lineBack", "Empty part of the lines" },
    } },
    { "Name colours", {
        { "nameSelf", "Your name" }, { "nameLeader", "Leader name" }, { "nameOther", "Everyone else's name" },
        { "textOutline", "Outline of all text" }, { "crownTint", "Crown tint (white keeps its own colours)" },
    } },
    { "Ultimate colours", {
        { "ultBorder", "Ult border while charging" }, { "ultReady", "Ult border when ready" }, { "glow", "Ready glow" },
        { "ultText", "Ult number" }, { "readyCount", "ULTS READY! text" }, { "ulted", "ULTED! text" }, { "ultedFlash", "ULTED! flash" },
    } },
    { "Offline and dead colours", {
        { "died", "DIED! text" }, { "diedFlash", "DIED! flash" }, { "dead", "Bar border when dead" },
        { "offlineText", "OFFLINE text" }, { "offline", "Bar border when offline" },
    } },
}
