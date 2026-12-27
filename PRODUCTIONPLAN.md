# Threat Meter — Production Plan

Version: 0.1.0-dev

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

## M2 — after first playable acceptance
Consider adjustable threshold, tank/healer focus modes and multi-target threat only if owner requests. Choose license and obtain release approval before publishing a stable release.
