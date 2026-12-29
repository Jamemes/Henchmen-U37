-- Isolated harness for hooks/teamai_damage.lua.
local delayed = {}
local cooldown_started = nil
local listener_data = nil
local recovered = 0
local incapacitated = 0
local removed = {}

TeamAIDamage = {}
function TeamAIDamage:damage_tase(attack_data)
    if self._cannot then return nil end
    self._to_incapacitated_clbk_id = "native_incap"
    return {variant = "tase", result = {type = "hurt"}}
end
function TeamAIDamage:clbk_exit_to_incapacitated()
    self._to_incapacitated_clbk_id = nil
    incapacitated = incapacitated + 1
end
function TeamAIDamage:on_tase_ended()
    if self._to_incapacitated_clbk_id then
        removed[self._to_incapacitated_clbk_id] = true
        self._to_incapacitated_clbk_id = nil
        recovered = recovered + 1
    end
end
function TeamAIDamage:_clear_damage_transition_callbacks() end

CopDamage = {}
function CopDamage:dead() return self._dead or false end
function CopDamage:_call_listeners(data) listener_data = data end

local direction = setmetatable({x=0,y=1,z=0}, {__unm=function(v) return {x=-v.x,y=-v.y,z=-v.z} end})
local taser = {
    movement = function()
        return {
            m_head_pos = function() return {x=1,y=2,z=3} end,
            _action_common_data = {fwd = direction}
        }
    end,
    character_damage = function() return cop end,
    sound = function() return {play = function(_, event) assert(event == "tase_counter_attack") end} end
}
cop = setmetatable({}, {__index = CopDamage})

function alive(unit) return unit ~= nil and unit._alive ~= false end
mvector3 = {copy = function(v) return {x=v.x,y=v.y,z=v.z} end}
Vector3 = function() return {x=0,y=0,z=0} end
Network = {is_server = function() return true end}
TimerManager = {game = function() return {time = function() return 10 end} end}
callback = function(obj, _, method) return function() return obj[method](obj) end end
managers = {
    player = {
        has_category_upgrade = function(_, category, upgrade)
            return category == "team" and upgrade == "crew_ai_counter_tase"
        end,
        is_custom_cooldown_not_active = function() return true end,
        crew_ability_upgrade_value = function(_, upgrade, default)
            assert(upgrade == "crew_ai_counter_tase")
            return 120
        end,
        start_custom_cooldown = function(_, category, upgrade, value)
            cooldown_started = {category, upgrade, value}
        end
    },
    enemy = {
        add_delayed_clbk = function(_, id, fn, at) delayed[id] = {fn=fn, at=at} end,
        remove_delayed_clbk = function(_, id) removed[id] = true end
    }
}

Hooks = {PostHook = function() end}
dofile(arg[1] or "hooks/teamai_damage.lua")

local unit = {_key = 42}
function unit:key() return self._key end
function unit:movement() return {m_head_pos = function() return {x=0,y=0,z=0} end} end
local damage = setmetatable({_unit=unit, _char_dmg_tweak={TASED_TIME=10}}, {__index=TeamAIDamage})
local result = damage:damage_tase({attacker_unit=taser})
assert(result and result.variant == "tase", "native tase result was not preserved")
local id = damage._to_counter_tase_clbk_id
assert(id and delayed[id], "counter-tase callback was not scheduled")
delayed[id].fn()
assert(listener_data and listener_data.variant == "counter_tased", "counter reaction was not sent")
assert(listener_data.damage == 0, "counter reaction must not deal damage")
assert(cooldown_started and cooldown_started[3] == 120, "shared cooldown was not started")
assert(damage._to_incapacitated_prevent == true, "incapacitation was not marked preventable")
damage:clbk_exit_to_incapacitated()
assert(recovered == 1, "native recovery was not invoked")
assert(incapacitated == 0, "bot should not be incapacitated after a successful counter")
assert(damage._to_incapacitated_clbk_id == nil, "native incapacitation callback was not cleared")

-- No active ability: do not schedule a counter callback.
managers.player.has_category_upgrade = function() return false end
local damage2 = setmetatable({_unit=unit, _char_dmg_tweak={TASED_TIME=10}}, {__index=TeamAIDamage})
damage2:damage_tase({attacker_unit=taser})
assert(damage2._to_counter_tase_clbk_id == nil, "counter callback was scheduled without the ability")

-- Dead taser target receives no force_hurt event.
cop._dead = true
listener_data = nil
damage2._taser_unit = taser
damage2:give_shock_to_taser_no_damage()
assert(listener_data == nil, "dead taser should not receive counter reaction")

-- A bot already in bleedout cannot start a second tase transition.
local downed = setmetatable({_unit=unit, _char_dmg_tweak={TASED_TIME=10}, _bleed_out=true}, {__index=TeamAIDamage})
assert(downed:damage_tase({attacker_unit=taser}) == nil)
assert(downed._to_counter_tase_clbk_id == nil and downed._taser_unit == nil)

-- If native tase rejects the event, do not retain a stale attacker reference.
local rejected = setmetatable({_unit=unit, _char_dmg_tweak={TASED_TIME=10}, _cannot=true}, {__index=TeamAIDamage})
assert(rejected:damage_tase({attacker_unit=taser}) == nil)
assert(rejected._to_counter_tase_clbk_id == nil and rejected._taser_unit == nil)
print("counter-tase harness: PASS")
