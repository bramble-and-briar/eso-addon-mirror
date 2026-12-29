-- Global namespace shared by every TradeQR file.
-- Loaded first (after the vendored QR encoder), so other files can attach classes to it.
TradeQR = {
    name = "TradeQR",
    savedVariablesName = "TradeQR_SavedVariables",
    savedVariablesVersion = 1,

    -- Payload format version, bump it when the JSON shape changes (the phone app reads it).
    -- v2: "type" field ("sale" | "listing") and listing payloads.
    -- v3: "gid" (numeric guild id) on sales and listings; "uid", "char", "loc" on listings; "trader" payloads.
    payloadVersion = 3,

    -- Queue record kinds. Records saved by 0.2.x have no kind: they are sales.
    RECORD_KIND_SALE = "sale",
    RECORD_KIND_LISTING = "listing",
    RECORD_KIND_TRADER = "trader",

    defaults = {
        -- Only sales where the current account is the seller.
        onlyMySales = true,
        -- Seen event ids are forgotten after this long (keeps SavedVariables small on console).
        seenRetentionSeconds = 30 * 24 * 60 * 60,
        -- "Later" button: how long the screen stays quiet.
        snoozeSeconds = 15 * 60,
        -- The screen opens by itself only after the character has been still (and not busy) this long.
        idleSecondsBeforeAutoShow = 5,
        -- The screen ignores every button for this long after opening, so a button pressed for the game
        -- right when it appears does nothing (and the player has time to notice it).
        inputLockSeconds = 3,
        -- How many records marked as done are kept for "/tradeqr restore".
        recentlyDoneMax = 30,

        -- Switches of the settings panel.
        isPricePanelEnabled = true,
        isAutoShowEnabled = true,
        -- Off for everybody until turned on: it empties and deletes mails.
        isMailCollectEnabled = false,
        -- isQrEnabled has no default on purpose: nil = not decided yet, see QRSwitch.
        pendingSales = {},
        seenEventIds = {},
        -- Last records marked as done, newest last (for "/tradeqr restore").
        recentlyDone = {},
        -- Last sequence number used to build listing ids.
        listingSequence = 0,
    },

    pollIntervalMs = 5 * 60 * 1000,
    -- Every scan re-reads this much history from the local cache (seen ids prevent duplicates), so sales that
    -- reach the client late, or made while the player was away for days, are still found.
    -- Must stay well below seenRetentionSeconds.
    scanWindowSeconds = 14 * 24 * 60 * 60,
    -- Most requests ask the server only for this much, so new sales are never stuck behind a long download;
    -- one request per session covers the whole scan window.
    recentRequestSeconds = 48 * 60 * 60,
    -- "/tradeqr audit": how far back it looks and how many sales it lists without a number.
    auditWindowSeconds = 30 * 24 * 60 * 60,
    auditDefaultLines = 20,
    -- An unfinished (queued) history request is recreated only after this long.
    maxRequestAgeSeconds = 30 * 60,
    -- Prices shown while listing: how far back sales count, and how many events are read per guild at most
    -- (the scan runs when the listing screen opens, so it must stay short even in very busy guilds).
    priceWindowSeconds = 30 * 24 * 60 * 60,
    maxPriceEventsPerGuild = 10000,
    -- Gold of a sale taken from its mail: how far the arrival of the mail may be from the time of the sale, and how
    -- long to wait for the server (opening the mailbox, emptying a mail) and for the mail list after opening.
    maxMailGapSeconds = 60 * 60,
    mailResponseTimeoutMs = 10 * 1000,
    mailListTimeoutMs = 3 * 1000,
    autoShowCheckIntervalMs = 1000,
    -- How often the activity tracker samples movement, mount, combat, interactions.
    activityCheckIntervalMs = 500,
    -- How often the locked screen refreshes its countdown.
    inputLockTickMs = 200,
}
