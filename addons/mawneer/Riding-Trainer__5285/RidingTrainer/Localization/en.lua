-- Every text the addon shows, in English: the fallback for any text a translation misses.
-- Read with NS.Say(key, ...): <<1>> is the first value, <<1[one/many]>> a plural (see zo_strformat).
-- Words that must match the game: docs/translation-terms.md.

RidingTrainer.Text = {
    -- Banner and login alert
    banner = "Riding lesson ready: <<1>>",
    preview = "Riding lesson ready (preview)",
    fromTo = "<<1>> to <<2>>",
    bring = "bring <<1>> (you have <<2>>)",
    alertThis = "Riding lesson ready for this character",
    alertAlso = "Also ready: <<1>>",
    alertOther = "Riding lesson ready on another character",
    alertOthers = "Riding lessons ready on <<1>> other characters",
    comma = ", ", -- between the names of a list
    listEnd = "<<1>> and <<2>>",
    more = "<<1>> more",

    -- Chat
    gold = "<<1>>g",
    trained = "<<1>> <<2>> for <<3>>. <<4>>.",
    lessonsLeft = "<<1>> <<1[lesson/lessons]>> left",
    fullyTrained = "This character is fully trained",
    bankTook = "Took <<1>> from the bank for riding lessons.",
    bankShort = "The rest will need <<1>> more.",
    bankEmpty = "No gold in the bank for riding lessons: <<1>> missing.",
    bankClosed = "The bank closed before giving <<1>> for riding lessons.",

    -- /ridetrain
    character = "<<1>>: <<2>>. <<3>> (<<4>>), <<5>>.",
    readyNow = "ready now",
    trainedToday = "trained today",
    unknown = "<<1>>: not known yet, log in once.",
    charactersDone = "<<1>> <<1[character/characters]>> fully trained.",

    -- Settings. A dropdown shows about 20 characters.
    setFirst = "Train first",
    setFirstTip = "This skill is trained to its maximum before the next one.",
    setSecond = "Train second",
    setSecondTip = "This skill is trained to its maximum before the last one.",
    setGold = "Gold to carry when leaving the bank",
    setGoldTip = "Takes only what the character is missing. Gold is never put into the bank.",
    setGoldAll = "Every lesson left",
    setGoldOne = "One lesson",
    setGoldNone = "Do not carry gold",
    setAlert = "Alert at login",
    setAlertTip = "When you log in, shows in the middle of the screen which characters have a riding lesson ready. The banner is not affected.",
    setBanner = "Show the banner",
    setBannerTip = "The line that stays on screen until the character has trained.",
    setCombat = "Hide the banner in combat",
    setCombatTip = "The banner comes back when the fight is over.",
    setX = "Banner, left to right (%)",
    setXTip = "0 is the left edge of the screen, 50 the middle, 100 the right edge. The banner shows while these settings are open.",
    setY = "Banner, top to bottom (%)",
    setYTip = "0 is the top of the screen, above the compass, 100 the bottom. The banner shows while these settings are open.",
}
