-- The original travel/assault enter and update methods assume an equipped
-- weapon and its native usage range. Recover the bot's actual stock weapon
-- rather than fabricating a range or letting thousands of fatal errors loop.
local function ensure_range(data)
    local unit = data and data.unit
    if not alive(unit) then return false end
    local inventory = unit:inventory()
    -- If an external hook changes the inventory class, leave its native
    -- logic alone rather than stopping every bot on this compatibility check.
    if not inventory or not inventory.ensure_henchman_weapon then return true end

    local function range_for(weapon)
        if not alive(weapon) then return nil end
        local base = weapon:base()
        local td = base and base.weapon_tweak_data and base:weapon_tweak_data()
        local usage = td and td.usage
        local entry = usage and data.char_tweak and data.char_tweak.weapon and data.char_tweak.weapon[usage]
        return entry and entry.range
    end

    local equipped = inventory:equipped_selection()
    local selection = equipped and inventory._available_selections and inventory._available_selections[equipped]
    local range = range_for(selection and selection.unit)
    if not range then
        local t = data.t or TimerManager:game():time()
        if data._hu37_weapon_retry_t and t < data._hu37_weapon_retry_t then return false end
        data._hu37_weapon_retry_t = t + 0.5
        local weapon = inventory:ensure_henchman_weapon()
        range = range_for(weapon)
        if not range and inventory.restore_henchman_default_weapon then
            -- Invalid usage of a custom NPC weapon is as unusable as no gun.
            inventory:restore_henchman_default_weapon(2, true)
            range = range_for(inventory:ensure_henchman_weapon())
        end
        if not range then return false end
    end
    data._hu37_weapon_retry_t = nil
    if data.internal_data then data.internal_data.weapon_range = range end
    return true
end

local function patch(logic)
    if type(logic) ~= "table" or logic._hu37_weapon_guard then return end
    local enter, update = logic.enter, logic.update
    if type(enter) ~= "function" or type(update) ~= "function" then return end
    logic._hu37_weapon_guard = true
    function logic.enter(data, new_logic_name, enter_params)
        if not ensure_range(data) then
            -- No valid gun yet: leave native entry deferred until recovery.
            data._hu37_pending_weapon_entry = {logic = logic, name = new_logic_name, params = enter_params}
            return
        end
        data._hu37_pending_weapon_entry = nil
        return enter(data, new_logic_name, enter_params)
    end
    function logic.update(data)
        if not ensure_range(data) then return end
        local pending = data._hu37_pending_weapon_entry
        if pending and pending.logic == logic then
            data._hu37_pending_weapon_entry = nil
            enter(data, pending.name, pending.params)
        end
        return update(data)
    end
end

patch(TeamAILogicTravel)
patch(TeamAILogicAssault)
