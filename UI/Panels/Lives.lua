-- Where it lives (U277, SPEC §10.1): what Journey Together adds to the game's windows, part by part (U377), asked once
-- per character. An existing player gets this sheet over the right page at the book's first open after 2.2.0 (like
-- Your characters); a new one gets the same as the setup guide's first step (UI/Pages/Setup.lua). With game UI
-- integration ticks every part, the parts under it to untick; the book alone unticks them; Skip keeps the book.
-- Settings → In the game changes it later.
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

-- With game UI integration: every part ticked, the sheet stays for the ticks; the book alone (and Skip, and Done):
-- the sheet goes.
function LV:Pick(v)
  if v then ns.Settings:SetLives(v) end
  if ns.char then ns.char.livesAsked = true end -- (Done with nothing ticked is an answer too)
  if v == "game" and self:Showing() then ns.Window:Refresh() return end
  if self:Showing() then ns.Window:HidePanels() end
  ns.News:ShowIfDue()
end

-- Every part Journey Together can add to the game's windows (U377), as Settings' toast groups (U116): each window's
-- tick (all its parts) with its "?", and its parts after it in one column, two to a line; on the line under it where
-- they do not fit. On parent, width wide, its height set; f.groups and f.parts by key, f:Refresh(). onChange after a tick.
LV.LINE = 22
function LV.Parts(parent, width, onChange)
  local S = ns.Settings
  local f = CreateFrame("Frame", nil, parent)
  f:SetWidth(width)
  f.boxes, f.groups, f.parts = {}, {}, {}
  function f:Refresh() for _, b in ipairs(self.boxes) do b:Refresh() end end
  local function tick(text, size, font, get, set)
    local b = UI.Checkbox(f, get, function(v) set(v); f:Refresh(); if onChange then onChange() end end)
    b:SetSize(22, 22)
    b.label = UI.Text(f, size, "ink", font)
    b.label:SetPoint("LEFT", b, "RIGHT", 2, 0); b.label:SetText(text)
    f.boxes[#f.boxes + 1] = b
    return b
  end
  local rows = {}
  for _, g in ipairs(S.GAME_GROUPS) do
    local name = g.setting and L.SET_QLOG or L["LIVES_" .. g.key:upper()]
    local head = tick(name, 13, "title", function() return S:GroupOn(g.key) end, function(v) S:SetGamePlace(g.key, v) end)
    head.help = UI.HelpIcon(f)
    head.help:SetPoint("LEFT", head.label, "RIGHT", 6, 0)
    head.help:SetHelp(name, g.setting and L.SET_QLOG_HINT or L["LIVES_" .. g.key:upper() .. "_HINT"])
    f.groups[g.key] = head
    local row = { head = head, parts = {} }
    for _, k in ipairs(g.parts and #g.parts > 1 and g.parts or {}) do
      local b = tick(L["PART_" .. k:upper()], 12, nil, function() return S:InGame(k) end, function(v) S:SetGamePart(k, v) end)
      f.parts[k], row.parts[#row.parts + 1] = b, b
    end
    rows[#rows + 1] = row
  end
  -- One grid for every part, on its window's line or wrapped under it (the check of 8 Dec 2026, shots 29, 179 and 232:
  -- the wrapped ones stood in columns of their own): its first column after the widest name that leaves half the width,
  -- its next ones evenly after it, moved where a part needs the room; where no grid there fits every part, every
  -- window's parts on the line under its name.
  local function reach(r) return 24 + r.head.label:GetStringWidth() + 22 + 12 end
  local wide, n = {}, 0
  for _, r in ipairs(rows) do
    n = math.max(n, #r.parts)
    for i, b in ipairs(r.parts) do wide[i] = math.max(wide[i] or 0, 24 + b.label:GetStringWidth()) end
  end
  local function grid(x)
    if n < 2 then return x, 0, n == 0 or x + wide[1] <= width end
    local least, most = 0, (width - x - wide[n]) / (n - 1)
    for i = 1, n - 1 do least = math.max(least, wide[i] + 6) end
    return x, math.max(least, math.min((width - x) / n, most)), least <= most
  end
  local col = 0
  for _, r in ipairs(rows) do if #r.parts > 0 and reach(r) <= width / 2 then col = math.max(col, reach(r)) end end
  local x, slot, fits = grid(col)
  local under = col == 0 or not fits
  -- shortcut: narrower than two parts side by side (about 250), the second column runs past the edge; upgrade to one
  -- part a line if a place that narrow comes.
  if under then x, slot = grid(21) end
  local y = 0
  for _, r in ipairs(rows) do
    r.head:ClearAllPoints(); r.head:SetPoint("TOPLEFT", f, "TOPLEFT", -3, -y)
    if #r.parts > 0 and (under or reach(r) > x) then y = y + LV.LINE end
    for i, b in ipairs(r.parts) do
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", f, "TOPLEFT", x + (i - 1) * slot - 3, -y)
    end
    y = y + LV.LINE
  end
  f:SetHeight(y)
  return f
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
-- buttons one width, one under the other. On parent from y down; after(y) puts what goes under the first option's
-- words (the parts, U377) and returns where it ends. Returns where the last words end, and the words (in the options'
-- order).
function LV.Under(choice, parent, width, y, after)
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
    if i == 1 and after then y = after(y) + 10 end
  end
  return y, texts
end

local function build(p)
  p.ask = UI.Text(p.body, 15, "ink", "title")
  p.ask:SetPoint("TOPLEFT", 0, -4)
  p.ask:SetText(L.LIVES_ASK)
  -- (Nothing lit until answered: a pick, or a part ticked.)
  p.choice = UI.Choice(p.body, LV.OPTIONS, function() return ns.char and ns.char.livesAsked and ns.Settings:LivesPick() or nil end,
    function(v) LV:Pick(v) end, p.width)
  p.choice:SetPoint("TOPLEFT", 0, -30)
  LV.Fit(p.choice, p.width)
  local y
  y, p.texts = LV.Under(p.choice, p.body, p.width, 30, function(y0)
    p.parts = LV.Parts(p.body, p.width, function() p.choice:Refresh() end)
    p.parts:SetPoint("TOPLEFT", 0, -y0)
    return y0 + p.parts:GetHeight()
  end)
  p.later = UI.WrapText(p.body, 12, "ink2", p.width, "book")
  p.later:SetPoint("TOPLEFT", 0, -(y + 4))
  p.later:SetText(L.LIVES_LATER)
  -- Done: the parts as ticked; Skip: the book alone.
  p.done = UI.TextButton(p.body, L.LIVES_DONE, function() LV:Pick(nil) end, "plain", 13)
  p.done:SetPoint("TOPLEFT", p.later, "BOTTOMLEFT", 0, -12)
  p.skip = UI.TextButton(p.body, L.LIVES_SKIP, function() LV:Pick("book") end, "plain", 13)
  p.skip:SetPoint("LEFT", p.done, "RIGHT", 12, 0)
  p.h = y + 4 + p.later:GetStringHeight() + 40
end

local function refresh(p)
  p.choice:Refresh()
  p.parts:Refresh()
  p.scroll:SetContentHeight(p.h)
end

-- Closed without a pick (its ✕, Esc, another panel): asked again at the next open.
ns.Window:RegisterPanel("lives", { title = L.LIVES_TITLE, build = build, refresh = refresh,
  hide = function() ns.News:ShowSoon() end }) -- (What's New waits for the sheet)
