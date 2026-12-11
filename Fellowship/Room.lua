-- Room for the dungeon quests (U78, SPEC §4.4): the level the current chapter's dungeon quests would take an
-- Adventurer to, and, when that goes past the start of the cap level (with its allowance), where to stop questing
-- elsewhere so they still fit. Only the XP of the chapter's dungeon quests not done yet counts (picked up or not); the
-- cap level itself is left for the dungeons' mobs, since only a level above it is over the cap (the owner, 10 Nov 2026:
-- "Leave mobs out"; nothing public has WoW Forever's mob XP, and the runs' own figure came only after the first run).
-- Older versions send MOBXP (a run's mob XP): it has no handler and is dropped.
-- Quests on hold (U275, the owner's grilling of 20 Nov 2026: "Keep questing, hand in later"): the quests complete in
-- my log count in my stop point as far as they fit under the cap with the dungeon quests (they are handed in now);
-- the rest are on hold until the next chapter opens (R:Hold, the Chapter page's To do and a toast then).
local _, ns = ...
local L = ns.L
local F, Hr, QL = ns.Fellowship, ns.Hero, ns.QuestLists
local R = { SOON = 0.5 }
ns.Room = R

-- A quest's XP. First the game's own (WoW Forever's, at my level; the owner, 8 Nov 2026: from the game, not from
-- other sites): for a quest in my log, or for any quest once the game has loaded it, asked once per session (the
-- book redraws when it arrives). Else our data's (Data/DungeonQuests.lua; a chain step's comes as fallback); nil when
-- unknown.
-- shortcut: the game's number is for my level, also on another Adventurer's card; within a chapter's few levels it
-- is the same (quest XP only drops for a player far above the quest).
R.asked = {}
function R.QuestXP(id, fallback)
  if GetQuestLogRewardXP then
    local ok, xp = pcall(GetQuestLogRewardXP, id)
    if ok and not ns.Secret(xp) and tonumber(xp) and xp > 0 then return xp end
    if not R.asked[id] and C_QuestLog and C_QuestLog.RequestLoadQuestByID then
      R.asked[id] = true
      pcall(C_QuestLog.RequestLoadQuestByID, id)
      if C_TaskQuest and C_TaskQuest.RequestPreloadRewardData then pcall(C_TaskQuest.RequestPreloadRewardData, id) end
    end
  end
  return ns.QUEST_STARTS[id] and ns.QUEST_STARTS[id].xp or fallback
end

ns:RegisterEvent("QUEST_DATA_LOAD_RESULT", function(_, id, ok)
  if not (ok and R.asked[id]) then return end
  if ns.Window and ns.Window.RefreshSoon then ns.Window:RefreshSoon() end
  if ns.Tracker then ns.Tracker:RefreshSoon() end -- its room line; the book's RefreshSoon skips while it is closed
end)

-- An Adventurer's level, XP and level size as the book shows them: live for the character I play (so the warnings
-- do not wait for the next shared state), else as shared. A pretend level (/jtf debug level) and the tour's sample
-- keep their own, like every other page (the check of 7 Nov 2026 showed level 1 here and 22 everywhere else). nil
-- without a level size (at the level cap) or when the game keeps it secret.
local function standing(f, name)
  local h = Hr:Get(f, name) or {}
  local level, xp, max = h.level, h.xp, h.xpMax
  if name == ns.Self() and not (ns.Dev and ns.Dev.myLevel) and not f.sample then
    level, xp, max = UnitLevel("player"), UnitXP("player"), UnitXPMax("player")
  end
  if ns.Secret(xp) or ns.Secret(max) or not (level and max) or max <= 0 then return nil end
  return level, ns.Clamp(xp or 0, 0, max), max
end

-- One dungeon's share for an Adventurer: { quests (XP of the quests not done), unknown (quests whose XP nobody knows) }.
-- seen: quests counted already, for a chapter whose dungeons share one (Scarlet Monastery's wings), so it counts once.
function R:Share(f, key, name, seen)
  local h = Hr:Get(f, name) or {}
  local out = { quests = 0, unknown = 0 }
  seen = seen or {}
  local function count(id, xp)
    if h.questsDone and h.questsDone[id] or seen[id] then return end
    seen[id] = true
    xp = R.QuestXP(id, xp)
    if xp then out.quests = out.quests + xp else out.unknown = out.unknown + 1 end
  end
  for _, q in ipairs(QL:DungeonQuests(f, key)) do
    -- (Not one the game does not give name's race, nor its chain: name's lists never ask for them.)
    if not QL.Closed(h, q.id) then
      count(q.id)
      -- A step of its chain done in the run pays there too (Uldaman's A Sign of Hope, before The Lost Tablets of Will).
      local st = ns.QUEST_STARTS[q.id]
      for _, s in ipairs(st and st.after or {}) do if s.run then count(s[1], s.xp) end end
    end
  end
  return out
end

-- The XP of chapter n's dungeon quests name has not done: quests, unknown, seen (the quests counted, by ID).
local function chapterXP(f, n, name)
  local J, quests, unknown, seen = ns.Journey, 0, 0, {}
  for _, x in ipairs(J:ChapterList(f, n)) do
    -- A dungeon the fellowship has cleared has no run to come (the check of 15 Nov 2026: with Everyone to the cap
    -- first holding the chapter after its dungeons, the book still said "Stop questing now").
    if not x.early and not J:Cleared(f, x.key) then
      local s = R:Share(f, x.key, name, seen)
      quests, unknown = quests + s.quests, unknown + s.unknown
    end
  end
  return quests, unknown, seen
end

-- The quests complete in my log, but not the chapter's dungeon quests (skip: their IDs, counted already), smallest XP
-- first, each { id, name, xp }: the game's XP at my level (a quest the game gives no XP for is left out).
local function finished(skip)
  local out, Q = {}, C_QuestLog
  if not (Q and Q.GetNumQuestLogEntries and Q.GetInfo and Q.IsComplete) then return out end
  for i = 1, Q.GetNumQuestLogEntries() do
    local q = Q.GetInfo(i)
    local id = q and not q.isHeader and q.questID
    if id and not skip[id] and Q.IsComplete(id) then
      local xp = R.QuestXP(id)
      if xp then out[#out + 1] = { id = id, name = q.title, xp = xp } end
    end
  end
  table.sort(out, function(a, b) if a.xp ~= b.xp then return a.xp < b.xp end return a.id < b.id end)
  return out
end

-- Of those, how many fit under the limit on top of the dungeon quests' XP (handed in now), and the rest (on hold):
-- fit, fitXP, hold, holdXP. Smallest first, so as many as can be are handed in.
local function split(list, level, xp, max, quests, limit)
  local fit, fitXP, hold, holdXP = 0, 0, {}, 0
  for _, q in ipairs(list) do
    if #hold == 0 and ns.Pace.Reach(level, xp, max, quests + fitXP + q.xp) <= limit then fit, fitXP = fit + 1, fitXP + q.xp
    else hold[#hold + 1] = q; holdXP = holdXP + q.xp end
  end
  return fit, fitXP, hold, holdXP
end

-- My own log is only read for the character I play (not another's fellowship, nor the tour's sample).
local function myLog(f, name) return name == ns.Self() and ns.Me() == ns.Self() and not f.sample end

-- The current chapter for an Adventurer: { now, levels, to, cap, tol, limit (the start of the cap level, with its
-- allowance), stopAt, stop (shown from half a level before it; nil with more room), unknown, n }. nil without a
-- chapter, a level size (at the level cap) or any quest XP known (no "about 0.0 levels" line).
-- Levels are walked one by one with the game's XP table (Pace.Reach, Pace.Back): each is bigger than the last.
function R:Chapter(f, name)
  if f and ns.Journey:NoCap(f) then return nil end -- (on your own no cap, so no room: U241; nor in Own pace, U375)
  local J = ns.Journey
  local ch = f and J:Current(f)
  local level, xp, max = standing(f, name)
  if not (ch and level) then return nil end
  local quests, unknown, seen = chapterXP(f, ch.n, name)
  if quests <= 0 then return nil end
  local Pa = ns.Pace
  local now = level + xp / max
  local limit = ns.Journey:CapLevel(f, ch)
  -- My finished quests that fit count too: they are handed in now (U275; the rest are on hold, R:Hold).
  -- shortcut: only my own log is read; another Adventurer's finished quests are not shared, so theirs count without.
  if myLog(f, name) then quests = quests + select(2, split(finished(seen), level, xp, max, quests, limit)) end
  local to = Pa.Reach(level, xp, max, quests)
  local stopAt = Pa.Back(limit, quests, level, max)
  return { now = now, levels = to - now, to = to, cap = ch.cap, tol = f.rules.capTol, limit = limit, stopAt = stopAt,
    stop = to > limit - R.SOON and stopAt or nil, unknown = unknown, n = ch.n }
end

-- In words: "The dungeon quests here: about 1.4 levels, to 27.4 of the cap 28." and, when they would not fit, "Stop
-- questing at 26.6 to leave room for the dungeon quests."; then the notes (the cap level left for the mobs, quests whose XP is not
-- known yet).
local function one(v) return math.floor(v * 10 + 0.5) / 10 end

-- A stop level as the game's XP bar shows it (U85): level and percent, "level 26, 60% into it", not 26.6. short:
-- the level track's tick, "stop 26 (60%)".
function R.StopAt(v, short)
  v = math.max(v, 1)
  local lvl = math.floor(v)
  local pct = math.floor((v - lvl) * 100 + 0.5)
  if pct >= 100 then lvl, pct = lvl + 1, 0 end
  if short then return pct > 0 and L.ROOM_TICK:format(lvl, pct) or L.ROOM_TICK_0:format(lvl) end
  return pct > 0 and L.ROOM_AT:format(lvl, pct) or L.ROOM_AT_0:format(lvl)
end

function R.Lines(r)
  local cap = r.tol > 0 and L.ROOM_CAP_TOL:format(r.cap, r.tol) or L.ROOM_CAP:format(r.cap)
  local main = L.ROOM_LINE:format(one(r.levels), one(r.to), cap)
  local stop = r.stop and L.ROOM_STOP:format(R.StopAt(r.stop)) or nil
  local notes = { L.ROOM_MOBS:format(r.cap + r.tol) }
  if r.unknown > 0 then notes[#notes + 1] = r.unknown == 1 and L.ROOM_UNKNOWN_1 or L.ROOM_UNKNOWN_N:format(r.unknown) end
  return main, stop, table.concat(notes, "  ")
end
R.One = one

-- The room as the answer a player wants (U145, U275): "You have room for the dungeon quests: hand in quests until level 18." in
-- green; red from half a level before the stop point ("Hand in quests only until level 26, 60% into it ..."), and "Keep
-- questing, hand in later ..." once there.
-- Returns the text, its colour and the figures for its tooltip.
function R.Answer(r)
  r.stopAt = r.stopAt or r.stop or r.limit
  local main, _, notes = R.Lines(r)
  local tip = main .. "\n" .. L.ROOM_EXACT:format(one(r.stopAt)) .. "\n" .. notes
  if r.now >= r.stopAt then return L.ROOM_NOW, "B0321E", tip end
  if r.stop then return L.ROOM_STOP:format(R.StopAt(r.stopAt)), "B0321E", tip end
  return L.ROOM_HAVE:format(R.StopAt(r.stopAt)), "3E7A3A", tip
end

-- My quests on hold in the current chapter (U275, SPEC §4.5): nil without any finished quest in my log; else { fit
-- (how many to hand in now), hold (the rest, smallest first), holdXP, levels (what they are worth from where I
-- stand), full (they would take me past the next chapter's stop point), next (its number) }.
function R:Hold(f)
  if not f or ns.Journey:NoCap(f) or f.sample then return nil end
  local J, me = ns.Journey, ns.Me()
  local ch = J:Current(f)
  local level, xp, max = standing(f, me)
  if not (ch and level and myLog(f, me)) then return nil end
  local quests, _, seen = chapterXP(f, ch.n, me)
  local list = finished(seen)
  if #list == 0 then return nil end
  local Pa, limit = ns.Pace, J:CapLevel(f, ch)
  local fit, fitXP, hold, holdXP = split(list, level, xp, max, quests, limit)
  local out = { fit = fit, hold = hold, holdXP = holdXP, levels = 0, n = ch.n }
  if holdXP <= 0 then return out end
  out.levels = Pa.Reach(level, xp, max, quests + fitXP + holdXP) - Pa.Reach(level, xp, max, quests + fitXP)
  -- The next chapter: where I stand after this one's dungeon quests and hand-ins, plus what is on hold and its own
  -- dungeon quests, against its limit.
  local nx = f.journey.chapters[ch.n + 1]
  if nx then
    local q2 = chapterXP(f, ch.n + 1, me)
    out.next = ch.n + 1
    out.full = Pa.Reach(level, xp, max, quests + fitXP + holdXP + q2) > J:CapLevel(f, nx)
  end
  return out
end

-- When a chapter opens (Fellowship/Progress.lua): how many finished quests to hand in now, and how many to keep.
-- None to hand in yet (none fits): no toast; the To do counts them.
function R:HandInToast(f)
  local h = self:Hold(f)
  if not h or h.fit == 0 then return end
  local text = #h.hold == 0 and L.HANDIN_TOAST_ALL or L.HANDIN_TOAST:format(h.fit, #h.hold)
  ns:Toast("handin", L.HANDIN_TOAST_TITLE, text, "chapter")
end

---------------------------------------------------------------------------
-- The two warnings: half a level before the stop point, and at it (once each per chapter)
---------------------------------------------------------------------------
function R:Check()
  local f = F:Current()
  local r = f and self:Chapter(f, ns.Me())
  if not (r and r.stop) then return end
  local stop = r.stop
  ns.char.roomToasted = type(ns.char.roomToasted) == "table" and ns.char.roomToasted or {}
  local key = f.id .. ":" .. r.n
  local stage = ns.char.roomToasted[key] or 0
  if r.now >= stop and stage < 2 then
    ns.char.roomToasted[key] = 2
    ns:Toast("room", L.TOAST_ROOM_NOW_TITLE, L.TOAST_ROOM_NOW, "overview")
  elseif r.now >= stop - self.SOON and stage < 1 then
    ns.char.roomToasted[key] = 1
    ns:Toast("room", L.TOAST_ROOM_SOON_TITLE, L.TOAST_ROOM_SOON:format(R.StopAt(stop)), "overview")
  end
end

-- The two warnings follow the XP bar.
ns:RegisterEvent("PLAYER_XP_UPDATE", function()
  if not R.checking then
    R.checking = true
    ns.After(2, function() R.checking = nil; R:Check() end)
  end
end)
