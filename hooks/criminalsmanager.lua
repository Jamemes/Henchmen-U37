-- Expand the vanilla roster from two to three AI crew members before the
-- manager instance is created. Update 37.1 reads this class value at runtime.
HenchmenU37 = HenchmenU37 or {}
HenchmenU37.MAX_PROFILES = 3
CriminalsManager.MAX_NR_TEAM_AI = HenchmenU37.MAX_PROFILES

Hooks:PostHook(CriminalsManager, "init", "HenchmenU37_CriminalsInit", function(self)
    self._loadout_map = self._loadout_map or {}
    self._loadout_slots = self._loadout_slots or {}
    for i = 1, HenchmenU37.MAX_PROFILES do
        self._loadout_slots[i] = self._loadout_slots[i] or {}
    end
end)

local _old_get_free_character_name = CriminalsManager.get_free_character_name
function CriminalsManager:get_free_character_name(...)
    local preferred = managers.blackmarket and managers.blackmarket:preferred_henchmen()
    if preferred then
        local members = {}
        local session = managers.network and managers.network:session()
        if session and session.all_members then
            local ok, result = pcall(function()
                return session:all_members()
            end)
            if ok and type(result) == "table" then
                members = result
            end
        elseif managers.network and managers.network.game and managers.network:game() then
            local game = managers.network:game()
            if game.all_members then
                local ok, result = pcall(function()
                    return game:all_members()
                end)
                if ok and type(result) == "table" then
                    members = result
                end
            end
        end

        for i = 1, HenchmenU37.MAX_PROFILES do
            local name = preferred[i]
            if name and not self:character_taken_by_name(name) then
                local assigned = false
                for _, member in pairs(members) do
                    if member and member._assigned_name == name then
                        assigned = true
                        break
                    end
                end
                if not assigned then
                    return name
                end
            end
        end
    end

    return _old_get_free_character_name(self, ...)
end

function CriminalsManager:_reserve_loadout_for(character)
    self._loadout_map = self._loadout_map or {}
    self._loadout_slots = self._loadout_slots or {}

    local index = self._loadout_map[character]
    if not index then
        local preferred = managers.blackmarket:preferred_henchmen()
        for i = 1, HenchmenU37.MAX_PROFILES do
            if preferred[i] == character then
                index = i
                break
            end
        end
    end

    if not index then
        for i = 1, HenchmenU37.MAX_PROFILES do
            local current = self._loadout_slots[i] and self._loadout_slots[i].character
            if not current or not self:character_taken_by_name(current) then
                index = i
                break
            end
        end
    end

    index = index or 1
    self._loadout_slots[index] = self._loadout_slots[index] or {}
    self._loadout_slots[index].character = character
    self._loadout_map[character] = index

    return managers.blackmarket:henchman_loadout(index), index
end

function CriminalsManager:get_loadout_for(character)
    local loadout, index = self:_reserve_loadout_for(character)
    return loadout, index
end

function CriminalsManager:get_loadout_string_for(character)
    local loadout, index = self:_reserve_loadout_for(character)
    return HenchmenU37.serialize_loadout(index, loadout)
end

Hooks:PostHook(CriminalsManager, "_remove", "HenchmenU37_ReleaseCharacterProfile", function(self, id)
    local data = self._characters and self._characters[id]
    local name = data and data.name
    local index = name and self._loadout_map and self._loadout_map[name]
    if index then
        self._loadout_map[name] = nil
        if self._loadout_slots and self._loadout_slots[index] and self._loadout_slots[index].character == name then
            self._loadout_slots[index].character = nil
        end
    end
end)


-- Reserve and apply the profile before TeamAIMovement asks the inventory to
-- preload its mask. This makes the selected mask available on the first spawn.
Hooks:PostHook(CriminalsManager, "add_character", "HenchmenU37_ApplyProfileOnAdd", function(self, name, unit, peer_id, ai)
    if ai and Network:is_server() then
        local loadout = HenchmenU37.prepare_character_loadout(name)
        HenchmenU37.apply_armor_variant(unit, loadout and loadout.armor_variant)
    end
end)

-- Reapply the character's saved appearance when an AI unit is recreated.
Hooks:PostHook(CriminalsManager, "set_unit", "HenchmenU37_ApplyProfileOnRespawn", function(self, name, unit)
    -- Update 37.1 character_data_by_name() returns the mutable data table
    -- (including .ai), not a character wrapper object.
    local character_data = self.character_data_by_name and self:character_data_by_name(name)
    if character_data and character_data.ai and Network:is_server() then
        local loadout = HenchmenU37.prepare_character_loadout(name)
        HenchmenU37.apply_armor_variant(unit, loadout and loadout.armor_variant)
    end
end)
