-- Regression harness for a missing BlackMarketManager:get_mask_icon on the live instance.
_G.CrewManagementGui = nil
_G.class = function() return {} end
_G.WalletGuiObject = {}
_G.MenuCallbackHandler = {}
_G.tweak_data = {
    menu = {},
    blackmarket = {
        masks = {
            character_locked = {dallas = "units/payday2/masks/msk_dallas/msk_dallas"},
            dlc_mask = {texture_bundle_folder = "test_bundle"}
        }
    }
}
_G.CriminalsManager = {convert_old_to_new_character_workname = function(name) return name end}
_G.managers = {blackmarket = {}}

dofile("hooks/crewmanagementgui.lua")
assert(type(CrewManagementGui._hu37_get_mask_icon) == "function", "GUI mask icon resolver was not installed")
local icon = CrewManagementGui:_hu37_get_mask_icon("dlc_mask", "dallas")
assert(icon == "guis/dlcs/test_bundle/textures/pd2/blackmarket/icons/masks/dlc_mask", "GUI fallback did not build the DLC mask icon path")
local character_icon = CrewManagementGui:_hu37_get_mask_icon("character_locked", "dallas")
assert(character_icon == "guis/textures/pd2/blackmarket/icons/masks/character_locked", "U37.1 character_locked entry was treated as a mask ID")

-- A broken compatibility method must also fall back without crashing the GUI.
managers.blackmarket.get_mask_icon = function() error("simulated broken shim") end
assert(CrewManagementGui:_hu37_get_mask_icon("dlc_mask", "dallas") == icon, "GUI did not recover from a failing icon method")
print("crewmanagementgui mask icon fallback harness: PASS")
