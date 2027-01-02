# AGENTS.md — Threat Meter

## Mission
Build a lightweight, standalone threat meter for WoW Forever. Present client-provided threat data in the selected existing native meter window, without replacing the native damage/healing meter engine.

## Before editing
Read ADDON_SPEC.md, PRODUCTIONPLAN.md, current implementation and tests. Inspect git status and branch. Preserve unrelated work. The owner is the product/design authority; ask before materially expanding scope.

## Development principles
- Target actual WoW Forever 1.60.1, interface 16001, first. Confirm behavior in the live client before marking a release stable.
- Use only supported WoW APIs. Treat secret/restricted values as unavailable and never infer or bypass them. No combat-log reconstruction or automation.
- Standalone Lua, native frames and per-character SavedVariables. No external dependencies. v0.3.2 supersedes the earlier menu extension: the owner reported persistent secret-coordinate taint in Blizzard_Menu. Do not register Menu.ModifyMenu or patch the native menu. Use the independent addon-owned Threat/Watch controls anchored to an existing native session header, and observe native window discovery via secure post-hook. Avoid selecting or attaching a new threat view during combat. The owner-approved v0.3 in-place mode may anchor addon-owned presentation widgets to a verified existing native session window and securely post-hook lifecycle/category notifications. The owner-approved v0.3.1 header fix may temporarily set only the existing native category FontString's text and conditionally restore the original text; never alter its font, color, anchors or background. The optional target indicators are addon-owned and noninteractive; the slim bar attaches to the selected enemy's accessible visible nameplate and the percentage bar anchors outside combat to the verified native target name strip (or existing TargetFrame fallback). v0.3.3 may resize only the addon-owned body downward for up to ten entries, masking at least the existing native body footprint; never resize or move native windows. v0.3.5 adds an independent, optional noninteractive personal bar above the verified native PlayerFrame name/health strip, anchored outside combat; the Watch meter and personal bar share a bounded current-enemy scan and readable overall threat state. No native unit-frame properties are modified. Never modify the native meter enum, providers, saved session data, scripts, methods, controls (apart from that narrowly scoped title text), nameplate properties, or another addon. Native stock UI remains in place and is revealed on exit. Treat the presentation adapter as experimental, feature-detect the native layout, and fail closed to the stock meter.
- Keep core data logic testable without WoW globals. Use descriptive function names, explicit branches, comments and small focused commits.
- Minimize work when hidden. Preserve user preferences; disclose any settings migration.
- Never promise complete threat coverage beyond accessible unit tokens.

## Workflow
Bootstrap the first development baseline on main; later runtime changes go on feature branches and reviewable PRs. Do not merge or publish releases without approval. Run mocked tests and packaging validation; distinguish those from in-game tests. Update PRODUCTIONPLAN.md with observations and blockers.
