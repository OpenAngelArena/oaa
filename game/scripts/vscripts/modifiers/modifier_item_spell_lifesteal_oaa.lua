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
    self.unholy_hero_spell_lifesteal = ability:GetSpecialValueFor("unholy_hero_spell_lifesteal") or 0
    self.multiplier = ability:GetSpecialValueFor("lifesteal_multiplier") or 0
  end
end

modifier_item_spell_lifesteal_oaa.OnRefresh = modifier_item_spell_lifesteal_oaa.OnCreated

if IsServer() then
  function modifier_item_spell_lifesteal_oaa:OnDamageCalculated(event)
    local parent = self:GetParent()
    local attacker = event.attacker
    local damaged_unit = event.target
    local inflictor = event.inflictor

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

    -- Buildings and wards can't spell lifesteal
    --if attacker:IsTower() or attacker:IsBarracks() or attacker:IsBuilding() or attacker:IsOther() then
      --return
    --end

    -- Spell lifesteal should not work against buildings, wards and invulnerable units.
    if damaged_unit:IsTower() or damaged_unit:IsBarracks() or damaged_unit:IsBuilding() or damaged_unit:IsOther() or damaged_unit:IsInvulnerable() then
      return
    end

    -- Spell lifesteal should not work while dead
    if not attacker:IsAlive() then
      return
    end

    -- If there is an inflictor, it is most likely a spell, they are handled in OnTakeDamage
    if inflictor and not inflictor:IsNull() then
      return
    end

    -- We check for magical attacks here, spell category is handled in OnTakeDamage and barrier category is not real dmg
    if event.damage_category ~= DOTA_DAMAGE_CATEGORY_ATTACK then
      return
    end

    -- 24.2.2023: Handles magic proc dmg from Monkey King Bar and Revenants Brooch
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
      local spell_lifesteal_event = {
        attacker = attacker,
        damage_type = event.damage_type,
        damage_flags = event.damage_flags,
        unit = damaged_unit,
        damage = proc_damage,
      }
      self:ActualSpellLifesteal(spell_lifesteal_event)
    end
  end
  function modifier_item_spell_lifesteal_oaa:OnTakeDamage(event)
    local parent = self:GetParent()

    local attacker = event.attacker
    local damage = event.damage
    local damaged_unit = event.unit
    local dmg_category = event.damage_category
    local inflictor = event.inflictor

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

    -- Buildings and wards can't spell lifesteal
    --if attacker:IsTower() or attacker:IsBarracks() or attacker:IsBuilding() or attacker:IsOther() then
      --return
    --end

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

    local spell_lifesteal_bool = false
    if dmg_category == DOTA_DAMAGE_CATEGORY_ATTACK then
      if event.damage_type ~= DAMAGE_TYPE_PHYSICAL and inflictor and not inflictor:IsNull() then
        -- Magical attacks with inflictor; Magical attacks without inflictor are handled in OnDamageCalculated
        spell_lifesteal_bool = true
      end
    elseif dmg_category == DOTA_DAMAGE_CATEGORY_SPELL then
      -- Spell damage
      spell_lifesteal_bool = true
    end

    if spell_lifesteal_bool then
      self:ActualSpellLifesteal(event)
    end
  end
end

-- Checks for Satanic/Blood Core or Bloodstone active before sending data to SpellLifestealOAA
function modifier_item_spell_lifesteal_oaa:ActualSpellLifesteal(event)
  local ab = self:GetAbility()
  local attacker = event.attacker
  local nHeroHeal = self.hero_spell_lifesteal

  -- Check for Satanic Core active spell lifesteal
  if self.unholy_hero_spell_lifesteal > 0 and attacker:HasModifier("modifier_satanic_core_unholy") and attacker:HasModifier("modifier_item_satanic_core") then
    local mod = attacker:FindModifierByName("modifier_satanic_core_unholy")
    if ab and mod then
      if ab == mod:GetAbility() then
        nHeroHeal = self.unholy_hero_spell_lifesteal
      end
    end
  end

  -- Check for Bloodstone active
  if self.multiplier > 0 and attacker:HasModifier("modifier_item_bloodstone_active") and attacker:HasModifier("modifier_item_bloodstone") then
    local mod = attacker:FindModifierByName("modifier_item_bloodstone_active")
    if ab and mod then
      if ab == mod:GetAbility() then
        nHeroHeal = self.hero_spell_lifesteal * self.multiplier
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

  SpellLifestealOAA(event, ab, nHeroHeal, 80)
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
