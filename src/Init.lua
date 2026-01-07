local CFG = {
  enabled = true,
  window  = 1.00,          -- anti-spam window for init (seconds)
  target  = "target",      -- required by template (not used)

  -- Nameplates (Retail-style API) -> enemy count + GUID->unit mapping
  np_enabled         = true,
  np_require_combat  = false,
  np_cleanup_throttle= 0.50,
  np_prune_max_age   = 10.0,
  np_rescan_on_init  = true,
  np_max_nameplates  = 40,

  -- Hybrid enemy count behavior
  enemycount_mode        = "max",  -- "max" | "nameplate" | "cleu" | "sum"
  override_getenemycount = true,   -- overrides _G.GetEnemyCount(win) to hybrid

  -- GUID helpers
  max_boss_units = 4,

  -- Cooldown duration API (GetSpellCooldownDuration)
  override_cd_helpers = true,      -- overrides _G.IsSpellReady + _G.cdRemains (ID-aware + duration fix)
  allow_while_casting = true,      -- allow init while casting/channeling
}

local SPELL = {
  name = "UHC Rebuffed Patch Helpers",
  id   = 0,
}
SPELL.key = (_G.UHC_SpellKey and _G.UHC_SpellKey(SPELL.name, SPELL.name)) or SPELL.name

local unit = CFG.target

-- Engine gate
if not UHC then return false end

-- Pause gate
if ShouldPauseRotation and ShouldPauseRotation() then return false end

if not CFG.enabled then return false end

-- Mid-cast/channel gate (configurable for this helper)
if not CFG.allow_while_casting then
  if (UnitCastingInfo and UnitCastingInfo("player")) or (UnitChannelInfo and UnitChannelInfo("player")) then
    return false
  end
end

-- Queue/anti-spam gate (always)
if UHC.RecentlyCastKey and UHC.RecentlyCastKey(SPELL.key, "player", CFG.window) then return false end

-- Install once
if _G.UHC_RebuffedPatch_Installed then return false end

local GetTime = GetTime
local function now() return GetTime() end
local function wipeSafe(t)
  if not t then return end
  if wipe then return wipe(t) end
  for k in pairs(t) do t[k] = nil end
end

-- =========================================================
-- 1) Nameplates: cache + enemy count + guid->unit
-- =========================================================
UHC.NP = UHC.NP or {}
local NP = UHC.NP
NP.enemyTS      = NP.enemyTS      or {} -- [guid] = lastSeen
NP.tokenByGUID  = NP.tokenByGUID  or {} -- [guid] = unitToken (nameplateX)
NP.guidByToken  = NP.guidByToken  or {} -- [unitToken] = guid
NP._lastCleanup = NP._lastCleanup or 0
NP._enabled     = (NP._enabled ~= false)

function UHC.NP_UpdateUnit(u)
  if not (CFG.np_enabled and NP._enabled) then return end
  if not u or not UnitExists(u) then return end
  local g = UnitGUID and UnitGUID(u) or nil
  if not g then return end

  NP.tokenByGUID[g] = u
  NP.guidByToken[u] = g

  local isEnemy = (UnitCanAttack and UnitCanAttack("player", u)) and (not UnitIsDeadOrGhost(u))
  if isEnemy then
    NP.enemyTS[g] = now()
  else
    NP.enemyTS[g] = nil
  end
end

function UHC.NP_RemoveUnit(u)
  if not u then return end
  local g = NP.guidByToken[u]
  if g then
    if NP.tokenByGUID[g] == u then NP.tokenByGUID[g] = nil end
    NP.enemyTS[g] = nil
  end
  NP.guidByToken[u] = nil
end

function UHC.NP_Rescan()
  if not (CFG.np_enabled and NP._enabled) then return end

  -- Prefer C_NamePlate list when available; fall back to nameplate1..N tokens.
  if C_NamePlate and C_NamePlate.GetNamePlates then
    local plates = C_NamePlate.GetNamePlates()
    if plates then
      for i = 1, #plates do
        local p = plates[i]
        local tok = p and (p.namePlateUnitToken or p.unitToken) or nil
        if tok then UHC.NP_UpdateUnit(tok) end
      end
      return
    end
  end

  for i = 1, CFG.np_max_nameplates do
    local tok = "nameplate" .. tostring(i)
    if UnitExists(tok) then
      UHC.NP_UpdateUnit(tok)
    end
  end
end

function UHC.NP_EnemyCount(requireCombat)
  if not (CFG.np_enabled and NP._enabled) then return 0 end

  local t = now()
  if (t - (NP._lastCleanup or 0)) >= (CFG.np_cleanup_throttle or 0.50) then
    for g, ts in pairs(NP.enemyTS) do
      if (t - (ts or 0)) > (CFG.np_prune_max_age or 10.0) then
        NP.enemyTS[g] = nil
        NP.tokenByGUID[g] = nil
      else
        local tok = NP.tokenByGUID[g]
        if (not tok) or (not UnitExists(tok)) then
          NP.enemyTS[g] = nil
          NP.tokenByGUID[g] = nil
        end
      end
    end
    NP._lastCleanup = t
  end

  local c = 0
  for g in pairs(NP.enemyTS) do
    local tok = NP.tokenByGUID[g]
    if tok and UnitExists(tok) and (not UnitIsDeadOrGhost(tok)) and (UnitCanAttack and UnitCanAttack("player", tok)) then
      if requireCombat and not (UnitAffectingCombat and UnitAffectingCombat(tok)) then
        -- skip
      else
        c = c + 1
      end
    end
  end
  return c
end

-- Init nameplate events once
if CFG.np_enabled and NP._enabled and (not NP._frame) and CreateFrame then
  local f = CreateFrame("Frame")
  f:RegisterEvent("NAME_PLATE_UNIT_ADDED")
  f:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
  f:RegisterEvent("NAME_PLATE_OWNER_CHANGED")
  f:RegisterEvent("PLAYER_REGEN_ENABLED")
  f:SetScript("OnEvent", function(_, ev, arg1)
    if ev == "NAME_PLATE_UNIT_ADDED" or ev == "NAME_PLATE_OWNER_CHANGED" then
      UHC.NP_UpdateUnit(arg1)
    elseif ev == "NAME_PLATE_UNIT_REMOVED" then
      UHC.NP_RemoveUnit(arg1)
    elseif ev == "PLAYER_REGEN_ENABLED" then
      wipeSafe(NP.enemyTS); wipeSafe(NP.tokenByGUID); wipeSafe(NP.guidByToken)
      NP._lastCleanup = 0
    end
  end)
  NP._frame = f

  if CFG.np_rescan_on_init then
    UHC.NP_Rescan()
  end
end

-- =========================================================
-- 2) GUID helpers: unit token resolution + control/owner wrappers
-- =========================================================
function UHC.UnitFromGUID(guid)
  if not guid then return nil end

  if UnitTokenFromGUID then
    local u = UnitTokenFromGUID(guid)
    if u and UnitExists(u) then return u end
  end

  if C_NamePlate and C_NamePlate.GetNamePlateTokenByGUID then
    local u = C_NamePlate.GetNamePlateTokenByGUID(guid)
    if u and UnitExists(u) then return u end
  end

  local u = NP and NP.tokenByGUID and NP.tokenByGUID[guid] or nil
  if u and UnitExists(u) then return u end

  if UnitExists("target") and UnitGUID("target") == guid then return "target" end
  if UnitExists("focus") and UnitGUID("focus") == guid then return "focus" end
  if UnitExists("mouseover") and UnitGUID("mouseover") == guid then return "mouseover" end

  for i = 1, CFG.max_boss_units do
    local b = "boss" .. tostring(i)
    if UnitExists(b) and UnitGUID(b) == guid then return b end
  end

  return nil
end

function UHC.UnitOwnerSafe(u)       return (UnitOwner and u and UnitExists(u)) and UnitOwner(u) or nil end
function UHC.UnitIsControlledSafe(u) return (UnitIsControlled and u and UnitExists(u)) and (UnitIsControlled(u) and true or false) or false end
function UHC.UnitIsDisarmedSafe(u)   return (UnitIsDisarmed and u and UnitExists(u)) and (UnitIsDisarmed(u) and true or false) or false end
function UHC.UnitIsSilencedSafe(u)   return (UnitIsSilenced and u and UnitExists(u)) and (UnitIsSilenced(u) and true or false) or false end

-- =========================================================
-- 1) + 2) Hybrid enemy count (CLEU tracker + nameplates)
-- =========================================================
function UHC.GetEnemyCountHybrid(windowSec, requireCombat)
  local cleu = 0
  local orig = UHC._OrigGetEnemyCount
  if orig and orig ~= UHC.GetEnemyCountHybrid then
    cleu = tonumber(orig(windowSec) or 0) or 0
  elseif _G.GetEnemyCount and _G.GetEnemyCount ~= UHC.GetEnemyCountHybrid then
    cleu = tonumber(_G.GetEnemyCount(windowSec) or 0) or 0
  end

  local npCount = UHC.NP_EnemyCount(requireCombat or CFG.np_require_combat) or 0

  local mode = CFG.enemycount_mode
  if mode == "nameplate" then return npCount end
  if mode == "cleu" then return cleu end
  if mode == "sum" then return (cleu + npCount) end
  return math.max(cleu, npCount)
end

if CFG.override_getenemycount and _G.GetEnemyCount and _G.GetEnemyCount ~= UHC.GetEnemyCountHybrid then
  UHC._OrigGetEnemyCount = UHC._OrigGetEnemyCount or _G.GetEnemyCount
  _G.GetEnemyCount = function(windowSec) return UHC.GetEnemyCountHybrid(windowSec) end
end

-- =========================================================
-- 3) Cooldown duration helper + optional overrides
-- =========================================================
function UHC.GetSpellCooldownDurationSafe(spellId)
  if type(spellId) == "number" and GetSpellCooldownDuration then
    local d = GetSpellCooldownDuration(spellId)
    if type(d) == "number" then return d end
  end
  local _, d = GetSpellCooldown(spellId)
  return tonumber(d or 0) or 0
end

if CFG.override_cd_helpers and (not _G.UHC_RebuffedPatch_CooldownsPatched) then
  _G.UHC_RebuffedPatch_CooldownsPatched = true
  UHC._Orig_IsSpellReady = UHC._Orig_IsSpellReady or _G.IsSpellReady
  UHC._Orig_cdRemains    = UHC._Orig_cdRemains    or _G.cdRemains

  _G.IsSpellReady = function(spell)
    local pqr = (UHC.PQRSpellAvailable and UHC.PQRSpellAvailable(spell)) or nil
    if pqr ~= nil then return pqr end

    local start, duration, enabled

    if type(spell) == "number" then
      start, duration, enabled = GetSpellCooldown(spell)
      local d2 = (GetSpellCooldownDuration and GetSpellCooldownDuration(spell)) or nil
      if type(d2) == "number" and d2 > 0 then duration = d2 end
    else
      local name = (UHC.SpellName and UHC.SpellName(spell)) or spell
      if not name then return false end
      start, duration, enabled = GetSpellCooldown(name)
    end

    if enabled == 0 then return false end
    if not start or start == 0 then return true end
    return (start + (tonumber(duration or 0) or 0) - now()) <= 0
  end

  _G.cdRemains = function(spell)
    local start, duration, enabled

    if type(spell) == "number" then
      start, duration, enabled = GetSpellCooldown(spell)
      local d2 = (GetSpellCooldownDuration and GetSpellCooldownDuration(spell)) or nil
      if type(d2) == "number" and d2 > 0 then duration = d2 end
    else
      local name = (UHC.SpellName and UHC.SpellName(spell)) or spell
      if not name then return 0 end
      start, duration, enabled = GetSpellCooldown(name)
    end

    if not start or enabled == 0 or start == 0 then return 0 end
    return math.max(0, (start + (tonumber(duration or 0) or 0)) - now())
  end
end

-- Mark init (anti-spam system)
if UHC.MarkCastKey then UHC.MarkCastKey(SPELL.key, "player") end
_G.UHC_RebuffedPatch_Installed = true
return true