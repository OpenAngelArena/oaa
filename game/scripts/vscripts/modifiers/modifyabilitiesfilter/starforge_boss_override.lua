---------------------------------------------------------------------------------------------------

modifier_item_starforge_oaa_dot = modifier_item_starforge_oaa_dot or class({})

function modifier_item_starforge_oaa_dot:IsHidden()
  return false
end

function modifier_item_starforge_oaa_dot:IsDebuff()
  return true
end

function modifier_item_starforge_oaa_dot:IsPurgable()
  return false
end

function modifier_item_starforge_oaa_dot:GetAttributes()
  return MODIFIER_ATTRIBUTE_MULTIPLE
end

function modifier_item_starforge_oaa_dot:OnCreated()
  --local parent = self:GetParent()
  local ability = self:GetAbility()
  local movement_slow = ability:GetSpecialValueFor("burn_slow")
  if IsServer() then
    self.burn_dps = ability:GetSpecialValueFor("burn_dps_units")
    self.burn_interval = ability:GetSpecialValueFor("burn_interval")

    self:OnIntervalThink()
    self:StartIntervalThink(self.burn_interval)
  end
  -- Move Speed Slow is reduced with Slow Resistance
  self.slow = movement_slow --parent:GetValueChangedBySlowResistance(movement_slow)
end

function modifier_item_starforge_oaa_dot:OnIntervalThink()
  if IsServer() then
    local enemy = self:GetParent()
    local caster = self:GetCaster()
    local ability = self:GetAbility()

    local damage_table = {
      victim = enemy,
      attacker = caster,
      damage = self.burn_dps * self.burn_interval,
      damage_type = DAMAGE_TYPE_MAGICAL,
      ability = ability,
    }

    ApplyDamage(damage_table)
  end
end

function modifier_item_starforge_oaa_dot:DeclareFunctions()
  return {
    MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE,
  }
end

function modifier_item_starforge_oaa_dot:GetModifierMoveSpeedBonus_Percentage()
  return 0 - math.abs(self.slow)
end

function modifier_item_starforge_oaa_dot:GetEffectName()
  return "particles/items4_fx/meteor_hammer_spell_debuff.vpcf"
end

function modifier_item_starforge_oaa_dot:GetTexture()
  return "item_starforge"
end
