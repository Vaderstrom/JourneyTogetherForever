-- WoW Forever's camps (U328-U332; SPEC §4.9b): Cooking lights a campfire and up to its places of camp features, one
-- each, are brought by the players near it (Data/Camp.lua has the facts).
--   Our camp (U328)       from everyone's recipes (CRAFTS) and skill: the fire, who brings which feature, what nobody can
--   Come to my camp (U329) lighting a campfire (its spell, or a spell named so: both paths, the probe tells) sends CAMP to
--                         the others online in the same party or raid, or zone; they get one banner, with Show on map;
--                         once per fire, not in a fight or an instance (addon messages wait there anyway)
--   A camp moment (U331)  the whole fellowship at one campfire (in your group, near you, while you sit there): a moment,
--                         found by each Adventurer's addon there, with the group photo
--   Camp milestones (U332) Data/Presets.lua's camp goals: a tick the Leader's addon makes when the fellowship has done it
--                         (someone knows the item's recipe, everyone can bring a feature, the camp moment); every addon
--                         shows it done as soon as it is, and an older one once ticked
local _, ns = ...
local L = ns.L
local F, Comm, Hr, Cr = ns.Fellowship, ns.Comm, ns.Hero, ns.Crafting
-- FIRE_FROM: the release that brings By the fire; any before it (a hotfix of 2.1.1 too) sends no word of a fire.
-- Change it if that release ships under another number.
local Cp = { CHECK = 10, TIER1 = 11, OLD = 15 * 60, FIRE_FROM = "2.2.0" }
ns.Camp = Cp

local function dname(key) local d = ns.Dungeon(key); return d and d[2] or key end
local function playing(f) return f ~= nil and f == F:Current() and ns.Me() == ns.Self() and not f.sample and not f.solo end
local secret = ns.Secret

-- Where an item's blueprint is: "Gilnid, The Deadmines"; a tier-1 feature or the first fire: the trainer.
function Cp.Where(x)
  if x.boss then return L.CAMP_WHERE:format(x.boss, dname(x.dungeon)) end
  return x.tier == 1 and L.CAMP_WHERE_QUEST or L.CAMP_WHERE_TRAINER
end

---------------------------------------------------------------------------
-- Our camp (U328)
---------------------------------------------------------------------------
-- { fires = { { key, item, places, who, where } }, features = { tier-1: { key, item, line, who, learn } },
--   bigger = { tier 2 and 3: { key, item, line, tier, who, where } }, gapLine, places, canBring, of }
-- who: the Adventurers who know its recipe; learn: those with its profession at the skill, without it (the Friends
-- count, the Fallen not, as on the Crafting page).
function Cp:Ours(f)
  local index = Cr:Index(f)
  local o = { fires = {}, features = {}, bigger = {}, places = 0, canBring = 0, of = self.TIER1 }
  for _, x in ipairs(ns.CAMP_FIRES) do
    local who = index[x.item] or {}
    if #who > 0 then o.places = math.max(o.places, x.places) end
    o.fires[#o.fires + 1] = { key = x.key, item = x.item, places = x.places, who = who, where = Cp.Where(x) }
  end
  local skilled = {}
  for _, p in ipairs(Cr:Professions(f)) do
    for _, w in ipairs(p.list) do
      if w.s >= ns.CAMP_SKILL[1] then skilled[p.id] = skilled[p.id] or {}; table.insert(skilled[p.id], w.name) end
    end
  end
  local gaps = {}
  for _, x in ipairs(ns.CAMP_FEATURES) do
    local who = x.item and index[x.item] or {}
    if x.tier == 1 then
      local knows, learn = {}, {}
      for _, n in ipairs(who) do knows[n] = true end
      for _, n in ipairs(skilled[x.line] or {}) do if not knows[n] then learn[#learn + 1] = n end end
      o.features[#o.features + 1] = { key = x.key, item = x.item, line = x.line, who = who, learn = learn }
      if #who > 0 or #learn > 0 then
        o.canBring = o.canBring + 1
      else
        gaps[#gaps + 1] = L.CAMP_GAP_ONE:format(L["CAMP_" .. x.key:upper()], L[ns.PROF_BY_LINE[x.line][2]])
      end
    else
      o.bigger[#o.bigger + 1] = { key = x.key, item = x.item, line = x.line, tier = x.tier, who = who, where = Cp.Where(x) }
    end
  end
  o.gapLine = #gaps > 0 and L.CAMP_GAPS:format(table.concat(gaps, ", ")) or nil
  return o
end

-- Our camp's row on the Crafting page: "A campfire with 3 places · we can bring 7 of 11 camp features".
function Cp:Row(f)
  local o = self:Ours(f)
  if o.places == 0 then return L.CAMP_ROW_NONE:format(o.canBring, o.of) end
  return L.CAMP_ROW:format(o.places, o.canBring, o.of)
end

-- Camp before a dungeon (U330): the features the fellowship can bring, "Mana Well, Sharpening Wheel" (at most four),
-- or nil when it can bring none or cannot light a fire.
function Cp:BeforeLine(f)
  local o = self:Ours(f)
  if o.places == 0 then return nil end
  local names = {}
  for _, x in ipairs(o.features) do
    if #x.who > 0 and #names < 4 then names[#names + 1] = Cr.ItemName(x.item) or L["CAMP_" .. x.key:upper()] end
  end
  return #names > 0 and table.concat(names, ", ") or nil
end

---------------------------------------------------------------------------
-- At a campfire
---------------------------------------------------------------------------
-- One of my auras by its spell ID, or nil (none, or the game keeps it from addons). By the fire reads it too.
function Cp.Aura(id)
  local A = C_UnitAuras
  if not (A and A.GetPlayerAuraBySpellID) then return nil end
  local ok, a = pcall(A.GetPlayerAuraBySpellID, id)
  if ok and not secret(a) then return a end
  return nil
end

---------------------------------------------------------------------------
-- Come to my camp (U329)
---------------------------------------------------------------------------
-- The fire a spell lights, or nil: by its ID, else (another ID than the research's) by its name.
function Cp.FireOf(spell)
  if secret(spell) then return nil end
  for _, x in ipairs(ns.CAMP_FIRES) do if x.spell == spell then return x end end
  local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell)
  if type(name) == "string" and not secret(name) and name:lower():find(L.CAMP_SPELL_WORD, 1, true) then
    for _, x in ipairs(ns.CAMP_FIRES) do
      if name:lower():find(L["CAMP_" .. x.key:upper() .. "_WORD"], 1, true) then return x end
    end
    return ns.CAMP_FIRES[1]
  end
  return nil
end

-- Where I am: map, x and y (0-100), or nil.
local function here()
  local M = C_Map
  local map = M and M.GetBestMapForUnit and M.GetBestMapForUnit("player")
  local pos = map and M.GetPlayerMapPosition and M.GetPlayerMapPosition(map, "player")
  if not (pos and pos.GetXY) then return nil end
  local x, y = pos:GetXY()
  if secret(x) or secret(y) or not (x and y) then return nil end
  return map, math.floor(x * 1000 + 0.5) / 10, math.floor(y * 1000 + 0.5) / 10
end
Cp.Here = here

-- Who gets it: the others online in my party or raid, or in my zone (as of their last state). wide: every other
-- Adventurer online, for By the fire's word (Fs:Announce): a zone is as of their last state, up to five minutes old, so
-- two who came to one fire together, not grouped, never heard of each other (the players of 3.0.0, 3 Dec 2026); where
-- they sit decides at their end (Fs:Present). The Come to my camp banner stays with party, raid and zone.
function Cp:Near(f, wide)
  local out, zone, group = {}, GetZoneText and GetZoneText(), {}
  if not wide then for _, n in ipairs(ns.Clears:GroupHeroes(f)) do group[n] = true end end
  for _, n in ipairs(Hr:Reachable(f)) do
    local h = Hr:Get(f, n)
    if Hr:Online(f, n) and not ns.Challenges:Fallen(f, n)
      and (wide or group[n] or (h and h.zone ~= nil and h.zone == zone)) then
      out[#out + 1] = n
    end
  end
  table.sort(out)
  return out
end

-- I lit a campfire: the others near get one banner. Not in a fight or an instance.
function Cp:Lit(fire)
  local f = F:Current()
  if not (playing(f) and fire) or InCombatLockdown() or IsInInstance() then return false end
  local map, x, y = here()
  local to = self:Near(f)
  if #to == 0 then return false end
  Comm:SendAll(to, "CAMP", { fid = f.id, zone = GetZoneText(), map = map, x = x, y = y, places = fire.places,
    t = GetServerTime() }, false, false)
  return true
end

ns:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spell)
  if unit ~= "player" or secret(spell) then return end
  local fire = Cp.FireOf(spell)
  if fire then
    local map, x, y = here()
    -- (By the fire's header names whose fire it is and how long it lasts: UI/Fireside.lua.)
    Cp.lastLit = { spell = spell, key = fire.key, t = GetServerTime(), map = map, x = x, y = y }
    Cp:Lit(fire)
  end
end)

-- A banner for each fire once (the same message heard twice, or late, shows nothing more). fires: the last each
-- Adventurer told of, for By the fire's header.
Cp.seen, Cp.fires = {}, {}
function Cp:Heard(sender, d)
  if InCombatLockdown() or IsInInstance() then return false end
  local id, now = sender .. "\t" .. tostring(d.t), GetServerTime()
  if self.seen[id] then return false end
  -- (Kept a fire's life: one heard again after that is old anyway.)
  for k, t in pairs(self.seen) do if now - t > self.OLD then self.seen[k] = nil end end
  self.seen[id] = now
  -- (A fire lasts 15 minutes: a banner for one lit before that, held back, would point at nothing.)
  if tonumber(d.t) and now - d.t > self.OLD then return false end
  local zone = type(d.zone) == "string" and d.zone:sub(1, 60) or ""
  local x, y, map = tonumber(d.x), tonumber(d.y), tonumber(d.map)
  if tonumber(d.t) then self.fires[sender] = { t = tonumber(d.t), map = map, x = x, y = y } end
  local marks = x and y and ns.QuestLists:Marks({ start = { x = x, y = y, zone = zone, map = map, by = ns.Short(sender) },
    name = L.CAMP_LIT_MARK:format(ns.Short(sender)) }) or nil
  if marks and #marks == 0 then marks = nil end
  if marks then marks.title = L.CAMP_LIT_MARK:format(ns.Short(sender)) end
  -- (A company toast: Settings' right page has no room for another line, and both ask you to join an Adventurer.)
  ns:Toast("company", L.CAMP_LIT_TITLE:format(ns.Short(sender)), L.CAMP_LIT_TEXT:format(zone, tonumber(d.places) or 3),
    "crafting", { kicker = L.CAMP_LIT_KICKER, icon = "Interface\\Icons\\Spell_Fire_Fire", map = marks,
    slip = true }) -- (a parchment slip in Frame too, U346)
  return true
end

Comm:On("CAMP", function(sender, d)
  if type(d) ~= "table" then return end
  local f = F:Get(d.fid)
  if not (f and f == F:Current() and f.members[sender] and sender ~= ns.Me()) then return end
  Cp:Heard(sender, d)
end)

---------------------------------------------------------------------------
-- A camp moment (U331) and the camp milestones (U332)
---------------------------------------------------------------------------
-- The whole fellowship at my fire: every Adventurer who counts sits at the one I am by, as By the fire knows it (their
-- word, on my map and close). Returns their names, or nil.
function Cp:Together(f)
  local Fs = ns.Fireside
  if not (playing(f) and Fs:ByFire()) then return nil end
  local all = ns.Journey:Pacing(f)
  if #all < 2 then return nil end
  local near = {}
  for _, n in ipairs(Fs:Present(f)) do near[n] = true end
  -- (An Adventurer on a release before By the fire: in my group and in range, as before it.)
  local raid = IsInRaid and IsInRaid()
  for i = 1, raid and 40 or 4 do
    local unit = (raid and "raid" or "party") .. i
    local name = ns.UnitFull(unit)
    local h = name and f.heroes and f.heroes[name]
    if h and Cp.NoFire(h.ver) then
      local ok, inRange = pcall(UnitInRange or error, unit)
      if ok and not secret(inRange) and inRange == true then near[name] = true end
    end
  end
  for _, n in ipairs(ns.Dev and ns.Dev.group or {}) do near[n] = true end
  near[ns.Me()] = true
  for _, n in ipairs(all) do if not near[n] then return nil end end
  return all
end

-- An addon version from before By the fire ("2.1.1"; a development copy's is none of them).
function Cp.NoFire(ver) return ns.ParseVersion(ver) ~= nil and ns.NewerVersion(Cp.FIRE_FROM, ver) end

-- The first time: a moment, a banner with Take the group photo, and the milestone's tick (the Leader's addon).
function Cp:Check()
  if InCombatLockdown() or IsInInstance() then return false end
  local f = F:Current()
  local names = self:Together(f)
  if not names then return false end
  local m = ns.Moments:Add(f, { id = "camp", k = "camp", time = time(), names = names })
  self:Tick(f)
  if not m then return false end
  ns:Toast("first", L.MO_CAMP, L.MO_CAMP_TEXT, "chronicle", { kicker = L.MO_CAMP_KICKER, moment = "camp",
    actions = { { L.CAMP_PHOTO, function() if ns.Photo then ns.Photo:Open() end end } } })
  return true
end

-- While I sit at a fire, the check every CHECK seconds; it stops when I leave it.
local function watch()
  if Cp.ticker or not ns.Fireside:ByFire() then return end
  Cp.ticker = C_Timer.NewTicker(Cp.CHECK, function()
    if not ns.Fireside:ByFire() then Cp.ticker:Cancel(); Cp.ticker = nil return end
    Cp:Check()
  end)
end
-- (By the fire's word that I came to one, also at a login by it; and after a fight, when its aura may not have read.)
ns:On("FIRESIDE", function(what) if what == "here" then watch() end end)
ns:RegisterEvent("PLAYER_REGEN_ENABLED", watch)

-- Who can make each item (Crafting:Index), once a frame: the camp goals ask for it once per milestone.
local function index(f)
  local c, t = Cp.index, GetTime()
  if not (c and c.f == f and c.t == t) then c = { f = f, t = t, v = Cr:Index(f) }; Cp.index = c end
  return c.v
end

-- A camp goal's progress (Rules/Milestones.lua): { done, text } for a camp milestone's id, or nil.
function Cp:Goal(f, id)
  local g = ns.CAMP_GOAL_BY_ID and ns.CAMP_GOAL_BY_ID[id]
  if not g then return nil end
  if g.camp == "moment" then
    -- (The kept list, not Moments:Find: that checks the moments, which asks for this progress again.)
    local done = false
    for _, m in ipairs(f.moments and f.moments.list or {}) do done = done or m.id == "camp" end
    return { done = done, text = done and L.MS_CAMP_DONE_MOMENT or L.MS_CAMP_MOMENT_HINT }
  end
  if g.camp == "bring" then
    local counted, have, knows = ns.Journey:Pacing(f), 0, {}
    local idx = index(f)
    for _, x in ipairs(ns.CAMP_FEATURES) do
      if x.tier == 1 and x.item then for _, n in ipairs(idx[x.item] or {}) do knows[n] = true end end
    end
    for _, n in ipairs(counted) do if knows[n] then have = have + 1 end end
    return { done = #counted > 0 and have >= #counted, text = L.MS_HEROES:format(have, #counted) }
  end
  local x = ns.CAMP_BY_KEY[g.camp]
  local who = x and x.item and index(f)[x.item] or {}
  if #who > 0 then return { done = true, text = L.MS_CAMP_KNOWN:format((ns.Clears.AndList(who))) } end
  return { done = false, text = x and Cp.Where(x) or "" }
end

-- The Leader's addon ticks the camp milestones the fellowship has done, so an older addon shows them done too.
function Cp:Tick(f)
  if not (playing(f) and ns.Permissions.Rank(f, ns.Me()) == "leader") then return end
  for _, ch in ipairs(f.journey.chapters) do
    for _, m in ipairs(ch.milestones or {}) do
      if m.kind == "tick" and not (f.ticks and f.ticks[m.id]) then
        local g = self:Goal(f, m.id)
        if g and g.done then F:Tick(m.id, true) end
      end
    end
  end
end
ns:On("HEROES", function(_, what) if what == "crafts" then Cp.index = nil; Hr:Soon("campTick", 5, function() Cp:Tick(F:Current()) end) end end)
