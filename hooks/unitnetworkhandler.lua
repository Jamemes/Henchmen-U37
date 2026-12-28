-- Update 37.1's set_unit RPC already carries an outfit_string for peer_id 0,
-- but ignores it for AI. Reuse that field for a versioned Henchmen payload.
local _old_set_unit = UnitNetworkHandler.set_unit
function UnitNetworkHandler:set_unit(unit, character_name, outfit_string, outfit_version, peer_id, team_id, ...)
    _old_set_unit(self, unit, character_name, outfit_string, outfit_version, peer_id, team_id, ...)

    if peer_id == 0 and HenchmenU37.is_payload(outfit_string) and alive(unit) then
        local loadout = HenchmenU37.deserialize_loadout(outfit_string)
        if loadout then
            HenchmenU37.apply_loadout(unit, loadout)
        end
    end
end
