-- Chapter progress (SPEC §2, the mockup's cleared / chDone / cur / bannerFor / groups / nextSteps).
--   current chapter: the first chapter that is not complete
--   a chapter with mandatory or bridge dungeons is complete when all of them are cleared (clear requirement);
--   a chapter without them when every counted Hero has reached the cap. Counted Heroes: everyone not away.
--   dungeons open when every counted Hero is at least floor − floor allowance.
-- No frames here: the pages read these functions.
local _, ns = ...
local L = ns.L
local J = {}
ns.Journey = J

local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII", "XIV", "XV", "XVI", "XVII", "XVIII", "XIX", "XX" }
function J.Roman(n) return ROMAN[n] or tostring(n) end

local function level(f, name) return ns.Hero:Level(f, name) end

-- Own pace (U375, SPEC §2, the owner, 6 Dec 2026): each Adventurer moves through the chapters alone. Your chapter is the
-- first, from where you started (members[name].from), whose Required dungeons you have not cleared yourself in runs
-- that count (a chapter without them: until you reach its cap), with its Required milestones done by you alone. Your
-- level never holds you and you hold nobody; the cap is a guide only. The fellowship's own chapter (f.reached) waits
-- meanwhile. Never on your own (the journey for one already follows you alone, U241).
function J:OwnPace(f) return f.rules.ownPace == true and not f.solo end
-- No floor or cap to hold anyone: on your own (U241) or in Own pace (U375).
function J:NoCap(f) return f.solo == true or self:OwnPace(f) end

-- The last chapter whose floor lvl has reached (1 when none).
function J:LevelChapter(f, lvl)
  local cur = 1
  for n, ch in ipairs(f.journey.chapters) do if (tonumber(lvl) or 1) >= ch.floor then cur = n end end
  return cur
end

-- Where someone at level lvl starts in Own pace: the chapter of their level, never behind the fellowship's (the
-- chapters before it are not owed).
function J:OwnStart(f, lvl) return math.max(self:Reached(f), self:LevelChapter(f, lvl)) end

-- Is chapter n done for name in Own pace?
function J:DoneFor(f, n, name)
  local ch = f.journey.chapters[n]
  if not ch then return true end
  local req = self:Required(f, n)
  for _, x in ipairs(req) do if not self:ClearedBy(f, x.key)[name] then return false end end
  if #req == 0 and level(f, name) < ch.cap then return false end
  return #ns.Milestones:OpenRequired(f, n, name) == 0
end

-- name's chapter in Own pace (#chapters + 1 when their journey is done).
function J:ChapterOf(f, name)
  local m = f.members[name]
  local n = math.max(1, m and tonumber(m.from) or 1)
  while f.journey.chapters[n] and self:DoneFor(f, n, name) do n = n + 1 end
  return math.min(n, #f.journey.chapters + 1)
end

-- The best levels of chapter n's dungeons (lo, hi), its floor and cap when it has none: Own pace's guide.
function J:BestLevels(f, n)
  local ch, lo, hi = f.journey.chapters[n], nil, nil
  if not ch then return nil end
  for _, x in ipairs(self:InChapter(f, n)) do
    lo, hi = math.min(lo or x.d[3], x.d[3]), math.max(hi or x.d[4], x.d[4])
  end
  return lo or ch.floor, hi or ch.cap
end

-- Where everyone stands in Own pace (U375): the counted Adventurers by chapter, furthest first: { { n, rows = { { name,
-- cleared, of } } } }, n = #chapters + 1 for those whose journey is done; cleared of its Required dungeons.
function J:OwnGroups(f)
  local by, out = {}, {}
  for _, name in ipairs(self:Counted(f)) do -- (highest level first)
    local n = self:ChapterOf(f, name)
    if not by[n] then by[n] = { n = n, rows = {} }; out[#out + 1] = by[n] end
    local req, have = self:Required(f, n), 0
    for _, x in ipairs(req) do if self:ClearedBy(f, x.key)[name] then have = have + 1 end end
    table.insert(by[n].rows, { name = name, cleared = have, of = #req })
  end
  table.sort(out, function(a, b) return a.n > b.n end)
  return out
end

-- Counted Adventurers whose addon does not know Own pace yet (Hero:MyState's op): until none is left it cannot be
-- picked, so every copy follows the same chapters (an older addon drops the rule it does not know).
function J:OwnPaceBlockers(f)
  local out = {}
  for _, name in ipairs(self:Counted(f)) do
    local h = ns.Hero:Get(f, name)
    if name ~= ns.Me() and not (h and h.op) then out[#out + 1] = name end
  end
  table.sort(out)
  return out
end

-- Why a Hero is away: "self", "forced" (by the leader), "vote" (the fellowship's vote to go on without them, U376),
-- "auto" (not seen for the rule's number of days), or nil.
-- Never counted: a Friend of the fellowship (SPEC §1.1), or one of the Fallen of a survival challenge (§9.2). Never away
-- either, not in the counts, and never the next Leader before someone who plays on.
function J:Uncounted(f, name)
  local m = f.members[name]
  if not m then return false end
  return m.friend == true or (f.falls ~= nil and ns.Challenges:Fallen(f, name) ~= nil)
end

-- aw: who is away by the rule as a change's maker saw it ({ name = true }, F.Claim), instead of this addon's own view.
function J:Away(f, name, aw)
  local m = f.members[name]
  -- (A Fallen went "away" after the rule's days and was counted as away; seen in the check of 1 Nov 2026, 11:30.)
  if not m or self:Uncounted(f, name) then return nil end
  if m.away then return m.away end
  if aw then return aw[name] and "auto" or nil end
  local r = f.rules
  if not r.awayNever and name ~= ns.Me() and time() - ns.Hero:LastSeen(f, name) > (r.awayDays or 14) * 86400 then return "auto" end
  return nil
end

-- Heroes not away, highest level first. The Fallen of a survival challenge are not counted either: their journey
-- ended, so they no longer hold the fellowship back (SPEC §9, Fellowship/Challenges.lua). Nor are Friends of the
-- fellowship (SPEC §1.1).
-- Who is away by the rule as this addon sees it (not seen for the rule's days): { name = true }, for a change to carry.
function J:AutoAway(f)
  local out = {}
  for name in pairs(f.members) do if self:Away(f, name) == "auto" then out[name] = true end end
  return out
end

function J:Counted(f, aw)
  local list = {}
  for name in pairs(f.members) do
    if not self:Uncounted(f, name) and not self:Away(f, name, aw) then list[#list + 1] = name end
  end
  table.sort(list, function(a, b)
    local la, lb = level(f, a), level(f, b)
    if la ~= lb then return la > lb end
    return a < b
  end)
  return list
end

-- The Heroes who set the pace: counted, and not catching up (27 Oct 2026). Chapter goals, clears and milestones wait
-- for them only; a newcomer catching up counts from the time they reach the floor (J:CatchingUp). Votes, standings
-- and the counts still list everyone counted.
function J:Pacing(f)
  local list = {}
  for _, name in ipairs(self:Counted(f)) do if not self:CatchingUp(f, name) then list[#list + 1] = name end end
  return list
end

-- The dungeons placed in chapter n: { key, role, d (the DUNGEONS entry) }, by best level.
function J:InChapter(f, n)
  local list = {}
  for key, p in pairs(f.journey.place) do
    local d = p.ch == n and ns.Dungeon(key) -- (only this chapter's are looked up: every refresh asks, for every chapter)
    if d then list[#list + 1] = { key = key, role = p.role, d = d } end
  end
  table.sort(list, function(a, b)
    if a.d[3] ~= b.d[3] then return a.d[3] < b.d[3] end
    return a.key < b.key
  end)
  return list
end

-- The bridge dungeons of chapter n + 1: they may be run in chapter n already (SPEC §1), so chapter n lists them too
-- (asked for after the in-game run of 27 Oct 2026). They still count for their own chapter; x.early is that chapter.
function J:EarlyBridges(f, n)
  local list = {}
  for _, x in ipairs(self:InChapter(f, n + 1)) do
    if x.role == "b" then x.early = n + 1; list[#list + 1] = x end
  end
  return list
end

-- A chapter's dungeons as its pages list them: its own, then the next chapter's bridges.
-- The suggested order (the owner, 7 Nov 2026): the mandatory ones first, lowest levels first (ties: the one with more
-- dungeon quests), then the bridges and the optional ones, so the first mandatory one not cleared is the one to do next.
local ROLE_ORDER = { m = 1, b = 2, o = 3 }
function J:ChapterList(f, n)
  local list, quests = self:InChapter(f, n), {}
  for _, x in ipairs(list) do quests[x.key] = ns.QuestLists and #ns.QuestLists:DungeonQuests(f, x.key) or 0 end
  table.sort(list, function(a, b)
    local ra, rb = ROLE_ORDER[a.role] or 3, ROLE_ORDER[b.role] or 3
    if ra ~= rb then return ra < rb end
    if a.d[3] ~= b.d[3] then return a.d[3] < b.d[3] end
    if quests[a.key] ~= quests[b.key] then return quests[a.key] > quests[b.key] end
    return a.key < b.key
  end)
  for _, x in ipairs(self:EarlyBridges(f, n)) do list[#list + 1] = x end
  return list
end

-- The dungeon to do next in chapter n: the first mandatory one, in the suggested order, that neither the fellowship nor
-- you have cleared (the owner, 11 Nov 2026: with "Every Adventurer" it stayed on a dungeon you had already done). nil
-- when the chapter has fewer than two mandatory dungeons (one needs no suggestion) or none is left for you. Second: that
-- dungeon also when it is the only one (its row has the red button, U294).
function J:NextDungeon(f, n, list)
  local count, key, me = 0, nil, ns.Me()
  for _, x in ipairs(list or self:ChapterList(f, n)) do
    if x.role == "m" and not x.early then
      count = count + 1
      if not key and not self:ClearedBy(f, x.key)[me] and self:DungeonState(f, n, x) ~= "cleared" then key = x.key end
    end
  end
  return count >= 2 and key or nil, key
end

-- Each role's colour: { on parchment and cards, on dark pictures }. Mandatory gold, bridge blue, optional green.
J.ROLE_COLOR = { m = { "A8761E", "F0C860" }, b = { "2F6FAE", "8CC0F0" }, o = { "4F7F3F", "A8D090" } }

-- Mandatory and bridge dungeons (optional ones never block progress, nor one the game has not opened yet).
function J:Required(f, n)
  local list = {}
  for _, x in ipairs(self:InChapter(f, n)) do
    if x.role ~= "o" and ns.IsOpen(x.key, f) then list[#list + 1] = x end
  end
  return list
end

-- Who has cleared a dungeon: f.runs[key] = { name = time } (Fellowship/Clears.lua).
function J:ClearedBy(f, key)
  local who = f.runs and f.runs[key]
  return type(who) == "table" and who or {}
end

-- Cleared by the clear requirement: one run, a number of Heroes, or every counted Hero.
function J:Cleared(f, key)
  local who = self:ClearedBy(f, key)
  if not next(who) then return false end
  if self:OwnPace(f) then return who[ns.Me()] ~= nil end
  local r = f.rules
  if r.clearMode == "one" then
    -- Anyone counted (not a Friend of the fellowship, whose clears are never needed, nor the Fallen), or who has left
    -- (review of 11 Nov 2026).
    for name in pairs(who) do if not self:Uncounted(f, name) then return true end end
    return false
  end
  local counted = self:Pacing(f)
  local have = 0
  for _, name in ipairs(counted) do if who[name] then have = have + 1 end end
  if r.clearMode == "n" then return have >= math.min(r.clearN, #counted) end
  return have >= #counted
end

-- The furthest chapter the fellowship has reached. Every chapter before it stays complete, also when a Hero joins
-- or comes back from away (decided after the in-game self-test): newcomers catch up on their own. Only the leader's
-- Undo clear and Journey Admin's Back to this chapter (U231) take the fellowship back (J:Reopen).
function J:Reached(f) return math.max(1, tonumber(f.reached) or 1) end

-- The earlier chapter a dungeon's clear holds complete: it is needed in a chapter before the current one. nil when
-- it is optional or in the current chapter or later.
function J:ReopensChapter(f, key)
  local p = f.journey.place[key]
  if not p or p.role == "o" then return nil end
  if p.ch < self:CurrentIndex(f) then return p.ch end
  return nil
end

-- Back to chapter n: from n on, chapters count again by their own clears and levels. reopenV: the version of this
-- change (the op gets f.v + 1), so a copy taken later lowers f.reached only for a newer reopen (Sync, SNAP).
function J:Reopen(f, n)
  if n < self:Reached(f) then f.reached = n end
  f.reopenV = f.v + 1
end

-- How many counted Heroes (not those catching up) have reached chapter ch's cap, and of how many.
function J:AtCap(f, ch)
  local counted, there = self:Pacing(f), 0
  for _, name in ipairs(counted) do if level(f, name) >= ch.cap then there = there + 1 end end
  return there, #counted
end

-- The chapter's own goal: its required dungeons cleared, or without them (the Prologue) every counted Hero at the cap;
-- with Everyone to the cap first both (U226, the owner, 15 Nov 2026: "kinda like the first chapter").
function J:GoalDone(f, n)
  local ch = f.journey.chapters[n]
  if not ch then return true end
  if self:OwnPace(f) then
    for _, x in ipairs(self:Required(f, n)) do if not self:Cleared(f, x.key) then return false end end
    return #self:Required(f, n) > 0 or level(f, ns.Me()) >= ch.cap
  end
  local req = self:Required(f, n)
  for _, x in ipairs(req) do if not self:Cleared(f, x.key) then return false end end
  if f.solo then return true end -- (on your own no cap holds a chapter, U241)
  if not self:CapHolds(f, n, req) then return true end
  local there, of = self:AtCap(f, ch)
  return of > 0 and there == of
end
-- The cap holds chapter n: Everyone to the cap first, or no Required dungeons. req: J:Required(f, n) when known.
function J:CapHolds(f, n, req) return f.rules.capFirst or #(req or self:Required(f, n)) == 0 end
-- Chapter n's floor needs no step of its own: the chapter before held everyone at its cap, at or over this floor, as the
-- Prologue and Everyone to the cap first do (the owner, 17 Nov 2026: "That is the last step of chapter 2"). Chapters
-- done follow the rule as it is, like the others (the owner, 17 Nov 2026: "everyone should reach cap before next chapter
-- opens and all Dungeons are completed. If it's off the next chapter opens if Dungeons are completed").
function J:FloorHeld(f, n)
  local prev, ch = f.journey.chapters[n - 1], f.journey.chapters[n]
  return prev ~= nil and ch ~= nil and prev.cap >= self:FloorLevel(f, ch) and self:CapHolds(f, n - 1)
end

-- Everyone to the cap first, just turned on (the owner, 17 Nov 2026: the fellowship stood in Chapter III, three below
-- Chapter II's cap): the first chapter before the current one that its dungeons completed while not every counted
-- Hero has reached its cap, to go back to (F:CapBackCheck). nil: none. Only the cap is asked again, not the clears. On
-- the best levels the copy knows (the owner, 17 Nov 2026: "make sure that the chapter actually moves back"; waiting for
-- a level heard since the Leader's login never came for an Adventurer who plays at other times).
function J:CapBack(f)
  if self:OwnPace(f) then return nil end
  for n = 1, self:CurrentIndex(f) - 1 do
    local ch = f.journey.chapters[n]
    if #self:Required(f, n) > 0 then
      local there, of = self:AtCap(f, ch)
      if there < of then return n end
    end
  end
end

-- Complete: reached past it, or its goal and its Required milestones (Rules/Milestones.lua) are done.
function J:Done(f, n)
  if f.solo or self:OwnPace(f) then return n < self:CurrentIndex(f) end
  if n < self:Reached(f) then return true end
  return self:Complete(f, n)
end
-- Chapter n complete on its own (its goal and Required milestones), whatever was reached: Back to this chapter (U231)
-- is greyed while it is, since the chapter would complete again at once.
function J:Complete(f, n)
  if not f.journey.chapters[n] then return true end
  if self:OwnPace(f) then return self:DoneFor(f, n, ns.Me()) end
  return self:GoalDone(f, n) and #ns.Milestones:OpenRequired(f, n) == 0
end

-- Number of the current chapter (#chapters + 1 when the journey is complete). It only moves forward: reaching a
-- chapter is remembered in f.reached.
function J:CurrentIndex(f)
  -- On your own (U241): the chapter your level is in, the last whose floor you have reached; complete at the last
  -- chapter's cap once its dungeons are cleared.
  -- In Own pace your own (U375); the fellowship's (f.reached) waits meanwhile.
  if self:OwnPace(f) then return self:ChapterOf(f, ns.Me()) end
  if f.solo then
    local chs, lvl = f.journey.chapters, level(f, ns.Me())
    local cur = self:LevelChapter(f, lvl)
    if chs[cur] and cur == #chs and lvl >= chs[cur].cap and self:GoalDone(f, cur) then cur = cur + 1 end
    return cur
  end
  local cur = #f.journey.chapters + 1
  for n = 1, #f.journey.chapters do if not self:Done(f, n) then cur = n break end end
  if cur > self:Reached(f) then f.reached = cur end
  return cur
end

-- { n, of, floor, cap, name } of the current chapter, or nil when the journey is complete.
function J:Current(f)
  local n = self:CurrentIndex(f)
  local ch = f.journey.chapters[n]
  if not ch then return nil end
  return { n = n, of = #f.journey.chapters, floor = ch.floor, cap = ch.cap, name = ch.name }
end

function J:FloorLevel(f, ch) return ch.floor - f.rules.floorTol end
-- The highest level that is not over the cap (its allowance included): a level above it is over.
function J:CapLevel(f, ch) return ch.cap + f.rules.capTol end

-- Counted Heroes below the floor of chapter n who hold it. Newcomers catching up do not (27 Oct 2026): someone who
-- joins, or takes a place, below the floor counts from the time they reach it (J:CatchingUp).
function J:Below(f, n)
  local ch, list = f.journey.chapters[n], {}
  if not ch or self:OwnPace(f) or f.rules.floorWait == false then return list end -- (in Own pace nobody holds anyone, U375)
  return self:BelowFloor(f, n)
end
-- Counted Heroes below the floor of chapter n, whether or not they hold it (Wait for the floor off: a goal, not a lock).
function J:BelowFloor(f, n)
  local ch, list = f.journey.chapters[n], {}
  if not ch or self:OwnPace(f) then return list end
  for _, name in ipairs(self:Counted(f)) do
    if level(f, name) < self:FloorLevel(f, ch) and not self:CatchingUp(f, name) then list[#list + 1] = name end
  end
  return list
end

-- A newcomer still below the floor of the current chapter (members[name].catching, set when they joined below it).
function J:CatchingUp(f, name)
  local m = f.members[name]
  return m ~= nil and m.catching == true
end

-- Marks a newcomer catching up when they arrive below the current chapter's floor while the fellowship is past its
-- first chapter (after the Prologue) (Fellowship:Apply, join and swap). Friends joining at the start hold the first
-- chapter as usual.
-- Does someone at level lvl joining now catch up (below the floor of a chapter past the first)? The change that lets
-- them in carries the answer, so every copy marks them the same (Fellowship:Apply).
function J:Newcomer(f, lvl)
  local ch = self:Current(f)
  local first = (f.journey.chapters[1] and f.journey.chapters[1].art == "prologue") and 2 or 1
  if self:OwnPace(f) then return false end -- (nobody catches up: each starts in their own chapter, U375)
  return ch ~= nil and ch.n > first and (tonumber(lvl) or 0) < self:FloorLevel(f, ch)
end

-- Their level reached the current floor: from now on they count like everyone (Hero:Store). Returns true when it changed.
function J:CaughtUp(f, name)
  local m = f.members[name]
  local ch = m and m.catching and self:Current(f)
  if ch and level(f, name) >= self:FloorLevel(f, ch) then m.catching = nil return true end
  if m and m.catching and not ch then m.catching = nil return true end
  return false
end

-- Dungeons of the current chapter are open when nobody counted is below the floor.
function J:Unlocked(f) return #self:Below(f, self:CurrentIndex(f)) == 0 end

-- How far Heroes can read ahead: every chapter (rule, or the leader), else up to the current one.
function J:MaxView(f, me)
  local count = #f.journey.chapters
  if f.rules.showFuture or f.leader == me then return count end
  return math.min(self:CurrentIndex(f), count)
end

-- A dungeon of the journey is open in an earlier chapter, in the current one once it is unlocked, and as a
-- bridge one chapter early. A raid is open once the Endgame is (Fellowship/Endgame.lua). Neither before the game opens
-- it (ns.IsOpen: a date Blizzard announced).
function J:Open(f, key)
  if not ns.IsOpen(key, f) then return false end
  local p = f.journey.place[key]
  if not p then return ns.Endgame:Tracked(f, key) end -- (a raid: open for one of the fellowship, U373)
  -- In Own pace every dungeon of the journey: one run early or above its levels counts when your chapter reaches it.
  if self:OwnPace(f) then return true end
  local cur = self:CurrentIndex(f)
  local unlocked = self:Unlocked(f)
  return p.ch < cur or (p.ch == cur and unlocked) or (p.ch == cur + 1 and p.role == "b" and unlocked)
end

-- State of a dungeon in chapter n: "cleared", "open" or "locked".
function J:DungeonState(f, _, x)
  if self:Cleared(f, x.key) then return "cleared" end
  return self:Open(f, x.key) and "open" or "locked"
end

-- With levels (the "Waiting for ..." lines) you are "you": the You card said "you're the last one" next to
-- "Waiting for Edstromar (2)" (seen in the tour).
local function names(f, list, withLevel)
  local out = {}
  for _, name in ipairs(list) do
    local mine = withLevel and name == ns.Me()
    local text = (mine and L.NAME_YOU or ns.Short(name)) .. (withLevel and (" (" .. level(f, name) .. ")") or "")
    -- You first ("Waiting for you (2), Brannic (2), ..."), not somewhere in the middle.
    if mine then table.insert(out, 1, text) else out[#out + 1] = text end
  end
  return table.concat(out, ", ")
end
J.Names = names

-- The status banner of chapter n: { icon, title, text, color, step } (SPEC §2).
function J:Banner(f, n)
  local ch = f.journey.chapters[n]
  if not ch then return { icon = "done", title = L.BN_JOURNEY_DONE, text = L.BN_JOURNEY_DONE_TEXT, color = "3E7A3A", step = "", stage = "end" } end
  local cur = self:CurrentIndex(f)
  local req = self:Required(f, n)
  -- On your own (U241): chapters come and go with your level.
  if f.solo and n ~= cur then
    if n > cur then return { icon = "locked", title = L.BN_NOT_STARTED, text = L.BN_SOLO_LATER:format(ch.floor), color = "7A6A55", step = "", stage = "later" } end
    return { icon = "done", title = L.BN_SOLO_PAST, text = L.BN_SOLO_PAST_TEXT, color = "3E7A3A", step = "", stage = "done" }
  end
  if n > cur then
    -- The chapter just before it, and where the fellowship is when that is further back (every later chapter said
    -- "opens when Chapter I is complete"; seen in game).
    local text = L.BN_NOT_STARTED_TEXT:format(J.Roman(n - 1))
    if n - 1 > cur then text = text .. (self:OwnPace(f) and L.BN_OWN_NOW or L.BN_NOT_STARTED_NOW):format(J.Roman(cur)) end
    return { icon = "locked", title = L.BN_NOT_STARTED, text = text, color = "7A6A55", step = "", stage = "later" }
  end
  if n < cur then
    return { icon = "done", title = L.BN_COMPLETE, text = #req > 0 and L.BN_COMPLETE_DUNGEONS or L.BN_COMPLETE_LEVELS:format(ch.cap),
      color = "3E7A3A", step = #req > 0 and L.STEP_3_DONE or L.STEP_2_DONE, stage = "done" }
  end
  local below = self:Below(f, n)
  if #below > 0 then
    return { icon = "waiting", title = L.BN_WAITING, text = L.BN_WAITING_TEXT:format(self:FloorLevel(f, ch), names(f, below, true)),
      color = "B8742A", step = L.STEP_1_FLOOR, stage = "floor", below = below }
  end
  -- Dungeons (or levels) done, Required milestones left.
  local open = ns.Milestones:OpenRequired(f, n)
  if #open > 0 and self:GoalDone(f, n) then
    local text = #open == 1 and L.BN_MILESTONES_TEXT_1:format(open[1].name) or L.BN_MILESTONES_TEXT_N:format(#open, open[1].name)
    return { icon = "open", title = L.BN_MILESTONES, text = text, color = "2E5E9A", step = L.STEP_MILESTONES, stage = "milestones" }
  end
  local left = {}
  for _, x in ipairs(req) do if not self:Cleared(f, x.key) then left[#left + 1] = x end end
  -- Own pace (U375): your chapter, by its dungeons' best levels, never a floor or cap.
  if self:OwnPace(f) then
    local lvl = level(f, ns.Me())
    if #req == 0 then return { icon = "level", title = L.BN_OWN_LEVEL, text = L.BN_OWN_LEVEL_TEXT:format(ch.cap, lvl), color = "2E5E9A", step = "", stage = "level" } end
    local lo, hi = self:BestLevels(f, n)
    return { icon = "open", title = L.BN_OWN, text = L.BN_OWN_TEXT:format(#req - #left, #req, lo, hi, lvl), color = "2E7A3E", step = "", stage = "run" }
  end
  -- On your own, done here: the next chapter comes with your level (U241).
  if #left == 0 and f.solo then
    local nx = f.journey.chapters[n + 1]
    return { icon = "done", title = L.BN_SOLO_DONE, text = nx and L.BN_SOLO_NEXT:format(J.Roman(n + 1), nx.floor) or L.BN_SOLO_END:format(ch.cap),
      color = "3E7A3A", step = "", stage = "done" }
  end
  -- No dungeons (the Prologue), or all cleared while Everyone to the cap first holds the chapter (U226).
  if #left == 0 then
    local there, of = self:AtCap(f, ch)
    return { icon = "level", title = L.BN_LEVEL, text = (#req == 0 and L.BN_LEVEL_TEXT or L.BN_CAPFIRST_TEXT):format(ch.cap, there, of),
      color = "2E5E9A", step = #req == 0 and L.STEP_2_LEVEL or nil, stage = "level" }
  end
  local text = L.BN_OPEN_TEXT:format(#req - #left, #req) .. (#left > 0 and L.BN_OPEN_NEXT:format(left[1].d[2]) or "")
  return { icon = "open", title = L.BN_OPEN, text = text, color = "2E7A3E", step = L.STEP_2_RUN, stage = "run" }
end

-- The stages of chapter n, for the Chapter page's track (28 Oct 2026): everyone at the floor, then the dungeons (or
-- levelling to the cap when it has none), the Required milestones when it has any, then complete. Each node:
-- { key, label, state = "done" | "current" | "todo" }. Also returns the banner (its colour marks the current node).
function J:Stages(f, n)
  local ch = f.journey.chapters[n]
  if not ch then return {}, self:Banner(f, n) end
  local b = self:Banner(f, n)
  if self:OwnPace(f) then return {}, b end -- (Own pace: no floor or cap to step through, U375)
  local hasDungeons = #self:Required(f, n) > 0
  local nodes, fl = {}, self:FloorLevel(f, ch)
  -- (A floor of level 1, the Prologue's, is always reached: no stage for it, U236. Nor one the chapter before held,
  -- J:FloorHeld, unless someone is below it now.)
  -- (On your own neither, U241: the chapter follows your level.)
  -- (Nor with Wait for the floor off: the floor is a goal, not a step.)
  if fl > 1 and not f.solo and f.rules.floorWait ~= false and (b.stage == "floor" or not self:FloorHeld(f, n)) then nodes[1] = { key = "floor", label = L.STAGE_FLOOR:format(fl) } end
  if hasDungeons or not f.solo then
    nodes[#nodes + 1] = { key = hasDungeons and "run" or "level", label = hasDungeons and L.STAGE_RUN or L.STAGE_LEVEL:format(ch.cap) }
  end
  -- Everyone to the cap first (U226): levelling to the cap after the dungeons, as in the Prologue.
  if hasDungeons and f.rules.capFirst and not f.solo then nodes[#nodes + 1] = { key = "level", label = L.STAGE_LEVEL:format(ch.cap) } end
  for _, m in ipairs(ns.Milestones:List(f, n)) do
    if m.req then nodes[#nodes + 1] = { key = "milestones", label = L.STAGE_MILESTONES }; break end
  end
  nodes[#nodes + 1] = { key = "complete", label = L.STAGE_COMPLETE }
  -- On your own, a chapter with nothing to do but level has no track (U256: a lone ticked Complete read as done at
  -- level 1, the check of 17 Nov 2026).
  if f.solo and #nodes == 1 then return {}, b end
  local at = 0 -- the current node; 0 = not started, past the last = all done
  if b.stage == "done" then at = #nodes + 1
  elseif b.stage ~= "later" then
    for i, x in ipairs(nodes) do if x.key == b.stage then at = i end end
  end
  for i, x in ipairs(nodes) do x.state = i < at and "done" or (i == at and "current" or "todo") end
  return nodes, b
end

-- The first level that is no longer "ready" in a chapter: the cap; in a one-level chapter (floor = cap, such as
-- 60-60 for raids) being at that level is ready, only above it counts as over.
local function readyBelow(ch) return ch.floor >= ch.cap and ch.cap + 1 or ch.cap end

-- Overview counts for chapter n: below the floor, ready, at the cap (with its allowance), over the cap, away.
-- (Over the cap is its own count since 27 Oct 2026: it was folded into "at or over the cap" and hard to spot.)
function J:Counts(f, n)
  local ch = f.journey.chapters[n]
  if not ch then return {} end
  local fl, top, over = self:FloorLevel(f, ch), readyBelow(ch), self:CapLevel(f, ch)
  local below, ready, cap, above, away = 0, 0, 0, 0, 0
  -- (A Friend of the fellowship and the Fallen are not in the counts: they never hold anyone back. The Fallen were,
  -- "4 Below the floor" beside 3 on the right page; seen in the check of 1 Nov 2026, 11:30.)
  for name in pairs(f.members) do
    if not self:Uncounted(f, name) then
      if self:Away(f, name) then away = away + 1
      else
        local lv = level(f, name)
        if lv < fl then below = below + 1 elseif lv < top then ready = ready + 1 elseif lv <= over then cap = cap + 1 else above = above + 1 end
      end
    end
  end
  return { { L.CNT_BELOW, below, "B0321E" }, { L.CNT_READY, ready, "2E7A3E" }, { L.CNT_CAP, cap, "B8742A" },
    { L.CNT_OVER, above, "C0392B" }, { L.CNT_AWAY, away, "ink2" } }
end

-- Where the Heroes stand in chapter n (Chapter page): groups { label, range, color, rows = { { name, note } } }, and
-- .catching: newcomers catching up below the floor ({ { name, note } }), who hold nobody back, so they are no red
-- Below the floor row but one grey line under the list (U252, the roadmap review of 17 Nov 2026).
function J:Groups(f, n)
  local ch = f.journey.chapters[n]
  if not ch then return {} end
  local fl, cap, over, top = self:FloorLevel(f, ch), ch.cap, self:CapLevel(f, ch), readyBelow(ch)
  -- Levels to a target with the XP into this level, as the You card says it ("2.6 levels"; the whole "3 levels"
  -- here disagreed with it; seen in the check, 29 Oct 2026).
  local function far(name, target)
    local k = ns.Pace.LevelsLeft(f, name, target)
    if k == math.floor(k) then return (k == 1 and L.LEVELS_1 or L.LEVELS_N):format(k) end
    return L.LEVELS_DEC:format(k)
  end
  local g = {
    { label = L.GRP_BELOW, range = L.GRP_BELOW_RANGE:format(fl), color = "B0321E", rows = {} },
    { label = L.GRP_READY, range = fl >= top - 1 and L.GRP_READY_ONE:format(top - 1) or L.GRP_READY_RANGE:format(fl, top - 1),
      color = "2E7A3E", rows = {} },
    { label = L.GRP_CAP, range = over > top and L.GRP_READY_RANGE:format(top, over) or L.GRP_READY_ONE:format(top),
      color = "B8742A", rows = {} },
    { label = L.GRP_OVER, range = L.GRP_CAP_RANGE:format(over + 1), color = "C0392B", rows = {} },
    { label = L.GRP_AWAY, range = L.GRP_AWAY_RANGE, color = "ink2", rows = {} },
    catching = {},
  }
  for _, name in ipairs(self:Counted(f)) do
    local l = level(f, name)
    if l < fl then
      if self:CatchingUp(f, name) then table.insert(g.catching, { name = name, note = L.NOTE_CATCHING:format(far(name, fl)) })
      else table.insert(g[1].rows, { name = name, note = L.NOTE_TO_FLOOR:format(far(name, fl)) }) end
    elseif l < top then table.insert(g[2].rows, { name = name, note = l < cap and L.NOTE_TO_CAP:format(far(name, cap)) or L.NOTE_AT_CAP })
    elseif l > over then table.insert(g[4].rows, { name = name, note = L.NOTE_OVER_BY:format(l - over) })
    else table.insert(g[3].rows, { name = name, note = l > cap and L.NOTE_OVER_ALLOWED:format(l - cap) or L.NOTE_AT_CAP })
    end
  end
  local away = {}
  for name in pairs(f.members) do if self:Away(f, name) then away[#away + 1] = name end end
  table.sort(away)
  for _, name in ipairs(away) do
    local why = self:Away(f, name)
    table.insert(g[5].rows, { name = name, note = (why == "forced" and L.NOTE_AWAY_FORCED) or (why == "vote" and L.NOTE_AWAY_VOTE)
      or (why == "auto" and L.NOTE_AWAY_AUTO:format(math.floor((time() - ns.Hero:LastSeen(f, name)) / 86400)) or L.NOTE_AWAY) })
  end
  return g
end

-- The level track of chapter n (GLOSSARY.md): its floor and cap, the levels it spans (lo..hi: one below the floor
-- to one past the cap, wider when someone is further out), and the counted Heroes by level, highest first
-- ({ level, names }). Heroes at one level share one entry: one marker with a number on the track. Newcomers catching
-- up are left off: their grey line names them, and a level-2 marker stretched the track for everyone (#124 of the
-- check of 26 Nov 2026).
function J:TrackLevels(f, n)
  local ch = f.journey.chapters[n]
  if not ch then return nil end
  local t = { floor = self:FloorLevel(f, ch), cap = ch.cap, levels = {} }
  local at = {}
  for _, name in ipairs(self:Counted(f)) do -- highest level first, then by name
    local l = level(f, name)
    if not self:CatchingUp(f, name) then
      if not at[l] then
        at[l] = { level = l, names = {} }
        t.levels[#t.levels + 1] = at[l]
      end
      table.insert(at[l].names, name)
    end
  end
  local top, bottom = t.levels[1], t.levels[#t.levels]
  t.lo = math.min(t.floor - 1, bottom and bottom.level or t.floor)
  t.hi = math.max(t.cap + 1, top and top.level or t.cap)
  return t
end

-- Heroes over the cap (+ allowance) in the current chapter.
function J:OverCap(f)
  local ch = self:Current(f)
  local list = {}
  if not ch or self:NoCap(f) then return list end
  for _, name in ipairs(self:Counted(f)) do if level(f, name) > self:CapLevel(f, ch) then list[#list + 1] = name end end
  return list
end

---------------------------------------------------------------------------
-- Journey data: checking a journey that another Hero sends, and the export string
---------------------------------------------------------------------------
J.MAX_CHAPTERS = 30

-- A clean copy of a journey, or nil when it is not valid.
function J.Clean(journey)
  if type(journey) ~= "table" or type(journey.chapters) ~= "table" then return nil end
  local out = { chapters = {}, place = {} }
  for i, c in ipairs(journey.chapters) do
    if i > J.MAX_CHAPTERS or type(c) ~= "table" then return nil end
    local floor, cap = tonumber(c.floor), tonumber(c.cap)
    local name = type(c.name) == "string" and strtrim(c.name) or ""
    -- floor = cap is allowed: a one-level chapter, such as 60-60 for raids. Up to the game's cap.
    if not floor or not cap or floor < 1 or cap > ns.LevelCap() or floor > cap or name == "" or #name > 48 then return nil end
    -- art: the chapter's picture (a preset chapter's number, or "prologue"); none: by its place, as before.
    local art = c.art == "prologue" and "prologue" or (tonumber(c.art) and math.floor(c.art) >= 1 and math.floor(c.art) <= 30 and math.floor(c.art)) or nil
    out.chapters[i] = { name = name, floor = math.floor(floor), cap = math.floor(cap), color = type(c.color) == "string" and c.color:match("^%x%x%x%x%x%x$") and c.color or ns.PALETTE[(i - 1) % #ns.PALETTE + 1],
      milestones = ns.Milestones.Clean(c.milestones), art = art }
  end
  if #out.chapters == 0 then return nil end
  for key, p in pairs(type(journey.place) == "table" and journey.place or {}) do
    -- Old keys (Blackrock Depths' two parts) become placements of one dungeon, each with its half of the bosses.
    local old = ns.KEY_ALIAS[key]
    if old then key = old end
    -- A dungeon of any game: one this game lacks keeps its place, and the pages skip it until the game has it.
    if ns.KnownKey(key) and type(p) == "table" and (p.role == "m" or p.role == "b" or p.role == "o")
      and tonumber(p.ch) and p.ch >= 1 and p.ch <= #out.chapters then
      out.place[key] = { ch = math.floor(p.ch), role = p.role }
      -- Needed bosses chosen in Journey Admin (boss tokens, see Fellowship/Clears.lua); nil = every boss.
      if type(p.bosses) == "table" then
        local bosses = {}
        for _, tok in ipairs(p.bosses) do
          if type(tok) == "string" and tok:match("^[en].") and #tok <= 80 and #bosses < 40 then bosses[#bosses + 1] = tok end
        end
        out.place[key].bosses = bosses
      elseif old then
        out.place[key].bosses = J.SplitTokens(ns.BaseKey(key), tonumber(key:match("#(%d+)$")) or 1)
      end
    end
  end
  return out
end

-- The boss tokens of part i of a dungeon's split (Data/Dungeons.lua, DUNGEON_SPLITS): the game's encounter when it
-- knows the boss, else its name (learned on the kill).
function J.SplitTokens(base, i)
  local part = ns.DUNGEON_SPLITS[base] and ns.DUNGEON_SPLITS[base][i]
  if not part then return nil end
  local _, all = ns.Clears:DataBosses(base)
  local out = {}
  for _, name in ipairs(part) do
    -- (Optional bosses stay out, as everywhere: Princess Moira, the Grim Guzzler's, the Vault.)
    if not ns.OPTIONAL_BOSSES[name] then
      local tok = "n" .. name
      for _, b in ipairs(all or {}) do if b.name == name then tok = b.tok end end
      out[#out + 1] = tok
    end
  end
  return out
end

-- Kills, clears, undone clears, history and Gatherings saved under old keys move to the new ones.
function J.MigrateKeys(f)
  for old, new in pairs(ns.KEY_ALIAS) do
    for _, t in ipairs({ f.kills, f.runs, f.undone }) do
      if type(t) == "table" and t[old] ~= nil then
        if t[new] == nil then t[new] = t[old] end
        t[old] = nil
      end
    end
    for _, e in ipairs(type(f.history) == "table" and f.history or {}) do if e.key == old then e.key = new end end
    for _, g in pairs(type(f.gatherings) == "table" and f.gatherings or {}) do
      if type(g) == "table" and g.key == old then g.key = ns.BaseKey(old) end
    end
  end
end

J.EXPORT_PREFIX = "JTF1:"

function J.Export(journey) return J.EXPORT_PREFIX .. ns.Serialize.Encode(J.Clean(journey) or journey) end

-- The journey in an export string, or nil.
function J.Import(text)
  text = strtrim(text or "")
  if text:sub(1, #J.EXPORT_PREFIX) ~= J.EXPORT_PREFIX then return nil end
  local data, ok = ns.Serialize.Decode(text:sub(#J.EXPORT_PREFIX + 1))
  return ok and J.Clean(data) or nil
end

-- Problems with chapter n of a (draft) journey, for Journey Admin.
function J.Issues(journey, n)
  local out = {}
  local ch, prev = journey.chapters[n], journey.chapters[n - 1]
  if ch and ch.floor > ch.cap then out[#out + 1] = L.ISSUE_FLOOR_CAP end
  if ch and prev and prev.cap ~= ch.floor then out[#out + 1] = L.ISSUE_PREV_CAP:format(prev.cap) end
  return out
end
