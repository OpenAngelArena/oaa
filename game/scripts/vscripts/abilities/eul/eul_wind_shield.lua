LinkLuaModifier("modifier_eul_wind_shield_passive", "abilities/eul/eul_wind_shield.lua", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_eul_wind_shield_active", "abilities/eul/eul_wind_shield.lua", LUA_MODIFIER_MOTION_NONE) -- needs tooltip
LinkLuaModifier("modifier_eul_wind_shield_tornado_barrier", "abilities/eul/eul_wind_shield.lua", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_eul_wind_shield_ventus", "abilities/eul/eul_wind_shield.lua", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_eul_wind_shield_ventus_ally", "abilities/eul/eul_wind_shield.lua", LUA_MODIFIER_MOTION_NONE) -- needs tooltip

eul_wind_shield_oaa = class(AbilityBaseClass)

-- C:\buildworker\source2_dota_rel_2019_win64\build\src\game\shared\dota\dota_attack_records.cpp (131) : Assertion Failed in function CDOTA_AttackRecordManager::AddNewAttackRecord():
-- m_unNextFreeIndex < DOTA_PROJECTILES_ATTACK_RECORD_MAX
-- ProjectileFilter doesnt remove attack records from blocked projectile quickly enough, or they are not removed at all
-- Thanks Valve I guess
--[[
function eul_wind_shield_oaa:Spawn()
  if IsServer() then
    if FilterManager and not self:IsStolen() then
      FilterManager:AddFilter(FilterManager.TrackingProjectile, self, Dynamic_Wrap(self, "ProjectileFilter"))
    end
  end
end
]]

-- Some notes:
-- MODIFIER_PROPERTY_AVOID_DAMAGE blocks dmg but it doesnt block modifiers
-- MODIFIER_PROPERTY_DODGE_PROJECTILE works for all projectiles (includes spells and items) and you can't filter stuff out
-- MODIFIER_EVENT_ON_PROJECTILE_DODGE triggers when you dodge/disjoint with the property above, still can't filter stuff out
--[[
function eul_wind_shield_oaa:ProjectileFilter(keys)
  local source_index = keys.entindex_source_const
  local target_index = keys.entindex_target_const
  local is_an_attack_projectile = keys.is_attack == 1    -- values: 1 for yes or 0 for no

  local attacker
  if source_index then
    attacker = EntIndexToHScript(source_index)
  end
  local victim
  if target_index then
    victim = EntIndexToHScript(target_index)
  end

  if attacker and not attacker:IsNull() and victim and not victim:IsNull() then
    if victim.HasModifier ~= nil and is_an_attack_projectile then
      if victim:HasModifier("modifier_eul_wind_shield_ventus_ally") then
        local caster = self:GetCaster()
        if victim:FindModifierByNameAndCaster("modifier_eul_wind_shield_ventus_ally", caster) then
          local ability = caster:FindAbilityByName("eul_wind_shield_oaa") -- we use FindAbilityByName on purpose instead of self because of Rubick
          -- Create a fake attack
          local info = {
            EffectName = attacker:GetRangedProjectileName(), -- some visual effects that are applied with attack modifiers won't show
            Ability = ability,
            Source = attacker,
            vSourceLoc = attacker:GetAbsOrigin(),
            Target = victim,
            iMoveSpeed = keys.move_speed,
            bDodgeable = true,
            bProvidesVision = false,
            --bIsAttack = false, -- if uncommented it will create an infinite loop and cause a crash
            --bReplaceExisting = false,
            --bIgnoreObstructions = false,
            bDrawsOnMinimap = false,
            bVisibleToEnemies = true,
            ExtraData = {
              attacker = source_index,
              fake_attack = 1,
            }
          }

          -- Imitates the attack that we block with the filter
          ProjectileManager:CreateTrackingProjectile(info)

          -- Block the projectile before it starts
          return false
        end
      end
    end
  end

  return true
end
]]

function eul_wind_shield_oaa:GetAOERadius()
  return self:GetSpecialValueFor("evasion_range_check")
end

function eul_wind_shield_oaa:GetIntrinsicModifierName()
	return "modifier_eul_wind_shield_passive"
end

function eul_wind_shield_oaa:CastFilterResult()
  local caster = self:GetCaster()

  -- currently being nullified / demonically purged
  if caster:HasModifier("modifier_item_nullifier_mute") or caster:HasModifier("modifier_shadow_demon_purge_slow") then
    return UF_FAIL_CUSTOM
  end

  return UF_SUCCESS
end

function eul_wind_shield_oaa:GetCustomCastError()
  local caster = self:GetCaster()

  if caster:HasModifier("modifier_item_nullifier_mute") or caster:HasModifier("modifier_shadow_demon_purge_slow") then
    return "#oaa_hud_error_cast_while_nullified"
  end
end

function eul_wind_shield_oaa:OnSpellStart()
  local caster = self:GetCaster()

  -- Cast sound
  caster:EmitSound("Eul.WindControl")

  local duration = self:GetSpecialValueFor("active_duration")

  -- Buff Amp
  local real_buff_duration = GetValueChangedByBuffAmplification(duration, caster, caster)

  -- Apply the move speed, attack speed and evasion buff
  caster:AddNewModifier(caster, self, "modifier_eul_wind_shield_active", {duration = real_buff_duration})

  -- Check for Tornado Barrier
  local shield = self:GetSpecialValueFor("all_damage_block") > 0
  if shield then
    caster:AddNewModifier(caster, self, "modifier_eul_wind_shield_tornado_barrier", {duration = real_buff_duration})
  end

  -- Check for Ventus Deflect
  local deflect = self:GetSpecialValueFor("attack_projectile_deflect") ~= 0
  if deflect then
    caster:AddNewModifier(caster, self, "modifier_eul_wind_shield_ventus", {duration = real_buff_duration})
  end

  -- Distortion Field
  caster:ApplyNonStackableBuff(caster, self, "modifier_faceless_void_time_dilation_distortion_aura_applicator", real_buff_duration)
end

-- Ventus fake attacks
function eul_wind_shield_oaa:OnProjectileHit_ExtraData(target, location, extra_data)
  if not target or not location or not extra_data then
    return
  end

  -- Check for existence of GetUnitName method to determine if target is a unit or an item (or rune)
  -- items don't have that method -> nil; if the target is an item, don't continue
  if target.GetUnitName == nil then
    return
  end

  -- No need to do anything if the target is invulnerable, banished or dead
  if target:IsInvulnerable() or target:IsOutOfGame() or not target:IsAlive() then
    return
  end

  local caster = self:GetCaster()
  local attacker_index = extra_data.attacker
  local original_attacker
  if attacker_index then
    original_attacker = EntIndexToHScript(attacker_index)
  end

  if not original_attacker or original_attacker:IsNull() then
    return true
  end

  -- Check if attacked target has the aura buff that caster provides
  if extra_data.fake_attack and target:FindModifierByNameAndCaster("modifier_eul_wind_shield_ventus_ally", caster) then
    local speed_pct = self:GetSpecialValueFor("deflected_projectile_speed_pct")
    local vision_radius = self:GetSpecialValueFor("deflected_projectile_vision")
    local search_radius = self:GetSpecialValueFor("deflect_search_radius")
    local team = target:GetTeamNumber()
    local target_location = target:GetAbsOrigin()

    -- Find closest enemy
    local enemies = FindUnitsInRadius(
      team,
      target_location,
      nil,
      search_radius,
      DOTA_UNIT_TARGET_TEAM_ENEMY,
      DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,
      DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE + DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES + DOTA_UNIT_TARGET_FLAG_NO_INVIS + DOTA_UNIT_TARGET_FLAG_NOT_ATTACK_IMMUNE,
      FIND_CLOSEST,
      false
    )

    local closest = enemies[1]

    -- If not found, don't redirect/deflect
    if closest then
      local info = {
        EffectName = original_attacker:GetRangedProjectileName(),
        Ability = self,
        Source = target,
        vSourceLoc = target_location,
        Target = closest,
        iMoveSpeed = original_attacker:GetProjectileSpeed() * speed_pct * 0.01,
        bDodgeable = true,
        bProvidesVision = true,
        iVisionRadius = vision_radius,
        iVisionTeamNumber = team,
        --bIsAttack = true,
        --bReplaceExisting = false,
        --bIgnoreObstructions = false,
        iSourceAttachment = DOTA_PROJECTILE_ATTACHMENT_ATTACK_1,
        bDrawsOnMinimap = false,
        bVisibleToEnemies = true,
        ExtraData = {
          attacker = attacker_index,
        }
      }

      -- Deflect the attack projectile to nearest enemy
      ProjectileManager:CreateTrackingProjectile(info)

      -- Deflect sound
      target:EmitSound("Eul.VentusProjectile")
    end

    -- End the fake attack
    return true
  end

  -- Original attacker attacks the target without the projectile (it will proc everything original attacker has, attack sound etc.)
  -- Bug: Mana cost is spent if attack uses an attack modifier that needs mana
  original_attacker:PerformAttack(target, true, true, true, false, false, false, false)

  return true
end

function eul_wind_shield_oaa:OnUnStolen()
  local caster = self:GetCaster()
  caster:RemoveModifierByName(self:GetIntrinsicModifierName())
end

---------------------------------------------------------------------------------------------------

modifier_eul_wind_shield_passive = class(ModifierBaseClass)

function modifier_eul_wind_shield_passive:IsHidden()
  return true
end

function modifier_eul_wind_shield_passive:IsDebuff()
  return false
end

function modifier_eul_wind_shield_passive:IsPurgable()
  return false
end

function modifier_eul_wind_shield_passive:OnCreated()
  local ability = self:GetAbility()
  if ability and not ability:IsNull() then
    self.move_speed = ability:GetSpecialValueFor("passive_move_speed")
    self.spell_dodge = ability:GetSpecialValueFor("passive_spell_dmg_dodge_chance") / 100
    self.evasion_check = ability:GetSpecialValueFor("evasion_range_check")
    self.attack_dodge = ability:GetSpecialValueFor("passive_evasion")
  end
end

modifier_eul_wind_shield_passive.OnRefresh = modifier_eul_wind_shield_passive.OnCreated

function modifier_eul_wind_shield_passive:DeclareFunctions()
  return {
    MODIFIER_PROPERTY_EVASION_CONSTANT,
    MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE,
    MODIFIER_PROPERTY_AVOID_DAMAGE,
  }
end

function modifier_eul_wind_shield_passive:GetModifierEvasion_Constant(params)
  if not IsServer() then
    return
  end

  local parent = self:GetParent()
  local attacker = params.attacker
  --local attacked_unit = params.unit

  -- Evasion works only against ranged attackers and if not affected by break
  if not attacker:IsRangedAttacker() or parent:PassivesDisabled() then
    return 0
  end

  -- if parent ~= attacked_unit then

  -- end

  -- if parent ~= attacker:GetAttackTarget() then

  -- end

  local distance = (parent:GetAbsOrigin() - attacker:GetAbsOrigin()):Length2D()
  if distance > self.evasion_check then
    return self.attack_dodge or 25
  end

  return 0
end

function modifier_eul_wind_shield_passive:GetModifierMoveSpeedBonus_Percentage()
  local parent = self:GetParent()

  if parent:PassivesDisabled() then
    return 0
  end

  return self.move_speed or 4
end

function modifier_eul_wind_shield_passive:GetModifierAvoidDamage(params)
  if not IsServer() then
    return
  end

  local parent = self:GetParent()
  local attacker = params.attacker

  if parent:PassivesDisabled() or not attacker or attacker:IsNull() then
    return 0
  end

  -- Dodge only spells
  if not params.inflictor or params.damage_category == DOTA_DAMAGE_CATEGORY_ATTACK then
    return 0
  end

  local attackerIsAlly = attacker:GetTeamNumber() == parent:GetTeamNumber()
  local distance = (parent:GetAbsOrigin() - attacker:GetAbsOrigin()):Length2D()

  if attackerIsAlly or distance <= self.evasion_check then
    return 0
  end

  -- Get number of failures
  local prngMult = self:GetStackCount() + 1

  -- compared prng to slightly less prng
  if RandomFloat(0.0, 1.0) <= (PrdCFinder:GetCForP(self.spell_dodge) * prngMult) then
    -- Reset failure count
    self:SetStackCount(0)

    return 1
  else
    -- Increment number of failures
    self:SetStackCount(prngMult)

    return 0
  end
end

---------------------------------------------------------------------------------------------------

modifier_eul_wind_shield_active = class(ModifierBaseClass)

function modifier_eul_wind_shield_active:IsHidden()
  return false
end

function modifier_eul_wind_shield_active:IsDebuff()
  return false
end

function modifier_eul_wind_shield_active:IsPurgable()
  return true
end

function modifier_eul_wind_shield_active:OnCreated()
  self.move_speed = 20
  self.attack_speed = 40
  self.dmg_reduction_against_ranged_attacks = 75
  self.evasion_check = 300
  local ability = self:GetAbility()
  if ability and not ability:IsNull() then
    self.move_speed = ability:GetSpecialValueFor("active_move_speed")
    self.attack_speed = ability:GetSpecialValueFor("active_attack_speed")
    self.dmg_reduction_against_ranged_attacks = ability:GetSpecialValueFor("attack_projectile_dmg_reduction")
    self.evasion_check = ability:GetSpecialValueFor("evasion_range_check")
  end
end

modifier_eul_wind_shield_active.OnRefresh = modifier_eul_wind_shield_active.OnCreated

function modifier_eul_wind_shield_active:OnDestroy()
  if not IsServer() then
    return
  end
  local parent = self:GetParent()
  local ability = self:GetAbility()
  local caster = self:GetCaster()
  if not parent or parent:IsNull() then
    return
  end
  -- This should happend only for Eul
  if parent ~= caster then
    return
  end
  local mods = parent:FindAllModifiersByName("modifier_faceless_void_time_dilation_distortion_aura_applicator")
  for _, mod in pairs(mods) do
    if mod and not mod:IsNull() then
      local mod_ability = mod:GetAbility()
      local mod_caster = mod:GetCaster()
      if mod_ability and mod_caster then
        if mod_ability == ability and mod_caster == caster then
          mod:Destroy()
          break
        end
      end
    end
  end
end

function modifier_eul_wind_shield_active:DeclareFunctions()
  return {
    MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE,
    MODIFIER_PROPERTY_ATTACKSPEED_BONUS_CONSTANT,
    MODIFIER_PROPERTY_INCOMING_DAMAGE_PERCENTAGE,
  }
end

function modifier_eul_wind_shield_active:GetModifierMoveSpeedBonus_Percentage()
  return self.move_speed
end

function modifier_eul_wind_shield_active:GetModifierAttackSpeedBonus_Constant()
  return self.attack_speed
end

function modifier_eul_wind_shield_active:GetModifierIncomingDamage_Percentage(params)
  if not IsServer() then
    return
  end

  local parent = self:GetParent()
  local attacker = params.attacker
  local category = params.damage_category

  -- Works only against ranged attackers
  if not attacker:IsRangedAttacker() or category ~= DOTA_DAMAGE_CATEGORY_ATTACK then
    return 0
  end

  local distance = (parent:GetAbsOrigin() - attacker:GetAbsOrigin()):Length2D()
  if distance > self.evasion_check then
    return 0 - self.dmg_reduction_against_ranged_attacks
  end

  return 0
end

function modifier_eul_wind_shield_active:GetEffectName()
  return "particles/units/heroes/hero_windrunner/windrunner_windrun.vpcf"
end

function modifier_eul_wind_shield_active:GetEffectAttachType()
  return PATTACH_CENTER_FOLLOW --PATTACH_ABSORIGIN_FOLLOW
end

---------------------------------------------------------------------------------------------------

modifier_eul_wind_shield_tornado_barrier = class(ModifierBaseClass)

function modifier_eul_wind_shield_tornado_barrier:IsHidden()
  return true
end

function modifier_eul_wind_shield_tornado_barrier:IsDebuff()
  return false
end

function modifier_eul_wind_shield_tornado_barrier:IsPurgable()
  return true
end

function modifier_eul_wind_shield_tornado_barrier:OnCreated()
  local shield_hp = 0

  local ability = self:GetAbility()
  if ability and not ability:IsNull() then
    shield_hp = ability:GetSpecialValueFor("all_damage_block")
  end

  self.max_shield_hp = shield_hp

  if IsServer() then
    self:SetStackCount(0 - shield_hp)
  end
end

modifier_eul_wind_shield_tornado_barrier.OnRefresh = modifier_eul_wind_shield_tornado_barrier.OnCreated

function modifier_eul_wind_shield_tornado_barrier:DeclareFunctions()
  return {
    MODIFIER_PROPERTY_INCOMING_DAMAGE_CONSTANT,
  }
end

function modifier_eul_wind_shield_tornado_barrier:GetModifierIncomingDamageConstant(event)
  local parent = self:GetParent()

  if not parent or parent:IsNull() then
    return 0
  end

  if IsClient() then
    -- Shield numbers (visual only)
    if event.report_max then
      return self.max_shield_hp
    else
      return math.abs(self:GetStackCount()) -- current shield hp
    end
  else
    -- Don't react to damage with HP removal flag
    if bit.band(event.damage_flags, DOTA_DAMAGE_FLAG_HPLOSS) == DOTA_DAMAGE_FLAG_HPLOSS then
      return 0
    end

    -- Don't react on self damage
    if event.attacker == parent then
      return 0
    end

    local damage = event.damage

    -- Don't react to negative or 0 damage
    if damage < 0 then
      return 0
    end

    -- Get current (remaining) shield hp
    local shield_hp = math.abs(self:GetStackCount())

    -- Don't block more than remaining hp
    local block_amount = math.min(damage, shield_hp)

    -- Reduce shield hp (using negative stacks to not show them on the buff)
    self:SetStackCount(block_amount - shield_hp)

    -- Remove the shield if hp is reduced to nothing
    if self:GetStackCount() >= 0 then
      self:Destroy()
    end

    return -block_amount
  end
end

---------------------------------------------------------------------------------------------------

modifier_eul_wind_shield_ventus = class(ModifierBaseClass)

function modifier_eul_wind_shield_ventus:IsHidden()
  return true
end

function modifier_eul_wind_shield_ventus:IsDebuff()
  return false
end

function modifier_eul_wind_shield_ventus:IsPurgable() -- IsAura overrides this so we do OnIntervalThink
  return true
end

function modifier_eul_wind_shield_ventus:IsAura()
  return true
end

function modifier_eul_wind_shield_ventus:OnCreated()
  self.aura_radius = 0

  local ability = self:GetAbility()
  if ability and not ability:IsNull() then
    self.aura_radius = ability:GetSpecialValueFor("deflect_aura_radius")
  end

  if IsServer() then
    -- Start thinking
    self:StartIntervalThink(0.1)
  end
end

function modifier_eul_wind_shield_ventus:OnRefresh()
  self.aura_radius = self.aura_radius or 0

  local ability = self:GetAbility()
  if ability and not ability:IsNull() then
    self.aura_radius = ability:GetSpecialValueFor("deflect_aura_radius")
  end
end

function modifier_eul_wind_shield_ventus:OnIntervalThink()
  if not IsServer() then
    return
  end

  local parent = self:GetParent()
  if not parent or parent:IsNull() then
    self:StartIntervalThink(-1)
    return
  end

  -- Check if parent is dead
  if not parent:IsAlive() then
    self:StartIntervalThink(-1)
    return
  end

  -- Check if parent still has the primary buff
  if not parent:HasModifier("modifier_eul_wind_shield_active") then
    self:StartIntervalThink(-1)
    self:Destroy() -- manual purge because IsPurgable does nothing for auras
  end
end

function modifier_eul_wind_shield_ventus:GetModifierAura()
  return "modifier_eul_wind_shield_ventus_ally"
end

function modifier_eul_wind_shield_ventus:GetAuraSearchTeam()
  return DOTA_UNIT_TARGET_TEAM_FRIENDLY
end

function modifier_eul_wind_shield_ventus:GetAuraSearchType()
  return bit.bor(DOTA_UNIT_TARGET_HERO, DOTA_UNIT_TARGET_BASIC)
end

function modifier_eul_wind_shield_ventus:GetAuraSearchFlags()
  return DOTA_UNIT_TARGET_FLAG_NONE
end

function modifier_eul_wind_shield_ventus:GetAuraRadius()
  return self.aura_radius
end

---------------------------------------------------------------------------------------------------

modifier_eul_wind_shield_ventus_ally = class(ModifierBaseClass)

function modifier_eul_wind_shield_ventus_ally:IsHidden()
  return false
end

function modifier_eul_wind_shield_ventus_ally:IsDebuff()
  return false
end

function modifier_eul_wind_shield_ventus_ally:IsPurgable() -- it's an aura buff so doesn't really work because it gets reapplied; important for 'Typhoon Applies Wind Control"
  return true
end

function modifier_eul_wind_shield_ventus_ally:OnCreated()
  if IsServer() then
    local parent = self:GetParent()
     -- Particle
    self.part = ParticleManager:CreateParticle("particles/econ/items/windrunner/windranger_arcana/windranger_arcana_shackleshot_bolo_tornado_swirl.vpcf", PATTACH_ABSORIGIN_FOLLOW, parent)
    ParticleManager:SetParticleControlEnt(self.part, 4, parent, PATTACH_ROOTBONE_FOLLOW, "attach_origin", Vector(0, 0, 0), false)
  end
end

function modifier_eul_wind_shield_ventus_ally:DeclareFunctions()
  return {
    MODIFIER_PROPERTY_DODGE_PROJECTILE,
    MODIFIER_EVENT_ON_PROJECTILE_DODGE,
  }
end

function modifier_eul_wind_shield_ventus_ally:GetModifierDodgeProjectile(kv)
  --print("GetModifierDodgeProjectile Fail type: "..tostring(kv.fail_type))
  self.last_attacker = kv.attacker
  return 1
end

if IsServer() then
  function modifier_eul_wind_shield_ventus_ally:OnProjectileDodge(event)
    local parent = self:GetParent()
    local ability = self:GetAbility()
    local victim = event.target
    local attacker = self.last_attacker -- event.attacker is nil for OnProjectileDodge, lmao

    -- Check if victim exists
    if not victim or victim:IsNull() then
      return
    end

    -- Check if victim has this modifier
    if victim ~= parent then
      return
    end

    -- Check if attacker exists
    if not attacker or attacker:IsNull() then
      return
    end

    -- Check if ability exists
    if not ability or ability:IsNull() then
      return
    end

    --print("OnProjectileDodge Fail type: "..tostring(event.fail_type))

    local data = {
      attacker = attacker:GetEntityIndex(),
      fake_attack = 1,
    }

    ability:OnProjectileHit_ExtraData(victim, victim:GetAbsOrigin(), data)
  end
end

function modifier_eul_wind_shield_ventus_ally:OnDestroy()
  if self.part then
    ParticleManager:DestroyParticle(self.part, true)
    ParticleManager:ReleaseParticleIndex(self.part)
  end
end
