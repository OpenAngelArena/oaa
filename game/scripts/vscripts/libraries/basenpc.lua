--[[ Extension functions for CDOTA_BaseNPC

-HasLearnedAbility(abilityName)
  Checks if the unit has at least one point in ability abilityName.
  Primarily for checking if talents have been learned.
--]]

-- This file is also loaded on client

if IsServer() then
  function CDOTA_BaseNPC:HasLearnedAbility(abilityName)
    local ability = self:FindAbilityByName(abilityName)
    if ability then
      return ability:GetLevel() > 0
    end
    return false
  end

  -- caster is needed for debuff amplification (bosses and creeps dont have that for now)
  -- ability is needed to check if it's an item (because Nether Core does not affect items)
  -- or if it's a passive without a cooldown (because Nether Core does not affect those)
  function CDOTA_BaseNPC:GetValueChangedByStatusResistance(value, caster, ability)
    if self and value then
      local status_resist = self:GetStatusResistance()
      local other_debuff_duration_decrease = 0
      local debuff_amplifications = 0
      local isItem = false
      local isPassive = false
      local hasCooldown = true
      if ability and not ability:IsNull() then
        isItem = ability:IsItem()
        isPassive = ability:IsPassive()
        hasCooldown = ability:GetCooldown(-1) ~= 0
      end
      if caster and not caster:IsNull() then
        if caster:HasModifier("modifier_item_nether_core_passive") and not isItem and not (isPassive and not hasCooldown) then
          local nether_core_mod = caster:FindModifierByNameAndCaster("modifier_item_nether_core_passive", caster)
          if nether_core_mod and nether_core_mod:IsFirstItemInInventory() then
            local nether_core_item = nether_core_mod:GetAbility()
            if nether_core_item then
              local duration_decrease = nether_core_item:GetSpecialValueFor("modifier_duration_decrease")
              other_debuff_duration_decrease = 1 - (1 - duration_decrease / 100) * (1 - other_debuff_duration_decrease)
            end
          end
        end
        local ursa_debuff_amp = caster:FindAbilityByName("ursa_bear_down")
        local lion_debuff_amp = caster:HasModifier("modifier_lion_to_hell_and_back_buff")
        local bristle_debuff_amp = caster:FindAbilityByName("bristleback_prickly")
        local rubick_debuff_amp = caster:FindAbilityByName("rubick_curiosity")
        local timeless_debuff_amp = caster:HasModifier("modifier_item_enhancement_timeless")
        --local antimage_counterspell_debuff_amp = -- hard to detect if the spell is reflected
        if ursa_debuff_amp and not ursa_debuff_amp:IsNull() then
          if ursa_debuff_amp:GetLevel() > 0 then
            local bear_down_debuff_amp = math.abs(ursa_debuff_amp:GetSpecialValueFor("debuff_amp"))
            debuff_amplifications = (1 + debuff_amplifications) * (1 + bear_down_debuff_amp / 100) - 1
          end
        end
        if lion_debuff_amp then
          local to_hell_and_back_mod = caster:FindModifierByNameAndCaster("modifier_lion_to_hell_and_back_buff", caster)
          if to_hell_and_back_mod then
            local to_hell_and_back_ability = to_hell_and_back_mod:GetAbility()
            if to_hell_and_back_ability and not to_hell_and_back_ability:IsNull() then
              if to_hell_and_back_ability:GetLevel() > 0 then
                local to_hell_and_back_debuff_amp = to_hell_and_back_ability:GetSpecialValueFor("debuff_amp")
                debuff_amplifications = (1 + debuff_amplifications) * (1 + to_hell_and_back_debuff_amp / 100) - 1
              end
            end
          end
        end
        if bristle_debuff_amp and not bristle_debuff_amp:IsNull() then
          if bristle_debuff_amp:GetLevel() > 0 then
            local prickly_debuff_amp = math.abs(bristle_debuff_amp:GetSpecialValueFor("amp_pct"))
            local angle = bristle_debuff_amp:GetSpecialValueFor("angle")
            -- The y value of the angles vector contains the angle we actually want: where units are directionally facing in the world.
            local bristle_angle = caster:GetAnglesAsVector().y
            local origin_difference = caster:GetAbsOrigin() - self:GetAbsOrigin()
            -- Get the radian of the origin difference between the victim and Bristleback. We use this to figure out at what angle the victim is at relative to Bristleback.
            local origin_difference_radian = math.atan2(origin_difference.y, origin_difference.x)
            -- Convert the radian to degrees.
            origin_difference_radian = origin_difference_radian * 180
            local victim_angle = origin_difference_radian / math.pi
            victim_angle = victim_angle + 180.0
            -- Finally, get the angle at which Bristleback is facing the attacker.
            local result_angle = victim_angle - bristle_angle
            result_angle = math.abs(result_angle)
            if result_angle >= (180 - (angle / 2)) and result_angle <= (180 + (angle / 2)) then
              debuff_amplifications = (1 + debuff_amplifications) * (1 + prickly_debuff_amp / 100) - 1
            end
          end
        end
        if rubick_debuff_amp and not rubick_debuff_amp:IsNull() then
          if rubick_debuff_amp:GetLevel() > 0 then
            local base_curiosity_debuff_amp = math.abs(rubick_debuff_amp:GetSpecialValueFor("curiosity_modifier_amp"))
            local curiosity_factor = rubick_debuff_amp:GetSpecialValueFor("curiosity_factor")
            local hero_lvl = caster:GetLevel()
            local curiosity_from_spell_casts = caster:FindModifierByName("modifier_rubick_curiosity")
            local curiosity_from_kills = caster:FindModifierByName("modifier_rubick_curiosity_from_heroes_tracker")
            local total_curiosity = hero_lvl
            if curiosity_from_spell_casts then
              total_curiosity = total_curiosity + curiosity_from_spell_casts:GetStackCount()
            end
            if curiosity_from_kills then
              total_curiosity = total_curiosity + curiosity_from_kills:GetStackCount()
            end
            -- Calculating total curiosity debuff amp
            local curiosity_debuff_amp
            if curiosity_factor ~= 0 then
              curiosity_debuff_amp = total_curiosity * base_curiosity_debuff_amp * curiosity_factor
            else
              curiosity_debuff_amp = total_curiosity * base_curiosity_debuff_amp
            end
            debuff_amplifications = (1 + debuff_amplifications) * (1 + curiosity_debuff_amp / 100) - 1
          end
        end
        if timeless_debuff_amp then
          local timeless_mod = caster:FindModifierByNameAndCaster("modifier_item_enhancement_timeless", caster)
          if timeless_mod then
            local timeless_item = timeless_mod:GetAbility()
            if timeless_item and not timeless_item:IsNull() then
              local timeless_amp = math.abs(timeless_item:GetSpecialValueFor("debuff_amp"))
              debuff_amplifications = (1 + debuff_amplifications) * (1 + timeless_amp / 100) - 1
            end
          end
        end
      end

      -- Capping max status resistance
      local new_value = value * (1 - status_resist) * (1 - other_debuff_duration_decrease) * (1 + debuff_amplifications)
      if new_value <= 0.01 or status_resist >= 1 or other_debuff_duration_decrease >= 1 or debuff_amplifications < 0 then
        return value*0.01
      end

      return new_value
    end
  end

  function GetValueChangedByBuffAmplification(value, victim, caster)
    if victim and value then
      local buff_amplifications = 0
      if caster and not caster:IsNull() then
        local largo_buff_amp = caster:FindAbilityByName("largo_encore")
        local rubick_buff_amp = caster:FindAbilityByName("rubick_curiosity")
        if largo_buff_amp and not largo_buff_amp:IsNull() then
          if largo_buff_amp:GetLevel() > 0 then
            local largo_encore_buff_amp = largo_buff_amp:GetSpecialValueFor("buff_amplification")
              buff_amplifications = (1 + buff_amplifications) * (1 + largo_encore_buff_amp / 100) - 1
            end
          end
        if rubick_buff_amp and not rubick_buff_amp:IsNull() then
          if rubick_buff_amp:GetLevel() > 0 then
            local base_curiosity_buff_amp = rubick_buff_amp:GetSpecialValueFor("curiosity_modifier_amp")
            local curiosity_factor = rubick_buff_amp:GetSpecialValueFor("curiosity_factor")
            local hero_lvl = caster:GetLevel()
            local curiosity_from_spell_casts = caster:FindModifierByName("modifier_rubick_curiosity")
            local curiosity_from_kills = caster:FindModifierByName("modifier_rubick_curiosity_from_heroes_tracker")
            local total_curiosity = hero_lvl
            if curiosity_from_spell_casts then
              total_curiosity = total_curiosity + curiosity_from_spell_casts:GetStackCount()
            end
            if curiosity_from_kills then
              total_curiosity = total_curiosity + curiosity_from_kills:GetStackCount()
            end
            -- Calculating total curiosity buff amp
            local curiosity_buff_amp
            if curiosity_factor ~= 0 then
              curiosity_buff_amp = total_curiosity * base_curiosity_buff_amp * curiosity_factor
            else
              curiosity_buff_amp = total_curiosity * base_curiosity_buff_amp
            end
            buff_amplifications = (1 + buff_amplifications) * (1 + curiosity_buff_amp / 100) - 1
          end
        end
      end

      local new_value = value * (1 + buff_amplifications)
      if buff_amplifications <= -1 then
        return value
      end

      return new_value
    end
  end

  -- This is for modifying values of forced-movement debuffs (e.g. knockbacks or enemy force staff)
  function CDOTA_BaseNPC:GetValueChangedByKnockbackResistance(value)
    if self and value then
      local total_knockback_resistance = 0
      local solid_core = self:FindAbilityByName("magnataur_solid_core")
      local gyro_scope = self:FindAbilityByName("gyrocopter_innate_oaa")
      local tough_mod = self:FindModifierByNameAndCaster("modifier_item_enhancement_tough", self)
      if solid_core and not solid_core:IsNull() then
        if solid_core:GetLevel() > 0 then
          local knockback_resist = solid_core:GetSpecialValueFor("knockback_reduction")
          total_knockback_resistance = 1 - (1 - knockback_resist / 100) * (1 - total_knockback_resistance)
        end
      end
      if gyro_scope and not gyro_scope:IsNull() then
        if gyro_scope:GetLevel() > 0 then
          local knockback_resist = gyro_scope:GetSpecialValueFor("knockback_reduction")
          total_knockback_resistance = 1 - (1 - knockback_resist / 100) * (1 - total_knockback_resistance)
        end
      end
      if tough_mod and not tough_mod:IsNull() then
        local tough_enchantment = tough_mod:GetAbility()
        if tough_enchantment and not tough_enchantment:IsNull() then
          local knockback_resist = tough_enchantment:GetSpecialValueFor("knockback_resist")
          total_knockback_resistance = 1 - (1 - knockback_resist / 100) * (1 - total_knockback_resistance)
        end
      end
      local new_value = value * (1 - total_knockback_resistance)
      return new_value
    end
  end

  -- This is for modifying values of forced-movement buffs (e.g. friendly force staff)
  function CDOTA_BaseNPC:GetValueChangedByKnockbackAmplification(value)
    if self and value then
      local total_forced_move_reduction = 0
      local nullifier_mod = self:FindModifierByNameAndCaster("modifier_item_nullifier_mute", self)
      if nullifier_mod and not nullifier_mod:IsNull() then
        local nulllifier_ability = nullifier_mod:GetAbility()
        if nulllifier_ability and not nulllifier_ability:IsNull() then
          local reduced_movement = math.abs(nulllifier_ability:GetSpecialValueFor("knockback_reduction"))
          total_forced_move_reduction = 1 - (1 - reduced_movement / 100) * (1 - total_forced_move_reduction)
        end
      end
      local new_value = value * (1 - total_forced_move_reduction)
      return new_value
    end
  end

  function CDOTA_BaseNPC:DispelUndispellableDebuffs()
    local undispellable_item_debuffs = {
      --"modifier_heavens_halberd_debuff",               -- Heaven's Halberd debuff
      "modifier_item_nullifier_mute",                  -- Nullifier debuff
      "modifier_item_skadi_slow",
      "modifier_silver_edge_debuff",                   -- Silver Edge debuff
      -- custom:
      "modifier_item_shade_staff_trees_debuff",        -- Shade Staff debuff
      "modifier_item_rune_breaker_oaa_debuff",         -- Rune Breaker debuff
      "modifier_item_trumps_fists_frostbite",          -- Blade of Judecca passive debuff
      "modifier_item_silver_staff_debuff",             -- Silver Staff debuff
    }

    local undispellable_ability_debuffs = {
      "modifier_antimage_empowered_mana_break_debuff",              -- Anti-Mage scepter debuff
      "modifier_axe_berserkers_call",                               -- taunt
      "modifier_bex_eldritch_grasp_latch",                          -- Eldritch Grasp tentacles on enemies (slow, damage, pull)
      "modifier_bex_howling_mass_victim",                           -- Engorge: out of world and invulnerable inside Bex
      "modifier_bex_madness_debuff",                                -- Madness: forced attacks on allies (taunt)
      "modifier_bex_madness_tracker",                               -- Madness stacks
      "modifier_bloodseeker_rupture",
      "modifier_dazzle_innate_weave_armor_counter",                 -- same modifier used as a buff and debuff
      "modifier_dazzle_poison_touch",                               -- Poison Touch becomes undispellable with the talent
      "modifier_doom_bringer_doom",
      "modifier_doom_bringer_doom_aura_enemy",
      "modifier_doom_bringer_doom_break",
      --"modifier_earth_spirit_magnetize",                          -- Magnetize becomes undispellable with the talent
      "modifier_earthspirit_petrify",                               -- Earth Spirit Enchant Remnant debuff
      "modifier_enchantress_little_friends",                        -- taunt that affects creeps and bosses
      "modifier_enchantress_little_friends_aura",                   -- Enchantress scepter aura that affects neutral creeps
      "modifier_enchantress_little_friends_kill_credit",            -- Enchantress scepter debuff that allows her to take credit for the kill made with neutrals
      "modifier_forged_spirit_melting_strike_debuff",
      "modifier_grimstroke_soul_chain",
      "modifier_huskar_burning_spear_debuff",                       -- Burning Spear stacks
      "modifier_huskar_life_break_taunt",                           -- Huskar Life Break scepter taunt
      "modifier_ice_blast",
      --"modifier_invoker_deafening_blast_disarm",                  -- 7.42
      "modifier_maledict",
      --"modifier_monkey_king_quadruple_tap_counter",               -- vanilla Jingu Mastery stacks on enemies
      "modifier_obsidian_destroyer_astral_imprisonment_prison",
      "modifier_obsidian_destroyer_equilibrium_debuff_counter",     -- Astral Imprisonment stolen mana counter
      "modifier_queenofpain_sonic_wave_damage",
      "modifier_queenofpain_sonic_wave_knockback",
      "modifier_razor_eye_of_the_storm_armor",                      -- Eye of the Storm stacks
      "modifier_razor_static_link_debuff",
      "modifier_rooted_undispellable",                              -- generic undispellable root - Enchantress scepter uses this
      "modifier_sand_king_caustic_finale_orb",                      -- Caustic Finale initial debuff
      "modifier_shadow_demon_disruption",
      "modifier_shadow_demon_purge_slow",                           -- same modifier used as a buff and debuff
      "modifier_shadow_demon_shadow_poison",                        -- Shadow Poison stacks
      --"modifier_silencer_curse_of_the_silent",                    -- Arcane Curse becomes undispellable with the talent
      "modifier_slardar_amplify_damage",                            -- Corrosive Haze becomes undispellable with the talent
      "modifier_slark_pounce_leash",
      --"modifier_treant_overgrowth",                               -- Overgrowth becomes undispellable with the talent
      "modifier_tusk_walrus_kick_slow",
      "modifier_tusk_walrus_punch_slow",
      "modifier_ursa_fury_swipes_damage_increase",
      --"modifier_venomancer_poison_nova",
      "modifier_venomancer_noxious_plague_primary",
      "modifier_venomancer_noxious_plague_secondary",
      "modifier_venomancer_snakebite",                              -- Snakebite becomes undispellable with the talent
      "modifier_viper_viper_strike_slow",
      "modifier_windrunner_windrun_slow",
      "modifier_winter_wyvern_winters_curse",                       -- Winter's Curse taunt
      "modifier_winter_wyvern_winters_curse_aura",                  -- Winter's Curse Target
      -- custom:
      "modifier_monkey_king_jingu_mastery_oaa_count_debuff",        -- custom Jingu Mastery stacks on enemies
    }

    local debuffs_with_multiple_instances = {
      "modifier_bristleback_quill_spray",                           -- Quill Spray stacks
      "modifier_dazzle_innate_weave_armor",                         -- same modifier used as a buff and debuff
      "modifier_huskar_burning_spear_counter",                      -- these stacks do not do dmg without modifier_huskar_burning_spear_debuff
      "modifier_lina_slow_burn",
      "modifier_obsidian_destroyer_equilibrium_debuff",             -- Astral Imprisonment stolen mana
    }

    local function RemoveTableOfModifiersFromUnit(unit, t)
      for i = 1, #t do
        unit:RemoveModifierByName(t[i])
      end
    end

    RemoveTableOfModifiersFromUnit(self, undispellable_item_debuffs)
    RemoveTableOfModifiersFromUnit(self, undispellable_ability_debuffs)

    for i = 1, #debuffs_with_multiple_instances do
      self:RemoveAllModifiersOfName(debuffs_with_multiple_instances[i])
    end
  end

  function CDOTA_BaseNPC:DispelWeirdDebuffs()
    -- Debuffs that reduce cast range or increase cast time (reduce cast speed)
    local a = {
      "modifier_bane_enfeeble_effect",
      --"modifier_faceless_void_time_zone_effect",                  -- not in the game anymore
      --"modifier_medusa_venomed_volley_slow",                      -- does not slow cast speed anymore
      --"modifier_techies_snare_trap_slowed",                       -- not in the game yet
      "modifier_tinker_warp_grenade",
      "modifier_item_giant_maul_debuff",
    }

    local function RemoveTableOfModifiersFromUnit(unit, t)
      for i = 1, #t do
        unit:RemoveModifierByName(t[i])
      end
    end

    RemoveTableOfModifiersFromUnit(self, a)
  end

  function CDOTA_BaseNPC:AbsolutePurge()
    -- Remove undispellable debuffs first
    self:DispelUndispellableDebuffs()

    local undispellable_item_buffs = {
      "modifier_black_king_bar_immune",
      "modifier_item_blade_mail_reflect",
      "modifier_item_bloodstone_active",
      "modifier_item_book_of_shadows_buff",
      "modifier_item_hood_of_defiance_barrier",
      "modifier_item_invisibility_edge_windwalk",
      "modifier_item_lotus_orb_active",
      --"modifier_item_pipe_barrier",                -- 7.42
      "modifier_item_satanic_unholy",
      "modifier_item_shadow_amulet_fade",
      "modifier_item_silver_edge_windwalk",
      "modifier_item_sphere_target",                 -- Linken's Sphere transferred buff
      -- custom:
      --"modifier_eternal_shroud_oaa_barrier",         -- Eternal Shroud active buff
      "modifier_item_butterfly_oaa_active",          -- Butterfly active buff
      --"modifier_item_dagger_of_moriah_sangromancy",  -- Dagger of Moriah active buff, dispellable
      "modifier_item_dispel_orb_active",             -- Dispel Orb buff
      "modifier_item_havoc_hammer_active",           -- Havoc Hammer active buff
      --"modifier_item_heart_transplant_buff",       -- Heart Transplant buff, no need to remove it
      "modifier_item_martyrs_mail_martyr_active",    -- Martyr's Mail buff
      --"modifier_item_reduction_orb_active",          -- Reduction Orb buff
      "modifier_item_reflex_core_invulnerability",   -- Reflex Core buff
      --"modifier_satanic_core_unholy",                -- Satanic Core buff
      "modifier_item_shade_staff_trees_caster_buff", -- Shade Staff caster buff
      "modifier_item_shade_staff_trees_buff",        -- Shade Staff ally buff
      "modifier_item_spiked_mail_active_return",     -- Spiked Mail active buff
      "modifier_item_stoneskin_stone_armor",         -- Stoneskin Armor buff
      "modifier_item_vampire_active",                -- Vampire Fang active buff
      "modifier_pull_staff_active_buff",             -- Pull Staff motion controller
      "modifier_shield_staff_active_buff",           -- Infused Staff motion controller
      "modifier_shield_staff_barrier_buff",          -- Infused Staff barrier
    }

    local undispellable_ability_buffs = {
      "modifier_alchemist_berserk_potion",
      "modifier_axe_berserkers_call_armor",
      "modifier_bex_eldritch_grasp",                                -- Eldritch Grasp tentacles on the allied unit
      "modifier_bex_howling_mass",                                  -- Howling Mass form and barrier
      "modifier_bounty_hunter_wind_walk",
      "modifier_broodmother_insatiable_hunger",
      "modifier_centaur_stampede",
      "modifier_clinkz_wind_walk",
      "modifier_dark_willow_shadow_realm_buff",
      "modifier_dazzle_innate_weave_armor_counter",                 -- same modifier used as a buff and debuff
      "modifier_dazzle_shallow_grave",
      "modifier_doom_bringer_doom_aura_self",
      "modifier_doom_bringer_scorched_earth_effect",
      "modifier_doom_bringer_scorched_earth_effect_aura",
      "modifier_enchantress_natures_attendants",
      "modifier_gyrocopter_flak_cannon",
      "modifier_invoker_ghost_walk_self",
      "modifier_juggernaut_blade_fury",
      "modifier_kunkka_ghost_ship_damage_absorb",
      "modifier_kunkka_ghost_ship_damage_delay",
      "modifier_leshrac_decrepify_aura",                            -- Leshrac Nihilism aura source
      "modifier_life_stealer_rage",
      "modifier_luna_eclipse",
      --"modifier_luna_lucent_beam_damage_buff_counter",            -- Luna Moonstorm stacks
      "modifier_luna_moon_glaive_shield",                           -- Luna Lunar Orbit
      "modifier_medusa_stone_gaze",
      "modifier_mirana_moonlight_shadow",
      "modifier_nyx_assassin_spiked_carapace",
      "modifier_nyx_assassin_vendetta",
      "modifier_obsidian_destroyer_equilibrium_barrier",            -- OD scepter shield
      "modifier_obsidian_destroyer_equilibrium_buff_counter",
      "modifier_obsidian_destroyer_objurgation_cd",
      "modifier_omniknight_martyr",
      "modifier_oracle_false_promise_timer",
      "modifier_pangolier_shield_crash_buff",
      "modifier_phantom_assassin_blur_active",
      "modifier_phoenix_supernova_hiding",
      --"modifier_primal_beast_onslaught_movement_adjustable",
      "modifier_rattletrap_battery_assault",
      "modifier_razor_static_link_buff",
      "modifier_shadow_demon_purge_slow",                           -- same modifier used as a buff and debuff
      "modifier_skeleton_king_reincarnation_scepter_active",        -- Wraith King Wraith Form (Death Delay)
      --"modifier_skywrath_mage_shard_bonus_counter",
      "modifier_skywrath_mage_shield_barrier",
      "modifier_slark_shadow_dance",
      "modifier_sven_warcry",                                       -- Warcry becomes undispellable with shard
      --"modifier_sven_warcry_barrier",                             -- Warcry becomes undispellable with shard, it's dispellable
      "modifier_templar_assassin_refraction_absorb",
      "modifier_templar_assassin_refraction_damage",
      "modifier_ursa_enrage",
      "modifier_visage_summon_familiars_stone_form_buff",           -- Visage and his familiars use the same Stone Form modifier
      "modifier_weaver_shukuchi",
      "modifier_windrunner_tailwind_counter",                       -- Tailwind becomes undispellable with scepter
      --"modifier_windrunner_windrun",                              -- Windrun becomes undispellable with the talent
      --"modifier_windrunner_windrun_invis",
      "modifier_winter_wyvern_cold_embrace",
      "modifier_wisp_overcharge",
      -- custom:
      "modifier_alpha_invisibility_oaa_buff",                       -- Neutral Alpha Wolf invisibility buff
      "modifier_electrician_bonus_mana_count",
      "modifier_monkey_king_jingu_mastery_oaa_buff",                -- Jingu Mastery becomes undispellable with the talent
      "modifier_sohei_flurry_self",
      --"modifier_underlord_raid_boss_buff_oaa",                      -- Underlord innate temporary buff
    }

    local buffs_with_multiple_instances = {
      "modifier_dazzle_innate_weave_armor",                         -- same modifier used as a buff and debuff
      "modifier_leshrac_diabolic_edict",
      --"modifier_luna_lucent_beam_damage_buff",                    -- Luna Moonstorm stacks
      "modifier_obsidian_destroyer_equilibrium_buff",
      "modifier_razor_eye_of_the_storm",
      --"modifier_skywrath_mage_shard_bonus",
      --"modifier_windrunner_tailwind",
    }

    local undispellable_rune_modifiers = {
      "modifier_fountain_invulnerability",
      --"modifier_rune_arcane",                    -- dispellable
      --"modifier_rune_doubledamage",              -- dispellable
      --"modifier_rune_haste",                     -- dispellable
      "modifier_rune_invis",
      "modifier_rune_regen",
      -- custom:
      --"modifier_rune_hill_lesser_regeneration",  -- dispellable
      "modifier_rune_hill_tripledamage",
      "modifier_rune_hill_super_sight",
    }

    -- These are mostly transformation buffs, add them to the list above if they don't crash or break the ability and if fair
    local problematic_modifiers = { --luacheck: ignore problematic_modifiers
      "modifier_abaddon_borrowed_time",                 -- transformation modifier and an ultimate
      "modifier_abaddon_borrowed_time_damage_redirect", -- transformation modifier and an ultimate
      "modifier_alchemist_chemical_rage",               -- transformation modifier and an ultimate
      "modifier_batrider_firefly",                      -- Removes only one instance, bugs out the caster
      "modifier_brewmaster_primal_split_duration",      -- Coding nightmare
      "modifier_bristleback_warpath",                   -- Warpath stacks - removing this breaks the ability
      "modifier_clinkz_death_pact_effect_oaa",          -- transformation modifier and an ultimate
      "modifier_clinkz_death_pact_oaa",                 -- transformation modifier and an ultimate
      "modifier_death_prophet_exorcism",                -- transformation modifier and an ultimate
      "modifier_doom_bringer_devour",                   -- There are no creeps in most duel arenas, so removing this is dumb
      "modifier_dragon_knight_dragon_form",             -- transformation modifier and an ultimate, it shouldnt be removed if ability is at level 5
      "modifier_lina_fiery_soul",                       -- Fiery Soul stacks - removing this breaks the ability
      "modifier_lone_druid_true_form",                  -- transformation modifier and an ultimate
      "modifier_lycan_shapeshift",                      -- transformation modifier and an ultimate
      "modifier_lycan_shapeshift_speed",                -- transformation modifier and an ultimate
      "modifier_medusa_mana_shield",                    -- removing this seems pointless and maybe it creates issues
      "modifier_morphling_replicate_manager",           -- Coding nightmare
      "modifier_morphling_replicate_timer",             -- Coding nightmare
      "modifier_night_stalker_darkness",                -- Nightstalker Dark Ascension (transformation modifier and an ultimate)
      "modifier_nyx_assassin_burrow",                   -- Bugs out the caster
      "modifier_oaa_borrowed_time_buff_caster",         -- transformation modifier and an ultimate
      "modifier_pangolier_gyroshell",                   -- transformation modifier and an ultimate
      "modifier_phoenix_fire_spirit_count",             -- Phoenix Fire Spirits buff on the caster
      "modifier_sand_king_epicenter",                   -- transformation modifier and an ultimate
      "modifier_sven_gods_strength",                    -- transformation modifier and an ultimate
      "modifier_sven_gods_strength_child",              -- transformation modifier and an ultimate
      "modifier_terrorblade_metamorphosis",             -- transformation modifier
      "modifier_terrorblade_metamorphosis_transform_aura_applier",  -- transformation modifier
      "modifier_troll_warlord_battle_trance",           -- transformation modifier and an ultimate
      "modifier_undying_flesh_golem",                   -- transformation modifier and an ultimate
      "modifier_undying_flesh_golem_plague_aura",       -- transformation modifier and an ultimate
      "modifier_windrunner_focusfire",                  -- needs testing if it's a problem
      "modifier_winter_wyvern_arctic_burn_flight",      -- transformation modifier
    }

    local function RemoveTableOfModifiersFromUnit(unit, t)
      for i = 1, #t do
        unit:RemoveModifierByName(t[i])
      end
    end

    RemoveTableOfModifiersFromUnit(self, undispellable_item_buffs)
    RemoveTableOfModifiersFromUnit(self, undispellable_ability_buffs)
    RemoveTableOfModifiersFromUnit(self, undispellable_rune_modifiers)

    for i = 1, #buffs_with_multiple_instances do
      self:RemoveAllModifiersOfName(buffs_with_multiple_instances[i])
    end

    -- Dispel bools
    local BuffsCreatedThisFrameOnly = false
    local RemoveExceptions = true               -- For hex and similar
    local RemoveStuns = true                    -- For stuns

    -- Remove most dispellable modifiers
    self:Purge(true, true, BuffsCreatedThisFrameOnly, RemoveStuns, RemoveExceptions)
  end

  function CDOTA_BaseNPC:CheckForAccidentalDamage(ability)
    if not ability or ability:IsNull() then
      return nil
    end

    if ability.GetAbilityName then
      local damagingByAccident = {
        item_cloak_of_flames = true,
        item_conjurers_catalyst = true,
        item_maelstrom = true, -- because of random bounces
        item_mjollnir = true, -- because of random bounces
        item_mjollnir_2 = true,
        item_mjollnir_3 = true,
        item_mjollnir_4 = true,
        item_mjollnir_5 = true,
        item_overwhelming_blink = true,
        item_overwhelming_blink_2 = true,
        item_overwhelming_blink_3 = true,
        item_overwhelming_blink_4 = true,
        item_overwhelming_blink_5 = true,
        item_radiance = true,
        item_radiance_2 = true,
        item_radiance_3 = true,
        item_radiance_4 = true,
        item_radiance_5 = true,
        item_stormcrafter = true,
        abaddon_borrowed_time_oaa = true,
        beastmaster_summon_raptor = true,
        brewmaster_fire_permanent_immolation = true,
        doom_bringer_scorched_earth = true,
        electrician_electric_shield = true,
        ember_spirit_immolation = true,
        --eul_tornado_collector_oaa = true,
        furion_wrath_of_nature = true, -- because of random bounces
        --leshrac_diabolic_edict = true,
        --mirana_starfall = true, -- because of scepter Arrow
        phoenix_dying_light = true,
        razor_storm_surge = true,
        --sandking_epicenter = true, -- because of shard?
        warlock_golem_permanent_immolation = true,
        wisp_spirits = true,
      }
      local name = ability:GetAbilityName()
      local hp = self:GetHealth()
      local max_hp = self:GetMaxHealth()
      if damagingByAccident[name] and hp/max_hp > 0.95 then
        return true
      end
    end

    return false
  end

  function CDOTA_BaseNPC:ForceKillOAA(param)
    --self:AbsolutePurge()
    self:AddNewModifier(self, nil, "modifier_generic_dead_tracker_oaa", {duration = MANUAL_GARBAGE_CLEANING_TIME})
    self:ForceKill(param)
  end

  function CDOTA_BaseNPC:ResetHeroOAA(resetAbilities)
    local hero = self

    -- Reset the hero, respawn if the hero is dead
    if not hero:ResetUnitOAA(resetAbilities) then
      hero:RespawnHero(false, false)
      hero:ResetUnitOAA(resetAbilities)
    end

    -- Remove offside penalties
    if hero:HasModifier("modifier_offside") then
      hero:RemoveModifierByName("modifier_offside")
    end
    if hero:HasModifier("modifier_is_in_offside") then
      hero:RemoveModifierByName("modifier_is_in_offside")
    end
  end

  function CDOTA_BaseNPC:ResetUnitOAA(resetAbilities)
    local unit = self

    if not unit:IsAlive() then
      -- ResetUnitOAA called on a dead unit, respawning it is not a good idea
      return false
    end

    -- Disjoint disjointable projectiles
    ProjectileManager:ProjectileDodge(unit)

    -- Reset health before purge to avoid some weird interactions
    unit:SetHealth(unit:GetMaxHealth())

    -- Absolute Purge (Strong Dispel + removing most undispellable buffs and debuffs)
    unit:AbsolutePurge()

    if not unit or unit:IsNull() then
      -- Unit got deleted so fast from the memory after purge, nothing we can do
      return false
    end

    if not unit:IsAlive() then
      -- Unit died after purge but still exists in memory, respawning it is not a good idea
      return false
    end

    -- Reset health again just in case purge damaged the unit
    unit:SetHealth(unit:GetMaxHealth())

    -- Reset mana
    unit:SetMana(unit:GetMaxMana())

    -- Do not continue if resetAbilities bool is false
    if not resetAbilities then
      return true
    end

    if unit.GetAbilityCount ~= nil then
      -- Reset cooldown for abilities
      for abilityIndex = 0, unit:GetAbilityCount() - 1 do
        local ability = unit:GetAbilityByIndex(abilityIndex)
        if ability and AllowedToRefresh(ability) then
          ability:EndCooldown()
          if not IsFakeItemCustom(ability) then
            ability:RefreshCharges()
          end
        end
      end
    end

    if unit.GetItemInSlot ~= nil and unit:HasInventory() then
      local exempt_item_table = {
        item_ex_machina = true,
        item_hand_of_midas_1 = true,
        item_refresher = true,
        item_refresher_2 = true,
        item_refresher_3 = true,
        item_refresher_4 = true,
        item_refresher_5 = true,
        item_refresher_shard_oaa = true,
        item_tranquil_boots = true,
      }

      -- Reset cooldown for items that are not in backpack and not in stash
      for i = DOTA_ITEM_SLOT_1, DOTA_ITEM_SLOT_6 do
        local item = unit:GetItemInSlot(i)
        if item and not exempt_item_table[item:GetAbilityName()] then
          item:EndCooldown()
        end
      end

      -- Reset cooldown for items that are in backpack
      for j = DOTA_ITEM_SLOT_7, DOTA_ITEM_SLOT_9 do
        local backpack_item = unit:GetItemInSlot(j)
        if backpack_item and not exempt_item_table[backpack_item:GetAbilityName()] then
          backpack_item:EndCooldown()
        end
      end

      -- Reset neutral item cooldown
      local neutral_item = unit:GetItemInSlot(DOTA_ITEM_NEUTRAL_SLOT)
      if neutral_item and not exempt_item_table[neutral_item:GetAbilityName()] then
        neutral_item:EndCooldown()
      end
    end

    -- Special thing for Ward Stack - set counts to at least 1 ward
    if unit.sentryCount then
      if unit.sentryCount == 0 then
        unit.sentryCount = 1
      end
    end

    if unit.observerCount then
      if unit.observerCount == 0 then
        unit.observerCount = 1
      end
    end

    return true
  end

  -- Apply a modifier only if it's not from the same source ability otherwise just refresh
  function CDOTA_BaseNPC:ApplyNonStackableBuff(caster, ability, mod_name, duration)
    if not ability then
      return
    end
    local applied_by_this_ability = false
    local ability_name = ability:GetAbilityName()
    local mods = self:FindAllModifiersByName(mod_name)
    for _, mod in pairs(mods) do
      if mod and not mod:IsNull() then
        local mod_ability = mod:GetAbility()
        if mod_ability then
          local mod_ability_name = mod_ability:GetAbilityName()
          if string.find(mod_ability_name, string.sub(ability_name, 0, string.len(ability_name)-4)) then
            applied_by_this_ability = true
            mod:ForceRefresh()
            break
          end
        end
      end
    end
    if not applied_by_this_ability then
      return self:AddNewModifier(caster, ability, mod_name, {duration = duration})
    end
  end

  -- This is for refreshing item stats - unused
  function CDOTA_BaseNPC:ReEquipAllItems()
    local max_slot = DOTA_ITEM_SLOT_6
    if self:HasModifier("modifier_spoons_stash_oaa") then
      max_slot = DOTA_ITEM_SLOT_9
    end
    for i = DOTA_ITEM_SLOT_1, max_slot do
      local item = self:GetItemInSlot(i)
      if item then
        local name = item:GetAbilityName()
        if not string.find(name, "ultimate_scepter") and not string.find(name, "aghanims_scepter") then
          item:OnUnequip()
          item:OnEquip()
        end
      end
    end

    local tp_scroll = self:GetItemInSlot(DOTA_ITEM_TP_SCROLL)
    if tp_scroll and tp_scroll:GetAbilityName() == "item_tpscroll" then
      tp_scroll:OnUnequip()
      tp_scroll:OnEquip()
    end

    -- local neutral_item = self:GetItemInSlot(DOTA_ITEM_NEUTRAL_SLOT)
    -- if neutral_item then
    --   neutral_item:OnUnequip()
    --   neutral_item:OnEquip()
    -- end
  end

  -- Lifesteal for physical attacks, doesn't work for non-physical dmg
  function NormalLifestealOAA(event, ability, lifesteal_percent, creep_penalty)
    local attacker = event.attacker
    local dmg_type = event.damage_type
    local dmg_flags = event.damage_flags
    local victim = event.unit
    local damage = event.damage

    -- Check for Monkey King ult procs
    if attacker:HasModifier("modifier_wukongs_command_oaa_no_lifesteal") then
      return
    end

    -- Ignore magical and pure dmg
    if dmg_type ~= DAMAGE_TYPE_PHYSICAL then
      return
    end

    -- Ignore damage that has the no-reflect flag
    if bit.band(dmg_flags, DOTA_DAMAGE_FLAG_REFLECTION) > 0 then
      return
    end

    -- Ignore damage with HP removal flag
    if bit.band(dmg_flags, DOTA_DAMAGE_FLAG_HPLOSS) > 0 then
      return
    end

    if event.inflictor then
      --print("LIFESTEAL: inflictor is "..event.inflictor:GetAbilityName().." for attacker "..attacker:GetUnitName())
      local forbidden_inflictors = {
        gyrocopter_flak_cannon = true,
        luna_moon_glaive = true,
      }
      if forbidden_inflictors[event.inflictor:GetAbilityName()] then
        return
      end
    end

    -- Change lifesteal locally only
    local lifesteal = lifesteal_percent

    -- Reduce lifesteal percent when calculating lifesteal against illusions because they receive more dmg
    if victim:IsIllusion() and not victim:IsStrongIllusionOAA() then
      lifesteal = lifesteal / 2
    end

    -- Reduce lifesteal against creeps by creep_penalty
    if creep_penalty and victim:IsCreep() and not victim:IsOAABoss() and not victim:IsCreepHero() then
      lifesteal = lifesteal * (100 - creep_penalty) * 0.01
    end

    local health_restore = damage * lifesteal * 0.01

    if health_restore > 0 then
      -- Apply lifesteal
      attacker:HealWithParams(health_restore, ability, true, true, attacker, false)

      -- Lifesteal particle
      local particle = ParticleManager:CreateParticle("particles/generic_gameplay/generic_lifesteal.vpcf", PATTACH_ABSORIGIN_FOLLOW, attacker)
      ParticleManager:ReleaseParticleIndex(particle)

      return true
    else
      print("NormalLifestealOAA called with 0% lifesteal or 100%+ creep penalty.")
      return false
    end
  end

  -- Spell lifesteal and lifesteal for magical attacks, doesn't work for pure dmg unless the attacker fulfills a condition
  function SpellLifestealOAA(event, ability, spell_lifesteal_percent, creep_penalty)
    local attacker = event.attacker
    local dmg_type = event.damage_type
    local dmg_flags = event.damage_flags
    local victim = event.unit
    local damage = event.damage

    -- Ignore damage with HP removal flag
    if bit.band(dmg_flags, DOTA_DAMAGE_FLAG_HPLOSS) > 0 then
      return
    end

    local succubus = attacker:FindAbilityByName("queenofpain_succubus")
    local isSuccubus = succubus and succubus:GetLevel() > 0
    local spellLifestealReflected = false
    if isSuccubus then
      spellLifestealReflected = succubus:GetSpecialValueFor("lifesteal_reflected") == 1
    end

    -- Ignore pure damage
    if dmg_type == DAMAGE_TYPE_PURE then
      if not isSuccubus then
        return
      end
    end

    -- Ignore damage that has the no-reflect flag
    if bit.band(dmg_flags, DOTA_DAMAGE_FLAG_REFLECTION) > 0 then
      -- Bondage spell lifesteal for reflected dmg only works if dmg is magical or pure
      if dmg_type ~= DAMAGE_TYPE_MAGICAL and dmg_type ~= DAMAGE_TYPE_PURE then
        return
      end
      if not spellLifestealReflected then
        return
      end
    end

    -- Ignore damage that has the no-spell-lifesteal flag
    if bit.band(dmg_flags, DOTA_DAMAGE_FLAG_NO_SPELL_LIFESTEAL) > 0 then
      -- Bondage spell lifesteal for reflected dmg only works if dmg is magical or pure
      if dmg_type ~= DAMAGE_TYPE_MAGICAL and dmg_type ~= DAMAGE_TYPE_PURE then
        return
      end
      if not spellLifestealReflected then
        return
      end
    end

    -- Ignore damage with no-spell-amplification flag
    -- if bit.band(dmg_flags, DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION) > 0 then
      -- return
    -- end

    -- Change spell lifesteal locally only
    local spell_lifesteal = spell_lifesteal_percent

    -- Reduce spell lifesteal against creeps and illusions by creep_penalty
    if creep_penalty and ((victim:IsIllusion() and not victim:IsStrongIllusionOAA()) or (victim:IsCreep() and not victim:IsOAABoss() and not victim:IsCreepHero())) then
      spell_lifesteal = spell_lifesteal * (100 - creep_penalty) * 0.01
    end

    local health_restore = damage * spell_lifesteal * 0.01

    if health_restore > 0 then
      -- Apply spell lifesteal
      attacker:HealWithParams(health_restore, ability, false, true, attacker, true)

      -- Spell lifesteal particle
      local particle = ParticleManager:CreateParticle("particles/items3_fx/octarine_core_lifesteal.vpcf", PATTACH_ABSORIGIN_FOLLOW, attacker)
      ParticleManager:SetParticleControl(particle, 0, attacker:GetAbsOrigin())
      ParticleManager:ReleaseParticleIndex(particle)

      return true
    else
      print("SpellLifestealOAA called with 0% lifesteal or 100%+ creep penalty.")
      return false
    end
  end
end

-- On Server:
if CDOTA_BaseNPC then
  function CDOTA_BaseNPC:GetAttackRange()
    return self:Script_GetAttackRange()
  end

  function CDOTA_BaseNPC:ReduceMana(amount, mana_burning_ability)
    return self:Script_ReduceMana(amount, mana_burning_ability)
  end

  function CDOTA_BaseNPC:IsNeutralCreep( notAncient )
    local targetFlags = bit.bor( DOTA_UNIT_TARGET_FLAG_DEAD, DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, DOTA_UNIT_TARGET_FLAG_NOT_CREEP_HERO )

    if notAncient then
      targetFlags = bit.bor( targetFlags, DOTA_UNIT_TARGET_FLAG_NOT_ANCIENTS )
    end

    return ( UnitFilter( self, DOTA_UNIT_TARGET_TEAM_FRIENDLY, DOTA_UNIT_TARGET_BASIC, targetFlags, DOTA_TEAM_NEUTRALS ) == UF_SUCCESS and not self:IsControllableByAnyPlayer() )
  end

  function CDOTA_BaseNPC:IsOAABoss()
    return self:HasModifier("modifier_boss_basic_properties_oaa")
  end

  function CDOTA_BaseNPC:IsSpiritBearOAA()
    return string.find(self:GetUnitName(), "npc_dota_lone_druid_bear")
  end

  function CDOTA_BaseNPC:HasShardOAA()
    return self:HasModifier("modifier_item_aghanims_shard")
  end

  function CDOTA_BaseNPC:IsStrongIllusionOAA()
    local strong_illus = {
      "modifier_vengefulspirit_hybrid_special",
      "modifier_chaos_knight_phantasmagoria",
      "modifier_morphling_replicate_illusion",
      "modifier_grimstroke_scepter_buff",
      "modifier_item_riftshadow_prism_illusion",
    }
    for _, v in pairs(strong_illus) do
      if self:HasModifier(v) then
        return true
      end
    end
    return false
  end

  function CDOTA_BaseNPC:IsLeashedOAA()
    local normal_leashes = {
      --"modifier_furion_sprout_tether",                            -- not in the game anymore
      --"modifier_enigma_black_hole_pull",                          -- primarily a stun
      --"modifier_faceless_void_chronosphere_freeze",               -- primarily a stun
      "modifier_grimstroke_soul_chain",
      --"modifier_legion_commander_duel",                           -- primarily a taunt
      "modifier_puck_coiled",
      "modifier_slark_pounce_leash",
      "modifier_tidehunter_dead_in_the_water",
      -- custom:
      "modifier_bubble_witch_cavitation_debuff",
      --"modifier_tinkerer_laser_contraption_debuff",
      "modifier_mars_arena_of_blood_leash_oaa",
    }

    -- Check for Leash immunities first (Sonic for example)
    if self:HasModifier("modifier_sonic_fly") or self:HasModifier("modifier_boss_charger_super_armor") then
      return false
    end

    -- Debuff Immunity interactions
    if self:IsDebuffImmune() then
      -- Grimstroke ult always pierces debuff immunity
      if self:HasModifier("modifier_grimstroke_soul_chain") then
        return true
      end

      -- Puck Dream Coil pierce debuff immunity with the talent
      local dream_coil_mod = self:FindModifierByName("modifier_puck_coiled")
      if dream_coil_mod then
        local dream_coil_ab = dream_coil_mod:GetAbility()
        --local caster = dream_coil_mod:GetCaster()
        if dream_coil_ab then
          local pierce = dream_coil_ab:GetSpecialValueFor("pierces_debuff_immunity") == 1
          --if caster then
            --local talent = caster:FindAbilityByName("special_bonus_unique_puck_5")
            --if talent and talent:GetLevel() > 0 then
          if pierce then
            return true
          end
        end
      end

      return false
    else
      -- Cold Feet Leashes
      local cold_feet_mod = self:FindModifierByName("modifier_cold_feet")
      if cold_feet_mod then
        local cold_feet_ab = cold_feet_mod:GetAbility()
        if cold_feet_ab then
          local leash_true = cold_feet_ab:GetSpecialValueFor("leash") == 1
          if leash_true then
            return true
          end
        end
      end
    end

    for _, v in pairs(normal_leashes) do
      if self:HasModifier(v) then
        return true
      end
    end

    return false
  end

  function CDOTA_BaseNPC:InstantAttackCanProcCleave()
    -- If it's on this list and NOT commented out then it can proc Giant Form
    local list = {
      -- Abaddon Mist Coil with aghs cant cleave
      "modifier_ember_spirit_sleight_of_fist_caster",
      "modifier_ember_spirit_sleight_of_fist_caster_invulnerability",
      "modifier_ember_spirit_sleight_of_fist_in_progress",
      "modifier_faceless_void_time_lock_oaa",                       -- Faceless Void Time Lock
      --"modifier_dawnbreaker_fire_wreath_caster",                  -- Dawnbreaker Starbreaker cant cleave
      "modifier_juggernaut_omnislash",
      "modifier_juggernaut_omnislash_invulnerability",
      --"modifier_kez_echo_slash_echo_damage",                      -- Kez Echo Slash cant cleave
      "modifier_kez_falcon_rush",                                   -- Kez Falcon Rush (Echo Slash will work too during this)
      -- Kez Raptor Dance cant cleave
      --"modifier_life_stealer_infest",                             -- Lifestealer scepter Infest cant cleave
      --"modifier_mars_gods_rebuke_crit",                           -- Mars Gods Rebuke cant cleave
      --"modifier_monkey_king_boundless_strike_crit",               -- Monkey King Boundless Strike cant cleave
      "modifier_wukongs_command_oaa_buff",                          -- Monkey King Wukongs Command (Boundless Strike will work during Wukongs Command)
      "modifier_pangolier_swashbuckle",
      "modifier_pangolier_swashbuckle_attack",
      "modifier_phantom_assassin_stiflingdagger_caster",            -- Phantom Assassin Stifling Dagger (this probably does not work)
      "modifier_riki_tricks_of_the_trade_phase",
      --"modifier_sand_king_scorpion_strike",                       -- Sand King Stinger cant cleave
      --"modifier_sand_king_scorpion_strike_attack_bonus",          -- Sand King Stinger cant cleave
      "modifier_sohei_flurry_self",
      --"modifier_tidehunter_anchor_smash_caster",                  -- Tidehunter Anchor Smash cant cleave
      --"modifier_tiny_tree_channel",                               -- Tiny Tree Volley
      --"modifier_void_spirit_astral_step_caster",                  -- Void Spirit Astral Step cant cleave
    }

    -- Check if cleave is suppressed
    if self:HasModifier("modifier_suppress_cleave_oaa") then
      return false
    end

    for _, v in pairs(list) do
      if self:HasModifier(v) then
        return true
      end
    end

    local name = self:GetUnitName()
    if name == "npc_dota_hero_phantom_assassin" or name == "npc_dota_hero_pangolier" or name == "npc_dota_hero_legion_commander" then
      return true
    elseif name == "npc_dota_hero_sand_king" then
      return false
    end

    return false
  end
end

-- On Client:
if C_DOTA_BaseNPC then
  function C_DOTA_BaseNPC:GetAttackRange()
    return self:Script_GetAttackRange()
  end

  function C_DOTA_BaseNPC:IsNeutralCreep( notAncient )
    local targetFlags = bit.bor( DOTA_UNIT_TARGET_FLAG_DEAD, DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, DOTA_UNIT_TARGET_FLAG_NOT_CREEP_HERO )

    if notAncient then
      targetFlags = bit.bor( targetFlags, DOTA_UNIT_TARGET_FLAG_NOT_ANCIENTS )
    end

    return ( UnitFilter( self, DOTA_UNIT_TARGET_TEAM_FRIENDLY, DOTA_UNIT_TARGET_BASIC, targetFlags, DOTA_TEAM_NEUTRALS ) == UF_SUCCESS and not self:IsControllableByAnyPlayer() )
  end

  function C_DOTA_BaseNPC:IsOAABoss()
    return self:HasModifier("modifier_boss_basic_properties_oaa")
  end

  function C_DOTA_BaseNPC:IsSpiritBearOAA()
    return string.find(self:GetUnitName(), "npc_dota_lone_druid_bear")
  end

  function C_DOTA_BaseNPC:HasShardOAA()
    return self:HasModifier("modifier_item_aghanims_shard")
  end

  function C_DOTA_BaseNPC:IsStrongIllusionOAA()
    local strong_illus = {
      "modifier_vengefulspirit_hybrid_special",
      "modifier_chaos_knight_phantasmagoria",
      "modifier_morphling_replicate_illusion",
      "modifier_grimstroke_scepter_buff",
      "modifier_item_riftshadow_prism_illusion",
    }
    for _, v in pairs(strong_illus) do
      if self:HasModifier(v) then
        return true
      end
    end
    return false
  end

  function C_DOTA_BaseNPC:IsLeashedOAA()
    local normal_leashes = {
      --"modifier_furion_sprout_tether",                            -- not in the game anymore
      --"modifier_enigma_black_hole_pull",                          -- primarily a stun
      --"modifier_faceless_void_chronosphere_freeze",               -- primarily a stun
      "modifier_grimstroke_soul_chain",
      --"modifier_legion_commander_duel",                           -- primarily a taunt
      "modifier_puck_coiled",
      "modifier_slark_pounce_leash",
      "modifier_tidehunter_dead_in_the_water",
      -- custom:
      "modifier_bubble_witch_cavitation_debuff",
      --"modifier_tinkerer_laser_contraption_debuff",
      "modifier_mars_arena_of_blood_leash_oaa",
    }

    -- Check for Leash immunities first (Sonic for example)
    if self:HasModifier("modifier_sonic_fly") or self:HasModifier("modifier_boss_charger_super_armor") then
      return false
    end

    -- Debuff Immunity interactions
    if self:IsDebuffImmune() then
      -- Grimstroke ult always pierces debuff immunity
      if self:HasModifier("modifier_grimstroke_soul_chain") then
        return true
      end

      -- FindModifierByName is not available on the client so can't check for other stuff

      return false
    end

    for _, v in pairs(normal_leashes) do
      if self:HasModifier(v) then
        return true
      end
    end

    return false
  end
end
