LinkLuaModifier("modifier_item_blood_sword_lifesteal", "items/neutral/blood_sword.lua", LUA_MODIFIER_MOTION_NONE)

item_blood_sword = class(ItemBaseClass)

--function item_blood_sword:GetCastRange(location, target)
  --return self:GetCaster():GetAttackRange()
--end

function item_blood_sword:OnSpellStart()
  local caster = self:GetCaster()
  local target = self:GetCursorTarget()

  -- Add a lifesteal buff before the instant attack
  caster:AddNewModifier(caster, self, "modifier_item_blood_sword_lifesteal", {})

  -- Instant attack
  caster:PerformAttack(target, true, true, true, false, false, false, true)

  -- Particle
  local particle = ParticleManager:CreateParticle("particles/items3_fx/iron_talon_active.vpcf", PATTACH_ABSORIGIN, target)
  ParticleManager:SetParticleControl(particle, 1, target:GetAbsOrigin())
  ParticleManager:ReleaseParticleIndex(particle)

  -- Sound
  caster:EmitSound("DOTA_Item.IronTalon.Activate")
end

---------------------------------------------------------------------------------------------------

modifier_item_blood_sword_lifesteal = class(ModifierBaseClass)

function modifier_item_blood_sword_lifesteal:IsHidden()
  return true
end

function modifier_item_blood_sword_lifesteal:IsDebuff()
  return false
end

function modifier_item_blood_sword_lifesteal:IsPurgable()
  return false
end

function modifier_item_blood_sword_lifesteal:DeclareFunctions()
  return {
    MODIFIER_EVENT_ON_TAKEDAMAGE,
  }
end

if IsServer() then
  function modifier_item_blood_sword_lifesteal:OnTakeDamage(event)
    local parent = self:GetParent()
    local ability = self:GetAbility()

    local attacker = event.attacker
    local damage = event.damage
    local damaged_unit = event.unit
    local dmg_category = event.damage_category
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
      self:Destroy()
      return
    end

    -- Check if damage is caused by an attack - this is checked here on purpose
    if dmg_category ~= DOTA_DAMAGE_CATEGORY_ATTACK then
      return
    end

    -- Lifesteal should not work for pure damage - this is checked here on purpose
    if dmg_type == DAMAGE_TYPE_PURE then
      return
    end

    -- Check damage if 0 or negative
    if damage <= 0 then
      self:Destroy()
      return
    end

    -- Check if ability/item exists (not in inventory)
    if not ability or ability:IsNull() then
      self:Destroy()
      return
    end

    local ufResult = UnitFilter(
      damaged_unit,
      DOTA_UNIT_TARGET_TEAM_ENEMY, -- Reminder: DOTA_UNIT_TARGET_TEAM_BOTH bugs it out with certain flags
      bit.bor(DOTA_UNIT_TARGET_BASIC, DOTA_UNIT_TARGET_HERO),
      bit.bor(DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, DOTA_UNIT_TARGET_FLAG_DEAD),
      parent:GetTeamNumber()
    )

    if ufResult == UF_SUCCESS then
      if dmg_type == DAMAGE_TYPE_PHYSICAL then
        NormalLifestealOAA(attacker, dmg_type, dmg_flags, ability, ability:GetSpecialValueFor("active_lifesteal_percent"), damaged_unit, damage, 40)
      else
        -- Blood Sword lifesteal should work for magical attacks
        SpellLifestealOAA(attacker, dmg_type, dmg_flags, ability, ability:GetSpecialValueFor("active_lifesteal_percent"), damaged_unit, damage, 80)
      end
    end

    self:Destroy()
  end
end
