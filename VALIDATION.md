# Validation — 0.10.13-alpha

| Check | Result |
|---|---:|
| Lua files parsed | 38 / 38 |
| Lua syntax errors | 0 |
| Standalone regression test files | 14 / 14 passed |
| ZIP archive CRC (companion package) | passed |
| TAR.XZ archive listing | passed |

Coverage includes armor geometry/model selection, character appearance, counter-tase, crew loadout verification, Crew Management GUI compatibility and API guards, mask icon fallback, selection callbacks, menu labels, MenuSceneManager compatibility, preview texture switches, weapon parts and weapon spread including blueprint-part modifiers.

## Not verified in a live game

This environment cannot launch PAYDAY 2. The following still require testing in Update 37.1 with SuperBLT:

- Actual GUI creation, layout, focus and controller navigation.
- Loading/rendering of all three 3D character previews and equipped assets.
- Inventory browser navigation and selection callbacks.
- In-heist passive/active Crew Skills and Crew Abilities.
- Three-bot spawn behavior and AI weapon fire/statistics.
- Client/server synchronization and multiplayer stability.

Static and mocked tests do not prove runtime correctness. Report any new crash log with its exact game version and active mod list.
