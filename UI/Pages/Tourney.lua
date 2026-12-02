-- Guild Master tournament (SPEC §4.10). Left: the phase and what it means for you (sign up, your next duel, the
-- winner and the Guild Master's hand-over button), the entrants and seeds, the schedule and the time check.
-- Right: the structure of the format (brackets, group tables, the round robin schedule), as far as it is known.
local _, ns = ...
local L = ns.L
local UI, Theme = ns.UI, ns.Theme
local T, Tn, Hr, R = ns.Tournament, ns.Tourney, ns.Hero, ns.Rules

-- Cards 60 high with a class icon and level on each line (U17, 31 Oct 2026: the small cards left most of the page
-- empty); in a drawn bracket the rounds share the page's width, LINK_GAP between them for the bracket lines (U134).
local CARD_W, CARD_H, GAP, LINK_GAP = 178, 60, 10, 28
-- Sign up greyed out (over the cap, U320): a lock before its words in a light grey, the button half faded (it looked
-- usable, the check of 29 Nov 2026, shot 160).
local SIGN_GREY, SIGN_FADE = { 0.82, 0.8, 0.76 }, 0.6

local function who(x, f)
  if x == false then return L.T_BYE end
  if x == nil then return L.T_TBD end
  return ns.Brief(x, f and f.members)
end

local function build(pf)
  local W = ns.Window
  local width = W.PAGE_W - 8

  pf.lscroll = UI.Scroll(pf.left)
  pf.lscroll:SetAllPoints()
  local Lc = pf.lscroll.child
  pf.card = UI.Card(Lc)
  pf.card:SetWidth(width)
  pf.phase = UI.Text(pf.card, 16, "ink", "title")
  pf.phase:SetPoint("TOPLEFT", 12, -10)
  pf.lines = UI.Pool(function()
    local fs = UI.WrapText(pf.card, 13, nil, width - 24, "book")
    -- Its own colour kept when the book repaints (the red why you can't sign up went back to ink: the check of 29 Nov
    -- 2026, shot 160).
    Theme:Register(function() fs:SetTextColor(Theme:Readable(Theme:RGBA(fs.role or "ink"))) end)
    return fs
  end)
  pf.signUp = UI.TextButton(pf.card, L.T_SIGN_UP, function() Tn:SignUp(true) end, "primary")
  pf.withdraw = UI.TextButton(pf.card, L.T_WITHDRAW, function() Tn:SignUp(false) end, "plain")
  pf.start = UI.TextButton(pf.card, L.T_START, function() Tn:Start() end, "plain") -- (Sign up is the card's red one)
  -- The Guild Master hands over by typing /gleader: the button puts it in the chat box, Enter sends it. (It was a
  -- secure button; one secure button in the book made the whole book protected, so it could not open in combat;
  -- seen in game.)
  pf.handover = UI.TextButton(pf.card, "", function(b)
    local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
    if open and b.cmd then open(b.cmd) end
  end, "primary")
  pf.handover:Hide()
  pf.handoverHow = UI.WrapText(pf.card, 12, "ink2", width - 24, "body")
  pf.handoverHow:Hide()

  pf.entrantsHead = UI.SectionHeader(Lc, width)
  pf.entrantsHead:SetText(L.T_ENTRANTS)
  pf.entrants = UI.Pool(function()
    local r = CreateFrame("Frame", nil, Lc)
    r:SetSize(width, 20)
    r.seed = UI.Text(r, 12, "ink2", "body", "RIGHT")
    r.seed:SetPoint("LEFT", 0, 0); r.seed:SetWidth(22)
    r.name = UI.Text(r, 13, "ink", "title")
    r.name:SetPoint("LEFT", 30, 0)
    r.level = UI.Text(r, 12, "ink2", "body", "RIGHT")
    r.level:SetPoint("RIGHT", -2, 0)
    return r
  end)
  pf.sched = {}
  for i = 1, 4 do
    local r = CreateFrame("Frame", nil, Lc)
    r:SetSize(width, 18)
    r.k = UI.Text(r, 12, "ink2")
    r.k:SetPoint("LEFT")
    r.v = UI.Text(r, 12, "ink", "body", "RIGHT")
    r.v:SetPoint("RIGHT")
    pf.sched[i] = r
  end
  pf.fit = UI.WrapText(Lc, 12, "2E7A3E", width)
  pf.note = UI.WrapText(Lc, 12, "ink2", width, "book")
  pf.note:SetText(L.T_NOTE)

  pf.rscroll = UI.Scroll(pf.right)
  pf.rscroll:SetAllPoints()
  pf.art = UI.PageArt(pf.rscroll, "Tourney")
  local Rc = pf.rscroll.child
  pf.stageHeads = UI.Pool(function() return UI.SectionHeader(Rc, width) end)
  -- Round names in ink (the light accent was hard to read on parchment; seen in the UI tour).
  pf.labels = UI.Pool(function() return UI.Text(Rc, 12, "ink2", "title") end)
  pf.cards = UI.Pool(function()
    local c = UI.Card(Rc)
    c:SetSize(CARD_W, CARD_H)
    local function line(y)
      local l = { y = y }
      -- The winner's line has a light gold band behind it (29 Oct 2026: who won was hard to see).
      l.band = UI.Solid(c, "ARTWORK", "gold", 0.18)
      l.band:SetPoint("TOPLEFT", 3, y + 4); l.band:SetPoint("TOPRIGHT", -3, y + 4); l.band:SetHeight(22)
      -- A duel just decided: the band gleams once (the owner, 6 Nov 2026).
      l.gleam = UI.Solid(c, "OVERLAY", "goldText", 1)
      l.gleam:SetAllPoints(l.band); l.gleam:SetBlendMode("ADD"); l.gleam:SetAlpha(0)
      l.gleam.anim = l.gleam:CreateAnimationGroup()
      local up = l.gleam.anim:CreateAnimation("Alpha")
      up:SetFromAlpha(0); up:SetToAlpha(0.6); up:SetDuration(0.25); up:SetOrder(1)
      local down = l.gleam.anim:CreateAnimation("Alpha")
      down:SetFromAlpha(0.6); down:SetToAlpha(0); down:SetDuration(0.7); down:SetOrder(2)
      l.name = UI.Text(c, 14, "ink", "title")
      l.name:SetPoint("TOPLEFT", 8, y); l.name:SetWidth(CARD_W - 74)
      l.level = UI.Text(c, 12, "ink2", "body", "RIGHT")
      l.level:SetPoint("TOPRIGHT", -46, y)
      -- "You" on your own line, as a small tag after the name.
      l.you = UI.Box(c, 1, "dark", 0.85, "gold", 0.8)
      l.you.text = UI.Text(l.you, 10, "goldText", "title", "CENTER")
      l.you.text:SetPoint("CENTER", 0, 0)
      l.you.text:SetText(L.T_YOU)
      l.you:SetSize(l.you.text:GetStringWidth() + 10, 14)
      l.score = UI.Text(c, 12, "ink2", "body", "RIGHT")
      l.score:SetPoint("TOPRIGHT", -26, y)
      l.mark = UI.Check(c, 14)
      l.mark:SetTexture(ns.MARKS.done)
      l.mark:SetPoint("TOPRIGHT", -8, y + 1)
      return l
    end
    c.l1, c.l2 = line(-9), line(-35)
    return c
  end)
  -- After the final (or the standings): who won, in a gold-edged box.
  pf.champ = UI.Card(Rc, "gold")
  pf.champ:SetSize(width, 62)
  pf.champ.bgRole = "page1"
  pf.champ:Paint()
  pf.champ.head = UI.Text(pf.champ, 11, "ink2", "title", "CENTER")
  pf.champ.head:SetPoint("TOP", 0, -10)
  pf.champ.head:SetText(L.T_CHAMPION_HEAD:upper())
  pf.champ.name = UI.Text(pf.champ, 19, "ink", "title", "CENTER")
  pf.champ.name:SetPoint("TOP", pf.champ.head, "BOTTOM", 0, -5)
  -- Guild Together's gold trophy cup at both ends (U48).
  pf.champ.cups = {}
  for i, side in ipairs({ "LEFT", "RIGHT" }) do
    local cup = pf.champ:CreateTexture(nil, "ARTWORK")
    cup:SetSize(64, 64); cup:SetPoint(side, i == 1 and 4 or -4, 0)
    cup:SetShown(ns.SetProp(cup, "cup"))
    pf.champ.cups[i] = cup
  end
  pf.champ:Hide()
  pf.rows = UI.Pool(function()
    local r = CreateFrame("Frame", nil, Rc)
    r:SetSize(width, 18)
    r.name = UI.Text(r, 12, "ink", "title")
    r.name:SetPoint("LEFT", 8, 0)
    r.wl = UI.Text(r, 12, "ink")
    r.wl:SetPoint("LEFT", 170, 0)
    r.adv = UI.Text(r, 11, "2E7A3E", "body", "RIGHT")
    r.adv:SetPoint("RIGHT", -4, 0)
    return r
  end)
  pf.texts = UI.Pool(function() return UI.WrapText(Rc, 12, "ink", width, "book") end)
  -- Bracket lines between a round and the next (M21): gold when the winner's path, line colour otherwise.
  pf.links = UI.Pool(function() return Rc:CreateTexture(nil, "BORDER") end)
end

-- The stages to draw: { title, columns = { { label, matches } } | tables = { { name, rows } } | rounds = { text } }.
local function stages(B, format, seeds, done)
  local out = {}
  local function columns(stage)
    local cols = {}
    for _, m in ipairs(B.matches) do
      if m.stage == stage then
        cols[m.col] = cols[m.col] or { label = m.label, matches = {} }
        table.insert(cols[m.col].matches, m)
      end
    end
    return cols
  end
  -- (champion: the stage after which the Champion box goes.)
  if format == "single" then
    out[1] = { title = L.T_STAGE_BRACKET, columns = columns("wb"), champion = true }
  elseif format == "double" then
    out[1] = { title = L.T_STAGE_WINNERS, columns = columns("wb") }
    local lb = columns("lb")
    if next(lb) then out[#out + 1] = { title = L.T_STAGE_LOSERS, columns = lb } end
    out[#out + 1] = { title = L.T_GRAND_FINAL, columns = columns("gf"), champion = true }
  elseif format == "groups" then
    local tables = {}
    for g = 1, #B.groups do
      local order, wins, losses, gDone = B.GroupTable(g)
      local rows = {}
      for i, n in ipairs(order) do
        rows[i] = { name = n, w = wins[n], l = losses[n], adv = (i <= 2 and gDone) and L.T_ADVANCES or "" }
      end
      -- How many go through, once beside the group's name until it is played (the check of 26 Nov 2026, #93: on the
      -- first two rows at 0-0 it read as if they had advanced).
      tables[g] = { name = L.T_GROUP:format(string.char(64 + g)) .. (gDone and "" or "  ·  " .. L.T_TOP2), rows = rows }
    end
    out[1] = { title = L.T_STAGE_GROUPS, tables = tables }
    out[2] = { title = L.T_STAGE_KNOCKOUT, columns = columns("ko"), champion = true }
  else
    local order, wins, losses = {}, {}, {}
    for _, n in ipairs(seeds) do wins[n], losses[n] = 0, 0 end
    for _, m in ipairs(B.matches) do
      if m.w then
        wins[m.w] = wins[m.w] + 1
        local l = m.w == m.a and m.b or m.a
        losses[l] = losses[l] + 1
      end
    end
    for i, n in ipairs(seeds) do order[i] = n end
    local seedOf = {}
    for i, n in ipairs(seeds) do seedOf[n] = i end
    table.sort(order, function(a, b) if wins[a] ~= wins[b] then return wins[a] > wins[b] end return seedOf[a] < seedOf[b] end)
    local rows = {}
    for i, n in ipairs(order) do rows[i] = { name = n, w = wins[n], l = losses[n], adv = (i == 1 and done) and L.T_WINNER or "" } end
    out[1] = { title = L.T_STAGE_STANDINGS, tables = { { name = L.T_EVERYONE, rows = rows } }, champion = true }
    local rounds = {}
    for r, ps in ipairs(B.rrRounds or {}) do
      local parts = {}
      for _, p in ipairs(ps) do
        local a, b = seeds[p[1]], seeds[p[2]]
        parts[#parts + 1] = (a and b) and L.T_VS:format(ns.Short(a), ns.Short(b)) or L.T_RESTS:format(ns.Short(a or b))
      end
      rounds[r] = L.T_ROUND_N:format(r) .. ":  " .. table.concat(parts, ",  ")
    end
    out[2] = { title = L.T_STAGE_SCHEDULE, rounds = rounds }
  end
  return out
end

local function refresh(pf, ctx)
  local f = ctx.f
  if not f then return end
  local me, now = ctx.me, time()
  local t = f.tourney
  local r = f.rules
  local light = Theme:Current().light
  -- /jtf debug tourney big: a pretend running tournament drives the whole page (Dev/Debug.lua). (It drew only the
  -- right side, next to the real one on the left; seen in the seventh check.)
  local sample = ns.Dev and ns.Dev.tourneySample
  if sample then
    t = { phase = "running", format = sample.format, seeds = sample.seeds, results = sample.results, bo = 1, duels = {},
      roundLen = r.tRound, total = r.tTotal, min = r.tMin, signed = {} }
    for _, n in ipairs(sample.seeds) do t.signed[n] = true end
  end
  local function level(n) return sample and sample.levels and sample.levels[n] or Hr:Level(f, n) end
  -- (The pretend entrants' classes too: only your own card had a class icon, the check of 29 Nov 2026, shot 168.)
  local function classOf(n) return sample and sample.classes and sample.classes[n] or select(2, Hr:ClassName(f, n)) end
  local phase = t and t.phase or "none"
  local signed = sample and sample.seeds or (t and Tn:Signed(f, t) or {})
  local seeds = t and t.seeds or T.Seed(signed, r.tSeed, level, t and tostring(t.id) or "")
  local B = (#seeds >= 2) and T.Build(t and t.format or r.tFormat, seeds, t and t.results or {}) or nil

  -- The status card.
  local s = UI.Stack(pf.lscroll.child)
  pf.phase:SetText(({ none = L.T_PHASE_NONE, signup = L.T_PHASE_SIGNUP, running = L.T_PHASE_RUNNING, done = L.T_PHASE_DONE,
    cancelled = L.T_PHASE_CANCELLED })[phase])
  local lines = {}
  if t then
    local count = #signed == 1 and L.T_COUNT_1 or L.T_COUNT_N:format(#signed)
    if phase == "signup" then count = count .. L.T_CLOSES:format(ns.TimeLeft(t.signupEnd - now)) end
    lines[#lines + 1] = { count, "ink" }
  end
  if phase == "running" then
    local m, other
    if not sample then m, other = Tn:MyMatch(f, me) end
    if m then
      lines[#lines + 1] = { L.T_MY_MATCH:format(ns.Short(other), t.bo == 1 and L.T_ONE_DUEL or L.T_BEST_OF:format(t.bo),
        ns.TimeLeft((t.roundEnd or now) - now)), "accentText" }
    end
  end
  if phase == "done" and t.champion then lines[#lines + 1] = { L.T_CHAMPION:format(ns.Short(t.champion)), "amberText" } end
  -- (Red words with their mark before them, the cross or a lock: no red reads alone on the paper, Q2 of the check of
  -- 29 Nov 2026; the over-the-cap line was plain ink, shot 160.)
  if (phase == "signup" or phase == "cancelled") and #signed < (t and t.min or r.tMin) then
    lines[#lines + 1] = { UI.Warn(L.T_FEW:format(t and t.min or r.tMin)), "B0321E" }
  end
  -- A Friend of the fellowship watches (SPEC §1.1).
  local friend = ns.Fellowship:IsFriend(f, me)
  if friend and phase == "signup" then lines[#lines + 1] = { L.T_FRIEND, ns.Hero.FRIEND } end
  -- Over the cap (U320): Sign up greyed out, and why.
  local isSigned = t ~= nil and t.signed and t.signed[me] ~= nil
  local myLevel = ns.Hero:Level(f, me)
  local most = phase == "signup" and not friend and not isSigned and not sample and Tn:OverCap(f, myLevel)
  if most then lines[#lines + 1] = { UI.Warn(L.T_SIGN_OVER_CAP:format(myLevel, most), ns.MARKS.locked), "B0321E" } end
  if r.tStart == "auto" and phase ~= "signup" and phase ~= "running" then
    local nextAt = (f.tourneyLast or now) + Tn.AUTO_EVERY
    lines[#lines + 1] = { L.T_AUTO_NEXT:format(nextAt <= now and L.TIME_JUST_NOW or L.TIME_IN:format(ns.TimeLeft(nextAt - now))), "ink2" }
  end
  local y = 36
  for i, ln in ipairs(lines) do
    local fs = pf.lines:Get(i)
    if not fs then break end
    fs.role = ln[2]
    fs:SetText(ln[1]); fs:SetTextColor(Theme:Readable(Theme:RGBA(ln[2])))
    fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", 12, -y); fs:Show()
    y = y + fs:GetStringHeight() + 6
  end
  pf.lines:HideFrom(#lines + 1)
  local canSign = phase == "signup" and not friend
  pf.signUp:SetShown(canSign and not isSigned); pf.withdraw:SetShown(canSign and isSigned)
  pf.signUp:SetEnabled(not most)
  -- Greyed, its words still read: the game's grey on its grey button measured 1 to 1 (the check of 29 Nov 2026, shot
  -- 160). (Enabled again, the button's own font gives back its gold.)
  pf.signUp:SetLabel(most and ("|T" .. ns.MARKS.locked .. ":0|t " .. L.T_SIGN_UP) or L.T_SIGN_UP)
  if most then pf.signUp.text:SetTextColor(unpack(SIGN_GREY)) end
  pf.signUp:SetAlpha(most and SIGN_FADE or 1)
  pf.start:SetShown(not sample and Tn:CanStart(f, me))
  local bx = 12
  for _, b in ipairs({ pf.signUp, pf.withdraw, pf.start }) do
    if b:IsShown() then b:ClearAllPoints(); b:SetPoint("TOPLEFT", bx, -(y + 2)); bx = bx + b:GetWidth() + 6 end
  end
  if bx > 12 then y = y + 34 end
  -- Hand-over: only for the Guild Master, when someone else won.
  local _, _, rankIndex = GetGuildInfo("player")
  local handover = phase == "done" and t.champion ~= nil and t.champion ~= me and rankIndex == 0
  pf.handover:SetShown(handover); pf.handoverHow:SetShown(handover)
  if handover then
    pf.handover.cmd = "/gleader " .. ns.WhisperTarget(t.champion) -- (the check of 26 Nov 2026, #89: "-RPPvP" read as a surname)
    pf.handover:SetLabel(L.T_HANDOVER:format(ns.Short(t.champion)))
    pf.handover:ClearAllPoints(); pf.handover:SetPoint("TOPLEFT", 12, -(y + 2))
    pf.handoverHow:SetText(L.T_HANDOVER_HOW:format(pf.handover.cmd))
    pf.handoverHow:ClearAllPoints(); pf.handoverHow:SetPoint("TOPLEFT", 12, -(y + 34))
    y = y + 38 + pf.handoverHow:GetStringHeight()
  end
  pf.card:SetHeight(y + 6)
  s:Place(pf.card, y + 6, 10)

  -- Entrants and seeds.
  s:Place(pf.entrantsHead, 29, 4)
  local list = t and t.seeds or seeds
  for i, n in ipairs(list) do
    local row = pf.entrants:Get(i)
    if not row then break end
    row.seed:SetText(i .. ".")
    row.name:SetText(ns.Short(n))
    local ink = ns.ClassHex(classOf(n), light)
    if ink then row.name:SetTextColor(ns.Hex(ink)) else row.name:SetTextColor(Theme:RGBA("ink")) end
    row.level:SetText(level(n))
    s:Place(row, 20, 0)
  end
  pf.entrants:HideFrom(#list + 1)
  s:Skip(10)
  local format = t and t.format or r.tFormat
  local bo = t and t.bo or r.tBo
  local fmt = ({ single = L.F_BRACKET, double = L.F_DOUBLE, groups = L.F_GROUPS, rr = L.F_RR })[format]
  local sched = {
    { L.T_SCHED_SIGNUP, L.T_SCHED_SIGNUP_V:format(R.DurLabel(r.tSignup)) },
    { L.T_SCHED_ROUND, R.DurLabel(t and t.roundLen or r.tRound) },
    { L.T_SCHED_TOTAL, L.T_SCHED_TOTAL_V:format(R.Days(t and t.total or r.tTotal)) },
    { L.T_SCHED_FORMAT, fmt .. ", " .. (bo == 1 and L.T_ONE_DUEL or L.T_BEST_OF:format(bo)) },
  }
  for i, row in ipairs(pf.sched) do
    row.k:SetText(sched[i][1]); row.v:SetText(sched[i][2])
    s:Place(row, 18, 2)
  end
  local fitText = R.TournamentFit(r, math.max(2, #list))
  pf.fit:SetText(fitText)
  pf.fit:SetTextColor(Theme:RGBA(fitText:find(L.TFIT_OK, 1, true) and "2E7A3E" or "B0321E"))
  s:Skip(6)
  s:Place(pf.fit, pf.fit:GetStringHeight(), 8)
  s:Place(pf.note, pf.note:GetStringHeight(), 4)
  pf.lscroll:SetContentHeight(s.y + 8)

  -- Right: the structure.
  local view = { B = B, format = format, seeds = list, duels = t and t.duels or {}, bo = bo, done = phase == "done",
    tid = t and t.id }
  local rs = UI.Stack(pf.rscroll.child)
  local nHead, nLab, nCard, nRow, nText, nLink = 0, 0, 0, 0, 0, 0
  local Rc = pf.rscroll.child
  -- A line from (x1, y1) to (x2, y2), straight across or down (y grows downward), in the page's ink (the light "line"
  -- colour hardly showed on parchment: the check of 29 Nov 2026, shot 161).
  local function link(x1, y1, x2, y2, gold)
    nLink = nLink + 1
    local ln = pf.links:Get(nLink)
    if not ln then return end
    ln:SetColorTexture(Theme:RGBA(gold and "gold" or "ink2", gold and 1 or 0.6))
    ln:ClearAllPoints()
    ln:SetPoint("TOPLEFT", Rc, "TOPLEFT", math.min(x1, x2), -math.min(y1, y2))
    ln:SetSize(math.max(2, math.abs(x2 - x1)), math.max(2, math.abs(y2 - y1)))
    ln:Show()
  end
  local function head(text)
    nHead = nHead + 1
    local h = pf.stageHeads:Get(nHead)
    if h then h:SetText(text); rs:Place(h, 29, 6) end
  end
  local function label(text, x, top)
    nLab = nLab + 1
    local lab = pf.labels:Get(nLab)
    if not lab then return end
    lab:SetText(text)
    lab:ClearAllPoints()
    if x then lab:SetPoint("TOPLEFT", Rc, "TOPLEFT", x, -top); lab:Show() else rs:Place(lab, 18, 2) end
  end
  local function line(text, role)
    nText = nText + 1
    local fs = pf.texts:Get(nText)
    if not fs then return end
    fs:SetText(text)
    fs:SetTextColor(Theme:RGBA(role or "ink"))
    rs:Place(fs, fs:GetStringHeight(), 4)
  end
  -- A match card at (x, y), w wide: the winner on a gold band, in gold and ticked; the loser faded; byes and
  -- players not known yet in grey; your own line tagged "You", your card in gold. A duel decided since you last saw
  -- this tournament gleams once (ns.char.tourneySeen: its decided duels you saw; not with Reduce effects).
  local seen = ns.char.tourneySeen
  if not seen or seen.id ~= view.tid then seen = { id = view.tid, keys = {} }; ns.char.tourneySeen = seen end
  local winInk = Theme:Current().light and "8A5A10" or "F2C25B"
  local function card(m, x, top, w)
    nCard = nCard + 1
    local c = pf.cards:Get(nCard)
    if not c then return end
    c:SetWidth(w)
    local wins = view.duels[m.key] or {}
    local decided = type(m.w) == "string"
    for _, side in ipairs({ { c.l1, m.a }, { c.l2, m.b } }) do
      local l, n = side[1], side[2]
      local known = type(n) == "string"
      local won, lost = decided and m.w == n, decided and known and m.w ~= n
      -- The winner as large as the others: the gold band, gold and the tick mark them (a larger name was cut
      -- beside its icon and You; check of 1 Nov 2026).
      l.name:SetFont(Theme.FONT_TITLE, UI.Size(14), "")
      local icon = known and ns.ClassIconMarkup(classOf(n), 14) or ""
      l.name:SetText((icon ~= "" and (icon .. " ") or "") .. who(n, f))
      l.level:SetText(known and level(n) or "")
      -- Who lost in the grey ink at full strength, the winner's band and tick telling them apart (at 0.45 their names
      -- read 1.4 to 1, the check of 28 Nov 2026 19:09).
      l.name:SetTextColor(Theme:RGBA(not known and "ink2" or (won and winInk or (lost and "ink2" or "ink"))))
      l.band:SetShown(won)
      l.mark:SetShown(won)
      -- A pooled card keeps no gleam of the duel it showed before (the check of 26 Nov 2026, #90: undecided lines on
      -- a gold band, a gleam held where the page was hidden mid-way).
      if not won or l.gleamKey ~= m.key then l.gleam.anim:Stop(); l.gleam:SetAlpha(0); l.gleamKey = nil end
      if won and pf:IsVisible() and not seen.keys[m.key] then
        seen.keys[m.key] = true
        if not ns.Settings:Get("reduce") then l.gleam.anim:Play(); l.gleamKey = m.key; pf.gleamed = m.key end
      end
      l.score:SetText(view.bo > 1 and known and (wins[n] or 0) or "")
      -- Without a score (one duel a round) the level moves into its place and the name gets the room.
      local scored = view.bo > 1
      l.level:ClearAllPoints(); l.level:SetPoint("TOPRIGHT", scored and -46 or -26, l.y)
      local mine = known and n == me
      local nameW = w - (scored and 74 or 54) - (mine and (l.you:GetWidth() + 6) or 0)
      l.name:SetWidth(nameW)
      l.you:SetShown(mine)
      if mine then
        l.you:ClearAllPoints()
        l.you:SetPoint("LEFT", l.name, "LEFT", math.min(l.name:GetStringWidth(), nameW) + 6, 0)
      end
    end
    c:SetSelected(m.a == me or m.b == me)
    c:ClearAllPoints(); c:SetPoint("TOPLEFT", Rc, "TOPLEFT", x, -top); c:Show()
  end

  -- Up to 8 entrants in a stage: a drawn bracket across the page's whole width, each round a column (up to three side
  -- by side; more in bands of two), its cards as wide as the column, each card of the next round between the two it
  -- comes from, joined to them by bracket lines in ink (gold on the winner's way). fill: the height the stage may take
  -- (a single bracket, the page's one stage): its first round spreads down it, so the bracket fills the page (U134;
  -- the owner's pick after the check of 29 Nov 2026, shots 161 and 168: small cards in the page's top left, no lines).
  -- Without it, as close as the cards allow: where stages stack on the page (the check of 26 Nov 2026, #91: a double
  -- elimination of four ran its Grand final off the page).
  local function bracket(st, cols, fill)
    local W = ns.Window.PAGE_W - 8
    local per = #cols <= 3 and #cols or 2
    for i = 1, #cols, per do
      local n = math.min(per, #cols - i + 1)
      local cardW = n == 1 and math.min(W, CARD_W + 80) or math.floor((W - (n - 1) * LINK_GAP) / n)
      local top, tallest = rs.y, 0
      local labelled = false
      for k = 0, n - 1 do if st.columns[cols[i + k]].label ~= st.title then labelled = true end end
      -- (Not the stage's own name again: "Grand final" under "Grand final", #92.)
      local y0 = top + (labelled and 18 or 0)
      local first = #st.columns[cols[i]].matches
      -- (Four or fewer in a single bracket stand further apart at least, U134.)
      local slot = CARD_H + ((view.format == "single" and first <= 2) and GAP * 4 or GAP)
      if fill and n == #cols then slot = math.min(CARD_H * 4, math.max(slot, (fill - (y0 - top)) / first)) end
      local prev -- the column before's card centres, to draw the bracket lines to the next
      for k = 0, n - 1 do
        local col = st.columns[cols[i + k]]
        local x = k * (cardW + LINK_GAP)
        if col.label ~= st.title then label(col.label, x, top) end
        local centres = {}
        -- Fed by two matches each: between them; by one: beside it; else (a losers' round) down from the top.
        local feeds = prev and #prev >= 2 * #col.matches - 1 and #prev > #col.matches
        local beside = prev and #prev == #col.matches
        local mid = x - LINK_GAP / 2
        for j, m in ipairs(col.matches) do
          local yy = y0 + (j - 1) * slot + (slot - CARD_H) / 2
          if feeds then
            local a, b = prev[2 * j - 1], prev[2 * j] or prev[2 * j - 1]
            yy = (a.y + b.y) / 2 - CARD_H / 2
            for _, src in ipairs({ a, b }) do link(src.x + cardW, src.y, mid, src.y, src.w ~= nil) end
            link(mid, a.y, mid, b.y, a.w ~= nil or b.w ~= nil)
            link(mid, yy + CARD_H / 2, x, yy + CARD_H / 2, m.w ~= nil)
          elseif beside then
            local a = prev[j]
            yy = a.y - CARD_H / 2
            link(a.x + cardW, a.y, x, a.y, a.w ~= nil)
          end
          centres[j] = { x = x, y = yy + CARD_H / 2, w = m.w }
          card(m, x, yy, cardW)
          tallest = math.max(tallest, yy + CARD_H - top)
        end
        prev = centres
      end
      rs:Skip(tallest + 6)
    end
  end

  -- The right page's height left under the stage's heading for a single bracket, room kept for the Champion's box
  -- once there is one (nil: the page's height is not known yet).
  local function room()
    local h = pf.rscroll:GetHeight() or 0
    if h < 100 then return nil end
    return h - rs.y - 12 - (type(B.champion) == "string" and 72 or 0)
  end

  -- More than 8 (29 Oct 2026; 20 Adventurers made a bracket too tall to follow): round by round. Finished rounds as
  -- a line of winners, the round being played as cards two to a line, later rounds as a line each; byes in a line.
  local function roundByRound(st, cols)
    local open = false
    for ci, c in ipairs(cols) do
      local col = st.columns[c]
      local duels, byes, winners, finished = {}, {}, {}, true
      for _, m in ipairs(col.matches) do
        if m.a == false or m.b == false then
          local through = m.a == false and m.b or m.a
          if type(through) == "string" then byes[#byes + 1] = ns.Short(through) end
        else
          duels[#duels + 1] = m
          if type(m.w) == "string" then winners[#winners + 1] = ns.Short(m.w) else finished = false end
        end
      end
      local last = ci == #cols
      if open then
        -- A later round: how many duels, still to be decided.
        line(L.T_LATER:format(col.label, #duels == 1 and L.T_DUELS_1 or L.T_DUELS_N:format(#duels)), "ink2")
      elseif finished and not last then
        label(col.label)
        if #winners > 0 then line(L.T_WINNERS_LINE:format(table.concat(winners, ", "))) end
        if #byes > 0 then line(L.T_BYES_LINE:format(table.concat(byes, ", ")), "ink2") end
        rs:Skip(4)
      else
        -- The round being played (or the final, also once it is over).
        open = not finished
        label(col.label)
        local cw = math.floor((ns.Window.PAGE_W - 8 - 10) / 2)
        for j, m in ipairs(duels) do
          card(m, ((j - 1) % 2) * (cw + 10), rs.y + math.floor((j - 1) / 2) * (CARD_H + GAP), cw)
        end
        rs:Skip(math.ceil(#duels / 2) * (CARD_H + GAP) + 2)
        if #byes > 0 then line(L.T_BYES_LINE:format(table.concat(byes, ", ")), "ink2") end
        rs:Skip(4)
      end
    end
  end

  local champShown = false
  for _, st in ipairs(B and stages(B, view.format, view.seeds, view.done) or {}) do
    head(st.title)
    if st.columns then
      local cols = {}
      for c in pairs(st.columns) do cols[#cols + 1] = c end
      table.sort(cols)
      local first = st.columns[cols[1]]
      if first and #first.matches > 4 then roundByRound(st, cols)
      else bracket(st, cols, view.format == "single" and room() or nil) end
    elseif st.tables then
      for _, tb in ipairs(st.tables) do
        label(tb.name)
        for _, row in ipairs(tb.rows) do
          nRow = nRow + 1
          local rr = pf.rows:Get(nRow)
          if rr then
            rr.name:SetText(ns.Short(row.name))
            rr.wl:SetText(row.w .. "-" .. row.l)
            rr.adv:SetText(row.adv)
            rs:Place(rr, 18, 0)
          end
        end
        rs:Skip(8)
      end
    else
      for _, text in ipairs(st.rounds) do line(text) end
    end
    if st.champion and type(B.champion) == "string" then
      champShown = true
      pf.champ.name:SetText(ns.Short(B.champion))
      rs:Skip(4)
      rs:Place(pf.champ, 62, 6)
    end
    rs:Skip(6)
  end
  pf.champ:SetShown(champShown)
  pf.stageHeads:HideFrom(nHead + 1); pf.labels:HideFrom(nLab + 1); pf.cards:HideFrom(nCard + 1)
  pf.rows:HideFrom(nRow + 1); pf.texts:HideFrom(nText + 1); pf.links:HideFrom(nLink + 1)
  pf.rscroll:SetContentHeight(rs.y + 8)
  pf.art:Fit(rs.y)
end

ns.Pages:Register({ id = "tourney", label = L.NAV_TOURNEY, build = build, refresh = refresh,
  title = function() return L.TITLE_TOURNEY, L.SUB_TOURNEY end })
