-- Firsts (SPEC §8, decided with the owner 31 Oct 2026): the first Adventurer of the fellowship to do something while
-- in it: reach level 10, 20 ... 60, fall, wear a rare or an epic item, ride a mount, hold 100 gold, bring a
-- profession to 150, 225 or 300, win a PvP kill. And light-hearted tallies: who has fallen most, run most dungeons,
-- turned in most quests.
-- Each addon notices only its own deeds (ns.char.deeds: the first time of each, in the game's server time) and shares
-- them with its state (Fellowship/Hero.lua, passed on like the rest), so every addon works out the same firsts and
-- nothing extra is sent. Only a deed done after joining counts (a newcomer at 25 takes no "first to 20"). Deeds from
-- before this version are unknown: an old fellowship's early firsts stay empty.
local _, ns = ...
local L = ns.L
local F = ns.Fellowship
local FS = { RECENT = 3600, JOIN_SLACK = 600 }
ns.Firsts = FS

FS.KEYS = { "lvl10", "lvl20", "lvl30", "lvl40", "lvl50", "lvl60", "fall", "rare", "epic", "mount", "gold100",
  "prof150", "prof225", "prof300", "pvp" }
FS.TALLIES = { "falls", "runs", "quests", "fire" }
local KNOWN = { fire = true, d1k = true } -- (deeds that are no medal: By the fire's moments, U353)
for _, k in ipairs(FS.KEYS) do KNOWN[k] = true end
FS.KNOWN = KNOWN

local GOLD100 = 100 * 10000 -- in copper
local PROF_TOPS = { 150, 225, 300 }

local function now() return GetServerTime and GetServerTime() or time() end
FS.Now = now -- (the deeds' clock, for the Discord board)

---------------------------------------------------------------------------
-- My own deeds and tallies
---------------------------------------------------------------------------
-- Kept for the fellowship you are in now, like the tallies: they start again in another one (kept for the character
-- for good, a fall in the first fellowship kept them from ever being first to fall in the next; code review of
-- 1 Nov 2026). Your own fellowship's, never the one you are a Friend of (U378: its pass wiped them; the release review
-- of 3.2.0).
function FS:Mine()
  local f = F:Home()
  local fid, d = f and f.id or nil, ns.char.deeds
  if type(d) ~= "table" or d.fid ~= fid then d = { fid = fid }; ns.char.deeds = d end
  return d
end

local function share() if ns.Hero and F:Current() then ns.Hero:Soon("deeds", 3, function() ns.Hero:SendState() end) end end

-- Notes a deed the first time it happens. Returns true when it is new.
function FS:Note(key, t)
  if not KNOWN[key] then return false end
  local d = self:Mine()
  if d[key] then return false end
  d[key] = t or now()
  share()
  return true
end

-- The tallies count in the fellowship you are in now (they start again in another one).
function FS:Count(kind)
  local f = F:Home()
  if not f then return end
  local t = ns.char.tally
  if type(t) ~= "table" or t.fid ~= f.id then t = { fid = f.id }; ns.char.tally = t end
  t[kind] = (t[kind] or 0) + 1
  share()
end

-- How many runs the History holds with this Adventurer in them (all there was to go by before each counted their own).
function FS:HistoryRuns(f, name)
  local n = 0
  for _, e in ipairs(f.history or {}) do
    if e.type == "run" and type(e.names) == "table" then
      for _, x in ipairs(e.names) do if x == name then n = n + 1; break end end
    end
  end
  return n
end

-- My dungeon runs, counted here like falls and quests, so every copy shows the same count: the History keeps only its
-- newest entries, and a copy passed on carries fewer. The first count starts from what my History holds. A run counts
-- once, however my name reached its History line: my own kill, another's report, or a line taken from another copy
-- (Clears:Merge; code review of 0.13.0). The visits counted are kept (tally.at: { key, time, last }), as the History
-- tells one visit from another (Clears.SAME_RUN).
FS.RUNS_KEPT = 120

local function myRun(e, me)
  if e.type ~= "run" or type(e.key) ~= "string" or type(e.names) ~= "table" then return false end
  for _, x in ipairs(e.names) do if x == me then return true end end
  return false
end

-- The tally for f, with what my History holds counted already (before anything new is added to it).
function FS:RunsSeen(f)
  if not f or f ~= F:Home() then return nil end -- (your own fellowship's tally only, U378)
  local t = ns.char.tally
  if type(t) ~= "table" or t.fid ~= f.id then t = { fid = f.id }; ns.char.tally = t end
  if t.runs == nil then t.runs = self:HistoryRuns(f, ns.Me()) end
  if type(t.at) ~= "table" then
    t.at = {}
    for _, e in ipairs(f.history or {}) do
      if myRun(e, ns.Me()) and #t.at < self.RUNS_KEPT then t.at[#t.at + 1] = { e.key, e.time, e.last or e.time } end
    end
  end
  return t
end

-- Counts the runs in my History with me in them that are not counted yet.
function FS:CountRuns(f)
  local t = self:RunsSeen(f)
  if not t then return end
  local me, gap, any = ns.Me(), ns.Clears.SAME_RUN, false
  for _, e in ipairs(f.history or {}) do
    if myRun(e, me) then
      local last, seen = e.last or e.time, nil
      for _, v in ipairs(t.at) do
        if v[1] == e.key and e.time < v[3] + gap and last > v[2] - gap then seen = v; break end
      end
      if seen then
        seen[2], seen[3] = math.min(seen[2], e.time), math.max(seen[3], last)
      else
        table.insert(t.at, 1, { e.key, e.time, last })
        while #t.at > self.RUNS_KEPT do table.remove(t.at) end
        t.runs = t.runs + 1
        any = true
      end
    end
  end
  if any then share() end
end

-- What goes with my state: my deeds, and my tallies in this fellowship.
function FS:State()
  local f, t = F:Current(), ns.char and ns.char.tally
  -- (Not to the fellowship you are a Friend of: a Friend is never in its firsts, and its copies keep what they have.)
  if f ~= F:Home() then return nil, nil end
  local tally = (f and type(t) == "table" and t.fid == f.id) and { falls = t.falls, quests = t.quests, runs = t.runs } or nil
  local deeds = {}
  for k, v in pairs(self:Mine()) do if KNOWN[k] then deeds[k] = v end end -- (not the fellowship's id)
  return deeds, tally
end

---------------------------------------------------------------------------
-- The fellowship's firsts and tallies (from what every Adventurer shares)
---------------------------------------------------------------------------
-- The firsts of f, newest first: { key, name, time }. Ties go to the name first in the alphabet.
function FS:List(f)
  local out = {}
  for _, key in ipairs(self.KEYS) do
    local best, bt
    for name, m in pairs(f.members) do
      local h = f.heroes and f.heroes[name]
      local t = h and type(h.deeds) == "table" and tonumber(h.deeds[key])
      -- (Not a Friend of the fellowship's: the firsts are a race between the counted Adventurers, SPEC §1.1.)
      if t and not m.friend and (not m.joined or t >= m.joined - self.JOIN_SLACK) then
        if not bt or t < bt or (t == bt and name < best) then best, bt = name, t end
      end
    end
    if best then out[#out + 1] = { key = key, name = best, time = bt } end
  end
  table.sort(out, function(a, b)
    if a.time ~= b.time then return a.time > b.time end
    return a.key < b.key
  end)
  return out
end

-- A level first its Adventurer brought in when joining (noted at the join time; U62): in the Chronicle's firsts, but
-- no toast and no Moment.
function FS:BroughtIn(f, x)
  local m = f.members[x.name]
  return x.key:find("^lvl") ~= nil and m ~= nil and m.joined == x.time
end

-- "Brannic is the first to reach level 20."
function FS.Text(x) return (L["FIRST_" .. x.key:upper()] or x.key):format(ns.Short(x.name)) end

-- The firsts nobody has yet, in the order of KEYS (the Chronicle's "Still open" medals).
function FS:Open(f)
  local have, out = {}, {}
  for _, x in ipairs(self:List(f)) do have[x.key] = true end
  for _, key in ipairs(self.KEYS) do if not have[key] then out[#out + 1] = key end end
  return out
end

-- Who is closest to an open level first ("lvl30"): the counted Adventurer (not a Friend of the fellowship, not one of
-- the Fallen) with the highest level still below it, and that level; ties go to the name first in the alphabet. nil
-- for the other firsts (only levels are shared as they grow), or when nobody counted is below it.
function FS:Closest(f, key)
  local target = tonumber(key:match("^lvl(%d+)$"))
  if not target then return nil end
  local best, bl
  for name in pairs(f.members) do
    if not ns.Journey:Uncounted(f, name) then
      local lvl = ns.Hero:Level(f, name)
      if lvl < target and (not bl or lvl > bl or (lvl == bl and name < best)) then best, bl = name, lvl end
    end
  end
  return best, bl
end

-- The tallies: for each kind the Adventurer with the most (more than none), { kind, name, n, top, all }: all everyone
-- with a count, most first (the tooltip), each with their place (rank: 1 + how many have more, so a tie shares it);
-- top those in the first three places (the Chronicle's podium: a tie drops nobody; #23, check of 26 Nov 2026). Within a
-- tie, the alphabet. Each Adventurer counts their own (dungeon runs from the History for an addon that sends none).
function FS:Tallies(f)
  local counts, per = { falls = {}, runs = {}, quests = {}, fire = {} }, {}
  for name in pairs(f.members) do
    local h = f.heroes and f.heroes[name]
    local t = h and type(h.tally) == "table" and h.tally or {}
    counts.falls[name], counts.quests[name] = tonumber(t.falls) or 0, tonumber(t.quests) or 0
    counts.runs[name] = tonumber(t.runs) or self:HistoryRuns(f, name)
    -- Most wins by the fire (U353): each one's campfire wins, and each game's on hover.
    counts.fire[name] = ns.Fireside:Wins(f, name)
    per[name] = name == ns.Self() and ns.char.cwg or (h and h.cwg)
  end
  local out = {}
  for _, kind in ipairs(self.TALLIES) do
    local all = {}
    for name, n in pairs(counts[kind]) do
      if n > 0 then all[#all + 1] = { name = name, n = n, per = kind == "fire" and per[name] or nil } end
    end
    table.sort(all, function(a, b)
      if a.n ~= b.n then return a.n > b.n end
      return a.name < b.name
    end)
    local top = {}
    for i, x in ipairs(all) do
      x.rank = (i > 1 and all[i - 1].n == x.n) and all[i - 1].rank or i
      if x.rank <= 3 then top[#top + 1] = x end
    end
    if #all > 0 then out[#out + 1] = { kind = kind, name = all[1].name, n = all[1].n, top = top, all = all } end
  end
  return out
end

-- The Chronicle's entries for the firsts (UI/Pages/Chronicle.lua): like History entries, newest first.
function FS:Entries(f)
  local out = {}
  for _, x in ipairs(self:List(f)) do
    out[#out + 1] = { type = "first", icon = "first", time = x.time, text = self.Text(x), key = x.key, who = x.name }
  end
  return out
end

-- A new first seen by this addon: a toast when it happened within the hour (joining or updating brings no flood).
-- Seen ones are kept per character and fellowship.
function FS:Check(f)
  f = f or F:Current()
  if not f or f.solo then return 0 end -- (on your own you are first at everything: U241)
  local seen = ns.char.firstsSeen
  if type(seen) ~= "table" or seen.fid ~= f.id then seen = { fid = f.id }; ns.char.firstsSeen = seen end
  local n = 0
  for _, x in ipairs(self:List(f)) do
    if seen[x.key] ~= x.name then
      seen[x.key] = x.name
      n = n + 1
      if now() - x.time <= self.RECENT and not self:BroughtIn(f, x) then
        ns:Toast("first", L.T_FIRST:format(ns.Short(x.name)), self.Text(x), "chronicle", { moment = "first:" .. x.key })
      end
    end
  end
  if n > 0 then ns:Fire("FIRSTS") end
  return n
end

---------------------------------------------------------------------------
-- Noticing my own deeds
---------------------------------------------------------------------------
-- What I wear: the first rare (blue) and epic (purple) item.
function FS:CheckGear()
  if not ns.Hero then return end
  for _, g in pairs(ns.Hero:MyGear()) do
    if (g.q or 0) >= 4 then self:Note("epic") elseif (g.q or 0) == 3 then self:Note("rare") end
  end
end

-- Gold and PvP kills count from what the addon saw first, so a rich or seasoned character gets no first for the
-- past: only crossing 100 gold, or a kill after that, counts.
function FS:CheckMoney()
  local money = GetMoney and GetMoney() or 0
  local before = self.money
  self.money = money
  if before and before < GOLD100 and money >= GOLD100 then self:Note("gold100") end
end

function FS:CheckPvP()
  if not GetPVPLifetimeStats then return end
  local kills = tonumber((GetPVPLifetimeStats())) or 0
  if ns.char.pvpBase == nil then ns.char.pvpBase = kills return end
  if kills > ns.char.pvpBase then self:Note("pvp") end
end

-- A profession passing 150, 225 or 300 (the skill this addon saw first is the start).
function FS:CheckProfessions()
  if not (GetProfessions and GetProfessionInfo) then return end
  ns.char.profSeen = type(ns.char.profSeen) == "table" and ns.char.profSeen or {}
  local p1, p2 = GetProfessions()
  for _, i in ipairs({ p1, p2 }) do
    local name, _, skill = GetProfessionInfo(i)
    skill = tonumber(skill)
    if name and skill then
      local was = ns.char.profSeen[name]
      if was then
        for _, top in ipairs(PROF_TOPS) do if was < top and skill >= top then self:Note("prof" .. top) end end
      end
      ns.char.profSeen[name] = skill
    end
  end
end

-- A riding mount of your own (U61): the game says mounted on a flight path too, so a taxi or a vehicle (a boat, a
-- siege engine) gives nothing. In WoW Forever the first riding mount comes at level 40.
function FS:CheckMount()
  if not (IsMounted and IsMounted()) then return end
  if UnitOnTaxi and UnitOnTaxi("player") then return end
  if (UnitInVehicle and UnitInVehicle("player")) or (UnitHasVehicleUI and UnitHasVehicleUI("player")) then return end
  self:Note("mount")
end

-- Coming in at or past a level (U62): founding or joining at level 12 gives the level 10 first, at the moment you came
-- in (your join time), so whoever was in the fellowship first takes it when several are past it. Taken quietly: no
-- toast for levels you brought with you (FS:Check).
function FS:NoteLevelsBroughtIn()
  local f = F:Current()
  local m = f and f.members[ns.Me()]
  local lvl = (ns.Dev and ns.Dev.myLevel) or UnitLevel("player") or 0
  if not m or m.friend then return end
  for _, key in ipairs(self.KEYS) do
    local at = tonumber(key:match("^lvl(%d+)$"))
    if at and lvl >= at then self:Note(key, m.joined or now()) end
  end
end

-- My death: the first to fall, the tally, and "FELL" for a survival challenge (Fellowship/Challenges.lua records it
-- in the fellowship). The only place the addon notices a death.
function FS:Fell()
  self:Note("fall")
  self:Count("falls")
  ns:Fire("FELL")
end

ns:On("LOGIN", function()
  FS.money = GetMoney and GetMoney() or 0
  ns.After(8, function()
    FS:CheckGear(); FS:CheckMount(); FS:CheckPvP(); FS:CheckProfessions()
    FS:Check()
  end)
end)
ns:RegisterEvent("PLAYER_LEVEL_UP", function(_, level)
  level = tonumber(level)
  if level and level % 10 == 0 and level >= 10 and level <= 60 then FS:Note("lvl" .. level) end
end)
ns:RegisterEvent("PLAYER_DEAD", function() FS:Fell() end)
ns:On("JOINED", function() FS:NoteLevelsBroughtIn() end)
ns:RegisterEvent("QUEST_TURNED_IN", function() FS:Count("quests") end)
ns:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function() FS:CheckGear() end)
ns:RegisterEvent("PLAYER_MONEY", function() FS:CheckMoney() end)
ns:RegisterEvent("PLAYER_MOUNT_DISPLAY_CHANGED", function() FS:CheckMount() end)
ns:RegisterEvent("PLAYER_PVP_KILLS_CHANGED", function() FS:CheckPvP() end)
ns:RegisterEvent("SKILL_LINES_CHANGED", function() FS:CheckProfessions() end)
-- Another Adventurer's deeds arrive with their state.
ns:On("HEROES", function() FS:Check() end)
