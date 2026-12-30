-- Regression tests for the adapted original CrewManagementGui selection callbacks.

_G.class = _G.class or function() return {} end
_G.tweak_data = _G.tweak_data or {menu = {}}
_G.WalletGuiObject = _G.WalletGuiObject or {}
_G.MenuCallbackHandler = _G.MenuCallbackHandler or {}
_G.CrewManagementGui = nil
_G.BlackMarketManager = {}
_G.MenuSceneManager = {}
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
_G.managers = {
    blackmarket = {},
    menu_scene = {}
}
_G.unpack = _G.unpack or table.unpack
_G.Application = {error = function() end}

dofile("hooks/crewmanagementgui.lua")
dofile("hooks/crewmanagementgui_compat.lua")

local calls = {}
local blackmarket = managers.blackmarket
blackmarket.set_henchman_weapon = function(self, index, category, slot)
    calls.weapon = {index, category, slot}
    return true
end
blackmarket.set_henchman_mask = function(self, index, slot)
    calls.mask = {index, slot}
    return true
end
blackmarket.set_henchman_skill = function(self, index, item)
    calls.skill = {index, item}
    return true
end
blackmarket.set_henchman_ability = function(self, index, item)
    calls.ability = {index, item}
    return true
end

local gui = setmetatable({reload = function(self) self.reload_count = (self.reload_count or 0) + 1 end}, {__index = CrewManagementGui})

CrewManagementGui.select_weapon(gui, 1, {slot = 4, category = "primaries", equipped = true}, gui)
assert(calls.weapon[1] == 1 and calls.weapon[2] == "primaries" and calls.weapon[3] == nil, "equipped weapon should be unequipped")
CrewManagementGui.select_weapon(gui, 1, {slot = 5, category = "primaries", equipped = false}, gui)
assert(calls.weapon[3] == 5, "unequipped weapon should assign its crafted slot")

CrewManagementGui.select_mask(gui, 2, {slot = 7, equipped = true}, gui)
assert(calls.mask[1] == 2 and calls.mask[2] == nil, "equipped mask should be unequipped")
CrewManagementGui.select_mask(gui, 2, {slot = 8, equipped = false}, gui)
assert(calls.mask[2] == 8, "unequipped mask should assign its crafted slot")

CrewManagementGui.select_skill(gui, {"skill", 3}, {name = "crew_healthy", equipped = true}, gui)
assert(calls.skill[1] == 3 and calls.skill[2] == nil, "equipped skill should be unequipped")
CrewManagementGui.select_skill(gui, {"skill", 3}, {name = "crew_sturdy", equipped = false}, gui)
assert(calls.skill[2] == "crew_sturdy", "unequipped skill should be assigned")
CrewManagementGui.select_ability(gui, 2, {name = "crew_inspire", equipped = true}, gui)
assert(calls.ability[1] == 2 and calls.ability[2] == nil, "equipped ability should be unequipped")
CrewManagementGui.select_ability(gui, 2, {name = "crew_scavenge", equipped = false}, gui)
assert(calls.ability[2] == "crew_scavenge", "unequipped ability should be assigned")

assert(gui.reload_count == 8, "each successful selection should refresh the original GUI")
print("crewmanagementgui selection harness: PASS")
