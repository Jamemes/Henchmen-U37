-- Exercise actual BlackMarket and armor-picking hooks with the native U37
-- unlock state, level-tree definitions, startup ordering and infamy reset.
local post = {}
Hooks = { PostHook = function(_, _, _, id, fn) post[id] = fn end }
BlackMarketManager = {
    _get_concealment = function() end,
    load = function() end,
    _load_done = function() end,
    reset_equipped = function() end,
    reset = function() end,
    on_unaquired_armor = function() end,
    on_unaquired_weapon_platform = function() end
}
function alive(unit) return unit ~= nil and unit ~= false end
function deep_clone(v)
    if type(v) ~= "table" then return v end
    local copy = {}
    for k, item in pairs(v) do copy[k] = deep_clone(item) end
    return copy
end
local current_level, ictv_skill, loading = 100, 1, false
local armors = {}
for i = 1, 7 do
    armors["level_" .. i] = {sequence = "var_model_0" .. i, name_id = "armor_" .. i}
end
-- Actual U37 unlock ordering is unusual: level_3 unlocks at rank 1 and
-- level_2 at rank 7. Do not hardcode a modern game's armor unlock levels.
tweak_data = {
    menu = {},
    blackmarket = {armors = armors, masks = {character_locked = {}, custom = {unit = "mask"}}},
    upgrades = {
        definitions = {
            body_armor1 = {armor_id = "level_2"}, body_armor2 = {armor_id = "level_3"},
            body_armor3 = {armor_id = "level_4"}, body_armor4 = {armor_id = "level_5"},
            body_armor5 = {armor_id = "level_6"}, body_armor6 = {armor_id = "level_7"}
        },
        level_tree = {
            [1] = {upgrades = {"body_armor2"}}, [7] = {upgrades = {"body_armor1"}},
            [12] = {upgrades = {"body_armor3"}}, [21] = {upgrades = {"body_armor4"}},
            [31] = {upgrades = {"body_armor5"}}, [65] = {upgrades = {"thanatos"}}
        },
        crew_skill_definitions = {crew_healthy = {}},
        crew_ability_definitions = {crew_inspire = {}}
    },
    weapon = {
        amcar = {category = "assault_rifle"}, thanatos = {category = "snp"},
        glock = {category = "smg"}, skill_gun = {category = "assault_rifle"},
        factory = {
            amcar_npc = {uses_parts = {"barrel"}}, thanatos_npc = {uses_parts = {"barrel"}},
            glock_npc = {uses_parts = {"barrel"}}, skill_gun_npc = {uses_parts = {"barrel"}}
        }
    }
}
local inventory = {
    primaries = {
        [1] = {factory_id = "amcar", weapon_id = "amcar", blueprint = {"barrel"}},
        [2] = {factory_id = "thanatos", weapon_id = "thanatos", blueprint = {"barrel"}, texture_switches = {barrel = "red"}},
        [3] = {factory_id = "skill_gun", weapon_id = "skill_gun", blueprint = {"barrel"}}
    },
    secondaries = {[1] = {factory_id = "glock", weapon_id = "glock", blueprint = {"barrel"}}},
    masks = {[1] = {mask_id = "custom", blueprint = {}}}
}
local native_armors = {}
for id in pairs(armors) do native_armors[id] = {unlocked = true, owned = true} end
local native_weapons = {
    amcar = {unlocked = true, level = 0}, thanatos = {unlocked = true, level = 65},
    glock = {unlocked = true, level = 0}, skill_gun = {unlocked = true, level = 0}
}
local market = setmetatable({
    _global = {armors = native_armors, weapons = native_weapons, crafted_items = inventory,
        _selected_henchmen = {{mask = "custom", mask_slot = 1, skill = "crew_healthy", ability = "crew_inspire"}, {}, {}},
        _preferred_henchmen = {[1] = "russian"}},
    _defaults = {henchman = {mask = "character_locked"}}
}, {__index = BlackMarketManager})
function market:get_crafted_category_slot(category, slot) return inventory[category][slot] end
function market:is_weapon_slot_unlocked() return true end
function market:get_weapon_name_by_category_slot(category, slot) return inventory[category][slot].weapon_id end
managers = {
    blackmarket = market,
    experience = {current_level = function() return current_level end},
    skilltree = {skill_step = function(_, skill) assert(skill == "juggernaut"); return ictv_skill end},
    savefile = {is_in_loading_sequence = function() return loading end},
    weapon_factory = {
        get_weapon_id_by_factory_id = function(_, id) return id end,
        blueprint_to_string = function() return "barrel" end,
        unpack_blueprint_from_string = function() return {"barrel"} end
    }
}
dofile("hooks/blackmarketmanager.lua")

-- Can equip all unlocked items, including the ICTV with basic Juggernaut.
assert(market:set_henchman_armor_variant(1, "level_7"))
assert(market:set_henchman_weapon(1, "primaries", 2))
assert(market:set_henchman_weapon(1, "secondaries", 1))
assert(market:set_henchman_armor_variant(2, "level_3"))
assert(market:set_henchman_weapon(2, "primaries", 1))
local p1, p2 = market:henchman_loadout(1), market:henchman_loadout(2)
assert(p1.primary_texture_switches.barrel == "red" and p1.primary_weapon_id == "thanatos")

-- During raw BlackMarket load, equipment flags are not populated yet. Do
-- not clear a valid saved profile even if another manager reads it early.
loading, ictv_skill, current_level = true, 0, 0
native_armors.level_7.unlocked = false
native_weapons.thanatos.unlocked = false
assert(market:henchman_loadout(1).primary == "thanatos_npc")
post.HenchmenU37_DeferCrewEquipmentCheck(market)
assert(not market:hu37_verify_equipment_progression())
assert(p1.armor_variant == "level_7" and p1.primary == "thanatos_npc")
-- Actual startup has completed: experience and skilltree reacquired flags.
loading, ictv_skill, current_level = false, 1, 100
native_armors.level_7.unlocked = true
native_weapons.thanatos.unlocked = true
post.HenchmenU37_LoadedCrewEquipmentCheck(market)
assert(p1.armor_variant == "level_7" and p1.primary == "thanatos_npc")

-- Skill refund: the vanilla callback revoked armor. Reverting only armor
-- keeps weapon and all unrelated profile state. Explicit skill-step guard
-- also disallows ICTV when a stale native unlocked flag remains.
ictv_skill = 0
native_armors.level_7.unlocked = false
post.HenchmenU37_CrewProgression_on_unaquired_armor(market)
assert(p1.armor_variant == "level_1" and p1.primary == "thanatos_npc")
native_armors.level_7.unlocked = true
assert(not market:set_henchman_armor_variant(1, "level_7"))
ictv_skill = 1
assert(market:set_henchman_armor_variant(1, "level_7"))

-- Infamy can retain crafted items; use both native flags and level gates.
current_level, ictv_skill = 0, 0
native_armors.level_3.unlocked = false
native_weapons.thanatos.unlocked = false
post.HenchmenU37_CrewProgression_reset_equipped(market)
assert(p1.armor_variant == "level_1" and p2.armor_variant == "level_1")
for _, suffix in ipairs({"", "_slot", "_blueprint_string", "_texture_switches", "_source_factory_id", "_weapon_id", "_name"}) do
    assert(p1["primary" .. suffix] == nil, "stale snapshot field " .. suffix)
end
assert(p1.secondary == "glock_npc" and p2.primary == "amcar_npc")
assert(p1.mask_slot == 1 and p1.skill == "crew_healthy" and p1.ability == "crew_inspire")
assert(market:preferred_henchmen(1) == "russian")
assert(inventory.primaries[2].blueprint[1] == "barrel" and inventory.primaries[2].texture_switches.barrel == "red")
assert(not market:set_henchman_weapon(1, "primaries", 2))
native_weapons.thanatos.unlocked = true -- stale native flag despite low level
assert(not market:set_henchman_weapon(1, "primaries", 2))

-- Native level_3 at rank 1 is available before level_2 (rank 7).
current_level = 1
native_armors.level_3.unlocked = true
assert(market:henchman_armor_unlocked("level_3"))
assert(not market:henchman_armor_unlocked("level_2"))
assert(market:set_henchman_armor_variant(1, "level_3"))

-- Both the ported class and the late compatibility override must show
-- lock labels, block direct callback bypass, and skip unavailable armor.
class = function(base)
    local c = {}; c.__index = c
    if base then setmetatable(c,{__index=base}); c.super=base end
    return c
end
WalletGuiObject, MenuCallbackHandler = {}, {}
BlackMarketGui = {identifiers = {custom = "custom", weapon = "weapon", mask = "mask"}}
CriminalsManager = {MAX_NR_TEAM_AI = 3}
Application = {error = function() end}
managers.localization = {exists = function() return true end, text = function(_, id) return id end}
dofile("hooks/crewmanagementgui.lua")
local gui = setmetatable({reload = function() end}, CrewManagementGui)
for pass = 1, 2 do
    assert(market:set_henchman_armor_variant(1, "level_1"))
    local rows = {override_slots = {3,3}}
    gui:populate_armor_variants(1, rows)
    assert(rows[1].unlocked and rows[1].equipped)
    assert(not rows[2].unlocked and #rows[2].buttons == 0 and rows[2].level == 7)
    assert(rows[3].unlocked and rows[3].level == 1)
    assert(rows[7].skill_based and rows[7].lock_texture == "guis/textures/pd2/lock_skill")
    assert(not gui:select_armor_variant(1, {name="level_7",unlocked=true}, gui))
    gui:next_suit(1)
    assert(p1.armor_variant == "level_3")
    gui:next_suit(1)
    assert(p1.armor_variant == "level_1")
    gui:previous_suit(1)
    assert(p1.armor_variant == "level_3")
    if pass == 1 then dofile("hooks/crewmanagementgui_compat.lua") end
end

-- Skill-based weapon removed later also clears its snapshot without
-- changing the actual crafted item or the crew's other equipment.
assert(market:set_henchman_weapon(1, "primaries", 3))
native_weapons.skill_gun.unlocked = false
post.HenchmenU37_CrewProgression_on_unaquired_weapon_platform(market)
assert(p1.primary == nil and p1.secondary == "glock_npc" and inventory.primaries[3])

print("PASS: U37 progression, infamy, raw/finished load, ICTV respec, preserved snapshots and inventory, both native armor GUI paths")
