-- Rule votes (SPEC §6): any Hero proposes a change to one rule (one open proposal per rule). Every Hero votes Yes or
-- No. It passes, and the rule changes by itself, as soon as more than half of the counted Heroes (away Heroes left
-- out) say Yes; it fails when that can no longer happen, or after 3 days. The leader can still change rules directly.
-- Ops: k = "vote", a = propose / ballot / pass. The Hero whose ballot makes the majority sends the pass; if that is
-- lost, the leader (or, with the leader offline, the proposer) sends it on the next check.
-- Go on without them (U376, SPEC §6): when one Adventurer has been the reason the chapter is not done for GOON_DAYS,
-- any Adventurer starts a vote to go on while they are away (a propose with who instead of key and value). These
-- live in f.goon, not f.votes: an older addon reads every vote as a rule's, so it never sees them, refuses their
-- changes and takes a copy at the next one. Passed, they are away ("vote") until their next login on that character
-- (by the server's clock: the pass came from another PC), then their addon brings them back (a = "back") and they
-- catch up like a newcomer.
local _, ns = ...
local L = ns.L
local F, J, R = ns.Fellowship, ns.Journey, ns.Rules
local V = { OPEN_FOR = 3 * 86400, KEEP = 7 * 86400, TICK = 60, GOON_DAYS = 7 }
ns.Votes = V

local function all(f)
  if type(f.votes) ~= "table" then f.votes = {} end
  return f.votes
end
local function goons(f)
  if type(f.goon) ~= "table" then f.goon = {} end
  return f.goon
end
local function get(f, id) return all(f)[id] or goons(f)[id] end
function V:Get(f, id) return get(f, id) end

-- Yes and No among current members, the Yes votes needed (more than half of the counted Heroes), and who may still
-- vote (counted Heroes who have not). A Friend of the fellowship's ballot (cast before they became one) is left out.
-- aw: who is away by the rule as the pass's maker saw it (Fellowship.Claim).
function V:Counts(f, v, aw)
  local yes, no = 0, 0
  for name, b in pairs(v.ballots) do
    local m = f.members[name]
    if m and not m.friend then if b then yes = yes + 1 else no = no + 1 end end
  end
  local counted = J:Counted(f, aw)
  local left = 0
  for _, name in ipairs(counted) do if v.ballots[name] == nil then left = left + 1 end end
  return yes, no, math.floor(#counted / 2) + 1, left
end

-- "open", "passing" (the majority is there, the pass is on its way), "passed", "failed", or "done" (the rule
-- already has this value: the leader changed it).
-- A go-on vote is "done" when its Adventurer is away already, or no longer counts, or no longer holds the chapter (as
-- this copy sees it: the pass is then never sent from here), or in Own pace, which holds nobody (the release review of
-- 3.2.0: a vote open before either still passed).
local function holds(f, who)
  for _, name in ipairs(V:Holders(f)) do if name == who then return true end end
  return false
end
function V:Status(f, v)
  if v.result == "passed" then return "passed" end
  if v.who then
    if not f.members[v.who] or J:Uncounted(f, v.who) or J:Away(f, v.who) or not holds(f, v.who) then return "done" end
  elseif f.rules[v.key] == v.value then return "done" end
  local yes, _, need, left = self:Counts(f, v)
  if yes >= need then return "passing" end
  if time() > v.ends or yes + left < need then return "failed" end
  return "open"
end

-- Who was away by the rule for a change's maker (Fellowship.Claim), as a set.
local function awayFor(f, op)
  local aw = F.Claim(op, "aw", function() return J:AutoAway(f) end)
  return type(aw) == "table" and aw or {}
end

-- Open at time t (a change's own time), and still able to pass with who was away for the change's maker (aw):
-- the same on every copy (Votes:Apply). same(v): a vote on the same rule, or on the same Adventurer.
local function openAt(f, list, same, t, aw)
  for _, v in pairs(list) do
    if same(v) and not v.result and t <= v.ends then
      local yes, _, need, left = V:Counts(f, v, aw)
      if yes >= need or yes + left >= need then return v end
    end
  end
  return nil
end

local function openFor(f, list, field, value)
  for _, v in pairs(list) do
    if v[field] == value then
      local st = V:Status(f, v)
      if st == "open" or st == "passing" then return v end
    end
  end
  return nil
end

-- Votes that ended more than KEEP before t are dropped when a new one is proposed (the op's time, so every copy drops
-- the same ones). The History keeps the lines.
function V:Prune(f, t)
  for _, list in ipairs({ all(f), goons(f) }) do
    for id, v in pairs(list) do
      if type(v) ~= "table" or (tonumber(v.closed or v.ends) or 0) + self.KEEP < t then list[id] = nil end
    end
  end
end

function V:Apply(f, op, by, t)
  local votes, goon = all(f), goons(f)
  if op.a == "propose" then
    self:Prune(f, t)
    local key, value, id, who = op.key, op.value, op.id, op.who
    if type(id) ~= "string" or votes[id] or goon[id] then return false end
    if who ~= nil then
      -- (Whether they held the chapter for GOON_DAYS is the proposer's addon's view: copies are trusted.)
      local aw = awayFor(f, op)
      -- (Not for yourself; not on your own or in Own pace, which hold nobody; a Friend is uncounted.)
      if type(who) ~= "string" or who == by or J:NoCap(f) or not f.members[who] or J:Uncounted(f, who)
        or J:Away(f, who, aw) or openAt(f, goon, function(v) return v.who == who end, t, aw) then return false end
      -- st: when it began by the server's clock, so each copy counts the days after it on one clock (CanGoOn).
      goon[id] = { id = id, by = by, who = who, t = t, st = tonumber(op.st) or t, ends = t + self.OPEN_FOR,
        ballots = { [by] = true } }
      F:Log(f, L.CHR_GOON:format(ns.Short(by), ns.Short(who)), t, "vote", by)
      return true
    end
    if R.DEFAULTS[key] == nil or not R.Valid(key, value) or f.rules[key] == value
      or openAt(f, votes, function(v) return v.key == key and f.rules[key] ~= v.value end, t, awayFor(f, op)) then return false end
    votes[id] = { id = id, by = by, key = key, value = value, old = f.rules[key], t = t, ends = t + self.OPEN_FOR, ballots = { [by] = true } }
    F:Log(f, L.CHR_VOTE:format(ns.Short(by), R.Name(key), R.ValueText(key, value)), t, "vote", by)
  elseif op.a == "ballot" then
    -- (Until the vote ends, by the ballot's own time: every copy takes or refuses it the same.)
    local v = get(f, op.id)
    if not v or v.result or t > v.ends then return false end
    v.ballots[by] = op.yes and true or false
  elseif op.a == "pass" then
    -- The majority as the pass's maker counted it (who was away for them, and the ballots they had), so every copy
    -- passes it the same and keeps the same tally: a ballot that reached one copy before the pass and another after
    -- it is in neither (code review of 0.13.0).
    local v = get(f, op.id)
    local m = v and v.who and f.members[v.who]
    if not v or v.result or (v.who and (not m or m.away or J:Uncounted(f, v.who) or J:NoCap(f))) or (not v.who and f.rules[v.key] == v.value) then
      return false
    end
    local bl = F.Claim(op, "bl", function()
      local copy = {}
      for name, b in pairs(v.ballots) do copy[name] = b end
      return copy
    end)
    local ballots = {}
    for name, b in pairs(type(bl) == "table" and bl or v.ballots) do
      if type(name) == "string" and type(b) == "boolean" then ballots[name] = b end
    end
    local yes, _, need = self:Counts(f, { ballots = ballots }, awayFor(f, op))
    if yes < need then return false end
    v.ballots = ballots
    if v.who then
      -- Away until their next login after the pass, by the server's clock (Fellowship:Apply claims op.st).
      v.result, v.closed = "passed", t
      m.away, m.awaySt = "vote", tonumber(op.st) or t
      F:Log(f, L.CHR_GOON_PASSED:format(ns.Short(v.who)), t, "votepassed")
      ns:Toast(nil, L.V_PASSED_GOON, L.GOON_PASSED:format(ns.Short(v.who), ns.Short(v.who)), "rules")
      return true
    end
    local r, was = {}, f.rules
    for k, val in pairs(f.rules) do r[k] = val end
    r[v.key] = v.value
    f.rules = R.Clean(r)
    v.result, v.closed = "passed", t
    F:Log(f, L.CHR_VOTE_PASSED:format(R.Name(v.key), R.ValueText(v.key, v.value)), t, "votepassed")
    F:RulesChanged(f, was, op)
    ns:Toast(nil, L.V_PASSED, L.V_PASSED_TEXT:format(R.Name(v.key), R.ValueText(v.key, v.value)), "rules")
  elseif op.a == "back" then
    -- Back after a go-on vote (their own addon, at their next login): below the floor they catch up like a newcomer,
    -- as they saw it, in any chapter (a newcomer in the first one after the Prologue does not: they all start there).
    local m = f.members[by]
    if not m or m.away ~= "vote" then return false end
    m.away, m.awaySt = nil, nil
    if F.Claim(op, "c", function()
      local ch = J:Current(f)
      return ch ~= nil and ns.Hero:Level(f, by) < J:FloorLevel(f, ch)
    end) then m.catching = true end
    F:Log(f, L.CHR_GOON_BACK:format(ns.Short(by)), t, "vote", by)
  else
    return false
  end
  return true
end

-- Sends the pass if the majority is there.
function V:Settle(id)
  local f = F:Current()
  local v = f and get(f, id)
  if v and self:Status(f, v) == "passing" then F:Do({ k = "vote", a = "pass", id = id }) end
end

function V:Propose(key, value)
  local id = ns.Me() .. "-" .. key .. "-" .. time()
  if not F:Do({ k = "vote", a = "propose", id = id, key = key, value = value }) then return false end
  self:Settle(id) -- a fellowship of one (or two with the proposer as majority)
  return true
end

function V:Vote(id, yes)
  if not F:Do({ k = "vote", a = "ballot", id = id, yes = yes and true or false }) then return false end
  self:Settle(id)
  return true
end

-- Is a vote open for this rule? (One at a time.) With who: a go-on vote for this Adventurer.
function V:OpenFor(f, key, who) return who and openFor(f, goons(f), "who", who) or openFor(f, all(f), "key", key) end

-- Votes to show: open ones first (soonest end first), then those decided in the last 7 days.
function V:List(f)
  local open, done = {}, {}
  for _, list in ipairs({ all(f), goons(f) }) do
    for _, v in pairs(list) do
      local st = self:Status(f, v)
      if st == "open" or st == "passing" then open[#open + 1] = v
      elseif time() - (v.closed or v.ends) < self.KEEP then done[#done + 1] = v end
    end
  end
  table.sort(open, function(a, b) return a.ends < b.ends end)
  table.sort(done, function(a, b) return (a.closed or a.ends) > (b.closed or b.ends) end)
  for _, v in ipairs(done) do open[#open + 1] = v end
  return open
end

-- Open votes I have not voted on (for the inbox).
function V:Unvoted(f)
  local out, me = {}, ns.Me()
  for _, v in ipairs(self:List(f)) do
    if self:Status(f, v) == "open" and v.ballots[me] == nil then out[#out + 1] = v end
  end
  return out
end

-- A pass that got lost: the leader sends it, or the proposer when the leader is offline.
function V:Check()
  local f = F:Current()
  if not f then return end
  local me = ns.Me()
  for _, list in ipairs({ all(f), goons(f) }) do
    for id, v in pairs(list) do
      if self:Status(f, v) == "passing" then
        local leaderOn = ns.Hero:Online(f, f.leader)
        if me == f.leader or (not leaderOn and me == v.by) then self:Settle(id) end
      end
    end
  end
  -- Back from a go-on vote that passed before this login.
  local m = f.members[me]
  if m and m.away == "vote" and self.loginSt and (tonumber(m.awaySt) or 0) < self.loginSt then F:Do({ k = "vote", a = "back" }) end
  self:Held(f)
end

---------------------------------------------------------------------------
-- Go on without them (U376)
---------------------------------------------------------------------------
-- Who holds the current chapter: counted Adventurers (not catching up) below the floor; with nobody there (the
-- dungeons stay closed until then, so nobody else can do their part), those without a clear the clear requirement
-- needs, or below the cap while the cap holds it. Nobody while nobody has done their part (all of them still need the
-- dungeon, or are below the cap or the floor). Not on your own.
function V:Holders(f)
  local n = J:CurrentIndex(f)
  local ch = f.journey.chapters[n]
  if J:NoCap(f) or not ch then return {} end -- (Own pace holds nobody, U375)
  local pacing, r = J:Pacing(f), f.rules
  local list = J:Below(f, n)
  if #list == 0 then
    local hold = {}
    -- (Clear by "n": each one without the clear is needed only while the fellowship is no larger than n.)
    if r.clearMode ~= "one" and (r.clearMode ~= "n" or #pacing <= r.clearN) then
      for _, x in ipairs(J:Required(f, n)) do
        local who = J:ClearedBy(f, x.key)
        if not J:Cleared(f, x.key) then for _, name in ipairs(pacing) do if not who[name] then hold[name] = true end end end
      end
    end
    if J:CapHolds(f, n) then
      for _, name in ipairs(pacing) do if ns.Hero:Level(f, name) < ch.cap then hold[name] = true end end
    end
    for _, name in ipairs(pacing) do if hold[name] then list[#list + 1] = name end end
  end
  if #list >= #pacing then return {} end
  return list
end

-- Since when each holder has held this chapter, as this addon saw it: { name = time }. Kept per character
-- (ns.char.held), for its own fellowship only; another chapter starts again.
function V:Held(f)
  if f.sample or f.id ~= ns.char.fellowshipId then return {} end
  local n, h, now, at = J:CurrentIndex(f), ns.char.held, time(), {}
  if type(h) ~= "table" or h.fid ~= f.id or h.n ~= n or type(h.at) ~= "table" then h = { at = {} } end
  for _, name in ipairs(self:Holders(f)) do at[name] = tonumber(h.at[name]) or now end
  ns.char.held = { fid = f.id, n = n, at = at }
  return at
end

-- Whom I may start a go-on vote for: { name, days }, longest first. Held GOON_DAYS (counted again from the end of a
-- vote on them that did not pass), not me, and no vote on them open. Each span on one clock: held by this PC's, a
-- vote's end by the server's (its proposer's PC clock may be off).
function V:CanGoOn(f)
  local out, now, me, st = {}, time(), ns.Me(), GetServerTime()
  for name, since in pairs(self:Held(f)) do
    local days = math.floor((now - since) / 86400)
    for _, v in pairs(goons(f)) do
      if v.who == name and not v.result then
        days = math.min(days, math.floor((st - (tonumber(v.st) or tonumber(v.t) or 0) - self.OPEN_FOR) / 86400))
      end
    end
    if name ~= me and days >= self.GOON_DAYS and not self:OpenFor(f, nil, name) then out[#out + 1] = { name = name, days = days } end
  end
  table.sort(out, function(a, b) return a.days ~= b.days and a.days > b.days or a.name < b.name end)
  return out
end

-- Focus now's line on the Overview: a go-on vote I have not answered, else the first I may start; nil for neither.
function V:FocusLine(f)
  if F:IsFriend(f, ns.Me()) then return nil end
  for _, v in ipairs(self:Unvoted(f)) do if v.who then return L.GOON_FOCUS_OPEN:format(ns.Short(v.who)) end end
  local g = self:CanGoOn(f)[1]
  return g and L.GOON_FOCUS:format(ns.Short(g.name), g.days) or nil
end

function V:GoOn(who)
  local id = ns.Me() .. "-goon-" .. who .. "-" .. time()
  if not F:Do({ k = "vote", a = "propose", id = id, who = who }) then return false end
  self:Settle(id)
  return true
end

-- A vote's words: who asks what, as it stands (the Rules page, the Inbox, the game's popup).
function V:Text(f, v)
  local st = self:Status(f, v)
  if v.who then
    local who = ns.Short(v.who)
    if st == "passed" then return L.GOON_PASSED:format(who, who) end
    return ((st == "open" or st == "passing") and L.GOON_ASKS or L.GOON_ASKED):format(ns.Short(v.by), who, who)
  end
  local text = st == "passed" and L.V_PROPOSED_PASSED or ((st == "open" or st == "passing") and L.V_PROPOSES or L.V_PROPOSED)
  -- Decided votes compare with the value the rule had when it was proposed.
  -- (A passed vote said "3 (now 4)" after the rule had become 3; seen in the check, 28 Oct 2026.)
  local was = (v.result == "passed" and v.old ~= nil) and v.old or f.rules[v.key]
  return text:format(ns.Short(v.by), R.Name(v.key), R.ValueText(v.key, v.value), R.ValueText(v.key, was))
end

ns:On("LOGIN", function()
  V.loginSt = GetServerTime()
  ns.NewTicker(V.TICK, function() V:Check() end)
end)
