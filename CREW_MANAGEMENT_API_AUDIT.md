## 0.10.15-alpha

The bridge captures the mod path before nested requires and installs compatibility methods on first use. U37 binds the tab method by name during BlackMarketGui construction. The crew page handler receives that instance directly. It uses the singular U37 weapon category and the ordered bonus lists from the port. The following entries document earlier revisions.

## 0.10.12-alpha addendum

The 0.10.11 report uncovered an active call to `BlackMarketManager:get_default_player_style()` in `CrewManagementGui:create_suit_button`. This API does not exist in Update 37.1, whose AI outfit variants are native armor geometry sequences in `tweak_data.blackmarket.armors`. The appearance slot is now implemented directly in the ported class using `armor_variant`, not only as a late class override. The same conversion covers the outfit inventory page, population, selection and left/right cycling. All modern player-style/glove calls were removed from the GUI source.

The same direct-method audit found legacy modern paths still referring to `weapon_unlocked_by_crafted`, `can_afford_crew_item`, `crew_item_cost`, `populate_weapon_category_new` and `populate_masks_new`. The corresponding GUI methods now use Update 37.1 `get_crafted_category_slot`, `BlackMarketGui:populate_weapon_category`, `BlackMarketGui:populate_masks` and the Henchmen-owned unlock predicates. Crew Skills/Abilities no longer try to purchase Crew Coin unlocks because these U37.1 profiles only select the definitions supported by the mod.

The component bridge reapplies the guarded compatibility script immediately before constructing the GUI. This supplements the initial hook-time load so a late menu/class modification cannot leave the GUI using the unadapted modern path.

New test: `tests/crewmanagementgui_u37_armor_api.lua` loads the actual CrewManagementGui class with mocked U37.1 managers, calls the appearance button and armor grid, verifies selection persistence and confirms that the custom inventory node is the armor-variant node. The Lua 5.4 parser and all mock harnesses pass; in-game rendering and menu behavior remain untested.

# Crew Management API Compatibility Audit

## 0.10.11-alpha addendum

The 0.10.10 per-instance bridge was not sufficient to make the first loadout slot safe on every runtime lookup chain. The port now has three layers: a `BlackMarketManager` class fallback installed from the manager's own hook, an initialization hook which copies the fallback to the live instance when assignment is supported, and a call-site resolver inside `CrewManagementGui` which invokes the manager API defensively and constructs the correct icon path from Update 37.1 tweak data as a final fallback. Character and weapon icons use the same protected call pattern. Compatibility-only crew predicates (`is_crew_item_unlocked`, `is_weapon_category_allowed_for_crew` and `crafted_mask_unlocked`) are invoked through a dispatcher which first checks the live instance, then calls the class fallback directly if the instance lookup chain is incomplete. The preflight also copies the missing methods to the manager instance when that is supported. A missing, inaccessible or throwing compatibility method therefore does not stop these GUI paths.

U37.1 `masks.character_locked.<character>` is confirmed in the target `blackmarkettweakdata.lua` as a unit resource path. It is not a key in the mask definitions, so the GUI uses the generic `character_locked` icon for that reserved mask entry. Standard masks retain their DLC texture bundle prefixes.

The new regression harness invokes the exact GUI mask resolver with a manager that has no method, then with a method that throws. This validates the reported failure mode without pretending to test the Diesel menu renderer.

## 0.10.10-alpha addendum

The reported `get_mask_icon` failure was not explained by the class-level fallback alone: the runtime instance `managers.blackmarket` may use a lookup chain that does not see the modified global `BlackMarketManager` class under certain hook/mod load orders. The bridge now checks and conditionally installs `get_mask_icon` on the live instance immediately before the original GUI is created. It never replaces an existing instance method.

Update 37.1 schema check: `tweak_data.blackmarket.masks.character_locked.<character>` stores a unit resource path (for example, `units/payday2/masks/msk_dallas/msk_dallas`), not a mask ID. The fallback therefore retains `character_locked` unless the mapped value is a real key in `tweak_data.blackmarket.masks`. Normal mask icons use the same `guis/[dlcs/<bundle>/]textures/pd2/blackmarket/icons/masks/<mask_id>` convention observed in Update 37.1 `BlackMarketGui`.


This audit compares the ported `CrewManagementGui` from PAYDAY 2 248.2 with the actual Update 37.1 Lua source tree in `Payday-2-Pre-Update-153`.

## Result

Update 37.1 does not define `CrewManagementGui`. The mod therefore loads the bundled class only when `_G.CrewManagementGui` is absent. It does not replace a native class supplied by another build or mod. The ported GUI keeps the original class structure, buttons, navigation and three loadout columns; compatibility code redirects version-specific inventory and outfit operations to Update 37.1 APIs.

## Class-by-class comparison

| Class / API | Update 37.1 | Port behavior |
|---|---|---|
| `CrewManagementGui` | Absent | Bundled original class is loaded only if the class is missing. |
| `CrewManagementGuiButton`, `CrewManagementGuiLoadoutItem`, `CrewManagementGuiTextButton` | Not part of the U37 menu implementation | Kept with the ported GUI because these are its own UI classes. |
| `MenuSceneManager:get_henchmen_character` | Absent | Added only if absent. Returns the actual profile preview character first, then the preferred character, then a stable default. The GUI also calls its safe resolver rather than requiring this modern method. |
| `MenuSceneManager:set_henchmen_loadout` | Absent | Added only if absent; delegates to Henchmen-U37's `set_henchmen_profile_preview`. |
| `MenuSceneManager:set_henchmen_visible` | Absent | Added only if absent; toggles the three Henchmen preview units using U37's `_character_visibilities` and `_chk_character_visibility`. |
| `MenuSceneManager:set_henchmen_player_override` | Absent | Added only if absent. It stores the override state; modern player-style pages that depended on the visual player-style override are bypassed in favor of U37 armor sequences. |
| `MenuSceneManager:set_character_equipped_weapon`, `clbk_weapon_base_unit_loaded`, `set_character_mask`, `set_character_mask_by_id`, `_delete_character_mask`, `_chk_character_visibility`, `_init_character`, `set_scene_template` | Present | Used directly by the U37 mannequin preview. These are not reimplemented. |
| `BlackMarketManager:get_crafted_category`, `get_crafted_category_slot`, `get_weapon_name_by_category_slot`, `get_mask_name_by_category_slot`, `get_hold_crafted_item`, `weapon_unlocked`, `is_mask_slot_unlocked` | Present | Used directly for the player's crafted inventory and slot checks. |
| Henchmen profile methods (`henchman_loadout`, `preferred_henchmen`, `set_preferred_henchmen`, `set_henchman_weapon`, `set_henchman_mask`, `set_henchman_ability`, `set_henchman_skill`, `set_henchman_armor_variant`) | Not native U37.1 methods | Implemented in the Henchmen-U37 BlackMarketManager hook; these are the authoritative three-profile data operations. |
| `BlackMarketManager:verfify_crew_loadout` | Absent | Conditional fallback in the BlackMarketManager hook validates HU37 profile data; the GUI checks for the method and protects the call. |
| `BlackMarketManager:get_mask_icon`, `get_character_icon`, `get_weapon_icon_path` | Absent | Conditional icon-path adapters use Update 37.1 tweak data and asset paths. Existing native implementations are preserved. |
| `BlackMarketManager:is_weapon_category_allowed_for_crew`, `is_crew_item_unlocked`, `crafted_mask_unlocked` | Absent | Conditional HU37 adapters use the current U37 weapon categories, HU37 tweak definitions, and U37 crafted-mask/DLC checks. |
| Modern player-style / glove / Crew Coin methods (`get_default_player_style`, `get_unlocked_player_styles`, `get_suit_variation`, `get_default_glove_id`, `can_afford_crew_item`, `crew_item_cost`, `weapon_unlocked_by_crafted`) | Absent | These seven APIs appear in the original 248.2 method bodies, but those call sites are not live: `create_suit_button`, `open_suit_menu`, `previous_suit`, `next_suit`, `populate_suits`, `populate_suit_variations`, `populate_gloves`, `select_player_style`, `select_suit_variation`, `select_glove`, `populate_custom`, `previous_weapon_category` and `next_weapon_category` are replaced by the U37.1 adapters before the component can be instantiated. Outfit selection uses U37.1 armor model sequences; weapon selection walks U37.1 crafted inventory slots. A regression test now asserts all these overrides are installed. |
| `BlackMarketGui:populate_weapon_category`, `populate_masks`, `populate_characters` | Present | Reused to populate the native U37 visual inventory grid, then adapted to HU37 profile callbacks. |
| `BlackMarketGui.identifiers.custom` | Absent | Added only if absent. U37's native `weapon` and `mask` identifiers are reused. |
| `BlackMarketGui:show_btns` | Present | Wrapped once to map the original Crew Management actions to U37's button list without replacing unrelated buttons. |
| `WalletGuiObject.set_wallet`, `close_wallet` | Present in `lib/managers/menu/walletguiobject.lua` | Reused as-is. The optional require uses the exact lowercase source filename. |
| `MenuComponentManager:create_crew_management_gui`, `close_crew_management_gui` | Absent | Added only if absent. The original component input methods remain native and are wrapped to forward input while the ported GUI is active. |
| `MenuManager:active_menu`, `back`, `is_pc_controller`, `open_node`; `LocalizationManager:text`, `to_upper_text`; `GenericSystemMenuManager:show`; `CoreEnvironmentControllerManager:set_dof_distance` | Present in U37.1 or inherited core classes | Used directly. |

## Method-reference audit detail

A source scan of `managers.*:method()` references in the port, compatibility layer and component bridge found:

- `BlackMarketManager`: 23 distinct method names referenced. Four are native Update 37.1 methods; twelve are supplied by Henchmen-U37; seven modern-only names remain only inside original method bodies that are replaced by the U37.1 adapter methods listed above. No unresolved method reference remains in the active adapter path.
- `MenuSceneManager`: all eight referenced methods are implemented either by Update 37.1 or by the Henchmen-U37 scene hook.
- `MenuManager`, `LocalizationManager`, `GenericSystemMenuManager` and `CoreEnvironmentControllerManager`: all referenced methods exist in Update 37.1/core source.
- `MenuComponentManager`: the two missing lifecycle methods are added conditionally; the other component methods are native and are wrapped without removing their original behavior.

This scan is a source-level call-site audit, not dynamic proof that every UI branch is reached correctly in-game.

## Runtime call-flow safeguards

1. The MenuSceneManager hook is registered before the MenuComponentManager hook in `mod.txt`.
2. Missing scene methods are conditionally attached at class-load time.
3. Immediately before constructing the component, `ensure_crew_scene_api()` checks the live manager instance and fills any missing methods without replacing existing ones.
4. The preview is entered and the three U37 mannequin profiles are refreshed before `CrewManagementGui:init()` creates the first loadout buttons.
5. `CrewManagementGui:_hu37_get_henchmen_character()` still has a protected fallback chain so a missing/failed modern getter cannot crash mask-button creation.
6. The same per-instance guard now runs for `managers.blackmarket` before the GUI is instantiated and again at the start of `CrewManagementGui:init()`. This closes the gap where a class-level shim exists but the live instance lookup chain does not expose it.
7. The Update 37.1 `character_locked` entry is not treated as a modern mask identifier mapping: its character values are unit resource paths. The icon adapter keeps the valid `character_locked` key unless the mapped value is also a real key in `tweak_data.blackmarket.masks`.
8. Selection callbacks explicitly distinguish assignment from unequipping. They do not use Lua's `value and nil or fallback` pattern, which cannot produce nil.

## Regression checks

- `tests/crewmanagementgui_compat.lua`: native-class precedence, conditional class methods, custom inventory identifier, preview-name resolution and per-instance API installation.
- `tests/crewmanagementgui_selection.lua`: assign/unequip behavior for primary weapons, masks, crew skills and crew abilities.
- The complete Lua test suite and Lua syntax checks are run for this build. These checks validate script structure and mocked callback contracts, not the PAYDAY 2 runtime.

## Remaining runtime verification

The game was not launched in this environment. The following still need a real Update 37.1 test: creating/destroying the preview units, native BlackMarketGui node construction and visual grid rendering, callback mapping in the live menu, mouse/controller navigation, resource completion, multiplayer profile transfer and in-heist AI behavior.


## Active-path missing-method scan

The port's original method bodies still contain references to several 248.2-only APIs because the original class is retained for visual parity. The active U37.1 menu paths replace these bodies before the component opens:

- Player-style / glove methods (`get_default_player_style`, `get_default_glove_id`, `get_unlocked_player_styles`, `get_suit_variation`, player-style/glove inventory populations) are replaced by the armor-sequence picker.
- Crew Coin purchase methods (`can_afford_crew_item`, `crew_item_cost`) are bypassed by the U37.1 crew skill/ability population and unlock logic.
- Modern crafted unlock check (`weapon_unlocked_by_crafted`) is bypassed by the U37.1 crafted-inventory filter and NPC-factory compatibility check.
- Modern BlackMarketGui purchase node (`open_weapon_buy_menu`) is disabled explicitly; Henchmen loadouts select from already-crafted player inventory and do not buy from this screen.

Every active icon and crew predicate call now uses a protected manager/class fallback. The native Update 37.1 methods used by the active loadout and inventory paths remain unchanged.


## 0.10.12 Update 37.1 audit corrections

The 0.10.11 runtime report exposed that the GUI was still entering the original modern player-style path. The 0.10.12 implementation removes these calls from the primary class methods, not merely from a late compatibility override.

- `get_default_player_style`, `get_unlocked_player_styles`, and `get_suit_variation` are not part of U37.1 `BlackMarketManager`; the appearance slot now uses `armor_variant` and `tweak_data.blackmarket.armors[*].sequence`.
- `get_default_glove_id` and modern glove/player-style population paths are no longer required.
- `weapon_unlocked_by_crafted`, `can_afford_crew_item`, and `crew_item_cost` are no longer used by active GUI paths.
- Crafted weapons and masks are populated using U37.1 `BlackMarketGui:populate_weapon_category` and `BlackMarketGui:populate_masks`.
- The compatibility layer is reapplied immediately before constructing the component, while retaining guards around existing native methods.
