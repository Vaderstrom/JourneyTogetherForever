-- Window: Book (U335, U341; SPEC §4): the book's window as an open leather book. The owner's cover with its brass
-- corners around the pages, page stacks at the edges, the sidebar as ribbons that come out from between the pages over
-- the cover's left edge, the header's round buttons as bookmarks hanging over the header, Frame's header (its picture,
-- the crest, the name and the chapter's box) on one line over the pages inside the cover, a leaf that turns the pages,
-- folded corners, and the closed cover that opens, closes and flies to the tracker and back. Frame keeps the window as
-- it was.
-- The sidebar's and the header's own widgets keep their state (shown, marked, counted): the ribbons and bookmarks show
-- what they say, so everything that reads them works in both.
local _, ns = ...
local L, UI, Theme = ns.L, ns.UI, ns.Theme
-- The cover: BW of it at the top and bottom, SIDE at the sides (the owner after the check of 28 Nov 2026: the pages "not
-- that close to the edge" at the left and right). The leather is drawn SIDE thick all round, so its corners keep their
-- shape; at the top and bottom the pages lie over its inner part.
local B = { BW = 40, SIDE = 60, HEAD = 52, jobs = {} }
-- The stains on the pages' corners (U360): their size and strength.
B.STAIN, B.STAIN_ALPHA = 240, 0.85
ns.Book = B

-- From the art (tools/convert-art.ps1 prints them): the open cover's border (left, top, right, bottom, as parts of the
-- picture), the front's ring (middle x and y, radius as a part of its width), its shape and the leather's brightness.
B.COVER_CUT = { 0.1203, 0.2284, 0.1264, 0.2321 }
B.FRONT_HOLE = { 0.5467, 0.3535, 0.1654 }
B.FRONT_ASPECT = 0.794
-- The cover picture's own width to height (the owner's 2796 x 1352, kept in a 1024 x 512 file): an edge's band is laid
-- at this shape, not stretched (B.Nine).
B.COVER_ASPECT = 2.07
-- The page block (Media\BookPages, 1024 x 512; book-pages sides 0.0796, bottom band 0.2073, at the spine 0.1347): its
-- side band's width and how far it lies under the page, the pages' foot (LOW), the height of the bottom pieces (FOOT,
-- from just above the inner rounding), the corner's width (RUN) and the dip's at the spine, in art pixels; SCALE, the
-- book's units per art pixel (its foot about 16 below the pages; its sides about 12 out).
B.PAGES = { W = 1024, H = 512, SIDE = 82, INSIDE = 4, LOW = 406, FOOT = 132, RUN = 160, DIP = 184, SCALE = 0.15 }
-- The header spans the page block, from the left page's outer edge to the right page's (the owner after the check of
-- 29 Nov 2026 19:18: "it would be nicer if it starts where the parchment 'block' starts"): out past the pages by the
-- block's sides, HEAD_OUT each side.
B.HEAD_OUT = (B.PAGES.SIDE - B.PAGES.INSIDE) * B.PAGES.SCALE
local LEATHER_MEAN = 77.9
-- The leather per theme (Journal: the picture's own brown), and the ribbons' dyes (one per sidebar group) and the
-- bookmarks' (the look's, 27 Nov 2026).
B.TINT = { night = { 50, 48, 56 }, alliance = { 42, 64, 108 }, horde = { 108, 40, 32 } }
-- (Brighter since the check of 29 Nov 2026, the owner's pick "Brighter dyes": they read dull on the darker leather.)
B.DYE = { journey = { 212, 66, 50 }, fellowship = { 76, 158, 86 }, admin = { 72, 124, 212 }, mark = { 128, 86, 48 } }
-- Ribbons: how far they stick out (the owner, 27 Nov 2026: "tighter with the book", about 160; tighter again after the
-- check of 28 Nov 2026: "close to the book and don't take up too much real estate"), how much further the open page's
-- is pulled, their step, the gap between groups and where the first starts under the cover's top (below where the seal
-- was, U359). Bookmarks: worn ribbons hanging inside the book from the paper's top edge over the header's right end,
-- Close and Full screen two more at the far right (the owner's pick after the check of 28 Nov 2026: they stood
-- above the cover, and the window's round buttons sat on its corner): their size, their step, the gap before the
-- window's two and how far in from the pages' right edge they hang.
B.RIB_OUT, B.RIB_PULL, B.RIB_STEP, B.RIB_GAP, B.RIB_TOP = 120, 14, 46, 14, 112
-- A ribbon's icon just after its tip and its word after the icon, the ribbon only as long as that word needs, ending
-- RIB_END after it at the pages' edge (the owner after the check of 28 Nov 2026 12:03: "Alot of space until the text
-- touches the book"; then, on the words moved against the book: "don't change how the text is positioned ... just cut
-- the frame so that it's close and text still fits"). RIB_OUT is the longest a ribbon gets. RIB_TIP: the swallowtail's
-- depth, no icon over it; RIB_GAP_ICON the gap either side of the icon. The word's size. RIB_ART_W: the width the
-- cloth's picture is drawn at; a shorter ribbon shows its tip end, cut at the root, under the pages.
B.RIB_END, B.RIB_GAP_ICON, B.RIB_TIP, B.RIB_FONT = 10, 6, 24, 13
B.RIB_ART_W = B.RIB_OUT + B.SIDE + 12
B.MARK_W, B.MARK_H, B.MARK_STEP, B.MARK_GAP, B.MARK_RIGHT = 30, 52, 34, 10, 16
B.MARKS = { "bug", "help", "chars", "inbox", "settings", "full", "close" }
local MARK_ICON = { bug = "bug", help = "help", chars = "characters", inbox = "inbox", settings = "settings" }
local WINDOW_MARK = { full = true, close = true } -- (the game's own glyphs on them, as on its windows' corner)
-- The moves' lengths in seconds: the cover's swing and its flight to the tracker, full (the first open after a login
-- or reload) and quick (after: the owner's pick "First open, quick after"); a leaf (one quick page: the owner,
-- 28 Nov 2026, "make it quicker. Like one page is turned"; it was 0.34, with riffles before a far ribbon).
B.SWING, B.SWING_QUICK, B.FLY, B.FLY_QUICK, B.LEAF = 0.32, 0.14, 0.38, 0.2, 0.22
-- Window: Frame's Close from the window's top right corner: past the gold corner's 32 inward (Window.lua FRAME_IN).
B.FRAME_CLOSE = { -36, -6 }

function B:On() return ns.Settings:Get("window") == "book" end
-- The book and the tracker are one book (U341): Book, and not Part of the game (its windows open and close in place):
-- not every part in the game's windows (U377: one part alone, the tooltip's line, keeps the book joined).
function B:Joined() return self:On() and ns.Settings:LivesPick() ~= "game" end
-- No moves: Reduce effects, and while /jtf check runs (its pictures), unless a step plays them (B.play).
function B:Still() return ns.Settings:Get("reduce") or (ns.Check ~= nil and ns.Check.running and not self.play) end

-- The leather's tint for a theme (nil: its own colour). One picture, greyed and tinted; a tint cannot go past the
-- picture's own brightness, so the brightest channel is 1 and the others keep their share.
function B.Tint(key)
  local t = B.TINT[key]
  if not t then return nil end
  local r, g, b = t[1] / LEATHER_MEAN, t[2] / LEATHER_MEAN, t[3] / LEATHER_MEAN
  local m = math.max(r, g, b, 1)
  return r / m, g / m, b / m
end
B.TINT.watch = { 62, 84, 118 }
-- The leather darker than the picture alone, in every theme (the owner after the check of 28 Nov 2026 15:28: "the
-- book frame should be darker like the asset": next to the pages it read lighter than the picture; darker again during
-- the check of 29 Nov 2026: "Make the Book frame itself darker"; then as dark as the stitched strip that showed behind
-- Frame's tabs, the owner's pick "Book's leather that dark"); the brass as it is.
B.LEATHER_SHADE = 0.5
B.leathers = {}
-- shade: darker still (the banners' edge, ns.Toasts.SLIP_SHADE).
function B.Leather(tex, shade)
  B.leathers[#B.leathers + 1] = tex
  Theme:Register(function()
    local W = ns.Watch
    local key = (B:On() and W and W.active and not W.demo) and "watch" or Theme:Key()
    local r, g, b = B.Tint(key)
    local k = shade or B.LEATHER_SHADE
    tex:SetDesaturated(r ~= nil)
    tex:SetVertexColor((r or 1) * k, (g or 1) * k, (b or 1) * k)
  end)
end
local function dye(tex, key, bright)
  local c, k = B.DYE[key], bright and 1.18 or 1
  tex:SetVertexColor(math.min(1, c[1] / 255 * k), math.min(1, c[2] / 255 * k), math.min(1, c[3] / 255 * k))
end
B.Dye = dye
-- Hanging down, its swallowtail at the bottom (the bookmarks and the tracker's ribbon, U336).
function B.Hang(tex, len) len = len or 1; tex:SetTexCoord(len, 0, 0, 0, len, 1, 0, 1) end

-- A picture around frame on, its border bw thick (the middle left out): its four corners, and each edge laid from
-- copies of the picture's own band at its own shape, every other one mirrored so they meet without a seam (one piece
-- stretched along a side drew the leather's cracks and worn edge as long streaks, paler than the picture: the owner
-- after the check of 28 Nov 2026 15:28, picked "Keep the grain"). cornersOnly: the four corners (the brass). Returns
-- every texture (the edges' copies too, the spare ones hidden), or nil without the picture.
B.EDGE_MAX = 12
function B.Nine(on, file, cut, bw, layer, sub, cornersOnly)
  local probe = on:CreateTexture(nil, layer, nil, sub)
  if probe:SetTexture(file) == false then probe:Hide(); return nil end
  local x1, x2, y1, y2 = cut[1], 1 - cut[3], cut[2], 1 - cut[4]
  local p = {}
  local function tex()
    local t = probe or on:CreateTexture(nil, layer, nil, sub)
    probe = nil
    t:SetTexture(file)
    p[#p + 1] = t
    return t
  end
  for _, c in ipairs({ { "TOPLEFT", 0, x1, 0, y1 }, { "TOPRIGHT", x2, 1, 0, y1 }, { "BOTTOMLEFT", 0, x1, y2, 1 },
    { "BOTTOMRIGHT", x2, 1, y2, 1 } }) do
    local t = tex()
    t:SetTexCoord(c[2], c[3], c[4], c[5])
    t:SetSize(bw, bw); t:SetPoint(c[1])
  end
  if cornersOnly then return p end
  -- Each edge: its copies, and the length one copy has at bw thick (the band's own shape in the picture).
  local A = B.COVER_ASPECT
  local edges = {
    { side = "TOP", along = "x", len = bw * (x2 - x1) * A / y1, t0 = 0, t1 = y1 },
    { side = "BOTTOM", along = "x", len = bw * (x2 - x1) * A / cut[4], t0 = y2, t1 = 1 },
    { side = "LEFT", along = "y", len = bw * (y2 - y1) / (x1 * A), t0 = 0, t1 = x1 },
    { side = "RIGHT", along = "y", len = bw * (y2 - y1) / (cut[3] * A), t0 = x2, t1 = 1 },
  }
  -- A copy the size does not need (a spare) never shows, whoever shows the pieces: the slips and the book show and
  -- hide every piece at once, and a spare laid for a bigger toast hung beside a smaller one (the owner during the check
  -- of 29 Nov 2026: "extra textures flying around next to the book and toasts"). A copy in use shows with the corners.
  local first = p[1]
  for _, e in ipairs(edges) do
    e.copies = {}
    for i = 1, B.EDGE_MAX do
      local t = tex()
      local setShown, show = t.SetShown, t.Show
      t.Show = function(self) if not self.spare then show(self) end end
      t.SetShown = function(self, v) setShown(self, v and not self.spare) end
      e.copies[i] = t
    end
  end
  -- Laid again whenever the frame changes size.
  local laidW, laidH
  local function lay()
    local W, H = on:GetWidth() or 0, on:GetHeight() or 0
    laidW, laidH = W, H
    for _, e in ipairs(edges) do
      local span = (e.along == "x" and W or H) - 2 * bw
      local a0, a1 = (e.along == "x") and x1 or y1, (e.along == "x") and x2 or y2
      local n = math.max(1, math.min(B.EDGE_MAX, math.ceil(span / math.max(1, e.len) - 0.001)))
      local len = math.max(e.len, span / B.EDGE_MAX) -- (very long: the copies stretch a little rather than run out)
      for i, t in ipairs(e.copies) do
        if i > n or span <= 0 then t.spare = true; t:Hide()
        else
          t.spare = false
          local from = (i - 1) * len
          local size = math.min(len, span - from)
          local f = size / len
          -- Every other copy mirrored; a last, shorter copy shows the start of its band.
          local s0, s1 = a0, a0 + f * (a1 - a0)
          if i % 2 == 0 then s0, s1 = a1, a1 - f * (a1 - a0) end
          t:ClearAllPoints()
          if e.along == "x" then
            t:SetTexCoord(s0, s1, e.t0, e.t1)
            t:SetSize(size, bw); t:SetPoint(e.side .. "LEFT", on, e.side .. "LEFT", bw + from, 0)
          else
            t:SetTexCoord(e.t0, e.t1, s0, s1)
            t:SetSize(bw, size); t:SetPoint("TOP" .. e.side, on, "TOP" .. e.side, 0, -(bw + from))
          end
          t:SetShown(first:IsShown())
        end
      end
    end
  end
  -- Laid again at any new size, also one the game did not report: laid for a bigger book, the copies hung outside it
  -- (the owner, 28 Nov 2026: "What even is this?", a strip of the bottom edge beside the book and the right edge below it).
  -- On a frame of its own: hooked on the book's frame itself, a later SetScript there dropped the hooks and the strips
  -- came back (the check of 28 Nov 2026 19:09, below the book's corners).
  local watch = CreateFrame("Frame", nil, on)
  watch:SetAllPoints(on)
  watch:SetScript("OnSizeChanged", lay)
  watch:SetScript("OnUpdate", function()
    local W, H = on:GetWidth() or 0, on:GetHeight() or 0
    if W ~= laidW or H ~= laidH then lay() end
  end)
  p.watch = watch
  lay()
  return p
end

---------------------------------------------------------------------------
-- Moves: one driver, each move under a key (a new one over an old ends the old first)
---------------------------------------------------------------------------
-- A slip in the book's look (U338, U340): parchment in the cover's leather edge (bw wide) with its brass corners (brass
-- wide), all hidden. Returns { paper, leather = { pieces }, brass = { pieces }, all = { every texture } }; the leather
-- is tinted by its user (the toasts' solemn one is silvered).
function B.Slip(on, bw, brass)
  local s = { all = {} }
  s.paper, s.wash = UI.PagePaper(on, "BACKGROUND", 4)
  s.paper:SetPoint("TOPLEFT", 4, -4); s.paper:SetPoint("BOTTOMRIGHT", -4, 4)
  s.leather = B.Nine(on, ns.MEDIA .. "BookCover", B.COVER_CUT, bw, "BORDER", 2) or {}
  s.brass = B.Nine(on, ns.MEDIA .. "BookCoverBrass", B.COVER_CUT, brass, "BORDER", 4, true) or {}
  s.all[1], s.all[2] = s.paper, s.wash
  for _, t in ipairs(s.leather) do s.all[#s.all + 1] = t end
  for _, t in ipairs(s.brass) do s.all[#s.all + 1] = t end
  for _, t in ipairs(s.all) do t:Hide() end
  return s
end

local function ease(t) return t < 0.5 and 2 * t * t or 1 - (-2 * t + 2) ^ 2 / 2 end
local function tick()
  local now, ended = GetTime(), {}
  for key, j in pairs(B.jobs) do
    local t = j.held or (j.dur > 0 and math.min(1, (now - j.t0) / j.dur) or 1)
    j.step(t)
    if t >= 1 then ended[#ended + 1] = key end
  end
  for _, key in ipairs(ended) do
    local j = B.jobs[key]
    B.jobs[key] = nil
    if j and j.done then j.done() end
  end
  if not next(B.jobs) and B.driver then B.driver:SetScript("OnUpdate", nil) end
end
function B:Tween(key, dur, step, done)
  self:Finish(key)
  self.jobs[key] = { t0 = GetTime(), dur = dur, step = step, done = done }
  step(0)
  if self.driver then self.driver:SetScript("OnUpdate", tick) end
end
-- A move to its end at once (a new one, the tests).
function B:Finish(key)
  local j = self.jobs[key]
  if not j then return end
  self.jobs[key] = nil
  j.step(1)
  if j.done then j.done() end
end
function B:FinishAll() for _ = 1, 8 do local key = next(self.jobs); if not key then return end; self:Finish(key) end end
-- A move held at t (below 1) until it is finished: /jtf check's pictures of the cover on its way.
function B:Hold(key, t) local j = self.jobs[key]; if j then j.held = t; j.step(t) end end

---------------------------------------------------------------------------
-- The closed front cover: the banner in its ring, the name (or the chapter) pressed under it. The window's closed
-- cover, and the tracker folded (U336). w wide, the picture's shape.
---------------------------------------------------------------------------
function B:Front(parent, w, nameSize)
  local c = CreateFrame("Frame", nil, parent)
  local h = math.floor(w / B.FRONT_ASPECT + 0.5)
  c:SetSize(w, h)
  c.leather = c:CreateTexture(nil, "ARTWORK", nil, 1)
  c.leather:SetAllPoints()
  if c.leather:SetTexture(ns.MEDIA .. "BookFront") == false then Theme:Fill(c.leather, "frame") else B.Leather(c.leather) end
  c.brass = c:CreateTexture(nil, "ARTWORK", nil, 3)
  c.brass:SetAllPoints()
  if c.brass:SetTexture(ns.MEDIA .. "BookFrontBrass") == false then c.brass:Hide() end
  local hx, hy, hr = B.FRONT_HOLE[1] * w, B.FRONT_HOLE[2] * h, B.FRONT_HOLE[3] * w
  -- In the ring's hole (the leather is see-through there): the banner's colour and emblem, or the logo outside a
  -- fellowship.
  c.disc = UI.Round(c, "ARTWORK", math.floor(hr * 2 + 2), 0)
  c.disc:SetPoint("CENTER", c, "TOPLEFT", hx, -hy)
  c.logo = c:CreateTexture(nil, "ARTWORK", nil, 0)
  c.logo:SetSize(hr * 2.1, hr * 2.1)
  c.logo:SetPoint("CENTER", c, "TOPLEFT", hx, -hy)
  c.logo:SetTexture(ns.MEDIA .. "LogoSmall")
  c.emblem = UI.Emblem(c, math.max(8, math.floor(hr * 1.3)))
  c.emblem.frame:SetPoint("CENTER", c, "TOPLEFT", hx, -hy)
  c.emblem.bare = true
  c.emblem.frame:SetFrameLevel(c:GetFrameLevel() + 1)
  -- The cover narrowed to k of its width (its swing over the spine): the ring in the picture narrows with it, and so
  -- does what lies in its hole, which stays in its middle (it was left empty during the swing: the check of 29 Nov 2026,
  -- shot 284).
  local discW, logoW, embW = math.floor(hr * 2 + 2), hr * 2.1, math.max(8, math.floor(hr * 1.3))
  function c:Squeeze(k)
    for _, x in ipairs({ { self.disc, discW }, { self.logo, logoW }, { self.emblem.frame, embW } }) do
      x[1]:SetSize(math.max(1, x[2] * k), x[2])
      x[1]:ClearAllPoints(); x[1]:SetPoint("CENTER", self, "TOPLEFT", hx * k, -hy)
    end
  end
  -- (The cover's lettering is part of its drawing, scaled with it: at its own sizes, off the type scale by design.)
  c.name = UI.Text(c, nameSize or 12, "goldText", "title", "CENTER")
  c.name:SetFont(Theme.FONT_TITLE, nameSize or 12, ""); c.name.fits = true
  c.name:SetPoint("TOP", c, "TOPLEFT", hx, -(hy + hr * 1.75))
  c.name:SetWidth(w * 0.78)
  c.name:SetShadowOffset(0, -1); c.name:SetShadowColor(0, 0, 0, 0.9)
  local subSize = math.max(8, math.floor((nameSize or 12) * 0.5))
  c.sub = UI.Text(c, subSize, "goldText", "body", "CENTER")
  c.sub:SetFont(Theme.FONT_BODY, subSize, ""); c.sub.fits = true
  c.sub:SetPoint("TOP", c.name, "BOTTOM", 0, -math.max(2, (nameSize or 12) * 0.3))
  c.sub:SetWidth(w * 0.78)
  c.sub:SetShadowOffset(0, -1); c.sub:SetShadowColor(0, 0, 0, 0.9)
  -- color, emblem: the banner (nil outside a fellowship); name, sub: the lines under the ring (nil: none).
  function c:Paint(color, emblem, name, sub)
    local banner = color ~= nil
    self.disc:SetShown(banner); self.logo:SetShown(not banner)
    if banner then
      local r, g, b = ns.Hex(color)
      UI.SetGradient(self.disc, "VERTICAL", { r * 0.45, g * 0.45, b * 0.45, 1 }, { r, g, b, 1 })
    end
    self.emblem:Set(banner and emblem or nil)
    self.name:SetText(name or ""); self.sub:SetText(sub or "")
    self.name:Show(); self.sub:Show()
  end
  return c
end

-- The fellowship's banner and name and the chapter line (outside one: the addon's name and the faction), for a closed
-- cover; withName false: the chapter line alone.
local function paintFront(c, withName)
  local ctx = ns.Pages:Context()
  local name, chip = ns.Pages:Header(ctx)
  c:Paint(ctx.inFellow and ctx.color or nil, ctx.emblem, withName and name or nil, chip)
end

---------------------------------------------------------------------------
-- Build (with the window, out of combat)
---------------------------------------------------------------------------
function B:Build(W, f)
  self.W, self.f = W, f
  self.driver = CreateFrame("Frame")
  local only = {}
  self.only = only
  local function keep(list) for _, t in ipairs(list or {}) do only[#only + 1] = t end return list or {} end
  -- The cover on the window itself, under everything in it; its brass untinted over it.
  for _, t in ipairs(keep(B.Nine(f, ns.MEDIA .. "BookCover", B.COVER_CUT, B.SIDE, "BACKGROUND", 3))) do B.Leather(t) end
  keep(B.Nine(f, ns.MEDIA .. "BookCoverBrass", B.COVER_CUT, B.SIDE, "BORDER", 1, true))
  -- The leather under the pages too: the page picture's uneven top edge left a thin line of the world (sky) between it
  -- and the cover's top band (the check of 29 Nov 2026). The cover's plain inside, as it swings over the spine.
  local under = f:CreateTexture(nil, "BACKGROUND", nil, 2)
  under:SetPoint("TOPLEFT", B.SIDE - 2, -(B.BW - 2)); under:SetPoint("BOTTOMRIGHT", -(B.SIDE - 2), B.BW - 2)
  if under:SetTexture(ns.MEDIA .. "BookCover") == false then under:SetColorTexture(0.1, 0.06, 0.035)
  else under:SetTexCoord(0.3, 0.7, 0.04, 0.14); B.Leather(under) end
  self.under = under
  only[#only + 1] = under
  -- The page block under the pages' bottom and down their outer sides, over the leather: one painted piece (the owner's
  -- pick after the check of 28 Nov 2026, the strips looked copied where they met at the corners), cut in seven so it
  -- stretches with the book and its corners and the dip at the spine never do: the two sides, the two bottom corners,
  -- the two runs between them and the dip. B.PAGES: the art's parts (tools/convert-art.ps1 prints them) and its size on
  -- the book (art pixels to the book's units). The pages lie over its inner edge.
  local book = f.book
  local P = B.PAGES
  local file = ns.MEDIA .. "BookPages"
  local function piece(l, r, t, b)
    local s = f:CreateTexture(nil, "ARTWORK", nil, 1)
    if s:SetTexture(file) == false then Theme:Fill(s, "page2")
    else s:SetTexCoord(l / P.W, r / P.W, t / P.H, b / P.H); UI.PaperTint(s) end
    return s
  end
  local k, band, foot, run = P.SCALE, P.SIDE, P.FOOT, P.RUN
  local up = (P.LOW - (P.H - foot)) * k -- (the corners' top, over the pages' foot: they hold the inner rounding)
  local stacks = {}
  for _, at in ipairs({ "LEFT", "RIGHT" }) do
    local left = at == "LEFT"
    local x0, x1 = left and 0 or P.W - band, left and band or P.W
    -- The side: from the book's top down to its corner.
    local s = piece(x0, x1, 0, P.H - foot)
    s:SetWidth(band * k)
    s:SetPoint(left and "TOPRIGHT" or "TOPLEFT", book, left and "TOPLEFT" or "TOPRIGHT", left and P.INSIDE * k or -P.INSIDE * k, 0)
    s:SetPoint(left and "BOTTOMRIGHT" or "BOTTOMLEFT", book, left and "BOTTOMLEFT" or "BOTTOMRIGHT",
      left and P.INSIDE * k or -P.INSIDE * k, up)
    -- The corner, then the run toward the spine.
    local c0, c1 = left and 0 or P.W - run, left and run or P.W
    local cn = piece(c0, c1, P.H - foot, P.H)
    cn:SetSize(run * k, foot * k)
    cn:SetPoint(left and "TOPLEFT" or "TOPRIGHT", s, left and "BOTTOMLEFT" or "BOTTOMRIGHT")
    local r0, r1 = left and run or P.W / 2 + P.DIP / 2, left and P.W / 2 - P.DIP / 2 or P.W - run
    local rn = piece(r0, r1, P.H - foot, P.H)
    rn:SetHeight(foot * k)
    rn:SetPoint(left and "TOPLEFT" or "TOPRIGHT", cn, left and "TOPRIGHT" or "TOPLEFT")
    rn:SetPoint(left and "TOPRIGHT" or "TOPLEFT", book, "BOTTOM", left and -P.DIP / 2 * k or P.DIP / 2 * k, up)
    stacks[#stacks + 1] = s; stacks[#stacks + 1] = cn; stacks[#stacks + 1] = rn
  end
  local dip = piece(P.W / 2 - P.DIP / 2, P.W / 2 + P.DIP / 2, P.H - foot, P.H)
  dip:SetSize(P.DIP * k, foot * k)
  dip:SetPoint("TOP", book, "BOTTOM", 0, up)
  table.insert(stacks, 1, dip)
  self.stacks = keep(stacks)
  -- (The addon's mark is the window's seal on the cover's top left corner, in Book as in Frame: the name stamped on the
  -- cover's foot "looks like shit", the owner after the check of 28 Nov 2026 12:03, "just the old spot".)
  -- The pages curve into the spine: a deeper shadow at the gutter and a soft light where the paper rises.
  self.gut = {}
  for _, side in ipairs({ "left", "right" }) do
    local p, left = book[side], side == "left"
    local g = UI.GradientTex(p, "ARTWORK", "HORIZONTAL", left and { "000000", 0 } or { "000000", 0.32 },
      left and { "000000", 0.32 } or { "000000", 0 }, -6)
    g:SetWidth(34)
    g:SetPoint(left and "TOPRIGHT" or "TOPLEFT"); g:SetPoint(left and "BOTTOMRIGHT" or "BOTTOMLEFT")
    local lift = UI.GradientTex(p, "ARTWORK", "HORIZONTAL", { "FFFFFF", 0 }, { "FFFFFF", 0 }, -7)
    UI.SetGradient(lift, "HORIZONTAL", { 1, 0.97, 0.9, left and 0 or 0.07 }, { 1, 0.97, 0.9, left and 0.07 or 0 })
    lift:SetWidth(46)
    lift:SetPoint(left and "TOPRIGHT" or "TOPLEFT", g, left and "TOPLEFT" or "TOPRIGHT")
    lift:SetPoint(left and "BOTTOMRIGHT" or "BOTTOMLEFT", g, left and "BOTTOMLEFT" or "BOTTOMRIGHT")
    self.gut[#self.gut + 1] = g; self.gut[#self.gut + 1] = lift
  end
  -- Age on the pages (U360): stains on the right page's top outer corner and, turned round, on the left page's foot,
  -- where a thumb turns it (its top corner holds the crest and the name). Over the paper, under what lies on it; Book
  -- only, and not on the pages lent to a game window (B:Lent).
  self.stains = {}
  for _, side in ipairs({ "left", "right" }) do
    local p, left = book[side], side == "left"
    local s = p:CreateTexture(nil, "BACKGROUND", nil, 5)
    if s:SetTexture(ns.MEDIA .. "BookStains") == false then s:Hide()
    else
      s:SetSize(B.STAIN, B.STAIN); s:SetAlpha(B.STAIN_ALPHA)
      UI.PaperTint(s) -- (in the paper's tint: darker marks on Night's dark pages too, never lighter)
      if left then s:SetPoint("BOTTOMLEFT"); s:SetTexCoord(1, 0, 1, 0) else s:SetPoint("TOPRIGHT") end
      self.stains[#self.stains + 1] = s
    end
  end
  -- Ribbons and bookmarks: over the leather and the stacks, under the pages (their roots go in between them).
  local holder = CreateFrame("Frame", nil, f)
  holder:SetAllPoints()
  holder:SetFrameLevel(f:GetFrameLevel() + 1)
  holder.layoutBeside = true -- (outside the window by design: the layout check, Dev/Layout.lua)
  only[#only + 1] = holder
  self.holder = holder
  self.ribs = {}
  for id, nb in pairs(W.navItems) do self.ribs[id] = self:NewRibbon(holder, id, nb) end
  self.marks = {}
  -- The bookmarks hang inside, over the paper and the header (their own holder, above the pages).
  local hang = CreateFrame("Frame", nil, f)
  hang:SetAllPoints()
  hang:SetFrameLevel(f:GetFrameLevel() + 40)
  only[#only + 1] = hang
  self.hang = hang
  for _, key in ipairs(B.MARKS) do self.marks[key] = self:NewMark(hang, key, f.header[key]) end
  -- The round buttons wait here in Book, out of sight with their state (shown, the inbox's count).
  self.hold = CreateFrame("Frame", nil, f)
  self.hold:Hide()
  self:BuildHead(f.header)
  self:BuildEars(book)
  self:BuildLeaf(book)
  -- The window's closed cover, for opening, closing and the flight to the tracker (on the screen, above the window).
  local stand = self:Front(UIParent, 580, 30)
  stand:SetFrameStrata("DIALOG")
  stand:EnableMouse(false)
  stand:Hide()
  self.stand = stand
  -- The cover's inside, as it swings over the spine: the plain leather of the open cover's top border.
  local inside = CreateFrame("Frame", nil, UIParent)
  inside:SetFrameStrata("DIALOG")
  inside.tex = inside:CreateTexture(nil, "ARTWORK")
  inside.tex:SetAllPoints()
  if inside.tex:SetTexture(ns.MEDIA .. "BookCover") == false then Theme:Fill(inside.tex, "frame")
  else inside.tex:SetTexCoord(0.3, 0.7, 0.04, 0.14); B.Leather(inside.tex) end
  inside.shade = UI.GradientTex(inside, "OVERLAY", "HORIZONTAL", { "000000", 0.55 }, { "000000", 0.1 })
  inside.shade:SetAllPoints()
  inside:Hide()
  self.inside = inside
  -- While the cover opens, the window is still unseen: it takes no clicks (a quick second click landed on a ribbon).
  self.block = CreateFrame("Frame", nil, UIParent)
  self.block:SetFrameStrata("DIALOG")
  self.block:EnableMouse(true); self.block:EnableMouseWheel(true)
  self.block:Hide()
  Theme:Register(function() B:PaintHead() end)
  self:Apply()
end

-- A ribbon for a sidebar entry: the owner's cloth, dyed, with the entry's icon and word, its count, and its shadow on
-- the leather. A click is the entry's own.
function B:NewRibbon(holder, id, nb)
  local r = CreateFrame("Button", nil, holder)
  r:SetHeight(40)
  r.shadow = r:CreateTexture(nil, "BACKGROUND")
  r.shadow:SetPoint("TOPLEFT", 3, -4); r.shadow:SetPoint("BOTTOMRIGHT", 2, -4)
  r.cloth = r:CreateTexture(nil, "ARTWORK")
  r.cloth:SetAllPoints()
  local cloth = r.cloth:SetTexture(ns.MEDIA .. "BookRibbon") ~= false
  if cloth then r.shadow:SetTexture(ns.MEDIA .. "BookRibbon"); r.shadow:SetVertexColor(0.08, 0.03, 0, 0.55)
  else r.cloth:SetColorTexture(1, 1, 1); r.shadow:SetColorTexture(0.08, 0.03, 0, 0.45) end
  -- Darker where it goes in between the pages.
  r.root = UI.GradientTex(r, "OVERLAY", "HORIZONTAL", { "000000", 0 }, { "000000", 0.5 }, 1)
  r.root:SetPoint("TOPRIGHT"); r.root:SetPoint("BOTTOMRIGHT"); r.root:SetWidth(34)
  r.icon = UI.Round(r, "OVERLAY", 22, 2)
  r.icon:SetPoint("LEFT", r, "LEFT", B.RIB_TIP + B.RIB_GAP_ICON, 0) -- (just after the swallowtail)
  UI.SetIcon(r.icon, ns.ICONS[id] or ns.ICONS.rules)
  r.label = UI.Text(r, B.RIB_FONT, nil, "title")
  r.label:SetPoint("LEFT", r.icon, "RIGHT", B.RIB_GAP_ICON, 0)
  r.label:SetShadowOffset(1, -1); r.label:SetShadowColor(0, 0, 0, 0.9)
  r.label:SetJustifyH("LEFT")
  r.badge = UI.Badge(r)
  r.badge:SetFrameLevel(r:GetFrameLevel() + 3)
  r.badge:SetPoint("CENTER", r.icon, "TOPRIGHT", 0, 0)
  r.badge:SetCount(0)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  if cloth then hl:SetTexture(ns.MEDIA .. "BookRibbon"); hl:SetBlendMode("ADD"); hl:SetVertexColor(0.22, 0.18, 0.12)
  else hl:SetColorTexture(1, 1, 1, 0.08) end
  r.arts = cloth and { r.cloth, r.shadow, hl } or {}
  r.id = id
  r:SetScript("OnClick", function() local fn = nb:GetScript("OnClick"); if fn then fn(nb) end end)
  -- Pulled out a little under the pointer.
  r:SetScript("OnEnter", function() r.over = true; B:PlaceRibbon(r) end)
  r:SetScript("OnLeave", function() r.over = nil; B:PlaceRibbon(r) end)
  r:Hide()
  return r
end

-- What a word needs out of the cover's edge: the tip, the icon, the word and RIB_END to the pages' edge (the word as
-- wide as it is, up to the longest ribbon's room).
B.RIB_LEAD = B.RIB_TIP + 2 * B.RIB_GAP_ICON + 22
function B.RibbonNeed(r)
  local room = B.RIB_OUT + B.SIDE - B.RIB_LEAD - B.RIB_END
  -- (6 to spare: the game draws a word a pixel or two wider at another size, Journey Admin was cut in full screen,
    -- the check of 28 Nov 2026 19:09.)
  local word = math.min(room, (r.label:GetUnboundedStringWidth() or room) + 6)
  r.label:SetWidth(word)
  return math.max(B.RIB_TIP, math.ceil(B.RIB_LEAD + word + B.RIB_END - B.SIDE))
end
-- Every ribbon as long as the longest word needs (self.ribReach), the open page's pulled out further and the pointed one
-- a little (the owner after the check of 28 Nov 2026 15:28: each cut to its own word was "to messy. Only the page you
-- are on should be longer. Otherwise same size for each ribbon"); r.reach is how far it comes out of the cover's edge.
function B:PlaceRibbon(r)
  local pull = (r.on and B.RIB_PULL or 0) + (r.over and 6 or 0)
  r.reach = self.ribReach or B.RibbonNeed(r)
  local w = r.reach + pull + B.SIDE + 12 -- (the ribbon runs 12 under the pages)
  r:ClearAllPoints()
  r:SetPoint("TOPLEFT", self.f, "TOPLEFT", -(r.reach + pull), r.y or 0)
  r:SetWidth(w)
  -- The cloth cut, not squeezed: its tip keeps its shape, the cut end lies under the pages.
  for _, t in ipairs(r.arts) do t:SetTexCoord(0, math.min(1, w / B.RIB_ART_W), 0, 1) end
end

-- A bookmark on the top edge for a header button (src): its icon, its count (the inbox), the button's own click.
local TIPS = { chars = "YOUR_CHARACTERS", inbox = "INBOX", settings = "SETTINGS", help = "WALK_PAGE", bug = "BUG_T",
  close = "CLOSE" }
-- A window mark's glyph: the source button's own (the game's red cross, its expand or condense), as it shows now.
local function mirror(glyph, src)
  if src.Paint then src:Paint() end
  local t = src.GetNormalTexture and src:GetNormalTexture()
  local atlas = t and t.GetAtlas and t:GetAtlas()
  if atlas then glyph:SetAtlas(atlas) return true end
  local file = t and t:GetTexture()
  if file then glyph:SetTexture(file); glyph:SetTexCoord(t:GetTexCoord()) return true end
  return false
end
function B:NewMark(holder, key, src)
  local m = CreateFrame("Button", nil, holder)
  m:SetSize(B.MARK_W, B.MARK_H)
  m.shadow = m:CreateTexture(nil, "BACKGROUND")
  m.shadow:SetPoint("TOPLEFT", 2, -2); m.shadow:SetPoint("BOTTOMRIGHT", 2, -2)
  m.cloth = m:CreateTexture(nil, "ARTWORK")
  m.cloth:SetAllPoints()
  if m.cloth:SetTexture(ns.MEDIA .. "BookRibbon") == false then
    m.cloth:SetColorTexture(1, 1, 1); m.shadow:SetColorTexture(0.08, 0.03, 0, 0.35)
  else
    B.Hang(m.cloth, 0.3); m.shadow:SetTexture(ns.MEDIA .. "BookRibbon"); B.Hang(m.shadow, 0.3)
    m.shadow:SetVertexColor(0.08, 0.03, 0, 0.45)
  end
  dye(m.cloth, "mark")
  -- Darker where it comes out from under the cover's top.
  m.root = m:CreateTexture(nil, "ARTWORK", nil, 1)
  m.root:SetPoint("TOPLEFT"); m.root:SetPoint("TOPRIGHT"); m.root:SetHeight(12)
  UI.SetGradient(m.root, "VERTICAL", { 0, 0, 0, 0 }, { 0, 0, 0, 0.45 })
  if WINDOW_MARK[key] then
    m.icon = m:CreateTexture(nil, "OVERLAY", nil, 2)
    m.icon:SetSize(20, 20)
    mirror(m.icon, src)
  else
    m.icon = UI.Round(m, "OVERLAY", 20, 2)
    if not UI.SetIcon(m.icon, ns.ICONS[MARK_ICON[key]]) and key == "bug" then UI.SetIcon(m.icon, ns.ICONS.bugSpare) end
  end
  m.icon:SetPoint("CENTER", m, "BOTTOM", 0, 20)
  m.home = src:GetParent() -- (where its button goes back to in Frame)
  if key == "inbox" then
    m.badge = UI.Badge(m)
    m.badge:SetPoint("CENTER", m.icon, "TOPRIGHT", 0, 0)
    m.badge:SetFrameLevel(m:GetFrameLevel() + 3)
  end
  local hl = m:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", m.icon, -2, 2); hl:SetPoint("BOTTOMRIGHT", m.icon, 2, -2)
  hl:SetTexture("Interface\\Buttons\\UI-Common-MouseHilight"); hl:SetBlendMode("ADD")
  m:SetScript("OnClick", function() local fn = src:GetScript("OnClick"); if fn then fn(src) end end)
  m:SetScript("OnEnter", function()
    m.over = true; B:RefreshMarks()
    local tip = key == "full" and (ns.Window:IsFullscreen() and L.FULLSCREEN_LEAVE or L.FULLSCREEN) or L[TIPS[key]]
    GameTooltip:SetOwner(m, "ANCHOR_BOTTOM"); GameTooltip:SetText(tip); GameTooltip:Show()
  end)
  m:SetScript("OnLeave", function() m.over = nil; B:RefreshMarks(); GameTooltip:Hide() end)
  m.src, m.key = src, key
  return m
end

-- The header in Book is Frame's (the owner's pick after the check of 29 Nov 2026, note 84: "Do the same as in the
-- Frame option"; it was a running head printed on the pages, then the name on a ribbon): its picture, shades and gold
-- line, the crest, the name and the chapter's box, on one line over the pages inside the cover.
-- Set into the leather's opening as a panel of its own (the owner after the check of 29 Nov 2026: it "clips on top of
-- the leather frame in a not so nice way. Is it possible to slightly frame it"): its picture HEAD_INSET inside the
-- header at the top and sides, that rim a slim brass edge as the cover's corners at small scale (a dark line on the
-- leather, the brass, a dark line on the picture), and a soft shadow on the picture where the leather lies over it.
-- Book only (B:Apply, B:InsetHead): Frame keeps its own header.
B.HEAD_INSET = 3
B.HEAD_BRASS = { 0.74, 0.58, 0.32, 1 } -- (the brass corners' tone)
function B:BuildHead(h)
  self.band = h.band -- (Frame's header picture, its shades and its gold line)
  self.nameFont = h.name:GetFont()
  local rim, inks = {}, { { 0.06, 0.03, 0.01, 0.95 }, B.HEAD_BRASS, { 0, 0, 0, 0.7 } }
  for i, c in ipairs(inks) do
    local o = i - 1
    for _, side in ipairs({ "TOP", "LEFT", "RIGHT" }) do
      local t = h:CreateTexture(nil, "BORDER", nil, 1)
      t:SetColorTexture(unpack(c))
      if side == "TOP" then
        t:SetPoint("TOPLEFT", o, -o); t:SetPoint("TOPRIGHT", -o, -o); t:SetHeight(1)
      else
        local x = side == "LEFT" and o or -o
        t:SetPoint("TOP" .. side, x, -o); t:SetPoint("BOTTOM" .. side, x, 0); t:SetWidth(1)
      end
      t.edge = i == 2 and "brass" or "dark"
      rim[#rim + 1] = t
    end
  end
  -- The leather's shadow on the picture: deeper under its top edge than at its sides.
  local I = B.HEAD_INSET
  for _, s in ipairs({ { "TOP", 10, 0.55 }, { "LEFT", 6, 0.35 }, { "RIGHT", 6, 0.35 } }) do
    local t = h:CreateTexture(nil, "BACKGROUND", nil, 4)
    local dark, clear = { 0, 0, 0, s[3] }, { 0, 0, 0, 0 }
    if s[1] == "TOP" then
      t:SetPoint("TOPLEFT", I, -I); t:SetPoint("TOPRIGHT", -I, -I); t:SetHeight(s[2])
      UI.SetGradient(t, "VERTICAL", clear, dark) -- (a gradient runs bottom to top)
    else
      local left = s[1] == "LEFT"
      t:SetPoint("TOP" .. s[1], left and I or -I, -I); t:SetPoint("BOTTOM" .. s[1], left and I or -I, 0); t:SetWidth(s[2])
      UI.SetGradient(t, "HORIZONTAL", left and dark or clear, left and clear or dark)
    end
    t.edge = "shadow"
    rim[#rim + 1] = t
  end
  for _, t in ipairs(rim) do t:Hide() end
  self.headRim = rim
end

-- The header's picture and shades inside its rim in Book, across the whole header in Frame.
function B:InsetHead(on)
  if not self.headRim then return end
  local h = self.f.header
  local art, shade1, shade2 = self.band[1], self.band[2], self.band[3]
  local I = on and B.HEAD_INSET or 0
  art:ClearAllPoints(); art:SetPoint("TOPLEFT", I, -I); art:SetPoint("BOTTOMRIGHT", -I, 0)
  shade1:ClearAllPoints(); shade1:SetPoint("TOPLEFT", I, -I); shade1:SetPoint("BOTTOMLEFT", I, 0)
  shade2:ClearAllPoints(); shade2:SetPoint("TOPLEFT", shade1, "TOPRIGHT"); shade2:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -I, 0)
  for _, t in ipairs(self.headRim) do t:SetShown(on) end
end

-- A title's ribbon pasted on a page (the book's name, a box's title over the book): the bookmarks' cloth in two
-- halves, mirrored, so each end is a swallowtail; its shadow under it. Shadows, then cloth; hidden until laid.
B.TAG_H, B.TAG_END = 30, 32
function B.Tag(on)
  local tag = {}
  for i = 1, 4 do
    local t = on:CreateTexture(nil, i <= 2 and "BORDER" or "ARTWORK", nil, i <= 2 and 6 or 1)
    if t:SetTexture(ns.MEDIA .. "BookRibbon") == false then t:SetColorTexture(1, 1, 1) end
    t:SetHeight(B.TAG_H)
    if i <= 2 then t:SetVertexColor(0.08, 0.03, 0, 0.5) else dye(t, "mark") end
    t:Hide()
    tag[i] = t
  end
  return tag
end
-- Lays it under the words fs (as wide as they are, TAG_END more at each side) whose middle is mid from rel's left, at
-- rel's middle height plus y; none without words.
function B.LayTag(tag, fs, rel, mid, y)
  local text = fs:GetText()
  local tw = (text and text ~= "") and math.min(fs:GetUnboundedStringWidth(), fs:GetWidth()) or 0
  for _, t in ipairs(tag) do t:SetShown(tw > 0) end
  if tw <= 0 then return end
  B.LaySpan(tag, rel, mid, math.ceil(tw / 2) + B.TAG_END, y)
end
-- Lays it half wide each side of mid from rel's left, at rel's middle height plus y (the viewing bar's ribbon too, its
-- words and its Back: W:LayWatchBar), and shows it.
function B.LaySpan(tag, rel, mid, half, y)
  -- (The cloth's length at this height: the ribbons draw it RIB_ART_W long at 40 high. Longer, it stretches a little.)
  local k = math.min(1, half / (B.RIB_ART_W * B.TAG_H / 40))
  for i, t in ipairs(tag) do
    local right, shadow = i % 2 == 0, i <= 2
    t:ClearAllPoints()
    t:SetWidth(half)
    t:SetPoint(right and "LEFT" or "RIGHT", rel, "LEFT", mid + (shadow and 2 or 0), (y or 0) + (shadow and -3 or 0))
    if right then t:SetTexCoord(k, 0, 0, 1) else t:SetTexCoord(0, k, 0, 1) end
    t:Show()
  end
end

-- Folded corners at the bottom of the pages: the last or next page in ribbon order.
function B:BuildEars(book)
  self.ears = {}
  for _, side in ipairs({ "left", "right" }) do
    local left = side == "left"
    local corner = left and "BOTTOMLEFT" or "BOTTOMRIGHT"
    local e = CreateFrame("Button", nil, book)
    e:SetSize(28, 28)
    e:SetPoint(corner, book, corner, left and 3 or -3, 3)
    e:SetFrameLevel(book:GetFrameLevel() + 25)
    e:SetClipsChildren(true)
    local inner = CreateFrame("Frame", nil, e)
    inner:SetAllPoints()
    local flap = UI.Solid(inner, "ARTWORK", "page2", 1)
    flap:SetSize(40, 40); flap:SetPoint("CENTER", e, corner, 0, 0)
    flap:SetRotation(math.pi / 4)
    local fold = UI.Solid(inner, "OVERLAY", "000000", 0.28)
    fold:SetSize(42, 2); fold:SetPoint("CENTER", e, corner, left and 14 or -14, 14)
    fold:SetRotation(left and -math.pi / 4 or math.pi / 4)
    e.dir = left and -1 or 1
    e:SetScript("OnClick", function() B:Ear(e.dir) end)
    e:SetScript("OnEnter", function() e:SetSize(38, 38) end)
    e:SetScript("OnLeave", function() e:SetSize(28, 28) end)
    UI.Tooltip(e, left and L.BOOK_PREV or L.BOOK_NEXT)
    e:Hide()
    self.ears[side] = e
  end
end

-- The leaf that turns: the page's paper sweeping over the spine, with its shadow on the page it uncovers.
function B:BuildLeaf(book)
  local leaf = CreateFrame("Frame", nil, book)
  leaf:SetFrameLevel(book:GetFrameLevel() + 60)
  leaf.paper = UI.Solid(leaf, "ARTWORK", "page1", 1)
  leaf.paper:SetAllPoints()
  leaf.wash = UI.GradientTex(leaf, "ARTWORK", "HORIZONTAL", { "page2", 1 }, { "page1", 0 }, 1)
  leaf.wash:SetAllPoints()
  leaf.shadow = leaf:CreateTexture(nil, "OVERLAY")
  leaf.shadow:SetWidth(24)
  leaf:Hide()
  self.leaf = leaf
end

---------------------------------------------------------------------------
-- Book or Frame
---------------------------------------------------------------------------
function B:Apply()
  local W, f = self.W, self.f
  if not f then return end
  local on, BW, SIDE, h = self:On(), B.BW, B.SIDE, f.header
  for _, t in ipairs(self.only) do t:SetShown(on) end
  for _, t in ipairs(self.gut) do t:SetShown(on and not f.book.flat and not W.hosted) end
  self:Spine(on and not W.hosted)
  for _, t in ipairs(self.stains) do t:SetShown(on and not W.hosted) end
  f.frameArt:SetShown(not on)
  h:ClearAllPoints()
  if on then
    h:SetPoint("TOPLEFT", SIDE - B.HEAD_OUT, -BW); h:SetPoint("TOPRIGHT", B.HEAD_OUT - SIDE, -BW); h:SetHeight(B.HEAD)
    h:SetFrameLevel(f.book:GetFrameLevel() + 3)
  else
    h:SetPoint("TOPLEFT", 2, -2); h:SetPoint("TOPRIGHT", -2, -2); h:SetHeight(W.HEADER - 2)
    h:SetFrameLevel(f:GetFrameLevel() + 1)
  end
  self:InsetHead(on)
  for _, key in ipairs(B.MARKS) do h[key]:SetParent(on and self.hold or self.marks[key].home) end
  h.close:ClearAllPoints()
  -- (Frame: inside the window, left of the frame's gold corner, B.FRAME_CLOSE: on the corner, under its filigree, they
  -- were hard to see and to hit, the check of 29 Nov 2026, shots 296-301.)
  if on then h.close:SetPoint("CENTER", f, "TOPRIGHT", -30, -20) else h.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", unpack(B.FRAME_CLOSE)) end
  f.body:ClearAllPoints()
  if on then
    f.body:SetPoint("TOPLEFT", SIDE, -(BW + B.HEAD)); f.body:SetPoint("BOTTOMRIGHT", -SIDE, BW)
  else
    f.body:SetPoint("TOPLEFT", 2, -(W.HEADER + 14)); f.body:SetPoint("BOTTOMRIGHT", -16, 16)
  end
  W:AnchorBook()
  f.grip:ClearAllPoints()
  f.grip:SetSize(on and 30 or 18, on and 30 or 18)
  f.grip:SetPoint("BOTTOMRIGHT", on and -2 or -9, on and 2 or 9)
  if not on then
    for _, r in pairs(self.ribs) do r:Hide() end
    for _, e in pairs(self.ears) do e:Hide() end
    self.leaf:Hide()
    self.stand:Hide(); self.inside:Hide()
    f:SetAlpha(1)
  end
  Theme:Apply()
end

-- In Book the window has no backdrop of its own: the cover is its edge.
function B:PaintHead()
  local f = self.f
  if not f or not self:On() then return end
  f:SetBackdropColor(0, 0, 0, 0); f:SetBackdropBorderColor(0, 0, 0, 0)
end

---------------------------------------------------------------------------
-- Refresh (W:Draw, in Book)
---------------------------------------------------------------------------
-- Frame's header on one line, HEAD high: the crest, the name in Frame's font (28, smaller until it fits, 16 at least)
-- and the chapter's box beside it, all clear of the bookmarks. Outside a fellowship nothing: the seal on the corner is
-- the book's mark (the owner after the check of 28 Nov 2026 14:20: "The text for JTF is not needed when we have the icon").
function B:RefreshHead(ctx)
  local f = self.f
  local h, book = f.header, f.book
  local w = f:GetWidth() - 2 * (B.SIDE - B.HEAD_OUT)
  self:RefreshMarks()
  local free = (self.marksLeft or w) - 12
  local inF = ctx and ctx.inFellow
  local name, chip = ns.Pages:Header(ctx)
  h.crest:ClearAllPoints(); h.crest:SetPoint("LEFT", h, "LEFT", 16, 0)
  h.crest:SetShown(inF and true or false)
  local lead = 16 + h.crest:GetWidth() + ns.Window.CrestGap(ctx)
  h.name:ClearAllPoints(); h.name:SetPoint("LEFT", h, "LEFT", lead, 0); h.name:SetJustifyH("LEFT")
  h.chip.text:SetText(inF and chip or "")
  h.chip:SetWidth(h.chip.text:GetStringWidth() + 20)
  h.chip:SetShown(inF and true or false)
  local mine = inF and ns.Window:ShowsMine() -- (My fellowships' arrow after the name, U378)
  local room = free - lead - (inF and h.chip:GetWidth() + 16 or 0) - (mine and ns.Window.MINE_W + 4 or 0)
  h.name:SetText(inF and name or "")
  ns.Window.FitName(h.name, room)
  h.name:SetWidth(math.max(1, math.min(room, h.name:GetUnboundedStringWidth() + 2)))
  ns.Window:PlaceMine(mine and true or false)
  h.chip:ClearAllPoints(); h.chip:SetPoint("LEFT", mine and h.mine or h.name, "RIGHT", mine and 12 or 16, 0)
  self:PlaceWatchBar()
  for _, t in ipairs(self.gut) do t:SetShown(not book.flat) end
  for _, t in ipairs(self.stains) do t:Show() end
  self:Spine(true)
end

-- Following another character's fellowship: its bar on the cover's top edge, over the pages, inside the window (the
-- owner's note after the check of 29 Nov 2026: "should be on the frame of the book over the book pages inside the frame
-- of the addon"; it lay over the running head). In the leather's middle, clear of the seal and the corners' brass.
-- From RefreshHead and W:RefreshWatchBar. False when the bar does not show.
B.WATCH_MAX = 620
function B:PlaceWatchBar()
  local wb = self.W and self.W.watchBar
  if not (wb and wb:IsShown() and self.f) then return false end
  wb:ClearAllPoints()
  wb:SetSize(math.max(220, math.min(B.WATCH_MAX, self.f:GetWidth() - 2 * B.SIDE - 280)), B.BW - 6)
  wb:SetPoint("CENTER", self.f, "TOP", 0, -B.BW / 2)
  wb:SetFrameLevel(self.f:GetFrameLevel() + 40) -- (over the cover's leather and brass)
  self.W:LayWatchBar() -- (its ribbon at this width)
  return true
end

-- The thin gap between the two pages: in Book the spine, closed in the leather's dark (a see-through shade there let
-- the world behind show as a line the pages' height: the window has no backdrop in Book, #50 of the check of 28 Nov
-- 2026 12:03); in Frame and on pages lent to a game window, the shade over the window's own background.
B.SPINE, B.SPINE_FRAME = { 0.07, 0.04, 0.02, 1 }, { 0, 0, 0, 0.25 }
function B:Spine(closed)
  local fold = self.f and self.f.book.fold
  if fold then fold:SetColorTexture(unpack(closed and B.SPINE or B.SPINE_FRAME)); fold.closed = closed end -- (the self-test reads it)
end

-- Bookmarks for the header buttons that show, packed from the right, left of the cover's corner and its buttons.
-- From the right, each hanging from the paper's top edge (pulled down a little under the pointer); a gap between the
-- window's two and the rest. self.marksLeft: where the leftmost starts, from the header's left (B:RefreshHead keeps
-- the name and the chapter's box clear of it).
function B:RefreshMarks()
  local f = self.f
  if not f or not self:On() then return end
  local x = f:GetWidth() - B.SIDE - B.MARK_RIGHT - B.MARK_W
  for i = #B.MARKS, 1, -1 do
    local key = B.MARKS[i]
    local m = self.marks[key]
    -- (The window's two always show; the others as their buttons do, which wait unseen in Book.)
    local on = WINDOW_MARK[key] or m.src:IsShown()
    m:SetShown(on)
    if on then
      if key == "full" then mirror(m.icon, m.src) end
      m:ClearAllPoints()
      m:SetPoint("TOPLEFT", f, "TOPLEFT", x, -(B.BW - 2) - (m.over and 4 or 0))
      self.marksLeft = x - (B.SIDE - B.HEAD_OUT)
      x = x - B.MARK_STEP - (key == "full" and B.MARK_GAP or 0)
    end
  end
  local mb = self.marks.inbox.badge
  mb:SetCount(ns.Inbox and ns.Inbox:Count() or 0)
end

-- The ribbons for the sidebar's groups (nav as Pages:Nav gives it), the open page's pulled out; the folded corners.
function B:RefreshRibbons(nav, page, ctx)
  local f, Pages = self.f, ns.Pages
  local count = 0
  for _, g in ipairs(nav) do count = count + #g.items end
  local room = f:GetHeight() - B.RIB_TOP - 24 - math.max(0, #nav - 1) * B.RIB_GAP
  local step = math.min(B.RIB_STEP, math.floor(room / math.max(1, count)))
  for _, r in pairs(self.ribs) do r:Hide() end
  local order, y, mark = {}, -B.RIB_TOP, Pages:NavItem(page)
  for gi, group in ipairs(nav) do
    if gi > 1 then y = y - B.RIB_GAP end
    local key = group.label == L.NAV_ADMIN_GROUP and "admin" or group.label == L.NAV_FELLOWSHIP and "fellowship" or "journey"
    for _, id in ipairs(group.items) do
      local r, def = self.ribs[id], Pages:Get(id)
      if r then
        r.y, r.on = y, id == mark
        r:SetHeight(step - 6)
        r.label:SetText(group.labels and group.labels[id] or def and def.label or id)
        r.label:SetTextColor(Theme:RGBA(r.on and "goldText" or "chipText"))
        r.badge:SetCount(def and def.badge and def.badge(ctx) or 0)
        dye(r.cloth, key, r.on)
        UI.SetIcon(r.icon, ns.ICONS[id] or ns.ICONS.rules, key) -- (its disc in its ribbon's dye, U358)
        r:Show()
        order[#order + 1] = id
        y = y - step
      end
    end
  end
  -- One length for all, the longest word's; then each placed.
  local reach = B.RIB_TIP
  for _, id in ipairs(order) do reach = math.max(reach, B.RibbonNeed(self.ribs[id])) end
  self.ribReach = reach
  for _, id in ipairs(order) do self:PlaceRibbon(self.ribs[id]) end
  self.order = order
  self:RefreshEars(mark)
end

local function indexOf(list, v) for i, x in ipairs(list or {}) do if x == v then return i end end end
function B:RefreshEars(mark)
  local i = indexOf(self.order, mark)
  self.ears.left:SetShown(i ~= nil and i > 1)
  self.ears.right:SetShown(i ~= nil and i < #self.order)
end

-- The pages lent to a game window (Part of the game, W:DrawHosted): they keep the game's look there (SPEC §4), so no
-- spine's shade, no stains and no folded corners. W:Draw shows them again in the book.
function B:Lent()
  self:Spine(false)
  for _, t in ipairs(self.gut or {}) do t:Hide() end
  for _, t in ipairs(self.stains or {}) do t:Hide() end
  for _, e in pairs(self.ears or {}) do e:Hide() end
end

function B:Ear(dir)
  local i = indexOf(self.order, ns.Pages:NavItem(self.W.current))
  local id = i and self.order[i + dir]
  if id then self.W:ShowPage(id) end
end

---------------------------------------------------------------------------
-- Turning pages: one leaf sweeps over the spine, the new page under it, only when the tab changes (the owner, 28 Nov
-- 2026: "Only play 'changing pages' animation when changing tabs"): a page under the same ribbon (a dungeon's page from
-- Dungeons, Inspect, Back) opens in place. Returns true when the tab changed (a leaf turns, unless Reduce effects).
---------------------------------------------------------------------------
function B:Turn(from, to)
  local Pages = ns.Pages
  local a = from and indexOf(self.order, Pages:NavItem(from))
  local b = to and indexOf(self.order, Pages:NavItem(to))
  if not (a and b) or a == b then return false end
  if not self:Still() then self:Sweep(b < a and -1 or 1) end -- (Reduce effects: the page sound, no leaf)
  return true
end

function B:Sweep(dir)
  local leaf, book = self.leaf, self.f.book
  leaf.shadow:ClearAllPoints()
  leaf.shadow:SetPoint(dir > 0 and "TOPLEFT" or "TOPRIGHT", leaf, dir > 0 and "TOPRIGHT" or "TOPLEFT")
  leaf.shadow:SetPoint(dir > 0 and "BOTTOMLEFT" or "BOTTOMRIGHT", leaf, dir > 0 and "BOTTOMRIGHT" or "BOTTOMLEFT")
  UI.SetGradient(leaf.shadow, "HORIZONTAL", { 0, 0, 0, dir > 0 and 0.3 or 0 }, { 0, 0, 0, dir > 0 and 0 or 0.3 })
  self:Tween("leaf", B.LEAF, function(t)
    local W = book:GetWidth()
    local a, b = ease(math.min(1, t / 0.7)), t < 0.45 and 0 or ease((t - 0.45) / 0.55)
    local l, w
    if dir > 0 then l = W - W * a; w = (W - W * b) - l else l = W * b; w = W * a - l end
    leaf:SetShown(w > 1 and t < 1)
    leaf:ClearAllPoints()
    leaf:SetPoint("TOPLEFT", book, "TOPLEFT", l, 0); leaf:SetPoint("BOTTOMLEFT", book, "BOTTOMLEFT", l, 0)
    leaf:SetWidth(math.max(1, w))
  end, function() leaf:Hide() end)
end

---------------------------------------------------------------------------
-- The cover: opening and closing, and the flight to the tracker and back (U341)
---------------------------------------------------------------------------
-- A rectangle on the screen (UIParent's units): its middle and width; x0 and x1 a part of the frame's width.
local function rectOf(fr, x0, x1)
  local l, b, w, h = fr:GetLeft(), fr:GetBottom(), fr:GetWidth(), fr:GetHeight()
  if not l or not b then return nil end
  local s = fr:GetEffectiveScale() / UIParent:GetEffectiveScale()
  x0, x1 = x0 or 0, x1 or w
  return { x = (l + (x0 + x1) / 2) * s, y = (b + h / 2) * s, w = (x1 - x0) * s }
end
-- The window's right half, where the closed cover lies.
function B:HalfRect() local f = self.f; return rectOf(f, f:GetWidth() / 2 - 8, f:GetWidth()) end
-- The tracker's small book (nil: no tracker on screen to fly to, or the two are not one book).
function B:TrackerRect() local TK = ns.Tracker; return self:Joined() and TK and TK.BookRect and TK:BookRect() or nil end

local STAND_W = 580
local function place(fr, r)
  local k = math.max(0.01, r.w / STAND_W)
  fr:SetScale(k)
  fr:ClearAllPoints()
  fr:SetPoint("CENTER", UIParent, "BOTTOMLEFT", r.x / k, r.y / k)
end
local function between(a, b, t) return { x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, w = a.w + (b.w - a.w) * t } end
local function trackerRefresh() if ns.Tracker and ns.Tracker.Refresh then ns.Tracker:Refresh() end end

-- The tracker waits inside the book while it is open, and while the cover flies to it (not during the walkthrough,
-- which shows it).
function B:Holds() return self:Joined() and (self.open or self.flying) == true and not (ns.Walkthrough and ns.Walkthrough.on) end

-- The window showed (W's OnShow, after its first draw): the cover grows out of the tracker and swings open; with no
-- tracker to come from, it swings open in place. The first time after a login or reload in full, quick after.
function B:Opened()
  local f = self.f
  self:FinishAll()
  local from = self:TrackerRect()
  self.open = true
  trackerRefresh()
  local to = not self:Still() and self:HalfRect()
  if not to then f:SetAlpha(1); return end
  local quick = self.swung
  self.swung = true
  local stand, inside = self.stand, self.inside
  paintFront(stand, true)
  stand:SetWidth(STAND_W); stand:Squeeze(1)
  stand:SetAlpha(1)
  f:SetAlpha(0)
  local block, x0, y0, x1, y1 = self.block, self.W:Extents()
  if x0 then
    block:ClearAllPoints(); block:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x0, y0); block:SetSize(x1 - x0, y1 - y0)
    block:Show()
  end
  local function swing()
    -- The front turns over the spine (narrowing to it), then its inside comes down over the left page and fades as the
    -- window shows.
    local k = stand:GetScale()
    stand:ClearAllPoints()
    stand:SetPoint("LEFT", UIParent, "BOTTOMLEFT", (to.x - to.w / 2) / k, to.y / k)
    -- (The words go; the banner in the ring narrows with the cover: Front's Squeeze.)
    stand.name:Hide(); stand.sub:Hide()
    local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local hh, half = f:GetHeight() * s, f:GetWidth() / 2 * s
    self:Tween("cover", quick and B.SWING_QUICK or B.SWING, function(t)
      f:SetAlpha(ease(t))
      local a = math.min(1, t / 0.55)
      stand:SetWidth(math.max(1, STAND_W * (1 - ease(a))))
      stand:Squeeze(stand:GetWidth() / STAND_W)
      stand:SetShown(a < 1)
      local b = t < 0.55 and 0 or (t - 0.55) / 0.45
      inside:SetShown(b > 0 and b < 1)
      if b > 0 then
        inside:ClearAllPoints()
        inside:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", to.x - to.w / 2, to.y + hh / 2)
        inside:SetSize(math.max(1, half * ease(b)), hh)
        inside:SetAlpha(1 - b)
      end
    end, function() stand:Hide(); inside:Hide(); block:Hide(); stand:SetWidth(STAND_W); stand:Squeeze(1); f:SetAlpha(1) end)
  end
  stand:Show()
  if from then
    place(stand, from)
    self:Tween("cover", quick and B.FLY_QUICK or B.FLY, function(t) place(stand, between(from, to, ease(t))) end, swing)
  else
    place(stand, to)
    swing()
  end
end

-- The window hid (W's OnHide). Closing never waits: the window is gone at once, and the closed cover is only a
-- picture on its way to the tracker (or fading where the book lay). aside: it stepped aside for a game window (no
-- move; the tracker shows again).
function B:Closed(aside)
  self:FinishAll()
  self.open = false
  local f, stand = self.f, self.stand
  f:SetAlpha(1)
  local from = not aside and self:On() and not self:Still() and self:HalfRect() -- (Frame: no cover)
  local to = from and self:TrackerRect()
  if not to then trackerRefresh() end
  if not from then return end
  paintFront(stand, true)
  stand:SetWidth(STAND_W); stand:Squeeze(1)
  stand:SetAlpha(1)
  place(stand, from)
  stand:Show()
  if to then
    self.flying = true
    self:Tween("cover", self.swung and B.FLY_QUICK or B.FLY, function(t) place(stand, between(from, to, ease(t))) end,
      function() stand:Hide(); B.flying = nil; trackerRefresh() end)
  else
    self:Tween("cover", 0.22, function(t) stand:SetAlpha(1 - t) end, function() stand:Hide(); stand:SetAlpha(1) end)
  end
end

-- For /jtf check and the walkthrough: the first and last ribbon shown, and the first and last bookmark.
function B:Ribbons()
  local first, last = self.order and self.ribs[self.order[1]], self.order and self.ribs[self.order[#self.order]]
  return first, last
end
function B:Marks()
  local shown = {}
  for _, key in ipairs(B.MARKS) do if self.marks[key]:IsShown() then shown[#shown + 1] = self.marks[key] end end
  return shown[1], shown[#shown]
end
