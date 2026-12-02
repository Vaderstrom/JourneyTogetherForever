-- Dungeons (U157, SPEC §4.5c; the owner, 9 Nov 2026: "a page for dungeons kinda like the raids tab ... In that tab
-- dungeons can be browsed by the adventurers"): every dungeon of the journey, chapter by chapter, as pictures on the
-- flat sheet, for everyone whatever the rule "Adventurers can see" says (a hidden chapter's name and levels stay hidden). A click opens
-- the dungeon's page, where everything else about it is (one home per fact); Back returns here. Settings can show only
-- the dungeons open to the fellowship (U164); the raids have their own page, with the same choice (U165).
local _, ns = ...
local L = ns.L
local UI, Theme = ns.UI, ns.Theme

local COLS, TILE_H, GAP = 4, 96, 10

local function sheetWidth() return 2 * ns.Window.PAGE_W + ns.Window.FLAT_GAP end

-- A chapter's tiles in rows of the same count, as many as COLS, together as wide as the sheet (the check of 29 Nov 2026,
-- shot 78: four to a row, a chapter's two or three filled only its left half): 5 are 3 and 2, 7 are 4 and 3. Returns
-- the tiles in a row and their width.
function ns.DungeonTiles(n, width)
  local rows = math.ceil(math.max(1, n) / COLS)
  local cols = math.ceil(math.max(1, n) / rows)
  return cols, math.floor((width - (cols - 1) * GAP) / cols)
end

local function build(pf)
  local width = sheetWidth()
  pf.scroll = UI.Scroll(pf.left)
  pf.scroll:SetPoint("TOPLEFT", pf.left, "TOPLEFT")
  pf.scroll:SetPoint("BOTTOMRIGHT", pf.right, "BOTTOMRIGHT")
  local C = pf.scroll.child
  pf.heads = UI.Pool(function() return UI.SectionHeader(C, width) end)
  pf.width = width
  pf.tiles = UI.Pool(function()
    local t = CreateFrame("Button", nil, C)
    t:SetHeight(TILE_H)
    t.tex = t:CreateTexture(nil, "ARTWORK")
    local hl = t:CreateTexture(nil, "HIGHLIGHT")
    hl:SetColorTexture(1, 0.9, 0.6, 0.12)
    UI.FramePicture(t, t.tex, hl)
    -- The name and levels outlined straight on the picture, so they read on any picture (the owner's pick on the check
    -- of 29 Nov 2026 19:18, note 1: "Outlined words", for every page's words on a picture; a dark band before).
    t.name = UI.Outlined(UI.Text(t, 14, "titleGold", "fancy"))
    -- (Two lines at most, growing upwards: "Scarlet Monastery: Cathedral" is wider than a tile.)
    t.name:SetPoint("BOTTOMLEFT", 10, 24); if t.name.SetMaxLines then t.name:SetMaxLines(2) end
    t.levels = UI.Outlined(UI.Text(t, 11, "chipText", "body"), "white")
    t.levels:SetPoint("BOTTOMLEFT", 10, 9)
    t.mark = UI.Mark(t, 14)
    t.mark:SetPoint("BOTTOMRIGHT", -10, 9)
    t:SetScript("OnClick", function() if t.key then ns.DungeonPage:Open(t.key) end end)
    return t
  end)
  pf.none = UI.WrapText(C, 13, "ink2", width, "book")
end

-- Settings → Dungeons page (U164, the owner, 9 Nov 2026): every dungeon, or only those open to the fellowship.
local function showAll() return ns.Settings:Get("dungeonsShow") ~= "open" end

-- The groups to show: { head, gold, list = { { key, name, sub, n } } }, a chapter's dungeons each (the map window's
-- Dungeons tab shows the same, SPEC §10.4).
function ns.DungeonGroups(f, me)
  local J, all = ns.Journey, showAll()
  local cur, view = J:CurrentIndex(f), J:MaxView(f, me)
  local byChapter, out = {}, {}
  for _, x in ipairs(ns.DungeonPage.List(f)) do
    if all or J:Open(f, x.key) then
      byChapter[x.n] = byChapter[x.n] or {}
      -- (A hidden chapter's dungeons without their levels, as its heading: the release review of 10 Nov 2026.)
      local sub = x.n > view and "" or L.CH_LEVELS:format(x.d[3], x.d[4])
      table.insert(byChapter[x.n], { key = x.key, name = x.d[2], sub = sub, n = x.n })
    end
  end
  for n, ch in ipairs(f.journey.chapters) do
    if byChapter[n] then
      -- (A chapter the rule hides: neither its name nor its levels, as on the Chapter page.)
      out[#out + 1] = { list = byChapter[n], gold = n == cur, head = n > view
        and L.DGS_CHAPTER_HIDDEN:format(J.Roman(n), L.HIDDEN_CHAPTER) or L.DGS_CHAPTER:format(J.Roman(n), ch.name, ch.floor, ch.cap) }
    end
  end
  return out
end

local function refresh(pf, ctx)
  local f = ctx.f
  if not f then return end
  local J = ns.Journey
  local s = UI.Stack(pf.scroll.child)
  local gs = ns.DungeonGroups(f, ctx.me)
  local none = #gs == 0
  pf.none:SetText(showAll() and L.DGS_NONE or L.DGS_NONE_OPEN)
  pf.none:SetShown(none)
  if none then s:Place(pf.none, pf.none:GetStringHeight(), 10) end
  local nh, nt, stop = 0, 0, false
  local ih = TILE_H - 2 * UI.PIC_INSET
  for _, g in ipairs(gs) do
    local cols, tw = ns.DungeonTiles(#g.list, pf.width)
    if stop then break end
    local head = pf.heads:Get(nh + 1)
    -- (In combat both are made after it, UI.Pool: no heading without a tile to go under it; the release review of 10
    -- Nov 2026.)
    if not head or not pf.tiles:Get(nt + 1) then break end
    nh = nh + 1
    -- The current chapter after the mark the Chapter page gives it (its darkened gold alone read as ink: the check of
    -- 29 Nov 2026, shot 78).
    head:SetText(g.gold and (ns.InlineTexture(ns.MARKS.current, 14) .. " " .. g.head) or g.head)
    head.text:SetTextColor(Theme:RGBA(g.gold and "accentText" or "ink"))
    s:Skip(nh > 1 and 6 or 0)
    s:Place(head, 29, 6)
    for i, x in ipairs(g.list) do
      local t = pf.tiles:Get(nt + 1)
      -- In combat (made after it): the row so far is closed, and nothing comes under it (a heading landed on a
      -- half-drawn row; the release review of 10 Nov 2026).
      if not t then
        if (i - 1) % cols > 0 then s:Skip(TILE_H + GAP) end
        stop = true
        break
      end
      nt = nt + 1
      t.key = x.key
      t:SetWidth(tw)
      local ok, generic = ns.SetDungeonArt(t.tex, x.key, tw - 2 * UI.PIC_INSET, ih)
      if not ok or generic then
        ns.Pages:SetChapterArt(t.tex, x.n and ns.Pages:ArtOf(f, x.n), tw - 2 * UI.PIC_INSET, ih, 0.5)
      end
      t.name:SetWidth(tw - 20)
      t.name:SetText(x.name)
      t.levels:SetText(x.sub)
      t.mark:SetMark(J:Cleared(f, x.key) and "cleared" or nil)
      local col = (i - 1) % cols
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", col * (tw + GAP), -s.y)
      t:Show()
      if col == cols - 1 or i == #g.list then s:Skip(TILE_H + GAP) end
    end
  end
  pf.heads:HideFrom(nh + 1)
  pf.tiles:HideFrom(nt + 1)
  pf.scroll:SetContentHeight(s.y + 8)
end

-- On the flat sheet, as the Dungeon page it opens. A subtitle only for Only open ones, saying the page shows less.
ns.Pages:Register({ id = "dungeons", label = L.NAV_DUNGEONS, header = "both", flat = true, build = build,
  refresh = refresh, title = function() return L.TITLE_DUNGEONS, showAll() and "" or L.SUB_DUNGEONS_OPEN end })
