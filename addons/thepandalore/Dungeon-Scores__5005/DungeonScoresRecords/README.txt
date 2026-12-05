Dungeon Scores Records 0.5.15-data (optional PC beta)
===================================================

INSTALL
Extract the DungeonScoresRecords folder directly into:
    Documents/Elder Scrolls Online/live/AddOns/

The bundled Records.lua and Delivery.lua start empty. They show captured
community records and local submission status after the separately installed
companion runs. Reload the ESO UI to see later file updates in-game.
Dungeon Scores continues to score locally without this folder.

PACKAGE CONTENTS
DungeonScoresRecords.txt is the ESO manifest for this optional data addon.
Records.lua and Delivery.lua contain data tables read by Dungeon Scores when
ESO loads this addon. They do not initialize gameplay or need an
EVENT_ADD_ON_LOADED handler. The companion replaces both data files after a
sync; keeping them in this separate addon lets local scoring work when
community records are not installed.

Companion/DungeonScoresCompanion.dll is the optional desktop application.
Its .deps.json and .runtimeconfig.json files tell .NET how to run that DLL;
DungeonScoresCompanion.example.json is a path-only configuration example.
Companion/Source contains the complete C# source and project file used to
build the DLL. Companion/PRIVACY.txt describes its file and network access.

Companion/Install-DungeonScores-* scripts perform the one-time, per-user
installation and startup setup. Companion/Open-Controls-* scripts reopen
the local control panel. Companion/Advanced contains optional manual sync,
startup enable, and startup disable scripts for Windows, macOS, and Linux.
None of these scripts runs when ESO loads the addon or when the ZIP is
extracted. The user must run the chosen operating-system launcher.

AI-assisted development was reviewed and is maintained by @thepandalore.
The companion control-panel concept was inspired by Tamriel Trade Centre
by cyxui; no Tamriel Trade Centre code or assets are bundled.

To enable record refresh and manual score sending, open Companion inside this
folder and run the installer matching your operating system:
    Windows: Install-DungeonScores-Windows.cmd
    macOS:   Install-DungeonScores-macOS.command
    Linux:   Install-DungeonScores-Linux.sh

The free Microsoft .NET 8 runtime is required. Installing or loading an ESO
addon cannot start a desktop program; run this installer once yourself.
The installer opens local Companion controls in your browser. To reopen them,
run the matching Open-Controls file in Companion. Start and Stop control the
current watcher, "Start at login" controls future sign-ins, and Sync processes
the most recently saved ESO data.
Afterward, press Send selected score in ESO for each score you choose to
publish. ESO must save its addon data before the companion can send it;
logout, quit, or /reloadui performs that save.

Companion/README.txt explains setup and startup controls. Companion/PRIVACY.txt
details local file access, public account names, and correction requests.
Complete C# source is in Companion/Source.

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media
Inc. or its affiliates. The Elder Scrolls® and related logos are registered
trademarks or trademarks of ZeniMax Media Inc. in the United States and/or
other countries. All rights reserved.
