-- Watching another character's fellowship (27 Oct 2026): while you play an alt, the book can show the fellowship of
-- another character on your account, read-only and live, so you can follow your mates (for example while your main
-- waits at the cap). Each Companion shares the other characters on their account (HeroState.alts); a Companion's
-- addon answers only those. Messages:
--   WATCHQ  alt -> every Companion of the watched fellowship: who is online and can answer? { fid, v, m }
--   WATCHA  Companion -> alt: I can. { fid, v }
--   WATCHG  alt -> the first who answered: send it. { fid, v, m }  (m: the account's mark, WT:Mark)
--   WATCHS  Companion -> alt: the whole fellowship when the versions differ (Sync:Copy), and every Companion's level,
--           XP and when last heard. { fid, f?, h = { name = state } }
-- The alt asks every POLL seconds in the background, and every LIVE seconds while the book shows it. A chapter the
-- watched fellowship opens is a small toast, for information only (the owner, 28 Nov 2026: "a new chapter should be a
-- toast. But a small one for information"); nothing else toasts for it.
-- Since the owner's notes on the check of 28 Nov 2026 ("sync ... should be able to sync even if they are playing an
-- alt"; picked "Gatherings and runs" and "Play times and copies"): WATCHQ carries the watched character (as) and this
-- account's play times (pt, Settings' sharePlay): each Companion keeps them as that character's, so the Gatherings'
-- best times count them. A Companion whose copy is older than the alt's (WATCHG's v) asks the alt for it (SNAPQ), and
-- the alt sends it as that character's (Sync.lua takes it). From the Gatherings page the alt answers and plans runs as
-- that character (F:DoAs); nothing else can be changed, and nothing toasts for it.
-- The book draws the watched fellowship as that character (Watch.rendering: F:Current and ns.Me answer for it while
-- a page is drawn; UI/Window.lua).
local _, ns = ...
local L = ns.L
local F, Comm, Hr, J = ns.Fellowship, ns.Comm, ns.Hero, ns.Journey
local WT = { POLL = 300, LIVE = 60, active = false, rendering = false, last = {}, source = {}, pending = {}, onNews = {} }
ns.Watch = WT

-- The fellowships of this account's other characters that this one can watch: { { key, f } } by name.
function WT:Targets()
  local me, out = ns.Me(), {}
  for key, c in pairs(ns.db and ns.db.characters or {}) do
    local f = key ~= me and c.fellowshipId and F:Get(c.fellowshipId)
    if f and not f.disbanded and f.members[key] and not f.members[me] then out[#out + 1] = { key = key, f = f } end
  end
  table.sort(out, function(a, b) return a.key < b.key end)
  return out
end

-- The fellowship the book draws instead of your own: a watched one, or the walkthrough's sample (WT.demo, drawn as
-- you with a rank, never saved; UI/Walkthrough.lua).
function WT:Fellowship()
  if self.demo then return self.demo end
  return self.fid and F:Get(self.fid) or nil
end

-- The book draws another character (watching an alt's fellowship), not you: not the sample, nor one you are a Friend of.
function WT:AsOther() return self.rendering and not self.demo and not self.friend end

-- Asks every Companion of f but the watched character (that is you, not playing it) who can answer.
function WT:Ask(key, f)
  self.pending[f.id] = true
  local pt = ns.Settings:Get("sharePlay") ~= false and ns.Gatherings:MyGrid() or nil
  for name in pairs(f.members) do
    if name ~= key then Comm:Send(name, "WATCHQ", { fid = f.id, v = f.v, m = self:Mark(), as = key, pt = pt }) end
  end
end

-- The watched character of this account that is in f, or nil: this addon may stand in for it (Sync.lua).
function WT:As(f)
  for _, t in ipairs(self:Targets()) do if t.f.id == f.id then return t.key end end
  return nil
end

-- Asks for news of every watchable fellowship, or of one.
function WT:Poll(onlyFid)
  for _, t in ipairs(self:Targets()) do
    if not onlyFid or t.f.id == onlyFid then self:Ask(t.key, t.f) end
  end
end

-- Opens the book on the fellowship of another character of this account (key "Name-Realm").
function WT:Open(key)
  local c = ns.db.characters[key]
  local f = c and F:Get(c.fellowshipId)
  if not f or f.disbanded or not f.members[key] or key == ns.Me() then return false end
  self.fid, self.as, self.active, self.friend = f.id, key, true, nil
  self:Poll(f.id)
  ns.Window.page = "overview"
  ns.Window:Open("overview")
  return true
end

-- My fellowships (U378, SPEC §1.2): the book turns to the fellowship you are a Friend of, drawn as you; its pages and
-- buttons act on it (F:Current), everything else stays on your own. Ends as watching does (Back to your own, closing
-- the book, a link from the game's windows).
function WT:OpenFriend(page)
  local f = F:FriendOf()
  if not f then return false end
  self.fid, self.as, self.active, self.friend, self.demo = f.id, nil, true, true, nil
  ns.Window.page = page or "overview"
  ns.Window:Open(page or "overview")
  return true
end

function WT:Close()
  self.active, self.fid, self.as = false, nil, nil
  ns.Window.page = "overview"
  ns.Window:Refresh()
  ns.News:ShowSoon() -- (Since you were away waited while you followed it)
end

-- Back to your own fellowship before a link from the game's windows, the banner or the tracker opens the book at one of
-- its pages (the review of 24 Nov 2026: they opened another character's pages). No draw here: the caller opens its page
-- (two draws in a menu's click ran too long). The walkthrough's sample ends with its tour. True when it ended one.
function WT:Leave()
  if not self.active then return false end
  if self.demo then ns.Walkthrough:Stop(nil, true) else self.active, self.fid, self.as = false, nil, nil end
  return true
end

-- When the copy of f is from: the last answer this session, else when the watched character was last played.
function WT:AsOf(f)
  local c = ns.db.characters[self.as or ""]
  return self.last[f.id] or (c and c.lastSeen) or f.updated or time()
end

-- "Live, 2 min ago from Brannic" or "as of 3 hours ago" (no Companion has answered this session).
function WT:Freshness(f)
  local t, src = self.last[f.id], self.source[f.id]
  if t then return L.WATCH_LIVE:format(ns.TimeAgo(t), ns.Short(src)) end
  return L.WATCH_AS_OF:format(ns.TimeAgo(self:AsOf(f)))
end

---------------------------------------------------------------------------
-- A Companion's side: answer the alts of the fellowship's Companions
---------------------------------------------------------------------------
-- This account's mark (U68, 7 Nov 2026): kept in the account-wide save and shared with the Companions in the state, so
-- any character of the account can show it, also one made since the main last logged in (not in its alts list yet).
-- shortcut: every Companion hears the mark, so one could pass it on to an outsider, who could then follow (read only,
-- never change) the fellowship; a joining or take-over check still uses the alts list only. Upgrade if members are
-- not trusted.
function WT:Mark()
  local db = ns.db
  if not db then return nil end
  if type(db.accountMark) ~= "string" then db.accountMark = ("%08x%08x"):format(math.random(0, 0x7fffffff), math.random(0, 0x7fffffff)) end
  return db.accountMark
end

-- May sender follow f: a character on a Companion's account, named in their alts list or showing their mark?
local function allowed(f, sender, mark)
  if not f or f.disbanded or not f.members[ns.Me()] or f.members[sender] then return false end
  for name, h in pairs(f.heroes or {}) do
    if f.members[name] then
      if type(mark) == "string" and h.mark == mark then return true end
      for _, a in ipairs(type(h.alts) == "table" and h.alts or {}) do if a == sender then return true end end
    end
  end
  return false
end
WT.Allowed = allowed

-- Is alt one of the other characters on main's account (as main's addon shared them)?
function WT.IsAlt(f, main, alt)
  local h = f.heroes and f.heroes[main]
  if not h or type(h.alts) ~= "table" then return false end
  for _, a in ipairs(h.alts) do if a == alt then return true end end
  return false
end

-- May sender, not in f, stand in for its member main: a character main's addon listed as theirs, or one showing main's
-- account mark?
function WT.StandsFor(f, main, sender, mark)
  if not f or type(main) ~= "string" or not f.members[main] or f.members[sender] then return false end
  local h = f.heroes and f.heroes[main]
  return WT.IsAlt(f, main, sender) or (type(mark) == "string" and h ~= nil and h.mark == mark)
end

Comm:On("WATCHQ", function(sender, d)
  local f = type(d) == "table" and F:Get(d.fid)
  if not allowed(f, sender, d.m) then return end
  -- The account's play times, as the character it plays for (one grid per account: G:Busiest).
  if WT.StandsFor(f, d.as, sender, d.m) and (d.pt == false or ns.Gatherings.Valid(d.pt)) then
    local h = f.heroes and f.heroes[d.as]
    if h then h.pt = d.pt end
  end
  Comm:Send(sender, "WATCHA", { fid = f.id, v = f.v }, true)
end)

Comm:On("WATCHG", function(sender, d)
  local f = type(d) == "table" and F:Get(d.fid)
  if not allowed(f, sender, d.m) then return end
  local heroes = {}
  for name, h in pairs(f.heroes or {}) do
    if f.members[name] then
      local o = Hr:Own(h) -- (their addon's level, not one from this addon's guild roster, U319)
      heroes[name] = { level = o.level, xp = o.xp, xpMax = o.xpMax, rested = o.rested, zone = h.zone, class = h.class,
        className = h.className, race = h.race, ver = h.ver, pace = h.pace, t = h.t, seq = h.seq, heard = h.offline and 0 or h.heard,
        deeds = h.deeds, tally = h.tally } -- (an alt on 3.2.0 or older takes the count: the firsts must come with it)
    end
  end
  local me = Hr:MyState()
  local mine = Hr:Get(f, ns.Me())
  me.alts, me.mark, me.heard, me.seq = nil, nil, time(), mine and mine.seq
  heroes[ns.Me()] = me
  local full = (tonumber(d.v) or 0) ~= f.v and ns.Sync:Copy(f) or nil
  Comm:Send(sender, "WATCHS", { fid = f.id, f = full, h = heroes }, false, true)
  -- The alt's copy is newer (its character's changes, or news that came while this one was away): asked for.
  if (tonumber(d.v) or 0) > f.v then ns.Sync:AskSnap(sender, f) end
end)

---------------------------------------------------------------------------
-- The alt's side
---------------------------------------------------------------------------
Comm:On("WATCHA", function(sender, d)
  local f = type(d) == "table" and F:Get(d.fid)
  if not f or not f.members[sender] or not WT.pending[f.id] then return end
  WT.pending[f.id] = nil
  Comm:Send(sender, "WATCHG", { fid = f.id, v = f.v, m = WT:Mark() }, true)
end)

Comm:On("WATCHS", function(sender, d)
  local mine = type(d) == "table" and F:Get(d.fid)
  if not mine or mine.disbanded or not mine.members[sender] or mine.members[ns.Me()] then return end
  local before = J:CurrentIndex(mine)
  if type(d.f) == "table" then
    local snap = F:Sanitize(d.f)
    if snap and snap.id == mine.id and snap.members[sender] and snap.v >= mine.v then
      ns.Sync:KeepLocal(snap, mine)
      ns.db.fellowships[snap.id] = snap
      mine = snap
    end
  end
  if type(d.h) == "table" then
    for name, s in pairs(d.h) do
      if type(name) == "string" and type(s) == "table" and mine.members[name] then
        -- heard = 0: offline. Keep when they were last heard (it said "Seen just now"; seen in the tour); for a
        -- character of this account, when it was last played.
        local heard = tonumber(s.heard)
        local earlier = mine.heroes and mine.heroes[name] and mine.heroes[name].heard
        local played = ns.db.characters[name] and ns.db.characters[name].lastSeen
        -- (Others than the sender: passed on, taken when newer. Their count stays: this news is not all of their state
        -- (an older addon sends no deeds), and the main, back in the account's copy, catches up from the count it had;
        -- a count raised here left its firsts behind for good, the bug report of 12 Dec 2026. The newest count followed
        -- is kept apart, wseq, so an answer from a copy further behind never takes the levels back.)
        local h, passed = mine.heroes and mine.heroes[name], name ~= sender
        local count, wseq = h and h.seq, h and h.wseq or 0
        if passed and h then h.seq = math.max(count or 0, wseq) end
        Hr:Store(mine, name, s, heard and heard > 0 and heard or played or earlier or mine.members[name].joined, passed)
        h = mine.heroes[name]
        if passed then h.wseq, h.seq = math.max(wseq, tonumber(s.seq) or 0), count end
        if heard == 0 then mine.heroes[name].offline = true end
      end
    end
  end
  WT.last[mine.id], WT.source[mine.id] = time(), sender
  -- Waiting for fresh news before taking a place in it (Fellowship:TakePlace).
  local cb = WT.onNews[mine.id]
  if cb then WT.onNews[mine.id] = nil; cb(mine, sender) end
  if not F:Get(mine.id) or mine.members[ns.Me()] then
    if ns.Window then ns.Window:RefreshSoon() end
    return
  end
  -- A chapter opened while you play another character: a small toast, for information (no kind: the plain one).
  local after = J:CurrentIndex(mine)
  if after > before then
    local owner
    for _, t in ipairs(WT:Targets()) do if t.f.id == mine.id then owner = t.key end end
    local ch = mine.journey.chapters[after]
    ns:Toast(nil, L.WATCH_TOAST:format(ns.Short(owner or sender), mine.name),
      ch and L.WATCH_TOAST_TEXT:format(J.Roman(after), ch.name) or L.BN_JOURNEY_DONE)
  end
  if ns.Window then ns.Window:RefreshSoon() end
end)

-- A chapter the fellowship you are a Friend of opens: the same small toast (U378, SPEC §1.2).
local friendCh = {}
local function friendChapter()
  local f = F:FriendOf()
  -- (Not in Own pace: its chapter there would be your own as a Friend, not the fellowship's; the release review of 3.2.0.)
  if not f or J:OwnPace(f) then return end
  local now, was = J:CurrentIndex(f), friendCh[f.id]
  friendCh[f.id] = now
  if was and now > was then
    local ch = f.journey.chapters[now]
    ns:Toast(nil, f.name, ch and L.WATCH_TOAST_TEXT:format(J.Roman(now), ch.name) or L.BN_JOURNEY_DONE)
  end
end
ns:On("FELLOWSHIP", friendChapter)
ns:On("HEROES", friendChapter)

ns:On("LOGIN", function()
  ns.After(20, function() WT:Poll() end)
  ns.NewTicker(WT.POLL, function() WT:Poll() end)
  ns.NewTicker(WT.LIVE, function()
    if WT.active and WT.fid and ns.Window and ns.Window:IsOpen() then WT:Poll(WT.fid) end
  end)
end)
