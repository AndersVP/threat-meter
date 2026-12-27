# Threat Meter

**0.1.0-dev** — standalone World of Warcraft: Forever threat meter by Chuckle Warriors.

A compact, movable companion for the built-in damage and healing meters. It shows the party or raid's available native threat data against the current hostile target (or a friendly target's enemy). The highest readable raw threat is ranked first; the right column uses the game's scaled percentage to pulling aggro, and shows AGGRO for the confirmed holder.

## Install
1. Extract the versioned ZIP into `World of Warcraft\_forever_\Interface\AddOns\`.
2. Verify `ThreatMeter/ThreatMeter.toc` exists inside AddOns, then fully restart WoW.
3. Enable Threat Meter in the AddOns list. Target an enemy and engage it with your group.
4. Drag the window to position it near the native meters.

Open **Esc > Options > AddOns > Threat Meter** to control visibility and combat-only mode.

## Commands
- `/threatmeter` or `/threatmeter toggle`
- `/threatmeter show` or `/threatmeter hide`
- `/threatmeter reset` — reset window position
- `/threatmeter options` — open native settings
- `/threatmeter status` — show saved visibility preferences

## Interpretation
- Bars represent relative raw threat (largest readable value fills the row).
- Percentages represent proximity to pulling aggro: 100% is the API's pull threshold. AGGRO means the client explicitly reports that unit is tanking.
- The panel is not an authoritative list of all participants. Missing/restricted data is omitted rather than guessed. When the game withholds threat values, the meter cannot calculate them.
- Seven rows are visible; your own row is pinned if needed.
- The window updates while visible. Use combat-only or hide to stop collection when not needed.

Run the mocked fixtures from the repository root with `lua tests/test_threat_meter.lua` (Lua 5.4). See ADDON_SPEC.md, PRODUCTIONPLAN.md, AGENTS.md and CHANGELOG.md. The first playable is a development preview; live testing remains pending. Build an install ZIP with `python3 scripts/package.py`.
