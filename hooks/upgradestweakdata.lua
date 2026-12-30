-- Backport the passive crew-skill definitions and their values from the
-- modern Crew Management system. Update 37.1 has no crew skill tables.

Hooks:PostHook(UpgradesTweakData, "init", "HenchmenU37_AddCrewSkillDefinitions", function(self)
    self.values = self.values or {}
    self.values.team = self.values.team or {}
    -- Additional native TeamAI bullet damage delay by U37 armor level.
    -- Suit preserves the classic 0-second AI interval. ICTV reaches the
    -- 0.35-second interval; larger hits may still pass.
    self.henchman_armor_damage_interval = {0, 0.04, 0.08, 0.12, 0.18, 0.25, 0.35}
    -- Resistance applies to ordinary hurt animation severity only, not
    -- actual damage, getting downed, tased, arrested or killed.
    self.henchman_armor_stagger_resistance = {0, 0.15, 0.30, 0.45, 0.60, 0.80, 1}

    local values = {
        crew_add_health = {6},
        crew_add_armor = {3},
        crew_add_dodge = {0.05},
        crew_add_concealment = {3},
        crew_add_stamina = {50},
        crew_reduce_speed_penalty = {0.5},
        crew_faster_reload = {1.5},
        crew_faster_swap = {1.5},
        crew_throwable_regen = {35},
        crew_health_regen = {0.5},
        crew_active = {1, 2, 3},
        crew_inspire = {{360, 240, 120}},
        crew_scavenge = {{0.2, 0.4, 0.6}},
        crew_interact = {{0.75, 0.5, 0.25}},
        crew_ai_ap_ammo = {true},
        crew_ai_cable_ties = {{2, 3, 4}},
        crew_ai_counter_strike = {{360, 240, 120}},
        crew_ai_counter_tase = {{180, 120, 60}}
    }

    for name, value in pairs(values) do
        self.values.team[name] = value
    end

    self.crew_ability_definitions = {
        crew_inspire = {
            icon = "wp_revive",
            name_id = "hu37_ability_inspire"
        },
        crew_scavenge = {
            icon = "equipment_ammo_bag",
            name_id = "hu37_ability_scavenge"
        },
        crew_interact = {
            icon = "pd2_generic_interact",
            name_id = "hu37_ability_interact"
        },
        crew_ai_ap_ammo = {
            icon = "wp_target",
            name_id = "hu37_ability_ap_ammo"
        },
        crew_ai_cable_ties = {
            icon = "equipment_cable_ties",
            name_id = "hu37_ability_cable_ties"
        },
        crew_ai_counter_strike = {
            icon = "wp_rescue",
            name_id = "hu37_ability_counter_strike"
        },
        crew_ai_counter_tase = {
            icon = "mugshot_electrified",
            name_id = "hu37_ability_counter_tase"
        }
    }

    -- CrewManagementGui expects the modern `crew_descs` formatting values.
    -- U37.1 has no such table, so add it only when the game has not supplied it.
    if not self.crew_descs then
        self.crew_descs = {
            crew_healthy = {value1 = "60"},
            crew_sturdy = {value1 = "30"},
            crew_evasive = {value1 = "5"},
            crew_quiet = {value1 = "3"},
            crew_motivated = {value1 = "50", value2 = "50%"},
            crew_eager = {value1 = "50%", value2 = "50%"},
            crew_generous = {value1 = "35"},
            crew_regen = {value1 = "5", value2 = "5"},
            crew_inspire = {value1 = "6", value2 = "2"},
            crew_scavenge = {value1 = "20%", value2 = "+20%"},
            crew_interact = {value1 = "25%", value2 = "+25%"},
            crew_ai_cable_ties = {value1 = "+2", value2 = "+1"},
            crew_ai_flashbang = {value1 = "6", value2 = "2"},
            crew_ai_counter_strike = {value1 = "6", value2 = "2"},
            crew_ai_counter_tase = {value1 = "3", value2 = "1"}
        }
    end

    self.crew_skill_definitions = {
        crew_healthy = {
            icon = "equipment_doctor_bag",
            name_id = "hu37_skill_healthy",
            upgrades = {{category = "team", upgrade = "crew_add_health", value = 1}}
        },
        crew_sturdy = {
            icon = "mugshot_health_armor",
            name_id = "hu37_skill_sturdy",
            upgrades = {{category = "team", upgrade = "crew_add_armor", value = 1}}
        },
        crew_evasive = {
            icon = "wp_escort",
            name_id = "hu37_skill_evasive",
            upgrades = {{category = "team", upgrade = "crew_add_dodge", value = 1}}
        },
        crew_regen = {
            icon = "interaction_help",
            name_id = "hu37_skill_regen",
            upgrades = {{category = "team", upgrade = "crew_health_regen", value = 1}}
        },
        crew_motivated = {
            icon = "pd2_goto",
            name_id = "hu37_skill_motivated",
            upgrades = {
                {category = "team", upgrade = "crew_add_stamina", value = 1},
                {category = "team", upgrade = "crew_reduce_speed_penalty", value = 1}
            }
        },
        crew_eager = {
            icon = "pd2_kill",
            name_id = "hu37_skill_eager",
            upgrades = {
                {category = "team", upgrade = "crew_faster_swap", value = 1},
                {category = "team", upgrade = "crew_faster_reload", value = 1}
            }
        },
        crew_quiet = {
            icon = "wp_suspicious",
            name_id = "hu37_skill_quiet",
            upgrades = {{category = "team", upgrade = "crew_add_concealment", value = 1}}
        },
        crew_generous = {
            icon = "equipment_c4",
            name_id = "hu37_skill_generous",
            upgrades = {{category = "team", upgrade = "crew_throwable_regen", value = 1}}
        }
    }
end)
