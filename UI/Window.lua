-- The book: leather frame with gold trim, header, sidebar, two parchment pages and side panels.
-- Built in mockup pixels (the mockup's 1140 × 730, widened to 1280 on 27 Oct 2026 for longer lines and less
-- scrolling) and scaled as a whole.
-- Drag, saved position, scale and the open animation are adapted from GuildHall_Core/UI/Frame.lua.
local _, ns = ...
local L = ns.L
local UI, Theme, Pages, Combat = ns.UI, ns.Theme, ns.Pages, ns.Combat
local W = { page = "overview", startView = "welcome", panels = {}, panelDefs = {}, pageFrames = {}, navItems = {}, navGroups = {} }
ns.Window = W

local WIDTH, HEIGHT, HEADER = 1280, 730, 96
-- The window's gold and leather frame (Media\WindowFrame): corner size, and how far it reaches in. Its leather is
-- the outer 15/40 of a piece (18 of 48): 16 outside the window and 2 over its edge, so frame and window meet with
-- no gap; the rest reaching in is transparent, except the gold corners over the window's corners.
local FRAME_CORNER, FRAME_IN = 48, 32
-- What hangs outside the window and stays on the screen with it (window units, also its clamp insets): the logo on
-- the left and at the top, the frame's leather on the right and at the bottom.
local OUT_L, OUT_T, OUT_R, OUT_B = 64, 54, FRAME_CORNER - FRAME_IN, FRAME_CORNER - FRAME_IN
-- The logo's size, and in full screen (where it sits inside the header) its size and how far the header's crest,
-- name and chip move right to make room for it.
local LOGO, LOGO_FULL, HEAD_SHIFT = 156, 118, 48
-- A sidebar entry's height: 46, or less when more entries are shown than fit (12 with Dungeons, Raids, the tournament
-- and Admin were 42, U157; 11 at most since Manage went, U202, and 12 again with Crafting, U276). NAV_SPACE is the sidebar's height, GROUP_H what a group label takes with its gap.
local NAV_ROW, NAV_SPACE, GROUP_H = 46, 600, 26
local NAV_IDS = { "overview", "chapter", "dungeons", "raids", "quests", "chronicle", "heroes", "crafting", "gatherings", "tourney", "admin",
  "rules", "history", "welcome" }
W.WIDTH, W.HEIGHT, W.HEADER = WIDTH, HEIGHT, HEADER
-- Width for content on one page: with the sidebar (pages of a fellowship) and without (start pages). Half the book
-- area (window, minus frame and sidebar) minus the page's edges and margins: 414 and 497 at the mockup's 1140.
W.PAGE_W = math.floor((WIDTH - 200) / 2 - 56)
W.PAGE_W_WIDE = math.floor((WIDTH - 34) / 2 - 56)
-- The open book's own size (the window's area beside the sidebar), as it is drawn in a game window (W:Host).
W.BOOK_W, W.BOOK_H = WIDTH - 200, HEIGHT - HEADER - 30

-- Side panels (Settings, Inbox, Your characters) register here: { title, build(panel), refresh(panel) }.
function W:RegisterPanel(key, def) self.panelDefs[key] = def end

---------------------------------------------------------------------------
-- Scale and position
---------------------------------------------------------------------------
-- 100% always fits the screen, whatever the game's UI scale: the window may use 86% of the screen height and 92% of
-- its width (with the wider book, narrow screens are limited by the width). Screens are measured in the game's UI
-- units: 768 high at any resolution unless the UI scale is set lower (a 4K screen at UI scale 0.66 is about 1160
-- high), so 100% is never larger than the book was drawn (1280 x 730).
function W:BaseScale()
  local h = UIParent:GetHeight() or HEIGHT
  local w = UIParent:GetWidth() or WIDTH
  return math.min(1, h * 0.86 / HEIGHT, w * 0.92 / WIDTH)
end

-- The largest scale at which the window, with what hangs outside it, fits the screen, FIT_MARGIN of the screen
-- clear on every side. Full screen uses it; the dragged size never goes past it (120% ran off a 768-high screen).
W.FIT_MARGIN = 0.01
function W:FitScale()
  local h = UIParent:GetHeight() or HEIGHT
  local w = UIParent:GetWidth() or WIDTH
  local keep = 1 - 2 * self.FIT_MARGIN
  local dw, dh = self:Drawn()
  local l, t, r, b = self:Outside(true)
  return math.min(h * keep / (dh + t + b), w * keep / (dw + l + r))
end

-- The window's size as drawn: the frame's, or with Window: Book (U335, UI/Book.lua) the open book's, its cover around
-- the pages and the header over them; as wide as the pages without a sidebar where those lie on the whole width (U241).
function W:Drawn()
  local B = ns.Book
  if not (B and B:On()) then return WIDTH, HEIGHT end
  return (self.wideBook and WIDTH - 34 or self.BOOK_W) + 2 * B.SIDE, self.BOOK_H + B.HEAD + 2 * B.BW
end

-- Full screen (Settings, or the button beside Close): the book fills the whole screen, its frame's leather reaching
-- the screen's edges, with the logo inside the header. Per character, like the book's place and size.
-- The room the screen has beyond the window is shared: the book is drawn bigger by half of it and its pages grow
-- taller by the other half, so long lists show more before they scroll (29 Oct 2026; it was only drawn bigger, the
-- same lines in larger print). The scale is between the window's and the largest that fits (their geometric mean).
-- It is as wide as the screen too (it kept the window's width, with dimmed gaps at the sides; 29 Oct 2026): every
-- page keeps the width it was laid out for, in the middle of its half of the book (W:PlaceTitle).
function W:IsFullscreen() return ns.Settings:Get("fullscreen") == true end
function W:SetFullscreen(on) ns.Settings:Set("fullscreen", on and true or false) end
function W:ToggleFullscreen() self:SetFullscreen(not self:IsFullscreen()) end

function W:WindowScale() return math.min(self:BaseScale() * ns.Settings:Get("size"), self:FitScale()) end
function W:FullScale() return math.sqrt(self:WindowScale() * self:FitScale()) end

-- The book's size in full screen at scale s: the whole screen less the frame's leather, which hangs outside it on
-- every side; never smaller than it was drawn.
function W:FullSize(s)
  s = s or self:FullScale()
  local w = UIParent:GetWidth() or WIDTH
  local h = UIParent:GetHeight() or HEIGHT
  local dw, dh = self:Drawn()
  local l, t, r, b = self:Outside()
  return math.max(dw, math.floor(w / s) - l - r), math.max(dh, math.floor(h / s) - t - b)
end

-- What hangs outside the book: left, top, right, bottom (window units). In full screen only the frame's leather;
-- the logo is inside (windowed: as the window has it). With Window: Book the ribbons on the left and the bookmarks on
-- top, in full screen too (the seal stays on the cover's corner).
function W:Outside(windowed)
  -- (Window: Book: the ribbons out of its left edge, the seal over its top left corner; its bookmarks hang inside since
  -- the check of 28 Nov 2026.)
  -- (In full screen the cover reaches the screen's top, the seal inside its corner: room above it for the seal left
  -- the world showing over the cover, the check of 29 Nov 2026 19:18, shots 275, 277, 278 and 284.)
  if ns.Book and ns.Book:On() then
    return math.max(ns.Book.RIB_OUT + ns.Book.RIB_PULL, OUT_L), (self:IsFullscreen() and not windowed) and 4 or OUT_T, 4, 4
  end
  if self:IsFullscreen() and not windowed then return OUT_R, OUT_B, OUT_R, OUT_B end
  return OUT_L, OUT_T, OUT_R, OUT_B
end

-- How far the header's crest, name and chip sit to the right of where they were drawn (full screen: of the logo).
function W:HeaderShift() return self:IsFullscreen() and HEAD_SHIFT or 0 end

function W:Scale()
  if self:IsFullscreen() then return self:FullScale() end
  return self:WindowScale()
end

local function savePosition(f)
  local point, _, rel, x, y = f:GetPoint()
  ns.char.window = { point = point, rel = rel, x = x, y = y }
end

local function placeFrame(f)
  f:ClearAllPoints()
  local p = ns.char.window
  if W:IsFullscreen() then
    -- (In the middle of the screen with what hangs outside it: the Book's ribbons and bookmarks.)
    local l, t, r, b = W:Outside()
    f:SetPoint("CENTER", UIParent, "CENTER", (l - r) / 2, (b - t) / 2)
  elseif p and p.point then f:SetPoint(p.point, UIParent, p.rel or p.point, p.x or 0, p.y or 0)
  else f:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
end

-- The logo: a seal on the window's top-left corner, the middle of its ring on the corner stud; in full screen inside
-- the header (the corner is at the screen's edge). The window stays on the screen with what hangs outside it.
local function placeLogo(f, full)
  local logo = f.logo
  logo:ClearAllPoints()
  if full and not ns.Book:On() then
    logo:SetSize(LOGO_FULL, LOGO_FULL)
    logo:SetPoint("CENTER", f, "TOPLEFT", 72, -49)
  elseif full then
    -- Book in full screen: the seal on the corner, its top at the cover's (the screen's top edge cut it, the check of
    -- 29 Nov 2026, shots 277-280, 286; room above the cover for it left the world showing there, the check after,
    -- shot 284), small enough to end above the first ribbon (RIB_TOP).
    local size = math.min(LOGO_FULL, ns.Book.RIB_TOP - 8)
    logo:SetSize(size, size)
    logo:SetPoint("CENTER", f, "TOPLEFT", 0, 4 - size / 2)
  else
    logo:SetSize(LOGO, LOGO)
    logo:SetPoint("CENTER", f, "TOPLEFT", 0, 2)
  end
  local l, t, r, b = W:Outside()
  f:SetClampRectInsets(-l, r, t, -b)
end

-- The window's scale, size and place for the screen and the mode, the logo, the corner grip and the dimmed screen
-- behind it. (The pages' scrolling lists follow the size: they are anchored to the pages.)
-- quiet: no redraw (W:RefreshNav, in the middle of one).
function W:ApplyScale(quiet)
  local f = self.frame
  if not f then return end
  local full = self:IsFullscreen()
  local s = self:Scale()
  local width, height = self:Drawn()
  if full then width, height = self:FullSize(s) end
  local resized = width ~= f:GetWidth() or height ~= f:GetHeight()
  f:SetSize(width, height)
  f:SetScale(s)
  placeFrame(f)
  placeLogo(f, full)
  f.grip:SetShown(not full)
  f.backdrop:SetShown(full and f:IsShown())
  f.header.full:Paint()
  -- The header's art, the sidebar and where the pages sit follow the size.
  if resized and f:IsShown() and not quiet then self:Refresh() end
end

-- The window's rectangle on the screen with what hangs outside it, in UIParent units: left, bottom, right, top (for
-- the self-test and the tests: it must lie on the screen).
function W:Extents()
  local f = self.frame
  if not f then return nil end
  local s = f:GetScale()
  local l, b = f:GetLeft(), f:GetBottom()
  if not l or not b then return nil end
  l, b = l * s, b * s
  local ol, ot, orr, ob = self:Outside()
  return l - ol * s, b - ob * s, l + f:GetWidth() * s + orr * s, b + f:GetHeight() * s + ot * s
end

-- Resizing: dragging the bottom-right corner scales the whole book (80% to 120%); the top-left corner stays put.
-- Positions here are in UIParent units.
function W:ResizeTo(cursorX, cursorY)
  local f, r = self.frame, self.resizing
  local dw, dh = self:Drawn()
  local ratio = math.max((cursorX - r.left) / dw, (r.top - cursorY) / dh)
  local S = ns.Settings
  local most = math.max(S.SIZE_MIN, math.min(S.SIZE_MAX, self:FitScale() / self:BaseScale()))
  local size = ns.Clamp(math.floor(ratio / self:BaseScale() * 100 + 0.5) / 100, S.SIZE_MIN, most)
  local scale = self:BaseScale() * size
  f:SetScale(scale)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r.left / scale, r.top / scale)
  r.size = size
end

function W:StartResize()
  local f = self.frame
  local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
  self.resizing = { left = f:GetLeft() * s, top = f:GetTop() * s, size = ns.Settings:Get("size") }
  f.grip:SetScript("OnUpdate", function()
    local cx, cy = GetCursorPosition()
    local ui = UIParent:GetEffectiveScale()
    W:ResizeTo(cx / ui, cy / ui)
  end)
end

function W:StopResize()
  local r = self.resizing
  if not r then return end
  self.frame.grip:SetScript("OnUpdate", nil)
  self.resizing = nil
  savePosition(self.frame)
  ns.Settings:SetSize(r.size)
end

---------------------------------------------------------------------------
-- Parts of the window
---------------------------------------------------------------------------
local function buildFrame()
  -- Named so that ESC can close it (UISpecialFrames needs a frame name).
  local f = CreateFrame("Frame", "JourneyTogetherForeverFrame", UIParent, "BackdropTemplate")
  f:SetSize(WIDTH, HEIGHT)
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:SetBackdrop({ bgFile = ns.WHITE, edgeFile = ns.WHITE, edgeSize = 2 })
  tinsert(UISpecialFrames, "JourneyTogetherForeverFrame")
  -- Background picture, faint.
  f.bgArt = f:CreateTexture(nil, "BACKGROUND", nil, 2)
  f.bgArt:SetPoint("TOPLEFT", 2, -2); f.bgArt:SetPoint("BOTTOMRIGHT", -2, 2)
  f.bgArt:SetAlpha(0.16)
  -- The frame: the dialogs' and big moments' gold and leather (Media\DialogFrame), mostly outside the window so it
  -- covers only its edge, drawn above the header so the corners show. (It was a thin gold line with tilted squares
  -- on the corners, which did not fit the book; seen in game, 27 Oct 2026.) Without the file: the thin line, plus
  -- a dark inner line.
  local frameArt = CreateFrame("Frame", nil, f)
  frameArt:SetAllPoints()
  frameArt:SetFrameLevel(f:GetFrameLevel() + 30)
  f.frameArt = frameArt
  local framed = UI.DialogFrame(f, { on = frameArt, corner = FRAME_CORNER, out = FRAME_CORNER - FRAME_IN, border = true,
    file = "WindowFrame" })
  Theme:Backdrop(f, "frame", 1, "gold", framed and 0 or 1)
  if not framed then
    local inner = UI.Box(f, 3, nil, nil, "dark", 1)
    inner:SetPoint("TOPLEFT", 2, -2); inner:SetPoint("BOTTOMRIGHT", -2, 2)
  end
  -- Resize grip in the bottom-right corner.
  local grip = CreateFrame("Button", nil, f)
  grip:SetSize(18, 18)
  grip:SetPoint("BOTTOMRIGHT", -9, 9)
  grip:SetFrameLevel(f:GetFrameLevel() + 35)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnMouseDown", function() if not W:IsFullscreen() then W:StartResize() end end)
  grip:SetScript("OnMouseUp", function() W:StopResize() end)
  f.grip = grip
  -- Opening: fades and grows in (not with Reduce effects).
  local ag = f:CreateAnimationGroup()
  local fade = ag:CreateAnimation("Alpha"); fade:SetFromAlpha(0); fade:SetToAlpha(1); fade:SetDuration(0.18)
  local grow = ag:CreateAnimation("Scale"); grow:SetDuration(0.18)
  if grow.SetScaleFrom then grow:SetScaleFrom(0.96, 0.96); grow:SetScaleTo(1, 1) end
  f.openAnim = ag
  f.backdrop = W:BuildBackdrop()
  return f
end

-- Full screen: the screen behind the book dimmed, darker towards its edges. On the screen rather than on the book
-- (the book's open animation would shrink it with the book), under the book and over the game's bars and the
-- tracker. Clicks on it go nowhere; Esc and Close close the book as always.
function W:BuildBackdrop()
  local bd = CreateFrame("Frame", nil, UIParent)
  bd:SetAllPoints(UIParent)
  bd:SetFrameStrata("MEDIUM")
  bd:SetFrameLevel(5000)
  bd:EnableMouse(true)
  local dim = bd:CreateTexture(nil, "BACKGROUND")
  dim:SetAllPoints(); dim:SetColorTexture(0, 0, 0, 0.78)
  for _, side in ipairs({ "LEFT", "RIGHT", "TOP", "BOTTOM" }) do
    local across = side == "LEFT" or side == "RIGHT"
    local t = bd:CreateTexture(nil, "BORDER")
    t:SetPoint(side)
    if across then t:SetPoint("TOP"); t:SetPoint("BOTTOM"); t:SetWidth(220) else t:SetPoint("LEFT"); t:SetPoint("RIGHT"); t:SetHeight(160) end
    local dark, clear = { 0, 0, 0, 0.6 }, { 0, 0, 0, 0 }
    -- (A gradient runs left to right, or bottom to top.)
    local first = (side == "LEFT" or side == "BOTTOM") and dark or clear
    UI.SetGradient(t, across and "HORIZONTAL" or "VERTICAL", first, first == dark and clear or dark)
  end
  local ag = bd:CreateAnimationGroup()
  local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.25)
  bd:SetScript("OnShow", function() if not ns.Settings:Get("reduce") then ag:Stop(); ag:Play() end end)
  bd:Hide()
  return bd
end

local function buildHeader(f)
  local h = CreateFrame("Frame", nil, f)
  h:SetPoint("TOPLEFT", 2, -2); h:SetPoint("TOPRIGHT", -2, -2); h:SetHeight(HEADER - 2)
  h:EnableMouse(true)
  h:RegisterForDrag("LeftButton")
  -- (Full screen stays in the middle.)
  h:SetScript("OnDragStart", function() if not W:IsFullscreen() then f:StartMoving() end end)
  h:SetScript("OnDragStop", function() f:StopMovingOrSizing(); if not W:IsFullscreen() then savePosition(f) end end)
  h.art = h:CreateTexture(nil, "BACKGROUND", nil, 1)
  h.art:SetAllPoints()
  -- Dark fade from the left, over the picture (or over the frame colour).
  local split = math.floor((WIDTH - 4) * 0.38)
  local shade1 = UI.GradientTex(h, "BACKGROUND", "HORIZONTAL", { "shade", 0.95 }, { "shade", 0.70 }, 2)
  shade1:SetPoint("TOPLEFT"); shade1:SetPoint("BOTTOMLEFT"); shade1:SetWidth(split)
  local shade2 = UI.GradientTex(h, "BACKGROUND", "HORIZONTAL", { "shade", 0.70 }, { "shade", 0.05 }, 2)
  shade2:SetPoint("TOPLEFT", shade1, "TOPRIGHT"); shade2:SetPoint("BOTTOMRIGHT")
  local line = UI.Solid(h, "BORDER", "gold")
  line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(2)
  h.band = { h.art, shade1, shade2, line } -- (Window: Book shows it too, over its pages: UI/Book.lua)

  -- Logo, a seal on the top-left corner (placeLogo). Logo.tga is square with the ring in the middle: 156 wide shows
  -- the logo about 117 high.
  local logo = CreateFrame("Frame", nil, f)
  logo:SetSize(LOGO, LOGO)
  logo:SetPoint("CENTER", f, "TOPLEFT", 0, 2)
  logo:SetFrameLevel(f:GetFrameLevel() + 40)
  f.logo = logo
  f:SetClampRectInsets(-OUT_L, OUT_R, OUT_T, -OUT_B)
  local lt = logo:CreateTexture(nil, "ARTWORK")
  lt:SetAllPoints()
  lt:SetTexture(ns.MEDIA .. "Logo")

  -- Fellowship crest, name and chip.
  h.crest = UI.Crest(h, 30, 38)
  h.crest:SetPoint("TOPLEFT", h, "TOPLEFT", 96, -17)
  h.name = UI.Text(h, 26, "goldText", "title")
  h.name:SetShadowOffset(0, -2); h.name:SetShadowColor(0, 0, 0, 1)
  h.chip = UI.Box(h, 1, "000000", 0.45, "gold", 0.5)
  h.chip:SetHeight(20)
  h.chip.text = UI.Text(h.chip, 12, "chipText", "body", "CENTER")
  h.chip.text:SetPoint("CENTER")
  -- My fellowships (U378, SPEC §1.2): a small arrow by the name once you are a Friend of another fellowship; the game's
  -- own menu turns the book to either (W:MineItems).
  h.mine = CreateFrame("Button", nil, h)
  h.mine:SetSize(W.MINE_W, W.MINE_W)
  local arrow = h.mine:CreateTexture(nil, "OVERLAY")
  arrow:SetSize(16, 16); arrow:SetPoint("CENTER")
  -- (A client without the chat's arrow: the spellbook's next page, which points the same way.)
  if not arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow") then arrow:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up") end
  arrow:SetRotation(-math.pi / 2)
  local lit = h.mine:CreateTexture(nil, "HIGHLIGHT")
  lit:SetAllPoints(); lit:SetColorTexture(1, 0.9, 0.6, 0.15)
  h.mine:SetScript("OnClick", function(b) ns.GameWays:Menu(b, W:MineItems(), L.FRIENDOF_MENU) end)
  UI.Tooltip(h.mine, function() return L.FRIENDOF_MENU end)
  h.mine:Hide()

  -- Buttons on the right: Your characters, Inbox, Settings, Close.
  -- Close: the game's own close button (the red cross every window has), in the window's top-right corner over the
  -- frame, as on the game's windows (it sat in the header row and read as one more round button; seen in game).
  h.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  h.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", unpack(ns.Book.FRAME_CLOSE)) -- (placed again by B:Apply)
  h.close:SetFrameLevel(f:GetFrameLevel() + 45)
  h.close:SetScript("OnClick", function() W:Close() end)
  h.full = W:BuildFullButton(f, h.close)
  h.settings = UI.RoundButton(h, 40, "settings", function() W:ToggleSettings() end)
  h.settings:SetPoint("RIGHT", h, "RIGHT", -24, 0)
  h.inbox = UI.RoundButton(h, 40, "inbox", function() W:TogglePanel("inbox") end)
  h.inbox:SetPoint("RIGHT", h.settings, "LEFT", -8, 0)
  h.inbox.badge = UI.Badge(h.inbox)
  -- (At its foot: at its top it touched the full-screen button above it in Frame, the check of 29 Nov 2026 19:18, shot
  -- 294. In Book the bookmark's own badge shows.)
  h.inbox.badge:SetPoint("BOTTOMRIGHT", 4, -4)
  h.inbox.badge:SetFrameLevel(h.inbox:GetFrameLevel() + 5)
  h.chars = UI.RoundButton(h, 40, "characters", function() W:TogglePanel("characters") end)
  h.chars:SetPoint("RIGHT", h.inbox, "LEFT", -8, 0)
  -- About this page (the owner, 7 Nov 2026): a short walk through the page you are on (UI/Walkthrough.lua).
  h.help = UI.RoundButton(h, 40, "help", function() ns.Walkthrough:StartPage() end)
  h.help:SetPoint("RIGHT", h.chars, "LEFT", -8, 0)
  -- Report a bug (U166): where to report one; left of the ?, or of Your characters where there is no ? (RefreshHeader).
  h.bug = UI.RoundButton(h, 40, "bug", function() ns.ConflictWindow:ToggleBug() end)
  if not UI.SetIcon(h.bug.icon, ns.ICONS.bug) then UI.SetIcon(h.bug.icon, ns.ICONS.bugSpare) end
  h.bug.icon:SetSize(28, 28) -- Blizzard's bug has room around it
  for key, b in pairs({ chars = h.chars, inbox = h.inbox, settings = h.settings, close = h.close, help = h.help, bug = h.bug }) do
    local label = ({ chars = L.YOUR_CHARACTERS, inbox = L.INBOX, settings = L.SETTINGS, close = L.CLOSE, help = L.WALK_PAGE,
      bug = L.BUG_T })[key]
    b:SetScript("OnEnter", function() GameTooltip:SetOwner(b, "ANCHOR_BOTTOM"); GameTooltip:SetText(label); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  return h
end

-- Full screen on and off: the game's red expand and condense buttons beside Close, as on its world map. Without
-- that art: the older game's bigger and smaller buttons; without those, a plain button.
local BIG, SMALL = "Interface\\Buttons\\UI-Panel-BiggerButton-", "Interface\\Buttons\\UI-Panel-SmallerButton-"
function W:BuildFullButton(f, close)
  local atlas = C_Texture ~= nil and C_Texture.GetAtlasInfo ~= nil and C_Texture.GetAtlasInfo("RedButton-Expand") ~= nil
    and C_Texture.GetAtlasInfo("RedButton-Condense") ~= nil
  local probe = f:CreateTexture()
  local files = not atlas and probe:SetTexture(BIG .. "Up") ~= false and probe:SetTexture(SMALL .. "Up") ~= false
  probe:Hide()
  local b
  if atlas or files then
    b = CreateFrame("Button", nil, f)
    local w, h = close:GetSize()
    b:SetSize((w or 0) > 0 and w or 24, (h or 0) > 0 and h or 24)
    if atlas then b:SetHighlightAtlas("RedButton-Highlight", "ADD")
    else b:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD") end
    function b:Paint()
      local on = W:IsFullscreen()
      if atlas then
        self:SetNormalAtlas(on and "RedButton-Condense" or "RedButton-Expand")
        self:SetPushedAtlas(on and "RedButton-Condense-Pressed" or "RedButton-Expand-Pressed")
      else
        self:SetNormalTexture((on and SMALL or BIG) .. "Up")
        self:SetPushedTexture((on and SMALL or BIG) .. "Down")
      end
    end
  else
    b = UI.TextButton(f, L.FULLSCREEN, nil, "plain", 12)
    function b:Paint() self:SetLabel(W:IsFullscreen() and L.FULLSCREEN_LEAVE or L.FULLSCREEN) end
  end
  b:SetPoint("RIGHT", close, "LEFT", -2, 0)
  b:SetFrameLevel(close:GetFrameLevel())
  b:SetScript("OnClick", function() W:ToggleFullscreen() end)
  b:SetScript("OnEnter", function()
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
    GameTooltip:SetText(W:IsFullscreen() and L.FULLSCREEN_LEAVE or L.FULLSCREEN)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:Paint()
  return b
end

-- Sidebar: one button per page that can appear, and up to three group labels.
local function buildNav(body)
  local nav = CreateFrame("Frame", nil, body)
  nav:SetPoint("TOPLEFT", 0, -4); nav:SetPoint("BOTTOMLEFT"); nav:SetWidth(178)
  for i = 1, 3 do
    local g = CreateFrame("Frame", nil, nav)
    g:SetSize(178, 14)
    g.text = UI.Text(g, 10, "gold", "body")
    g.text:SetPoint("LEFT", 14, 0)
    g.line = UI.Solid(g, "ARTWORK", "gold", 0.35)
    g.line:SetHeight(1)
    g.line:SetPoint("LEFT", g.text, "RIGHT", 6, 0); g.line:SetPoint("RIGHT", g, "RIGHT", 0, 0)
    W.navGroups[i] = g
  end
  for _, id in ipairs(NAV_IDS) do
    local b = CreateFrame("Button", nil, nav)
    -- Larger icons (28 in a 36 ring; they were 18 and hard to see, with room to spare in the sidebar; seen in game).
    b:SetSize(180, NAV_ROW)
    b.ribbon = UI.GradientTex(b, "BACKGROUND", "HORIZONTAL", { "ribbon1", 1 }, { "ribbon2", 1 })
    b.ribbon:SetAllPoints()
    b.edge = UI.Box(b, 1, nil, nil, "gold", 0.8)
    b.edge:SetAllPoints()
    b.redEdge = UI.Solid(b, "BORDER", "ribbon2")
    b.redEdge:SetPoint("TOPLEFT", b, "TOPRIGHT", 0, 0); b.redEdge:SetPoint("BOTTOMLEFT", b, "BOTTOMRIGHT", 0, 0); b.redEdge:SetWidth(3)
    local ring = UI.Round(b, "ARTWORK", 36, 1)
    ring:SetPoint("LEFT", 10, 0)
    Theme:Fill(ring, "gold", 0.6)
    local hole = UI.Round(b, "ARTWORK", 33, 2)
    hole:SetPoint("CENTER", ring)
    Theme:Fill(hole, "000000", 0.6)
    b.icon = UI.Round(b, "ARTWORK", 28, 3)
    b.icon:SetPoint("CENTER", ring)
    UI.SetIcon(b.icon, ns.ICONS[id] or ns.ICONS.rules)
    b.label = UI.Text(b, 15, nil, "title")
    b.label:SetPoint("LEFT", ring, "RIGHT", 10, 0)
    b.label:SetPoint("RIGHT", -8, 0); b.label:SetJustifyH("LEFT")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
    -- (Welcome, on your own: from its start, not the Found or Join page last seen.)
    b:SetScript("OnClick", function() if id == "welcome" then W.startView = "welcome" end W:ShowPage(id) end)
    -- A count on the bookmark (Manage: things that need attention).
    b.badge = UI.Badge(b)
    b.badge:SetPoint("RIGHT", -10, 0)
    b.badge:SetCount(0)
    b.id = id
    W.navItems[id] = b
  end
  return nav
end

local SHEET_W = (WIDTH - 18 - 182 - 8) / 2 -- one page of the book

-- One page's paper on frame t: the theme's colours, the game's parchment over them, tinted per theme, a wash and a
-- shadow towards the spine. The game's spell book page instead, in every theme (U261), when the game has it; without
-- it the Journal theme uses the Adventure Guide's book (its left or right half). Drawn on the page, and again on the
-- copies its scrolling lists fade into (UI.Scroll).
-- book: the book of a page (its paper hides on the flat sheet); nil for a copy. Returns the textures to hide on the
-- flat sheet, every texture, and the painter.
local function pagePaper(t, left, book)
  local outer = math.floor(SHEET_W * 0.16)
  local inner = math.floor(SHEET_W * 0.11)
  local mid = UI.Solid(t, "BACKGROUND", "page1")
  local out = UI.GradientTex(t, "BACKGROUND", "HORIZONTAL", left and { "page2", 1 } or { "page1", 1 }, left and { "page1", 1 } or { "page2", 1 })
  local spine = UI.GradientTex(t, "BACKGROUND", "HORIZONTAL", left and { "page1", 1 } or { "page2", 1 }, left and { "page2", 1 } or { "page1", 1 })
  local bg = { mid, out, spine }
  out:SetWidth(outer); spine:SetWidth(inner)
  if left then
    out:SetPoint("TOPLEFT"); out:SetPoint("BOTTOMLEFT")
    spine:SetPoint("TOPRIGHT"); spine:SetPoint("BOTTOMRIGHT")
    mid:SetPoint("TOPLEFT", out, "TOPRIGHT"); mid:SetPoint("BOTTOMRIGHT", spine, "BOTTOMLEFT")
  else
    out:SetPoint("TOPRIGHT"); out:SetPoint("BOTTOMRIGHT")
    spine:SetPoint("TOPLEFT"); spine:SetPoint("BOTTOMLEFT")
    mid:SetPoint("TOPLEFT", spine, "TOPRIGHT"); mid:SetPoint("BOTTOMRIGHT", out, "BOTTOMLEFT")
  end
  local paper = t:CreateTexture(nil, "BACKGROUND", nil, 2)
  paper:SetAllPoints()
  local guide = t:CreateTexture(nil, "BACKGROUND", nil, 2)
  guide:SetAllPoints()
  local b = ns.EJ_BOOK_BOX
  local half = (b[1] + b[2]) / 2
  local hasGuide = guide:SetTexture(ns.EJ_BOOK) ~= false
  if left then guide:SetTexCoord(b[1], half, b[3], b[4]) else guide:SetTexCoord(half, b[2], b[3], b[4]) end
  guide:Hide()
  local spell = t:CreateTexture(nil, "BACKGROUND", nil, 2)
  spell:SetAllPoints()
  local hasSpell = spell:SetTexture(ns.SPELL_BOOK) ~= false
  spell:SetTexCoord(unpack(ns.SPELL_PAGES[left and "left" or "right"]))
  spell:Hide()
  t.spell = spell
  local all, paint = { mid, out, spine, paper, guide, spell }, nil
  local hasPaper = ns.SetPaper(paper)
  if hasSpell or hasPaper or hasGuide then
    paint = function()
      local useGuide = not hasSpell and hasGuide and Theme:Key() == "journal"
      local flat = book ~= nil and book.flat
      spell:SetShown(hasSpell and not flat)
      guide:SetShown(useGuide and not flat); paper:SetShown(not hasSpell and not useGuide and not flat)
      local tint = Theme.PAPER_TINT[Theme:Key()] or Theme.PAPER_TINT.journal
      paper:SetVertexColor(unpack(tint)); spell:SetVertexColor(unpack(tint))
    end
    Theme:Register(paint)
    -- (The spell book's art is made to be read on: a lighter wash lets it show.)
    local wash = UI.Solid(t, "BACKGROUND", "page1", hasSpell and Theme.SPELL_WASH or Theme.PAPER_WASH, 3)
    wash:SetAllPoints()
    local shade = UI.GradientTex(t, "BACKGROUND", "HORIZONTAL", left and { "000000", 0 } or { "000000", 0.28 },
      left and { "000000", 0.28 } or { "000000", 0 }, 4)
    shade:SetWidth(inner)
    if left then shade:SetPoint("TOPRIGHT"); shade:SetPoint("BOTTOMRIGHT") else shade:SetPoint("TOPLEFT"); shade:SetPoint("BOTTOMLEFT") end
    bg[#bg + 1] = wash; bg[#bg + 1] = shade
    all[#all + 1] = wash; all[#all + 1] = shade
  else
    paper:Hide()
  end
  return bg, all, paint
end

-- The flat sheet's paper on frame t (the book, or a copy of it). Returns its textures and whether the game had the
-- parchment. The spell book's right page stretched over the whole sheet, in the pages' own tint, as the two pages show
-- it (the owner after the check of 28 Nov 2026 19:09, shots 73-86 and 122: "To dark of a page. Use same as 91", "stretch
-- the right side of that version all over the background area for all wide single page backgrounds"; the plain middle,
-- darkened, and darker sides went); else the game's parchment.
local function sheetPaper(t, sublevel)
  local smid = UI.Solid(t, "ARTWORK", "page1", 1, sublevel)
  smid:SetPoint("TOPLEFT", 3, -3); smid:SetPoint("BOTTOMRIGHT", -3, 3)
  local spaper = t:CreateTexture(nil, "ARTWORK", nil, sublevel + 1)
  spaper:SetAllPoints(smid)
  local spell = spaper:SetTexture(ns.SPELL_BOOK) ~= false
  if spell then spaper:SetTexCoord(unpack(ns.SPELL_PAGES.right)) end
  local hasPaper = spell or ns.SetPaper(spaper)
  if not hasPaper then spaper:Hide() end
  local swash = UI.Solid(t, "ARTWORK", "page1", spell and Theme.SPELL_WASH or Theme.PAPER_WASH, sublevel + 2)
  swash:SetAllPoints(smid)
  UI.PaperTint(spaper)
  return { smid, spaper, swash }, hasPaper
end

-- An insert's paper on frame t (the insert, or a copy of it; our panes in the game's windows too): the book's own page,
-- the spell book's right page stretched over it as on the flat sheet (the owner after the check of 28 Nov 2026 19:09:
-- the plain middle was too "clean", shot 255); else the game's parchment, else a sheet.
local function insertPaper(t)
  local bg = UI.GradientTex(t, "BACKGROUND", "VERTICAL", { "page2", 1 }, { "page1", 1 })
  bg:SetPoint("TOPLEFT", 2, -2); bg:SetPoint("BOTTOMRIGHT", -2, 2)
  local paper = t:CreateTexture(nil, "BACKGROUND", nil, 2)
  paper:SetAllPoints(bg)
  local spell = paper:SetTexture(ns.SPELL_BOOK) ~= false
  if spell then paper:SetTexCoord(unpack(ns.SPELL_PAGES.right)) end
  if spell or ns.SetPaper(paper) then
    UI.PaperTint(paper)
    local wash = UI.Solid(t, "BACKGROUND", "page1", spell and Theme.SPELL_WASH or Theme.PAPER_WASH, 3)
    wash:SetAllPoints(bg)
    return { bg, paper, wash }
  end
  paper:Hide()
  return { bg, paper }
end
W.InsertPaper = insertPaper -- (the game calendar's day panel, UI/GameWindows.lua)

-- The old loose page on frame t, the one paper of the side sheets, the boxes over the book and the letters of
-- UI/News.lua: Media\SlipPage, its torn edges out past t's box by LOOSE_OUT, in the pages' colour (the owner after the
-- check of 28 Nov 2026 19:09, shots 3 and 255: "another asset for the side menu", the plain sheet too "clean"; picked
-- "Old loose page"), and its shadow, the same page dark, a little down and left (the light from the top right). Wide:
-- laid on its side, as the Inbox's page turned (the owner after the check of 29 Nov 2026, shots 62 and 258, "the
-- parchment is the same as the inbox one, but horizontal"). t.framePieces: [22] the page (a cover to the layout check:
-- Dev/Layout.lua) and .shadow; true (t.loose). False where the client lacks the picture, with nothing laid: a box then
-- takes our dialog frame (UI.DialogFrame), a side sheet the inserts' paper (the review of ec2f0a8: a box had the
-- inserts' paper and a grey shadow, and no frame).
-- The picture's fold across its middle and the dark notch torn into its left edge are left out (the check of 29 Nov
-- 2026: the letter's fold ran through "AWAY", "Open the Chronicle" and "Close", shot 49; "Its" ran into the notch on the
-- Where it lives sheet, shot 217): its rows to LOOSE_CUT[1] and from LOOSE_CUT[2] (the notch at 0.42 to 0.44, the fold
-- at 0.49 to 0.52 of its height), each part laid on its half of the page, so words never meet them. out: the torn
-- edges' margin (LOOSE_OUT; a letter's words are laid for the page on its box, 0).
W.LOOSE_OUT = { x = 18, y = 16 }
W.LOOSE_CUT = { 0.406, 0.535 }
-- (Re)lays t's loose page upright or on its side (wide): a side sheet cut to what it holds turns as it grows.
function W.LayLoose(t, wide)
  local p, o = t.framePieces, t.looseOut
  if not (p and t.loose) then return end
  wide = wide and true or false
  t.looseWide = wide
  local a, b = W.LOOSE_CUT[1], W.LOOSE_CUT[2]
  local first, second = p[22], p.page2
  first:ClearAllPoints(); second:ClearAllPoints()
  first:SetPoint("TOPLEFT", -o.x, o.y)
  second:SetPoint("BOTTOMRIGHT", o.x, -o.y)
  if wide then
    -- On its side (UI.Sideways): the picture's foot at the left, its top at the right.
    first:SetPoint("BOTTOMRIGHT", t, "BOTTOM", 0, -o.y); first:SetTexCoord(0, 1, 1, 1, 0, b, 1, b)
    second:SetPoint("TOPLEFT", t, "TOP", 0, o.y); second:SetTexCoord(0, a, 1, a, 0, 0, 1, 0)
  else
    first:SetPoint("BOTTOMRIGHT", t, "RIGHT", o.x, 0); first:SetTexCoord(0, 1, 0, a)
    second:SetPoint("TOPLEFT", t, "LEFT", -o.x, 0); second:SetTexCoord(0, 1, b, 1)
  end
  for i, s in ipairs({ p.shadow, p.shadow2 }) do
    local of = i == 1 and first or second
    s:ClearAllPoints()
    s:SetPoint("TOPLEFT", of, "TOPLEFT", -8, -10); s:SetPoint("BOTTOMRIGHT", of, "BOTTOMRIGHT", -8, -10)
    s:SetTexCoord(of:GetTexCoord())
  end
end
function W.LooseBox(t, wide, out)
  local file = ns.MEDIA .. "SlipPage"
  local page = t:CreateTexture(nil, "BACKGROUND", nil, 2)
  if page:SetTexture(file) == false then page:Hide() return false end
  local page2 = t:CreateTexture(nil, "BACKGROUND", nil, 2)
  page2:SetTexture(file)
  local shadows = {}
  for i = 1, 2 do
    local s = t:CreateTexture(nil, "BACKGROUND", nil, 1)
    s:SetTexture(file); s:SetVertexColor(0, 0, 0, 0.5)
    shadows[i] = s
  end
  UI.PaperTint(page, Theme.LIGHT_PAPER_DEEP); UI.PaperTint(page2, Theme.LIGHT_PAPER_DEEP)
  t.framePieces, t.loose = { [22] = page, page2 = page2, shadow = shadows[1], shadow2 = shadows[2] }, true
  t.looseOut = out or W.LOOSE_OUT
  W.LayLoose(t, wide)
  function t:Paint() self:SetBackdropColor(0, 0, 0, 0); self:SetBackdropBorderColor(0, 0, 0, 0) end
  t:Paint()
  return true
end

-- One dark veil behind every box laid on the book, the box in its middle (suggestion 1 of the check of 29 Nov 2026: at
-- 0.45 the book showed at nearly full strength round the share box, the letter and What's New, its cut words peeking
-- out, two layers fighting). Over the whole screen, as the walkthrough's: the ribbons, the header and the seal that
-- hang outside the book dim with it (the check of 29 Nov 2026 19:18, shots 48, 49, 62, 64 and 67, suggestion 3); only
-- the book takes no clicks. In a game window (W:Host), over the book there.
W.VEIL = 0.72
function W.Veil(o)
  o.veil = o:CreateTexture(nil, "BACKGROUND", nil, -8)
  o.veil:SetColorTexture(0, 0, 0, W.VEIL)
  local function lay() o.veil:ClearAllPoints(); o.veil:SetAllPoints(W.hosted and o or UIParent) end
  lay()
  o:HookScript("OnShow", lay)
  return o.veil
end

-- A box's title band (the owner after the check of 29 Nov 2026, notes 49, 62 and 154: the boxes over the book "very
-- bland", the brown ribbon's colours disliked): a ribbon across the loose page's top in the fellowship's banner colour,
-- deepened so the game's gold reads on it (the book's red outside a fellowship), the book's ribbon cloth (ns.Book.Tag)
-- with its shadow on the page. Whole inside the box, both its notched ends in sight (the owner after the check of 29 Nov
-- 2026 19:18, note 67: "Make it so you see the ribbon edges inside the frame"): BAND_IN in from the box's sides. On box,
-- from top (down from its top edge; negative is above it), h high, reach further out (negative: further in, inside a
-- page laid on the box itself, the letters). band.ground is its place, band.tip its notches' depth (words and buttons
-- keep inside them). :Paint() takes the colour again (at each showing).
W.BAND_H, W.BAND_RED, W.BAND_IN, W.BAND_DYE = 40, "A52A1E", 10, 0.6
-- My fellowships (U378): its arrow by the banner's name, while you are a Friend of another fellowship (not while
-- following an alt or in the walkthrough's sample). Placed after the name's text.
W.MINE_W, W.FRIEND_LIGHT = 22, "5CC8B8"
function W:ShowsMine()
  local WT = ns.Watch
  return ns.Fellowship:FriendOf() ~= nil and not (WT and WT.active and not WT.friend)
end
function W:PlaceMine(on)
  local h = self.frame.header
  h.mine:SetShown(on)
  if not on then return end
  h.mine:ClearAllPoints()
  h.mine:SetPoint("LEFT", h.name, "LEFT", math.ceil(math.min(h.name:GetWidth(), h.name:GetUnboundedStringWidth())) + 4, 0)
end
-- The menu's two rows, the one the book shows ticked: your own (Adventurer) and the other (Friend of the fellowship).
function W:MineItems()
  local F, WT = ns.Fellowship, ns.Watch
  local home, b = F:Home(), F:FriendOf()
  if not (home and b) then return {} end
  local visiting = WT.active and WT.friend or false
  return {
    { ("%s  |cff9d9d9d%s|r"):format(home.name, home.leader == ns.Me() and L.RANK_LEADER or L.FRIENDOF_ADVENTURER), function() if WT.active and WT.friend then WT:Close() end end, nil, not visiting },
    { ("%s  |cff%s%s|r"):format(b.name, W.FRIEND_LIGHT, L.FRIENDOF_FRIEND), function() WT:OpenFriend() end, nil, visiting },
  }
end

-- The fellowship the book shows: the one viewed (another character's, Fellowship/Watch.lua; the walkthrough's sample),
-- else yours. The boxes' band and crest are painted as they show, outside a page's drawing, where F:Current is yours
-- (the review of d4ffbab: an alt viewing its main's fellowship got the book's red and no crest).
function W.Shown()
  local WT = ns.Watch
  return (WT and WT.active and WT:Fellowship()) or ns.Fellowship:Current()
end
function W.TitleBand(box, h, top, reach)
  local B = ns.Book
  local band = { h = h, top = top, tip = math.ceil(B.RIB_TIP * h / 40) }
  local inset = W.BAND_IN - (reach or 0)
  band.ground = box:CreateTexture(nil, "BORDER", nil, 0)
  band.ground:SetColorTexture(0, 0, 0, 0)
  band.ground:SetPoint("TOPLEFT", box, "TOPLEFT", inset, -top); band.ground:SetPoint("TOPRIGHT", box, "TOPRIGHT", -inset, -top)
  band.ground:SetHeight(h)
  -- The cloth in two halves, mirrored, a swallowtail at each end (B.Tag); the shadows a little down and right.
  band.cloth = B.Tag(box)
  for i, t in ipairs(band.cloth) do
    local right, shadow = i % 2 == 0, i <= 2
    local dx, dy = shadow and 2 or 0, shadow and -3 or 0
    t:ClearAllPoints()
    t:SetPoint(right and "TOPRIGHT" or "TOPLEFT", band.ground, right and "TOPRIGHT" or "TOPLEFT", dx, dy)
    t:SetPoint(right and "BOTTOMLEFT" or "BOTTOMRIGHT", band.ground, "BOTTOM", dx, dy)
    t:Show()
  end
  function band:Color()
    local f = W.Shown()
    return f and f.color or W.BAND_RED
  end
  function band:Paint()
    local r, g, b = ns.Hex(self:Color())
    local k = W.BAND_DYE
    -- (The cloth's length at this height, as B.LaySpan takes it: longer, it stretches a little.)
    local len = math.min(1, ((self.ground:GetWidth() or 0) / 2) / (B.RIB_ART_W * self.h / 40))
    len = len > 0 and len or 1
    for i, t in ipairs(self.cloth) do
      if i > 2 then t:SetVertexColor(r * k, g * k, b * k) end
      if i % 2 == 0 then t:SetTexCoord(len, 0, 0, 1) else t:SetTexCoord(0, len, 0, 1) end
    end
  end
  band:Paint()
  return band
end

-- Two parchment pages with a darker edge and a spine in the middle.
local function buildBook(area)
  local book = UI.Box(area, 3, nil, nil, "bookEdge", 1)
  book:SetAllPoints()
  local function page(left)
    local p = CreateFrame("Frame", nil, book)
    local bg, _, paint = pagePaper(p, left, book)
    p.bg, p.paint = bg, paint -- p.bg: the page's own paper, hidden on the flat sheet (book:SetFlat)
    return p
  end
  book.left, book.right = page(true), page(false)
  book.left:SetPoint("TOPLEFT", 3, -3); book.left:SetPoint("BOTTOMRIGHT", book, "BOTTOM", -1, 3)
  book.right:SetPoint("TOPLEFT", book, "TOP", 1, -3); book.right:SetPoint("BOTTOMRIGHT", -3, 3)
  local fold = book:CreateTexture(nil, "ARTWORK")
  fold:SetColorTexture(0, 0, 0, 0.25)
  fold:SetPoint("TOPLEFT", book.left, "TOPRIGHT"); fold:SetPoint("BOTTOMRIGHT", book.right, "BOTTOMLEFT")
  book.fold = fold -- (in Book the spine itself, closed: UI/Book.lua)

  -- The flat sheet: one paper over the whole book, no spine and no fold, for the pages that are tools rather than
  -- reading (Journey Admin, Settings; decided 29 Oct 2026, after the fold cut through Journey Admin's ruler like a
  -- black string). On the book frame, under the pages, whose own paper hides meanwhile.
  local sheet, hasPaper = sheetPaper(book, -8)
  local spaper = sheet[2]
  book.sheet = sheet -- (the self-test and the tests compare it with the pages')
  for _, t in ipairs(sheet) do t:Hide() end
  function book:SetFlat(on)
    on = on and true or false
    if self.flat == on then return end
    self.flat = on
    for _, t in ipairs(sheet) do t:SetShown(on and (t ~= spaper or hasPaper)) end
    fold:SetShown(not on)
    for _, p in ipairs({ self.left, self.right }) do
      for _, t in ipairs(p.bg) do t:SetShown(not on) end
      if p.paint then p.paint() end
    end
  end
  book.flat = false
  -- Page title (shared by every page), at the top of the left page: the title, the subtitle and a divider under it
  -- (on the left page outlined on the printed art: W.HeadOnArt).
  book.title = UI.Text(book.left, 20, "ink", "title", "CENTER")
  book.title:SetPoint("TOP", 0, -22)
  book.sub = UI.Text(book.left, 12, "ink2", "body", "CENTER")
  book.sub:SetPoint("TOP", book.title, "BOTTOM", 0, -4)
  book.divider = UI.Divider(book.left)
  book.divider:SetPoint("TOPLEFT", 26, -66); book.divider:SetPoint("TOPRIGHT", -26, -66)
  return book
end

-- Frame levels over the book's area: the pages, the panels laid over them, and the questions and overlays over
-- everything in the book. (A panel's own list fade, 20 over its scroll frame then, drew over the question at +60: 30 Oct
-- 2026.)
W.LAYER = { panel = 40, overlay = 100 }

-- A red bookmark on p, hanging over its top (the caller places it): the sidebar's ribbon colours, gold edges, the icon,
-- and a swallowtail cut in its end (Media\RibbonMask; it was a square of page colour turned on its corner, which showed
-- as a white diamond on the parchment; seen in the seventh check). A side sheet's; Since you were away's letter's.
function W.Bookmark(p, icon)
  local RIB_W, RIB_H, CUT = 34, 66, 12.4
  local rib = CreateFrame("Frame", nil, p)
  rib:SetSize(RIB_W, RIB_H)
  rib:SetFrameLevel(p:GetFrameLevel() + 6)
  local cloth = UI.GradientTex(rib, "BACKGROUND", "HORIZONTAL", { "ribbon1", 1 }, { "ribbon2", 1 })
  cloth:SetAllPoints()
  local mask = rib:CreateMaskTexture()
  mask:SetTexture(ns.MEDIA .. "RibbonMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  mask:SetAllPoints()
  cloth:AddMaskTexture(mask)
  for _, side in ipairs({ "LEFT", "RIGHT" }) do
    local e = UI.Solid(rib, "BORDER", "gold", 0.85)
    e:SetWidth(1); e:SetPoint("TOP" .. side); e:SetPoint("BOTTOM" .. side)
  end
  -- Gold along the cut too, from each lower corner up to the middle.
  local len, angle = math.sqrt((RIB_W / 2) ^ 2 + CUT ^ 2), math.atan2(CUT, RIB_W / 2)
  for _, side in ipairs({ -1, 1 }) do
    local e = UI.Solid(rib, "BORDER", "gold", 0.85)
    e:SetSize(len, 1)
    e:SetPoint("CENTER", rib, "BOTTOM", side * RIB_W / 4, CUT / 2)
    e:SetRotation(-side * angle)
  end
  local ribShadow = UI.GradientTex(rib, "BACKGROUND", "HORIZONTAL", { "000000", 0.35 }, { "000000", 0 }, -8)
  ribShadow:SetPoint("TOPLEFT", rib, "TOPRIGHT"); ribShadow:SetPoint("BOTTOMLEFT", rib, "BOTTOMRIGHT", 0, 12); ribShadow:SetWidth(5)
  rib.icon = UI.Round(rib, "OVERLAY", 22)
  rib.icon:SetPoint("TOP", 0, -24)
  UI.SetIcon(rib.icon, icon)
  return rib
end

-- A side panel as a bookmarked insert: a loose old page laid over the right page, a little in from the book's edges,
-- with its shadow, and a ribbon with the panel's icon hanging over its top edge like a bookmark (29 Oct 2026; it was a
-- strip glued to the book's right edge; the loose page since the check of 28 Nov 2026 19:09). It slides in as it opens.
-- Cut to what it holds (suggestion 7 of the check of 29 Nov 2026: Your Adventurers and the Inbox were a tall page over
-- most of the right page, often near empty): as tall as its rows and its list's room at their end, at most the page's
-- height (PANEL_TOP and PANEL_BOTTOM in from the book's edges), a longer list scrolling in it; wider than high, its page
-- lies on its side.
W.PANEL_TOP, W.PANEL_BOTTOM, W.PANEL_HEAD, W.PANEL_FOOT = 20, 16, 66, 16
local function fitPanel(p)
  local full = p:GetParent():GetHeight() - W.PANEL_TOP - W.PANEL_BOTTOM
  local h = math.min(full, W.PANEL_HEAD + (p.scroll.contentHeight or 0) + W.PANEL_FOOT)
  p:SetHeight(h)
  W.LayLoose(p, p:GetWidth() > h)
end
-- A side sheet lies on the page, the page whole under it (the owner's pick after the check of 29 Nov 2026 19:18,
-- suggestion 1, shot 98: "Fix this"; hiding what it covered left the Overview bare beside it): one veil over the book
-- under the sheet dims the page, what lies beside the sheet and under it, so the sheet reads as on top.
W.SHEET_VEIL = 0.45
local function buildPanel(area, key, def)
  local p = UI.Box(area, 2)
  p.layoutCover = true -- (the sheet lies over the page: the layout check leaves what is under it, Dev/Layout.lua)
  -- What the sheet covers dims under a veil, never hidden (W.SHEET_VEIL).
  p.veil = p:CreateTexture(nil, "BACKGROUND", nil, -8)
  p.veil:SetColorTexture(0, 0, 0, W.SHEET_VEIL)
  p.veil:SetAllPoints(area)
  p:SetPoint("TOPRIGHT", -22, -W.PANEL_TOP); p:SetWidth(380)
  p:SetHeight(area:GetHeight() - W.PANEL_TOP - W.PANEL_BOTTOM)
  p:SetFrameLevel(area:GetFrameLevel() + W.LAYER.panel)
  p:EnableMouse(true)
  p.page = W.LooseBox(p) and p.framePieces[22] or insertPaper(p)[1] -- (without the picture: the inserts' paper)
  local rib = W.Bookmark(p, ns.ICONS[def.icon or key])
  rib:SetPoint("TOPLEFT", p, "TOPLEFT", 22, 24) -- (over the loose page's torn top)
  p.ribbon = rib
  if p.loose then
    -- The boxes' title band, its gold title and round ✕ (the check of 29 Nov 2026 19:18, shots 112, 143, 162 and 256:
    -- plain ink beside the bookmark, two looks for one loose page); the bookmark hangs over it, inside its notched end.
    p.band = W.TitleBand(p, W.BAND_H, -4)
    rib:SetPoint("TOPLEFT", p, "TOPLEFT", W.BAND_IN + p.band.tip + 4, 24)
    p.title = W.BandTitle(p, p.band, W.BandRoom(p.band, 380, 34))
    p.close = UI.RoundButton(p, 24, "close", function() W:TogglePanel(key) end)
    p.close:SetPoint("RIGHT", p.band.ground, "RIGHT", -(p.band.tip + 4), 0)
    p:HookScript("OnShow", function() p.band:Paint() end)
  else
    p.title = UI.Text(p, 19, "ink", "title")
    p.title:SetPoint("TOPLEFT", 62, -16)
    p.close = UI.RoundButton(p, 30, "close", function() W:TogglePanel(key) end, "line", "page1", "ink2")
    p.close:SetPoint("TOPRIGHT", -14, -10)
  end
  p.title:SetText(def.title)
  -- Sliding in from the right as it opens (not with Reduce effects; W:TogglePanel plays it).
  local ag = p:CreateAnimationGroup()
  local at = ag:CreateAnimation("Translation"); at:SetOffset(40, 0); at:SetDuration(0); at:SetOrder(1)
  local hidden = ag:CreateAnimation("Alpha"); hidden:SetFromAlpha(0); hidden:SetToAlpha(0); hidden:SetDuration(0); hidden:SetOrder(1)
  local slide = ag:CreateAnimation("Translation"); slide:SetOffset(-40, 0); slide:SetDuration(0.2); slide:SetOrder(2)
  if slide.SetSmoothing then slide:SetSmoothing("OUT") end
  local fade = ag:CreateAnimation("Alpha"); fade:SetFromAlpha(0); fade:SetToAlpha(1); fade:SetDuration(0.2); fade:SetOrder(2)
  p.slideIn = ag
  p.scroll = UI.Scroll(p)
  p.scroll:SetPoint("TOPLEFT", 18, -W.PANEL_HEAD); p.scroll:SetPoint("BOTTOMRIGHT", -18, W.PANEL_FOOT)
  -- (Each panel's refresh ends in its list's height: the sheet takes it, then lays its list with its new view.)
  local setHeight = p.scroll.SetContentHeight
  function p.scroll.SetContentHeight(sf, h, exact)
    sf.contentHeight = exact and h or h + 24
    fitPanel(p)
    setHeight(sf, h, exact)
  end
  p.body = p.scroll.child
  p.body:SetWidth(344)
  p.width = 344
  p.key = key
  if def.build then def.build(p) end
  p:Hide()
  return p
end

---------------------------------------------------------------------------
-- Build (out of combat only) and show
---------------------------------------------------------------------------
-- A page's frame in the book, built and hidden (W:Build).
function W:NewPageFrame(def)
  local book = self.frame.book
  local pf = CreateFrame("Frame", nil, book)
  pf:SetAllPoints()
  pf.left = CreateFrame("Frame", nil, book.left)
  pf.left:SetPoint("TOPLEFT", 26, -78); pf.left:SetPoint("BOTTOMRIGHT", -26, 22)
  pf.right = CreateFrame("Frame", nil, book.right)
  pf.right:SetPoint("TOPLEFT", 26, -22); pf.right:SetPoint("BOTTOMRIGHT", -26, 22)
  if def.build then def.build(pf) end
  pf:Hide(); pf.left:Hide(); pf.right:Hide()
  return pf
end

function W:Build()
  if self.frame then return self.frame end
  local f = buildFrame()
  self.frame = f
  f.header = buildHeader(f)
  local body = CreateFrame("Frame", nil, f)
  body:SetPoint("TOPLEFT", 2, -(HEADER + 14)); body:SetPoint("BOTTOMRIGHT", -16, 16)
  body:SetSize(WIDTH - 18, HEIGHT - HEADER - 30)
  f.body = body
  f.nav = buildNav(body)
  f.area = CreateFrame("Frame", nil, body)
  f.area:SetPoint("TOPRIGHT"); f.area:SetPoint("BOTTOMRIGHT")
  f.area:SetSize(W.BOOK_W, W.BOOK_H)
  f.book = buildBook(f.area)
  -- Every page gets its frame now, so nothing is created later (for example during combat).
  for id, def in pairs(Pages.pages) do self.pageFrames[id] = self:NewPageFrame(def) end
  for key, def in pairs(self.panelDefs) do self.panels[key] = buildPanel(f.area, key, def) end
  self:BuildConfirm(f.area)
  ns.Book:Build(self, f)
  -- With Window: Book the cover moves the book too (the header does in both).
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function() if ns.Book:On() and not W:IsFullscreen() then f:StartMoving() end end)
  f:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    if ns.Book:On() and not W:IsFullscreen() then savePosition(f) end
  end)
  placeFrame(f)
  -- Hidden first: ApplyScale shows the dimmed screen with a shown book, and this build at login left it over the game
  -- in full screen with the book closed, dark and catching every click, until the book opened (1.2.1, 7 Nov 2026).
  f:Hide()
  self:ApplyScale()
  f:SetScript("OnShow", function()
    W:Rehome() -- (its pages back from a game window that closed under them)
    ns.News.tried = true -- (Since you were away's held page gets its next try, UI/News.lua)
    f.backdrop:SetShown(W:IsFullscreen())
    local book = ns.Book:On()
    if not book and not ns.Settings:Get("reduce") then f.openAnim:Stop(); f.openAnim:Play() end
    ns.Sound("open")
    W:Refresh()
    if book then ns.Book:Opened() end -- (its cover opens: UI/Book.lua, U341)
  end)
  f:SetScript("OnHide", function()
    f.backdrop:Hide()
    W:Unlift()
    ns.Book:Closed(W.aside)
    -- Stepped aside for the world map (UI/MapMark.lua): not closed by the player, so nothing below ends (an open side
    -- panel hides with the book and comes back with it).
    if W.aside then return end
    -- Closed by the player, also when it opened again over the map: the map's close does not bring it back (the review
    -- of 5218128: it came back unasked, and counted as Since you were away's next try).
    ns.MapMark.book = nil
    W:HidePanels(); ns.Sound("close")
    W:LeavePage(W.current)
    -- Closing the book ends watching another character's fellowship; it opens on your own next time.
    -- Closing it also ends the walkthrough (UI/Walkthrough.lua).
    local WT = ns.Watch
    if WT and WT.active then WT.active, WT.fid, WT.as, WT.demo = false, nil, nil, nil end
    if ns.Walkthrough and ns.Walkthrough.on then ns.Walkthrough:Stop() end
    -- Since you were away's part first (UI/News.lua: the login's wait ends, a page that showed waits no more), then
    -- Since last time starts over once you have seen it (Fellowship/Since.lua).
    ns.News:Closed(); ns.Since:Closed()
  end)
  -- A page turn (M20): the pages fade in from half when another page opens (not with Reduce effects).
  f.turn = {}
  for _, side in ipairs({ "left", "right" }) do
    local ag = f.book[side]:CreateAnimationGroup()
    local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(0.25); a:SetToAlpha(1); a:SetDuration(0.22)
    if a.SetSmoothing then a:SetSmoothing("OUT") end
    f.turn[side] = ag
  end
  return f
end

-- Plays the page turn: the sound, and the pages fading in; with Window: Book a leaf turning over, only when the tab
-- changes, the sound with it (from: the page it turns from).
function W:TurnPage(from)
  local f = self.frame
  if not f or not f:IsShown() then return end
  if ns.Book:On() then
    if ns.Book:Turn(from, self.current) then ns.Sound("page") end
    return
  end
  ns.Sound("page")
  if ns.Settings:Get("reduce") then return end
  for _, ag in pairs(f.turn or {}) do ag:Stop(); ag:Play() end
end

-- A question in the book with two buttons (for example before disbanding). The boxes' look (W:Overlay): the veil, the
-- loose page laid wide, its band with the fellowship's crest on it in place of a title (the check of 29 Nov 2026, shot
-- 261: Restore was still the old torn box), the question under it, and its action the one red button (shots 67 and
-- 261: "Undo clear" and Restore were light red words on a dark button, neither of the style guide's).
W.CONFIRM_BAND, W.CONFIRM_CREST = 34, 36
function W:BuildConfirm(area)
  local c = CreateFrame("Frame", nil, area)
  c:SetAllPoints()
  c:SetFrameLevel(area:GetFrameLevel() + W.LAYER.overlay)
  c:EnableMouse(true)
  W.Veil(c)
  local box = UI.Card(c, "gold")
  box.bgRole = "page1"
  box:Paint()
  c.top = 26 -- (where the question starts)
  if W.LooseBox(box, true) then
    c.band = W.TitleBand(box, W.CONFIRM_BAND, -4)
    -- The crest at the band's start, its title in the middle (the check of 29 Nov 2026 19:18, shots 67, 131 and 259:
    -- a band with the crest alone read as empty).
    c.crest = UI.Crest(box, W.CONFIRM_CREST, W.CONFIRM_CREST)
    c.crest:SetPoint("LEFT", c.band.ground, "LEFT", c.band.tip + 4, 0)
    c.crest:EnableMouse(false)
    c.title = W.BandTitle(box, c.band, W.BandRoom(c.band, 400, W.CONFIRM_CREST))
    c.top = W.CONFIRM_BAND + 14
  else
    UI.DialogFrame(box)
  end
  box.overBook = true
  box:SetSize(400, 150)
  box:SetPoint("CENTER")
  c.box = box
  c.text = UI.WrapText(box, 15, "ink", 360, "book")
  c.text:SetJustifyH("CENTER")
  c.text:SetPoint("TOP", 0, -c.top)
  c.ok = UI.TextButton(box, "", function() c:Hide(); if c.onOk then c.onOk() end end, "primary")
  c.ok:SetPoint("BOTTOMRIGHT", -20, 18)
  c.cancel = UI.TextButton(box, L.CANCEL, function() c:Hide() end, "plain")
  c.cancel:SetPoint("RIGHT", c.ok, "LEFT", -8, 0)
  c:Hide()
  c:HookScript("OnShow", function()
    if c.band then
      c.band:Paint()
      local f = W.Shown()
      c.crest:SetShown(f ~= nil)
      if f then c.crest:Set(f.color, f.emblem) end
    end
    ns.News:Yield()
  end)
  c:HookScript("OnHide", function() ns.News:ShowSoon() end)
  self.confirm = c
end

-- The title on a box's band: centred in the game's gold and the font of its dialogs' titles, at 15, else 13 if that
-- fits on one line, else on two (the check of 29 Nov 2026, shot 147: "Bosses needed for a clear: The Deadmi…" was cut).
W.BAND_TITLE = { 15, 13 }
-- The room for a centred title on band across a box boxW wide, with something endW wide inside each notched end.
function W.BandRoom(band, boxW, endW) return boxW - 2 * W.BAND_IN - 2 * (band.tip + 4 + endW + 6) end
function W.BandTitle(box, band, room)
  local fs = UI.Text(box, W.BAND_TITLE[1], "titleGold", "title", "CENTER")
  fs:SetPoint("CENTER", band.ground, "CENTER", 0, 0)
  fs:SetWidth(room)
  fs:SetShadowOffset(1, -1); fs:SetShadowColor(0, 0, 0, 1)
  local set = fs.SetText
  fs.SetText = function(self, t, ...)
    local path = self:GetFont()
    self:SetWordWrap(false)
    for _, size in ipairs(W.BAND_TITLE) do
      self:SetFont(path, size, "")
      set(self, t, ...)
      if self:GetUnboundedStringWidth() <= room then return end
    end
    self:SetWordWrap(true)
  end
  return fs
end

-- An overlay in the book: the veil (W.Veil) and a box in its middle. Returns the overlay (with .box). Built once per key.
-- bare: the box lays its own head (the letters of UI/News.lua), so no title band; its page lies on the box itself.
function W:Overlay(key, width, height, bare)
  self.overlays = self.overlays or {}
  local o = self.overlays[key]
  if o then return o end
  o = CreateFrame("Frame", nil, self.frame.area)
  o:SetAllPoints()
  o:SetFrameLevel(self.frame.area:GetFrameLevel() + W.LAYER.overlay)
  o:EnableMouse(true)
  W.Veil(o)
  o.box = UI.Card(o, "gold")
  o.box.bgRole = "page1"
  o.box:Paint()
  -- What's New in the game's dialog frame, as in the live build (the owner after the check of 29 Nov 2026, note 48);
  -- every other box on the Inbox's loose page, laid on its side where it is wider than high ("the parchment is the same
  -- as the inbox one, but horizontal"), its title on a band in the fellowship's colour (W.TitleBand; the brown ribbon
  -- before it looked "very bland", notes 62 and 154) and its ✕ at the band's end. (A box over the book is not a frame
  -- inside a page: Dev/Layout.lua.)
  if key == "news" or not W.LooseBox(o.box, width > height, bare and { x = 0, y = 0 } or nil) then UI.DialogFrame(o.box) end
  o.box.overBook = true
  o.box:SetSize(width, height)
  o.box:SetPoint("CENTER")
  if o.box.loose then
    -- (A box its caller makes taller than wide turns its page upright.)
    o.box:HookScript("OnSizeChanged", function(b, w, h) if (w > h) ~= b.looseWide then W.LayLoose(b, w > h) end end)
  end
  if o.box.loose and not bare then
    o.band = W.TitleBand(o.box, W.BAND_H, -4)
    o.title = W.BandTitle(o.box, o.band, W.BandRoom(o.band, width, 24))
    o.close = UI.RoundButton(o.box, 24, "close", function() o:Hide() end)
    o.close:SetPoint("RIGHT", o.band.ground, "RIGHT", -(o.band.tip + 4), 0) -- (inside the ribbon's notch)
    o:HookScript("OnShow", function() o.band:Paint() end)
  else
    o.title = UI.Text(o.box, 15, "ink", "title")
    o.title:SetPoint("TOPLEFT", 16, -14)
    o.close = UI.TextButton(o.box, L.CLOSE, function() o:Hide() end, "plain")
    o.close:SetPoint("TOPRIGHT", -12, -10)
  end
  o:Hide()
  if key ~= "news" then
    o:HookScript("OnShow", function() ns.News:Yield() end)
    o:HookScript("OnHide", function() ns.News:ShowSoon() end)
  end
  self.overlays[key] = o
  return o
end

-- A list to tick several things in: items = { { text, on, choose, value } }; onDone(ons, picks) with on/off per item
-- number when Done is clicked. An item with choose (dropdown options, { { label, value } }) has a dropdown under its
-- line, at value to start with; picks: what each was set to (WoW Forever's goals and their chapters, Journey Admin).
W.PICK_TOP, W.PICK_FOOT, W.PICK_LINE, W.PICK_TALL = 50, 52, 24, 56
function W:PickMany(title, items, onDone)
  if not self.frame or ns.Combat:InCombat() then return end
  local o = self:Overlay("many", 460, 470)
  if not o.scroll then
    o.scroll = UI.Scroll(o.box)
    o.scroll:SetPoint("TOPLEFT", 16, -W.PICK_TOP); o.scroll:SetPoint("BOTTOMRIGHT", -18, W.PICK_FOOT)
    -- A line as tall as what it holds, its dropdown too (the check of 29 Nov 2026, shot 154: a line 24 high with its
    -- dropdown hanging under it showed the last dropdown cut in half at the list's foot, UI.Whole judging the line).
    o.rows = UI.Pool(function()
      local r = CreateFrame("Button", nil, o.scroll.child)
      r:SetSize(418, W.PICK_LINE)
      r.box = r:CreateTexture(nil, "ARTWORK")
      r.box:SetSize(20, 20); r.box:SetPoint("TOPLEFT", 2, -2)
      r.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
      r.mark = UI.Check(r, 20)
      r.mark:SetPoint("TOPLEFT", 2, -2)
      r.text = UI.Text(r, 13, "ink")
      r.text:SetPoint("LEFT", r, "TOPLEFT", 28, -W.PICK_LINE / 2)
      local hl = r:CreateTexture(nil, "HIGHLIGHT")
      hl:SetPoint("TOPLEFT"); hl:SetPoint("TOPRIGHT"); hl:SetHeight(W.PICK_LINE); hl:SetColorTexture(1, 0.9, 0.6, 0.2)
      r:SetScript("OnClick", function() o.ons[r.i] = not o.ons[r.i]; r.mark:SetShown(o.ons[r.i]) end)
      r.dd = UI.Dropdown(r, 300, {}, function() return o.picks[r.i] end, function(v) o.picks[r.i] = v end)
      r.dd:SetPoint("TOPLEFT", r, "TOPLEFT", 28, -(W.PICK_LINE + 2))
      return r
    end)
    o.done = UI.TextButton(o.box, L.TOAST_DONE, function() o:Hide(); if o.onDone then o.onDone(o.ons, o.picks) end end, "primary")
    o.done:SetPoint("BOTTOMRIGHT", -16, 14)
  end
  o.title:SetText(title)
  o.onDone = onDone
  o.ons, o.picks = {}, {}
  local stack = UI.Stack(o.scroll.child)
  local shown = 0
  for i, item in ipairs(items) do
    local r = o.rows:Get(i)
    if not r then break end
    shown = i
    r.i = i
    o.ons[i] = item.on == true
    r.text:SetText(item.text)
    r.mark:SetShown(o.ons[i])
    o.picks[i] = item.value
    r.dd:SetShown(item.choose ~= nil)
    if item.choose then r.dd:SetOptions(item.choose) end
    local h = item.choose and W.PICK_TALL or W.PICK_LINE
    r:SetHeight(h)
    stack:Place(r, h, 0)
  end
  o.rows:HideFrom(shown + 1)
  -- (As tall as its lines, Done close under them: the bosses' box was half empty, shot 147.)
  o.scroll:SetContentHeight(stack.y, true)
  o.box:SetHeight(math.min(470, W.PICK_TOP + stack.y + 8 + W.PICK_FOOT))
  o:Show()
  return o
end

-- A text box to copy from or paste into. text = what to show (selected for copying); onOk(text) when okLabel
-- is clicked (nil: only Close). Returns the overlay (its .hint can show a problem).
function W:TextDialog(title, hint, text, okLabel, onOk)
  if not self.frame or ns.Combat:InCombat() then return end
  local BOX_H = 300
  local o = self:Overlay("text", 520, BOX_H)
  if not o.edit then
    o.hint = UI.WrapText(o.box, 12, "ink2", 488)
    o.hint:SetPoint("TOPLEFT", 16, -44)
    -- Its view a whole number of lines (the check of 29 Nov 2026 19:18, shot 151: the last line was cut in half), each
    -- line as high as the font lays it.
    local probe = o.box:CreateFontString(nil, "OVERLAY")
    probe:SetFont(Theme.FONT_BODY, 13, ""); probe:SetText("Ag"); probe:Hide()
    local line = (probe.GetLineHeight and probe:GetLineHeight()) or probe:GetStringHeight() or 15
    o.line = line
    local view = math.floor((BOX_H - 82 - 52 - 16) / line) * line
    local holder = UI.Card(o.box)
    holder:SetPoint("TOPLEFT", 16, -82); holder:SetPoint("TOPRIGHT", -16, -82); holder:SetHeight(view + 16)
    o.scroll = CreateFrame("ScrollFrame", nil, holder)
    o.scroll:SetPoint("TOPLEFT", 8, -8); o.scroll:SetPoint("TOPRIGHT", -8, -8); o.scroll:SetHeight(view)
    o.edit = CreateFrame("EditBox", nil, o.scroll)
    o.edit:SetMultiLine(true)
    o.edit:SetAutoFocus(false)
    o.edit:SetFont(Theme.FONT_BODY, 13, "")
    o.edit:SetWidth(460)
    Theme:TextColor(o.edit, "ink")
    -- Selected for copying, its words still in ink on a light gold, not grey on grey (the check of 29 Nov 2026, shot
    -- 151); a long one scrolls with the wheel (its last line was cut, out of reach).
    o.edit:SetHighlightColor(0.85, 0.66, 0.25, 0.35)
    o.edit:SetScript("OnEscapePressed", function() o:Hide() end)
    o.scroll:SetScrollChild(o.edit)
    o.scroll:EnableMouseWheel(true)
    o.scroll:SetScript("OnMouseWheel", function(sf, delta)
      local most = math.ceil(math.max(0, (o.edit:GetHeight() or 0) - (sf:GetHeight() or 0)) / line) * line
      sf:SetVerticalScroll(ns.Clamp(sf:GetVerticalScroll() - delta * line, 0, most)) -- (a line a step: whole lines)
    end)
    o.ok = UI.TextButton(o.box, "", function() if o.onOk then o.onOk(o.edit:GetText() or "") end end, "primary")
    o.ok:SetPoint("BOTTOMRIGHT", -16, 14)
  end
  o.title:SetText(title)
  o.hint:SetText(hint)
  o.hint:SetTextColor(Theme:RGBA("ink2"))
  o.edit:SetText(text or "")
  o.onOk = onOk
  o.ok:SetShown(onOk ~= nil)
  if okLabel then o.ok:SetLabel(okLabel) end
  o:Show()
  o.edit:SetFocus()
  if text and text ~= "" then o.edit:HighlightText() end
  return o
end

function W:Confirm(text, okLabel, onOk)
  if self.hosted then return ns.GameWays.Confirm(text, okLabel, onOk) end -- (the book's own question is in its window)
  local c = self.confirm
  if not c then return end
  if c.title then c.title:SetText(L.CONFIRM_TITLE:format(okLabel)) end
  c.text:SetText(text)
  c.ok:SetLabel(okLabel)
  c.onOk = onOk
  -- As tall as the question needs (it was a fixed box with empty space; seen in the UI tour), under the band.
  c.box:SetHeight(c.top + c.text:GetStringHeight() + 24 + 24 + 18)
  c:Show()
end

-- Build when allowed: right away, or after combat. then() runs once it is built.
function W:WhenBuilt(andThen)
  if self.frame then return andThen() end
  self.afterBuild = andThen
  if self.buildQueued then return end
  self.buildQueued = true
  Combat:AfterCombat(function()
    W.buildQueued = false
    W:Build()
    local fn = W.afterBuild
    W.afterBuild = nil
    if fn then fn() end
  end)
end

function W:IsOpen() return self.frame ~= nil and self.frame:IsShown() end

function W:Open(page)
  self:WhenBuilt(function()
    self:Unhost() -- (the pages come back to the book)
    -- Once per character: the setup guide (UI/Pages/Setup.lua).
    if not page and ns.SetupGuide and ns.SetupGuide:Pending() then page = "setup"; ns.SetupGuide.step = 1 end
    if page then
      -- "chronicle#session": a page and the tab it opens at (the session recap's toast); the page takes W.tab when
      -- it refreshes.
      local tab
      page, tab = page:match("^([^#]+)#?(.*)$")
      W.tab = tab ~= "" and tab or nil
      -- Opened to a page (a toast, a big moment, the minimap): from its top, also when it was the page already
      -- open (the Overview stayed half-scrolled after a chapter unlocked; seen in the tour).
      W.page = page
      local pf = W.pageFrames[page]
      if pf then pf.sel, pf.editing = nil, nil end
      if pf then UI.ScrollsToTop(pf) end
    end
    if W.frame:IsShown() then W:Refresh() else W.frame:Show() end
    -- The first tour's offer, when the book closed before it was answered (UI/Walkthrough.lua); then, once after an
    -- update, What's New over the book (UI/News.lua; it waits for the setup guide and the tour).
    if ns.char and ns.char.walkOffer and not ns.News.Dev() then ns.Walkthrough:OfferOnce() end
    -- Where it lives, once per character (U277): the sheet first; What's New waits for it.
    if ns.Lives then ns.Lives:AskIfDue() end
    ns.News:ShowSoon()
    -- A fellowship found again after lost saved data (Fellowship/Sync.lua): ask now.
    if ns.Sync and ns.Sync.restore then ns.Sync:OfferRestore() end
  end)
end

function W:Close() if self.frame then self.frame:Hide() end end

-- Part of the game (U312, SPEC §10.4; the owner, 22 Nov 2026: "I still like what we built in the book how it looks, we
-- just need to move/rezise structure so that it fits in the games menus"): the book's open pages, page and paper as in
-- the book, inside a game window's page of ours (holder), scaled to fit it; its window, header and sidebar stay out.
-- pages: the pages that open there ({ id = true }; a link to another opens the book). onLeave(): the book took them
-- back (it opened). False where they would be drawn under HOST_MIN of their size (unreadable; the Social window is
-- about 260 wide in WoW Forever, the check of 22 Nov 2026 10:21): the caller keeps its own view.
W.HOST_MIN, W.HOST_MAX = 0.7, 1.25
function W:HostScale(holder)
  local w, h = holder:GetWidth() or 0, holder:GetHeight() or 0
  return math.min(w / self.BOOK_W, h / self.BOOK_H, self.HOST_MAX)
end
local refits = setmetatable({}, { __mode = "k" }) -- our pages hooked for a new size
function W:Host(page, holder, pages, onLeave)
  local f = self.frame
  if not f or self:HostScale(holder) < self.HOST_MIN then return false end
  if not refits[holder] then
    refits[holder] = true
    holder:HookScript("OnSizeChanged", function() W:Refit(holder) end)
  end
  -- (Not closed by the player: nothing that ends with the book ends, as when it steps aside for the map.)
  if self:IsOpen() then self.aside = true; self:Close(); self.aside = nil end
  local h, book = self.hosted, f.book
  if h and h.holder ~= holder then self:Unhost() end
  h = self.hosted or { level = self.rehome and self.rehome.level or book:GetFrameLevel() }
  self.rehome = nil -- (still in a closed window's page: hosted again from there)
  h.holder, h.pages, h.onLeave = holder, pages, onLeave
  self.hosted = h
  book:SetParent(holder); book:Show() -- (hidden while it waited, W:Unhost)
  self:FitHosted()
  self.page = page
  local pf = self.pageFrames[page]
  if pf then pf.sel, pf.editing = nil, nil; UI.ScrollsToTop(pf) end
  self:DrawHosted()
  h.w, h.h = holder:GetWidth(), holder:GetHeight()
  return true
end
-- Its size and drawing order again (the window resized: the map maximized; its page lifted again). The whole of our
-- page, with none of its dark ground beside or under the book (the owner, 24 Nov 2026: "Size it so there are no black
-- bars"): drawn at the scale that fits, as wide and tall as our page at that scale; the extra width is margin beside
-- each page, as in full screen (W:PageInsets), the extra height longer lists. (A new size needs W:DrawHosted.)
function W:FitHosted()
  local h = self.hosted
  if not h then return end
  local book, s, GW = self.frame.book, math.max(self.HOST_MIN, self:HostScale(h.holder)), ns.GameWindows
  -- Over all its page holds: lifted, our page's inset kept the level it was made at and lay over the book (the map
  -- window empty in the check of 26 Nov 2026). No level left above them (levels end at 10000, and the book's lists
  -- need 100 above it): the strata above, low, as GW.Lift does (the review of 26 Nov 2026).
  local strata, top = GW.Topmost(h.holder, 1, nil, nil, { [book] = true })
  if top >= 9890 then strata, top = GW.Above(strata), 0 end
  book:SetFrameStrata(strata)
  book:SetFrameLevel(top + 1)
  book:ClearAllPoints()
  book:SetSize(math.max(self.BOOK_W, (h.holder:GetWidth() or 0) / s), math.max(self.BOOK_H, (h.holder:GetHeight() or 0) / s))
  book:SetScale(s)
  book:SetPoint("CENTER", h.holder, "CENTER", 0, 0)
end
-- Its window took a new size (the map maximized or small again): fitted again,
-- drawn again only at a new size (the window's resize and our page's both ask: the review of 24 Nov 2026 found two
-- redraws). Too small for the page now: the book at the page (§10.4).
function W:Refit(holder)
  local h = self.hosted
  if not h or h.holder ~= holder then return end
  if self:HostScale(holder) < self.HOST_MIN then
    return self:Open(self.current)
  end
  self:FitHosted()
  local w, ht = holder:GetWidth(), holder:GetHeight()
  if w ~= h.w or ht ~= h.h then h.w, h.h = w, ht; self:DrawHosted() end
end
-- The page alone (its header, sidebar and art stay in the book's window).
function W:DrawHosted()
  -- (The game's windows show your own fellowship: U378, ns.InScope.)
  if ns.char.friendOf and ns.scope ~= "home" then return ns.InScope("home", self.DrawHosted, self) end
  local ctx, page = Pages:Context(), self.page
  if self.current and self.current ~= page then self:LeavePage(self.current) end
  self.current = page
  Theme:SetAccent(Pages:Accent(page, ctx))
  self:PlacePage(page, ctx)
  ns.Book:Lent()
end
-- The book's pages back in its window (holder: only when they are there). Moved back while hidden (the map closed
-- under them), the book's text kept the host's scale until a reload: 10% small at 4K (the check of 26 Nov 2026); moved
-- while its page shows (the book opened from it), it was right. So hidden, the move waits for the book to show
-- (W:Rehome), and the texts of the pages it held are set again at their size. Meanwhile the book hides: that window
-- shown again too small for the page drew it over its rows (the review of 26 Nov 2026).
function W:Unhost(holder)
  local h = self.hosted
  if not h or (holder and h.holder ~= holder) then return end
  self.hosted = nil
  self.rehome = { level = h.level, redraw = not h.holder:IsVisible() and h.pages }
  if self.rehome.redraw then self.frame.book:Hide() else self:Rehome() end
  self:LeavePage(self.current)
  if h.onLeave then h.onLeave() end
end
-- A text set again at its size (a size up and back: the same size alone may be kept as it is); each under fr, an edit
-- box's own too.
local function again(r)
  local path, size, flags = r:GetFont()
  if path and size then r:SetFont(path, size + 1, flags or ""); r:SetFont(path, size, flags or "") end
end
local function redrawText(fr)
  if fr:GetObjectType() == "EditBox" then again(fr) end
  for _, r in ipairs({ fr:GetRegions() }) do if r:GetObjectType() == "FontString" then again(r) end end
  for _, c in ipairs({ fr:GetChildren() }) do redrawText(c) end
end
function W:Rehome()
  local r, f = self.rehome, self.frame
  if not r then return end
  self.rehome = nil
  f.book:Show()
  f.book:SetParent(f.area)
  f.book:SetScale(1)
  f.book:SetFrameStrata(f.area:GetFrameStrata())
  f.book:SetFrameLevel(r.level)
  self:AnchorBook()
  if not r.redraw then return end
  again(f.book.title); again(f.book.sub)
  for id in pairs(r.redraw) do
    local pf = self.pageFrames[id]
    if pf then redrawText(pf); redrawText(pf.left); redrawText(pf.right) end
  end
end

-- The book over a game window it opened from (our page on the map, the game's Settings): raised to a strata (and a
-- level only where no strata is left above) for as long as that window shows, then its own again (W:Unlift: when it
-- hides, or the book does). Raised by level, its own overlays and lists (100 and more above it) had no levels left, as
-- they end at 10000: Pick from your quests opened blank (the check of 22 Nov 2026 10:08, the book at 9895 after the map).
local unlifts = setmetatable({}, { __mode = "k" }) -- the windows hooked (nothing written on the game's own)
function W:Lift(strata, level, over)
  local f = self.frame
  f.lifted = f.lifted or { f:GetFrameStrata(), f:GetFrameLevel() }
  f:SetFrameStrata(strata)
  if level then f:SetFrameLevel(math.min(level, 9900)) end
  if over and not unlifts[over] then
    unlifts[over] = true
    over:HookScript("OnHide", function() W:Unlift() end)
  end
end
function W:Unlift()
  local f, was = self.frame, self.frame and self.frame.lifted
  if not was then return end
  f.lifted = nil
  f:SetFrameStrata(was[1]); f:SetFrameLevel(was[2])
end

function W:Toggle()
  if self:IsOpen() then self:Close() else self:Open() end
end

-- Opening a page from the sidebar starts it fresh (for example the Hero list, not the last inspected Hero).
-- tab: a page's tab to open it on (the Chapter page's line for later dungeons opens the Quests page's Dungeon quests).
function W:ShowPage(id, tab)
  local h = self.hosted
  if h and not h.pages[id] then
    -- (A page the game window does not hold: the book opens at it.)
    local pf = self.pageFrames[id]
    if pf and tab then pf.tab = tab end
    return self:Open(id)
  end
  local from = self.current
  local turned = id ~= from
  self.page = id
  local pf = self.pageFrames[id]
  if pf then pf.sel, pf.editing = nil, nil end
  if pf and tab then pf.tab = tab end
  if pf and turned then UI.ScrollsToTop(pf) end
  self:Refresh()
  if turned then self:TurnPage(from) end
end

-- A page that keeps something going while it shows (Settings: moving the toast) ends it when another page opens or
-- the book closes.
function W:LeavePage(id)
  local def = id and Pages:Get(id)
  if def and def.leave and self.pageFrames[id] then def.leave(self.pageFrames[id]) end
end

-- Settings is a page (29 Oct 2026; it was a side panel): the gear opens it and, pressed again, goes back to the page
-- you came from, as the page's Back does.
function W:OpenSettings()
  self:HidePanels()
  if self.current ~= "settings" then self.beforeSettings = self.page end
  if self:IsOpen() then self:ShowPage("settings") else self:Open("settings") end
end

function W:CloseSettings()
  local back = self.beforeSettings
  self.beforeSettings = nil
  self:ShowPage(back ~= "settings" and back or "overview")
end

function W:ToggleSettings()
  if self:IsOpen() and self.current == "settings" then self:CloseSettings() else self:OpenSettings() end
end

function W:HidePanels()
  for key, p in pairs(self.panels) do
    if p:IsShown() then
      p:Hide()
      local def = self.panelDefs[key]
      if def.hide then def.hide(p) end
    end
  end
  self.openPanel = nil
  self:CoverEar()
end

-- The book's folded corner at the right page's foot lies under a side sheet with the page's words (the check of 29 Nov
-- 2026, shots 98, 112, 143 and 162: through the loose page's curled corner it showed as a cream triangle); back once
-- the sheet goes. (Book only: in Frame, and on pages lent to a game window, there are none.)
function W:CoverEar()
  local B = ns.Book
  if self.hosted or not (B and B.ears and B:On()) then return end
  if self.openPanel then B.ears.right:Hide() else B:RefreshEars(Pages:NavItem(self.current)) end
end

-- Opens a side panel (only one at a time); the same button closes it again.
function W:TogglePanel(key, forceOpen)
  local open = self.openPanel == key and not forceOpen
  self:HidePanels()
  if open then return end
  local p = self.panels[key]
  if not p then return end
  self.openPanel = key
  p:Show()
  self:CoverEar()
  if not ns.Settings:Get("reduce") then p.slideIn:Stop(); p.slideIn:Play() end
  local def = self.panelDefs[key]
  if def.refresh then def.refresh(p) end
end

function W:OpenPanel(key)
  self:Open()
  self:WhenBuilt(function() W:TogglePanel(key, true) end)
end

---------------------------------------------------------------------------
-- Refresh: puts the current state into the window
---------------------------------------------------------------------------
-- The header's name, its text set: 28, smaller until it fits room on its one line, at 16 at least (the owner, 26 Nov
-- 2026: shrink to fit; 48 letters were cut on every page). In Frame and in Book (B:RefreshHead).
function W.FitName(fs, room)
  local path, _, flags = fs:GetFont()
  local size = 28
  fs.fits = true
  fs:SetFont(path, size, flags or "")
  while size > 16 and fs:GetUnboundedStringWidth() > room do
    size = size - 1
    fs:SetFont(path, size, flags or "")
  end
end
-- The gap between the crest and the name: a picture crest is wider than the shield, the name keeps clear of it.
function W.CrestGap(ctx)
  return ctx.inFellow and ns.Emblems:Picture(ctx.emblem) ~= nil and ns.Emblems:Has(ctx.emblem) and 24 or 10
end

function W:RefreshHeader(ctx)
  local h = self.frame.header
  local name, chip = Pages:Header(ctx)
  local dx = self:HeaderShift()
  h.crest:ClearAllPoints()
  h.crest:SetPoint("TOPLEFT", h, "TOPLEFT", 96 + dx, -17)
  h.crest:SetShown(ctx.inFellow)
  if ctx.inFellow then h.crest:Set(ctx.color, ctx.emblem) end
  h.name:ClearAllPoints()
  if ctx.inFellow then h.name:SetPoint("LEFT", h.crest, "RIGHT", W.CrestGap(ctx), 0) else h.name:SetPoint("TOPLEFT", h, "TOPLEFT", 98 + dx, -20) end
  local mine = W:ShowsMine()
  h.name:SetWidth(520)
  h.name:SetText(name)
  W.FitName(h.name, mine and 520 - W.MINE_W - 6 or 520)
  W:PlaceMine(mine)
  h.chip.text:SetText(chip)
  h.chip:SetWidth(h.chip.text:GetStringWidth() + 20)
  h.chip:Show() -- (Book hides it outside a fellowship: B:RefreshHead, after this)
  h.chip:ClearAllPoints()
  h.chip:SetPoint("TOPLEFT", h, "TOPLEFT", (ctx.inFellow and 96 or 98) + dx, ctx.inFellow and -58 or -54)
  local n = ns.Inbox and ns.Inbox:Count() or 0
  h.inbox.badge:SetCount(n)
  h.help:SetShown(ns.Walkthrough:HasHelp(self.current) and ns.Walkthrough:HelpShows())
  -- Welcome's right page is Your characters: no button for the same list over it (U306).
  local chars = self.current ~= "welcome"
  h.chars:SetShown(chars)
  if not chars and self.openPanel == "characters" then self:HidePanels() end
  local left = chars and h.chars or h.inbox
  h.help:ClearAllPoints(); h.help:SetPoint("RIGHT", left, "LEFT", -8, 0)
  h.bug:ClearAllPoints()
  h.bug:SetPoint("RIGHT", h.help:IsShown() and h.help or left, "LEFT", -8, 0)
end

function W:RefreshNav(ctx, page)
  local f = self.frame
  -- (On your own, Welcome, Found and Join lie on the whole width as without a fellowship: U241.)
  local nav = (ctx.solo and (page == "welcome" or page == "create" or page == "join")) and {} or Pages:Nav(ctx)
  f.nav:SetShown(#nav > 0)
  f.area:ClearAllPoints()
  f.area:SetPoint("TOPRIGHT"); f.area:SetPoint("BOTTOMRIGHT")
  f.area:SetPoint("LEFT", f.body, "LEFT", #nav > 0 and (178 + 4) or 16, 0)
  for _, b in pairs(self.navItems) do b:Hide() end
  for _, g in ipairs(self.navGroups) do g:Hide() end
  local y, count = 0, 0
  for _, group in ipairs(nav) do count = count + #group.items end
  -- (A taller book in full screen has a taller sidebar.)
  local space = NAV_SPACE + math.max(0, f:GetHeight() - HEIGHT)
  local rowH = math.min(NAV_ROW, math.floor((space - #nav * GROUP_H + 9) / math.max(1, count)) - 2)
  for gi, group in ipairs(nav) do
    local g = self.navGroups[gi]
    g:ClearAllPoints(); g:SetPoint("TOPLEFT", f.nav, "TOPLEFT", 0, y); g:Show()
    g.text:SetText(group.label)
    y = y - 17
    for _, id in ipairs(group.items) do
      local b = self.navItems[id]
      local def = Pages:Get(id)
      b.label:SetText(group.labels and group.labels[id] or def and def.label or id)
      b.badge:SetCount(def and def.badge and def.badge(ctx) or 0)
      b:SetHeight(rowH)
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", f.nav, "TOPLEFT", 0, y); b:Show()
      -- A tab of a page (Manage's) marks the page's entry.
      local active = id == Pages:NavItem(page)
      b.ribbon:SetShown(active); b.edge:SetShown(active); b.redEdge:SetShown(active)
      b.label:SetTextColor(Theme:RGBA(active and "goldText" or "sideInk"))
      y = y - (rowH + 2)
    end
    y = y - 9
  end
  -- Window: Book: the entries as ribbons (UI/Book.lua), the pages on the whole width; the book as wide as they need.
  if ns.Book:On() then
    f.nav:Hide()
    f.area:ClearAllPoints(); f.area:SetAllPoints(f.body)
    if (#nav == 0) ~= (self.wideBook or false) then self.wideBook = #nav == 0; self:ApplyScale(true) end
    ns.Book:RefreshRibbons(nav, page, ctx)
  end
end

function W:RefreshArt(page)
  local f = self.frame
  local head, bg = Pages:Art(page, Theme:Horde())
  local h = f.header
  -- (In Book the header is Frame's too, its picture across the top of the pages: the owner's pick after the check of
  -- 29 Nov 2026, "Do the same as in the Frame option"; the page backgrounds stay Frame's.)
  local book = ns.Book:On()
  -- (In Book inside its slim brass rim: B:InsetHead.)
  local w = book and f:GetWidth() - 2 * (ns.Book.SIDE - ns.Book.HEAD_OUT + ns.Book.HEAD_INSET) or f:GetWidth() - 4
  local hh = book and ns.Book.HEAD - ns.Book.HEAD_INSET or HEADER - 2
  h.art:SetShown(head ~= nil)
  if head == Pages.ART.land then
    -- The journey pages show the current chapter's own picture.
    local fs = ns.Fellowship:Current()
    Pages:SetChapterArt(h.art, fs and Pages:ArtOf(fs, ns.Journey:CurrentIndex(fs)), w, hh, 0.4)
  elseif head then
    h.art:SetTexture(ns.MEDIA .. head[1])
    UI.Cover(h.art, head[2], w, hh, 0.4)
  end
  f.bgArt:SetShown(bg ~= nil and not book)
  if bg and not book then
    f.bgArt:SetTexture(ns.MEDIA .. bg[1])
    UI.Cover(f.bgArt, bg[2], w, f:GetHeight() - 4, 0.5)
  end
end

-- The shared page title sits on the left page ("left"), the right page ("right"), across the whole sheet ("both",
-- for the flat tool pages) or is hidden ("none") when the page draws its own headings (as Welcome and the Chapter page).
-- A book wider than drawn (full screen) keeps each page at the width it was laid out for: the extra width is margin,
-- on both sides of each page of the open book; on the flat sheet the two halves stay together in its middle (Journey
-- Admin's chapter plate runs across both).
-- No ink on the parchment's printed art (the owner after the check of 29 Nov 2026, note 116). The left page's head
-- lies in the middle of the printed band, from the page's top to the corner arcs' feet (the owner during the check of
-- 30 Nov 2026: "Move them down just a bit in the header so that they are in the middle of that texture"; from the
-- check of 29 Nov 2026 19:18 it started at HEAD_TOP, as high as the right page's top), its words straight on the band
-- of runes and the corner art, light and outlined as words on a picture are (the owner stopped that check: the plate
-- behind them "was in conflict with the textures"; their pick "Light, outlined"; W.HeadOnArt). Its divider and what is under it still below the corner arcs
-- (UI.PAGE_ARCS), never lower than before. The right page's top and the flat sheet are clean paper, their heads in
-- ink. The lists end above each page's printed foot: the right page's flourish and the flat sheet's (UI.PAGE_FOOT), the
-- left page's torn edge (UI.LEFT_FOOT).
-- A page of its own head ("none") starts under the corner arcs, unless it says otherwise (def.top): "head" lays its head
-- from HEAD_TOP, its words outlined by the page itself (the Chapter page; the Adventurers' list), "page" from the page's
-- top (Welcome: its logo is a picture, laid over the band as the game lays its own). def.top may be a function of the
-- page's frames (one view of a page may have its head at the top, another not).
W.HEAD_TOP, W.HEAD_PAD = 22, 8
function W:PageHeight()
  local h = self.frame.book.left:GetHeight()
  return (h and h >= 300) and h or self.BOOK_H - 6 -- (the drawn page, where the game has not placed it yet)
end
local function pageWidth(book)
  local w = book.left:GetWidth()
  return (w and w >= 300) and w or math.floor(W.BOOK_W / 2) - 4
end
local function topOf(def, pf)
  local at = def.top
  if type(at) == "function" then at = at(pf) end
  return at
end
-- fs on the left page's printed art (on): outlined in light (light: the title's gold, a line's white), as words on a
-- picture are (UI.Outlined); off: back in its ink on clean paper. Kept through a theme change.
function W.HeadOnArt(fs, on, light, ink)
  on = on and true or false
  if fs.onArt == nil then
    Theme:Register(function() if fs.onArt ~= nil then fs:SetTextColor(Theme:RGBA(fs.onArt and fs.artLight or fs.artInk)) end end)
  end
  fs.artLight, fs.artInk = light, ink
  if fs.onArt ~= on then
    fs.onArt = on
    local file, size = fs:GetFont()
    fs:SetFont(file, size, on and (size >= 16 and "THICKOUTLINE" or "OUTLINE") or "")
    fs:SetShadowOffset(on and 1 or 0, on and -1 or 0); fs:SetShadowColor(0, 0, 0, on and 1 or 0)
  end
  fs:SetTextColor(Theme:RGBA(on and light or ink))
end
function W:PlaceTitle(page, mode, ctx)
  local book, pf, def = self.frame.book, self.pageFrames[page], Pages:Get(page) or {}
  local side = mode == "right" and book.right or book.left
  local title, sub = Pages:Titles(page, ctx)
  local onArt = mode == "left" and not self:IsFlat()
  W.HeadOnArt(book.title, onArt, "titleGold", "ink")
  W.HeadOnArt(book.sub, onArt, "white", "ink2")
  book.title:SetText(title)
  book.sub:SetText(sub or "")
  for _, t in ipairs({ book.title, book.sub, book.divider }) do t:SetShown(mode ~= "none") end
  -- The insets of the left page (outer, at the spine) and of the right page (at the spine, outer).
  local lo, li, ri, ro = self:PageInsets()
  local H = self:PageHeight()
  local clear = math.floor(UI.PAGE_ARCS * H + 0.5)
  -- Where the title starts and where its divider may be at the highest; then the divider under the title and subtitle
  -- (on the left page under the corner arcs too).
  local top, low, pad = W.HEAD_TOP, 66, 0
  if mode == "both" then top = 25 elseif mode == "left" then low, pad = clear, W.HEAD_PAD end
  local pw = pageWidth(book)
  local wide = mode == "both" and (2 * pw + 2 - lo - ro) or (pw - (mode == "right" and ri + ro or lo + li))
  book.sub:SetWordWrap(true)
  book.sub:SetWidth(math.max(1, wide))
  local th = book.title:GetStringHeight() or 20
  local sh = (sub or "") ~= "" and (book.sub:GetStringHeight() or 0) + 4 or 0
  if onArt then top = math.max(top, math.floor((clear - th - sh) / 2)) end -- (the band's middle)
  local divY = math.max(low, top + th + sh + pad + 6)
  book.title:ClearAllPoints()
  book.divider:ClearAllPoints()
  if mode == "both" then
    book.title:SetPoint("TOP", book, "TOP", 0, -top)
    book.divider:SetPoint("TOPLEFT", book.left, "TOPLEFT", lo, -divY)
    book.divider:SetPoint("TOPRIGHT", book.right, "TOPRIGHT", -ro, -divY)
  else
    local right = mode == "right"
    book.title:SetPoint("TOP", side, "TOP", 0, -top)
    book.divider:SetPoint("TOPLEFT", side, "TOPLEFT", right and ri or lo, -divY)
    book.divider:SetPoint("TOPRIGHT", side, "TOPRIGHT", -(right and ro or li), -divY)
  end
  if pf then
    local under = divY + 12 -- (under the title's divider)
    local at = topOf(def, pf)
    local own = at == "page" and 22 or (at == "head" and W.HEAD_TOP or clear) -- (a page of its own head)
    -- (The foot is measured on the book; the pages lie 3 inside it: buildBook.)
    local foot = math.ceil(UI.PAGE_FOOT * math.max(book:GetHeight() or 0, self.BOOK_H)) - 3
    local lfoot = book.flat == true and foot or math.max(22, math.floor(UI.LEFT_FOOT * H + 0.5))
    local rfoot = foot
    pf.left:ClearAllPoints()
    pf.left:SetPoint("TOPLEFT", book.left, "TOPLEFT", lo, (mode == "left" or mode == "both") and -under or -own)
    pf.left:SetPoint("BOTTOMRIGHT", book.left, "BOTTOMRIGHT", -li, lfoot)
    pf.right:ClearAllPoints()
    pf.right:SetPoint("TOPLEFT", book.right, "TOPLEFT", ri, (mode == "right" or mode == "both") and -under or -22)
    pf.right:SetPoint("BOTTOMRIGHT", book.right, "BOTTOMRIGHT", -ro, rfoot)
  end
end

-- The pages' insets in the book: left page outer and at the spine, right page at the spine and outer. 26 as drawn;
-- a wider book (full screen, or filling a game window: W:FitHosted) adds its extra width. On the flat sheet (the spell
-- book's right page across it) the halves keep FLAT_EDGE from its edges, clear of the printed rules rising from its
-- foot there ("/jtf photo" ran into the left one, the check of 29 Nov 2026, shot 171), each half as wide as a page and
-- the gutter between them FLAT_GAP; a wider sheet's extra width is margin outside them. A wide flat page (Journey
-- Admin, U94) takes the extra width itself.
W.FLAT_EDGE = 40
W.FLAT_GAP = 2 * (52 - W.FLAT_EDGE)
function W:PageInsets()
  local wider = self.hosted and self.frame.book:GetWidth() - self.BOOK_W or self.frame:GetWidth() - (self:Drawn())
  local e = math.max(0, math.floor(wider / 2))
  local inner = W.FLAT_GAP / 2
  if self.frame.book.flat and self.frame.book.wide then return W.FLAT_EDGE, inner, inner, W.FLAT_EDGE end
  if self.frame.book.flat then return W.FLAT_EDGE + e, inner, inner, W.FLAT_EDGE + e end
  local a, b = math.floor(e / 2), math.ceil(e / 2)
  return 26 + a, 26 + b, 26 + b, 26 + a
end

-- The book on its area (the pages under the header in Book as in Frame since the check of 29 Nov 2026).
function W:AnchorBook()
  local f = self.frame
  if self.hosted then return end
  f.book:ClearAllPoints()
  f.book:SetAllPoints(f.area)
end

-- The current page lies on the flat sheet (a tool page: Journey Admin, Settings).
function W:IsFlat() return self.frame ~= nil and self.frame.book.flat == true end

function W:Refresh()
  -- The book shows the fellowship it is turned to, whoever asks it to draw (U378: F:Current outside any scope; your
  -- own, or the one you are a Friend of while My fellowships picked it).
  if ns.char.friendOf and ns.scope ~= nil and not self.hosted then return ns.InScope(nil, self.Refresh, self) end
  self.drawn = (self.drawn or 0) + 1 -- (T:Click: did a toast's page draw?)
  if self.hosted then return self:DrawHosted() end
  if not self:IsOpen() then return end
  -- Watching another character's fellowship: the pages draw as that character (Fellowship/Watch.lua). The side
  -- panels (settings, inbox, characters) stay yours.
  local WT = ns.Watch
  if WT and WT.active and WT:Fellowship() then
    WT.rendering = true
    local ok, err = pcall(self.Draw, self)
    WT.rendering = false
    if not ok then error(err, 0) end
  else
    if WT and WT.active then WT.active, WT.fid, WT.as, WT.demo = false, nil, nil, nil end
    self:Draw()
  end
  self:RefreshWatchBar()
  self:RefreshTrialBar()
  ns.News:Refill() -- (Since you were away, when it is up: the news that came in)
  if self.openPanel then
    local pdef = self.panelDefs[self.openPanel]
    if pdef.refresh then pdef.refresh(self.panels[self.openPanel]) end
  end
end

-- The bar while watching: whose fellowship you are viewing, how fresh, and the way back; its tooltip says what you may
-- do there (answer its Gatherings and plan runs as that character, the owner's pick after the check of 28 Nov 2026,
-- kept on 29 Nov 2026: so the words no longer say "read only" flatly). Not your own at a glance: in Frame
-- the header under a cool moonlit veil, in Book the cover silver-blue (B.Leather). The bar is a dark ribbon on the
-- leather, one line in the game's gold and light words, Back to your own at its end (the owner's pick after the check
-- of 29 Nov 2026, suggestion 6: the black box's lines were about 9 px, its kicker grey on black, shot 252). Only as wide
-- as its words; too narrow for how fresh, that goes to its tooltip.
W.WATCH_TEXT = "A9C8E8"
W.WATCH_DYE = { 0.13, 0.17, 0.27 } -- the ribbon's cloth: dark, in the watching leather's cool hue
W.WATCH_FRAME_W = 640 -- Frame: the most the bar takes in the header's middle
function W:RefreshWatchBar()
  local WT, h = ns.Watch, self.frame and self.frame.header
  -- (Not for the walkthrough's sample fellowship: the guide card says what it is.)
  local on = WT and WT.active and not WT.demo and WT:Fellowship() ~= nil
  local bar = self.watchBar
  if not bar then
    if not on or Combat:InCombat() then return end
    h.watchVeil = h:CreateTexture(nil, "BACKGROUND", nil, 3)
    h.watchVeil:SetAllPoints()
    UI.SetGradient(h.watchVeil, "HORIZONTAL", { 0.06, 0.12, 0.24, 0.6 }, { 0.12, 0.24, 0.42, 0.42 })
    local B = ns.Book
    bar = CreateFrame("Frame", nil, h)
    bar:SetSize(W.WATCH_FRAME_W, B.TAG_H)
    bar:SetPoint("TOP", h, "TOP", 60, -12)
    bar:SetFrameLevel(h:GetFrameLevel() + 20)
    bar.cloth = B.Tag(bar)
    for i = 3, 4 do bar.cloth[i]:SetVertexColor(unpack(W.WATCH_DYE)) end
    bar.icon = UI.Round(bar, "OVERLAY", 20)
    UI.SetIcon(bar.icon, ns.ICONS.watch)
    bar.title = UI.Text(bar, 13, "titleGold", "title")
    bar.title:SetShadowOffset(1, -1); bar.title:SetShadowColor(0, 0, 0, 1)
    bar.line = UI.Text(bar, 13, W.WATCH_TEXT, "body")
    bar.line:SetShadowOffset(1, -1); bar.line:SetShadowColor(0, 0, 0, 1)
    -- Back to your own: a light link at the ribbon's end.
    local back = CreateFrame("Button", nil, bar)
    back.text = UI.Text(back, 13, "goldText", "title")
    back.text:SetPoint("CENTER")
    back.text:SetShadowOffset(1, -1); back.text:SetShadowColor(0, 0, 0, 1)
    local hl = back:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(); hl:SetColorTexture(1, 0.9, 0.6, 0.12)
    back:SetScript("OnClick", function() ns.Watch:Close() end)
    bar.back = back
    -- Pointing at the words: how fresh, always (also where the line has no room for it), and what you may do here.
    bar.hit = CreateFrame("Frame", nil, bar)
    bar.hit:EnableMouse(true)
    UI.Tooltip(bar.hit, function() return bar.tip and (bar.tip .. "\n" .. bar.can) or bar.can end)
    self.watchBar = bar
  end
  bar:SetShown(on)
  -- (Book: the cover itself turns silver-blue instead, B.Leather; the band over the header "looks like shit".)
  h.watchVeil:SetShown(on and not ns.Book:On())
  if ns.Book:On() and bar.wasOn ~= on then bar.wasOn = on; Theme:Apply() end
  if on and WT.friend then
    -- A fellowship you are a Friend of (U378, My fellowships): yours, live, so no freshness.
    local home = ns.Fellowship:Home()
    bar.title:SetText(L.FRIENDOF_TITLE)
    bar.tip, bar.can = nil, L.FRIENDOF_RIBBON_TIP:format(WT:Fellowship().name, home and home.name or "")
    bar.line:SetText("")
    bar.back.text:SetText(L.WATCH_BACK .. " ›")
  elseif on then
    local f = WT:Fellowship()
    bar.title:SetText(L.WATCH_TITLE:format(ns.Short(WT.as)))
    bar.tip = WT:Freshness(f)
    bar.can = L.WATCH_CAN:format(ns.Short(WT.as))
    bar.line:SetText(L.WATCH_SEP .. bar.tip)
    bar.back.text:SetText(L.WATCH_BACK .. " ›")
  end
  -- Frame: in the header's middle. Book: on the cover's top edge over the pages (B:PlaceWatchBar, which lays it).
  if not (ns.Book:On() and ns.Book:PlaceWatchBar()) then
    bar:ClearAllPoints()
    bar:SetSize(W.WATCH_FRAME_W, ns.Book.TAG_H)
    bar:SetPoint("TOP", h, "TOP", 60, -12)
    if on then self:LayWatchBar() end
  end
end

-- The ribbon's words in the bar's middle and the cloth under them, as wide as they are (TAG_END more at each end).
function W:LayWatchBar()
  local bar, B = self.watchBar, ns.Book
  if not (bar and bar:IsShown()) then return end
  local w = bar:GetWidth()
  bar.back:SetSize(math.ceil(bar.back.text:GetUnboundedStringWidth()) + 10, B.TAG_H - 8)
  local titleW = math.ceil(bar.title:GetUnboundedStringWidth())
  local fixed = 20 + 6 + titleW + 12 + bar.back:GetWidth()
  local room = w - 2 * B.TAG_END - fixed
  local lineW = math.min(math.ceil(bar.line:GetUnboundedStringWidth()), math.max(0, room))
  -- (Too narrow for how fresh: its tooltip says it.)
  bar.line:SetShown(lineW >= 80)
  if not bar.line:IsShown() then lineW = 0 end
  bar.line:SetWidth(math.max(1, lineW))
  local cw = fixed + lineW
  local x = math.floor((w - cw) / 2)
  bar.icon:ClearAllPoints(); bar.icon:SetPoint("LEFT", bar, "LEFT", x, 0)
  bar.title:ClearAllPoints(); bar.title:SetPoint("LEFT", bar, "LEFT", x + 26, 0)
  bar.line:ClearAllPoints(); bar.line:SetPoint("LEFT", bar, "LEFT", x + 26 + titleW, 0)
  bar.back:ClearAllPoints(); bar.back:SetPoint("LEFT", bar, "LEFT", x + cw - bar.back:GetWidth(), 0)
  bar.hit:ClearAllPoints()
  bar.hit:SetPoint("LEFT", bar, "LEFT", x, 0); bar.hit:SetSize(cw - bar.back:GetWidth() - 12, B.TAG_H)
  B.LaySpan(bar.cloth, bar, w / 2, math.ceil(cw / 2) + B.TAG_END, 0)
end

-- The warning across the header on a trial account in a fellowship (ns.Trial): the others will not hear this one.
function W:RefreshTrialBar()
  local h = self.frame and self.frame.header
  local on = ns.Trial() and ns.Fellowship:Real() ~= nil and not (self.watchBar and self.watchBar:IsShown())
  local bar = self.trialBar
  if not bar then
    if not on or Combat:InCombat() then return end
    bar = UI.Box(h, 1, "dark", 0.82, "B0321E", 0.9)
    bar:SetSize(470, 58)
    bar:SetPoint("TOP", h, "TOP", 60, -8)
    bar:SetFrameLevel(h:GetFrameLevel() + 20)
    bar.title = UI.Text(bar, 11, "gold", "body")
    bar.title:SetPoint("TOPLEFT", 12, -8)
    bar.title:SetText(L.TRIAL_T:upper())
    bar.line = UI.WrapText(bar, 12, "chipText", 446, "body")
    bar.line:SetPoint("TOPLEFT", bar.title, "BOTTOMLEFT", 0, -3)
    bar.line:SetText(L.TRIAL_BAR)
    self.trialBar = bar
  end
  bar:SetShown(on)
end

function W:Draw()
  local ctx = Pages:Context()
  local page = Pages:Resolve(self.page, self.startView, ctx)
  if page ~= self.page then self.tab = nil end -- ("raids#ony" shown as another page: its tab is not for that one)
  local turned = self.current ~= page
  if self.current and turned then self:LeavePage(self.current) end
  self.current = page
  if ns.Together then ns.Together:Visited(page) end
  Theme:SetAccent(Pages:Accent(page, ctx))
  -- (The sidebar first: with Window: Book it sets the book's width, which the header fits its name to.)
  self:RefreshNav(ctx, page)
  self:RefreshHeader(ctx)
  self:RefreshArt(page)
  self:PlacePage(page, ctx)
  -- (Book's header after the page: the spine's shade is one sheet's or two pages' as the page just placed is.)
  if ns.Book:On() then ns.Book:RefreshHead(ctx) end
end

-- The page itself in the book: its paper (open pages or the flat sheet), title, frame, and its own refresh.
function W:PlacePage(page, ctx)
  local def = Pages:Get(page)
  local header = def and def.header or "left"
  if type(header) == "function" then header = header(self.pageFrames[page]) end
  self.frame.book:SetFlat(def and def.flat)
  self.frame.book.wide = def and def.wide or nil
  self:PlaceTitle(page, header, ctx)
  -- (A side panel stays in the book's window, over the page dimmed under its veil.)
  local panel = self.openPanel and not self.hosted
  for id, pf in pairs(self.pageFrames) do
    local show = id == page
    pf:SetShown(show); pf.left:SetShown(show); pf.right:SetShown(show)
  end
  if panel then self:CoverEar() end -- (W:Draw drew the ears with the ribbons just before)
  if self.confirm and self.confirm.page ~= page then
    self.confirm:Hide()
    for _, o in pairs(self.overlays or {}) do o:Hide() end
  end
  if self.confirm then self.confirm.page = page end
  if def and def.refresh then def.refresh(self.pageFrames[page], ctx) end
end

-- Other Heroes' news arrives in bursts (a login, a heartbeat round, a quest log): one redraw a second at most (U74).
-- HEROES fired with `now` (the player clicked something) redraws at once. News of one kind ("quests", "gear")
-- redraws only a page that shows it (its `news`): a quest list arriving does not redraw the Overview.
W.SOON = 1
function W:RefreshSoon(what)
  if self.soon or not (self:IsOpen() or self.hosted) then return end
  local def = what and ns.Pages:Get(self.current)
  if def and not (def.news and def.news[what]) then return end
  self.soon = true
  ns.After(self.SOON, function() self.soon = nil; self:Refresh() end)
end

---------------------------------------------------------------------------
ns:On("LOGIN", function() W:WhenBuilt(function() end) end)
ns:On("SETTING", function(key)
  if key == "size" or key == "fullscreen" then W:ApplyScale()
  elseif key == "theme" then W:Refresh()
  elseif key == "window" or key == "lives" then
    -- Book or Frame (U335): the window's look, size and place, then the pages; the tracker shows or waits in it (U341).
    -- (Switched while it is open, on the Settings page: the book is open now, so the tracker waits in it.)
    if key == "window" and W.frame then ns.Book.open = W:IsOpen(); ns.Book:Apply(); W:ApplyScale(); W:Refresh() end
    if ns.Tracker then ns.Tracker:Refresh() end
  end
end)
-- Joining, leaving, being removed or a disband: outside a fellowship the book always opens on Welcome.
-- Levels decide the current chapter, standings and the header chip: every page can change.
ns:On("HEROES", function(now, what) if now then W:Refresh() else W:RefreshSoon(what) end end)
-- (The journey on your own is no fellowship here: founding one from it still opens the setup guide, U241.)
ns:On("LOGIN", function() W.wasInFellow = ns.Fellowship:Real() ~= nil end)
ns:On("FELLOWSHIP", function()
  local inFellow = ns.Fellowship:Real() ~= nil
  -- Only a real change (an invitation arriving is a FELLOWSHIP event too, and it sent the Join page back to
  -- Welcome while wasInFellow was still unknown; seen in the tour).
  if W.wasInFellow ~= nil and inFellow ~= W.wasInFellow then W.startView = "welcome" end
  -- Just joined someone else's fellowship: the Overview, where the welcome card is. The book kept the page of an
  -- earlier fellowship, and showing it ticked the card's step at once (the lab, 30 Oct 2026).
  local f = ns.Fellowship:Current()
  if W.wasInFellow == false and f and f.leader ~= ns.Me() then W.page = "overview" end
  -- Just founded or joined: the setup guide first, then the page the book was going to.
  local G = ns.SetupGuide
  if W.wasInFellow == false and inFellow and G and G:Pending() then
    G.step, G.after = 1, W.page ~= "setup" and W.page or nil
    W.page = "setup"
  end
  W.wasInFellow = inFellow
  -- (A change from another Adventurer's message: once a second, as for their news, U74; Tracker.lua says why.)
  if ns.Comm.receiving then W:RefreshSoon() else W:Refresh() end
end)
ns:RegisterEvent("UI_SCALE_CHANGED", function() W:ApplyScale() end)
ns:RegisterEvent("DISPLAY_SIZE_CHANGED", function() W:ApplyScale() end)
