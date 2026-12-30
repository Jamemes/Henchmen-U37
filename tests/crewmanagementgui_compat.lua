-- Regression harness for the version-aware CrewManagementGui port.

local function new_class()
    return {}
end

_G.class = new_class
_G.tweak_data = {menu = {}}
_G.WalletGuiObject = {}
_G.MenuCallbackHandler = {}
_G.CrewManagementGui = nil

dofile("hooks/crewmanagementgui.lua")
assert(type(CrewManagementGui) == "table", "missing CrewManagementGui should load the bundled class")
assert(CrewManagementGui._hu37_ported == true, "bundled CrewManagementGui must be marked as a port")
assert(type(CrewManagementGui.init) == "function", "bundled CrewManagementGui must expose init")

-- MenuComponentManager may load before either manager class. The adapter file
-- must still define its dispatcher without indexing a missing global class.
_G.BlackMarketManager = nil
_G.MenuSceneManager = nil
_G.BlackMarketGui = nil
_G.BlackMarketGuiSlotItem = nil
_G.HenchmenU37 = {}
dofile("hooks/crewmanagementgui_compat.lua")
assert(type(HenchmenU37.crew_blackmarket_boolean) == "function", "compat dispatcher was not created before classes loaded")
assert(HenchmenU37.crew_blackmarket_boolean("missing_method") == false, "missing manager API should fail closed")

-- When the game already provides the class, the port must not replace it.
local native_gui = {native = true}
_G.CrewManagementGui = native_gui
dofile("hooks/crewmanagementgui.lua")
assert(CrewManagementGui == native_gui, "native CrewManagementGui must take precedence")
assert(CrewManagementGui._hu37_ported == nil, "native class must not receive the port marker")

-- Method-level fallbacks must preserve existing implementations.
local native_mask_icon = function() return "native-mask" end
local native_visible = function() return "native-visible" end
_G.CrewManagementGui = nil
_G.BlackMarketManager = {get_mask_icon = native_mask_icon}
_G.MenuSceneManager = {set_henchmen_visible = native_visible}
_G.BlackMarketGui = {
    identifiers = {weapon = "weapon", mask = "mask"},
    show_btns = function() end,
    update_info_text = function() end
}
_G.BlackMarketGuiSlotItem = {texture_loaded_clbk = function() end}
_G.BlackMarketGuiButtonItem = {new = function() return {} end}
_G.Idstring = function(value) return value end
_G.Hooks = {PostHook = function() end}
_G.HenchmenU37 = {}

-- The real port defines its inventory callbacks once, before the native
-- manager adapter is applied. Installing the compatibility layer must not
-- redefine those methods or depend on being loaded twice.
dofile("hooks/crewmanagementgui.lua")
local canonical = {}
for name, method in pairs(CrewManagementGui) do
    if type(method) == "function" then canonical[name] = method end
end
dofile("hooks/crewmanagementgui_compat.lua")
for name, method in pairs(canonical) do
    assert(CrewManagementGui[name] == method, "compat replaced canonical " .. name)
end
assert(BlackMarketManager.get_mask_icon == native_mask_icon, "existing BlackMarketManager method was overwritten")
assert(type(HenchmenU37.get_mask_icon_path) == "function", "direct GUI mask-icon fallback was not exported")
assert(type(HenchmenU37.call_crew_blackmarket_api) == "function", "safe live/class manager dispatcher was not installed")
assert(type(BlackMarketManager.get_mask_icon) == "function", "missing mask icon adapter was not added")
assert(type(BlackMarketManager.get_character_icon) == "function", "missing character icon adapter was not added")
assert(type(BlackMarketManager.get_weapon_icon_path) == "function", "missing weapon icon adapter was not added")
assert(type(BlackMarketManager.is_weapon_category_allowed_for_crew) == "function", "missing crew weapon category adapter was not added")
assert(type(BlackMarketManager.is_crew_item_unlocked) == "function", "missing crew item unlock adapter was not added")
assert(MenuSceneManager.set_henchmen_visible == native_visible, "existing MenuSceneManager method was overwritten")
assert(type(BlackMarketManager.crafted_mask_unlocked) == "function", "missing crafted mask check was not added")
local isolated_manager = setmetatable({}, {__index = {}})
_G.managers = {blackmarket = isolated_manager}
local call_ok, allowed = HenchmenU37.call_crew_blackmarket_api("is_weapon_category_allowed_for_crew", "assault_rifle")
assert(call_ok and allowed == true, "safe manager dispatcher did not fall back to the compatibility class method")
_G.managers = nil
assert(type(MenuSceneManager.set_henchmen_loadout) == "function", "missing scene method was not added")
assert(type(CrewManagementGui.open_custom_menu) == "function", "canonical inventory menu was not installed")

-- Update 37.1 invokes this callback without passing a GUI argument. It must
-- populate safely rather than indexing nil (the old modern implementation did).
_G.managers = {blackmarket = {preferred_henchmen = function() return {} end}, menu_component = {}}
assert(pcall(function() CrewManagementGui:populate_characters(1, {}, nil) end), "populate_characters must accept a nil GUI parameter")
-- Canonical U37 methods keep modern-only callback names as safe aliases.
for _, method in ipairs({
    "create_suit_button", "open_suit_menu", "previous_suit", "next_suit",
    "populate_suits", "populate_suit_variations", "populate_gloves",
    "select_player_style", "select_suit_variation", "select_glove", "buy_new_weapon",
    "populate_custom", "previous_weapon_category", "next_weapon_category"
}) do
    assert(type(CrewManagementGui[method]) == "function", "missing Update 37.1 override for modern-only path: " .. method)
end
assert(BlackMarketGui.identifiers.custom == "custom", "missing custom inventory identifier was not added")

print("crewmanagementgui compatibility harness: PASS")


-- The modern GUI calls this API during its first loadout slot creation. Test
-- both class-level fallback installation and the live-instance load-order guard.
assert(type(MenuSceneManager.get_henchmen_character) == "function", "missing scene character getter was not added")
local scene = {
    _hu37_henchmen_character_names = {[1] = "dallas"},
    _hu37_henchmen_characters = {}
}
local old_managers = _G.managers
_G.managers = {blackmarket = {preferred_henchmen = function(self, index) return index == 2 and "wolf" or nil end}}
assert(HenchmenU37.ensure_crew_scene_api(scene), "live scene instance did not receive the compatibility API")
assert(scene:get_henchmen_character(1) == "dallas", "preview character name was not returned")
assert(scene:get_henchmen_character(2) == "wolf", "preferred Henchman was not used as a fallback")
assert(scene:get_henchmen_character(3) == "spanish", "default preview character fallback is incorrect")
assert(type(scene.set_henchmen_loadout) == "function", "set_henchmen_loadout was not installed on the live instance")
assert(type(scene.set_henchmen_visible) == "function", "set_henchmen_visible was not installed on the live instance")
assert(type(scene.set_henchmen_player_override) == "function", "set_henchmen_player_override was not installed on the live instance")
assert(type(scene.update_henchmen_previews) == "function", "update_henchmen_previews was not installed on the live instance")
_G.managers = old_managers

-- Native character getter must be preserved rather than replaced by a fallback.
local native_character_getter = function(self, index) return "native_" .. tostring(index) end
_G.MenuSceneManager.get_henchmen_character = native_character_getter
dofile("hooks/crewmanagementgui_compat.lua")
assert(MenuSceneManager.get_henchmen_character == native_character_getter, "native character getter was overwritten")


-- The live BlackMarketManager instance can have a different lookup chain from
-- the global class under some BLT/mod load orders. The instance guard must add
-- only the missing adapter and must use Update 37.1's actual mask schema.
local live_blackmarket = setmetatable({}, {__index = {}})
local saved_class_mask_icon = BlackMarketManager.get_mask_icon
BlackMarketManager.get_mask_icon = nil
_G.tweak_data = _G.tweak_data or {}
_G.tweak_data.blackmarket = _G.tweak_data.blackmarket or {}
_G.tweak_data.blackmarket.masks = {
    character_locked = {dallas = "units/payday2/masks/msk_dallas/msk_dallas"},
    test_mask = {texture_bundle_folder = "test_dlc"}
}
_G.CriminalsManager = {
    convert_old_to_new_character_workname = function(name) return name end
}
assert(HenchmenU37.ensure_crew_blackmarket_api(live_blackmarket), "live BlackMarketManager did not receive mask icon adapter")
assert(live_blackmarket:get_mask_icon("test_mask") == "guis/dlcs/test_dlc/textures/pd2/blackmarket/icons/masks/test_mask", "mask icon path did not preserve DLC bundle")
assert(live_blackmarket:get_mask_icon("character_locked", "dallas") == "guis/textures/pd2/blackmarket/icons/masks/character_locked", "U37.1 character_locked unit path was incorrectly treated as a mask ID")
assert(HenchmenU37.get_mask_icon_path("test_mask") == "guis/dlcs/test_dlc/textures/pd2/blackmarket/icons/masks/test_mask", "exported call-site fallback did not preserve DLC mask path")
local native_instance_icon = function() return "native-instance-mask" end
live_blackmarket.get_mask_icon = native_instance_icon
assert(HenchmenU37.ensure_crew_blackmarket_api(live_blackmarket), "native live mask icon method was not accepted")
assert(live_blackmarket.get_mask_icon == native_instance_icon, "live native mask icon method was overwritten")
BlackMarketManager.get_mask_icon = saved_class_mask_icon

print("crewmanagementgui live manager API guard: PASS")
