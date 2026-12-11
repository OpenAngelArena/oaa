-- Hyper Lifesteal

modifier_any_damage_lifesteal_oaa = class(ModifierBaseClass)

function modifier_any_damage_lifesteal_oaa:IsHidden()
  return false
end

function modifier_any_damage_lifesteal_oaa:IsDebuff()
  return false
end

function modifier_any_damage_lifesteal_oaa:IsPurgable()
  return false
end

function modifier_any_damage_lifesteal_oaa:RemoveOnDeath()
  local parent = self:GetParent()
  if parent:IsRealHero() and not parent:IsOAABoss() then
    return false
  end
  return true
end

function modifier_any_damage_lifesteal_oaa:DeclareFunctions()
  return {
    MODIFIER_EVENT_ON_TAKEDAMAGE,
  }
end

function modifier_any_damage_lifesteal_oaa:OnCreated(kv)
  self.hero_lifesteal = 75
  self.global = kv.isGlobal == 1

  if not self.global and IsServer() then
    local global_option = OAAOptions.settings.GLOBAL_MODS
    local global_mod = OAAOptions.global_mod
    if global_mod == false and global_option == "GM01" then
      print("modifier_any_damage_lifesteal_oaa - Don't create multiple modifiers if there is a global one")
      self:Destroy()
    end
  end
end

modifier_any_damage_lifesteal_oaa.OnRefresh = modifier_any_damage_lifesteal_oaa.OnCreated

if IsServer() then
  function modifier_any_damage_lifesteal_oaa:OnTakeDamage(event)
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
    if not self.global then
      if attacker ~= parent then
        return
      end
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

    -- Buildings and wards can't lifesteal and spell lifesteal
    if attacker:IsTower() or attacker:IsBarracks() or attacker:IsBuilding() or attacker:IsOther() then
      return
    end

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
      SpellLifestealOAA(attacker, dmg_type, dmg_flags, nil, self.hero_lifesteal, damaged_unit, damage, 80)
    elseif lifesteal_bool then
      NormalLifestealOAA(attacker, dmg_type, dmg_flags, nil, self.hero_lifesteal, damaged_unit, damage, 40)
    end
  end
end

function modifier_any_damage_lifesteal_oaa:GetTexture()
  return "item_vampire_fangs"
end
