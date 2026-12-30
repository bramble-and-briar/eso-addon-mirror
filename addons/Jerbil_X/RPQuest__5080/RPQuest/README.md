# RPQuest

[![Build](https://github.com/JerbilX/RPQuests/actions/workflows/ci.yml/badge.svg)](https://github.com/JerbilX/RPQuests/actions/workflows/ci.yml)
![Version](https://img.shields.io/badge/version-2.5.0-blue)
![ESO API](https://img.shields.io/badge/ESO%20API-101051%20%7C%20101052-orange)
![Dependencies](https://img.shields.io/badge/dependencies-none-brightgreen)
![Languages](https://img.shields.io/badge/i18n-EN%20%7C%20DE%20%7C%20ES%20%7C%20FR%20%7C%20JP%20%7C%20RU%20%7C%20ZH-informational)
[![License: GPL v3](https://img.shields.io/badge/license-GPLv3-blue)](LICENSE)
[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/Q7W02BAKN7)

**English** | [Español](README.es.md)

A native, **zero-dependency** add-on for **The Elder Scrolls Online** (`APIVersion: 101051 101052`) that lets you create, play, complete, and share **custom Roleplay quests** directly inside ESO's native UI.

---

## Overview & Manuals

- **Journal & Roles:** Native **RPQuests** tab in the Quest Journal (`J`) with 6 sections (`Showcase`, `Quests`, `Pending`, `Preparing`, `Sent`, `Completed`), Quest Master / Player workflows, and an interactive 3-part Daggerfall **Showcase** (individual acceptance, auto-open parchment, reset, and edit-copy warning) — [Journal & Roles Manual](docs/manuals/journal-and-roles.md)
- **Quest Creation:** Capture NPC or player duel targets under your reticle, configure location radii, and place hidden sequential discovery points (with optional unlockable parchments) — plus a unified **Flow** editor tab listing discoveries, dialogues, and targets in order with `Up`/`Down` reordering and step-guided multi-map `[M]` preview — [Quest Creation Manual](docs/manuals/quest-creation.md)
- **Dialogues & Parchments:** Inject custom lines, unlockable parchments, and Stage 4 Vampire `Feed` alternatives into up to 4 native NPCs, and present briefings with objective checklists and `MISSION COMPLETE` sections in 11 `LORE_READER` parchment styles — [Dialogues & Parchments Manual](docs/manuals/dialogues-and-parchments.md)
- **Mail & Co-op:** Automatic 1-to-1 in-game mail delivery (`RPQP`, `RPQC1`), world profile compatibility sync (`RPQW1`), and 2–4 player co-op sharing (by group or `@Account`) with a first-encounter 60m tether and 15s countdown — [Mail & Co-op Manual](docs/manuals/mail-and-coop.md)
- **Map, Stealth & Controls:** Spoiler-free map layers, amber compass glow, `Undetected` stealth rules, keybinds, installation, and project development — [Map, Stealth & Controls Manual](docs/manuals/map-stealth-and-controls.md)

---

## Requirements & Quick Install

- **Game Version:** The Elder Scrolls Online (`APIVersion: 101051 101052`) · **External Libraries:** None (`Zero-Dependency`) · **SavedVariables:** `RPQuest_SavedVariables`
- **Supported Languages:** `en`, `de`, `es`, `fr`, `jp`, `ru`, `zh`
- **Install:** Extract `RPQuest/` into your ESO `live/AddOns/` folder (so `RPQuest/RPQuest.txt` is directly inside) and enable it in the **Add-Ons** menu. See [Map, Stealth & Controls](docs/manuals/map-stealth-and-controls.md#installation) for OS paths.

---

## AI Disclosure & Credits

- **Author:** [JerbilX](https://github.com/JerbilX)
- **AI Assistance Disclosure:** AI coding assistants were used during development to assist with Lua code drafting, refactoring, localization, documentation, and unit test scaffolding. All feature design, architecture decisions, in-game testing, and final code reviews were directed and verified by the author.
- **Support:** [![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/Q7W02BAKN7)
