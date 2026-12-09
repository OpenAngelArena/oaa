LinkLuaModifier( "modifier_item_greater_guardian_greaves", "items/greater_guardian_greaves.lua", LUA_MODIFIER_MOTION_NONE )
LinkLuaModifier( "modifier_item_greater_guardian_greaves_aura", "items/greater_guardian_greaves.lua", LUA_MODIFIER_MOTION_NONE )

item_greater_guardian_greaves = class(ItemBaseClass)

function item_greater_guardian_greaves:OnSpellStart()
  local caster = self:GetCaster()

  -- Disable working on Meepo Clones
  if caster:IsClone() then
    self:RefundManaCost()
    self:EndCooldown()
    return
  end

  local heroes = FindUnitsInRadius(
    caster:GetTeamNumber(),
    caster:GetAbsOrigin(),
    nil,
    self:GetSpecialValueFor("replenish_radius"),
    DOTA_UNIT_TARGET_TEAM_FRIENDLY,
    bit.bor(DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_HERO),
    DOTA_UNIT_TARGET_FLAG_INVULNERABLE,
    FIND_ANY_ORDER,
    false
  )

  -- Basic Dispel (for the caster)
  caster:Purge(false, true, false, false, false)

  local function ReplenishMana(hero)
    local manaReplenishAmount = self:GetSpecialValueFor("replenish_mana")
    hero:GiveMana(manaReplenishAmount)

    SendOverheadEventMessage(nil, OVERHEAD_ALERT_MANA_ADD, hero, manaReplenishAmount, nil)
  end

  local function ReplenishHealth(hero)
    local maxHealth = hero:GetMaxHealth()
    local healPerMaxHealth = self:GetSpecialValueFor("max_health_pct_heal_amount") * 0.01
    local healAmount = self:GetSpecialValueFor("replenish_health") + maxHealth * healPerMaxHealth
    --hero:Heal(healAmount, self)
    hero:HealWithParams(healAmount, self, false, true, caster, false)

    local particleHealName = "particles/items3_fx/warmage_recipient.vpcf"
    local particleHealNonHeroName = "particles/items3_fx/warmage_recipient_nonhero.vpcf"

    SendOverheadEventMessage(nil, OVERHEAD_ALERT_HEAL, hero, healAmount, nil)

    if hero:IsHero() then
      local particleHeal = ParticleManager:CreateParticle(particleHealName, PATTACH_ABSORIGIN_FOLLOW, hero)
      ParticleManager:ReleaseParticleIndex(particleHeal)
    else
      local particleHealNonHero = ParticleManager:CreateParticle(particleHealNonHeroName, PATTACH_ABSORIGIN_FOLLOW, hero)
      ParticleManager:ReleaseParticleIndex(particleHealNonHero)
    end

    hero:EmitSound("Item.GuardianGreaves.Target")
  end

  heroes = iter(heroes)
  -- Give Mana to all friendly units
  foreach(ReplenishMana, heroes)
  -- Heal all friendly units (even if recently healed with Mekansm)
  foreach(ReplenishHealth, heroes)

  local particleCastName = "particles/items3_fx/warmage.vpcf"
  local particleCast = ParticleManager:CreateParticle(particleCastName, PATTACH_ABSORIGIN, caster)
  ParticleManager:ReleaseParticleIndex(particleCast)
  caster:EmitSound("Item.GuardianGreaves.Activate")
end

function item_greater_guardian_greaves:GetIntrinsicModifierName()
  return "modifier_item_greater_guardian_greaves"
end

item_greater_guardian_greaves_2 = item_greater_guardian_greaves
item_greater_guardian_greaves_3 = item_greater_guardian_greaves
item_greater_guardian_greaves_4 = item_greater_guardian_greaves

------------------------------------------------------------------------------

modifier_item_greater_guardian_greaves = class(ModifierBaseClass)

function modifier_item_greater_guardian_greaves:IsHidden()
  return true
end

function modifier_item_greater_guardian_greaves:IsPurgable()
  return false
end

-- We don't have this on purpose because we don't want people to buy multiple of these
--function modifier_item_greater_guardian_greaves:GetAttributes()
  --return MODIFIER_ATTRIBUTE_MULTIPLE
--end

function modifier_item_greater_guardian_greaves:OnCreated()
  local ability = self:GetAbility()
  if ability and not ability:IsNull() then
    self.bonus_ms = ability:GetSpecialValueFor("bonus_movement")
    self.mana = ability:GetSpecialValueFor("bonus_mana")
    self.armor = ability:GetSpecialValueFor("bonus_armor") + ability:GetSpecialValueFor("aura_armor")
    self.mana_regen = ability:GetSpecialValueFor("mana_regen") + ability:GetSpecialValueFor("aura_mana_regen")
    self.hp_regen = ability:GetSpecialValueFor("aura_health_regen")
    self.aura_radius = ability:GetSpecialValueFor("aura_radius")
    self.threshold = ability:GetSpecialValueFor("hp_threshold")
    self.hp_regen_bonus = ability:GetSpecialValueFor("low_hp_health_regen_bonus")
    self.armor_bonus = ability:GetSpecialValueFor("low_hp_armor_bonus")
    self.mana_regen_bonus = ability:GetSpecialValueFor("low_hp_mana_regen_bonus")
  end
  if IsServer() then
    local parent = self:GetParent()
    -- Remove aura effect modifier from units in radius to force refresh
    local units = FindUnitsInRadius(
      parent:GetTeamNumber(),
      parent:GetAbsOrigin(),
      nil,
      self:GetAuraRadius(),
      self:GetAuraSearchTeam(),
      self:GetAuraSearchType(),
      DOTA_UNIT_TARGET_FLAG_NONE,
      FIND_ANY_ORDER,
      false
    )

    local function RemoveAuraEffect(unit)
      unit:RemoveModifierByName(self:GetModifierAura())
    end

    foreach(RemoveAuraEffect, units)
  end
end

modifier_item_greater_guardian_greaves.OnRefresh = modifier_item_greater_guardian_greaves.OnCreated

function modifier_item_greater_guardian_greaves:DeclareFunctions()
  return {
    MODIFIER_PROPERTY_MOVESPEED_BONUS_UNIQUE,
    MODIFIER_PROPERTY_MANA_BONUS,
    MODIFIER_PROPERTY_PHYSICAL_ARMOR_BONUS,
    MODIFIER_PROPERTY_MANA_REGEN_CONSTANT,
    MODIFIER_PROPERTY_HEALTH_REGEN_CONSTANT,
  }
end

function modifier_item_greater_guardian_greaves:GetModifierMoveSpeedBonus_Special_Boots()
  return self.bonus_ms or self:GetAbility():GetSpecialValueFor("bonus_movement")
end

function modifier_item_greater_guardian_greaves:GetModifierManaBonus()
  return self.mana or self:GetAbility():GetSpecialValueFor("bonus_mana")
end

function modifier_item_greater_guardian_greaves:GetModifierPhysicalArmorBonus()
  local parent = self:GetParent()
  local hpPercent = (parent:GetHealth() / parent:GetMaxHealth()) * 100
  if hpPercent <= self.threshold then
    return self.armor + self.armor_bonus
  end
  return self.armor
end

function modifier_item_greater_guardian_greaves:GetModifierConstantManaRegen()
  local parent = self:GetParent()
  -- Cheater
  if parent:HasModifier("modifier_item_guardian_greaves") or parent:HasModifier("modifier_item_guardian_greaves_aura") then
    return 0
  end
  local hpPercent = (parent:GetHealth() / parent:GetMaxHealth()) * 100
  if hpPercent <= self.threshold then
    return self.mana_regen + self.mana_regen_bonus
  end
  return self.mana_regen
end

function modifier_item_greater_guardian_greaves:GetModifierConstantHealthRegen()
  local parent = self:GetParent()
  -- Cheater
  if parent:HasModifier("modifier_item_guardian_greaves") or parent:HasModifier("modifier_item_guardian_greaves_aura") then
    return 0
  end
  local hpPercent = (parent:GetHealth() / parent:GetMaxHealth()) * 100
  if hpPercent <= self.threshold then
    return self.hp_regen + self.hp_regen_bonus
  end
  return self.hp_regen
end

--------------------------------------------------------------------------
-- aura stuff

function modifier_item_greater_guardian_greaves:IsAura()
  return true
end

function modifier_item_greater_guardian_greaves:GetAuraSearchType()
  return bit.bor(DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_HERO)
end

function modifier_item_greater_guardian_greaves:GetAuraSearchTeam()
  return DOTA_UNIT_TARGET_TEAM_FRIENDLY
end

function modifier_item_greater_guardian_greaves:GetAuraRadius()
  return self.aura_radius or self:GetAbility():GetSpecialValueFor("aura_radius")
end

function modifier_item_greater_guardian_greaves:GetModifierAura()
  return "modifier_item_greater_guardian_greaves_aura" -- modifier_item_guardian_greaves_aura
end

function modifier_item_greater_guardian_greaves:GetAuraEntityReject( hEntity )
  return self:GetCaster() == hEntity
end

------------------------------------------------------------------------------
-- Custom Greaves aura effect
modifier_item_greater_guardian_greaves_aura = class({})

function modifier_item_greater_guardian_greaves_aura:OnCreated()
  local ability = self:GetAbility()
  if ability and not ability:IsNull() then
    self.hp_regen = ability:GetSpecialValueFor("aura_health_regen")
    self.armor = ability:GetSpecialValueFor("aura_armor")
    self.mana_regen = ability:GetSpecialValueFor("aura_mana_regen")
  end
end

modifier_item_greater_guardian_greaves_aura.OnRefresh = modifier_item_greater_guardian_greaves_aura.OnCreated

function modifier_item_greater_guardian_greaves_aura:DeclareFunctions()
  return {
    MODIFIER_PROPERTY_HEALTH_REGEN_CONSTANT,
    MODIFIER_PROPERTY_PHYSICAL_ARMOR_BONUS,
    MODIFIER_PROPERTY_MANA_REGEN_CONSTANT,
  }
end

function modifier_item_greater_guardian_greaves_aura:GetModifierConstantHealthRegen()
  local parent = self:GetParent()
  -- Cheater
  if parent:HasModifier("modifier_item_guardian_greaves_aura") then
    return 0
  end
  return self.hp_regen
end

function modifier_item_greater_guardian_greaves_aura:GetModifierPhysicalArmorBonus()
  return self.armor
end

function modifier_item_greater_guardian_greaves_aura:GetModifierConstantManaRegen()
  local parent = self:GetParent()
  -- Cheater
  if parent:HasModifier("modifier_item_guardian_greaves_aura") then
    return 0
  end
  return self.mana_regen
end
