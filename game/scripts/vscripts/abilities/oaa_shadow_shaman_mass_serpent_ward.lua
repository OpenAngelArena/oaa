shadow_shaman_mass_serpent_ward_oaa = class(AbilityBaseClass)

LinkLuaModifier("modifier_shadow_shaman_serpent_ward_oaa", "abilities/oaa_shadow_shaman_mass_serpent_ward.lua", LUA_MODIFIER_MOTION_NONE)

function shadow_shaman_mass_serpent_ward_oaa:GetAOERadius()
	return self:GetSpecialValueFor("spawn_radius")
end

-- Lazy hack to make shard work and not crash at later levels
function shadow_shaman_mass_serpent_ward_oaa:OnUpgrade()
  local caster = self:GetCaster()
  local ability_level = self:GetLevel()
  local vanilla_ability = caster:FindAbilityByName("shadow_shaman_mass_serpent_ward")

  if not vanilla_ability then
    return
  end

  if vanilla_ability:GetLevel() == 3 or ability_level >= 4 then
    return
  end

  -- Set level of the vanilla ability
  vanilla_ability:SetLevel(ability_level)
end

function shadow_shaman_mass_serpent_ward_oaa:OnSpellStart()
  local caster = self:GetCaster()
  local playerID = caster:GetPlayerID()
  local casterTeam = caster:GetTeamNumber()
  local owner = caster:GetOwner()
  local casterForwardVector = caster:GetForwardVector()
  local targetPoint = self:GetCursorPosition()
  local isMegaWard = self:GetSpecialValueFor("is_mega_ward") == 1
  local megaWardScale = self:GetSpecialValueFor("mega_ward_model_scale_multiplier")
  local megaWardDmgMultiplier = self:GetSpecialValueFor("mega_ward_multiplier_damage")
  local megaWardHpMultiplier = self:GetSpecialValueFor("mega_ward_multiplier_health")
  local megaWardBountyMultiplier = self:GetSpecialValueFor("mega_ward_multiplier_bounty")
  local wardCount = self:GetSpecialValueFor("ward_count")
  local wardHealth = self:GetSpecialValueFor("ward_health")
  local megaWardHealth = megaWardHpMultiplier * wardHealth
  local wardDamage = self:GetSpecialValueFor("ward_damage")
  local megaWardDamage = megaWardDmgMultiplier * wardDamage
  local duration = self:GetSpecialValueFor("duration")
  local unitName = "npc_dota_shadow_shaman_ward_" .. self:GetLevel()
  local spawnSpacing = 64
  local xSpaceVector = Vector(spawnSpacing, 0, 0)
  local ySpaceVector = Vector(0, spawnSpacing, 0)

  -- Returns the spawn position for the nth ward
  local function GetNthSpawnLocation(n)
    -- Top and bottom from target location first
    if n == 1 then
      return targetPoint + ySpaceVector
    elseif n == 2 then
      return targetPoint - ySpaceVector
    -- Generate pairs of columns with 3 each on left and right sides
    -- FIlls the column left to right, top to bottom
    elseif n >= 3 and n <= 8 then
      local x = n - 2
      local m = math.ceil(x/2) - 1
      local k = math.ceil(x/6)
      return targetPoint + k * xSpaceVector * (-1)^x + (1-(m % 3)) * ySpaceVector
    -- Generate pairs of columns with 2 each on left and right sides
    -- FIlls the column left to right, top to bottom
    else
      local m = math.ceil(n/2) - 1
      local k = math.ceil(n/4) - 1
      return targetPoint + k * xSpaceVector * (-1)^n + (-1)^m * ySpaceVector
    end
  end

  local function SpawnWard(point)
    local serpentWard = CreateUnitByName(unitName, point, true, caster, owner, casterTeam)
    serpentWard.isMegaWard = isMegaWard -- true or false
    serpentWard:SetControllableByPlayer(playerID, false)
    serpentWard:SetOwner(caster)

    -- Mega wards have different stats
    if isMegaWard then
      -- Fix mega ward health
      serpentWard:SetBaseMaxHealth(megaWardHealth)
      serpentWard:SetMaxHealth(megaWardHealth)
      serpentWard:SetHealth(megaWardHealth)

      -- Fix mega ward damage
      serpentWard:SetBaseDamageMin(megaWardDamage)
      serpentWard:SetBaseDamageMax(megaWardDamage)

      serpentWard:SetModelScale(megaWardScale)

      -- Fix mega ward bounties
      local min_bounty = serpentWard:GetMinimumGoldBounty()
      local max_bounty = serpentWard:GetMaximumGoldBounty()
      local xp_bounty = serpentWard:GetDeathXP()
      serpentWard:SetMinimumGoldBounty(min_bounty*megaWardBountyMultiplier)
      serpentWard:SetMaximumGoldBounty(max_bounty*megaWardBountyMultiplier)
      serpentWard:SetDeathXP(xp_bounty*megaWardBountyMultiplier)
    else
      -- Fix ward health
      serpentWard:SetBaseMaxHealth(wardHealth)
      serpentWard:SetMaxHealth(wardHealth)
      serpentWard:SetHealth(wardHealth)

      -- Fix ward damage
      serpentWard:SetBaseDamageMin(wardDamage)
      serpentWard:SetBaseDamageMax(wardDamage)
    end

    -- Mark it as serpent ward
    --serpentWard:AddNewModifier(caster, self, "modifier_shadow_shaman_serpent_ward", {duration = duration})
    serpentWard:AddNewModifier(caster, self, "modifier_shadow_shaman_serpent_ward_oaa", {})
    serpentWard:AddNewModifier(caster, self, "modifier_kill", {duration = duration})
    serpentWard:AddNewModifier(caster, self, "modifier_generic_dead_tracker_oaa", {duration = duration + MANUAL_GARBAGE_CLEANING_TIME})
    serpentWard:AddNewModifier(caster, self, "modifier_phased", {duration = 0.1})

    -- Fix facing of the ward
    serpentWard:SetForwardVector(casterForwardVector)
  end

  -- Use tail because we don't want the result for n = 0
  local spawnLocations = tail(tabulate(GetNthSpawnLocation))
  foreach(SpawnWard, take(wardCount, spawnLocations))
  EmitSoundOnLocationWithCaster(targetPoint, "Hero_ShadowShaman.SerpentWard", caster)
end

---------------------------------------------------------------------------------------------------

modifier_shadow_shaman_serpent_ward_oaa = class(ModifierBaseClass)

function modifier_shadow_shaman_serpent_ward_oaa:IsHidden()
  return true
end

function modifier_shadow_shaman_serpent_ward_oaa:IsDebuff()
  return false
end

function modifier_shadow_shaman_serpent_ward_oaa:IsPurgable()
  return false
end

function modifier_shadow_shaman_serpent_ward_oaa:RemoveOnDeath()
  return true
end

function modifier_shadow_shaman_serpent_ward_oaa:OnCreated()
  self.ability = self:GetAbility()
  self.ward_pips = self.ability:GetSpecialValueFor("hits_to_destroy_tooltip")
  self.ward_health = self.ability:GetSpecialValueFor("ward_health")
  self.bonus_range = self.ability:GetSpecialValueFor("bonus_attack_range")
  self.bonus_attack_targets = self.ability:GetSpecialValueFor("bonus_attack_targets")
end

function modifier_shadow_shaman_serpent_ward_oaa:DeclareFunctions()
  return {
    MODIFIER_PROPERTY_ABSOLUTE_NO_DAMAGE_PHYSICAL,
    MODIFIER_PROPERTY_ABSOLUTE_NO_DAMAGE_MAGICAL,
    MODIFIER_PROPERTY_ABSOLUTE_NO_DAMAGE_PURE,
    MODIFIER_PROPERTY_HEALTHBAR_PIPS,
    MODIFIER_PROPERTY_ATTACK_RANGE_BONUS,
    MODIFIER_EVENT_ON_ATTACKED,
    MODIFIER_EVENT_ON_ATTACK,
  }
end

function modifier_shadow_shaman_serpent_ward_oaa:GetAbsoluteNoDamagePhysical()
  return 1
end

function modifier_shadow_shaman_serpent_ward_oaa:GetAbsoluteNoDamageMagical()
  return 1
end

function modifier_shadow_shaman_serpent_ward_oaa:GetAbsoluteNoDamagePure()
  return 1
end

function modifier_shadow_shaman_serpent_ward_oaa:GetModifierHealthBarPips()
  return self.ward_pips
end

function modifier_shadow_shaman_serpent_ward_oaa:GetModifierAttackRangeBonus()
  return self.bonus_range
end

function modifier_shadow_shaman_serpent_ward_oaa:GetPriority()
  return MODIFIER_PRIORITY_SUPER_ULTRA + 10000
end

function modifier_shadow_shaman_serpent_ward_oaa:CheckState()
  return {
    [MODIFIER_STATE_MAGIC_IMMUNE] = true,
    --[MODIFIER_STATE_NOT_ON_MINIMAP] = true,
    [MODIFIER_STATE_CANNOT_BE_MOTION_CONTROLLED] = true,
    --[MODIFIER_STATE_SPECIALLY_DENIABLE] = true, -- uncomment if needed
  }
end

if IsServer() then
  function modifier_shadow_shaman_serpent_ward_oaa:OnAttacked(event)
    local parent = self:GetParent()
    if event.target ~= parent then
      return
    end

    local attacker = event.attacker
    if not attacker or attacker:IsNull() then
      return
    end

    local damage_dealt = 1
    if self.ward_health > 0 and self.ward_pips > 0 then
      damage_dealt = math.ceil(self.ward_health / self.ward_pips) -- 8 / 2 or 12 / 3 = 4
    end
    if not attacker:IsRealHero() then
      -- Creeps and illusions
      damage_dealt = math.floor(damage_dealt / 4) -- 1
    end

    -- To prevent dead wards staying in memory (preventing SetHealth(0) or SetHealth(-value) )
    if parent:GetHealth() - damage_dealt <= 0 then
      if attacker:GetTeamNumber() == DOTA_TEAM_NEUTRALS then
        parent:ForceKillOAA(false)
      else
        parent:Kill(self.ability, attacker)
      end
    else
      parent:SetHealth(parent:GetHealth() - damage_dealt)
    end
  end

  function modifier_shadow_shaman_serpent_ward_oaa:OnAttack(event)
    if self.bonus_attack_targets == 0 then
      return
    end

    local parent = self:GetParent()
    if event.attacker ~= parent then
      return
    end

    local target = event.target
    if not target or target:IsNull() then
      return
    end

    if target:GetTeamNumber() == parent:GetTeamNumber() then
      return
    end

    -- Prevent looping
    if event.no_attack_cooldown then
      return
    end

    local enemies = FindUnitsInRadius(
      parent:GetTeamNumber(),
      parent:GetAbsOrigin(),
      nil,
      parent:GetAttackRange(),
      DOTA_UNIT_TARGET_TEAM_ENEMY,
      DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC,
      DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES + DOTA_UNIT_TARGET_FLAG_FOW_VISIBLE + DOTA_UNIT_TARGET_FLAG_NO_INVIS,
      FIND_CLOSEST,
      false
    )

    local target_count = 0
    for _, enemy in pairs(enemies) do
      if enemy and not enemy:IsNull() then
        if enemy ~= target then
          parent:PerformAttack(enemy, true, true, true, false, true, false, false)
          target_count = target_count + 1
          if target_count >= self.bonus_attack_targets then
            break
          end
        end
      end
    end
  end
end
