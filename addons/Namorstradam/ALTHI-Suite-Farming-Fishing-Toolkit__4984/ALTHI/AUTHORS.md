# Authors / Credits

Private 2.1.72 (2026-12-01): native inventory header/search geometry checked against https://github.com/esoui/esoui/blob/live/esoui/ingame/inventory/inventory.xml ; ButtonControl font colors and Control anchor signatures rechecked against https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt (API 101051). Layout and tooltip changes are original ALTHI work using existing own-sale receipts, no third-party code or assets added. No completed ESO visual test claimed.

Private 2.1.71 (2026-12-01): native ApplySort, sortFn, ChangeSort and ZO_SortHeaderGroup HeaderForKey/SelectHeaderByKey checked against https://github.com/esoui/esoui/blob/live/esoui/ingame/inventory/inventory.lua and https://github.com/esoui/esoui/blob/live/esoui/libraries/zo_sortheadergroup/zo_sortheadergroup.lua . Installed ATT sort extensions read only as background; current native sortFn behavior verified independently. No third-party implementation copied.

Private 2.1.70 (2026-12-01): native ZO_PostHookHandler and OnEffectivelyShown verified against https://github.com/esoui/esoui/blob/live/esoui/libraries/utility/zo_hook.lua and https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt . Uses native hook composition; no external implementation bundled.

Private 2.1.69 pricing follow-up (2026-12-01): native API 101051 trader-event fields rechecked against https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt . Installed ArkadiusTradeToolsSalesInventoryExtensions.lua was read only to identify the competing MarketValue overlay; no implementation copied and no external settings edited. Shared pricing and forward-only confirmation reuse ALTHI's existing optional integrations. Roman confirmed the earlier ATT overlay disappears when its inventory display is disabled; the new two-line rendering and live confirmation still need an ESO test.

Wooden sign volume experiment (2026-11-30): original ALTHI face assembly and bounded control pooling, using the previously credited original signwood DDS. No new or third-party texture/model files. Native TextureControl SetTextureCoords/Set3DLocalDimensions and Control 3D origin/orientation APIs verified against https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt (API101051). UV sampling and face geometry are original ALTHI code; no HarvestMap/HarvestPins implementation copied. No independent human code audit or completed ESO test implied.

Build-menu artwork (2026-11-30): seven original cutout sprites generated/edited with the built-in OpenAI image generator under Roman's direction: weathered wooden sign, stone cairn arrow, double wooden sign, upright slate arrow, and matching fish/chest/loot-pouch plaques. No HarvestMap/HarvestPins textures or external meshes copied. PNG originals, complete prompts and visual QA are retained in the development project under Design/Wegmarken_2.1.58, outside the runtime package. Cropping/padding/size conversion and DXT5 alpha encoding via Pillow13.0.0. Original ALTHI rendering uses documented native 3D UI texture APIs; this does not add physical objects or live resource detection. Native crafting-tab icon is referenced from ESO, not bundled.

Integrated capture presentation (2026-11-30): original child-control layout in the existing survey HUD. Native Control GetAnchor (including its validity return), parent controls and dimension APIs checked against current ESOUI API101051 documentation: https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt . No new external artwork or UI implementation bundled.

Automatic survey capture (2026-11-30): original ALTHI batching over the existing validated survey receipts, with native loot-close/player-transition events and EventManager update callbacks. No external survey automation code copied. The merchant-check prototype is withdrawn; the earlier credits remain as development history.

Personal yield-check follow-up (2026-11-30): original passive offer comparison reuses ALTHI's existing stored survey summary, without new external price data or borrowed scanner code. The previous TTC-only experiment is superseded in this private build.

Alchemy price-check prototype (2026-11-30): original ALTHI implementation using the native trading-house response events and item data, cross-checked against https://github.com/esoui/esoui/blob/live/esoui/ingame/tradinghouse/tradinghouse_shared.lua . Optional TTC GetPriceInfo/SuggestedPrice API as documented by Tamriel Trade Centre on ESOUI. No third-party scanner implementation copied or bundled.

ESOUI maintenance 2026-11-30: review feedback from Baertram informed the optional-manifest/native-API/event-filter cleanup. Existing ALTHI artwork encoded as DXT5 with alpha using Pillow 13.0.0; no new external artwork added. Native API references remain credited below.

**Althi & Roman (@namorstradam & @bakaroobanzai)**

Althi is the name used for the OpenAI ChatGPT/Codex assistant supporting Roman with programming, documentation and translation drafts. Roman directs development and tests the addon in ESO.

Item names, quality colors, icons, currency textures and localized trait names are read from the ESO client; game assets are not bundled in this archive. ESO and third-party addon names identify their respective products.

Optional integrations: LibAddonMenu-2.0, Awesome Guild Store, Tamriel Trade Centre, Arkadius' Trade Tools Master Merchant and LibHistoire. No copies of these libraries/addons are included or required as a group.

Data/provenance references: MATERIALQUELLEN.md and KATALOG_QUELLEN.md. Material tables were assembled from documented IDs and client APIs; external source snapshots and tools remain in the development project, outside the public archive. Farming Party Plus, by DeviousCode, was an inspiration/development reference; no Farming Party Plus code is included and it is not a dependency.

Material information was cross-checked against UESP, CraftStore (Rhyono), LibLazyCrafting (Dolgubon), HarvestMap and ESO-Hub. Their published material/recipe IDs and source information informed the data tables; source URLs and limits are documented in KATALOG_QUELLEN.md and MATERIALQUELLEN.md. Native ESO UI/API references guided integration. These acknowledgements do not claim ownership of third-party data or assets.

Original ALTHI permissions are stated in LICENSE.txt, following Roman's chosen restrictions. Those restrictions do not apply to third-party material or grant rights Roman does not hold.

Fishing module: public ESO fishing/inventory/crafting APIs; Votan’s Fisherman bait-index, water-label and common-fish-ID data were consulted as factual references. Votan’s Fish Fillet was reviewed for its public user-facing workflow and supported native API calls. No third-party program logic is copied or bundled; neither addon is a dependency. Fishing container IDs were cross-checked with ESO-Hub. See README.md and KNOWN_ISSUES.md.

The small fishing-hook texture in art/fishing_hook.dds is an original ALTHI asset, reproducible using tools/build_fishing_icon.py in the development project. Native fish and inventory icons are referenced from ESO, not bundled.

Gold module: native ESO API 101051 documentation (https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt), checked 2026-10-29 for currency events, character roster and guild purchase context. Original accounting implementation; no external gold-addon implementation copied.

Gold sale-mail follow-up: Awesome Guild Store by sirinsidiator was consulted read-only for native sold-mail subject labels and the existing mailAugmentationData record fields. Optional ALTHI integration reads a matching existing mail-ID association; no AGS implementation is copied or bundled. Native currency/mail/guild-history APIs are used by original ALTHI code. Native references: https://github.com/esoui/esoui/blob/live/esoui/ingame/mail/mailinbox_shared.lua and ESOUIDocumentation.txt.

Optional gold-history integration uses LibHistoire by sirinsidiator through its documented v2 API. No library implementation is included. Library API/stop semantics and native history-range interfaces guided original ALTHI attribution logic; missing/ambiguous history is not treated as a proven sale identity.

Gold overview follow-up (2026-10-30): original account/character presentation and bounded dated trade summaries using existing LibHistoire scalar event fields and native time/currency APIs. No third-party implementation copied.

Suite follow-up (2026-10-30): original settings-only historical import through LibHistoire v2 StartIteratingTimeRange; native GetGuildKioskCycleTimes, GetTradingHousePostPriceInfo and trader-event tax fields checked against API101051. Awesome Guild Store MailInvoice was consulted read-only to confirm that event tax is the guild-bank share, separate from the remaining house cut. Native ESO inventory, bank-service, character, chat-settings and mail icons are referenced, not bundled. No external implementation copied.

Profession circle: original ALTHI asset, reproducible with tools/build_profession_ring.py. Profession textures are referenced from ESO, not bundled. Native asset paths were checked against ESO/ESOUI references and existing item metadata; no external addon implementation copied. Public camera-mode, movement and indexed character APIs checked against native API101051 documentation.

Survey-stock follow-up: BeamMeUp (DeadSoon, Gamer1986PAN, Baertram) TeleporterGlobals and Dolgubon's Lazy Writ Crafter (Dolgubon / Joseph Heinzle) SlashCommands/LootHandler were consulted read-only for factual item IDs (six tradable survey envelopes and six Auridon survey references). Original ALTHI classification uses native localized item metadata; no third-party survey implementation or full mapping database is copied or bundled. Native jewelry craft-bag and survey-scroll texture paths checked against BeamMeUp / Awesome Guild Store references; ESO assets remain referenced only. Native API101051 documentation checked on 2026-10-30.

Test.12 visibility icons are original ALTHI assets, reproducible with tools/build_visibility_icons.py. Native inventoryslot.lua was consulted for normal item use versus required combination confirmation; original ALTHI click handler uses the documented protected API without replacing native functions. Native icon for the unidentified report comes from its ESO item metadata.

Survey implementation: native API101051 label measuring and protected-item cooldown/use interfaces plus inventoryslot.lua were checked again. Dolgubon's Lazy Writ Crafter LootHandler.lua was consulted read-only to confirm existing outside-combat container usage through CallSecureProtected. No implementation copied; original ALTHI bounded series waits for native inventory results, preserves confirmations and provides stop/timeout guards.

Survey implementation: ESO native mailinbox_shared.lua, keyboard mail inbox/main menu and ingamescenemanager.lua guided original mail access and persistent HUD behavior. BeamMeUp (DeadSoon, Gamer1986PAN, Baertram) core/List.lua and TeleporterChecker.lua consulted read-only for native roster/jump API usage; no implementation, retry logic, data table or graphics copied. Native wayshrine texture path checked against the ESOUI Client Textures/DDS List (thread 648). No additional dependency. Native API101051 documentation rechecked 2026-10-31.

Survey implementation: native API101051, mappin.lua and ingamedialogs.lua consulted for unlocked wayshrine enumeration and RECALL_CONFIRM handoff, live costs and native confirmation keys. Original ALTHI combined profession/zone UI and bounded multi-profession opening; no third-party implementation copied. ESO jewelry service-pin asset referenced, not bundled; path checked against BeamMeUp TeleporterGlobals.

Survey implementation: native ESO itemfilterutils.lua asset paths, worldmap.lua map manager, generic zo_dialog.lua and API101051 item-refinement/currency interfaces consulted. Original shared tooltip, folding survey HUD, presentation-only material mapping and revalidated cost-confirmation implementation. No external implementation or native graphic files bundled. Diminished Aetherial Dust is observed through native item metadata (ID120078), not a fabricated catalog entry.

Survey implementation: original event-aware survey caches, UTF-8-safe numbered-zone normalization, region status/position persistence and guild separators. Native API101051 zone and fast-travel-network events checked. Local call-count tests do not claim actual game performance measurements. No third-party implementation copied.


Refining observation: native ESO UI/API documentation for PrepareDeconstructMessage, AddItemToDeconstructMessage, SecurePostHook, craft events and last-crafting-result queries. Native extraction flow consulted for API semantics; no third-party addon implementation copied.
https://github.com/esoui/esoui/blob/live/esoui/ingame/crafting/smithingextraction_shared.lua
https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt


Private resource cartography (2026-11-02): LibMapPins, by Garkin, AssemblerManiac, Ayantir, Fyrakin, Sensi and Sharlikran, is an optional external integration (not bundled). Its author documentation and installed Examples.lua/API declarations informed AddPinType/CreatePin/RefreshPins and tooltip API usage. ESO API101051 GetNormalizedWorldPosition/GetCurrentMapZoneIndex and LibGPS MapAdapter/Measurement were consulted read-only to verify current-map world-coordinate conversion; no LibGPS dependency or implementation is included. HarvestMap's Defaults.lua was consulted read-only for the native ESO crafting POI texture path; no HarvestMap textures or dataset are used. All pin icons reference native ESO item/POI textures, not bundled artwork. The ALTHI renderer, observation storage and settings are original project code.
https://www.esoui.com/downloads/info563-LibMapPins.html
https://www.esoui.com/downloads/info1399-VotansMinimap.html


Private fishing bite notification (2026-11-04): Votan's Fisherman by votan (author page and installed SlotUpdate/Notify source) was consulted read-only for the indirect one-selected-bait-decrease principle, delayed alert and menu suppression. Original ALTHI integration uses its existing SampleBait/interaction observation and a separate hook/text notice with native ESO sound. No third-party runtime code or images bundled; no automated casting/reeling. Existing ALTHI fishing_hook.dds is reused. Native GetGuildKioskCycleTimes and the existing bounded travel/currency interfaces are reused for previous-week boundaries and area-header travel.
https://www.esoui.com/downloads/info918-VotansFisherman.html


Private map filters/material info (2026-11-26): LibMapPins AddPinFilter/SetEnabled author documentation and native ESO SecurePostHook/TooltipControl APIs were consulted. Separate native pin registrations and original ALTHI keyboard tooltip augmentation; no third-party implementation bundled. HarvestMap NodeDetection localization read-only confirmed factual ordinary wood-node labels (Rubinesche / Ruby Ash Wood); no location dataset imported. Native divider texture referenced from ESO tooltip source.

Private world-arrow prototype: native 3D API signatures checked against ESOUI live ESOUIDocumentation.txt (https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt). Existing local ALTHISurveyProbe and installed QuickMarker were consulted for coordinate/render concepts; no QuickMarker code or assets copied. Arrow texture UI-WorldMapPlayerPip.dds belongs to ESO/ZeniMax and is referenced from the game installation.

Private 2.1.38 world-arrow artwork: stone and wood textures generated specifically for ALTHI using OpenAI image generation, then converted to 512px RGBA DDS with alpha preserved. These are custom AI-generated artwork, not native ESO art or HarvestMap assets.

2.1.39 artwork revision: generated with OpenAI image generation using Roman’s earlier AI concept image as style reference; weathered timber and separated rough stones. Source alpha preserved during proportional 512px DDS preparation.

Private 2.1.44 diary book presentation: native ESO GetBookMediumInfo/BOOK_MEDIUM_YELLOWED_PAPER artwork and metrics, referenced from the installed game, not copied as ALTHI artwork. API and usage verified against ESOUI live ESOUIDocumentation.txt and native esoui/ingame/lorereader/lorereader.lua on 28 November 2026. Sources: https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt and https://github.com/esoui/esoui/blob/live/esoui/ingame/lorereader/lorereader.lua. Independent ALTHI controls do not replace the native reader.

2.1.45 presentation uses the existing ALTHI profession icon paths (native ESO art) and native quest_book_001.dds as the diary header button. LabelControl SetStyleColor and top-level/Escape routing were checked against ESOUI live ESOUIDocumentation.txt and esoui/ingame/scenes/ingamescenemanager.lua. No external add-on code or artwork copied.

Private diary font/close integration references: native ESO GetBookMediumFontInfo and LabelControl GetFontSize in https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt ; native book font usage in https://github.com/esoui/esoui/blob/live/esoui/ingame/lorereader/lorereader.lua ; native UI-mode close entry points in https://github.com/esoui/esoui/blob/live/esoui/ingame/scenes/ingamescenemanager.lua . No external font files are bundled.

Single-survey capture reuses ALTHI interaction provenance and native ESO EVENT_LOOT_RECEIVED / WindowManager controls documented at https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt . Ochre source/name correction verified against Roman’s recorded in-game node observation; no user data bundled.

Survey tooltip extension: native TooltipControl SetTradingHouseItem/SetTradingHouseListing and GetTradingHouseSearchResultItemLink/GetTradingHouseListingItemLink verified in https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt . Uses ZO_PreHook/ZO_PostHook for native userdata controls.

Private 2.1.60: original ALTHI wooden textures reused for bounded multi-face shells. Native Control.SetAutoRectClipChildren and camera UI-mode signatures checked against ESOUI live API 101051 documentation on 30 November 2026: https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt . No external models or new third-party artwork bundled.

Private 2.1.64 contact patch: original mathematical radial alpha falloff generated specifically for ALTHI, saved as a 128px DXT5 texture and visually inspected after decoding. No external shadow texture, imported mesh or game artwork copied. Native 3D controls remain the previously documented ESO API; this is a painted ground-plane effect, not engine shadow casting.

Private 2.1.68 inventory prototype: native API101051 GetGuildHistoryTraderEventInfo itemLink/quantity/price fields, Control/Label hooks, native ZO_InventorySlot_DiscoverSlotActionsFromActionList and ZO_InventorySlotActions:AddSlotAction, ZO_ScrollList_RefreshVisible and SharedChatSystem.StartTextEntry/TextEntry.InsertText were checked against current ESOUI source/documentation. Sources: https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt ; https://github.com/esoui/esoui/blob/live/esoui/ingame/inventory/inventoryslot.lua ; https://github.com/esoui/esoui/blob/live/esoui/ingame/inventory/inventoryslotactions.lua ; https://github.com/esoui/esoui/blob/live/esoui/libraries/zo_templates/scrolltemplates.lua ; https://github.com/esoui/esoui/blob/live/esoui/ingame/chatsystem/sharedchatsystem.lua . Installed ShowTTCPrice inventory price-column hooks, installed LibCustomMenu/native action-hook integration, LibHistoire info fields and TTC chat insertion were read-only references for integration concepts; no third-party implementation bundled or settings edited. Existing ALTHI optional TTC/ATT/MM price calls reused conceptually with exact item links and separate own-sale priority. No new mandatory dependency or copied art.


2.1.73 references: native ESO UI sources (esoui/esoui, live API 101051), including inventory action creation, SecurePostHook, original game-menu keybindings navigation and map pin textures; LibAddonMenu submenu descriptors and LibMapPins filter/texture documentation were consulted. These libraries remain optional integrations. The survey gold-ring DDS is original procedural artwork generated for ALTHI, compressed as DXT5. No independent human code audit is claimed.

2.1.74: original procedural dark/gold survey plaque replaces the earlier ring; native profession artwork remains referenced from ESO. Native map pin texture layering checked in esoui/esoui live mappin.lua (SetData).

2.1.76: native esoui/esoui live inventoryslot.lua, inventoryslotactions.lua and zo_contextmenus.lua consulted for separating context-menu display from the shared primary-action object. Existing third-party hook locations inspected read-only for diagnosis; no third-party changes or code copied.

2.1.77: native esoui/esoui live inventory.lua (SetupInventoryItemRow, ApplySort) and itemslotactioncontroller.lua consulted to trace slot binding, list commits and native primary-action creation.

2.1.78: LibCustomMenu by votan (credits also list sirinsidiator; thanks to Baertram and circonian). Its documented control-pool separation and AddCustomMenuItem API are used for ALTHI menus. Library installed separately, not copied or bundled. Source: https://www.esoui.com/downloads/info1146-libcustommenu.htm

2.1.79: documented LibCustomMenu:RegisterContextMenu registration and installed library extension phases consulted; own price action uses AddCustomMenuItem before native menu display.
