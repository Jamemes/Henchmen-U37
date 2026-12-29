-- Exercise U37's incremental upgrade contract for a crew of one to three.
local hooks = {}
Hooks = {PostHook = function(_, _, _, id, fn) hooks[id] = fn end}
UpgradesTweakData, PlayerManager, TeamAIBase, CopDamage = {}, {}, {}, {}
tweak_data = {upgrades = {}}
dofile("hooks/upgradestweakdata.lua")
hooks.HenchmenU37_AddCrewSkillDefinitions(tweak_data.upgrades)
function deep_clone(t)
    local result = {}
    for k,v in pairs(t) do result[k] = v end
    return result
end
local grenades = 0
local player = setmetatable({_global = {upgrades = {team = {}}}}, {__index = PlayerManager})
managers = {player = player}
function PlayerManager:max_health() return 23 end
function PlayerManager:health_skill_multiplier() return 1 end
function player:aquire_incremental_upgrade(u)
    local values = self._global.upgrades[u.category]
    values[u.upgrade] = (values[u.upgrade] or 0) + 1
    assert(tweak_data.upgrades.values[u.category][u.upgrade][values[u.upgrade]])
end
function player:unaquire_incremental_upgrade(u)
    local values = self._global.upgrades[u.category]
    local level = assert(values[u.upgrade]) - 1
    values[u.upgrade] = level > 0 and level or nil
end
function player:upgrade_value(category, upgrade, fallback)
    local level = self._global.upgrades[category][upgrade]
    return level and tweak_data.upgrades.values[category][upgrade][level] or fallback
end
function player:crew_ai_cable_ties() end
function player:player_unit() return self end
function player:add_grenade_amount(n) grenades = grenades + n end
dofile("hooks/playermanager.lua")
dofile("hooks/teamaibase.lua")
dofile("hooks/copdamage.lua")
local bots = {}
for i = 1, 3 do bots[i] = setmetatable({}, {__index = TeamAIBase}) end
bots[1]:set_henchman_loadout({skill = "crew_healthy", ability = "crew_inspire"})
assert(player:max_health() == 29 and player:crew_ability_upgrade_value("crew_inspire") == 360)
bots[2]:set_henchman_loadout({skill = "crew_generous", ability = "crew_interact"})
assert(player:crew_ability_upgrade_value("crew_inspire") == 240)
bots[3]:set_henchman_loadout({ability = "crew_scavenge"})
assert(player:crew_ability_upgrade_value("crew_inspire") == 120)
assert(player:crew_ability_upgrade_value("crew_interact") == 0.25)
assert(player:crew_ability_upgrade_value("crew_scavenge") == 0.6)
local function kill()
    hooks.HenchmenU37_CrewGenerous({}, {attacker_unit = player, result = {type = "death"}})
end
for i = 1, 34 do kill() end
assert(grenades == 0)
kill()
assert(grenades == 1)
local revived, cooldown = false, nil
TeamAILogicTravel = {update = function() error("revive objective ignored") end}
function player:has_category_upgrade(c,k) return self._global.upgrades[c][k] ~= nil end
function player:start_custom_cooldown(c,k,v) cooldown = v end
function alive(unit) return unit ~= nil end
mvector3 = {distance_sq = function() return 300 * 300 end}
managers.groupai = {state = function() return {all_AI_criminals = function() return {} end, whisper_mode = function() return true end} end}
local target = {position = function() end, character_damage = function() end,
    interaction = function() return {active = function() return true end, interact = function() revived = true end} end}
local actor = {position = function() end, brain = function() return {set_objective = function() end} end,
    sound = function() return {say = function() end} end}
dofile("hooks/crew_inspire.lua")
TeamAILogicTravel.update({unit = actor, objective = {type = "revive", follow_unit = target}})
assert(revived and cooldown == 120)
bots[1]:set_henchman_loadout({})
assert(player:max_health() == 23 and player:crew_ability_upgrade_value("crew_inspire") == 0)
for _, bot in ipairs(bots) do bot:remove_henchman_upgrades() end
assert(next(player._global.upgrades.team) == nil)
print("Crew bonus lifecycle, Inspire and Generous: PASS")
