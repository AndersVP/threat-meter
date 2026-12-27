# Threat Meter — Production Plan

Version: 0.1.1-dev

## M0 — first playable
- [x] Research Forever native threat API, including restricted values.
- [x] Implement target/group snapshot and sorting, personal row, aggro status.
- [x] Implement draggable original companion panel, slash commands, per-character settings and native AddOns page.
- [x] Local Lua 5.4 mocked core, secret values, roster, UI frame, visibility and settings fixtures passed (2026-12-27).
- [x] ZIP runtime paths and CRC verified.
- [ ] Verify on the live game client.

## M1 — live acceptance
- [ ] Loads on WoW Forever interface 16001 without Lua errors.
- [ ] Select an enemy, enter combat, verify own and party threat rows appear.
- [ ] Compare against actual aggro changes; check target switching, clearing and friendly-target mode.
- [ ] Group and pet rows do not duplicate; self remains visible in a raid.
- [ ] Restricted or missing threat values degrade safely and are not represented as zero.
- [ ] Verify movement, relogging, enabled and combat-only settings.
- [ ] Verify no interference with native damage/healing meters or Target Beacon.
- [ ] Review performance on live 5-player and raid encounters.

## M2 — v0.1.1-dev integration
- [x] Confirm actual Forever native category tag and supported menu extension API.
- [x] Menu actions to dock, float, or hide addon-owned panel; geometry-only docking with fallback.
- [x] Full available party/raid snapshot; scrollable compact viewport, own row pinned on overflow.
- [x] Class colors/icons when available, resizable viewport, persisted dimensions and dock preference.
- [x] Mocked 40-player + 40-pet coverage, all entries reachable; restriction, menu, docking, resize and scroll fixtures.
- [ ] Live verification: dropdown appears on one or multiple native meter windows; selection docks to intended window, native Damage/Healing/Actions still work; resizing/moving/minimizing/reopening native windows and reloading settings.
- [ ] Live verification: scroll by wheel/drag, raid ranking and target switching; inspect errors with `/console scriptErrors 1`.
- [ ] Check compact layout and docking in actual client at multiple UI scales, including screen edges.
- [ ] Verify playability and performance during an actual party encounter and raid.

## M3 — after live acceptance (v0.1.2+)
Consider configurable thresholds, pet filtering, focus/tank target tracking and multi-target threat only if owner requests. Choose license and obtain release approval before publishing a stable release.
