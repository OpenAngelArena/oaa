modifier_item_spell_lifesteal_oaa = class(ModifierBaseClass)

function modifier_item_spell_lifesteal_oaa:IsHidden()
  return true
end

function modifier_item_spell_lifesteal_oaa:IsPurgable()
  return false
end

function modifier_item_spell_lifesteal_oaa:GetAttributes()
  return MODIFIER_ATTRIBUTE_MULTIPLE
end

function modifier_item_spell_lifesteal_oaa:DeclareFunctions()
  return {
    MODIFIER_EVENT_ON_TAKEDAMAGE,
    MODIFIER_EVENT_ON_DAMAGE_CALCULATED,
  }
end

function modifier_item_spell_lifesteal_oaa:OnCreated(kv)
  local ability = self:GetAbility()
  if ability and not ability:IsNull() then
    self.hero_spell_lifesteal = ability:GetSpecialValueFor("hero_spell_lifesteal")
    self.creep_spell_lifesteal = ability:GetSpecialValueFor("creep_spell_lifesteal")
    self.unholy_hero_spell_lifesteal = ability:GetSpecialValueFor("unholy_hero_spell_lifesteal") or 0
    self.unholy_creep_spell_lifesteal = ability:GetSpecialValueFor("unholy_creep_spell_lifesteal") or 0
    self.multiplier = ability:GetSpecialValueFor("lifesteal_multiplier") or 0
  end
end

modifier_item_spell_lifesteal_oaa.OnRefresh = modifier_item_spell_lifesteal_oaa.OnCreated

if IsServer() then
  function modifier_item_spell_lifesteal_oaa:OnDamageCalculated(event)
    local parent = self:GetParent()
    local attacker = event.attacker
    local damaged_unit = event.target

    -- Check if attacker exists
    if not attacker or attacker:IsNull() then
      return
    end

    -- Check if attacker has this modifier
    if attacker ~= parent then
      return
    end

    -- Check if damaged entity exists
    if not damaged_unit or damaged_unit:IsNull() then
      return
    end

    -- Ignore self damage
    if damaged_unit == attacker then
      return
    end

    -- Check if damaged entity is an item, rune or something weird
    if damaged_unit.GetUnitName == nil then
      return
    end

    -- Spell lifesteal should not work against buildings, wards and invulnerable units.
    if damaged_unit:IsTower() or damaged_unit:IsBarracks() or damaged_unit:IsBuilding() or damaged_unit:IsOther() or damaged_unit:IsInvulnerable() then
      return
    end

    if event.damage_type == DAMAGE_TYPE_PURE then
      return
    end

    if event.damage_category ~= DOTA_DAMAGE_CATEGORY_ATTACK then
      return
    end

    -- Ignore damage that has the no-reflect flag
    if bit.band(event.damage_flags, DOTA_DAMAGE_FLAG_REFLECTION) > 0 then
      return
    end

    -- Don't heal while dead
    if not attacker:IsAlive() then
      return
    end

    -- 24.2.2023:
    -- event.original_damage = phys_dmg * crit_diff + magic proc dmg before reductions
    -- event.damage = phys_dmg * crit_diff * (1 - phys_reduction)
    local armor = damaged_unit:GetPhysicalArmorValue(false)
    local magic_resist = damaged_unit:Script_GetMagicalArmorValue(nil)
    local phys_reduction = (0.06 * armor) / (1 + 0.06 * math.abs(armor))
    --local phys_dmg = attacker:GetAverageTrueAttackDamage(nil) -- original physical without crits
    --local crit_diff = math.max(1, event.damage / (phys_dmg * (1 - phys_reduction)))
    local proc_damage = event.original_damage - event.damage / (1 - phys_reduction)
    if proc_damage > 50 then
      proc_damage = proc_damage * (1 - magic_resist)
      self:ActualSpellLifesteal(attacker, damaged_unit, proc_damage)
    end
  end
  function modifier_item_spell_lifesteal_oaa:OnTakeDamage(event)
    local parent = self:GetParent()
    local attacker = event.attacker
    local damaged_unit = event.unit
    local inflictor = event.inflictor
    local flags = event.damage_flags
    local dmg_type = event.damage_type
    local damage = event.damage

    -- Check if attacker exists
    if not attacker or attacker:IsNull() then
      return
    end

    -- Check if attacker has this modifier
    if attacker ~= parent then
      return
    end

    -- Check if damaged entity exists
    if not damaged_unit or damaged_unit:IsNull() then
      return
    end

    -- Ignore self damage
    if damaged_unit == attacker then
      return
    end

    -- Check if damaged entity is an item, rune or something weird
    if damaged_unit.GetUnitName == nil then
      return
    end

    -- Spell lifesteal should not work against buildings, wards and invulnerable units.
    if damaged_unit:IsTower() or damaged_unit:IsBarracks() or damaged_unit:IsBuilding() or damaged_unit:IsOther() or damaged_unit:IsInvulnerable() then
      return
    end

    -- Spell lifesteal should not work while dead
    if not attacker:IsAlive() then
      return
    end

    -- Check damage if 0 or negative
    if damage <= 0 then
      return
    end

    -- If there is no inflictor, damage is not dealt by a spell or item
    -- reminder: some attacks have inflictor (e.g. Familiars have inflictor)
    if not inflictor or inflictor:IsNull() then
      return
    end

    -- Ignore damage with HP removal flag
    if bit.band(flags, DOTA_DAMAGE_FLAG_HPLOSS) > 0 then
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
    if bit.band(flags, DOTA_DAMAGE_FLAG_REFLECTION) > 0 then
      -- Bondage spell lifesteal for reflected dmg only works if dmg is magical or pure
      if dmg_type ~= DAMAGE_TYPE_MAGICAL and dmg_type ~= DAMAGE_TYPE_PURE then
        return
      end
      if not spellLifestealReflected then
        return
      end
    end

    -- Ignore damage that has the no-spell-lifesteal flag
    if bit.band(flags, DOTA_DAMAGE_FLAG_NO_SPELL_LIFESTEAL) > 0 then
      -- Bondage spell lifesteal for reflected dmg only works if dmg is magical or pure
      if dmg_type ~= DAMAGE_TYPE_MAGICAL and dmg_type ~= DAMAGE_TYPE_PURE then
        return
      end
      if not spellLifestealReflected then
        return
      end
    end

    -- Ignore damage that has the no-spell-amplification flag
    -- if bit.band(flags, DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION) > 0 then
      -- if not spellLifestealReflected then
        -- return
      -- end
    -- end

    self:ActualSpellLifesteal(attacker, damaged_unit, damage)
  end
end

function modifier_item_spell_lifesteal_oaa:ActualSpellLifesteal(attacker, damaged_unit, damage)
  local ab = self:GetAbility()

  local nHeroHeal = self.hero_spell_lifesteal
  local nCreepHeal = self.creep_spell_lifesteal

  -- Check for Satanic Core active spell lifesteal
  if self.unholy_hero_spell_lifesteal > 0 and self.unholy_creep_spell_lifesteal > 0 and attacker:HasModifier("modifier_satanic_core_unholy") and attacker:HasModifier("modifier_item_satanic_core") then
    local mod = attacker:FindModifierByName("modifier_satanic_core_unholy")
    if ab and mod then
      if ab == mod:GetAbility() then
        nHeroHeal = self.unholy_hero_spell_lifesteal
        nCreepHeal = self.unholy_creep_spell_lifesteal
      end
    end
  end

  -- Check for Bloodstone active
  if self.multiplier > 0 and attacker:HasModifier("modifier_item_bloodstone_active") and attacker:HasModifier("modifier_item_bloodstone") then
    local mod = attacker:FindModifierByName("modifier_item_bloodstone_active")
    if ab and mod then
      if ab == mod:GetAbility() then
        nHeroHeal = self.hero_spell_lifesteal * self.multiplier
        nCreepHeal = self.creep_spell_lifesteal * self.multiplier
      end
    end
  end

  -- Most optimal fix for spell lifesteal stacking from sources that are effectively the same
  --local n = self:NumberOfSameItemInstances()
  --if n == 0 then
    -- Prevent division by 0
    --return 0
  --end
  --nHeroHeal = nHeroHeal / n
  --nCreepHeal = nCreepHeal / n

  -- Calculate the spell lifesteal (heal) amount
  local heal_amount = damage * nHeroHeal / 100
  -- Reduce spell lifesteal against creeps and illusions
  if (damaged_unit:IsIllusion() and not damaged_unit:IsStrongIllusionOAA()) or (damaged_unit:IsCreep() and not damaged_unit:IsOAABoss() and not damaged_unit:IsCreepHero()) then
    heal_amount = damage * nCreepHeal / 100
  end

  if heal_amount > 0 then
    attacker:HealWithParams(heal_amount, ab, false, true, attacker, true)
    -- Particle
    local particle = ParticleManager:CreateParticle("particles/items3_fx/octarine_core_lifesteal.vpcf", PATTACH_ABSORIGIN_FOLLOW, attacker)
    ParticleManager:SetParticleControl(particle, 0, attacker:GetAbsOrigin())
    ParticleManager:ReleaseParticleIndex(particle)
  end
end

function modifier_item_spell_lifesteal_oaa:NumberOfSameItemInstances()
  local parent = self:GetParent()
  local ability = self:GetAbility()

  if parent:IsNull() or ability:IsNull() then
    return 0
  end

  if not IsServer() then
    print("NumberOfSameItemInstances will not return the correct result on the client!")
    return 0
  end

  local ability_name = ability:GetAbilityName()
  local same_items = 0 -- not the same as parent:FindAllModifiersByName(self:GetName())
  local max_slot = DOTA_ITEM_SLOT_6
  if parent:HasModifier("modifier_spoons_stash_oaa") then
    max_slot = DOTA_ITEM_SLOT_9
  end
  for item_slot = DOTA_ITEM_SLOT_1, max_slot do
    local item = parent:GetItemInSlot(item_slot)
    if item then
      local item_name = item:GetAbilityName()
      if string.sub(item_name, 0, string.len(item_name)-2) == string.sub(ability_name, 0, string.len(ability_name)-2) then
        same_items = same_items + 1
      end
    end
  end

  -- Returns the number of Blood Cores in the inventory, number of Dagons in the inventory etc.
  return same_items
end
