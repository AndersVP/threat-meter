# Threat Meter — Specification

## Purpose
Show live, target-specific threat for the local player, group members and accessible pets in WoW Forever. A compact, draggable companion panel; not a replacement or exact visual copy of Blizzard's damage meter.

## First playable
- Hostile NPC target, or enemy target of a friendly selected unit.
- Player and accessible party/raid members and pets, deduplicated.
- Rank by readable native raw threat. Bars represent relative threat versus the highest readable participant, not percentage of aggro threshold.
- Show the native scaled percentage to pulling aggro; mark the current aggro holder only when the API confirms it. Highlight non-tank rows at 80% and 95% of the pull threshold.
- Retain the full readable sorted ranking; default seven visible rows, adjustable 3–20 by resizing. Scroll only on overflow and pin own readable row when the list overflows. No threat data is not zero; information from restricted units is omitted and partial data is labeled.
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

## Non-goals
No multi-target radar, automatic target actions, bypass of client restrictions, combat logging, meter replacement, threat-per-second or full historical sessions. No attempt to enumerate unknown enemy threat-table members. Live API behavior remains subject to playtesting.
