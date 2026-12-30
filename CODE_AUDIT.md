# Code audit for 0.10.23-alpha

Baseline: 0.10.22-alpha, commit `efb08ad36d297461b83aa778b6936ff8b707d04d`.

## Results

- The 32 duplicate CrewManagementGui methods in the delayed compatibility file were removed as duplicate implementations. The ported class now has one canonical implementation for pages, skill/ability selection, character priority, armor, weapon/mask browsing and their callbacks.
- Removed the unreachable modern weapon-purchase population helper and unused native custom-info callback, after checking the actual Update 37.1 BlackMarketGui named callback path.
- Removed unused font/temporary variables, dead helper and unused regeneration function reference. Simplified redundant pickup multiplier initializers.
- Removed the 128×128 duplicate dice mask from the shared runtime atlas. Its dedicated 64×64 source-alpha rendering remains identical (754 rectangles); the exact source fixture is now test-only.
- Runtime Lua changed from 11,134 to 10,375 lines (759 fewer, approximately 6.8%).
- Luacheck (source pinned at `2f764bdcabe8b7c19deadf0e9bb2adc19df1a4c5`, Lua 5.1 standard) reported 125 to 81 non-game-global/static-style-filtered warnings, with zero syntax errors. No unused local-variable or overwritten-unused-value warnings remain. The remaining 81 are callback arguments, loop values, and benign local shadowing; these were not removed blindly.

## Intentionally retained

- The manager-level conditional API fallbacks and live instance dispatchers are still necessary for classic BLT hook load order, as shown by historical missing-method regressions. They only run if the relevant game/mod method is missing.
- The text-menu fallback retains secondary weapons and weapon attachment choices; it is not normally shown over the visual crew interface.
- The original texture-independent icon renderer, per-unit weapon/armor compatibility, progression/Infamy validation, native Wolf MP5 recovery, three-bot profile slots, save keys and HU37 network payload remain intact.
- Existing historical release archives were not deleted.

## Verification

All 30 standalone Lua regressions were run against the consolidated class and its native adapter. Tests now assert that delayed compatibility does not replace already-defined GUI methods. The U37.1 runtime itself was not available, so rendering, heists and multiplayer still require live validation.
