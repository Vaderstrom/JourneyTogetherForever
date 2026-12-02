-- Part of the game's look (U295-U299, SPEC §10.3): our part of a game window drawn the game's way: its fonts, frames,
-- buttons and art, a list as the game's quest list. A view is a list of rows
-- made from a list of row specs (the game views, UI/GameViews.lua). Nothing is made in combat: a view first asked for
-- in combat is drawn when the fight ends.
local _, ns = ...
local L = ns.L
local GK = { views = {} }
ns.GameKit = GK

-- A game template when this client has it, else nil (WoW Forever's may lack one; the check shows which it took).
local function try(kind, parent, template)
  if template and C_XMLUtil and C_XMLUtil.GetTemplateInfo and not C_XMLUtil.GetTemplateInfo(template) then return nil end
  local ok, f = pcall(CreateFrame, kind, nil, parent, template)
  return ok and f or nil
end
GK.Try = try
-- A part a template gave the frame (its TitleText, CloseButton, ScrollBar): a field of its own, never a method.
local function part(f, key)
  local v = rawget(f, key)
  return type(v) == "table" and v or nil
end
GK.Part = part

local function font(fs, object, fallback)
  if not (fs.SetFontObject and pcall(fs.SetFontObject, fs, object)) then fs:SetFont(ns.Theme.FONT_BODY, fallback or 12, "") end
end

-- A window drawn as the game's own (its dark frame with a title bar and a close button; a tooltip's frame where the
-- client has no such template). The close button hides only ours: the game's default calls HideUIPanel.
function GK.Frame(parent, w, h, title)
  local f = try("Frame", parent, "BasicFrameTemplateWithInset")
  f = f or CreateFrame("Frame", nil, parent, "BackdropTemplate")
  local close = part(f, "CloseButton")
  if not close and f.SetBackdrop then
    pcall(f.SetBackdrop, f, { bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32,
      insets = { left = 8, right = 8, top = 8, bottom = 8 } })
  end
  f:SetSize(w, h)
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  local t = part(f, "TitleText") or part(f, "title")
  if not t then
    t = f:CreateFontString(nil, "OVERLAY")
    t:SetPoint("TOP", 0, -5)
    font(t, "GameFontNormal", 12)
  end
  f.titleText = t
  t:SetText(title or L.ADDON_NAME)
  if close then close:SetScript("OnClick", function() f:Hide() end) end
  return f
end

---------------------------------------------------------------------------
-- The list: rows from specs
---------------------------------------------------------------------------
-- A row spec: { kind = "head" | "group" | "text" | "row" | "button" | "buttons" | "check" | "search" | "gap",
-- text, sub, right, icon (a file, an atlas "|A..." or a class "class:WARRIOR"), color = { r, g, b }, faded, tip (a
-- string or lines), onClick (row, button, back), enabled, get / set (check), buttons = { { label, fn, enabled } },
-- value, onEnter(text), onChange(text) and links (search), h (gap), open (group: unfolded) }. Rows taller than one
-- line wrap.
GK.ROW_H, GK.PAD = 20, 4

-- The look (SPEC §10.3): a list as the game's quest list (dark, gold headers). Its quieter words a light grey at the
-- game's size (0.6 at its small size were the faint footnotes of the check of 29 Nov 2026, shot 227). "recipes": as
-- the Professions window's recipe list (the Crafting tab, suggestion 8 of that check): rows in the game's white, not
-- gold, the picked one alone lit.
GK.PAL = {
  dark = { head = { 1, 0.82, 0 }, text = { 1, 1, 1 }, link = { 1, 0.82, 0 }, faded = { 0.78, 0.78, 0.78 },
    line = { 1, 0.82, 0, 0.25 }, headFont = "GameFontNormalLarge", textFont = "GameFontHighlight",
    rowFont = "GameFontNormal", subFont = "GameFontHighlightSmall" },
}
GK.PAL.recipes = setmetatable({ link = { 0.95, 0.95, 0.95 }, rowFont = "GameFontHighlight" }, { __index = GK.PAL.dark })
local function tipOf(owner, tip)
  if not tip then return end
  owner:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local lines = type(tip) == "table" and tip or { tip }
    for i, l in ipairs(lines) do
      if i == 1 then GameTooltip:SetText(l, 1, 0.82, 0, 1, true) else GameTooltip:AddLine(l, 1, 1, 1, true) end
    end
    GameTooltip:Show()
  end)
  owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function setIcon(tex, icon)
  if not icon then tex:Hide() return end
  tex:Show()
  tex:SetTexCoord(0, 1, 0, 1)
  local class = type(icon) == "string" and icon:match("^class:(%u+)$")
  if class then
    if not ns.SetClassIcon(tex, class) then ns.UI.SetIcon(tex, ns.ICONS.heroes) end
  elseif type(icon) == "string" and icon:sub(1, 3) == "|A:" then
    tex:SetAtlas(icon:sub(4))
  else
    tex:SetTexture(icon)
  end
end
local function rgb(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

local MAKE = {}
function MAKE.head(p, pal)
  local f = CreateFrame("Button", nil, p)
  f:SetScript("OnClick", function(self) if self.spec and self.spec.onClick then self.spec.onClick(self) end end)
  f.text = f:CreateFontString(nil, "ARTWORK")
  font(f.text, pal.headFont, 14)
  f.text:SetPoint("TOPLEFT", 0, -2); f.text:SetJustifyH("LEFT")
  f.line = f:CreateTexture(nil, "ARTWORK")
  f.line:SetHeight(1); f.line:SetPoint("BOTTOMLEFT"); f.line:SetPoint("BOTTOMRIGHT")
  f.line:SetColorTexture(pal.line[1], pal.line[2], pal.line[3], pal.line[4])
  return f
end
function MAKE.text(p, pal)
  local f = CreateFrame("Frame", nil, p)
  f.text = f:CreateFontString(nil, "ARTWORK")
  font(f.text, pal.textFont, 11)
  f.text:SetPoint("TOPLEFT"); f.text:SetJustifyH("LEFT"); f.text:SetWordWrap(true)
  return f
end
function MAKE.row(p, pal)
  local b = CreateFrame("Button", nil, p)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(16, 16); b.icon:SetPoint("TOPLEFT", 0, -2)
  b.text = b:CreateFontString(nil, "ARTWORK")
  font(b.text, pal.rowFont, 12)
  b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(true)
  b.right = b:CreateFontString(nil, "ARTWORK")
  font(b.right, pal.subFont, 11)
  b.right:SetPoint("TOPRIGHT", -2, -3); b.right:SetJustifyH("RIGHT")
  b.sub = b:CreateFontString(nil, "ARTWORK")
  font(b.sub, pal.subFont, 11)
  b.sub:SetJustifyH("LEFT"); b.sub:SetWordWrap(true)
  -- The quest log's own highlight under the mouse.
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  if not hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight") then hl:SetColorTexture(1, 1, 1, 0.08) end
  hl:SetBlendMode("ADD"); hl:SetAlpha(0.5)
  b.hl = hl
  -- The picked row (its card shows beside the list): the game's own picked-row light, as in its recipe list.
  b.sel = b:CreateTexture(nil, "BACKGROUND")
  b.sel:SetAllPoints()
  if not b.sel:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight") then b.sel:SetColorTexture(1, 0.82, 0, 0.15) end
  b.sel:SetBlendMode("ADD"); b.sel:SetVertexColor(1, 0.82, 0, 0.6)
  b.sel:Hide()
  b:SetScript("OnClick", function(self, button) if self.spec and self.spec.onClick then self.spec.onClick(self, button) end end)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  return b
end
function MAKE.button(p)
  local b = try("Button", p, "UIPanelButtonTemplate") or CreateFrame("Button", nil, p)
  b:SetScript("OnClick", function(self) if self.fn then self.fn(self) end end)
  return b
end
function MAKE.buttons(p)
  local f = CreateFrame("Frame", nil, p)
  f.list = {}
  return f
end
function MAKE.check(p)
  local f = CreateFrame("Frame", nil, p)
  f.box = try("CheckButton", f, "UICheckButtonTemplate") or CreateFrame("CheckButton", nil, f)
  f.box:SetSize(22, 22); f.box:SetPoint("LEFT", -3, 0)
  f.text = f:CreateFontString(nil, "ARTWORK")
  font(f.text, "GameFontHighlight", 12)
  f.text:SetPoint("LEFT", f.box, "RIGHT", 2, 0)
  f.box:SetScript("OnClick", function(self) if f.spec and f.spec.set then f.spec.set(self:GetChecked() and true or false) end end)
  return f
end
function MAKE.gap(p) return CreateFrame("Frame", nil, p) end
-- The search as the game's recipe list has it: its search box (a magnifier, "Search" inside while empty, a clear
-- button), Enter searches, clearing it shows everything again; no button beside it (a red Search: shot 227).
function MAKE.search(p)
  local f = CreateFrame("Frame", nil, p)
  f.box = try("EditBox", f, "SearchBoxTemplate") or try("EditBox", f, "InputBoxTemplate") or CreateFrame("EditBox", nil, f)
  f.box:SetAutoFocus(false); f.box:SetHeight(20)
  f.box:SetPoint("LEFT", 6, 0); f.box:SetPoint("RIGHT", -2, 0)
  local function enter(text)
    local s = f.spec
    if s and s.onEnter then s.onEnter(text or f.box:GetText() or "", f.box) end
  end
  f.box:SetScript("OnEnterPressed", function(self) enter(); self:ClearFocus() end)
  f.box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  -- (Hooked, not set: the template's own shows its words and its clear button.)
  f.box:HookScript("OnTextChanged", function(self, user)
    local t = self:GetText() or ""
    if t == "" and f.spec and (f.spec.value or "") ~= "" then enter("") end
    if user and f.spec and f.spec.onChange then f.spec.onChange(t) end
  end)
  GK.inputs[f] = true
  GK.HookLinks()
  return f
end
-- A folding header drawn as the game's own category bar in its recipe list (the Crafting tab, suggestion 8 of the check
-- of 29 Nov 2026: our hyphen headers): a copy of one the Recipes tab shows (GK.GameGroup: its pieces, its words' font
-- and colour, its fold mark in both states); else a bar of our own in its look (dark, a gold line, the game's gold
-- words, its plus and minus).
GK.GROUP_H = 24
function MAKE.group(p)
  local f = CreateFrame("Button", nil, p)
  f:SetScript("OnClick", function(self) if self.spec and self.spec.onClick then self.spec.onClick(self) end end)
  f.own = {}
  local bg = f:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.22, 0.16, 0.07, 0.85)
  local line = f:CreateTexture(nil, "BORDER")
  line:SetHeight(1); line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT")
  line:SetColorTexture(1, 0.82, 0, 0.35)
  f.own[1], f.own[2] = bg, line
  f.text = f:CreateFontString(nil, "OVERLAY")
  font(f.text, "GameFontNormal", 13)
  f.text:SetPoint("LEFT", 8, 0); f.text:SetJustifyH("LEFT"); f.text:SetWordWrap(false)
  f.mark = f:CreateTexture(nil, "OVERLAY")
  f.mark:SetSize(14, 14); f.mark:SetPoint("RIGHT", -8, 0)
  local hl = f:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(); hl:SetColorTexture(1, 0.9, 0.6, 0.08)
  return f
end
-- A category bar the window's own recipe list shows now (its words and a fold mark or bar pieces), or nil.
function GK.GameGroup()
  local page = ProfessionsFrame and part(ProfessionsFrame, "CraftingPage")
  local list = page and part(page, "RecipeList")
  local box = list and part(list, "ScrollBox")
  local target = box and (part(box, "ScrollTarget") or box)
  if not target then return nil end
  for _, c in ipairs({ target:GetChildren() }) do
    if c:IsShown() and part(c, "Label") and (part(c, "CollapseIcon") or part(c, "CenterPiece")) then return c end
  end
end
-- The game's fold mark's two states { [open] = atlas } where its atlas names both, else nil; and the pair of words
-- that named them ("collapse/expand"), which the check reports (gamePaths: groupFold) so the pairs the game never
-- uses can go. (The Crafting tab's bars, GameWindows.lua.)
local FOLD_WORDS = { { "collapse", "expand" }, { "Collapse", "Expand" }, { "shrink", "expand" }, { "Minus", "Plus" },
  { "minus", "plus" } }
function GK.FoldPair(atlas)
  if type(atlas) ~= "string" or not (C_Texture and C_Texture.GetAtlasInfo) then return nil end
  for _, w in ipairs(FOLD_WORDS) do
    for i = 1, 2 do
      local other = atlas:find(w[i], 1, true) and atlas:gsub(w[i], w[3 - i])
      if other and C_Texture.GetAtlasInfo(other) then return { [i == 1] = atlas, [i ~= 1] = other }, w[1] .. "/" .. w[2] end
    end
  end
end
-- Each point of region r hangs on a frame map knows (none given: its parent): their count, else nil.
function GK.Mapped(r, map)
  local n = r.GetNumPoints and r:GetNumPoints() or 0
  for i = 1, n do if not map[select(2, r:GetPoint(i)) or r:GetParent()] then return nil end end
  return n > 0 and n or nil
end
-- to hung as r hangs, each frame r hangs on swapped for map's.
function GK.SamePoints(r, to, map, n)
  to:ClearAllPoints()
  for i = 1, n do local p, rel, rp, x, y = r:GetPoint(i); to:SetPoint(p, map[rel or r:GetParent()], rp, x, y) end
end
-- Ours as the game's bar g (only read): its pieces' copies (atlas or file, colour, layer, size), each hung as the game's
-- on the bar, on a piece copied before it (a middle piece between its ends), or on its fold mark or words (ours, a
-- light over its mark), its height, its words' font and colour, its fold mark's atlas pair. False, and nothing made,
-- where it has no pieces or one hangs on anything else: the list's rows are used again for other lines, so a piece on
-- a frame outside the bar would land anywhere (the review of d4ffbab).
local function asGameGroup(f, g)
  local label = part(g, "Label")
  if not label then return false end
  local icon = part(g, "CollapseIcon")
  local spot, left = { [g] = f, [label] = f.text }, {}
  if icon then spot[icon] = f.mark end
  for _, r in ipairs({ g:GetRegions() }) do
    if r:GetObjectType() == "Texture" and r ~= icon and r:IsShown() and r:GetDrawLayer() ~= "HIGHLIGHT" then left[#left + 1] = r end
  end
  if #left == 0 then return false end
  -- (In the order they hang on each other: each piece once every frame it hangs on is ours.)
  local plan = {}
  while #left > 0 do
    local later = {}
    for _, r in ipairs(left) do
      if GK.Mapped(r, spot) then plan[#plan + 1] = r; spot[r] = true else later[#later + 1] = r end
    end
    if #later == #left then return false end
    left = later
  end
  f.copies = {}
  for _, r in ipairs(plan) do
    local layer, sub = r:GetDrawLayer()
    local c = f:CreateTexture(nil, layer, nil, sub)
    f.copies[#f.copies + 1] = c
    local atlas = r.GetAtlas and r:GetAtlas()
    if atlas then c:SetAtlas(atlas) else c:SetTexture(r:GetTexture()); c:SetTexCoord(r:GetTexCoord()) end
    c:SetVertexColor(r:GetVertexColor()); c:SetAlpha(r:GetAlpha()); c:SetBlendMode(r:GetBlendMode())
    c:SetSize(r:GetSize())
    spot[r] = c
    GK.SamePoints(r, c, spot, GK.Mapped(r, spot))
  end
  f.textColor = { label:GetTextColor() }
  local words
  if icon then f.fold, words = GK.FoldPair(icon.GetAtlas and icon:GetAtlas()) end
  f.foldSize = icon and { icon:GetSize() }
  f.gh = g:GetHeight()
  -- (Last, once nothing more can fail: an error leaves our own bar in our own font.)
  local fo = label.GetFontObject and label:GetFontObject()
  if fo then f.text:SetFontObject(fo) end
  GK.groupFold = words or "none"
  for _, t in ipairs(f.own) do t:Hide() end
  return true
end
-- A shift-clicked item goes into a box of ours that has the focus and takes links (the Crafting search), as in the
-- book; the game puts it in the chat box otherwise. Both of the game's ways, whichever it has.
GK.inputs = setmetatable({}, { __mode = "k" })
local function insertLink(link)
  if type(link) ~= "string" or not link:find("|Hitem:", 1, true) then return end
  for f in pairs(GK.inputs) do
    local s = f.spec
    if s and s.links and f.box:HasFocus() then
      f.box:SetText(link)
      if s.onEnter then s.onEnter(link, f.box) end
      return
    end
  end
end
-- (Hooked with the first box of ours: whoever keeps Its own book gets none of it.)
function GK.HookLinks()
  if GK.linksHooked then return end
  GK.linksHooked = true
  if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", insertLink) end
  if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", insertLink) end
end

local FILL = {}
function FILL.head(f, s, w, pal)
  f.text:SetWidth(w); f.text:SetText(s.text or "")
  rgb(f.text, s.color or pal.head)
  f:EnableMouse(s.onClick ~= nil)
  return math.max(20, f.text:GetStringHeight() + 8)
end
function FILL.text(f, s, w, pal)
  f.text:SetWidth(w); f.text:SetText(s.text or "")
  rgb(f.text, s.color or (s.faded and pal.faded) or pal.text)
  return f.text:GetStringHeight() + 2
end
function FILL.row(b, s, w, pal)
  setIcon(b.icon, s.icon)
  local left = s.icon and 20 or 0
  b.right:SetText(s.right or "")
  rgb(b.right, pal.text)
  local rw = s.right and (b.right:GetStringWidth() + 8) or 0
  b.text:ClearAllPoints(); b.text:SetPoint("TOPLEFT", left, -3)
  b.text:SetWidth(w - left - rw)
  b.text:SetText(s.text or "")
  rgb(b.text, s.color or (s.faded and pal.faded) or (s.onClick and pal.link) or pal.text)
  b.sub:ClearAllPoints(); b.sub:SetPoint("TOPLEFT", b.text, "BOTTOMLEFT", 0, -2)
  b.sub:SetWidth(w - left)
  b.sub:SetText(s.sub or "")
  rgb(b.sub, pal.text)
  b.sub:SetShown(s.sub ~= nil)
  b.icon:SetDesaturated(s.faded and true or false)
  b:SetAlpha(s.faded and 0.75 or 1)
  b.hl:SetShown(s.onClick ~= nil)
  b.sel:SetShown(s.picked and true or false)
  b:EnableMouse(s.onClick ~= nil or s.tip ~= nil)
  b:SetScript("OnEnter", nil); b:SetScript("OnLeave", nil)
  tipOf(b, s.tip)
  return math.max(GK.ROW_H, b.text:GetStringHeight() + 6 + (s.sub and (b.sub:GetStringHeight() + 2) or 0))
end
function FILL.button(b, s)
  b.fn = s.onClick
  b:SetText(s.text or "")
  local fs = b.GetFontString and b:GetFontString()
  b:SetSize(math.max(80, (fs and fs:GetStringWidth() or 60) + 28), 22)
  b:SetEnabled(s.enabled ~= false)
  b:SetScript("OnEnter", nil); b:SetScript("OnLeave", nil)
  tipOf(b, s.tip)
  return 24
end
function FILL.buttons(f, s, w)
  local x = 0
  for i, d in ipairs(s.buttons or {}) do
    local b = f.list[i]
    if not b then
      if InCombatLockdown() then return 24, false end -- (the view is drawn again when the fight ends)
      b = MAKE.button(f)
      f.list[i] = b
    end
    FILL.button(b, { text = d[1], onClick = d[2], enabled = d[3], tip = d[4] })
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, 0)
    b:Show()
    x = x + b:GetWidth() + 6
  end
  for i = #(s.buttons or {}) + 1, #f.list do f.list[i]:Hide() end
  f:SetSize(w, 24)
  return 24
end
function FILL.check(f, s, w, pal)
  f.box:SetChecked(s.get and s.get() and true or false)
  f.box:SetEnabled(s.enabled ~= false)
  f.text:SetWidth(w - 24); f.text:SetText(s.text or "")
  rgb(f.text, pal.text)
  f:SetScript("OnEnter", nil); f:SetScript("OnLeave", nil)
  f:EnableMouse(s.tip ~= nil)
  tipOf(f, s.tip)
  return 24
end
function FILL.gap(_, s) return s.h or 6 end
function FILL.search(f, s, w)
  f:SetSize(w, 24)
  if s.value and not f.box:HasFocus() and (f.box:GetText() or "") ~= s.value then f.box:SetText(s.value) end
  return 26
end
-- Our plus and minus where the game has no fold art (a client without the file: the words' own "+" and "-").
local SIGN = { [true] = { "Interface\\Buttons\\UI-MinusButton-Up", "-" }, [false] = { "Interface\\Buttons\\UI-PlusButton-Up", "+" } }
function FILL.group(f, s, w, pal)
  -- (Tried again at each drawing until it takes: the game's list may show no bar yet, or a row it is laying out. The
  -- way it went last is in the check's report, gamePaths.group.)
  if not f.asGame and not InCombatLockdown() then
    local g = GK.GameGroup()
    if g then
      local ok, done = pcall(asGameGroup, f, g)
      -- (An error is not tried again: each try would leave the pieces it made on the row. Those made are hidden.)
      f.asGame = ok and done or (not ok and "error") or false
      if not ok then
        for _, c in ipairs(f.copies or {}) do c:Hide() end
        f.copies, f.fold, f.foldSize, f.textColor, f.gh = nil, nil, nil, nil, nil
      end
      -- (The report keeps the worst way seen: an error, else a bar copied, else ours; a row tried later as ours does
      -- not hide that the game's bar was copied.)
      local path = ok and (done and "game" or "ours") or ("error: " .. tostring(done))
      local was = GK.groupPath or "ours"
      if not was:find("^error") and (path ~= "ours" or was == "ours") then GK.groupPath = path end
    end
  end
  local open = s.open ~= false
  local sign = not f.fold and f.mark:SetTexture(SIGN[open][1]) == false and SIGN[open][2]
  f.mark:SetShown(sign == false)
  f.text:SetText(sign and (sign .. " " .. (s.text or "")) or s.text or "")
  if f.textColor then f.text:SetTextColor(f.textColor[1], f.textColor[2], f.textColor[3]) else rgb(f.text, pal.head) end
  f.text:SetWidth(w - 30)
  if f.fold then
    f.mark:SetAtlas(f.fold[open])
    if f.foldSize and f.foldSize[1] then f.mark:SetSize(f.foldSize[1], f.foldSize[2]) end
  end
  f:EnableMouse(s.onClick ~= nil)
  return math.max(GK.GROUP_H, f.gh or 0)
end
-- A scrolling list in parent (the game's scroll frame where the client has it), in the quest list's look (GK.PAL).
-- list:Set(specs) draws them; it returns false when a row could not be made in combat (the view is drawn again when
-- the fight ends).
function GK.List(parent, look)
  local pal = GK.PAL[look or "dark"] or GK.PAL.dark
  local sf = try("ScrollFrame", parent, "UIPanelScrollFrameTemplate") or CreateFrame("ScrollFrame", nil, parent)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(1, 1)
  sf:SetScrollChild(child)
  sf:EnableMouseWheel(true)
  sf:SetScript("OnMouseWheel", function(self, delta)
    local max = math.max(0, (child:GetHeight() or 0) - (self:GetHeight() or 0))
    self:SetVerticalScroll(ns.Clamp((self:GetVerticalScroll() or 0) - delta * 30, 0, max))
  end)
  local list = { sf = sf, child = child, pools = {}, used = {}, pal = pal }
  function list:Set(specs)
    local w = math.max(100, (sf:GetWidth() or 0) - (part(sf, "ScrollBar") and 22 or 4))
    child:SetWidth(w)
    for _, used in pairs(self.used) do for _, fr in ipairs(used) do fr:Hide() end end
    self.used = {}
    local y, ok = 0, true
    for _, s in ipairs(specs) do
      local kind = MAKE[s.kind] and s.kind or "text"
      local pool, used = self.pools[kind] or {}, self.used[kind] or {}
      self.pools[kind], self.used[kind] = pool, used
      local fr = pool[#used + 1]
      if not fr then
        if InCombatLockdown() then ok = false break end
        fr = MAKE[kind](child, pal)
        pool[#used + 1] = fr
      end
      used[#used + 1] = fr
      fr.spec = s
      local h, whole = FILL[kind](fr, s, w, pal)
      if whole == false then ok = false end
      if kind ~= "button" then fr:SetSize(w, h) end
      fr:ClearAllPoints(); fr:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
      fr:Show()
      y = y + h + GK.PAD
    end
    child:SetHeight(math.max(1, y))
    local fh = sf:GetHeight() or 0
    if (sf:GetVerticalScroll() or 0) > math.max(0, y - fh) then sf:SetVerticalScroll(0) end
    self.specs = specs -- (the rows drawn last: the tests read them)
    return ok
  end
  return list
end

---------------------------------------------------------------------------
-- A view: the rows of the tab that is chosen
---------------------------------------------------------------------------
-- def: { rows = function(key, ctx, view) return specs end, inset = { left, top, right, bottom } }. view:Show(key)
-- shows a tab's rows; view:Refresh() draws them again.
function GK.View(parent, def)
  local v = { def = def, parent = parent }
  local i = def.inset or { 8, 8, 8, 8 }
  local l = GK.List(parent, def.look)
  l.sf:SetPoint("TOPLEFT", i[1], -i[2])
  l.sf:SetPoint("BOTTOMRIGHT", -(i[3] + (part(l.sf, "ScrollBar") and 20 or 0)), i[4])
  v.list = l
  function v:Show(key) self.key = key; self:Refresh() end
  function v:Refresh()
    if not parent:IsShown() then return end
    -- (Also with no fellowship: its one line and Open the book.)
    if not l:Set(def.rows(self.key, ns.Pages:Context(), self) or {}) then GK.dirty[self] = true end
  end
  GK.views[#GK.views + 1] = v
  return v
end

-- Views asked for in combat, drawn when it ends; and every open view again when the fellowship's state changes.
GK.dirty = setmetatable({}, { __mode = "k" })
function GK:RefreshAll()
  for _, v in ipairs(self.views) do if v.parent:IsShown() then v:Refresh() end end
end
ns:On("COMBAT", function(inCombat)
  if inCombat then return end
  for v in pairs(GK.dirty) do GK.dirty[v] = nil; v:Refresh() end
end)
-- (A short delay: a burst of state messages redraws once. ITEMS, Crafting.lua: an item's name has come or will not;
-- the Professions window's search said the names were loading until something else redrew it, the review of 26 Nov
-- 2026.)
local function soon() if not GK.pending then GK.pending = true; C_Timer.After(0.3, function() GK.pending = false; GK:RefreshAll() end) end end
for _, ev in ipairs({ "HEROES", "FELLOWSHIP", "SETTING", "CHALLENGES", "JOINED", "ITEMS" }) do ns:On(ev, soon) end
