-- The Dungeon page (U96, the owner's grilling of 8 Nov 2026; since U141 the only home of a dungeon's preparation): one
-- page per dungeon and raid, opened from the Chapter page's To do, the Overview, Journey Admin, the Raids page and the
-- dungeon quest log. Two tabs (U310, the owner, 22 Nov 2026: "press each step to the
-- left and see chain structure etc and then on the right side you get up the quest itself when you press the quest.
-- And from there press show on map"; a raid has no Quests tab):
-- The dungeon. Left: its picture, our own story (Locales: STORY_<key>; the owner reads them before they ship) with
-- Read more in Lore Forever or Spoken, its bosses with how many Adventurers were there for each, and who cleared it;
-- at the foot Find group and Waypoint (to its entrance, from our data: the owner, 10 Nov 2026; raids have none).
-- Right: the room for its quests as the answer (U78, U145) with Show everyone, and Who is ready folded to a row of
-- rings (U126; U98-U100, Fellowship/Ready.lua); a later dungeon (U137, U138) says when it comes instead. A click on an
-- Adventurer's row shows the quests with their status.
-- Quests. Left: the quests under three headings in the order you act (1. Prequest chains, 2. Pick up before you go,
-- 3. Starts inside; an empty one is left out) and the class quests, each a short row (its status, U125, its level and
-- how far along its chain); a chain's steps fold open under it, numbered, one line each (no map buttons: "thousands of
-- show on map icons"). Right: the picked quest or step, its card: status, objective, where it starts, where it is
-- handed in, rewards, who has it, and one Show on map (the map in the book under it; Part of the game: the map
-- window's own map, U313). It opens at your next step. ‹ Back returns to the page it came from.
local _, ns = ...
local L = ns.L
local UI, Theme = ns.UI, ns.Theme
local OA = ns.OtherAddons
local DP = {}
ns.DungeonPage = DP

local PIC_H, FOOT_H, READY_H, RING, TOP = 150, 34, 36, 22, 40
-- Its entrance, from our data (the owner, 10 Nov 2026: "if we have a waypoint to the quests, let's have a waypoint to the
-- dungeons"), as a quest start for the pin; nil for a raid.
function DP.Entrance(key)
  local e, d = ns.DUNGEON_ENTRANCES[ns.BaseKey(key)], ns.Dungeon(key)
  return e and { by = d and d[2] or key, zone = e.zone, map = e.map, x = e.x, y = e.y } or nil
end
-- The headings: the kind, its words, its picture (an hourglass of the game's, a scroll, the map's dungeon door).
DP.GROUPS = {
  { "earlier", "DQ_EARLIER_HEAD", "|TInterface\\Icons\\INV_Misc_PocketWatch_01:16:16|t" },
  { "pick", "DQ_PICK_HEAD", "|TInterface\\Icons\\INV_Scroll_03:16:16|t" },
  { "inside", "DQ_INSIDE_HEAD", "|A:Dungeon:16:16|a" },
}
local READY_TEX = "Interface\\RaidFrame\\ReadyCheck-Ready"
local CLASS_ICON = "|TInterface\\Icons\\INV_Misc_Book_09:16:16|t" -- (a tome, as class trainers give)
-- A reward's name in its quality's colour where that reads on every page (rare and up); the others in ink.
local QUALITY = { [3] = "0070DD", [4] = "A335EE", [5] = "FF8000" }
DP.QUALITY = QUALITY

-- Each Adventurer's step on q's chain (U266): the first step they have not done, once they have started it (a step done
-- or in their log), you too. { [k] = { names } }, and who is on the quest or its chain.
local function onSteps(f, q)
  local QL, at, who, me = ns.QuestLists, {}, {}, ns.Me()
  for name in pairs(f.members) do
    -- (Not the Fallen: their journey ended, as on the Quests page; the release review of 20 Nov 2026.)
    local h = (name == me or not ns.Challenges:Fallen(f, name)) and f.heroes and f.heroes[name]
    if h then
      local started, first = false, nil
      for k, x in ipairs(q.steps or {}) do
        local st = x.id and QL.StatusOf(h, x.id) or "no"
        if st ~= "no" then started = true end
        if not first and st ~= "done" then first = k end
      end
      if started and first then at[first] = at[first] or {}; table.insert(at[first], name) end
      if (started and first) or QL.StatusOf(h, q.id) == "log" then who[#who + 1] = name end
    end
  end
  for _, list in pairs(at) do table.sort(list, ns.Quests.MeFirst) end
  table.sort(who, ns.Quests.MeFirst)
  return at, who
end

-- The first step of q not done, or nil.
local function nextStep(q)
  for k, x in ipairs(q.steps or {}) do if x.status ~= "done" then return k end end
  return nil
end

-- Opens the page at a dungeon or raid; Back returns to the page shown before (kept as it was). id: a quest whose card
-- opens on the Quests tab (the dungeon quest log's rows, U213), at its next step; k: that step (Back to the quest).
function DP:Open(key, id, k)
  local W = ns.Window
  -- (Journey Admin's rows open it too while a fellowship is being founded: there is no page yet.)
  if not ns.Dungeon(key) or not ns.Fellowship:Current() then return end
  -- (Drawn where it is: in the book, or in a game window that holds the Dungeon page; any other opens the book.)
  local shown = W:IsOpen() or (W.hosted ~= nil and W.hosted.pages.dungeon == true)
  local from = shown and W.current or nil
  if from and from ~= "dungeon" then W.dungeonBack = from end
  W.dungeon = key
  local pf = W.pageFrames and W.pageFrames.dungeon
  if pf then
    pf.who = nil
    pf.opened = id and { [id] = true } or {} -- (its rows folded each time, U185; the quest it opens at open)
    pf.tab = id and "quests" or "dungeon"
    pf.pick = id and { id = id, k = k, auto = k == nil } or nil
    UI.ScrollsToTop(pf)
  end
  if shown then
    W.page = "dungeon"
    W:Refresh()
    if from ~= "dungeon" then W:TurnPage(from) end
  else
    W:Open("dungeon")
  end
end

function DP:Back() ns.Window:ShowPage(ns.Window.dungeonBack or "chapter") end

-- Every dungeon of the journey once, in its order (a bridge shown early stays in its own chapter): { key, d, n, role }.
function DP.List(f)
  local J, list, seen = ns.Journey, {}, {}
  for n = 1, #f.journey.chapters do
    for _, x in ipairs(J:ChapterList(f, n)) do
      if not x.early and not seen[x.key] then
        seen[x.key] = true
        list[#list + 1] = { key = x.key, d = x.d, n = n, role = x.role }
      end
    end
  end
  return list
end

-- Where the dungeon is in the journey: { key, d, n (chapter), role }, or nil (a raid, or a dungeon outside it).
function DP.Placed(f, key)
  for _, x in ipairs(DP.List(f)) do
    if x.key == key then return x end
  end
  return nil
end

-- A later dungeon (U137): of a chapter after yours, and not one of the next chapter's you may run now.
function DP.Later(f, x)
  local J = ns.Journey
  local cur = J:CurrentIndex(f)
  if not x or x.n <= cur then return false end
  for _, b in ipairs(J:EarlyBridges(f, cur)) do if b.key == x.key then return false end end
  return true
end

function DP.Titles(ctx)
  local key, f = ns.Window.dungeon, ctx.f
  local d = key and ns.Dungeon(key)
  if not d then return L.NAV_QUESTS, "" end
  local raid = ns.Raid(ns.BaseKey(key))
  if raid then return d[2], L.DG_RAID_SUB:format(raid[4], raid[3]) end
  local J = ns.Journey
  local x = f and DP.Placed(f, key)
  local levels = L.CH_LEVELS:format(d[3], d[4])
  if not x then return d[2], levels end
  -- (A dungeon of the next chapter is mandatory in its own: "From the next chapter" is said only from the chapter before.)
  local role = x.role == "o" and L.ROLE_OPTIONAL or L.ROLE_MANDATORY
  local color = J.ROLE_COLOR[x.role == "o" and "o" or "m"][1]
  local head = ("|cff%s%s|r  ·  %s"):format(Theme:HexFor(color), role, L.CHAPTER_ROMAN:format(J.Roman(x.n)))
  -- (A chapter the rule hides: not its levels, as on the Dungeons page; the release review of 10 Nov 2026.)
  if x.n > J:MaxView(f, ctx.me or ns.Me()) then return d[2], head end
  return d[2], head .. "  ·  " .. levels
end

-- Whether quest id's row is open on page: page.opened[id] (true or false, a click's).
function DP.IsOpen(page, id) return page.opened[id] == true end

-- A theme colour as hex, for a colour code inside a line of text.
local function hexOf(role)
  local r, g, b = Theme:RGBA(role)
  return ("%02X%02X%02X"):format(r * 255, g * 255, b * 255)
end

-- The steps' names told apart where the game gives two the same name ("Explosive Consultation" twice, "The True
-- Masters" six times: the check of 29 Nov 2026, shots 74, 75 and 101): from the second on, "(part 2)" and so on.
-- names: the steps' names in order; returns them so.
function DP.Parts(names)
  local seen, out = {}, {}
  for i, n in ipairs(names) do
    seen[n] = (seen[n] or 0) + 1
    out[i] = seen[n] > 1 and L.DQ_PART:format(n, seen[n]) or n
  end
  return out
end
-- A chain's steps' names (DP.Parts).
local function stepNames(q)
  local names = {}
  for k, x in ipairs(q.steps or {}) do names[k] = x.name end
  return DP.Parts(names)
end

-- A step of a chain in one line: its status icon, number, name and level; done grey, the next gold (U125).
local function stepLine(QL, k, x, nextK, name)
  name = name or x.name
  local line = x.lvl and L.DQ_STEP_LVL:format(k, name, x.lvl) or L.DQ_STEP:format(k, name)
  local color = k == nextK and Theme:HexFor(Theme.FIXED.amberText) or hexOf(x.status == "done" and "ink2" or "ink")
  return ("|T%s:14:14|t |cff%s%s|r"):format((QL.STATUS[x.status] or QL.STATUS.no)[1], color, line)
end

-- Its level only while the quest is not open to lvl yet (U292, the owner, 21 Nov 2026: "Level 18, open from 13" on every
-- row): "Opens at level 24", the level it can be taken from (a quest that starts inside: its level, as it is taken in
-- the run). A chain's step has only its own quest level, not the one it opens at: nothing (its card said "Opens at
-- level 33" under a chain that opens at 30, #32 of the check of 26 Nov 2026). In red: you cannot start it yet (the
-- owner, 27 Nov 2026; DP.Locked, also for the dungeon quest log's row.at), behind the lock (UI.Warn: on the paper the red
-- alone read as ink, the check of 29 Nov 2026, shot 97).
function DP.Locked(text) return UI.Warn(text, ns.MARKS.locked) end
local function levelText(st, inside, lvl)
  local at = inside and st.lvl or st.min
  if not at or (lvl and lvl >= at) then return nil end
  return DP.Locked(L.DQ_OPENS_AT:format(at))
end

-- Your status in words, or the chosen Adventurer's; nil when it has none (U292: "Not yet" is never said).
local function statusText(QL, q, who, me)
  if (QL.STATUS[q.status] or QL.STATUS.no) == QL.STATUS.no then return nil end
  return QL.StatusText(q.status, who ~= me and q.status == "log" and L.DQ_IN_LOG_OF:format(ns.Short(who)) or nil)
end

-- The parts that are there, joined: "In your log  ·  Opens at level 24" (nil parts left out).
local function join(...)
  local out = {}
  for i = 1, select("#", ...) do local x = select(i, ...); if x and x ~= "" then out[#out + 1] = x end end
  return table.concat(out, "  ·  ")
end
DP.Join = join

-- The next quest of a dungeon (U292): a gold dot in place of the grey one; done and in-your-log rows keep their own.
DP.NEXT_ICON = "Interface\\COMMON\\Indicator-Yellow"
DP.RUN_ICON = "Interface\\Icons\\INV_Misc_Map_01" -- (The run, U369: a route, not a quest status)
function DP.MarkNext(icon, status)
  if status == "done" or status == "log" then return end
  icon.next = true -- (DP.FillQuest clears it; the self-test reads it)
  if not icon:SetTexture(DP.NEXT_ICON) then icon:SetTexture(ns.QuestLists.STATUS.no[1]) end
end

-- The picked one's background, and the pointer's.
local function selectable(fr, h)
  fr.hl = fr:CreateTexture(nil, "HIGHLIGHT")
  fr.hl:SetColorTexture(1, 0.9, 0.6, 0.12)
  fr.sel = fr:CreateTexture(nil, "BACKGROUND", nil, 1)
  fr.sel:SetColorTexture(0.72, 0.53, 0.18, 0.22)
  for _, t in ipairs({ fr.hl, fr.sel }) do
    t:SetPoint("TOPLEFT", -4, 3); t:SetPoint("RIGHT", 4, 0); t:SetHeight(h)
  end
  fr.sel:Hide()
end

-- A step of a chain under its quest's row: one line, who is on it at its right (U266); a click picks it.
local function stepRow(p, width)
  local s = CreateFrame("Button", nil, p)
  s:SetSize(width, 18)
  selectable(s, 22)
  s.faces = UI.Faces(s, 14)
  s.faces:SetPoint("RIGHT", -1, 0)
  s.text = UI.Text(s, 12, "ink2")
  s.text:SetPoint("LEFT"); s.text:SetWordWrap(false)
  s:SetScript("OnClick", function() p.page.onStep(p, s.k) end)
  return s
end

-- A quest's row, on the Dungeon page's Quests tab and in the dungeon quest log (U258), filled by DP.FillQuest; page
-- holds what its rows share: onPick(row) and onStep(row, k) for the clicks, pick ({ id, k }: the one picked), opened
-- (the chains folded open), fold (false: never opens; the log, whose click opens the Dungeon page).
function DP.QuestRow(parent, width, page)
  local p = CreateFrame("Button", nil, parent)
  p:SetWidth(width)
  p.page = page
  p:SetScript("OnClick", function() page.onPick(p) end)
  selectable(p, 24)
  -- Its status first (U125): done, in your log, not yet. A size up (U258, the owner: "very small and hard to read").
  p.icon = p:CreateTexture(nil, "ARTWORK")
  p.icon:SetSize(16, 16); p.icon:SetPoint("TOPLEFT", 0, -1)
  p.title = UI.WrapText(p, 14, "ink", width - 46, "title")
  p.title:SetPoint("TOPLEFT", 22, 0)
  -- Its status, level and how far along its chain (U185).
  p.where = UI.WrapText(p, 12, "ink2", width - 46)
  p.where:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -2)
  p.steps = UI.Pool(function() return stepRow(p, width - 22) end)
  p.fold = p:CreateTexture(nil, "ARTWORK")
  p.fold:SetSize(18, 18); p.fold:SetPoint("TOPRIGHT", 0, 1) -- (at 14 a tiny red square: the check of 29 Nov 2026, shot 74)
  -- The other Adventurers with it in their log (U266), as on the Together tab.
  p.faces = UI.Faces(p, 16)
  p.faces:SetPoint("TOPRIGHT", -20, 0)
  p.w = width
  return p
end

-- Fills a quest row (DP.QuestRow) with quest q (QL:Groups) and rowWho's status; inside: it starts in the dungeon (its
-- level alone); lead: a part before the rest (a class quest's class); last: one after it (the log's "Ready for the
-- run"); at: the level it opens at, from the log (its row.at), in place of its own. Opened (a chain), its steps under
-- it. Returns its height.
function DP.FillQuest(p, q, rowWho, inside, lead, last, at)
  local QL, me, f, page = ns.QuestLists, ns.Me(), ns.Fellowship:Current(), p.page
  p.id, p.qname, p.q, p.lead = q.id, q.name, q, lead
  p.icon:SetTexture((QL.STATUS[q.status] or QL.STATUS.no)[1])
  p.icon.next = nil
  -- Faces: who else has it (U266); the title makes room for them.
  local faces = {}
  for _, n in ipairs(f and q.others or {}) do faces[#faces + 1] = ns.Quests:Face(f, n, q.start.zone) end
  local fw = p.faces:Set(faces)
  p.title:SetWidth(p.w - 46 - (fw > 0 and fw + 6 or 0))
  local all = q.steps or {}
  local nextK = nextStep(q)
  local canOpen = page.fold ~= false and #all > 0
  local open = canOpen and DP.IsOpen(page, q.id)
  p.title:SetText(q.name)
  local lvl = f and ns.Hero:Level(f, rowWho) or UnitLevel("player")
  -- (A chain of one quest says nothing until it is done: "Step 1 of 1" read as noise, the check of 12 Nov 2026.)
  local chain = #all > 1 and (nextK and L.DG_STEP_OF:format(nextK, #all) or L.DG_STEPS_DONE:format(#all))
    or (#all == 1 and not nextK and L.DG_STEP_1_DONE or nil)
  p.where:SetText(join(lead, statusText(QL, q, rowWho, me), at and DP.Locked(L.DQ_OPENS_AT:format(at)) or levelText(q.start, inside, lvl),
    chain, last))
  -- (Nothing to say: the name alone, U292. The game gives nil for no text: the check of 21 Nov 2026 17:39.)
  local said = p.where:GetText()
  local whereH = said and said ~= "" and p.where:GetStringHeight() + 4 or 0
  p.where:SetShown(whereH > 0)
  p.fold:SetShown(canOpen)
  UI.SetFold(p.fold, open)
  local pick = page.pick
  local h = p.title:GetStringHeight() + whereH
  p.hl:SetHeight(h + 6); p.sel:SetHeight(h + 6)
  p.sel:SetShown(pick ~= nil and pick.id == q.id and pick.k == nil)
  local n = 0
  if open then
    local stepsAt = f and onSteps(f, q) or {}
    local names = stepNames(q)
    for k, x in ipairs(all) do
      local s = p.steps:Get(k)
      if not s then break end
      n = k
      s.k = k
      local sf = {}
      for _, name in ipairs(stepsAt[k] or {}) do sf[#sf + 1] = ns.Quests:Face(f, name, x.start.zone) end
      local sw = s.faces:Set(sf)
      s.text:SetWidth(s:GetWidth() - (sw > 0 and sw + 6 or 0))
      s.text:SetText(stepLine(QL, k, x, nextK, names[k]))
      s.sel:SetShown(pick ~= nil and pick.id == q.id and pick.k == k)
      s:ClearAllPoints(); s:SetPoint("TOPLEFT", 22, -(h + 4))
      s:Show()
      h = h + 4 + 18
    end
  end
  p.steps:HideFrom(n + 1)
  h = math.max(h, 24)
  p:SetHeight(h)
  return h
end

local function readyRow(pf, R, width)
  local W = ns.Window
  local r = CreateFrame("Button", nil, R)
  r:SetSize(width, READY_H)
  r.sel = r:CreateTexture(nil, "BACKGROUND", nil, 1)
  r.sel:SetAllPoints(); r.sel:SetColorTexture(0.72, 0.53, 0.18, 0.22)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(); hl:SetColorTexture(1, 0.9, 0.6, 0.12)
  r.ring = UI.DotRing(r, 22, 12, 3)
  r.ring:SetPoint("LEFT", 8, 0) -- (no tick on it: its line says Ready with its tick, the check of 29 Nov 2026, shot 82)
  r.line = UI.Text(r, 12, "ink")
  r.line:SetPoint("TOPLEFT", 40, -4); r.line:SetWordWrap(false)
  r.sub = UI.Text(r, 11, "ink2")
  r.sub:SetPoint("TOPLEFT", r.line, "BOTTOMLEFT", 0, -2); r.sub:SetWordWrap(false)
  r.remind = UI.TextButton(r, L.REMIND, function()
    if r.name and DP.key then ns.Ready:Remind(r.name, DP.key); W:Refresh() end
  end, "plain", 11)
  r.remind:SetPoint("RIGHT", -2, 0)
  UI.Tooltip(r.remind, L.REMIND_TIP)
  -- Their quests with their status, on the Quests tab.
  r:SetScript("OnClick", function()
    pf.who = r.name ~= ns.Me() and r.name or nil
    pf.tab, pf.pick = "quests", nil
    W:Refresh()
  end)
  return r
end

-- The card's place on the map (its marks and zone): where the quest's chain and the picked starts (QuestLists:Marks,
-- k: that step glowing), and where the picked is handed in, unnumbered.
local function cardMap(q, k, it)
  local QL = ns.QuestLists
  local st = it.start or {}
  local list = QL:Marks(q, k)
  if st.hmap and st.hx and st.hy then
    local item = { name = it.name, status = it.status, hand = true }
    local near
    for _, m in ipairs(list) do
      if m.map == st.hmap and math.abs(m.st.x - st.hx) < 1 and math.abs(m.st.y - st.hy) < 1 then near = m end
    end
    if near then table.insert(near.items, item)
    else list[#list + 1] = { st = { by = st.hand, x = st.hx, y = st.hy }, map = st.hmap, items = { item }, done = it.status == "done" } end
  end
  local at = list[list.focus or 1]
  return st, list, at and at.map or QL:MapOf(st), at
end
DP.CardMap = cardMap

-- Show on map, where the book draws no map for the card: the game's map with our marks (in Part of the game the map
-- window's own, U313).
local function showOnMap(q, k, it)
  local st, list = cardMap(q, k, it)
  ns.QuestLists:Pin(st, q.name, list)
end

local CARD_PARTS = { "DQ_CARD_OBJ", "DQ_CARD_START", "DQ_CARD_HAND", "DQ_CARD_REWARDS", "DQ_CARD_WHO" }

local function buildCard(pf, width)
  pf.cscroll = UI.Scroll(pf.right)
  pf.cscroll:SetAllPoints()
  local C = pf.cscroll.child
  local c = { heads = {}, texts = {} }
  c.name = UI.WrapText(C, 18, "ink", width, "title")
  c.line = UI.WrapText(C, 12, "ink2", width)
  for i, key in ipairs(CARD_PARTS) do
    c.heads[i] = UI.SectionHeader(C, width)
    c.heads[i]:SetText(L[key])
    c.texts[i] = UI.WrapText(C, 13, "ink", width)
  end
  c.items = UI.Pool(function()
    local r = CreateFrame("Frame", nil, C)
    r:SetSize(width, 22)
    r:EnableMouse(true)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT")
    r.name = UI.Text(r, 13, "ink")
    r.name:SetPoint("LEFT", 26, 0); r.name:SetWidth(width - 30); r.name:SetWordWrap(false)
    r:SetScript("OnEnter", function()
      if not (r.id and GameTooltip.SetItemByID) then return end
      GameTooltip:SetOwner(r, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(r.id); GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
  end)
  c.faces = UI.Faces(C, 18)
  -- An attunement's Track (U374, §4.6): pins its next step first on the tracker; again: Stop tracking.
  c.track = UI.TextButton(C, L.ATT_TRACK, function() if c.q and c.q.att then ns.QuestLists:Track(c.q.att.key) end end, "primary", 12)
  UI.Tooltip(c.track, L.ATT_TRACK_TIP)
  c.map = UI.TextButton(C, L.DG_WAYPOINT, function() if c.q then showOnMap(c.q, c.k, c.it) end end, "primary", 12)
  UI.Tooltip(c.map, L.DQ_CARD_MAP_TIP)
  -- The run's card (U369): the answer, a numbered stop each, one Show on map with every stop.
  c.runStops = UI.Pool(function() return UI.WrapText(C, 13, "ink", width) end)
  c.runMap = UI.TextButton(C, L.DG_WAYPOINT, function()
    if c.runMarks then ns.QuestLists:Pin({}, c.runMarks.title, c.runMarks) end
  end, "primary", 12)
  UI.Tooltip(c.runMap, L.DG_RUN_MAP_TIP)
  pf.card = c
end

-- The run's card (U369, SPEC §4.5b): the answer first, then the stops, each "1. Stormwind City" with a line per giver.
local function fillRun(pf, run)
  local QL, c = ns.QuestLists, pf.card
  local s = UI.Stack(pf.cscroll.child)
  c.name:SetText(L.DG_RUN)
  s:Place(c.name, c.name:GetStringHeight(), 4)
  local answer
  if run.mode == "hand" then
    answer = run.hand == 1 and L.DG_RUN_HAND_1 or #run.stops == 1 and L.DG_RUN_HAND_ONE:format(run.hand)
      or L.DG_RUN_HAND:format(run.hand, #run.stops)
  elseif run.late then
    answer = run.total - run.fit > 1 and L.DG_RUN_SOME_N:format(run.fit, run.total, run.total - run.fit, run.late.at)
      or L.DG_RUN_SOME:format(run.fit, run.total, run.late.name, run.late.at)
  else
    answer = run.total == 1 and L.DG_RUN_ALL_1:format(run.level) or L.DG_RUN_ALL:format(run.total, run.level)
  end
  if run.mode == "before" and #run.unknown > 0 then
    answer = answer .. " " .. (#run.unknown == 1 and L.DG_RUN_UNKNOWN_1 or L.DG_RUN_UNKNOWN):format(table.concat(run.unknown, ", "))
  end
  -- (Ready only with a quest that fits: none fits, and nothing is ready, the release review of 6 Dec 2026.)
  if run.mode == "before" and run.fit > 0 and QL.RunAhead(run) == 0 and #run.unknown == 0 then
    answer = answer .. " " .. L.DG_RUN_READY
  end
  c.line:SetText(answer)
  c.line:Show()
  s:Place(c.line, c.line:GetStringHeight(), 6)
  local gold, list = hexOf("goldText"), {}
  for i, st in ipairs(run.stops) do
    local t = c.runStops:Get(i)
    if not t then break end
    local lines = { ("|cff%s%d.|r  %s"):format(gold, i, st.zone) }
    for _, gv in ipairs(st.givers) do lines[#lines + 1] = L.DG_RUN_GIVER:format(gv.by, table.concat(gv.acts, ", ")) end
    for _, x in ipairs(st.lines) do lines[#lines + 1] = x end
    t:SetText(table.concat(lines, "\n"))
    s:Skip(4)
    s:Place(t, t:GetStringHeight(), 4)
    -- (Each stop numbered on the map as in the list; a stop with no known spot has no mark.)
    list[i] = { start = st.st or {}, name = st.zone }
  end
  c.runStops:HideFrom(#run.stops + 1)
  c.runMarks = QL:ToastMap(list, L.DG_RUN)
  c.runMap:SetShown(c.runMarks ~= nil)
  if c.runMarks then
    c.runMap:SetLabel(#run.stops > 1 and L.DG_RUN_MAP_N:format(#run.stops) or L.DG_WAYPOINT)
    s:Skip(8); s:Place(c.runMap, c.runMap:GetHeight(), 8)
  end
  pf.cscroll:SetContentHeight(s.y + 8)
end

-- The picked quest (k: its chain's step k) on the right page: its status, objective, where it starts and is handed in,
-- rewards, who has it, and Show on map with the map in the book under it.
local function fillCard(pf, f, q, k, who, inside)
  local QL, me, c = ns.QuestLists, ns.Me(), pf.card
  local s = UI.Stack(pf.cscroll.child)
  -- (An attunement's row has no start of its own: its card is its next step's, the last once all are done; U374.)
  if q.att and not k and #q.steps > 0 then k = nextStep(q) or #q.steps end
  local x = k and q.steps and q.steps[k]
  local it = x or q
  local st = it.start or {}
  c.q, c.k, c.it = q, k, it
  c.name:SetText(x and stepNames(q)[k] or it.name)
  s:Place(c.name, c.name:GetStringHeight(), 4)
  local lvl = ns.Hero:Level(f, who)
  local steps = q.steps and #q.steps or 0
  -- (No "Step 1 of 1": a chain of one quest, as its row in the list, #31 of the check of 26 Nov 2026.)
  c.line:SetText(join(x and steps > 1 and L.DG_STEP_OF:format(k, steps) or nil, statusText(QL, it, who, me),
    levelText(st, not x and inside, lvl)))
  local said = c.line:GetText()
  c.line:SetShown(said ~= nil and said ~= "")
  if c.line:IsShown() then s:Place(c.line, c.line:GetStringHeight(), 2) end
  -- Who has it: on this step (a step's), else on the quest or its chain.
  local at, onIt = onSteps(f, q)
  local names = x and (at[k] or {}) or onIt
  -- The map in the book first, under the name: in sight with the click on a quest, nothing to press (the owner,
  -- 30 Nov 2026: "That should be on by default so you see it immediately", as the Quests page's). Not made in combat
  -- (CLAUDE.md): Show on map stands in until the fight ends and the page is drawn again.
  local _, list, map, focus = cardMap(q, k, it)
  local can, mh = #list > 0 or QL:CanPin(st), 0
  if can and not c.mapCard and ns.BookMap.Art(map) then
    if not ns.Combat:InCombat() then c.mapCard = ns.BookMap.New(pf.cscroll.child, c.name:GetWidth())
    elseif not c.mapWaits then c.mapWaits = true; ns.Combat:AfterCombat(function() c.mapWaits = nil; ns.Window:Refresh() end) end
  end
  if can and c.mapCard then
    mh = c.mapCard:Fill({ map = map, title = q.name, marks = list, who = names,
      open = function() QL:Pin(st, q.name, list) end, target = focus and { st = focus.st, map = focus.map } or nil })
    if mh > 0 then s:Skip(6); s:Place(c.mapCard, mh, 4) end
  end
  if c.mapCard and mh == 0 then c.mapCard:Hide() end
  local rewards = {}
  if st.xp then rewards[#rewards + 1] = L.DQ_CARD_XP:format(st.xp) end
  if st.rwc and st.rw and #st.rw > 1 then rewards[#rewards + 1] = L.DQ_CARD_CHOOSE end
  local said2 = {}
  for _, n in ipairs(names) do
    -- (U370: each one's count where the quest counts something, "Pata 3/10"; an older addon's too, as it sends h/g.)
    local label, h = n == me and L.YOU_LABEL or ns.Short(n), f.heroes and f.heroes[n]
    local lq = h and h.quests and it.id and h.quests[it.id]
    said2[#said2 + 1] = lq and (lq.g or 1) > 1 and L.Q_OBJ:format(label, lq.h or 0, lq.g) or label
  end
  local texts = { st.obj, QL.WhereText(st), st.hand and QL.HandText(st), table.concat(rewards, "  ·  "), table.concat(said2, ", ") }
  local items = (st.rw and #st.rw > 0) and st.rw or {}
  local nItems = 0
  for i = 1, #CARD_PARTS do
    local t = texts[i]
    local on = (t ~= nil and t ~= "") or (i == 4 and #items > 0)
    c.heads[i]:SetShown(on); c.texts[i]:SetShown(on and t ~= nil and t ~= "")
    if on then
      s:Skip(4)
      s:Place(c.heads[i], 29, 2)
      if i == 5 then
        local fl = {}
        for _, n in ipairs(names) do fl[#fl + 1] = ns.Quests:Face(f, n, st.zone) end
        local fw = c.faces:Set(fl)
        c.texts[i]:SetWidth(c.name:GetWidth() - fw - 6)
        c.texts[i]:SetText(t)
        -- (The names beside the faces, from their top: a long list wraps under them, not over the next part.)
        c.texts[i]:ClearAllPoints(); c.texts[i]:SetPoint("TOPLEFT", c.faces, "TOPRIGHT", 6, -3)
        s:Place(c.faces, math.max(18, c.texts[i]:GetStringHeight() + 3), 4)
      elseif c.texts[i]:IsShown() then
        c.texts[i]:SetText(t)
        s:Place(c.texts[i], c.texts[i]:GetStringHeight(), 4)
      end
      if i == 4 then
        for j, rw in ipairs(items) do
          local r = c.items:Get(j)
          if not r then break end
          nItems = j
          r.id = rw[1]
          local icon = ns.Hero.ItemIcon(rw[1])
          r.icon:SetShown(icon ~= nil)
          if icon then r.icon:SetTexture(icon) end
          local hex = QUALITY[rw[3]]
          r.name:SetText(hex and ("|cff%s%s|r"):format(hex, rw[2]) or rw[2])
          s:Place(r, 22, 2)
        end
      end
    end
  end
  c.items:HideFrom(nItems + 1)
  c.faces:SetShown(c.heads[5]:IsShown())
  -- Track: your attunement or key with steps not finished yet (QL:TrackLabel).
  local track = QL:TrackLabel(f, q.att, who)
  c.track:SetShown(track ~= nil)
  if track then
    c.track:SetLabel(track)
    s:Skip(8); s:Place(c.track, c.track:GetHeight(), 4)
  end
  -- Show on map where the book has no map for it (no art for the zone in this game, or in combat till it ends).
  c.map:SetShown(can and mh == 0)
  if c.map:IsShown() then s:Skip(8); s:Place(c.map, c.map:GetHeight(), 8) end
  pf.cscroll:SetContentHeight(s.y + 8)
end

local function build(pf)
  local W = ns.Window
  local width = W.PAGE_W - 8
  pf.tab = "dungeon"
  pf.opened = {}
  -- Left page: Back and the tabs, then the tab's part; Find group at the foot of The dungeon.
  -- (In ink at 15, beside the tabs' words: at 13 in the links' ink it was the smallest, faintest word on the sheet, the
  -- check of 29 Nov 2026, shots 73, 77 and 220.)
  pf.back = UI.TextButton(pf.left, L.DG_BACK, function() DP:Back() end, "link", 15)
  Theme:TextColor(pf.back.text, "ink")
  pf.back:SetPoint("TOPLEFT", 0, -8)
  local bw = math.ceil(pf.back:GetWidth()) + 12
  pf.tabs = UI.Tabs(pf.left, { { L.DG_TAB_DUNGEON, "dungeon", "dungeons" }, { L.NAV_QUESTS, "quests", "quests" } },
    function() return pf.tab end, function(v) pf.tab = v; W:Refresh() end, width - bw)
  pf.tabs:SetPoint("TOPLEFT", bw, 0)
  pf.lscroll = UI.Scroll(pf.left)
  pf.lscroll:SetPoint("TOPLEFT", 0, -TOP); pf.lscroll:SetPoint("BOTTOMRIGHT", 0, FOOT_H + 6)
  local Lc = pf.lscroll.child
  pf.pic = CreateFrame("Frame", nil, Lc)
  pf.pic:SetSize(width, PIC_H)
  pf.pic.tex = pf.pic:CreateTexture(nil, "ARTWORK")
  UI.FramePicture(pf.pic, pf.pic.tex)
  pf.story = UI.WrapText(Lc, 13, "ink", width, "book")
  pf.more = UI.TextButton(Lc, "", function() if DP.key then OA:Lore(DP.key) end end, "link", 12)
  pf.bossHead = UI.SectionHeader(Lc, width)
  pf.bossHead:SetText(L.DG_BOSSES)
  pf.bosses = UI.Pool(function()
    local b = CreateFrame("Frame", nil, Lc)
    b:SetSize(width, 18)
    b.mark = UI.Mark(b, 12)
    b.mark:SetPoint("LEFT", 2, 0)
    b.name = UI.Text(b, 12, "ink")
    b.name:SetPoint("LEFT", 20, 0); b.name:SetWidth(width - 110); b.name:SetWordWrap(false)
    b.n = UI.Text(b, 11, "ink2", "body", "RIGHT")
    b.n:SetPoint("RIGHT", -2, 0)
    return b
  end)
  pf.bossNone = UI.WrapText(Lc, 12, "ink2", width)
  pf.bossNone:SetText(L.DG_BOSSES_NONE)
  pf.clearHead = UI.SectionHeader(Lc, width)
  pf.clearHead:SetText(L.DG_CLEARED)
  pf.cleared = UI.WrapText(Lc, 12, "ink2", width)
  pf.group = UI.TextButton(pf.left, L.FIND_GROUP, function()
    local f, key = ns.Fellowship:Current(), DP.key
    if not (f and key) then return end
    if ns.Raid(ns.BaseKey(key)) then ns.Endgame:FindGroup(f, key) else ns.Together:FindGroup(f, key) end
  end, "primary", 12)
  pf.group:SetPoint("BOTTOMLEFT", 0, 2)
  pf.way = UI.TextButton(pf.left, L.DG_WAYPOINT, function()
    local st = DP.key and DP.Entrance(DP.key)
    if st then ns.QuestLists:Pin(st) end
  end, "plain", 12)
  UI.Tooltip(pf.way, function() return pf.wayTip end)

  -- Right page of The dungeon: the room for its quests (or when a later dungeon comes), who is ready.
  pf.rscroll = UI.Scroll(pf.right)
  -- A page that ends early ends in its sketch (the owner's style guide pick, 28 Nov 2026 evening; shot 219: in the map
  -- window the right half stayed bare).
  pf.art = UI.PageArt(pf.rscroll, "Quest")
  pf.rscroll:SetAllPoints()
  local R = pf.rscroll.child
  pf.later = UI.WrapText(R, 14, "ink", width, "book")
  pf.room = CreateFrame("Frame", nil, R)
  pf.room:SetSize(width, 20)
  pf.room.text = UI.WrapText(pf.room, 14, "ink", width, "title")
  pf.room.text:SetPoint("TOPLEFT")
  UI.Tooltip(pf.room, function() return pf.room.tip end)
  pf.roomAll = UI.LabeledCheck(R, width, L.ROOM_EVERYONE, L.ROOM_EVERYONE_TIP,
    function() return pf.everyone end, function(v) pf.everyone = v; W:Refresh() end)
  pf.roomHeroes = UI.WrapText(R, 12, "ink2", width)
  pf.readyHead = UI.SectionHeader(R, width)
  pf.readyHead:SetText(L.RD_HEAD)
  pf.pickLine = UI.WrapText(R, 12, "ink", width) -- only quests to pick up are left (U177)
  -- Folded (U126): a ring for each Adventurer, you first, "2 of 4 ready" and Show who.
  pf.rings = CreateFrame("Frame", nil, R)
  pf.rings:SetSize(width, RING + 4)
  -- Made out of combat like every row (UI.Pool; the review of 9 Nov 2026).
  pf.rings.pool = UI.Pool(function(i)
    local g = UI.DotRing(pf.rings, RING, 12, 3)
    g.check = g:CreateTexture(nil, "OVERLAY")
    g.check:SetSize(12, 12); g.check:SetPoint("CENTER"); g.check:SetTexture(READY_TEX)
    g:SetPoint("LEFT", (i - 1) * (RING + 6), 0)
    UI.Tooltip(g, function() return g.tip end)
    return g
  end)
  pf.rings.items = pf.rings.pool.items
  pf.rings.n = UI.Text(pf.rings, 12, "ink", "body")
  pf.showWho = UI.TextButton(pf.rings, "", function() pf.whoOpen = not pf.whoOpen; W:Refresh() end, "link", 12)
  pf.showWho:SetPoint("RIGHT", -2, 0)
  pf.readyRows = UI.Pool(function() return readyRow(pf, R, width) end)

  -- Quests: the list on the left, the card on the right.
  pf.qscroll = UI.Scroll(pf.left)
  pf.qscroll:SetPoint("TOPLEFT", 0, -TOP); pf.qscroll:SetPoint("BOTTOMRIGHT")
  local Q = pf.qscroll.child
  -- Another Adventurer's statuses (Who is ready): a click shows yours again.
  pf.whoNote = UI.TextButton(Q, "", function() pf.who = nil; W:Refresh() end, "link", 12)
  pf.secs = {}
  for i = 1, #DP.GROUPS do pf.secs[i] = UI.SectionHeader(Q, width) end
  -- Its attunements and keys first (U374): "Attunement" with the raid's icon, "Key" with the key's.
  pf.attHead = UI.SectionHeader(Q, width)
  -- Class quests (the owner, 14 Nov 2026): yours, and the other Adventurers' classes' with the tick.
  pf.classHead = UI.SectionHeader(Q, width)
  pf.classAll = UI.LabeledCheck(Q, width, L.DQ_CLASS_ALL, L.DQ_CLASS_ALL_TIP,
    function() return pf.classOthers end, function(v) pf.classOthers = v; W:Refresh() end)
  -- A click on a row picks it and opens its chain (or folds it, picked already); a step picks the step.
  function pf.onPick(p)
    local cur = pf.pick
    if cur and cur.id == p.id and cur.k == nil then pf.opened[p.id] = not DP.IsOpen(pf, p.id) or nil
    else pf.opened[p.id] = true end
    pf.pick = { id = p.id }
    W:Refresh()
  end
  function pf.onStep(p, k) pf.pick = { id = p.id, k = k }; W:Refresh() end
  pf.quests = UI.Pool(function() return DP.QuestRow(Q, width, pf) end)
  pf.none = UI.SketchLine(Q, width, "EmptySince")
  buildCard(pf, width)
end

-- Left page: picture, story, bosses, who cleared it, and the foot.
local function refreshLeft(pf, f, key, ctx)
  local J, Cl = ns.Journey, ns.Clears
  local width = ns.Window.PAGE_W - 8
  local s = UI.Stack(pf.lscroll.child)
  local ok, default = ns.SetDungeonArt(pf.pic.tex, key, width - 2 * UI.PIC_INSET, PIC_H - 2 * UI.PIC_INSET)
  if default or not ok then
    ns.Pages:SetChapterArt(pf.pic.tex, (DP.Placed(f, key) or {}).n or 1, width - 2 * UI.PIC_INSET, PIC_H - 2 * UI.PIC_INSET, 0.5)
  end
  s:Place(pf.pic, PIC_H, 10)
  local story = rawget(L, "STORY_" .. ns.BaseKey(key):upper()) -- (L gives back the key for a missing text)
  pf.story:SetShown(story ~= nil)
  if story then
    pf.story:SetText(story)
    s:Place(pf.story, pf.story:GetStringHeight(), 4)
  end
  -- Read more where an addon tells more, or the line to install one; none where Spoken runs and has nothing on the
  -- place (The Drowned City said "in Spoken or Lore Forever": the check of 10 Nov 2026, 22:46).
  local from = OA:StoryFrom(key)
  pf.more:SetShown(from ~= nil or not OA:HasSpoken())
  if pf.more:IsShown() then
    -- (Lore Forever plays a place it has a recording of, and opens the others to read: the owner, 14 Nov 2026.)
    local lore = OA.LORE_VOICED[key] and L.DG_MORE_LORE or L.DG_MORE_LORE_READ
    pf.more:SetLabel(from == "spoken" and L.DG_MORE_SPOKEN or (from == "lore" and lore or L.DG_MORE_NONE))
    s:Place(pf.more, pf.more:GetHeight(), 8)
  end
  -- The bosses, each with how many Adventurers counted for the journey were there for it.
  s:Place(pf.bossHead, 29, 4)
  local counted = J:Counted(f)
  local bosses = Cl:Bosses(key)
  local kills, any = {}, false
  for i, b in ipairs(bosses) do
    local n = 0
    for _, name in ipairs(counted) do if Cl:Killed(f, key, name)[b.tok] then n = n + 1 end end
    kills[i], any = n, any or n > 0
  end
  -- Over four in two columns, row by row (the Deadmines' eight showed three above the page's foot: the check of 29 Nov
  -- 2026 19:18, shots 80, 82, 147); the list scrolls with "More below" where even that is too long.
  local cols = #bosses > 4 and 2 or 1
  local colW = (width - (cols - 1) * 12) / cols
  for i, b in ipairs(bosses) do
    local row = pf.bosses:Get(i)
    if not row then break end
    row:SetWidth(colW); row.name:SetWidth(colW - 20 - 64)
    local n = kills[i]
    row.mark:SetMark(n > 0 and "done" or nil)
    row.name:SetText(b.name)
    row.name:SetTextColor(Theme:RGBA(n > 0 and "ink" or "ink2"))
    -- U161: "Not yet" only beside bosses still standing once some fell; before any, Who cleared it says so once. U191
    -- (the owner, 14 Nov 2026): the check alone says everyone was there; a count only when someone was not.
    local all = n >= #counted
    row.n:SetText(n > 0 and (all and "" or L.DG_BOSS_KILLS:format(n, #counted)) or (any and L.DQ_NOT_YET or ""))
    if cols == 2 and i % 2 == 0 then
      row:ClearAllPoints(); row:SetPoint("TOPLEFT", pf.lscroll.child, "TOPLEFT", colW + 12, -(s.y - 20)); row:Show()
    else
      s:Place(row, 18, 2)
    end
  end
  pf.bosses:HideFrom(#bosses + 1)
  pf.bossNone:SetShown(#bosses == 0)
  if #bosses == 0 then s:Place(pf.bossNone, pf.bossNone:GetStringHeight(), 2) end
  s:Skip(8)
  local who = {}
  for name in pairs(J:ClearedBy(f, key)) do if not ns.Fellowship:IsFriend(f, name) then who[#who + 1] = name end end
  -- Who cleared it: not before the dungeon opens (a later chapter's), unless someone has (U184, the owner, 12 Nov
  -- 2026: "It would appear once the dungeon's chapter opens").
  local later = DP.Later(f, DP.Placed(f, key))
  local showWho = #who > 0 or J:Open(f, key)
  pf.clearHead:SetShown(showWho); pf.cleared:SetShown(showWho)
  if showWho then
    s:Place(pf.clearHead, 29, 4)
    table.sort(who)
    pf.cleared:SetText(#who > 0 and J.Names(f, who) or L.DG_CLEARED_NONE)
    s:Place(pf.cleared, pf.cleared:GetStringHeight(), 6)
  end
  pf.lscroll:SetContentHeight(s.y + 8)
  -- The foot: Find group (not while watching, nor for a later dungeon, nor on your own: U241, nor for a raid not open
  -- for you: U373), Waypoint where the entrance is known.
  pf.group:SetShown(not ctx.watching and not ctx.solo and not later
    and (not ns.Raid(ns.BaseKey(key)) or ns.Endgame:OpenFor(f, ns.BaseKey(key), ctx.me)))
  local e = DP.Entrance(key)
  pf.way:SetShown(e ~= nil)
  pf.wayTip = e and L.DG_WAY_TIP:format(L.DQ_AT:format(e.zone, e.x, e.y))
  pf.way:ClearAllPoints()
  if pf.group:IsShown() then pf.way:SetPoint("LEFT", pf.group, "RIGHT", 6, 0) else pf.way:SetPoint("BOTTOMLEFT", 0, 2) end
end

-- The chapter's room as the answer (U145; the figures on hover), on the page of a dungeon of your chapter (key) that
-- has quests for your side and is not cleared (U237, the owner, 16 Nov 2026: Shadowfang Keep's page told the Alliance
-- to stop questing, with no quests there for them; "It should say where to stop to not reach the cap for the chapter
-- based on the available dungeon quests in the chapter"). Show everyone: each other Adventurer's line, away ones left
-- out; the box only with something under it.
local function refreshRoom(pf, f, me, r, key)
  local Room = ns.Room
  local ours = key ~= nil and not ns.Journey:Cleared(f, key) and #ns.QuestLists:DungeonQuests(f, key) > 0
  local mine = ours and Room:Chapter(f, me) or nil
  -- Each other Adventurer's answer in plain words, those with the same one on one line (the check of 29 Nov 2026, shot
  -- 86: "Brannic: to 24.7, hand in until ..." three times, the same).
  local others = {}
  if ours and pf.everyone then
    local said, order = {}, {}
    -- (Those who count: not the Fallen or Friends of the fellowship, whom no cap holds; the audit of 1 Dec 2026.)
    for _, n in ipairs(ns.Journey:Counted(f)) do
      local x = n ~= me and Room:Chapter(f, n)
      if x then
        local what = x.stop and Room.StopAt(x.stop) or ""
        if not said[what] then said[what] = {}; order[#order + 1] = what end
        table.insert(said[what], n)
      end
    end
    for _, what in ipairs(order) do
      local who = ns.Quests.NameList(said[what])
      others[#others + 1] = what ~= "" and L.ROOM_HERO_STOP:format(who, what) or L.ROOM_HERO:format(who)
    end
  end
  local show = mine ~= nil or #others > 0
  -- (No heading: the answer is the heading, GLOSSARY "Stop point".)
  pf.roomAll:SetShown(show)
  pf.room:SetShown(show and mine ~= nil)
  pf.roomHeroes:SetShown(show and #others > 0)
  if not show then return end
  if mine then
    local text, color, tip = Room.Answer(mine)
    -- With room to spare, this dungeon's quests fit: said so (its own figures are in the tooltip with the chapter's).
    if not mine.stop and mine.now < mine.stopAt then text = L.DG_ROOM_HAVE end
    pf.room.text:SetText(text)
    pf.room.text:SetTextColor(Theme:RGBA(color))
    pf.room.tip = tip
    local h = pf.room.text:GetStringHeight()
    pf.room:SetHeight(h)
    r:Place(pf.room, h, 6)
  end
  pf.roomAll:Refresh()
  r:Place(pf.roomAll, 24, 4)
  if #others > 0 then
    pf.roomHeroes:SetText(table.concat(others, "\n"))
    r:Place(pf.roomHeroes, pf.roomHeroes:GetStringHeight(), 6)
  end
end

-- Who is ready (U126): folded, one ring per Adventurer counted for the chapter (you first), "2 of 4 ready" and Show
-- who; opened, one row each with Remind.
local function refreshReady(pf, f, key, ctx, r)
  local Rd, Hr = ns.Ready, ns.Hero
  local width = ns.Window.PAGE_W - 8
  local rows = Rd:Rows(f, key)
  local ready = Rd.Tally(rows)
  local any = ready ~= nil
  local pick = any and Rd.PickLine(rows) or nil
  pf.readyHead:SetShown(any); pf.rings:SetShown(any); pf.pickLine:SetShown(pick ~= nil)
  if not any then pf.readyRows:HideFrom(1) return end
  r:Skip(6)
  r:Place(pf.readyHead, 29, 4)
  if pick then pf.pickLine:SetText(pick); r:Place(pf.pickLine, pf.pickLine:GetStringHeight(), 6) end
  local made = 0
  for i, x in ipairs(rows) do
    local g = pf.rings.pool:Get(i)
    if not g then break end
    made = i
    local ok = x.r and x.r.ready
    g:Set(Rd.Share(x.r), ok and "gold" or "B8742A")
    g.check:SetShown(ok == true)
    local shares = Rd.Shares(x.r)
    g.tip = Rd.Line(x.name, x.r) .. (shares and "\n" .. shares or "")
    g:Show()
  end
  pf.rings.pool:HideFrom(made + 1)
  pf.rings.n:ClearAllPoints(); pf.rings.n:SetPoint("LEFT", made * (RING + 6) + 4, 0)
  pf.rings.n:SetText(L.DQ_READY_N:format(ready, #rows))
  pf.showWho:SetLabel(UI.FoldLabel(pf.whoOpen and L.RD_HIDE_WHO or L.RD_SHOW_WHO, pf.whoOpen))
  r:Place(pf.rings, RING + 4, 4)
  local shown = 0
  for i, x in ipairs(pf.whoOpen and rows or {}) do
    local row = pf.readyRows:Get(i)
    if not row then break end
    shown = i
    row.name = x.name
    local ok = x.r and x.r.ready
    row.ring:Set(Rd.Share(x.r), ok and "gold" or "B8742A")
    row.line:SetText(Rd.Line(x.name, x.r))
    local subs = { Rd.Shares(x.r) }
    if not x.online then subs[#subs + 1] = L.RD_AS_OF:format(ns.TimeAgo(Hr:LastHeard(f, x.name))) end
    local rem = Rd:Reminded(f, x.name, key)
    if rem then subs[#subs + 1] = L.RD_REMINDED:format(ns.Short(rem.by)) end
    row.sub:SetText(table.concat(subs, "  ·  "))
    row.sub:SetShown(#subs > 0)
    local why = Rd:CanRemind(f, x.name, key)
    row.remind:SetShown(not ctx.watching and (why == nil or why == "off"))
    local textW = width - 40 - (row.remind:IsShown() and row.remind:GetWidth() + 8 or 4)
    row.line:SetWidth(textW); row.sub:SetWidth(textW)
    row.sel:SetShown(x.name == (pf.who or ns.Me()))
    r:Place(row, READY_H, 2)
  end
  pf.readyRows:HideFrom(shown + 1)
end

-- The Quests tab: the quests under their headings with the chosen Adventurer's status on the left, the picked one's
-- card on the right. Nothing picked yet (or a quest no longer listed): your next quest, at its next step.
local function refreshQuests(pf, f, key)
  local QL = ns.QuestLists
  local me = ns.Me()
  local who = pf.who and f.members[pf.who] and pf.who or me
  local r = UI.Stack(pf.qscroll.child)
  local g = QL:Groups(f, key, who)
  pf.whoNote:SetShown(g ~= nil and who ~= me)
  if pf.whoNote:IsShown() then
    pf.whoNote:SetLabel(L.RD_SHOWING:format(ns.Short(who)))
    r:Place(pf.whoNote, pf.whoNote:GetHeight(), 4)
  end
  -- Its attunements and keys (U374): first, each a row like a chain's.
  local atts = QL:AttuneRows(f, key, who)
  local raid = ns.Raid(ns.BaseKey(key)) ~= nil
  pf.none:SetShown(g == nil and #atts == 0)
  if pf.none:IsShown() then
    pf.none:SetText(ns.DUNGEON_QUESTS[ns.BaseKey(key)] and L.DQ_OTHER_SIDE_LONG or raid and L.DQ_NO_LIST_RAID or L.DQ_NO_LIST_LONG)
    r:Skip(6)
    r:Place(pf.none, pf.none.h, 8)
  end
  -- Every row in order: { q, rowWho, inside, lead }; the next is the first not done and open to them (U292; class
  -- quests are a guide and never it).
  local lvl = ns.Hero:Level(f, who)
  local list, nextQ = {}, nil
  local secs = {}
  for i, grp in ipairs(DP.GROUPS) do
    secs[i] = g and g[grp[1]] or {}
    for _, q in ipairs(secs[i]) do
      local inside = grp[1] == "inside"
      list[#list + 1] = { q = q, who = who, inside = inside, sec = i }
      local at = (not inside and q.start.min) or q.start.lvl
      if not nextQ and q.status ~= "done" and not (at and lvl < at) then nextQ = q end
    end
  end
  -- Class quests (the owner, 14 Nov 2026): a guide after the others, never counted for ready. Those of the shown
  -- Adventurer's class; the tick adds the other Adventurers' classes', each naming who can take it.
  local rows, others = QL:ClassRows(f, key, who, pf.classOthers)
  for _, x in ipairs(rows) do
    local cls = ns.Hero:ClassName(f, x.names[1])
    local hex = ns.ClassHex(x.class, Theme:Current().light)
    cls = hex and ("|cff%s%s|r"):format(hex, cls) or cls
    local names = {}
    for _, n in ipairs(x.names) do names[#names + 1] = n == me and L.YOU_LABEL or ns.Short(n) end
    list[#list + 1] = { q = x, who = x.names[1], inside = x.start.inside == true, class = true,
      lead = x.mine and L.DQ_CLASS_QUEST:format(cls) or L.DQ_CLASS_FOR:format(cls, table.concat(names, ", ")) }
  end
  -- The run (U369): a first row, picked when Quests opens on its own.
  local run = g and not raid and QL:Run(f, key, who) -- (The run is a dungeon's way there: a raid's quests start inside)
  local runE = run and { q = { id = "run", name = L.DG_RUN, status = "no", start = {}, others = {} }, who = who, run = run,
    sec = 0, last = run.mode == "hand" and L.DG_RUN_HAND_ROW:format(run.hand) or nil }
  if runE then table.insert(list, 1, runE) end
  for i, q in ipairs(atts) do table.insert(list, i, { q = q, who = who, att = true }) end
  -- The pick: kept while its quest is listed; else The run, else the next quest, else its attunement. Auto: at its next
  -- step, its chain open.
  local picked
  for _, e in ipairs(list) do if pf.pick and e.q.id == pf.pick.id then picked = e end end
  if not picked then
    local att
    for _, e in ipairs(list) do if e.att and not att and e.q.status ~= "done" then att = e.q end end
    local q = runE and runE.q or nextQ or att or (list[1] and list[1].q)
    for _, e in ipairs(list) do if e.q == q then picked = e end end
    pf.pick = picked and { id = picked.q.id, auto = true } or nil
  end
  if pf.pick and pf.pick.auto then
    pf.pick.auto = nil
    pf.pick.k = nextStep(picked.q)
    if picked.q.steps and #picked.q.steps > 0 then pf.opened[picked.q.id] = true end
  end
  local nq, shown = 0, 0
  local function heading(sec, icon, text)
    shown = shown + 1
    sec:SetText(("%s  %d. %s"):format(icon, shown, text))
    r:Skip(4)
    r:Place(sec, 29, 4)
  end
  local function place(e)
    local p = pf.quests:Get(nq + 1)
    if not p then return end
    nq = nq + 1
    r:Place(p, DP.FillQuest(p, e.q, e.who, e.inside, e.lead, e.last), 8)
    if e.q == nextQ then DP.MarkNext(p.icon, e.q.status) end
    if e.run and p.icon:SetTexture(DP.RUN_ICON) == false then p.icon:SetTexture(DP.NEXT_ICON) end -- (a client without it)
  end
  pf.attHead:SetShown(#atts > 0)
  if #atts > 0 then
    local key1 = atts[1].att.kind == "raid"
    heading(pf.attHead, ("|T%s:16:16|t"):format(ns.ICONS[key1 and "raids" or "bn_locked"]), key1 and L.DG_ATT_HEAD or L.DG_KEY_HEAD)
  end
  for _, e in ipairs(list) do if e.att then place(e) end end
  if runE then place(runE) end
  for i, grp in ipairs(DP.GROUPS) do
    pf.secs[i]:SetShown(#secs[i] > 0)
    if #secs[i] > 0 then heading(pf.secs[i], grp[3], L[grp[2]]) end
    for _, e in ipairs(list) do if e.sec == i then place(e) end end
  end
  pf.classHead:SetShown(#rows > 0 or others > 0)
  pf.classAll:SetShown(others > 0)
  if pf.classHead:IsShown() then heading(pf.classHead, CLASS_ICON, L.DQ_CLASS_HEAD) end
  if others > 0 then pf.classAll:Refresh(); r:Place(pf.classAll, 24, 4) end
  for _, e in ipairs(list) do if e.class then place(e) end end
  pf.quests:HideFrom(nq + 1)
  pf.qscroll:SetContentHeight(r.y + 8)
  -- The card.
  local c = pf.card
  local on = picked ~= nil
  c.name:SetShown(on); c.map:SetShown(on)
  if not on or picked.run then
    for i = 1, #CARD_PARTS do c.heads[i]:Hide(); c.texts[i]:Hide() end
    c.line:Hide(); c.faces:Hide(); c.items:HideFrom(1); c.map:Hide(); c.track:Hide()
    if c.mapCard then c.mapCard:Hide() end
    c.q = nil
  end
  if not (on and picked.run) then c.runStops:HideFrom(1); c.runMap:Hide(); c.runMarks = nil end
  if not on then pf.cscroll:SetContentHeight(0) return end
  if picked.run then return fillRun(pf, picked.run) end
  fillCard(pf, f, picked.q, pf.pick.k, picked.who, picked.inside)
end

local function refresh(pf, ctx)
  local f, key = ctx.f, ns.Window.dungeon
  if not f or not key or not ns.Dungeon(key) then return end
  DP.key = key
  if pf.who and not f.members[pf.who] then pf.who = nil end
  -- A raid has the same two tabs, The raid and Quests (U374).
  local raid = ns.Raid(ns.BaseKey(key)) ~= nil
  pf.tabs.buttons[1].label = raid and L.DG_TAB_RAID or L.DG_TAB_DUNGEON
  pf.tabs:Refresh()
  local quests = pf.tab == "quests"
  pf.lscroll:SetShown(not quests); pf.rscroll:SetShown(not quests)
  pf.qscroll:SetShown(quests); pf.cscroll:SetShown(quests)
  pf.art:Hide()
  if quests then
    pf.group:Hide(); pf.way:Hide()
    return refreshQuests(pf, f, key)
  end
  refreshLeft(pf, f, key, ctx)
  local r = UI.Stack(pf.rscroll.child)
  local x = DP.Placed(f, key)
  local later = DP.Later(f, x)
  -- A later dungeon (U137, U138): when it comes, and how many of its prequests are in your To do now.
  pf.later:SetShown(later)
  if later then
    local open = 0
    for _, e in ipairs(ns.QuestLists:Later(f, ns.Journey:CurrentIndex(f))) do
      if ns.BaseKey(e.x.key) == ns.BaseKey(key) then open = e.open end
    end
    local text = L.DG_LATER:format(ns.Journey.Roman(x.n))
    if open > 0 then text = text .. "\n" .. (open == 1 and L.DG_LATER_OPEN_1 or L.DG_LATER_OPEN_N:format(open)) end
    pf.later:SetText(text)
    r:Place(pf.later, pf.later:GetStringHeight(), 8)
  end
  refreshRoom(pf, f, ctx.me, r, x ~= nil and x.n == ns.Journey:CurrentIndex(f) and x.key or nil)
  if later then pf.readyHead:Hide(); pf.rings:Hide(); pf.pickLine:Hide(); pf.readyRows:HideFrom(1)
  else refreshReady(pf, f, key, ctx, r) end
  pf.rscroll:SetContentHeight(r.y + 8)
  pf.art:Fit(r.y)
end

-- On the flat sheet (the owner, 8 Nov 2026): its title runs across both halves, so one paper with no spine, as
-- Journey Admin and Settings.
ns.Pages:Register({ id = "dungeon", label = L.NAV_QUESTS, icon = "quests", free = true, header = "both", flat = true,
  -- In the sidebar as the page it was opened from.
  parent = function() return ns.Window.dungeonBack end,
  build = build, refresh = refresh, news = { quests = true },
  title = function(ctx) return DP.Titles(ctx) end })
