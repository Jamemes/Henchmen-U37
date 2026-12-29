-- Wrap the native spawn path, leaving navigation/AI objective logic intact.
local _old_spawn_one_teamAI = GroupAIStateBase.spawn_one_teamAI
function GroupAIStateBase:spawn_one_teamAI(...)
    local unit = _old_spawn_one_teamAI(self, ...)
    if alive(unit) and Network:is_server() then
        local character_name = managers.criminals:character_name_by_unit(unit)
        if character_name then
            local loadout, index = managers.criminals:_reserve_loadout_for(character_name)
            HenchmenU37.apply_loadout(unit, loadout)

            local session = managers.network and managers.network:session()
            if session then
                local team_id = tweak_data.levels:get_default_team_ID("player")
                local payload = HenchmenU37.serialize_loadout(index, loadout)
                session:send_to_peers_synched("set_unit", unit, character_name, payload, 0, 0, team_id)
            end
        end
    end
    return unit
end
