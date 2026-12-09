-- Main: the add-on's last file, and nothing but what must come last. No module is started here: each layer starts
-- itself by hearing "add-on loaded" and "saved ready" in the order its files load, so a new module never edits
-- this file. What must come last is the word that every file has run, which checks every flow's steps.
local GM = GuildMarket
local Loop = GM.Loop

Loop.FilesLoaded()
