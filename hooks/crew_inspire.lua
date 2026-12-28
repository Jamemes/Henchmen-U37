-- Crew Inspire: a Team AI performing a normal revive can finish it instantly
-- when the shared Inspire cooldown is ready.
local _old_travel_update = TeamAILogicTravel.update
function TeamAILogicTravel.update(data)
    local objective = data and data.objective
    if objective and objective.type == "revive" and objective.follow_unit
        and managers.player:has_category_upgrade("team", "crew_inspire")
        and managers.player:is_custom_cooldown_not_active("team", "crew_inspire") then
        local attention = data.detected_attention_objects and data.detected_attention_objects[objective.follow_unit:key()]
        local revive_unit = attention and attention.unit
        if alive(revive_unit) then
            local dist_sq = mvector3.distance_sq(data.unit:position(), revive_unit:position())
            if dist_sq < 810000 then
                local interaction = revive_unit:interaction()
                local damage = revive_unit:character_damage()
                local can_revive
                if interaction then
                    can_revive = interaction:active()
                else
                    can_revive = damage and (damage:need_revive() or damage:arrested())
                end
                if can_revive then
                    data.unit:brain():set_objective()
                    data.unit:sound():say("f36x_any", true, false)
                    local cooldown = managers.player:crew_ability_upgrade_value("crew_inspire", 360)
                    managers.player:start_custom_cooldown("team", "crew_inspire", cooldown)
                    if interaction then
                        interaction:interact(data.unit)
                    else
                        local hint = damage:need_revive() and 2 or 3
                        local session = managers.network and managers.network:session()
                        if session then
                            session:send_to_peers_synched("sync_teammate_helped_hint", hint, revive_unit, data.unit)
                        end
                        damage:revive(data.unit)
                        if managers.trade and managers.trade.sync_teammate_helped_hint then
                            managers.trade:sync_teammate_helped_hint(revive_unit, data.unit, hint)
                        end
                    end
                    if not managers.groupai:state():whisper_mode() then
                        managers.groupai:state():propagate_alert({
                            "vo_cbt",
                            data.unit:movement():m_head_pos(),
                            500,
                            data.SO_access,
                            data.unit
                        })
                    end
                    return
                end
            end
        end
    end
    return _old_travel_update(data)
end
