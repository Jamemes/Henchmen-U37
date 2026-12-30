# Validation for 0.10.20-alpha

- `tests/team_ai_armor_damage_interval.lua`: seven armor intervals from 0 to 0.35 seconds; normal and host-received bullet damage share the timer, stronger hits bypass it, armor changes shorten the existing timer, native special damage remains. For identical random values, ordinary stagger severity is monotonically reduced across armor levels; ICTV returns the native no-animation damage-received result for light/moderate/heavy hurt. Actual fatal/bleedout/stun results are unchanged.
- `tests/crew_equipment_progression.lua`: progression checks use U37.1 armor unlock flags and actual level tree (including lower level armor unlocked out of order); ICTV requires basic Juggernaut. Raw load defers checks until `_load_done`. Respec, Infamy/reset and lazy reads reset only invalid equipment; player-crafted inventory and unrelated crew fields remain unchanged. Locked rows and cycling are gated.
- `tests/crew_dice_armor_icons.lua`: original dice asset uses source-alpha geometry; row center positions are local, cropped armor fits the label-safe content area, highlight does not create a duplicate, native player armor grid stays unchanged.
- Run all 29 standalone Lua tests and parse all 59 runtime/test Lua files. Check the install ZIP source bytes and CRCs. No live Diesel runtime is available.
- Live test: compare bots wearing suit and ICTV under sustained ordinary fire, check regular damage still occurs and ICTV does not play hurt animations; verify bleedout and taser reactions. Check all armor tiers at level/skill gates, respec Juggernaut, perform infamy/reset on a test save, and inspect crew rows and random/armor selectors.

# Validation for 0.10.19-alpha

- The supplied screenshot matched the previous 48×48 masks enlarged to display size. The new source masks retain 278,528 original 8-bit alpha values byte-for-byte from the supplied DDS cells (17 × 128 × 128).
- The native GUI renderer uses U37.1's actual safe-workspace screen pixel scale, coverage filtering on smaller icons, and 32 alpha intensities. Rectangle boundaries snap to a common pixel grid. Meshes are cached per icon, up to three resolutions.
- `tests/crew_art_resolution.lua` reconstructs the actual GUI rectangle output for every original icon, comparing each source-resolution pixel with its DDS alpha (maximum error 255/62); also checks exact half-size area filtering, fractional scale, high-resolution alignment, cache repeatability, and no overlaps. Worst observed rectangle count at 128×128 is 3,398; no texture registered for crew skills/abilities/Empty.
- Native crew grid and profile row regression remains covered by `tests/crew_art_native.lua`; 26 standalone test harnesses pass. The offline comparison (128px) reduced mean absolute alpha error versus source from 9.59 to 0.48 across 16 skill/ability icons.
- Live test: open both crew selectors and confirm clear icons at current resolution, change selections and return to Crew Management, verify Empty, Back/ESC, and menu responsiveness. No actual Diesel renderer was available during the mock tests.

# Validation for 0.10.18-alpha

The 0.10.17 in-game screenshot showed the native skill grid and equipped border without visible images. The crew grid now bypasses DDS registration/rendering entirely. The original white-alpha art is deterministically resampled to 48×48 and encoded in merged, nonoverlapping native rectangle runs by tools/build_crew_icon_art.py. Reconstruction is checked against every quantized input pixel.

- tests/crew_art_native.lua exercises the real startup helper (no skill/ability/Empty DDS registration), all 17 distinct icons, crew-row rendering and the native slot initialization bridge for eight visible skills; ordinary inventory remains unchanged.
- All 25 standalone Lua harnesses pass, all 54 Lua files parse, and both localization catalogs and manifest validate.
- Live visual check: open Crew Skill and Crew Ability lists, confirm all source icons are visible, select and remove a skill, verify the main Crew Management rows and Empty icon. This is not a live game test.

# Validation for 0.10.17-alpha

All 24 standalone Lua harnesses pass in separate texlua processes; all 52 Lua files parse. New and extended cases include:

- `tests/crew_main_menu.lua`: native Skills insertion, no Skills fallback, hidden root and root back callback.
- `tests/crew_icons.lua`: supported BLT and native DB registration paths, cache retrieval order, exact atlas rectangles, one retained reference per texture and unavailable-loader fallback.
- `tests/crew_icon_rendering.lua`: populated and empty skill/ability cards, missing texture and zero-size bitmap fallback, native inventory texture rect cropping.
- `tests/team_ai_movement.lua`: actual Team AI walk getter overrides, seven armor levels, run/walk/crouch, directions, wounded pose, weapon movement penalty, visual-independent armor, native enemy fallback.

The five original DDS files are included without conversion. For game testing: open Crew Management under Skills, confirm original atlas icons and Empty/add render in the crew rows and inventory selection, confirm no menu rows overlap, leave via Back and ESC then reopen. Test a suit bot and an ICTV bot on straight unobstructed paths, walking/running/crouching, host and client. Compare the speeds with an unskilled player using the same armor and weapon category. Actual game rendering, AI travel and multiplayer synchronization require the legacy game runtime; these tests use mocks.

# Validation for 0.10.16-alpha

All 21 standalone Lua harnesses passed in separate texlua processes. The new cases execute the actual updated hooks with mocked U37 services: default/custom/default selection, saved profile round trip, default mannequin mask and weapon, async resource generations, hidden/visible scene state, host/husk restoration, native menu navigation and localization, icon registration, factory damage, single-shot dispatch and fire cadence.

- `tests/default_selection.lua`
- `tests/preview_lifecycle.lua`
- `tests/crew_navigation.lua`
- `tests/crew_icons.lua`
- `tests/crew_crafted_firing.lua`

Prior regression suites also pass, including weapon part/spread, crew bonuses, armor variants, native inventory tabs, and texture switch lifecycle. These checks do not launch PAYDAY 2 or emulate the complete Diesel runtime. For live testing: open and close crew management with ESC and the back button; restore the stock mask/weapon after a crafted selection; change a skill without a model reload; verify all four original DDS assets load; equip Thanatos with a crafted blueprint, check single-shot cadence and damage, then compare host/client.

# Validation for 0.10.15-alpha

All 40 Lua files passed syntax checks and 16 standalone tests passed in separate texlua processes. The loader and inventory tests use a simulated game environment. The build also passed manifest, localization, hook path and ZIP integrity checks.

- Run each file in `tests/` from the project root using Lua. For the counter-tase test, pass `hooks/teamai_damage.lua` as the first argument.
- `crew_inventory_u37.lua` covers late manager initialization, changed BLT paths, wheel input, tab creation during construction, six crew grids, moving upgrades, player inventory isolation and closing a pending refresh.
- `crew_bonuses.lua` checks one to three AI teammates, bonus removal, revive targets and grenade rewards.
- A separate local check repeated the tab test with U37.1 callback binding, character population and weapon blueprint conversion functions. It passed.

## In-game checks still needed

1. Open the crew menu in Update 37.1. Cycle each row in both directions and reopen it after entering the regular inventory.
2. Check all three preview models. Equip a crafted primary and mask, change armor and move a skill between two profiles. Restart to check persistence.
3. Start an offline heist. Check three AI spawns, weapon attachments, damage, revive behavior and cleanup after leaving.
4. Check host and client synchronization in a private session with the same mod version.

## Historical results

# Static validation — 0.10.12-alpha

## Current build verification

- Parsed all 38 Lua files with the system Lua 5.4 parser (`luaL_loadfilex`): 38/38 passed.
- Ran all 14 standalone regression harnesses (13 general harnesses plus counter-tase): 14/14 passed. Added a runtime-mocked test that loads the actual ported GUI class and exercises the armor appearance cell, U37.1 armor sequence grid, selection persistence, mannequin refresh and native inventory-node opening.
- Compared direct `managers.blackmarket`, `managers.menu_scene`, and `BlackMarketGui` calls in the ported GUI against the Update 37.1 source and Henchmen hooks. No unresolved direct method references remain in the audited GUI/component files.
- Confirmed that modern-only player-style, glove, Crew Coin and crafted-unlock API names are absent from the GUI and compatibility bridge.
- `create_suit_button`, the suit picker, suit cycling and suit population now use only `tweak_data.blackmarket.armors[*].sequence` and the Henchmen `armor_variant` profile field. There is no call to `get_default_player_style()`.
- Reapplies the guarded compatibility layer immediately before constructing the GUI to protect against late-loaded menu modifications.
- Parsed `mod.txt` and both localization tables as JSON; all registered hook paths exist.
- Verified release archive structure and CRC with `ZipFile.testzip()`.

These checks are static and mocked. They do not launch PAYDAY 2, SuperBLT, Diesel GUI rendering, native resources or multiplayer.

# Static validation — 0.10.2-alpha

## Checked in this build

- `mod.txt` parses as JSON.
- Both localization files parse as JSON.
- Every path listed in `mod.txt` exists in the project.
- All custom localization keys referenced by the Lua hooks exist in the English and Russian tables.
- Every Lua hook parses successfully with the installed Lua 5.4 parser (`luaL_loadfilex`). This checks syntax only; it does not execute PAYDAY 2 engine APIs.
- The new `MenuSceneManager` and `MenuComponentManager` hooks are registered in `mod.txt`; every registered path exists.
- The Crew Management root node declares the `henchmen_u37` menu component, and the component is registered in `MenuComponentManager:init`.
- The armor-model picker contains only entries from Update 37.1 `tweak_data.blackmarket.armors`, and the in-game sequence helper guards missing model sequences.
- The preview code guards invalid/deleted character units and clears tracked weapon resources before replacing a preview model. These lifecycle paths still require in-game testing because resource callbacks and world-unit lifetime are engine-managed.
- The versioned `HU37` v5 packet format preserves empty fields when split with the game's `string.split(..., true)` helper and accepts v3 packets for mixed-version compatibility. This is important when a profile has only one crafted weapon, no custom ability/skill, or uses the default character mask.
- Armor model selection only applies a sequence after checking that the target unit exposes it; unsupported mission character assets safely retain their native appearance.
- The mask selection path checks that the crafted mask slot is unlocked and that both the crafted item and its mask definition exist.
- The mask appearance update changes the AI character's `mask_id`, `mask_obj`, and blueprint before TeamAIInventory preloads the mask. The refresh path is only called for a unit whose mask resource has already been initialized.
- The TeamAIBase skill/ability lifecycle harness checks that selected upgrades are acquired and removed exactly once as a bot is replaced or despawned.
- The crafted weapon fire path uses Update 248.2's NPC fire cadence (`Application:time()` and `auto.fire_rate`) and two-axis standing/moving spread model; its stat multiplier is the Update 37.1 `_spread` produced by the saved factory blueprint.
- The AP-ammo mock harness checks that the Update 37.1 deferred raycast queue is used to continue eligible AI shots after a penetrable hit.
- The Crew Regen harness checks the flat +0.5 HP regeneration tick while preserving Update 37.1's native percentage regeneration.
- The Quiet harness checks that the shared concealment calculation receives the crew modifier.
- Ability helper harnesses check crew-count tier values, cooldown readiness, and cooldown expiration.
- Ability-consumer harnesses exercise the Quick timer multiplier, Scavenger pickup multiplier, Inspire revive trigger and Counter-Strike response with mocked game objects.
- `tests/counter_tase.lua` checks the delayed counter callback, zero-damage reaction, cooldown and prevention of the native incapacitation callback; run it from the mod root as `lua tests/counter_tase.lua hooks/teamai_damage.lua`.
- `tests/armor_model.lua` checks HU37 v5 profile serialization, v3/v4 backward compatibility, and guarded armor-sequence application on units that do or do not expose the requested sequence.
- `tests/weapon_spread.lua` checks independent horizontal/vertical spread, standing/moving pose selection, fallback handling, and optional per-part `spread_multi` modifiers, including cache reuse and invalidation when the assembled blueprint changes. The modifier is cached per assembled blueprint to avoid repeated factory-part lookups during firing.
- `tests/weapon_spread_parts.lua` runs the NPC weapon hook with a mocked factory and checks summed part multipliers, forbidden blueprint parts, cache reuse and blueprint-change invalidation.
- `tests/preview_texture_switches.lua` checks that saved texture switches are applied after the native preview weapon callback, including the synchronous assembly case.
- `tests/weapon_parts.lua` checks independent blueprint part replacement, optional-part removal, forbidden dependency removal, factory allow-list and ownership enforcement, DLC entitlement plus inventory requirements for drop-only parts, free DLC parts, and rejection of removing a required part type.
- `tests/preview_texture_switches.lua` verifies that the native asynchronous weapon-preview callback still runs and that saved part texture switches are applied after assembly completes.
- Cable Guy harness verifies the crew-count tier is granted once and uses the modern ten-tie cap.

## Not tested in this environment

- Starting PAYDAY 2 Update 37.1 with SuperBLT and loading the mod.
- Whether every AI character asset exposes all seven armor model sequences; unsupported sequences are intentionally skipped without failing the loadout.
- Opening the main-menu entry, browsing the per-weapon attachment categories, and checking the custom panel layout at supported resolutions.
- Verifying the 3D preview unit models, animation poses, masks and asynchronous weapon assembly in the actual game.
- Spawning three bots on a heist.
- Actual factory assembly and firing with every weapon family / DLC weapon, including the new attachment editor selections.
- Host/client synchronization in multiplayer.
- Inspire, Scavenger, Quick, Cable Guy, Counter-Strike and Counter-Tase behavior in a live heist; these paths are mock/static checked only. Flashbang is not included.
- Saving and reloading profiles through a real game save.

Lua parsing with Lua 5.4 is not a substitute for testing against the game's LuaJIT runtime. See `README.md` for the current feature scope and remaining limitations.

- `tests/character_appearance.lua` reproduces the U37.1 `CriminalsManager` lookup contract (no `character_by_name()` method), tests custom/default mask application and loaded-mask refresh, and exercises the AI respawn post-hook.

- `tests/menu_labels.lua` builds the actual menu nodes with mocked Update 37.1 APIs and checks that visible menu text contains no localization `ERROR:` strings, weapon factory IDs, attachment IDs or inventory slot labels.

## 0.10.4-alpha crash regression check

- Confirmed the weapon unit resource load (`Idstring("unit")`, `DYN_RESOURCES_PACKAGE`) occurs before `World:spawn_unit` in `TeamAIInventory:add_unit_by_factory_blueprint`.
- Compared the load-before-spawn sequence against Update 37.1 `MenuSceneManager:set_character_equipped_weapon` and modern `HuskPlayerInventory:add_unit_by_factory_blueprint`.
- Runtime validation is still required in PAYDAY 2 Update 37.1; native engine access violations cannot be ruled out by static checks.


## 0.10.5-alpha interface changes

- Static review: the root component now lays out three fighter cards with six distinct equipment/crew cells each.
- Static review: cell click routing maps mask, armor, primary, secondary, skill and ability to their corresponding native Update 37.1 selection nodes, and the fighter header opens the profile selector.
- In-game verification still required: mouse hit-testing coordinates, component lifecycle while opening/closing child nodes, controller navigation, and actual item selection/preview behavior.
- This is a cell-based front end over native inventory lists, not a completed copy of the modern 248.2 thumbnail grid.


## 0.10.6-alpha AI weapon identity regression check

- Static assertion: crafted player weapon IDs are stored in `_hu37_weapon_id`; the NPC `_name_id` is not overwritten.
- Static assertion: the custom fire-rate, spread, damage-falloff and pellet-count paths read `_hu37_weapon_id` with the NPC ID as a fallback.
- This preserves `weapon_tweak_data().usage` for Update 37.1 TeamAILogicTravel/Assault, which use that NPC usage to obtain `weapon_range`.
- Runtime validation is still required: spawn bots with primary and secondary crafted weapons, force travel/assault logic transitions, and confirm no `weapon_range` nil errors.

## 0.10.7-alpha interface port
- Static inspection: the class loader checks for an existing native `CrewManagementGui` before loading the bundled original class.
- Compatibility fallbacks check each target class method before adding it; existing U37.1 methods are not replaced.
- The old three-card GUI has been removed from the menu component hook.
- The original GUI now opens native `BlackMarketGui` inventory grids for compatible categories; U37.1 armor sequences replace modern player-style customization.
- `tests/crewmanagementgui_compat.lua` checks that the bundled GUI loads only when the native class is absent and that existing methods are preserved while missing compatibility methods are added.
- Game runtime, multiplayer synchronization and controller navigation still require an in-game test on PAYDAY 2 Update 37.1.

## 0.10.7-alpha original GUI port checks

- Parsed the ported `CrewManagementGui`, compatibility layer, component bridge and menu hook with the available LuaTeX Lua parser.
- Validated `mod.txt`, English localization and Russian localization as JSON.
- Confirmed from the Update 37.1 source tree that `CrewManagementGui` is absent while `MenuComponentManager`, `BlackMarketGui`, `BlackMarketGuiSlotItem` and `WalletGuiObject` are present.
- Confirmed that the component bridge reuses Update 37.1 menu and inventory classes and registers the fallback component only when the bundled `CrewManagementGui` is the one loaded.
- Confirmed the modern crew weapon category allow-list: assault rifles, LMGs, shotguns, SMGs and sniper rifles.
- Runtime validation is still required. The game, in-game inventory callback flow, controller focus, mannequin rendering and multiplayer were not run in this environment.


## 0.10.8-alpha CrewManagementGui startup regression

- Added the Update 37.1 fallback for the modern misspelled `BlackMarketManager:verfify_crew_loadout()` API after the Henchmen loadout methods are attached to the target class.
- Preserves a native implementation when present; the fallback only validates the three HU37 profiles and clears references to removed crafted items or missing definitions.
- The original GUI now checks for the method before calling it and protects the call with `pcall`, both during initialization and close.
- Static/runtime harness checks are not a substitute for reopening Crew Management in PAYDAY 2 Update 37.1.

- `tests/crew_loadout_verification.lua` checks that the BlackMarketManager hook installs the absent Update 37.1 `verfify_crew_loadout` method, clears stale profile selections, defaults unknown armor safely, and preserves an existing native method.


## 0.10.9-alpha full CrewManagementGui API audit

- Compared every direct manager method called by the ported `CrewManagementGui` with the Update 37.1 source tree and the modern 248.2 source tree.
- Native U37.1 APIs reused by the live flow: `MenuManager:open_node/back/active_menu/is_pc_controller`, `LocalizationManager:text/to_upper_text`, `BlackMarketManager:get_crafted_category_slot/get_mask_name_by_category_slot/get_weapon_name_by_category_slot`, `BlackMarketGui:populate_weapon_category/populate_masks/populate_characters`, and the normal `CoreEnvironmentControllerManager:set_dof_distance` / `GenericSystemMenuManager:show` APIs.
- Henchmen-owned implementations reused by the live flow: the three profile getters/setters, crafted weapon/mask selection, loadout validation, and `MenuSceneManager:set_henchmen_profile_preview/update_henchmen_previews`.
- Modern-only `MenuSceneManager` calls (`get_henchmen_character`, `set_henchmen_loadout`, `set_henchmen_visible`, `set_henchmen_player_override`) now have guarded class fallbacks in the MenuSceneManager hook and a second per-instance existence check before GUI construction.
- The preview name is recorded per profile and returned before falling back to the selected profile character or a default model. The GUI also uses its own safe accessor rather than making an unconditional call to the modern getter.
- Modern player-style and glove callbacks are routed to Update 37.1 armor-sequence selection or disabled where the U37.1 AI mannequin has no equivalent. The active suit picker does not call modern player-style, glove, Crew Coin, or crafted-unlock APIs.
- `tests/crewmanagementgui_compat.lua` now tests the exact missing scene API and the per-instance hook-order guard.
- Static API comparison is not an in-game runtime test; inventory node creation, three mannequin visibility, resource callback completion, mouse/controller navigation and multiplayer still require PAYDAY 2 Update 37.1 testing.


## 0.10.9-alpha API audit and callback regression

- Added `CREW_MANAGEMENT_API_AUDIT.md`, a class-by-class comparison of the ported 248.2 CrewManagementGui with the Update 37.1 source, including the native methods reused and the modern-only methods supplied by guarded compatibility adapters.
- The scene hook adds the modern CrewManagementGui method names only when Update 37.1 does not provide them; the menu component performs a second check on the live manager instance before creating the GUI.
- The preview getter prioritizes the actual character recorded for each mannequin profile.
- The original UI's weapon/mask/skill/ability selection callbacks now distinguish equip and unequip explicitly. Added `tests/crewmanagementgui_selection.lua` to catch the Lua `and nil or` selection bug.
- The optional `WalletGuiObject` require now matches Update 37.1's lowercase filename.
- Runtime validation remains required in PAYDAY 2 Update 37.1; static tests do not emulate the engine's menu scene, asset loading, input dispatch or multiplayer.


## 0.10.9-alpha extended missing-API scan

- Scanned every `managers.*:method()` call in the ported CrewManagementGui, its compatibility layer and the MenuComponentManager bridge against the Update 37.1 Lua/core source and Henchmen-U37 hooks.
- Seven modern-only BlackMarketManager API names remain textually present only inside original method bodies which are replaced by Update 37.1 adapters before component creation. The compatibility test now asserts those adapter methods are installed.
- Confirmed all referenced MenuSceneManager, MenuManager, LocalizationManager, GenericSystemMenuManager and CoreEnvironmentControllerManager methods are native or supplied by the mod.
- The source scan and mock tests do not validate engine-managed GUI creation, rendering, input, or multiplayer in a live game.

- `tests/crewmanagementgui_compat.lua` also verifies live-instance `get_mask_icon` installation, preservation of an existing instance method, and Update 37.1 `character_locked` mask schema handling.


## 0.10.11-alpha regressions

- `tests/crewmanagementgui_mask_icon.lua` exercises the exact `CrewManagementGui:_hu37_get_mask_icon` call path with no live manager method and with a throwing method. It checks the U37.1 `character_locked` mapping and DLC bundle paths.
- `tests/crew_loadout_verification.lua` also checks that the BlackMarketManager hook provides a class-level icon fallback inherited by a newly-created instance.
- `tests/crewmanagementgui_compat.lua` asserts the modern weapon-buy callback is disabled on Update 37.1, where `BlackMarketGui:open_weapon_buy_menu` is absent.
- The active GUI path now uses protected icon helpers for mask, character and weapon tiles. Compatibility-only crew predicates go through the live-instance/class dispatcher, including the previous/next slot cycling callbacks. Unused modern-only suit/glove/Crew Coin methods remain overridden by U37.1 armor/skill/ability adapters before GUI creation.
