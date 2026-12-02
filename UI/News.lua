-- What's New (the check of 1 Nov 2026, 14:32; the owner chose it): the layout of the game's own "What's New" built
-- from our art, over the book. The book's parchment in its frame, a gold title, the update's big news as a round
-- picture in the Adventure Guide's gold ring, and two picture cards with dungeons' loading screens. (The game's own
-- splash is painted anew for every patch and shows retail's places, so it is not used.)
-- It shows once after each update (a new N.ID), the first time the book opens with a fellowship, or when one is
-- founded; never over the setup guide or a walkthrough or its offer (it waits for them: the owner, 8 Nov 2026, it
-- covered the tour), never while the self-test, the developer's tour or a check runs. /jtf news shows it again.
local _, ns = ...
local L = ns.L
local UI = ns.UI
local N = {}
ns.News = N

-- This update's news: a new ID shows the screen once more on every account. art: a dungeon's key (its picture).
-- pic (U44): the item's own picture, a file in Media: NewsBig (512 x 512), NewsA and NewsB (1024 x 512), made in the
-- Gemini app from art/prompts/news-art.json and converted by tools/convert-art.ps1 -Only news. Without the file the
-- dungeon's loading screen shows, as before.
N.ID = "3.0" -- (the owner picked the three, 2 Dec 2026)
N.BIG = { art = "smlib", title = "NEWS_BIG_TITLE", text = "NEWS_BIG_TEXT" }
N.CARDS = {
  { art = "rfc", title = "NEWS_A_TITLE", text = "NEWS_A_TEXT" },
  { art = "dal", title = "NEWS_B_TITLE", text = "NEWS_B_TEXT" },
}

local BOX_W, BOX_H = 800, 510
local PIC = 150 -- the round picture
local RING_ATLAS = "adventureguide-ring"
local CARD_W, CARD_H, CARD_GAP = 370, 170, 14

-- An item's picture on tex, w x h: its own (pic, a picture aspect wide to 1 high, cut to fill), else its dungeon's.
-- true when it is its own.
function N.Art(tex, item, w, h, aspect)
  if item.pic and tex:SetTexture(ns.MEDIA .. item.pic) ~= false then
    local a = w / h
    if a > aspect then local v = aspect / a; tex:SetTexCoord(0, 1, (1 - v) / 2, (1 + v) / 2)
    else local u = a / aspect; tex:SetTexCoord((1 - u) / 2, (1 + u) / 2, 0, 1) end
    return true
  end
  ns.SetDungeonArt(tex, item.art, w, h)
  return false
end

-- Not seen on this account yet, and in a fellowship (the news is about fellowships).
function N:Due()
  return ns.db ~= nil and ns.db.newsSeen ~= self.ID and ns.Fellowship:Current() ~= nil
end
-- The self-test, the developer's tour or a check runs (nothing may cover their pictures or start by itself).
function N.Dev()
  return (ns.SelfTest and ns.SelfTest.running) or (ns.Tour and ns.Tour.running) or (ns.Check and ns.Check.running) or false
end
-- Something else comes first: the setup guide, a walkthrough or its offer (Stop, Later and the guide's end ask again),
-- or a box on the book.
function N:Busy()
  local WK = ns.Walkthrough
  return ns.Window.current == "setup" or ns.SetupGuide:Pending() or WK.on or WK.offer ~= nil or (ns.Lives ~= nil and ns.Lives:Showing())
    or self:BoxUp()
end
-- A box laid on the book: an overlay (the share box, Schedule's form) or the book's question. What's New is never at
-- its level with it (the review of 25 Nov 2026 found the two over each other): it waits for the book's next opening.
function N:BoxUp()
  local W = ns.Window
  if W.confirm and W.confirm:IsShown() then return true end
  for key, o in pairs(W.overlays or {}) do if key ~= "news" and o:IsShown() then return true end end
  return false
end
-- A box laid over What's New (an invite nobody answered opens the share box by itself): What's New steps aside, due
-- again.
function N:Yield()
  local o = ns.Window.overlays and ns.Window.overlays.news
  if o and o:IsShown() then
    self.yielding = true; o:Hide(); self.yielding = nil -- (aside, not closed: /jtf news's ask stays)
    if ns.db then ns.db.newsSeen = self.was end
  end
end
-- Due, and nothing first.
-- want: asked for with /jtf news (N:Open), for this session, until it is closed (not by Yield).
function N:Pending() return not self.Dev() and not self:Busy() and (self.want or self:Due()) end

-- What's New exactly as in the live build (the owner after the check of 29 Nov 2026, shot 48: "use the exact frame and
-- style we have in the current live build"; note 48: "Is this really the one used in current live production on
-- github?"): our dialog frame as it ships there (Media\DialogFrame, its parchment light again), the head in gold across
-- the top over a divider, and every word at the live build's size and in its inks, drawn as it drew them (the book's
-- five sizes and its darker inks came after it, for the spell book's darker paper). LIVE_INK: each theme's two inks in
-- the live build (2.1.1).
N.LIVE_INK = { journal = { ink = "3B2410", ink2 = "4E3A20" }, night = { ink = "EEE8DA", ink2 = "A9B1C4" },
  alliance = { ink = "1F2A44", ink2 = "46506A" }, horde = { ink = "3A1612", ink2 = "5C3A2E" } }
N.LIVE_SIZE = { head = 30, sub = 13, bigTitle = 20, bigText = 14, card = 22 }
N.LIVE_PAPER = { 242 / 255, 217 / 255, 182 / 255 } -- (Media\DialogFrame's parchment at its middle)
local LIVE_FONT = { title = "FONT_TITLE", book = "FONT_BOOK", fancy = "FONT_FANCY" }
-- A text as the live build made it (its UI.Text): ink is "ink", "ink2" or a colour; width: it wraps (UI.WrapText).
local function liveText(parent, size, ink, font, justify, width)
  local T = ns.Theme
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFont(T[LIVE_FONT[font] or "FONT_BODY"], size, "")
  if not fs:GetFont() then fs:SetFont(T.FONT_TITLE, size, "") end
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(width ~= nil)
  if width then fs:SetJustifyV("TOP"); fs:SetSpacing(2); fs:SetWidth(width) end
  T:Register(function(t)
    local inks = N.LIVE_INK[t:Key()] or N.LIVE_INK.journal
    fs:SetTextColor(ns.Hex(inks[ink] or ink))
  end)
  return fs
end

-- Made the first time it shows (never during combat), with our parts.
function N:Build()
  local o = ns.Window:Overlay("news", BOX_W, BOX_H)
  if o.big then return o end
  o:HookScript("OnHide", function() if not N.yielding and not o:IsShown() then N.want = nil; N:ShowSoon() end end)
  local box, S = o.box, N.LIVE_SIZE
  -- In the window's middle, not the book's: the veil lies over the whole window, and the page's title no longer peeks
  -- out above it half cut (the check of 29 Nov 2026 19:18, shot 48: "Overview").
  box:ClearAllPoints(); box:SetPoint("CENTER", ns.Window.frame, "CENTER")
  -- (Its words are read against its own light parchment, not the spell book's: Dev/Layout.lua.)
  function box.paperRGB()
    local T, p = ns.Theme, N.LIVE_PAPER
    local t = T.PAPER_TINT[T:Key()] or T.PAPER_TINT.journal
    return p[1] * t[1], p[2] * t[2], p[3] * t[3]
  end
  o.title:SetText("")
  o.close:Hide()
  o.head = liveText(box, S.head, UI.TILE_GOLD, "fancy", "CENTER")
  o.head:SetPoint("TOP", 0, -20); o.head:SetWidth(BOX_W - 40)
  o.head:SetShadowOffset(1, -1); o.head:SetShadowColor(0, 0, 0, 1)
  o.head.layoutAsLive = true -- (gold on the light parchment with its black shadow, as live: Dev/Layout.lua)
  o.div = UI.Divider(box)
  o.div:SetPoint("TOPLEFT", 40, -78); o.div:SetPoint("TOPRIGHT", -40, -78)
  o.sub = liveText(box, S.sub, "ink2", "book", "CENTER")
  o.sub:SetPoint("TOP", o.head, "BOTTOM", 0, -4)
  -- Left: the big news. The picture round in the gold ring (at the ring's own size its hole is 58 for 94), or
  -- a gold disc round it where the client has no ring.
  local left = CreateFrame("Frame", nil, box)
  left:SetPoint("TOPLEFT", 24, -96); left:SetSize(BOX_W - 24 - CARD_W - 24 - 30, BOX_H - 96 - 56)
  local lw = left:GetWidth()
  o.disc = UI.Round(left, "BORDER", PIC + 8)
  o.disc:SetPoint("TOP", 0, -46)
  ns.Theme:Fill(o.disc, "gold", 0.9)
  o.pic = UI.Round(left, "ARTWORK", PIC)
  o.pic:SetPoint("CENTER", o.disc)
  local ok = C_Texture ~= nil and C_Texture.GetAtlasInfo ~= nil and C_Texture.GetAtlasInfo(RING_ATLAS) ~= nil
  if ok then
    o.ring = left:CreateTexture(nil, "OVERLAY")
    o.ring:SetAtlas(RING_ATLAS)
    o.ring:SetSize(math.floor(PIC * 94 / 58), math.floor(PIC * 95 / 58))
    o.ring:SetPoint("CENTER", o.disc)
    o.disc:Hide()
  end
  o.bigTitle = liveText(left, S.bigTitle, "ink", "title", "CENTER", lw)
  o.bigTitle:SetPoint("TOP", o.disc, "BOTTOM", 0, -48)
  o.bigText = liveText(left, S.bigText, "ink", "book", "CENTER", lw - 10)
  o.bigText:SetPoint("TOP", o.bigTitle, "BOTTOM", 0, -8)
  o.big = left
  -- Right: two picture cards (their titles at the live build's size, not the scale's).
  o.cards = {}
  for i, c in ipairs(self.CARDS) do
    local card = UI.PictureTile(box, CARD_W, CARD_H, function(tex, w, h) N.Art(tex, c, w, h, 2) end)
    card:SetPoint("TOPRIGHT", -24, -96 - (i - 1) * (CARD_H + CARD_GAP))
    card:EnableMouse(false)
    card.title:SetFont(ns.Theme.FONT_FANCY, S.card, "")
    if not card.title:GetFont() then card.title:SetFont(ns.Theme.FONT_TITLE, S.card, "") end
    card.title.scaled = nil -- (the live build's size: Dev/Layout.lua holds only our scaled texts to the scale)
    o.cards[i] = card
  end
  o.ok = UI.TextButton(box, L.CONTINUE, function() o:Hide() end, "primary", 14)
  o.ok:SetPoint("BOTTOM", 0, 18)
  return o
end

-- Shows it now (marks it seen). False when the book is not made yet or during combat.
function N:Show()
  local W = ns.Window
  if not W.frame or ns.Combat:InCombat() then return false end
  local o = self:Build()
  o.head:SetText(L.NEWS_TITLE)
  o.sub:SetText(L.NEWS_SUB)
  N.Art(o.pic, self.BIG, PIC, PIC, 1)
  o.bigTitle:SetText(L[self.BIG.title])
  o.bigText:SetText(L[self.BIG.text])
  for i, c in ipairs(self.CARDS) do o.cards[i]:Set(L[c.title], L[c.text]) end
  -- Alone over the book: a box left up steps aside (/jtf news asked for it; a question hidden so is not answered).
  if W.confirm then W.confirm:Hide() end
  for key, b in pairs(W.overlays or {}) do if key ~= "news" then b:Hide() end end
  if ns.db and not o:IsShown() then self.was = ns.db.newsSeen end -- (shown twice: what it puts back stays the first's)
  o:Show()
  if ns.db then ns.db.newsSeen = self.ID end
  return true
end

-- /jtf news: opens the book and shows it, seen or not. In combat it waits until combat ends, as the toasts do
-- (the book closed meanwhile: at its next opening).
function N:Open()
  local W = ns.Window
  local fight = ns.Combat:InCombat() -- (read now: a book made after the fight runs what follows then)
  W:WhenBuilt(function()
    W:Open()
    N.want = true
    if not (fight or ns.Combat:InCombat()) then return N:Show() end
    -- (In a fight it comes once the fight is over and nothing is up on the book: a box, a tour or its offer then goes
    -- first, none put aside unanswered, and What's New comes when it ends (Pending reads want); closed meanwhile, at
    -- the book's next opening; the review of 25 Nov 2026.)
    ns.Combat:AfterCombat(function() if W:IsOpen() and N.want and not N:Busy() then N:Show() end end)
  end)
end

-- When it is due: the book opened, or a fellowship was founded. Then, once, the book's offer to go back to the frame.
function N:ShowIfDue()
  if not self:Pending() then
    if self:OfferDue() and not ns.Combat:InCombat() then return self:ShowOffer() end
    return false
  end
  if ns.Combat:InCombat() then -- (it comes when the fight ends; the review of 25 Nov 2026)
    ns.Combat:AfterCombat(function() if ns.Window:IsOpen() then self:ShowIfDue() end end)
    return false
  end
  return self:Show()
end
-- A frame later, once the page and any box its caller lays on the book are drawn (Schedule's form, the share box).
function N:ShowSoon()
  C_Timer.After(0, function() if ns.Window:IsOpen() then self:ShowIfDue() end end)
end

---------------------------------------------------------------------------
-- Since you were away: the herald's scroll (the owner after the check of 29 Nov 2026 19:18, note 49: "Come up with a
-- new concept. This is just depressing to look at"; picked "A heralds scroll. But do the implementation that this pops
-- up when you login without needing to open the addon"). It replaced the letter over the book (26-29 Nov 2026).
-- At login, when you were away AWAY_MIN or more since you last looked and there is news (once for each time you
-- looked), once the others' news has come in, a rolled parchment unrolls on the screen by itself, the book left shut:
-- wooden rods with gold knobs at its top and foot, the fellowship's crest on the top rod, its name as the
-- proclamation's title, how long you were away, then what changed (Fellowship/Since.lua) in short parts, each only with
-- a line, each line a dot, its start in bold and the rest fainter; news that comes in while it is up joins it. Open
-- the book (the Overview) and Close; Esc closes it too. Never in a fight or an instance: it waits until you are out of
-- both, and one up when a fight starts or you enter an instance goes and comes back after. Not for the tour's sample,
-- not during the self-test, the tour or a check. The client has no rolled scroll, so it is made of the art there is:
-- the game's parchment between the rods (ns.SetPaper), the book's page-edge wood (Media\BookEdges) for the rods and the
-- crest's gold ring (Media\MedallionRing) on their knobs. Under the game's popups (HIGH, below DIALOG).
---------------------------------------------------------------------------
N.PARTS = { { "journey", "CH_TAB_LOG" }, { "heroes", "NAV_HEROES" }, { "dungeons", "NAV_DUNGEONS" }, { "gatherings", "NAV_GATHERINGS" } }
-- Away this long since you last looked before it pops up; shorter, Since last time on the Overview tells it.
N.AWAY_MIN = 8 * 3600
-- Its measures: w wide; rod the rods' height, reaching out past the paper each side, knob their gold ends; crest the
-- medallion on the top rod; pad the words' margin; top and foot the paper over and under the news; least its least
-- paper; room the share of the screen's height it takes at most (longer, it scrolls); dur the unrolling's seconds.
N.SCROLL = { w = 540, rod = 26, out = 30, knob = 34, crest = 64, pad = 48, top = 122, foot = 70, least = 200, room = 0.8, dur = 0.5 }
-- Its inks, the same in every theme (the game's parchment is light in all of them): the words, a line's fainter rest,
-- the red of its title and heads; and the paper they are read on (Dev/Layout.lua: layoutGround).
N.INK = { ink = "3B2410", faint = "5A4630", red = "7A1E12", paper = { 0.86, 0.76, 0.58 } }
-- The red wax of the seal on the Chronicle's moments (UI/Toast.lua; the letter's seal until the scroll replaced it).
N.LETTER = { wax = { 0.62, 0.1, 0.08 } }
-- A line's start in bold: the game's fonts have no bold face, so it is drawn again this far to the right (a stroke of
-- the book's font at 14 is about 1.2 wide: about two thirds heavier, at any size of the book).
local BOLD = 0.8
N.PART_SIZE = 15 -- (the type scale's part heads, UI.SCALE)

-- A text in one of the scroll's inks (not the theme's: Night's light ink is lost on parchment), at a size of the scale.
local function ink(parent, size, color, font, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  local T = ns.Theme
  fs:SetFont(T[({ fancy = "FONT_FANCY", book = "FONT_BOOK", title = "FONT_TITLE" })[font] or "FONT_BODY"], size, "")
  if not fs:GetFont() then fs:SetFont(T.FONT_TITLE, size, "") end
  fs.scaled = true -- (Dev/Layout.lua holds it to the scale)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  fs:SetTextColor(ns.Hex(N.INK[color]))
  if T.FONT_TITLE:find("_CYR", 1, true) then UI.NoDots(fs) end
  return fs
end

-- A rod: the book's page-edge wood (a brown bar without it), lit along its top and dark along its foot so it reads
-- round, a gold band at each end and a gold knob in the crest's ring past them; a soft shadow on the paper under it
-- (below: under the top rod, above: over the foot's).
local function rod(o, below)
  local S = N.SCROLL
  local r = CreateFrame("Frame", nil, o)
  r:SetSize(S.w + 2 * S.out, S.rod)
  local wood = r:CreateTexture(nil, "ARTWORK")
  wood:SetPoint("TOPLEFT", S.knob / 2, 0); wood:SetPoint("BOTTOMRIGHT", -S.knob / 2, 0)
  if wood:SetTexture(ns.MEDIA .. "BookEdges") ~= false then wood:SetTexCoord(0, 1, 0.12, 0.88)
  else wood:SetColorTexture(0.42, 0.26, 0.12, 1) end
  local lit = r:CreateTexture(nil, "ARTWORK", nil, 2)
  lit:SetPoint("TOPLEFT", wood); lit:SetPoint("TOPRIGHT", wood); lit:SetHeight(S.rod * 0.45)
  UI.SetGradient(lit, "VERTICAL", { 1, 0.9, 0.66, 0 }, { 1, 0.9, 0.66, 0.35 })
  local dark = r:CreateTexture(nil, "ARTWORK", nil, 2)
  dark:SetPoint("BOTTOMLEFT", wood); dark:SetPoint("BOTTOMRIGHT", wood); dark:SetHeight(S.rod * 0.55)
  UI.SetGradient(dark, "VERTICAL", { 0, 0, 0, 0.6 }, { 0, 0, 0, 0 })
  local shadow = r:CreateTexture(nil, "BACKGROUND")
  shadow:SetPoint(below and "TOPLEFT" or "BOTTOMLEFT", wood, below and "BOTTOMLEFT" or "TOPLEFT", S.out - S.knob / 2, 0)
  shadow:SetPoint(below and "TOPRIGHT" or "BOTTOMRIGHT", wood, below and "BOTTOMRIGHT" or "TOPRIGHT", S.knob / 2 - S.out, 0)
  shadow:SetHeight(10)
  if below then UI.SetGradient(shadow, "VERTICAL", { 0, 0, 0, 0 }, { 0, 0, 0, 0.35 })
  else UI.SetGradient(shadow, "VERTICAL", { 0, 0, 0, 0.3 }, { 0, 0, 0, 0 }) end
  r.knobs = {}
  for i, side in ipairs({ "LEFT", "RIGHT" }) do
    local band = r:CreateTexture(nil, "ARTWORK", nil, 3)
    band:SetSize(5, S.rod); band:SetPoint(side, wood, side, (i == 1 and 1 or -1) * 3, 0)
    UI.SetGradient(band, "VERTICAL", { 0.55, 0.38, 0.12, 1 }, { 0.98, 0.84, 0.48, 1 })
    local knob = UI.Round(r, "OVERLAY", S.knob - 8)
    knob:SetPoint("CENTER", r, side, (i == 1 and 1 or -1) * S.knob / 2, 0)
    UI.SetGradient(knob, "VERTICAL", { 0.5, 0.33, 0.08, 1 }, { 1, 0.86, 0.45, 1 })
    local ring = r:CreateTexture(nil, "OVERLAY", nil, 2)
    ring:SetSize(S.knob, S.knob); ring:SetPoint("CENTER", knob)
    ring:SetShown(ring:SetTexture(ns.MEDIA .. "MedallionRing") ~= false)
    r.knobs[i] = knob
  end
  r.wood = wood
  return r
end

-- A part's head on the scroll: the book's section head (its words over a gold rule) with its words in the scroll's
-- red, in the title's fancy face; read back as its words.
local function partHead(into, width)
  local h = UI.SectionHeader(into, width)
  h.text:Hide()
  h.text = ink(h, N.PART_SIZE, "red", "fancy")
  h.text:SetPoint("LEFT", 0, 2)
  function h:GetText() return self.text:GetText() end
  return h
end

-- Made the first time it shows (never in a fight). N.scroll: the frame; .rodTop and .rodFoot, .roll (the paper that
-- unrolls, its words on .sheet), .crest, .head (the fellowship's name), .sub (how long), .list, .parts, .rows, .more,
-- .open and .ok.
function N:BuildAway()
  if self.scroll then return self.scroll end
  local S = N.SCROLL
  local textW = S.w - 2 * S.pad
  local o = CreateFrame("Frame", nil, UIParent)
  o:SetFrameStrata("HIGH")
  o:SetToplevel(true)
  o:SetSize(S.w, S.least + S.rod)
  o:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  o:EnableMouse(true)
  o:Hide()
  o.layoutGround = N.INK.paper
  -- Esc closes it; every other key goes on to the game. (Not in a fight: the game forbids SetPropagateKeyboardInput
  -- there, and a fight sends it away, N:Hold.)
  o:EnableKeyboard(true)
  o:SetPropagateKeyboardInput(true)
  o:SetScript("OnKeyDown", function(fr, key)
    local esc = key == "ESCAPE"
    if not InCombatLockdown() then fr:SetPropagateKeyboardInput(not esc) end
    if esc then N:CloseAway() end
  end)
  -- The paper between the rods, from the top rod's middle down; it unrolls (N:Unroll) over its words, which lie on a
  -- sheet of its full height.
  o.roll = CreateFrame("Frame", nil, o)
  o.roll:SetPoint("TOPLEFT", 0, -S.rod / 2); o.roll:SetPoint("TOPRIGHT", 0, -S.rod / 2)
  o.roll:SetHeight(S.least)
  o.roll:SetClipsChildren(true)
  local sheet = CreateFrame("Frame", nil, o.roll)
  sheet:SetPoint("TOPLEFT"); sheet:SetPoint("TOPRIGHT")
  sheet:SetHeight(S.least)
  o.sheet = sheet
  o.paper = sheet:CreateTexture(nil, "BACKGROUND")
  o.paper:SetAllPoints()
  if not ns.SetPaper(o.paper) then o.paper:SetColorTexture(N.INK.paper[1], N.INK.paper[2], N.INK.paper[3], 1) end
  -- Its sides a little darker, where the parchment curls.
  for i, side in ipairs({ "LEFT", "RIGHT" }) do
    local curl = sheet:CreateTexture(nil, "BORDER")
    curl:SetPoint("TOP" .. side); curl:SetPoint("BOTTOM" .. side); curl:SetWidth(16)
    local deep, clear = { 0.35, 0.22, 0.1, 0.4 }, { 0.35, 0.22, 0.1, 0 }
    UI.SetGradient(curl, "HORIZONTAL", i == 1 and deep or clear, i == 1 and clear or deep)
  end
  o.rodTop = rod(o, true)
  o.rodTop:SetPoint("TOP", o, "TOP")
  o.rodFoot = rod(o, false)
  o.rodFoot:SetPoint("CENTER", o.roll, "BOTTOM")
  for _, r in ipairs({ o.rodTop, o.rodFoot }) do r:SetFrameLevel(o.roll:GetFrameLevel() + 4) end
  -- The fellowship's crest on the top rod, as a herald's banner.
  o.crest = UI.Crest(o, S.crest, S.crest)
  o.crest:SetPoint("CENTER", o.rodTop, "CENTER")
  o.crest:SetFrameLevel(o.rodTop:GetFrameLevel() + 2)
  o.crest:EnableMouse(false)
  -- The proclamation: the fellowship's name in red, how long you were away under it, a gold rule.
  o.head = ink(sheet, 28, "red", "fancy", "CENTER")
  o.head:SetPoint("TOP", 0, -(S.crest / 2 + 8)); o.head:SetWidth(textW + 20)
  o.head.fits = true -- (a long name smaller until it fits: N:ShowAway)
  o.sub = ink(sheet, 15, "ink", "fancy", "CENTER")
  o.sub:SetPoint("TOP", o.head, "BOTTOM", 0, -4); o.sub:SetWidth(textW)
  -- (A gold rule fading out to each side from a gold diamond in its middle.)
  local ruleY, gold, clear = -(S.top - 12), { 0.72, 0.55, 0.24, 1 }, { 0.72, 0.55, 0.24, 0 }
  for i = 1, 2 do
    local r = sheet:CreateTexture(nil, "ARTWORK")
    r:SetHeight(1)
    r:SetPoint("TOPLEFT", sheet, i == 1 and "TOPLEFT" or "TOP", i == 1 and S.pad or 6, ruleY)
    r:SetPoint("TOPRIGHT", sheet, i == 1 and "TOP" or "TOPRIGHT", i == 1 and -6 or -S.pad, ruleY)
    UI.SetGradient(r, "HORIZONTAL", i == 1 and clear or gold, i == 1 and gold or clear)
  end
  o.gem = sheet:CreateTexture(nil, "ARTWORK", nil, 2)
  o.gem:SetSize(6, 6); o.gem:SetPoint("CENTER", sheet, "TOP", 0, ruleY - 0.5); o.gem:SetRotation(math.rad(45))
  o.gem:SetColorTexture(gold[1], gold[2], gold[3], 1)
  -- The news.
  o.list = UI.Scroll(sheet)
  o.list:SetPoint("TOPLEFT", S.pad, -S.top); o.list:SetPoint("BOTTOMRIGHT", -S.pad, S.foot)
  -- (Its "More below" in the scroll's faint ink too: the theme's, Night's light ink, is lost on parchment.)
  o.list.more:Hide()
  o.list.more = ink(o.list, 13, "faint", "body", "CENTER")
  o.list.more:SetPoint("BOTTOMLEFT"); o.list.more:SetPoint("BOTTOMRIGHT"); o.list.more:SetHeight(UI.MORE_H)
  o.list.more:Hide()
  local into = o.list.child
  o.parts = UI.Pool(function() return partHead(into, textW) end)
  o.rows = UI.Pool(function()
    local r = CreateFrame("Frame", nil, into)
    r.dot = UI.Round(r, "ARTWORK", 6)
    r.dot:SetColorTexture(ns.Hex(N.INK.red))
    r.dot:SetPoint("TOPLEFT", 2, -5)
    r.text = ink(r, 15, "ink", "book")
    r.text:SetWordWrap(true); r.text:SetJustifyV("TOP"); r.text:SetSpacing(2); r.text:SetWidth(textW - 16)
    r.text:SetPoint("TOPLEFT", 16, 0)
    -- (Its start again over it, for bold: the layout check passes over this twin, Dev/Layout.lua.)
    r.bold = ink(r, 15, "ink", "book")
    r.bold:SetPoint("TOPLEFT", r.text, "TOPLEFT", BOLD, 0)
    r.bold.layoutTwin = true
    return r
  end)
  o.more = ink(into, 13, "faint", "book")
  -- At its foot: Open the book and Close, side by side in its middle.
  o.open = UI.TextButton(sheet, L.GV_OPEN_BOOK, function() N:OpenBook() end, "plain", 15)
  o.open:SetPoint("BOTTOMRIGHT", sheet, "BOTTOM", -6, S.rod / 2 + 14)
  o.ok = UI.TextButton(sheet, L.CLOSE, function() N:CloseAway() end, "plain", 15)
  o.ok:SetPoint("BOTTOMLEFT", sheet, "BOTTOM", 6, S.rod / 2 + 14)
  self.scroll = o
  return o
end

-- As tall as its news, between its least paper and room's share of the screen; longer, it scrolls.
function N:FitAway(o)
  local S = N.SCROLL
  local most = math.max(S.least, (UIParent:GetHeight() or 0) * S.room - S.rod)
  local h = math.min(most, math.max(S.least, S.top + o.list.contentHeight + S.foot))
  o.sheet:SetHeight(h)
  o:SetHeight(h + S.rod)
  if not o.unrolling then o.roll:SetHeight(h) end
end

-- Its words, from what changed: each part with a line, in PARTS' order, a line under the part's head; past the
-- Chronicle's newest eight, how many more wait in the book. Returns how many lines it shows.
function N:FillAway(o, d)
  local lines, stack = ns.Since:Lines(d), UI.Stack(o.list.child)
  local faint, np, nr = N.INK.faint, 0, 0
  for _, part in ipairs(self.PARTS) do
    local mine = {}
    for _, x in ipairs(lines) do if x.part == part[1] then mine[#mine + 1] = x end end
    if #mine > 0 then
      np = np + 1
      -- (One more than it has in a fight, refilled: none, and it is filled again after it, UI.Pool.)
      local head = o.parts:Get(np)
      if head then
        head:SetText(L[part[2]])
        if np > 1 then stack:Skip(12) end
        stack:Place(head, head:GetHeight(), 6)
      end
      for _, x in ipairs(mine) do
        nr = nr + 1
        local r = o.rows:Get(nr)
        if r then
          r.text:SetText(x.lead and ("%s |cff%s%s|r"):format(x.lead, faint, x.rest) or x[2])
          r.bold:SetText(x.lead or "")
          local h = math.max(16, r.text:GetStringHeight())
          r:SetSize(N.SCROLL.w - 2 * N.SCROLL.pad, h)
          stack:Place(r, h, 6)
        end
      end
    end
  end
  o.parts:HideFrom(np + 1); o.rows:HideFrom(nr + 1)
  o.more:SetShown(d.more > 0)
  if d.more > 0 then
    o.more:SetText(L.SINCE_MORE_BOOK:format(d.more))
    stack:Skip(4)
    stack:Place(o.more, 16, 0, 16)
  end
  o.list:SetContentHeight(stack.y, true)
  self:FitAway(o)
  return nr
end

-- Unrolls it from the top rod down (at once with Reduce effects, during /jtf check and the self-test, or done = true).
function N:Unroll(o, done)
  local S = N.SCROLL
  local full = o.sheet:GetHeight()
  if done or (ns.Book and ns.Book:Still()) or self.Dev() then
    o.unrolling = nil
    o:SetScript("OnUpdate", nil)
    o.roll:SetHeight(full)
    return
  end
  local t = 0
  o.unrolling = true
  o.roll:SetHeight(1)
  o:SetScript("OnUpdate", function(fr, elapsed)
    t = t + elapsed
    local k = math.min(1, t / S.dur)
    fr.roll:SetHeight(math.max(1, fr.sheet:GetHeight() * (1 - (1 - k) ^ 3)))
    if k >= 1 then N:Unroll(fr, true) end
  end)
end

-- Shows it now, the news since the snapshot, and marks it seen (once per snapshot). False with nothing new, or in a
-- fight (it is made then). The book stays as it is.
function N:ShowAway()
  local f, snap = ns.Fellowship:Current(), ns.char and ns.char.since
  if ns.Combat:InCombat() then return false end
  self.pending, self.back = nil, nil
  local d = f and ns.Since:Digest(f)
  if not d then return false end
  ns.char.sinceNoted = snap.t
  local o = self:BuildAway()
  -- How long: the snapshot's time is this PC's clock (Since:Snapshot), as is time().
  o.sub:SetText(L.SINCE_AWAY:format(ns.TimeLeft(time() - snap.t)))
  o.crest:Set(f.color, f.emblem)
  o.head:SetText(f.name)
  -- (A long name a size of the scale smaller until it fits on its one line.)
  for _, size in ipairs({ 28, 20, 15 }) do
    o.head:SetFont(ns.Theme.FONT_FANCY, size, "")
    if o.head:GetUnboundedStringWidth() <= N.SCROLL.w - 2 * N.SCROLL.pad + 20 then break end
  end
  self:FillAway(o, d)
  o.list:ToTop()
  if not InCombatLockdown() then o:SetPropagateKeyboardInput(true) end
  o:Show()
  self:Unroll(o)
  ns.Sound("page")
  ns.Since:Shown(f)
  return true
end

-- News that comes in while it is up joins it (the book's W:Refresh, and the others' messages, N.RefillSoon), so it
-- shows what came in.
function N:Refill()
  local o = self.scroll
  local d = o and o:IsShown() and ns.Since:Digest(ns.Fellowship:Current())
  if d then self:FillAway(o, d) end
end
function N:RefillSoon()
  if self.refilling or not (self.scroll and self.scroll:IsShown()) then return end
  self.refilling = true
  C_Timer.After(1, function() N.refilling = nil; N:Refill() end)
end

function N:CloseAway()
  self.back = nil
  if self.scroll then self.scroll:Hide() end
end

-- Open the book: the scroll goes, the book opens on the Overview (where Since last time keeps the news).
function N:OpenBook()
  self:CloseAway()
  ns.Window:Open("overview")
end

-- Out of a fight and an instance: where it may show.
function N.Free() return not ns.Combat:InCombat() and not IsInInstance() end

-- At login, with news, once per snapshot, when you were away AWAY_MIN or more: the scroll, now or once you are out of
-- a fight and an instance (N.pending). Not for the tour's sample, not during the self-test, the tour or a check.
function N:Away()
  local f, snap = ns.Fellowship:Current(), ns.char and ns.char.since
  self.pending = nil
  if self.Dev() or not f or f.sample or type(snap) ~= "table" or ns.char.sinceNoted == snap.t
    -- (snap.t and time(): both this PC's clock, Since:Snapshot.)
    or time() - (tonumber(snap.t) or time()) < self.AWAY_MIN or not ns.Since:Digest(f) then
    return false
  end
  self:AwayDone()
  if not self.Free() then self.pending = true return false end
  return self:ShowAway()
end

-- A fight starts or you enter an instance: one up goes, and comes back after (N.back).
function N:Hold()
  if self.scroll and self.scroll:IsShown() then self.scroll:Hide(); self.back = true end
end
-- Out of both: one sent away comes back, one waiting comes.
function N:Resume()
  if not self.Free() then return self:Hold() end
  if self.back and self.scroll then
    self.back = nil
    if not InCombatLockdown() then self.scroll:SetPropagateKeyboardInput(true) end
    self.scroll:Show()
    self:Refill()
  elseif self.pending then
    self:Away()
  end
end
ns:On("COMBAT", function(inCombat) if inCombat then N:Hold() else N:Resume() end end)

-- At login the others' news (their levels, the fellowship's copy with its Chronicle) comes in their answers to its
-- hello (Hr:Hello, 5 s after login), a long copy in parts: it comes QUIET seconds after the last message with news and
-- none partway in, FIRST seconds after login at the earliest (news in the first seconds too, a member's level). With
-- nothing new yet (all of it may be on the others' copies) it tries again after the next news, until LIMIT after login
-- (the review of 26 Nov 2026: it came at 6 s, once, before any of it; then at 4 s, after a member's level at 1 s).
N.FIRST, N.QUIET, N.LIMIT = 8, 3, 60
function N:AwaySoon(sec)
  local now = GetTime()
  if not self.waitEnd or now > self.waitEnd then return end
  if self.timer then self.timer:Cancel() end
  self.timer = C_Timer.NewTimer(math.min(math.max(sec, self.firstAt - now), self.waitEnd - now), function()
    self.timer = nil
    self:AwayCheck()
  end)
end
-- The wait's turn: a part still coming in holds it QUIET seconds more; else the scroll, where there is news.
function N:AwayCheck()
  for _, b in pairs(ns.Comm.buffers) do
    if GetTime() - b.time < self.QUIET and GetTime() < self.waitEnd then return self:AwaySoon(self.QUIET) end
  end
  self:Away()
end
-- The login's wait ends: the scroll was asked for, or the book closed (once per login: the review of 26 Nov 2026).
function N:AwayDone()
  self.waitEnd = nil
  if self.timer then self.timer:Cancel(); self.timer = nil end
end
-- The book closed (W's OnHide, and the logout): the login's wait ends; the book's Overview has told the news.
function N:Closed() self:AwayDone() end
local function heard()
  if ns.Comm.receiving then N:AwaySoon(N.QUIET) end
  N:RefillSoon()
end
ns:On("HEROES", heard)
ns:On("FELLOWSHIP", heard)
-- A login, not a /reload or a loading screen, in a fellowship: one founded or joined later has nothing to catch up on.
-- Every loading screen: into an instance it goes, out of one it comes (N.Resume).
ns:RegisterEvent("PLAYER_ENTERING_WORLD", function(_, login)
  if login and ns.Fellowship:Current() then
    N.waitEnd, N.firstAt = GetTime() + N.LIMIT, GetTime() + N.FIRST
    N:AwaySoon(N.FIRST)
  end
  N:Resume()
end)

-- The loose page on overlay o, w wide (W:Overlay lays it on the box itself for these: the words' margins are laid for
-- that), its band h high from top down, inside the page's torn edges by -reach (W.TitleBand), and the title on it in the
-- fancy font in the game's gold (the book's offer). Without the page's picture, our dialog frame and the title in ink.
-- AWAY_X: its words' margin.
local AWAY_X = 48
local function loose(o, w, h, top, reach)
  local box = o.box
  o.title:SetText("")
  o.close:Hide()
  box.layoutCover = true -- (the page hides the book under it: Dev/Layout.lua)
  local p = box.framePieces or {}
  o.page, o.shadow = p[22], p.shadow
  o.band = box.loose and ns.Window.TitleBand(box, h, top, reach) or nil
  o.head = UI.Text(box, 20, o.band and "titleGold" or "ink", "fancy", "CENTER")
  o.head:SetWidth(w - 2 * AWAY_X + 20)
  if o.band then
    o.head:SetShadowOffset(1, -1); o.head:SetShadowColor(0, 0, 0, 1)
    o:HookScript("OnShow", function() o.band:Paint() end)
  end
end

---------------------------------------------------------------------------
-- The book's new look (the owner, 28 Nov 2026: "make the book frame the default ... add a frame for already existing
-- players where they easily can switch back if they don't like the new UI"; picked "A page over the book", "Once, then
-- Settings"): who played before is moved to Window: Book once (Core/Settings.lua), and at the book's next opening, after
-- What's New, a loose page says so, with Keep the book and Back to the frame and where to
-- change it later. Shown once per account (the settings are the account's): closed without a choice, the book stays.
---------------------------------------------------------------------------
N.OFFER_W, N.OFFER_H, N.OFFER_FRONT, N.OFFER_BAND = 320, 480, 124, { h = 48, top = 14, reach = -16 }
function N:OfferDue()
  local S = ns.Settings
  return S.data ~= nil and S.data.bookOffer == "due" and S:Get("window") == "book" and not self.Dev() and not self:Busy()
end

function N:BuildOffer()
  local o = ns.Window:Overlay("bookoffer", self.OFFER_W, self.OFFER_H, true)
  if o.keep then return o end
  local box, w = o.box, self.OFFER_W
  local band = self.OFFER_BAND
  loose(o, w, band.h, band.top, band.reach)
  -- (Better, the owner after seeing it: "This looks okay. But can be better": the title on one line, the closed book
  -- itself on the page with your banner, the words centred under it. The title on the boxes' band since the check of
  -- 29 Nov 2026, notes 49 and 154.)
  if o.band then o.head:SetPoint("CENTER", o.band.ground, "CENTER") else o.head:SetPoint("TOP", 0, -36) end
  o.head:SetText(L.BOOK_NEW_TITLE)
  o.head:SetFont(ns.Theme.FONT_FANCY, 20, "")
  o.front = ns.Book:Front(box, self.OFFER_FRONT, 9)
  o.front:SetPoint("TOP", 0, -(band.top + band.h + 18))
  o.front:SetFrameLevel(box:GetFrameLevel() + 2)
  o.text = UI.WrapText(box, 13, "ink", w - 2 * AWAY_X, "book")
  o.text:SetJustifyH("CENTER")
  o.text:SetPoint("TOP", o.front, "BOTTOM", 0, -14)
  o.text:SetText(L.BOOK_NEW_TEXT)
  o.where = UI.WrapText(box, 12, "ink2", w - 2 * AWAY_X, "book")
  o.where:SetJustifyH("CENTER")
  o.where:SetPoint("TOP", o.text, "BOTTOM", 0, -10)
  o.where:SetText(L.BOOK_NEW_WHERE)
  -- Under the words, one width (the check of 29 Nov 2026: at the type scale's sizes the words ran under Keep the book).
  o.keep = UI.TextButton(box, L.BOOK_KEEP, function() o:Hide() end, "primary", 15)
  o.keep:SetWidth(w - 2 * AWAY_X)
  o.keep:SetPoint("TOP", o.where, "BOTTOM", 0, -18)
  o.back = UI.TextButton(box, L.BOOK_BACK, function() o:Hide(); ns.Settings:Set("window", "frame") end, "plain", 13)
  o.back:SetWidth(w - 2 * AWAY_X)
  o.back:SetPoint("TOP", o.keep, "BOTTOM", 0, -8)
  return o
end

-- Shows it over the open book, once: seen as it shows. False when not due or in combat.
function N:ShowOffer()
  if not self:OfferDue() or not ns.Window.frame or ns.Combat:InCombat() then return false end
  local o = self:BuildOffer()
  local f = ns.Fellowship:Current()
  o.front:Paint(f and f.color, f and f.emblem, f and f.name or L.ADDON_NAME, nil)
  ns.Settings.data.bookOffer = "seen"
  o:Show()
  return true
end
