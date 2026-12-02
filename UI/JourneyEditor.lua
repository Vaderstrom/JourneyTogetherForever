-- The journey editor (SPEC §4.11; 28 Oct 2026): one editor for Create a Fellowship ("Your own journey") and Journey
-- Admin. Left page: the road, a ruler of every chapter's levels with a gold mark between each two chapters (drag it
-- to move the level they share), Split / Merge / Remove, and a row per chapter with its dungeons as chips. Right
-- page, in tabs: the chosen chapter (name, floor and cap, its dungeons with role and bosses), the shelf of every
-- dungeon, and the whole journey (Start over, Import). Drag a dungeon from the shelf or a chapter onto a chapter row (or onto this chapter's list) to put it
-- there; drag it onto the shelf to take it out. Everything can also be done with clicks.
-- The editor changes a journey only through its source (see JED.New): Create edits its own copy, Journey Admin a
-- draft. Every frame is made when the page is built, so nothing is created during combat (the drag ghost too).
local _, ns = ...
local L = ns.L
local UI, Theme = ns.UI, ns.Theme
local JE = ns.JourneyEdit

local JED = { ROW_X = 56, ROW_CHIPS = 27 } -- a chapter card: where its name and its dungeons start
ns.JourneyEditor = JED

local FLAT = { bgFile = ns.WHITE, edgeFile = ns.WHITE, edgeSize = 1 }
-- (The editor shows a dungeon on its own chapter, so the Bridge role reads from that side: "Also in the chapter before";
-- everywhere else it is "From the next chapter", #74 of the check of 26 Nov 2026.)
local ROLE_NAME = { m = "ROLE_MANDATORY", b = "ROLE_BRIDGE_OWN", o = "ROLE_OPTIONAL" }
-- A chip's look by the dungeon's role: Mandatory in dark leather with gold, Bridge with a blue edge, Optional pale.
local ROLE_LOOK = { m = { "band2", 1, "goldText", "goldText" }, b = { "band2", 0.8, "2E6FA8", "chipText" },
  o = { "page2", 0.95, "line", "ink2" } }

local function cursor(frame)
  local x, y = GetCursorPosition()
  local s = frame:GetEffectiveScale()
  return x / s, y / s
end

local function paint(b, bg, bgA, border, text)
  b:SetBackdropColor(Theme:RGBA(bg, bgA)); b:SetBackdropBorderColor(Theme:RGBA(border)); b.text:SetTextColor(Theme:RGBA(text))
end

-- A text's whole width, also where SetWidth cuts it.
local function full(fs) return fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth() end

-- A dungeon chip: drag it somewhere, or click it. b.item = { base = key } (on the shelf) or { key = placement }.
local function chip(parent, ed, onClick)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetBackdrop(FLAT)
  b:SetHeight(20)
  b.text = UI.Text(b, 12, nil, "body")
  b.text:SetPoint("LEFT", 6, 0)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(); hl:SetColorTexture(1, 0.85, 0.45, 0.18)
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function() ed:BeginDrag(b.item, b.text:GetText()) end)
  b:SetScript("OnDragStop", function() ed:EndDrag() end)
  b:SetScript("OnClick", function() if onClick then onClick(b) end end)
  b:SetScript("OnEnter", function()
    if ed.drag or not b.tip then return end
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    GameTooltip:SetText(b.tip[1])
    for i = 2, #b.tip do GameTooltip:AddLine(b.tip[i], 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

-- Builds the editor on two frames, `left` and `right` (each a page's area for it, lw and rw wide).
-- src = {
--   journey() -> the journey to show, edit(fn, quiet) -> fn(journey) on the editable copy, then a redraw unless quiet,
--   replace(journey) -> a whole new journey (Start over, Import), sel() / setSel(i) -> the chosen chapter,
--   importHint (optional), afterChapter(stack) and afterJourney(stack) (optional: more in the This chapter and Whole
--   journey tabs, Journey Admin's milestones and its goals button; their frames go on ed.panes.chapter and
--   ed.panes.journey), wholeLines (optional: { { label, onClick, text } }, more lines like Import's after it: Journey
--   Admin's Export),
-- }
-- src.spread: the ruler runs across both pages (Journey Admin, 28 Oct 2026: wider, easier to drag), and the right
-- page's content starts under it.
-- The whole editor at 80% (the owner after the check of 30 Nov 2026, Journey Admin: "Make everything much smaller in
-- scale so that you don't need to scroll to much"): its ruler, buttons, chapter rows, dungeon chips and the right page's
-- tabs, in Book and Frame, Create's chapter editor too. Drawn on holders filling the given frames at this scale, as wide
-- as them in their own units; every length below is in those units.
JED.SCALE = 0.8
local SPINE = 52 / JED.SCALE -- between the left page's area and the right page's (each page keeps a 26 margin)
local GAP = 12 -- between the ruler's plate and the right page's content
-- The right page's tabs (30 Oct 2026: it was one long scroll, and Journey Admin's Publish lay under every dungeon).
local TABS = { "chapter", "shelf", "journey" }
local TABS_H = 28 + 10 -- the tabs and the room under them

-- The tabs at the right page's top (under the plate across both pages), the scrolling tab under them.
-- (On a page wider than the right pane was laid out for, Journey Admin in full screen, the pane sits in its middle.)
local function placeRight(ed)
  local x = ed.rightX or 0
  ed.tabs:ClearAllPoints(); ed.tabs:SetPoint("TOPLEFT", ed.rightPage, "TOPLEFT", x, -ed.drop)
  ed.rscroll:ClearAllPoints()
  ed.rscroll:SetPoint("TOPLEFT", x, -(ed.drop + TABS_H)); ed.rscroll:SetPoint("BOTTOMRIGHT", -x, 0)
end

-- The ruler's look (29 Oct 2026; Create's journey views use it too). It lies on one of the book's cards (UI.Card,
-- the rounded frame of the Overview and the dungeon cards: the leather plate looked out of place inside the book).
-- Across both pages the card bends with the fold: p:SetFold(x) shades it there like the pages. The track is the
-- book's bar (UI.Bar): dark and inset with a thin gold edge; each chapter's part has a highlight along its top
-- (JED.Shine). plate.ruler is the track, `width` - 2 * PLATE_PAD wide.
local PLATE_PAD, PLATE_TOP, PLATE_BELOW = 12, 12, 26 -- PLATE_BELOW: room for the level numbers under the track
local FOLD_W = 14 -- each side of the fold's shade
JED.PLATE_PAD = PLATE_PAD

-- The ruler's last level: the game's cap (60), or the journey's last cap when it reaches higher; one more after a last
-- chapter of one level there (60-60), so its part has room of its own (the check of 26 Nov 2026, #71: it lay on the
-- end of the chapter before, and its lens hid that chapter).
function JED.RulerTop(j)
  local last = j.chapters[#j.chapters]
  local top = math.max(ns.LevelCap(), last and last.cap or 0)
  if last and #j.chapters > 1 and last.floor == top and last.cap == top then top = top + 1 end
  return top
end

function JED.Plate(parent, width, rulerH, below)
  local p = UI.Card(parent)
  p:SetSize(width, PLATE_TOP + rulerH + (below or PLATE_BELOW))
  local r = CreateFrame("Frame", nil, p)
  r:SetSize(width - 2 * PLATE_PAD, rulerH)
  r:SetPoint("TOPLEFT", PLATE_PAD, -PLATE_TOP)
  local edge = UI.Solid(r, "BACKGROUND", "B8903C", 1, -2)
  edge:SetPoint("TOPLEFT", -1, 1); edge:SetPoint("BOTTOMRIGHT", 1, -1)
  UI.Solid(r, "BACKGROUND", "2A1C10", 1, -1):SetAllPoints()
  p.ruler = r
  -- A new width for the plate; returns the track's.
  function p:Fit(w)
    self:SetWidth(w); r:SetWidth(w - 2 * PLATE_PAD)
    return w - 2 * PLATE_PAD
  end
  -- The fold's shade (hidden until p:SetFold(x), `x` from the plate's left edge).
  p.fold = {
    UI.GradientTex(p, "BORDER", "HORIZONTAL", { "dark", 0 }, { "dark", 0.22 }),
    UI.GradientTex(p, "BORDER", "HORIZONTAL", { "dark", 0.22 }, { "dark", 0 }),
  }
  for _, t in ipairs(p.fold) do t:SetWidth(FOLD_W); t:Hide() end
  -- (nil: no fold under it, on the flat sheet.)
  function p:SetFold(x)
    local a, b = self.fold[1], self.fold[2]
    a:SetShown(x ~= nil); b:SetShown(x ~= nil)
    if not x then return end
    a:ClearAllPoints(); a:SetPoint("TOPRIGHT", self, "TOPLEFT", x, -3); a:SetPoint("BOTTOMRIGHT", self, "BOTTOMLEFT", x, 3)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", self, "TOPLEFT", x, -3); b:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", x, 3)
  end
  return p
end

-- A chapter's part of the ruler: on `owner`, over the texture `fill`, a highlight along its top third and a dark
-- inset line at its edge (as on UI.Bar). Returns both, to be shown and hidden with the part.
function JED.Shine(owner, fill, height)
  local shine = owner:CreateTexture(nil, "ARTWORK", nil, 2)
  shine:SetColorTexture(1, 1, 1, 0.28)
  shine:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, -1); shine:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, -1)
  shine:SetHeight(math.max(1, math.floor((height - 2) / 3)))
  local shade = owner:CreateTexture(nil, "ARTWORK", nil, 3)
  shade:SetColorTexture(0, 0, 0, 0.4)
  shade:SetPoint("TOPLEFT", fill); shade:SetPoint("TOPRIGHT", fill); shade:SetHeight(1)
  return shine, shade
end

local RULER_H = 12 -- (20 while the numbers stood in the parts; slim since they are on the strip)
-- The chapters' numbers on a light strip under the track, dark, each under its part; the gold marks on the track only
-- (suggestion 7 of the check of 29 Nov 2026 19:18, shot 278: on the parts XIII and XIV were pale on purple and blue, and
-- the narrow ones had no room between the marks' gems). STRIP_GAP: between the track and the strip.
local STRIP_H, STRIP_GAP, NUM_GAP = 12, 1, 4 -- NUM_GAP: the least room between two numbers
JED.STRIP_H = STRIP_H
local BELOW = STRIP_GAP + STRIP_H + PLATE_BELOW - 3 -- the strip, the level marks and numbers under it
local PLATE_H = PLATE_TOP + RULER_H + BELOW
local TOOLS_Y = PLATE_H + 12 -- Split / Merge / Remove, under the plate

function JED.New(left, right, lw, rw, src)
  local W = ns.Window
  local function hold(f)
    local h = CreateFrame("Frame", nil, f)
    h:SetScale(JED.SCALE); h:SetPoint("TOPLEFT"); h:SetPoint("BOTTOMRIGHT")
    return h
  end
  left, right, lw, rw = hold(left), hold(right), math.floor(lw / JED.SCALE), math.floor(rw / JED.SCALE)
  local ed = { src = src, lw = lw, rw = rw, spread = src.spread, leftPage = left, rightPage = right }

  ---------------------------------------------------------------------------
  -- Left page: the ruler on its plate, Split / Merge / Remove, the chapters.
  ---------------------------------------------------------------------------
  ed.plate = JED.Plate(left, src.spread and (lw + rw + SPINE) or lw, RULER_H, BELOW)
  ed.plate:SetPoint("TOPLEFT", 0, -2)
  ed.ruler = ed.plate.ruler
  ed.rulerW = ed.ruler:GetWidth()
  ed.strip = UI.Solid(ed.ruler, "BACKGROUND", "FFF8E6", 0.85)
  ed.strip:SetPoint("TOPLEFT", ed.ruler, "BOTTOMLEFT", 0, -STRIP_GAP)
  ed.strip:SetPoint("TOPRIGHT", ed.ruler, "BOTTOMRIGHT", 0, -STRIP_GAP)
  ed.strip:SetHeight(STRIP_H)
  ed.segs = {}
  for i = 1, ns.Journey.MAX_CHAPTERS do
    local seg = CreateFrame("Button", nil, ed.ruler)
    -- The chosen chapter: a bright edge around its part.
    seg.ring = UI.Solid(seg, "BACKGROUND", "FFE08A")
    seg.ring:SetPoint("TOPLEFT", -1, 1); seg.ring:SetPoint("BOTTOMRIGHT", 1, -1)
    seg.tex = seg:CreateTexture(nil, "ARTWORK")
    seg.tex:SetAllPoints(); seg.tex:SetTexture(ns.WHITE)
    JED.Shine(seg, seg.tex, RULER_H)
    -- The chapter's number on the strip under its part: dark ink on the light strip in every theme (not UI.Text, whose
    -- ink follows the theme's paper).
    seg.n = seg:CreateFontString(nil, "OVERLAY")
    seg.n:SetFont(Theme.FONT_TITLE, 11, "")
    seg.n:SetTextColor(ns.Hex("2A1C10"))
    seg.n:SetPoint("TOP", seg, "BOTTOM", 0, -(STRIP_GAP + 1))
    seg.layoutGround = { 1, 0.97, 0.9 } -- (the layout check measures the number against the strip, not the paper)
    seg:SetScript("OnClick", function() src.setSel(seg.i) end)
    -- Pointing at a part names its chapter and levels.
    seg:SetScript("OnEnter", function(self)
      local c = self.c
      if not c then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(L.CHAPTER_ROMAN:format(ns.Journey.Roman(self.i)) .. ": " .. (c.name or ""), 1, 1, 1)
      GameTooltip:AddLine(L.CH_LEVELS:format(c.floor, c.cap), 0.9, 0.8, 0.6)
      GameTooltip:Show()
    end)
    seg:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ed.segs[i] = seg
  end
  -- Level marks under the strip: a short one every 5 levels, a long one every 10, up to the game's cap (marks past
  -- the ruler's end are hidden).
  ed.marks = {}
  for v = 5, ns.LevelCap(), 5 do
    local m = UI.Solid(ed.ruler, "BORDER", "ink2", 0.7)
    m:SetWidth(1); m:SetHeight(v % 10 == 0 and 6 or 3)
    ed.marks[#ed.marks + 1] = { tex = m, v = v }
  end
  -- The marks between chapters: drag one to move the level two chapters share.
  ed.handles = {}
  for i = 1, ns.Journey.MAX_CHAPTERS - 1 do
    local h = CreateFrame("Button", nil, ed.ruler)
    -- (On the track only, clear of the numbers' strip under it.)
    h:SetSize(14, 20) -- (the grip taller than the mark it holds)
    h:SetFrameLevel(ed.ruler:GetFrameLevel() + 5)
    local mark = UI.RulerMark(h, "goldText", RULER_H)
    h.mark = mark
    mark:SetPoint("CENTER"); mark:SetFrameLevel(h:GetFrameLevel() - 1) -- (under the handle's light on hover)
    local hl = h:CreateTexture(nil, "HIGHLIGHT")
    hl:SetSize(14, RULER_H + 2); hl:SetPoint("CENTER"); hl:SetColorTexture(1, 0.9, 0.5, 0.35)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() ed:BeginDrag({ boundary = h.i }) end)
    h:SetScript("OnDragStop", function() ed:EndDrag() end)
    h:SetScript("OnEnter", function() ed:HandleTip(h) end)
    h:SetScript("OnLeave", function() if not ed.drag then GameTooltip:Hide() end end)
    ed.handles[i] = h
  end
  -- The levels: every 10 (10, 20 ... the cap), and where the journey starts (1 with the Prologue).
  ed.ticks = {}
  for v = 0, ns.LevelCap(), 10 do
    local t = UI.Text(ed.plate, 11, "ink2", "body", "CENTER")
    t:SetText(v)
    ed.ticks[#ed.ticks + 1] = { fs = t, v = v }
  end
  local function act(fn) return function() src.edit(function(j) fn(j, src.sel()) end) end end
  ed.split = UI.TextButton(left, L.ED_SPLIT, function()
    local n
    src.edit(function(j) n = JE.Split(j, src.sel()) end)
    if n then src.setSel(n) end
  end, "plain", 12)
  ed.split:SetPoint("TOPLEFT", 0, -TOOLS_Y)
  ed.merge = UI.TextButton(left, L.ED_MERGE, act(JE.Merge), "plain", 12)
  ed.merge:SetPoint("LEFT", ed.split, "RIGHT", 4, 0)
  ed.remove = UI.TextButton(left, L.ED_REMOVE, function()
    src.edit(function(j) JE.RemoveChapter(j, src.sel()) end)
    src.setSel(math.max(1, src.sel() - 1))
  end, "plain", 12) -- (the dark game button as Split and Merge: its light red words on dark red did not read, shot 145)
  ed.remove:SetPoint("LEFT", ed.merge, "RIGHT", 4, 0)
  ed.hint = UI.WrapText(left, 12, "ink2", lw, "book")
  ed.hint:SetPoint("TOPLEFT", 0, -(TOOLS_Y + 34))
  ed.hint:SetText(L.ED_HINT)
  ed.list = UI.Scroll(left)
  ed.list:SetPoint("TOPLEFT", 0, -(TOOLS_Y + 38 + math.max(16, ed.hint:GetStringHeight()) + 6)); ed.list:SetPoint("BOTTOMRIGHT")
  -- Each chapter a light card, as the Chapter page's To do rows (the owner after the check of 28 Nov 2026 19:09, shot
  -- 155: "Very dark background. You need to add lighter frames for each chapter ... like picture 156"); the chosen one
  -- the card's chosen look, the one under a dragged dungeon tinted gold.
  ed.rows = UI.Pool(function()
    local row = UI.Card(ed.list.child, "line", "Button")
    row:SetWidth(lw - 10)
    row.bg = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    row.bg:SetPoint("TOPLEFT", 3, -3); row.bg:SetPoint("BOTTOMRIGHT", -3, 3); row.bg:SetTexture(ns.WHITE)
    row.sw = row:CreateTexture(nil, "ARTWORK")
    row.sw:SetSize(10, 10); row.sw:SetPoint("TOPLEFT", 9, -10); row.sw:SetTexture(ns.WHITE)
    row.n = UI.Text(row, 12, "ink2")
    row.n:SetPoint("TOPLEFT", 25, -8)
    row.name = UI.Text(row, 13, "ink")
    row.name:SetPoint("TOPLEFT", JED.ROW_X, -7); row.name:SetWidth(lw - 150)
    row.range = UI.Text(row, 12, "ink2", "body", "RIGHT")
    row.range:SetPoint("TOPRIGHT", -10, -8)
    row.none = UI.Text(row, 12, "ink2")
    row.none:SetPoint("TOPLEFT", JED.ROW_X, -JED.ROW_CHIPS); row.none:SetText(L.ED_NO_DUNGEONS)
    row.chips = UI.Pool(function() return chip(row, ed, function() src.setSel(row.i) end) end)
    row:SetSelected(true); row:SetSelected(false) -- (its chosen look made now: never in a fight, when a redraw picks it)
    row:SetScript("OnClick", function() src.setSel(row.i) end)
    return row
  end)

  ---------------------------------------------------------------------------
  -- Right page, in three tabs: This chapter (its name, floor and cap, its dungeons, and what the source adds), Every
  -- dungeon (the shelf) and Whole journey (Start over, Import, and what the source adds). Each tab is a pane in the
  -- scrolling area; only the open one shows.
  ---------------------------------------------------------------------------
  ed.tab = "chapter"
  ed.tabs = UI.Tabs(right, { { L.ED_TAB_CHAPTER, "chapter" }, { L.ED_SHELF, "shelf" }, { L.ED_TAB_JOURNEY, "journey" } },
    function() return ed.tab end, function(v) ed:ShowTab(v) end, rw)
  ed.rscroll = UI.Scroll(right)
  ed.drop = src.spread and (PLATE_H + GAP) or 0
  placeRight(ed)
  ed.panes = {}
  for _, k in ipairs(TABS) do
    local p = CreateFrame("Frame", nil, ed.rscroll.child)
    p:SetPoint("TOPLEFT"); p:SetSize(rw, 1)
    ed.panes[k] = p
  end
  local R, S, J = ed.panes.chapter, ed.panes.shelf, ed.panes.journey
  ed.chHead = UI.SectionHeader(R, rw)
  ed.nameLabel = UI.Text(R, 13, "ink2")
  ed.nameLabel:SetText(L.CHAPTER_NAME)
  ed.name = UI.EditBox(R, rw, 48, "")
  ed.name.edit:HookScript("OnTextChanged", function(eb, user)
    if user then src.edit(function(j) JE.Rename(j, src.sel(), eb:GetText()) end, true) end
  end)
  ed.name.edit:HookScript("OnEditFocusLost", function() W:Refresh() end)
  local function bound(setter, dir)
    return function()
      src.edit(function(j)
        local i = src.sel()
        local c = j.chapters[i]
        setter(j, i, (setter == JE.SetFloor and c.floor or c.cap) + dir)
      end)
    end
  end
  local function current(key) return function() local j = src.journey(); local c = j and j.chapters[src.sel()]; return c and c[key] or "" end end
  ed.floorLabel = UI.Text(R, 13, "ink2"); ed.floorLabel:SetText(L.FLOOR)
  ed.floor = UI.Stepper(R, bound(JE.SetFloor, -1), bound(JE.SetFloor, 1), current("floor"))
  ed.capLabel = UI.Text(R, 13, "ink2"); ed.capLabel:SetText(L.CAP)
  ed.cap = UI.Stepper(R, bound(JE.SetCap, -1), bound(JE.SetCap, 1), current("cap"))
  ed.issues = UI.Pool(function() return UI.WrapText(R, 12, "B0321E", rw) end)
  -- This chapter's dungeons: also a place to drop a dungeon.
  ed.dropHere = CreateFrame("Frame", nil, R)
  ed.dropHere:SetWidth(rw)
  ed.dropHere.bg = ed.dropHere:CreateTexture(nil, "BACKGROUND")
  ed.dropHere.bg:SetAllPoints(); ed.dropHere.bg:SetTexture(ns.WHITE)
  ed.dHead = UI.SectionHeader(R, rw)
  ed.dHead:SetText(L.DUNGEONS_IN_CHAPTER)
  ed.drows = UI.Pool(function()
    local c = UI.Card(R, "line", "Button")
    c:SetWidth(rw)
    -- The dungeon's picture, small and square, beside it (the owner, 6 Nov 2026).
    c.edge = UI.Solid(c, "BORDER", "line", 1)
    c.edge:SetSize(48, 48); c.edge:SetPoint("TOPLEFT", 5, -5)
    c.pic = c:CreateTexture(nil, "ARTWORK")
    c.pic:SetSize(46, 46); c.pic:SetPoint("TOPLEFT", 6, -6)
    -- Larger on hover (U64): a texture takes no mouse, so a frame over it does.
    c.picHit = CreateFrame("Frame", nil, c)
    c.picHit:SetAllPoints(c.pic); c.picHit:EnableMouse(true)
    UI.PictureTip(c.picHit, function() return c.key end)
    -- A click on the picture opens the Dungeon page (U96; the row itself is dragged).
    c.picHit:SetScript("OnMouseUp", function() if c.key then ns.DungeonPage:Open(c.key) end end)
    c.name = UI.Text(c, 14, "ink")
    c.name:SetPoint("TOPLEFT", 60, -8)
    c.levels = UI.Text(c, 12, "ink2")
    c.levels:SetPoint("LEFT", c.name, "RIGHT", 8, 0)
    c.x = CreateFrame("Button", nil, c, "UIPanelCloseButton")
    c.x:SetSize(24, 24)
    c.x:SetPoint("TOPRIGHT", -2, -2)
    c.x:SetScript("OnClick", function() src.edit(function(j) JE.Unplace(j, c.key) end) end)
    c.roles = UI.Choice(c, { { L.ROLE_MANDATORY, "m" }, { L.ROLE_BRIDGE_OWN, "b" }, { L.ROLE_OPTIONAL, "o" } },
      function() local j = src.journey(); local p = j and j.place[c.key]; return p and p.role end,
      function(v) src.edit(function(j) JE.SetRole(j, c.key, v) end) end)
    c.roles:SetPoint("TOPLEFT", 60, -28)
    -- Which bosses are needed for a clear (every boss until it is chosen).
    c.bosses = UI.TextButton(c, "", function() ed:PickBosses(c.key) end, "plain", 11)
    c.bosses:SetPoint("TOPLEFT", c.roles, "BOTTOMLEFT", 0, -4) -- its own line: no room beside "Also in the chapter before"
    -- A place the game has no boss list for: a short label (the long one ran out of the card; check of 6 Nov 2026).
    UI.Tooltip(c.bosses, function() return c.unknown and L.BOSSES_UNKNOWN or nil end)
    -- As tall as its lines (84 left the Bosses button hanging past the edge: the owner, 21 Nov 2026).
    c:SetHeight(28 + c.roles:GetHeight() + 4 + c.bosses:GetHeight() + 6)
    c:RegisterForDrag("LeftButton")
    c:SetScript("OnDragStart", function() ed:BeginDrag({ key = c.key }, c.name:GetText()) end)
    c:SetScript("OnDragStop", function() ed:EndDrag() end)
    return c
  end)
  ed.empty = UI.WrapText(R, 13, "ink2", rw, "book")
  -- The shelf: every dungeon by level; the ones that fit the chosen chapter in gold. Also where a dungeon is dropped
  -- to take it out of its chapter. (Its tab is its heading.)
  ed.shelfHint = UI.WrapText(S, 12, "ink2", rw, "book")
  ed.shelf = CreateFrame("Frame", nil, S)
  ed.shelf:SetWidth(rw)
  ed.shelf.bg = ed.shelf:CreateTexture(nil, "BACKGROUND")
  ed.shelf.bg:SetAllPoints(); ed.shelf.bg:SetTexture(ns.WHITE)
  -- By level, then name.
  local list = {}
  for _, d in ipairs(ns.DUNGEONS) do list[#list + 1] = d end
  table.sort(list, function(a, b)
    if a[3] ~= b[3] then return a[3] < b[3] end
    return a[2] < b[2]
  end)
  ed.shelfChips, ed.shelfBy = {}, {}
  local cw = math.floor((rw - 6) / 2)
  local y, col = 4, 0
  for i, d in ipairs(list) do
    local b = chip(ed.shelf, ed, function(self) ed:AddHere(self.item.base) end)
    b:SetSize(cw, 22)
    b:SetPoint("TOPLEFT", col * (cw + 6), -y)
    b.text:SetText(d[2]); b.text:SetWidth(cw - 60)
    b.sub = UI.Text(b, 12, "ink2", "body", "RIGHT")
    b.sub:SetPoint("RIGHT", -6, 0); b.sub:SetText(d[3] .. "-" .. d[4])
    b.check = UI.Check(b, 14)
    b.check:SetPoint("RIGHT", b.sub, "LEFT", -4, 0)
    b.item, b.d = { base = d[1] }, d
    ed.shelfChips[i] = b
    ed.shelfBy[d[1]] = b
    if col == 1 then y = y + 26 end
    col = 1 - col
  end
  if col == 1 then y = y + 26 end
  ed.shelf:SetHeight(y + 4)
  -- Whole journey: each preset, and Import, on a line of its own with what it does (the buttons wrapped, Import
  -- alone on the second line, and Create's tab looked empty; check of 30 Oct 2026).
  ed.startLabel = UI.Text(J, 13, "ink2")
  ed.startLabel:SetText(L.START_OVER)
  ed.presets, ed.whole = {}, {}
  for _, key in ipairs(ns.PRESET_ORDER) do
    local b = UI.TextButton(J, ns.PRESETS[key].title, function() src.replace(ns.BuildJourney(key)) end, "plain", 12)
    ed.presets[#ed.presets + 1] = b
    ed.whole[#ed.whole + 1] = { b = b, about = ns.PRESETS[key].text }
  end
  ed.import = UI.TextButton(J, L.IMPORT, function()
    local dlg
    dlg = W:TextDialog(L.IMPORT_TITLE, src.importHint or L.IMPORT_HINT_NEW, "", L.IMPORT, function(text)
      local j = ns.Journey.Import(text)
      if not j then dlg.hint:SetText(L.IMPORT_BAD); dlg.hint:SetTextColor(Theme:RGBA("B0321E")); return end
      dlg:Hide()
      src.replace(j)
    end)
  end, "plain", 12)
  ed.whole[#ed.whole + 1] = { b = ed.import, about = L.IMPORT_TEXT }
  -- (Export a line like Import's, under it: the check of 26 Nov 2026, #75, under its own heading at the tab's foot it
  -- sat in the page's lower fade.)
  for _, x in ipairs(src.wholeLines or {}) do
    ed.whole[#ed.whole + 1] = { b = UI.TextButton(J, x[1], x[2], "plain", 12), about = x[3] }
  end
  -- The buttons in one column as wide as the widest, what each does beside it.
  ed.wholeW = 0
  for _, w in ipairs(ed.whole) do ed.wholeW = math.max(ed.wholeW, w.b:GetWidth()) end
  for _, w in ipairs(ed.whole) do
    w.b:SetWidth(ed.wholeW)
    w.text = UI.WrapText(J, 12, "ink2", rw - ed.wholeW - 10, "book")
    w.text:SetText(w.about)
  end

  -- The ghost that follows the cursor while something is dragged, above everything in the book.
  ed.ghost = UI.Box(W.frame and W.frame.area or left, 1, "band2", 0.95, "goldText", 1)
  ed.ghost:SetFrameStrata("TOOLTIP")
  ed.ghost:SetSize(120, 24)
  ed.ghost.text = UI.Text(ed.ghost, 12, "goldText", "body", "CENTER")
  ed.ghost.text:SetPoint("CENTER")
  ed.ghost:Hide()
  ed.driver = CreateFrame("Frame", nil, left)
  ed.driver:SetSize(1, 1); ed.driver:SetPoint("TOPLEFT")

  return setmetatable(ed, { __index = JED })
end

---------------------------------------------------------------------------
-- Clicks
---------------------------------------------------------------------------
-- A shelf dungeon clicked: into the chosen chapter.
function JED:AddHere(base)
  local src = self.src
  src.edit(function(j) JE.Add(j, base, src.sel()) end)
end

-- Which bosses a dungeon's clear needs in its chapter (every boss until chosen).
function JED:PickBosses(key)
  local src = self.src
  local j = src.journey()
  local d, p = ns.Dungeon(key), j and j.place[key]
  if not d or not p then return end
  local list = ns.Clears:Bosses(key)
  if #list == 0 then return end
  local needed, items = p.bosses or ns.Clears:DefaultNeeded(key), {}
  for i, b in ipairs(list) do
    local on = false
    for _, tok in ipairs(needed) do if ns.Clears:Token(key, tok) == b.tok then on = true end end
    items[i] = { text = b.name, on = on }
  end
  ns.Window:PickMany(L.ADMIN_BOSSES_TITLE:format(d[2]), items, function(ons)
    src.edit(function(jj)
      local toks = {}
      for i, b in ipairs(list) do if ons[i] then toks[#toks + 1] = b.tok end end
      if jj.place[key] then jj.place[key].bosses = toks end
    end)
  end)
end

-- Opens a tab of the right page, at its top. The tab stays open when another chapter is chosen (add dungeons to one
-- chapter after another).
function JED:ShowTab(tab)
  self.tab = tab
  self:Refresh()
  self.rscroll:ToTop()
end

-- The Every dungeon tab (the tour's screenshots).
function JED:ScrollToShelf() self:ShowTab("shelf") end

-- The tooltip on a mark between two chapters: the two chapters' levels.
function JED:HandleTip(h)
  local j = self.src.journey()
  local a, b = j and j.chapters[h.i], j and j.chapters[h.i + 1]
  if not a or not b then return end
  GameTooltip:SetOwner(h, "ANCHOR_TOP")
  GameTooltip:SetText(L.ED_TIP:format(ns.Journey.Roman(h.i), a.floor, a.cap, ns.Journey.Roman(h.i + 1), b.floor, b.cap))
  if not self.drag then GameTooltip:AddLine(L.ED_HANDLE, 1, 1, 1, true) end
  GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Dragging: a dungeon ({ base } from the shelf, { key } a placement) or a mark ({ boundary = i }).
---------------------------------------------------------------------------
function JED:BeginDrag(item, label)
  if self.drag or not item then return end
  self.drag = item
  GameTooltip:Hide()
  if not item.boundary then
    self.ghost.text:SetText(label or "")
    self.ghost:SetWidth(self.ghost.text:GetStringWidth() + 20)
    self.ghost:Show()
  end
  self.driver:SetScript("OnUpdate", function() self:DragUpdate() end)
  self:DragUpdate()
end

-- What is under the cursor: { kind = "chapter", i, frame } or { kind = "shelf", frame }.
function JED:Target()
  local j = self.src.journey()
  if not j then return nil end
  if self.list:IsMouseOver() then
    for i = 1, #j.chapters do
      local row = self.rows.items[i]
      if row and row:IsShown() and row:IsMouseOver() then return { kind = "chapter", i = i, frame = row } end
    end
  end
  -- (Visible: only the open tab's drop place counts.)
  if self.rscroll:IsMouseOver() then
    if self.dropHere:IsVisible() and self.dropHere:IsMouseOver() then return { kind = "chapter", i = self.src.sel(), frame = self.dropHere } end
    if self.shelf:IsVisible() and self.shelf:IsMouseOver() then return { kind = "shelf", frame = self.shelf } end
  end
end

function JED:DragUpdate()
  local item = self.drag
  if not item then return end
  -- (A missed drag stop must not leave the ghost on the screen.)
  if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return self:EndDrag() end
  if item.boundary then
    -- The level under the cursor, on the ruler's scale.
    local j = self.src.journey()
    local a = j and j.chapters[item.boundary]
    if not a then return end
    local lo = j.chapters[1].floor
    local x = cursor(self.ruler) - (self.ruler:GetLeft() or 0)
    local level = math.floor(lo + x / self.rulerW * math.max(1, JED.RulerTop(j) - lo) + 0.5)
    if level ~= a.cap then self.src.edit(function(jj) JE.SetBoundary(jj, item.boundary, level) end) end
    local h = self.handles[item.boundary]
    if h then self:HandleTip(h) end
    return
  end
  local x, y = cursor(self.ghost)
  self.ghost:ClearAllPoints()
  self.ghost:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x + 14, y)
  local t = self:Target()
  local frame = t and t.frame
  if frame ~= self.hover then
    self.hover = frame
    self:Paint()
  end
end

function JED:EndDrag()
  local item = self.drag
  if not item then return end
  local target = not item.boundary and self:Target() or nil
  self.drag, self.hover = nil, nil
  self.ghost:Hide()
  self.driver:SetScript("OnUpdate", nil)
  GameTooltip:Hide()
  if target then self:Drop(item, target) else self:Paint() end
end

-- A dungeon dropped on a chapter or on the shelf. (Dropping does not change the chosen chapter, so a row of
-- dungeons can be dragged in one after another.)
function JED:Drop(item, target)
  local src = self.src
  if target.kind == "chapter" then
    if item.key then src.edit(function(j) JE.Move(j, item.key, target.i) end)
    elseif item.base then src.edit(function(j) JE.Add(j, item.base, target.i) end) end
  elseif target.kind == "shelf" and item.key then
    src.edit(function(j) JE.Unplace(j, item.key) end)
  end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
-- The chapter rows' backgrounds and the drop places: the chosen chapter tinted, the one under a dragged dungeon
-- brighter.
function JED:Paint()
  local sel = self.src.sel()
  for i, row in ipairs(self.rows.items) do
    if row:IsShown() then
      local hover = self.hover == row
      row.bg:SetVertexColor(Theme:RGBA("gold", hover and 0.45 or 0))
      if row.selected ~= (i == sel) then row:SetSelected(i == sel) end
    end
  end
  local dragging = self.drag ~= nil and not self.drag.boundary
  self.dropHere.bg:SetVertexColor(Theme:RGBA("gold", self.hover == self.dropHere and 0.35 or (dragging and 0.1 or 0)))
  self.shelf.bg:SetVertexColor(Theme:RGBA("B0321E", self.hover == self.shelf and 0.2 or 0))
end

-- Draws everything. The right page's tabs' stacks are handed to src.afterChapter and src.afterJourney, which place
-- their own frames on self.panes.chapter and self.panes.journey; the editor then sets the open tab's scroll height.
function JED:Refresh()
  local src = self.src
  local j = src.journey()
  if not j then return end
  local lw, rw = self.lw, self.rw
  local n = #j.chapters
  local sel = ns.Clamp(src.sel() or 1, 1, n)
  if sel ~= src.sel() then src.setSel(sel); return end
  local ch = j.chapters[sel]
  local per = {}
  for i = 1, n do per[i] = JE.InChapter(j, i) end

  -- Across both pages: as wide as the two pages are in the game; the right page's content starts under the plate,
  -- and the plate is shaded where it crosses the fold.
  if self.spread then
    local l, r = self.leftPage:GetLeft(), self.rightPage:GetRight()
    self.rulerW = self.plate:Fit((l and r and r - l > lw) and (r - l) or (lw + rw + SPINE))
    local top, bottom = self.rightPage:GetTop(), self.plate:GetBottom()
    local drop = (top and bottom and top - bottom > 0) and math.floor(top - bottom + GAP) or (PLATE_H + GAP)
    local x = math.max(0, math.floor(((self.rightPage:GetWidth() or rw) - rw) / 2))
    if drop ~= self.drop or x ~= (self.rightX or 0) then
      self.drop, self.rightX = drop, x
      placeRight(self)
    end
    local pl, lr, rl = self.plate:GetLeft(), self.leftPage:GetRight(), self.rightPage:GetLeft()
    local fold = (pl and lr and rl and rl > lr) and ((lr + rl) / 2 - pl) or (lw + SPINE / 2)
    -- On the flat sheet (Journey Admin since 29 Oct 2026) there is no fold to bend over.
    self.plate:SetFold(not ns.Window:IsFlat() and fold or nil)
  end
  local rulerW = self.rulerW

  -- The ruler: every chapter from the first floor to the game's cap, the chosen one in the Leader colour; the marks
  -- between.
  local lo, top = j.chapters[1].floor, JED.RulerTop(j)
  local span = math.max(1, top - lo)
  local function xOf(level) return (ns.Clamp(level, lo, top) - lo) / span * rulerW end
  for i, seg in ipairs(self.segs) do
    local c = j.chapters[i]
    seg:SetShown(c ~= nil)
    if c then
      seg.i = i
      -- A chapter of one level (60-60) still gets a part to click, inside the ruler (it had none; seen in the check
      -- of 29 Oct 2026).
      local w = math.max(10, xOf(c.cap) - xOf(c.floor) - 1)
      seg.x = math.min(xOf(c.floor), rulerW - w)
      seg:ClearAllPoints(); seg:SetPoint("TOPLEFT", self.ruler, "TOPLEFT", seg.x, 0)
      seg:SetSize(w, RULER_H)
      seg.c = c
      seg.n:SetText(ns.Journey.Roman(i))
      -- The chosen one lies above its neighbours, so its bright edge shows on both sides.
      seg:SetFrameLevel(self.ruler:GetFrameLevel() + (i == sel and 2 or 1))
      seg.ring:SetShown(i == sel)
      if i == sel then
        seg.tex:SetVertexColor(ns.Hex(Theme.ACCENT.leader)); seg.tex:SetAlpha(1)
      else
        seg.tex:SetVertexColor(ns.Hex(c.color or "E2B857")); seg.tex:SetAlpha(0.85)
      end
    end
  end
  -- Every chapter's number on the strip, under its part's middle; one that would touch the number before it moves
  -- right, and the run of them back left from the strip's end (XI-XV under narrow parts).
  local xs, prev = {}, -NUM_GAP
  for i = 1, n do
    local seg = self.segs[i]
    local half = (seg.n:GetUnboundedStringWidth() or 0) / 2
    xs[i] = math.max(seg.x + seg:GetWidth() / 2, prev + half + NUM_GAP)
    prev = xs[i] + half
  end
  local limit = rulerW
  for i = n, 1, -1 do
    local half = (self.segs[i].n:GetUnboundedStringWidth() or 0) / 2
    xs[i] = math.min(xs[i], limit - half)
    limit = xs[i] - half - NUM_GAP
  end
  for i = 1, n do
    local seg = self.segs[i]
    seg.n:ClearAllPoints(); seg.n:SetPoint("TOP", self.ruler, "BOTTOMLEFT", xs[i], -(STRIP_GAP + 1))
  end
  for _, m in ipairs(self.marks) do
    m.tex:SetShown(m.v > lo and m.v <= top)
    m.tex:ClearAllPoints(); m.tex:SetPoint("TOP", self.ruler, "BOTTOMLEFT", xOf(m.v), -(STRIP_GAP + STRIP_H))
  end
  for i, h in ipairs(self.handles) do
    h:SetShown(i < n)
    if i < n then
      h.i = i
      h:ClearAllPoints(); h:SetPoint("CENTER", self.ruler, "LEFT", xOf(j.chapters[i].cap), 0)
    end
  end
  -- The first label is where the journey starts (1 with the Prologue); then every 10 levels, where there is room.
  for i, t in ipairs(self.ticks) do
    local v = i == 1 and lo or t.v
    local shown = i == 1 or (t.v > lo and t.v <= top and xOf(t.v) - xOf(lo) >= 16)
    t.fs:SetShown(shown)
    if shown then
      t.fs:SetText(v)
      local point = i == 1 and "TOPLEFT" or (t.v == top and "TOPRIGHT" or "TOP")
      t.fs:ClearAllPoints(); t.fs:SetPoint(point, self.ruler, "BOTTOMLEFT", xOf(v), -(7 + STRIP_GAP + STRIP_H))
    end
  end
  self.split:SetEnabled(ch.floor < ch.cap and n < ns.Journey.MAX_CHAPTERS)
  self.merge:SetEnabled(sel < n)
  self.remove:SetEnabled(n > 1)

  -- The chapters, each with its dungeons as chips (in the colour of their role).
  local s = UI.Stack(self.list.child)
  -- As wide as the left page is now (Journey Admin in full screen is wider than it was laid out for, U94).
  local lwNow = math.max(lw, math.floor(self.leftPage:GetWidth() or lw))
  local rowW = lwNow - 10
  for i, c in ipairs(j.chapters) do
    local row = self.rows:Get(i)
    if not row then break end
    row.i = i
    row:SetWidth(rowW); row.name:SetWidth(lwNow - 150)
    row.sw:SetVertexColor(ns.Hex(c.color or "E2B857"))
    row.n:SetText(ns.Journey.Roman(i))
    row.name:SetText(c.name)
    row.range:SetText(c.floor .. "-" .. c.cap)
    local X = JED.ROW_X
    local x, y, shown = X, JED.ROW_CHIPS, 0
    for k, pl in ipairs(per[i]) do
      local b = row.chips:Get(k)
      if not b then break end
      shown = k
      local p = j.place[pl.key]
      b.item = { key = pl.key }
      b.text:SetText(pl.d[2])
      local w = math.ceil(b.text:GetStringWidth()) + 14
      b:SetWidth(w)
      if x > X and x + w > rowW - 8 then x, y = X, y + 22 end
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", row, "TOPLEFT", x, -y)
      b:Show()
      x = x + w + 4
      local look = ROLE_LOOK[p.role] or ROLE_LOOK.m
      paint(b, look[1], look[2], look[3], look[4])
      b.tip = { pl.d[2], L[ROLE_NAME[p.role] or "ROLE_MANDATORY"] .. "  ·  " .. pl.d[3] .. "-" .. pl.d[4], L.ED_CHIP_TIP }
    end
    row.chips:HideFrom(shown + 1)
    row.none:SetShown(shown == 0)
    local h = shown == 0 and 50 or (y + 30)
    row:SetHeight(h)
    if i == sel then row.top, row.h = s.y, h end
    s:Place(row, h, 4)
  end
  self.rows:HideFrom(n + 1)
  self.list:SetContentHeight(s.y)
  -- A newly chosen chapter (on the ruler, or at the start) comes into view in the list; the list stays where it is
  -- while that chapter is edited.
  local chosen = self.rows:Get(sel)
  if sel ~= self.revealed and chosen and chosen.top and self.list:Reveal(chosen.top, chosen.h) then
    self.revealed = sel
  end

  -- Right page, This chapter: the chosen chapter.
  local C = self.panes.chapter
  local r = UI.Stack(C)
  self.chHead:SetText(L.CHAPTER_ROMAN:format(ns.Journey.Roman(sel)))
  r:Place(self.chHead, 29, 8)
  r:Place(self.nameLabel, 16, 2)
  if not self.name.edit:HasFocus() then self.name:SetText(ch.name) end
  r:Place(self.name, 26, 10)
  local fy = r.y
  r:Place(self.floorLabel, 16, 2)
  r:Place(self.floor, 26, 10)
  self.capLabel:ClearAllPoints(); self.capLabel:SetPoint("TOPLEFT", C, "TOPLEFT", rw / 2, -fy)
  self.cap:ClearAllPoints(); self.cap:SetPoint("TOPLEFT", C, "TOPLEFT", rw / 2, -(fy + 18))
  self.floor:Refresh(); self.cap:Refresh()
  local issues = ns.Journey.Issues(j, sel)
  for i, text in ipairs(issues) do
    local fs = self.issues:Get(i)
    if not fs then break end
    fs:SetText(text)
    r:Place(fs, fs:GetStringHeight(), 4)
  end
  self.issues:HideFrom(#issues + 1)
  r:Skip(6)
  local dy = r.y
  r:Place(self.dHead, 29, 6)
  local shown = 0
  for i, pl in ipairs(per[sel]) do
    local c = self.drows:Get(i)
    if not c then break end
    shown = i
    c.key = pl.key
    c.pic:SetShown(ns.SetDungeonArt(c.pic, pl.key, 46, 46))
    c.name:SetText(pl.d[2])
    c.levels:SetText(pl.d[3] .. "-" .. pl.d[4])
    c.roles:Refresh()
    local bosses = ns.Clears:Bosses(pl.key)
    local p = j.place[pl.key]
    c.bosses:SetLabel(#bosses > 0 and L.ADMIN_BOSSES:format(#(p.bosses or ns.Clears:DefaultNeeded(pl.key)), #bosses) or L.ADMIN_BOSSES_NONE)
    c.bosses:SetEnabled(#bosses > 0)
    c.unknown = #bosses == 0
    r:Place(c, c:GetHeight(), 6)
  end
  self.drows:HideFrom(shown + 1)
  self.empty:SetShown(shown == 0)
  self.empty:SetText(ns.Challenges.Alone() and L.ADMIN_NO_DUNGEONS_SOLO or L.ADMIN_NO_DUNGEONS) -- (on your own, U272)
  if shown == 0 then r:Place(self.empty, self.empty:GetStringHeight(), 6) end
  self.dropHere:ClearAllPoints(); self.dropHere:SetPoint("TOPLEFT", C, "TOPLEFT", 0, -dy)
  self.dropHere:SetHeight(math.max(30, r.y - dy))
  r:Skip(12)
  if src.afterChapter then src.afterChapter(r) end
  local heights = { chapter = r.y }

  -- Every dungeon: the shelf.
  r = UI.Stack(self.panes.shelf)
  self.shelfHint:SetText(L.ED_SHELF_HINT:format(ns.Journey.Roman(sel)))
  r:Place(self.shelfHint, self.shelfHint:GetStringHeight(), 6)
  for _, b in ipairs(self.shelfChips) do
    local base, d = b.item.base, b.d
    local chs = JE.ChaptersOf(j, base)
    local here, mid = false, (d[3] + d[4]) / 2
    for _, c in ipairs(chs) do if c == sel then here = true end end
    local fits = mid >= ch.floor and mid < math.max(ch.cap, ch.floor + 1)
    if here then paint(b, "page2", 0.6, "line", "ink2")
    -- (Gold that shows: at 0.3 no row looked gold under "Gold ones fit", the check of 29 Nov 2026, shot 148.)
    elseif fits then paint(b, "gold", 0.62, "goldText", "ink")
    else paint(b, "page2", 0.95, "bookEdge", #chs > 0 and "ink2" or "ink") end
    b.check:SetShown(here)
    -- The name gets the room the check does not take. A name still too long (check of 30 Oct 2026, 22:00)
    -- takes the level range's room too: the tooltip has both.
    local room = b:GetWidth() - 12 - (here and 18 or 0)
    local long = full(b.text) > room - full(b.sub) - 4
    b.sub:SetShown(not long)
    b.check:ClearAllPoints()
    if long then b.check:SetPoint("RIGHT", -6, 0) else b.check:SetPoint("RIGHT", b.sub, "LEFT", -4, 0) end
    b.text:SetWidth(long and room or room - full(b.sub) - 4)
    local romans = {}
    for _, c in ipairs(chs) do romans[#romans + 1] = ns.Journey.Roman(c) end
    b.tip = { d[2], d[3] .. "-" .. d[4] .. "  ·  " .. (#chs > 0 and L.ED_SHELF_IN:format(table.concat(romans, ", ")) or L.ED_SHELF_FREE), L.ED_SHELF_TIP }
  end
  r:Place(self.shelf, self.shelf:GetHeight(), 12)
  heights.shelf = r.y

  -- Whole journey: start over from a preset, or Import; a line each, the button and its text centred on each other.
  local J = self.panes.journey
  r = UI.Stack(J)
  r:Place(self.startLabel, 16, 6)
  -- (As close as the buttons' own height: the goals line after them fell under the tab's foot, the check of 29 Nov
  -- 2026 19:18.)
  for _, w in ipairs(self.whole) do
    local th, bh = w.text:GetStringHeight(), w.b:GetHeight()
    local h = math.max(bh, th)
    w.b:ClearAllPoints(); w.b:SetPoint("TOPLEFT", J, "TOPLEFT", 0, -(r.y + (h - bh) / 2))
    w.text:ClearAllPoints(); w.text:SetPoint("TOPLEFT", J, "TOPLEFT", self.wholeW + 10, -(r.y + (h - th) / 2))
    r:Skip(h + 2)
  end
  r:Skip(4)
  if src.afterJourney then src.afterJourney(r) end
  heights.journey = r.y

  for k, p in pairs(self.panes) do
    p:SetHeight(math.max(1, heights[k]))
    p:SetShown(k == self.tab)
  end
  self.tabs:Refresh()
  -- (No room of its own after the last line: SetContentHeight's pad gives it, and is not counted as more to see. Its
  -- own 8 put "More below" over the goals button, the last line, the check of 30 Nov 2026.)
  self.rscroll:SetContentHeight(heights[self.tab])
  self:Paint()
end
