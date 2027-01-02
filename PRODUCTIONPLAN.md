# Threat Meter — Production Plan

Version: 0.3.3-dev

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

## M4.1 — v0.2.1-dev live playtest corrections
- [x] Owner live screenshots confirm Single renders real group threat and class-icon rows, but pinning produces out-of-order ranks; Multi renders nameplate token labels and unavailable threat values; native meter overlaps panel in example.
- [x] Keep Single appearance; sort each visible page by true rank even when self and the holder are retained.
- [x] Use native enemy name/raid marker presentation (opaque values passed only to native sinks). Unknown display values degrade safely. Prefer proven selected-target alias; use readable status as fallback for multi threat values.
- [x] Reduce multi row clutter and choose non-overlapping docking positions where possible.
- [x] Mock regression tests for opaque display sinks, skull marker and marker removal, sorted pinning, state-only threat, alias selection and adjacent meter geometry.
- [ ] Owner playtest: names appear on selected and unselected dungeon mobs, skull/cross markers show and update during combat, unreadable state remains NO DATA, no wrong identities or Lua errors; confirm ranking and dock placement.
- [ ] Check live raid and dungeon restrictions (some supported presentation sinks may still reject a value in live client); retains development preview status.

## M4.2 — v0.3.0-dev native in-place presentation
- [x] Owner requested switching the selected native damage/healing meter to Threat, not opening a docked/floating window; separate window only via native Create New Window.
- [x] Verify Forever native category list, session mixin getters, selection callback, minimize/edit/interaction lifecycle, and Create New Window handler from client UI source. No custom DamageMeterType.
- [x] Attach addon-owned clipped body/title presentation only; keep native engine and controls intact, observe type and lifecycle with secure post-hooks. No automatic standalone window or fallback.
- [x] Mock tests cover initially hidden view, missing native window, both modes, switching back, second existing native slot, minimized/hidden/edit/noninteractive modes, native title and type untouched, marker/state/rank/scroll/inspection regressions.
- [ ] Live compatibility: title masking, body alignment and stock content not bleeding through, native menus still clickable, category restoration, edit/resize handling, second native window and combat lockdown/taint. Verify in actual 1.60.1 before stable publication.
- [ ] One active threat view at a time; choosing Threat again after reload is intentional. Check secondary native resize handle; use stock view temporarily for resizing if needed.

## M4.3 — v0.3.1-dev visual correction and selected-target threat bar
- [x] Owner reports differing title typography/color and overlapping lettering in native Threat view; replace the heading overlay with the actual native title label and conditional text restoration. Keep Single body art direction.
- [x] Add an independent combat-only, selected-hostile-NPC nameplate bar with readable personal scaled percentage, existing color thresholds, explicit state-only fallback, no interaction and settings toggle.
- [x] Mock tests cover title/style preservation, category restore, edit/minimize/second window, nameplate attachment and disappearance, selection switch, forbidden/hidden plate, rejected attachment, missing/restricted data, warnings, toggle and stopped polling.
- [ ] Live verification: title alignment, font/color, no doubled letters or header bleed; switch categories/minimize/edit and check native controls, including multiple native windows and combat restrictions.
- [ ] Live verification: nameplate offset, scaling, overlap with raid markers/cast bars, switching and disappearing targets, 100% threshold / confirmed AGGRO, missing threat state and out-of-combat hide. Confirm slash/checkbox preference and performance in party and raid.

## M4.4 — v0.3.2-dev live feedback
- [x] Owner screenshots confirm nameplate and title working; reduce nameplate height/spacing and saturation, add text-only primary target-frame indicator (independent of V/nameplates).
- [x] Share a single personal threat state between both enabled displays; separate settings/toggles; preserve all previous settings and threshold behavior.
- [x] Owner Swatter trace confirms secret-number conversion in native Menu.lua:999, MeasureExtents, execution tainted by ThreatMeter; persists after combat. Remove menu registration completely and replace with one small addon-owned action selector per existing native meter; retain native body and title, no new meter window. Defer mode selection until out of combat.
- [x] Mock tests cover simultaneous displays, hidden/missing nameplate fallback, independent toggles, settings, zero hidden queries, target change/clear, menu API never invoked, selector cycling, native category restoration and owner-driven second-window creation.
- [ ] Fully restart client and repeat opening native dropdown before, during and after combat with Threat active and inactive. Confirm Swatter no longer reports secret-coordinate errors. If it persists, capture a fresh stack (exact initial taint path is unproven).
- [ ] Confirm the compact bar and target-frame text align at actual UI scales/mirrored layouts, nameplate-off and party/raid combat; check primary target label does not overlap native markers/indicators. Verify new selector location and native category action/return in second window. Live testing required before stable release.

## M4.5 — v0.3.3-dev compact live-feedback layout
- [x] Owner screenshots confirm selector and primary target text visible. Put readable enemy into actual native single title, rename multi Threat Multi, preserve conditional stock-title restoration and opaque name fallback.
- [x] Replace link with two framed, active-state Threat/Multi controls; retain combat guard and no native menu registration.
- [x] 15-unit-high, single-line rows in both views; remove recurring text and keep essential aggro/marker/exception context. Expand addon-only body for up to ten readable players/enemies, then scroll; preserve stock footprint and rank/pins, respect readable lower screen edge.
- [x] Replace target-frame text with slim bar anchored to verified target name strip; preserve preferences and shared native query, display readable percent or state/dash.
- [x] Mock tests cover readable/opaque title switching and restoration, selectors, 10/11+ row behavior in both modes, screen-edge fallback, secret geometry, compact row height, scroll and shrink, target bar exact anchor/percentage and missing numeric state.
- [ ] Live verification: title alignment, full names/width, mode button discoverability, ten-row growth beyond native body, no clipping/overlap with another native meter, scrollbar only when needed, portrait bar alignment on both mirrored layouts and nameplates off, menu regression.

## M4.6 — v0.3.4-dev portrait alignment
- [x] Owner screenshot shows horizontal overhang. Anchor to the native health container's actual width/center, with name-strip vertical gap and matched effective scale.
- [x] Mock tests cover equal/different UI scales, no geometry reads in combat, secret geometry retention and fallback when health container is absent. Three suites pass; no changes to native UI or threat logic.
- [ ] Owner retest: left/right edges and vertical gap on the default target display, at changed UI scale and with nameplates off. Verify previous menu and ten-row acceptance gates before stable release.

## M4.7 — v0.3.5-dev healer/DPS Threat Watch
- [x] Rename Multi to Threat Watch; keep the two-button in-place native-meter workflow, compact rows, markers and inspection. Personal risk order and green/orange/red fills, no holder column in personal view; keep optional existing tank priority.
- [x] Guard and include the native overall player threat status without an enemy. State-only unconfirmed-source warnings never produce a fabricated enemy or percentage.
- [x] Optional personal bar above own PlayerFrame, independent of selected target and native meter selection, matching native scale/health width; enabled by default with setting/slash toggle. Shared half-second Watch scan with invalidation; no target-changing action.
- [x] All three mocked suites pass: friendly target and nameplates off, no accessible enemies but global AGGRO/HIGH, secret/no-data fallback, measured maximum, exact guarded anchor, shared query, hidden/disabled and combat lifecycle, native title/restoration, 10-row scrolling and prior regressions.
- [ ] Live test as healer in a multi-enemy dungeon pull: friendly tank selected, then no target and enemy nameplates disabled. Verify percentages and state-only alerts against actual threat changes, unknown-source warning, own portrait alignment and disappearance after combat. Confirm no Blizzard menu taint and prior acceptance gates before stable release.

## M5 — release readiness
No more planned feature integrations. Verify and polish the live client, choose license and obtain owner approval before merging/publishing a stable release.
