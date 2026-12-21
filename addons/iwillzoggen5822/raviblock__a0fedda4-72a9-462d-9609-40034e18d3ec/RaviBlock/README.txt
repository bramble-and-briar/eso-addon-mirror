RaviBlock 1.0.0 — Xbox Series X|S
=================================

DE: Ein eigenständiges, passives ESO-HUD-Addon. Markiert aktuell
anvisierte angreifbare Gegner rot am Fadenkreuz. Zeigt Namen,
Lebenspunkte, Blockstatus und den Status der nativen Zielfixierung,
soweit die öffentliche Spiel-API diese Daten liefert. Beim Blocken
zeigt ein Hinweis den zuletzt gesehenen Gegnernamen an, wenn kein
Feind mehr im Visier ist. Der Name ist keine eindeutige Ziel-ID.

EN: Standalone, read-only ESO HUD displaying a red reticle frame
for the current hostile target, health, blocking and native lock
status when available. Last seen name is informational only.

No camera movement, targeting automation, controller emulation,
protected calls, settings overrides or changes to game files.
The red corners are HUD elements, not a 3D character outline.

Configuration: enabled by default; optional chat commands on clients
that support slash commands:
 /raviblock on
 /raviblock off
 /raviblock block       toggle block-only display
 /raviblock details     toggle target information
 /raviblock size 72     range 32-180
 /raviblock opacity 90  range 15-100%
 /raviblock offset 84   range 60-220
 /raviblock reset
Preferences are stored account-wide. No external dependencies.

Upload: extract the ZIP on a supported computer, open the official
ESO Console Add-On Uploader and select the RaviBlock folder as the
add-on source. Provide title, description, platform and other required
metadata in the tool. Use its validation before publishing.
Official instructions:
https://hilfe.elderscrollsonline.com/app/answers/detail/a_id/69630
Console players install through ESO's in-game add-on browser.

Target API: 101051 (Update 51). Verify against the current console client.
Validation: Lua syntax and simulated API tests; no live ESO or Xbox
test and no Bethesda uploader acceptance test. No guarantee of console
compatibility or approval. A controller-native menu is not included.
