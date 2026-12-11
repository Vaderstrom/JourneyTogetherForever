-- What WoW Addon Webhooks for Discord posts (SPEC §7, docs/SAVED-DATA.md): on logout (and /reload) the fellowship of the
-- character logging out is written to the outbox, JourneyTogetherForeverDB.webhooks.groups[fellowshipId]: the board
-- (a kept post, drawn by Webhooks/card.html) and the news (chapter complete, dungeon cleared), with every value and
-- sentence the app shows. The app only delivers it: the rules and the wording stay here and in Locales/enUS.lua.
-- No frames here.
local _, ns = ...
local L = ns.L
local J = ns.Journey
local B = { FORMAT = 1, OUTBOX = 1, NEWS = 20, LATEST = 3 }
ns.Board = B

-- History entries the Latest list shows: runs, chapters, leader changes (SPEC §7.3).
local LATEST = { run = true, chapter = true, leader = true }
-- Standing of each Journey:Groups group, in its order.
local STANDING = { "below", "ready", "cap", "over", "away" }
local ROLE = { m = L.ROLE_MANDATORY, b = L.ROLE_BRIDGE, o = L.ROLE_OPTIONAL }

-- The Media file of a chapter's picture (Pages:SetChapterArt).
local function chapterPicture(f, n)
  local ch = f.journey.chapters[n]
  local art = ch and (ch.art or n)
  if art == "prologue" then return "ChapterPrologue" end
  return tonumber(art) and ("Chapter%02d"):format(art) or nil
end

-- "Torvi (24), Brannic (23)": like Journey's names with levels, but never "you" (the board is for the channel).
local function withLevels(f, list)
  local out = {}
  for i, name in ipairs(list) do out[i] = ("%s (%d)"):format(ns.Short(name), ns.Hero:Level(f, name)) end
  return table.concat(out, ", ")
end

local function heroes(f, n)
  local note, standing = {}, {}
  if J:OwnPace(f) then
    -- Own pace (U375): each one's own chapter and its clears, no floor or cap.
    for _, g in ipairs(J:OwnGroups(f)) do
      for _, r in ipairs(g.rows) do
        note[r.name] = g.n > #f.journey.chapters and L.BN_JOURNEY_DONE or L.BOARD_OWN_NOTE:format(J.Roman(g.n), r.cleared, r.of)
      end
    end
  else
    local groups = J:Groups(f, n)
    for i, g in ipairs(groups) do
      for _, r in ipairs(g.rows) do note[r.name], standing[r.name] = r.note, STANDING[i] end
    end
    for _, r in ipairs(groups.catching or {}) do note[r.name], standing[r.name] = r.note, "below" end
  end
  local counted, catching, friends, away, fallen = {}, {}, {}, {}, {}
  for _, name in ipairs(J:Counted(f)) do
    if J:CatchingUp(f, name) then catching[#catching + 1] = name else counted[#counted + 1] = name end
  end
  -- The Fallen (SPEC §9) stay on the board, last, as a memorial: the level they fell at, where and when.
  local falls = {}
  for name, m in pairs(f.members) do
    local e = f.falls and ns.Challenges:Fallen(f, name)
    if m.friend then friends[#friends + 1] = name; note[name] = L.STATUS_FRIEND
    elseif e then
      fallen[#fallen + 1] = name; falls[name] = e
      local day = ns.Challenges.Day(e.t)
      note[name] = e.zone and L.BOARD_FALLEN_IN:format(e.zone, day) or L.BOARD_FALLEN:format(day)
    elseif J:Away(f, name) then away[#away + 1] = name end
  end
  local function byLevel(a, b)
    local la, lb = ns.Hero:Level(f, a), ns.Hero:Level(f, b)
    if la ~= lb then return la > lb end
    return a < b
  end
  table.sort(friends, byLevel)
  table.sort(away, byLevel)
  table.sort(fallen, function(a, b) if falls[a].t ~= falls[b].t then return falls[a].t < falls[b].t end return a < b end)
  local list = {}
  local function add(names, group)
    for _, name in ipairs(names) do
      local h, m, e = f.heroes[name], f.members[name], falls[name]
      local xp = h and tonumber(h.xp) and tonumber(h.xpMax) and h.xpMax > 0 and ns.Clamp(h.xp / h.xpMax, 0, 1) or 0
      list[#list + 1] = { name = name, short = ns.Short(name), class = (h and h.class) or m.class,
        level = e and e.lvl or ns.Hero:Level(f, name), xp = e and 0 or xp, group = group,
        standing = not e and n and standing[name] or nil, text = (e or n) and note[name] or nil,
        seen = ns.Hero:LastSeen(f, name) }
    end
  end
  add(counted, "counted"); add(catching, "catching"); add(friends, "friend"); add(away, "away"); add(fallen, "fallen")
  return list
end

local function dungeons(f, n)
  local list, pacers = {}, J:Pacing(f)
  for _, x in ipairs(J:ChapterList(f, n)) do
    local count, who = 0, J:ClearedBy(f, x.key)
    for _, name in ipairs(pacers) do if who[name] then count = count + 1 end end -- (no Friends: "N of pacing")
    local state = J:DungeonState(f, n, x)
    list[#list + 1] = { key = ns.BaseKey(x.key), name = x.d[2], role = ROLE[x.role] or ROLE.o, state = state,
      done = state == "cleared", text = state == "cleared" and L.BOARD_CLEARED or L.BOARD_CLEARED_BY:format(count, #pacers),
      art = ns.DungeonScreen(x.key) }
  end
  return list
end

-- A picture in Media for a news post: the app converts the TGA, and posts without it when the file is missing.
local function media(name) return name and ("Media/%s.tga"):format(name) or nil end
-- A dungeon's: its loading screen from the game's files, as in the game, or else our own tile.
local function dungeonPicture(key) return ns.DungeonScreen(key) or media(ns.DUNGEON_TILE[ns.BaseKey(key)]) end

-- "Lea", "Pata": the names as the posts show them, for the app's Only when ("Who includes Lea").
local function shorts(list)
  local out = {}
  for i, name in ipairs(list) do out[i] = ns.Short(name) end
  return out
end

-- A first x can still be taken over while another counted Adventurer may bring an earlier deed: one done in a dungeon
-- waits there with their other messages until the run is over (Moments:Follow then moves it, but Discord already had
-- the first name; code review of 1.2.0). Settled once every other one has been heard from after it, or SETTLE later.
-- A deed's time is the game's server time, heard this PC's clock (or a relayer's): GetServerTime() - time() turns
-- one into the other, so a clock that runs ahead does not settle a first early (code review of 1.2.1).
B.SETTLE = 86400
function B:Settled(f, x)
  local now = ns.Firsts.Now()
  if now - x.time >= self.SETTLE then return true end
  local skew = now - time()
  for name, m in pairs(f.members) do
    local h = f.heroes and f.heroes[name]
    if name ~= x.name and name ~= ns.Me() and not m.friend and not (h and h.heard and h.heard + skew > x.time) then
      return false
    end
  end
  return true
end

-- The news, newest first: chapter complete (a "chapter" History entry: Chapter N unlocked, so N - 1 is complete) and
-- dungeon cleared (a run entry with Heroes who cleared it), and pictures. Older chapter entries without their number
-- are left out.
-- id is the History entry's id; name is the short name the weekly summary lists; fields are what the app's Only when
-- may test (Webhooks/webhooks.json names them): the completed chapter's number, the dungeon, who was there.
function B:News(f)
  local list = {}
  for _, e in ipairs(f.history) do
    if #list >= self.NEWS then break end
    if e.type == "chapter" and tonumber(e.ch) and e.ch > 1 then
      local done, nxt = f.journey.chapters[e.ch - 1], f.journey.chapters[e.ch]
      if done and nxt then
        list[#list + 1] = { id = e.id, kind = "chapter", time = e.time, picture = media(chapterPicture(f, e.ch - 1)),
          name = done.name, text = L.BOARD_EV_CHAPTER:format(f.name, e.ch - 1, done.name, e.ch, nxt.floor, nxt.cap),
          fields = { n = e.ch - 1 } }
      end
    elseif e.type == "run" and type(e.cleared) == "table" and #e.cleared > 0 then
      local d = ns.Dungeon(e.key)
      list[#list + 1] = { id = e.id, kind = "clear", time = e.time, picture = dungeonPicture(e.key),
        name = d and d[2] or nil, text = L.BOARD_EV_CLEAR:format(d and d[2] or tostring(e.key), ns.Clears.AndList(e.cleared)),
        fields = { dungeon = d and d[2] or nil, who = shorts(e.cleared) } }
    end
  end
  -- The pictures taken on this account with Take a picture (Fellowship/Moments.lua): screenshot is when, for the app
  -- to find the game's file (WoWScrnShot_MMDDYY_HHMMSS.jpg, the computer's own clock) and post it. Posted only where
  -- the player draws "Pictures from runs" to, which is nowhere until they do (Webhooks/webhooks.json).
  for i, p in ipairs(ns.Moments:Pictures(f)) do
    if i > self.NEWS then break end
    local d = p.key and ns.Dungeon(p.key)
    local who = p.names or { p.by }
    list[#list + 1] = { id = ("picture:%s:%d"):format(p.by or "", p.time), kind = "picture", time = p.time, screenshot = p.time,
      name = d and d[2] or nil, text = ns.Moments.PictureText(p),
      fields = { dungeon = d and d[2] or nil, who = shorts(who) } }
  end
  -- The fellowship's firsts (SPEC §8): posted only where the player draws "Firsts" to (default off). Only a settled
  -- one: what is posted stays posted.
  for _, x in ipairs(ns.Firsts:List(f)) do
    if self:Settled(f, x) then
      list[#list + 1] = { id = ("first:%s:%s"):format(x.key, x.name), kind = "first", time = x.time,
        name = ns.Short(x.name), text = L.BOARD_EV_FIRST:format(ns.Firsts.Text(x)), fields = { who = shorts({ x.name }) } }
    end
  end
  table.sort(list, function(a, b) return a.time > b.time end)
  -- The NEWS newest; a first kept back until it settled (up to SETTLE) has its own, older time, so it keeps its place
  -- past them while it is new, else it could be cut before the app ever saw it (code review of 1.2.1).
  local now, out = ns.Firsts.Now(), {}
  for i, n in ipairs(list) do
    if i <= self.NEWS or (n.kind == "first" and now - n.time < 2 * self.SETTLE) then out[#out + 1] = n end
  end
  return out
end

-- The board of fellowship f (docs/SAVED-DATA.md): the data Webhooks/card.html draws.
function B:Build(f)
  local cur = J:Current(f)
  local n = cur and cur.n
  local b = {
    format = self.FORMAT, saved = time(), by = ns.Me(), addon = ns.VERSION,
    fellowship = { id = f.id, name = f.name, faction = f.faction, color = f.color, emblem = f.emblem, leader = f.leader },
    journey = cur and "chapter" or "complete",
    heroes = heroes(f, n),
    latest = {},
  }
  for _, e in ipairs(f.history) do
    if #b.latest >= self.LATEST then break end
    if LATEST[e.type] then b.latest[#b.latest + 1] = ns.Clears:Text(e) end
  end
  if not cur then
    b.title = L.BN_JOURNEY_DONE
    b.summary = L.BOARD_SUMMARY_DONE:format(f.name, L.BN_JOURNEY_DONE)
    return b
  end
  local nodes, banner = J:Stages(f, n)
  b.title = L.CHIP_CHAPTER:format(cur.n, cur.of, cur.floor, cur.cap)
  -- Own pace (U375): the chapter is the board writer's own; each Adventurer's is on their row.
  if J:OwnPace(f) then b.ownPace, b.title = true, L.BOARD_OWN_TITLE:format(cur.n, cur.of) end
  b.chapter = { n = cur.n, of = cur.of, name = cur.name, floor = cur.floor, cap = cur.cap, picture = chapterPicture(f, n) }
  b.summary = L.BOARD_SUMMARY:format(f.name, b.title, banner.title)
  b.stageColor = banner.color -- the current stage's colour, as on the Chapter page's track
  b.stages = {}
  for i, x in ipairs(nodes) do b.stages[i] = { key = x.key, text = x.label, state = x.state } end
  b.dungeons = dungeons(f, n)
  if #b.dungeons == 0 then b.level = banner.stage == "level" and banner.text or nil end
  local below = J:Below(f, n)
  if #below > 0 then b.waiting = L.BN_WAITING_TEXT:format(J:FloorLevel(f, f.journey.chapters[n]), withLevels(f, below)) end
  return b
end

-- Fellowship f as an outbox group (WoW Addon Webhooks for Discord, its docs/PLUGINS.md §3). numbers: each Adventurer's
-- level, for the weekly summary.
function B:Group(f)
  local board = self:Build(f)
  local count, numbers = ns.Fellowship:Count(f), {}
  for _, h in ipairs(board.heroes) do numbers[h.short] = h.level end
  return { name = f.name, saved = board.saved, by = board.by, color = f.color,
    sub = (count == 1 and L.BOARD_SUB_ONE or L.BOARD_SUB):format(ns.Short(f.leader), count),
    kept = { board = { text = board.summary, data = board } }, news = self:News(f), numbers = numbers }
end

-- Write the current fellowship's group and drop the groups of fellowships no character on this account is in.
-- (Until 29 Oct 2026 the Journey Together Companion read db.board; the outbox replaces it.)
function B:Write()
  local db = ns.db
  if not db then return end
  db.board = nil
  local out = db.webhooks
  if type(out) ~= "table" or out.format ~= self.OUTBOX or type(out.groups) ~= "table" then
    out = { format = self.OUTBOX, groups = {} }
    db.webhooks = out
  end
  local f = ns.Fellowship:Current()
  if f and not f.disbanded and not f.solo then out.groups[f.id] = self:Group(f) end -- (on your own: never sent, U241)
  local keep = {}
  for _, c in pairs(db.characters or {}) do if c.fellowshipId then keep[c.fellowshipId] = true end end
  if f and not f.disbanded then keep[f.id] = true end
  for id in pairs(out.groups) do if not keep[id] then out.groups[id] = nil end end
end

ns:RegisterEvent("PLAYER_LOGOUT", function() B:Write() end)
