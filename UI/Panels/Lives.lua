-- Where it lives (U277, SPEC §10.1): Part of the game or Its own book, asked once per character. An existing player
-- gets this sheet over the right page at the book's first open after 2.2.0 (like Your characters); a new one gets the
-- same choice as the setup guide's first step (UI/Pages/Setup.lua). Skip keeps the book. Settings → Where it lives
-- changes it later.
local _, ns = ...
local L = ns.L
local UI = ns.UI
local LV = {}
ns.Lives = LV

LV.OPTIONS = { { L.LIVES_GAME, "game" }, { L.LIVES_BOOK, "book" } }

-- Not asked yet on this character, in a fellowship (on your own too), and not during /jtf check or the tour.
function LV:Due() return ns.char ~= nil and not ns.char.livesAsked and ns.Fellowship:Current() ~= nil and not ns.News.Dev() end
function LV:Showing() return ns.Window.openPanel == "lives" end

-- At the book's open: the sheet, unless the setup guide comes first (it asks the same).
function LV:AskIfDue()
  if not self:Due() or ns.SetupGuide:Pending() or ns.Window.current == "setup" then return false end
  ns.Window:TogglePanel("lives", true)
  return true
end

function LV:Pick(v)
  ns.Settings:SetLives(v)
  if self:Showing() then ns.Window:HidePanels() end
  ns.News:ShowIfDue()
end

-- The choice's buttons inside width: a name too long for it is drawn at the scale's small print on its one line, and
-- only where that is still too long wraps inside its button, which grows to hold it (two lines in a one-line button,
-- the check of 29 Nov 2026 19:18, shot 217; cut "...with game UI integrat" before, shot 216); the buttons stand one
-- under the other.
function LV.Fit(choice, width)
  local wide = false
  for _, b in ipairs(choice.buttons) do if b:GetWidth() > width then wide = true end end
  if not wide then return end
  local y = 0
  for _, b in ipairs(choice.buttons) do
    if b:GetWidth() > width then
      b.text:SetFont(b.text:GetFont(), UI.SCALE[1], "")
      b.text.fits = true -- (smaller to fit: the layout check allows it)
      if b.text:GetUnboundedStringWidth() + 26 <= width then
        b:SetSize(width, 26)
      else
        b.text:SetWidth(width - 26); b.text:SetWordWrap(true)
        b:SetSize(width, math.max(26, math.ceil(b.text:GetStringHeight()) + 12))
      end
    end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", choice, "TOPLEFT", 0, -y)
    y = y + b:GetHeight() + 4
  end
  choice:SetSize(width, y - 4)
end

-- On the sheet and the setup guide's first step each option's words right under its own button, its name not written
-- again (the check of 29 Nov 2026, shot 217 and finding 029: the names under the buttons repeated their words), the
-- buttons one width, one under the other. On parent from y down. Returns where the last words end, and the words (in
-- the options' order).
function LV.Under(choice, parent, width, y)
  local texts = {}
  for i, t in ipairs({ L.LIVES_GAME_TEXT, L.LIVES_BOOK_TEXT }) do
    local b = choice.buttons[i]
    b:SetWidth(width)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y)
    y = y + b:GetHeight() + 4
    local w = UI.WrapText(parent, 13, "ink2", width, "book")
    w:SetPoint("TOPLEFT", 0, -y)
    w:SetText(t)
    y = y + w:GetStringHeight() + 14
    texts[i] = w
  end
  return y, texts
end

local function build(p)
  p.ask = UI.Text(p.body, 15, "ink", "title")
  p.ask:SetPoint("TOPLEFT", 0, -4)
  p.ask:SetText(L.LIVES_ASK)
  p.choice = UI.Choice(p.body, LV.OPTIONS, function() return nil end, function(v) LV:Pick(v) end, p.width)
  p.choice:SetPoint("TOPLEFT", 0, -30)
  LV.Fit(p.choice, p.width)
  local y
  y, p.texts = LV.Under(p.choice, p.body, p.width, 30)
  p.later = UI.WrapText(p.body, 12, "ink2", p.width, "book")
  p.later:SetPoint("TOPLEFT", 0, -(y + 4))
  p.later:SetText(L.LIVES_LATER)
  p.skip = UI.TextButton(p.body, L.LIVES_SKIP, function() LV:Pick("book") end, "plain", 13)
  p.skip:SetPoint("TOPLEFT", p.later, "BOTTOMLEFT", 0, -12)
  p.h = y + 4 + p.later:GetStringHeight() + 40
end

local function refresh(p)
  p.choice:Refresh()
  p.scroll:SetContentHeight(p.h)
end

-- Closed without a pick (its ✕, Esc, another panel): asked again at the next open.
ns.Window:RegisterPanel("lives", { title = L.LIVES_TITLE, build = build, refresh = refresh,
  hide = function() ns.News:ShowSoon() end }) -- (What's New waits for the sheet)
