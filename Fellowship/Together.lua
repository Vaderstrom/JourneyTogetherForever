-- Playing together (SPEC §6): your To do and Focus now (U139, U140), Play now's pick, your standing for the tracker,
-- and the actions that bring Adventurers together: invite to group and whisper. No frames here.
local _, ns = ...
local L = ns.L
local F, J, Hr = ns.Fellowship, ns.Journey, ns.Hero
local T = {}
ns.Together = T

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------
local function inGroup(f)
  local set = {}
  for _, name in ipairs(ns.Clears:GroupHeroes(f)) do set[name] = true end
  return set
end

-- Invites these Heroes to my group (those not in it yet). Pretend Heroes (/jtf debug) are only printed.
function T:Invite(names)
  local f = F:Current()
  if not f then return 0 end
  local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  local here, list = inGroup(f), {}
  for _, name in ipairs(names) do
    if name ~= ns.Me() and not here[name] then
      list[#list + 1] = name
      if ns.Dev and ns.Dev.fakes[name] then ns:Debug(L.DEV_WOULD_INVITE:format(ns.Short(name)))
      elseif invite then invite(ns.Display(name)) end
    end
  end
  if #list > 0 then ns:Toast(nil, L.INVITED, L.INVITED_TEXT:format(ns.Quests.NameList(list))) end
  return #list
end

---------------------------------------------------------------------------
-- Up for company (U274, SPEC §4.8): a tick on yourself that tells the fellowship you would like to group. On until you
-- join a group, log out (or reload) or untick it, two hours at most. It goes out with your state; the others take it
-- only from you (never passed on: it is about now), and show it while you are online, by when they heard it (their
-- own clock).
---------------------------------------------------------------------------
T.COMPANY_FOR = 2 * 3600
T.COMPANY_ICON = "Interface\\FriendsFrame\\UI-Toast-ChatInviteIcon"
function ns.CompanyMark(size) return ("|T%s:%d:%d|t"):format(T.COMPANY_ICON, size or 12, size or 12) end

-- May I tick it now? In a fellowship with others (not on your own), not in a group already, and not Fallen (§4.8).
function T:CanCompany(f)
  return f ~= nil and not f.solo and not IsInGroup() and next(ns.Others(f)) ~= nil
    and not (f.falls and ns.Challenges:Fallen(f, ns.Self()))
end

function T:SetCompany(on)
  on = on and self:CanCompany(ns.Fellowship:Current()) or false
  local was = self.company ~= nil
  if self.companyTimer then self.companyTimer:Cancel(); self.companyTimer = nil end
  self.company = on and time() or nil
  if on then self.companyTimer = ns.NewTimer(self.COMPANY_FOR, function() T.companyTimer = nil; T:SetCompany(false) end) end
  if was ~= on then Hr:SendState(); if ns.Tracker then ns.Tracker:Refresh() end end
  return on
end

-- Is name up for company? You: as you set it. Another: while online and not Fallen, for two hours after it was heard.
function T:UpForCompany(f, name)
  if name == ns.Self() and ns.Me() == ns.Self() then return self.company ~= nil end
  local h = Hr:Get(f, name)
  return h ~= nil and h.uc == true and h.ucAt ~= nil and time() - h.ucAt < self.COMPANY_FOR and Hr:Online(f, name)
    and not (f.falls and ns.Challenges:Fallen(f, name))
end

-- The others up for company, not in my group: whom a click on the tracker's online line invites.
function T:CompanyList(f)
  local here, out = inGroup(f), {}
  for _, name in ipairs(self:Online(f)) do
    if not here[name] and self:UpForCompany(f, name) then out[#out + 1] = name end
  end
  return out
end

-- Heard from name that they are up for company (Hero:Store): a toast to me when I am free (online, not in a group,
-- not in an instance), with Invite.
function T:CompanyHeard(f, name)
  if f ~= ns.Fellowship:Current() or IsInGroup() or IsInInstance() or (f.falls and ns.Challenges:Fallen(f, name)) then return end
  ns:Toast("company", L.COMPANY_TOAST:format(ns.Short(name)), L.COMPANY_TOAST_TEXT, "heroes",
    { quick = { L.COMPANY_INVITE, function() T:Invite({ name }) end } })
end

-- Joined a group: no longer up for company.
ns:RegisterEvent("GROUP_ROSTER_UPDATE", function() if T.company and IsInGroup() then T:SetCompany(false) end end)

-- Opens a whisper to this Hero in the chat box.
function T:Whisper(name)
  local tell = (ChatFrameUtil and ChatFrameUtil.SendTell) or ChatFrame_SendTell
  if tell then tell(ns.Display(name)) end
end

-- Find group for a dungeon (Chapter page): invites the online Heroes who still need it, a tank and a healer first,
-- then the rest by level, up to a group of five with me. Returns the names invited.
function T:FindGroup(f, key)
  local me = ns.Me()
  local who = J:ClearedBy(f, key)
  local cands = {}
  for _, name in ipairs(self:Online(f)) do
    if not who[name] and not J:Away(f, name) then cands[#cands + 1] = name end
  end
  local need = { Tank = 1, Healer = 1, DPS = 3 }
  local mine = f.members[me] and f.members[me].role
  if need[mine] then need[mine] = need[mine] - 1 end
  local picked, taken = {}, {}
  local function pick(name) picked[#picked + 1] = name; taken[name] = true end
  -- First the roles the group needs (cands are already highest level first), then anyone.
  for _, role in ipairs({ "Tank", "Healer", "DPS" }) do
    for _, name in ipairs(cands) do
      if need[role] > 0 and #picked < 4 and not taken[name] and f.members[name].role == role then
        pick(name); need[role] = need[role] - 1
      end
    end
  end
  for _, name in ipairs(cands) do if #picked < 4 and not taken[name] then pick(name) end end
  local d = ns.Dungeon(key)
  if #picked == 0 then
    ns:Toast(nil, L.FIND_GROUP, L.FIND_NOBODY:format(d and d[2] or key))
    return picked
  end
  self:Invite(picked)
  return picked
end

-- Other Heroes online now, highest level first. Not the Fallen: their journey ended, and their card shows no presence
-- (the Overview offered a Fallen to group with; seen in the check of 1 Nov 2026, 11:30).
function T:Online(f)
  local me, list = ns.Me(), {}
  for name in pairs(f.members) do
    if name ~= me and Hr:Online(f, name) and not (f.falls and ns.Challenges:Fallen(f, name)) then list[#list + 1] = name end
  end
  table.sort(list, function(a, b)
    local la, lb = Hr:Level(f, a), Hr:Level(f, b)
    if la ~= lb then return la > lb end
    return a < b
  end)
  return list
end

---------------------------------------------------------------------------
-- Play now (M25, SPEC §6 batch 3): when others are online, the one best thing to do together right now
---------------------------------------------------------------------------
-- "you, Brannic and Elyra" (you first).
local function withYou(names)
  local list = { L.NAME_YOU }
  for _, n in ipairs(names) do list[#list + 1] = ns.Short(n) end
  if #list <= 2 then return table.concat(list, L.AND) end
  return table.concat(list, ", ", 1, #list - 1) .. L.AND .. list[#list]
end

-- { text, action = "invite" | "find", names (to invite), key (Find group), grouped (all of them in your group) }, or
-- nil with nobody else online (or you away). The first that applies: someone below the floor to help (or you below
-- it, to be helped), an open dungeon at least two of you still need, a quest you share, else level together.
function T:PlayNow(f)
  local me = ns.Me()
  if not f or J:Away(f, me) then return nil end
  local online = {}
  for _, name in ipairs(self:Online(f)) do if not J:Away(f, name) then online[#online + 1] = name end end
  if #online == 0 then return nil end
  local here = inGroup(f)
  local function result(kind, text, action, names, key)
    local grouped = true
    for _, n in ipairs(names) do if not here[n] then grouped = false end end
    return { kind = kind, text = text, action = action, names = names, key = key, grouped = grouped }
  end
  local ch = J:Current(f)
  if ch then
    local below = J:Below(f, ch.n)
    local mineBelow = false
    for _, name in ipairs(below) do
      if name == me then mineBelow = true end
    end
    for _, name in ipairs(below) do
      if name ~= me and not mineBelow and Hr:Online(f, name) then
        local r = result("help", L.PLAY_HELP:format(ns.Short(name)), "invite", online)
        r.who = name
        return r
      end
    end
    if mineBelow then return result("helpme", L.PLAY_HELP_ME:format(ns.Quests.NameList(online)), "invite", online) end
    -- An open dungeon at least two of you still need (the first by level).
    for _, x in ipairs(J:Required(f, ch.n)) do
      if J:Open(f, x.key) and not J:Cleared(f, x.key) then
        local who, need, meToo = J:ClearedBy(f, x.key), {}, false
        if not who[me] then meToo = true end
        for _, name in ipairs(online) do if not who[name] then need[#need + 1] = name end end
        if #need + (meToo and 1 or 0) >= 2 then
          local list = meToo and withYou(need) or ns.Quests.NameList(need)
          return result("run", L.PLAY_RUN:format(x.d[2], list), "find", need, x.key)
        end
      end
    end
  end
  -- A quest you share with someone online.
  local isOn = {}
  for _, n in ipairs(online) do isOn[n] = true end
  for _, x in ipairs(ns.Quests:Items(f)) do
    if x.mine and not x.chain and not x.dungeon then
      local with = {}
      for _, n in ipairs(x.others or {}) do if isOn[n] then with[#with + 1] = n end end
      if #with > 0 then return result("quest", L.PLAY_QUEST:format(withYou(with), x.name), "invite", with) end
    end
  end
  return result("level", (#online == 1 and L.PLAY_LEVEL_1 or L.PLAY_LEVEL_N):format(ns.Quests.NameList(online)), "invite", online)
end

---------------------------------------------------------------------------
-- Getting started (leader of a new fellowship): a short list that goes away when done or hidden
---------------------------------------------------------------------------
local function started(f)
  ns.char.started = type(ns.char.started) == "table" and ns.char.started or {}
  ns.char.started[f.id] = ns.char.started[f.id] or {}
  return ns.char.started[f.id]
end

-- The book remembers which pages this character has opened (Window:Refresh).
local VISITS = { rules = true, chapter = true, admin = true }
function T:Visited(page)
  local f = F:Current()
  if f and VISITS[page] then started(f)[page] = true end
end

-- The Leader of a new fellowship: { { done, text, page } }, the first items of the To do (SPEC §6, U140), or nil
-- when everything is done (or hidden on the old card). (A new Adventurer's welcome went with the rebuild: the To do
-- and the first tour show them the way, U146.)
function T:Started(f)
  local s = started(f)
  if s.hidden or f.leader ~= ns.Me() then return nil end
  local steps = {
    { done = F:Count(f) >= 2, text = L.START_INVITE, page = "heroes" },
    { done = s.rules == true, text = L.START_RULES, page = "rules" },
    { done = s.chapter == true, text = L.START_CHAPTER, page = "chapter" },
    { done = s.admin == true, text = L.START_BOSSES, page = "admin" },
  }
  for _, st in ipairs(steps) do if not st.done then return steps end end
  return nil
end

---------------------------------------------------------------------------
-- Your To do (U140, SPEC §4.5) and Focus now (U139, SPEC §4.4)
---------------------------------------------------------------------------
local function plural(n, one, many) return n == 1 and L[one] or L[many]:format(n) end

-- A dungeon row's state for you: its line, and the action at its right ("find": nothing to get first; "ready":
-- quests to get first), or wait (the chapter waits for the floor), and a short line for where the line does not fit
-- beside Find group (the check of 10 Nov 2026, 22:46: "Nothing to get first: its 4 quests start i...").
-- waiting: x's chapter is yours and waits for the floor. Its dungeons the game has opened then say what to get ready
-- meanwhile, dimmed, with Get ready where there is something to get and no Find group (Q1 of the check of 29 Nov
-- 2026); the floor line above says what it waits for (the check of 11 Nov 2026, 23:49).
local function dungeonLine(f, x, st, fl, waiting)
  if st == "cleared" then return L.STATE_CLEARED end
  if st == "locked" then
    if not waiting or x.early or not ns.IsOpen(x.key, f) then return L.TODO_WAIT:format(fl), nil, true end
    -- Get ready while it waits, no Find group (Q1 of the check of 29 Nov 2026: players prepare meanwhile).
    local line, action, _, short = dungeonLine(f, x, "open", fl)
    return line, action == "ready" and "ready" or nil, true, short
  end
  if x.early then return L.TODO_EARLY:format(J.Roman(x.early)) end
  -- Cleared by you while the clear rule waits for others (the owner, 11 Nov 2026): who still needs it, and Find group
  -- to help them, not Get ready.
  local who = J:ClearedBy(f, x.key)
  if who[ns.Me()] then
    local need, pacers = {}, J:Pacing(f)
    for _, name in ipairs(pacers) do if not who[name] then need[#need + 1] = name end end
    local mode = f.rules.clearMode
    -- Where the names do not fit beside the button: how many (the check of 11 Nov 2026, 23:49; the tooltip names them).
    if mode == "all" then return L.TODO_YOU_CLEARED:format(J.Names(f, need)), "find", nil, L.TODO_YOU_CLEARED_N:format(#need) end
    local more = math.max(1, (mode == "n" and math.min(f.rules.clearN, #pacers) or 1) - (#pacers - #need))
    return L.TODO_YOU_CLEARED_N:format(more), "find", nil, L.TODO_YOU_CLEARED_SHORT
  end
  local QL = ns.QuestLists
  local r = QL:Ready(f, x.key, ns.Me())
  if r and not r.ready then
    local parts = {}
    if r.early < r.earlyOf then parts[1] = plural(r.earlyOf - r.early, "TODO_CHAIN_1", "TODO_CHAIN_N") end
    if r.pick < r.pickOf then parts[#parts + 1] = plural(r.pickOf - r.pick, "TODO_PICK_1", "TODO_PICK_N") end
    -- (Its short form where it does not fit beside Get ready: the check of 21 Nov 2026.)
    return L.TODO_GET_READY:format(table.concat(parts, ", ")), "ready", nil, L.TODO_GET_READY_SHORT
  end
  -- (Ready with a quest someone shares at the entrance, U177: not "in your log".)
  local shares = ns.Ready.Shares(r)
  if shares then return L.TODO_READY_SHARED:format(shares), "find", nil, L.TODO_READY_SHARED_SHORT end
  if r then return plural(r.quests, "TODO_READY_1", "TODO_READY_N"), "find" end
  -- Only the quests that start inside: the others may just not open at your level yet (the review of 14 Nov 2026).
  local mine, open = Hr:Get(f, ns.Me()) or {}, 0
  for _, q in ipairs(QL:DungeonQuests(f, x.key)) do
    if QL.GroupOf(QL:Start(q.id) or {}) == "inside" and QL.StatusOf(mine, q.id) ~= "done" then open = open + 1 end
  end
  if open > 0 then return plural(open, "TODO_INSIDE_1", "TODO_INSIDE_N"), "find", nil, L.TODO_NOTHING end
  return L.TODO_NOTHING, "find"
end

-- Own pace (U375): the others counted who still need a dungeon (online first, then by name), and those online. Not
-- who started past its chapter: they never owe it.
function T:StillNeed(f, key)
  local who, me, need, on, p = J:ClearedBy(f, key), ns.Me(), {}, {}, f.journey.place[key]
  for _, name in ipairs(J:Counted(f)) do
    local from = tonumber(f.members[name].from) or 1
    if name ~= me and not who[name] and not (p and from > p.ch) then need[#need + 1] = name end
  end
  table.sort(need, function(a, b)
    local oa, ob = Hr:Online(f, a), Hr:Online(f, b)
    if oa ~= ob then return oa end
    return a < b
  end)
  for _, name in ipairs(need) do if Hr:Online(f, name) then on[#on + 1] = name end end
  return need, on
end
-- A dungeon row's line in Own pace when others still need it: who, and Invite while one of them is online (the owner's
-- picks of 6 Dec 2026: names beside their faces, "and 2 more"; Invite only when online). Returns line, action, short.
local function ownLine(st, need, on, action)
  local names = ns.Quests.NameList(need, 2) -- (who is online: their faces, and Invite)
  if st == "cleared" then return L.TODO_OWN_CLEARED:format(names), #on > 0 and "invite" or nil, L.TODO_OWN_CLEARED_N:format(#need) end
  return L.TODO_OWN_NEED:format(names), #on > 0 and "invite" or action, L.TODO_OWN_NEED_N:format(#need)
end

-- Your To do for chapter n, in order: the new Leader's first steps (the current chapter only), reach the floor, the
-- chapter's dungeons (the suggested order), the cap when it holds the chapter (U227) and its Required milestones, steps
-- for later dungeons still open (U136), and under If you like the next chapter's dungeons that may be run now and the
-- Optional milestones. Each item
-- { kind = "start" | "floor" | "dungeon" | "cap" | "hold" | "milestone" | "later" | "early", text or line, done }; a dungeon or early
-- one also has x, state, action ("find" | "ready") and wait; a milestone m and req; a later one e (QL:Later's entry).
-- noLater: without the steps for later dungeons (they cost the most; Focus now asks for them last).
function T:ToDo(f, n, noLater)
  local items, early = {}, {}
  local ch = f.journey.chapters[n]
  if not ch then return items end
  local me, now = ns.Me(), n == J:CurrentIndex(f)
  -- (On your own no first steps of a Leader, no floor and no cap: U241.)
  if now and not f.solo then
    for _, st in ipairs(self:Started(f) or {}) do items[#items + 1] = { kind = "start", text = st.text, done = st.done, page = st.page } end
  end
  local fl, lvl = J:FloorLevel(f, ch), Hr:Level(f, me)
  -- (A Friend of the fellowship never counts for the floor, SPEC §1.1; a floor of level 1, the Prologue's, is always
  -- reached: no line for it, U236. Nor once you are at one the chapter before held, J:FloorHeld: its last step.)
  if fl > 1 and not J:NoCap(f) and not F:IsFriend(f, me) and not (lvl >= fl and J:FloorHeld(f, n)) then
    local it = { kind = "floor", text = L.TODO_FLOOR:format(fl), done = lvl >= fl }
    -- Your estimate on the line in the current chapter (U232: the waiting box that said it went).
    if now and not it.done then
      local h = Hr:Get(f, me) or {}
      local _, sec = ns.Pace.ToLevel(lvl, h.xp, h.xpMax, fl, h.pace)
      -- (short: where the line does not fit; the whole line on hover then.)
      if sec then it.short, it.text = it.text, L.TODO_FLOOR_ETA:format(fl, ns.TimeLeft(sec)) end
    end
    items[#items + 1] = it
  end
  for _, x in ipairs(J:ChapterList(f, n)) do
    local st = J:DungeonState(f, n, x)
    local line, action, wait, short = dungeonLine(f, x, st, fl, now and not J:Unlocked(f))
    local need, on
    if J:OwnPace(f) and not x.early then
      need, on = self:StillNeed(f, x.key)
      if #need > 0 then line, action, short = ownLine(st, need, on, action) end
    end
    local it = { kind = x.early and "early" or "dungeon", x = x, state = st, line = line, action = action, wait = wait,
      short = short, done = st == "cleared", you = J:ClearedBy(f, x.key)[me] ~= nil, need = need, on = on }
    if x.early then early[#early + 1] = it else items[#items + 1] = it end
  end
  -- The cap, whenever it holds the chapter (U227): Everyone to the cap first, or no Required dungeons (J:GoalDone).
  -- How many are there only in the current chapter (today's levels say nothing of a chapter already complete).
  if not J:NoCap(f) and not F:IsFriend(f, me) and J:CapHolds(f, n) then
    local there, of = J:AtCap(f, ch)
    items[#items + 1] = { kind = "cap", done = lvl >= ch.cap,
      text = now and of > 1 and L.TODO_CAP_N:format(ch.cap, there, of) or L.TODO_CAP:format(ch.cap) }
  end
  -- Quests on hold (U275, SPEC §4.5): finished quests kept in your log for the next chapter; "Hold no more" in red
  -- when they would fill it (warn). Each quest and its XP in the tooltip.
  local hold = now and ns.Room:Hold(f)
  if hold and #hold.hold > 0 then
    local tip = {}
    for _, q in ipairs(hold.hold) do tip[#tip + 1] = L.TODO_HOLD_TIP:format(q.name or "?", q.xp) end
    local held, lv = #hold.hold, ns.Room.One(hold.levels)
    local text = held == 1 and L.TODO_HOLD_1:format(lv) or L.TODO_HOLD_N:format(held, lv)
    if hold.full then table.insert(tip, 1, text); text = L.TODO_HOLD_FULL:format(J.Roman(hold.next)) end
    items[#items + 1] = { kind = "hold", text = text, tip = table.concat(tip, "\n"), warn = hold.full, page = "chapter" }
  end
  -- The milestones (SPEC §2; the owner, 9 Nov 2026): Required ones hold the chapter, Optional ones are goals.
  for _, m in ipairs(ns.Milestones:List(f, n)) do
    local it = { kind = "milestone", m = m, req = m.req, done = ns.Milestones:Done(f, m) }
    if m.req then items[#items + 1] = it else early[#early + 1] = it end
  end
  if not noLater then
    for _, e in ipairs(ns.QuestLists:Later(f, n)) do
      items[#items + 1] = { kind = "later", e = e, x = e.x, line = ns.QuestLists.LaterLine(e) }
    end
  end
  for _, it in ipairs(early) do items[#items + 1] = it end
  return items
end

-- "All 4 of you still need it." for Focus now (SPEC §4.4), or nil when only you count.
local function needLine(f, key)
  local counted, who, n = J:Counted(f), J:ClearedBy(f, key), 0
  for _, name in ipairs(counted) do if not who[name] then n = n + 1 end end
  if #counted < 2 or n == 0 then return nil end
  if n == #counted then return n == 2 and L.FOCUS_NEED_BOTH or L.FOCUS_NEED_ALL:format(n) end
  return n == 1 and L.FOCUS_NEED_1 or L.FOCUS_NEED_N:format(n)
end

-- Focus now: the one thing to do now, the first open item of your chapter's To do, picked in Play now's order when
-- others are online (SPEC §4.4, §6). { head, why, button = { kind = "page" | "find" | "invite" | "ready", page, key,
-- names }, link = { page or key (a Dungeon page), text }, namesBelow = true when it names everyone below the floor (the
-- Overview's strip then says nothing of the floor, U239), floor = true when it is about the floor (the tracker's status
-- line then says it, U251), named = the Adventurers its words name (Invite to group's line
-- names only the others) }; the tracker shows head.
function T:Focus(f)
  local ch = J:Current(f)
  if not ch then return { head = L.FOCUS_RAIDS, why = L.FOCUS_RAIDS_WHY, button = { kind = "page", page = "raids" } } end
  local me = ns.Me()
  local items = self:ToDo(f, ch.n, true)
  local p = self:PlayNow(f)
  local invite = p and { kind = "invite", names = p.names } or nil
  local chapter = { page = "chapter", text = L.FOCUS_LINK_CHAPTER }
  local function page(x) return { key = x.key, text = L.FOCUS_LINK_DUNGEON } end
  -- Viewing another character's fellowship (Fellowship/Watch.lua) is read only: its Leader's first steps are no to-do
  -- of yours there (the owner's pick after the check of 29 Nov 2026, suggestion 6; shot 252 gave Altara's).
  local viewing = ns.Watch:AsOther()
  for _, it in ipairs(items) do
    if it.kind == "start" and not it.done and not viewing then
      return { head = it.text, why = L.FOCUS_START_WHY, button = { kind = "page", page = it.page } }
    end
  end
  local below = J:Below(f, ch.n)
  if not J:NoCap(f) and not F:IsFriend(f, me) and Hr:Level(f, me) < J:FloorLevel(f, ch) then
    local others = {}
    for _, name in ipairs(below) do if name ~= me then others[#others + 1] = name end end
    local why = self.HowFar(f, me, J:FloorLevel(f, ch), true)
    if #others > 0 then why = why .. " " .. L.FOCUS_SAME_SPOT:format(ns.Quests.NameList(others)) end
    return { head = L.FOCUS_FLOOR:format(J:FloorLevel(f, ch)), why = why, button = invite, link = chapter, namesBelow = true, floor = true,
      named = others }
  end
  if p and p.kind == "help" then
    return { head = L.FOCUS_HELP:format(ns.Short(p.who)), why = L.FOCUS_HELP_WHY, button = invite, link = chapter, namesBelow = #below == 1, floor = true,
      named = { p.who } }
  end
  -- Play now's dungeon, else the first you still need (as Recommended next), else the first one you cleared.
  local pick
  for _, it in ipairs(items) do
    if it.kind == "dungeon" and not it.done and not it.wait then
      if p and p.key == it.x.key then pick = it break end
      if not pick or (pick.you and not it.you) then pick = it end
    end
  end
  -- Own pace (U375): your next dungeon, who else still needs it, and Invite those of them online.
  if pick and pick.need and #pick.need > 0 then
    local name, need, on = pick.x.d[2], pick.need, pick.on
    local why = L.FOCUS_OWN_WHY .. " " .. (#need == 1 and L.FOCUS_OWN_NEED_1 or L.FOCUS_OWN_NEED_N):format(ns.Quests.NameList(need, 3))
    if #on > 0 then why = why .. " " .. (#on == 1 and L.FOCUS_ONLINE_1 or L.FOCUS_ONLINE_N):format(ns.Quests.NameList(on, 3)) end
    local b = #on > 0 and { kind = "invite", names = on } or { kind = pick.action == "ready" and "ready" or "find", key = pick.x.key }
    return { head = (pick.action == "ready" and #on == 0 and L.FOCUS_READY or L.FOCUS_RUN):format(name), why = why, button = b,
      link = page(pick.x), named = need }
  end
  if pick then
    -- (One you cleared: its line already names who still needs it.)
    local name, need = pick.x.d[2], not pick.you and not J:OwnPace(f) and needLine(f, pick.x.key)
    local why = need and (pick.line .. " " .. need) or pick.line
    if pick.action == "ready" then
      return { head = L.FOCUS_READY:format(name), why = why, button = { kind = "ready", key = pick.x.key }, link = page(pick.x) }
    end
    return { head = L.FOCUS_RUN:format(name), why = why, button = { kind = "find", key = pick.x.key }, link = page(pick.x) }
  end
  -- A Required milestone holds the chapter once its dungeons are done (SPEC §1: the To do lists it), before the steps
  -- for later dungeons, which never do.
  local ms = #below == 0 and ns.Milestones:OpenRequired(f, ch.n)[1]
  if ms then return { head = L.FOCUS_MILESTONE:format(ms.name), why = ns.Milestones:ProgressText(f, ms), link = chapter } end
  local e = ns.QuestLists:Later(f, ch.n)[1] -- (each has a step at least)
  if e then
    return { head = L.FOCUS_PREPARE:format(e.x.d[2]), why = ns.QuestLists.LaterLine(e),
      button = { kind = "ready", key = e.x.key }, link = page(e.x) }
  end
  if #below > 0 then
    return { head = L.FOCUS_WAITING, why = L.NEXT_WAITING:format(J.Names(f, below, true), J:FloorLevel(f, ch)), button = invite, link = chapter,
      namesBelow = true, named = below }
  end
  if p then return { head = L.FOCUS_TOGETHER, why = p.text, button = invite } end
  if Hr:Level(f, me) < ch.cap then
    -- (A chapter without dungeons, the Prologue's, says so: "dungeons are done" there, the check of 16 Nov 2026.)
    local why = #J:Required(f, ch.n) == 0 and L.CH_NO_DUNGEONS_PIC:format(ch.cap) or L.FOCUS_LEVEL_WHY
    return { head = L.FOCUS_LEVEL:format(ch.cap), why = why, link = chapter }
  end
  return { head = L.FOCUS_DONE, why = L.FOCUS_DONE_WHY, link = chapter }
end

-- The tracker's For the journey (U217, the owner, 15 Nov 2026; it was one Prequest line, U124): up to three things to
-- do next, in the Dungeon quests tab's order (QL:Plan; the release review of 17 Nov 2026: two orders for one log):
-- this chapter's quests under way, then this chapter's next quest milestone you have not done (one: chapter III has
-- three, which left no line for the dungeons), then this chapter's to start, then Start early's, under way first,
-- then an earlier chapter's under way (QL:Plan's past, 3 Dec 2026).
-- { text, key, id }; a goal has no key.
T.FOR_JOURNEY = 3
function T:ForJourney(f)
  local QL, M, me = ns.QuestLists, ns.Milestones, ns.Me()
  local plan, out, have = QL:Plan(f, me), {}, {}
  -- (A quest, or a line, once: two quests after one chain share its step's line; a step an attunement shares with a
  -- dungeon quest's chain, Dragonkin Menace, once too: step.)
  local function add(text, key, id, k, step)
    if #out < self.FOR_JOURNEY and not have[text] and not (id and have[id]) and not (step and have[step]) then
      out[#out + 1] = { text = text, key = key, id = id, k = k }
    end
    have[text] = true
    if id then have[id] = true end
    if step then have[step] = true end
  end
  -- An attunement's or key's next step (U374): "Onyxia's Lair: Dragonkin Menace · <where>"; it opens on its page.
  local atts = QL:AttuneNext(f, me)
  local function att(e)
    local s = e.step
    local where = s.status == "log" and L.TRACK_J_IN_LOG or (next(s.start) and QL.WhereText(s.start))
    local text = where and L.TRACK_J_ATT:format(e.a.name, s.name, where) or L.TRACK_J_ATT_BARE:format(e.a.name, s.name)
    add(text, e.place, e.id, e.k, s.id)
  end
  local function line(r)
    local q = r.q
    if r.what == "step" then
      return L.TRACK_J_STEP:format(r.step.name, r.step.status == "log" and L.TRACK_J_IN_LOG or QL.WhereText(r.step.start))
    end
    if r.what == "hand" then return L.TRACK_J_HAND:format(r.hand.name, QL.HandText(r.hand.start)) end
    if r.what == "pick" then return L.TRACK_J_PICK:format(q.name, QL.WhereText(q.start)) end
    local d = ns.Dungeon(r.key)
    return L.TRACK_J_RUN:format(q.name, d and d[2] or r.key)
  end
  local function rows(part, under) -- (not one that opens later, r.at: nothing to do yet)
    for _, r in ipairs(part) do
      if not r.at and (not r.started) == (not under) then add(line(r), r.key, r.q.id, nil, r.step and r.step.id) end
    end
  end
  -- A tracked attunement first of all (Track, §4.6); then what is done and waits to be handed in, its dungeon cleared
  -- already (a quest on two lists once).
  if atts[1] and atts[1].tracked then att(atts[1]) end
  for _, r in ipairs(QL:HandIns(f, me)) do add(line(r), r.key, r.q.id) end
  rows(plan.first, true)
  for _, m in ipairs(M:List(f, J:CurrentIndex(f))) do
    if m.kind == "quest" and not M:HeroDone(f, m, me) then add(L.TRACK_J_GOAL:format(m.name)); break end
  end
  rows(plan.first, false)
  -- Then the other attunements and keys you can start, and your raid quests under way (U374), before later dungeons.
  for _, e in ipairs(atts) do if not e.tracked then att(e) end end
  for _, r in ipairs(QL:RaidLog(f, me)) do add(line(r), r.key, r.q.id) end
  rows(plan.early, true); rows(plan.early, false); rows(plan.past, true)
  return out
end

-- Does what Focus now's button says.
function T:DoFocus(f, b)
  if not b then return end
  if b.kind == "invite" then self:Invite(b.names)
  elseif b.kind == "find" then self:FindGroup(f, b.key)
  elseif b.kind == "ready" then ns.DungeonPage:Open(b.key)
  elseif b.page then ns.Window:ShowPage(b.page) end
end

---------------------------------------------------------------------------
-- A new size (27 Oct 2026): the fellowship's size never limits invites; when it grows (or shrinks) into another
-- size than its rules were made for, the Captain is told once (a toast) and keeps an inbox item with Use them /
-- Keep mine until they answer or the size changes again. Rules fine-tuned to a mix of their own are left alone.
---------------------------------------------------------------------------
local function kept() ns.char.sizeKept = type(ns.char.sizeKept) == "table" and ns.char.sizeKept or {}; return ns.char.sizeKept end

-- The size whose rules to suggest to me (the Captain) now, or nil.
function T:SizeHint(f)
  if not f or f.leader ~= ns.Me() then return nil end
  local key = ns.Rules.SizeSuggestion(f.rules, F:Count(f))
  if not key or kept()[f.id] == key then return nil end
  return key
end

function T:UseSize(key)
  local f = F:Current()
  if f and f.leader == ns.Me() then F:SetRules(ns.Rules.WithSize(f.rules, key)) end
end

function T:KeepSize(key)
  local f = F:Current()
  if not f then return end
  kept()[f.id] = key
  ns:Fire("HEROES", true)
end

-- Someone joined or left: the toast, once per suggested size.
ns:On("FELLOWSHIP", function()
  local f = F:Current()
  local key = T:SizeHint(f)
  if not key then return end
  ns.char.sizeToasted = type(ns.char.sizeToasted) == "table" and ns.char.sizeToasted or {}
  if ns.char.sizeToasted[f.id] == key then return end
  ns.char.sizeToasted[f.id] = key
  ns:Toast(nil, L.SIZE_HINT_TITLE, L.SIZE_HINT_TEXT:format(F:Count(f), ns.Rules.SizeWord(key)))
end)

---------------------------------------------------------------------------
-- How far a Hero is from a level, in words
---------------------------------------------------------------------------
local function levels(n)
  if n == math.floor(n) then return (n == 1 and L.LEVELS_1 or L.LEVELS_N):format(n) end
  return L.LEVELS_DEC:format(n)
end

-- "1.6 levels to the floor, about 2 hours at your pace." (or without the estimate when there is no pace)
local function howFar(f, name, target, mine)
  local h = Hr:Get(f, name) or {}
  local lvl = Hr:Level(f, name)
  local n = ns.Pace.LevelsTo(lvl, h.xp, h.xpMax, target)
  local _, sec = ns.Pace.ToLevel(lvl, h.xp, h.xpMax, target, h.pace)
  if sec then return (mine and L.YOU_FAR_ETA or L.HERO_FAR_ETA):format(levels(n), ns.TimeLeft(sec)) end
  return (mine and L.YOU_FAR or L.HERO_FAR):format(levels(n))
end

T.HowFar = howFar

---------------------------------------------------------------------------
-- Your standing, for the tracker (the You card went with the rebuild, U139)
---------------------------------------------------------------------------
-- { head ("Level 19 · 2.6 to the cap"), state (the head without the level) }.
function T:You(f)
  if f.solo then return {} end -- (on your own: no floor or cap to measure you against, U241)
  local me = ns.Me()
  local lvl = Hr:Level(f, me)
  local ch = J:Current(f)
  local state
  if not ch then state = L.YOU_DONE
  elseif F:IsFriend(f, me) then state = L.YOU_FRIEND -- (nothing to reach, SPEC §1.1)
  elseif J:Away(f, me) then state = L.YOU_AWAY
  elseif J:OwnPace(f) then state = L.YOU_OWN:format(J.Roman(ch.n)) -- (no floor or cap to measure you against, U375)
  else
    -- Levels to go count the XP you have, as on the Chapter page; the number alone, so the line fits the tracker
    -- ("Ready, 2.6 levels to the cap" took two lines; the owner's pick of 9 Nov 2026).
    local function togo(target) return select(2, ns.Pace.LevelsLeft(f, me, target)) end
    local fl = J:FloorLevel(f, ch)
    if lvl < fl then state = L.YOU_BELOW:format(togo(fl))
    elseif lvl > J:CapLevel(f, ch) then state = L.YOU_OVER:format(lvl - ch.cap)
    elseif lvl >= ch.cap then state = L.YOU_AT_CAP
    else state = L.YOU_READY:format(togo(ch.cap)) end
  end
  return { head = L.YOU_HEAD:format(lvl, state), state = state }
end
