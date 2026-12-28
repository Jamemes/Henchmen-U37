# Validation — 0.10.14-alpha

| Check | Result |
|---|---:|
| Lua files parsed | 38 / 38 |
| Lua syntax errors | 0 |
| Regression scenarios | 15 / 15 passed |
| Standalone test files | 14 |
| ZIP entries | 45 |
| ZIP CRC check | passed |

Regression coverage includes armor model selection, character appearance, counter-tase, crew loadout verification, Crew Management GUI compatibility and manager API guards, mask icon fallback, selection callbacks, U37.1 armor API, menu labels, MenuSceneManager compatibility, preview texture switching, weapon parts and weapon spread including blueprint-part modifiers.

## 0.10.14-alpha fixes

- Delayed Crew Management compatibility installation until the GUI is opened and the relevant game manager class exists.
- Made the compatibility file safe to evaluate before Update 37.1 has defined BlackMarketManager and related GUI classes.
- Guarded crew_blackmarket_boolean lookups so missing methods do not cause a nil-call during page navigation.
- Made populate_characters tolerate the U37.1 callback path where the optional gui argument is nil, with a guarded fallback to the active BlackMarketGui.

## Not verified in a live game

This environment cannot launch PAYDAY 2. The following still require testing in Update 37.1 with SuperBLT:

- GUI creation, layout, focus and controller navigation.
- Loading/rendering all three 3D character previews and equipped assets.
- Inventory browser navigation and selection callbacks.
- In-heist passive/active Crew Skills and Crew Abilities.
- Three-bot spawn behavior and AI weapon fire/statistics.
- Client/server synchronization and multiplayer stability.

Static and mocked tests do not prove runtime correctness. Report further crashes with the exact game version, full stack trace and the affected mod list.
