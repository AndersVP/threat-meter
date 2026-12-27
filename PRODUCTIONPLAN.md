# Threat Meter — Production Plan

Version: 0.2.0-dev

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

## M3 — v0.1.2-dev combat awareness
- [x] Add Target/Focus/Assigned tank modes; explicit main tank precedence and focused-assigned-tank disambiguation.
- [x] Add native settings and slash fallback for mode, pet filtering and two thresholds, preserving prior saved preferences.
- [x] Retain confirmed pet aggro header with pets hidden; pin single confirmed visible aggro holder and self when overflow occurs.
- [x] Mocked selection, secret/missing roles, no-source fallback, pet aggro, warning boundaries, validated slider updates, full raid reachability, menu/docking and visibility fixtures pass.
- [ ] Verify tracking modes against live focus changes, groups without assigned roles, multiple raid tanks, and role changes while healing.
- [ ] Verify warning controls and visual markers at extreme threshold values; check native settings, relog and menu behavior.
- [ ] Verify all prior v0.1.1 acceptance gates. Neither development stage has been accepted in-game.

## M4 — v0.2.0-dev multi-target overview (owner-approved development preview)
- [x] Verify documented Forever nameplate API, event lifecycle and native threat state flags.
- [x] Same native menu/docked or floating panel with Single/Multi controls, muted gold/charcoal art direction and original layout.
- [x] Discover up to 40 distinct admissible visible/targeted enemies; safe identity checks, cap and partial indications.
- [x] Personal/tank-control priority, explicit confirmation of holder, lightweight at-most-two state requests per enemy; full ranking only on inspection.
- [x] Test same-named enemies, ambiguous/restricted aliases, caps, partial states, prioritization, token reuse/disappearance, click without target changes, scroll, settings, docking and hidden collection using Lua mocks.
- [ ] Live verification on Forever: visible hostile nameplates, group/focus targets, actual availability in dungeons and raids, identity restriction fallback, no duplicated enemy rows, stable inspection, UI appearance and performance at multiple UI scales.
- [ ] Live acceptance of all prior development milestones.

## M5 — release readiness
No more planned feature integrations. Verify and polish the live client, choose license and obtain owner approval before merging/publishing a stable release.
