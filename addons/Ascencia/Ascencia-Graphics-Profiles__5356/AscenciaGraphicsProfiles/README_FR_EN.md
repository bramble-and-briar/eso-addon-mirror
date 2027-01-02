# Ascencia Graphics Profiles — 0.3.0 release candidate
**AI disclosure:** this addon was developed with AI assistance, with local/offline tests and manual client validation of the graphics-profile engine.

## English
ESO PC (Update 51 / API 101051), keyboard chat. Save named profiles of exposed graphics settings and switch manually, outside combat. No dependencies, network requests, background loops, automatic switching, chat spam on startup, automatic UI reload or FPS boost claims. Up to 23 core settings plus 2 optional settings (25 total when supported by the client).

### Install
Close ESO normally first. Extract the single **AscenciaGraphicsProfiles** folder into `Documents/Elder Scrolls Online/live/AddOns`; avoid a double folder. Enable the addon in ESO's Add-Ons menu. If upgrading from v0.2, replace only the addon folder. **Keep the SavedVariables folder and its AscenciaGraphicsProfiles.lua file** (global table AscenciaGraphicsProfilesSaved); named profiles use the same schema. The preferences are account-wide on this installation, not synchronized to other PCs. Old experimental halo preferences are ignored. The game writes SavedVariables on a normal logout/exit or UI reload.

### Commands (alias /ascenciagfx)
- `/agfx status` — report available/readable settings.
- `/agfx save Quality` — save current supported settings under a new name (up to 30 profiles).
- `/agfx list`, `/agfx diff Quality` — list profiles, preview differences without changing settings.
- `/agfx load Quality` — apply settings outside combat with Settings closed and verify values in the client.
- `/agfx replace Quality` — explicitly overwrite an existing profile.
- `/agfx rename Quality -> Normal` / `/agfx delete Normal` — rename/delete a profile without modifying graphics.
- `/agfx undo` — restore the previous load's touched values; keep optional extras enabled when undoing an extras load.
- `/agfx extra on|off|status` — optionally include SDR gamma (75–150) and classic AA (Off / FXAA / TAA) only when compatible. Default off. Disabling extras does not revert graphics values.
- `/agfx reloadui` — explicit optional UI reload, outside combat.
Use the full /ascenciagfx alias if another addon already claims /agfx.

Core settings cover textures, subsampling, shadows, screen-space/planar reflections, view distance, ambient occlusion, particle count/distance, occlusion culling (Windows), clutter, depth of field, character resolution, bloom, distortion, god rays, VSync, background FPS limit/toggle and own/friendly/enemy/ally effects. Unsupported/unreadable settings are skipped. Not all options are necessarily effective if the corresponding engine feature is disabled. The addon does not alter FSR, DLSS/DLAA/NVAA, HDR, resolution, screen/monitor mode, render threading, global Quality preset or UI scale. Console and gamepad mode are not validated.

**Loading caveat:** the addon calls ESO's existing ApplySettings once per changed batch. Changing a renderer option (e.g. shadows) may cause a native loading screen that can last several minutes; unchanged settings cause no apply call. Confirm values via Settings > Video. /agfx diff is read-only. Readback is an API-value check, not a validation of visual appearance or measured FPS.

### Validation status
The v0.2 graphics engine used here was tested in the live PC EU client on 31 Dec 2026: 23/23 standard settings and 25/25 with compatible optional settings were saved and restored/matched in client readback; actual changes were made to shadows, view distance, SDR gamma and FXAA/TAA, and the original settings were restored. ESO's own Video panel confirmed restored gamma and FXAA. A normal client exit wrote the saved profiles to disk. The v0.3 candidate is deliberately stripped of the experimental cursor halo; it has been tested offline, but has not yet been installed or reloaded in the live game, and profile readback after a fresh login is to be verified before claiming full in-client persistence. No FPS improvement guarantee.

## Français
ESO PC (mise à jour 51 / API 101051), commandes de chat clavier. Enregistre jusqu'à 30 profils graphiques : 23 réglages principaux, plus 2 options compatibles au choix. Sans dépendance, requête Internet, boucle de fond, changement automatique ni rechargement automatique de l'interface. Aucun gain de FPS garanti.

### Installation
Quitter ESO normalement. Extraire uniquement le dossier **AscenciaGraphicsProfiles** dans `Documents/Elder Scrolls Online/live/AddOns`, sans dossier double. Activer l'addon. Pour remplacer la bêta 0.2, remplacer uniquement son dossier d'addon. **Conserver le dossier SavedVariables et son fichier AscenciaGraphicsProfiles.lua** (table globale AscenciaGraphicsProfilesSaved). Les profils utilisent le même format, restent locaux au compte sur cette installation, et ne sont pas synchronisés avec d'autres PC. Les préférences expérimentales du halo sont ignorées.

### Utilisation (/ascenciagfx si /agfx est déjà utilisé)
- /agfx status : état des réglages lisibles.
- /agfx save Qualite : enregistrer ; /agfx list : lister.
- /agfx diff Qualite : comparer sans modification.
- /agfx load Qualite : charger, hors combat et menu Paramètres fermé ; vérifier les valeurs.
- /agfx replace Qualite : remplacer explicitement.
- /agfx rename Qualite -> Normal : renommer ; /agfx delete Normal : supprimer le profil uniquement.
- /agfx undo : rétablir les valeurs modifiées par le chargement précédent ; laisser les extras actifs si leur restauration est souhaitée.
- /agfx extra on|off|status : gamma SDR (75–150) et anticrénelage classique (aucun/FXAA/TAA), seulement si compatibles. Désactivés par défaut. Les désactiver ne rétablit pas les réglages graphiques précédents.
- /agfx reloadui : rechargement facultatif explicite, hors combat.

Les options avancées d'affichage (FSR, DLSS/DLAA/NVAA, HDR, résolution, écran/moniteur, threads de rendu, préréglage Qualité, échelle d'interface) restent exclues ; console et mode manette non validés. Un chargement peut utiliser le bouton Appliquer natif d'ESO et provoquer un écran de chargement long, notamment avec les ombres. Aucun rechargement si les valeurs sont déjà identiques. Les comparaisons de valeurs ne sont pas des mesures de FPS.

### État des tests
31 décembre 2026, client PC EU, moteur graphique v0.2 : 23/23 réglages standards puis 25/25 avec extras lus, sauvegardés et rétablis/confirmés par le client. Changements réels vérifiés sur les ombres, la distance d'affichage, le gamma SDR et l'anticrénelage FXAA/TAA. Retour aux valeurs initiales et contrôle du gamma et du FXAA dans le panneau vidéo. Fermeture normale : profils écrits sur disque. La candidate 0.3 retire le halo de curseur expérimental ; elle est testée hors jeu, pas encore installée dans le client, et la relecture des profils au prochain vrai lancement reste à confirmer. Aucun résultat de performance revendiqué.

### References / Sources
Original addon by Ascencia, implementation developed with AI assistance and manual client tests. Public technical references: ESO stock UI/API sources as mirrored by the ESOUI community (https://github.com/esoui/esoui), the stock video options panel and keyboard Apply button. This addon uses exposed ESO functions; it does not redistribute ESO source or assets. Update 51 API 101051 reference: https://www.esoui.com/forums/showthread.php?p=55165 .
