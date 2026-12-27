# Threat Meter — Specification

## Purpose
Show live, target-specific threat for the local player, group members and accessible pets in WoW Forever. A compact, draggable companion panel; not a replacement or exact visual copy of Blizzard's damage meter.

## First playable
- Hostile NPC target, or enemy target of a friendly selected unit.
- Player and accessible party/raid members and pets, deduplicated.
- Rank by readable native raw threat. Bars represent relative threat versus the highest readable participant, not percentage of aggro threshold.
- Show the native scaled percentage to pulling aggro; mark the current aggro holder only when the API confirms it. Highlight non-tank rows at 80% and 95% of the pull threshold.
- Show seven rows, pin own row if below the visible range. No threat data is not zero; information from restricted units is omitted and partial data is labeled.
- Refresh at most twice a second while visible, with immediate updates on target, group, world and combat changes. No collection while hidden.
- Native Settings > AddOns > Threat Meter. Show/hide and optional combat-only mode; save position and settings per character.
- Slash commands /threatmeter show, hide, toggle, reset, options, status.
- No automation, no shared DB, no dependencies.

## Technical evidence (2026-12-27)
- https://warcraft.wiki.gg/wiki/API:UnitDetailedThreatSituation — available on Forever 1.60.1; explains current aggro holder and scaled/raw threat. Secret when the client restricts unit threat values.
- https://wowlua.dev/api/global/UnitDetailedThreatSituation — Forever client documentation confirms signature and restriction.
- https://wowaddons.gg/forever-api/Unit — guard restricted results before arithmetic, comparisons, formatting or indexing.
- https://www.curseforge.com/wow/addons/ody-threat — independent evidence of group threat meter support on Forever. No source code or assets used.
- https://github.com/ericosg/wow-forever-addons/blob/main/kb/research/modern-api-patterns.md — native Settings API signatures used for Target Beacon and this standalone addon.

## Non-goals
No multi-target radar, automatic target actions, bypass of client restrictions, combat logging, meter replacement, threat-per-second or full historical sessions. No attempt to enumerate unknown enemy threat-table members. Live API behavior remains subject to playtesting.
