# Henchmen

Bring the modern Crew Management experience to classic PAYDAY 2 (Update 37.1). Customize up to three AI teammates, including their preferred heisters, masks, weapons, armor, skills and abilities, from the Crew Management menu.

See [the mod description](DESCRIPTION.md) for a player-friendly overview.

## Installation

[Download the 0.10.25-alpha build](https://github.com/Jamemes/Henchmen-U37/raw/refs/heads/main/dist/Henchmen-0.10.25-alpha.zip). Extract the archive into the PAYDAY 2 `mods` directory with a compatible SuperBLT installed. Check that `mods/Henchmen/mod.txt` is directly inside the mod folder. Restart the game and open **CREW MANAGEMENT** below **SKILLS**.

**Existing installations:** If you installed the mod under its previous name, remove the old mod folder before extracting the new `Henchmen` folder. Keep only one active copy. The crew profile save fields and network format are unchanged.

**Automatic updates:** Starting with version 0.10.23-alpha, SuperBLT can check for releases automatically. Install a current build manually once if upgrading from a build earlier than 0.10.23-alpha. For a Git checkout, continue using `git pull --ff-only` instead of the ZIP updater.

## Source baselines

- Target game source: `steam-test1/Payday-2-Pre-Update-153`, commit `4673cae37a2e99a5e69f136acd09939ec95eb286` (`37.1`, 2024-01-05).
- Original port baseline: `steam-test1/Payday-2-LuaJIT-Complete`, commit `e3a8b6168a8dca75ebe741cd77babd1080904032` (`248.2`, 2026-09-25).
- Crew selection, weapon category and upgrade value checks against Update 250.1 used [this revision](https://github.com/steam-test1/Payday-2-LuaJIT-Complete/commit/f5715bdb25303d18d08fe1d1a5e0f0d8b959fde6).

## Current alpha scope (0.10.25-alpha)

- Adds a **CREW MANAGEMENT** entry immediately after **SKILLS** in the start menu and ports the original modern PAYDAY 2 `CrewManagementGui` screen when the target build does not provide it natively.
- Reuses Update 37.1's existing `MenuComponentManager`, `BlackMarketGui`, wallet component, inventory slot rendering and menu input. The compatibility layer checks for each class/method before adding only the missing pieces; an existing native implementation takes precedence.
- Recreates the original composition: three full-size 3D crew previews, three loadout columns with the original mask / weapon / ability / skill / outfit slots, and the character-priority strip along the bottom.
- Opens the native visual inventory grid for crafted weapons and masks, and reuses the same grid for crew skills, abilities, characters and armor model variants.
- Keeps three independently saved profiles. Each profile stores its selected character, crafted mask blueprint, armor model, primary/secondary weapon factory IDs, blueprint snapshots, texture switches, crew skill and crew ability.
- Adapts the original outfit slot to Update 37.1's seven armor geometry sequences (`var_model_01`–`var_model_07`). Modern player-style, suit-variation and gloves customization is not exposed on this older game build.
- Applies the selected crafted mask to AI character data before native TeamAI mask preload. The client refreshes an already-preloaded mask when the versioned profile packet arrives.
- Keeps profile indices stable when a character is cleared or reassigned.
- Adds independent Crew Skill and Crew Ability selectors. The passive skills are applied through the player stat pipeline and released when the bot is removed or its profile changes. Backported active abilities are Inspire, Scavenger, Quick, Armor-Piercing Ammunition, Cable Guy, Counter-Strike and Counter-Tase. Flashbang remains unavailable because Update 37.1 lacks the modern concussion projectile pipeline.
- Raises Update 37.1's native Team AI limit from two to three.
- Stores a snapshot of each selected weapon's factory blueprint, so changing the source inventory slot later does not silently change the bot's saved build.
- Adds per-profile primary and secondary attachment editors. Options are taken from the selected weapon's NPC factory and filtered to standard, owned, already-crafted or DLC-accessible parts. The editor validates compatibility and forbidden dependencies and never edits the player's original Crafted gun.
- Carries per-part texture-switch selections in the versioned HU37 v5 network payload and applies them to the preview and spawned AI weapon. Older v3/v4 payloads remain readable.
- Backports factory/blueprint weapon creation to Update 37.1 TeamAIInventory. Bots use the appropriate NPC weapon unit while its weapon base calculates player weapon stats against the original weapon tweak-data ID and saved blueprint.
- Routes crafted weapon fire rate, spread, damage falloff, shotgun pellet count and supported near/far damage through the source weapon calculations. Untouched NPC weapons keep the original game path.
- Synchronizes the selected character profile and weapon blueprint to clients using the existing AI `set_unit` RPC outfit-string field and a versioned `HU37` payload.

## Current limitations

- This is a port of the original Crew Management component, not a line-by-line port of every modern dependency. Update 37.1's native classes are reused wherever available; absent APIs are supplied through guarded compatibility methods.
- The outfit slot is implemented directly against Update 37.1 armor model variants; the ported GUI no longer calls modern player-style, suit-variation or glove APIs. It is not equivalent to modern player-style, suit-variation or glove customization.
- Weapon selection is limited to the same supported AI categories as the contemporary vanilla crew system (assault rifles, LMGs, shotguns, SMGs and sniper rifles). A weapon must have a matching NPC factory counterpart to be selectable.
- Functional active abilities in this build are Inspire, Scavenger, Quick, Armor-Piercing Ammunition, Cable Guy, Counter-Strike and Counter-Tase. Flashbang is unavailable on Update 37.1.
- Inspire's auto-revive, Quick's interaction multiplier, Scavenger's pickup bonus, Cable Guy's supply grant, Counter-Strike's Cloaker response and Counter-Tase recovery are not validated in a live heist. Static/mock checks do not establish in-game behavior or multiplayer correctness.
- The editor changes weapon parts/attachments and preserves inherited per-part texture switches, but it does not yet provide a dedicated menu for editing a weapon's base skin/cosmetics from scratch. Mask color, pattern and material IDs are preserved from the crafted mask blueprint.
- The vanilla Team AI ammunition policy (`expend_ammo = false`) is retained for crafted weapons. The custom AI fire path does not spend local-player ammunition or temporary upgrades. AI weapon recoil is not reproduced as a separate aim-recovery model.
- The mod has not been launched inside PAYDAY 2 37.1. The ported screen, inventory callback bridge, controller navigation, 3D preview assets/animations, weapon firing, three-bot spawning, save persistence and multiplayer synchronization still require in-game testing.

## 0.10.15-alpha

- Capture the Henchmen directory when BLT registers the hook. Install adapters after the managers load and keep them across menu refreshes.
- Bind all six inventory tabs to the U37 BlackMarketGui instance during construction. Limit actions to the crew profile and keep crafted player equipment intact.
- Support U37 weapon categories, preserve the order of skills and abilities, and skip missing definitions without leaving gaps in the grid.
- Use U37 HUD icons, localized English and Russian bonus descriptions, and separate assignment and removal buttons.
- Refresh the crew menu after wheel input. Move a selected bonus between profiles as in Update 250.1.
- Resolve Inspire from the revive objective and grant a grenade on the 35th eligible kill for Generous.

See [TESTING.md](TESTING.md) for checks and outstanding game tests. Use an offline session for initial testing.

## 0.10.16-alpha

- Select the default mask or weapon directly, including after a custom selection. Load the actual character-specific default mask and native NPC weapon; the three mannequin previews retain their bodies and pose during individual resource loads. Stale asynchronous requests cannot apply to a newer equipment selection.
- Back/ESC and the localized back action use native navigation. Skill and ability choices only refresh interface cards, not the 3D scene. Native inventory visits retain the crew preview until returning or leaving the menu.
- English and Russian catalogs load explicitly with classic BLT. The included four DDS files come byte-for-byte from the supplied guis.zip, mapped to the original icon atlas cells. The loader uses BLT's asset API or the native database entry API; if neither is present, compatible native fallback icons remain. Original GUI assets remain the property of their respective rights holders.
- Crafted crew weapon damage uses the selected player weapon's U37.1 stat index, blueprint modifiers and base damage modifier. The real fixed mode and rate are used, including the 1.5-second Thanatos interval and inherent penetration. Extra NPC damage and spread multipliers are not applied to the selected crafted gun. AI aiming, ammo and animation/reload policies remain native. No local player's temporary skills or ammo are consumed by bot shooting.
- 21 standalone Lua regression harnesses passed. The actual game, visual result and host/client synchronization still require live testing.

## 0.10.17-alpha

- Crew Management now sits directly below Skills. The ported interface uses a hidden native root node so legacy fallback options cannot overlay it; back navigation tears down the component normally.
- The five original DDS assets (including the Empty/add symbol) are registered and retrieved into U37's texture cache before GUI rendering.
- Team AI walk/run/crouch speed is calculated from the U37.1 player movement tuning, the selected armor's movement value and the equipped weapon category's movement penalty. This is independent of the player's personal/perk/temporary upgrades. Enemy speeds and native navigation/synchronization remain untouched.

## 0.10.18-alpha

- Original crew skill/ability and Empty artwork is drawn directly with native GUI rectangles from the white alpha masks of the supplied DDS files. The mod no longer depends on Diesel rendering the injected skill/ability atlases: the screenshot-reported fully transparent grids are bypassed, not merely retried.
- The deterministic source-derived 48×48 masks preserve the original artwork's silhouettes and seven alpha steps. The normal grid selection, equipped labels and player inventory remain native; only the crew art is changed. The originals remain packaged, and the generation script is in the repository.
- 25 standalone Lua tests pass; live U37.1 visual confirmation is still required.

## 0.10.19-alpha

- Fix pixelated crew skill, ability and Empty icons caused by the previous fixed 48×48 rectangle masks. All 17 original 128×128 DDS alpha masks are now shipped without resampling or lost alpha data. The renderer area-filters to the actual on-screen size, uses 32 alpha intensities, shares pixel-aligned rectangle edges, and retains a bounded geometry cache. No custom texture loading is required.
- Native crew grid selection/equipped labels, crew-row sizing and ordinary inventory rendering are preserved. All 26 standalone Lua tests pass; a live U37.1 screenshot is still required.

## 0.10.20-alpha

- Armor now adds a native bullet damage interval and gradually reduces ordinary stagger animations. Suit: 0 seconds; Lightweight Ballistic Vest: 0.04; Ballistic Vest: 0.08; Heavy Ballistic Vest: 0.12; Flak Jacket: 0.18; Combined Tactical Vest: 0.25; Improved Combined Tactical Vest: 0.35. ICTV does not play ordinary hurt animations; real incapacitation and special effects still apply. Stronger hits may bypass the ordinary interval as in the classic game.
- Crew equipment follows the player's current progression, including Juggernaut for ICTV. Locked weapon/armor snapshots reset to defaults on a completed load, skill revocation or Infamy/reset without touching the player's crafted inventory.
- Original random-character dice art is restored and armor thumbnails no longer overlap other loadout rows or the equipped label. Native player inventory remains unaffected.

## 0.10.21-alpha

- Render the original random-character dice in Character Priority directly in the native row from the supplied 64×64 DDS alpha data. No texture database, shared crew icon loader or text fallback is involved for random characters. Restart the game to ensure the class is reloaded.

## 0.10.22-alpha

- Fix Wolf spawning unarmed: his native MP5 occupies NPC selection 1 even though it is his primary. An empty secondary no longer removes the primary. Logical custom weapon categories are mapped to the correct per-instance selection without changing global weapon stats. The host and client preserve existing valid weapons, recover a stock weapon when a custom factory fails and refresh the native assault/travel weapon range.

## 0.10.23-alpha

- Consolidated the duplicated crew GUI page, picker and selection implementations into one canonical class. Kept the guarded native manager adapters, legacy fallback menu, original dice artwork and existing profile/network format.
- Renamed the mod and install archive to Henchmen and added SuperBLT automatic update metadata.
- See [CODE_AUDIT.md](CODE_AUDIT.md) for the cleanup findings and checks.


## 0.10.24-alpha

- Draw crew skill and ability picker icons through the classic native slot's non-textured mini-icons, selected by a dedicated per-row slot class. The actual slot type is resolved when the tab builds, rather than relying on an earlier global constructor hook.
- Rename Armor Model to Armor in English and Russian.
- Keep incompatible-weapon warning text separate from the lock icon in the crew inventory.
- Standalone tests pass; a complete game restart and live visual verification are still required.


## 0.10.25-alpha

- Fix original skill and ability artwork initialization under classic SuperBLT. Its global dofile returns no values, so both data and renderer now publish their entry points directly to the mod namespace.
- Preserve the native picker geometry, full-resolution source art and the Armor/restricted-weapon fixes from 0.10.24-alpha.
- Regression tests now reproduce the classic loader's zero-return behavior. A full game restart is recommended.
