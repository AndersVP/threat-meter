# Threat Meter

**0.3.2-dev** — World of Warcraft: Forever threat meter by Chuckle Warriors. The addon displays Threat inside the existing native meter, with a small independent selector above its header. The previous native dropdown extension is disabled because live Forever reported secret-coordinate menu taint. It does not register a new Blizzard data type or modify the native meter engine.

## Install
1. Exit WoW, extract the runtime ZIP into `World of Warcraft\_forever_\Interface\AddOns\`. Replace the existing ThreatMeter folder; verify `ThreatMeter/ThreatMeter.toc`.
2. Fully restart WoW and enable Threat Meter. Enable the game's built-in damage meter.
3. Outside combat, click **Threat** just above the existing meter's header for Single target. Click **Overview** to switch to Multiple targets, then **Return** to restore the stock display. No separate threat panel opens.
4. The unmodified native category dropdown can also return to Damage, Healing or Actions. To have separate meters, use the built-in gear menu's **Create New Window**, then click its Threat selector. Select or switch Threat modes outside combat; the active view keeps updating during combat.
5. Scroll within the existing window. Use native Edit Mode for positioning and resizing the primary meter; for secondary windows, temporarily choose a stock category if necessary to use the native resize handle.

Only one native window displays Threat at a time. Selecting Threat in a second native window restores the first. Threat is a live display, not a Blizzard combat-session or historical category. Select Threat after each reload. The experimental addon-owned body is hidden on exit. The actual native category label temporarily reads Threat or Threat Overview, retaining its original font, color and background. On exit its stock title is restored unless the game has already changed it. No duplicated title overlay or native data-provider replacement. Fully restart the game after replacing 0.3.1-dev to clear the prior session's taint. The menu layout error is confirmed in the live trace; this workaround still needs live regression testing.

Open **Esc > Options > AddOns > Threat Meter** to control combat-only behavior, pet visibility, tracking source, multi-target priority, warnings and both target indicators.

## Target threat indicators
- Enabled by default; enable enemy nameplates with WoW's existing **V** binding (unless rebound). In combat, select a hostile NPC with a visible, accessible nameplate.
- A slim, noninteractive bronze-edged bar just above that target's nameplate displays your personal scaled percentage to pulling aggro. The fill is green below your warning threshold, orange at warning (80% by default) and red at danger (95% by default). Confirmed AGGRO shows a full red bar. HIGH, LOW and NO DATA are state-only labels when percentages are unavailable.
- The bar tracks your actual selected enemy, independent of the meter's focus/tank tracking and whether Threat is selected in the native window. It hides outside combat, on friendly/dead targets or when the plate disappears. It does not display on other enemies. An independently enabled, text-only indicator above the native primary target portrait/health frame shows the same state (e.g. Threat: 51% or Threat: AGGRO), even with nameplates off. Both use a shared threat query. The text is muted gold below the warning threshold, amber at warning and red at danger/aggro; it hides on friendly/dead targets or out of combat. It anchors to the existing target frame outside combat and does not modify native frame properties.
- Toggle in **Options > AddOns > Threat Meter** or with `/threatmeter bar` (nameplate) and `/threatmeter targetframe` (primary target text). Neither predicts the threat from a future spell or bypass inaccessible data.

## Healer-friendly tracking
- **Selected target** (default): your hostile target, or the enemy of your friendly selected target.
- **Focus**: your hostile focus, or your friendly focus's enemy. To heal without shifting the meter, set your tank as focus using WoW's existing focus controls and select this mode.
- **Assigned tank**: follow the one readable designated main tank, otherwise the only readable assigned tank. If multiple tanks are assigned, focus the desired assigned tank to disambiguate, or use Focus mode (which also works without role assignments).
- If the tracked source is unavailable, the panel explains why instead of silently switching enemies. No targeting or casting is performed by the addon.

The tracking label identifies the followed tank when one is selected. Orange `!` and red `!!` warnings default to 80% and 95% of the native pull threshold. Set your own thresholds in increments of five; moving one across the other adjusts the other to preserve a five-point gap. Warnings are visual only.

## Multi-target overview
Click the addon-owned **Overview** selector above the native meter after opening Threat (outside combat). Click **Return**, then **Threat** to return to Single, or enter `/threatmeter single` outside combat. Both use the same existing native window body with game fonts, class colors and subdued gold accents.

- Enable enemy nameplates using WoW's existing controls to maximize available visible enemies. The overview reads public visible nameplate tokens plus accessible target, focus and group-member/pet target tokens; it excludes dead enemies and friendly/PvP units, and normally omits idle, untargeted creatures. Raid target marker icons appear next to enemy names when the client supports their display (also in the single-target header). At most 40 distinct admitted enemies are monitored per refresh; the footer marks a cap or partial information when relevant.
- **Healer / DPS** (default): enemies with confirmed personal aggro first, then descending readable personal pull percentage. At the configured thresholds, orange/red markers appear. A full bar with AGGRO represents the confirmed state, not an invented threat percentage. If only native threat status is available, HIGH or LOW is shown after measured percentages without a numerical bar.
- **Tank control:** enemies where native data confirms you are not tanking appear first (NOT YOURS, which may be intentional in a multi-tank raid), followed by insecure tanking (AT RISK), confirmed tanking (AGGRO) and unknown state. Use native AddOns settings to select the priority.
- The overview checks your own native threat and at most one other unit per enemy: the enemy's accessible friendly target is shown as aggro holder only if the threat API explicitly confirms it. If that target is not the holder or its identity is restricted, the header/row can remain unknown. No guess from a mob's selected target.
- Click an enemy to inspect its complete **readable** party/raid ranking within the same panel; the addon never changes your game target. Click **Back** inside the inspected view to return. A readable GUID tracks the enemy while accessible. With a hidden GUID, only a currently visible nameplate slot can be inspected, and the inspection ends when its slot changes/disappears. Other aliases with unverifiable identity cannot be persistently inspected.
- The overview displays NO DATA when neither percentage nor native state is available; Single still uses a dash for unavailable percentages. The selected target alias is used if native identity proves it is the same enemy as a visible nameplate. Restricted names and marker indices are not used in the model; the client may display opaque values directly using its supported native widgets. If it rejects them, the name or marker remains unavailable. No aggregation or reconstruction of secret threat. Enemies with ambiguous identity may be skipped rather than counted twice. The overview does not run a full group query per enemy: only one selected enemy gets a full ranking. Visible refresh remains approximately twice a second, with multi-mode target/roster/nameplate churn coalesced.

## Commands
- `/threatmeter` or `/threatmeter toggle`
- `/threatmeter show` — select Threat in the existing primary native meter; `/threatmeter hide` — restore native display
- `/threatmeter options` — open native settings
- `/threatmeter status` — show saved preferences
- `/threatmeter target`, `/threatmeter focus`, `/threatmeter tank` — select tracking source
- `/threatmeter single`, `/threatmeter multi` — switch views outside combat (Multi also returns from inspection)
- `/threatmeter personal`, `/threatmeter control` — open multi-target view with healer/DPS or tank-control priority
- `/threatmeter bar` — toggle the combat-only target nameplate bar
- `/threatmeter targetframe` — toggle the combat-only target-frame text
- `/threatmeter pets` — toggle pet rows in the full ranking
- `/threatmeter warning 75`, `/threatmeter danger 90` — set thresholds

## Interpretation
- The single-target ranking is specific to one hostile NPC at a time. The overview is a per-enemy personal snapshot, not an aggregate threat score.
- Single-target bars represent relative raw threat (largest readable displayed value fills the row). Multi-target bars represent the personal scaled pull threshold or explicit aggro state. Class colors and icons are displayed where readable and available from the client.
- Percentages represent proximity to pulling aggro: 100% is the API's pull threshold. AGGRO means the client explicitly reports that unit is tanking. Orange/red percentage warnings use your chosen thresholds.
- The panel is not an authoritative list of all participants. Missing/restricted data is omitted rather than guessed. When the game withholds threat values, the meter cannot calculate them.
- Full readable party/raid data (up to 40 players and their accessible pets) is retained. The list fits the existing native meter's available body height (up to 20 visible); scroll to access the remaining participants. Your readable row and the single confirmed visible aggro holder remain visible when overflow occurs; each page stays in descending true threat rank. Hiding pets filters the ranking, but a confirmed pet aggro holder may still appear in the header.
- The meter window updates while visible. Use combat-only or hide to stop meter collection when not needed. The independently enabled target indicators share one snapshot four times a second only for a valid hostile selected target in combat and only query when one of the displays is accessible.
- Existing enabled, combat-only, tracking source, pets, overview role and warning preferences are retained. The existing nameplate preference is retained; the new target-frame text preference defaults on. Earlier independent panel dimensions and dock/position preferences are ignored. Native meter position/size remain exactly as configured by the game. The in-place preview fails back to the native view if its required layout is unsupported.

Run the mocked fixtures from the repository root with `lua tests/test_threat_meter.lua`, `lua tests/test_multi_target.lua` and `lua tests/test_target_bar.lua` (Lua 5.4). See ADDON_SPEC.md, PRODUCTIONPLAN.md, AGENTS.md and CHANGELOG.md. This is a development preview: the owner confirmed Single renders in live play, and reported ranking, naming and overlap issues; the owner also reported duplicated native title lettering in the in-place build. The owner confirmed the native title and nameplate bar render in the live client, and supplied a Swatter trace showing the native menu layout failing on secret geometry with execution tainted by ThreatMeter. This patch passes mock tests; target label placement and the removal of the menu extension require a fresh live playtest. Build an install ZIP with `python3 scripts/package.py`.
