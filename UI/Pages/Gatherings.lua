-- Gatherings (SPEC §6): its own page since 27 Oct 2026 (the Overview's section was crowded; the Overview keeps one
-- line about the next one). Left: Schedule, the week ahead and the upcoming Gatherings, each with its time, name and
-- answer count. Right: the chosen Gathering: its picture, who set it up, who is coming, who has not answered, and how
-- the reminder and the invites work. The data and ops are in Fellowship/Gatherings.lua.
local _, ns = ...
local L = ns.L
local UI, Theme = ns.UI, ns.Theme
local G = ns.Gatherings

local PIC_H = 112
-- U4: the week's day cards, four to a row. (80 high since U308: no Schedule button on them, the week fits whole.)
-- 90 high: three lines of what (two cut "Wailing Caverns: bring p..", the check of 22 Nov 2026 17:52). On the left
-- page since then (the owner, 26 Nov 2026: at 90 the week ran past the right page's foot under a chosen Gathering).
local DAY_H, DAY_GAP, DAY_COLS = 90, 6, 4

-- The class icons: beside a name, and alone on a day card's picture (14 were tiny there: the check of 29 Nov 2026,
-- shot 136).
local ICON, DAY_ICON = 16, 18

-- "You, Brannic, Elyra", each after their class icon, or "Nobody".
local function names(f, list, me)
  if #list == 0 then return L.G_NOBODY end
  local out = {}
  for _, n in ipairs(list) do
    local icon = ns.ClassIconMarkup(select(2, ns.Hero:ClassName(f, n)), ICON)
    local s = (icon ~= "" and icon .. " " or "") .. (n == me and L.YOU_LABEL or ns.Short(n))
    if n == me then table.insert(out, 1, s) else out[#out + 1] = s end -- you first
  end
  return table.concat(out, ", ")
end

-- Who answered what: { yes = {}, maybe = {}, no = {}, none = {} }, names sorted.
local function answers(f, g)
  local out = { yes = {}, maybe = {}, no = {}, none = {} }
  for name in pairs(f.members) do
    local a = g.answers[name]
    -- (A Fallen who never answered is not waited for: their journey ended; the audit of 1 Dec 2026.)
    if a or not (f.falls and ns.Challenges:Fallen(f, name)) then table.insert(out[a or "none"] or out.none, name) end
  end
  for _, l in pairs(out) do table.sort(l) end
  return out
end

-- A Gathering's answers, { words, value }: the same words on its buttons (the card, the Inbox, the ask) as in its lists
-- (the check of 29 Nov 2026, shot 253: Yes / Maybe / No over Coming / Not coming).
ns.GATHER_ANSWERS = { { L.G_COMING, "yes" }, { L.G_MAYBE, "maybe" }, { L.G_NOT_COMING, "no" } }

-- A Gathering's card: its picture with when and what on it, who set it up, your Coming / Maybe / Can't come, and who is
-- coming, maybe, can't come or has not answered. The book's right page shows the chosen one, the game's calendar one for
-- each Gathering of a day (§10.7, the owner's pick after the check of 23 Nov 2026: "The book's own Gathering card in the
-- panel"). card:Fill(f, g, me) draws g and returns the card's height.
function ns.GatherCard(parent, width)
  local card = CreateFrame("Frame", nil, parent)
  card:SetWidth(width)
  local band = CreateFrame("Frame", nil, card)
  band:SetSize(width, PIC_H)
  band.art = band:CreateTexture(nil, "ARTWORK")
  local fade = band:CreateTexture(nil, "ARTWORK", nil, 2)
  UI.FramePicture(band, band.art, fade)
  UI.SetGradient(fade, "VERTICAL", { 0.055, 0.03, 0.01, 0.9 }, { 0.055, 0.03, 0.01, 0.05 })
  band.when = UI.Text(band, 12, "E8C878")
  band.when:SetPoint("BOTTOMLEFT", 14, 34)
  band.what = UI.Text(band, 19, "goldText", "title")
  band.what:SetPoint("BOTTOMLEFT", 14, 10); band.what:SetWidth(width - 28)
  band.what:SetShadowOffset(0, -1); band.what:SetShadowColor(0, 0, 0, 1)
  card.band = band
  card.by = UI.WrapText(card, 13, "ink", width, "book")
  -- Camp before a dungeon (U330): what the fellowship can bring to a campfire before it, a link to Our camp.
  card.camp = UI.TextButton(card, "", function()
    local W = ns.Window
    local pf = W.pageFrames and W.pageFrames.crafting
    if pf then pf.pick = "camp" end
    W:ShowPage("crafting")
  end, "link", 13)
  card.answer = UI.Choice(card, ns.GATHER_ANSWERS,
    function() return card.g and card.g.answers[ns.Me()] end,
    function(v) if card.g then G:Answer(card.g.id, v) end end)
  card.whoHead = UI.SectionHeader(card, width)
  card.whoHead:SetText(L.G_WHO_HEAD)
  card.who = {}
  for i, key in ipairs({ "yes", "maybe", "no", "none" }) do
    local row = CreateFrame("Frame", nil, card)
    row:SetWidth(width)
    row.k = UI.Text(row, 13, "ink", "title")
    row.k:SetPoint("TOPLEFT")
    row.v = UI.WrapText(row, 13, "ink", width - 120, "book")
    row.v:SetPoint("TOPLEFT", 120, 0) -- (past the longest answer, "No answer yet": 90 wide)
    row.key = key
    card.who[i] = row
  end
  function card:Fill(f, g, me)
    self.g = g
    local r = UI.Stack(self)
    local pw, ph = width - 2 * UI.PIC_INSET, PIC_H - 2 * UI.PIC_INSET
    if not (g.key and ns.SetDungeonArt(band.art, g.key, pw, ph)) then
      ns.Pages:SetChapterArt(band.art, ns.Pages:ArtOf(f, ns.Journey:CurrentIndex(f)), pw, ph, 0.5)
    end
    band.when:SetText(G.When(g.at))
    band.what:SetText(G.What(g))
    r:Place(band, PIC_H, 10)
    self.by:SetText(L.G_BY:format(g.by == me and L.YOU_LABEL or ns.Short(g.by)))
    r:Place(self.by, self.by:GetStringHeight(), 8)
    local camp = g.key and ns.Camp:BeforeLine(f)
    self.camp:SetShown(camp ~= nil)
    if camp then
      self.camp:SetLabel(L.CAMP_BEFORE:format(camp))
      r:Place(self.camp, 24, 6)
    end
    self.answer:Refresh()
    r:Place(self.answer, 26, 4)
    r:Skip(10)
    r:Place(self.whoHead, 29, 6)
    local a = answers(f, g)
    local label = { yes = L.G_COMING, maybe = L.G_MAYBE, no = L.G_NOT_COMING, none = L.G_NOT_ANSWERED }
    for _, row in ipairs(self.who) do
      row.k:SetText(label[row.key])
      row.v:SetText(names(f, a[row.key], me))
      local h = math.max(18, row.v:GetStringHeight())
      row:SetHeight(h)
      r:Place(row, h, 6)
    end
    self:SetHeight(r.y)
    return r.y
  end
  return card
end

local function build(pf)
  local W = ns.Window
  local width = W.PAGE_W - 8
  pf.lscroll = UI.Scroll(pf.left)
  pf.lscroll:SetAllPoints()
  local Lc = pf.lscroll.child
  -- (On the day and hour of the week when most Adventurers play, when the day cards know one: U122.)
  pf.new = UI.TextButton(Lc, L.G_SCHEDULE, function() ns.GatherForm:Open(pf.bestDay, pf.bestHour) end, "primary")
  pf.head = UI.SectionHeader(Lc, width)
  pf.head:SetText(L.G_UPCOMING)
  pf.rows = UI.Pool(function()
    -- Each Gathering a light card, as every row in the book (the style guide's cards; the check of 29 Nov 2026, shot
    -- 136: the Achievements window's gold parchment was a third card look): its picture (the dungeon, or a campfire) in
    -- the thin gold line of a picture in a page, the text beside it. The chosen one is the card's own chosen look. A
    -- click chooses it.
    local r = UI.Card(Lc, "bookEdge", "Button")
    r:SetWidth(width)
    local pic = CreateFrame("Frame", nil, r)
    pic:SetSize(44, 44); pic:SetPoint("TOPLEFT", 14, -12)
    r.icon = pic:CreateTexture(nil, "ARTWORK")
    UI.FramePicture(pic, r.icon)
    r.what = UI.WrapText(r, 13, "ink", width - 84, "title")
    r.what:SetPoint("TOPLEFT", 70, -10)
    r.line = UI.Text(r, 11, "ink2")
    -- (The answers only in the detail, U193, the owner, 14 Nov 2026: they were on each row too.)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 3, -3); hl:SetPoint("BOTTOMRIGHT", -3, 3); hl:SetColorTexture(1, 0.9, 0.6, 0.08)
    r:SetScript("OnClick", function() if r.g then pf.gid = r.g.id; W:Refresh() end end)
    return r
  end)
  pf.none = UI.SketchLine(Lc, width, "EmptyGatherings")
  pf.none:SetText(L.G_NONE)

  pf.rscroll = UI.Scroll(pf.right)
  pf.rscroll:SetAllPoints()
  -- The campfire under the right page's text where there is room (with nothing chosen, How it works stood alone there).
  pf.art = UI.PageArt(pf.rscroll, "Gatherings")
  local R = pf.rscroll.child
  pf.card = ns.GatherCard(R, width) -- the chosen Gathering
  -- Says what it cancels, on its own line under the card (the check of 29 Nov 2026, shot 253: "Cancel" beside the
  -- answers read as taking your answer back). A dark button that asks first (the style guide's buttons), its words
  -- light (red words on the dark button hardly read: shots 136, 256).
  pf.cancel = UI.TextButton(R, L.G_CANCEL, function()
    local g = pf.g
    if g then W:Confirm(L.G_CANCEL_CONFIRM:format(G.What(g)), L.G_CANCEL, function() G:Cancel(g.id) end) end
  end, "plain", 12)
  -- The week ahead (M25). U4 (the checks of 29 Oct and 1 Nov 2026): seven day cards like the game's calendar, each
  -- with the day, the first Gathering's dungeon picture behind it, its time and what, and the class icons of who is
  -- coming. A click chooses its Gathering, or on an empty day schedules one then (U308: seven Schedule buttons went;
  -- the page keeps its own). On the left page under Schedule (the owner, 26 Nov 2026).
  pf.weekHead = UI.SectionHeader(Lc, width)
  pf.weekHead:SetText(L.G_WEEK_HEAD)
  pf.week = {}
  local dw = math.floor((width - (DAY_COLS - 1) * DAY_GAP) / DAY_COLS)
  pf.dayW = dw
  for i = 1, ns.GatherForm.DAYS_SHOWN do
    local d = UI.Card(Lc, "bookEdge", "Button")
    d:SetSize(dw, DAY_H)
    d.n = i - 1
    d.art = d:CreateTexture(nil, "BACKGROUND", nil, 1)
    d.art:SetPoint("TOPLEFT", 3, -3); d.art:SetPoint("BOTTOMRIGHT", -3, 3)
    d.fade = d:CreateTexture(nil, "BACKGROUND", nil, 2)
    d.fade:SetAllPoints(d.art)
    UI.SetGradient(d.fade, "VERTICAL", { 0.04, 0.025, 0.01, 0.92 }, { 0.04, 0.025, 0.01, 0.55 })
    d.day = UI.Text(d, 12, "ink", "title")
    d.day:SetPoint("TOPLEFT", 8, -7); d.day:SetWidth(dw - 14)
    d.what = UI.WrapText(d, 11, "ink", dw - 14)
    d.what:SetPoint("TOPLEFT", 8, -25); if d.what.SetMaxLines then d.what:SetMaxLines(3) end
    d.who = UI.Text(d, 11, "ink") -- (small print on the picture: class icons, a name where the game has none)
    d.who:SetPoint("BOTTOMLEFT", 7, 7); d.who:SetWidth(dw - 12); d.who:SetWordWrap(false)
    local hl = d:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(d.art); hl:SetColorTexture(1, 0.9, 0.6, 0.08)
    d:SetScript("OnClick", function()
      if d.g then pf.gid = d.g.id; W:Refresh() else ns.GatherForm:Open(d.n, d.busy) end
    end)
    UI.Tooltip(d, function() return not d.g and L.G_SCHEDULE or nil end)
    pf.week[i] = d
  end
  pf.howHead = UI.SectionHeader(R, width)
  pf.howHead:SetText(L.G_HOW_HEAD)
  pf.how = UI.WrapText(R, 13, "ink2", width, "book")
end

local function refresh(pf, ctx)
  local f = ctx.f
  if not f then return end
  local me = ctx.me
  local list = G:Upcoming(f)
  -- (Viewing another character's fellowship this page keeps Schedule, the answers and Cancel: the alt answers and plans
  -- runs as that character, Fellowship:DoAs; the owner's pick after the check of 28 Nov 2026, "Gatherings and runs",
  -- kept on 29 Nov 2026 over suggestion 6's read only.)
  -- The chosen one: only a click remembers one (pf.gid); otherwise it is the soonest, also when an earlier one arrives
  -- later (the tour showed a later one while an earlier one was listed).
  local chosen
  for _, g in ipairs(list) do if g.id == pf.gid then chosen = g end end
  chosen = chosen or list[1]
  pf.g = chosen

  -- Left: Schedule, the week ahead, then the upcoming Gatherings (the week first, always whole; a long list scrolls
  -- under it: the owner's pick of 26 Nov 2026).
  local s = UI.Stack(pf.lscroll.child)
  s:Place(pf.new, 30, 12)
  s:Place(pf.weekHead, 29, 6)
  local GF = ns.GatherForm
  local byDay = {}
  for _, g in ipairs(list) do
    local d = GF.DayOf(g.at)
    if d then byDay[d] = byDay[d] or {}; table.insert(byDay[d], g) end
  end
  local y0 = s.y
  pf.bestDay, pf.bestHour = nil, nil
  local most, weeks = 0, 0
  for i, d in ipairs(pf.week) do
    local items = byDay[d.n]
    local g = items and items[1]
    d.g, d.more = g, items and #items - 1 or 0
    d.day:SetText(GF.DayText(d.n))
    -- U122: the hour most of you play that day (an empty day says it; a click schedules at that hour).
    local h, many, w = G:Busiest(f, d.n)
    d.busy = h
    if h and (many > most or many == most and w > weeks) then pf.bestDay, pf.bestHour, most, weeks = d.n, h, many, w end
    d.what:SetShown(g ~= nil or h ~= nil); d.who:SetShown(g ~= nil)
    d.art:SetShown(g ~= nil); d.fade:SetShown(g ~= nil)
    if g then
      -- Its dungeon's picture, else the chapter's (something else, a campfire), with light words over it.
      local pw, ph = pf.dayW - 6, DAY_H - 6
      if not (g.key and ns.SetDungeonArt(d.art, g.key, pw, ph)) then
        ns.Pages:SetChapterArt(d.art, ns.Pages:ArtOf(f, ns.Journey:CurrentIndex(f)), pw, ph, 0.5)
      end
      -- The first one's time and what (SPEC), +N for the day's others: all of them ran past three lines (the check of
      -- 22 Nov 2026 19:43, three on one day).
      local more = d.more > 0 and "  " .. L.FACES_MORE:format(d.more) or ""
      d.what:SetText(L.G_WEEK_ITEM:format(date("%H:%M", g.at), G.What(g)) .. more)
      local icons = {}
      -- (Their name where the game has no icon for their class.)
      for _, who in ipairs(answers(f, g).yes) do
        local icon = ns.ClassIconMarkup(select(2, ns.Hero:ClassName(f, who)), DAY_ICON)
        icons[#icons + 1] = icon ~= "" and icon or ns.Short(who)
      end
      d.who:SetText(#icons > 0 and table.concat(icons, " ") or L.G_DAY_NOBODY)
      d.day:SetTextColor(Theme:RGBA("E8C878")); d.what:SetTextColor(1, 1, 1); d.who:SetTextColor(Theme:RGBA("chipText"))
    else
      d.day:SetTextColor(Theme:RGBA("ink2"))
      if h then d.what:SetText(L.G_BUSY:format(many, ("%02d:00"):format(h))); d.what:SetTextColor(Theme:RGBA("ink")) end
    end
    d:SetSelected(g ~= nil and g == chosen)
    local col, row = (i - 1) % DAY_COLS, math.floor((i - 1) / DAY_COLS)
    d:ClearAllPoints(); d:SetPoint("TOPLEFT", pf.lscroll.child, "TOPLEFT", col * (pf.dayW + DAY_GAP), -(y0 + row * (DAY_H + DAY_GAP)))
    d:Show()
  end
  s:Skip(math.ceil(#pf.week / DAY_COLS) * (DAY_H + DAY_GAP) + 8)
  -- How many, so one under the page's foot is never silently missing (the check of 29 Nov 2026, 19:18: tomorrow's run
  -- below the fold, "Upcoming" over today's alone).
  pf.head:SetText(#list > 1 and (L.G_UPCOMING .. "  ·  " .. #list) or L.G_UPCOMING)
  s:Place(pf.head, 29, 6)
  local n = 0
  for i, g in ipairs(list) do
    local r = pf.rows:Get(i)
    if not r then break end
    n = i
    r.g = g
    r.what:SetText(L.G_WHEN_WHAT:format(G.When(g.at), G.What(g)))
    local inner = 44 - 2 * UI.PIC_INSET
    if not (g.key and ns.SetDungeonArt(r.icon, g.key, inner, inner)) then
      r.icon:SetTexture("Interface\\Icons\\Spell_Fire_Fire"); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    local top = 10 + r.what:GetStringHeight() + 2
    r.line:ClearAllPoints(); r.line:SetPoint("TOPLEFT", 70, -top)
    r.line:SetText(G.Line(g, f))
    local h = math.max(68, top + 16 + 8)
    r:SetHeight(h)
    s:Place(r, h, 8)
  end
  pf.rows:HideFrom(n + 1)
  pf.none:SetShown(#list == 0)
  if #list == 0 then s:Place(pf.none, pf.none.h, 4) end
  pf.lscroll:SetContentHeight(s.y + 8)

  -- Right: the chosen Gathering, and how Gatherings work.
  for _, r in ipairs(pf.rows.items) do r:SetSelected(r:IsShown() and chosen ~= nil and r.g == chosen) end
  local r = UI.Stack(pf.rscroll.child)
  local has = chosen ~= nil
  pf.card:SetShown(has)
  pf.cancel:SetShown(has and G:CanCancel(f, chosen))
  if has then
    r:Place(pf.card, pf.card:Fill(f, chosen, me), 8)
    if pf.cancel:IsShown() then r:Place(pf.cancel, 28, 10) end
  end
  r:Place(pf.howHead, 29, 6)
  local host = has and G:Host(f, chosen)
  local how = L.G_HOW_NONE
  if has then how = host == me and L.G_HOW_YOU or L.G_HOW:format(host and ns.Short(host) or L.G_HOST_NONE) end
  pf.how:SetText(how)
  r:Place(pf.how, pf.how:GetStringHeight(), 8)
  pf.rscroll:SetContentHeight(r.y + 8)
  -- Under How it works where there is room (a bare right page with nothing planned).
  pf.art:Fit(r.y)
end

ns.Pages:Register({ id = "gatherings", label = L.NAV_GATHERINGS, build = build, refresh = refresh,
  title = function() return L.TITLE_GATHERINGS, L.SUB_GATHERINGS end })
