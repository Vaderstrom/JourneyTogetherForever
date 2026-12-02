-- The layout check (M25, 29 Oct 2026): /jtf check measures every screen it photographs, so the small things that
-- kept turning up in screenshot reviews are found by the game itself. For every visible text in the book:
--   cut       the game shortened it ("…") because it does not fit
--   overlap   its letters run over another text's letters
--   outside   it sticks out of the box it belongs to (the nearest frame with a background), or out of the book
--   empty heading  a section heading (UI.SectionHeader) with nothing under it (the Leader's Rules page kept
--             "Propose a change" over nothing until the brand pictures of 10 Nov 2026 showed it)
--   cut line  a text a list's (UI.Scroll) top or bottom edge cuts through that still shows: only whole lines show (the
--             owner during the check of 29 Nov 2026; U303, the check review of 22 Nov 2026: a half row looked like a
--             mistake, then faded)
--   faint     a text in the page's ink (or a colour within it: a class colour, an amber) that reads under 4.5 to 1
--             against the theme's paper (3 to 1 from 18 high), after its fading (the owner after the check of
--             28 Nov 2026 15:28: "WHY CAN'T YOU JUST MAKE THINGS READABLE"; the grey text measured 2.3 to 1). A text
--             lighter than the paper in a light theme (darker in Night) sits on a plate of its own and is left out.
--   off the scale  one of our texts drawn at a size not in UI.SCALE (11, 13, 15, 20, 28: the owner's style guide pick,
--             28 Nov 2026 evening), unless it shrinks to fit its room (.fits)
--   frame in a page  the jewelled dialog frame (UI.DialogFrame) on something inside the book: pictures get a thin gold
--             line, boxes the Adventure Guide's book (the style guide's edges); the window's own frame is not one
--   on the printed art  a text in ink on the page that lies on the parchment's printed art: the left page's band of runes,
--             its corner arcs and torn foot, the right page's foot, the flat sheet's foot and the rules up its sides
--             (the owner after the check of 29 Nov 2026, note 116: no words on it; LO.ArtZones). Outlined words read on
--             it (LO.Outlined: the left page's head)
-- Otherwise text inside a scrolling list that is only partly in view is fine (a paragraph taller than its view).
-- Text under something drawn over it (a window in the book, a side panel, the walkthrough card) is not seen, so it is
-- left out: in the first check most of the "overlaps" were page text under a window.
-- Dev/Tour.lua scans before each screenshot; tools/check-report.lua prints what was found per screenshot.
-- /jtf lab (Checks) scans the page that is open. Developer text, so it lives here and not in Locales.
local _, ns = ...
local LO = { MAX = 12, OVERLAP = 0.3, SLACK = 2, UNDER = 30, READ = 4.5, READ_BIG = 3, BIG = 18 }
ns.Layout = LO

-- How opaque a region is on screen. A text has no GetEffectiveAlpha in the game: its own alpha times its frame's (a
-- text faded to nothing under Create's hovered challenge counted as an overlap; check of 1 Nov 2026, 15:23).
local function alphaOf(r)
  if r.GetEffectiveAlpha then return r:GetEffectiveAlpha() or 1 end
  local p = r.GetParent and r:GetParent()
  return (r.GetAlpha and r:GetAlpha() or 1) * (p and alphaOf(p) or 1)
end
local function shown(r) return r.IsVisible and r:IsVisible() and alphaOf(r) > 0.05 end

-- A region's scale against UIParent's (a text's is its frame's where the game gives it none).
local function eff(r)
  if r.GetEffectiveScale then return r:GetEffectiveScale() or 1 end
  local p = r.GetParent and r:GetParent()
  return p and eff(p) or 1
end
local function scale(r) return eff(r) / (UIParent:GetEffectiveScale() or 1) end
-- left, bottom, right, top of a region in UIParent's units, or nil when the game does not place it. (A frame drawn at
-- its own scale, Journey Admin's editor at 80%, is measured against the book in the same units.)
local function box(r)
  local l, b, w, h = r:GetRect()
  if not l or not w or w <= 0 or not h or h <= 0 then return nil end
  local s = scale(r)
  return l * s, b * s, (l + w) * s, (b + h) * s
end

-- Where a text's letters are (its box can be wider than the text): by its justification.
local function letters(fs)
  local l, b, r, t = box(fs)
  if not l then return nil end
  local s = scale(fs)
  local sw, sh = (fs:GetStringWidth() or 0) * s, (fs:GetStringHeight() or 0) * s
  if sw <= 0 or sh <= 0 then return nil end
  sw, sh = math.min(sw, r - l), math.min(sh, t - b)
  local jh = fs.GetJustifyH and fs:GetJustifyH() or "CENTER"
  local x = jh == "LEFT" and l or (jh == "RIGHT" and r - sw or (l + r - sw) / 2)
  local jv = fs.GetJustifyV and fs:GetJustifyV() or "MIDDLE"
  local y = jv == "TOP" and t - sh or (jv == "BOTTOM" and b or (b + t - sh) / 2)
  return x, y, x + sw, y + sh
end

-- The nearest ancestor of a kind: a scroll frame (what is outside it is hidden) or a box with a background.
local function ancestor(r, test)
  local p = r:GetParent()
  while p do
    if test(p) then return p end
    p = p:GetParent()
  end
end
local function isScroll(p) return p.GetObjectType and p:GetObjectType() == "ScrollFrame" end
local function hasBox(p) return p.GetBackdrop and p:GetBackdrop() ~= nil end

-- Frames that hide what is under them: marked layoutCover (side panels, the walkthrough card), in the book's dialog
-- frame (its parchment middle: windows in the book, dialogs; their own background is clear), or a solid background.
local function isCover(f)
  if f.layoutCover then return true end
  local p = f.framePieces
  if p and p[22] and p[22]:IsShown() then return true end
  if f.GetBackdrop and f:GetBackdrop() ~= nil and f.GetBackdropColor then
    local _, _, _, a = f:GetBackdropColor()
    return (a or 0) >= 0.9
  end
  return false
end

-- Drawing order: the frame strata, then the frame level.
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local function order(f)
  return (STRATA[f.GetFrameStrata and f:GetFrameStrata() or "MEDIUM"] or 3) * 100000 + (f.GetFrameLevel and f:GetFrameLevel() or 0)
end

local function isAncestor(a, r)
  local p = r:GetParent()
  while p do
    if p == a then return true end
    p = p:GetParent()
  end
  return false
end

local function name(fs)
  local t = (fs:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", " ")
  -- (Cut where a letter starts: Russian letters take two bytes.)
  if #t > 40 then t = t:sub(1, 38):gsub("[\192-\255][\128-\191]*$", "") .. ".." end
  return '"' .. t .. '"'
end

local function within(a1, b1, c1, d1, a2, b2, c2, d2, slack)
  return a1 >= a2 - slack and b1 >= b2 - slack and c1 <= c2 + slack and d1 <= d2 + slack
end

-- Every visible text under root: { fs, l, b, r, t } with its letters' place (the part in view of a scroll list); the
-- section headings; and what else is drawn ({ f, l, b, r, t }: pictures, buttons, bars), to find what is under a heading.
local function inView(r)
  local l, b, rr, t = box(r)
  if not l then return nil end
  local clip = ancestor(r, isScroll)
  if clip then
    local cl, cb, cr, ct = box(clip)
    if not cl or rr <= cl or l >= cr or t <= cb or b >= ct then return nil end
  end
  return { f = r, l = l, b = b, r = rr, t = t }
end
local function collect(root)
  local out, covers, heads, things, lists = {}, {}, {}, {}, {}
  local function visit(f)
    if not shown(f) then return end
    if f ~= root and f.Reveal and isScroll(f) then lists[#lists + 1] = f end -- (UI.Scroll's)
    if f ~= root then
      if f.layoutHeading then heads[#heads + 1] = f
      elseif f.GetObjectType and f:GetObjectType() ~= "Frame" and f:GetObjectType() ~= "ScrollFrame" then
        things[#things + 1] = inView(f)
      end
    end
    if f ~= root and isCover(f) then
      local l, b, r, t = box(f)
      if l then covers[#covers + 1] = { f = f, l = l, b = b, r = r, t = t, order = order(f) } end
    end
    for _, region in ipairs({ f:GetRegions() }) do
      if region.GetObjectType and region:GetObjectType() == "Texture" and shown(region) then things[#things + 1] = inView(region) end
      -- (A twin drawn over a text's start for bold, UI/News.lua: the text itself is checked.)
      if region.GetObjectType and region:GetObjectType() == "FontString" and shown(region) and (region:GetText() or "") ~= ""
        and not region.layoutTwin then
        local l, b, r, t = letters(region)
        if l then
          local clip = ancestor(region, isScroll)
          local cl, cb, cr, ct
          if clip then cl, cb, cr, ct = box(clip) end
          -- Out of the list's view: not drawn, so nothing to check.
          if not cl or (r > cl and l < cr and t > cb and b < ct) then
            -- Only the part in the list's view is drawn: a paragraph scrolled half out of view ran "over" the page's
            -- title above the list (the check of 4 Nov 2026, 20:33, the rulebook scrolled to the Ring's road).
            if cl then l, b, r, t = math.max(l, cl), math.max(b, cb), math.min(r, cr), math.min(t, ct) end
            out[#out + 1] = { fs = region, l = l, b = b, r = r, t = t, clip = clip, layer = ancestor(region, isCover) or root }
          end
        end
      end
    end
    for _, child in ipairs({ f:GetChildren() }) do visit(child) end
  end
  visit(root)
  -- Leave out the texts and headings that something drawn later covers (at their middle).
  local function covered(r, mine, x, y)
    for _, c in ipairs(covers) do
      if c.order > mine and x > c.l and x < c.r and y > c.b and y < c.t and not isAncestor(c.f, r) then return true end
    end
    return false
  end
  local seen, open = {}, {}
  for _, a in ipairs(out) do
    a.hidden = covered(a.fs, order(a.fs:GetParent()), (a.l + a.r) / 2, (a.b + a.t) / 2)
    if not a.hidden then seen[#seen + 1] = a end
  end
  for _, a in ipairs(seen) do things[#things + 1] = { f = a.fs, l = a.l, b = a.b, r = a.r, t = a.t } end
  for _, h in ipairs(heads) do
    local l, b, r, t = box(h)
    if l and not covered(h, order(h), (l + r) / 2, (b + t) / 2) then open[#open + 1] = h end
  end
  return seen, open, things, lists
end

-- A text a list's edge cuts through that is still seen (only whole lines show: UI.Whole makes such a line see-through
-- until it is scrolled to): "foot" | "top" and the text, or nil. One taller than UI.Whole cuts (a paragraph taller
-- than the view, or than UI.WHOLE_MAX) is left out: it is shown in part by design.
function LO.Uncut(sf)
  local _, cb, _, ct = box(sf)
  if not cb then return nil end
  local most = math.min(ns.UI.WHOLE_MAX, ct - cb)
  local edge, found
  local function visit(f)
    if found or not (f.IsVisible and f:IsVisible()) then return end
    for _, r in ipairs({ f:GetRegions() }) do
      if not found and r.GetObjectType and r:GetObjectType() == "FontString" and (r:GetText() or "") ~= ""
        and r:IsVisible() and alphaOf(r) > 0 then
        local _, b, _, t = box(r)
        if b and t - b <= most then
          if t > cb + 2 and b < cb - 2 then edge, found = "foot", r
          elseif t > ct + 2 and b < ct - 2 then edge, found = "top", r end
        end
      end
    end
    for _, ch in ipairs({ f:GetChildren() }) do visit(ch) end
  end
  visit(sf)
  return edge, found
end

-- Is anything drawn under a heading: its top below the heading's middle (the Rules page's road starts 7 over the
-- heading's foot) and at most UNDER below its foot, across its width? A heading at the foot of a list's view, or
-- scrolled out of it, is fine: what is under it is out of view.
local function emptyHeading(h, things, under)
  local l, b, r, t = box(h)
  local clip = ancestor(h, isScroll)
  if clip then
    local _, cb, _, ct = box(clip)
    if not cb or b - cb < under or b >= ct then return false end
  end
  for _, x in ipairs(things) do
    if x.f ~= h and not isAncestor(h, x.f) and x.t < (b + t) / 2 and x.t >= b - under and x.r > l and x.l < r then return false end
  end
  return true
end

-- A button drawn with art of its own (the game's normal texture, its red button's slices, our dark ones): its words lie
-- on that art, not on the paper. (A plain clickable frame, a Tic-tac-toe cell, has none.)
local function buttonArt(p)
  if not (p and p.GetObjectType and p:GetObjectType() == "Button") then return false end
  local n = p.GetNormalTexture and p:GetNormalTexture()
  return (n and n.GetTexture and n:GetTexture() ~= nil) or rawget(p, "Paint") ~= nil or rawget(p, "Middle") ~= nil
end

-- Its contrast against the paper, or nil when it is not ink on the paper (a plate's own light or dark text): the text's
-- colour and every |c colour in it, each faded by the text's alpha toward the paper; the worst one.
function LO.Ink(fs, alpha)
  local T = ns.Theme
  if not (T and T.PaperRGB and fs.GetTextColor) then return nil end
  local pr, pg, pb = T:PaperRGB()
  -- (What's New's gold title as the live build has it, its black shadow under it: the owner's pick, note 48 of the
  -- check of 29 Nov 2026, not judged.)
  if fs.layoutAsLive or LO.Outlined(fs) then return nil end
  -- (A box on a paper of its own: What's New on the live build's light parchment, UI/News.lua's paperRGB.)
  local own = ancestor(fs, function(p) return p.paperRGB ~= nil end)
  if own then pr, pg, pb = own.paperRGB() end
  local light = T:Current().light
  -- (A frame on a ground of its own, the same in every theme, { r, g, b }: By the fire's hide, whose light middle the
  -- red chalk O reads 4.6 to 1 on; against the book's paper it was judged 2.0 to 1, the check of 29 Nov 2026. Its
  -- words are ink where they are darker than that ground.)
  local ground = ancestor(fs, function(p) return p.layoutGround ~= nil end)
  if ground then
    pr, pg, pb = ground.layoutGround[1], ground.layoutGround[2], ground.layoutGround[3]
    light = T.Luma(pr, pg, pb) > 0.18
  end
  local paper = T.Luma(pr, pg, pb)
  local r, g, b, a = fs:GetTextColor()
  if not r then return nil end
  -- (On a button's own art, not on the paper: a disabled game button's grey text measured 1 to 1 against the paper,
  -- the check of 28 Nov 2026 19:09; By the fire's greyed Stand on the hide, the check of 29 Nov 2026.)
  if buttonArt(fs:GetParent()) then return nil end
  -- Ink for the paper: darker than it in a light theme, lighter in Night.
  if (T.Luma(r, g, b) < paper) ~= (light and true or false) then return nil end
  local k = (alpha or 1) * (a or 1)
  local function ratio(cr, cg, cb)
    return T.Contrast(k * cr + (1 - k) * pr, k * cg + (1 - k) * pg, k * cb + (1 - k) * pb, pr, pg, pb)
  end
  local worst = ratio(r, g, b)
  for hex in (fs:GetText() or ""):gmatch("|c%x%x(%x%x%x%x%x%x)") do
    local cr, cg, cb = ns.Hex(hex)
    worst = math.min(worst, ratio(cr, cg, cb))
  end
  return worst
end

-- The parchment's printed art on the book's pages (Media's spell book page; measured from the 4K shots of the check of
-- 29 Nov 2026, as UI.PAGE_HEAD and its kin): { l, b, r, t, what } in screen units. tests/test_page_art.lua reads the
-- same parts in the harness.
function LO.ArtZones(book)
  local out = {}
  local function add(l, b, r, t, what) out[#out + 1] = { l = l, b = b, r = r, t = t, what = what } end
  if book.flat then
    local l, b, r, t = box(book)
    if not l then return out end
    local w, h = r - l, t - b
    add(l, b, r, b + 0.12 * h, "the sheet's printed foot")
    add(l, b, l + 0.036 * w, b + 0.235 * h, "the sheet's side rule")
    add(r - 0.036 * w, b, r, b + 0.235 * h, "the sheet's side rule")
    return out
  end
  local l, b, r, t = box(book.left)
  if l then
    local w, h = r - l, t - b
    add(l, t - 0.054 * h, r, t, "the band of runes")
    for _, s in ipairs({ { 0, 0.18, 0.215 }, { 0.18, 0.25, 0.194 }, { 0.25, 0.314, 0.14 } }) do
      add(l + s[1] * w, t - s[3] * h, l + s[2] * w, t, "a corner arc")
      add(r - s[2] * w, t - s[3] * h, r - s[1] * w, t, "a corner arc")
    end
    add(l, b, r, b + 0.03 * h, "the left page's torn foot")
  end
  l, b, r, t = box(book.right)
  if l then add(l, b, r, b + 0.12 * (t - b), "the right page's printed foot") end
  return out
end
-- Words outlined as on a picture (UI.Outlined, W.HeadOnArt): they read by their outline, on the printed art too (the
-- owner's pick when they stopped the check of 29 Nov 2026 19:18), not by the paper behind them.
function LO.Outlined(fs)
  local flags = fs.GetFont and select(3, fs:GetFont())
  return type(flags) == "string" and flags:find("OUTLINE", 1, true) ~= nil
end

-- The problems on the screen under root (the book by default): a list of short lines, at most MAX.
function LO:Scan(root)
  root = root or (ns.Window and ns.Window.frame)
  local out, seen = {}, {}
  if not root or not shown(root) or not box(root) then return out end
  local function add(line) if #out < self.MAX and not seen[line] then seen[line] = true; out[#out + 1] = line end end
  local rl, rb, rr, rt = box(root)
  local list, heads, things, lists = collect(root)
  -- (While the window fades in or out its words are see-through: no contrast then. The Frame pictures of the check
  -- of 29 Nov 2026 were marked faint at 1.5 to 1, taken as the window came back.)
  local settled = not root.GetEffectiveAlpha or (root:GetEffectiveAlpha() or 1) >= 0.99
  -- The book's own window (not its pages lent to a game window): its pages' printed art.
  local W = ns.Window
  -- (Nor while Frame's pages fade in after a page change: shots 295 and 297 of the check of 30 Nov 2026 12:03 were
  -- marked faint at 2.1 to 1, scanned before the fade ended; the pictures, taken after it, read well.)
  for _, ag in pairs(root == (W and W.frame) and W.frame.turn or {}) do
    if ag.IsPlaying and ag:IsPlaying() == true then settled = false end
  end
  local book = W and W.frame and root == W.frame and not W.hosted and W.frame.book
  local art = (book and shown(book)) and LO.ArtZones(book) or {}
  for _, h in ipairs(heads) do
    if (h.text:GetText() or "") ~= "" and emptyHeading(h, things, self.UNDER) then add("empty heading: " .. name(h.text)) end
  end
  for _, f in ipairs(LO.Framed(root)) do add("frame in a page: " .. (f.layoutName or "a box")) end
  for _, sf in ipairs(lists) do
    local edge, fs = LO.Uncut(sf)
    if edge then add("cut line: at the " .. edge .. " of the list, " .. name(fs)) end
  end
  for i, a in ipairs(list) do
    local fs = a.fs
    if fs.IsTruncated and fs:IsTruncated() then add("cut: " .. name(fs)) end
    local ink = LO.Ink(fs, alphaOf(fs))
    local size = fs.GetFont and select(2, fs:GetFont())
    if settled and ink and ink < ((size or 12) >= self.BIG and self.READ_BIG or self.READ) then
      add(("faint: %s %.1f:1"):format(name(fs), ink))
    end
    -- (Ink on the page itself, not in a box lying over it, nor on a ground of its own: a stage's number on its disc
    -- was marked "on a corner arc", the check of 30 Nov 2026.)
    if ink and a.layer == root and not fs.layoutOwnGround then
      for _, z in ipairs(art) do
        if a.r > z.l + 1 and a.l < z.r - 1 and a.t > z.b + 1 and a.b < z.t - 1 then
          add(("on the printed art: %s on %s"):format(name(fs), z.what))
          break
        end
      end
    end
    if fs.scaled and not fs.fits and size and not LO.OnScale(size) then add(("off the scale: %s at %d"):format(name(fs), size)) end
    -- (A card that sits beside the book by design, as the tour's offer, is no finding: the check of 8 Nov 2026.)
    if not within(a.l, a.b, a.r, a.t, rl, rb, rr, rt, self.SLACK) and not ancestor(fs, function(p) return p.layoutBeside end) then
      add("outside the book: " .. name(fs))
    elseif not a.clip then
      -- (Beside the book by design, as the Book's ribbons: no box to hold its texts, unless one of their own.)
      local holder = ancestor(fs, function(p) return hasBox(p) or p.layoutBeside end)
      if holder and not hasBox(holder) then holder = nil end
      local hl, hb, hr, ht
      if holder then hl, hb, hr, ht = box(holder) end
      if hl and not within(a.l, a.b, a.r, a.t, hl, hb, hr, ht, self.SLACK) then add("outside its box: " .. name(fs)) end
    end
    -- Only texts on the same surface: where a window or card lies over the page, its text is drawn over the page's
    -- and hides it, even when the page text's middle is outside it (seen in the check of 29 Oct 2026).
    for j = i + 1, #list do
      local c = list[j]
      local w = a.layer == c.layer and (math.min(a.r, c.r) - math.max(a.l, c.l)) or 0
      local h = math.min(a.t, c.t) - math.max(a.b, c.b)
      if w > 1 and h > 1 then
        local small = math.min((a.r - a.l) * (a.t - a.b), (c.r - c.l) * (c.t - c.b))
        if small > 0 and w * h / small >= self.OVERLAP then add("overlap: " .. name(fs) .. " and " .. name(c.fs)) end
      end
    end
  end
  return out
end

-- Is size a step of the type scale (a size the game rounds: within half a pixel)?
function LO.OnScale(size)
  for _, s in ipairs(ns.UI.SCALE) do if math.abs(size - s) < 0.5 then return true end end
  return false
end

-- The frames under root, root left out, shown with the jewelled dialog frame round them.
function LO.Framed(root)
  local out = {}
  local function visit(f)
    if not shown(f) then return end
    if f ~= root and not f.overBook and f.dialogFrame and f.framePieces and f.framePieces[11] and f.framePieces[11]:IsShown() then out[#out + 1] = f end
    for _, child in ipairs({ f:GetChildren() }) do visit(child) end
  end
  visit(root)
  return out
end

-- /jtf lab: the open page, in chat.
function LO:Report()
  local list = self:Scan()
  if #list == 0 then ns:Print("Layout: nothing cut off, overlapping or outside on this page.", true) return list end
  ns:Print(("Layout: %d to look at on this page:"):format(#list), true)
  for _, line in ipairs(list) do ns:Print("  " .. line, true) end
  return list
end
