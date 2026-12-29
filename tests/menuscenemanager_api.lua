-- Verify that the Update 37.1 scene hook conditionally adds modern CrewManagementGui APIs.

_G.HenchmenU37 = {}
_G.MenuSceneManager = {
    clbk_weapon_base_unit_loaded = function() return true end
}
_G.Hooks = {PostHook = function() end, PreHook = function() end}

dofile("hooks/menuscenemanager.lua")

for _, method in ipairs({
    "get_henchmen_character",
    "set_henchmen_loadout",
    "set_henchmen_visible",
    "set_henchmen_player_override",
    "set_henchmen_profile_preview",
    "update_henchmen_previews",
    "enter_henchmen_preview",
    "leave_henchmen_preview"
}) do
    assert(type(MenuSceneManager[method]) == "function", "MenuSceneManager method missing: " .. method)
end

-- A native method supplied by another game build must win over the fallback.
local native_get = function(self, index) return "native_" .. tostring(index) end
_G.MenuSceneManager.get_henchmen_character = native_get
dofile("hooks/menuscenemanager.lua")
assert(MenuSceneManager.get_henchmen_character == native_get, "native get_henchmen_character was overwritten")

print("menuscenemanager API harness: PASS")
