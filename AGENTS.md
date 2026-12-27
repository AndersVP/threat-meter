# AGENTS.md — Threat Meter

## Mission
Build a lightweight, standalone threat meter for WoW Forever. Present client-provided threat data in the selected existing native meter window, without replacing the native damage/healing meter engine.

## Before editing
Read ADDON_SPEC.md, PRODUCTIONPLAN.md, current implementation and tests. Inspect git status and branch. Preserve unrelated work. The owner is the product/design authority; ask before materially expanding scope.

## Development principles
- Target actual WoW Forever 1.60.1, interface 16001, first. Confirm behavior in the live client before marking a release stable.
- Use only supported WoW APIs. Treat secret/restricted values as unavailable and never infer or bypass them. No combat-log reconstruction or automation.
- Standalone Lua, native frames and per-character SavedVariables. No external dependencies. Use the supported Blizzard menu extension point. The owner-approved v0.3 in-place mode may anchor addon-owned presentation widgets to a verified existing native session window and securely post-hook lifecycle/category notifications. The owner-approved v0.3.1 header fix may temporarily set only the existing native category FontString's text and conditionally restore the original text; never alter its font, color, anchors or background. The optional target bar is addon-owned and can attach noninteractively to the accessible selected enemy's visible nameplate. Never modify the native meter enum, providers, saved session data, scripts, methods, controls (apart from that narrowly scoped title text), nameplate properties, or another addon. Native stock UI remains in place and is revealed on exit. Treat the presentation adapter as experimental, feature-detect the native layout, and fail closed to the stock meter.
- Keep core data logic testable without WoW globals. Use descriptive function names, explicit branches, comments and small focused commits.
- Minimize work when hidden. Preserve user preferences; disclose any settings migration.
- Never promise complete threat coverage beyond accessible unit tokens.

## Workflow
Bootstrap the first development baseline on main; later runtime changes go on feature branches and reviewable PRs. Do not merge or publish releases without approval. Run mocked tests and packaging validation; distinguish those from in-game tests. Update PRODUCTIONPLAN.md with observations and blockers.
