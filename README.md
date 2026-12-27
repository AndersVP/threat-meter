# Threat Meter

**0.1.2-dev** — World of Warcraft: Forever threat meter by Chuckle Warriors. It extends the existing damage/healing meter's category menu with a Threat submenu, and displays its own lightweight threat panel. It does not replace Blizzard's meter or add a new native combat-session type.

## Install
1. Exit WoW, extract the versioned ZIP into `World of Warcraft\_forever_\Interface\AddOns\`.
2. Verify `ThreatMeter/ThreatMeter.toc` exists inside AddOns, then fully restart WoW.
3. Enable Threat Meter in the AddOns list. Target an enemy and engage it with your group.
4. Open the built-in meter's top-left category dropdown, choose **Threat > Show docked**. Alternatively choose **Show floating**, drag the panel, or use `/threatmeter show` if the menu does not appear.
5. Scroll with the mouse wheel or thumb if there are more readable participants than rows. Drag the bottom-right handle to resize the panel and change its row capacity. Dragging the panel undocks it. When a docked native window is unavailable, the panel temporarily falls back to its floating position.

Open **Esc > Options > AddOns > Threat Meter** to control visibility, combat-only mode, pet visibility, tracking source and warning thresholds. Both native menu actions respect combat-only visibility.

## Healer-friendly tracking
- **Selected target** (default): your hostile target, or the enemy of your friendly selected target.
- **Focus**: your hostile focus, or your friendly focus's enemy. To heal without shifting the meter, set your tank as focus using WoW's existing focus controls and select this mode.
- **Assigned tank**: follow the one readable designated main tank, otherwise the only readable assigned tank. If multiple tanks are assigned, focus the desired assigned tank to disambiguate, or use Focus mode (which also works without role assignments).
- If the tracked source is unavailable, the panel explains why instead of silently switching enemies. No targeting or casting is performed by the addon.

The title identifies the followed tank when one is selected. Orange `!` and red `!!` warnings default to 80% and 95% of the native pull threshold. Set your own thresholds in increments of five; moving one across the other adjusts the other to preserve a five-point gap. Warnings are visual only.

## Commands
- `/threatmeter` or `/threatmeter toggle`
- `/threatmeter show` or `/threatmeter hide`
- `/threatmeter float` — undock and show
- `/threatmeter reset` — undock and reset window position
- `/threatmeter options` — open native settings
- `/threatmeter status` — show saved preferences
- `/threatmeter target`, `/threatmeter focus`, `/threatmeter tank` — select tracking source
- `/threatmeter pets` — toggle pet rows
- `/threatmeter warning 75`, `/threatmeter danger 90` — set thresholds

## Interpretation
- The display is specific to one hostile NPC at a time, chosen by the tracking source.
- Bars represent relative raw threat (largest readable displayed value fills the row). Class colors and icons are displayed where readable and available from the client.
- Percentages represent proximity to pulling aggro: 100% is the API's pull threshold. AGGRO means the client explicitly reports that unit is tanking. Orange/red percentage warnings use your chosen thresholds.
- The panel is not an authoritative list of all participants. Missing/restricted data is omitted rather than guessed. When the game withholds threat values, the meter cannot calculate them.
- Full readable party/raid data (up to 40 players and their accessible pets) is retained. The list shows up to seven rows by default, configurable by resizing (3–20 visible when enough data exists); scroll to access the remaining participants. Your readable row and the single confirmed visible aggro holder remain pinned when overflow occurs. Hiding pets filters the ranking, but a confirmed pet aggro holder may still appear in the header.
- The window updates while visible. Use combat-only or hide to stop collection when not needed.
- Existing enabled, combat-only and position settings are preserved. New dimensions default to seven rows and a 325-pixel width. Docking is opt-in. Existing saves gain default Target tracking, visible pets and 80%/95% warning thresholds; earlier settings are retained.

Run the mocked fixtures from the repository root with `lua tests/test_threat_meter.lua` (Lua 5.4). See ADDON_SPEC.md, PRODUCTIONPLAN.md, AGENTS.md and CHANGELOG.md. This is a development preview; live testing remains pending. Build an install ZIP with `python3 scripts/package.py`.
