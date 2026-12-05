-- AlchemySurveyRerollerTypes.lua: annotations only

---@class AlchemySurveyRerollerNode       a harvest node (from a compass pin)
---@field control userdata                the engine's compass pin control
---@field x number|nil                    world metres (raw world cm / 100), horizontal axis 1; nil until located
---@field z number|nil                    horizontal axis 2
---@field samplesX number[]               while locating
---@field samplesZ number[]
---@field name string|nil                 node key once the compass centre has read it ("columbine"; NodeUtils.Parse)
---@field rich boolean|nil                the name carried a survey prefix ("Lush Columbine"): a survey node
---@field removed boolean|nil             the engine took the pin away
---@field outsider boolean|nil            stands at a survey site without being one of its nodes (set by Survey)
---@field addX number                     where the player stood when the engine handed the pin over
---@field addZ number
---@field addMs number                    frame time of that

---@class AlchemySurveyRerollerSite       a survey site met, remembered per zone
---@field x number                        centre, world metres
---@field z number
---@field h number|nil                    the player's height where the site's height was last taken...
---@field hd number|nil                   ...and how far from the centre that was, metres
---@field anchors { x: number, z: number, h: number|nil, m: number|nil }[]|nil   the places its nodes stand on (six at most): where the dots are drawn; h once the player has stood there; m the distance the place was read from (1000: a first place by the game's distance; nil: by the pin's scale)
---@field r number|nil                    a node this close to the centre is one of the site's (nil = Survey.SITE_M)
---@field n integer|nil                   the most survey nodes read there at once; the centre and r come from that set
---@field rich boolean|nil                a survey prefix was read there: a node named without one is not the site's
---@field cluster boolean|nil             found as a cluster: its nodes stand together
---@field manual boolean|nil              set with SITE HERE
---@field item integer|nil                item id of the survey report that spawns this site's nodes, once known
---@field plants boolean|nil              its survey nodes are alchemy reagents (true) or something else (false)

---@class AlchemySurveyRerollerReport     a stack of survey reports in the bag
---@field id integer                      item id
---@field name string
---@field count integer

---@class AlchemySurveyRerollerYield      how many items one node gave, over the nodes harvested
---@field n integer
---@field sum integer
---@field min integer
---@field max integer

---@class AlchemySurveyRerollerColor
---@field r number
---@field g number
---@field b number
---@field a number

---@class AlchemySurveyRerollerSettings
---@field enabled boolean
---@field alertAt integer                 announce when this many wanted nodes stand at the site
---@field wanted table<string, boolean>   node key -> true: the plants worth keeping a set for
---@field wantedColor AlchemySurveyRerollerColor   dots of wanted plants, and the text that says enough of them stand there
---@field unreadColor AlchemySurveyRerollerColor   dot of a node whose name is not read yet
---@field otherColor AlchemySurveyRerollerColor    dot of a node read as something not wanted
---@field emptyColor AlchemySurveyRerollerColor    the one dot on a site with no node
---@field rerollColor AlchemySurveyRerollerColor   the text that says too few wanted plants stand there
---@field showValue boolean               the gold line under the tally (needs TSC Price Fetcher)
---@field needReport boolean              look for a site only while a survey report is in the bag
---@field dotSizeCm integer               apparent size of a dot 10 m away
---@field outline boolean                 black ring behind each dot
---@field log boolean                     site events into LibConsoleLogger's buffer (never chat)
---@field debug boolean                   every pin, sample and name into LibConsoleLogger's buffer

---@class AlchemySurveyRerollerSavedVars
---@field settings AlchemySurveyRerollerSettings
---@field sites table<integer, AlchemySurveyRerollerSite[]>     per zone id
---@field links table<string, string>                            node key -> link of the item it gives (seen in loot)
---@field yields table<string, AlchemySurveyRerollerYield>       node key -> what one node gave
---@field totals { sites: integer, items: integer, gold: number } everything looted at survey sites
---@field zoneGold table<integer, { gold: number, sites: integer, t: integer }>   per zone id: the running total, and when a set was last looted there (os seconds)
---@field settingsVersion integer|nil                            which defaults the saved settings were last brought to

---@class AlchemySurveyRerollerState
---@field savedVars AlchemySurveyRerollerSavedVars
