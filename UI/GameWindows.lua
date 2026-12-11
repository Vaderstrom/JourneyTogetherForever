-- Part of the game's windows (U295-U299, SPEC §10.3-§10.7 and §10.10): integrated, not added. Our part of a game window
-- is one of its own tabs, made from its tab template after its tabs; picked, a page of ours covers the window's content
-- inside its frame (its title bar, buttons and close stay the game's), and its own tabs bring their content back. The
-- map window gets Map, Chapter and Dungeons; the Social and Professions windows a Fellowship tab; the game's quest list
-- Your fellowship's quests at its foot; a recipe's details a Journey Together part; the calendar our Gatherings.
-- Nothing of ours goes into the game's tables or fields: the game's tabs are only drawn as not chosen, and its clicks
-- followed with hooks. Everything is made out of combat (UI/GameKit.lua draws it the game's way).
local _, ns = ...
local L = ns.L
local S, GK, GV = ns.Settings, ns.GameKit, ns.GameViews
-- (ours: our tabs, for the self-test's look at the window's own lists)
local GW = { marks = {}, calMarks = {}, paths = {}, ours = setmetatable({}, { __mode = "k" }) }
ns.GameWindows = GW

-- (Your own fellowship, also while the book shows one you are a Friend of: U378, SPEC §1.2.)
local function current() return ns.Fellowship:Home() end

-- A small crest of the fellowship (the map's dungeon entrances, the calendar's days) at frame level level, set before
-- the crest's own frames are made (UI.Crest gives them levels above it then; as UI/QuestLog.lua's crest).
local function crestButton(parent, size, onClick, tip, level)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b:SetFrameLevel(level)
  b.crest = ns.UI.Crest(b, size - 4, size - 4)
  b.crest:SetPoint("CENTER"); b.crest:EnableMouse(false)
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  b:SetScript("OnClick", onClick)
  ns.UI.Tooltip(b, type(tip) == "function" and function() return tip(b) end or tip)
  return b
end

-- Drawing order: the frame strata, then the frame level. Higher: a frame at strata s1, level l1 draws over one at s2, l2.
local RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
function GW.Higher(s1, l1, s2, l2)
  local a, b = RANK[s1] or 0, RANK[s2] or 0
  return a > b or a == b and l1 > l2
end
-- The highest strata and level among a frame and its shown frames, depth deep (skip: frames of ours left out).
function GW.Topmost(fr, depth, s, l, skip)
  local fs, fl = fr:GetFrameStrata(), fr:GetFrameLevel() or 0
  if l == nil or GW.Higher(fs, fl, s, l) then s, l = fs, fl end
  if depth > 0 then
    for _, c in ipairs({ fr:GetChildren() }) do
      if c:IsShown() and not (skip and skip[c]) then s, l = GW.Topmost(c, depth - 1, s, l, skip) end
    end
  end
  return s, l
end

---------------------------------------------------------------------------
-- Our tabs in a game window, and the page that covers its content (§10.3)
---------------------------------------------------------------------------
-- The window's own tabs: its Tabs, its TabSystem's, or its named ones (FriendsFrameTab1...).
function GW.HostTabs(host)
  local t = rawget(host, "Tabs")
  if type(t) == "table" and #t > 0 then return t end
  local ts = rawget(host, "TabSystem")
  t = type(ts) == "table" and rawget(ts, "tabs")
  if type(t) == "table" and #t > 0 then return t end
  local out, name = {}, host.GetName and host:GetName()
  for i = 1, 12 do
    local b = name and rawget(_G, name .. "Tab" .. i)
    if not b then break end
    out[#out + 1] = b
  end
  return out
end

-- A tab's art: chosen (its Active parts, or the older Disabled ones, or a side tab's Selected one) and not chosen
-- (Left, Middle, Right).
local CHOSEN = { "LeftActive", "MiddleActive", "RightActive", "LeftDisabled", "MiddleDisabled", "RightDisabled",
  "SelectedTexture" }
local IDLE = { "Left", "Middle", "Right" }
-- The game's tabs drawn as not chosen while ours is: only shown and hidden, enabled (the chosen one is disabled), and
-- unchecked (a side tab that is a check button: lit while chosen, the check of 26 Nov 2026, #109), each change kept in
-- memo to put back (GW.Restore). Never the game's own functions: they write its tab fields.
function GW.Unchoose(tabs, memo)
  for _, t in ipairs(tabs) do
    if t.GetChecked and t:GetChecked() then t:SetChecked(false); memo[#memo + 1] = { t, "SetChecked", true } end
    for _, k in ipairs(CHOSEN) do
      local x = GK.Part(t, k)
      if x and x:IsShown() then x:Hide(); memo[#memo + 1] = { x, "Show" } end
    end
    for _, k in ipairs(IDLE) do
      local x = GK.Part(t, k)
      if x and not x:IsShown() then x:Show(); memo[#memo + 1] = { x, "Hide" } end
    end
    if t.IsEnabled and not t:IsEnabled() then t:Enable(); memo[#memo + 1] = { t, "Disable" } end
  end
end
function GW.Restore(memo)
  for i = #memo, 1, -1 do local x, how = memo[i][1], memo[i][2]; x[how](x, memo[i][3]) end
  for i = #memo, 1, -1 do memo[i] = nil end
end

-- Our own tab chosen or not, as the game draws its own (on ours its functions are fine: the fields are ours).
local function drawChosen(b, on)
  if b.side then b:SetChecked(on) return end
  if b.SetTabSelected and pcall(b.SetTabSelected, b, on) then return end
  if PanelTemplates_SelectTab and (GK.Part(b, "LeftActive") or GK.Part(b, "LeftDisabled"))
    and pcall(on and PanelTemplates_SelectTab or PanelTemplates_DeselectTab, b) then return end
  if on then b:LockHighlight() else b:UnlockHighlight() end
end
local function label(b, text)
  local fs = GK.Part(b, "Text")
  if b.SetText then b:SetText(text) end
  if fs and fs.SetText then fs:SetText(text) end
  if not (PanelTemplates_TabResize and pcall(PanelTemplates_TabResize, b, 0)) or (b:GetWidth() or 0) < 30 then
    fs = (b.GetFontString and b:GetFontString()) or fs
    b:SetSize(math.max(70, (fs and fs:GetStringWidth() or 60) + 32), math.max(b:GetHeight() or 0, 32))
  end
end

-- WoW Forever's Social window keeps its tabs as icons down its right edge, in none of the lists above (the check of
-- 22 Nov 2026 10:08): its shown buttons standing on or just past that edge, tab-sized, one under another (two at
-- least), top first.
function GW.SideTabs(host)
  local r, out = host:GetRight(), {}
  if not r then return out end
  local function scan(fr, depth)
    for _, c in ipairs({ fr:GetChildren() }) do
      if c:IsShown() and not GW.ours[c] then
        local l, w, h = c:GetLeft(), c:GetWidth() or 0, c:GetHeight() or 0
        if c:IsObjectType("Button") and l and l >= r - 12 and l <= r + 8 and w >= 24 and w <= 64 and h >= 24 and h <= 64 then
          out[#out + 1] = c
        elseif depth > 0 then scan(c, depth - 1) end
      end
    end
  end
  scan(host, 2)
  if #out < 2 then return {} end
  table.sort(out, function(a, b) return (a:GetTop() or 0) > (b:GetTop() or 0) end)
  return out
end

-- Our side tab, drawn as the window's own: the art of its last side tab (its frame: its first background or border,
-- else its normal texture, which on side tabs is often the icon), the fellowship's crest on it, the game's highlight,
-- and its name as its tooltip.
local function sideTab(parent, text)
  local b = CreateFrame("CheckButton", nil, parent)
  b.side = true
  b:SetSize(40, 40)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.bg:SetColorTexture(0.1, 0.08, 0.06, 0.9)
  b.crest = ns.UI.Crest(b, 26, 30)
  b.crest:SetPoint("CENTER"); b.crest:EnableMouse(false)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  -- Chosen: the side tab's gold edge (its own, copyLook; locked, the blue highlight looked like another state, #109).
  b:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
  local ck = b:GetCheckedTexture()
  if ck then ck:SetBlendMode("ADD") end
  ns.UI.Tooltip(b, text)
  return b
end
local function copyLook(dst, src)
  if dst.lookOf == src then return end
  dst.lookOf = src
  local from
  for _, r in ipairs({ src:GetRegions() }) do
    local layer = r.GetDrawLayer and r:GetDrawLayer()
    if not from and r:IsObjectType("Texture") and r:IsShown() and (layer == "BACKGROUND" or layer == "BORDER") then from = r end
  end
  from = from or (src.GetNormalTexture and src:GetNormalTexture())
  local atlas = from and from.GetAtlas and from:GetAtlas()
  if atlas then dst.bg:SetAtlas(atlas)
  elseif from and from:GetTexture() then dst.bg:SetTexture(from:GetTexture()); dst.bg:SetTexCoord(from:GetTexCoord()) end
  -- And its chosen look, where it is a check button.
  local ck, mine = src.GetCheckedTexture and src:GetCheckedTexture(), dst:GetCheckedTexture()
  local file = ck and ((ck.GetAtlas and ck:GetAtlas()) or ck:GetTexture())
  if file and mine then
    if ck.GetAtlas and ck:GetAtlas() then mine:SetAtlas(file) else mine:SetTexture(file) end
    mine:SetBlendMode(ck:GetBlendMode() or "ADD")
  end
end

-- The templates our tabs are made from: the window's own (its TabSystem names it), else the game's tab templates.
GW.TAB_TEMPLATES = { "PanelTabButtonTemplate", "CharacterFrameTabTemplate", "UIPanelButtonTemplate" }
local function makeTab(host, parent, text)
  local ts = rawget(host, "TabSystem")
  local own = type(ts) == "table" and rawget(ts, "tabTemplate")
  for _, t in ipairs(type(own) == "string" and { own, unpack(GW.TAB_TEMPLATES) } or GW.TAB_TEMPLATES) do
    local b = GK.Try("Button", parent, t)
    if b then b.template = t; label(b, text); return b end
  end
  local b = CreateFrame("Button", nil, parent)
  label(b, text)
  return b
end

-- Our tabs on host: defs = { { key, label } }; onPick(key) on a click (not the template's own: it writes the window's
-- chosen tab). tabs:Place() lays them after the window's last tab, or under its bottom edge where it has none, or
-- inside along that edge where that is off the screen (the map full screen; opts.inside says so); tabs.path says which.
-- They are made on a frame of ours inside the window: the game's tab templates add each new tab to their parent's Tabs
-- (WoW Forever's map and Social window, the check of 22 Nov 2026 01:00), and the window's own list stays its own.
-- opts.side (one tab): where the window has side tabs (GW.SideTabs), ours is one of them, under its last (U302).
function GW.MakeTabs(host, defs, onPick, opts)
  opts = opts or {}
  local set = { host = host, buttons = {}, byKey = {}, byButton = {} }
  local holder = CreateFrame("Frame", nil, host)
  holder:SetAllPoints()
  for i, d in ipairs(defs) do
    local b = makeTab(host, holder, d[2])
    GW.ours[b] = true
    b.key = d[1]
    b:SetScript("OnClick", function() onPick(d[1]) end)
    set.buttons[i], set.byKey[d[1]], set.byButton[b] = b, b, true
  end
  set.bottom = set.buttons
  -- opts.home: the key of our tab that stands for the window's own content, shown first and only where the window
  -- shows no tabs of its own (WoW Forever's Professions window may show none: without it ours had no way back).
  set.home = opts.home and set.byKey[opts.home]
  if opts.side then
    local d = defs[1]
    local b = sideTab(holder, d[2])
    GW.ours[b], b.key = true, d[1]
    b:SetScript("OnClick", function() onPick(d[1]) end)
    b:Hide()
    set.sideTab, set.byButton[b] = b, true
  end
  function set:Look(key)
    key = key or (self.home and self.home.key) -- (none of ours chosen: the window's own content, our home tab's)
    for _, b in ipairs(self.buttons) do drawChosen(b, b.key == key) end
  end
  function set:Place(level, strata)
    local col = self.sideTab and GW.SideTabs(host)
    if col and col[1] then
      -- (Shown as the bottom tab was: SetShown decides that.)
      local sb, on = self.sideTab, self.buttons[1]:IsShown()
      for _, b in ipairs(self.bottom) do b:Hide() end
      self.buttons, self.byKey[sb.key] = { sb }, sb
      local lastT = col[#col]
      local gap = math.max(0, (col[#col - 1]:GetBottom() or 0) - (lastT:GetTop() or 0))
      sb:SetSize(lastT:GetWidth(), lastT:GetHeight())
      copyLook(sb, lastT)
      local f = current()
      sb.crest:Set(f and f.color, f and f.emblem)
      sb:ClearAllPoints(); sb:SetPoint("TOP", lastT, "BOTTOM", 0, -gap)
      sb:SetShown(on)
      sb:SetFrameStrata(strata or lastT:GetFrameStrata())
      sb:SetFrameLevel(math.min(level or (lastT:GetFrameLevel() + 1), 9900))
      self.path, self.side = "side", col
      return self.path
    elseif self.sideTab and self.buttons[1] == self.sideTab then
      local on = self.sideTab:IsShown()
      self.sideTab:Hide()
      self.buttons = self.bottom
      for _, b in ipairs(self.buttons) do self.byKey[b.key] = b; b:SetShown(on) end
    end
    self.side = nil
    local game, last = GW.HostTabs(host), nil
    for _, t in ipairs(game) do if t:IsShown() then last = t end end
    local row = {}
    if self.home then
      local on = false
      for _, b in ipairs(self.buttons) do if b ~= self.home and b:IsShown() then on = true end end
      self.homeOn = last == nil
      self.home:SetShown(on and self.homeOn)
      if self.homeOn then row[1] = self.home end
    end
    for _, b in ipairs(self.buttons) do if b ~= self.home then row[#row + 1] = b end end
    local gap = 3
    if game[2] and game[1]:GetRight() and game[2]:GetLeft() then gap = game[2]:GetLeft() - game[1]:GetRight() end
    local first = row[1]
    first:ClearAllPoints()
    if last then
      first:SetPoint("TOPLEFT", last, "TOPRIGHT", gap, 0); self.path = "after"
    elseif (opts.inside and opts.inside()) or (host:GetBottom() or 100) < (first:GetHeight() or 32) then
      first:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 12, 4); self.path = "inside"
    else
      first:SetPoint("TOPLEFT", host, "BOTTOMLEFT", 12, 2); self.path = "under"
    end
    for i = 2, #row do
      local b = row[i]
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", row[i - 1], "TOPRIGHT", gap, 0)
    end
    -- (Inside the window: over what it shows.)
    if not level and self.path == "inside" then level = select(2, GW.Topmost(host, 8, nil, nil, self.byButton)) + 2 end
    for _, b in ipairs(self.buttons) do
      b:SetFrameStrata(strata or host:GetFrameStrata())
      b:SetFrameLevel(math.min(level or (host:GetFrameLevel() + 5), 9900))
    end
    return self.path
  end
  function set:SetShown(on)
    for _, b in ipairs(self.buttons) do b:SetShown((on and (b ~= self.home or self.homeOn ~= false)) and true or false) end
  end
  return set
end

-- The page over a window's content: the game's inset over a dark ground, catching the mouse and its wheel (the map
-- under it does not zoom). GW.Lift puts it over everything the window shows (WoW Forever draws its lists far above the
-- window: the check of 21 Nov 2026 12:58).
GW.GROUND = { 0.06, 0.05, 0.04, 1 } -- our page's dark ground in a game window
function GW.MakeCover(host)
  local p = CreateFrame("Frame", nil, host)
  local inset = GK.Try("Frame", p, "InsetFrameTemplate")
  if inset then inset:SetAllPoints() end
  -- (Opaque: at 0.97 the window's own header showed through, dimmed, above our page: the check of 29 Nov 2026, shots
  -- 224, 227.)
  local bg = p:CreateTexture(nil, "BACKGROUND", nil, -8)
  bg:SetAllPoints()
  bg:SetColorTexture(unpack(GW.GROUND))
  p:EnableMouse(true)
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function() end)
  -- Beside the window's portrait, under its title bar: our ground hides the window's own header (GW.PlaceCover).
  p.head = CreateFrame("Frame", nil, p)
  local hg = p.head:CreateTexture(nil, "BACKGROUND", nil, -8)
  hg:SetAllPoints(); hg:SetColorTexture(unpack(GW.GROUND))
  p.head:EnableMouse(true)
  p.head:Hide()
  -- Under the portrait, left of our ground beside it: the window's own strip there (WoW Forever's grey stub under the
  -- round portrait, shots 224, 227) under our ground, at a level of the window's own between its ground and its
  -- portrait (GW.PlaceCover), so the portrait stays over it. None where the window has no level between them.
  p.stub = CreateFrame("Frame", nil, host)
  local sg = p.stub:CreateTexture(nil, "BACKGROUND", nil, -8)
  sg:SetAllPoints(); sg:SetColorTexture(unpack(GW.GROUND))
  p.stub:Hide()
  p:HookScript("OnShow", function() p.stub:SetShown(p.stubOn == true) end)
  p:HookScript("OnHide", function() p.stub:Hide() end)
  p:Hide()
  return p
end
-- Returns the level and strata it took (our tabs go just above). A frame at the window's top levels (another addon's
-- in the map, 9990: the check of 22 Nov 2026 10:08) leaves no level above it, as levels end at 10000: the strata above
-- the window's instead.
local STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
-- The strata above s (never the tooltip's).
function GW.Above(s) return STRATA[math.min((RANK[s] or 3) + 1, #STRATA - 1)] end
function GW.Lift(p, host, skip)
  local s, l = GW.Topmost(host, 8, nil, nil, skip)
  if l >= 9890 then s, l = GW.Above(s), host:GetFrameLevel() or 0 end
  p:SetFrameStrata(s)
  p:SetFrameLevel(math.min(l + 1, 9890))
  return p:GetFrameLevel(), s
end
-- What the window draws over its top left corner (its round portrait and the ring round it), whatever the client names
-- it: every shown piece of the window, two levels down, that reaches up to its top edge from its left edge and is no
-- taller or wider than a portrait (a title strip from the left edge across the window is not one: the review). Returns the lowest bottom and the rightmost right of them (nil: nothing there) and the pieces.
-- (By name alone, PortraitContainer or portrait, our page still covered WoW Forever's Social window's round icon in the
-- checks of 26, 27 and 28 Nov 2026; the owner: "Mentioned this 200000000000 times".)
GW.CORNER_TALL = 140
function GW.CornerArt(host, skip)
  local ht, hb, hl = host:GetTop(), host:GetBottom(), host:GetLeft()
  if not (ht and hb and hl) then return nil end
  local low, right, found = nil, nil, {}
  local function try(r)
    if (skip and skip[r]) or not (r.IsShown and r:IsShown() and r.GetTop) then return end
    local t, b, l, rr = r:GetTop(), r:GetBottom(), r:GetLeft(), r:GetRight()
    if t and b and l and rr and t >= ht - 4 and l <= hl + 12 and b > hb and t - b <= GW.CORNER_TALL and rr - l <= GW.CORNER_TALL then
      found[#found + 1] = r
      if not low or b < low then low = b end
      if not right or rr > right then right = rr end
    end
  end
  local function walk(f, depth)
    for _, r in ipairs({ f:GetRegions() }) do try(r) end
    if depth > 0 then
      for _, c in ipairs({ f:GetChildren() }) do
        if not (skip and skip[c]) and c:IsShown() then try(c); walk(c, depth - 1) end
      end
    end
  end
  walk(host, 2)
  return low, right, found
end

-- Where the window's own header starts beside its portrait: the leftmost piece it shows in the strip between its title
-- bar (top, from its top edge) and our page's top (below), right of the portrait's middle and left of pr, the
-- portrait's right; pr when none. (WoW Forever's Social window's status button sits half under the portrait's box:
-- its edge peeked out left of our ground, the check of 29 Nov 2026, shot 223.) corner: the portrait's own pieces.
function GW.HeaderLeft(host, pr, top, below, skip, corner)
  local ht, hl = host:GetTop(), host:GetLeft()
  if not (ht and hl and pr) then return pr end
  local mid, left, art = (hl + pr) / 2, pr, {}
  for _, r in ipairs(corner or {}) do art[r] = true end
  local function try(r)
    if art[r] or (skip and skip[r]) or not (r.IsShown and r:IsShown() and r.GetLeft) then return end
    local t, b, l = r:GetTop(), r:GetBottom(), r:GetLeft()
    if t and b and l and t <= ht + top + 2 and b >= ht + below - 2 and l > mid and l < left then left = l end
  end
  local function walk(f, depth)
    for _, r in ipairs({ f:GetRegions() }) do try(r) end
    if depth > 0 then
      for _, c in ipairs({ f:GetChildren() }) do
        if not (skip and skip[c]) and c:IsShown() then try(c); walk(c, depth - 1) end
      end
    end
  end
  walk(host, 2)
  return left
end

-- Under the title bar, and under the window's own tabs where they sit inside its frame (the Professions window's).
-- Under its portrait too, as the game's own inset (the Social window's round icon lay under our page: the owner, the
-- check of 26 Nov 2026), with our ground beside the portrait up to the title bar, over all of the window's own header
-- there (GW.HeaderLeft).
function GW.PlaceCover(p, host, skip)
  local top, ht, hb, hl = -24, host:GetTop(), host:GetBottom(), host:GetLeft()
  for _, t in ipairs(GW.HostTabs(host)) do
    local tb, tt = t:GetBottom(), t:GetTop()
    if ht and hb and tb and tt and tt <= ht + 2 and tb > hb then top = math.min(top, tb - ht - 2) end
  end
  local ours = skip or {}
  ours[p] = true
  local pb, pr, corner = GW.CornerArt(host, ours)
  local below = top
  if ht and hb and hl and pb and pr and pb - ht - 2 < top then below = pb - ht - 2 end
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", host, "TOPLEFT", 3, below)
  p:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -3, 3)
  p.head:SetShown(below < top)
  p.headH = below < top and top - below or 0
  p.stubOn = false
  if below < top then
    local left = GW.HeaderLeft(host, pr, top, below, ours, corner)
    local hx = left < pr and (left - hl - 1) or (pr - hl + 2)
    p.head:ClearAllPoints()
    p.head:SetPoint("TOPLEFT", host, "TOPLEFT", hx, top)
    p.head:SetPoint("BOTTOMRIGHT", p, "TOPRIGHT")
    local lvl = GW.StubLevel(host, corner)
    p.stubOn = lvl ~= nil
    if lvl then
      p.stub:SetFrameStrata(host:GetFrameStrata())
      p.stub:SetFrameLevel(lvl)
      p.stub:ClearAllPoints()
      p.stub:SetPoint("TOPLEFT", host, "TOPLEFT", 3, top)
      p.stub:SetPoint("BOTTOMRIGHT", host, "TOPLEFT", hx, below)
    end
  end
  p.stub:SetShown(p.stubOn and p:IsShown())
  GW.paths.stub = p.stubOn and "level" or (below < top and "none" or nil)
end

-- A level for our ground under the window's portrait: above the window's own ground (its level) and under each piece
-- of its corner art (a picture's: its frame's level). nil where they share the window's level or the one above it.
function GW.StubLevel(host, corner)
  local base, low = host:GetFrameLevel() or 0, nil
  for _, r in ipairs(corner or {}) do
    local fr = r.GetFrameLevel and r or (r.GetParent and r:GetParent())
    local l = fr and fr.GetFrameLevel and fr:GetFrameLevel()
    if l and (not low or l < low) then low = l end
  end
  if not low or low - 1 <= base then return nil end
  return low - 1
end

-- A window with our tab(s): its own tabs drawn as not chosen while ours is, put back when our page goes; a click on one
-- of its tabs (the game draws them all again) takes the window back. w = { host, cover, tabs, memo, skip }.
-- The tab that was chosen before ours (we enabled it, or hid its chosen art): the game may not draw its own chosen tab
-- again, so ours are put back.
function GW.WasChosen(memo, t)
  for _, m in ipairs(memo) do
    local x, how = m[1], m[2]
    if (x == t and (how == "Disable" or how == "SetChecked")) or (how == "Show" and x.GetParent and x:GetParent() == t) then return true end
  end
  return false
end
local function follow(w, onGame)
  -- The game draws its tabs again while our page is up (a refresh of its own: its chosen tab disabled, so a click on it
  -- did nothing): drawn as not chosen again. A click on one runs this first, then the click's hook below.
  local ts = rawget(w.host, "TabSystem")
  if type(ts) == "table" and type(ts.SetTabVisuallySelected) == "function" and not w.hooked[ts] then
    w.hooked[ts] = true
    hooksecurefunc(ts, "SetTabVisuallySelected", function()
      if not w.cover:IsShown() then return end
      for i = #w.memo, 1, -1 do w.memo[i] = nil end
      GW.Unchoose(GW.HostTabs(w.host), w.memo)
    end)
  end
  local tabs = GW.HostTabs(w.host)
  -- (Side tabs too: a click on one brings the window's own content back.)
  if w.tabs.side then tabs = { unpack(tabs) }; for _, t in ipairs(w.tabs.side) do tabs[#tabs + 1] = t end end
  for _, t in ipairs(tabs) do
    if not w.hooked[t] then
      w.hooked[t] = true
      t:HookScript("OnClick", function(tab)
        if GW.WasChosen(w.memo, tab) then GW.Restore(w.memo) end
        for i = #w.memo, 1, -1 do w.memo[i] = nil end -- (another tab: the game drew them all, nothing to put back)
        onGame()
      end)
    end
  end
end
-- The window's title while our page is up (w.title: the Social window's says Adventurers, U302): the game's title text,
-- put back when our page goes unless the game wrote another meanwhile.
function GW.TitleText(host)
  local tc = GK.Part(host, "TitleContainer")
  local t = (tc and GK.Part(tc, "TitleText")) or GK.Part(host, "TitleText")
  if not t and host.GetTitleText then
    local ok, x = pcall(host.GetTitleText, host)
    t = ok and type(x) == "table" and x or nil
  end
  return t and t.SetText and t or nil
end
local function retitle(w, on)
  if on and w.title and not w.titleWas then
    local t = GW.TitleText(w.host)
    if t then w.titleWas = { fs = t, text = t:GetText() }; t:SetText(w.title) end
  elseif not on and w.titleWas then
    local t, was = w.titleWas.fs, w.titleWas.text
    if t:GetText() == w.title then t:SetText(was or "") end
    w.titleWas = nil
  end
end
local function pick(w, key)
  if w.tabs.sideTab then w.tabs:Place() end -- (first: it finds the side tabs, whose clicks follow hooks)
  follow(w, function() w.cover:Hide() end)
  if not w.cover:IsShown() then GW.Unchoose(GW.HostTabs(w.host), w.memo); GW.Unchoose(w.tabs.side or {}, w.memo) end
  w.tabs:Look(key)
  local level, strata = GW.Lift(w.cover, w.host, w.skip)
  w.tabs:Place(level + 2, strata)
  w.cover:Show()
  retitle(w, true)
end
local function window(host, cover, tabs, title)
  local w = { host = host, cover = cover, tabs = tabs, memo = {}, hooked = {}, skip = { [cover] = true }, title = title }
  for _, b in ipairs(tabs.buttons) do w.skip[b] = true end
  if tabs.sideTab then w.skip[tabs.sideTab] = true end
  cover:HookScript("OnHide", function() GW.Restore(w.memo); tabs:Look(nil); retitle(w, false) end)
  -- (Closed with our page up: it opens on the game's own content again.)
  host:HookScript("OnHide", function() cover:Hide() end)
  return w
end

---------------------------------------------------------------------------
-- The map window: Map, Chapter, Dungeons (§10.4)
---------------------------------------------------------------------------
-- From the map's top left (under the title bar) to the window's foot and right edge, past the quest list where it
-- stands further out: the map, its quest list and the column between them step aside. above: room left at the foot
-- (our tabs inside the window, the map full screen: the book's pages never lie over them).
function GW:PlaceMap(p, above)
  local sc = GK.Part(WorldMapFrame, "ScrollContainer")
  local q = QuestScrollFrame
  local right = (q and q:IsVisible() and (q:GetRight() or 0) > (WorldMapFrame:GetRight() or 0)) and q or WorldMapFrame
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", sc or WorldMapFrame, "TOPLEFT", sc and 0 or 4, sc and 0 or -26)
  p:SetPoint("RIGHT", right, "RIGHT", -4, 0)
  p:SetPoint("BOTTOM", WorldMapFrame, "BOTTOM", 0, 4 + (above or 0))
end

local function maximized()
  local ok, v = pcall(function() return WorldMapFrame:IsMaximized() end)
  return ok and v and true or false
end

-- The book's pages that open in the map window (U312): Chapter, Dungeons and a dungeon's page (its Back returns); the
-- whole Quests page (U363, the owner during the check of 29 Nov 2026: "Add a new tab for JTF quest page"), where You
-- could join has its home in this view (the heading at the quest log's foot went with it).
GW.MAP_PAGES = { chapter = true, dungeons = true, dungeon = true, quests = true }

function GW:Map()
  if self.map or InCombatLockdown() or not WorldMapFrame then return self.map end
  local p = GW.MakeCover(WorldMapFrame)
  local tabs = GW.MakeTabs(WorldMapFrame, { { "map", L.GV_TAB_MAP }, { "chapter", L.NAV_CHAPTER }, { "dungeons", L.NAV_DUNGEONS },
    { "quests", L.NAV_QUESTS } },
    function(key) GW:ChooseMap(key) end, { inside = maximized })
  local m = { cover = p, tabs = tabs, skip = { [p] = true } }
  for _, b in ipairs(tabs.buttons) do m.skip[b] = true end
  -- Our page gone (Map, the game's tabs, the window closed): the book's pages go back to the book.
  p:HookScript("OnHide", function() ns.Window:Unhost(p) end)
  self.map = m
  return m
end

-- Picks a tab: Map shows the game's map and quest list again; Chapter and Dungeons cover them with the book's own
-- pages (U312); dungeon: its page over the tab's. Where the window cannot hold them (too small), the book opens.
function GW:ChooseMap(key, dungeon)
  local m = self:Map()
  if not m then return false end
  local p = m.cover
  -- (The same tab again, or the window resized: a dungeon's page stays open.)
  local same = key == self.mapKey and p:IsShown()
  self.mapKey = key
  m.tabs:Look(key)
  if key == "map" then
    p:Hide()
    m.tabs:Place()
    return true
  end
  if self.back then self.back:Hide() end
  self:PlaceMap(p)
  local level, strata = GW.Lift(p, WorldMapFrame, m.skip)
  m.tabs:Place(level + 2, strata)
  if m.tabs.path == "inside" then self:PlaceMap(p, (m.tabs.buttons[1]:GetHeight() or 32) + 2) end
  self.paths.map = m.tabs.path
  p:Show()
  local W = ns.Window
  if same and W.hosted then W:Refit(p)
  elseif not W:Host(key, p, GW.MAP_PAGES, function() if p:IsShown() then GW:ChooseMap("map") end end) then
    self:ChooseMap("map")
    if dungeon then ns.DungeonPage:Open(dungeon) else W:Open(key) end
    return true
  end
  if dungeon then ns.DungeonPage:Open(dungeon) end
  return true
end

-- Show on map while our page is over the map (U313, the owner, 22 Nov 2026: "The window's own map"; any Show on map:
-- the card's, the entrance's, a toast's): the window turns to its Map tab with our marks, and Back over the map turns
-- it back to the page as it was (the same tab, the quest picked, whose status: "Back to the quest" from a quest's card,
-- else "Back"). False where our page is not over the map, or the map cannot show them (in combat): the caller's own
-- way then. With no marks, map: the zone alone (a quest's map on the Quests tab, U363).
function GW:MarksOnMap(list, title, map)
  local m, W = self.map, ns.Window
  if InCombatLockdown() or (#list == 0 and not map) or not (m and m.cover:IsShown()) then return false end
  -- (The Quests tab's quest picked is kept: hosting the page again starts it fresh, GW:BackTo.)
  local pf = W.pageFrames[W.current]
  local to = { tab = self.mapKey, page = W.current, sel = pf and pf.sel }
  local quest = (to.page == "dungeon" and pf.tab == "quests") or (to.page == "quests" and to.sel ~= nil)
  self:ChooseMap("map")
  local shown
  if #list > 0 then shown = ns.MapMark:Show(list, title) else shown = ns.MapMark:Open(map) end
  if not shown then
    self:BackTo(to)
    return false
  end
  self.backTo = to
  local b = self:BackButton()
  b:SetLabel(quest and L.MAP_BACK_QUEST or ("‹ " .. L.BACK))
  GW.Lift(b, WorldMapFrame, { [b] = true })
  b:Show()
  return true
end

-- Back to the quest: a dark button at the map's top left, right of the map's own round buttons down its left edge,
-- while our marks show; gone with the map or our tabs. (It was the game's red button, over its top round button: the
-- check of 29 Nov 2026, shot 221; one red button per window, the style guide's.)
GW.BACK_X = 38
function GW:BackButton()
  if self.back then return self.back end
  local b = ns.UI.TextButton(WorldMapFrame, "", nil, "plain", 12)
  local sc = GK.Part(WorldMapFrame, "ScrollContainer")
  b:SetPoint("TOPLEFT", sc or WorldMapFrame, "TOPLEFT", GW.BACK_X, sc and -8 or -34)
  b:SetScript("OnClick", function() GW:BackToQuest() end)
  b:Hide()
  WorldMapFrame:HookScript("OnHide", function() b:Hide(); GW.backTo = nil end)
  self.back = b
  return b
end

function GW:BackToQuest()
  local to = self.backTo
  self.backTo = nil
  if self.back then self.back:Hide() end
  if to then self:BackTo(to) end
end

-- The tab again, and the page on it as it was (its state kept: the book's page frames stay the same; the quest picked
-- on the tab's own page set again, also where the window, now too small, opened the book at the page).
function GW:BackTo(to)
  if not self:ChooseMap(to.tab) or not to.page then return end
  local W = ns.Window
  if to.page ~= to.tab then return W:ShowPage(to.page) end
  local pf = W.pageFrames[to.page]
  if pf and to.sel then pf.sel = to.sel; W:Refresh() end
end

-- Opens the map window at a tab (a dungeon's page in it); false when it cannot open (in combat): the caller opens the
-- book instead.
function GW:OpenMap(key, dungeon)
  if InCombatLockdown() or not WorldMapFrame then return false end
  if not WorldMapFrame:IsShown() then
    if not OpenWorldMap then return false end
    OpenWorldMap() -- (as Show on map opens it, QuestLists:Pin)
  end
  return WorldMapFrame:IsShown() and self:ChooseMap(key, dungeon)
end

-- The tabs while Part of the game has the map, in a fellowship (on your own too).
function GW:ShowMapTabs()
  if not self.mapHooked then return end -- (not installed: Its own book)
  local m = self:Map()
  if not m then return end
  local on = S:InGame("maptabs") and current() ~= nil
  m.tabs:SetShown(on)
  if not on then m.cover:Hide() return end
  if not m.cover:IsShown() then m.tabs:Place() end
  self.paths.map = m.tabs.path
end

-- On the map: the fellowship's crest as a small flag over the entrance of each of the chapter's dungeons, its pole's foot
-- on the spot, so the entrance's own icon stays in sight under it (the owner after the check of 23 Nov 2026, "Don't see
-- the dungeons entrence here": on the spot, a map addon's pin and its level range lay over our crest). Over the map's
-- pins and our marks (9000, 9001), not higher: frame levels stop at 10000 (UI/QuestLog.lua). A click opens its page on
-- the Chapter tab.
GW.FLAG, GW.POLE = 30, 12
-- A flag's click: its dungeon's page; a shared entrance's, the game's menu with each one's.
function GW.OpenEntrance(btn)
  local function open(key)
    ns.Watch:Leave()
    if not GW:ChooseMap("chapter", key) then ns.DungeonPage:Open(key) end
  end
  if #btn.keys < 2 then return open(btn.key) end
  local items = {}
  for i, k in ipairs(btn.keys) do items[i] = { btn.names[i], function() open(k) end } end
  ns.GameWays:Menu(btn, items)
end
function GW:EntranceMark(c)
  local b = crestButton(c, GW.FLAG, GW.OpenEntrance, function(btn) return btn.tip end, 9002)
  -- (Up into the button, under the crest's frames: no gap under the medallion.)
  b.pole = ns.UI.Solid(b, "ARTWORK", "gold")
  b.pole:SetSize(2, GW.POLE + 3); b.pole:SetPoint("TOP", b, "BOTTOM", 0, 3)
  b:SetScript("OnUpdate", function(btn)
    local cv = ns.MapMark.Canvas()
    if cv and (ns.MapMark.Zoom() ~= btn.z or cv:GetWidth() ~= btn.w) then GW:PlaceEntrances(true) end
  end)
  return b
end

-- The chapter's dungeons whose entrance is on map: { { key, keys, names, x, y, tip } }. Dungeons that share an entrance
-- (Dire Maul's wings, Blackrock Spire's) are one flag, its tooltip naming each and its click offering each one's page
-- (the review of 24 Nov 2026: their flags lay on each other, one of them reachable).
function GW.Entrances(f, map)
  local J, out = ns.Journey, {}
  local cur = math.min(J:CurrentIndex(f), #f.journey.chapters)
  local seen, at = {}, {}
  for _, x in ipairs(J:ChapterList(f, cur)) do
    local base = ns.BaseKey(x.key)
    local e = not seen[base] and ns.DUNGEON_ENTRANCES[base]
    seen[base] = true
    if e and e.map == map then
      local tip, spot = x.d[2] .. "\n" .. L.GV_ENTRANCE_LINE:format(J.Roman(cur), x.d[3], x.d[4]), e.x .. ":" .. e.y
      local a = at[spot]
      if a then
        a.tip = a.tip .. "\n\n" .. tip
        a.keys[#a.keys + 1], a.names[#a.names + 1] = x.key, x.d[2]
      else
        at[spot] = { key = x.key, keys = { x.key }, names = { x.d[2] }, x = e.x, y = e.y, tip = tip }
        out[#out + 1] = at[spot]
      end
    end
  end
  return out
end

-- zoomed: only the zoom changed (the pins keep their strata).
function GW:PlaceEntrances(zoomed)
  local MM = ns.MapMark
  local f = current()
  local c = f and S:InGame("flags") and WorldMapFrame and WorldMapFrame:IsShown() and MM.Canvas()
  local map = c and MM.ShownMap()
  local n, z = 0, map and MM.Zoom() or 1
  for _, e in ipairs(map and self.Entrances(f, map) or {}) do
    local b = self.marks[n + 1] or (not InCombatLockdown() and self:EntranceMark(c))
    if b then
      n = n + 1
      self.marks[n] = b
      b.key, b.keys, b.names, b.tip = e.key, e.keys, e.names, e.tip
      b.crest:Set(f.color, f.emblem)
      b:SetScale(1 / z)
      b:ClearAllPoints(); b:SetPoint("BOTTOM", c, "TOPLEFT", c:GetWidth() * e.x / 100 * z, -c:GetHeight() * e.y / 100 * z + GW.POLE)
      b.z, b.w = z, c:GetWidth()
      b:Show()
    end
  end
  for i = n + 1, #self.marks do self.marks[i]:Hide() end
  if n > 0 and not zoomed then GW.OverPins(c, self.marks, 9002) end
end

-- Our marks on the map's canvas (marks: the shown ones are lifted) up to the strata of what else lies on it, at level
-- there, over any pin of that strata: a map addon's pins drew over the entrance crest at HIGH 2186, and pins over
-- Show on map's cross (the check of 26 Nov 2026, #24). Not on a zoom: the pins keep their strata. Each time from what
-- shows now, and never over the game's menus and tooltips (DIALOG at most): a tooltip-like frame shown once lifted
-- them over every tooltip for good (the review of 26 Nov 2026). Both kinds of our marks are left out of the look: the
-- entrance flags and Show on map's marks, once lifted, held each other up (the review of 26 Nov 2026).
-- Once more a moment later (again: that second pass): the map lays its pins when it has turned to the zone, after
-- ours, and Show on map's cross lay under the pins shown then (the check of 29 Nov 2026, shot 221).
GW.PINS_AGAIN, GW.TOP_LEVEL = 0.3, 9890
function GW.OverPins(c, marks, level, again)
  if not again and C_Timer then ns.After(GW.PINS_AGAIN, function() GW.OverPins(c, marks, level, true) end) end
  local ours = {}
  -- (Ours: the entrance flags, Show on map's marks, the faces, the crest and Back to the quest.)
  local QM = ns.QuestLogMarks or {}
  for _, list in ipairs({ GW.marks, ns.MapMark.marks, QM.pins or {}, { QM.crest, GW.back } }) do
    for _, m in pairs(list) do ours[m] = true end
  end
  local s, l = GW.Topmost(c, 3, nil, nil, ours)
  local sc = GK.Part(WorldMapFrame, "ScrollContainer") -- (the canvas's holder: its other frames too)
  if sc then s, l = GW.Topmost(sc, 2, s, l, ours) end
  -- A map addon's own layer on the map's window counts too, and a pin above level drawn under: over both, the cross
  -- still lay under a map addon's pins (the check of 29 Nov 2026 19:18, shot 221). (Our marks stay inside the map's
  -- clipped view.)
  s, l = GW.Topmost(WorldMapFrame, 1, s, l, ours)
  if GW.Higher(s, 0, "DIALOG", 0) then s, l = "DIALOG", 0 end
  local lvl = math.max(level, l + 1)
  if lvl > GW.TOP_LEVEL then
    s, lvl = GW.Above(s), level
    if GW.Higher(s, 0, "DIALOG", 0) then s = "DIALOG" end
  end
  for _, m in ipairs(marks) do
    if m:IsShown() then m:SetFrameStrata(s); GW.SetLevel(m, lvl) end
  end
end
-- f to level lvl, the frames on it (a flag's crest) kept as far above it as they were.
function GW.SetLevel(f, lvl)
  local old, kids = f:GetFrameLevel() or 0, {}
  local function walk(x)
    for _, k in ipairs({ x:GetChildren() }) do kids[#kids + 1] = { k, (k:GetFrameLevel() or 0) - old }; walk(k) end
  end
  walk(f)
  f:SetFrameLevel(lvl)
  for _, k in ipairs(kids) do k[1]:SetFrameLevel(math.max(lvl + 1, lvl + k[2])) end
end

---------------------------------------------------------------------------
-- The Social window: the Fellowship tab (§10.5)
---------------------------------------------------------------------------
-- The window the game shows as its Social window: WoW Forever's SocialUIFrame (the check of 21 Nov 2026), else
-- FriendsFrame.
function GW.SocialHost()
  local h = rawget(_G, "SocialUIFrame")
  if type(h) == "table" and h.HookScript then return h end
  return FriendsFrame
end

local function inviteButton(p)
  local b = GK.Try("Button", p, "UIPanelButtonTemplate") or CreateFrame("Button", nil, p)
  b:SetText(L.INVITE_HEROES)
  local fs = b.GetFontString and b:GetFontString()
  b:SetSize(math.max(131, (fs and fs:GetStringWidth() or 100) + 28), 22)
  b:SetPoint("BOTTOMLEFT", 8, 8)
  b:SetScript("OnClick", function() ns.GameWays.InviteName() end)
  return b
end

-- Our page (the owner after the check of 23 Nov 2026, of rows in the friends list's look: "The adventurer tab should be
-- here. This looks like shit"; the pick: "Book's cards, 1 column"): the fellowship's banner (the Leader's click opens
-- the book's banner page), Open to group up, then the book's own Adventurer cards in one column at the window's width
-- (narrow, UI/Pages/Heroes.lua), the Friends of the fellowship under their heading, scrolling with the book's fades;
-- Invite Adventurers, the game's red button, at its foot. No fellowship yet: one line, Open the book. Drawn dark on the
-- game's inset, as the window's own lists (the owner's style guide picks, 28 Nov 2026 evening: "Game look for lists",
-- then "Book's cards, dark"): Theme:Dark, the name in the game's gold.
GW.SOCIAL_W = 232 -- (the cards' width where the window has none yet: WoW Forever's is about 260 wide)
local function socialPage(p)
  local UI = ns.UI
  local sheet = CreateFrame("Frame", nil, p)
  sheet:SetPoint("TOPLEFT"); sheet:SetPoint("BOTTOMRIGHT", 0, 34)
  local b = CreateFrame("Button", nil, sheet)
  b:SetPoint("TOPLEFT", 8, -6); b:SetPoint("TOPRIGHT", -8, -6); b:SetHeight(36)
  b.crest = UI.Crest(b, 32, 32)
  b.crest:SetPoint("LEFT"); b.crest:EnableMouse(false)
  b.name = UI.Text(b, 15, "titleGold", "title")
  b.name:SetPoint("LEFT", b.crest, "RIGHT", 8, 0); b.name:SetPoint("RIGHT")
  local glow = b:CreateTexture(nil, "HIGHLIGHT")
  glow:SetAllPoints(); glow:SetColorTexture(1, 0.9, 0.6, 0.12)
  b:SetScript("OnClick", function() ns.Sound("choose"); GV.EditBanner() end)
  UI.Tooltip(b, L.BANNER_EDIT_TIP)
  p.banner = b
  p.scroll = UI.Scroll(sheet)
  p.scroll:SetPoint("TOPLEFT", 8, -48); p.scroll:SetPoint("BOTTOMRIGHT", -10, 4)
  local R, T = p.scroll.child, ns.Together
  p.tick = UI.LabeledCheck(R, GW.SOCIAL_W, L.COMPANY_LABEL,
    function() return T:UpForCompany(current(), ns.Me()) and L.COMPANY_ON_TIP or L.COMPANY_OFF_TIP end,
    function() return T:UpForCompany(current(), ns.Me()) end, function(v) T:SetCompany(v) end)
  local function menu(c)
    local items = GV.CardItems(c.f, c.who, c.ctx)
    if #items > 0 then ns.GameWays:Menu(c, items) end
  end
  p.cards = UI.Pool(function()
    return ns.AdventurerCard(R, { narrow = true, click = menu, menu = function(c) return GV.CardItems(c.f, c.who, c.ctx) end,
      hasMenu = function(c) return not c.ctx.watching and c.who ~= ns.Me() end })
  end)
  p.friends = UI.SectionHeader(R, GW.SOCIAL_W)
  p.none = UI.WrapText(R, 13, "ink2", GW.SOCIAL_W, "book")
  p.none:SetText(L.GV_NO_FELLOWSHIP)
  p.open = UI.TextButton(R, L.GV_OPEN_BOOK, function() GV.Book("welcome") end, "primary")
end

function GW:Social()
  local host = self.SocialHost()
  if (self.social and self.social.host == host) or InCombatLockdown() or not host then return self.social end
  -- (WoW Forever's window loaded after FriendsFrame had ours: the old tab goes.)
  if self.social then self.social.tabs:SetShown(false); self.social.cover:Hide() end
  local p = GW.MakeCover(host)
  ns.Theme:Dark(socialPage, p)
  p.invite = inviteButton(p)
  local tabs = GW.MakeTabs(host, { { "fellowship", L.NAV_HEROES } }, function() GW:ChooseSocial() end, { side = true })
  local w = window(host, p, tabs, L.NAV_HEROES)
  w.skip[p.invite] = true
  p:HookScript("OnShow", function() GW:RefreshSocial() end)
  host:HookScript("OnShow", function() GW:ShowSocialTab() end)
  -- Redrawn with the fellowship's state, and after a fight where a card could not be made (UI/GameKit.lua).
  self.socialView = { parent = p, Refresh = function() GW:RefreshSocial() end }
  GK.views[#GK.views + 1] = self.socialView
  self.social = w
  self:ShowSocialTab()
  return w
end

function GW:RefreshSocial()
  local w = self.social
  if not (w and w.cover:IsShown()) then return end
  ns.Theme:Dark(GW.FillSocial, self, w)
end
function GW:FillSocial(w)
  local p, ctx, me = w.cover, ns.Pages:Context(), ns.Me()
  local f = ctx.f
  local s = ns.UI.Stack(p.scroll.child)
  local cw = (p.scroll:GetWidth() or 0) > 100 and p.scroll:GetWidth() or GW.SOCIAL_W
  p.banner:SetShown(f ~= nil)
  p.none:SetShown(f == nil); p.open:SetShown(f == nil)
  local n = 0
  if not f then
    p.tick:Hide(); p.friends:Hide()
    p.none:SetWidth(cw)
    s:Place(p.none, p.none:GetStringHeight(), 10)
    s:Place(p.open, 28, 0)
  else
    p.banner.crest:Set(f.color, f.emblem)
    p.banner.name:SetText(f.name)
    -- The banner is the Leader's to change (§4.8): only theirs is a button.
    p.banner:EnableMouse(not ctx.watching and ns.Permissions.Can(f, me, "banner"))
    local tick = ns.Together:CanCompany(f) and not ctx.watching
    p.tick:SetShown(tick)
    if tick then p.tick.box:Refresh(); p.tick:SetWidth(cw); s:Place(p.tick, 24, 6) end
    local function place(name)
      local c = p.cards:Get(n + 1)
      if not c then GK.dirty[self.socialView] = true return end -- (in combat: drawn when it ends)
      n = n + 1
      s:Place(c, c:Fill(f, name, ctx, cw), 6)
    end
    local adv, friends = GV.Adventurers(f)
    for _, name in ipairs(adv) do place(name) end
    p.friends:SetShown(#friends > 0)
    if #friends > 0 then
      p.friends:SetText(L.FOLD_FRIENDS:format(#friends)); p.friends:SetWidth(cw)
      s:Skip(4); s:Place(p.friends, 29, 6)
      for _, name in ipairs(friends) do place(name) end
    end
  end
  p.cards:HideFrom(n + 1)
  p.scroll:SetContentHeight(s.y)
  p.invite:SetShown(f ~= nil and not ctx.watching and ns.Permissions.Can(f, me, "invite"))
end

-- The fellowship's banner in our ground beside the portrait, where it has the room: there it was an empty band
-- under the title, our list starting low (the check of 29 Nov 2026 19:18, shot 224); else at our page's top.
function GW.SocialBanner(p)
  local b = p.banner
  local up = p.head:IsShown() and (p.headH or 0) >= b:GetHeight()
  b:ClearAllPoints()
  if up then
    b:SetPoint("LEFT", p.head, "LEFT", 8, 0); b:SetPoint("RIGHT", p.head, "RIGHT", -8, 0)
    b.layoutBeside = true -- (beside our page by design: the layout check, Dev/Layout.lua)
    b:SetFrameLevel(p.head:GetFrameLevel() + 2)
  else
    b:SetPoint("TOPLEFT", 8, -6); b:SetPoint("TOPRIGHT", -8, -6)
    b.layoutBeside = nil
  end
  p.scroll:ClearAllPoints()
  p.scroll:SetPoint("TOPLEFT", 8, up and -6 or -48); p.scroll:SetPoint("BOTTOMRIGHT", -10, 4)
end

function GW:ChooseSocial()
  local w = self:Social()
  if not w then return false end
  GW.PlaceCover(w.cover, w.host, w.skip)
  GW.SocialBanner(w.cover)
  pick(w, "fellowship")
  self.paths.social = w.tabs.path
  self:RefreshSocial()
  return true
end

-- Opens the Social window at the Fellowship tab; false in combat (an addon may not open it then: the book instead).
function GW:OpenSocial()
  if InCombatLockdown() then return false end
  local host = self.SocialHost()
  if host and not host:IsShown() and ToggleFriendsFrame then ToggleFriendsFrame(1) end
  host = self.SocialHost()
  if not (host and host:IsShown() and self.social and self.social.tabs.buttons[1]:IsShown()) then return false end
  return self:ChooseSocial()
end

-- Not on your own: the Fellowship tab is about the others (§10.5). With no fellowship it says how to find one.
function GW:ShowSocialTab()
  local w = self.social
  if not w then return end
  local f = current()
  local on = S:InGame("social") and not (f and f.solo)
  w.tabs:SetShown(on)
  if not on then w.cover:Hide() return end
  if not w.cover:IsShown() then w.tabs:Place() end
  self.paths.social = w.tabs.path
end


---------------------------------------------------------------------------
-- The Professions window: the Fellowship tab and the recipe's part (§10.6)
---------------------------------------------------------------------------
function GW:Professions()
  if self.prof or InCombatLockdown() or not ProfessionsFrame then return self.prof end
  local host = ProfessionsFrame
  local p = GW.MakeCover(host)
  -- As the window's own Recipes tab, at every size (U362, the owner's picks of 28 Nov 2026: "List left, card right",
  -- "The game's look always"): the list in an inset on the left, the picked row's card in one on the right.
  p.state = { fold = {} }
  local ui = {}
  function ui.redraw() p.view:Refresh(); p.card:Refresh() end
  function ui.pick(key) p.state.pick = key; ui.redraw() end
  p.left = GK.Try("Frame", p, "InsetFrameTemplate") or CreateFrame("Frame", nil, p)
  p.left:SetPoint("TOPLEFT", 4, -4); p.left:SetPoint("BOTTOMLEFT", 4, 4); p.left:SetWidth(GW.PROF_LIST_W)
  p.right = GK.Try("Frame", p, "InsetFrameTemplate") or CreateFrame("Frame", nil, p)
  p.right:SetPoint("TOPLEFT", p.left, "TOPRIGHT", 6, 0); p.right:SetPoint("BOTTOMRIGHT", -4, 4)
  p.view = GK.View(p.left, { rows = function(_, ctx) return GV.CraftList(ctx, p.state, ui) end, inset = { 8, 8, 8, 8 },
    look = "recipes" })
  p.card = GK.View(p.right, { rows = function(_, ctx) return GV.CraftCard(ctx, p.state, ui) end, inset = { 16, 14, 16, 14 } })
  p.ui = ui
  -- (Recipes: the window's own content, our tab only where it shows no tabs of its own: the owner, 7 Dec 2026, "you
  -- cannot go back".)
  local tabs = GW.MakeTabs(host, { { "fellowship", L.NAV_CRAFTING }, { "recipes", L.GV_TAB_RECIPES } }, function(key)
    if key == "recipes" then p:Hide() else GW:ChooseProfessions() end
  end, { home = "recipes" })
  local w = window(host, p, tabs)
  p:HookScript("OnShow", function() ui.redraw() end)
  host:HookScript("OnShow", function() GW:ShowProfTab() end)
  self.prof = w
  self:Recipe()
  self:ShowProfTab()
  return w
end

GW.PROF_LIST_W = 300
function GW:ChooseProfessions()
  local w = self:Professions()
  if not w then return false end
  GW.PlaceCover(w.cover, w.host, w.skip)
  pick(w, "fellowship")
  self.paths.professions = w.tabs.path
  w.cover.ui.redraw()
  return true
end

function GW:ShowProfTab()
  local w = self.prof
  if not w then return end
  local f = current()
  local on = S:InGame("crafting") and f ~= nil and not f.solo
  w.tabs:SetShown(on)
  if not on then w.cover:Hide() end
  if on and not w.cover:IsShown() then w.tabs:Place() end
  self.paths.professions = on and w.tabs.path or self.paths.professions
  self:ShowRecipe()
end

-- The recipe's part: inside the recipe's details (its form), under a heading in the game's fonts. Where the window has
-- no such form there is none (nothing of ours beside a window, §10; the Fellowship tab keeps Crafting).
function GW:Recipe()
  if self.recipePart or InCombatLockdown() then return self.recipePart end
  local page = GK.Part(ProfessionsFrame, "CraftingPage")
  local form = page and GK.Part(page, "SchematicForm")
  if not form then self.paths.recipe = "none" return nil end
  local p = CreateFrame("Frame", nil, form)
  p:SetHeight(120)
  p.form = form
  GW.PlaceRecipe(p)
  p.title = p:CreateFontString(nil, "ARTWORK")
  if not pcall(p.title.SetFontObject, p.title, "GameFontNormalMed2") then p.title:SetFontObject("GameFontNormal") end
  p.title:SetPoint("TOPLEFT"); p.title:SetText(L.GAME_MENU_SHORT)
  p.list = GK.List(p)
  p.list.sf:SetPoint("TOPLEFT", 0, -20); p.list.sf:SetPoint("BOTTOMRIGHT")
  self.paths.recipe = "form"
  p:Hide()
  if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("ProfessionsRecipeListMixin.Event.OnRecipeSelected", function(_, info)
      GW.recipe = type(info) == "table" and info or nil
      GW:ShowRecipe()
    end, GW)
  else
    self.paths.recipe = "none"
  end
  -- Redrawn with the fellowship's state, as the views are.
  self.recipeView = { parent = ProfessionsFrame, Refresh = function() GW:ShowRecipe() end }
  GK.views[#GK.views + 1] = self.recipeView
  self.recipePart = p
  return p
end

-- Inside the form's width and above its Track Recipe tick (our list's scroll arrows lay on it, 300 wide past the
-- form's edge: the check of 29 Nov 2026, shot 228); 12 over the form's foot where it has no such tick.
GW.RECIPE_PAD = 16
function GW.PlaceRecipe(p)
  local form = p.form
  local track = GK.Part(form, "TrackRecipeCheckbox") or GK.Part(form, "TrackRecipeCheckBox")
  local tt, fb = track and track:IsShown() and track:GetTop(), form:GetBottom()
  local up = (tt and fb) and math.max(12, tt - fb + 4) or 12
  p:ClearAllPoints()
  p:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", GW.RECIPE_PAD, up)
  p:SetPoint("BOTTOMRIGHT", form, "BOTTOMRIGHT", -GW.RECIPE_PAD, up)
  p.up = up
end

-- The recipe that shows: who else makes what it makes, and the asks for it. Hidden for an enchant (it makes no item).
function GW:ShowRecipe()
  local p = self.recipePart
  if not p then return end
  local f, info = current(), self.recipe
  local item = info and info.recipeID and ns.Crafting.Output(info.recipeID)
  if not (item and f and not f.solo and S:InGame("recipe") and ProfessionsFrame:IsShown()) then p:Hide() return end
  GW.PlaceRecipe(p)
  p:Show()
  if not p.list:Set(GV.Recipe(f, item, info.name, info.learned)) then GK.dirty[self.recipeView] = true end
end

---------------------------------------------------------------------------
-- The calendar (§10.7): each Gathering is our crest on its day
---------------------------------------------------------------------------
-- The day a day button shows: { year, month, day }. The button's own fields where the game sets them, else from the
-- month's first weekday.
function GW.DayOf(b, i)
  local info = C_Calendar and C_Calendar.GetMonthInfo and C_Calendar.GetMonthInfo(0)
  if not info then return nil end
  local month, year = info.month, info.year
  if type(b.day) == "number" and type(b.monthOffset) == "number" then
    local m, y = month + b.monthOffset, year
    if m < 1 then m, y = 12, y - 1 elseif m > 12 then m, y = 1, y + 1 end
    return { year = y, month = m, day = b.day }
  end
  if not i then return nil end
  local before = ((info.firstWeekday or 1) - (CALENDAR_FIRST_WEEKDAY or 1)) % 7
  local d = i - before
  if d < 1 or d > (info.numDays or 31) then return nil end
  return { year = year, month = month, day = d }
end
local function dayButtonIndex(b)
  for i = 1, 42 do if rawget(_G, "CalendarDayButton" .. i) == b then return i end end
end

-- The Gatherings on a day, soonest first.
function GW.GatheringsOn(f, day)
  local out = {}
  for _, g in ipairs(day and f and ns.Gatherings:Upcoming(f) or {}) do
    local t = date("*t", g.at)
    if t.year == day.year and t.month == day.month and t.day == day.day then out[#out + 1] = g end
  end
  return out
end

-- Our day page stands where the game opens an event's details: at the calendar's right edge, as its event window. In
-- its frame, the book's own Gathering card for each Gathering of the day and Schedule at its foot, as tall as the
-- calendar and scrolling past that (GW.CalRoom; the owner after the check of 23 Nov 2026, of rows in the
-- game's look: "Looks like shit"; the pick: "Book's Gathering cards"). Drawn dark on the frame's own inset (the style
-- guide's picks, 28 Nov 2026 evening: "Game look for lists", then "Book's cards, dark"): Theme:Dark, the day in gold.
-- The scroll's height is set, not left to its anchors: in the game the cut page showed no fade and no bar (the view
-- read before the page's new height reached it).
GW.CAL_W, GW.CAL_MIN, GW.CAL_CHROME = 360, 200, 76 -- (chrome: the title bar, the paper's edges, the scroll's room at its end)
function GW:Calendar()
  if self.cal or InCombatLockdown() or not CalendarFrame then return self.cal end
  local UI = ns.UI
  local p = GK.Frame(CalendarFrame, GW.CAL_W, GW.CAL_MIN, L.NAV_GATHERINGS)
  p:SetPoint("TOPLEFT", CalendarFrame, "TOPRIGHT", -8, -24)
  local sheet = CreateFrame("Frame", nil, p)
  sheet:SetPoint("TOPLEFT", 6, -26); sheet:SetPoint("BOTTOMRIGHT", -6, 6)
  ns.Theme:Dark(function()
    p.scroll = UI.Scroll(sheet)
    p.scroll:SetPoint("TOPLEFT", 12, -10); p.scroll:SetPoint("TOPRIGHT", -12, -10)
    local R, w = p.scroll.child, GW.CAL_W - 36
    p.head = UI.Text(R, 15, "titleGold", "title")
    p.none = UI.WrapText(R, 13, "ink2", w, "book")
    p.none:SetText(L.GV_DAY_NONE)
    p.cards = UI.Pool(function() return ns.GatherCard(R, w) end)
    p.schedule = UI.TextButton(R, L.G_SCHEDULE, function() if p.n then GW.Schedule(p.n) end end, "primary")
  end)
  p:Hide()
  CalendarFrame:HookScript("OnHide", function() p:Hide() end)
  CalendarFrame:HookScript("OnShow", function() GW:MarkCalendar() end)
  -- The game's own event windows take the place back.
  for _, k in ipairs({ "CalendarViewEventFrame", "CalendarCreateEventFrame" }) do
    local fr = rawget(_G, k)
    if type(fr) == "table" and fr.HookScript then fr:HookScript("OnShow", function() p:Hide() end) end
  end
  if type(CalendarFrame_Update) == "function" then hooksecurefunc("CalendarFrame_Update", function() GW:MarkCalendar() end) end
  -- A day's right-click: Schedule in the game's own menu for the day; where that menu is not the one we know, our page
  -- for that day opens instead (with Schedule).
  if Menu and Menu.ModifyMenu then
    pcall(Menu.ModifyMenu, "MENU_CALENDAR_DAY", function(owner, root)
      GW.calMenuAt = GetTime()
      local f = current()
      if not (f and not f.solo and S:InGame("calendar") and root and root.CreateTitle) then return end
      local day = type(owner) == "table" and GW.DayOf(owner, dayButtonIndex(owner))
      local n = day and ns.GatherForm.DayOf(time({ year = day.year, month = day.month, day = day.day, hour = 12 }))
      if not n then return end
      if root.CreateDivider then root:CreateDivider() end
      root:CreateTitle(L.GAME_MENU_SHORT)
      root:CreateButton(L.G_SCHEDULE, function() GW.Schedule(n) end)
    end)
  end
  for i = 1, 42 do
    local b = rawget(_G, "CalendarDayButton" .. i)
    if b then b:HookScript("OnClick", function(btn, button)
      if button ~= "RightButton" then return end
      ns.After(0.05, function()
        if GW.calMenuAt and GetTime() - GW.calMenuAt < 0.5 then GW.paths.calendar = "menu" return end
        GW.paths.calendar = "page"
        GW:CalendarDay(GW.DayOf(btn, i))
      end)
    end) end
  end
  -- (Drawn again after a fight only while it is up: the review of 24 Nov 2026 found one closed in combat back by itself.)
  self.calView = { parent = p, Refresh = function() if p:IsShown() then GW:CalendarDay(GW.calDay) end end }
  GK.views[#GK.views + 1] = self.calView
  self.cal = p
  return p
end

-- The day page's height: the game's calendar's (the owner after the check of 29 Nov 2026 19:18, note 229: "Should be
-- same size as the ingame calendar"; the 12:16 batch's "down to the screen's foot" undone). Its top 24 under the
-- calendar's, beside the month's banner, so its foot is the calendar's foot.
function GW.CalRoom() return math.max(GW.CAL_MIN, (CalendarFrame:GetHeight() or 0) - 24) end

-- Schedule opens the book's form at that day (§6).
function GW.Schedule(n)
  local W = ns.Window
  W:WhenBuilt(function() ns.Watch:Leave(); W:Open("gatherings"); ns.GatherForm:Open(n) end)
end

-- Each day with a Gathering: our crest (about the size of the day's number) and the first one's name.
GW.DAY_CREST = 26
-- The day's events the game shows (its EventButton1, 2, ...), and the topmost of them (by its top; unknown: the first).
-- WoW Forever stacks them up from the day's foot (shot 219 of the check of 22 Nov 2026).
function GW.DayEvents(b)
  local base, n, top = b.GetName and b:GetName(), 0, nil
  for j = 1, 8 do
    local e = base and rawget(_G, base .. "EventButton" .. j)
    if e and e.IsShown and e:IsShown() then
      n = n + 1
      if not top or (e:GetTop() or 0) > (top:GetTop() or 0) then top = e end
    end
  end
  return n, top
end
-- The first one's name as one more line of the day's events, in the game's event font: under the day's number, or over
-- the game's own events where it shows some, as their next line (the review of 24 Nov 2026: under the number it lay over
-- Tuesday's "Call to Arms"); where they leave no line under the number and the crest, the crest's tooltip alone names it.
function GW.PlaceDayName(m, b)
  local _, top = GW.DayEvents(b)
  local n = m.name
  n:ClearAllPoints()
  if top then
    n:SetPoint("BOTTOMLEFT", top, "TOPLEFT", 0, 1); n:SetPoint("BOTTOMRIGHT", top, "TOPRIGHT", 0, 1)
  else
    n:SetPoint("TOPLEFT", b, "TOPLEFT", 6, -(GW.DAY_CREST + 2)); n:SetPoint("TOPRIGHT", b, "TOPRIGHT", -4, -(GW.DAY_CREST + 2))
  end
  local et, bt = top and top:GetTop(), b:GetTop()
  n:SetShown(not top or (et ~= nil and bt ~= nil and et + 1 + (n:GetStringHeight() or 0) <= bt - GW.DAY_CREST - 2))
end
function GW:MarkCalendar()
  local f = current()
  local on = f and not f.solo and S:InGame("calendar") and CalendarFrame and CalendarFrame:IsShown()
  for i = 1, 42 do
    local b = rawget(_G, "CalendarDayButton" .. i)
    local list = on and b and self.GatheringsOn(f, self.DayOf(b, i)) or {}
    local m = self.calMarks[i]
    if #list > 0 and not m and not InCombatLockdown() then
      m = crestButton(b, GW.DAY_CREST, function(btn) GW:CalendarDay(btn.day) end, function(btn) return btn.tip end,
        b:GetFrameLevel() + 5)
      m:SetPoint("TOPRIGHT", -2, -2)
      m.name = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      m.name:SetJustifyH("LEFT"); m.name:SetWordWrap(false)
      self.calMarks[i] = m
    end
    if m then
      m:SetShown(#list > 0)
      if #list > 0 then
        local G, lines = ns.Gatherings, {}
        for _, g in ipairs(list) do
          lines[#lines + 1] = G.What(g) .. "\n" .. L.COMING_GATHER_LINE:format(G.When(g.at), G.Counts(g, f).yes)
        end
        m.day, m.tip = self.DayOf(b, i), table.concat(lines, "\n\n")
        m.crest:Set(f.color, f.emblem)
        m.name:SetText(G.What(list[1]))
        self.PlaceDayName(m, b)
      end
    end
  end
end

-- Our page for a day: the date, a card for each of its Gatherings (none: one line), and Schedule for today and the six
-- days after it (§6). A card not made in combat: the page is drawn again when the fight ends.
function GW:CalendarDay(day)
  local p = self:Calendar()
  local f = current()
  if not p or not day or not f or f.solo or not S:InGame("calendar") then if p then p:Hide() end return end
  ns.Theme:Dark(GW.FillDay, self, p, f, day)
end
function GW:FillDay(p, f, day)
  local fresh = not p:IsShown() or day ~= self.calDay -- (another day, or opened again: from its top)
  self.calDay = day
  p:Show()
  local at = time({ year = day.year, month = day.month, day = day.day, hour = 12 })
  local s, me, n = ns.UI.Stack(p.scroll.child), ns.Me(), 0
  p.head:SetText(date(L.G_DAY_FORMAT, at))
  s:Place(p.head, 20, 10)
  local list = self.GatheringsOn(f, day)
  for i, g in ipairs(list) do
    local card = p.cards:Get(i)
    if not card then GK.dirty[self.calView] = true break end
    n = i
    s:Place(card, card:Fill(f, g, me), 16)
  end
  p.cards:HideFrom(n + 1)
  p.none:SetShown(#list == 0)
  if #list == 0 then s:Place(p.none, p.none:GetStringHeight(), 12) end
  p.n = ns.GatherForm.DayOf(at)
  p.schedule:SetShown(p.n ~= nil)
  if p.n then s:Place(p.schedule, 28, 0) end
  -- As tall as the calendar, whatever it holds; more than that scrolls inside it (UI.Scroll: "More below").
  local h = GW.CalRoom()
  p:SetHeight(h)
  p.scroll:SetHeight(h - GW.CAL_CHROME + 24) -- (its foot 16 over the frame's)
  p.scroll:SetContentHeight(s.y)
  if fresh then p.scroll:ToTop() end
end

---------------------------------------------------------------------------
-- Made once out of combat, once Part of the game is picked (whoever keeps Its own book, the default, gets none of
-- these frames or hooks); the game's windows that load later are hooked when they do.
---------------------------------------------------------------------------
function GW:Install()
  if InCombatLockdown() or S:Get("lives") ~= "game" then return end
  if WorldMapFrame and not self.mapHooked then
    self.mapHooked = true
    self:Map()
    -- It always opens on Map (§10.4).
    WorldMapFrame:HookScript("OnShow", function() GW:ChooseMap("map"); GW:ShowMapTabs(); GW:PlaceEntrances() end)
    WorldMapFrame:HookScript("OnSizeChanged", function() if GW.mapKey and GW.mapKey ~= "map" then GW:ChooseMap(GW.mapKey) else GW:ShowMapTabs() end end)
    for _, k in ipairs({ "Maximize", "Minimize" }) do
      pcall(hooksecurefunc, WorldMapFrame, k, function() ns.After(0, function() GW:ShowMapTabs() end) end)
    end
    pcall(hooksecurefunc, WorldMapFrame, "OnMapChanged", function() GW:PlaceEntrances() end)
    self:ShowMapTabs()
  end
  if self.SocialHost() then self:Social() end
  if ProfessionsFrame then self:Professions() end
  if CalendarFrame then self:Calendar() end
end
ns:On("LOGIN", function() GW:Install() end)
ns:RegisterEvent("ADDON_LOADED", function() if ns.char then GW:Install() end end)
ns:On("COMBAT", function(inCombat)
  if inCombat then return end
  GW:Install()
  GW:PlaceEntrances(); GW:MarkCalendar()
end)
ns:On("SETTING", function(key)
  if key ~= "lives" then return end
  GW:Install()
  GW:ShowMapTabs(); GW:ShowSocialTab(); GW:ShowProfTab(); GW:PlaceEntrances(); GW:MarkCalendar()
end)
ns:On("FELLOWSHIP", function() GW:MarkCalendar(); GW:ShowSocialTab() end)
