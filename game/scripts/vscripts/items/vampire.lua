item_vampire = class(ItemBaseClass)

LinkLuaModifier("modifier_item_vampire", "items/vampire.lua", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_vampire_active", "items/vampire.lua", LUA_MODIFIER_MOTION_NONE)
LinkLuaModifier("modifier_item_vampire_active_detect_life_effect", "items/vampire.lua", LUA_MODIFIER_MOTION_NONE)

--------------------------------------------------------------------------------

function item_vampire:GetIntrinsicModifierName()
  return "modifier_item_vampire"
end

function item_vampire:OnSpellStart()
  local caster = self:GetCaster()

  -- Buff Amp
  local real_buff_duration = GetValueChangedByBuffAmplification(self:GetSpecialValueFor("duration"), caster, caster)

  -- Apply the buff
  caster:AddNewModifier(caster, self, "modifier_item_vampire_active", {duration = real_buff_duration})

  -- Activation Sound
  caster:EmitSound("Vampire.Activate.Begin")
end

item_vampire_2 = item_vampire

--------------------------------------------------------------------------------

modifier_item_vampire = class(ModifierBaseClass)

function modifier_item_vampire:IsHidden()
  return true
end

function modifier_item_vampire:IsDebuff()
	return false
end

function modifier_item_vampire:IsPurgable()
	return false
end

function modifier_item_vampire:GetAttributes()
  return MODIFIER_ATTRIBUTE_MULTIPLE
end

function modifier_item_vampire:OnCreated()
  self:OnRefresh()
  if IsServer() then
    self:StartIntervalThink(0.3)
  end
end

function modifier_item_vampire:OnRefresh()
  if not self.procRecords then
    self.procRecords = {}
  end
  local ability = self:GetAbility()
  if ability and not ability:IsNull() then
    self.bonus_dmg = ability:GetSpecialValueFor("bonus_damage")
    self.bonus_str = ability:GetSpecialValueFor("bonus_strength")
    self.bonus_status_resist = ability:GetSpecialValueFor("bonus_status_resistance")
    --self.bonus_slow_resist = ability:GetSpecialValueFor("bonus_slow_resist")
    self.bonus_night_vision = ability:GetSpecialValueFor("bonus_night_vision")
    --self.bonus_armor = ability:GetSpecialValueFor("bonus_armor")
  end

  if IsServer() then
    self:OnIntervalThink()
  end
end

function modifier_item_vampire:OnIntervalThink()
  if self:IsFirstItemInInventory() then
    self:SetStackCount(2)
  else
    self:SetStackCount(1)
  end
end

function modifier_item_vampire:DeclareFunctions()
  return {
    MODIFIER_PROPERTY_STATS_STRENGTH_BONUS,
    MODIFIER_PROPERTY_PREATTACK_BONUS_DAMAGE,
    MODIFIER_PROPERTY_STATUS_RESISTANCE_STACKING,
    --MODIFIER_PROPERTY_SLOW_RESISTANCE_STACKING,
    MODIFIER_PROPERTY_BONUS_NIGHT_VISION,
    --MODIFIER_PROPERTY_PHYSICAL_ARMOR_BONUS,
    MODIFIER_EVENT_ON_TAKEDAMAGE,
    MODIFIER_EVENT_ON_ATTACK_LANDED,
  }
end

function modifier_item_vampire:GetModifierPreAttack_BonusDamage()
  return self.bonus_dmg or self:GetAbility():GetSpecialValueFor("bonus_damage")
end

function modifier_item_vampire:GetModifierBonusStats_Strength()
  return self.bonus_str or self:GetAbility():GetSpecialValueFor("bonus_strength")
end

function modifier_item_vampire:GetModifierStatusResistanceStacking()
  -- Prevent multiple Vampire Fangs stacking status resistance
  if self:GetStackCount() ~= 2 then
    return 0
  end

  return self.bonus_status_resist or self:GetAbility():GetSpecialValueFor("bonus_status_resistance")
end

--[[
function modifier_item_vampire:GetModifierSlowResistance_Stacking()
  -- Prevent multiple Vampire Fangs stacking slow resistance
  if self:GetStackCount() ~= 2 then
    return 0
  end

  return self.bonus_slow_resist or self:GetAbility():GetSpecialValueFor("bonus_slow_resist")
end
]]

function modifier_item_vampire:GetBonusNightVision()
  if self:GetStackCount() == 2 then
    return self.bonus_night_vision or self:GetAbility():GetSpecialValueFor("bonus_night_vision")
  else
    return 0
  end
end

-- function modifier_item_vampire:GetModifierPhysicalArmorBonus()
  -- return self.bonus_armor or self:GetAbility():GetSpecialValueFor("bonus_armor")
-- end

if IsServer() then
  -- Have to check for process_procs flag in OnAttackLanded as the flag won't be set in OnTakeDamage
  function modifier_item_vampire:OnAttackLanded(event)
    local parent = self:GetParent()
    local attacker = event.attacker
    local target = event.target

    -- Check if attacker exists
    if not attacker or attacker:IsNull() then
      return
    end

    -- Check if attacker has this modifier
    if attacker ~= parent then
      return
    end

    -- Check if attacked entity exists
    if not target or target:IsNull() then
      return
    end

    -- Check if attacked entity is an item, rune or something weird
    if target.GetUnitName == nil then
      return
    end

    self.procRecords[event.record] = true
  end

  function modifier_item_vampire:OnTakeDamage(event)
    local parent = self:GetParent()
    local spell = self:GetAbility()

    local attacker = event.attacker
    local damage = event.damage
    local damaged_unit = event.unit
    local dmg_flags = event.damage_flags
    local dmg_type = event.damage_type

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

    -- Ignore self damage - this is a part of UnitFilter used later
    --if damaged_unit == attacker then
      --return
    --end

    -- Check if damaged entity is an item, rune or something weird
    if damaged_unit.GetUnitName == nil then
      return
    end

    -- Buildings and wards can't lifesteal and spell lifesteal -> they cant get this modifier anyway
    --if attacker:IsTower() or attacker:IsBarracks() or attacker:IsBuilding() or attacker:IsOther() then
      --return
    --end

    -- Lifesteal should not work against buildings, wards and invulnerable units - this is a part of UnitFilter used later
    --if damaged_unit:IsTower() or damaged_unit:IsBarracks() or damaged_unit:IsBuilding() or damaged_unit:IsOther() or damaged_unit:IsInvulnerable() then
      --return
    --end

    -- Lifesteal should not work while dead
    if not attacker:IsAlive() then
      return
    end

    -- Check damage if 0 or negative
    if damage <= 0 then
      return
    end

    -- Check procRecords
    if not self.procRecords[event.record] then
      return
    end

    self.procRecords[event.record] = nil

    -- Check if ability/item exists (not in inventory)
    if not spell or spell:IsNull() then
      return
    end

    local lifesteal_percent = spell:GetSpecialValueFor('lifesteal_percent')
    -- Active lifesteal only from 1 Vampire Fang -> prevent 1 active Vampire Fang activating other vampire fangs, passive lifesteal can stack
    if parent:HasModifier("modifier_item_vampire_active") and self:IsFirstItemInInventory() then
      lifesteal_percent = spell:GetSpecialValueFor('active_lifesteal_percent')
    end

    local ufResult = UnitFilter(
      damaged_unit,
      DOTA_UNIT_TARGET_TEAM_ENEMY,
      bit.bor(DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_HERO),
      bit.bor(DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, DOTA_UNIT_TARGET_FLAG_DEAD),
      parent:GetTeamNumber()
    )

    if ufResult == UF_SUCCESS and event.damage_category == DOTA_DAMAGE_CATEGORY_ATTACK then
      if dmg_type == DAMAGE_TYPE_PHYSICAL then
        -- Vampire Fang intentionally does not have creep penalty
        NormalLifestealOAA(attacker, dmg_type, dmg_flags, spell, lifesteal_percent, damaged_unit, damage, 0)
      else
        -- Vampire Fang lifesteal should work for magical attacks
        SpellLifestealOAA(attacker, dmg_type, dmg_flags, spell, lifesteal_percent, damaged_unit, damage, 0)
      end

      if parent:HasModifier( "modifier_item_vampire_active" ) then
        ProjectileManager:CreateTrackingProjectile( {
          Target = parent,
          Source = damaged_unit,
          EffectName = "particles/items/vampire/vampire_projectile.vpcf",
          iMoveSpeed = 600,
          vSourceLoc = damaged_unit:GetOrigin(),
          bDodgeable = false,
          bProvidesVision = false,
        } )
      end
    end
  end
end

--------------------------------------------------------------------------------

modifier_item_vampire_active = class(ModifierBaseClass)

function modifier_item_vampire_active:IsHidden()
  return false
end

function modifier_item_vampire_active:IsDebuff()
  return false
end

-- this doesn't do anything since it's an aura, and auras are undispellable no matter what you set here
function modifier_item_vampire_active:IsPurgable()
  return false
end

function modifier_item_vampire_active:IsAura()
  return self:GetStackCount() == 0
end

function modifier_item_vampire_active:GetModifierAura()
  return "modifier_item_vampire_active_detect_life_effect"
end

function modifier_item_vampire_active:GetAuraRadius()
  -- Check if it's day time
  if math.abs(self:GetStackCount()) == 1 then
    return 1
  else
    local ability = self:GetAbility()
    if ability and not ability:IsNull() then
      return ability:GetSpecialValueFor("night_thirst_radius")
    else
      return 1200
    end
  end
end

function modifier_item_vampire_active:GetAuraSearchTeam()
  return DOTA_UNIT_TARGET_TEAM_ENEMY
end

function modifier_item_vampire_active:GetAuraSearchType()
  return bit.bor(DOTA_UNIT_TARGET_HERO, DOTA_UNIT_TARGET_BASIC)
end

function modifier_item_vampire_active:OnCreated()
  if IsServer() then
    local parent = self:GetParent()
    local ability = self:GetAbility()
    local interval = 1/4
    if ability and not ability:IsNull() then
      interval = 1 / ability:GetSpecialValueFor("ticks_per_second")
    end
    self:StartIntervalThink(interval)

    if self.particle == nil then
      self.particle = ParticleManager:CreateParticle( "particles/items/vampire/vampire.vpcf", PATTACH_ABSORIGIN_FOLLOW, parent )
    end

    if not GameRules:IsDaytime() then
      self:SetStackCount(0)
    else
      self:SetStackCount(-1)
    end
  end
end

function modifier_item_vampire_active:OnRefresh()
  if IsServer() then

    if self.particle then
      ParticleManager:DestroyParticle(self.particle, true)
      ParticleManager:ReleaseParticleIndex(self.particle)
      self.particle = nil
    end

    local parent = self:GetParent()

    if self.particle == nil then
      self.particle = ParticleManager:CreateParticle( "particles/items/vampire/vampire.vpcf", PATTACH_ABSORIGIN_FOLLOW, parent )
    end
  end
end

function modifier_item_vampire_active:OnDestroy()
  if IsServer() and self.particle then
    ParticleManager:DestroyParticle(self.particle, false)
    ParticleManager:ReleaseParticleIndex(self.particle)
    self.particle = nil
  end
end

function modifier_item_vampire_active:OnIntervalThink()
  if IsServer() then
    -- Don't do self damage during the night
    if not GameRules:IsDaytime() then
      self:SetStackCount(0)
      return
    else
      self:SetStackCount(-1)
    end
    local parent = self:GetParent()
    local spell = self:GetAbility()
    if not spell or spell:IsNull() then
      if not self:IsNull() then
        self:StartIntervalThink(-1)
        self:Destroy()
      end
      return
    end

    local damage = parent:GetHealth() * spell:GetSpecialValueFor('damage_per_second_pct') / 100
    damage = damage / spell:GetSpecialValueFor('ticks_per_second')

    local damageTable = {
      victim = parent,
      attacker = parent,
      damage = damage,
      damage_type = DAMAGE_TYPE_PURE,
      damage_flags = bit.bor(DOTA_DAMAGE_FLAG_HPLOSS, DOTA_DAMAGE_FLAG_NO_DAMAGE_MULTIPLIERS, DOTA_DAMAGE_FLAG_REFLECTION, DOTA_DAMAGE_FLAG_NO_SPELL_AMPLIFICATION, DOTA_DAMAGE_FLAG_NO_SPELL_LIFESTEAL, DOTA_DAMAGE_FLAG_NON_LETHAL),
      ability = spell,
    }

    ApplyDamage( damageTable )
  end
end

function modifier_item_vampire_active:DeclareFunctions()
  return {
    MODIFIER_PROPERTY_PREATTACK_BONUS_DAMAGE,
    --MODIFIER_EVENT_ON_TAKEDAMAGE, -- lifesteal handled in modifier_item_vampire
    --MODIFIER_EVENT_ON_ATTACK_LANDED, -- lifesteal handled in modifier_item_vampire
  }
end

function modifier_item_vampire_active:GetModifierPreAttack_BonusDamage()
  -- Check if it's day time
  if math.abs(self:GetStackCount()) == 1 then
    return 0
  else
    local ability = self:GetAbility()
    if ability and not ability:IsNull() then
      return ability:GetSpecialValueFor("night_bonus_damage")
    else
      return 50
    end
  end
end

function modifier_item_vampire_active:GetTexture()
  return "custom/vampire_2_active"
end

---------------------------------------------------------------------------------------------------

modifier_item_vampire_active_detect_life_effect = class(ModifierBaseClass)

function modifier_item_vampire_active_detect_life_effect:IsHidden()
  return false
end

function modifier_item_vampire_active_detect_life_effect:IsDebuff()
  return true
end

function modifier_item_vampire_active_detect_life_effect:IsPurgable()
  return false
end

function modifier_item_vampire_active_detect_life_effect:DeclareFunctions()
	return {
		MODIFIER_PROPERTY_PROVIDES_FOW_POSITION,
	}
end

function modifier_item_vampire_active_detect_life_effect:GetModifierProvidesFOWVision()
	return 1
end

function modifier_item_vampire_active_detect_life_effect:CheckState()
  return {
    [MODIFIER_STATE_PROVIDES_VISION] = true,
  }
end

function modifier_item_vampire_active_detect_life_effect:GetTexture()
  return "custom/vampire_2_active"
end
