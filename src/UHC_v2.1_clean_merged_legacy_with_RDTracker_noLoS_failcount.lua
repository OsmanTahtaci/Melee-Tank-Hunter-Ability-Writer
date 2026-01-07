-- =========================================================
-- Ultimate Combat Core v2.1 (WotLK 3.3.5 / PQR)
-- Clean edition: namespaced, cached, configurable, load-once safe.
-- EN client defaults.
--
-- Drop-in replacement for: "Ultimate Combat Core v2.lua"
-- =========================================================

-- =========================================================
-- MODULE + CONFIG
-- =========================================================
UHC = _G.UHC or {}
_G.UHC = UHC

UHC.cfg = UHC.cfg or {}
local cfg = UHC.cfg

local function cfgDefault(k, v)
  if cfg[k] == nil then cfg[k] = v end
end

-- =========================
-- KNOBS (tweak here)
-- =========================
-- Enemy tracker
cfgDefault("ENEMY_ACTIVE_WINDOW",      2)     -- sec: counts as active
cfgDefault("ENEMY_MAX_AGE",           10)     -- sec: cleanup
cfgDefault("ENEMY_CLEANUP_THROTTLE",   0.25)  -- sec: cleanup frequency

-- Righteous Defense CLEU tracker (Smart Taunt helper)
cfgDefault("RD_ACTIVE_WINDOW",        2.5)   -- sec: victim considered "currently attacked"
cfgDefault("RD_MAX_AGE",              8.0)   -- sec: hard prune age
cfgDefault("RD_CLEANUP_THROTTLE",     0.25)  -- sec: cleanup frequency
cfgDefault("RD_TRACK_CASTS",          true)  -- track hostile cast start/success on group
cfgDefault("RD_TRACK_AURA_DEBUFFS",   true)  -- track hostile debuff applied/refresh on group

-- GCD
cfgDefault("GCD_SPELLID", 61304)

-- Queue gate (anti-spam / prequeue)
cfgDefault("HARD_STOP_WHILE_CHANNELING", true)
cfgDefault("ENABLE_QUEUE_GATE",          true)
cfgDefault("CAST_QUEUE_AT",              0.15)  -- if cast remaining > this => block
cfgDefault("ENABLE_GCD_GATE",            true)

-- Whether THIS core ability blocks the rotation when queue gate is active
cfgDefault("QUEUE_GATE_BLOCKS_ROTATION", true)

-- Latency-aware GCD queue window
cfgDefault("USE_LATENCY_AWARE_GCD",    true)
cfgDefault("GCD_QUEUE_AT_STATIC",      0.15)
cfgDefault("GCD_QUEUE_LATENCY_OFFSET", 0.05)
cfgDefault("GCD_QUEUE_MIN",            0.10)
cfgDefault("GCD_QUEUE_MAX",            0.20)

-- Failure blacklist (attempt-based per spell+target)
cfgDefault("FAIL_ATTEMPTS_TO_BLACKLIST", 5)
cfgDefault("FAIL_ATTEMPT_RESET_SEC", 2.00)
cfgDefault("FAIL_BLACKLIST_SEC", 2.50)

-- Aura cache (perf)
cfgDefault("AURA_CACHE_TTL",         0.10)
cfgDefault("AURA_CACHE_CLEANUP",     2.00)
cfgDefault("AURA_CACHE_PRUNE_MULT",  4)

-- Tap-denied filter (optional)
cfgDefault("CHECK_TAP_DENIED", false)

-- Generic throttles / windows
cfgDefault("TRYUSE_DEFAULT_THROTTLE",  0.10)
cfgDefault("TRINKET_DEFAULT_THROTTLE", 0.10)
cfgDefault("ANTISPAM_DEFAULT_WINDOW",  0.10)

-- Melee / interrupt
cfgDefault("MELEE_RANGE_SPELL_OVERRIDE", nil)
cfgDefault("INT_TIMELEFT",        0.45) -- interrupt when <= this left
cfgDefault("INT_MIN_CAST",        0.40) -- ignore micro casts
cfgDefault("INT_SPAM_WINDOW",     0.10) -- per target
cfgDefault("INT_GLOBAL_THROTTLE", 0.10) -- global

-- DoT helpers
cfgDefault("DOT_REFRESH_WINDOW",           3)
cfgDefault("SAFEDOT_EXPIRE_THRESHOLD",     3)
cfgDefault("SAFEDOT_CAST_DELAY",           1.5)
cfgDefault("SAFEDOT_ALLOW_MOVING_DEFAULT", true)

-- Pause / safety
cfgDefault("PAUSE_ON_SHIFT",          true)
cfgDefault("PAUSE_CHECK_DEAD",        true)
cfgDefault("PAUSE_CHECK_VEHICLE",     true)
cfgDefault("PAUSE_CHECK_MOUNTED",     true)
cfgDefault("PAUSE_CHECK_TARGETING",   true)
cfgDefault("PAUSE_CHECK_PAUSEBUFF",   true)
cfgDefault("PAUSE_BUFF_TTL",          0.20) -- throttle for HasPauseBuff()
cfgDefault("PAUSE_CHECK_FEIGN_DEATH", true)

cfgDefault("FEIGN_DEATH_NAME", "Feign Death")
cfgDefault("PAUSE_FD_CLEAR_TARGET", true)
cfgDefault("PAUSE_FD_PET_FOLLOW",   true)

if cfg.PAUSE_BUFF_KEYS == nil then
  cfg.PAUSE_BUFF_KEYS = {"Drink","Food","Conjured","Refreshing","Eating","Drinking"}
end

-- Target filters (CC/Immune)
cfgDefault("INVALID_ENEMY_BLOCK_TOTEMS", true)
cfgDefault("INVALID_ENEMY_BLOCK_CC",     true)
cfgDefault("INVALID_ENEMY_BLOCK_IMMUNE", true)

-- Tank detection
cfgDefault("TANK_THREAT_MIN", 3)

-- CC & immune lists
if cfg.CC_IDS == nil then
  cfg.CC_IDS = {
    [118]=true, [3355]=true, [19386]=true, [6770]=true, [2094]=true,
    [51514]=true, [20066]=true, [710]=true, [5782]=true, [6358]=true,
    [8122]=true, [5484]=true, [339]=true, [2637]=true, [33786]=true,
    [47481]=true,
  }
end

if cfg.CC_NAMES == nil then
  cfg.CC_NAMES = {
    "Freezing Trap","Gouge","Sap","Polymorph","Blind","Hex","Banish","Repentance",
    "Fear","Howl of Terror","Seduction","Cyclone","Hibernate","Entangling Roots"
  }
end

if cfg.IMMUNE_BUFFS == nil then
  cfg.IMMUNE_BUFFS = {
    ["Divine Shield"]=true, ["Ice Block"]=true, ["Deterrence"]=true,
    ["Hand of Protection"]=true, ["Blessing of Protection"]=true,
    ["Cyclone"]=true, ["Dispersion"]=true
  }
end


-- TimeToDie (EMA)
cfgDefault("TTD_SAMPLE_WINDOW", 6.0)
cfgDefault("TTD_MIN_SAMPLES",   3)
cfgDefault("TTD_MIN_LOSS_FRAC", 0.01)
cfgDefault("TTD_MAX_RETURN",    999)
cfgDefault("TTD_MIN_DT",        0.15)
cfgDefault("TTD_ALPHA_MIN",     0.15)
cfgDefault("TTD_ALPHA_MAX",     0.50)

-- =========================================================
-- LOAD-ONCE DEFINITIONS
-- =========================================================
if not _G.UltimateCombatCoreLoaded then
  _G.UltimateCombatCoreLoaded  = true
  _G.UltimateHunterCoreLoaded  = true -- backward compat

  -- -------------------------
  -- locals (perf + clarity)
  -- -------------------------
  local GetTime = GetTime
  local function now() return GetTime() end
  local function num(x) return tonumber(x or 0) or 0 end

  -- wipe fallback (some private servers)
  if not wipe then
    function wipe(t) for k in pairs(t) do t[k] = nil end return t end
  end

  -- =========================================================
  -- CACHES
  -- =========================================================
  UHC.Cache = UHC.Cache or {
    tick = 0,
    guid = {},
    check = {},
    aura = {},
    auraLastCleanup = 0,
  }

  function UHC.TickStart()
    UHC.Cache.tick = now()
    wipe(UHC.Cache.guid)
    if UHC.Cache.check then wipe(UHC.Cache.check) else UHC.Cache.check = {} end

    local t = UHC.Cache.tick
    local last = UHC.Cache.auraLastCleanup or 0
    if (t - last) >= (cfg.AURA_CACHE_CLEANUP or 2.0) then
      local ttl = (cfg.AURA_CACHE_TTL or 0.10) * (cfg.AURA_CACHE_PRUNE_MULT or 4)
      for k, v in pairs(UHC.Cache.aura) do
        if (not v.t) or ((t - v.t) > ttl) then
          UHC.Cache.aura[k] = nil
        end
      end
      UHC.Cache.auraLastCleanup = t
    end
  end

  function UHC.GUID(unit)
    unit = unit or "target"
    if not UnitExists(unit) then return nil end
    local g = UHC.Cache.guid[unit]
    if g ~= nil then return g end
    g = UnitGUID(unit)
    UHC.Cache.guid[unit] = g
    return g
  end

  -- =========================================================
  -- PQR integration (optional)
  -- =========================================================
  function UHC.PQRSpellAvailable(spell)
    if type(spell) == "number" and PQR_SpellAvailable then
      return PQR_SpellAvailable(spell) and true or false
    end
    return nil
  end


  function UHC.IsBlacklistedTick(unit, spellKey)
    unit = unit or "target"
    local g = UHC.GUID(unit)
    if not g then return false end

    UHC.Cache.check.bl = UHC.Cache.check.bl or {}
    local cacheKey = spellKey and (tostring(spellKey) .. "@" .. g) or g
    local v = UHC.Cache.check.bl[cacheKey]
    if v ~= nil then return v end

    if spellKey then
      v = (UHC.IsSpellBlacklisted and UHC.IsSpellBlacklisted(spellKey, g)) and true or false
    else
      v = UHC.IsBlacklisted(unit) and true or false -- legacy GUID blacklist
    end

    UHC.Cache.check.bl[cacheKey] = v
    return v
  end

  -- =========================================================
  -- Movement helpers
  -- =========================================================
  MovementStartTime = MovementStartTime or 0

  local function IsPlayerMoving_Fast()
    return (GetUnitSpeed and (GetUnitSpeed("player") or 0) or 0) > 0
  end

  function _G.IsPlayerMoving()
    return IsPlayerMoving_Fast()
  end

  function _G.GetMovementDuration()
    if IsPlayerMoving_Fast() then
      if MovementStartTime == 0 then MovementStartTime = now() end
      return now() - MovementStartTime
    end
    MovementStartTime = 0
    return 0
  end

  function UHC.IsMovingFor(seconds)
    seconds = seconds or 0

    -- Try PQR_IsMoving if available but crash-safe
    if PQR_IsMoving and not UHC._PQRIsMovingBroken then
      local ok, res = pcall(PQR_IsMoving, seconds)
      if ok then return res and true or false end
      UHC._PQRIsMovingBroken = true
    end

    if _G.GetMovementDuration then
      return _G.GetMovementDuration() >= seconds
    end

    if GetUnitSpeed then
      return (GetUnitSpeed("player") or 0) > 0
    end

    return false
  end

  -- =========================================================
  -- Unit helpers (namespaced) + minimal compat
  -- =========================================================
  function UHC.UnitExistsAlive(unit)
    unit = unit or "player"
    return UnitExists(unit) and (not UnitIsDeadOrGhost(unit))
  end

  function UHC.CanAssist(unit)
    unit = unit or "player"
    if not UnitExists(unit) or UnitIsDeadOrGhost(unit) then return false end
    if UnitIsConnected and not UnitIsConnected(unit) then return false end
    if UnitIsVisible and not UnitIsVisible(unit) then return false end
    return (UnitCanAssist and UnitCanAssist("player", unit)) or UnitIsFriend("player", unit)
  end

  if not _G.CanHeal then _G.CanHeal = UHC.CanAssist end

  function _G.CalculateHP(unit)
    unit = unit or "player"
    if not UnitExists(unit) then return 100 end
    local mx = num(UnitHealthMax(unit))
    if mx <= 0 then return 100 end
    return (num(UnitHealth(unit)) * 100) / mx
  end

  function _G.CalculateMana(unit)
    unit = unit or "player"
    if not UnitExists(unit) then return 100 end
    if UnitPowerType and UnitPowerType(unit) ~= 0 then return 100 end
    local mx = num(UnitManaMax(unit))
    if mx <= 0 then return 100 end
    return (num(UnitMana(unit)) * 100) / mx
  end

  function _G.inCombat(unit)
    unit = unit or "player"
    return UnitAffectingCombat(unit) and true or false
  end

  function UHC.IsBoss(unit)
    unit = unit or "target"
    if not UnitExists(unit) then return false end
    local lvl = UnitLevel(unit)
    if lvl and lvl == -1 then return true end
    local cls = UnitClassification and UnitClassification(unit) or nil
    return cls == "worldboss"
  end

  if not _G.IsBoss then
    function _G.IsBoss(unit) return UHC.IsBoss(unit) end
  end

  if not _G.IsCaster then
    function _G.IsCaster(unit)
      unit = unit or "target"
      if not UnitExists(unit) or UnitIsDeadOrGhost(unit) then return false end
      if UnitPowerType and UnitPowerType(unit) ~= 0 then return false end
      if UnitManaMax and (UnitManaMax(unit) or 0) <= 0 then return false end
      local _, cls = UnitClass(unit)
      if cls == "HUNTER" then return false end
      return true
    end
  end

  -- =========================================================
  -- Spell helpers + caches
  -- =========================================================
  function UHC.StripRank(spell)
    if not spell then return nil end
    return spell:match("^(.-)%s?%(Rank.*%)$") or spell
  end

  if not _G.StripRank then
    function _G.StripRank(spell) return UHC.StripRank(spell) end
  end

  -- =========================================================
  -- Legacy combat helpers (v1/v2 compatibility)
  -- =========================================================

  if not UHC.GetMeleeRangeSpell then
    local MELEE_SPELL_BY_CLASS = {
      WARRIOR     = "Heroic Strike",
      ROGUE       = "Sinister Strike",
      PALADIN     = "Crusader Strike",
      DRUID       = (GetSpellInfo and (GetSpellInfo(33878) or GetSpellInfo(48564))) or "Mangle (Bear)",
      SHAMAN      = "Stormstrike",
      DEATHKNIGHT = "Plague Strike",
      HUNTER      = "Raptor Strike",
    }

    function UHC.GetMeleeRangeSpell()
      if UHC._MeleeRangeSpell ~= nil then return UHC._MeleeRangeSpell end

      local override = cfg.MELEE_RANGE_SPELL_OVERRIDE
      if type(override) == "string" and override ~= "" then
        UHC._MeleeRangeSpell = override
        return override
      end

      local _, class = UnitClass("player")
      local s = class and MELEE_SPELL_BY_CLASS[class] or nil
      if s and _G.IsSpellLearned and _G.IsSpellLearned(s) then
        UHC._MeleeRangeSpell = s
        return s
      end

      local candidates = {"Attack", "Heroic Strike", "Sinister Strike", "Plague Strike"}
      for _, n in ipairs(candidates) do
        if _G.IsSpellLearned and _G.IsSpellLearned(n) then
          UHC._MeleeRangeSpell = n
          return n
        end
      end

      UHC._MeleeRangeSpell = false
      return false
    end
  end

  if not _G.MeleeInRange then
    function _G.MeleeInRange(unit)
      unit = unit or "target"
      if not UnitExists(unit) or UnitIsDeadOrGhost(unit) then return false end

      local ms = UHC.GetMeleeRangeSpell and UHC.GetMeleeRangeSpell() or nil
      if ms and IsSpellInRange and IsSpellInRange(ms, unit) == 1 then return true end

      if CheckInteractDistance then
        return CheckInteractDistance(unit, 3) == 1 -- ~9.9y
      end
      return false
    end
  end

  if not _G.IHaveAggro then
    function _G.IHaveAggro(unit)
      unit = unit or "target"
      if not UnitExists(unit) then return false end
      if not UnitThreatSituation then return false end
      local t = UnitThreatSituation("player", unit)
      return t and t >= 3
    end
  end

  if not _G.ShouldTaunt then
    function _G.ShouldTaunt(unit)
      unit = unit or "target"
      if not UnitExists(unit) or UnitIsDeadOrGhost(unit) then return false end
      if not UnitCanAttack("player", unit) then return false end
      if IsValidEnemy and not IsValidEnemy(unit, true) then return false end
      if _G.IHaveAggro and _G.IHaveAggro(unit) then return false end
      return _G.MeleeInRange and _G.MeleeInRange(unit) or false
    end
  end

  if not _G.PowerPct then
    function _G.PowerPct(unit, powerType)
      unit = unit or "player"
      if not UnitExists(unit) then return 0 end
      local pt = (powerType ~= nil) and powerType or (UnitPowerType and UnitPowerType(unit)) or 0
      local cur = (UnitPower and UnitPower(unit, pt)) or (pt == 0 and UnitMana(unit)) or 0
      local mx  = (UnitPowerMax and UnitPowerMax(unit, pt)) or (pt == 0 and UnitManaMax(unit)) or 0
      mx = tonumber(mx) or 0
      if mx <= 0 then return 0 end
      return (tonumber(cur) or 0) * 100 / mx
    end
  end


  local function SpellName(spell)
    if type(spell) == "number" then
      return (GetSpellInfo and GetSpellInfo(spell)) or tostring(spell)
    end
    return spell
  end
  UHC.SpellName = SpellName

  -- Learned spell cache
  UHC._LearnedCache = UHC._LearnedCache or {}

  local function UHC_ClearLearnedCache()
    wipe(UHC._LearnedCache)
    UHC._MeleeRangeSpell = nil
  end

  if not UHC._LearnedCacheFrame and CreateFrame then
    local f = CreateFrame("Frame")
    f:RegisterEvent("SPELLS_CHANGED")
    f:RegisterEvent("LEARNED_SPELL_IN_TAB")
    f:RegisterEvent("PLAYER_TALENT_UPDATE")
    f:SetScript("OnEvent", UHC_ClearLearnedCache)
    UHC._LearnedCacheFrame = f
  end

  function _G.IsSpellLearned(spell)
    local name = SpellName(spell)
    if not name or name == "" then return false end

    local c = UHC._LearnedCache[name]
    if c ~= nil then return c end

    for tab = 1, (GetNumSpellTabs and GetNumSpellTabs() or 0) do
      local _, _, offset, numSpells = GetSpellTabInfo(tab)
      for i = offset + 1, offset + numSpells do
        local n = GetSpellName(i, BOOKTYPE_SPELL)
        if n == name then
          UHC._LearnedCache[name] = true
          return true
        end
      end
    end

    UHC._LearnedCache[name] = false
    return false
  end

  function _G.GlobalCooldownRemains()
    local start, duration = GetSpellCooldown(cfg.GCD_SPELLID)
    if start and start > 0 and duration and duration > 0 then
      return math.max(0, start + duration - now())
    end
    return 0
  end

  function _G.IsSpellReady(spell)
    local pqr = UHC.PQRSpellAvailable(spell)
    if pqr ~= nil then return pqr end

    local name = SpellName(spell)
    if not name then return false end
    local start, duration, enabled = GetSpellCooldown(name)
    if enabled == 0 then return false end
    if not start or start == 0 then return true end
    return (start + duration - now()) <= 0
  end

  function _G.cdRemains(spell)
    local name = SpellName(spell)
    if not name then return 0 end
    local start, duration, enabled = GetSpellCooldown(name)
    if not start or enabled == 0 or start == 0 then return 0 end
    return math.max(0, (start + duration) - now())
  end

  function _G.rangeCheck(spell, unit)
    unit = unit or "target"
    if not UnitExists(unit) then return false end
    local name = SpellName(spell)
    if not name or not IsSpellInRange then return true end
    local r = IsSpellInRange(name, unit)
    if r == nil then return true end
    return r == 1
  end

  function UHC.IsUsable(spell)
    local name = SpellName(spell)
    if not name or not IsUsableSpell then return true end
    local usable, noMana = IsUsableSpell(name)
    if usable then return true end
    if noMana then return false end
    return false
  end

  function UHC.CastRemaining()
    if UnitCastingInfo then
      local _, _, _, s, e = UnitCastingInfo("player")
      s, e = num(s), num(e)
      if e > s and e > 0 then
        local r = (e/1000) - now()
        if r > 0 then return r end
      end
    end
    if UnitChannelInfo then
      local _, _, _, s, e = UnitChannelInfo("player")
      s, e = num(s), num(e)
      if e > s and e > 0 then
        local r = (e/1000) - now()
        if r > 0 then return r end
      end
    end
    return 0
  end

  function UHC.LatencySeconds(pad)
    pad = pad or 0
    if not GetNetStats then return pad end
    local _, _, home, world = GetNetStats()
    home  = tonumber(home or 0) or 0
    world = tonumber(world or 0) or 0
    local lag = math.max(home, world) / 1000
    return lag + pad
  end

  function UHC.GCDQueueWindow()
    if not cfg.USE_LATENCY_AWARE_GCD then
      return cfg.GCD_QUEUE_AT_STATIC or 0.15
    end
    local base = UHC.LatencySeconds(cfg.GCD_QUEUE_LATENCY_OFFSET or 0.05)
    local mn   = cfg.GCD_QUEUE_MIN or 0.10
    local mx   = cfg.GCD_QUEUE_MAX or 0.20
    if base < mn then base = mn end
    if base > mx then base = mx end
    return base
  end

  function UHC.QueueGate()
    if cfg.HARD_STOP_WHILE_CHANNELING and UnitChannelInfo and UnitChannelInfo("player") then
      return true
    end
    if not cfg.ENABLE_QUEUE_GATE then return false end

    local cr = UHC.CastRemaining()
    if cr > 0 and cr > (cfg.CAST_QUEUE_AT or 0.15) then
      return true
    end

    if cfg.ENABLE_GCD_GATE then
      local g = _G.GlobalCooldownRemains()
      local q = UHC.GCDQueueWindow()
      if g > 0 and g > q then
        return true
      end
    end

    return false
  end

-- =========================================================
-- Highest-rank cast name (spellbook scan cached)
-- FIX: default to casting base-name (no "(Rank X)") to avoid CastSpellByName rank-string failures.
-- Optional toggle: set cfg.CAST_USE_RANK_SUFFIX = true if you REALLY want rank suffix strings.
-- =========================================================
cfgDefault("CAST_USE_RANK_SUFFIX", false)

UHC._HighestRankCache = UHC._HighestRankCache or {}

local function _UHC_StripRankSafe(name)
  if not name then return nil end
  if UHC and UHC.StripRank then return UHC.StripRank(name) end
  if _G.StripRank then return _G.StripRank(name) end
  return name
end

local function UHC_ClearHighestRankCache()
  wipe(UHC._HighestRankCache)
end

if not UHC._HighestRankCacheFrame and CreateFrame then
  local f = CreateFrame("Frame")
  f:RegisterEvent("SPELLS_CHANGED")
  f:RegisterEvent("LEARNED_SPELL_IN_TAB")
  f:RegisterEvent("PLAYER_TALENT_UPDATE")
  f:SetScript("OnEvent", UHC_ClearHighestRankCache)
  UHC._HighestRankCacheFrame = f
end

function _G.UHC_HighestRankCastName(spell)
  if not spell or spell == "" then return spell end

  local want = _UHC_StripRankSafe((_G.SpellName and _G.SpellName(spell)) or (type(spell) == "string" and spell) or "")
  if not want or want == "" then return want end

  local cached = UHC._HighestRankCache[want]
  if cached ~= nil then return cached end

  -- If rank suffix casting is disabled, ALWAYS return base-name.
  if not (cfg and cfg.CAST_USE_RANK_SUFFIX) then
    UHC._HighestRankCache[want] = want
    return want
  end

  -- Rank suffix casting (optional)
  if not GetSpellName or not GetNumSpellTabs or not GetSpellTabInfo then
    UHC._HighestRankCache[want] = want
    return want
  end

  local bestName, bestRank
  for tab = 1, GetNumSpellTabs() do
    local _, _, offset, numSpells = GetSpellTabInfo(tab)
    for slot = offset + 1, offset + numSpells do
      local name, rank = GetSpellName(slot, BOOKTYPE_SPELL)
      if name and _UHC_StripRankSafe(name) == want then
        bestName, bestRank = name, rank
      end
    end
  end

  local castName
  if not bestName then
    castName = want
  elseif bestRank and bestRank ~= "" then
    -- Be robust if a server returns "(Rank X)" instead of "Rank X"
    if bestRank:match("^%s*%(") then
      castName = bestName .. " " .. bestRank
    else
      castName = bestName .. " (" .. bestRank .. ")"
    end
  else
    castName = bestName
  end

  UHC._HighestRankCache[want] = castName
  return castName
end

function _G.UHC_ResolveSpellNames(spell)
  local raw = (_G.SpellName and _G.SpellName(spell)) or (type(spell) == "string" and spell) or (type(spell) == "number" and GetSpellInfo and GetSpellInfo(spell)) or spell
  local base = _UHC_StripRankSafe(raw)

  -- If the caller explicitly provided a rank string, respect it as castName.
  if type(spell) == "string" and spell:find("%(Rank", 1, true) then
    return base, spell
  end

  -- Default: cast base-name (no rank suffix).
  if not (cfg and cfg.CAST_USE_RANK_SUFFIX) then
    return base, base
  end

  -- Optional: rank suffix castName (only when toggle is enabled).
  local castName = _G.UHC_HighestRankCastName(base)
  return base, castName
end


  -- =========================================================
  -- Aura helpers (cached)
  -- =========================================================
  local function AuraKey(unit, aura, isDebuff, mineOnly)
    return (unit or "") .. "|" .. tostring(aura) .. "|" .. (isDebuff and "D" or "B") .. (mineOnly and "M" or "A")
  end

  local function AuraScan(unit, aura, isDebuff, mineOnly)
    if not UnitExists(unit) or not aura then return false end

    -- spellID via UnitBuffID/UnitDebuffID if present
    if type(aura) == "number" then
      if isDebuff and UnitDebuffID then
        local name, _, _, count, auraType, duration, expires, caster, _, _, spellId =
          UnitDebuffID(unit, aura, mineOnly and "PLAYER" or nil)
        if name then return true, duration, expires, count, caster, spellId, auraType end
      elseif (not isDebuff) and UnitBuffID then
        local name, _, _, count, auraType, duration, expires, caster, _, _, spellId =
          UnitBuffID(unit, aura, mineOnly and "PLAYER" or nil)
        if name then return true, duration, expires, count, caster, spellId, auraType end
      end
      aura = SpellName(aura)
    end

    local want = UHC.StripRank(aura)
    local fn = isDebuff and UnitDebuff or UnitBuff
    for i = 1, 40 do
      local name, _, _, count, auraType, duration, expires, caster, _, _, spellId = fn(unit, i)
      if not name then break end
      if UHC.StripRank(name) == want and (not mineOnly or caster == "player") then
        return true, duration, expires, count, caster, spellId, auraType
      end
    end
    return false
  end

  local function GetAura(unit, aura, isDebuff, mineOnly)
    local k = AuraKey(unit, aura, isDebuff, mineOnly)
    local c = UHC.Cache.aura[k]
    local t = (UHC.Cache.tick > 0) and UHC.Cache.tick or now()
    if c and c.t and (t - c.t) <= (cfg.AURA_CACHE_TTL or 0.10) then
      return unpack(c.v)
    end
    local v = { AuraScan(unit, aura, isDebuff, mineOnly) }
    UHC.Cache.aura[k] = { t = t, v = v }
    return unpack(v)
  end

  function _G.HasBuff(unit, buffName)       return GetAura(unit or "player", buffName, false, false) end
  function _G.HasMyBuff(unit, buffName)     return GetAura(unit or "player", buffName, false, true)  end
  function _G.HasDebuff(unit, debuffName)   return GetAura(unit or "target", debuffName, true,  false) end
  function _G.HasMyDebuff(unit, debuffName) return GetAura(unit or "target", debuffName, true,  true)  end

  function UHC.HasBuffID(unit, buffID)      return GetAura(unit or "player", buffID, false, false) end
  function UHC.HasDebuffID(unit, debuffID)  return GetAura(unit or "target", debuffID, true, false) end

  function _G.AuraRemaining(unit, auraName, isDebuff, mineOnly)
    local ok, _, expires
    if isDebuff then
      ok, _, expires = (mineOnly and _G.HasMyDebuff or _G.HasDebuff)(unit, auraName)
    else
      ok, _, expires = (mineOnly and _G.HasMyBuff or _G.HasBuff)(unit, auraName)
    end
    if not ok or not expires then return 0, false end
    return math.max(0, expires - now()), true
  end

  function _G.ShouldRecastDOT(unit, spellName, refreshWindow)
    unit = unit or "target"
    refreshWindow = refreshWindow or (cfg.DOT_REFRESH_WINDOW or 3)
    local ok, _, expires = _G.HasMyDebuff(unit, spellName)
    if not ok or not expires then return true end
    return (expires - now()) <= refreshWindow
  end

  -- =========================================================
  -- Fail blacklist + anti-spam (attempt-based per spell+target)
  -- =========================================================
  UHC.Fail = UHC.Fail or {
    attempts  = {}, -- [spellKey] = { [guid] = { c = 0, t = 0 }, ... }
    blackSpell = {}, -- [spellKey] = { [guid] = untilT, ... }
    black     = {}, -- legacy GUID blacklist (kept for compatibility)
  }
  UHC.LastCastByGUID = UHC.LastCastByGUID or {}

  local function _FailAttemptEntry(spellKey, guid)
    UHC.Fail.attempts[spellKey] = UHC.Fail.attempts[spellKey] or {}
    local e = UHC.Fail.attempts[spellKey][guid]
    if not e then
      e = { c = 0, t = 0 }
      UHC.Fail.attempts[spellKey][guid] = e
    end
    return e
  end

  function UHC.BlacklistSpellGUID(spellKey, guid, seconds)
    if not spellKey or not guid then return end
    UHC.Fail.blackSpell[spellKey] = UHC.Fail.blackSpell[spellKey] or {}
    UHC.Fail.blackSpell[spellKey][guid] = now() + (seconds or (cfg.FAIL_BLACKLIST_SEC or 2.5))
  end

  function UHC.IsSpellBlacklisted(spellKey, guid)
    if not spellKey or not guid then return false end
    local byKey = UHC.Fail.blackSpell[spellKey]
    if not byKey then return false end
    local untilT = byKey[guid] or 0
    if untilT <= now() then
      byKey[guid] = nil
      return false
    end
    return true
  end

  function UHC.ClearSpellFailState(spellKey, guid)
    if not spellKey or not guid then return end
    local a = UHC.Fail.attempts[spellKey]
    if a then a[guid] = nil end
    local b = UHC.Fail.blackSpell[spellKey]
    if b then b[guid] = nil end
  end

  function UHC.OnSpellSuccess(spellId, spellName, destGUID)
    if not destGUID then return end

    if spellName and UHC.StripRank then
      local base = UHC.StripRank(spellName)
      if base and base ~= "" then
        UHC.ClearSpellFailState(base, destGUID)
      end
    end

    if spellId then
      UHC.ClearSpellFailState("id:" .. tostring(spellId), destGUID)
    end
  end

  function UHC.MarkAttempt(unit, spellKey)
    unit = unit or "target"
    local g = UHC.GUID(unit)
    if not g or not spellKey then return end

    local t = now()
    local e = _FailAttemptEntry(spellKey, g)

    local reset = (cfg.FAIL_ATTEMPT_RESET_SEC or 2.0)
    if (t - (e.t or 0)) > reset then
      e.c = 0
    end

    e.c = (e.c or 0) + 1
    e.t = t

    local need = (cfg.FAIL_ATTEMPTS_TO_BLACKLIST or 5)
    if e.c >= need then
      e.c = 0
      UHC.BlacklistSpellGUID(spellKey, g, (cfg.FAIL_BLACKLIST_SEC or 2.5))
    end
  end

  -- Legacy GUID blacklist API (no longer filled automatically)
  function UHC.BlacklistGUID(guid, seconds)
    if not guid then return end
    UHC.Fail.black[guid] = now() + (seconds or (cfg.FAIL_BLACKLIST_SEC or 2.5))
  end

  function UHC.IsBlacklisted(unit)
    local g = UHC.GUID(unit)
    if not g then return false end
    local untilT = UHC.Fail.black[g] or 0
    if untilT <= now() then
      UHC.Fail.black[g] = nil
      return false
    end
    return true
  end

  function UHC.RecentlyCastKey(key, unit, window)
    window = window or (cfg.ANTISPAM_DEFAULT_WINDOW or 0.8)
    unit = unit or "target"
    local g = UHC.GUID(unit)
    if not g then return false end
    UHC.LastCastByGUID[key] = UHC.LastCastByGUID[key] or {}
    local last = UHC.LastCastByGUID[key][g] or 0
    return (now() - last) < window
  end

  function UHC.MarkCastKey(key, unit)
    unit = unit or "target"
    local g = UHC.GUID(unit)
    if not g then return end
    UHC.LastCastByGUID[key] = UHC.LastCastByGUID[key] or {}
    UHC.LastCastByGUID[key][g] = now()
  end

  if not UHC.AntiSpamOK then
    function UHC.AntiSpamOK(key, unit, window)
      if UHC.RecentlyCastKey(key, unit, window) then return false end
      UHC.MarkCastKey(key, unit)
      return true
    end
  end


  if not _G.CanCastOn then
    function _G.CanCastOn(spell, unit, buffer)
      unit = unit or "target"
      buffer = buffer or (cfg.ANTISPAM_DEFAULT_WINDOW or 0.8)
      local baseName = (UHC.SpellName and UHC.SpellName(spell)) or (type(spell)=="number" and GetSpellInfo(spell)) or spell
      if not baseName then return false end
      local key = "cast@"..tostring(baseName)
      return not UHC.RecentlyCastKey(key, unit, buffer)
    end
  end

  if not _G.MarkCast then
    function _G.MarkCast(spell, unit)
      unit = unit or "target"
      local baseName = (UHC.SpellName and UHC.SpellName(spell)) or (type(spell)=="number" and GetSpellInfo(spell)) or spell
      if not baseName then return end
      local key = "cast@"..tostring(baseName)
      UHC.MarkCastKey(key, unit)
    end
  end

  -- =========================================================
  -- Pause / safety (throttled pause-buff scan)
  -- =========================================================
  local _pauseBuffT, _pauseBuffV = 0, false

  function _G.HasPauseBuff()
    local ttl = cfg.PAUSE_BUFF_TTL or 0.20
    local t = now()
    if (t - _pauseBuffT) < ttl then return _pauseBuffV end

    local keys = cfg.PAUSE_BUFF_KEYS or {"Drink","Food","Conjured","Refreshing","Eating","Drinking"}
    for i = 1, 40 do
      local n = UnitBuff("player", i)
      if not n then break end
      for _, k in ipairs(keys) do
        if string.find(n, k, 1, true) then
          _pauseBuffT, _pauseBuffV = t, true
          return true
        end
      end
    end

    _pauseBuffT, _pauseBuffV = t, false
    return false
  end

  function _G.PlayerHasAggro()
    local t = UnitThreatSituation and UnitThreatSituation("player") or nil
    return t and t >= 2
  end

  function _G.ShouldPauseRotation()
    if (cfg.PAUSE_CHECK_DEAD ~= false) and UnitIsDeadOrGhost("player") then return true end
    if (cfg.PAUSE_CHECK_VEHICLE ~= false) and UnitInVehicle and UnitInVehicle("player") then return true end
    if (cfg.PAUSE_CHECK_MOUNTED ~= false) and IsMounted and IsMounted() then return true end
    if (cfg.PAUSE_CHECK_TARGETING ~= false) and SpellIsTargeting and SpellIsTargeting() then return true end
    if (cfg.PAUSE_ON_SHIFT ~= false) and IsLeftShiftKeyDown and IsLeftShiftKeyDown() then return true end
    if (cfg.PAUSE_CHECK_PAUSEBUFF ~= false) and _G.HasPauseBuff and _G.HasPauseBuff() then return true end
    if (cfg.PAUSE_CHECK_FEIGN_DEATH ~= false) and _G.HasBuff and _G.HasBuff("player", (cfg.FEIGN_DEATH_NAME or "Feign Death")) then return true end
    return false
  end

  -- =========================================================
  -- Target filters + CC/Immune
  -- =========================================================
  local ccIDs = cfg.CC_IDS or {}
  local ccNames = cfg.CC_NAMES or {}
  local immuneBuffs = cfg.IMMUNE_BUFFS or {}

  function _G.IsTotemOrGuardian(unit)
    local guid = UnitGUID(unit)
    if not guid then return false end
    if UnitCreatureType and UnitCreatureType(unit) == "Totem" then return true end
    local ch = guid:sub(5, 5)
    local n = ch and tonumber(ch, 16)
    return n == 4
  end

  function _G.IsCC(unit)
    unit = unit or "target"
    if not UnitExists(unit) then return false end
    for i = 1, 40 do
      local name, _, _, _, _, _, _, _, _, _, id = UnitDebuff(unit, i)
      if not name then break end
      if id and ccIDs[id] then return true end
    end
    return false
  end

  function _G.IsCrowdControlled(unit)
    unit = unit or "target"
    if not UnitExists(unit) then return false end
    for i = 1, 40 do
      local name = UnitDebuff(unit, i)
      if not name then break end
      for _, cc in ipairs(ccNames) do
        if name == cc then return true end
      end
    end
    return false
  end

  function _G.IsImmune(unit)
    unit = unit or "target"
    if not UnitExists(unit) then return false end
    for i = 1, 40 do
      local name = UnitBuff(unit, i)
      if not name then break end
      if immuneBuffs[name] then return true end
    end
    return false
  end

  function _G.IsValidEnemy(unit, requireCombat)
    unit = unit or "target"
    if not UnitExists(unit) or UnitIsDeadOrGhost(unit) then return false end
    if not UnitCanAttack("player", unit) then return false end
    if cfg.CHECK_TAP_DENIED and UnitIsTapDenied and UnitIsTapDenied(unit) then return false end
    if (cfg.INVALID_ENEMY_BLOCK_TOTEMS ~= false) and _G.IsTotemOrGuardian and _G.IsTotemOrGuardian(unit) then return false end
    if requireCombat and not UnitAffectingCombat(unit) then return false end
    if (cfg.INVALID_ENEMY_BLOCK_IMMUNE ~= false) and _G.IsImmune and _G.IsImmune(unit) then return false end
    if (cfg.INVALID_ENEMY_BLOCK_CC ~= false) and ((_G.IsCC and _G.IsCC(unit)) or (_G.IsCrowdControlled and _G.IsCrowdControlled(unit))) then return false end
    return true
  end

  -- =========================================================
  -- Pet ability helpers
  -- =========================================================
  function _G.IsPetAbilityReady(spell)
    if not spell or not UnitExists("pet") or UnitIsDead("pet") then return false end
    for i = 1, NUM_PET_ACTION_SLOTS do
      local name = GetPetActionInfo(i)
      if name == spell then
        local start, duration, enabled = GetPetActionCooldown(i)
        if enabled == 1 and (start == 0 or (start + duration - now()) <= 0) then return true end
        return false
      end
    end
    return false
  end

  function _G.CastPetAbility(spell)
    if not spell or not UnitExists("pet") or UnitIsDead("pet") then return false end
    for i = 1, NUM_PET_ACTION_SLOTS do
      local name = GetPetActionInfo(i)
      if name == spell then
        CastPetAction(i)
        return true
      end
    end
    return false
  end

  -- =========================================================
  -- Tank detection + FindBestTank + MD target
  -- =========================================================
  function _G.IsTank(unit)
    if not unit or not UnitExists(unit) or UnitIsDeadOrGhost(unit) then return false end
    if GetPartyAssignment and GetPartyAssignment("MAINTANK", unit) then return true end

    local threat = UnitThreatSituation and UnitThreatSituation(unit) or nil
    if not threat or threat < (cfg.TANK_THREAT_MIN or 3) then return false end

  local class = select(2, UnitClass(unit))
  if class == "PALADIN" then
    if not (_G.HasBuff and _G.HasBuff(unit, "Righteous Fury")) then return false end
    local mxMana = (UnitManaMax and UnitManaMax(unit)) or 0
    local mxHP   = (UnitHealthMax and UnitHealthMax(unit)) or 0
    return (mxMana > 0) and (mxHP > 0) and (mxMana < mxHP)

  elseif class == "DRUID" then
    return (_G.HasBuff and (_G.HasBuff(unit, "Bear Form") or _G.HasBuff(unit, "Dire Bear Form")))

  elseif class == "WARRIOR" then
    return (_G.HasBuff and _G.HasBuff(unit, "Defensive Stance"))

  elseif class == "DEATHKNIGHT" then
    return _G.HasBuff and _G.HasBuff(unit, "Frost Presence")
  end

  return false
end

  function UHC.ForEachGroupUnit(fn)
    if not fn then return end
    fn("player")
    local inRaid = UnitInRaid and UnitInRaid("player")
    if inRaid and GetNumRaidMembers then
      for i=1,(GetNumRaidMembers() or 0) do fn(("raid%d"):format(i)) end
    elseif GetNumPartyMembers then
      for i=1,(GetNumPartyMembers() or 0) do fn(("party%d"):format(i)) end
    end
  end

  function UHC.FindBestTank()
    if UnitExists("focus") and UHC.CanAssist("focus") and _G.IsTank and _G.IsTank("focus") then return "focus" end

    local mt
    UHC.ForEachGroupUnit(function(u)
      if not mt and UnitExists(u) and GetPartyAssignment and GetPartyAssignment("MAINTANK", u) and UHC.CanAssist(u) then
        mt = u
      end
    end)
    if mt then return mt end

    local best, bestHP = nil, 0
    UHC.ForEachGroupUnit(function(u)
      if UnitExists(u) and UHC.CanAssist(u) and _G.IsTank and _G.IsTank(u) then
        local mx = UnitHealthMax(u) or 0
        if mx > bestHP then bestHP, best = mx, u end
      end
    end)
    return best
  end

  function UHC.GetMDTarget(enemyUnit)
    enemyUnit = enemyUnit or "target"
    if not UnitExists(enemyUnit) or not UnitCanAttack("player", enemyUnit) then return nil end

    local tank = UHC.FindBestTank()
    if tank and UnitExists(tank) and not UnitIsDeadOrGhost(tank) then return tank end
    if UnitExists("pet") and not UnitIsDead("pet") then return "pet" end
    return nil
  end

  -- =========================================================
  -- Interrupt helper
  -- =========================================================
  local _INT_LAST = 0

  function _G.CanInterrupt(unit, timeLeftThreshold, minCastTime)
    unit = unit or "target"
    timeLeftThreshold = timeLeftThreshold or (cfg.INT_TIMELEFT or 0.25)
    minCastTime = minCastTime or (cfg.INT_MIN_CAST or 0.40)

    if not UnitExists(unit) or UnitIsDeadOrGhost(unit) or not UnitCanAttack("player", unit) then return false, nil end
    if (now() - (_INT_LAST or 0)) < (cfg.INT_GLOBAL_THROTTLE or 0.10) then return false, nil end

    local name, _, _, sMS, eMS, _, _, _, notInterruptible = UnitCastingInfo(unit)
    if name and sMS and eMS and not notInterruptible then
      local left = (eMS/1000) - now()
      local dur  = (eMS - sMS) / 1000
      if dur >= minCastTime and left > 0 and left <= timeLeftThreshold then
        local key = "interrupt"
        if not UHC.RecentlyCastKey(key, unit, (cfg.INT_SPAM_WINDOW or 0.10)) then
          UHC.MarkCastKey(key, unit)
          _INT_LAST = now()
          return true, name
        end
      end
    end

    local ch, _, _, csMS, ceMS, _, _, notInterruptibleCh = UnitChannelInfo(unit)
    if ch and csMS and ceMS and not notInterruptibleCh then
      local left = (ceMS/1000) - now()
      if left > 0 and left <= timeLeftThreshold then
        local key = "interrupt_ch"
        if not UHC.RecentlyCastKey(key, unit, (cfg.INT_SPAM_WINDOW or 0.10)) then
          UHC.MarkCastKey(key, unit)
          _INT_LAST = now()
          return true, ch
        end
      end
    end

    return false, nil
  end

  -- =========================================================
  -- Trinkets / burst
  -- =========================================================
  UHC._UseThrottle = UHC._UseThrottle or {}

  function _G.IsTrinketReady(slot)
    if not slot then return false end
    if not GetInventoryItemID or not GetInventoryItemID("player", slot) then return false end
    local start, duration, enabled = GetInventoryItemCooldown("player", slot)
    if enabled == 0 then return false end
    return start == 0 or (start + duration - now()) <= 0
  end

  function _G.TryUseTrinket(slot, throttle)
    throttle = throttle or (cfg.TRINKET_DEFAULT_THROTTLE or 0.5)
    local k = "trinket" .. tostring(slot)
    if (now() - (UHC._UseThrottle[k] or 0)) < throttle then return false end
    if not _G.IsTrinketReady(slot) then return false end
    UseInventoryItem(slot)
    UHC._UseThrottle[k] = now()
    return true
  end

  function _G.TryUseBurst()
    local used = false
    used = _G.TryUseTrinket(13) or used
    used = _G.TryUseTrinket(14) or used
    if _G.IsSpellLearned("Berserking") then used = _G.TryUseSpell("Berserking") or used end
    if _G.IsSpellLearned("Blood Fury") then used = _G.TryUseSpell("Blood Fury") or used end
    return used
  end

  -- =========================================================
  -- TryUseSpell + CanCast + TryCast (core API)
  -- =========================================================
  local function SpellKey(spell, baseName)
    if type(spell) == "number" then return "id:" .. tostring(spell) end
    return baseName or tostring(spell)
  end

  UHC.SpellKey = UHC.SpellKey or SpellKey
  if not _G.UHC_SpellKey then
    function _G.UHC_SpellKey(spell, baseName) return SpellKey(spell, baseName) end
  end


  function _G.TryUseSpell(spell, throttle, unit)
    throttle = throttle or (cfg.TRYUSE_DEFAULT_THROTTLE or 0.5)

    local baseName, castName = _G.UHC_ResolveSpellNames(spell)
    if not baseName or baseName == "" then return false end
    if not castName or castName == "" then castName = baseName end

    local key = SpellKey(spell, baseName)
    if (now() - (UHC._UseThrottle[key] or 0)) < throttle then return false end

    if not _G.IsSpellLearned(baseName) then return false end
    if not _G.IsSpellReady(spell) then return false end
    if UHC.IsUsable and not UHC.IsUsable(baseName) then return false end

    if unit and UnitExists(unit) then
      if UHC.IsBlacklistedTick(unit, key) then return false end
      if IsSpellInRange and IsSpellInRange(baseName, unit) == 0 then return false end
      UHC.MarkAttempt(unit, key)
      CastSpellByName(castName, unit)
    else
      CastSpellByName(castName)
    end

    UHC._UseThrottle[key] = now()
    return true
  end

  function UHC.CanCast(spell, unit, opts)
    opts = opts or {}

    if opts.ignorePause ~= true and _G.ShouldPauseRotation and _G.ShouldPauseRotation() then
      return false, "pause"
    end
    if opts.ignoreQueueGate ~= true and UHC.QueueGate and UHC.QueueGate() then
      return false, "queuegate"
    end
    if SpellIsTargeting and SpellIsTargeting() and opts.allowTargeting ~= true then
      return false, "spellistargeting"
    end

    local baseName, castName = _G.UHC_ResolveSpellNames(spell)
    if not baseName or baseName == "" then return false, "badspell" end
    if not castName or castName == "" then castName = baseName end

    if opts.requireLearned ~= false and not _G.IsSpellLearned(baseName) then
      return false, "notlearned"
    end
    if opts.requireReady ~= false and not _G.IsSpellReady(spell) then
      return false, "cooldown"
    end
    if opts.requireUsable ~= false and UHC.IsUsable and not UHC.IsUsable(baseName) then
      return false, "unusable"
    end
    if opts.allowMoving == false and _G.IsPlayerMoving and _G.IsPlayerMoving() then
      return false, "moving"
    end

    if unit and UnitExists(unit) then
      if opts.requireValidEnemy and _G.IsValidEnemy and not _G.IsValidEnemy(unit, opts.requireCombat) then
        return false, "invalidenemy"
      end
      if UHC.IsBlacklistedTick(unit, SpellKey(spell, baseName)) then return false, "blacklisted" end
      if IsSpellInRange and IsSpellInRange(baseName, unit) == 0 then
        return false, "outrange"
      end
    end

    return true, baseName, castName
  end

  function UHC.TryCast(spell, unit, throttle, opts)
    opts = opts or {}
    throttle = throttle or 0

    local ok, a, b = UHC.CanCast(spell, unit, opts)
    if not ok then return false end

    local baseName, castName = a, b
    local key = SpellKey(spell, baseName)

    if throttle > 0 and (now() - (UHC._UseThrottle[key] or 0)) < throttle then
      return false
    end

    if unit and UnitExists(unit) then
      UHC.MarkAttempt(unit, key)
      CastSpellByName(castName, unit)
    else
      CastSpellByName(castName)
    end

    UHC._UseThrottle[key] = now()
    return true
  end

  if not _G.TryCast then
    function _G.TryCast(spell, unit, throttle, opts)
      return (UHC and UHC.TryCast) and UHC.TryCast(spell, unit, throttle, opts) or false
    end
  end

  -- =========================================================
  -- SafeDoTCast (auto-highest-rank + pending-cast + CLEU confirm)
  -- =========================================================
  _G.LastDoTCastTime = _G.LastDoTCastTime or {}
  _G.PendingDoTCastTime = _G.PendingDoTCastTime or {}

  function _G.SafeDoTCast(spell, unit, dotExpireThreshold, castDelay, allowWhileMoving)
    unit = unit or "target"
    dotExpireThreshold = dotExpireThreshold or (cfg.SAFEDOT_EXPIRE_THRESHOLD or 3)
    castDelay = castDelay or (cfg.SAFEDOT_CAST_DELAY or 1.5)
    if allowWhileMoving == nil then allowWhileMoving = (cfg.SAFEDOT_ALLOW_MOVING_DEFAULT ~= false) end

    if not UnitExists(unit) or UnitIsDeadOrGhost(unit) then return false end

    local baseName, castName = _G.UHC_ResolveSpellNames(spell)
    if not baseName or baseName == "" then return false end
    if not castName or castName == "" then castName = baseName end
    local key = SpellKey(spell, baseName)
    if UHC.IsBlacklistedTick(unit, key) then return false end

    if not _G.IsSpellReady(spell) then return false end
    if UHC.IsUsable and not UHC.IsUsable(baseName) then return false end
    if not allowWhileMoving and _G.IsPlayerMoving and _G.IsPlayerMoving() then return false end
    if IsSpellInRange and IsSpellInRange(baseName, unit) == 0 then return false end

    local active, _, expires = _G.HasMyDebuff(unit, baseName)
    local remaining = (expires and (expires - now())) or 0
    if active and remaining > dotExpireThreshold then return false end

    local last = math.max(_G.LastDoTCastTime[baseName] or 0, _G.PendingDoTCastTime[baseName] or 0)
    if (now() - last) < castDelay then return false end

    UHC.MarkAttempt(unit, key)
    CastSpellByName(castName, unit)
    _G.PendingDoTCastTime[baseName] = now()
    return true
  end

  if not _G.UHC_DotTracker and CreateFrame then
    _G.UHC_DotTracker = true
    local f = CreateFrame("Frame")
    f:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    f:SetScript("OnEvent", function(_, _, ...)
      local a1, a2, a3 = ...
      local eventType = a2
      if eventType ~= "SPELL_AURA_APPLIED" and eventType ~= "SPELL_AURA_REFRESH" and eventType ~= "SPELL_CAST_SUCCESS" then return end


      local playerGUID = UnitGUID("player")
      local sourceGUID, destGUID, spellId, spellName

      if type(a3) == "boolean" then
        sourceGUID = select(4, ...)
        destGUID   = select(8, ...)
        spellId    = select(12, ...)
        spellName  = select(13, ...)
      else
        sourceGUID = select(3, ...)
        destGUID   = select(6, ...)
        spellId    = select(9, ...)
        spellName  = select(10, ...)
      end

      if sourceGUID == playerGUID and destGUID and spellName and UHC and UHC.OnSpellSuccess then
        UHC.OnSpellSuccess(spellId, spellName, destGUID)
      end

      if sourceGUID ~= playerGUID or not spellName then return end
      spellName = UHC.StripRank(spellName)

      _G.LastDoTCastTime[spellName] = now()
      _G.PendingDoTCastTime[spellName] = 0
    end)
  end

  -- =========================================================
  -- Enemy tracker (GetEnemyCount)
  -- =========================================================
  if not _G.UHC_EnemyTrackerInitialized and CreateFrame then
    _G.UHC_EnemyTrackerInitialized = true
    local enemyGUIDs, lastCleanup = {}, 0

    local damageEvents = {
      SWING_DAMAGE=true, SPELL_DAMAGE=true, RANGE_DAMAGE=true,
      SPELL_PERIODIC_DAMAGE=true, SWING_MISSED=true,
      SPELL_MISSED=true, RANGE_MISSED=true, SPELL_PERIODIC_MISSED=true,
    }

    local function Cleanup()
      local t = now()
      if (t - lastCleanup) < (cfg.ENEMY_CLEANUP_THROTTLE or 0.25) then return end
      for guid, ts in pairs(enemyGUIDs) do
        if (t - ts) > (cfg.ENEMY_MAX_AGE or 10) then enemyGUIDs[guid] = nil end
      end
      lastCleanup = t
    end

    local function ParseCLEU(...)
      local a1, a2, a3 = ...
      local eventType = a2
      local sourceGUID, destGUID

      if type(a3) == "boolean" then
        sourceGUID = select(4, ...)
        destGUID   = select(8, ...)
      else
        sourceGUID = select(3, ...)
        destGUID   = select(6, ...)
      end
      return eventType, sourceGUID, destGUID
    end

    local f = CreateFrame("Frame")
    f:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(_, event, ...)
      if event == "PLAYER_REGEN_ENABLED" then
        wipe(enemyGUIDs)
        if _G.TTD and _G.TTD.byGUID then wipe(_G.TTD.byGUID) end
        if UHC and UHC.Fail then
          if UHC.Fail.black then wipe(UHC.Fail.black) end
          if UHC.Fail.blackSpell then wipe(UHC.Fail.blackSpell) end
          if UHC.Fail.attempts then wipe(UHC.Fail.attempts) end
        end
        return
      end

      local eventType, sourceGUID, destGUID = ParseCLEU(...)
      if not eventType or not sourceGUID or not destGUID then return end

      local t  = now()
      local pg = UnitGUID("player")
      local pet = UnitExists("pet") and UnitGUID("pet") or nil
      local focus = UnitExists("focus") and UnitGUID("focus") or nil

      if eventType == "UNIT_DIED" then enemyGUIDs[destGUID] = nil; return end

      if damageEvents[eventType] then
        if sourceGUID == pg or (pet and sourceGUID == pet) then
          enemyGUIDs[destGUID] = t
        elseif destGUID == pg or (pet and destGUID == pet) then
          enemyGUIDs[sourceGUID] = t
        end

        if focus then
          if sourceGUID == focus then enemyGUIDs[destGUID] = t
          elseif destGUID == focus then enemyGUIDs[sourceGUID] = t end
        end
      end

      if eventType == "SPELL_AURA_APPLIED" or eventType == "SPELL_AURA_REFRESH" or eventType == "SPELL_CAST_SUCCESS" then
        if sourceGUID == pg or (focus and sourceGUID == focus) then
          enemyGUIDs[destGUID] = t
        end
      end

      Cleanup()
    end)

    function _G.GetEnemyCount(windowSec)
      local win = windowSec or (cfg.ENEMY_ACTIVE_WINDOW or 5)
      local t, count = now(), 0
      for _, ts in pairs(enemyGUIDs) do
        if (t - ts) <= win then count = count + 1 end
      end
      return count
    end
  end


  -- =========================================================
  -- Righteous Defense victim tracker (CLEU) — Smart Taunt helper
  -- Enables RD decisions even when nobody is targeting the attacker.
  -- Provides:
  --   UHC.RD_TrackEnabled
  --   UHC.RD_GetVictimInfoByGUID(victimGUID, windowSec)
  --   UHC.RD_VictimHasBlockedAttacker(victimGUID, windowSec, substringsLower)
  --   UHC.RD_FindVictimUnit(opts)
  -- =========================================================
  if not _G.UHC_RDTrackerInitialized and CreateFrame then
    _G.UHC_RDTrackerInitialized = true

    UHC.RD_TrackEnabled = (UHC.RD_TrackEnabled ~= false)

    UHC.RD = UHC.RD or {}
    UHC.RD.byVictim     = UHC.RD.byVictim     or {} -- [victimGUID] = { [attackerGUID] = ts, ... }
    UHC.RD.mobName      = UHC.RD.mobName      or {} -- [attackerGUID] = "Name"
    UHC.RD.mobLast      = UHC.RD.mobLast      or {} -- [attackerGUID] = ts
    UHC.RD._lastCleanup = UHC.RD._lastCleanup or 0

    -- bitwise helpers (WotLK has 'bit', some environments expose 'bit32')
    local bitlib = _G.bit or _G.bit32
    local band = bitlib and bitlib.band or function() return 0 end
    local bor  = bitlib and bitlib.bor  or function(a,b) return (a or 0) + (b or 0) end

    -- Combatlog flags (prefer globals; fall back to common values)
    local AFF_MINE     = _G.COMBATLOG_OBJECT_AFFILIATION_MINE  or 0x00000001
    local AFF_PARTY    = _G.COMBATLOG_OBJECT_AFFILIATION_PARTY or 0x00000002
    local AFF_RAID     = _G.COMBATLOG_OBJECT_AFFILIATION_RAID  or 0x00000004
    local REACT_HOSTILE= _G.COMBATLOG_OBJECT_REACTION_HOSTILE  or 0x00000040
    local AFF_MASK     = bor(bor(AFF_MINE, AFF_PARTY), AFF_RAID)

    local function IsGroupFlags(flags)
      if not flags then return false end
      return band(flags, AFF_MASK) ~= 0
    end

    local function IsHostileFlags(flags)
      if not flags then return true end
      return band(flags, REACT_HOSTILE) ~= 0
    end

    -- Full CLEU parser (keeps names + flags)
    local function ParseCLEUFull(...)
      local a1, a2, a3 = ...
      local eventType = a2
      if not eventType then return nil end

      if type(a3) == "boolean" then
        local srcGUID  = select(4, ...)
        local srcName  = select(5, ...)
        local srcFlags = select(6, ...)
        local dstGUID  = select(8, ...)
        local dstName  = select(9, ...)
        local dstFlags = select(10, ...)
        return eventType, srcGUID, srcName, srcFlags, dstGUID, dstName, dstFlags
      end

      local srcGUID  = select(3, ...)
      local srcName  = select(4, ...)
      local srcFlags = select(5, ...)
      local dstGUID  = select(6, ...)
      local dstName  = select(7, ...)
      local dstFlags = select(8, ...)
      return eventType, srcGUID, srcName, srcFlags, dstGUID, dstName, dstFlags
    end

    local damageEvents = {
      SWING_DAMAGE=true, SWING_MISSED=true,
      SPELL_DAMAGE=true, SPELL_MISSED=true,
      RANGE_DAMAGE=true, RANGE_MISSED=true,
    }

    local function Cleanup()
      local t = now()
      if (t - (UHC.RD._lastCleanup or 0)) < (cfg.RD_CLEANUP_THROTTLE or 0.25) then return end

      local maxAge = (cfg.RD_MAX_AGE or 8.0)

      for vGuid, attackers in pairs(UHC.RD.byVictim) do
        local alive = false
        for aGuid, ts in pairs(attackers) do
          if (t - (ts or 0)) > maxAge then
            attackers[aGuid] = nil
          else
            alive = true
          end
        end
        if not alive then
          UHC.RD.byVictim[vGuid] = nil
        end
      end

      for aGuid, ts in pairs(UHC.RD.mobLast) do
        if (t - (ts or 0)) > maxAge then
          UHC.RD.mobLast[aGuid] = nil
          UHC.RD.mobName[aGuid] = nil
        end
      end

      UHC.RD._lastCleanup = t
    end

    local f2 = CreateFrame("Frame")
    f2:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    f2:RegisterEvent("PLAYER_REGEN_ENABLED")
    f2:SetScript("OnEvent", function(_, event, ...)
      if not UHC.RD_TrackEnabled then return end

      if event == "PLAYER_REGEN_ENABLED" then
        wipe(UHC.RD.byVictim)
        wipe(UHC.RD.mobName)
        wipe(UHC.RD.mobLast)
        UHC.RD._lastCleanup = 0
        return
      end

      local eventType, srcGUID, srcName, srcFlags, dstGUID, _, dstFlags = ParseCLEUFull(...)
      if not eventType or not srcGUID or not dstGUID then return end

      if eventType == "UNIT_DIED" then
        UHC.RD.byVictim[dstGUID] = nil
        UHC.RD.mobName[dstGUID] = nil
        UHC.RD.mobLast[dstGUID] = nil
        return
      end

      local t = now()

      local shouldTrack = false
      if damageEvents[eventType] then
        shouldTrack = true
      elseif cfg.RD_TRACK_CASTS and (eventType == "SPELL_CAST_START" or eventType == "SPELL_CAST_SUCCESS") then
        shouldTrack = true
      elseif cfg.RD_TRACK_AURA_DEBUFFS and (eventType == "SPELL_AURA_APPLIED" or eventType == "SPELL_AURA_REFRESH") then
        -- Only when auraType == "DEBUFF"
        local auraType = nil
        if type(select(3, ...)) == "boolean" then
          auraType = select(16, ...)
        else
          auraType = select(14, ...)
        end
        if auraType == "DEBUFF" then shouldTrack = true end
      end
      if not shouldTrack then return end

      -- Hostile source -> group-member dest
      if not IsHostileFlags(srcFlags) then return end
      if not IsGroupFlags(dstFlags) then return end

      local byVictim = UHC.RD.byVictim[dstGUID]
      if not byVictim then
        byVictim = {}
        UHC.RD.byVictim[dstGUID] = byVictim
      end

      byVictim[srcGUID] = t
      if srcName and srcName ~= "" then UHC.RD.mobName[srcGUID] = srcName end
      UHC.RD.mobLast[srcGUID] = t

      Cleanup()
    end)

    function UHC.RD_GetVictimInfoByGUID(victimGUID, windowSec)
      if not victimGUID then return 0, 0, nil end
      local attackers = UHC.RD.byVictim[victimGUID]
      if not attackers then return 0, 0, nil end

      local win = windowSec or (cfg.RD_ACTIVE_WINDOW or 2.5)
      local t = now()
      local lastHit, count = 0, 0

      for _, ts in pairs(attackers) do
        if ts and (t - ts) <= win then
          count = count + 1
          if ts > lastHit then lastHit = ts end
        end
      end

      return lastHit, count, attackers
    end

    function UHC.RD_VictimHasBlockedAttacker(victimGUID, windowSec, substringsLower)
      if not victimGUID or not substringsLower or #substringsLower == 0 then return false end

      local attackers = UHC.RD.byVictim[victimGUID]
      if not attackers then return false end

      local win = windowSec or (cfg.RD_ACTIVE_WINDOW or 2.5)
      local t = now()

      for aGuid, ts in pairs(attackers) do
        if ts and (t - ts) <= win then
          local n = UHC.RD.mobName[aGuid]
          if n and n ~= "" then
            local ln = string.lower(n)
            for i = 1, #substringsLower do
              local sub = substringsLower[i]
              if sub and sub ~= "" and string.find(ln, sub, 1, true) then
                return true
              end
            end
          end
        end
      end

      return false
    end

    -- opts:
    --   windowSec (number)
    --   ignoreTanks (bool)    -> uses _G.IsTank if available
    --   ignoreFocus (bool)
    --   requireAssist (bool)  -> uses UHC.CanAssist if available
    --   preferLowestHP (bool) -> biases toward lower HP victims
    --   blockAttackerNameSubstringsLower (array of lower-case substrings)
    function UHC.RD_FindVictimUnit(opts)
      opts = opts or {}
      local win = opts.windowSec or (cfg.RD_ACTIVE_WINDOW or 2.5)

      local bestUnit, bestScore, bestMeta = nil, -1, nil

      local function IsTankSafe(u)
        return (opts.ignoreTanks and type(_G.IsTank) == "function" and _G.IsTank(u)) and true or false
      end

      local function IsFocusUnit(u)
        return (opts.ignoreFocus and UnitExists("focus") and UnitExists(u) and UnitIsUnit(u, "focus")) and true or false
      end

      local function CanAssistSafe(u)
        if opts.requireAssist == false then return true end
        return (UHC.CanAssist and UHC.CanAssist(u)) or (UnitIsFriend("player", u) and true or false)
      end

      local function HPScore(u)
        if opts.preferLowestHP == false then return 0 end
        local hp = (_G.CalculateHP and _G.CalculateHP(u)) or nil
        if not hp then
          local cur = UnitHealth(u) or 0
          local mx  = UnitHealthMax(u) or 0
          if mx <= 0 then return 0 end
          hp = (cur * 100 / mx)
        end
        return math.max(0, 100 - (tonumber(hp) or 100))
      end

      if not UHC.ForEachGroupUnit then return nil end

      UHC.ForEachGroupUnit(function(u)
        if not UnitExists(u) or UnitIsDeadOrGhost(u) then return end
        if not CanAssistSafe(u) then return end
        if IsFocusUnit(u) then return end
        if IsTankSafe(u) then return end

        local g = UnitGUID(u)
        if not g then return end

        local lastHit, count = UHC.RD_GetVictimInfoByGUID(g, win)
        if (count or 0) <= 0 then return end

        if opts.blockAttackerNameSubstringsLower and UHC.RD_VictimHasBlockedAttacker(g, win, opts.blockAttackerNameSubstringsLower) then
          return
        end

        -- score: prioritize multiple attackers, then recency, then low HP
        local score = (count * 1000) + (lastHit or 0) + (HPScore(u) * 10)
        if score > bestScore then
          bestScore = score
          bestUnit = u
          bestMeta = { count = count, lastHit = lastHit, guid = g }
        end
      end)

      return bestUnit, bestMeta
    end
  end

  -- =========================================================
  -- TimeToDie (EMA)
  -- =========================================================
  _G.TTD = _G.TTD or { byGUID={} }
  _G.TTD.byGUID = _G.TTD.byGUID or {}
  _G.TTD.sampleWindow = (cfg.TTD_SAMPLE_WINDOW or 6.0)
  _G.TTD.minSamples   = (cfg.TTD_MIN_SAMPLES or 3)
  _G.TTD.minLossFrac  = (cfg.TTD_MIN_LOSS_FRAC or 0.01)
  _G.TTD.maxReturn    = (cfg.TTD_MAX_RETURN or 999)

  function _G.TimeToDie(unit)
    unit = unit or "target"
    if not UnitExists(unit) or UnitIsDeadOrGhost(unit) then return nil end
    local guid = UnitGUID(unit); if not guid then return nil end

    local hp, mx = num(UnitHealth(unit)), num(UnitHealthMax(unit))
    if mx <= 0 or hp <= 0 then return nil end

    local st = _G.TTD.byGUID[guid]
    local t = now()

    if not st then
      _G.TTD.byGUID[guid] = { lastHP=hp, lastT=t, ema=nil, samples=0, lost=0, maxHP=mx, pred=nil }
      return nil
    end

    if mx ~= st.maxHP and mx > 0 then
      st.maxHP = mx; st.ema=nil; st.samples=0; st.lost=0; st.pred=nil
    end

    local dt = t - (st.lastT or t)
    if dt < (cfg.TTD_MIN_DT or 0.15) then return st.pred end

    local dh = (st.lastHP or hp) - hp
    st.lastHP, st.lastT = hp, t
    if dh <= 0 then return st.pred end

    st.samples = st.samples + 1
    st.lost = math.min(mx, st.lost + dh)

    local rate = dh / dt
    local alpha = dt / (_G.TTD.sampleWindow or 6.0)
    alpha = math.max((cfg.TTD_ALPHA_MIN or 0.15), math.min((cfg.TTD_ALPHA_MAX or 0.50), alpha))
    st.ema = st.ema and (st.ema*(1-alpha) + rate*alpha) or rate

    if st.samples < (_G.TTD.minSamples or 3) then return nil end
    if st.lost < (mx * (_G.TTD.minLossFrac or 0.01)) then return nil end
    if not st.ema or st.ema <= 0 then return nil end

    st.pred = math.min((_G.TTD.maxReturn or 999), hp / st.ema)
    return st.pred
  end
end -- end load-once

-- =========================================================
-- PER-TICK STATE (cheap) + pause/FD behavior
-- This is the part that runs every evaluation tick.
-- =========================================================
UHC = _G.UHC or UHC

if UHC.TickStart then UHC.TickStart() end

-- Pause
if _G.ShouldPauseRotation and _G.ShouldPauseRotation() then
  if _G.HasBuff and _G.HasBuff("player", (cfg.FEIGN_DEATH_NAME or "Feign Death")) then
    if (cfg.PAUSE_FD_CLEAR_TARGET ~= false) and UnitExists("target") then ClearTarget() end
    if (cfg.PAUSE_FD_PET_FOLLOW ~= false) and PetFollow then PetFollow() end
  end
  return true
end

-- Queue gate (prequeue window)
if UHC.QueueGate and UHC.QueueGate() then
  if cfg.QUEUE_GATE_BLOCKS_ROTATION ~= false then
    return true
  end
end

-- Custom target/HP (matches your init scripts)
if UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target") then
  PQR_CustomTarget = "target"
  PQR_CustomTargetHP = _G.CalculateHP and _G.CalculateHP("target") or nil
else
  PQR_CustomTarget = nil
  PQR_CustomTargetHP = nil
end

UHC.Target     = PQR_CustomTarget
UHC.TargetHP   = PQR_CustomTargetHP
UHC.EnemyCount = (_G.GetEnemyCount and _G.GetEnemyCount()) or 0

return false
