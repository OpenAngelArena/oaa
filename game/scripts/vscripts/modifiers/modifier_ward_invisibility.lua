
modifier_ward_invisibility = class(ModifierBaseClass)

function modifier_ward_invisibility:OnCreated(keys)
  self.isInvis = true
  self.id = DoUniqueString("ward_")
  self.isFindable = not keys.invisible
end

function modifier_ward_invisibility:OnRefresh(keys)
  self.isInvis = true
  self.id = DoUniqueString("ward_")
  self.isFindable = not keys.invisible
end

function modifier_ward_invisibility:CheckState()
  return {
    [MODIFIER_STATE_INVISIBLE] = self.isInvis,
    [MODIFIER_STATE_NO_UNIT_COLLISION] = true,
  }
end

function modifier_ward_invisibility:IsHidden()
  return true
end

--------------------------------------------------------------------------
-- aura stuff

function modifier_ward_invisibility:IsAura()
  return self.isFindable
end

function modifier_ward_invisibility:GetAuraSearchType()
  return DOTA_UNIT_TARGET_HERO
end

function modifier_ward_invisibility:GetAuraSearchTeam()
  return DOTA_UNIT_TARGET_TEAM_ENEMY
end

function modifier_ward_invisibility:GetAuraSearchFlags()
  return bit.bor(DOTA_UNIT_TARGET_FLAG_MAGIC_IMMUNE_ENEMIES, DOTA_UNIT_TARGET_FLAG_INVULNERABLE, DOTA_UNIT_TARGET_FLAG_OUT_OF_WORLD, DOTA_UNIT_TARGET_FLAG_PLAYER_CONTROLLED)
end

function modifier_ward_invisibility:GetAuraRadius()
  return POOP_WARD_RADIUS
end

function modifier_ward_invisibility:GetModifierAura()
  return "modifier_ward_invisibility_enemy"
end

function modifier_ward_invisibility:GetAuraEntityReject(entity)
  if entity:IsOAABoss() then
    return true
  end

  -- Reveal the ward every time an enemy walks into range
  self.isInvis = false

  Timers:RemoveTimer(self.id)
  Timers:CreateTimer(self.id, {
    endTime = 3,
    callback = function()
      -- Hide the ward
      self.isInvis = true
    end
  })

  return false
end

function modifier_ward_invisibility:DeclareFunctions()
  return {
    MODIFIER_PROPERTY_ABSOLUTE_NO_DAMAGE_PHYSICAL,
    MODIFIER_PROPERTY_ABSOLUTE_NO_DAMAGE_MAGICAL,
    MODIFIER_PROPERTY_ABSOLUTE_NO_DAMAGE_PURE,
    MODIFIER_PROPERTY_HEALTHBAR_PIPS,
    MODIFIER_EVENT_ON_ATTACK_LANDED,
  }
end

function modifier_ward_invisibility:GetAbsoluteNoDamagePhysical()
  return 1
end

function modifier_ward_invisibility:GetAbsoluteNoDamageMagical()
  return 1
end

function modifier_ward_invisibility:GetAbsoluteNoDamagePure()
  return 1
end

function modifier_ward_invisibility:GetModifierHealthBarPips()
  return 1
end

if IsServer() then
  function modifier_ward_invisibility:OnAttackLanded(event)
    local parent = self:GetParent()
    local attacker = event.attacker
    local target = event.target

    -- Check if attacker exists
    if not attacker or attacker:IsNull() then
      return
    end

    -- Check if attacked unit exists
    if not target or target:IsNull() then
      return
    end

    -- Check if attacked unit is the parent
    if target ~= parent then
      return
    end

    local ward_hp = parent:GetMaxHealth()
    local ward_pips = 1
    local damage_dealt = math.ceil(ward_hp/ward_pips)
    if not attacker:IsRealHero() then
      damage_dealt = math.floor(damage_dealt / 4)
    end

    -- To prevent dead staying in memory (preventing SetHealth(0) or SetHealth(-value) )
    if parent:GetHealth() - damage_dealt <= 0 then
      if attacker:GetTeamNumber() == DOTA_TEAM_NEUTRALS then
        parent:ForceKillOAA(false)
      else
        parent:Kill(ability, attacker)
      end
    else
      parent:SetHealth(parent:GetHealth() - damage_dealt)
    end
  end
end

---------------------------------------------------------------------------------------------------

modifier_ward_invisibility_enemy = class(ModifierBaseClass)

function modifier_ward_invisibility_enemy:IsHidden()
  return true
end
