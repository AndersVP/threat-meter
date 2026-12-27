# Threat Meter

**0.1.1-dev** — World of Warcraft: Forever threat meter by Chuckle Warriors. It extends the existing damage/healing meter's category menu with a Threat submenu, and displays its own lightweight threat panel. It does not replace Blizzard's meter or add a new native combat-session type.

## Install
1. Exit WoW, extract the versioned ZIP into `World of Warcraft\_forever_\Interface\AddOns\`.
2. Verify `ThreatMeter/ThreatMeter.toc` exists inside AddOns, then fully restart WoW.
3. Enable Threat Meter in the AddOns list. Target an enemy and engage it with your group.
4. Open the built-in meter's top-left category dropdown, choose **Threat > Show docked**. Alternatively choose **Show floating**, drag the panel, or use `/threatmeter show` if the menu does not appear.
5. Scroll with the mouse wheel or thumb if there are more readable participants than rows. Drag the bottom-right handle to resize the panel and change its row capacity. Dragging the panel undocks it. When a docked native window is unavailable, the panel temporarily falls back to its floating position.

Open **Esc > Options > AddOns > Threat Meter** to control visibility and combat-only mode. Both native menu actions respect combat-only visibility.

## Commands
- `/threatmeter` or `/threatmeter toggle`
- `/threatmeter show` or `/threatmeter hide`
- `/threatmeter float` — undock and show
- `/threatmeter reset` — undock and reset window position
- `/threatmeter options` — open native settings
- `/threatmeter status` — show saved visibility and dock preference

## Interpretation
- The display is target-specific: a hostile NPC target, or the enemy of a friendly selected unit.
- Bars represent relative raw threat (largest readable value fills the row). Class colors and icons are displayed where readable and available from the client.
- Percentages represent proximity to pulling aggro: 100% is the API's pull threshold. AGGRO means the client explicitly reports that unit is tanking. Orange/red percentages warn at 80%/95%.
- The panel is not an authoritative list of all participants. Missing/restricted data is omitted rather than guessed. When the game withholds threat values, the meter cannot calculate them.
- Full readable party/raid data (up to 40 players and their accessible pets) is retained. The list shows up to seven rows by default, configurable by resizing (3–20 visible when enough data exists); scroll to access the remaining participants. Your readable row remains pinned when overflow occurs.
- The window updates while visible. Use combat-only or hide to stop collection when not needed.
- Existing enabled, combat-only and position settings are preserved. New dimensions default to seven rows and a 325-pixel width. Docking is opt-in.

Run the mocked fixtures from the repository root with `lua tests/test_threat_meter.lua` (Lua 5.4). See ADDON_SPEC.md, PRODUCTIONPLAN.md, AGENTS.md and CHANGELOG.md. This is a development preview; live testing remains pending. Build an install ZIP with `python3 scripts/package.py`.
