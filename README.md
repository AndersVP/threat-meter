# Threat Meter

**0.2.1-dev** — World of Warcraft: Forever threat meter by Chuckle Warriors. It extends the existing damage/healing meter's category menu with a Threat submenu, and displays its own lightweight threat panel. It does not replace Blizzard's meter or add a new native combat-session type.

## Install
1. Exit WoW, extract the versioned ZIP into `World of Warcraft\_forever_\Interface\AddOns\`.
2. Verify `ThreatMeter/ThreatMeter.toc` exists inside AddOns, then fully restart WoW.
3. Enable Threat Meter in the AddOns list. Target an enemy and engage it with your group.
4. Open the built-in meter's top-left category dropdown, choose **Threat > Show multiple targets** for the overview, or **Threat > Show docked** to open the last view. Alternatively choose **Show floating**, drag the panel, or use `/threatmeter show` if the menu does not appear.
5. Scroll with the mouse wheel or thumb if there are more readable participants than rows. Drag the bottom-right handle to resize the panel and change its row capacity. Dragging the panel undocks it. When docked, the panel tries to avoid other visible native meters. When a docked native window is unavailable, the panel temporarily falls back to its floating position.

Open **Esc > Options > AddOns > Threat Meter** to control visibility, combat-only mode, pet visibility, single-target tracking source, multi-target priority and warning thresholds. Native menu actions respect combat-only visibility.

## Healer-friendly tracking
- **Selected target** (default): your hostile target, or the enemy of your friendly selected target.
- **Focus**: your hostile focus, or your friendly focus's enemy. To heal without shifting the meter, set your tank as focus using WoW's existing focus controls and select this mode.
- **Assigned tank**: follow the one readable designated main tank, otherwise the only readable assigned tank. If multiple tanks are assigned, focus the desired assigned tank to disambiguate, or use Focus mode (which also works without role assignments).
- If the tracked source is unavailable, the panel explains why instead of silently switching enemies. No targeting or casting is performed by the addon.

The tracking label identifies the followed tank when one is selected. Orange `!` and red `!!` warnings default to 80% and 95% of the native pull threshold. Set your own thresholds in increments of five; moving one across the other adjusts the other to preserve a five-point gap. Warnings are visual only.

## Multi-target overview
Use **Multi** in the panel's title bar (or **Threat > Show multiple targets** in Blizzard's existing dropdown). **Single** returns to the original target ranking. Both views use the same floating/dockable panel with game fonts, dark translucent surfaces and muted gold accents.

- Enable enemy nameplates using WoW's existing controls to maximize available visible enemies. The overview reads public visible nameplate tokens plus accessible target, focus and group-member/pet target tokens; it excludes dead enemies and friendly/PvP units, and normally omits idle, untargeted creatures. Raid target marker icons appear next to enemy names when the client supports their display (also in the single-target header). At most 40 distinct admitted enemies are monitored per refresh; the footer marks a cap or partial information when relevant.
- **Healer / DPS** (default): enemies with confirmed personal aggro first, then descending readable personal pull percentage. At the configured thresholds, orange/red markers appear. A full bar with AGGRO represents the confirmed state, not an invented threat percentage. If only native threat status is available, HIGH or LOW is shown after measured percentages without a numerical bar.
- **Tank control:** enemies where native data confirms you are not tanking appear first (NOT YOURS, which may be intentional in a multi-tank raid), followed by insecure tanking (AT RISK), confirmed tanking (AGGRO) and unknown state. Use native AddOns settings to select the priority.
- The overview checks your own native threat and at most one other unit per enemy: the enemy's accessible friendly target is shown as aggro holder only if the threat API explicitly confirms it. If that target is not the holder or its identity is restricted, the header/row can remain unknown. No guess from a mob's selected target.
- Click an enemy to inspect its complete **readable** party/raid ranking within the same panel; the addon never changes your game target. Click **Back** (the Multi button) to return. A readable GUID tracks the enemy while accessible. With a hidden GUID, only a currently visible nameplate slot can be inspected, and the inspection ends when its slot changes/disappears. Other aliases with unverifiable identity cannot be persistently inspected.
- The overview displays NO DATA when neither percentage nor native state is available; Single still uses a dash for unavailable percentages. The selected target alias is used if native identity proves it is the same enemy as a visible nameplate. Restricted names and marker indices are not used in the model; the client may display opaque values directly using its supported native widgets. If it rejects them, the name or marker remains unavailable. No aggregation or reconstruction of secret threat. Enemies with ambiguous identity may be skipped rather than counted twice. The overview does not run a full group query per enemy: only one selected enemy gets a full ranking. Visible refresh remains approximately twice a second, with multi-mode target/roster/nameplate churn coalesced.

## Commands
- `/threatmeter` or `/threatmeter toggle`
- `/threatmeter show` or `/threatmeter hide`
- `/threatmeter float` — undock and show
- `/threatmeter reset` — undock and reset window position
- `/threatmeter options` — open native settings
- `/threatmeter status` — show saved preferences
- `/threatmeter target`, `/threatmeter focus`, `/threatmeter tank` — select tracking source
- `/threatmeter single`, `/threatmeter multi` — switch views (Multi also returns from inspection)
- `/threatmeter personal`, `/threatmeter control` — open multi-target view with healer/DPS or tank-control priority
- `/threatmeter pets` — toggle pet rows in the full ranking
- `/threatmeter warning 75`, `/threatmeter danger 90` — set thresholds

## Interpretation
- The single-target ranking is specific to one hostile NPC at a time. The overview is a per-enemy personal snapshot, not an aggregate threat score.
- Single-target bars represent relative raw threat (largest readable displayed value fills the row). Multi-target bars represent the personal scaled pull threshold or explicit aggro state. Class colors and icons are displayed where readable and available from the client.
- Percentages represent proximity to pulling aggro: 100% is the API's pull threshold. AGGRO means the client explicitly reports that unit is tanking. Orange/red percentage warnings use your chosen thresholds.
- The panel is not an authoritative list of all participants. Missing/restricted data is omitted rather than guessed. When the game withholds threat values, the meter cannot calculate them.
- Full readable party/raid data (up to 40 players and their accessible pets) is retained. The list shows up to seven rows by default, configurable by resizing (3–20 visible when enough data exists); scroll to access the remaining participants. Your readable row and the single confirmed visible aggro holder remain visible when overflow occurs; each page stays in descending true threat rank. Hiding pets filters the ranking, but a confirmed pet aggro holder may still appear in the header.
- The window updates while visible. Use combat-only or hide to stop collection when not needed.
- Existing enabled, combat-only and position settings are preserved. New dimensions default to seven rows and a 325-pixel width. Docking is opt-in. Existing saves gain Single view and Healer/DPS priority defaults. Earlier tracking source, docking, dimensions, pets and warning settings are retained.

Run the mocked fixtures from the repository root with `lua tests/test_threat_meter.lua` and `lua tests/test_multi_target.lua` (Lua 5.4). See ADDON_SPEC.md, PRODUCTIONPLAN.md, AGENTS.md and CHANGELOG.md. This is a development preview: the owner confirmed Single renders in live play, and reported ranking, naming and overlap issues; this patch passes mock tests and needs a fresh live playtest. Build an install ZIP with `python3 scripts/package.py`.
