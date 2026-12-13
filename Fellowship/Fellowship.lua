-- The fellowship: state, creation and changes (docs/ARCHITECTURE.md §1–2).
-- Every change is an "op". The Hero who makes it applies it, raises the version (f.v) and sends it to the
-- other Heroes (Fellowship/Sync.lua). Everyone checks the sender's rank (Rules/Permissions.lua) before applying.
local _, ns = ...
local L = ns.L
local P, R = ns.Permissions, ns.Rules
local F = { pendingJoin = {} }
ns.Fellowship = F

F.CHRONICLE_MAX = 50
F.ROLES = { Tank = true, Healer = true, DPS = true }

function F:Get(id) return id and ns.db.fellowships[id] or nil end

-- This character's fellowship (nil when none, or when it was disbanded or this character is no longer in it). Without
-- one, the journey on your own (U241): ns.char.solo, this character's only and never sent.
-- A Friend of another fellowship too (U378, SPEC §1.2): that one in its scope (ns.InScope: its messages and timers),
-- and for the book's clicks while the book shows it (Fellowship/Watch.lua, WT:OpenFriend).
function F:Current()
  -- While the book draws another character's fellowship (Fellowship/Watch.lua): that one.
  local W = ns.Watch
  if W and W.rendering then return W:Fellowship() end
  if ns.char.friendOf then
    local s = ns.scope
    if s == "friend" or (s == nil and W and W.active and W.friend and W.fid == ns.char.friendOf and ns.Window and ns.Window:IsOpen()) then
      return self:FriendOf()
    end
  end
  return self:Home()
end

-- The fellowship this character is an Adventurer of (or a Friend, with no other), or the journey on its own.
function F:Home()
  local f = self:Get(ns.char.fellowshipId)
  if f and not f.disbanded and f.members[ns.Me()] then return f end
  local s = ns.char.solo
  if type(s) == "table" and type(s.members) == "table" and s.members[ns.Me()] then return s end
  return nil
end

-- The other fellowship this character is a Friend of (U378), or nil.
function F:FriendOf()
  local id = ns.char.friendOf
  local f = id and id ~= ns.char.fellowshipId and self:Get(id)
  if f and not f.disbanded and f.members[ns.Me()] then return f end
  return nil
end

-- The fellowships this character sends its own news to (its state, gear, quests), each run in its scope: its own and
-- the one it is a Friend of; with to, only those to is in.
function F:Mine(to)
  local out = {}
  local h, b = self:Home(), self:FriendOf()
  if h and (not to or h.members[to]) then out[#out + 1] = h end
  if b and (not to or b.members[to]) then out[#out + 1] = b end
  return out
end
function F:ScopeOf(f) return f ~= nil and f == self:FriendOf() and "friend" or "home" end
-- fn(f) for each of F:Mine(to), in its scope.
function F:EachMine(to, fn)
  for _, f in ipairs(self:Mine(to)) do ns.InScope(self:ScopeOf(f), fn, f) end
end

-- In a fellowship of your own with others (not the journey on your own), whichever the book shows.
function F:InHome()
  local h = self:Home()
  return h ~= nil and not h.solo
end

-- The fellowship this character is in with others: not the journey on your own (invites, restoring, the guides).
function F:Real()
  local f = self:Current()
  return f and not f.solo and f or nil
end

-- On your own (U241, the roadmap review of 17 Nov 2026): a journey of one from the WoW Forever preset, on this
-- character. Its chapter follows your level (Rules/Journey.lua) and one run of yours clears a dungeon. Founding or
-- joining a fellowship replaces it.
function F:Solo()
  if self:Current() then return nil end
  return self:Create({ solo = true, name = L.SOLO, preset = "forever" })
end

function F:Count(f)
  local n = 0
  for _ in pairs(f.members) do n = n + 1 end
  return n
end

-- The Adventurers and the Friends of the fellowship apart (the Adventurers page counts them so, SPEC §1.1).
function F:Friends(f)
  local n = 0
  for _, m in pairs(f.members) do if m.friend then n = n + 1 end end
  return n
end
function F:Adventurers(f) return self:Count(f) - self:Friends(f) end

-- Sorted member names: the leader, then the Adventurers, each by name.
function F:Members(f)
  local list = {}
  for name in pairs(f.members) do list[#list + 1] = name end
  local function order(n) return n == f.leader and 0 or 1 end
  table.sort(list, function(a, b)
    if order(a) ~= order(b) then return order(a) < order(b) end
    return a < b
  end)
  return list
end

-- About this character, shared when founding or joining (until M3 shares it live).
function F:MyInfo()
  local _, class = UnitClass("player")
  local guild, _, rankIndex = GetGuildInfo("player")
  -- (/jtf debug level: the pretend level, as Hero:MyState sends it; the tour founds its fellowship at level 1.)
  local level = (ns.Dev and ns.Dev.myLevel) or UnitLevel("player")
  return { class = class, level = level, guild = guild, gm = guild ~= nil and rankIndex == 0 or nil }
end

-- The fellowship's own story (the History page, UI/Pages/History.lua): f.chronicle = { { text, time, k, who } },
-- newest first. k says what happened (lines written before 29 Oct 2026 have none); who is the Adventurer it is about.
-- The History page's filter of each k; "journey" lines (changes to clears and milestones) show under All only, as
-- the Chronicle has them too.
F.LOG_GROUP = {
  founded = "members", invited = "members", joined = "members", left = "members", removed = "members", swap = "members",
  leads = "members", swapleader = "members", takeover = "members", reclaim = "members",
  rules = "rules", journey = "rules", renamed = "rules", vote = "rules", votepassed = "rules",
  gather = "events", gathercancel = "events", tstart = "events", champion = "events", tcancel = "events",
  marked = "journey", undid = "journey", reopened = "journey", ticked = "journey", unticked = "journey",
}
-- The icon of each kind of line, on the History page and the Overview's Since last time (older lines without a kind:
-- the page's own).
F.LOG_ICON = {
  founded = "toast_chapter", invited = "inbox", joined = "heroes", swap = "heroes", left = "bn_away", removed = "bn_away",
  leads = "manage", swapleader = "manage", takeover = "manage", reclaim = "manage",
  rules = "rules", journey = "admin", renamed = "rules", vote = "rules", votepassed = "rules",
  gather = "gatherings", gathercancel = "gatherings", tstart = "tourney", champion = "tourney", tcancel = "tourney",
  marked = "hist_mark", undid = "hist_undo", reopened = "hist_undo", ticked = "hist_mark", unticked = "hist_undo",
}
-- Newest first, in one order on every copy whatever order the changes came in (the soak test of 17 Nov 2026: two
-- copies at the same version held the same lines in another order): by time, then who; one Adventurer's lines of the
-- same second as they came, the newest first. (SNAPM's merge sorts the same way, Fellowship/Sync.lua.)
local function above(e, x)
  local te, tx = tonumber(e.time) or 0, tonumber(x.time) or 0
  if te ~= tx then return te > tx end
  return (e.who or "") <= (x.who or "")
end
function F:Log(f, text, t, k, who)
  local e, i = { text = text, time = t or time(), k = k, who = who }, 1
  while f.chronicle[i] and not above(e, f.chronicle[i]) do i = i + 1 end
  table.insert(f.chronicle, i, e)
  while #f.chronicle > self.CHRONICLE_MAX do table.remove(f.chronicle) end
end
-- The fellowship goes back to chapter n (Undo clear, Back to this chapter), with its Chronicle line.
function F:Reopen(f, n, t, by)
  ns.Journey:Reopen(f, n)
  self:Log(f, L.CHR_REOPENED:format(ns.Journey.Roman(n), f.journey.chapters[n].name), t, "reopened", by)
end
-- Everyone to the cap first on, while the fellowship stands past a chapter whose cap not every counted Hero has
-- reached (J:CapBack; the owner, 17 Nov 2026: 1.10.0 left it in Chapter III when the rule was turned on): the Leader
-- takes it back there with Back to this chapter's op, so every copy goes back by one decision. Each time the Leader
-- sees the rule turned on: when it changes, or after login (a vote passed while away; a fellowship 1.10.0 left ahead).
-- After login only once another Adventurer has been heard (their copy brings the Leader's rules and the levels they
-- know up to date: a vote may have turned the rule off meanwhile), and never while a draft waits (as Back to this
-- chapter); until then it looks again as news comes (the release review of 17 Nov 2026). Then on the best levels
-- known, so the fellowship does go back (the owner, 17 Nov 2026: "make sure that the chapter actually moves back").
-- shortcut: a level nobody has heard since its Adventurer last played may be old; Back on it moves forward again as soon
-- as they are heard at the cap (J:Done). A new Leader checks once too.
function F:CapBackCheck()
  local f = self:Current()
  if not f or f.sample or f.leader ~= ns.Me() or not self.since then return end
  ns.db.capFirstSeen = ns.db.capFirstSeen or {}
  local on = f.rules.capFirst and true or false
  if on and not ns.db.capFirstSeen[f.id] then
    local A = ns.AdminDraft
    if (A and A.jd and A.fid == f.id) or not (self.rulesKnown or self:HeardSince(f, self.since)) then return end
    ns.db.capFirstSeen[f.id] = true -- (first: the op's news runs this again)
    local back = ns.Journey:CapBack(f)
    if back and not self:Do({ k = "back", n = back }) then ns.db.capFirstSeen[f.id] = false end
    return
  end
  ns.db.capFirstSeen[f.id] = on
end
-- Has another Adventurer been heard since t (the Leader's login)?
function F:HeardSince(f, t)
  for _, name in ipairs(self:Members(f)) do
    if name ~= ns.Me() and ns.Hero:LastHeard(f, name) >= t then return true end
  end
  return false
end
-- The rules changed (published, or a vote passed); was: the rules before, op: the change. (After the change: an op in
-- an op.)
function F:RulesChanged(f, was, op)
  self:OwnPaceChanged(f, was, op)
  if (not f.rules.capFirst) ~= (not was.capFirst) and f.leader == ns.Me() then
    self.rulesKnown = true -- (changed here, now: the rules are known without waiting for news)
    ns.After(0, function() self:CapBackCheck() end)
  end
end
-- Own pace turned on or off (U375): where everyone starts, as the change's maker saw it (F.Claim). On: each in the
-- chapter of their level, never behind the fellowship's chapter today (worked out by the rules before). Off: the
-- fellowship goes to the chapter of the counted Adventurer furthest behind.
function F:OwnPaceChanged(f, was, op)
  local J = ns.Journey
  local on, before = f.rules.ownPace == true, was.ownPace == true
  if on == before or f.solo or type(op) ~= "table" then return end
  if on then
    local from = F.Claim(op, "opf", function()
      local now = f.rules
      f.rules = was
      local cur = J:CurrentIndex(f)
      f.rules = now
      local t = {}
      for name in pairs(f.members) do t[name] = math.max(cur, J:LevelChapter(f, ns.Hero:Level(f, name))) end
      return t
    end)
    for name, m in pairs(f.members) do
      local n = type(from) == "table" and tonumber(from[name])
      m.from, m.catching = n and math.floor(n) or nil, nil
    end
  else
    local back = tonumber(F.Claim(op, "opb", function()
      local low
      for _, name in ipairs(J:Counted(f)) do low = math.min(low or math.huge, J:ChapterOf(f, name)) end
      return low or J:Reached(f)
    end))
    if back then
      f.reached = ns.Clamp(math.floor(back), 1, #f.journey.chapters + 1)
      f.reopenV = f.v + 1
    end
  end
end
ns:On("LOGIN", function() F.since, F.rulesKnown = time(), nil; F:CapBackCheck(); F:CheckFriendOf() end)
-- While it waits: once a second at most, after the news is stored (not an op inside another); a level heard, or the
-- journey published (the draft it waited for).
local capBackSoon
local function capBackSoonCheck()
  local f = F:Current()
  if capBackSoon or not (f and f.rules.capFirst and f.leader == ns.Me()) or (ns.db.capFirstSeen or {})[f.id] then return end
  capBackSoon = true
  ns.After(1, function() capBackSoon = nil; F:CapBackCheck() end)
end
ns:On("HEROES", capBackSoonCheck)
ns:On("FELLOWSHIP", capBackSoonCheck)

-- The chronicle as the pages show it: the same line in a row once, with a count ("× 4"). (Seen in the UI tour.)
-- { { text, time, n, k } }, newest first, at most max; group: only the lines of that History filter.
function F:ChronicleView(f, max, group)
  local out, seen = {}, {}
  for _, e in ipairs(f.chronicle) do
    if not group or self.LOG_GROUP[e.k] == group then
      -- The same line on the same day is one line with "× 2", even with other lines between (U90: a Leader who
      -- publishes the rules a few times in an evening).
      local key = tostring(e.text) .. "\0" .. date("%Y-%m-%d", tonumber(e.time) or 0)
      local same = seen[key]
      if same then same.n = same.n + 1
      else
        if #out >= max then break end
        out[#out + 1] = { text = e.text, time = e.time, n = 1, k = e.k }
        seen[key] = out[#out]
      end
    end
  end
  for _, e in ipairs(out) do if e.n > 1 then e.text = L.CHR_TIMES:format(e.text, e.n) end end
  return out
end

local function validBanner(color)
  for _, b in ipairs(ns.BANNERS) do if b[2] == color then return true end end
  return false
end

-- An emblem: a game icon name (see ns.Emblems).
local function validEmblem(e) return ns.Emblems:Valid(e) end

local function cleanName(text)
  text = type(text) == "string" and strtrim(text) or ""
  if text == "" or #text > 48 then return nil end
  return text
end

-- History entries as the pages and the Discord board read them: each with a type and a time, numbers as numbers, a
-- run with its dungeon and lists. One that is not is left out (a chapter number as text broke the board at logout;
-- code review, 30 Oct 2026).
local function cleanHistory(list)
  local out = {}
  for _, e in ipairs(type(list) == "table" and list or {}) do
    if type(e) == "table" and type(e.type) == "string" and tonumber(e.time) and (e.type ~= "run" or type(e.key) == "string") then
      for _, k in ipairs({ "time", "last", "ch", "of", "need", "bossesKilled", "bossesOf" }) do e[k] = tonumber(e[k]) end
      if type(e.text) ~= "string" then e.text = nil end
      if e.type == "run" then
        for _, k in ipairs({ "names", "cleared", "killed" }) do if type(e[k]) ~= "table" then e[k] = {} end end
      end
      out[#out + 1] = e
    end
  end
  return out
end

F.CleanHistory = cleanHistory

-- Fills in anything missing, so a copy from another Hero (or an older version) is safe to use.
function F:Sanitize(f)
  if type(f) ~= "table" or type(f.id) ~= "string" or type(f.leader) ~= "string" or type(f.members) ~= "table" then return nil end
  f.v = tonumber(f.v) or 0
  f.name = cleanName(f.name) or L.ADDON_NAME
  f.color = validBanner(f.color) and f.color or ns.BANNERS[1][2]
  f.emblem = validEmblem(f.emblem) and f.emblem or ns.Emblems:First()
  -- Stewards are gone (two ranks, 27 Oct 2026): an old copy's officers are Adventurers.
  f.officers = {}
  f.invites = type(f.invites) == "table" and f.invites or {}
  f.inviteFrom = type(f.inviteFrom) == "table" and f.inviteFrom or {}
  -- Invited as a Friend of the fellowship (SPEC §1.1): name = true.
  f.inviteFriend = type(f.inviteFriend) == "table" and f.inviteFriend or {}
  f.rules = R.Clean(f.rules)
  f.chronicle = type(f.chronicle) == "table" and f.chronicle or {}
  f.heroes = type(f.heroes) == "table" and f.heroes or {}
  f.runs = type(f.runs) == "table" and f.runs or {}
  f.kills = type(f.kills) == "table" and f.kills or {}
  if type(f.tourney) ~= "table" then f.tourney = nil end
  f.gatherings = type(f.gatherings) == "table" and f.gatherings or {}
  f.votes = type(f.votes) == "table" and f.votes or {}
  f.reached = tonumber(f.reached) and math.floor(f.reached) or nil
  f.reopenV = tonumber(f.reopenV)
  f.founded = tonumber(f.founded)
  f.undone = type(f.undone) == "table" and f.undone or {}
  f.history = cleanHistory(f.history)
  f.ticks = type(f.ticks) == "table" and f.ticks or {}
  -- Which changes this copy has: the highest count of each character's changes (Fellowship/Sync.lua).
  local seen = {}
  if type(f.seen) == "table" then
    for a, n in pairs(f.seen) do if type(a) == "string" and tonumber(n) then seen[a] = tonumber(n) end end
  end
  f.seen = seen
  -- When each character made its newest change, by server time (Sync:SeenAt).
  local seenAt = {}
  if type(f.seenAt) == "table" then
    for a, st in pairs(f.seenAt) do if type(a) == "string" and tonumber(st) then seenAt[a] = tonumber(st) end end
  end
  f.seenAt = seenAt
  -- Who led until when, and how often the leader changed (Fellowship:Apply, Sync:Beats).
  local led = {}
  if type(f.led) == "table" then
    for name, t in pairs(f.led) do if type(name) == "string" and tonumber(t) then led[name] = tonumber(t) end end
  end
  f.led, f.lv = led, tonumber(f.lv) or 0
  f.journey = ns.Journey.Clean(f.journey) or ns.BuildJourney("forever", f.faction)
  ns.Journey.MigrateKeys(f)
  -- Challenges chosen at founding, turned off since, the falls, broken rules, the Ring and the race (Fellowship/Challenges.lua).
  ns.Challenges:Sanitize(f)
  -- Reminders of the last two days (Fellowship/Ready.lua). The entrances seen went with the Dungeon page's Waypoint
  -- (the owner, 10 Nov 2026).
  ns.Ready:Sanitize(f)
  f.entrances = nil
  for name, m in pairs(f.members) do
    if type(m) ~= "table" then f.members[name] = { role = "DPS" }
    else
      if m.friend ~= nil then m.friend = (m.friend and name ~= f.leader) or nil end
      m.from = tonumber(m.from) and math.max(1, math.floor(m.from)) or nil -- (where they started in Own pace, U375)
    end
  end
  return f
end

-- A Friend of the fellowship (the owner, 1 Nov 2026; SPEC §1.1): in the fellowship and in the runs, but never counted
-- for the floor, the votes, the firsts, the tournament or the challenges. The Leader always counts.
function F:IsFriend(f, name)
  local m = f and f.members[name]
  return m ~= nil and m.friend == true
end

---------------------------------------------------------------------------
-- Founding
---------------------------------------------------------------------------
-- o: name, color, emblem, role, preset, rules, journey, challenges ({ hardcore = true, shared = 10, ... }; only now:
-- they cannot be added later, SPEC §9)
function F:Create(o)
  if ns.Trial() and not o.solo then ns:Toast(nil, L.TRIAL_T, L.TRIAL) end
  local me, now = ns.Me(), time()
  local info = self:MyInfo()
  local f = {
    id = (UnitGUID("player") or me) .. "-" .. now, v = 1, founded = now,
    name = cleanName(o.name) or L.DEFAULT_FELLOWSHIP_NAME:format(ns.Short(me)),
    faction = (UnitFactionGroup("player")), color = validBanner(o.color) and o.color or ns.BANNERS[1][2],
    emblem = validEmblem(o.emblem) and o.emblem or ns.Emblems:First(), leader = me, officers = {},
    members = { [me] = { role = F.ROLES[o.role] and o.role or "DPS", joined = now, class = info.class, level = info.level, guild = info.guild, gm = info.gm } },
    -- (o.journey: one shaped while creating it, "Your own journey"; otherwise the preset's.)
    invites = {}, inviteFrom = {}, inviteFriend = {}, rules = R.Clean(o.rules), journey = (o.journey and ns.Journey.Clean(o.journey)) or ns.BuildJourney(o.preset),
    chronicle = {}, heroes = {}, runs = {}, kills = {}, undone = {}, history = {}, ticks = {}, seen = {}, seenAt = {}, updated = now,
    challenges = ns.Challenges.Clean(o.challenges),
    -- The level each Adventurer came in with is no news: never "over the cap" (Progress:OverCap; the check of 29 Nov
    -- 2026, 19:18: a fellowship founded at level 25 blamed its founder at once).
    capLogged = { [me] = tonumber(info.level) },
  }
  -- Founded in Own pace (U375): the founder starts in the chapter of their level, as one who joins (the audit of 11 Dec
  -- 2026: a founder at 40 owed Chapter I).
  if ns.Journey:OwnPace(f) then f.members[me].from = ns.Journey:OwnStart(f, info.level) end
  if o.solo then
    -- (Invitations stay: accepting one replaces it.)
    f.solo, f.rules.minHeroes, f.rules.clearMode = true, 1, "one"
    self:Log(f, L.CHR_SOLO:format(ns.Short(me)), now, "founded", me) -- (U272: the Chronicle is on your own too)
    ns.char.solo = f
  else
    self:Log(f, L.CHR_FOUNDED:format(f.name, ns.Short(me)), now, "founded", me)
    ns.db.fellowships[f.id] = f
    ns.char.fellowshipId = f.id
    wipe(ns.char.invites)
  end
  self:Changed()
  ns:Fire("JOINED")
  return f
end

---------------------------------------------------------------------------
-- Changes (ops). Apply checks that "by" may make the change, then makes it.
-- One truth (2 Nov 2026): every copy must apply a change the same way, whenever it gets it. So a change is checked
-- with its maker's rights when they made it (r), and what only the maker's addon can see (when the leader was last
-- seen, who is away by the rule, the chapter a newcomer joins in) is written into the change by that addon
-- (F.Claim), never worked out again by each copy from what it happens to know.
---------------------------------------------------------------------------
-- The maker's addon works the value out and writes it into the change (F.making); a change from an older addon
-- without it is worked out here.
-- A newcomer's level (joining, or another character taking a place) is where their over-the-cap lines start: what they
-- brought in happened before the fellowship had them (Progress:OverCap).
local function cameAt(f, n, lvl)
  f.capLogged = f.capLogged or {}
  f.capLogged[n] = math.max(f.capLogged[n] or 0, tonumber(lvl) or 0)
end

local function claim(op, key, fn)
  if op[key] ~= nil then return op[key] end
  local v = fn()
  if F.making then op[key] = v end
  return v
end
F.Claim = claim

-- Joining (or another character taking a place) in Own pace (U375): they start in the chapter of their level, never
-- behind the fellowship's (J:OwnStart), as the change's maker saw it.
function F:OwnFrom(f, n, op)
  if not ns.Journey:OwnPace(f) then return end
  local from = tonumber(claim(op, "from", function() return ns.Journey:OwnStart(f, op.level) end))
  f.members[n].from = from and math.floor(from) or nil
end

-- Did name still lead at time t? f.led[name]: when they stopped leading.
function F:LedAt(f, name, t)
  local stop = f.led and f.led[name]
  return stop ~= nil and t <= stop
end

-- When a change was made, by the game's server time (st), written in by its maker's addon: a PC clock that is wrong
-- must not let an old Leader's change made after a takeover pass as made before it (code review of 0.13.0). A change
-- from an older addon has only its own time (not this clock's now: a change that arrives late would pass as made
-- after the takeover; code review of 1.0.0).
local function serverTime(op, t)
  if op.st == nil and not F.making then return t end
  return tonumber(claim(op, "st", function() return GetServerTime and GetServerTime() or nil end)) or t
end

-- r: "leader" when the maker led when they made the change.
function F:Apply(f, op, by, t, r)
  t = tonumber(t) or time()
  local st = type(op) == "table" and serverTime(op, t) or t
  local was = r == "leader" and by ~= f.leader and self:LedAt(f, by, st)
  if was then P.acting, P.actingIn = by, f end
  -- (Lent for this one change only, also when it fails with an error.)
  local fine, ok = pcall(self.ApplyChange, self, f, op, by, t)
  P.acting, P.actingIn = nil, nil
  if not fine then error(ok, 0) end
  return ok
end

-- The leader changes: who led until when (rights at the time, above), and a count every copy compares (Sync:Beats).
local function newLeader(f, name, t)
  f.led = f.led or {}
  if f.leader then f.led[f.leader] = t end
  f.leader = name
  f.lv = (f.lv or 0) + 1
end

function F:ApplyChange(f, op, by, t)
  if type(op) ~= "table" then return false end
  local k, n = op.k, op.name
  f.inviteFriend = f.inviteFriend or {} -- (a copy from before Friends of the fellowship)
  if k == "invite" then
    if not P.Can(f, by, "invite") or type(n) ~= "string" or f.members[n] then return false end
    f.invites[n] = t
    f.inviteFrom[n] = by
    f.inviteFriend[n] = op.friend and true or nil
    self:Log(f, L.CHR_INVITED:format(ns.Short(n)), t, "invited", n)
  elseif k == "uninvite" then
    -- (declined: the player said no, to whichever Adventurer was online to take the answer.)
    if not (P.Can(f, by, "uninvite", n) or (op.declined and P.Can(f, by, "answer"))) or not f.invites[n] then return false end
    f.invites[n], f.inviteFrom[n], f.inviteFriend[n] = nil, nil, nil
  elseif k == "join" then
    -- Made by the Hero who received the accept: that Hero must be allowed to invite, and the invite must exist.
    if not P.Can(f, by, "answer") or not f.invites[n] or f.members[n] or not F.ROLES[op.role] then return false end
    local friend = f.inviteFriend[n] or nil
    -- (One class only and No healers are held, not marked: Fellowship/Challenges.lua.)
    if not ns.Challenges:Allows(f, op.class, op.role, nil, friend) then return false end
    f.invites[n], f.inviteFrom[n], f.inviteFriend[n] = nil, nil, nil
    f.members[n] = { role = op.role, joined = t, class = op.class, level = tonumber(op.level), guild = op.guild, gm = op.gm, friend = friend }
    cameAt(f, n, op.level)
    -- (A Friend never counts, so never catches up either.)
    if not friend and claim(op, "c", function() return ns.Journey:Newcomer(f, op.level) end) then f.members[n].catching = true end
    self:OwnFrom(f, n, op)
    -- "X was invited" is folded into "X joined the fellowship" (by its kind and who: another version of the addon may
    -- word its text otherwise; an old line without them by its text).
    local invited = L.CHR_INVITED:format(ns.Short(n))
    for i = #f.chronicle, 1, -1 do
      local e = f.chronicle[i]
      if (e.k == "invited" and e.who == n) or e.text == invited then table.remove(f.chronicle, i) end
    end
    self:Log(f, (friend and L.CHR_JOINED_FRIEND or L.CHR_JOINED):format(ns.Short(n)), t, "joined", n)
  elseif k == "leave" then
    if not P.Can(f, by, "leave") then return false end
    f.members[by] = nil
    self:Log(f, L.CHR_LEFT:format(ns.Short(by)), t, "left", by)
    ns.Challenges:PassRing(f, by, t)
  elseif k == "remove" then
    if not P.Can(f, by, "remove", n) then return false end
    f.members[n] = nil
    self:Log(f, L.CHR_REMOVED:format(ns.Short(n)), t, "removed", n)
    ns.Challenges:PassRing(f, n, t)
  elseif k == "lead" then
    if not P.Can(f, by, "lead", n) or not F:CanLead(f, n) then return false end
    newLeader(f, n, tonumber(op.st) or t)
    f.members[n].friend = nil -- the Leader always counts
    self:Log(f, L.CHR_LEADS:format(ns.Short(n)), t, "leads", n)
  elseif k == "reclaim" then
    -- The founder takes back the lead, any time (the owner, 13 Dec 2026, after a takeover on old news): the founder is
    -- the character whose id begins the fellowship's (F:Create), which its addon sends (op.g). Not one of the Fallen.
    if by == f.leader or type(op.g) ~= "string" or op.g == "" or type(f.id) ~= "string" or f.id:sub(1, #op.g + 1) ~= op.g .. "-"
      or not F:CanLead(f, by) or ns.Challenges:Fallen(f, by) then return false end
    newLeader(f, by, tonumber(op.st) or t)
    f.members[by].friend = nil -- the Leader always counts
    self:Log(f, L.CHR_RECLAIM:format(ns.Short(by)), t, "reclaim", by)
    if by ~= ns.Me() and not f.sample then ns:Toast(nil, L.RECLAIM_T, L.CHR_RECLAIM:format(ns.Short(by)), "heroes") end
  elseif k == "rename" then
    local name = cleanName(op.name)
    if not P.Can(f, by, "rename") or not name then return false end
    f.name = name
    self:Log(f, L.CHR_RENAMED:format(name), t, "renamed", by)
  elseif k == "banner" then
    if not P.Can(f, by, "banner") or not validBanner(op.color) or not validEmblem(op.emblem) then return false end
    f.color, f.emblem = op.color, op.emblem
  elseif k == "rules" then
    -- Rules Admin publishes the rules (the leader); a passed vote changes one rule (Fellowship/Votes.lua).
    if not P.Can(f, by, "rules") or type(op.rules) ~= "table" then return false end
    local was = f.rules
    f.rules = R.Clean(R.KeepNewer(op.rules, f.rules))
    self:Log(f, L.CHR_RULES:format(ns.Short(by)), t, "rules", by)
    self:RulesChanged(f, was, op)
    if by ~= ns.Me() and not f.sample then ns:Toast(nil, L.RULES_PUBLISHED_T, L.RULES_PUBLISHED:format(ns.Short(by)), "rules") end
  elseif k == "disband" then
    if not P.Can(f, by, "disband") then return false end
    f.disbanded = t
  elseif k == "journey" then
    -- Journey Admin publishes a new journey (the leader).
    local journey = ns.Journey.Clean(op.journey)
    if not P.Can(f, by, "journey") or not journey then return false end
    f.journey = journey
    -- Fewer chapters than the fellowship had reached: the journey is complete, not beyond it.
    if f.reached and f.reached > #journey.chapters + 1 then f.reached = #journey.chapters + 1 end
    ns.Clears:Reevaluate(f) -- the needed bosses may have changed
    self:Log(f, L.CHR_JOURNEY, t, "journey", by)
    -- The Adventurers hear of it (they did not; seen in game).
    if by ~= ns.Me() and not f.sample then ns:Toast(nil, L.JOURNEY_NEW_T, L.JOURNEY_NEW:format(ns.Short(by)), "overview") end
  elseif k == "back" then
    -- Journey Admin's Back to this chapter (U231, the owner, 16 Nov 2026): the leader takes the fellowship back to an
    -- earlier chapter, which counts again by its own clears and levels (J:Reopen; the furthest chapter is lowered).
    local J, back = ns.Journey, tonumber(op.n)
    if not P.Can(f, by, "journey") or not back or back % 1 ~= 0 or back < 1 or back >= J:Reached(f) then return false end
    self:Reopen(f, back, t, by)
    if by ~= ns.Me() and not f.sample then
      ns:Toast(nil, L.BACK_T:format(J.Roman(back)), L.BACK_TOAST:format(ns.Short(by), J.Roman(back), f.journey.chapters[back].name), "chapter")
    end
  elseif k == "role" then
    -- Role and secondary role ("" for none); the secondary role cannot be the same as the role.
    local second = op.second or ""
    if not P.Can(f, by, "roles", n) or not F.ROLES[op.role] or (second ~= "" and (not F.ROLES[second] or second == op.role)) then return false end
    local m = f.members[n]
    if not ns.Challenges:Allows(f, m.class, op.role, second, m.friend) then return false end
    f.members[n].role, f.members[n].second = op.role, second ~= "" and second or nil
  elseif k == "away" then
    -- Away by yourself ("self") or marked by the leader ("forced"); on = false clears it.
    if not P.Can(f, by, "away", n) then return false end
    f.members[n].away = op.on and (by == n and "self" or "forced") or nil
  elseif k == "friend" then
    -- Become a Friend of the fellowship, or play on as an Adventurer: yourself or by the Leader, never the Leader. (Back only
    -- at or below the chapter's cap is the page's rule, F:SetFriend: a copy that saw another level must not refuse it.)
    if not P.Can(f, by, "friend", n) or not f.members[n] then return false end
    local on = op.on and true or nil
    if f.members[n].friend == on then return false end
    local m = f.members[n]
    if not on and not ns.Challenges:Allows(f, m.class, m.role, m.second) then return false end
    f.members[n].friend = on
    -- Counting again starts from where they stand: a catch-up if they are below the floor.
    f.members[n].catching = nil
    if not on and claim(op, "c", function() return ns.Journey:Newcomer(f, tonumber(op.level) or ns.Hero:Level(f, n)) end) then
      f.members[n].catching = true
    end
    -- (Own pace: back in the chapter of their level, as on joining, never before where they stood; the release review
    -- of 3.2.0.)
    if not on then
      local was = tonumber(m.from)
      self:OwnFrom(f, n, op)
      if was and was > (m.from or 0) then m.from = was end
    end
    self:Log(f, (on and L.CHR_FRIEND_ON or L.CHR_FRIEND_OFF):format(ns.Short(n)), t, on and "friendon" or "friendoff", n)
    if on then ns.Challenges:PassRing(f, n, t) end
  elseif k == "swap" then
    -- Play another character on the same account: it takes this Hero's place, rank and roles. Not a Fallen one's:
    -- they stay, honoured, and a new character joins by invitation (SPEC §9).
    if not P.Can(f, by, "swap") or type(n) ~= "string" or f.members[n] or f.invites[n] or ns.Challenges:Fallen(f, by) then return false end
    local m = f.members[by]
    if not ns.Challenges:Allows(f, op.class, m.role, m.second, m.friend) then return false end
    f.members[n] = { role = m.role, second = m.second, joined = m.joined, class = op.class, level = tonumber(op.level), friend = m.friend }
    cameAt(f, n, op.level)
    if claim(op, "c", function() return ns.Journey:Newcomer(f, op.level) end) then f.members[n].catching = true end
    self:OwnFrom(f, n, op)
    f.members[by] = nil
    if f.leader == by then newLeader(f, n, tonumber(op.st) or t) end
    if f.heroes then f.heroes[by] = nil end
    self:Log(f, L.CHR_SWAP:format(ns.Short(by), ns.Short(n)), t, f.leader == n and "swapleader" or "swap", n)
    ns.Challenges:PassRing(f, by, t, n)
  elseif k == "ringpass" then
    -- A Ring-bearer who left before the Ring could pass on (an addon before 1.0) still holds it: the Leader's addon
    -- passes it now, as it would have then (Conflicts:Check; code review of 1.0.0).
    local r = f.ring
    if by ~= f.leader or type(n) ~= "string" or f.members[n] or not r or r.state or r.who ~= n then return false end
    ns.Challenges:PassRing(f, n, t)
  elseif k == "tourney" then
    -- The Guild Master tournament: start, sign up, a duel won, sign-up or a round over (Fellowship/Tourney.lua).
    if not P.Rank(f, by) or self:IsFriend(f, by) or not ns.Tourney:Apply(f, op, by, t) then return false end
  elseif k == "gather" then
    -- Gatherings (Fellowship/Gatherings.lua): any Hero schedules, answers for themselves; organizer, leader and
    -- the leader cancel.
    if not P.Rank(f, by) or not ns.Gatherings:Apply(f, op, by, t) then return false end
  elseif k == "vote" then
    -- Rule votes (Fellowship/Votes.lua): any Hero proposes and votes; a majority changes the rule.
    -- (Not a Friend of the fellowship: the rules are the counted Adventurers'.)
    if not P.Rank(f, by) or self:IsFriend(f, by) or not ns.Votes:Apply(f, op, by, t) then return false end
  elseif k == "takeover" then
    -- The longest-serving Adventurer takes over when the leader has not been seen for the rule's days (Progress.lua).
    -- As the Adventurer who took over saw it: when they last saw the leader, and who was away (2 Nov 2026).
    local seen = tonumber(claim(op, "seen", function() return ns.Hero:LastSeen(f, f.leader) end))
    local aw = claim(op, "aw", function() return ns.Journey:AutoAway(f) end)
    if not seen or not ns.Progress:CanTakeOver(f, by, t, seen, type(aw) == "table" and aw or {}) then return false end
    local old = f.leader
    newLeader(f, by, tonumber(op.st) or t)
    f.members[by].friend = nil
    self:Log(f, L.CHR_TAKEOVER:format(ns.Short(by), ns.Short(old), f.rules.takeover), t, "takeover", by)
  elseif k == "tick" then
    -- A milestone ticked off by hand (Rules/Milestones.lua): the leader.
    local m = type(op.id) == "string" and ns.Milestones:Find(f, op.id)
    if not P.Can(f, by, "clears") or not m or m.kind ~= "tick" then return false end
    f.ticks[op.id] = op.on and { by = by, t = t } or nil
    self:Log(f, (op.on and L.CHR_TICKED or L.CHR_UNTICKED):format(ns.Short(by), m.name), t, op.on and "ticked" or "unticked", by)
  elseif k == "clear" or k == "unclear" or k == "cell" then
    -- Mark cleared, Undo clear, one Hero's clear (Fellowship/Clears.lua): the leader.
    if not P.Can(f, by, "clears") or type(op.key) ~= "string" or not ns.Endgame:Shared(f, op.key) then return false end
    if not ns.Clears:ApplyOp(f, op, by, t) then return false end
  elseif k == "fell" then
    -- An Adventurer's own death, under a survival challenge (Fellowship/Challenges.lua): only they record it.
    if not P.Rank(f, by) or not ns.Challenges:ApplyFall(f, by, op, t) then return false end
  elseif k == "candle" then
    -- A candle lit on a Fallen's memorial (U41): any Adventurer, once.
    if not P.Rank(f, by) or not ns.Challenges:ApplyCandle(f, by, op, t) then return false end
  elseif k == "remind" then
    -- Remind an Adventurer of a dungeon's quests (U100): any member, once per Adventurer, dungeon and day.
    if not ns.Ready:Apply(f, by, op, t) then return false end
  elseif k == "entrance" then
    -- Where a dungeon's entrance is (U97): older addons still send it. The Waypoint that used it went on
    -- 10 Nov 2026 (the owner), so it is accepted, counted like any change so the copies stay alike, and kept nowhere.
    if not P.Rank(f, by) then return false end
  elseif k == "broke" then
    -- An Adventurer broke one of the challenges' rules (Fellowship/ChallengeWatch.lua): only they record it.
    if not P.Rank(f, by) or not ns.Challenges:ApplyBreak(f, by, op, t) then return false end
  elseif k == "ring" or k == "ringend" or k == "ringclaim" then
    -- Lord of the Rings: the Ring found, destroyed or lost, by its finder; a ring of theirs is the Ring once it passed
    -- to them (Fellowship/ChallengeWatch.lua).
    local C = ns.Challenges
    if not P.Rank(f, by) or not (k == "ring" and C:ApplyRing(f, by, op, t) or k == "ringend" and C:ApplyRingEnd(f, by, op, t)
      or k == "ringclaim" and C:ApplyRingClaim(f, by, op, t)) then return false end
  elseif k == "raced" then
    -- Race to 60: everyone reached the cap (any Adventurer's addon sees it first).
    if not P.Rank(f, by) or not ns.Challenges:ApplyRace(f, by, op, t) then return false end
  elseif k == "chaloff" then
    -- The Leader turns a challenge off: for good (it cannot be added again).
    if not P.Can(f, by, "rules") or not ns.Challenges:ApplyOff(f, by, op, t) then return false end
  else
    return false
  end
  f.updated = t
  return true
end

-- After a change: leave the fellowship locally if it was disbanded or this character is no longer in it. Taken out
-- by someone else (removed, or disbanded, also while away and learned from a copy later) says so; leaving yourself
-- (F.leaving) does not.
function F:AfterChange(f)
  if ns.char.fellowshipId == f.id and (f.disbanded or not f.members[ns.Me()]) then
    ns.char.fellowshipId = nil
    -- The getting-started card goes with the membership: joining again starts it afresh (the lab's Test fellowship
    -- keeps one id, so its welcome card stayed ticked or hidden from one run to the next; 30 Oct 2026).
    if ns.char.started then ns.char.started[f.id] = nil end
    if not self.leaving then ns:Toast(nil, L.GONE_T, (f.disbanded and L.GONE_DISBANDED or L.GONE_REMOVED):format(f.name)) end
  end
  -- The fellowship you are a Friend of (U378): its end, or its copy without you, ends that; the book leaves it.
  if ns.char.friendOf == f.id and (f.disbanded or not f.members[ns.Me()]) then
    ns.char.friendOf = nil
    self:EndVisit()
    if not self.leaving then
      ns:Toast(nil, L.GONE_T, (f.disbanded and L.GONE_DISBANDED or L.GONE_REMOVED):format(f.name), nil, { friend = true })
    end
  end
  self:CheckFriendOf()
  -- Something that cannot be in one copy is reported (Fellowship/Conflicts.lua).
  if ns.Conflicts and f.id == ns.char.fellowshipId then ns.Conflicts:Check(f) end
  self:Changed()
end

-- Your own fellowship gone (left, ended, removed) while a Friend of another: that one becomes yours, as a Friend
-- (SPEC §1.2, the owner's pick of 8 Dec 2026).
function F:CheckFriendOf()
  local id = ns.char.friendOf
  if not id then return end
  local h = self:Get(ns.char.fellowshipId)
  if h and not h.disbanded and h.members[ns.Me()] then
    -- Made an Adventurer there (an older addon's Leader): a Friend again, as you only are while you have your own.
    local b = self:FriendOf()
    if b and not b.members[ns.Me()].friend then ns.InScope("friend", ns.After, 1, function() self:SetFriend(true) end) end
    return
  end
  if not self:FriendOf() then ns.char.friendOf = nil return end
  ns.char.fellowshipId, ns.char.friendOf, ns.char.solo = id, nil, nil
  self:EndVisit()
  ns:Fire("JOINED")
end

-- The book back on your own fellowship when it showed the one you were a Friend of (Fellowship/Watch.lua).
function F:EndVisit()
  local W = ns.Watch
  if W and W.active and W.friend then W.active, W.fid, W.friend = false, nil, nil end
end

-- Makes a change as this character and sends it to the other Heroes. Returns true when it was allowed.
function F:Do(op)
  -- Nothing is changed from a watched fellowship's pages (they draw as another character).
  if ns.Watch and ns.Watch.rendering then return false end
  local f = self:Current()
  if not f then return false end
  local me, t = ns.Me(), time()
  local others = ns.Others(f)
  local r = P.Rank(f, me) == "leader" and "leader" or nil
  -- (Claims are written only into this addon's own change, also when applying it fails with an error.)
  self.making = true
  local fine, ok = pcall(self.Apply, self, f, op, me, t, r)
  self.making = nil
  if not fine then error(ok, 0) end
  if not ok then return false end
  f.v = f.v + 1
  local n = ns.Sync:Note(f, me, nil, me, op, t, r)
  ns.Sync:SendOp(f, others, op, t, me, n, me, r)
  self:AfterChange(f)
  return true
end

-- An alt following its Companion's fellowship answers its Gatherings and plans runs as that Companion (the owner after
-- the check of 28 Nov 2026: "Gatherings and runs from an alt ... sync to that account of its adventurers"): made as
-- them, like a place taken (F:FinishTake); Sync.lua takes it from a character their addon listed as theirs. The
-- Gatherings' ops only; nothing else changes from a followed fellowship.
F.ALT_OPS = { gather = true }
function F:DoAs(op)
  local W = ns.Watch
  local f = W and W.active and not W.demo and W.fid and self:Get(W.fid)
  local main = f and W.as
  if not (main and f.members[main] and not f.members[ns.Self()] and F.ALT_OPS[op.k]) then return false end
  if not self:MakeAs(f, main, op) then return false end
  self:Changed()
  return true
end

---------------------------------------------------------------------------
-- Actions used by the pages
---------------------------------------------------------------------------
-- Returns "sent", "member", "invited", "busy" (messages are not allowed now: a fight, a dungeon) or nil (not allowed /
-- no name). Whether it arrived comes a few seconds later (Fellowship/Sync.lua).
function F:Invite(text, friend)
  local f = self:Current()
  -- A Battle.net friend's BattleTag ("Arielas#2345"): the character they play now.
  if type(text) == "string" and text:find("#", 1, true) then
    local who = ns.Friends:ByTag(text)
    if not who then
      if f then ns:Toast(nil, L.INVITE_NOT_SENT, L.INVITE_TAG_NONE:format(strtrim(text))) end
      return nil
    end
    text = who
  end
  local name = ns.FullName(ns.CleanName(text))
  -- The name as the game has it: a friend, guild member or someone in the group (WoW Forever: "Arielas" finds
  -- Arielas Fireson in your party).
  name = name and ns.Friends:Resolve(name) or name
  if not f or not name or not P.Can(f, ns.Me(), "invite") then return nil end

  if ns.Comm:Held() then
    ns:Toast(nil, L.INVITE_NOT_SENT, L.INVITE_BUSY)
    return "busy"
  end
  if f.members[name] then
    ns:Toast(nil, L.ALREADY_HERO, L.ALREADY_HERO_TEXT:format(ns.Short(name)))
    return "member"
  end
  if f.invites[name] then
    ns:Toast(nil, L.ALREADY_INVITED, L.ALREADY_INVITED_TEXT:format(ns.Short(name)))
    return "invited"
  end
  if not self:Do({ k = "invite", name = name, friend = friend and true or nil }) then return nil end
  ns.Sync:SendInvite(f, name)
  return "sent"
end

-- Invite your group (U283, SPEC §4.9): the members of your party or raid to invite, by name: not you, not in the
-- fellowship nor invited yet (f may be nil: Create's Review, before the fellowship is made), on your faction, never a
-- name the game keeps secret (ns.UnitFull).
function F:GroupInvitees(f)
  local out = {}
  if not (IsInGroup and IsInGroup()) then return out end
  local raid, n, me, side = IsInRaid and IsInRaid(), GetNumGroupMembers and GetNumGroupMembers() or 0, ns.Me(), UnitFactionGroup("player")
  for i = 1, raid and n or n - 1 do
    local unit = (raid and "raid" or "party") .. i
    local name = ns.UnitFull(unit)
    if name and name ~= me and not (f and (f.members[name] or f.invites[name])) and ns.Plain(UnitFactionGroup(unit)) == side then
      out[#out + 1] = name
    end
  end
  table.sort(out)
  return out
end

-- Invites each of them as an invite by name does (F:Invite); returns how many were sent. Stops at "busy" (a fight, a
-- dungeon: F:Invite has said so once).
function F:InviteGroup()
  local sent = 0
  for _, name in ipairs(self:GroupInvitees(self:Current())) do
    local r = self:Invite(name)
    if r == "busy" then break end
    if r == "sent" then sent = sent + 1 end
  end
  return sent
end

function F:CancelInvite(name)
  local f = self:Current()
  if f and self:Do({ k = "uninvite", name = name }) then ns.Comm:Send(name, "INVX", { fid = f.id }) end
end

-- Invitations to this character (only while not in a fellowship), newest first. Older than a day: gone.
function F:MyInvites()
  local list = {}
  -- In a fellowship: only invites as a Friend of another one (U378).
  local home = self:InHome()
  for fid, inv in pairs(ns.char.invites) do
    if time() - (inv.time or 0) > ns.Sync.EXPIRE then ns.char.invites[fid] = nil
    elseif not home or inv.friend then list[#list + 1] = { fid = fid, inv = inv } end
  end
  table.sort(list, function(a, b) return (a.inv.time or 0) > (b.inv.time or 0) end)
  return list
end

-- Accept: an Adventurer's addon must take it now (ACCOK, then the fellowship comes as SNAP): the inviter first, then
-- the others the invite names, in turn (F:AcceptNext). If none of them is online, the player is told and the invite
-- stays open to try later; if it is no longer open (ACCX), the player is told to ask for a new one.
-- An invite's words (its banner and the Inbox): as a Friend while in a fellowship, that you stay in yours and, a Friend
-- of another one already, stop being that (U378, SPEC §1.2).
function F:InviteText(inv)
  local who, home, b = ns.Short(inv.leader or inv.from), self:InHome() and self:Home(), self:FriendOf()
  if home and inv.friend then
    return (b and L.FRIENDOF_INVITE_SWAP or L.FRIENDOF_INVITE):format(who, inv.name, home.name, b and b.name)
  end
  return (inv.friend and L.INBOX_INVITE_FRIEND or L.INBOX_INVITE):format(who, inv.name)
end

function F:AcceptInvite(fid, role)
  local inv = ns.char.invites[fid]
  -- (In a fellowship: as a Friend of another one only, U378.)
  if not inv or (self:InHome() and not inv.friend) then return end
  if ns.Trial() then ns:Toast(nil, L.TRIAL_T, L.TRIAL) end
  if ns.Comm:Held() then
    ns:Toast(nil, L.ACCEPT_FAILED, L.ACCEPT_BUSY)
    return
  end
  -- One class only and No healers: the invite says so, and the inviter's addon would refuse it anyway.
  local info = self:MyInfo()
  local ok, why = ns.Challenges:Allows({ challenges = { oneclass = inv.oneclass, nohealers = inv.nohealers } }, info.class,
    F.ROLES[role] and role or "DPS", nil, inv.friend)
  if not ok then
    ns:Toast(nil, L.ACCEPT_FAILED, why)
    return false
  end
  -- (A Friend of another fellowship already: that one is left once this join is in, Sync's SNAP; the audit of 11 Dec
  -- 2026: left at Accept, a join nobody answered lost both.)
  local p = { list = self:InviteAnswerers(inv), i = 0, name = inv.name, at = GetTime(),
    msg = { fid = fid, role = F.ROLES[role] and role or "DPS", class = info.class, level = info.level, guild = info.guild, gm = info.gm } }
  self.pendingJoin[fid] = p
  self:AcceptNext(fid)
  self:Changed()
end

-- Who an answer to inv goes to, in turn: the one who sent it, then the others it names.
function F:InviteAnswerers(inv)
  local list, seen = { inv.from }, { [inv.from] = true, [ns.Me()] = true }
  for _, n in ipairs(type(inv.who) == "table" and inv.who or {}) do
    if not seen[n] then seen[n] = true; list[#list + 1] = n end
  end
  return list
end

-- The Accept goes to the next Adventurer in turn (offline or no answer in ACCEPT_WAIT seconds: the one after). None
-- left: the player is told, and the invite stays open.
function F:AcceptNext(fid)
  local p = self.pendingJoin[fid]
  if not p then return end
  p.i = p.i + 1
  local to = p.list[p.i]
  if not to then
    self.pendingJoin[fid] = nil
    -- An Adventurer said it is no longer open: it is gone. Else nobody was online: it stays open.
    if p.closed then
      ns.char.invites[fid] = nil
      ns:Toast(nil, L.ACCEPT_FAILED, L.ACCEPT_CLOSED:format(ns.Short(p.list[1])))
    else
      ns:Toast(nil, L.ACCEPT_FAILED, L.ACCEPT_NOBODY:format(p.name or "?"))
    end
    self:Changed()
    return
  end
  p.from = to
  ns.Comm:Send(to, "ACC", p.msg, true)
  local i = p.i
  ns.After(ns.Sync.ACCEPT_WAIT, function()
    if F.pendingJoin[fid] == p and not p.ok and p.i == i then F:AcceptNext(fid) end
  end)
end

function F:DeclineInvite(fid)
  local inv = ns.char.invites[fid]
  if not inv then return end
  -- (To everyone who may take it: whoever is online removes it for all.)
  -- (i: their place in turn. The first removes it at once; the others wait and remove it only if it is still open, so
  -- two Adventurers online do not make the same change at once; code review of 1.0.0.)
  for i, n in ipairs(self:InviteAnswerers(inv)) do ns.Comm:Send(n, "DEC", { fid = fid, i = i }) end
  -- Remembered for a day: the courier may send it again before it hears the answer.
  ns.char.declined = type(ns.char.declined) == "table" and ns.char.declined or {}
  for id, t in pairs(ns.char.declined) do if time() - (tonumber(t) or 0) > ns.Sync.EXPIRE then ns.char.declined[id] = nil end end
  ns.char.declined[fid] = time()
  ns.char.invites[fid] = nil
  self:Changed()
end

-- Who leads when the leader leaves: the Adventurer who joined first (those who are away last, Friends of the
-- fellowship after them, the Fallen last of all; ties by name). nil when the leader is the only one.
-- (A Fallen was next to lead: "Brannic leads the fellowship after you"; seen in the check of 1 Nov 2026, 11:30.)
function F:Successor(f)
  local best, bestKey
  for name, m in pairs(f.members) do
    -- (Never a Friend here who has a fellowship of their own: the Leader counts, U378.)
    if name ~= f.leader and self:CanLead(f, name) and not (m.friend and self:Elsewhere(f, name)) then
      local fallen = f.falls and ns.Challenges:Fallen(f, name)
      local key = { (fallen and 3) or (m.friend and 2) or (m.away and 1) or 0, m.joined or 0, name }
      if not best or key[1] < bestKey[1] or (key[1] == bestKey[1] and (key[2] < bestKey[2] or (key[2] == bestKey[2] and key[3] < bestKey[3]))) then
        best, bestKey = name, key
      end
    end
  end
  return best
end

-- May name lead f? Not a Friend of the fellowship of another class under One class only, or a Healer under No
-- healers: the Leader always counts (Fellowship/Challenges.lua).
function F:CanLead(f, name)
  local m = f.members[name]
  return m ~= nil and (not m.friend or ns.Challenges:Allows(f, m.class, m.role, m.second))
end

-- Leaving. A leader hands the fellowship to F:Successor first, so it goes on for everyone else; a leader who is the
-- only Hero ends it. (Two changes the other Heroes' addons already know: lead, then leave.)
-- (F.leaving: no "You are no longer in ..." toast for your own leaving.)
local function yourself(fn)
  F.leaving = true
  local ok = fn()
  F.leaving = nil
  return ok
end

function F:Leave()
  local f = self:Current()
  if not f then return false end
  if f.leader ~= ns.Me() then return yourself(function() return self:Do({ k = "leave" }) end) end
  local heir = self:Successor(f)
  if not heir then return self:Disband() end
  return self:Do({ k = "lead", name = heir }) and yourself(function() return self:Do({ k = "leave" }) end)
end

-- The question before leaving: who leads after you, or that the fellowship ends.
function F:LeaveQuestion(f)
  if f.leader ~= ns.Me() then return L.LEAVE_CONFIRM:format(f.name) end
  local heir = self:Successor(f)
  if not heir then return L.LEAVE_CONFIRM_ALONE:format(f.name) end
  return L.LEAVE_CONFIRM_LEAD:format(f.name, ns.Short(heir))
end
function F:Remove(name) return self:Do({ k = "remove", name = name }) end
function F:MakeLeader(name) return self:Do({ k = "lead", name = name }) end
-- This character founded f (its id begins f's: F:Create), and so may take back the lead ("reclaim").
function F:Founded(f)
  local g = UnitGUID and ns.Plain(UnitGUID("player"))
  return type(g) == "string" and g ~= "" and f ~= nil and not f.solo and type(f.id) == "string" and f.id:sub(1, #g + 1) == g .. "-"
end
function F:TakeLeadBack() return self:Do({ k = "reclaim", g = ns.Plain(UnitGUID("player")) }) end
function F:Rename(text) return self:Do({ k = "rename", name = text }) end
function F:SetBanner(color, emblem) return self:Do({ k = "banner", color = color, emblem = emblem }) end
function F:SetRules(rules) return self:Do({ k = "rules", rules = rules }) end
function F:Disband() return yourself(function() return self:Do({ k = "disband" }) end) end
function F:SetRoles(name, role, second) return self:Do({ k = "role", name = name, role = role, second = second or "" }) end
function F:SetAway(name, on)
  -- (Back from a go-on vote by your own I'm back: you catch up like a newcomer, as at your next login. U376)
  local f = self:Current()
  if not on and name == ns.Me() and f and f.members[name] and f.members[name].away == "vote" then return self:Do({ k = "vote", a = "back" }) end
  return self:Do({ k = "away", name = name, on = on and true or false })
end

-- Become a Friend of the fellowship (on), or play on as an Adventurer: you, or a member the Leader switches (name; the
-- owner, 10 Nov 2026). Returns true, or false and why: "leader" (the Leader always counts), "cap" (back only at or
-- below the current chapter's cap, so nobody skips ahead), "offline" (the Leader brings back only a member online: an
-- offline one's level may be older than what they played since; review of 1.7.0), "fallen".
function F:FriendBlock(f, on, name)
  name = name or ns.Me()
  if not f or not f.members[name] then return "none" end
  if f.leader == name then return "leader" end
  if ns.Challenges:Fallen(f, name) then return "fallen" end
  if not on then
    if self:Elsewhere(f, name) then return "elsewhere" end
    if name ~= ns.Me() and not ns.Hero:Online(f, name) then return "offline" end
    -- (Own pace has no cap to skip: they start in the chapter of their level, the "friend" change; the release review
    -- of 3.2.0.)
    local ch = not ns.Journey:NoCap(f) and ns.Journey:Current(f)
    if ch and ns.Hero:Level(f, name) > ns.Journey:CapLevel(f, ch) then return "cap" end
  end
  return nil
end

-- Has name a fellowship of their own besides f (U378, SPEC §1.2)? Your copy knows it (friendOf), the others' by the
-- card's fr. Such a Friend never plays on as an Adventurer in f, nor leads it (a Fallen one neither: the release review
-- of 3.2.0).
function F:Elsewhere(f, name)
  local h = name ~= ns.Me() and ns.Hero:Get(f, name)
  return (name == ns.Me() and f == self:FriendOf()) or (h and h.fr ~= nil) or false
end

function F:SetFriend(on, name)
  local f = self:Current()
  name = name or ns.Me()
  local why = self:FriendBlock(f, on, name)
  if why then return false, why end
  return self:Do({ k = "friend", name = name, on = on and true or false, level = ns.Hero:Level(f, name) })
end
function F:Tick(id, on) return self:Do({ k = "tick", id = id, on = on and true or false }) end

-- Play another character (27 Oct 2026): from the alt, not the main. While you play an alt, Your characters offers
-- "Take <main>'s place" for a fellowship of another character on this account. Same faction only, and not while
-- this character is in a fellowship of its own. First the newest copy is fetched from a Companion who is online
-- (Fellowship/Watch.lua); that Companion takes the change and passes it on. Nobody online: nothing changes.
F.TAKE_WAIT = 10

-- Can this character take main's place? true, or false and why (nil: not offered at all).
function F:CanTake(main)
  local c = ns.db.characters[main]
  local f = c and self:Get(c.fellowshipId)
  local me = ns.Me()
  if not f or f.disbanded or not f.members[main] or main == me or f.members[me] then return false end
  local own = self:Real()
  if own then return false, L.TAKE_LEAVE_FIRST:format(own.name) end
  if f.faction and f.faction ~= UnitFactionGroup("player") then return false, L.TAKE_FACTION:format(f.faction) end
  if ns.Challenges:Fallen(f, main) then return false, L.TAKE_FALLEN:format(ns.Short(main)) end
  local m, _, class = f.members[main], UnitClass("player")
  local ok, why = ns.Challenges:Allows(f, class, m.role, m.second, m.friend)
  if not ok then return false, why end
  return true
end

function F:TakePlace(main)
  if not self:CanTake(main) then return false end
  local W, fid = ns.Watch, ns.db.characters[main].fellowshipId
  local name = self:Get(fid).name
  local function done(fresh) F:FinishTake(main, fresh.id) end
  W.onNews[fid] = done
  W:Poll(fid)
  ns.After(self.TAKE_WAIT, function()
    if W.onNews[fid] ~= done then return end
    W.onNews[fid] = nil
    ns:Toast(nil, L.TAKE_FAILED, L.TAKE_NO_ANSWER:format(name, ns.Short(main)))
  end)
  return true
end

-- The newest copy is here: the change is made as main (Sync.lua accepts it from an alt main's addon listed).
-- A change made as main by another character of main's account (this one, not in f): applied with main's rights,
-- noted as this addon's, sent to every Adventurer but main. Sync.lua takes it from a character main's addon listed
-- as theirs. (A place taken, F:FinishTake; Gatherings from an alt, F:DoAs.)
function F:MakeAs(f, main, op)
  local me, t = ns.Me(), time()
  local r = P.Rank(f, main) == "leader" and "leader" or nil
  -- (Who hears it, before it applies: a place taken puts this character in the fellowship.)
  local others = {}
  for name in pairs(f.members) do if name ~= main then others[#others + 1] = name end end
  -- (Claims are written only into this addon's own change, also when applying it fails with an error.)
  self.making = true
  local fine, ok = pcall(self.Apply, self, f, op, main, t, r)
  self.making = nil
  if not fine then error(ok, 0) end
  if not ok then return false end
  f.v = f.v + 1
  local n = ns.Sync:Note(f, me, nil, main, op, t, r)
  ns.Sync:SendOp(f, others, op, t, me, n, main, r)
  return true
end

function F:FinishTake(main, fid)
  local f, me = self:Get(fid), ns.Me()
  if not f or f.disbanded or not f.members[main] or f.members[me] then return false end
  local _, class = UnitClass("player")
  local op = { k = "swap", name = me, from = main, class = class, level = UnitLevel("player") }
  if not self:MakeAs(f, main, op) then return false end
  ns.char.fellowshipId, ns.char.solo = f.id, nil
  local c = ns.db.characters[main]
  if c then c.fellowshipId = nil end
  local W = ns.Watch
  if W.fid == f.id then W.active, W.fid, W.as = false, nil, nil end
  ns.Characters:Update()
  self:AfterChange(f)
  ns.Hero:Hello()
  ns:Toast(nil, L.TAKE_DONE, L.TAKE_DONE_TEXT:format(ns.Short(main), f.name))
  if ns.Window then ns.Window.page = "overview"; ns.Window:Refresh() end
  return true
end
---------------------------------------------------------------------------
-- For the pages
---------------------------------------------------------------------------
-- "off", "on", "paused-guild" (not every Hero in one guild) or "paused-gm" (its Guild Master is not a Hero).
function F:TournamentState(f)
  if not f.rules.gmT then return "off" end
  local guild, gm = nil, false
  for _, m in pairs(f.members) do
    -- (A Friend of the fellowship is not in the tournament, so not in its guild rule either.)
    if not m.friend then
      if not m.guild or (guild and m.guild ~= guild) then return "paused-guild" end
      guild = m.guild
      if m.gm then gm = true end
    end
  end
  return gm and "on" or "paused-gm", guild
end

-- The current chapter { n, of, floor, cap, name }, or nil when the journey is complete (Rules/Journey.lua).
function F:CurrentChapter(f) return ns.Journey:Current(f) end

function F:PublishJourney(journey) return self:Do({ k = "journey", journey = journey }) end

function F:Context()
  local f = self:Current()
  if not f then return { inFellow = false } end
  local me = ns.Me()
  local rank = P.Rank(f, me)
  return {
    inFellow = true, f = f, me = me, isLeader = rank == "leader", isFriend = self:IsFriend(f, me),
    tActive = self:TournamentState(f) == "on", name = f.name, color = f.color, emblem = f.emblem,
    heroes = self:Adventurers(f), friends = self:Friends(f),
    chapter = self:CurrentChapter(f),
  }
end

function F:Changed()
  if ns.Characters then ns.Characters:Update() end
  ns:Fire("FELLOWSHIP")
end

-- Founding, joining or restoring a fellowship replaces the journey on your own (U241).
ns:On("JOINED", function() if F:Real() then ns.char.solo = nil end end)

ns:On("DB_READY", function()
  ns.db.fellowships = ns.db.fellowships or {}
  ns.db.characters = ns.db.characters or {}
  ns.char.invites = type(ns.char.invites) == "table" and ns.char.invites or {}
  for id, f in pairs(ns.db.fellowships) do if not F:Sanitize(f) then ns.db.fellowships[id] = nil end end
  -- (The journey on your own too, U241: one that cannot be read is dropped, and Welcome offers it again.)
  if ns.char.solo ~= nil and not F:Sanitize(ns.char.solo) then ns.char.solo = nil end
end)
