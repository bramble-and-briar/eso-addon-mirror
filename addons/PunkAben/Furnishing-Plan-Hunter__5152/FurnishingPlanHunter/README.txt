AI-assisted development
-----------------------
This add-on was developed with AI assistance, including code generation. The author has tested it in ESO but has not independently audited every part of the code.

Source data attribution
----------------------
Parts of the furnishing-plan acquisition data are adapted from UESP's Online:Furnishing Plans (all plans), Update 51.2:
https://en.uesp.net/wiki/Online:Furnishing_Plans/all
UESP content is licensed under the Creative Commons Attribution-ShareAlike 2.5 License (CC BY-SA 2.5):
https://creativecommons.org/licenses/by-sa/2.5/
The UESP-derived plan data in PlanSources.lua is redistributed under CC BY-SA 2.5. This notice applies to the UESP-derived data only; other source notes cite their references in the add-on.

Furnishing Plan Hunter 0.8.1-alpha

What it does
------------
Shows furnishing plans that one selected crafter has not learned. Learned plans are filtered out. Entries are grouped by plan type, and the same database can serve different players by selecting a different crafter.

Install
-------
1. Install LibCharacterKnowledge, LibFurnitureCatalogue, and LibAddonMenu-2.0.
2. Copy the FurnishingPlanHunter folder into your ESO AddOns folder.
3. In game, open Settings > Add-ons > Furnishing Plan Hunter and choose a crafter.
4. Open the list with /fph. Use the scrollbar to move through the plans.
5. Use "Coverage audit: all plans" to display the full plan catalogue regardless
   of what the selected crafter knows. The source count shows how many plans
   have source data and how many still need it.
6. Click anywhere across a plan row to expand its full source text and evidence
   reference. Click the row again to collapse it. For a plan without a source, use Google.
7. Click "Only plans without source" to filter the catalogue down to plans
   without a verified source. The plan-type counts update to match this view.

Source coverage in this version
-------------------------------
The addon matches actual furnishing plan names against source notes from the UESP
Furnishing Plans list (Update 51.2). It includes notes for 2,150 furnishing names,
with exact document, folio, vendor-sale, and direct-purchase details where UESP
records them. When a plan comes from a Furnisher's Document or Folio, the expanded
source also shows its voucher price and required achievement from UESP's document
list. Curated plan sources and supported style-level sources fill additional gaps.
This version adds verified or carefully qualified source notes for 29 plans shown
in the supplied screenshots, including Glenumbra Update 50 drops, common stolen or
looted plans, Dark Elf Legerdemain plans, Murkmire and Solstice drops, the High Seas
event reward source, and the guards' pickpocket drop for Completed Bounty. The
Cleated Ramp note identifies it as upcoming Update 52 PTS content, not currently
farmable on live. Common Counter, Island Stall and both Common Firepit plans remain
uncovered because their current plan sources could not be verified reliably.
Rows without a dependable source remain marked as uncovered; the addon does not
infer a plan source from the finished furnishing. Click a plan row to expand its
full source text and evidence reference.
The list includes plan items only. It does not list the furniture produced by a plan.
