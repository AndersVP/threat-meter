# Changelog

## 0.3.5-dev
- Rename Multi to Threat Watch; retain the compact in-place body, marker icons, inspection, ten-row viewport and native-menu isolation. Personal healer/DPS mode emphasizes danger and state-only warnings with green/orange/red fills; no repeated holder column. Existing optional tank-control priority and legacy multi command retained.
- Read native overall personal threat state without targeting an enemy. Display AGGRO/HIGH with unconfirmed source instead of assigning it to an arbitrary enemy or inventing a percentage.
- Add a combat-only personal threat bar above your own player frame, enabled by default; toggle in AddOns settings or /threatmeter playerframe. Show highest readable pull percentage or state-only warning; asterisk marks known partial coverage. Share a bounded half-second Watch scan and invalidate on relevant events. Existing selected-target indicators remain unchanged.
- All three mocked suites pass, including friendly/no-target and nameplate-off discovery, unidentified threat, shared scanning, scaling and lifecycle. Live healer dungeon/raid acceptance and alignment remain pending.

## 0.3.4-dev
- Correct target-frame threat-bar overhang: align to the visible health-bar container, not the padded name texture; keep the two-unit gap above the name strip and match the native scale.
- Read layout only outside combat, retain the last valid alignment when withheld, and fall back safely on unsupported layouts. Nameplate bar, threat data, meter modes and preferences are unchanged.
- Mock tests pass, including scale and restricted-geometry cases; exact visual alignment awaits the owner's live retest.

## 0.3.3-dev
- Single native title includes the readable enemy; multi is now Threat Multi. Remove repeated headings, aggro summaries and ordinary counts; retain critical context, markers and warning states.
- Prominent framed Threat and Multi controls above the left of each native header. Direct mode choice and click-active-to-return outside combat; no native dropdown injection.
- Thin 15-unit single-line rows. Addon body automatically grows to ten rows in Single/Multi, then scrolls. Shrinks to native body footprint; native window geometry is untouched. Earlier scrolling if the readable screen edge limits space.
- Replace target-frame text with a thin bronze-edged percentage bar directly above the target name strip, with a safe fallback anchor; show actual readable percent or state/dash. Both target preferences retained.
- Automated mock suites pass; live visual alignment, native menu safety and dynamic expansion require validation.

## 0.3.2-dev
- Shrink and bring the personal nameplate bar closer to the selected enemy, with muted fills and a subtle fixed bronze edge.
- Add lightweight threat text above the primary target unit frame so it remains visible without nameplates. Shared query, independently togglable, enabled by default.
- Mitigate live Swatter-reported persistent native menu secret-coordinate taint by removing the Blizzard_Menu extension entirely. Use a small addon-owned Threat / Overview / Return action above each existing native meter; choose modes outside combat. No separate meter window and no native menu patch. Fully restart WoW after installing.
- Three mocked suites pass; live menu safety, placement and visual polish still need validation.

## 0.3.1-dev
- Correct duplicated native header lettering: use the existing native category FontString with Threat or Threat Overview and restore its stock text on exit. Preserve native font, color, background and controls; remove the duplicate overlay.
- Add an optional combat-only personal threat bar above the actual selected hostile NPC's visible nameplate. Scaled percentage, shared warning thresholds, confirmed AGGRO and state-only fallbacks; no guessed percentages or extra window.
- New Target nameplate threat bar preference defaults on, independent of the meter view. Toggle at AddOns settings or /threatmeter bar.
- All three mocked fixture suites pass; live client typography and nameplate attachment/placement still require playtesting.

## 0.3.0-dev
- In-place native-window presentation adapter: Threat > Single target / Multiple targets. No automatic, floating or adjacent addon window. Use native Create New Window first to display threat beside another meter.
- Native category selection restores the actual stock view, no changes to native enum, data provider, saved category or controls. One active threat view; minimization, edit mode, noninteractive mode and window deletion observed through safe native post-hooks.
- Retain rank, marker/name presentation, threat states and inspection; scroll within native body bounds. Legacy dock and floating settings ignored; choose Threat again after reload.
- Mocked lifecycle and data tests pass. Native visual compatibility and resize/edit behavior still need live testing.

## 0.2.1-dev
- Fix single-target/inspection ordering: retained self and aggro-holder rows stay in true descending threat rank, including on overflowing pages.
- Show real enemy names and client raid target icons (skull, cross, etc.) in the multi-target list and single-target heading. Restricted display-only values can be passed unchanged to supported native widgets; unavailable names/markers degrade safely. No internal nameplate IDs.
- Prefer the current selected target alias when native identity confirms it matches an existing nameplate. Use readable native threat states (HIGH/LOW/AGGRO) when numeric percentages are unavailable; never invent numerical threat.
- Simplify multi rows and avoid overlap with adjacent visible native meter windows when docking space allows.
- Fixes based on owner live screenshots; mocked regression tests pass. New display paths need live validation.

## 0.2.0-dev
- Adds optional multi-target overview through the existing native dropdown and Single/Multi controls in the same dockable panel.
- Discovers up to 40 distinct admissible enemies from public visible nameplates and readable target aliases; no protected identities or reconstructed data.
- Personal/healer-DPS and tank-control ordering; inspect the full readable raid ranking of one enemy without changing target. Unknown or invalidated identities degrade safely.
- Original dark translucent/gold-accented panel with native fonts and class colors; one scrollable/resizable viewport.
- Existing saves gain Single view and personal priority defaults. Expanded Lua mock tests pass; live client verification remains pending.

## 0.1.2-dev
- Target, focus, and assigned tank tracking; explicit disambiguation and unavailable-source messages without silent fallback or target changes.
- Native options for pet rows and configurable visual warning/danger percentages; slash command fallback.
- Pin the single confirmed visible aggro holder and self on overflow; retain confirmed pet aggro in the header when hiding pets.
- New saved preferences are migrated with earlier settings intact.
- Extended mocked fixtures pass. Live WoW Forever verification remains pending.

## 0.1.1-dev
- Adds Threat submenu to the native damage/healing meter category via Blizzard's supported menu API. Dock, float, hide.
- Full readable raid ranking, compact scrolling viewport, pinned personal row and class presentation.
- Resizable panel; new saved size and optional docking preference; existing visibility and position retained.
- Geometry-only docking fallback and no changes to native combat session data.
- Extended mocked fixtures, live client verification pending.

## 0.1.0-dev
- First playable: target-specific threat, party and raid participants and pets, own row, aggro indication.
- Standalone draggable window; native settings page and slash commands.
- Readable-data-only threat collection with restricted/unavailable states.
- Installation packaging and mocked fixtures. Live client verification pending.
