-- By the fire (U333, U334, U365-U367; SPEC §4.9c), what you see: sit down and the interface fades but the chat, the
-- camera comes close and sways at the fire (the game's own world is the scene), and the games are played low on the
-- screen: a slim bar at its foot with the nine games and a plate for each player at the fire, and a panel just the
-- size of the game played (or the one picked, with its options) rising from the bar.
-- The rules and messages are Fellowship/Fireside.lua's.
--   The mode   Enter: you sit (/sit), what shows of the interface then fades, frame by frame (FU.Faded: not the
--              chat, our banners, tooltips or a window open), so a window opened later shows as always (your bags
--              with B); the camera's distance is saved (ns.char.fireZoom, also over a reload) and
--              it comes in to CLOSE yards and turns (MoveViewLeftStart, as the AFK screens do; Camera: still stops
--              it). Leave: the button, Esc, moving, a fight, or leaving the fire; all comes back as it was.
--   A challenge  its own box at the top, like the game's duel request (Accept or Decline, a 30-second bar), also
--              outside the mode: Accept sits you down.
--   The art    the bar (f.bar) and the panel (f.hide in the code) are a dark mat: the spell book's paper blackened,
--              the book's leather and brass round it (since the check of 30 Nov 2026). The plates are dark header
--              bands (U364).
--   Not in the games  the Campfire games button above the chat while you are at a fire (U366, FU:Door).
--   Motion     the game's animation groups (made once per piece and played again), its sounds (ns.Sound); none
--              with Reduce effects.
local _, ns = ...
local L = ns.L
local UI, Combat, Theme = ns.UI, ns.Combat, ns.Theme
local Fs = ns.Fireside
-- (CLOSE 10: the camera far enough back that the fire and who sits there are in sight above the board; the owner on
-- the check of 30 Nov 2026: "The campfire screen looks bad ... fit the theme of a campfire and all text is clear and
-- readable".)
-- World first (U365, the owner after the check of 30 Nov 2026 14:01: "It still takes up way to much screen
-- real-estate"; picked "World first"): a slim bar at the screen's foot, W by BAR_H, the nine games along its top and a
-- plate for each player under them, folded to the plates (BAR_FOLD) while a game is on; a game, or the one picked with
-- its options, in a panel just its size rising from the bar: GW wide (WIDE: its own width) and GH high (TALL more),
-- PAD round it. (Till then one mat, 800 by 330, the games' 560 x 232 in its middle. H: its height, which the first
-- scale is still reckoned by, so the words keep their sizes.)
local FU = { SPIN = 0.035, SWAY = 6, CLOSE = 10, W = 800, H = 330, BAR_H = 112, BAR_FOLD = 60, GW = 560, GH = 232,
  views = {}, intro = {}, shownEnd = {} }
FU.PAD = { x = 22, top = 12, bottom = 14 }
FU.WIDE = { dice = 480, rps = 480, ttt = 460, four = 490, vs = 460, lobby = 380 }
-- The board's ground (the owner on the check of 30 Nov 2026, in place of the hide and its parchment: bright paper at
-- night glared and thin dark ink faded): the toasts' dark slip, the book's leather and brass round the spell book's
-- paper blackened, in every theme. HIDE_GROUND is its colour (Toast.lua's SLIP_DARK): the words on it are read
-- against it (FU.Ink, and the layout check: Dev/Layout.lua).
FU.HIDE_GROUND = ns.Toasts.SLIP_DARK
FU.EDGE, FU.BRASS = 14, 26 -- the leather edge and the brass corners
-- A colour for words on the mat: one lighter than the mat is lightened toward white, its hue kept, until it reads
-- Theme.READ to 1 there; one darker than the mat is on a light face of its own (a die, a card) and left as it is.
function FU.Ink(c)
  local g = FU.HIDE_GROUND
  local r, gg, b = c[1], c[2], c[3]
  if Theme.Luma(r, gg, b) <= Theme.Luma(g[1], g[2], g[3]) then return c end
  local k = 0
  while k < 1 and Theme.Contrast(r + (1 - r) * k, gg + (1 - gg) * k, b + (1 - b) * k, g[1], g[2], g[3]) < Theme.READ do
    k = k + 0.02
  end
  return { r + (1 - r) * k, gg + (1 - gg) * k, b + (1 - b) * k, c[4] }
end
-- (The lobby's panel as tall as its card needs: FU:Lobby sets it, under GH too.)
FU.TALL = { lobby = 0, liar = 44, bj = 44, race = 44, rps = 44, quiz = 44 }
-- How far a game's top part sits below the middle's top, so it lies centred above its own buttons rather than high
-- under the hide's edge (the owner after the check of 28 Nov 2026 14:20: "Move everything down more centered"). What a
-- game puts at its foot (its buttons) stays there. Since every game has its ribbon header and status line at the top,
-- in the same place in each (the check of 29 Nov 2026), only the win is lowered.
FU.DOWN = { won = 30 }
-- The bar moves by a drag (on it, on the panel, or by the handle on the top edge: U367) and sizes by the grip near
-- its top right corner, both kept per character like the window's (U337, ns.char.fireBoard: its bottom left corner in
-- the screen's units, its scale, SIZE_MIN to SIZE_MAX, and BOARD_V); the panel goes with it. The grip lies on the bar's
-- top right brass corner.
FU.GRIP = { x = -8, y = -8, size = 16 }
FU.EMBERS = { 0.18, 0.37, 0.52, 0.68, 0.84 } -- where the embers rise along the bar's foot, of its width
-- Before the first move or size: the old Settings' Board size (fireSize), read once as the first size. The Camera
-- button goes round Settings' three cameras.
FU.SIZES = { small = 1, medium = 1.2, large = 1.4 }
FU.SIZE_MIN, FU.SIZE_MAX = 0.8, 1.6
-- Before it is moved: up to 1.25 times its size, its foot LIFT up from the screen's and its top at most FIT of the
-- screen up, so who sits there and the fire stay in sight above it (the check of 30 Nov 2026 12:03: at 1.25 and 80 up
-- its top stood at 47% and covered you, shots 198-211). Never under SIZE_MIN. BOARD_V: the kept place's kind (4:
-- the bar's, U365; the mat's before it is left, and the bar starts where it should).
FU.SCALE, FU.LIFT, FU.FIT, FU.BOARD_V = 1.25, 20, 0.36, 4
FU.CAMERAS = { circle = "still", still = "off", off = "circle" }
ns.FiresideUI = FU

-- INK: the words and lines on the mat, cream as chalk; CHAR: dark words on a light face of their own (a die, a card).
local INK, GOLD, CHALK, CHAR = { 0.95, 0.9, 0.8 }, { 1, 0.82, 0 }, { 0.97, 0.93, 0.84 }, { 0.1, 0.06, 0.03 }
local AMBER = { 1, 0.78, 0.3 } -- (the win's "+1 win by the fire")
-- A board in ink on the hide: cols x rows cells of size s, its lines on parent (Four in a row).
function FU.InkGrid(parent, cols, rows, s)
  local lines = {}
  local function line(w, h, x, y)
    local t = parent:CreateTexture(nil, "BORDER")
    t:SetColorTexture(INK[1], INK[2], INK[3], 0.6); t:SetSize(w, h); t:SetPoint("BOTTOMLEFT", x, y)
    lines[#lines + 1] = t
  end
  for c = 0, cols do line(1.5, rows * s, c * s - 0.75, 0) end
  for r = 0, rows do line(cols * s, 1.5, 0, r * s - 0.75) end
  return lines
end
-- A piece as a coin in its colour (the game's coin tinted, the owner's pick "the pieces as coins"), else a disc.
function FU.Coin(tex, c)
  if tex.coin then tex:SetVertexColor(math.min(1, c[1] * 1.35), math.min(1, c[2] * 1.35), math.min(1, c[3] * 1.35))
  else tex:SetColorTexture(c[1], c[2], c[3], 1) end
end
-- An ink outline round a region (a race square), on parent.
function FU.InkBox(parent, r)
  for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", 0, 1.2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, 1.2 },
    { "TOPLEFT", "BOTTOMLEFT", 1.2, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", 1.2, 0 } }) do
    local t = parent:CreateTexture(nil, "BORDER")
    t:SetColorTexture(INK[1], INK[2], INK[3], 0.55)
    t:SetPoint(side[1], r); t:SetPoint(side[2], r)
    if side[3] > 0 then t:SetWidth(side[3]) else t:SetHeight(side[4]) end
  end
end
local I = "Interface\\Icons\\"
FU.ICONS = { dice = "Interface\\Buttons\\UI-GroupLoot-Dice-Up", death = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
  rps = I .. "INV_Sword_04", ttt = I .. "INV_Misc_Note_02", quiz = I .. "INV_Misc_Book_09",
  four = I .. "INV_Misc_Coin_01", liar = I .. "INV_Misc_Dice_01", race = I .. "INV_Misc_Head_Murloc_01",
  -- (Twenty-one: the first card the client has, else a note, else Four in a row's coin. WoW Forever has neither tarot
  -- card nor INV_Misc_Note_04: the token was a bare disc in the check of 28 Nov 2026.)
  bj = { I .. "INV_Misc_Ticket_Tarot_Heroism", I .. "INV_Misc_Ticket_Darkmoon_01", I .. "INV_Misc_Note_01",
    I .. "INV_Misc_Coin_05", I .. "INV_Misc_Coin_01" },
  sword = I .. "INV_Sword_04", shield = I .. "INV_Shield_06", spell = I .. "Spell_Arcane_Blast" }
FU.TROPHY = { I .. "INV_Misc_Trophy_Argent", I .. "Achievement_BG_winWSG", I .. "INV_Misc_Gem_Pearl_04" }
FU.SPARK = "Interface\\Cooldown\\star4"

-- Clear on the board (the owner after the first check of 28 Nov 2026: "very unclear"): the fancy font for titles only
-- (16 and up), the rest in the plain body font, at its size (a size or two bigger made Liar's dice, Twenty-one and the
-- race "messy, you cannot see clearly as before": the owner after the check of 14:20).
local function txt(parent, size, color, font, justify)
  if font == "fancy" and size < 16 then font = "body" end
  local fs = UI.Text(parent, size, nil, font or "body", justify)
  fs:SetTextColor(unpack(FU.Ink(color or INK)))
  return fs
end
-- A link on the mat (Read about, Earlier questions, Read more, Back): the book's link is in the page's ink, dark on the
-- dark mat (the check of 4 Dec 2026: none of them could be seen); the mat's light ink, after the theme's own painter.
local function matLink(parent, label, onClick)
  local b = UI.TextButton(parent, label, onClick, "link")
  Theme:Register(function() b.text:SetTextColor(unpack(FU.Ink(INK))) end)
  return b
end
-- A text drawn smaller to fit the hide's tight places: at the type scale's step at or under size, 11 at least (the
-- style guide's five sizes, 28 Nov 2026 evening).
local function small(fs, size)
  local path, _, flags = fs:GetFont()
  local step = UI.SCALE[1]
  for _, s in ipairs(UI.SCALE) do if s <= size then step = s end end
  fs:SetFont(path, step, flags or "")
end
-- The quiz's question: the book's own card (UI.Card, the Chapter page's To do rows: the owner after the check of 28 Nov
-- 2026 19:09, shot 198, "Make em frames like 85"), in a light plate's fixed colours so it reads on the hide in every
-- theme. A frame one level under its words' frame: drawn under them. (The small plates behind single lines went with
-- the check of 29 Nov 2026: one status line under the header says what happens, FU.Say; the players' cards and the
-- lobby's with the check of 29 Nov 2026 19:18: their words straight on the mat.)
FU.PLATE, FU.PLATE_EDGE = { 0.26, 0.2, 0.15, 0.96 }, { 0.62, 0.48, 0.24, 0.9 } -- (raised a little off the dark mat)
local function under(t)
  local p = t:GetParent()
  if p:GetFrameLevel() < 1 then p:SetFrameLevel(1) end -- (at 0 the card could only share its words' level)
  t:SetFrameLevel(p:GetFrameLevel() - 1)
end
-- (The card's tooltip border at 8: at its own 12 a plate behind one line, 17 high, had no room for its corners.)
local PLATE_BACKDROP = { bgFile = ns.WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8,
  insets = { left = 2, right = 2, top = 2, bottom = 2 } }
local function plateTex(parent)
  local t = UI.Card(parent)
  t:SetBackdrop(PLATE_BACKDROP)
  function t:Paint() self:SetBackdropColor(unpack(FU.PLATE)); self:SetBackdropBorderColor(unpack(FU.PLATE_EDGE)) end
  t:Paint()
  under(t)
  return t
end
-- The name tags on dark header bands (U364, the owner during the check of 29 Nov 2026: "these frame should maybe be
-- the header on the page to make text clerer ... in a different colour? And use that font?"; picked "Header bands,
-- dark, gold"): the plate dark with a gold edge, the words in the game's gold (goldWords).
FU.BAND_DARK, FU.BAND_EDGE = { 0.12, 0.08, 0.05, 0.96 }, { 0.62, 0.48, 0.24, 0.95 }
local function darken(t)
  function t:Paint() self:SetBackdropColor(unpack(FU.BAND_DARK)); self:SetBackdropBorderColor(unpack(FU.BAND_EDGE)) end
  t:Paint()
  return t
end
local function goldWords(fs, size)
  fs:SetFont(Theme.FONT_TITLE, size, "") -- (the plain title font: the fancy one's small capitals read hard, the check of 30 Nov 2026)
  fs:SetTextColor(Theme:RGBA("titleGold"))
  fs:SetShadowOffset(1, -1); fs:SetShadowColor(0, 0, 0, 0.9)
end
local function who(n) return n == ns.Me() and L.FS_YOU or ns.Short(n) end
local function nameList(list) local t = {} for i, n in ipairs(list) do t[i] = who(n) end return ns.Quests.NameList(t) end
local function gname(g) return L["FS_G_" .. g.game:upper()] end
local function has(list, x) for _, v in ipairs(list or {}) do if v == x then return true end end return false end
-- sub -1: a disc behind a face on the same layer (at one sublevel the game draws either on top: the lobby's tokens
-- were bare discs over their pictures, the check of 28 Nov 2026).
local function face(parent, size, sub)
  return UI.Round(parent, "ARTWORK", size, sub)
end
local function setFace(tex, n)
  local f = ns.Fellowship:Current()
  local h = f and ns.Hero:Get(f, n)
  local cls = n == ns.Me() and select(2, UnitClass("player")) or (h and h.class) or Fs:ClassOf(n) -- (a guest's: U368)
  if not ns.SetClassIcon(tex, cls) then UI.SetIcon(tex, ns.ICONS.heroes) end
end
-- In a game's place: their live 3D head where the game knows them as a unit (the owner after the check of 28 Nov 2026:
-- "The 3d characters should be instead of the icons ... Just the head 3d model"; ns.Models' own "game" portrait, so the
-- name tag keeps its own), else the class icon. Brannic and anyone far away keep the icon.
-- The head sits inside the icon's round frame (the owner after the check of 28 Nov 2026 14:20: "inside the old frame
-- for the class icon"): a dark ring in the icon's place, the model in the square inside it (a model cannot be cut
-- round), so its edges never show past the ring. kind: ns.Models' "game" (the games) or "portrait" (the name tags).
FU.HEAD_IN = 0.74
-- The face's live head let go, its round frame hidden (a tag too narrow for a face, a tag no longer used).
local function noHead(tex)
  local hold = tex.hold
  if hold then ns.Models:Clear(hold); hold.who = nil; tex.ring:Hide(); tex.well:Hide() end
end
local function head(tex, n, kind)
  setFace(tex, n)
  local hold = tex.hold
  if not hold then
    local w = tex:GetWidth()
    local parent = tex:GetParent()
    tex.ring = UI.Round(parent, "ARTWORK", w, -2)
    tex.ring:SetPoint("CENTER", tex); tex.ring:SetColorTexture(0.24, 0.14, 0.06, 1)
    tex.well = UI.Round(parent, "ARTWORK", w - 4, -1)
    tex.well:SetPoint("CENTER", tex); tex.well:SetColorTexture(0.12, 0.07, 0.03, 1)
    hold = CreateFrame("Frame", nil, parent)
    hold:SetSize(w * FU.HEAD_IN, w * FU.HEAD_IN); hold:SetPoint("CENTER", tex)
    tex.hold = hold
  end
  -- (Already theirs and shown: nothing to set again at every move.)
  local three
  if hold.who == n and hold.model and hold.model:IsShown() then three = true
  else
    hold.who = n
    three = n ~= nil and ns.Models:Place(n, kind or "game", hold)
    if not three then ns.Models:Clear(hold); hold.who = nil end
  end
  tex:SetShown(not three); tex.ring:SetShown(three and true or false); tex.well:SetShown(three and true or false)
  return three
end

-- The games' look since the check of 29 Nov 2026 (the owner: "Make it trippel A"; picked "Ribbon menu and a card"): a
-- ribbon header, a light card for each player, the turn a ring round its player's face.
-- The header: the game's name, and its round where it has one, on the book's ribbon pasted across the top of v
-- (ns.Book.Tag), in gold on the dark cloth; HEAD is what it takes of v's top. w: the words' room (the view's).
FU.HEAD = 34
local function header(v, w, y)
  v.title = txt(v, 15, INK, "body", "CENTER")
  goldWords(v.title, 15)
  v.title:SetPoint("TOP", 0, -(y or 9))
  v.title:SetWidth((w or v.w or FU.GW) - 2 * ns.Book.TAG_END)
  v.title:SetWordWrap(false)
  v.tag = ns.Book.Tag(v)
end
local function setTitle(v, name, more)
  v.title:SetText(more and L.FS_HEAD_ROUND:format(name, more) or name)
  ns.Book.LayTag(v.tag, v.title, v.title, v.title:GetWidth() / 2)
end
-- Under the header one line in ink says what is happening: what just happened, then whose turn it is (the suggestion
-- of the check of 29 Nov 2026, built at the owner's word: it replaces the small light plates, "Brannic's roll…",
-- "Your turn.", the result bars and the "Your dice" chip). Every game has it in the same place, its board under it from
-- TOP down, its buttons at its foot: one order on every screen (the owner, "Make it triple A").
FU.STATUS = 28
FU.TOP = FU.HEAD + FU.STATUS
local function statusLine(v)
  v.status = txt(v, 15, INK, "body", "CENTER")
  v.status:SetPoint("TOP", 0, -(FU.HEAD + 5))
  v.status:SetWidth(v.w or FU.GW)
end
-- a: what just happened, b: whose turn (either may be nil). One line: at 15, or 13 where that is too long.
function FU.Say(v, a, b)
  if a == "" then a = nil end
  if b == "" then b = nil end
  if a and b then a = a:gsub("%.$", "") end -- ("Brannic rolled 87 · Your roll.")
  local fs = v.status
  fs:SetText(a and b and L.FS_STATUS:format(a, b) or a or b or "")
  local path, _, flags = fs:GetFont()
  fs:SetFont(path, 15, flags or "")
  if (fs:GetUnboundedStringWidth() or 0) > (fs:GetWidth() or 0) then fs:SetFont(path, 13, flags or "") end
end
local say = FU.Say
-- Where a block h high starts in game `name`, so it lies in the middle between the status line and what the game has at
-- its foot (foot high: its buttons), not high under the header with a gap above the buttons.
local function middle(name, h, foot)
  local room = FU.GH + (FU.TALL[name] or 0) - (FU.DOWN[name] or 0) - FU.TOP - foot
  return FU.TOP + math.max(0, math.floor((room - h) / 2))
end
-- A face in its turn ring (in place of the fuse and its seconds): a gold disc RING wider than the face, the game's
-- cooldown swipe darkening the time run out (round, no numbers, none from a cooldown addon either), the face over both.
-- s:Turn(on, start, dur): the ring shown, draining from start (GetTime) over dur seconds, or full without a clock.
FU.RING, FU.RING_GOLD, FU.RING_GONE = 4, { 1, 0.78, 0.18 }, { 0.16, 0.09, 0.04, 0.9 }
local function seat(parent, size)
  local s = CreateFrame("Frame", nil, parent)
  local w = size + 2 * FU.RING
  s:SetSize(w, w)
  s.ring = UI.Round(s, "ARTWORK", w)
  s.ring:SetPoint("CENTER"); s.ring:SetColorTexture(unpack(FU.RING_GOLD))
  s.cd = CreateFrame("Cooldown", nil, s)
  s.cd:SetAllPoints(s.ring)
  s.cd.noCooldownCount = true
  s.cd:SetSwipeTexture(ns.CIRCLE_MASK); s.cd:SetSwipeColor(unpack(FU.RING_GONE))
  s.cd:SetReverse(true); s.cd:SetDrawEdge(false); s.cd:SetDrawBling(false); s.cd:SetHideCountdownNumbers(true)
  -- (Its time run out, the ring stays, drained, until the turn moves on: hidden there it left nobody's turn showing.)
  s.cd:SetScript("OnCooldownDone", function() s.ring:SetColorTexture(unpack(FU.RING_GONE)) end)
  s.top = CreateFrame("Frame", nil, s)
  s.top:SetAllPoints(); s.top:SetFrameLevel(s.cd:GetFrameLevel() + 1)
  s.face = face(s.top, size)
  s.face:SetPoint("CENTER")
  function s:Turn(on, start, dur)
    self.start, self.dur = on and start or nil, dur
    local out = self.start and GetTime() >= start + dur -- (drawn again after its time ran out: still drained)
    self.ring:SetColorTexture(unpack(out and FU.RING_GONE or FU.RING_GOLD))
    self.ring:SetShown(on and true or false); self.cd:SetShown(self.start ~= nil)
    -- (A client that refuses the swipe keeps the full ring: the turn still shows.)
    if self.start then pcall(self.cd.SetCooldown, self.cd, start, dur) end
  end
  s:Turn(false)
  return s
end
-- A player's row, straight on the mat: their face in its turn ring, their name and a line under it.
local function playerRow(parent, w, h, size)
  local r = CreateFrame("Frame", nil, parent)
  r:SetSize(w, h)
  r.seat = seat(r, size or 24)
  r.seat:SetPoint("LEFT", 4, 0)
  r.face = r.seat.face
  r.name = txt(r, 13, INK, "body"); r.name:SetWordWrap(false)
  r.name:SetPoint("TOPLEFT", r.seat, "TOPRIGHT", 4, -2)
  r.state = txt(r, 13, INK, "body"); r.state:SetWordWrap(false)
  r.state:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -1)
  return r
end
-- A player standing upright (the 1v1 games' sides), straight on the mat: their face in its ring on top, their name
-- under it.
local function sideCard(parent, w, h, size)
  local s = CreateFrame("Frame", nil, parent)
  s:SetSize(w, h)
  s.seat = seat(s, size)
  s.seat:SetPoint("TOP", 0, -4)
  s.face = s.seat.face
  s.name = txt(s, 13, INK, "body", "CENTER"); s.name:SetWidth(w - 8); s.name:SetWordWrap(false)
  s.name:SetPoint("TOP", s.seat, "BOTTOM", 0, -1)
  return s
end
-- A button that cannot be used now looks it, as the game greys its red one: a dark one's words grey on its own dark
-- art, the game's disabled look (faded as a whole, Stand and Liar! still looked usable on another's turn in the check of
-- 29 Nov 2026; faded words on it "nearly vanished", the review of b67dc88). Its art keeps its strength: the words read.
FU.OFF = { 0.6, 0.6, 0.6, 1 }
local function usable(b, on)
  b:SetEnabled(on and true or false)
  if not on and b.Paint then b.text:SetTextColor(unpack(FU.OFF)) end
end

---------------------------------------------------------------------------
-- Motion
---------------------------------------------------------------------------
-- Plays region's animation `key`, made once and played again with spec's values: { { t = "Alpha" | "Scale" |
-- "Translation" | "Rotation", d, o (order), at (delay), from, to, x, y, deg }, ... }. done runs at its end (at once
-- with Reduce effects, which plays none).
local function play(region, key, spec, done)
  if ns.Settings:Get("reduce") then if done then done() end return nil end
  region.fsA = region.fsA or {}
  local g = region.fsA[key]
  if not g then
    g = region:CreateAnimationGroup()
    g.list = {}
    for i, s in ipairs(spec) do g.list[i] = g:CreateAnimation(s.t) end
    region.fsA[key] = g
  end
  g:Stop()
  for i, s in ipairs(spec) do
    local a = g.list[i]
    a:SetDuration(s.d or 0.3); a:SetOrder(s.o or 1); a:SetStartDelay(s.at or 0)
    if a.SetSmoothing then a:SetSmoothing(s.smooth or "OUT") end
    if s.t == "Alpha" then a:SetFromAlpha(s.from); a:SetToAlpha(s.to)
    elseif s.t == "Scale" then
      if a.SetScaleFrom then a:SetScaleFrom(s.from, s.fromY or s.from); a:SetScaleTo(s.to, s.toY or s.to) end
    elseif s.t == "Translation" then a:SetOffset(s.x or 0, s.y or 0)
    elseif s.t == "Rotation" then a:SetDegrees(s.deg or 0) end
  end
  g:SetScript("OnFinished", done and function() done() end or nil)
  g:Play()
  return g
end
FU.Play = play

-- Comes in from (x, y) away, fading in.
local function slideIn(r, x, y, d, at)
  return play(r, "slide", { { t = "Translation", d = 0.001, x = x, y = y }, { t = "Alpha", d = 0.001, from = 0, to = 0 },
    { t = "Translation", d = d or 0.35, o = 2, at = at, x = -x, y = -y }, { t = "Alpha", d = d or 0.35, o = 2, at = at, from = 0, to = 1 } })
end
-- Grows (or shrinks) into place from `from`, fading in.
local function pop(r, from, d, at, done)
  return play(r, "pop", { { t = "Scale", d = d or 0.3, at = at, from = from or 1.4, to = 1 },
    { t = "Alpha", d = (d or 0.3) * 0.6, at = at, from = 0, to = 1 } }, done)
end
local function shake(r)
  return play(r, "shake", { { t = "Translation", d = 0.05, x = -5, y = 2 }, { t = "Translation", d = 0.05, o = 2, x = 10, y = -4 },
    { t = "Translation", d = 0.05, o = 3, x = -8, y = 3 }, { t = "Translation", d = 0.05, o = 4, x = 3, y = -1 } })
end

-- Sparks from a region's centre (a win, a right answer).
function FU:Sparks(at, n)
  local fr = self.frame
  if not (fr and at and at:IsVisible()) then return end
  fr.sparks = fr.sparks or UI.Pool(function()
    local s = fr:CreateTexture(nil, "OVERLAY", nil, 7)
    s:SetSize(14, 14)
    if not s:SetTexture(FU.SPARK) then s:SetColorTexture(1, 0.85, 0.4, 1) end
    s:SetBlendMode("ADD")
    s:SetAlpha(0)
    return s
  end)
  for i = 1, n or 18 do
    local s = fr.sparks:Get(i)
    if not s then return end
    s:ClearAllPoints(); s:SetPoint("CENTER", at, "CENTER")
    local a, dist = math.random() * math.pi * 2, 50 + math.random(110)
    s:SetVertexColor(1, 0.75 + math.random() * 0.25, 0.35 + math.random() * 0.5)
    play(s, "spark", { { t = "Alpha", d = 0.05, from = 0, to = 1 }, { t = "Translation", d = 0.7 + math.random() * 0.5,
      x = math.cos(a) * dist, y = math.sin(a) * dist - 30 }, { t = "Alpha", d = 0.6, at = 0.35, from = 1, to = 0 },
      { t = "Scale", d = 0.9, from = 1, to = 0.3 } })
  end
end

---------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------
local function gradient(f, side, h, a)
  local t = f:CreateTexture(nil, "BACKGROUND")
  t:SetPoint(side .. "LEFT"); t:SetPoint(side .. "RIGHT"); t:SetHeight(h)
  if side == "TOP" then UI.SetGradient(t, "VERTICAL", { 0, 0, 0, 0 }, { 0, 0, 0, a })
  else UI.SetGradient(t, "VERTICAL", { 0, 0, 0, a }, { 0, 0, 0, 0 }) end
  return t
end

-- The dark mat (the bar's and the panel's): the book's leather and brass round the paper blackened, as the toasts'
-- dark slip (UI/Book.lua's Slip). (Blackened after the paper's own painter, which tints it in the pages' tone at every
-- theme change. The layout check reads the words on it against the mat, the same in every theme, not the book's paper
-- in the theme picked: Dev/Layout.lua.)
local function mat(on)
  local s = ns.Book.Slip(on, FU.EDGE, FU.BRASS)
  on.paper = s.paper
  Theme:Register(function() ns.Toasts.Blacken(on.paper, s.wash) end)
  for _, t in ipairs(s.leather) do t:SetVertexColor(0.5, 0.5, 0.5) end
  for _, t in ipairs(s.all) do t:Show() end
  on.layoutGround = FU.HIDE_GROUND
end

function FU:Build()
  if self.frame then return self.frame end
  if Combat:InCombat() then return nil end
  -- No parent: it stays when the interface fades; the interface's scale, so sizes match the book's.
  local f = CreateFrame("Frame", nil, nil)
  f:SetFrameStrata("HIGH")
  f:SetScale(UIParent:GetEffectiveScale())
  f:SetAllPoints(UIParent)
  -- Esc leaves; every other key goes on to the game (walking away leaves too). (Not in a fight: the game forbids
  -- SetPropagateKeyboardInput there, and a fight has ended the mode already.)
  f:EnableKeyboard(true)
  f:SetPropagateKeyboardInput(true)
  f:SetScript("OnKeyDown", function(frame, key)
    local esc = key == "ESCAPE"
    if not InCombatLockdown() then frame:SetPropagateKeyboardInput(not esc) end
    if esc then FU:Leave() end
  end)
  f:Hide()
  -- The edges darker, so the fire is the light.
  gradient(f, "TOP", 170, 0.6); gradient(f, "BOTTOM", 140, 0.55)
  f.title = txt(f, 30, GOLD, "fancy", "CENTER")
  f.title:SetPoint("TOP", 0, -36)
  f.title:SetText(L.FS_TITLE)
  f.title:SetShadowOffset(1, -1)
  f.sub = txt(f, 13, CHALK, "body", "CENTER")
  f.sub:SetPoint("TOP", f.title, "BOTTOM", 0, -6)
  -- Camp Benefits: a minute of sitting brings them.
  f.benefit = CreateFrame("Frame", nil, f)
  f.benefit:SetSize(220, 40); f.benefit:SetPoint("TOPLEFT", 40, -34)
  f.benefit.icon = face(f.benefit, 32)
  f.benefit.icon:SetPoint("LEFT")
  UI.SetIcon(f.benefit.icon, "Interface\\Icons\\Spell_Fire_Fire")
  f.benefit.text = txt(f.benefit, 13, GOLD, "body")
  f.benefit.text:SetPoint("TOPLEFT", f.benefit.icon, "TOPRIGHT", 8, -1)
  f.benefit.small = txt(f.benefit, 11, CHALK, "body")
  f.benefit.small:SetPoint("TOPLEFT", f.benefit.text, "BOTTOMLEFT", 0, -2)
  f.benefit.next = 0
  f:SetScript("OnUpdate", function()
    if GetTime() >= f.benefit.next then FU:Benefits() end
    FU:Drag()
  end)
  f.leave = UI.TextButton(f, L.FS_LEAVE, function() FU:Leave() end)
  f.leave:SetPoint("TOPRIGHT", -40, -38)
  f.cam = UI.TextButton(f, L.FS_CAMERA_CIRCLING, function() FU:NextCamera() end)
  f.cam:SetPoint("RIGHT", f.leave, "LEFT", -8, 0)
  -- Watching a game: back to the lobby (the next game started does not take the view again).
  f.watch = UI.TextButton(f, L.FS_OTHER, function() Fs.cur, Fs.away = nil, true; FU:Refresh("lobby") end)
  f.watch:SetPoint("RIGHT", f.cam, "LEFT", -8, 0)
  f.watch:Hide()

  -- The bar at the screen's foot (U365).
  local bar = CreateFrame("Frame", nil, f)
  bar:SetSize(self.W, self.BAR_H)
  bar:SetPoint("BOTTOM", 0, 56)
  bar:EnableMouse(true)
  mat(bar)
  local h = bar -- (the fire's light and embers on the bar, the lowest)
  -- The fire's warm light on its lower edge, flickering. The flicker plays on a frame round it, never on the texture: an
  -- alpha animation on a texture wipes its gradient's colours, and the strip came out solid white under the games'
  -- buttons (#198-210 of the checks of 28 Nov 2026; blended, not added, for the same reason). One level over the hide's
  -- paper, under the games (f.body) and the name tags, two over it.
  h.glowF = CreateFrame("Frame", nil, h)
  h.glowF:SetAllPoints()
  h.glowF:SetFrameLevel(h:GetFrameLevel() + 1)
  h.glow = h.glowF:CreateTexture(nil, "BORDER")
  -- (On the paper, inside the mat's leather: on the board's whole box the strip lit the ground beside it, #201 of the
  -- check of 30 Nov 2026.)
  h.glow:SetPoint("BOTTOMLEFT", h.paper); h.glow:SetPoint("BOTTOMRIGHT", h.paper); h.glow:SetHeight(90)
  UI.SetGradient(h.glow, "VERTICAL", { 1, 0.55, 0.15, 0.22 }, { 1, 0.55, 0.15, 0 })
  local flicker = play(h.glowF, "flicker", { { t = "Alpha", d = 1.3, from = 1, to = 0.55, smooth = "IN_OUT" },
    { t = "Alpha", d = 1.1, o = 2, from = 0.55, to = 1, smooth = "IN_OUT" } })
  if flicker then flicker:SetLooping("REPEAT") end
  -- A few embers rising slowly off the board's lower edge, each on a frame of its own (not with Reduce motion).
  h.embers = {}
  for i, x in ipairs(self.EMBERS) do
    local e = CreateFrame("Frame", nil, h.glowF)
    e:SetSize(6, 6); e:SetPoint("BOTTOM", h, "BOTTOMLEFT", x * self.W, 16)
    e.tex = e:CreateTexture(nil, "ARTWORK")
    e.tex:SetAllPoints()
    if not e.tex:SetTexture(self.SPARK) then e.tex:SetColorTexture(1, 0.6, 0.2, 1) end
    e.tex:SetVertexColor(1, 0.55, 0.18)
    e:SetAlpha(0)
    local at = (i - 1) * 0.9
    local g = play(e, "ember", { { t = "Translation", d = 3.4, y = 70, at = at, smooth = "NONE" },
      { t = "Alpha", d = 0.6, from = 0, to = 0.85, at = at }, { t = "Alpha", d = 2.6, from = 0.85, to = 0, at = at + 0.8 } })
    if g then g:SetLooping("REPEAT") end
    h.embers[i] = e
  end
  -- Moved by a drag, on the bar, the panel or the handle (the games' buttons keep their clicks); sized by its grip.
  local function movable(x)
    x:RegisterForDrag("LeftButton")
    x:SetScript("OnDragStart", function() bar:StartMoving() end)
    x:SetScript("OnDragStop", function() bar:StopMovingOrSizing(); FU:SaveBoard() end)
  end
  bar:SetMovable(true)
  bar:SetClampedToScreen(true)
  movable(bar)
  local grip = CreateFrame("Button", nil, bar)
  grip:SetSize(self.GRIP.size, self.GRIP.size)
  grip:SetPoint("TOPRIGHT", self.GRIP.x, self.GRIP.y)
  grip:SetFrameLevel(bar:GetFrameLevel() + 20)
  for _, part in ipairs({ { "SetNormalTexture", "Up" }, { "SetHighlightTexture", "Highlight" }, { "SetPushedTexture", "Down" } }) do
    grip[part[1]](grip, "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-" .. part[2])
  end
  -- (The game's grabber points down and right: turned up, for the top right corner.)
  for _, tex in ipairs({ grip:GetNormalTexture(), grip:GetPushedTexture(), grip:GetHighlightTexture() }) do
    if tex then tex:SetTexCoord(0, 1, 1, 0); tex:SetVertexColor(0.42, 0.26, 0.12) end
  end
  if grip:GetHighlightTexture() then grip:GetHighlightTexture():SetVertexColor(1, 0.85, 0.5) end
  grip:SetScript("OnMouseDown", function() FU:StartSize() end)
  grip:SetScript("OnMouseUp", function() FU:StopSize() end)
  UI.Tooltip(grip, L.FS_SIZE_TIP)
  bar.grip = grip
  f.bar = bar
  self:GameButtons(bar)
  f.tags = UI.Pool(function() return FU:Tag(bar) end)
  -- The panel (f.hide): a game, or the one picked with its options, rising from the bar, just its size (U365).
  local p = CreateFrame("Frame", nil, bar)
  p:SetFrameLevel(bar:GetFrameLevel() + 10)
  p:SetSize(self.GW + 2 * self.PAD.x, self.GH + self.PAD.top + self.PAD.bottom)
  p:SetPoint("BOTTOM", bar, "TOP", 0, -4)
  p:EnableMouse(true)
  mat(p)
  movable(p)
  p:Hide()
  f.hide = p
  f.body = CreateFrame("Frame", nil, p)
  f.body:SetFrameLevel(p:GetFrameLevel() + 2)
  f.body:SetPoint("TOPLEFT", self.PAD.x, -self.PAD.top); f.body:SetPoint("BOTTOMRIGHT", -self.PAD.x, self.PAD.bottom)
  -- The handle on the top edge of what stands highest, the panel or the bar (U367, the owner: "Should also be possible
  -- to move the screen"; picked "Both"): a dark tab with three gold lines, so its moving shows (FU:PlacePanel).
  local grab = CreateFrame("Button", nil, bar)
  grab:SetSize(self.HANDLE[1], self.HANDLE[2])
  grab:SetFrameLevel(p:GetFrameLevel() + 20)
  grab.bg = darken(plateTex(grab))
  grab.bg:SetAllPoints()
  grab.lines = {}
  for i = 1, 3 do
    local l = grab:CreateTexture(nil, "OVERLAY")
    l:SetColorTexture(unpack(FU.BAND_EDGE))
    l:SetSize(self.HANDLE[1] - 28, 1.5); l:SetPoint("CENTER", 0, (2 - i) * 3)
    grab.lines[i] = l
  end
  grab:SetScript("OnEnter", function() for _, l in ipairs(grab.lines) do l:SetColorTexture(1, 0.85, 0.5, 1) end end)
  grab:SetScript("OnLeave", function() for _, l in ipairs(grab.lines) do l:SetColorTexture(unpack(FU.BAND_EDGE)) end end)
  movable(grab)
  UI.Tooltip(grab, L.FS_MOVE_TIP)
  f.grab = grab
  self.frame = f
  return f
end
-- The handle's size (U367).
FU.HANDLE = { 72, 14 }

-- The bar where it was left and as big (U337); low in the middle before it is moved.
function FU:PlaceBoard()
  local f, b = self.frame, ns.char.fireBoard
  local bar = f.bar
  -- (A place kept for an older board (another v) is left: that was another size, and the bar starts where it should.)
  if b and b.v ~= self.BOARD_V then b = nil end
  local s = b and b.scale or self:FirstScale()
  bar:SetScale(s)
  bar:ClearAllPoints()
  if b and b.x then bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", b.x / s, b.y / s) else bar:SetPoint("BOTTOM", 0, self.LIFT / s) end
  self:PlacePanel()
end
-- The panel above the bar, or under it where the screen has no room above (the bar moved high); the handle on the top
-- edge of the one that stands highest. Your buffs fade where either lies on them (FU:Buffs).
function FU:PlacePanel()
  local f = self.frame
  local bar, p = f.bar, f.hide
  local top, s = bar:GetTop(), bar:GetScale()
  local up = not top or (top + p:GetHeight()) * s <= f:GetHeight() + 0.5
  p:ClearAllPoints()
  if up then p:SetPoint("BOTTOM", bar, "TOP", 0, -4) else p:SetPoint("TOP", bar, "BOTTOM", 0, 4) end
  f.grab:ClearAllPoints()
  -- (On the panel only while it is up or rising, not while it folds away: in the game the fold takes a moment, and
  -- the handle stayed on the fading panel; the check of 30 Nov 2026 16:45.)
  f.grab:SetPoint("CENTER", (up and p:IsShown() and self.panel) and p or bar, "TOP", 0, -3)
  self:Buffs()
end
-- Its first size: the old Board size times SCALE, cut so the old mat's top would stay FIT of the screen up
-- (PlaceBoard): the words keep the size they had (U365).
function FU:FirstScale()
  local want = (self.SIZES[ns.Settings:Get("fireSize")] or 1) * self.SCALE
  return ns.Clamp(math.min(want, (self.FIT * self.frame:GetHeight() - self.LIFT) / self.H), self.SIZE_MIN, self.SIZE_MAX)
end
-- Kept where it is now: its bottom left corner in the screen's units (the hide's own are its scale's).
function FU:SaveBoard()
  local h = self.frame.bar
  local s = h:GetScale()
  local l, b = h:GetLeft(), h:GetBottom()
  if not (l and b) then return end
  ns.char.fireBoard = { x = l * s, y = b * s, scale = s, v = self.BOARD_V }
  self:PlaceBoard()
end
-- Sizing by the grip: the bottom left corner stays, the top right follows the mouse.
function FU:StartSize()
  local h = self.frame.bar
  local s = h:GetScale()
  local l, b = h:GetLeft(), h:GetBottom()
  if not (l and b) then return end
  self.sizing = { l = l * s, b = b * s }
  h.grip:SetScript("OnUpdate", function()
    local x, y = GetCursorPosition()
    local ui = UIParent:GetEffectiveScale()
    FU:SizeTo(x / ui, y / ui)
  end)
end
function FU:SizeTo(x, y)
  local r, h = self.sizing, self.frame.bar
  if not r then return end
  local s = ns.Clamp(math.max((x - r.l) / self.W, (y - r.b) / h:GetHeight()), self.SIZE_MIN, self.SIZE_MAX)
  h:SetScale(s)
  h:ClearAllPoints()
  h:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", r.l / s, r.b / s)
end
function FU:StopSize()
  if not self.sizing then return end
  self.frame.bar.grip:SetScript("OnUpdate", nil)
  self.sizing = nil
  self:SaveBoard()
end

-- A player's plate along the bar's foot (U365: small, "the players as small name plates"): a face, the name, and under
-- it what they do now, else their campfire wins in words (U350's notches went with the slim bar), else "Guest" for a
-- player from outside the fellowship (U368: their wins are not counted here).
-- TAG_Y: how high they stand from the bar's foot, inside its leather edge. At most TAG_W wide, all of them in the bar's
-- even middle, TAG_ROOM wide: narrower with more at the fire (under 110 the wins a number, under 70 no face).
FU.TAG_W, FU.TAG_H, FU.TAG_Y, FU.TAG_ROOM = 150, 32, 15, 680
function FU:Tag(bar)
  local t = CreateFrame("Frame", nil, bar)
  t:SetFrameLevel(bar:GetFrameLevel() + 2) -- (over the glow's frame)
  t:SetSize(self.TAG_W, self.TAG_H)
  t.bg = darken(plateTex(t))
  t.bg:SetAllPoints()
  t.face = face(t, 24)
  t.face:SetPoint("LEFT", 4, 0)
  -- U347: their live 3D face in the icon's round frame where the game knows them as a unit (ns.Models), else the class
  -- icon (head(), "portrait").
  t.name = txt(t, 13, INK, "body"); goldWords(t.name, 13)
  t.name:SetPoint("TOPLEFT", 32, -4); t.name:SetWordWrap(false)
  t.state = txt(t, 11, CHALK, "body"); small(t.state, 11)
  t.state:SetWordWrap(false)
  t.state:SetPoint("TOPLEFT", t.name, "BOTTOMLEFT", 0, -1)
  return t
end

-- What an Adventurer at the fire does now, for their tag.
function FU.StateOf(n)
  local me, box = ns.Me(), FU.box
  if box and box:IsShown() and box.g and box.g.mine and box.g.host == n then return L.FS_TAG_ASKS end
  for _, g in pairs(Fs.games) do
    if g.state == "play" and has(g.p, n) then return L.FS_TAG_PLAYING end
    if g.state == "ask" and g.host == me and n ~= me and (g.to == n or g.to == nil) then return L.FS_TAG_CHALLENGED end
  end
  local cur = Fs.cur
  if cur and cur.state == "play" and n == me then return L.FS_TAG_WATCHING end
  return ""
end

function FU:DrawTags()
  local fr = self.frame
  local f = ns.Fellowship:Current()
  local list = { ns.Me() }
  for _, n in ipairs(Fs:Present()) do list[#list + 1] = n end
  local w = math.min(self.TAG_W, math.floor(self.TAG_ROOM / #list) - 6)
  local narrow, x = w < 110, w < 70 and 4 or 32
  for i, n in ipairs(list) do
    local t = fr.tags:Get(i)
    if not t then break end
    t.who = n
    t:SetWidth(w)
    t:ClearAllPoints()
    t:SetPoint("BOTTOM", fr.bar, "BOTTOM", (i - (#list + 1) / 2) * (w + 6), FU.TAG_Y)
    if x > 4 then head(t.face, n, "portrait")
    else t.face:Hide(); noHead(t.face) end
    local wins = Fs:Wins(f, n)
    local room = w - x - 4
    t.name:ClearAllPoints(); t.name:SetPoint("TOPLEFT", x, -4)
    t.name:SetWidth(room)
    t.name:SetText(who(n))
    -- What they do now first, else the wins, else that they are a guest.
    local state = FU.StateOf(n)
    if state == "" and wins > 0 then
      state = narrow and tostring(wins) or (wins == 1 and L.FS_WINS_1 or L.FS_WINS:format(wins))
    elseif state == "" and Fs:Guest(n) then
      state = L.FS_TAG_GUEST
    end
    t.state:SetText(state)
    t.state:SetWidth(room)
    t.wins = wins
    t:Show()
  end
  for i = #list + 1, #fr.tags.items do noHead(fr.tags.items[i].face) end
  fr.tags:HideFrom(#list + 1)
end

-- The 1v1 games (their players' intro). (U348's whole models beside the hide went with the owner's note after the
-- check of 28 Nov 2026 14:20: "Still 3d character on the side ... Just the head 3d model": the heads in the games.)
FU.DUELS = { dice = true, death = true, rps = true, ttt = true, four = true }

function FU:TagOf(n)
  for _, t in ipairs(self.frame and self.frame.tags.items or {}) do if t:IsShown() and t.who == n then return t end end
  return nil
end

function FU:Benefits()
  local b, bf = Fs:Benefits(), self.frame.benefit
  bf.next = GetTime() + 1
  if b.has then
    bf.text:SetText(L.FS_BENEFITS); bf.small:SetText(L.FS_BENEFITS_LEFT:format(b.min))
  else
    bf.text:SetText(L.FS_BENEFITS_IN:format(math.floor(b.wait / 60), b.wait % 60)); bf.small:SetText(L.FS_BENEFITS_KEEP)
  end
  if b.has and not bf.had then FU:Sparks(bf.icon, 10) end
  bf.had = b.has
end

---------------------------------------------------------------------------
-- The mode
---------------------------------------------------------------------------
-- What does not fade: the chat, your buffs and debuffs (the owner, 28 Nov 2026: "You still need to be able to see
-- your buffs. So know when they are done"; the camp's own among them), our banners and board, and the windows open as
-- you sit down (the game's, the map, your bags, one Esc closes: another addon's too).
FU.KEEP = { "GeneralDockManager", "ChatAlertFrame", "WorldMapFrame", "BuffFrame", "DebuffFrame", "TemporaryEnchantFrame" }
function FU.Kept()
  local keep = {}
  local function add(x) if type(x) == "table" then keep[x] = true end end
  for i = 1, NUM_CHAT_WINDOWS or 10 do
    for _, s in ipairs({ "", "Tab", "EditBox" }) do add(_G["ChatFrame" .. i .. s]) end
  end
  for _, n in ipairs(FU.KEEP) do add(_G[n]) end
  for _, n in ipairs(type(UISpecialFrames) == "table" and UISpecialFrames or {}) do add(_G[n]) end
  if type(GetUIPanel) == "function" then
    for _, k in ipairs({ "left", "center", "right", "doublewide", "fullscreen" }) do add(GetUIPanel(k)) end
  end
  for _, x in pairs({ UIParent, WorldFrame, FU.frame, FU.box, ns.Toasts:Build(), ns.Photo and ns.Photo.frame or nil }) do
    add(x)
  end
  return keep
end

-- One of the game's asks on screen now (its popups, a dungeon found, a role check, a ready check).
FU.ASKS = { "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4", "LFGDungeonReadyPopup", "LFDRoleCheckPopup",
  "ReadyCheckFrame" }
function FU.Asking()
  for _, n in ipairs(FU.ASKS) do
    local x = _G[n]
    if type(x) == "table" and x.IsShown and x:IsShown() then return true end
  end
  return false
end

-- Another addon sets a faded frame's alpha again while you sit (Glowing Bars, as its buttons glow): back to 0 until
-- you get up. A hook after the game's own SetAlpha (hooksecurefunc), once per frame; it does nothing once you are up.
local hooked = setmetatable({}, { __mode = "k" })
local function refade(x, a)
  if FU.fadedSet and FU.fadedSet[x] and a ~= 0 then x:SetAlpha(0) end
end

function FU:Enter()
  if self.on or Combat:InCombat() or not Fs.here then return false end
  local f = self:Build()
  if not f then return false end
  self.on, Fs.on, Fs.satAt, Fs.away = true, true, GetTime(), nil
  if not (ns.Dev and ns.Dev.fire ~= nil) and not self.resting then
    self.sitting = true; pcall(DoEmote, "SIT"); self.sitting = nil
  end
  -- Settings' Fade the interface: all but the chat and our banners (off: the interface stays, the hide over it); not
  -- while the game asks something already.
  if ns.Settings:Get("fireFade") and not FU.Asking() then
    self.faded, self.fadedSet = FU.Faded(), {}
    for _, o in ipairs(self.faded) do
      local x = o[1]
      self.fadedSet[x] = true
      if not hooked[x] then hooked[x] = true; pcall(hooksecurefunc, x, "SetAlpha", refade) end
      x:SetAlpha(0)
    end
    -- The minimap's arrow and blips are drawn by the game over any alpha: two loose pieces floated under Camera (the
    -- check of 29 Nov 2026 19:18, shots 198-211). A faded minimap is hidden, and shown again with the rest.
    local mm = _G.Minimap
    if type(mm) == "table" and mm.IsShown and mm:IsShown() then
      local a = mm:GetEffectiveAlpha()
      if not (issecretvalue and issecretvalue(a)) and a == 0 then mm:Hide(); self.mapHid = mm end
    end
  end
  -- A panel still folding away as you left is put away (it is up then only while it folds): a hidden window's fold
  -- waits, and it stood half faded over the bar when you sat down again (the check of 30 Nov 2026 16:45).
  if not self.panel then
    if f.hide.fsA and f.hide.fsA.fold then f.hide.fsA.fold:Stop() end
    f.hide:Hide()
  end
  self:PlaceBoard()
  self:Camera(true)
  f:Show()
  play(f, "in", { { t = "Alpha", d = 0.8, from = 0, to = 1 } })
  slideIn(f.bar, 0, -120, 0.55, 0.5)
  self:Refresh("enter")
  ns:Fire("FIRESIDE", "mode")
  return true
end

function FU:Leave()
  if not self.on then return end
  self.on, Fs.on = false, false
  self:StopSize()
  Fs:Quit("left")
  self:Unfade()
  self:Camera(false)
  self.frame:Hide()
  ns:Fire("FIRESIDE", "mode")
end

-- The faded interface back, the mode going on (Read more: Lore Forever's window is the interface's).
function FU:Unfade()
  local list = self.faded
  if not list then return end
  local buffs = self.buffsOff or {}
  self.faded, self.fadedSet, self.buffsOff = nil, nil, nil -- (first: so refade lets these alphas be)
  for _, o in ipairs(list) do pcall(o[1].SetAlpha, o[1], o[2]) end
  for x, a in pairs(buffs) do pcall(x.SetAlpha, x, a) end
  if self.mapHid then self.mapHid:Show(); self.mapHid = nil end
end

-- Your buffs stay (FU.KEEP) unless they lie on or beside the hide (NEAR, in the screen's units): there they hung off
-- its torn edge, half under it (the check of 29 Nov 2026 19:18, shots 198-211: a layout with the buffs over the
-- player's frame). Faded with the interface then; back when the hide is moved away from them, or you get up.
FU.BUFFS, FU.NEAR = { "BuffFrame", "DebuffFrame", "TemporaryEnchantFrame" }, 24
-- Do frames a and b lie within m of each other on the screen? A secret place or scale (the buffs' frames in an
-- instance: their size follows the auras) is never computed with, even inside pcall, where the game logs it as taint
-- (the review of 421d821): not near.
local function anySecret(...)
  if not issecretvalue then return false end
  for i = 1, select("#", ...) do if issecretvalue((select(i, ...))) then return true end end
  return false
end
function FU.Near(a, b, m)
  local ok, yes = pcall(function()
    local al, ab, aw, ah = a:GetRect()
    local bl, bb, bw, bh = b:GetRect()
    local sa, sb = a:GetEffectiveScale(), b:GetEffectiveScale()
    if anySecret(al, ab, aw, ah, bl, bb, bw, bh, sa, sb) or not (al and bl) then return false end
    return al * sa < (bl + bw) * sb + m and bl * sb - m < (al + aw) * sa
      and ab * sa < (bb + bh) * sb + m and bb * sb - m < (ab + ah) * sa
  end)
  return ok and yes or false
end
function FU:Buffs()
  if not self.fadedSet then return end
  self.buffsOff = self.buffsOff or {}
  for _, n in ipairs(FU.BUFFS) do
    local x = _G[n]
    if type(x) == "table" and x.GetRect then
      local was = self.buffsOff[x]
      local fr = self.frame
      if FU.Near(x, fr.bar, FU.NEAR) or (fr.hide:IsShown() and FU.Near(x, fr.hide, FU.NEAR)) then
        local a = x:GetAlpha()
        if not was and not (issecretvalue and issecretvalue(a)) then
          self.buffsOff[x], self.fadedSet[x] = a, true
          if not hooked[x] then hooked[x] = true; pcall(hooksecurefunc, x, "SetAlpha", refade) end
          x:SetAlpha(0)
        end
      elseif was then
        self.buffsOff[x], self.fadedSet[x] = nil, nil
        x:SetAlpha(was)
      end
    end
  end
end

-- What fades as you sit down, each with its own alpha to go back to: every frame of the interface shown then, and
-- other addons' outside it (U351, the owner's note on the check of 28 Nov 2026: action bars still showed). One by one,
-- never the interface as a whole (the owner, 28 Nov 2026: "still possible ... to press for example b to bring up their
-- bag"): a window opened later shows as always, with its tooltips. Not a tooltip, a bag, or what FU.Kept keeps.
-- (Alpha only: nothing is moved, hidden or reparented; a forbidden frame is left alone.) Also a frame shown that ignores
-- its parent's alpha, so stays lit over a faded bar (Glowing Bars' lit buttons beside the hide, the check of 28 Nov 2026
-- 12:03), unless it sits in what is kept.
function FU.Faded()
  local out, keep = {}, FU.Kept()
  -- (A frame's alpha or name can be secret: tested before any comparison, which the game blocks and logs as taint even
  -- inside pcall; the check of 29 Nov 2026 19:18, 51 lines in taint.log.)
  local secret = issecretvalue or function() return false end
  -- In a kept window, a tooltip or a bag (the interface itself, UIParent, is kept only from fading as a whole).
  local function kept(x)
    while x and x ~= UIParent do
      local name = x:GetName()
      if secret(name) then name = nil end
      if keep[x] or x:GetObjectType() == "GameTooltip" or (name and name:find("^ContainerFrame")) then return true end
      x = x:GetParent()
    end
    return false
  end
  local function take(x, own)
    if x.IsForbidden and x:IsForbidden() then return end
    local a, name = x:GetAlpha(), x:GetName()
    if secret(a) or secret(name) or not a then return end
    local ok, yes = pcall(function()
      return not keep[x] and a > 0
        and (own and x:IsVisible() and not kept(x:GetParent()) or not own and x:IsShown())
        and x:GetObjectType() ~= "GameTooltip" and not (name and name:find("^ContainerFrame"))
    end)
    if ok and yes then out[#out + 1] = { x, a } end
  end
  for _, x in ipairs({ UIParent:GetChildren() }) do take(x) end
  if type(EnumerateFrames) == "function" then
    local x = EnumerateFrames()
    while x do
      local ok, top, own = pcall(function()
        local p = x:GetParent()
        return p == nil, p ~= nil and p ~= UIParent and x.IsIgnoringParentAlpha and x:IsIgnoringParentAlpha()
      end)
      -- (A frame's answer can be secret: tested before it is used, the check of 28 Nov 2026 16:32.)
      if ok and not (issecretvalue and (issecretvalue(top) or issecretvalue(own))) and (top or own) then take(x, own) end
      x = EnumerateFrames(x)
    end
  end
  return out
end

-- The game's camera to d yards back (the fire, the group photo). CameraZoomIn and CameraZoomOut add up within a frame
-- and the sum is cut at 0: "all the way in (50), then out by d" left the camera in first person, by the fire and after
-- it (the check of 29 Nov 2026 19:18, shots 174 and 198-216: a wall, the pet's name in giant letters). So by the
-- difference from where it is going: while it still glides (GLIDE seconds) to where we sent it, from there (measured
-- mid-glide, the difference came out wrong), else from where it is.
FU.GLIDE = 3
function FU.CameraNow()
  local last = FU.zoomTo
  if last and GetTime() - last.t < FU.GLIDE then return last.v end
  return GetCameraZoom and GetCameraZoom() or nil
end
function FU.CameraTo(d)
  local from = FU.CameraNow()
  if type(d) ~= "number" or type(from) ~= "number" or not (CameraZoomIn and CameraZoomOut) then return end
  if from > d then CameraZoomIn(from - d) elseif from < d then CameraZoomOut(d - from) end
  FU.zoomTo = { v = d, t = GetTime() }
end

-- The game's camera: in to CLOSE yards and turning round you (Settings' Camera: circling, or still; "off": not moved);
-- back to where it was.
function FU:Camera(on)
  if on and ns.Settings:Get("fireCamera") == "off" then on = false end
  if on then
    if ns.char.fireZoom == nil then ns.char.fireZoom = FU.CameraNow() end
    FU.CameraTo(self.CLOSE)
    self:Spin(ns.Settings:Get("fireCamera") == "circle")
  else
    self:Spin(false)
    local was = ns.char.fireZoom
    ns.char.fireZoom = nil
    FU.CameraTo(was)
  end
end

local CAMERA_LABEL = { circle = "FS_CAMERA_CIRCLING", still = "FS_CAMERA_STILL", off = "FS_CAMERA_OFF" }
-- The camera faces where you sat facing (the fire) and sways slowly from side to side, SWAY seconds at SPIN from the
-- middle to each side (about 40 degrees; 20 until the owner, 3 Dec 2026: "Should spin longer before it resets"),
-- and back to the middle when it stops (the owner after the check of 28 Nov 2026 15:28: circling round you swung the
-- fire across the screen; "as if someone is ... staring into the middle"; the game turns the camera only round your
-- own character: picked "Face the fire, slow sway"). Settings' "circle".
-- How far left of the middle the sway is now, in seconds of turning.
function FU:SwayOffset()
  local s = self.sway
  if not s then return 0 end
  return s.base + s.dir * math.min(GetTime() - s.at, s.len)
end
local function stopTurning()
  if MoveViewLeftStop then MoveViewLeftStop() end
  if MoveViewRightStop then MoveViewRightStop() end
end
local function swayTurn(dir, speed)
  if dir > 0 then MoveViewLeftStart(speed) else MoveViewRightStart(speed) end
end
function FU:Spin(on)
  self.swayGen = (self.swayGen or 0) + 1
  self.held, self.downAt = nil, nil
  local gen, off = self.swayGen, self:SwayOffset()
  stopTurning()
  self.sway = nil
  local can = MoveViewLeftStart ~= nil and MoveViewRightStart ~= nil
  self.spinning = on and can or false
  if self.spinning then
    local function swing(dir, secs)
      if self.swayGen ~= gen then return end
      local base = self:SwayOffset()
      stopTurning()
      self.sway = { dir = dir, at = GetTime(), base = base, len = secs }
      swayTurn(dir, self.SPIN)
      C_Timer.After(secs, function() swing(-dir, 2 * self.SWAY) end)
    end
    self.sway = { dir = 1, at = GetTime(), base = off, len = 0 }
    swing(1, math.max(0.1, self.SWAY - off))
  elseif can and math.abs(off) > 0.05 then
    -- Back to the middle, where you sat facing.
    swayTurn(off > 0 and -1 or 1, self.SPIN)
    C_Timer.After(math.abs(off), function() if self.swayGen == gen then stopTurning() end end)
  end
  if self.frame then self.frame.cam:SetLabel(L[CAMERA_LABEL[ns.Settings:Get("fireCamera")] or "FS_CAMERA_CIRCLING"]) end
end

-- The Camera button: circling, still, yours (not moved), circling again; Settings shows the same.
-- (The sway stopped by a drag of the world, U367: Camera sways again, Settings' camera kept.)
function FU:NextCamera()
  if self.held and ns.Settings:Get("fireCamera") == "circle" then return self:Spin(true) end
  ns.Settings:Set("fireCamera", FU.CAMERAS[ns.Settings:Get("fireCamera")] or "circle")
end
-- A mouse button held on the world turns the game's camera (U367, the owner: "Should also be possible to move the
-- screen"; picked "Both"). Held DRAG seconds while the camera sways (a click on the world, a target, is shorter): the
-- sway stops where the camera is then, not turned back to the middle; the Camera button (then "Camera: yours") sways
-- again. The world under the mouse: the game's WorldFrame, or no frame of the interface, or the mouse looking.
FU.DRAG = 0.25
function FU.OnWorld()
  if IsMouselooking and IsMouselooking() then return true end
  if not (IsMouseButtonDown and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton"))) then return false end
  local foci = GetMouseFoci and GetMouseFoci()
  local top = type(foci) == "table" and foci[1] or nil
  return top == nil or top == WorldFrame
end
function FU:Drag()
  if not (self.spinning and FU.OnWorld()) then self.downAt = nil return end
  self.downAt = self.downAt or GetTime()
  if GetTime() - self.downAt >= self.DRAG then self:Hold() end
end
function FU:Hold()
  self.swayGen = (self.swayGen or 0) + 1
  stopTurning()
  self.sway, self.spinning, self.held, self.downAt = nil, false, true, nil
  if self.frame then self.frame.cam:SetLabel(L.FS_CAMERA_OFF) end
end
-- A camera picked (here or in Settings) while sitting by the fire: at once.
ns:On("SETTING", function(key)
  if FU.on and key == "fireCamera" then FU:Camera(ns.Settings:Get("fireCamera") ~= "off") end
end)

-- After a reload in the mode: the camera as it was.
ns:On("LOGIN", function() if ns.char and ns.char.fireZoom ~= nil then FU:Camera(false) end end)
ns:RegisterEvent("PLAYER_REGEN_DISABLED", function() FU:Leave() end)
ns:RegisterEvent("PLAYER_STARTED_MOVING", function() FU.resting = nil; FU:Leave() end)

-- Resting as you are (the owner, 1 Dec 2026: "you should still be able to play when sleeping etc"): the games sit you
-- down only when you do not lie or sit already. The game tells an addon no pose, so: your last emote a resting one
-- (/sleep, /sit, /kneel, /lie), or your sleeping bag's spell (by its name), with no step since. Not our own /sit: you
-- stood up from it with a key we cannot see.
FU.REST = { SLEEP = true, SIT = true, KNEEL = true, LAYDOWN = true }
function FU.RestEmote(token)
  if FU.sitting or type(token) ~= "string" or ns.Secret(token) then return end
  token = token:upper()
  if FU.REST[token] then FU.resting = true elseif token == "STAND" then FU.resting = nil end
end
function FU.RestCast(name)
  if type(name) == "string" and not ns.Secret(name) and name:lower():find(L.FIRE_BAG_WORD, 1, true) then FU.resting = true end
end
if type(DoEmote) == "function" then
  hooksecurefunc("DoEmote", function(token) FU.RestEmote(token) end)
  FU.emoteHook = true
end
ns:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player", function(_, _, _, spell)
  if ns.Secret(spell) then return end
  FU.RestCast(C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell))
end)
-- The game asks something in a window the faded interface would hide (an invitation, a duel, a summons, a ready check,
-- a resurrection, a dungeon found, a role check, a quest shared, a trade, a guild's invitation, or any of its popups,
-- another addon's too): the interface comes back, the mode and its game go on.
local function asked() FU:Unfade() end
for _, e in ipairs({ "PARTY_INVITE_REQUEST", "DUEL_REQUESTED", "CONFIRM_SUMMON", "READY_CHECK", "RESURRECT_REQUEST",
  "LFG_PROPOSAL_SHOW", "LFG_ROLE_CHECK_SHOW", "QUEST_DETAIL", "TRADE_SHOW", "GUILD_INVITE_REQUEST" }) do
  pcall(ns.RegisterEvent, ns, e, asked) -- (one the client does not have: skipped)
end
-- (Its popups watched, never changed.)
for _, fn in ipairs({ "StaticPopup_Show", "StaticPopupSpecial_Show" }) do
  if type(_G[fn]) == "function" then hooksecurefunc(fn, asked) end
end

---------------------------------------------------------------------------
-- A challenge for me: the box at the top, like the game's duel request
---------------------------------------------------------------------------
function FU:Box()
  if self.box then return self.box end
  if Combat:InCombat() then return nil end
  local b = CreateFrame("Frame", nil, nil, "BackdropTemplate")
  b:SetFrameStrata("DIALOG")
  b:SetScale(UIParent:GetEffectiveScale())
  b:SetSize(420, 104)
  b:SetPoint("TOP", UIParent, "TOP", 0, -150)
  b:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 } })
  b:EnableMouse(true)
  -- Who asks, in the ring of the time to answer, draining as at the fire (Q4 of the check of 29 Nov 2026: one timer
  -- look by the fire; the bar under the words went).
  b.seat = seat(b, 30)
  b.seat:SetPoint("TOPLEFT", 22, -18)
  b.face = b.seat.face
  b.text = txt(b, 15, CHALK, "body")
  b.text:SetPoint("LEFT", b.seat, "RIGHT", 10, 0); b.text:SetPoint("RIGHT", -22, 0)
  b.text:SetWordWrap(true); b.text:SetMaxLines(2)
  b.yes = UI.TextButton(b, L.FS_ACCEPT, function() FU:Reply(true) end, "primary")
  b.no = UI.TextButton(b, L.FS_DECLINE, function() FU:Reply(false) end, "plain") -- (one red per card: the style guide)
  b.yes:SetPoint("BOTTOMRIGHT", b, "BOTTOM", -4, 16); b.no:SetPoint("BOTTOMLEFT", b, "BOTTOM", 4, 16)
  b:SetScript("OnUpdate", function()
    if GetTime() >= b.started + b.total or not (b.g and b.g.mine) then FU:CloseBox() end
  end)
  b:Hide()
  self.box = b
  return b
end

function FU:Ask(g)
  local b = self:Box()
  if not b then return end
  local open = Fs.OPEN[g.game] ~= nil
  b.g, b.started, b.total = g, GetTime(), open and Fs.JOIN or Fs.ASK
  setFace(b.face, g.host)
  b.seat:Turn(true, b.started, b.total)
  local name, game = "|cffffd100" .. ns.Short(g.host) .. "|r", "|cffffffff" .. gname(g) .. "|r"
  b.text:SetText(g.game == "quiz" and L.FS_ASKS_QUIZ:format(name) or (open and L.FS_ASKS_OPEN or L.FS_ASKS):format(name, game))
  b.yes:SetLabel(open and L.FS_JOIN or L.FS_ACCEPT)
  b.no:SetLabel(open and L.FS_NOT_NOW or L.FS_DECLINE)
  b:Show()
  play(b, "in", { { t = "Translation", d = 0.001, y = 40 }, { t = "Translation", d = 0.32, o = 2, y = -40 },
    { t = "Alpha", d = 0.25, o = 2, from = 0, to = 1 } })
  if self.on then self:DrawTags() end
end

function FU:Reply(yes)
  local b = self.box
  local g = b and b.g
  if not g then return end
  self:CloseBox()
  Fs:Answer(g, yes)
  if yes and not self.on then self:Enter() end
end

function FU:CloseBox()
  local b = self.box
  if not (b and b:IsShown()) then return end
  b.g = nil
  b:Hide()
  if self.on then self:DrawTags() end
end

---------------------------------------------------------------------------
-- What the hide shows
---------------------------------------------------------------------------
function FU:View(name, build)
  local v = self.views[name]
  if not v then
    v = CreateFrame("Frame", nil, self.frame.body)
    v:SetAllPoints()
    v:Hide()
    v.w = self.WIDE[name] or self.GW -- (its width: the panel is made as wide, FU:Fit)
    build(v)
    self.views[name] = v
  end
  return v
end

function FU:ShowView(name)
  for k, v in pairs(self.views) do if k ~= name and k ~= "won" then v:Hide() end end
  local v = self.views[name]
  if v then FU.Lower(v, name) end
  -- (Under the win, written on the hide since the check of 28 Nov 2026, the game waits unseen: Rematch or Other games
  -- shows the next.)
  local won = self.views.won and self.views.won:IsShown()
  if won and name ~= "won" then if v then v:Hide() end return v end
  self:Fit(name) -- (first: the view lays out in its panel's size)
  if v and not v:IsShown() then v:Show(); play(v, "in", { { t = "Alpha", d = 0.25, from = 0, to = 1 } }) end
  return v
end
-- A view fills the panel's inside, its top part FU.DOWN lower.
function FU.Lower(v, name)
  local body = FU.frame.body
  v:ClearAllPoints()
  v:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(FU.DOWN[name] or 0))
  v:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0)
end
-- Is the panel folding away now (FU:ClosePanel)?
local function folding(p) return p.fsA and p.fsA.fold and p.fsA.fold:IsPlaying() end
-- The panel just this game's size (WIDE, TALL), rising from the bar where it was away; the bar folded to its plates
-- while a game is on (all but the lobby). Its height slides from one game's to the next, its foot on the bar.
function FU:Fit(name)
  local p = self.frame.hide
  local want = self.GH + (self.TALL[name] or 0) + self.PAD.top + self.PAD.bottom
  self:Fold(name ~= "lobby")
  p:SetWidth((self.WIDE[name] or self.GW) + 2 * self.PAD.x)
  self.panel = true
  if not p:IsShown() or folding(p) then
    if folding(p) then p.fsA.fold:Stop() end
    if ns.Book and ns.Book.jobs then ns.Book.jobs.fireFit = nil end
    p:SetHeight(want); p:Show()
    self:PlacePanel()
    slideIn(p, 0, -30, 0.28)
    return
  end
  local from = p:GetHeight()
  if math.abs(from - want) < 0.5 then
    -- (A slide to another height still under way stops here: left running, it took the lobby back to a game's
    -- height after Four in a row, the hide the lobby's height when it started.)
    if ns.Book and ns.Book.jobs then ns.Book.jobs.fireFit = nil end
    return self:PlacePanel()
  end
  -- (The book's moves run only once its window was built: never opened this session, the hide stayed short and
  -- Twenty-one's line lay over its buttons, the check of 29 Nov 2026.)
  if ns.Settings:Get("reduce") or not (ns.Book and ns.Book.driver) then p:SetHeight(want) return self:PlacePanel() end
  ns.Book:Tween("fireFit", 0.2, function(t) p:SetHeight(from + (want - from) * t) end, function() FU:PlacePanel() end)
  self:PlacePanel()
end
-- The panel folds back into the bar (nothing picked, no game on: "folds back into the bar after the result"), the bar
-- its full height with the games again. (Hidden at once where the fold cannot play: Reduce effects.)
function FU:ClosePanel()
  local p = self.frame.hide
  for k, v in pairs(self.views) do if k ~= "won" then v:Hide() end end
  self:Fold(false)
  self.panel = false
  if p:IsShown() and not folding(p) then
    if ns.Book and ns.Book.jobs then ns.Book.jobs.fireFit = nil end
    local g = play(p, "fold", { { t = "Translation", d = 0.22, y = -30 }, { t = "Alpha", d = 0.22, from = 1, to = 0 } },
      function() if not FU.panel then p:Hide(); FU:PlacePanel() end end)
    if p:IsShown() and not (g and g:IsPlaying()) and not self.panel then p:Hide() end
  end
  self:PlacePanel()
end
-- The bar folded to its plates (a game on) or its full height with the games along its top.
function FU:Fold(on)
  local bar = self.frame.bar
  for _, b in ipairs(bar.games) do b:SetShown(not on) end
  bar.rule:SetShown(not on)
  local want, from = on and self.BAR_FOLD or self.BAR_H, bar:GetHeight()
  -- (A slide the other way still under way stops here, as in FU:Fit: a game started as the bar rose kept it full.)
  if ns.Book and ns.Book.jobs then ns.Book.jobs.fireFold = nil end
  if math.abs(from - want) < 0.5 then return end
  if ns.Settings:Get("reduce") or not (ns.Book and ns.Book.driver) then bar:SetHeight(want) return end
  ns.Book:Tween("fireFold", 0.2, function(t) bar:SetHeight(from + (want - from) * t) end, function() FU:PlacePanel() end)
end

function FU:Refresh(what, g)
  local fr = self.frame
  if not (self.on and fr) then return end
  fr.sub:SetText(Fs:Header())
  self:Benefits()
  self:DrawTags()
  local cur = Fs.cur
  fr.watch:SetShown(cur ~= nil and cur.state == "play" and not has(cur.p, ns.Me()))
  if what == "done" and g and g ~= cur then return end
  if not cur or cur.state == "off" then
    if cur and not self.shownEnd[cur.id] then
      self.shownEnd[cur.id] = true
      self.note = FU.EndLine(cur)
    end
    if cur then Fs.cur = nil end
    self:HideWon()
    return self:Lobby()
  end
  if cur.state == "ask" then self:HideWon(); return self:Lobby() end
  if self.DUELS[cur.game] and not self.intro[cur.id] then return self:Versus(cur) end
  self:Game(cur, what)
  if cur.state == "done" and not self.shownEnd[cur.id] then
    self.shownEnd[cur.id] = true
    C_Timer.After(cur.game == "quiz" and 0.3 or 1.3, function() if Fs.cur == cur and FU.on then FU:Won(cur) end end)
  end
end

-- Why a game ended without a winner, for the lobby's line.
function FU.EndLine(g)
  local by = g.by and ns.Short(g.by) or ""
  if g.why == "none" then return Fs.OPEN[g.game] and L.FS_OFF_NOBODY or L.FS_OFF_NONE end
  if g.why == "old" then return L.FS_OFF_OLD end
  if g.why == "no" then return L.FS_OFF_NO:format(by) end
  if g.why == "busy" then return L.FS_OFF_BUSY:format(by) end
  if g.why == "cancel" then return g.by ~= ns.Me() and L.FS_OFF_CANCEL:format(by) or nil end
  return g.by ~= ns.Me() and L.FS_OFF_LEFT:format(by) or nil
end

---------------------------------------------------------------------------
-- The lobby: the games along the bar, the one picked with its options in the panel
---------------------------------------------------------------------------
-- (U365, the owner after the check of 30 Nov 2026 14:01, "World first": the ribbon menu and its card of the check of 29
-- Nov 2026 gave way to the bar.) Along the bar's top a button for each game: its picture in a round frame and its name
-- under it, the 1v1 games first, a rule, then those open to everyone at the fire; picked, a gold ring and its name in
-- gold; one that cannot be played now (alone at the fire) greyed, and its tooltip, which gives its rule, says why. A
-- click picks it (again: puts it away): the panel rises with its name on the ribbon, its rule, its options and one red
-- button; or the answer awaited, its time a ring draining round the face of who is asked, with Cancel; or why the last
-- game ended without a winner.
FU.GAME_BTN = { icon = 28, gap = 8, rule = 18, top = 16, word = 11 } -- (word: the type scale's small step, nine in a row)
FU.MENU = { pad = 14, top = 44 }
-- A game's picture on tex: the first of its pictures the client has.
local function gameIcon(tex, key)
  local icons = FU.ICONS[key]
  for _, p in ipairs(type(icons) == "table" and icons or { icons }) do if UI.SetIcon(tex, p) then return end end
end
-- A game's rule, as its tooltip and the panel give it.
function FU.Rule(key)
  if key == "quiz" then
    local zone = GetZoneText and GetZoneText() or ""
    return L.FS_R_QUIZ:format(Fs.QuizKey(zone) ~= "*" and zone or L.FS_Q_GENERAL)
  end
  return L["FS_R_" .. key:upper()] .. (Fs.GROUP[key] and (" " .. L.FS_R_GROUP:format(Fs.TURN)) or "")
end

function FU:GameButtons(bar)
  local B = self.GAME_BTN
  bar.games = {}
  local x, last, ruleX = 0, nil, 0
  for i, key in ipairs(Fs.GAMES) do
    local b = CreateFrame("Button", nil, bar)
    b:SetFrameLevel(bar:GetFrameLevel() + 2)
    if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end -- (its tooltip says why)
    b.ring = UI.Round(b, "ARTWORK", B.icon + 6, 0)
    b.ring:SetPoint("TOP"); b.ring:SetColorTexture(unpack(FU.RING_GOLD))
    b.icon = UI.Round(b, "ARTWORK", B.icon, 2)
    b.icon:SetPoint("CENTER", b.ring)
    gameIcon(b.icon, key)
    local hl = UI.Round(b, "HIGHLIGHT", B.icon, 3)
    hl:SetPoint("CENTER", b.ring); hl:SetColorTexture(1, 0.9, 0.6, 0.25)
    b.label = txt(b, B.word, CHALK, "body", "CENTER")
    b.label:SetPoint("TOP", b.ring, "BOTTOM", 0, -2); b.label:SetWordWrap(false)
    b.label:SetText(L["FS_G_" .. key:upper()])
    b:SetSize(math.max(B.icon + 10, math.ceil(b.label:GetUnboundedStringWidth() or 0) + 6), B.icon + 6 + 2 + B.word + 3)
    b.key = key
    b:SetScript("OnClick", function() FU:Pick(key) end)
    UI.Tooltip(b, function()
      local t = "|cffffd100" .. L["FS_G_" .. key:upper()] .. "|r\n" .. FU.Rule(key)
      return b:IsEnabled() and t or (t .. "\n|cffff6040" .. L.FS_NEEDS_OTHER .. "|r")
    end)
    -- (A rule between the 1v1 games and the open ones.)
    if last and Fs.OPEN[key] and not Fs.OPEN[last] then ruleX = x + (B.rule - B.gap) / 2; x = x + B.rule end
    b.x, x, last = x, x + b:GetWidth() + B.gap, key
    bar.games[i] = b
  end
  local left = math.floor((self.W - (x - B.gap)) / 2)
  for _, b in ipairs(bar.games) do b:SetPoint("TOPLEFT", left + b.x, -B.top) end
  bar.rule = bar:CreateTexture(nil, "ARTWORK")
  bar.rule:SetColorTexture(INK[1], INK[2], INK[3], 0.35)
  bar.rule:SetSize(1.5, B.icon + 16)
  bar.rule:SetPoint("TOP", bar, "TOPLEFT", left + ruleX, -B.top)
end

-- A game picked on the bar (picked again: put away, the panel folds).
function FU:Pick(key)
  FU.picked = FU.picked ~= key and key or nil
  if not FU.picked then self.note = nil end
  ns.Sound("choose")
  for _, b in ipairs(self.frame.bar.games) do
    if b.key == key then
      play(b.icon, "tap", { { t = "Scale", d = 0.12, from = 1, to = 1.15 }, { t = "Scale", d = 0.18, o = 2, from = 1.15, to = 1 } })
    end
  end
  self:Lobby()
end

function FU:Lobby()
  local M, me = FU.MENU, ns.Me()
  local present = Fs:Present()
  if #present == 0 and FU.picked ~= "quiz" then FU.picked = nil end
  for _, b in ipairs(self.frame.bar.games) do
    local can, on = b.key == "quiz" or #present > 0, b.key == FU.picked
    b.ring:SetShown(on)
    b.label:SetTextColor(unpack(FU.Ink(on and GOLD or CHALK)))
    b.icon:SetDesaturated(not can); b:SetEnabled(can); b:SetAlpha(can and 1 or 0.5)
  end
  -- The answer awaited, or the setup of the game picked, or why the last one ended; else the panel folds away.
  local cur = Fs.cur
  local waiting = cur and cur.state == "ask" and cur or nil
  local key = waiting and waiting.game or FU.picked
  local note = self.note or ""
  if not key and note == "" then return self:ClosePanel() end
  local v = self:View("lobby", function(v)
    v.inner = v.w - 2 * M.pad
    header(v)
    v.rule = txt(v, 13, INK, "body"); v.rule:SetWidth(v.inner); v.rule:SetWordWrap(true); v.rule:SetMaxLines(6)
    v.startLabel = txt(v, 13, INK, "body")
    v.startLabel:SetText(L.FS_START_AT)
    v.chips = UI.Choice(v, { { "100", 100 }, { "500", 500 }, { "1000", 1000 } }, function() return FU.start or Fs.DEATH[2] end,
      function(x) FU.start = x; v.slider:Refresh() end)
    v.slider = UI.Slider(v, v.inner, Fs.DEATH[1], Fs.DEATH[2], 1, function() return FU.start or Fs.DEATH[2] end,
      function(x) FU.start = x; v.chips:Refresh() end, function(x) return tostring(x) end)
    Theme:Register(function() v.slider.value:SetTextColor(unpack(FU.Ink(INK))) end) -- (on the mat in every theme)
    -- (Start at and Challenge plain words in ink before their choices: on dark bands they looked like buttons, the
    -- check of 29 Nov 2026.)
    v.whoLabel = txt(v, 13, INK, "body")
    v.whoLabel:SetText(L.FS_CHALLENGE)
    v.go = UI.TextButton(v, L.FS_GO_QUIZ, function() FU:Go() end, "primary")
    v.go:SetPoint("BOTTOM", 0, 0)
    v.note = txt(v, 13, FU.CHALK, "body", "CENTER")
    v.note:SetWidth(v.inner); v.note:SetWordWrap(true); v.note:SetMaxLines(2)
    -- Waiting for an answer.
    v.wait = txt(v, 13, INK, "body", "CENTER")
    v.wait:SetWidth(v.inner); v.wait:SetWordWrap(true); v.wait:SetMaxLines(3)
    v.wait:SetPoint("TOP", 0, -M.top)
    v.ring = seat(v, 34)
    v.ring:SetPoint("TOP", v.wait, "BOTTOM", 0, -10)
    v.cancel = UI.TextButton(v, L.FS_CANCEL, function() Fs:Cancel(v.waiting) end)
    v.cancel:SetPoint("BOTTOM", 0, 0)
  end)
  self:ShowView("lobby")
  -- The panel as tall as its card needs (need: from its top to its foot).
  local function fit(need)
    FU.TALL.lobby = math.ceil(need) - FU.GH
    FU:Fit("lobby")
  end
  v.waiting = waiting
  for _, x in ipairs({ v.rule, v.startLabel, v.slider, v.chips, v.whoLabel, v.go, v.wait, v.ring, v.cancel, v.note }) do x:Hide() end
  for _, r in pairs(v.whoRows or {}) do r:Hide() end
  setTitle(v, key and L["FS_G_" .. key:upper()] or L.FS_PICK)
  if waiting then
    local text
    if waiting.host == me then
      local open = Fs.OPEN[waiting.game]
      text = open and L.FS_WAIT_QUIZ or (waiting.to and L.FS_WAIT:format(ns.Short(waiting.to)) or L.FS_WAIT_ANY)
      if open and #waiting.yes > 0 then
        text = text .. "  ·  " .. L.FS_JOINS:format(ns.Quests.NameList(waiting.yes))
      end
    else
      text = L.FS_WAIT_START:format(ns.Short(waiting.host))
    end
    v.wait:SetText(text); v.wait:Show()
    -- Who is asked (or who asked), in the ring of the time to answer; anyone: the game's picture.
    local n = waiting.host ~= me and waiting.host or waiting.to
    if n then head(v.ring.face, n) else noHead(v.ring.face); v.ring.face:Show(); gameIcon(v.ring.face, waiting.game) end
    v.ring:Turn(true, waiting.at, Fs.OPEN[waiting.game] and Fs.JOIN or Fs.ASK); v.ring:Show()
    v.cancel:SetShown(waiting.host == me and waiting.game ~= "quiz")
    return fit(M.top + v.wait:GetStringHeight() + 10 + v.ring:GetHeight() + 10 + (v.cancel:IsShown() and v.cancel:GetHeight() or 0))
  end
  local y = M.top
  v.note:SetText(note); v.note:ClearAllPoints()
  if not key then
    v.note:SetPoint("TOP", 0, -y); v.note:Show()
    return fit(y + v.note:GetStringHeight() + 6)
  end
  v.rule:SetText(FU.Rule(key))
  v.rule:ClearAllPoints(); v.rule:SetPoint("TOPLEFT", M.pad, -y); v.rule:Show()
  y = y + v.rule:GetStringHeight() + 12
  if key == "death" then
    -- Start at: the three quick ones beside the label, the slider for any other under them.
    v.startLabel:ClearAllPoints(); v.startLabel:SetPoint("TOPLEFT", M.pad, -(y + 5))
    v.chips:ClearAllPoints(); v.chips:SetPoint("LEFT", v.startLabel, "RIGHT", 14, 0)
    v.slider:ClearAllPoints(); v.slider:SetPoint("TOPLEFT", M.pad, -(y + 32))
    v.slider:Refresh(); v.chips:Refresh()
    for _, x in ipairs({ v.startLabel, v.slider, v.chips }) do x:Show() end
    y = y + 62
  end
  if not Fs.OPEN[key] then
    if FU.target and FU.target ~= "any" and not has(present, FU.target) then FU.target = nil end
    FU.target = FU.target or (present[1] and (#present == 1 and present[1] or "any"))
    local opts = {}
    for _, n in ipairs(present) do opts[#opts + 1] = { ns.Short(n), n } end
    if #present > 1 then opts[#opts + 1] = { L.FS_ANYONE, "any" } end
    -- shortcut: a row kept for each set of names at the fire (a few in an evening); a Choice that takes new options if
    -- that ever grows.
    local sig = table.concat(present, ",")
    v.whoRows = v.whoRows or {}
    v.whoRows[sig] = v.whoRows[sig] or UI.Choice(v, opts, function() return FU.target end,
      function(x) FU.target = x; FU:Lobby() end, v.inner - math.ceil(v.whoLabel:GetUnboundedStringWidth() or 0) - 26)
    v.whoRow = v.whoRows[sig]
    v.whoLabel:ClearAllPoints(); v.whoLabel:SetPoint("TOPLEFT", M.pad, -(y + 5))
    v.whoRow:ClearAllPoints(); v.whoRow:SetPoint("TOPLEFT", v.whoLabel, "TOPRIGHT", 14, 5)
    v.whoRow:Refresh(); v.whoRow:Show(); v.whoLabel:Show()
    y = y + math.max(26, v.whoRow:GetHeight()) + 8
    v.go:SetLabel(FU.target == "any" and L.FS_GO_ANY or L.FS_GO:format(ns.Short(FU.target or "")))
  else
    v.go:SetLabel(key == "quiz" and L.FS_GO_QUIZ or L.FS_GO_OPEN)
  end
  v.go:Show()
  if note ~= "" then v.note:SetPoint("BOTTOM", v.go, "TOP", 0, 8); v.note:Show() end
  fit(y + (note ~= "" and v.note:GetStringHeight() + 8 or 0) + 8 + v.go:GetHeight())
end

function FU:Go()
  local key = FU.picked
  if not key then return end
  self.note = nil
  local to = not Fs.OPEN[key] and FU.target ~= "any" and FU.target or nil
  if Fs:Challenge(key, to, FU.start) then FU:Refresh("game") end
end

---------------------------------------------------------------------------
-- The two face each other
---------------------------------------------------------------------------
function FU:Versus(g)
  local v = self:View("vs", function(v)
    header(v)
    v.left, v.right = face(v, 64), face(v, 64)
    v.left:SetPoint("RIGHT", v, "CENTER", -70, -6); v.right:SetPoint("LEFT", v, "CENTER", 70, -6)
    v.ln, v.rn = txt(v, 15, INK, "body", "CENTER"), txt(v, 15, INK, "body", "CENTER")
    v.ln:SetPoint("TOP", v.left, "BOTTOM", 0, -6); v.rn:SetPoint("TOP", v.right, "BOTTOM", 0, -6)
    v.vs = txt(v, 40, AMBER, "fancy", "CENTER") -- (the fire's amber: a dark red lightened for the mat came out salmon)
    v.vs:SetPoint("CENTER", 0, -6); v.vs:SetText(L.FS_VS)
  end)
  self.intro[g.id] = true
  self:HideWon()
  self:ShowView("vs")
  setTitle(v, gname(g)) -- (the game's name on its ribbon, where the game itself will have it)
  local a, b = self.Sides(g)
  setFace(v.left, a); setFace(v.right, b) -- (the intro slides and pops its faces: the icons, which move with it)
  v.ln:SetText(who(a)); v.rn:SetText(who(b))
  slideIn(v.left, -200, 0, 0.38); slideIn(v.right, 200, 0, 0.38)
  pop(v.vs, 3, 0.4, 0.25)
  shake(self.frame.hide)
  C_Timer.After(1.15, function() if Fs.cur == g and FU.on then FU:Refresh("start", g) end end)
end

-- Who stands left and right: me on the left when I play (in every game: Tic-tac-toe and Four in a row had you on the
-- right when you were challenged, the check of 29 Nov 2026).
function FU.Sides(g)
  local me = ns.Me()
  if g.p[2] == me then return g.p[2], g.p[1] end
  return g.p[1], g.p[2]
end

---------------------------------------------------------------------------
-- The games
---------------------------------------------------------------------------
-- A die: the game's own, the number thrown beside it in ink (in gold under it, it did not read on the hide and crossed
-- its row's edge: the check of 29 Nov 2026).
local function die(parent, size)
  local d = CreateFrame("Frame", nil, parent)
  d:SetSize(size, size)
  d.tex = d:CreateTexture(nil, "ARTWORK")
  d.tex:SetAllPoints()
  if not d.tex:SetTexture(FU.ICONS.dice) then d.tex:SetColorTexture(0.97, 0.94, 0.86, 1) end
  d.num = txt(d, 20, INK, "body")
  d.num:SetPoint("LEFT", d, "RIGHT", 8, 0)
  return d
end
-- The die tumbles in from dir (-1 left, 1 right) and lands on v; numbers flicker on the way.
local function tumble(d, dir, max, v, done)
  d.flick = GetTime() + 0.9
  d:SetScript("OnUpdate", function()
    if GetTime() < d.flick then d.num:SetText(tostring(math.random(1, max))) else
      d:SetScript("OnUpdate", nil); d.num:SetText(tostring(v))
      play(d, "land", { { t = "Scale", d = 0.1, from = 1, to = 1.16, fromY = 1, toY = 0.84 },
        { t = "Scale", d = 0.16, o = 2, from = 1.16, to = 1, fromY = 0.84, toY = 1 } })
      ns.Sound("land")
      if done then done() end
    end
  end)
  play(d.tex, "roll", { { t = "Rotation", d = 0.95, deg = -dir * 720 } })
  play(d, "throw", { { t = "Translation", d = 0.001, x = dir * 140, y = 50 }, { t = "Translation", d = 0.95, o = 2, x = -dir * 140, y = -50 } })
end

function FU:Game(g, what)
  self:HideWon(g)
  local fn = self["Draw_" .. g.game]
  if fn then fn(self, g, what) end
end

-- Whose turn it is, for the status line: yours (the key mine) or theirs (theirs, with their name); none once it ended.
local function turnLine(g, mine, theirs)
  local turn = Fs.Turn(g)
  if g.state ~= "play" or not turn then return nil end
  return turn == ns.Me() and L[mine] or L[theirs]:format(ns.Short(turn))
end

-- Pips: rounds won, of two.
local function pips(parent)
  local p = {}
  for i = 1, 2 do
    local t = face(parent, 14)
    t:SetColorTexture(INK[1], INK[2], INK[3], 0.25) -- (a round not yet won: faint chalk, seen on the mat)
    p[i] = t
  end
  p[2]:SetPoint("LEFT", p[1], "RIGHT", 4, 0)
  return p
end
local function setPips(p, n)
  for i = 1, 2 do
    if i <= n then p[i]:SetColorTexture(0.85, 0.6, 0.15, 1) else p[i]:SetColorTexture(INK[1], INK[2], INK[3], 0.25) end
  end
end

local function rollButton(v, g)
  local mine = Fs.Turn(g) == ns.Me()
  v.roll:SetShown(has(g.p, ns.Me()) and g.state == "play")
  v.roll:SetEnabled(mine and not Fs.rolling)
  v.roll:SetLabel(L.FS_ROLL:format(g.game == "dice" and 100 or g.max))
end

-- Dice duel: a lane for each, best of three.
FU.LANE = 52
function FU:Draw_dice(g)
  local v = self:View("dice", function(v)
    header(v); statusLine(v)
    v.lanes = {}
    for i = 1, 2 do
      local l = playerRow(v, v.w, FU.LANE, 36)
      l:SetPoint("TOPLEFT", 0, -FU.TOP - (i - 1) * (FU.LANE + 8))
      l.seat:SetPoint("LEFT", 8, 0)
      l.name:ClearAllPoints(); l.name:SetPoint("LEFT", l.seat, "RIGHT", 10, 0); l.name:SetWidth(170)
      l.name:SetFont(l.name:GetFont(), 15, "")
      l.die = die(l, 38); l.die:SetPoint("LEFT", 240, 0)
      l.pips = pips(l); l.pips[1]:SetPoint("RIGHT", l, "RIGHT", -34, 0)
      v.lanes[i] = l
    end
    v.roll = UI.TextButton(v, L.FS_ROLL:format(100), function() Fs:Roll(Fs.cur) end, "primary")
    v.roll:SetPoint("BOTTOM")
  end)
  self:ShowView("dice")
  if v.g ~= g then
    v.g, v.seen = g, 0
    for i, n in ipairs(g.p) do
      local l = v.lanes[i]
      l.who = n
      head(l.face, n); l.name:SetText(who(n)); l.die.num:SetText("-")
    end
  end
  setTitle(v, L.FS_G_DICE, L.FS_DICE_HEAD:format(g.round or 1))
  for _, l in ipairs(v.lanes) do
    setPips(l.pips, g.wins and g.wins[l.who] or 0)
    l.seat:Turn(Fs.Turn(g) == l.who)
  end
  if g.n > v.seen and g.last then
    v.seen = g.n
    local l = v.lanes[g.last.who == g.p[1] and 1 or 2]
    tumble(l.die, -1, 100, g.last.v, function()
      if g.took and g.took.round and v.tookShown ~= g.took.round .. g.id then
        v.tookShown = g.took.round .. g.id
        local w = v.lanes[g.took.w == g.p[1] and 1 or 2]
        FU:Sparks(w.pips[math.max(1, math.min(2, g.wins[g.took.w] or 1))], 10)
      end
    end)
  end
  local turn, what = Fs.Turn(g), nil
  if g.tie and turn == g.tie.names[1] and g.idx == 1 then
    local names = {}
    for i, n in ipairs(g.tie.names) do names[i] = who(n) end
    what = L.FS_TIE:format(ns.Quests.NameList(names), g.tie.v)
  elseif g.took and g.idx == 1 then
    what = g.took.w == ns.Me() and L.FS_YOU_TAKE:format(g.took.round, g.took.v)
      or L.FS_TAKES:format(ns.Short(g.took.w), g.took.round, g.took.v)
  end
  say(v, what, turnLine(g, "FS_YOUR_ROLL", "FS_THEIR_ROLL"))
  rollButton(v, g)
end

-- Deathroll: from the start down to 1, on a rail from 1 to the start (a log scale, so the last small rolls still
-- show), the last roll on the die, the rolls so far under it.
FU.RAIL = 240
function FU:Draw_death(g)
  local v = self:View("death", function(v)
    header(v); statusLine(v)
    v.sides = {}
    for i = 1, 2 do
      local s = sideCard(v, 110, 92, 44)
      s:SetPoint(i == 1 and "TOPLEFT" or "TOPRIGHT", 0, -FU.TOP)
      v.sides[i] = s
    end
    v.rail = CreateFrame("StatusBar", nil, v)
    v.rail:SetSize(FU.RAIL, 8); v.rail:SetPoint("TOP", 0, -(FU.TOP + 12))
    v.rail:SetStatusBarTexture(ns.WHITE); v.rail:SetStatusBarColor(0.66, 0.14, 0.06); v.rail:SetMinMaxValues(0, 1)
    v.rail.bg = v.rail:CreateTexture(nil, "BACKGROUND"); v.rail.bg:SetAllPoints(); v.rail.bg:SetColorTexture(1, 0.9, 0.7, 0.12)
    v.one = txt(v, 13, INK, "body"); v.one:SetPoint("RIGHT", v.rail, "LEFT", -6, 0); v.one:SetText("1")
    v.from = txt(v, 13, INK, "body"); v.from:SetPoint("LEFT", v.rail, "RIGHT", 6, 0)
    v.die = die(v, 44); v.die:SetPoint("TOP", -20, -(FU.TOP + 30))
    v.skull = v:CreateTexture(nil, "OVERLAY")
    v.skull:SetSize(50, 50); v.skull:SetPoint("CENTER", v.die)
    v.skull.art = v.skull:SetTexture(FU.ICONS.death) ~= false
    -- (Under the sides' cards: the rolls so far run wider than the space between them.)
    v.hist = txt(v, 13, INK, "body", "CENTER"); v.hist:SetPoint("TOP", 0, -(FU.TOP + 100))
    v.roll = UI.TextButton(v, L.FS_ROLL:format(1000), function() Fs:Roll(Fs.cur) end, "primary")
    v.roll:SetPoint("BOTTOM")
  end)
  self:ShowView("death")
  if v.g ~= g then
    v.g, v.seen = g, 0
    v.skull:Hide(); v.die.num:SetText(tostring(g.s))
    for i, n in ipairs({ FU.Sides(g) }) do v.sides[i].who = n; head(v.sides[i].face, n); v.sides[i].name:SetText(who(n)) end
  end
  setTitle(v, L.FS_G_DEATH, L.FS_DEATH_HEAD:format(g.s))
  v.from:SetText(tostring(g.s))
  local function rail(max) v.rail:SetValue(max <= 1 and 0 or math.log(max) / math.log(g.s)) end
  local turn = Fs.Turn(g)
  for _, s in ipairs(v.sides) do s.seat:Turn(turn == s.who) end
  local parts, from = {}, math.max(1, #g.hist - 7)
  for i = from, #g.hist do parts[#parts + 1] = (g.hist[i].v == 1 and "|cffa01a0a1|r" or tostring(g.hist[i].v)) end
  v.hist:SetText((#g.hist > 0 and (from > 1 and "... " or (g.s .. "  >  ")) or tostring(g.s)) .. table.concat(parts, "  >  "))
  if g.n > v.seen and #g.hist > 0 then
    v.seen = g.n
    local last = g.hist[#g.hist]
    local dir = last.who == (FU.Sides(g)) and -1 or 1
    tumble(v.die, dir, last.max, last.v, function()
      rail(last.v == 1 and 1 or last.v)
      if last.v == 1 then
        if v.skull.art then v.skull:Show(); pop(v.skull, 3, 0.38) end
        ns.Sound("lose"); shake(FU.frame.hide)
      end
    end)
  else
    rail(g.max)
  end
  local last, what, next = g.hist[#g.hist], nil, nil
  if g.lost then what = g.lost == ns.Me() and L.FS_DEATH_ONE_YOU or L.FS_DEATH_ONE:format(ns.Short(g.lost))
  elseif last then what = L.FS_ROLLED:format(who(last.who), last.v) end
  if turn and g.state == "play" then
    next = turn == ns.Me() and L.FS_DEATH_YOURS:format(g.max) or L.FS_DEATH_THEIRS:format(ns.Short(turn), g.max)
  end
  say(v, what, next)
  rollButton(v, g)
end

-- Sword, Shield, Spell: a card each, face down, then 3-2-1 and both turn over. Each card says what it beats in the
-- rule's own words ("stops Spell": it said "beats", the rule "stops", the check of 29 Nov 2026).
local function card(parent, w, h)
  local c = CreateFrame("Button", nil, parent)
  c:SetSize(w, h)
  c.bg = c:CreateTexture(nil, "BACKGROUND"); c.bg:SetAllPoints(); c.bg:SetColorTexture(0.95, 0.88, 0.7, 1)
  c.rim = c:CreateTexture(nil, "BACKGROUND", nil, -1)
  c.rim:SetPoint("TOPLEFT", -2, 2); c.rim:SetPoint("BOTTOMRIGHT", 2, -2); c.rim:SetColorTexture(0.35, 0.2, 0.08, 1)
  c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(w * 0.62, w * 0.62); c.icon:SetPoint("TOP", 0, -8)
  c.name = txt(c, 12, CHAR, "body", "CENTER"); c.name:SetPoint("TOP", c.icon, "BOTTOM", 0, -2); small(c.name, 12)
  c.name:SetWidth(w - 4)
  c.beats = txt(c, 9, CHAR, "body", "CENTER"); c.beats:SetPoint("TOP", c.name, "BOTTOM", 0, -1); small(c.beats, 10)
  c.beats:SetWidth(w - 4); c.beats:SetWordWrap(true); c.beats:SetMaxLines(2)
  c.back = c:CreateTexture(nil, "OVERLAY"); c.back:SetAllPoints(); c.back:SetColorTexture(0.3, 0.12, 0.08, 1)
  c.crest = c:CreateTexture(nil, "OVERLAY", nil, 1); c.crest:SetSize(w * 0.6, w * 0.6); c.crest:SetPoint("CENTER")
  c.crest.art = c.crest:SetTexture(ns.MEDIA .. "LogoSmall") ~= false
  function c:Set(k) -- a card's face (k), its back (true) or nothing (nil)
    self.k = k
    self:SetShown(k ~= nil)
    local back = k == true
    self.back:SetShown(back); self.crest:SetShown(back and self.crest.art)
    if k and k ~= true then
      UI.SetIcon(self.icon, FU.ICONS[k])
      self.name:SetText(L["FS_C_" .. k:upper()])
      self.beats:SetText(L["FS_C_DOES_" .. k:upper()])
    end
  end
  return c
end
local function flip(c, k)
  play(c, "flip", { { t = "Scale", d = 0.16, from = 1, to = 0.02, fromY = 1, toY = 1, smooth = "IN" } }, function()
    c:Set(k)
    play(c, "flip2", { { t = "Scale", d = 0.2, from = 0.02, to = 1, fromY = 1, toY = 1 } })
  end)
end
-- What a round shown came to, a and b the left and right players.
local function rpsShown(sh, a)
  if sh.tie then return L.FS_RPS_TIE:format(L["FS_C_" .. sh[a]:upper()]) end
  local verb = L["FS_BEATS_" .. sh[sh.w]:upper()]
  return sh.w == ns.Me() and L.FS_RPS_WON:format(verb, sh.r) or L.FS_RPS_LOST:format(verb, ns.Short(sh.w), sh.r)
end

function FU:Draw_rps(g)
  local v = self:View("rps", function(v)
    header(v); statusLine(v)
    v.sides = {}
    for i = 1, 2 do
      local s = sideCard(v, 110, 92, 40)
      s:SetPoint(i == 1 and "TOPLEFT" or "TOPRIGHT", 0, -FU.TOP)
      s.pips = pips(s); s.pips[1]:SetPoint("TOP", s.name, "BOTTOM", -9, -4)
      v.sides[i] = s
    end
    v.slots = { card(v, 64, 88), card(v, 64, 88) }
    v.slots[1]:SetPoint("TOPRIGHT", v, "TOP", -12, -(FU.TOP + 2)); v.slots[2]:SetPoint("TOPLEFT", v, "TOP", 12, -(FU.TOP + 2))
    for _, c in ipairs(v.slots) do c:EnableMouse(false) end
    v.count = txt(v, 44, AMBER, "fancy", "CENTER"); v.count:SetPoint("TOP", 0, -(FU.TOP + 28))
    v.hand = {}
    for i, k in ipairs(Fs.CARDS) do
      local c = card(v, 60, 84)
      c:SetPoint("BOTTOM", v, "BOTTOM", (i - 2) * 72, 0)
      c:Set(k)
      c:SetScript("OnClick", function() if Fs:Pick(Fs.cur, k) then ns.Sound("choose") end end)
      c:SetScript("OnEnter", function() if c:IsEnabled() then c:SetPoint("BOTTOM", v, "BOTTOM", (i - 2) * 72, 8) end end)
      c:SetScript("OnLeave", function() c:SetPoint("BOTTOM", v, "BOTTOM", (i - 2) * 72, 0) end)
      v.hand[i] = c
    end
  end)
  self:ShowView("rps")
  local me = ns.Me()
  local a, b = FU.Sides(g)
  if v.g ~= g then
    v.g, v.seenR, v.busy = g, 0, nil
    for i, n in ipairs({ a, b }) do v.sides[i].who = n; head(v.sides[i].face, n); v.sides[i].name:SetText(who(n)) end
    v.slots[1]:Set(nil); v.slots[2]:Set(nil); v.count:SetText("")
  end
  for _, s in ipairs(v.sides) do setPips(s.pips, g.wins[s.who] or 0) end
  local wins = 0
  for _, n in ipairs(g.p) do wins = wins + (g.wins[n] or 0) end
  setTitle(v, L.FS_G_RPS, L.FS_ROUND:format(math.min(3, wins + 1)))
  local playing = has(g.p, me)
  -- A round shown: 3-2-1, both turn over, the winner's card pushes.
  local sh = g.shown
  if sh and sh.r > v.seenR and not v.busy then
    v.seenR, v.busy = sh.r, true
    v.slots[1]:Set(true); v.slots[2]:Set(true)
    say(v)
    local n = 3
    local function tick()
      if Fs.cur ~= g or not FU.on then v.busy = nil return end
      if n > 0 then
        v.count:SetText(tostring(n)); pop(v.count, 2.2, 0.3); ns.Sound("count")
        n = n - 1
        C_Timer.After(0.43, tick)
        return
      end
      v.count:SetText("")
      flip(v.slots[1], sh[a]); flip(v.slots[2], sh[b])
      C_Timer.After(0.45, function()
        if not sh.tie then
          local win = sh.w == a and v.slots[1] or v.slots[2]
          play(win, "push", { { t = "Translation", d = 0.22, x = sh.w == a and 30 or -30 },
            { t = "Translation", d = 0.25, o = 2, x = sh.w == a and -30 or 30 } })
          shake(FU.frame.hide); FU:Sparks(win, 14); ns.Sound("land")
        end
        say(v, rpsShown(sh, a))
        C_Timer.After(1.5, function()
          v.busy = nil
          if Fs.cur == g and FU.on and g.state == "play" then v.slots[1]:Set(nil); v.slots[2]:Set(nil); FU:Refresh("move", g) end
        end)
      end)
    end
    tick()
  end
  local pk = g.picks[g.r] or {}
  if not v.busy then
    v.slots[1]:Set(pk[a] and true or nil); v.slots[2]:Set(pk[b] and true or nil)
    local next
    if g.state == "play" then
      local other = a == me and b or a
      if not playing then next = L.FS_WATCH:format(ns.Short(a), ns.Short(b))
      elseif pk[me] then next = L.FS_LOCKED:format(ns.Short(other))
      else next = pk[other] and L.FS_THEY_LOCKED:format(ns.Short(other)) or L.FS_PICK_CARD end
    end
    -- (The last round shown stays said, before what comes next.)
    say(v, sh and rpsShown(sh, a), next)
  end
  for _, c in ipairs(v.hand) do
    c:SetShown(playing)
    local can = playing and g.state == "play" and not pk[me] and not v.busy
    c:SetEnabled(can); c:SetAlpha(can and 1 or 0.5)
  end
  -- Both pick at once: the ring round each who has still to pick.
  for _, s in ipairs(v.sides) do s.seat:Turn(g.state == "play" and not v.busy and not pk[s.who]) end
end

-- A side card by a board (Tic-tac-toe, Four in a row): the player, and under the name what they play with.
local function boardSides(v)
  v.sides = {}
  for i = 1, 2 do
    local s = sideCard(v, 110, 92, 44)
    if i == 1 then s:SetPoint("RIGHT", v.board, "LEFT", -40, 0) else s:SetPoint("LEFT", v.board, "RIGHT", 40, 0) end
    s.side = txt(s, 11, INK, "body", "CENTER"); s.side:SetPoint("TOP", s.name, "BOTTOM", 0, -1)
    v.sides[i] = s
  end
end

-- Tic-tac-toe: white chalk (who starts) and red chalk, the red lightened until it reads on the mat (FU.Ink).
FU.TTT, FU.TTT_MARK, FU.CHALK = 50, 40, FU.Ink({ 0.95, 0.3, 0.2 }) -- (a dark red lightened came out pink)
function FU:Draw_ttt(g)
  local S = FU.TTT
  local v = self:View("ttt", function(v)
    header(v); statusLine(v)
    v.board = CreateFrame("Frame", nil, v)
    v.board:SetSize(S * 3, S * 3); v.board:SetPoint("TOP", 0, -FU.TOP)
    -- (The lines in chalk as Four in a row's: dark brown from the parchment's days hid on the dark mat, the check of
    -- 30 Nov 2026 14:01, shot 203.)
    v.lines = {}
    for i = 1, 2 do
      local a = v.board:CreateTexture(nil, "ARTWORK"); a:SetColorTexture(INK[1], INK[2], INK[3], 0.6)
      a:SetSize(3, S * 3 - 8); a:SetPoint("TOPLEFT", i * S - 1.5, -4)
      local b = v.board:CreateTexture(nil, "ARTWORK"); b:SetColorTexture(INK[1], INK[2], INK[3], 0.6)
      b:SetSize(S * 3 - 8, 3); b:SetPoint("TOPLEFT", 4, -(i * S - 1.5))
      v.lines[#v.lines + 1], v.lines[#v.lines + 2] = a, b
    end
    v.cells = {}
    for i = 1, 9 do
      local c = CreateFrame("Button", nil, v.board)
      c:SetSize(S, S); c:SetPoint("TOPLEFT", ((i - 1) % 3) * S, -math.floor((i - 1) / 3) * S)
      -- (A font string of its own, not UI.Text: that one fits each colour to the book's paper, and would turn the red
      -- chalk near black in the light themes and pink in Night; the marks lie on the dark mat in every theme.)
      c.mark = c:CreateFontString(nil, "OVERLAY")
      -- (The plain font, as big as the cell lets it: in the fancy one the O read as a barred zero and the X as a serif
      -- letter, small in big cells, the check of 29 Nov 2026 19:18, shot 203.)
      c.mark:SetFont(Theme.FONT_TITLE, FU.TTT_MARK, ""); c.mark:SetPoint("CENTER", 0, -1)
      local hl = c:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.85, 0.4, 0.15)
      c:SetScript("OnClick", function() if Fs:Move(Fs.cur, i) then ns.Sound("choose") end end)
      v.cells[i] = c
    end
    v.win = v.board:CreateLine(nil, "OVERLAY")
    v.win:SetThickness(7); v.win:SetColorTexture(AMBER[1], AMBER[2], AMBER[3], 0.95) -- (the fire's amber, as VS)
    boardSides(v)
  end)
  self:ShowView("ttt")
  setTitle(v, L.FS_G_TTT)
  local me = ns.Me()
  if v.g ~= g then
    v.g, v.seen = g, 0
    v.win:Hide()
    for i, n in ipairs({ FU.Sides(g) }) do
      local s = v.sides[i]
      s.who = n; head(s.face, n); s.name:SetText(who(n))
      s.side:SetText(n == g.p[1] and L.FS_CHARCOAL or L.FS_CHALK)
    end
  end
  local turn = Fs.Turn(g)
  for i = 1, 9 do
    local c, m = v.cells[i], g.b[i]
    c.mark:SetText(m == 1 and "X" or (m == 2 and "O" or ""))
    c.mark:SetTextColor(unpack(m == 1 and INK or FU.CHALK)) -- (white chalk and red chalk on the dark mat)
    c:SetEnabled(turn == me and not m)
  end
  for _, s in ipairs(v.sides) do s.seat:Turn(turn == s.who) end
  if g.n > v.seen and g.lastCell then
    v.seen = g.n
    pop(v.cells[g.lastCell].mark, 1.6, 0.3)
    ns.Sound("land")
  end
  if g.line and not v.win:IsShown() then
    local function center(i) return ((i - 1) % 3) * S + S / 2, -(math.floor((i - 1) / 3) * S + S / 2) end
    local x1, y1 = center(g.line[1])
    local x2, y2 = center(g.line[3])
    v.win:SetStartPoint("TOPLEFT", v.board, x1 - (x2 - x1) * 0.2, y1 - (y2 - y1) * 0.2)
    v.win:SetEndPoint("TOPLEFT", v.board, x2 + (x2 - x1) * 0.2, y2 + (y2 - y1) * 0.2)
    v.win:Show(); play(v.win, "in", { { t = "Alpha", d = 0.35, from = 0, to = 1 } })
    shake(FU.frame.hide)
  end
  if g.state == "done" then
    say(v, g.winner == me and L.FS_THREE or (g.winner and L.FS_THREE_THEM:format(ns.Short(g.winner)) or L.FS_FULL))
  else
    say(v, nil, turnLine(g, "FS_YOUR_TURN", "FS_THEIR_TURN"))
  end
end

-- Lore Forever on a question's subject; its window is the interface's, so the interface is not faded.
local function readLore(s)
  if ns.OtherAddons:LoreCommand() then FU:Unfade() end
  ns.OtherAddons:LoreAbout(s)
end

-- The Lore quiz: a question, four answers, its time a ring draining round a flame.
function FU:Draw_quiz(g)
  local v = self:View("quiz", function(v)
    header(v); statusLine(v)
    -- (Clearer, the owner's note on the check of 28 Nov 2026: the question larger, on a band of its own; the answers
    -- larger. A card like the others since the check of 19:09. Its time in the ring at its right end,
    -- inside the band: the candle beside it was "a stray light bar", the check of 29 Nov 2026. No subject over it: it
    -- named the right answer, the same check.)
    v.band = plateTex(v)
    v.band:SetPoint("TOPLEFT", 0, -FU.TOP); v.band:SetPoint("TOPRIGHT", 0, -FU.TOP); v.band:SetHeight(58)
    v.q = txt(v, 15, INK, "book", "CENTER")
    v.q:SetPoint("TOPLEFT", v.band, "TOPLEFT", 10, -9); v.q:SetPoint("TOPRIGHT", v.band, "TOPRIGHT", -50, -9)
    v.q:SetHeight(40); v.q:SetWordWrap(true) -- (two lines: the longest questions need them)
    v.timer = seat(v, 26)
    v.timer:SetPoint("RIGHT", v.band, "RIGHT", -8, 0)
    UI.SetIcon(v.timer.face, "Interface\\Icons\\Spell_Fire_Fire")
    v.ans = {}
    for i = 1, 4 do
      local b = CreateFrame("Button", nil, v)
      b:SetSize(274, 30); b:SetPoint("TOPLEFT", ((i - 1) % 2) * 286, -(FU.TOP + 66) - math.floor((i - 1) / 2) * 36)
      b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
      b.letter = txt(b, 15, INK, "fancy"); b.letter:SetPoint("LEFT", 8, 0); b.letter:SetText(L.FS_Q_LETTERS:sub(i, i))
      b.text = txt(b, 13, INK, "body"); b.text:SetPoint("LEFT", 28, 0); b.text:SetPoint("RIGHT", -40, 0)
      b.text:SetHeight(28); b.text:SetJustifyV("MIDDLE")
      b.faces = {}
      for k = 1, 3 do
        local fx = face(b, 14); fx:SetPoint("RIGHT", -4 - (k - 1) * 12, 0); b.faces[k] = fx
      end
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.85, 0.4, 0.15)
      b:SetScript("OnClick", function() if Fs:AnswerQuiz(Fs.cur, i) then ns.Sound("choose") end end)
      v.ans[i] = b
    end
    v.scores = {}
    for k = 1, 10 do -- (up to ten play: two rows of five, in the middle)
      local s = CreateFrame("Frame", nil, v)
      s:SetSize(40, 18)
      s.face = face(s, 16); s.face:SetPoint("LEFT")
      s.n = txt(s, 13, INK, "body"); s.n:SetPoint("LEFT", s.face, "RIGHT", 3, 0)
      v.scores[k] = s
    end
    v.lore = matLink(v, "", function()
      local cg = v.g
      local q = cg and cg.qs[cg.qi]
      if q then readLore(q.s) end
    end)
    v.lore:SetPoint("BOTTOMLEFT", 0, 2)
    v.next = UI.TextButton(v, L.FS_Q_NEXT, function() Fs:Next(Fs.cur) end, "primary")
    v.next:SetPoint("BOTTOMRIGHT")
    -- The round's questions to look back on (the owner, 3 Dec 2026: "Lore Forever link for each question to be able to
    -- backtrack"; picked "A list on the card"): each one asked so far, its answer and Read more in Lore Forever, over
    -- the question while it is open; the next question closes it. The rows are made here, never during play.
    v.listBtn = matLink(v, L.FS_Q_EARLIER, function() v.listing = true; if v.g then FU:Draw_quiz(v.g) end end)
    v.list = UI.Scroll(v)
    v.list:SetPoint("TOPLEFT", 0, -FU.TOP); v.list:SetPoint("BOTTOMRIGHT", 0, 28)
    v.list.child:SetWidth(v.w - 12)
    v.rows = {}
    for i = 1, 10 do
      local r = CreateFrame("Frame", nil, v.list.child)
      r.q = txt(r, 13, INK, "body", "LEFT"); r.q:SetPoint("TOPLEFT"); r.q:SetWidth(v.w - 16); r.q:SetWordWrap(true)
      r.a = txt(r, 13, AMBER, "body", "LEFT"); r.a:SetPoint("TOPLEFT", r.q, "BOTTOMLEFT", 14, -4)
      r.more = matLink(r, L.FS_Q_MORE, function() if r.s then readLore(r.s) end end)
      r.more:SetPoint("LEFT", r.a, "RIGHT", 14, 0)
      v.rows[i] = r
    end
    -- Back to the question, or once the round is over to its win.
    v.back = matLink(v, L.FS_Q_BACK, function()
      local cg = v.g
      v.listing = nil
      if not cg then return end
      if cg.state == "done" and Fs.cur == cg then FU:Won(cg) else FU:Draw_quiz(cg) end
    end)
    v.back:SetPoint("BOTTOMLEFT", 0, 2)
  end)
  self:ShowView("quiz")
  local me = ns.Me()
  local q, o = g.qs[g.qi], g.o[g.qi]
  local fresh = v.g ~= g or v.qi ~= g.qi
  if fresh then v.listing = nil end
  v.g, v.qi = g, g.qi
  setTitle(v, L.FS_G_QUIZ, L.FS_Q_HEAD:format(g.zone == "*" and L.FS_Q_GENERAL or g.zone, g.qi, #g.qs))
  v.timer:Turn(g.state == "play" and g.phase == "ask", g.qAt, Fs.QTIME)
  v.q:SetText(q.q)
  local answers = g.answers[g.qi] or {}
  local shown = g.phase == "shown"
  local mine = answers[me]
  for slot = 1, 4 do
    local b = v.ans[slot]
    local idx = tonumber(o:sub(slot, slot))
    b.text:SetText(q.a[idx])
    local right, picked = idx == 1, mine and mine.i == idx
    if shown and right then b.bg:SetColorTexture(0.3, 0.6, 0.18, 0.4)
    elseif shown and picked then b.bg:SetColorTexture(0.7, 0.15, 0.08, 0.35)
    elseif picked then b.bg:SetColorTexture(0.85, 0.6, 0.15, 0.35)
    else b.bg:SetColorTexture(1, 0.95, 0.8, 0.1) end
    b:SetEnabled(not shown and not mine and has(g.p, me) and g.state == "play")
    -- Who picked it, once shown.
    local k = 0
    for _, fx in ipairs(b.faces) do fx:Hide() end
    if shown then
      for n, x in pairs(answers) do
        if x.i == idx and k < 3 then k = k + 1; setFace(b.faces[k], n); b.faces[k]:Show() end
      end
    end
  end
  if fresh then
    pop(v.q, 0.7, 0.3)
    for i, b in ipairs(v.ans) do slideIn(b, 0, -10, 0.25, 0.15 + i * 0.05) end
    v.revealed = nil
  end
  if shown and not v.revealed then
    v.revealed = true
    for slot = 1, 4 do
      if tonumber(o:sub(slot, slot)) == 1 then FU:Sparks(v.ans[slot], 12) end
      if mine and mine.i == tonumber(o:sub(slot, slot)) and mine.i ~= 1 then shake(v.ans[slot]) end
    end
  end
  local host, w = g.host == me, g.firsts[g.qi]
  if shown then
    say(v, w == me and L.FS_Q_YOU or (w and L.FS_Q_WAS:format(ns.Short(w)) or L.FS_Q_NOBODY),
      g.state == "play" and not host and L.FS_Q_WAITHOST:format(ns.Short(g.host)) or nil)
  else
    say(v, nil, mine and L.FS_Q_IN or L.FS_Q_FIRST)
  end
  local np = #g.p
  for k, s in ipairs(v.scores) do
    local n = g.p[k]
    s:SetShown(n ~= nil)
    if n then
      local row = math.floor((k - 1) / 5)
      local inRow = math.min(5, np - row * 5)
      s:ClearAllPoints()
      s:SetPoint("TOP", v, "TOP", ((k - 1) % 5 - (inRow - 1) / 2) * 48, -(FU.TOP + 140) - row * 20)
      head(s.face, n); s.n:SetText(tostring(g.score[n] or 0))
    end
  end
  -- Read about its subject once the answer shows (it named the subject over the question, the answer with it).
  v.lore:SetShown(shown)
  if shown then v.lore:SetLabel(L.FS_LORE_ABOUT:format(q.s)) end
  v.next:SetShown(shown and host and g.state == "play")
  v.next:SetLabel(g.qi < #g.qs and L.FS_Q_NEXT or L.FS_Q_END)
  -- The questions so far (k): the one asked now too once its answer shows.
  local k = math.min(#v.rows, g.qi - ((shown or g.state == "done") and 0 or 1))
  local listing = v.listing and k > 0
  v.list:SetShown(listing); v.back:SetShown(listing)
  for _, x in ipairs({ v.band, v.q, v.timer }) do x:SetShown(not listing) end
  for _, b in ipairs(v.ans) do b:SetShown(not listing) end
  if listing then
    for _, s in ipairs(v.scores) do s:Hide() end
    v.lore:Hide(); v.next:Hide(); v.listBtn:Hide()
    say(v, L.FS_Q_LIST_SAY)
    local y = 0
    for i, r in ipairs(v.rows) do
      local item = i <= k and g.qs[i] or nil
      r:SetShown(item ~= nil)
      if item then
        r.s = item.s
        r.q:SetText(L.FS_Q_ROW:format(i, item.q)); r.a:SetText(item.a[1])
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
        r:SetSize(v.w - 16, r.q:GetStringHeight() + 24)
        y = y + r:GetHeight() + 8
      end
    end
    v.list:SetContentHeight(y)
    return
  end
  -- Earlier questions: at the foot's left while one is asked, after Read about once its answer shows (where it fits
  -- before Next).
  local earlier = k > (shown and 1 or 0)
  v.listBtn:ClearAllPoints()
  if shown then
    v.listBtn:SetPoint("LEFT", v.lore, "RIGHT", 16, 0)
    local room = v.w - (v.next:IsShown() and v.next:GetWidth() + 16 or 0)
    earlier = earlier and v.lore:GetWidth() + 16 + v.listBtn:GetWidth() <= room
  else
    v.listBtn:SetPoint("BOTTOMLEFT", 0, 2)
  end
  v.listBtn:SetShown(earlier)
end

---------------------------------------------------------------------------
-- Four in a row, the Murloc race, Twenty-one and Liar's dice (U354-U357)
---------------------------------------------------------------------------
-- A die's face or a card: bone with a dark rim, a number or a rank on it.
local function bone(parent, w, h, size)
  local d = CreateFrame("Frame", nil, parent)
  d:SetSize(w, h)
  d.bg = d:CreateTexture(nil, "BACKGROUND", nil, 1); d.bg:SetAllPoints(); d.bg:SetColorTexture(0.97, 0.93, 0.84, 1)
  d.rim = d:CreateTexture(nil, "BACKGROUND")
  d.rim:SetPoint("TOPLEFT", -2, 2); d.rim:SetPoint("BOTTOMRIGHT", 2, -2); d.rim:SetColorTexture(0.35, 0.2, 0.08, 1)
  d.num = txt(d, size, CHAR, "body", "CENTER"); d.num:SetPoint("CENTER", 0, -1)
  return d
end
local function indexOf(list, x) for i, v in ipairs(list or {}) do if v == x then return i end end end

-- Four in a row: discs dropped into a 7 by 6 frame, red and gold.
local DISC = { { 0.62, 0.13, 0.08 }, { 0.92, 0.72, 0.2 } }
FU.FOUR = 26 -- a cell
function FU:Draw_four(g)
  local S = self.FOUR
  local v = self:View("four", function(v)
    header(v); statusLine(v)
    v.board = CreateFrame("Frame", nil, v)
    v.board:SetSize(S * 7, S * 6); v.board:SetPoint("TOP", 0, -FU.TOP)
    FU.InkGrid(v.board, 7, 6, S)
    v.cells, v.cols = {}, {}
    for c = 1, 7 do
      v.cells[c] = {}
      for r = 1, 6 do
        local hole = UI.Round(v.board, "ARTWORK", S - 8, 0)
        hole:SetPoint("BOTTOMLEFT", (c - 1) * S + 4, (r - 1) * S + 4)
        hole:SetColorTexture(INK[1], INK[2], INK[3], 0.14)
        local ring = UI.Round(v.board, "ARTWORK", S, 1)
        ring:SetPoint("CENTER", hole); ring:SetColorTexture(1, 0.85, 0.3, 0.95); ring:Hide()
        local disc = UI.Round(v.board, "OVERLAY", S - 6)
        disc.coin = disc:SetTexture(FU.ICONS.four) ~= false
        disc:SetPoint("CENTER", hole); disc:Hide()
        v.cells[c][r] = { disc = disc, ring = ring }
      end
      local col = CreateFrame("Button", nil, v.board)
      col:SetSize(S, S * 6); col:SetPoint("BOTTOMLEFT", (c - 1) * S, 0)
      local hl = col:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.85, 0.4, 0.15)
      col:SetScript("OnClick", function() if Fs:Move(Fs.cur, c) then ns.Sound("choose") end end)
      v.cols[c] = col
    end
    boardSides(v)
    for _, s in ipairs(v.sides) do
      s.side:ClearAllPoints(); s.side:SetPoint("TOP", s.name, "BOTTOM", 6, -1)
      s.disc = face(s, 10); s.disc:SetPoint("RIGHT", s.side, "LEFT", -3, 0)
    end
  end)
  self:ShowView("four")
  setTitle(v, L.FS_G_FOUR)
  local me = ns.Me()
  if v.g ~= g then
    v.g, v.seen, v.lined = g, 0, nil
    for i, n in ipairs({ FU.Sides(g) }) do
      local s, k = v.sides[i], n == g.p[1] and 1 or 2
      s.who = n; head(s.face, n); s.name:SetText(who(n))
      s.side:SetText(k == 1 and L.FS_RED or L.FS_GOLD)
      if s.disc.coin == nil then s.disc.coin = s.disc:SetTexture(FU.ICONS.four) ~= false end
      FU.Coin(s.disc, DISC[k])
    end
  end
  local turn = Fs.Turn(g)
  for c = 1, 7 do
    local col = g.b[c]
    for r = 1, 6 do
      local cell, m = v.cells[c][r], col[r]
      cell.disc:SetShown(m ~= nil)
      if m then FU.Coin(cell.disc, DISC[m]) end
      cell.ring:Hide()
    end
    v.cols[c]:SetEnabled(turn == me and #col < 6)
  end
  for _, s in ipairs(v.sides) do s.seat:Turn(turn == s.who) end
  if g.n > v.seen and g.lastCell then
    v.seen = g.n
    local c, r = g.lastCell[1], g.lastCell[2]
    local dy = (7 - r) * S
    play(v.cells[c][r].disc, "drop", { { t = "Translation", d = 0.001, y = dy },
      { t = "Translation", d = 0.08 + 0.04 * (7 - r), o = 2, y = -dy, smooth = "IN" } })
    ns.Sound("land")
  end
  if g.line then
    for _, p in ipairs(g.line) do v.cells[p[1]][p[2]].ring:Show() end
    if not v.lined then
      v.lined = true
      shake(FU.frame.hide); FU:Sparks(v.cells[g.line[1][1]][g.line[1][2]].disc, 14)
    end
  end
  if g.state == "done" then
    say(v, g.winner == me and L.FS_FOUR or (g.winner and L.FS_FOUR_THEM:format(ns.Short(g.winner)) or L.FS_FULL))
  else
    say(v, nil, turnLine(g, "FS_YOUR_TURN", "FS_THEIR_TURN"))
  end
end

-- The Murloc race: 30 squares in three rows, back and forth; each player's murloc in their own colour.
-- The squares' numbers, and how far under a square's middle its murlocs stand (the check of 29 Nov 2026 19:18, shot 210).
FU.RACE_NUM, FU.RACE_LOW = 13, 7
FU.RACERS = { { 0.62, 0.13, 0.08 }, { 0.2, 0.45, 0.75 }, { 0.25, 0.55, 0.2 }, { 0.92, 0.72, 0.2 }, { 0.5, 0.25, 0.6 },
  { 0.9, 0.5, 0.15 } }
-- The middle of square i (0: the start) on the track.
function FU.Square(i)
  if i == 0 then return 15, -15 end
  local row, k = math.floor((i - 1) / 10), (i - 1) % 10
  if row == 1 then k = 9 - k end
  return 32 + k * 50 + 23, -(row * 40) - 15
end
function FU:Draw_race(g)
  local v = self:View("race", function(v)
    header(v); statusLine(v)
    v.track = CreateFrame("Frame", nil, v)
    v.track:SetSize(532, 120); v.track:SetPoint("TOP", 0, -FU.TOP)
    for i = 0, Fs.RACE.len do
      local x, y = FU.Square(i)
      local sq = v.track:CreateTexture(nil, "BACKGROUND")
      sq:SetSize(i == 0 and 30 or 46, 30); sq:SetPoint("CENTER", v.track, "TOPLEFT", x, y)
      local jump, slip = Fs.RACE.jump[i], Fs.RACE.slip[i]
      if i == Fs.RACE.len then sq:SetColorTexture(0.75, 0.55, 0.12, 0.3)
      elseif jump then sq:SetColorTexture(0.25, 0.5, 0.12, 0.25)
      elseif slip then sq:SetColorTexture(0.6, 0.12, 0.06, 0.22)
      else sq:SetColorTexture(INK[1], INK[2], INK[3], 0) end
      FU.InkBox(v.track, sq)
      -- (At the 46 by 30 square's top: its murlocs stand in its lower half, off the number.)
      local n = txt(v.track, i == 0 and UI.SCALE[1] or FU.RACE_NUM, INK, "body")
      n:SetPoint("TOPLEFT", sq, "TOPLEFT", 2, -1)
      n:SetText(i == 0 and L.FS_START or (i == Fs.RACE.len and L.FS_RACE_HOME or tostring(i)))
      if jump or slip then
        local to = txt(v.track, FU.RACE_NUM, INK, "body", "RIGHT")
        to:SetPoint("TOPRIGHT", sq, "TOPRIGHT", -2, -1)
        to:SetText((jump and "+" or "") .. ((jump or slip) - i))
      end
    end
    v.pieces, v.seats = {}, {}
    for k = 1, 6 do
      local p = CreateFrame("Frame", nil, v.track)
      p:SetSize(18, 18); p:SetFrameLevel(v.track:GetFrameLevel() + 2)
      p.ring = UI.Round(p, "ARTWORK", 18); p.ring:SetPoint("CENTER")
      p.face = UI.Round(p, "ARTWORK", 14, 1); p.face:SetPoint("CENTER")
      v.pieces[k] = p
      -- Under the track a face for each racer in their turn ring, their murloc's colour on its corner.
      local s = seat(v, 26)
      s.pip = UI.Round(s.top, "OVERLAY", 10, 2); s.pip:SetPoint("CENTER", s, "BOTTOMRIGHT", -5, 5)
      v.seats[k] = s
    end
    v.roll = UI.TextButton(v, L.FS_ROLL:format(6), function() Fs:Roll(Fs.cur) end, "primary")
    v.roll:SetPoint("BOTTOM")
  end)
  self:ShowView("race")
  local me = ns.Me()
  if v.g ~= g then v.g, v.seen = g, 0 end
  setTitle(v, L.FS_G_RACE, L.FS_RACE_HEAD:format(Fs.RACE.len))
  local at, turn = {}, Fs.Turn(g)
  for k, n in ipairs(g.p) do
    local p, c, pos = v.pieces[k], self.RACERS[k], g.pos[n] or 0
    p.ring:SetColorTexture(c[1], c[2], c[3], 1)
    setFace(p.face, n)
    at[pos] = (at[pos] or 0) + 1
    local x, y = FU.Square(pos)
    local j = at[pos] - 1 -- (six on one square: three, then three more a little to the right, all in its lower half)
    p:ClearAllPoints()
    p:SetPoint("CENTER", v.track, "TOPLEFT", x + (j % 3 - 1) * 13 + (j < 3 and 0 or 6), y - FU.RACE_LOW)
    p:Show(); p:SetAlpha(g.out[n] and 0.35 or 1)
    local s = v.seats[k]
    s:ClearAllPoints(); s:SetPoint("TOP", v, "TOP", (k - (#g.p + 1) / 2) * 40, -(FU.TOP + 128))
    setFace(s.face, n); s.pip:SetColorTexture(c[1], c[2], c[3], 1)
    s:Turn(turn == n, g.turnAt, Fs.TURN)
    s:Show(); s:SetAlpha(g.out[n] and 0.35 or 1)
  end
  for k = #g.p + 1, 6 do v.pieces[k]:Hide(); v.seats[k]:Hide() end
  local last = g.last
  if last and g.n > v.seen then
    v.seen = g.n
    local p = v.pieces[indexOf(g.p, last.who)]
    local x1, y1 = FU.Square(last.from)
    local x2, y2 = FU.Square(last.to)
    play(p, "hop", { { t = "Translation", d = 0.001, x = x1 - x2, y = y1 - y2 },
      { t = "Translation", d = 0.45, o = 2, x = x2 - x1, y = y2 - y1 } })
    ns.Sound("land")
    if last.to > last.at then FU:Sparks(p, 10) elseif last.to < last.at then shake(FU.frame.hide) end
  end
  local what
  if g.state == "done" and g.winner then
    what = g.winner == me and L.FS_RACE_WON_YOU or L.FS_RACE_WON:format(ns.Short(g.winner))
  elseif last then
    local key = last.to > last.at and "FS_RACE_JUMP" or (last.to < last.at and "FS_RACE_SLIP" or "FS_ROLLED")
    what = L[key]:format(who(last.who), last.v, last.to)
  end
  say(v, what, turnLine(g, "FS_YOUR_ROLL", "FS_THEIR_ROLL"))
  v.roll:SetShown(has(g.p, me) and g.state == "play" and not g.out[me])
  v.roll:SetEnabled(turn == me and not Fs.rolling)
end

-- Where a group game's player cards start: in rows of per, each h high and 6 apart, the block in the middle above the
-- game's foot (foot high).
local function rows(name, n, per, h, foot)
  return middle(name, math.ceil(n / per) * (h + 6) - 6, foot)
end

-- Twenty-one: a row for each player, every card face up; Hit or Stand.
local RED = { 0.66, 0.1, 0.06 }
FU.BJ_ROW, FU.BJ_CARD = 40, { 26, 36 }
function FU:Draw_bj(g)
  local v = self:View("bj", function(v)
    header(v); statusLine(v)
    v.rows = {}
    v.rowW = math.floor((v.w - 6) / 2)
    for k = 1, 6 do
      local r = playerRow(v, v.rowW, FU.BJ_ROW)
      r.name:SetWidth(60); r.state:SetWidth(60)
      r.total = txt(r, 15, INK, "body", "RIGHT"); r.total:SetPoint("RIGHT", -8, 0)
      r.cards = {}
      -- (Eleven: the most a hand can hold under 22. As tall as the row lets them, the rank as the body's words: small
      -- outlined boxes in the check of 29 Nov 2026 19:18, shot 209.)
      for i = 1, 11 do r.cards[i] = bone(r, FU.BJ_CARD[1], FU.BJ_CARD[2], 15) end
      v.rows[k] = r
    end
    v.hit = UI.TextButton(v, L.FS_HIT, function() if Fs:Move(Fs.cur, 1) then ns.Sound("choose") end end, "primary")
    v.stand = UI.TextButton(v, L.FS_STAND, function() if Fs:Move(Fs.cur, 2) then ns.Sound("choose") end end, "plain")
    v.hit:SetPoint("BOTTOMRIGHT", v, "BOTTOM", -4, 0); v.stand:SetPoint("BOTTOMLEFT", v, "BOTTOM", 4, 0)
  end)
  self:ShowView("bj")
  local me, turn = ns.Me(), Fs.Turn(g)
  local fresh = v.g ~= g
  v.g = g
  setTitle(v, L.FS_G_BJ, L.FS_BJ_HEAD)
  if not FU.ranks then
    FU.ranks = {}
    for w in L.FS_RANKS:gmatch("%S+") do FU.ranks[#FU.ranks + 1] = w end
  end
  local y0 = rows("bj", #g.p, 2, FU.BJ_ROW, v.hit:GetHeight() + 10)
  for k, r in ipairs(v.rows) do
    local n = g.p[k]
    r:SetShown(n ~= nil)
    if n then
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", ((k - 1) % 2) * (v.rowW + 6), -y0 - math.floor((k - 1) / 2) * (FU.BJ_ROW + 6))
      head(r.face, n); r.name:SetText(who(n))
      local h = g.hands[n]
      local t, step = Fs.Total(h), math.min(22, math.floor(126 / math.max(1, #h)))
      for i, c in ipairs(r.cards) do
        local cid = h[i]
        c:SetShown(cid ~= nil)
        if cid then
          local rank, suit = Fs.Card(cid)
          c.num:SetText(FU.ranks[rank] or "")
          c.num:SetTextColor(unpack((suit == 2 or suit == 3) and RED or CHAR))
          c:ClearAllPoints(); c:SetPoint("LEFT", r, "LEFT", 104 + (i - 1) * step, 0)
        end
      end
      r.seat:Turn(turn == n, g.turnAt, Fs.TURN)
      r.total:SetText(g.out[n] and "" or (t > 21 and L.FS_BJ_OVER or tostring(t)))
      r.total:SetTextColor(unpack(t > 21 and FU.CHALK or INK))
      -- ("You stands" in the check of 29 Nov 2026: your own row says "stand".)
      local stood = t <= 21 and g.stood[n] and (n == me and L.FS_BJ_STAND_YOU or L.FS_BJ_STANDS)
      r.state:SetText(g.out[n] and L.FS_BJ_OUT or stood or "")
      r:SetAlpha(g.out[n] and 0.5 or 1)
    end
  end
  -- The new card turns up.
  if g.last and g.n > (v.seen or 0) and not fresh and g.last.v == 1 then
    local r = v.rows[indexOf(g.p, g.last.who)]
    local c = r and r.cards[#g.hands[g.last.who]]
    if c then pop(c, 1.6, 0.25); ns.Sound("land") end
  end
  v.seen = g.n
  local playing = has(g.p, me) and g.state == "play" and not g.out[me]
  v.hit:SetShown(playing); v.stand:SetShown(playing)
  usable(v.hit, turn == me and g.deck[g.top] ~= nil); usable(v.stand, turn == me)
  say(v, nil, turnLine(g, "FS_BJ_YOURS", "FS_THEIR_TURN"))
end

-- Liar's dice: a card for each player with their dice on it, face down (yours face up: your hand, under no other
-- label), every die face up once Liar! is called, the ones and the bid's face in gold; the bid in the game's own choice
-- buttons. One hand of yours at a time (two showed at once, the check of 29 Nov 2026): the last call's dice stay until
-- the next bid, yours too until your turn opens the next round.
FU.SEAT_H, FU.BONE = 54, 24 -- (the dice 24 across, their numbers 15: ~10 px boxes in the check of 29 Nov 2026 19:18, shot 208)
local BONE, BONE_GOLD, BONE_DOWN = { 0.97, 0.93, 0.84, 1 }, { 0.95, 0.74, 0.2, 1 }, { 0.33, 0.2, 0.1, 1 }
local RIM, LOST = { 0.35, 0.2, 0.08, 1 }, { 0.75, 0.08, 0.04, 1 } -- (a die's edge; the one a call cost)
local function setBone(d, x, gold)
  d.bg:SetColorTexture(unpack(not x and BONE_DOWN or (gold and BONE_GOLD or BONE)))
  d.num:SetText(x or "")
end
function FU:Draw_liar(g)
  local v = self:View("liar", function(v)
    header(v); statusLine(v)
    v.seats = {}
    v.seatW = math.floor((v.w - 8) / 3)
    for k = 1, 6 do
      local s = playerRow(v, v.seatW, FU.SEAT_H)
      s.name:ClearAllPoints(); s.name:SetPoint("TOPLEFT", 40, -7)
      s.name:SetWidth(v.seatW - 46); s.state:SetWidth(v.seatW - 46)
      s.bones = {}
      for i = 1, Fs.LIAR do
        s.bones[i] = bone(s, FU.BONE, FU.BONE, 15)
        s.bones[i]:SetPoint("TOPLEFT", 41 + (i - 1) * (FU.BONE + 4), -24)
      end
      v.seats[k] = s
    end
    -- The bid: how many (- and +), of which face (2 to 6), then Bid (the card's one red button); or Liar!
    local function bump(d) return function() FU.bidQ = (FU.bidQ or 1) + d; FU:Refresh("move", Fs.cur) end end
    local bar = CreateFrame("Frame", nil, v)
    bar:SetHeight(28); bar:SetPoint("BOTTOM")
    v.less = UI.TextButton(bar, "-", bump(-1), "plain"); v.less:SetPoint("LEFT")
    v.qty = txt(bar, 15, INK, "body", "CENTER"); v.qty:SetWidth(30); v.qty:SetPoint("LEFT", v.less, "RIGHT", 2, 0)
    v.more = UI.TextButton(bar, "+", bump(1), "plain"); v.more:SetPoint("LEFT", v.qty, "RIGHT", 2, 0)
    local faces = {}
    for f = 2, 6 do faces[#faces + 1] = { tostring(f), f } end
    v.faces = UI.Choice(bar, faces, function() return FU.bidF end, function(f) FU.bidF = f; FU:Refresh("move", Fs.cur) end)
    v.faces:SetPoint("LEFT", v.more, "RIGHT", 12, 0)
    v.bidBtn = UI.TextButton(bar, L.FS_BID_BTN, function()
      if Fs:Move(Fs.cur, (FU.bidQ or 1) * 10 + (FU.bidF or 2)) then ns.Sound("choose") end
    end, "primary")
    v.bidBtn:SetPoint("LEFT", v.faces, "RIGHT", 12, 0)
    v.liar = UI.TextButton(bar, L.FS_LIAR_CALL, function() if Fs:Move(Fs.cur, 0) then ns.Sound("choose") end end, "plain")
    v.liar:SetPoint("LEFT", v.bidBtn, "RIGHT", 6, 0)
    bar:SetWidth(v.less:GetWidth() + 34 + v.more:GetWidth() + 12 + v.faces:GetWidth() + 12 + v.bidBtn:GetWidth() + 6
      + v.liar:GetWidth())
    v.bar = bar
  end)
  self:ShowView("liar")
  local me, turn, b, res = ns.Me(), Fs.Turn(g), g.bid, g.result
  v.g = g
  setTitle(v, L.FS_G_LIAR, L.FS_LIAR_HEAD:format(g.r, Fs.DiceLeft(g)))
  local playing = has(g.p, me) and not g.out[me] and g.state == "play"
  local mineTurn = playing and turn == me
  local show = res and ((g.state == "done" and res.r == g.r) or (res.r == g.r - 1 and not b and g.phase == "bid"))
  local m = g.myDice
  local mine = m and m.r == g.r and m.v or nil
  local y0 = rows("liar", #g.p, 3, FU.SEAT_H, v.bar:GetHeight() + 10)
  for k, s in ipairs(v.seats) do
    local n = g.p[k]
    s:SetShown(n ~= nil)
    if n then
      s:ClearAllPoints()
      s:SetPoint("TOPLEFT", ((k - 1) % 3) * (v.seatW + 4), -y0 - math.floor((k - 1) / 3) * (FU.SEAT_H + 6))
      head(s.face, n); s.name:SetText(who(n))
      s.seat:Turn(turn == n, g.turnAt, Fs.TURN)
      local called = show and not (n == me and mineTurn and mine) and res.dice[n] or nil
      local dice = called or (n == me and mine) or nil
      local count = dice and #dice or (g.out[n] and 0 or g.count[n] or 0)
      for i, d in ipairs(s.bones) do
        d:SetShown(i <= count)
        local x = dice and i <= count and dice:sub(i, i) or nil
        if i <= count then setBone(d, x, called and (x == "1" or tonumber(x) == res.f)) end
        -- (The die the call cost ringed in red: its loser's hand showed five while the header counted one fewer, shot 208.)
        local lost, o = called and n == res.loser and i == count, 1
        if lost then o = 3 end
        d.rim:SetColorTexture(unpack(lost and LOST or RIM))
        d.rim:ClearAllPoints(); d.rim:SetPoint("TOPLEFT", -o, o); d.rim:SetPoint("BOTTOMRIGHT", o, -o)
      end
      s.state:SetText(count == 0 and L.FS_BJ_OUT or "")
      s:SetAlpha((g.out[n] and not called) and 0.5 or 1)
    end
  end
  if res and v.resSeen ~= res.r and show then
    v.resSeen = res.r
    local s = v.seats[indexOf(g.p, res.loser) or 1]
    shake(s); ns.Sound(res.loser == me and "lose" or "land")
  end
  -- What was bid or called, or what the call showed; then whose bid it is.
  local what, next
  if g.phase == "reveal" and g.state == "play" then
    what = g.caller == me and L.FS_LIAR_CALLED_YOU or L.FS_LIAR_CALLED:format(ns.Short(g.caller))
  elseif show then
    what = res.loser == me and L.FS_LIAR_RESULT_YOU:format(res.k, res.f) or L.FS_LIAR_RESULT:format(res.k, res.f, ns.Short(res.loser))
  elseif b then
    local bid = L.FS_BID:format(b.q, b.f)
    what = b.by == me and L.FS_BID_YOU:format(bid) or L.FS_BIDS:format(ns.Short(b.by), bid)
  end
  if g.state == "play" and g.phase == "bid" and turn then
    if b then next = turnLine(g, "FS_LIAR_YOURS", "FS_THEIR_TURN")
    else next = turnLine(g, "FS_LIAR_OPEN_YOU", "FS_LIAR_OPEN") end
  end
  say(v, what, next)
  -- My bid: the smallest raise first, then as I set it (never more dice than are in play).
  local left = Fs.DiceLeft(g)
  local bk = b and (g.r .. ":" .. b.q .. ":" .. b.f) or ("r" .. g.r)
  if v.bidKey ~= bk then
    v.bidKey = bk
    if not b then FU.bidQ, FU.bidF = 1, 2 elseif b.f < 6 then FU.bidQ, FU.bidF = b.q, b.f + 1 else FU.bidQ, FU.bidF = b.q + 1, 2 end
  end
  FU.bidQ = ns.Clamp(FU.bidQ or 1, 1, math.max(1, left))
  local q, f = FU.bidQ, FU.bidF or 2
  local ok = (not b or q > b.q or (q == b.q and f > b.f)) and q <= left
  v.qty:SetText(tostring(q))
  v.bar:SetShown(playing)
  v.faces:Refresh(); v.faces:SetEnabled(mineTurn)
  usable(v.less, mineTurn and q > 1); usable(v.more, mineTurn and q < left)
  usable(v.bidBtn, mineTurn and ok); usable(v.liar, mineTurn and b ~= nil)
end

---------------------------------------------------------------------------
-- The win
---------------------------------------------------------------------------
function FU:Won(g)
  local me = ns.Me()
  local v = self:View("won", function(v)
    v:SetFrameLevel(self.frame.body:GetFrameLevel() + 20)
    v:EnableMouse(true)
    -- Written on the hide, no box (the owner's pick after the check of 28 Nov 2026: the dark box "does not match the
    -- asset"): the trophy and its sparks, the title in big ink letters, the score and the win in ink under it (on long
    -- light bars, they were "a box per line", the check of 29 Nov 2026).
    v.trophy = v:CreateTexture(nil, "ARTWORK"); v.trophy:SetSize(58, 58); v.trophy:SetPoint("TOP", 0, -4)
    for _, p in ipairs(FU.TROPHY) do if v.trophy:SetTexture(p) then break end end
    v.title = txt(v, 32, INK, "fancy", "CENTER"); v.title:SetPoint("TOP", v.trophy, "BOTTOM", 0, -4)
    v.sub = txt(v, 15, INK, "body", "CENTER"); v.sub:SetPoint("TOP", v.title, "BOTTOM", 0, -6); v.sub:SetWidth(520)
    v.chip = txt(v, 13, AMBER, "body", "CENTER"); v.chip:SetPoint("TOP", v.sub, "BOTTOM", 0, -6)
    v.again = UI.TextButton(v, L.FS_REMATCH, function()
      local cg = FU.won
      FU:HideWon()
      if cg then Fs.cur = nil; Fs:Rematch(cg) end
      FU:Refresh("game")
    end, "primary")
    -- (Other games: the panel folds back into the bar.)
    v.other = UI.TextButton(v, L.FS_OTHER, function() FU:HideWon(); Fs.cur, FU.picked = nil, nil; FU:Refresh("lobby") end)
    -- The Lore quiz's questions with their answers and Read more (3 Dec 2026), on its card; Back comes here again.
    v.qlist = matLink(v, L.FS_Q_ALL, function()
      local cg, qv = FU.won, FU.views.quiz
      FU:HideWon()
      if cg and qv then qv.listing = true; FU:Draw_quiz(cg) end
    end)
    v.qlist:SetPoint("BOTTOM", 0, 32)
  end)
  self.won = g
  FU.Lower(v, "won")
  v:Show()
  v.sub:SetWidth((self.WIDE[g.game] or self.GW) - 20) -- (in its game's panel)
  for k, x in pairs(self.views) do if k ~= "won" then x:Hide() end end -- (written on the hide: the game under it unseen)
  local solo = #g.p == 1
  local ws = g.winners or {}
  if solo then
    v.title:SetText(L.FS_SCORE_ALONE:format(g.score[me] or 0, #g.qs))
  elseif #ws > 1 then -- (Twenty-one's tie: they all win)
    v.title:SetText(L.FS_WIN_MANY:format(nameList(ws)))
  else
    v.title:SetText(not g.winner and L.FS_DRAW or (g.winner == me and L.FS_WIN_YOU or L.FS_WIN:format(ns.Short(g.winner))))
  end
  v.trophy:SetDesaturated(not g.winner and not solo)
  v.sub:SetText(FU.Summary(g))
  local others = {}
  for _, n in ipairs(ws) do if n ~= me then others[#others + 1] = ns.Short(n) end end
  -- (A game with a player from outside the fellowship is not counted, U368: no "+1 win".)
  v.chip:SetText((g.winner and not solo and Fs:Counts(g)) and (has(ws, me) and L.FS_NOTCH_YOU
    or L.FS_NOTCH:format(ns.Quests.NameList(others))) or "")
  local playing = has(g.p, me)
  v.qlist:SetShown(g.game == "quiz")
  v.again:SetShown(playing)
  v.again:ClearAllPoints(); v.other:ClearAllPoints()
  if playing then
    v.again:SetPoint("BOTTOMRIGHT", v, "BOTTOM", -4, 0); v.other:SetPoint("BOTTOMLEFT", v, "BOTTOM", 4, 0)
  else
    v.other:SetPoint("BOTTOM", 0, 0)
  end
  pop(v.trophy, 0.2, 0.45, 0.05, function() FU:Sparks(v.trophy, 26) end)
  pop(v.title, 1.8, 0.35, 0.2)
  -- The winner's plate rises, sparks round it.
  local t = g.winner and not solo and self:TagOf(g.winner)
  if t then
    self:DrawTags()
    play(t, "cheer", { { t = "Translation", d = 0.18, y = 14 }, { t = "Translation", d = 0.25, o = 2, y = -14 } })
    C_Timer.After(0.5, function() FU:Sparks(t, 10) end)
  end
end

-- What the win line says under the title.
function FU.Summary(g)
  if g.game == "dice" then
    local s = {}
    for i, n in ipairs(g.p) do s[i] = who(n) .. " " .. (g.wins[n] or 0) end
    return gname(g) .. " · " .. L.FS_SUB_DICE:format(table.concat(s, " · "))
  elseif g.game == "death" then
    -- ("from 2, 2 rolls" was unclear, the check of 29 Nov 2026.)
    return gname(g) .. " · " .. (#g.hist == 1 and L.FS_SUB_DEATH_1:format(g.s) or L.FS_SUB_DEATH:format(g.s, #g.hist))
  elseif g.game == "rps" then
    local w = g.winner or g.p[1]
    local l = g.p[1] == w and g.p[2] or g.p[1]
    return gname(g) .. " · " .. L.FS_SUB_RPS:format(g.wins[w] or 0, g.wins[l] or 0)
  elseif g.game == "ttt" then
    return gname(g) .. " · " .. (g.winner and L.FS_SUB_TTT or L.FS_SUB_TTT_DRAW)
  elseif g.game == "four" then
    return gname(g) .. " · " .. (g.winner and L.FS_SUB_FOUR or L.FS_SUB_TTT_DRAW)
  elseif g.game == "liar" then
    return gname(g) .. " · " .. L.FS_SUB_LIAR:format(g.r)
  elseif g.game == "race" then
    return gname(g) .. " · " .. L.FS_SUB_RACE:format(g.n)
  elseif g.game == "bj" then
    local s = {}
    for i, n in ipairs(g.p) do
      local t = Fs.Total(g.hands[n])
      s[i] = who(n) .. " " .. (g.out[n] and L.FS_BJ_OUT or (t > 21 and L.FS_BJ_OVER or tostring(t)))
    end
    return gname(g) .. " · " .. table.concat(s, " · ")
  end
  local s = {}
  for i, n in ipairs(g.p) do s[i] = who(n) .. " " .. (g.score[n] or 0) end
  return L.FS_G_QUIZ .. ": " .. (g.zone == "*" and L.FS_Q_GENERAL or g.zone) .. " · " .. table.concat(s, " · ")
end

function FU:HideWon(keep)
  local v = self.views.won
  if v and v:IsShown() and (not keep or self.won ~= keep) then v:Hide(); self.won = nil end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
ns:On("FIRESIDE", function(what, g)
  if what == "ask" and g then FU:Ask(g) end
  -- (An answer given, the time up, or it started or ended: the box goes.)
  if FU.box and FU.box.g and not FU.box.g.mine then FU:CloseBox() end
  if what == "here" and not Fs.here then FU:Leave(); FU:CloseBox() end
  if FU.on then FU:Refresh(what, g) end
  FU:ShowDoor()
end)
ns:RegisterEvent("PLAYER_REGEN_DISABLED", function() FU:ShowDoor() end)
ns:RegisterEvent("PLAYER_REGEN_ENABLED", function() FU:ShowDoor() end)

---------------------------------------------------------------------------
-- The Campfire games button (U366)
---------------------------------------------------------------------------
-- The owner after the check of 30 Nov 2026 14:01: "Should be possible to join after you have declined"; picked "A
-- Campfire games button". While you are at a fire, out of a fight and not in the games: a small dark slip above the
-- chat (the chat's tabs, GeneralDockManager; else low at the left), the fire and "Campfire games"; one click opens them,
-- also after Not now. Its tooltip names who sits there (the tracker's line). Made at the first fire, out of a fight.
function FU:Door()
  if self.door then return self.door end
  if Combat:InCombat() then return nil end
  local b = CreateFrame("Button", nil, UIParent)
  b:SetFrameStrata("MEDIUM")
  b.bg = darken(plateTex(b))
  b.bg:SetAllPoints()
  b.icon = face(b, 20)
  b.icon:SetPoint("LEFT", 5, 0)
  UI.SetIcon(b.icon, "Interface\\Icons\\Spell_Fire_Fire")
  b.text = txt(b, 13, INK, "body"); goldWords(b.text, 13)
  b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
  b.text:SetText(L.FS_DOOR)
  b:SetSize(5 + 20 + 6 + math.ceil(b.text:GetUnboundedStringWidth() or 0) + 12, 28)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 2, -2); hl:SetPoint("BOTTOMRIGHT", -2, 2); hl:SetColorTexture(1, 0.85, 0.5, 0.12)
  local dock = _G.GeneralDockManager
  if type(dock) == "table" and dock.GetTop then b:SetPoint("BOTTOMLEFT", dock, "TOPLEFT", 0, 6)
  else b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 32, 250) end
  b:SetScript("OnClick", function() ns.Sound("choose"); FU:Enter() end)
  UI.Tooltip(b, function() return Fs:Line() end)
  b:Hide()
  self.door = b
  return b
end
function FU:ShowDoor()
  local show = Fs.here and not self.on and not Combat:InCombat() -- (at PLAYER_REGEN_DISABLED the lockdown is not on yet)
  local b = show and self:Door() or self.door
  if b then b:SetShown(show and true or false) end
end
