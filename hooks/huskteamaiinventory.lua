-- HuskTeamAIInventory inherits HuskCopInventory, not TeamAIInventory.
-- Both hook entrypoints install the compatible aliases once classes exist.
if HenchmenU37 and HenchmenU37.install_husk_team_ai_inventory then
    HenchmenU37.install_husk_team_ai_inventory()
end

-- The native equipped-weapon RPC may arrive after our profile payload.
-- Reuse an already-present stock or crafted gun instead of recreating it
-- with its original NPC slot (which can overwrite Wolf's relocated MP5).
if HuskTeamAIInventory and not HuskTeamAIInventory._hu37_weapon_sync_patched then
    local native_sync = HuskTeamAIInventory.synch_equipped_weapon
    if native_sync then
        HuskTeamAIInventory._hu37_weapon_sync_patched = true
        function HuskTeamAIInventory:synch_equipped_weapon(index, blueprint_string)
            if self._hu37_applied_loadout and self._get_weapon_name_from_sync_index then
                local name = self._get_weapon_name_from_sync_index(index)
                for slot, selection in pairs(self._available_selections or {}) do
                    local unit = selection.unit
                    if alive(unit) then
                        local base = unit:base()
                        local same = name ~= nil and (base._factory_id == name or unit:name() == name)
                        if same and (not blueprint_string or blueprint_string == ""
                            or base.blueprint_to_string and base:blueprint_to_string() == blueprint_string) then
                            self:equip_selection(slot, true)
                            return
                        end
                    end
                end
            end
            return native_sync(self, index, blueprint_string)
        end
    end
end
