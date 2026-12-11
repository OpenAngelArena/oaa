-- Azazel's Sustainability Elixiers
-- by Firetoad, April 1st, 2018
-- changed and modified by Darkonius many times

--------------------------------------------------------------------------------

LinkLuaModifier("modifier_elixier_sustain_active", "items/elixier_sustain.lua", LUA_MODIFIER_MOTION_NONE)

--------------------------------------------------------------------------------

item_elixier_sustain = class(ItemBaseClass)

function item_elixier_sustain:OnSpellStart()
  local caster = self:GetCaster()

  -- Activation sound
  caster:EmitSound("DOTA_Item.FaerieSpark.Activate")

  -- Intentionally NOT affected by Buff Amp

  -- Apply a buff
  local buff = caster:AddNewModifier(caster, self, "modifier_elixier_sustain_active", {duration = self:GetSpecialValueFor("duration")})
  buff.regen = self:GetSpecialValueFor("bonus_hp_regen")
  buff.hero_lifesteal = self:GetSpecialValueFor("bonus_lifesteal")
  buff.hero_spell_lifesteal = self:GetSpecialValueFor("bonus_spell_lifesteal")

  -- Consume the item
  self:SpendCharge(0.1)
end

--------------------------------------------------------------------------------

modifier_elixier_sustain_active = class(ModifierBaseClass)

function modifier_elixier_sustain_active:IsHidden()
  return false
end

function modifier_elixier_sustain_active:IsPurgable()
  return false
end

function modifier_elixier_sustain_active:IsDebuff()
  return false
end

function modifier_elixier_sustain_active:RemoveOnDeath()
  return false
end

function modifier_elixier_sustain_active:GetEffectName()
  return "particles/items/elixiers/elixier_sustain.vpcf"
end

function modifier_elixier_sustain_active:GetEffectAttachType()
  return PATTACH_ABSORIGIN_FOLLOW
end

function modifier_elixier_sustain_active:GetTexture()
  return "custom/elixier_sustain"
end

function modifier_elixier_sustain_active:OnCreated()
  local ability = self:GetAbility()
  if ability and not ability:IsNull() then
    self.regen = ability:GetSpecialValueFor("bonus_hp_regen")
    self.hero_lifesteal = ability:GetSpecialValueFor("bonus_lifesteal")
    self.hero_spell_lifesteal = ability:GetSpecialValueFor("bonus_spell_lifesteal")
  else
    self.regen = self.regen or 30
    self.hero_lifesteal = self.hero_lifesteal or 33
    self.hero_spell_lifesteal = self.hero_spell_lifesteal or 28
  end
end

function modifier_elixier_sustain_active:DeclareFunctions()
  return {
    MODIFIER_PROPERTY_HEALTH_REGEN_CONSTANT,
    MODIFIER_EVENT_ON_TAKEDAMAGE,
  }
end

function modifier_elixier_sustain_active:GetModifierConstantHealthRegen()
  return self.regen
end

if IsServer() then
  function modifier_elixier_sustain_active:OnTakeDamage(event)
    local parent = self:GetParent()

    local attacker = event.attacker
    local damage = event.damage
    local damaged_unit = event.unit
    local dmg_category = event.damage_category
    local dmg_flags = event.damage_flags
    local dmg_type = event.damage_type
    local inflictor = event.inflictor

    -- Check if attacker exists
    if not attacker or attacker:IsNull() then
      return
    end

    -- Check if attacker has this modifier
    if attacker ~= parent then
      return
    end

    -- Check if damaged entity exists (recently dead units could be marked as Null)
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

    -- Buildings and wards can't lifesteal and spell lifesteal -> they cant get this modifier anyway
    --if attacker:IsTower() or attacker:IsBarracks() or attacker:IsBuilding() or attacker:IsOther() then
      --return
    --end

    -- Lifesteal and spell lifesteal should not work against buildings, wards and invulnerable units.
    if damaged_unit:IsTower() or damaged_unit:IsBarracks() or damaged_unit:IsBuilding() or damaged_unit:IsOther() or damaged_unit:IsInvulnerable() then
      return
    end

    -- Lifesteal and spell lifesteal should not work while dead
    if not attacker:IsAlive() then
      return
    end

    -- Check damage if 0 or negative
    if damage <= 0 then
      return
    end

    -- Determine lifesteal or spell lifesteal
    local lifesteal_bool = false
    local spell_lifesteal_bool = false
    if dmg_category == DOTA_DAMAGE_CATEGORY_ATTACK then
      if dmg_type == DAMAGE_TYPE_PHYSICAL then
        -- Physical attacks
        lifesteal_bool = true
      else
        -- Magical attacks
        spell_lifesteal_bool = true
      end
    elseif dmg_category == DOTA_DAMAGE_CATEGORY_SPELL then
      -- Spell damage
      spell_lifesteal_bool = true
    end

    if not inflictor or inflictor:IsNull() then
      -- Normal attacks and weird stuff do not have inflictor
      lifesteal_bool = true
    end

    if spell_lifesteal_bool then
      SpellLifestealOAA(attacker, dmg_type, dmg_flags, nil, self.hero_spell_lifesteal, damaged_unit, damage, 80)
    elseif lifesteal_bool then
      NormalLifestealOAA(attacker, dmg_type, dmg_flags, nil, self.hero_lifesteal, damaged_unit, damage, 40)
    end
  end
end
