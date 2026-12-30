# Changelog

## 0.10.25-alpha

- Fix the underlying Crew Skill and Crew Ability icon loader failure on classic SuperBLT: global dofile executes scripts but discards all return values. The mask data and renderer installer now register through the shared mod namespace, so the original artwork initializes without relying on module return values.
- Retain the original 128x128 source alpha masks, native grid rectangles, quality filtering, and Armor/weapon-warning fixes.
- Log successful artwork initialization and missing loader data. Extend the full picker regression to simulate classic SuperBLT dofile dropping all results; all 30 Lua tests pass. Live Diesel rendering still requires confirmation.

## 0.10.24-alpha

- Fix invisible Crew Skill and Crew Ability picker images by using U37.1's native per-row slot class and non-textured mini-icon rectangle drawing, rather than an early global slot constructor hook. Original source artwork and screen-resolution filtering are retained; unavailable geometry falls back to readable names.
- Rename Armor Model to Armor throughout the English and Russian crew menus.
- Prevent overlapping incompatible-weapon warning and lock icon in the crew inventory details; keep the lock indicator on the weapon tile.
- All 30 standalone Lua tests pass, including late native slot definition/reload and both crew grids. Actual in-game rendering still requires validation.

## 0.10.23-alpha

- Code audit: consolidate 32 duplicated crew menu implementations into the ported class; stop the delayed compatibility hook from overwriting them. Remove the unreachable modern weapon-buy helper, dead locals, and duplicate dice mask data. Preserve all guarded native and fallback manager paths.
- Rename the public mod, ZIP and install root to Henchmen while keeping saved crew profile keys and network payload compatibility.
- Add the SuperBLT automatic update identifier and separate metadata branch; include a player-friendly English description.
- All 30 standalone Lua tests pass, including direct GUI loading, delayed native adapters, default equipment, armor progression, queue behavior and three-slot dice rendering. Live gameplay still requires testing.

## 0.10.22-alpha

- Fix Wolf losing his native MP5 during default equipment restoration: U37.1 stores his only primary in physical NPC slot 1, and the previous empty-secondary cleanup deleted it. Preserve that weapon and move it to logical slot 2 only when a separately equipped secondary requires slot 1.
- Assign crafted primary/secondary to their intended per-instance inventory slots and retain the correct equipped logical category. Restore stock when custom weapon assembly fails, repair stale/empty selections, and reuse existing weapons on native husk synchronization.
- Guard Team AI travel and assault entry/update against missing weapons or weapon ranges by recovering actual stock equipment and its native range. Do not invent a range or change enemy AI.
- Add regression tests for Wolf’s precise native slot, default reset, mismatched factory slots, failed factories, husk sync and the reported nil weapon_range errors. 30 Lua tests pass; live gameplay remains to be tested.

## 0.10.21-alpha

- Fix Character Priority showing Automatic character labels instead of dice. Draw the original 64×64 dice directly in the native row from 754 exact-alpha nonoverlapping rectangles. The random slot has no dependency on the shared crew-art helper or missing modern texture and no text fallback.
- Test the actual three-profile priority population when the helper is missing, stale or errors, reconstruct each displayed icon against the original source, and retain existing armor/weapon behavior. All 29 Lua tests pass.

## 0.10.20-alpha

- Scale the native Team AI bullet damage interval with equipped armor: 0 / 0.04 / 0.08 / 0.12 / 0.18 / 0.25 / 0.35 seconds for levels 1–7. Host-received bullet reports share the same interval; the classic stronger-hit exception and actual damage amounts remain intact.
- Gradually reduce ordinary hurt animation severity as armor improves. ICTV suppresses ordinary hurt animations completely using the native damage-received result. Real bleedout, death, taser, arrest and other special reactions remain unchanged.
- Restrict crew armor to the player’s native U37.1 unlocks and level. ICTV requires the basic Juggernaut skill. Locked items are visible but cannot be equipped through grids, cycling or direct loadout selection.
- Verify saved primary/secondary and armor choices after progression is fully loaded, after weapon/armor upgrade revocation and after Infamy/reset. Restore only now-unavailable equipment to default; preserve player inventory and other crew profile selections.
- Use the original supplied random-character dice icon through the texture-independent renderer, fix cumulative row coordinate overlap and crop padded armor images to the actual visible area. Keep the equipped label clear and leave regular player armor inventory unchanged.
- Add regression coverage for all seven armor tiers, host sync, stagger suppression, progression/reset and the crew icon/armor layout. All 29 standalone Lua tests pass; live gameplay and rendering still require confirmation.

## 0.10.19-alpha

- Restore full 128×128 source alpha masks for all 17 Crew Skill, Crew Ability and Empty icons instead of upscaling 48×48 images. Preserve the original artwork and increase alpha precision from 8 to 32 intensity values.
- Filter masks to the real screen-pixel scale, align neighboring geometry edges, and cache a bounded number of icon sizes. Preserve the texture-independent rendering path so injected DDS files cannot make the menu invisible again.
- Verify all icon masks against the original DDS, exact-size and downsampled alpha accuracy, non-overlapping geometry, cache reuse, both crew UI entry points and unchanged ordinary inventory. 26 standalone Lua tests pass. Actual game rendering remains to be tested.

## 0.10.18-alpha

- Bypass the injected texture path that still rendered crew skill and ability grids fully transparent in the reported U37 screenshot. Render the actual original DDS white-alpha artwork (including Empty) through native GUI rectangles, with no texture-cache or atlas sampling dependency.
- Preserve all 17 source icon silhouettes with deterministic 48×48 alpha-mask geometry, retain localized fallback text, and leave ordinary inventory item rendering unchanged.
- Verify startup, all 17 distinct icon shapes, crew-row rendering and all eight grid cells in a texture-independent regression. All 25 Lua tests and 54 syntax checks pass; live Diesel engine validation remains pending.

## 0.10.17-alpha

- Rename the localized start-menu entry to Crew Management and insert it directly after Skills using U37.1's native menu API. Hide the ported root's native rows and background to eliminate overlapping legacy options, while preserving native Back/ESC, inventory visits and normal menu restoration.
- Register and synchronously retrieve the original ability/skill atlases into the Diesel texture cache before drawing. Retain a single cache reference per texture and use U37's native bitmap texture-rect API for inventory tile cropping. Include the original Empty/add DDS from the supplied guis.zip; provide localized text instead of zero-sized or unavailable images.
- Match Team AI movement to unskilled U37.1 player walk, run and crouch speeds using the selected armor's actual movement multiplier and equipped weapon category penalty; record the armor independently of the visual model. Preserve enemy movement, navigation links, native animation and synchronization, and do not inherit personal player effects.
- Add regression tests for native menu insertion and hidden root navigation, icon rendering and texture-cache loading, and all seven armor movement levels. All 24 standalone Lua tests pass; live Diesel rendering and movement testing remain outstanding.

## 0.10.16-alpha

- Make the stock mask an explicit selectable, persistent `character_locked` loadout option, including switching custom masks back to stock. Resolve the actual crew character's native mask instead of the player's equipped character, and restore default weapon choices without modifying the player's crafted inventory.
- Restore default weapon previews using the matching player factory and default blueprint; restore native AI weapons on host and husk clients. Guard asynchronous mask/weapon callbacks against stale requests and retain existing mannequin/pose while the changed equipment streams.
- Fix back/ESC navigation by preserving U37 numeric input focus, add a localized back action, keep the crew scene across native inventory visits, and refresh only the changed visual slot. Skill/ability changes update cards without rebuilding 3D previews.
- Load English/Russian catalogs explicitly when the classic BLT localization array is not processed. Localize missing menu/equipment labels and preserve ordinary hyphens in Russian.
- Use the four original DDS textures from the provided guis.zip: ability and skill atlases, mouse legend and crew menu icon. Register compatible textures through native/BLT asset APIs and retain safe native fallbacks if the asset loader is unavailable.
- Restore the selected crafted player's weapon damage curve, factory part deltas, damage modifier, actual fire-mode and firing interval for crew AI. Thanatos uses its single-shot 1.5-second interval and correct damage instead of NPC automatic fire and NPC damage. Preserve native noncrafted weapon, AI targeting, synchronization and unlimited-AI-ammo paths.
- Add regression tests for default selection and serialization, preview/resource lifecycle, mouse/back/native inventory navigation, localization, original icon registration and weapon-mode/damage/cadence. All 21 standalone Lua harnesses pass. Live 37.1 engine and multiplayer tests remain outstanding.

## 0.10.15-alpha

- Capture the Henchmen directory when BLT registers the hook. Install adapters after the managers load and keep them across menu refreshes.
- Bind all six inventory tabs to the U37 BlackMarketGui instance during construction. Limit actions to the crew profile and keep crafted player equipment intact.
- Support U37 weapon categories, preserve the order of skills and abilities, and skip missing definitions without leaving gaps in the grid.
- Use U37 HUD icons, localized English and Russian bonus descriptions, and separate assignment and removal buttons.
- Refresh the crew menu after wheel input. Move a selected bonus between profiles as in Update 250.1.
- Resolve Inspire from the revive objective and grant a grenade on the 35th eligible kill for Generous.

## 0.10.14-alpha

- Deferred CrewManagementGui compatibility installation until the component is opened, after `BlackMarketManager` has been initialized. This removes the early `BlackMarketManager == nil` load crash.
- Made the compatibility adapter safe when manager classes are not yet available, while preserving native methods when they exist.
- Added a guarded BlackMarketManager boolean dispatcher so missing compatibility methods cannot cause a nil-function call in ability, skill, weapon, or mask cycling.
- Fixed the Update 37.1 `populate_characters` callback to tolerate the native callback signature that omits the GUI argument.
- Added regression coverage for early adapter loading and nil-GUI character population.

## 0.10.13-alpha
- Corrected crafted-weapon AI spread to match the modern `NewNPCRaycastWeaponBase` model while retaining Update 37.1 NPC identity and AI usage data.
- Added per-blueprint aggregation of numeric `spread` part modifiers and horizontal/vertical `spread_multi` values, excluding forbidden parts and caching the result until the assembled blueprint changes.
- Added a regression harness verifying the selected weapon's base spread index, part modifiers, forbidden-part exclusion, cache reuse, and invalidation after a blueprint change.
- Static validation: 38 Lua files parsed and 14 regression harnesses passed. Live PAYDAY 2 runtime and multiplayer testing remain outstanding.

## 0.10.11-alpha
- Fixed the recurring `get_mask_icon` crash at the call site: the ported GUI now safely calls an available manager method and falls back directly to the verified Update 37.1 tweak-data path. A missing, inaccessible or throwing manager method can no longer abort `CrewManagementGui:init`.
- Added a second `get_mask_icon` fallback in the `BlackMarketManager` hook itself and installs it on newly-created manager instances when needed, while preserving native/third-party methods.
- Applied the same safe lookup pattern to character and weapon icon methods used during initial GUI construction, preventing equivalent missing-method crashes in those slots.
- Added a class/instance dispatcher for compatibility-only crew predicates (`is_crew_item_unlocked`, `is_weapon_category_allowed_for_crew`, and `crafted_mask_unlocked`) and routed every GUI use of those predicates through it.
- The manager preflight now copies every required compatibility method onto the live instance when possible and retains the class-call fallback when the engine object rejects instance assignment.
- Disabled the modern weapon-buy node path, which Update 37.1 `BlackMarketGui` does not implement and which is not part of the crafted-inventory-only Henchmen workflow.
- Added regression harnesses for missing and throwing live-instance mask icon methods, DLC texture bundle paths and `character_locked` U37.1 data.
- Re-ran all Lua syntax checks and the complete standalone test suite; the tests use Lua 5.4 harnesses and do not emulate Diesel engine runtime behaviour.

## 0.10.10-alpha
- Fixed the Update 37.1 runtime failure where the live `managers.blackmarket` instance did not expose `get_mask_icon`, even though the class-level compatibility shim had been loaded.
- Added a per-instance API guard before constructing the original Crew Management GUI; it preserves any native/third-party implementation.
- Corrected the `character_locked` icon fallback for Update 37.1, whose `character_locked` table maps characters to unit resource paths rather than mask IDs.
- Added a regression test for instance-level method lookup and DLC mask icon paths.

- Audited the ported CrewManagementGui against the actual PAYDAY 2 Update 37.1 Lua source, including MenuSceneManager, BlackMarketManager, BlackMarketGui, MenuComponentManager and WalletGuiObject.
- Added conditional MenuSceneManager fallbacks for the modern Henchmen preview API. The fallback resolves the actual HU37 profile preview character and delegates loadout/visibility to the existing three-mannequin preview system; native methods are never overwritten.
- Added a per-instance API check immediately before GUI construction to account for class/hook load order, plus a safe character resolver in the GUI itself.
- Added regression tests for the missing scene API, native implementation precedence and compatibility installation on a live manager instance.
- Fixed equip/unequip callbacks for weapons, masks, crew skills and crew abilities. The previous Lua `value and nil or fallback` expression could never return `nil`, so it could not clear a selected slot.
- Added a class-by-class API audit document and callback regression test. Static verification does not replace in-game Update 37.1 testing.

## 0.10.8-alpha
- Fixed the reported startup crash when the original CrewManagementGui calls `BlackMarketManager:verfify_crew_loadout()`, an API absent from Update 37.1.
- Added a version-checked fallback to the Henchmen BlackMarketManager hook, after its profile loadout methods are attached. Existing native implementations remain untouched.
- The GUI also guards verification calls during initialization and close, and logs verification failures instead of aborting menu startup.

## 0.10.7-alpha
- Replaced the temporary three-card menu with the original modern PAYDAY 2 `CrewManagementGui` class.
- Added class/method existence checks so native implementations take precedence and compatibility shims are only installed when missing in Update 37.1.
- Connected the original component lifecycle and input handling to Update 37.1's `MenuComponentManager`.
- Reused the native Update 37.1 `BlackMarketGui` inventory grid for weapons, masks, crew skills, crew abilities, characters and armor variants.
- Adapted the original suit slot to Update 37.1 armor model sequences.
- Preserved the existing three-character 3D mannequin preview and profile-backed equipment storage.
- Fixed the upstream `select_anim_text` instant-animation path referencing undefined dimensions.

# Changelog

## 0.10.6-alpha - 2026-12-28

- Fixed a Team AI combat-logic crash caused by replacing the NPC weapon base `_name_id` with a player weapon ID. Update 37.1's TeamAILogicTravel and TeamAILogicAssault resolve NPC `usage` and `weapon_range` through `weapon_tweak_data()`; player weapon tweak entries do not provide the required NPC usage data.
- Preserve the NPC weapon identity and its native use setups for AI behavior, while storing the selected crafted weapon ID separately as `_hu37_weapon_id` for fire cadence, spread, damage falloff and pellet-count calculations.
- This addresses the missing `weapon_range` path reported in the supplied log. Live in-game validation is still required.


## 0.10.2-alpha

- Fixed the Update 37.1 AI spawn crash: removed calls to the unavailable `CriminalsManager:character_by_name()` API and use the actual static-data, mutable-data and live-unit lookups.
- Fixed the respawn hook to read AI state from the table returned by `character_data_by_name()`.
- Reorganized the Crew Management options into four clear pages: fighter selection, appearance, weapons, and skills/abilities.
- Removed visible inventory slot numbers from weapon and mask choices; selections are identified by their localized item names and an equipped marker.
- Added safe localization handling throughout the menu and profile cards. Missing keys now use readable fallback labels instead of showing `ERROR: ...` or internal weapon, attachment, mask, skill and ability IDs.
- Updated profile cards to use fighter labels and added regression harnesses for menu and preview labels.
- Hardened mask-name lookup against invalid crafted mask data and corrected independent primary/secondary selection-state handling.
- Profile cards now identify an unassigned slot as the default AI weapon rather than reporting it as an unknown weapon.


## 0.10.1-alpha

- Fixed AI spawn crash caused by calling the nonexistent Update 37.1 `CriminalsManager:character_by_name()` method.
- Resolve character static data, mutable data and live unit through the actual U37.1 methods: `character_static_data_by_name()`, `character_data_by_name()` and `character_unit_by_name()`.
- Fixed the respawn hook to read the AI flag from the table returned by `character_data_by_name()`, rather than expecting a modern character wrapper.
- Added a regression harness for custom/default mask application, loaded-mask refresh, unknown characters and AI respawn.


## 0.10.0-alpha

- Added independent primary and secondary weapon attachment editors for every Henchmen profile.
- Attachment options are sourced from each weapon's Update 37.1 NPC factory, not from a generic global list.
- Replacing an attachment validates factory support, player ownership/DLC access, optional part types, forbidden-part rules, assembled dependencies and blueprint serialization before saving.
- DLC drop attachments now require both an unlocked DLC entitlement and the corresponding inventory item; free DLC parts remain selectable without a drop.
- Editing a bot's attachment blueprint does not modify the player's original Crafted weapon or inventory slot.
- Removed texture-switch snapshots for parts that are no longer present after a blueprint edit.
- Retained per-part texture-switch snapshots in the versioned HU37 v5 loadout packet; older v3/v4 packets remain readable.
- Applied texture switches after the menu weapon finishes assembly, including the asynchronous resource callback path.
- Added the optional modern per-part `spread_multi` accumulation to the two-axis NPC spread model, with blueprint-level caching.

## 0.9.0-alpha

- Replaced isotropic crafted-weapon spread with the modern Team AI two-axis spread model, including separate X/Y spread and standing/moving posture values.
- Uses Update 37.1's assembled `_spread` value, which already includes the selected weapon's factory-blueprint part statistics, instead of a generic NPC spread value.
- Matched the modern NPC fire cadence to `Application:time()` and the source weapon's `auto.fire_rate`; player-only temporary and skill fire-rate boosts are no longer incorrectly applied to AI.
- Uses the weapon's declared pellet count and the game's one-ray fallback instead of assuming six pellets for shotguns without a `rays` definition.
- Preserves crafted weapon fire animation where the source weapon defines one.

## 0.8.0-alpha

- Added per-profile Update 37.1 Armor Model selection (seven native armor geometry sequences).
- Added guarded application to the three menu mannequins and to spawned/networked AI units only when their model exposes the requested sequence.
- Bumped the HU37 outfit payload to v4; the receiver remains compatible with v3 payloads.
- Added English and Russian labels and armor model summaries to the three profile cards.
- This is not modern player-style/suit/glove support.

## 0.7.0-alpha

- Added a dedicated Crew Management scene with three 3D AI character previews using the Update 37.1 MenuSceneManager.
- Added three profile summary cards for character, mask, primary/secondary weapons, Crew Skill and Crew Ability.
- Reused Update 37.1’s shared menu mannequin and native material sequences for Dallas, Wolf, Hoxton and Chains; auto profiles show representative models without changing their in-heist automatic character selection.
- Kept the preview scene active while navigating into the native character, mask, weapon, skill and ability pickers; preview changes apply to the corresponding profile as soon as the selector is confirmed.
- Added scene entry/exit visibility restoration so the player and lobby characters are hidden while the three previews are shown and restored afterward.
- Kept profile pickers in native menu nodes to preserve Update 37.1 keyboard/controller navigation.
- Added explicit preview cleanup for asynchronously loaded masks and weapon resources when profile characters or loadouts change.
- Suit/player-style and gloves selection remain unavailable because the modern preview API is absent from the Update 37.1 base.

## 0.6.0-alpha

- Added the Counter-Tase ability using Update 37.1's native TeamAI tase transition, delayed counter reaction, shared cooldown and recovery callback.
- Added the missing zero-damage `CopDamage:force_hurt` listener path required for the counter-tase reaction.
- Removed the not-yet-compatible Flashbang entry; Update 37.1 does not contain the modern concussion projectile runtime.
- Added static/mock coverage for Counter-Tase scheduling, recovery and cooldown behavior.

## 0.5.0-alpha

- Added active Crew Abilities: Inspire, Scavenger, Quick, Cable Guy and Counter-Strike.
- Added shared ability cooldowns and active-crew tier calculation to Update 37.1.
- Inspire can instantly complete an AI revive objective when its shared cooldown is ready.
- Scavenger increases ammo pickup amounts; Quick shortens normal interaction timers without speeding up pager interactions.
- Cable Guy grants the matching crew-count tier of cable ties once per mission; Counter-Strike can counter a SPOOC attack when ready.
- Kept Crew Boosts unavailable until their full runtime consumers are ported.

## 0.3.0-alpha

- Added a crafted-mask selector to each of the three Henchmen profiles.
- Added validation for unlocked mask slots and valid crafted-mask definitions.
- Captures each selected mask's color, pattern and material blueprint rather than relying on a live inventory slot.
- Extended the `HU37` network payload to v3 to synchronize mask IDs and mask-blueprint IDs.
- Applies profile appearance data before the native TeamAI mask preload on the host and refreshes an already-loaded default mask on clients.
- Kept the menu localized in English and Russian.

## 0.2.1-alpha

- Added three independently saved profiles and preferred character selection.
- Added primary and secondary crafted weapon snapshots and NPC factory assembly.
- Added custom player-weapon stat routing for supported Team AI NPC weapon bases.

## 0.4.0-alpha

- Added per-profile Crew Skill and Crew Ability selectors.
- Backported all eight passive Crew Skills and wired their effects into Update 37.1 player stat calculations: health, armor, dodge, health regeneration, stamina, movement penalty, reload/swap speed, concealment and throwable regeneration.
- Added per-unit acquisition and cleanup of crew upgrades on TeamAIBase so despawning or replacing a bot does not leave stale bonuses behind. Duplicate passive skills and abilities are prevented across the three profiles.
- Added the Armor-Piercing Ammunition ability and an Update 37.1 TeamAIInventory updater so existing and newly equipped AI weapons receive the AP-round state.
- Other modern active abilities and Crew Boosts remain unported.

## 0.8.0-alpha

- Added per-profile Update 37.1 Armor Model selection (seven native armor geometry sequences).
- Added guarded application to the three menu mannequins and to spawned/networked AI units only when their model exposes the requested sequence.
- Bumped the HU37 outfit payload to v4; the receiver remains compatible with v3 payloads.
- Added English and Russian labels and armor model summaries to the three profile cards.
- This is not modern player-style/suit/glove support.

## 0.10.4-alpha - 2026-12-28

- Fixed the native access-violation path in custom Team AI weapon creation: the weapon unit resource is now synchronously loaded through `managers.dyn_resource` before `World:spawn_unit`, matching the Update 37.1 menu-scene weapon loading path and the modern HuskPlayerInventory factory path.
- Kept the original TeamAIInventory registration path for equipped weapons, visibility, and AP-ammo handling.
- This is a targeted crash fix; it does not claim to complete the original modern Crew Management GUI port.


## 0.10.5-alpha - 2026-12-28

- Reworked the Crew Management overlay into three side-by-side fighter cards with separate equipment cells for mask, armor, primary weapon, secondary weapon, Crew Skill and Crew Ability.
- Clicking a cell selects that fighter profile and opens the matching native Update 37.1 inventory/selection node, rather than requiring users to navigate a long text list.
- Clicking a fighter header opens the profile selector.
- Added English and Russian instructions for the new cell-based layout.
- The selection lists are the existing native menu nodes; this change does not yet reproduce the modern 248.2 3D item-grid browser or item thumbnails.


## 0.10.12-alpha
- Removed all active dependencies on modern player-style APIs from the Crew Management GUI. Update 37.1 uses the native armor-sequence system for the appearance slot.
- Implemented armor variant display, selection, cycling, and inventory population directly in the ported GUI class.
- Replaced modern weapon/mask/custom inventory population calls with Update 37.1 BlackMarketGui APIs.
- Removed legacy calls to missing crew-item currency APIs and weapon_unlocked_by_crafted from active GUI paths.
- Reapplied the guarded compatibility layer immediately before GUI construction to protect against late-loaded menu mods.
