# Threat Meter — Specification

## Purpose
Show live, target-specific threat for the local player, group members and accessible pets in WoW Forever. A compact, draggable companion panel; not a replacement or exact visual copy of Blizzard's damage meter.

## First playable
- Hostile NPC target, or enemy target of a friendly selected unit.
- Player and accessible party/raid members and pets, deduplicated.
- Rank by readable native raw threat. Bars represent relative threat versus the highest readable participant, not percentage of aggro threshold.
- Show the native scaled percentage to pulling aggro; mark the current aggro holder only when the API confirms it. Highlight non-tank rows at configurable thresholds (defaults 80% and 95%) of the pull threshold.
- Retain the full readable sorted ranking; default seven visible rows, adjustable 3–20 by resizing. Scroll only on overflow and pin own readable row and single confirmed visible aggro holder when the list overflows. No threat data is not zero; information from restricted units is omitted and partial data is labeled.
- Refresh at most twice a second while visible, with immediate updates on target, group, world and combat changes. No collection while hidden.
- Native Settings > AddOns > Threat Meter. Show/hide and optional combat-only mode; save position and settings per character.
- Slash commands /threatmeter show, hide, toggle, float, reset, options, status.
- No automation, no shared DB, no dependencies.

## v0.1.1 — native menu integration
- Use the tagged `MENU_DAMAGE_METER_WINDOW_TRACKED_TYPE` menu with `Menu.ModifyMenu` to append Threat > Show docked / Show floating / Hide. Supported menu entry only: no replacement of Blizzard's DamageMeterType enum, private session data, metering handlers or original UI.
- Dock the addon-owned panel next to the selected native session window by reading its public geometry; keep the addon anchored to UIParent. Prefer below and choose above/beside when necessary. If geometry/window is unavailable, retain the floating fallback and resume docking when it returns.
- Keep the existing floating behavior (drag undocks), native visibility/combat-only preferences and slash commands. Save dimensions and dock preference per character; existing values are preserved.
- Class colors/icons when accessible, with aggro/near-threshold colors on the percentage field.
- Cache complete snapshots and reuse visible rows; scroll without additional API queries. No separate raid window or historical data.

## v0.1.2 — combat awareness
- Track Target (default), Focus, or Assigned tank through native AddOns settings and slash commands. Resolve hostile NPC or friendly unit's enemy; never change focus, selections, or casts. Follow one readable designated main tank, otherwise one assigned tank; if multiple assignments exist, focus an assigned tank to disambiguate. No fallback to a different source.
- Safe, feature-detected calls to UnitGroupRolesAssigned, GetPartyAssignment and UnitGUID. Secret results are never used to infer roles, compare enemies or compute threat. Reset scroll when tracked identity changes where readable.
- Optional pet filter for the displayed ranking only. Retain the single confirmed pet aggro holder in the header; hidden pets have no row and do not affect displayed rank/bar scaling.
- Orange/red configurable warning thresholds in five-percent increments, default 80%/95%, using native scaled values only. Keep at least a five-point gap; adjusting one may move the other. Visual warning markers; no sounds or automated actions.
- Pin self and single confirmed visible aggro holder when overflowing without duplicates; all other readable entries remain reachable. If multiple holders are reported, show uncertainty and do not choose one arbitrarily.
- Preserve earlier settings and add source mode, show-pets and threshold defaults. Native controls use documented Settings APIs; slash commands provide the fallback if numeric widgets are unavailable.

## v0.2.0 — optional multi-target overview
- Same dockable panel and supported native category extension. Single/Multi title-bar controls; Native Threat > Show multiple targets selects multi view, docked to the selected native session when possible. Dark translucent original panel, native font and class colors, muted gold accents.
- Public C_NamePlate.GetNamePlates and public GetUnit getter yield accessible visible nameplate tokens; add selected/focus and roster target tokens. Avoid duplicates via readable GUIDs or explicit UnitIsUnit comparison; distinct public nameplate slots may be shown without GUIDs, ambiguous non-nameplate aliases are skipped. No guessing identities by names/threat or requesting forbidden nameplates.
- Up to 40 distinct admitted hostile NPC candidates per refresh; normally exclude idle untargeted creatures, dead units, friendly units and enemy players. Distinguish partial/capped information and missing data from zero.
- Healer/DPS priority: confirmed personal aggro first, then descending native scaled pull percentage. Tank priority: confirmed not-yours, insecure tanking, confirmed tanking, unknown. “Not yours” does not assert an unintended loss. Use only native readable state and scaled values; no reconstruction of raw restricted numbers.
- Query up to two native detailed threat states per candidate (player and accessible friendly target); show the target as aggro holder only if its native threat state confirms tanking. Unknown when identity unavailable or a temporary cast target cannot be confirmed. Reuse the full existing party/raid ranking only on enemy inspection.
- Clicking an overview row inspects the readable full ranking without changing actual selection; Back returns to the overview. Follow readable GUIDs across token changes. For restricted GUIDs, visible nameplate slot inspection ends on added/removed or disappearance; ambiguous other aliases cannot be persistently inspected. Coalesce multi-mode nameplate/roster/target churn into the next half-second tick.
- Reuse the same compact scrollable/resizable viewport, cap its visible rows to screen height, and preserve earlier saved preferences. Default Single view and personal priority; native settings/slash commands available for tank control.

## v0.2.1 — live-feedback readability fixes
- Preserve the single-target art direction and raw-threat rank. Pinning determines which rows remain visible but the resulting viewport is sorted by true rank.
- Show actual current enemy names and raid target markers using client-native text and texture widgets. Readable names and marker indices can be used as labels; restricted values are unavailable to data logic. Only explicitly supported display sinks receive opaque native presentation values unchanged (FontString:SetText, Texture:SetSpriteSheetCell). No reading back, comparison, formatting, sorting, reconstruction, persistence or use as identity. If the setter/API is unavailable, show Unknown enemy or no marker; do not show internal slot IDs.
- The current selected-target alias is preferred for a proven same-enemy nameplate. Keep its stable GUID or slot identity, and do not silently follow target changes in the inspector. Use readable UnitThreatSituation status when detailed status is unavailable; personal overview displays HIGH/LOW or confirmed AGGRO without fabricating a bar/percentage. Confirmed personal aggro first, then descending measured percentages, then state-only HIGH/LOW and NO DATA. Tank control uses the same native state semantics. A state-only query is conditional and bounded to the same player and potential holder.
- Center names when no holder is confirmed, omit repeated unknown-holder lines, and show NO DATA rather than an unexplained dash. Keep the existing single-target design.
- Dock beside the chosen native meter while trying to avoid other visible native meter windows. If space is insufficient, use the lowest-overlap candidate. Do not move native windows; manually positioned floating panels are unchanged.

## v0.3.0 — owner-requested in-place view
- Supersedes standalone/docked presentation. No addon panel opens automatically on login; no floating or docked fallback. Use the existing native category arrow > Threat > Single target / Multiple targets. For a separate meter, use Blizzard's own Settings > Create New Window, then select Threat on that window.
- Blizzard has no extensible damage-meter data type. This is a presentation-only adapter: attach one addon-owned, opaque, clipped body to the selected native session window's existing minimize container, between the header and bottom edge. A mouse-transparent addon-owned label covers the native category title only while Threat is active. The native menu controls and unchanged native data continue underneath. Never set native meter type, modify native frame properties or replace the data provider. Native session/history controls do not change the live threat data.
- Observe native category changes with hooksecurefunc (including reselecting the same native type), and minimize, editing, interaction and show/hide lifecycle. Choosing a native category or deleting the selected native slot hides the addon-owned body and label. Edit Mode reveals stock content and resumes the view after editing; minimized/hidden sessions do no threat queries. Respect the noninteractive setting.
- One active Threat view at a time; choosing Threat in a second existing native slot restores the previous slot. Use the native Edit Mode for primary positioning and sizing; for secondary resize/move, select a stock category temporarily if the overlay covers the native resize handle. Nothing changes native window geometry. One compact scroll viewport adapts to native body dimensions; inspect/back remains in that body. No extra close, drag, resize or mode buttons except Back on inspection.
- No Threat mode is persisted into Blizzard's settings: choose Threat again after reload. Existing source, role, warning, pet and combat-only settings are kept; legacy floating/dock geometry is ignored. Slash show/single/multi may select an existing primary native meter, but never create a new window. Hide restores native display. Missing or incompatible native layout leaves stock UI visible.
- Actual API and native UI behavior must be verified in live Forever before release. Secure post-hooks and native geometry are tested with mocks only; this preview is not a Blizzard-supported custom data category.

## v0.3.1 — native title correction and selected-target bar
- Owner screenshots show conflicting lettering and font/color differences from the native header. Remove the duplicate addon-owned heading/texture. Set only the readable existing native category FontString's text to Threat or Threat Overview while the view is active; preserve font, color, points and background. Restore the original title when leaving, hiding or transferring the threat view, but do not overwrite a newer stock title already set by the game. If the title cannot be set/read safely, fail closed to the native view. Native type, controls, data and methods remain intact.
- One original, noninteractive bar above the actual hostile NPC target's visible non-forbidden nameplate in combat. Use the documented C_NamePlate.GetNamePlateForUnit("target", false) API and public frame methods; no access to private UnitFrame fields, no changes to native plate properties, no display on other enemies. Hide immediately on selection/removal, reacquire visible plate via a bounded 0.25-second tick, and detach on invalidation. Do not query threat without an accessible visible plate.
- Show personal readable scaled pull percentage (100% threshold), green/orange/red using the existing warning/danger preferences; confirmed aggro uses full red AGGRO. HIGH/LOW/NO DATA without fill if only state/no data is readable. No inferred percentage or future-spell prediction.
- Independent of the native meter selection and focus/tank tracking. Enabled by default on existing saves, toggle through native AddOns checkbox or /threatmeter bar. No polling when disabled, out of combat or without an eligible target. Requires live nameplate visibility; exact attachment/position and header safety remain live acceptance gates.
- Reference: https://warcraft.wiki.gg/wiki/API:C_NamePlate.GetNamePlateForUnit

## v0.3.2 — compact target indicators and menu-taint mitigation
- Owner's live screenshots confirm selected-nameplate threat and native title rendering. Reduce the nameplate indicator to 104×11 UI units with 3-unit vertical gap, thin fixed bronze edge, muted state fills and native small type. No changes to native nameplate.
- Add an optional text-only indicator above the existing native primary TargetFrame: Threat: 51%, Threat: AGGRO, or state-only fallback. Anchor addon-owned, mouse-transparent text outside combat; don't modify the native frame or use its private child geometry. Both indicators track the actual hostile NPC selection independent of the meter and nameplate visibility. One personal threat snapshot per eligible tick; no threat queries unless either display is accessible. Independently enabled by default, retain nameplate preference and add target frame checkbox/command.
- Owner Swatter trace (2026-12-28) reports "attempt to perform numeric conversion on a secret number value (execution tainted by 'ThreatMeter')" in Blizzard_Menu/Menu.lua:999, MeasureExtents (min of secret rectangle coordinates). Issue persists outside combat after it occurs. The exact origin of taint within our integration is not proven. The mitigation entirely removes Menu.ModifyMenu registration; never patch native menu code or measure/bypass secret geometry. Fully restart after replacing 0.3.1-dev.
- One small addon-owned text-action selector above each verified existing native session header, cycles Threat (Single), Overview, Return. Only that existing window displays the addon body; one active view; native stock category dropdown and Create New Window remain available. Discover new sessions with a secure post-hook to the native owner's completed SetupSessionWindow; no native windows created. Hide selector in native Edit Mode or noninteractive state; no creation or mode selection during combat. Continue displaying existing active threat view and both indicators in combat; ordinary native categories can still be selected. Retain the v0.3.1 scoped native title text behavior (does not change native type).
- Verify menu in live client after full restart, both out of combat and during/after combat; no claim that mock tests reproduce Blizzard's secure execution.
- Sources: https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_Menu/Menu.lua ; https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_DamageMeter/DamageMeter.lua ; https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_UnitFrame/Mainline/TargetFrame.xml.

## Technical evidence (2026-12-27)
- https://warcraft.wiki.gg/wiki/API:UnitDetailedThreatSituation — available on Forever 1.60.1; explains current aggro holder and scaled/raw threat. Secret when the client restricts unit threat values.
- https://wowlua.dev/api/global/UnitDetailedThreatSituation — Forever client documentation confirms signature and restriction.
- https://wowaddons.gg/forever-api/Unit — guard restricted results before arithmetic, comparisons, formatting or indexing.
- https://www.curseforge.com/wow/addons/ody-threat — independent evidence of group threat meter support on Forever. No source code or assets used.
- https://github.com/ericosg/wow-forever-addons/blob/main/kb/research/modern-api-patterns.md — native Settings API signatures used for Target Beacon and this standalone addon.

- https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_DamageMeter/DamageMeterSessionWindow.lua — confirmed exact native menu tag, scrollbox and native session-type-only data pipeline.
- https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_DamageMeter/DamageMeter.lua — confirmed named native session-window frames.
- https://warcraft.wiki.gg/wiki/Blizzard_Menu_implementation_guide — documented addon menu extension API.
- https://warcraft.wiki.gg/wiki/API:Frame_SetResizeBounds and https://warcraft.wiki.gg/wiki/API:Slider_SetThumbTexture — resizing and ordinary slider widget API.

- https://warcraft.wiki.gg/wiki/API:UnitGroupRolesAssigned and https://warcraft.wiki.gg/wiki/API:GetPartyAssignment — Forever group role and main tank APIs; guard restricted role data.
- https://warcraft.wiki.gg/wiki/Creating_a_settings_menu and https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SettingsDefinitions_Frame/Controls.lua — native dropdown/slider controls and proxy settings.

- https://warcraft.wiki.gg/wiki/API:C_NamePlate.GetNamePlates — documented Forever visible nameplate API and public GetUnit getter.
- https://warcraft.wiki.gg/wiki/Event:NAME_PLATE_UNIT_ADDED and https://warcraft.wiki.gg/wiki/Event:NAME_PLATE_UNIT_REMOVED — nameplate slot lifecycle.
- https://warcraft.wiki.gg/wiki/API:UnitThreatSituation — status semantics for insecure/secure tanking, while detailed API provides the readable scaled value.
- https://warcraft.wiki.gg/wiki/Secret_Values — guard restricted identities and threat values; do not infer missing data.

- https://warcraft.wiki.gg/wiki/API:FontString_SetText — supported Forever native display sink, allows secret text aspect.
- https://warcraft.wiki.gg/wiki/API:TextureBase_SetSpriteSheetCell — supported Forever native texture sink for conditional secret marker cells; https://warcraft.wiki.gg/wiki/API_GetRaidTargetIndex — current marker API.
- https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_UnitFrame/Mainline/TargetFrame.lua — verifies the native 4-by-4 raid marker texture layout; use the local client texture only.

## Non-goals
No inaccessible enemy radar, automatic target actions, bypass of client restrictions, combat logging, meter replacement, threat-per-second or full historical sessions. No attempt to enumerate unknown enemy threat-table members. Live API behavior remains subject to playtesting.
