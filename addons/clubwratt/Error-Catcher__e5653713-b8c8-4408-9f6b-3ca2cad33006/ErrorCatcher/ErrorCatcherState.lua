-- ErrorCatcherState.lua: Pure data initialization
local State = {}

---@return ErrorCatcherScan
function State.CreateScan()
    return {
        running = false,
        done = false,
        force = false,
        globalsRead = false,
        functions = {},
        members = {},
        tableNames = {},
        tables = {},
        next = 1,
        ownMB = 0,
    }
end

---What is known of the saved variables on disk: begun anew when the reading starts.
---@return ErrorCatcherDiskState
function State.CreateDisk()
    return {
        last = nil,
        live = false,
        seen = 0,
        quiet = 0,
        loading = true,
        left = false,
        arrivedClock = nil,
        lines = 0,
    }
end

---@return ErrorCatcherState
function State.Create()
    return {
        savedVars = {
            watchNames = {},
            lineDigests = {},
        },
        trustApi = false,
        following = {},
        checkedCallbacks = setmetatable({}, { __mode = "k" }),
        poolConfirmed = false,
        loggedKeys = {},
        loggedCount = 0,
        hooks = {},
        hooksSummarized = false,
        tableNames = setmetatable({}, { __mode = "k" }),
        scan = State.CreateScan(),
        load = {
            after = {},
            previous = nil,
            enabled = nil,
            pending = {},
            watched = {},
            following = false,
            groups = {},
            listNumber = {},
            early = {},
            previousOrder = nil,
        },
        memory = {
            startClock = 0,
            atFileScope = nil,
            heapAtFileScope = nil,
            loadPool = nil,
            loadHeap = nil,
            byHeap = false,
            byAddon = {},
            worldSeen = false,
            sample = {},
            ring = { values = {}, next = 1 },
            rangeFull = false,
            mark = { high = 0, used = nil, age = 0, pinsBuilt = 0 },
            lines = 0,
            noticed = {},
        },
        frame = {
            budget = nil,
            atFileScope = nil,
            atLoad = nil,
            lastLoad = nil,
            readLast = nil,
            readPool = nil,
            lineFloor = 200,
            loadFrameRead = false,
            loadFrame = nil,
            loadFrameOwed = false,
            byAddon = {},
            stats = { count = 0, sum = 0, high = 0, highAge = 0, slow = 0 },
            lines = 0,
            written = 0,
            limit = 0,
            loadWritten = false,
            arrivalWritten = false,
        },
        stall = {
            readClock = nil,
            readLast = nil,
            lastMs = nil,
            playFromMs = nil,
            run = nil,
            runStartMs = nil,
            runEndMs = nil,
            kept = false,
            noted = false,
            before = nil,
            lines = 0,
        },
        disk = State.CreateDisk(),
        ledger = {
            started = false,
            place = nil,
            lastPlace = nil,
            spanPool = nil,
            spanHeap = nil,
            spanClock = nil,
            arriving = false,
            activatedClock = nil,
            places = {},
            window = {},
            counts = {},
            labels = {},
            mark = { pool = nil, heap = nil, clock = 0, hooks = 0, dialogs = 0, errors = 0, pins = 0 },
            lines = 0,
            listings = 0,
            listedPool = nil,
            shownBy = {},
        },
        session = {
            record = nil,
            arrival = nil,
            lastNote = nil,
            sceneClock = nil,
            sceneName = nil,
            saveAskedAt = nil,
            saveCallFailed = false,
            saveStartedAt = nil,
            slowSaves = 0,
            saveErrors = 0,
            forceDisabled = "",
            installLines = 0,
        },
        controls = {
            running = false,
            force = false,
            frames = 0,
            total = 0,
            written = nil,
        },
        store = {
            visit = nil,
            visits = 0,
        },
        wrappedBeforeLoad = {},
        hookersByFn = {},
        lastDialogShow = nil,
        counters = {
            errors = 0,
            dialogs = 0,
            hooks = 0,
            untrustedButtons = 0,
        },
    }
end

ErrorCatcher.State = State
