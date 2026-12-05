-- By the fire (U333, U334; SPEC §4.9c): the campfire games. Adventurers at one campfire see each other, sit down
-- together (UI/Fireside.lua: the interface fades but the chat, the camera circles), challenge each other like a duel
-- and play on a hide: Dice duel, Deathroll, Sword, Shield, Spell, Tic-tac-toe, Four in a row (1v1), and the games open
-- to everyone at the fire: the Lore quiz, Liar's dice, Twenty-one and the Murloc race (U354-U357).
--   Who is here   FIRE: sent to the others near (Camp:Near) when I come to a fire (ask: those there answer, and any
--                 game of mine they kept is over: I reloaded), again while I sit there longer than a fire's life, and
--                 when I leave it (to those at it too). At my fire: those whose last FIRE, of the last OLD seconds,
--                 says they are at one, on my map within NEAR (map percent), online, not Fallen. A word older than
--                 the one before it is dropped; a leave counts whatever its age.
--   A game        the challenger (host) asks (ask); the challenged answers (yes, no); the host starts it (go) with its
--                 players in the order they move. Every message of a game goes to everyone at the fire and its
--                 players, so the others watch. Each addon plays the same moves in the same order (mv, numbered: a
--                 late or doubled one is dropped, an early one waits), so all agree on the winner. Sword, Shield,
--                 Spell: each locks in (lk), then shows the card (rv) once both have. The quiz: the host decides who
--                 was first with the right answer, by when the answers reached it (one clock), and goes on.
--   A roll        the game's own /roll (RandomRoll), read back from its chat line; no line within ROLL_WAIT seconds:
--                 our own throw (rollWay says which).
--   The win       the winner's own addon counts it once (cw, in its state: the notches on its tag and its card's
--                 line) and cheers (/cheer). A quiz played alone has a score and no notch (the owner's pick).
--                 Twenty-one: a tie means all of them win (winners). A game with a guest (below) counts for nobody.
--   Open games    asked of everyone at the fire, who join within JOIN seconds (the quiz up to 10, also alone; the
--                 group games 2 to 6, the one who starts going round game after game). In a group game a turn lasts
--                 TURN seconds, then that player is out and the game goes on (their own addon says so, as their move);
--                 one who leaves is out too. Liar's dice: each addon throws its own dice in secret and shows them (dc)
--                 when someone calls Liar!. Twenty-one: the host's addon shuffles the one deck (go), every card face up.
--   Guests        (U368) players outside the fellowship with the addon, near my fire, grouped or not, while Settings'
--                 Play with players outside the fellowship is on (fireOthers): my FIRE goes to them too, as a beacon
--                 on a hidden chat channel (CHANNEL, joined quietly) and to my group's addon channel (Fs:Beacon; which
--                 of the two the game lets through in WoW Forever is learnt at runtime: Comm's chat results). A guest
--                 who asks is answered by whisper (o: open to guests, c: my class), once a REPLY. A guest counts only
--                 with a place known at mine, and never one on my ignore list. Guests play as Adventurers do (asks,
--                 open games, watching); their games count for nobody (Fs:Counts). Off: I leave the channel, tell the
--                 guests at my fire that I left, and hear no guest.
local _, ns = ...
local L = ns.L
local F, Comm, Hr, Cp = ns.Fellowship, ns.Comm, ns.Hero, ns.Camp
local Fs = { NEAR = 1.0, ASK = 30, JOIN = 15, QTIME = 15, QUESTIONS = 10, ROLL_WAIT = 3, OLD = 15 * 60, TURN = 45,
  at = {}, games = {}, n = 0, extra = {}, base = {}, lastFirst = {}, dealt = 0, replied = {},
  CHANNEL = "JTFCampfire", REPLY = 60, GRACE = 15 }
ns.Fireside = Fs
Fs.GAMES = { "dice", "death", "rps", "ttt", "four", "quiz", "liar", "bj", "race" }
Fs.KNOWN = {}
for _, k in ipairs(Fs.GAMES) do Fs.KNOWN[k] = true end
-- The games open to everyone at the fire, and how many play at most; the group games (2 to 6, turns of TURN seconds).
Fs.OPEN = { quiz = 10, liar = 6, bj = 6, race = 6 }
Fs.GROUP = { liar = true, bj = true, race = true }
Fs.LIAR = 5 -- Liar's dice: dice each
-- The Murloc race's one track (the owner's pick): home at 30; a shortcut or a trap where a roll lands on one.
Fs.RACE = { len = 30, jump = { [3] = 8, [10] = 15, [17] = 23 }, slip = { [13] = 7, [21] = 16, [27] = 20 } }
Fs.DECK = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz" -- Twenty-one: the 52 cards, a letter each
Fs.DEATH = { 2, 1000 } -- where a Deathroll may start
-- A zone's quiz: added to its count in the go (zn), for the questions of 3.1.0 (the release review of 6 Dec 2026: every
-- zone's 10 were new, so 3.0's count matched and its other questions were graded by number). 3.0 reads 1010 as another
-- count and ends the game as old; the next change of a zone's questions makes it 2000. The 100 of Warcraft I to III
-- ("*") are 3.0's: their count as before.
Fs.QUIZ_SET = 1000
function Fs.QuizCount(z, set) return #set + (z ~= "*" and Fs.QUIZ_SET or 0) end
Fs.BEATS = { sword = "spell", shield = "sword", spell = "shield" } -- Sword stops Spell, Shield blocks Sword, ...
Fs.CARDS = { "sword", "shield", "spell" }
Fs.LINES = { { 1, 2, 3 }, { 4, 5, 6 }, { 7, 8, 9 }, { 1, 4, 7 }, { 2, 5, 8 }, { 3, 6, 9 }, { 1, 5, 9 }, { 3, 5, 7 } }

local secret = ns.Secret
local function has(list, x) for _, v in ipairs(list or {}) do if v == x then return true end end return false end
local function fire(what, g)
  if g and g.state == "play" then Fs:Clock(g) end
  ns:Fire("FIRESIDE", what, g)
end
-- My fellowship, when I play it myself (not another character's, not the sample).
-- With no fellowship, one of nobody: everyone at the fire is a guest (the owner, 3 Dec 2026: "You should be able to play
-- with players outside your fellowship also. As long as they have the addon installed"; picked before 3.0.1).
local NOBODY = { members = {} }
local function fellowship()
  if ns.Me() ~= ns.Self() then return nil end
  local f = F:Current()
  if not f then return NOBODY end
  return not f.sample and f or nil
end

---------------------------------------------------------------------------
-- Who is at the fire
---------------------------------------------------------------------------
-- Near a campfire: Welcoming Campfire or Campfire on me (Camp Benefits stays an hour after you walk away).
-- ns.Dev.fire pretends (the self-test and the tour). Second: which aura told (the probe prints it).
function Fs:ByFire()
  if ns.Dev and ns.Dev.fire ~= nil then return ns.Dev.fire, "dev" end
  for _, id in ipairs(ns.CAMP_NEAR_AURAS) do if Cp.Aura(id) ~= nil then return true, id end end
  return false, nil
end

-- Where I am: { map, x, y } (x and y 0-100) and my zone, the map's parts missing where the game does not say.
function Fs.Where()
  local map, x, y = Cp.Here()
  return { map = map, x = x, y = y, z = GetZoneText and GetZoneText() or nil }
end

-- Two places at one fire: on one map, within NEAR. A place not known: the zone decides (FIRE goes to those in it).
-- shortcut: map percent, not yards (about 20 to 60 yards in the levelling zones); yards from C_Map if two fires that
-- close ever mix.
function Fs.Near(a, b)
  -- (A map not known: the same zone, where both say one. Every Adventurer online hears of my fire since 3 Dec 2026, not
  -- only those in my zone; an older addon sends no zone.)
  if not (a and b and a.map and b.map) then return not (a and b and a.z and b.z) or a.z == b.z end
  if a.map ~= b.map then return false end
  if not (a.x and a.y and b.x and b.y) then return true end
  return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 <= Fs.NEAR ^ 2
end

-- FIRE to the others near me (or to one, or to a list as well): at or not, and ask: those at a fire answer. Never from
-- the check's pretend fire. Open to guests (U368): with my class, and as a beacon to them too (not a reply to one).
-- My word of a fire (at: I sit at one, and where; ask: who is there?), open to guests with my class while I play
-- with them (U368).
local function word(f, at, ask)
  local w = at and Fs.Where() or {}
  local d = { fid = f.id, at = at and 1 or nil, ask = ask and 1 or nil, map = w.map, x = w.x, y = w.y, z = w.z, t = GetServerTime() }
  if Fs:Open() then d.o, d.c = 1, select(2, UnitClass("player")) end
  return d
end
function Fs:Announce(at, to, ask, also)
  local f = fellowship()
  if not f or (ns.Dev and ns.Dev.fire ~= nil) then return end
  local list = to and { to } or Cp:Near(f, true)
  for _, n in ipairs(also or {}) do if not has(list, n) then list[#list + 1] = n end end
  if at and not to then
    local t = GetServerTime()
    self.said = t
    -- (In a fight the aura may not read: the check after the fight says it again.)
    C_Timer.After(self.OLD - 60, function() if Fs.said == t and not InCombatLockdown() then Fs:Check() end end)
  end
  local d = word(f, at, ask)
  if d.o and not to then self:Beacon(d) end
  if #list == 0 then return end
  Comm:SendAll(list, "FIRE", d)
end

---------------------------------------------------------------------------
-- Guests: players outside the fellowship (U368)
---------------------------------------------------------------------------
-- The owner after the check of 30 Nov 2026 14:01: "Should be able to play against other people with the addon nearby";
-- picked "Anyone near, in 3.0", "On, with a switch", "Only fellowship wins count", "Same as an Adventurer".
-- Do I play with guests (Settings' switch, on), and with this one: not me, not on my ignore list.
function Fs:Open(n)
  if not ns.Settings:Get("fireOthers") then return false end
  if n == nil then return true end
  return type(n) == "string" and n ~= ns.Me() and not Fs.Ignored(n)
end
function Fs.Ignored(n)
  local CF = C_FriendList
  if not (CF and CF.IsIgnored) then return false end
  local ok, yes = pcall(CF.IsIgnored, ns.WhisperTarget(n))
  return ok and yes == true
end
-- A guest at my fire; their class (from their word, for their face).
function Fs:Guest(n) local p = self.at[n]; return p ~= nil and p.out == true end
function Fs:ClassOf(n) local p = self.at[n]; return p and p.c or nil end
-- A win counts (its notch, the card's count, the Chronicle, a moment) only in a game of the fellowship alone: its host
-- too, who decides it (the release review of 6 Dec 2026: a guest's go could name only members).
function Fs:Counts(g)
  local f = F:Current()
  if not (f and f.members[g.host]) then return false end
  for _, n in ipairs(g.p or {}) do if not f.members[n] then return false end end
  return true
end
-- Do I hear every player of g (a member, or a guest I play with)? Only then do I watch it: a guest I do not hear
-- (my switch off) would leave it waiting on their moves.
function Fs:Hears(g)
  local f = F:Current()
  for _, n in ipairs(g.p or {}) do
    if n ~= ns.Me() and not ((f and f.members[n]) or (self:Guest(n) and self:Open(n))) then return false end
  end
  return true
end
-- The hidden channel: its number while I am in it. Joined while the switch is on, left when it is turned off (not
-- at the check's pretend fire); kept out of the chat windows (Comm's filters).
-- shortcut: one channel for the whole realm, owned by whoever made it first, who could set a password or ban (then only
-- the group's way is left); a channel per zone, or a name of its own when that happens.
function Fs.Channel()
  if not GetChannelName then return nil end
  local id = GetChannelName(Fs.CHANNEL)
  return type(id) == "number" and id > 0 and id or nil
end
function Fs:Tune()
  if ns.Dev and ns.Dev.fire ~= nil then return end
  local want, inIt = self:Open(), self.Channel() ~= nil
  if want and not inIt and JoinTemporaryChannel then
    pcall(JoinTemporaryChannel, self.CHANNEL)
    -- (The channel is mine a moment later: then the fire I sit at goes on it and to my group, asking who is there. A
    -- word said before it missed the channel: at a login, or with the switch turned on as I sit, the review of
    -- 30 Nov 2026; the others would hear of me only with my word 14 minutes on.)
    C_Timer.After(2, function()
      local f = fellowship()
      if f and Fs.here and Fs:Open() and Fs.Channel() then Fs:Beacon(word(f, true, true)) end
    end)
  elseif not want and inIt and LeaveChannelByName then pcall(LeaveChannelByName, self.CHANNEL) end
end
Comm.HIDDEN[Fs.CHANNEL:lower()] = true
-- The beacon: on the channel, and to my group (whoever is in it: a member there drops it, told by whisper).
function Fs:Beacon(d)
  local ch = self.Channel()
  if ch then Comm:Broadcast("CHANNEL", ch, "FIRE", d) end
  local grp = (IsInRaid and IsInRaid() and "RAID") or (IsInGroup and IsInGroup() and "PARTY") or nil
  if grp then Comm:Broadcast(grp, nil, "FIRE", d) end
end
ns:On("LOGIN", function() C_Timer.After(10, function() Fs:Tune() end) end)
ns:On("SETTING", function(key)
  if key ~= "fireOthers" then return end
  Fs:Tune()
  if Fs:Open() then return end -- (my fire goes on the channel once I am in it: Tune)
  -- Off: the guests at my fire hear that I left it, and are heard no more.
  local f, guests = fellowship(), {}
  for n, p in pairs(Fs.at) do if p.out then guests[#guests + 1] = n end end
  -- (o: a guest takes a whisper from outside their fellowship only with it, the FIRE handler.)
  if f and Fs.here and #guests > 0 then Comm:SendAll(guests, "FIRE", { fid = f.id, t = GetServerTime(), o = 1 }) end
  for _, n in ipairs(guests) do Fs.at[n] = nil; Fs:Gone(n) end
  fire("who")
end)

-- The others at my fire, sorted (none while I am at none).
function Fs:Present(f)
  f = f or fellowship()
  local out = {}
  if not (f and self.here) then return out end
  local mine, now = self.Where(), GetServerTime()
  for n, p in pairs(self.at) do
    if n ~= ns.Me() and now - (p.t or now) <= self.OLD and Fs.Near(mine, p) then
      if p.out then
        if self:Open(n) then out[#out + 1] = n end
      elseif f.members[n] and Hr:Online(f, n) and not ns.Challenges:Fallen(f, n) then
        out[#out + 1] = n
      end
    end
  end
  table.sort(out)
  return out
end

-- My aura changed: I came to a fire or left it. The first check after a login or reload goes by whether I sat at one
-- before it (fireAt, kept for the character), so a leave is told then too.
function Fs:Check()
  local now, by = self:ByFire()
  now = now and true or false
  -- The fire's auras come and go: Welcoming Campfire is a minute's timer that starts again (the players of 3.0.0, 3 Dec
  -- 2026: every minute the games ended and the fire asked us to sit down again). At a fire, Campfire Nearby keeps me
  -- there, and a moment without any is no leave: gone only when none is back GRACE seconds on. (Not at the check's
  -- pretend fire: it leaves at once.)
  if not now and self.here and by ~= "dev" then
    for _, id in ipairs(ns.CAMP_STAY_AURAS) do if Cp.Aura(id) ~= nil then self.lost = nil; return end end
    self.lost = self.lost or GetTime()
    if GetTime() - self.lost < self.GRACE then
      C_Timer.After(self.GRACE, function() if Fs.lost and not InCombatLockdown() then Fs:Check() end end)
      return
    end
  end
  self.lost = nil
  -- Camp Benefits came while I sit here: said once (the owner, 3 Dec 2026: "just notify about that the buffs are
  -- ready. Nothing else").
  local b = Cp.Aura(ns.CAMP_BENEFITS) ~= nil
  if now and self.here and b and self.benefits == false then
    ns:Toast(nil, L.FS_BENEFITS, L.FS_BENEFITS_READY:format(self:Benefits().min))
  end
  self.benefits = b
  local was = self.here
  if was == nil then was = ns.char and ns.char.fireAt or false end
  -- (Nothing changed; the first check at a fire still asks who is there.)
  if now == was and (self.here ~= nil or not now) then
    self.here = now
    -- (Still here past a fire's life: said again, or the others would leave me out.)
    if now and GetServerTime() - (self.said or 0) >= self.OLD - 90 then self:Announce(true) end
    return
  end
  if now then
    self.here, self.at, self.prompted = true, {}, nil
    self:Announce(true, nil, true)
  else
    local those = self:Present()
    self.here = false
    if was then
      self:Announce(false, nil, nil, those)
      self:Quit("left")
    end
  end
  if ns.char then ns.char.fireAt = now or nil end
  fire("here")
end
ns:RegisterEvent("UNIT_AURA", function(_, unit) if unit == "player" and not InCombatLockdown() then Fs:Check() end end)
ns:RegisterEvent("PLAYER_REGEN_ENABLED", function() Fs:Check() end)
ns:On("LOGIN", function() C_Timer.After(5, function() Fs:Check() end) end)

-- guest: a player outside the fellowship (U368): heard only while I am at a fire and they at mine, a place known (the
-- channel reaches the whole realm); their ask answered once a REPLY.
function Fs:HeardFire(sender, d, guest)
  local t, now, was = tonumber(d.t), GetServerTime(), self.at[sender]
  if was and t and was.t and t < was.t then return end -- (older than their last word: it came late)
  -- (Not one from the future: it would never age out, and their later words, the leave too, would read as late. The
  -- release review of 1 Dec 2026.)
  if t and t > now + 300 then return end
  if d.at then
    if t and now - t > self.OLD then return end -- (a fire lasts 15 minutes)
    local p = { map = tonumber(d.map), x = tonumber(d.x), y = tonumber(d.y), t = t or now,
      z = type(d.z) == "string" and #d.z < 80 and d.z or nil }
    if guest then
      local mine = self.Where()
      if not (self.here and p.map and p.x and p.y and mine.map and Fs.Near(mine, p)) then
        if was and was.out then self.at[sender] = nil; self:Gone(sender); fire("who") end -- (gone from my fire)
        return
      end
      p.out = true
      p.c = type(d.c) == "string" and #d.c <= 12 and d.c:match("^%u+$") and d.c or nil
    end
    if d.ask then self:Gone(sender) end -- (they came to a fire just now, or reloaded: they are in no game)
    self.at[sender] = p
    -- (Answered, and my games replayed, only at my fire: every Adventurer online hears an ask, and one at another fire
    -- would watch my game frozen, its moves going only to mine; the release review of 6 Dec 2026.)
    if d.ask and self.here and Fs.Near(self.Where(), p) and (not guest or now - (self.replied[sender] or 0) >= self.REPLY) then
      if guest then self.replied[sender] = now end
      self:Announce(true, sender); self:Catch(sender)
    end
    if self.here then self:SitSoon() end
  else
    self.at[sender] = nil
    self:Gone(sender)
  end
  fire("who")
end

-- Another Adventurer at my fire: once per fire, by Settings' Opening (fireOpen): a banner asks me to sit down, or the
-- screen opens by itself, or nothing (the tracker's line still opens it). Two seconds on, so those who answer together
-- are named together.
function Fs:SitSoon()
  if self.prompted or self.on then return end
  Hr:Soon("fsSit", 2, function()
    local who = self:Present()
    if self.prompted or self.on or not self.here or #who == 0 then return end
    local open = ns.Settings:Get("fireOpen")
    -- (Open by itself while I walk past or fight: when I stand still out of the fight, or it would open on the run, or
    -- not at all.)
    if open == "auto" and (Fs.Moving() or InCombatLockdown()) then return self:SitSoon() end
    self.prompted = true
    if open == "auto" then ns.FiresideUI:Enter() elseif open ~= "off" then self:SitToast(who) end
  end)
end
-- Walking (the self-test pretends with ns.Dev.moving).
function Fs.Moving()
  if ns.Dev and ns.Dev.moving ~= nil then return ns.Dev.moving end
  return IsPlayerMoving ~= nil and IsPlayerMoving() == true
end
function Fs:SitToast(who)
  ns:Toast(nil, (#who == 1 and L.FS_SIT_ONE or L.FS_SIT_MANY):format(ns.Quests.NameList(who)), L.FS_SIT_TEXT, nil,
    { kicker = L.FS_KICKER, icon = "Interface\\Icons\\Spell_Fire_Fire",
      actions = { { L.FS_SIT, function() ns.FiresideUI:Enter() end }, { L.FS_NOT_NOW, function() end } },
      still = function() return Fs.here and not Fs.on end, slip = true }) -- (a parchment slip in Frame too, U346)
end

-- The tracker's line while I am at a fire (also alone: the quiz alone).
function Fs:Line()
  if not self.here then return nil end
  local who = self:Present()
  return #who > 0 and L.FS_TRACK_WITH:format(ns.Quests.NameList(who)) or L.FS_TRACK
end

-- "Westfall · Brannic's campfire · 12 minutes left": the newest fire lit near me in the last 15 minutes (mine, or
-- one an Adventurer told of), else the zone.
function Fs:Header()
  local zone = GetZoneText and GetZoneText() or ""
  local mine, best, by = self.Where(), nil, nil
  local function try(x, who)
    if x and tonumber(x.t) and GetServerTime() - x.t < self.OLD and Fs.Near(mine, x) and (not best or x.t > best.t) then
      best, by = x, who
    end
  end
  try(Cp.lastLit, ns.Me())
  for who, x in pairs(Cp.fires or {}) do try(x, who) end
  if not best then return zone end
  local left = math.max(1, 15 - math.floor((GetServerTime() - best.t) / 60))
  local whose = by == ns.Me() and L.FS_HEAD_MINE or L.FS_HEAD_FIRE:format(ns.Short(by))
  return table.concat({ zone, whose, left == 1 and L.FS_HEAD_LEFT_1 or L.FS_HEAD_LEFT:format(left) }, " · ")
end

-- Camp Benefits: { has = true, min = minutes left } once it is on me; else { wait = seconds still to sit } (a minute
-- from when I sat down).
function Fs:Benefits()
  local a = Cp.Aura(ns.CAMP_BENEFITS)
  if a ~= nil then
    local e = a.expirationTime
    local min = (type(e) == "number" and not secret(e) and e > 0) and math.max(1, math.ceil((e - GetTime()) / 60)) or 60
    return { has = true, min = min }
  end
  return { wait = math.max(0, 60 - math.floor(GetTime() - (self.satAt or GetTime()))) }
end

---------------------------------------------------------------------------
-- Games
---------------------------------------------------------------------------
-- Who hears a game: everyone at the fire and its players.
function Fs:Audience(g)
  local seen, out = {}, {}
  for _, n in ipairs(self:Present()) do seen[n] = true; out[#out + 1] = n end
  for _, n in ipairs(g.p or { g.host }) do
    if n ~= ns.Me() and not seen[n] then seen[n] = true; out[#out + 1] = n end
  end
  return out
end

function Fs:Send(g, d)
  local f = fellowship()
  if not f then return end
  d.fid, d.id = f.id, g.id
  self:Log(g, ns.Me(), d)
  local to = self:Audience(g)
  -- (First in the queue, U352: they waited behind fellowship copies, which can take seconds.)
  if #to > 0 then Comm:SendAll(to, "FS", d, "now") end
end

-- A game's host keeps its moves (U349): one who sits down at the fire mid-game gets them in their order (Catch) and
-- watches the game as it stands. Not the asks and answers, which were for those at the fire then.
Fs.LOGGED = { go = true, mv = true, lk = true, rv = true, an = true, qr = true, nx = true, dc = true }
function Fs:Log(g, who, d)
  if g.host == ns.Me() and self.LOGGED[d.k] then
    g.log = g.log or {}
    g.log[#g.log + 1] = { who, d }
  end
end

-- who came to my fire: my games in play so far, as replays (rp: who sent it, and what). A quiz's answers to the
-- questions before this one are left out (their points are in the host's decisions).
function Fs:Catch(who)
  for _, g in pairs(self.games) do
    if g.state == "play" and g.host == ns.Me() and g.log then
      for _, e in ipairs(g.log) do
        local m = e[2]
        if not (m.k == "an" and g.qi and (tonumber(m.q) or 0) < g.qi) then
          Comm:Send(who, "FS", { k = "rp", fid = m.fid, id = g.id, s = e[1], m = m }, "now")
        end
      end
    end
  end
end

-- The game I am in: one I asked for and wait on, or one I play.
function Fs:Mine()
  local me = ns.Me()
  for _, g in pairs(self.games) do
    if (g.state == "ask" and (g.host == me or g.said == "yes")) or (g.state == "play" and has(g.p, me)) then return g end
  end
  return nil
end

-- Whose move it is in a game played in turns.
function Fs.Turn(g)
  if g.state ~= "play" then return nil end
  if g.game == "dice" then return g.inPlay[g.idx] end
  if g.game == "liar" then return g.phase == "bid" and g.p[g.turn] or nil end
  if g.turn then return g.p[g.turn] end -- (Deathroll, Tic-tac-toe, Four in a row, Twenty-one, the Murloc race)
  return nil
end

-- The group games: a turn lasts TURN seconds (the owner's pick, 28 Nov 2026), then that player is out and the game
-- goes on. My own addon says so, as my move (one sender for each move number: never in a race with my own late move).
function Fs:Clock(g)
  if not Fs.GROUP[g.game] then return end
  local t = Fs.Turn(g)
  local key = tostring(t) .. "." .. g.n .. "." .. (g.r or 0)
  if g.clock == key then return end
  g.clock, g.turnAt = key, GetTime()
  if t ~= ns.Me() then return end
  C_Timer.After(self.TURN, function()
    if g.clock == key and g.state == "play" and Fs.Turn(g) == ns.Me() then Fs:Move(g, "out") end
  end)
end

-- A game over, or an ask left, ten minutes ago goes from the list when a new one comes: a long evening by the fire, or a
-- guest sending many asks, made every walk of it longer (the release review of 1 Dec 2026).
local function newGame(id, host, game, to, s)
  local now = GetTime()
  for k, g in pairs(Fs.games) do
    if g ~= Fs.cur and g.state ~= "play" and now - g.at > 600 then Fs.games[k] = nil end
  end
  return { id = id, host = host, game = game, to = to, s = s, state = "ask", yes = {}, no = {}, at = GetTime() }
end
local function deathStart(s) return ns.Clamp(math.floor(tonumber(s) or Fs.DEATH[2]), Fs.DEATH[1], Fs.DEATH[2]) end

-- I challenge `to` (nil: anyone at the fire) to a game; the quiz is open to everyone at the fire, and alone starts at
-- once. Returns the game, or nil.
function Fs:Challenge(game, to, start)
  local f = fellowship()
  if not (f and self.here and self.KNOWN[game]) or self:Mine() then return nil end
  local present = self:Present(f)
  if to and not has(present, to) then return nil end
  if game ~= "quiz" and #present == 0 then return nil end
  self.n = self.n + 1
  local g = newGame(ns.Me() .. "#" .. GetServerTime() .. "." .. self.n, ns.Me(), game, not Fs.OPEN[game] and to or nil,
    game == "death" and deathStart(start) or nil)
  self.games[g.id], self.cur = g, g
  if game == "quiz" and #present == 0 then
    self:Go(g, { ns.Me() })
    return g
  end
  self:Send(g, { k = "ask", g = game, s = g.s, to = g.to })
  C_Timer.After(Fs.OPEN[game] and self.JOIN or self.ASK, function() Fs:AskOver(g) end)
  fire("game", g)
  return g
end

-- The time to answer is over (the host's clock): an open game starts with whoever joined (a group game with one more
-- at least); a challenge nobody took ends.
function Fs:AskOver(g)
  if g.state ~= "ask" or g.host ~= ns.Me() then return end
  if Fs.OPEN[g.game] then
    local p = { ns.Me() }
    for _, n in ipairs(g.yes) do if #p < Fs.OPEN[g.game] then p[#p + 1] = n end end
    if #p < 2 and g.game ~= "quiz" then return self:End(g, "none") end
    self:Go(g, p)
  else
    self:End(g, "none")
  end
end

-- I take my challenge back.
function Fs:Cancel(g)
  if g and g.state == "ask" and g.host == ns.Me() then self:End(g, "cancel") end
end

function Fs:Asked(sender, d)
  local id = d.id
  if type(id) ~= "string" or #id > 90 or self.games[id] or not self.KNOWN[d.g] then return end
  local to = type(d.to) == "string" and d.to or nil
  local g = newGame(id, sender, d.g, to, d.g == "death" and deathStart(d.s) or nil)
  self.games[id] = g
  if self.here and (to == nil or to == ns.Me()) and has(self:Present(), sender) then
    local mine = self:Mine()
    -- (Two challenges crossed, both clicked Rematch: the lower ID is played, on both sides.)
    local crossed = mine and to and mine.state == "ask" and mine.host == ns.Me() and mine.to == sender and mine.game == d.g
    if crossed and id < mine.id then
      self:End(mine, "cancel")
      g.mine = true
      self:Answer(g, true)
    elseif mine then
      if to and not crossed then self:Send(g, { k = "no", why = "busy" }) end -- ("anyone": stay quiet)
    else
      g.mine = true -- my answer waits (the box, with its 30 seconds)
      C_Timer.After(Fs.OPEN[d.g] and self.JOIN or self.ASK, function()
        if g.mine then g.mine = nil; fire("game", g) end
      end)
      if ns.Sound then ns.Sound("challenge") end
      fire("ask", g)
    end
  end
  fire("game", g)
end

-- My answer to a challenge (yes: accept, or join the quiz).
function Fs:Answer(g, yes)
  if not (g and g.state == "ask" and g.mine) then return end
  g.mine = nil
  local busy = yes and self:Mine() -- (one game at a time: one I asked for waits, or I play)
  g.said = yes and not busy and "yes" or "no"
  self:Send(g, { k = g.said, why = busy and "busy" or nil })
  if g.said == "yes" then
    self.cur = g
    -- (The host gone before it starts: over, so it does not keep me from another game.)
    C_Timer.After((Fs.OPEN[g.game] and self.JOIN or self.ASK) + 5, function()
      if g.state == "ask" then g.state, g.why, g.by = "off", "left", g.host; fire("off", g) end
    end)
  end
  fire("game", g)
end

function Fs:Said(sender, d, yes)
  local g = self.games[d.id]
  if not (g and g.state == "ask") then return end
  if yes then
    if not has(g.yes, sender) then g.yes[#g.yes + 1] = sender end
  else
    g.no[sender] = d.why == "busy" and "busy" or "no"
  end
  if g.host == ns.Me() then
    local present = self:Present()
    if Fs.OPEN[g.game] then
      -- (Everyone at the fire answered, or as many joined as can play.)
      local all = #g.yes >= Fs.OPEN[g.game] - 1
      if not all then
        all = true
        for _, n in ipairs(present) do if not (has(g.yes, n) or g.no[n]) then all = false end end
      end
      if all then self:AskOver(g) end
    elseif yes and (g.to == nil or g.to == sender) then
      self:Go(g, { ns.Me(), sender })
    elseif not yes and g.to == sender then
      self:End(g, g.no[sender], sender)
    elseif not yes and g.to == nil then
      local all = true
      for _, n in ipairs(present) do if not g.no[n] then all = false end end
      if all then self:End(g, "none") end
    end
  end
  fire("game", g)
end

-- Which set a round I start takes (the owner, 27 Nov 2026): the zone's 10 the first time I play a round there, else the
-- Warcraft I to III set ("*"), also where the zone has none.
function Fs.QuizKey(zone)
  local set = ns.LORE_QUIZ or {}
  return set[zone] and not (ns.char.quizZones or {})[zone] and zone or "*"
end

-- The quiz's questions, the host's pick, each one's answers shuffled: the zone's set, or 10 of the Warcraft I to III
-- set, the ones I have not seen first (fewer than 10 left: the round is filled from the others and the marks start
-- over). Returns the set's key, "3,17,5" and "2143,..." (answer 1 is the right one).
local function shuffle(t) for i = #t, 2, -1 do local j = math.random(i); t[i], t[j] = t[j], t[i] end end
function Fs.QuizPick(zone)
  local set = ns.LORE_QUIZ or {}
  local key = Fs.QuizKey(zone)
  local all, idx, old, orders = set[key] or {}, {}, {}, {}
  local seen = key == "*" and ns.char.quizSeen or {}
  for i = 1, #all do local t = seen[i] and old or idx; t[#t + 1] = i end
  shuffle(idx); shuffle(old)
  if #idx < math.min(Fs.QUESTIONS, #all) then ns.char.quizSeen = nil end
  for _, i in ipairs(old) do idx[#idx + 1] = i end
  local q = {}
  for i = 1, math.min(Fs.QUESTIONS, #idx) do
    q[i] = idx[i]
    local o = { 1, 2, 3, 4 }
    shuffle(o)
    orders[i] = table.concat(o)
  end
  return key, table.concat(q, ","), table.concat(orders, ",")
end

-- Twenty-one's deck, shuffled by the host: a letter for each card (Fs.Card reads it).
function Fs.Shuffled()
  local t = {}
  for i = 1, 52 do t[i] = Fs.DECK:sub(i, i) end
  shuffle(t)
  return table.concat(t)
end
-- Card i (1-52): its rank (1 the ace, 11 to 13 the faces) and suit (1-4).
function Fs.Card(i) return (i - 1) % 13 + 1, math.floor((i - 1) / 13) + 1 end
-- A hand's best total: an ace 11, or 1 where 11 would go over.
function Fs.Total(cards)
  local t, aces = 0, 0
  for _, c in ipairs(cards or {}) do
    local r = Fs.Card(c)
    if r == 1 then t, aces = t + 11, aces + 1 else t = t + math.min(10, r) end
  end
  while t > 21 and aces > 0 do t, aces = t - 10, aces - 1 end
  return t
end

-- The host starts a game: its players in the order they move. Dice and Deathroll: the challenger first;
-- Tic-tac-toe and Four in a row: the challenged, and the same two again: the other one first (a rematch alternates).
-- The group games: who starts goes round, game after game (the owner's pick for Twenty-one).
function Fs:Go(g, players)
  if g.state ~= "ask" then return end
  local d = { k = "go", g = g.game, s = g.s }
  if Fs.OPEN[g.game] then
    if Fs.GROUP[g.game] then
      local k, order = self.dealt % #players, {}
      self.dealt = self.dealt + 1
      for i = 1, #players do order[i] = players[(i - 1 + k) % #players + 1] end
      players = order
    end
    d.p = players
    if g.game == "quiz" then
      d.z, d.q, d.o = Fs.QuizPick(GetZoneText and GetZoneText() or "")
      d.zn = Fs.QuizCount(d.z, ns.LORE_QUIZ and ns.LORE_QUIZ[d.z] or {})
    elseif g.game == "bj" then
      d.deck = Fs.Shuffled()
    end
  else
    local host, op = players[1], players[2]
    local alt = g.game == "ttt" or g.game == "four"
    local first = alt and op or host
    local pair = (host < op and host .. "|" .. op or op .. "|" .. host) .. "|" .. g.game
    if alt and self.lastFirst[pair] == first then first = first == op and host or op end
    d.p = { first, first == op and host or op }
  end
  self:Start(g, d)
  if #d.p > 1 then self:Send(g, d) end
end

-- A game starts (the host's go, here or heard).
function Fs:Start(g, d)
  local p, most = {}, Fs.OPEN[g.game] or 2
  for _, n in ipairs(type(d.p) == "table" and d.p or {}) do
    if type(n) == "string" and #n <= 90 and #p < most and not has(p, n) then p[#p + 1] = n end
  end
  if #p == 0 or (g.game ~= "quiz" and #p < 2) then return false end
  g.p, g.state, g.mine, g.n, g.pend = p, "play", nil, 0, {}
  local me = ns.Me()
  if not Fs.OPEN[g.game] then
    local a, b = p[1], p[2]
    self.lastFirst[(a < b and a .. "|" .. b or b .. "|" .. a) .. "|" .. g.game] = a
  end
  if g.game == "dice" then
    g.wins, g.round, g.inPlay, g.idx, g.rolls = {}, 1, { p[1], p[2] }, 1, {}
  elseif g.game == "death" then
    g.max, g.turn, g.hist = g.s, 1, {}
  elseif g.game == "ttt" then
    g.b, g.turn = {}, 1
  elseif g.game == "four" then
    g.b, g.turn = { {}, {}, {}, {}, {}, {}, {} }, 1
  elseif g.game == "rps" then
    g.wins, g.r, g.picks = {}, 1, {}
  elseif g.game == "race" then
    g.pos, g.out, g.turn = {}, {}, 1
    for _, n in ipairs(p) do g.pos[n] = 0 end
  elseif g.game == "bj" then
    -- The host's deck; two cards each, in turn order. (A 21 dealt stands at once.)
    g.deck, g.top, g.hands, g.stood, g.out = {}, 1, {}, {}, {}
    for ch in tostring(d.deck or ""):gmatch("%a") do
      local i = Fs.DECK:find(ch, 1, true)
      if i and #g.deck < 52 then g.deck[#g.deck + 1] = i end
    end
    for _, n in ipairs(p) do g.hands[n] = {} end
    for _ = 1, 2 do
      for _, n in ipairs(p) do if g.deck[g.top] then table.insert(g.hands[n], g.deck[g.top]); g.top = g.top + 1 end end
    end
    for _, n in ipairs(p) do if Fs.Total(g.hands[n]) >= 21 then g.stood[n] = true end end
    g.turn = Fs.After(g, 0, function(x) return not g.stood[x] end)
  elseif g.game == "liar" then
    g.count, g.out, g.r, g.dice, g.turn, g.phase = {}, {}, 1, {}, 1, "bid"
    for _, n in ipairs(p) do g.count[n] = Fs.LIAR end
    self:Shake(g)
  else
    local set = ns.LORE_QUIZ and (ns.LORE_QUIZ[d.z] or ns.LORE_QUIZ["*"]) or {}
    g.zone, g.qs, g.o = ns.LORE_QUIZ and ns.LORE_QUIZ[d.z] and d.z or "*", {}, {}
    local orders = {}
    for o in tostring(d.o or ""):gmatch("%d+") do orders[#orders + 1] = o end
    local nums = {}
    for i in tostring(d.q or ""):gmatch("%d+") do
      local q, o = set[tonumber(i)], orders[#g.qs + 1]
      if q and o and #o == 4 and o:find("1") and o:find("2") and o:find("3") and o:find("4") and #g.qs < Fs.QUESTIONS then
        local k = #g.qs + 1
        g.qs[k], g.o[k], nums[k] = q, o, tonumber(i)
      end
    end
    -- (Another version of the addon, with other questions: the same numbers would be other questions here, or none.)
    if #g.qs == 0 or (tonumber(d.zn) and tonumber(d.zn) ~= Fs.QuizCount(g.zone, set)) then
      g.state, g.why, g.by = "off", "old", me
      if has(p, me) then self:Send(g, { k = "end", why = "old", by = me }) end
      fire("off", g)
      return false
    end
    -- Played: the zone's round once (its 10 again would be the same), the Warcraft I to III questions until all are seen.
    if has(p, me) then
      if g.zone ~= "*" then
        ns.char.quizZones = ns.char.quizZones or {}
        ns.char.quizZones[g.zone] = true
      else
        ns.char.quizSeen = ns.char.quizSeen or {}
        for _, i in ipairs(nums) do ns.char.quizSeen[i] = true end
      end
    end
    g.qi, g.score, g.answers, g.firsts = 1, {}, {}, {}
    self:Question(g)
  end
  -- Mine to play, or to watch when I have no game of my own (and did not go back to the lobby from one).
  if has(p, me) then
    self.cur, self.away = g, nil
  elseif not (self.away or (self.cur and (self.cur.state == "ask" or self.cur.state == "play") and self.cur ~= g))
    and self:Hears(g) then
    self.cur = g
  end
  if ns.Sound then ns.Sound("start") end
  -- (Twenty-one: everyone dealt 21 or more; their hands decide at once.)
  if g.game == "bj" and not g.turn then self:EndTwentyOne(g) end
  fire("start", g)
  return true
end

function Fs:Went(sender, d)
  local g = self.games[d.id]
  if not g then -- (its ask never reached me: I watch)
    if type(d.id) ~= "string" or #d.id > 90 or not self.KNOWN[d.g] then return end
    g = newGame(d.id, sender, d.g, nil, d.g == "death" and deathStart(d.s) or nil)
    self.games[d.id] = g
  end
  if g.state ~= "ask" or g.host ~= sender then return end
  self:Start(g, d)
end

-- The next player after index `from` (0: the first) who `can`, going round; nil when nobody can.
function Fs.After(g, from, can)
  for k = 1, #g.p do
    local i = (from + k - 1) % #g.p + 1
    if can(g.p[i]) then return i end
  end
  return nil
end

-- The end without a winner: nobody answered, a no, taken back, or a player left the fire. by: whose no it was (else
-- me).
function Fs:End(g, why, by)
  if not g or g.state == "done" or g.state == "off" then return end
  g.state, g.why, g.by = "off", why, by or ns.Me()
  self:Send(g, { k = "end", why = why, by = g.by })
  fire("off", g)
end

function Fs:Ended(sender, d)
  local g = self.games[d.id]
  if not g or g.state == "done" or g.state == "off" then return end
  if sender ~= g.host and not has(g.p, sender) then return end
  local by = type(d.by) == "string" and #d.by <= 90 and d.by or sender
  -- (A quiz goes on when a player who is not its host leaves; a group game whoever leaves.)
  if g.state == "play" and ((g.game == "quiz" and by ~= g.host) or Fs.GROUP[g.game]) then
    if by == sender then self:Drop(g, sender) end
    return
  end
  g.state, g.why, g.by = "off", type(d.why) == "string" and d.why:sub(1, 10) or "left", by
  fire("off", g)
end

-- A quiz player who is not its host leaves: they drop out, and the quiz goes on for the others. A group game's player:
-- out (their place kept).
function Fs:Drop(g, name)
  -- (Its host keeps the leaving with the moves, so one who sits down later drops them in the same place: Catch.)
  if g.host == ns.Me() and g.state == "play" and has(g.p, name) then
    local f = fellowship()
    g.log = g.log or {}
    g.log[#g.log + 1] = { name, { k = "end", why = "left", by = name, fid = f and f.id, id = g.id } }
  end
  if Fs.GROUP[g.game] then
    -- (Their turn's number goes with them, as their own "out" would take it: a late out or move of theirs is then one
    -- behind on every addon, whichever came first; the review of 28 Nov 2026.)
    if Fs.Turn(g) == name and not g.out[name] then g.n = g.n + 1 end
    self:Out(g, name)
    self:Drain(g)
    return fire("move", g)
  end
  for i = #g.p, 1, -1 do if g.p[i] == name then table.remove(g.p, i) end end
  if g.host == ns.Me() and g.phase == "ask" then self:AllIn(g) end
  fire("move", g)
end

-- An Adventurer left the fire, went offline or reloaded: their games end (a quiz they only played goes on), and
-- those watching are told by its host or player. A quiz they joined but that has not begun leaves them out.
function Fs:Gone(name)
  local me = ns.Me()
  for _, g in pairs(self.games) do
    if g.state == "ask" then
      for i = #g.yes, 1, -1 do if g.yes[i] == name then table.remove(g.yes, i) end end
    end
    if g.state == "play" and has(g.p, name) and ((g.game == "quiz" and g.host ~= name) or Fs.GROUP[g.game]) then
      self:Drop(g, name)
    elseif (g.state == "ask" or g.state == "play") and (g.host == name or has(g.p, name)) then
      local mine = g.host == me or has(g.p, me)
      g.state, g.why, g.by = "off", "left", name
      if mine then self:Send(g, { k = "end", why = "left", by = name }) end
      fire("off", g)
    end
  end
end
ns:On("OFFLINE", function(name)
  Fs:Gone(name)
  -- (A guest is not in the fellowship's online list: gone from my fire with their last whisper.)
  if Fs:Guest(name) then Fs.at[name] = nil; fire("who") end
end)

-- I leave (the fire, the mode, a fight): my games end for the others.
function Fs:Quit(why)
  local me = ns.Me()
  for _, g in pairs(self.games) do
    if (g.state == "ask" and g.host == me) or (g.state == "play" and has(g.p, me)) then self:End(g, why or "left") end
    if g.state == "ask" and g.mine then g.mine = nil end
  end
end

-- The winner (false: a draw), or all of them (Twenty-one's tie). Each winner's own addon counts it, once, and cheers.
function Fs:Done(g, w, all)
  if g.state ~= "play" then return end
  g.state, g.winner = "done", w or false
  g.winners = all or (w and { w }) or {}
  local f = F:Current()
  -- (With a guest it counts for nobody, U368: no notch, no card count, no Chronicle line, no moment; the cheer stays.)
  local counts = self:Counts(g)
  for _, x in ipairs(#g.p > 1 and g.winners or {}) do
    w = x
    if w == ns.Me() then
      if counts then
        ns.char.cw = (ns.char.cw or 0) + 1
        -- Each game's wins, for the Chronicle's Summary (U353); and the deeds its moments come from: my first win in
        -- this fellowship, my first Deathroll won from 1000 (Fellowship/Firsts.lua, shared with my state).
        ns.char.cwg = ns.char.cwg or {}
        ns.char.cwg[g.game] = (ns.char.cwg[g.game] or 0) + 1
        ns.Firsts:Note("fire")
        if g.game == "death" and g.s == Fs.DEATH[2] then ns.Firsts:Note("d1k") end
        Hr:Soon("fsState", 3, function() Hr:SendState() end)
      end
      if not (ns.Dev and ns.Dev.fire ~= nil) then pcall(DoEmote, "CHEER") end -- (not at the check's pretend fire)
    elseif counts then
      if self.base[w] == nil then local h = f and Hr:Get(f, w); self.base[w] = h and tonumber(h.cw) or 0 end
      self.extra[w] = (self.extra[w] or 0) + 1
    end
  end
  if ns.Sound then ns.Sound(has(g.winners, ns.Me()) and "win" or "lose") end
  fire("done", g)
end

-- An Adventurer's campfire wins: mine as counted; another's from their state, or more when I saw them win since.
function Fs:Wins(f, n)
  if n == ns.Self() then return ns.char.cw or 0 end
  local h = f and Hr:Get(f, n)
  local cw = h and tonumber(h.cw) or 0
  return self.base[n] and math.max(cw, self.base[n] + (self.extra[n] or 0)) or cw
end

-- Again: the same game against the same one (the quiz: a new round for all).
function Fs:Rematch(g)
  local me = ns.Me()
  if Fs.OPEN[g.game] then return self:Challenge(g.game) end
  local other = g.p and (g.p[1] == me and g.p[2] or g.p[1])
  if not (other and has(g.p, me)) then return nil end
  return self:Challenge(g.game, other, g.s)
end

---------------------------------------------------------------------------
-- Moves in turn: Dice duel, Deathroll, Tic-tac-toe, Four in a row, and the group games
---------------------------------------------------------------------------
local function other(g, n) return g.p[1] == n and g.p[2] or g.p[1] end
local function inGame(g) return function(x) return not g.out[x] end end

-- Four in a row: the line of four or more through the disc at column c, row r (from the bottom), or nil.
function Fs.FourLine(b, c, r)
  local mine = b[c][r]
  for _, d in ipairs({ { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, -1 } }) do
    local line = { { c, r } }
    for _, s in ipairs({ 1, -1 }) do
      local x, y = c + d[1] * s, r + d[2] * s
      while b[x] and b[x][y] == mine do
        table.insert(line, s == 1 and #line + 1 or 1, { x, y })
        x, y = x + d[1] * s, y + d[2] * s
      end
    end
    if #line >= 4 then return line end
  end
  return nil
end

-- Liar's dice: the dice still in play.
function Fs.DiceLeft(g)
  local k = 0
  for _, x in ipairs(g.p) do if not g.out[x] then k = k + (g.count[x] or 0) end end
  return k
end

-- Plays move n (by who, value v) when it is the next one and theirs; false when it is not. "out": a group game's turn
-- ran out (TURN seconds), its player is out.
function Fs:Apply(g, who, n, v)
  if g.state ~= "play" or n ~= g.n + 1 or Fs.Turn(g) ~= who then return false end
  if v == "out" then
    if not Fs.GROUP[g.game] then return false end
    g.n = n
    self:Out(g, who)
    return true
  end
  v = tonumber(v)
  if not v or v ~= math.floor(v) then return false end
  g.mover, g.moves = who, (g.moves or 0) + 1 -- (who moved last: their model's gesture, U348)
  if g.game == "dice" then
    if v < 1 or v > 100 then return false end
    g.n = n
    g.rolls[who], g.idx, g.last = v, g.idx + 1, { who = who, v = v }
    if g.idx > #g.inPlay then
      local top, best = 0, {}
      for _, x in ipairs(g.inPlay) do top = math.max(top, g.rolls[x]) end
      for _, x in ipairs(g.inPlay) do if g.rolls[x] == top then best[#best + 1] = x end end
      if #best > 1 then
        g.tie = { names = best, v = top }
        g.inPlay, g.idx, g.rolls = best, 1, {}
      else
        local w = best[1]
        g.wins[w] = (g.wins[w] or 0) + 1
        g.took, g.tie = { w = w, v = top, round = g.round }, nil
        if g.wins[w] == 2 then return self:Done(g, w) or true end
        g.round, g.inPlay, g.idx, g.rolls = g.round + 1, { g.p[1], g.p[2] }, 1, {}
      end
    end
  elseif g.game == "death" then
    if v < 1 or v > g.max then return false end
    g.n = n
    g.hist[#g.hist + 1] = { who = who, v = v, max = g.max }
    if v == 1 then g.lost = who; return self:Done(g, other(g, who)) or true end
    g.max, g.turn = v, g.turn == 1 and 2 or 1
  elseif g.game == "ttt" then
    if v < 1 or v > 9 or g.b[v] then return false end
    g.n = n
    g.b[v] = g.turn
    g.lastCell = v
    for _, l in ipairs(Fs.LINES) do
      if g.b[l[1]] and g.b[l[1]] == g.b[l[2]] and g.b[l[2]] == g.b[l[3]] then
        g.line = l
        return self:Done(g, who) or true
      end
    end
    if n == 9 then return self:Done(g, false) or true end
    g.turn = g.turn == 1 and 2 or 1
  elseif g.game == "four" then
    local col = g.b[v]
    if not col or #col >= 6 then return false end
    g.n = n
    col[#col + 1] = g.turn
    g.lastCell = { v, #col }
    g.line = Fs.FourLine(g.b, v, #col)
    if g.line then return self:Done(g, who) or true end
    if n == 42 then return self:Done(g, false) or true end
    g.turn = g.turn == 1 and 2 or 1
  elseif g.game == "race" then
    -- The game's /roll 1-6 moves my murloc; a shortcut or a trap where it lands; home first wins.
    if v < 1 or v > 6 then return false end
    g.n = n
    local from = g.pos[who]
    local at = math.min(Fs.RACE.len, from + v)
    local to = Fs.RACE.jump[at] or Fs.RACE.slip[at] or at
    g.pos[who], g.last = to, { who = who, v = v, from = from, at = at, to = to }
    if to >= Fs.RACE.len then return self:Done(g, who) or true end
    g.turn = Fs.After(g, g.turn, inGame(g))
  elseif g.game == "bj" then
    -- 1: Hit (the deck's next card), 2: Stand. 21 or more ends my hand.
    if (v ~= 1 and v ~= 2) or (v == 1 and not g.deck[g.top]) then return false end
    g.n = n
    local h = g.hands[who]
    if v == 1 then h[#h + 1] = g.deck[g.top]; g.top = g.top + 1 end
    g.last = { who = who, v = v }
    if v == 2 or Fs.Total(h) >= 21 then g.stood[who] = true end
    if g.stood[who] then
      g.turn = Fs.After(g, g.turn, function(x) return not (g.out[x] or g.stood[x]) end)
      if not g.turn then return self:EndTwentyOne(g) or true end
    end
  elseif g.game == "liar" then
    -- A bid: quantity * 10 + face ("four 5s": 45; ones are wild, so no bid on them), higher than the last; 0: Liar!
    if v == 0 then
      if not g.bid then return false end
      g.n = n
      g.phase, g.caller, g.last = "reveal", who, { who = who, v = 0 }
      self:ShowDice(g)
      self:Settle(g)
      return true
    end
    local q, face, b = math.floor(v / 10), v % 10, g.bid
    if face < 2 or face > 6 or q < 1 or q > Fs.DiceLeft(g) then return false end
    if b and not (q > b.q or (q == b.q and face > b.f)) then return false end
    g.n = n
    g.bid, g.last = { by = who, q = q, f = face }, { who = who, v = v }
    g.turn = Fs.After(g, g.turn, inGame(g))
  else
    return false
  end
  return true
end

-- A group game's player is out (their turn ran out, or they left): the turn goes on, and the last one in wins (in
-- Twenty-one the best hand of those still in).
function Fs:Out(g, name)
  if g.state ~= "play" or g.out[name] or not has(g.p, name) then return end
  g.out[name] = true
  if g.count then g.count[name] = 0 end
  local left = {}
  for _, x in ipairs(g.p) do if not g.out[x] then left[#left + 1] = x end end
  if #left == 1 and g.game ~= "bj" then return self:Done(g, left[1]) end -- (Twenty-one: the hands decide)
  if g.p[g.turn] == name then
    g.turn = Fs.After(g, g.turn, g.game == "bj" and function(x) return not (g.out[x] or g.stood[x]) end or inGame(g))
  end
  if g.game == "bj" and not g.turn then return self:EndTwentyOne(g) end
  if g.game == "liar" then self:Settle(g) end
end

-- Moves that waited (an early one, or one that waits on a player who is out) are played in their order.
function Fs:Drain(g)
  while g.state == "play" and g.pend[g.n + 1] do
    local m = g.pend[g.n + 1]
    if not self:Apply(g, m[1], g.n + 1, m[2]) then break end
    g.pend[g.n] = nil
  end
end

-- Twenty-one is over: the closest to 21 without going over wins; a tie: all of them (the owner's pick).
function Fs:EndTwentyOne(g)
  local best, ws = 0, {}
  for _, x in ipairs(g.p) do
    local t = not g.out[x] and Fs.Total(g.hands[x]) or 99
    if t <= 21 and t > best then best, ws = t, { x } elseif t <= 21 and t == best then ws[#ws + 1] = x end
  end
  return self:Done(g, ws[1] or false, ws)
end

-- Liar's dice: my dice for this round, thrown here in secret (sorted, as a string: "11356").
function Fs:Shake(g)
  local me = ns.Me()
  g.myDice = nil
  if not has(g.p, me) or g.out[me] then return end
  local t = {}
  for i = 1, g.count[me] do t[i] = math.random(1, 6) end
  table.sort(t)
  g.myDice = { r = g.r, v = table.concat(t) }
end

-- Someone called Liar!: I show my dice to all.
function Fs:ShowDice(g)
  local m = g.myDice
  if not m or m.r ~= g.r or m.sent or g.out[ns.Me()] then return end
  m.sent = true
  self:Send(g, { k = "dc", r = g.r, v = m.v })
  self:Dice(g, ns.Me(), g.r, m.v)
end

-- Someone's dice for round r (they may come before the call does: kept).
function Fs:Dice(g, who, r, v)
  if not (g.game == "liar" and g.state == "play" and has(g.p, who) and r and r >= g.r and r <= g.r + 1) then return end
  if type(v) ~= "string" or #v > Fs.LIAR or v:find("[^1-6]") then return end
  g.dice[r] = g.dice[r] or {}
  g.dice[r][who] = v
  self:Settle(g)
end

-- Every die is shown: was the bid true? Ones count with every face. Whoever was wrong loses a die (none left: out),
-- and starts the next round; the last with dice wins.
function Fs:Settle(g)
  if g.state ~= "play" or g.phase ~= "reveal" then return end
  local got, b = g.dice[g.r] or {}, g.bid
  for _, x in ipairs(g.p) do if not g.out[x] and not got[x] then return end end
  local k = 0
  for x, v in pairs(got) do
    if not g.out[x] then for d in v:gmatch("%d") do if d == "1" or tonumber(d) == b.f then k = k + 1 end end end
  end
  local loser = k >= b.q and g.caller or b.by
  local seen = {}
  for x, v in pairs(got) do if not g.out[x] then seen[x] = v end end
  g.result = { r = g.r, q = b.q, f = b.f, by = b.by, caller = g.caller, k = k, loser = loser, dice = seen }
  if not g.out[loser] then
    g.count[loser] = g.count[loser] - 1
    if g.count[loser] <= 0 then g.out[loser] = true end
  end
  local left = {}
  for _, x in ipairs(g.p) do if not g.out[x] then left[#left + 1] = x end end
  if #left <= 1 then return self:Done(g, left[1] or false) end
  local li
  for i, x in ipairs(g.p) do if x == loser then li = i end end
  g.r, g.bid, g.caller, g.phase = g.r + 1, nil, nil, "bid"
  g.turn = g.out[loser] and Fs.After(g, li, inGame(g)) or li
  self:Shake(g)
end

-- My move: played here, then sent.
function Fs:Move(g, v)
  if not (g and Fs.Turn(g) == ns.Me()) then return false end
  local n = g.n + 1
  if not self:Apply(g, ns.Me(), n, v) then return false end
  self:Send(g, { k = "mv", n = n, v = v })
  fire("move", g)
  return true
end

function Fs:Moved(sender, d)
  local g = self.games[d.id]
  local n = tonumber(d.n)
  if not (g and g.state == "play" and n) then return end
  if n > g.n + 1 then
    -- (One that came early waits for the ones before it: only a player's, and not over one kept already; the release
    -- review of 1 Dec 2026.)
    if n <= g.n + 20 and has(g.p, sender) and not g.pend[n] then g.pend[n] = { sender, d.v } end
    return
  end
  if not self:Apply(g, sender, n, d.v) then
    -- (A group game: the turn may wait on a player who left, whom this addon does not know is out yet.)
    if Fs.GROUP[g.game] and n == g.n + 1 then g.pend[n] = { sender, d.v } end
    return
  end
  g.pend[n] = nil
  self:Drain(g)
  fire("move", g)
end

-- The game's /roll for my move, read back from its chat line ("Erathor rolls 57 (1-100)").
function Fs.RollPattern()
  if Fs.pattern then return Fs.pattern end
  local fmt = type(RANDOM_ROLL_RESULT) == "string" and RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
  local p = fmt:gsub("%%%d?%$?s", "\1"):gsub("%%%d?%$?d", "\2")
  p = p:gsub("[%(%)%.%[%]%*%+%-%?%^%$%%]", "%%%0")
  p = p:gsub("\1", "(.+)"):gsub("\2", "(%%d+)")
  Fs.pattern = "^" .. p .. "$"
  return Fs.pattern
end

-- My name as a roll's chat line may give it: the game's name, the first of a Forever name, or ours.
function Fs.IsMe(name)
  local mine = UnitName("player")
  return name == mine or name == ns.Short(ns.Me()) or (type(mine) == "string" and name == mine:match("^(%S+)"))
end

function Fs:Roll(g)
  if not (g and Fs.Turn(g) == ns.Me()) or self.rolling then return false end
  local max = g.game == "dice" and 100 or (g.game == "race" and 6 or g.max)
  local r = { g = g, max = max, n = g.n + 1 }
  self.rolling = r
  local roll = RandomRoll or (C_ChatInfo and C_ChatInfo.RandomRoll)
  local ok = type(roll) == "function" and pcall(roll, 1, max)
  C_Timer.After(ok and self.ROLL_WAIT or 0, function() if Fs.rolling == r then Fs:Landed(r, nil) end end)
  fire("rolling", g)
  return true
end

-- My roll landed: v from the chat line, nil for our own throw.
function Fs:Landed(r, v)
  if self.rolling ~= r then return end
  self.rolling = nil
  self.rollWay = v and "chat" or "own"
  if r.g.n + 1 == r.n then self:Move(r.g, v or math.random(1, r.max)) end
end

ns:RegisterEvent("CHAT_MSG_SYSTEM", function(_, msg)
  local r = Fs.rolling
  if not r or type(msg) ~= "string" or secret(msg) then return end
  local name, v, lo, hi = msg:match(Fs.RollPattern())
  if name and tonumber(lo) == 1 and tonumber(hi) == r.max and Fs.IsMe(name) then Fs:Landed(r, tonumber(v)) end
end)

---------------------------------------------------------------------------
-- Sword, Shield, Spell: lock in, then show
---------------------------------------------------------------------------
function Fs:Pick(g, card)
  local me = ns.Me()
  if not (g and g.game == "rps" and g.state == "play" and Fs.BEATS[card] and has(g.p, me)) then return false end
  local pk = g.picks[g.r] or {}
  g.picks[g.r] = pk
  if pk[me] then return false end
  pk[me] = { v = card }
  g.mover, g.moves = me, (g.moves or 0) + 1
  self:Send(g, { k = "lk", r = g.r })
  self:Show(g, g.r)
  fire("move", g)
  return true
end

-- Both locked in: I show my card.
function Fs:Show(g, r)
  local me = ns.Me()
  local pk = g.picks[r]
  local mine = pk and pk[me]
  if not mine or mine.sent then return end
  for _, n in ipairs(g.p) do if not pk[n] then return end end
  mine.sent = true
  self:Send(g, { k = "rv", r = r, v = mine.v })
  self:Resolve(g, r)
end

function Fs:Locked(sender, d, card)
  local g = self.games[d.id]
  local r = tonumber(d.r)
  if not (g and g.game == "rps" and g.state == "play" and r and r >= g.r and has(g.p, sender)) then return end
  local pk = g.picks[r] or {}
  g.picks[r] = pk
  if not pk[sender] then g.mover, g.moves = sender, (g.moves or 0) + 1 end
  pk[sender] = pk[sender] or {}
  if card then
    if not Fs.BEATS[card] then return end
    pk[sender].v = card
    self:Resolve(g, r)
  else
    self:Show(g, r)
  end
  fire("move", g)
end

function Fs:Resolve(g, r)
  if r ~= g.r or g.state ~= "play" then return end
  local pk = g.picks[r]
  local a, b = g.p[1], g.p[2]
  if not (pk and pk[a] and pk[a].v and pk[b] and pk[b].v) then return end
  local va, vb = pk[a].v, pk[b].v
  g.shown = { r = r, [a] = va, [b] = vb }
  g.r = r + 1
  if va == vb then g.shown.tie = true; return end
  local w = Fs.BEATS[va] == vb and a or b
  g.shown.w = w
  g.wins[w] = (g.wins[w] or 0) + 1
  if g.wins[w] == 2 then self:Done(g, w) end
end

---------------------------------------------------------------------------
-- The Lore quiz
---------------------------------------------------------------------------
-- A question begins (here when it is shown); the host decides it after QTIME seconds, or when all have answered.
function Fs:Question(g)
  g.phase, g.qAt = "ask", GetTime()
  g.answers[g.qi] = g.answers[g.qi] or {}
  if g.host == ns.Me() then
    local qi = g.qi
    C_Timer.After(self.QTIME, function() if g.qi == qi and g.phase == "ask" then Fs:Reveal(g) end end)
  end
end

-- The answer shown at slot (1-4) is mine.
function Fs:AnswerQuiz(g, slot)
  local me = ns.Me()
  if not (g and g.game == "quiz" and g.state == "play" and g.phase == "ask" and has(g.p, me)) then return false end
  local a = g.answers[g.qi]
  local i = tonumber(g.o[g.qi]:sub(slot, slot))
  if a[me] or not i then return false end
  a[me] = { i = i, t = GetTime() }
  self:Send(g, { k = "an", q = g.qi, i = i })
  if g.host == me then self:AllIn(g) end
  fire("move", g)
  return true
end

function Fs:Answered(sender, d)
  local g = self.games[d.id]
  local q, i = tonumber(d.q), tonumber(d.i)
  if not (g and g.game == "quiz" and g.state == "play" and q == g.qi and g.phase == "ask" and has(g.p, sender)) then return end
  if not (i and i >= 1 and i <= 4) then return end
  local a = g.answers[q]
  if not a[sender] then a[sender] = { i = i, t = GetTime() } end
  if g.host == ns.Me() then self:AllIn(g) end
  fire("move", g)
end

function Fs:AllIn(g)
  for _, n in ipairs(g.p) do if not g.answers[g.qi][n] then return end end
  self:Reveal(g)
end

-- The host: who was first with the right answer (answer 1), by when it reached the host.
function Fs:Reveal(g)
  if g.phase ~= "ask" or g.host ~= ns.Me() then return end
  local w, at
  for n, x in pairs(g.answers[g.qi]) do
    if x.i == 1 and (not at or x.t < at or (x.t == at and n < w)) then w, at = n, x.t end
  end
  self:Decided(g, g.qi, w)
  self:Send(g, { k = "qr", q = g.qi, w = w or "" })
end

function Fs:Decided(g, q, w)
  if g.qi ~= q or g.phase ~= "ask" then return end
  g.phase, g.firsts[q] = "shown", w or false
  if w then g.score[w] = (g.score[w] or 0) + 1 end
  fire("move", g)
end

-- The host goes on: the next question, or who won.
function Fs:Next(g)
  if not (g and g.game == "quiz" and g.state == "play" and g.phase == "shown" and g.host == ns.Me()) then return false end
  self:Send(g, { k = "nx", q = g.qi + 1 })
  self:Advance(g)
  return true
end

function Fs:Advance(g)
  if g.qi < #g.qs then
    g.qi = g.qi + 1
    self:Question(g)
    fire("move", g)
    return
  end
  local top, best = -1, {}
  for _, n in ipairs(g.p) do
    local s = g.score[n] or 0
    if s > top then top, best = s, { n } elseif s == top then best[#best + 1] = n end
  end
  self:Done(g, #g.p > 1 and #best == 1 and best[1] or false)
end

---------------------------------------------------------------------------
-- Messages
---------------------------------------------------------------------------
-- From a member of my fellowship (its id on it), or a guest at my fire I play with (U368).
local function heard(sender, d)
  if type(d) ~= "table" then return nil end
  local f = fellowship()
  if not (f and sender ~= ns.Me()) then return nil end
  if f.members[sender] then return d.fid == f.id and f or nil end
  return Fs:Guest(sender) and Fs:Open(sender) and f or nil
end

-- FIRE: whispered by a member; or from a player outside the fellowship (U368): their beacon (chat: on the channel or
-- the group's), or their whispered answer (o), while I play with guests. A member's beacon is dropped: their whisper
-- tells me.
Comm:On("FIRE", function(sender, d, chat)
  local f = fellowship()
  if type(d) ~= "table" or not f or sender == ns.Me() then return end
  if f.members[sender] then
    if not chat and d.fid == f.id then Fs:HeardFire(sender, d) end
  elseif (chat or d.o) and Fs:Open(sender) then
    Fs:HeardFire(sender, d, true)
  end
end)

local ON = {
  ask = function(s, d) Fs:Asked(s, d) end,
  yes = function(s, d) Fs:Said(s, d, true) end,
  no = function(s, d) Fs:Said(s, d, false) end,
  go = function(s, d) Fs:Went(s, d) end,
  ["end"] = function(s, d) Fs:Ended(s, d) end,
  mv = function(s, d) Fs:Moved(s, d) end,
  lk = function(s, d) Fs:Locked(s, d) end,
  rv = function(s, d) Fs:Locked(s, d, type(d.v) == "string" and d.v or "") end,
  dc = function(s, d)
    local g = Fs.games[d.id]
    if g then Fs:Dice(g, s, tonumber(d.r), d.v); fire("move", g) end
  end,
  an = function(s, d) Fs:Answered(s, d) end,
  qr = function(s, d)
    local g = Fs.games[d.id]
    if g and g.game == "quiz" and g.host == s and g.state == "play" then
      local w = type(d.w) == "string" and d.w ~= "" and has(g.p, d.w) and d.w or nil
      Fs:Decided(g, tonumber(d.q), w)
    end
  end,
  nx = function(s, d)
    local g = Fs.games[d.id]
    if g and g.game == "quiz" and g.host == s and g.state == "play" and g.phase == "shown" and tonumber(d.q) == g.qi + 1 then
      Fs:Advance(g)
    end
  end,
}
-- A move of a game so far, from its host (U349): played as if from whoever sent it then.
ON.rp = function(s, d)
  local m, by, g = d.m, d.s, Fs.games[d.id]
  if type(m) ~= "table" or type(by) ~= "string" or #by > 90 or not ON[m.k] or m.k == "rp" then return end
  if (g and g.host ~= s) or (not g and (m.k ~= "go" or by ~= s)) then return end
  m.fid, m.id = d.fid, d.id
  ON[m.k](by, m)
end
Comm:On("FS", function(sender, d)
  if not heard(sender, d) or type(d.id) ~= "string" then return end
  local fn = ON[d.k]
  if fn then fn(sender, d) end
  local g = fn and Fs.games[d.id]
  if g then Fs:Log(g, sender, d) end
end)

-- A fight, or logging out: my games end (the mode ends with them, UI/Fireside.lua).
ns:RegisterEvent("PLAYER_REGEN_DISABLED", function() Fs:Quit("left") end)
