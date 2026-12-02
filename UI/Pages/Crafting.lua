-- Crafting (U276, U321-U328; SPEC §4.9b): what the fellowship can make and what its Adventurers need, as a list and a
-- card (the owner's pick of 27 Nov 2026, "List and card", like the Dungeon page's Quests tab). Left: the search (a name,
-- or a shift-clicked item), with Fellowship-crafted Your gear, I need (every open ask as a short row), the Professions
-- with faces and the ones nobody has, and Our camp. A click opens its card on the right: who can make it and what each
-- lacks, what it takes, and On it; Our camp's card says what the fellowship can bring to a campfire. Not for one.
local _, ns = ...
local L = ns.L
local UI, Theme = ns.UI, ns.Theme
local Cr, Hr = ns.Crafting, ns.Hero
local RESULTS, ICON = 8, 26
local HEX = { good = "2F6B1F", warn = "9A5A10", bad = "B0321E", gold = "8A6410", info = "2A5B8A" }
local NEXT = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up"
local FIRE = "Interface\\Icons\\Spell_Fire_Fire"

local function paint(text, k) return HEX[k] and ("|cff%s%s|r"):format(HEX[k], text) or text end

-- "You and Brannic": you first, as You.
local function nameList(list)
  local me, out, you = ns.Self(), {}, false
  for _, n in ipairs(list or {}) do if n == me then you = true else out[#out + 1] = ns.Short(n) end end
  if you then table.insert(out, 1, L.CRAFT_YOU) end
  if #out <= 2 then return table.concat(out, L.AND), #out, you end
  return table.concat(out, ", ", 1, #out - 1) .. L.AND .. out[#out], #out, you
end

-- "Elyra and Brannic can make Runed Copper Belt."
local function canMake(list, item)
  local text, n = nameList(list)
  if n == 0 then return L.CRAFT_NOBODY:format(item) end
  return L.CRAFT_CAN:format(text, item)
end

local function itemText(id, fallback) return id and Cr.ItemName(id) or fallback or L.CRAFT_LOADING end
local function who(name) return name == ns.Self() and L.CRAFT_YOU or ns.Short(name) end
local function profName(f, line)
  local p = ns.PROF_BY_LINE[line]
  if p then return L[p[2]] end
  for _, x in ipairs(Cr:Professions(f)) do if x.id == line then return x.n end end
  return L.CRAFT_A_PROFESSION
end
-- "2 days ago", from a time on the server's clock.
local function ago(t) return ns.TimeAgo(time() - (GetServerTime() - t)) end
-- How long an On it has left, from when it was marked (the server's clock): "6 days", "1 day".
local function daysLeft(at)
  local n = math.max(1, Cr.ON_IT_DAYS - math.floor((GetServerTime() - at) / 86400))
  return n == 1 and L.CRAFT_DAY or L.CRAFT_DAYS:format(n)
end

---------------------------------------------------------------------------
-- The page's parts as data (CP), so the book and the game's windows (the Professions window, UI/GameViews.lua) show
-- the same lines and buttons. A button is { label, fn, enabled, tip }.
---------------------------------------------------------------------------
local watching = false
local CP = {}
ns.CraftingParts = CP

function CP.AddButton(f, label, id, name, asked)
  if watching then return nil end
  local full = Cr:Open(f) >= Cr.MAX_NEEDS
  local tip = asked and L.CRAFT_ASKED or (full and L.CRAFT_FULL:format(Cr.MAX_NEEDS)) or nil
  return { label, function() Cr:Add(id, name) end, not (full or asked), tip }
end
local addButton = CP.AddButton

function CP.MyAsks(f)
  local out = {}
  for _, n in ipairs(Cr:MyNeeds(f) or {}) do out[n.i] = true end
  return out
end
CP.CanMake, CP.ItemText, CP.Names = canMake, itemText, nameList

-- Your gear (Fellowship-crafted): each slot a profession makes. { { id, text, sub, add, warn } }
function CP.Gear(f, index, asked)
  local CW, me, out = ns.ChallengeWatch, ns.Self(), {}
  local h = Hr:Get(f, me)
  local level = (h and h.level) or UnitLevel("player")
  local best = Cr:ForMySlots(index, level)
  for _, slot in ipairs(Hr.SLOTS) do
    if not CW.CRAFT_FREE[slot[2]] then
      local link = GetInventoryItemLink("player", slot[2])
      local id, name = Hr.ParseLink(link)
      -- (Tooltips are read outside combat only, as the challenge does.)
      local unmade = link and not InCombatLockdown() and CW.Unmade(f, slot[2])
      local b, sub = best[slot[2]], nil
      if b then sub = canMake(b.names, itemText(b.id)) end
      if unmade then sub = L.CRAFT_UNMADE .. (sub and ("  ·  " .. sub) or "") end
      out[#out + 1] = { id = id or b and b.id, text = L.CRAFT_SLOT:format(L[slot[1]], name or L.CRAFT_NOTHING), sub = sub,
        add = b and addButton(f, L.CRAFT_I_NEED, b.id, nil, asked[b.id]) or nil, warn = unmade or nil,
        empty = not link and Hr.SlotPicture(slot[2]) or nil }
    end
  end
  return out
end

-- The Professions: one line each ("Tailoring: you 120, Brannic 75 as of 2 days ago"), and a row for the table (U321:
-- its icon and faces). { { text, line, name, names, icon } }
function CP.ProfRows(f)
  local me, out = ns.Self(), {}
  for _, p in ipairs(Cr:Professions(f)) do
    local said, names = {}, {}
    for _, x in ipairs(p.list) do
      local hx = Hr:Get(f, x.name)
      local t = hx and hx.craftsTime
      -- Recipes older than a day say how old (server times, the same clock for everyone).
      local old = t and GetServerTime() - t > 86400 and (" " .. L.CRAFT_AS_OF:format(ago(t))) or ""
      said[#said + 1] = L.CRAFT_SKILL:format(x.name == me and L.CRAFT_YOU or ns.Short(x.name), x.s) .. old
      names[#names + 1] = x.name
    end
    local known = ns.PROF_BY_LINE[p.id]
    out[#out + 1] = { text = L.CRAFT_PROF_LINE:format(p.n, table.concat(said, ", ")), who = table.concat(said, ", "),
      line = p.id, name = p.n, names = names, icon = known and known[3] }
  end
  return out
end
-- The professions nobody has (U325): "Nobody yet: Alchemy, Enchanting", or nil.
function CP.GapLine(f)
  local names = {}
  for _, line in ipairs(Cr:Gaps(f)) do names[#names + 1] = profName(f, line) end
  return #names > 0 and L.CRAFT_GAPS:format(table.concat(names, ", ")) or nil
end

-- The search: the item in a shift-clicked link, or the items the fellowship can make whose name has the text (three
-- letters at least). { { id, text, add } }, at most RESULTS; nil when there is nothing to search yet. Second: true
-- while the game still loads some of their names (no "nobody can make" then: the check of 26 Nov 2026, #67, "Copper"
-- found none of the Copper recipes before their names came), not for a name it never sends (Crafting.Loading).
function CP.Search(f, text, index, asked)
  local link = Cr.LinkItem(text)
  local found, waiting = {}, false
  if link then
    found[1] = link
  elseif #text >= 3 then
    local q = text:lower()
    for id in pairs(index) do
      local name = Cr.ItemName(id)
      if name and name:lower():find(q, 1, true) then found[#found + 1] = id end
      waiting = waiting or (name == nil and Cr.Loading(id))
    end
    table.sort(found, function(a, b) return (Cr.ItemName(a) or "") < (Cr.ItemName(b) or "") end)
  else
    return nil
  end
  local out = {}
  for i = 1, math.min(#found, RESULTS) do
    local id = found[i]
    local name = itemText(id)
    out[i] = { id = id, text = canMake(index[id], name), add = addButton(f, L.CRAFT_ADD, id, name, asked[id]) }
  end
  return out, waiting
end

-- How an ask stands, in a few words for its row (U321): who is on it, who can make it, what the nearest lacks, who
-- gathers it, or nobody. Second: its colour's kind.
function CP.Status(f, a)
  local on, at = Cr:OnItFor(f, a.name, a.t)
  if on then
    return L.CRAFT_ON_IT_LEFT:format(who(on), daysLeft(at)), "gold"
  end
  local list = Cr:Who(f, a.i)
  local e = list[1]
  if e.k == "can" then
    local makers = {}
    for _, x in ipairs(list) do if x.k == "can" then makers[#makers + 1] = x.name end end
    return L.CRAFT_MAKERS:format((nameList(makers))), "good"
  elseif e.k == "skill" then
    return L.CRAFT_TO_GO_SHORT:format(who(e.name), e.need - e.skill), "warn"
  elseif e.k == "recipe" then
    return L.CRAFT_NO_RECIPE_SHORT:format(who(e.name)), nil
  elseif e.k == "gather" then
    local names = {}
    for _, x in ipairs(list) do names[#names + 1] = x.name end
    return L.CRAFT_GATHERERS:format(profName(f, e.line), (nameList(names))), "info"
  elseif e.k == "noprof" then
    return L.CRAFT_NOBODY_HAS:format(profName(f, e.line)), "bad"
  end
  return L.CRAFT_NO_MAKER, nil
end

-- I need: the open asks, newest first. { { id, text, sub, made, remove, asker, t, key } }; Made for the asker and for
-- whoever can make it, Remove for the asker (not while watching).
function CP.Asks(f, _, watch)
  local me = ns.Self()
  local mine, out = Cr:Makes(f, me), {}
  for _, a in ipairs(Cr:Asks(f)) do
    local you = a.name == me
    local t, asker = a.t, a.name
    local status, k = CP.Status(f, a)
    out[#out + 1] = { id = a.i, text = itemText(a.i, a.n), asker = asker, t = t, key = "a" .. asker .. "\t" .. t,
      sub = (you and L.CRAFT_YOU_NEED or L.CRAFT_NEEDS_IT:format(ns.Short(a.name))) .. "  ·  " .. paint(status, k),
      made = (you or mine[a.i]) and not watch and { L.CRAFT_MADE, function() Cr:Made(asker, t) end } or nil,
      remove = you and not watch and { L.CRAFT_REMOVE, function() Cr:Remove(t) end } or nil }
  end
  return out
end

-- The card's Who can make it (U322): { { name, text, detail } }, a line for each who can, lacks or gathers; nobody: one
-- line without a name.
function CP.WhoLines(f, item)
  local out = {}
  for _, e in ipairs(Cr:Who(f, item)) do
    local prof = e.line and profName(f, e.line)
    local skill = prof and e.skill and L.CRAFT_SKILL:format(prof, e.skill) or prof or ""
    local from = e.w and L["CRAFT_FROM_" .. e.w:upper()] or nil
    local x = { name = e.name }
    if e.k == "can" then
      x.text, x.detail = paint(L.CRAFT_CAN_IT, "good"), L.CRAFT_KNOWS:format(skill)
    elseif e.k == "skill" then
      x.text = paint(L.CRAFT_NEEDS_SKILL:format(skill, e.need, e.need - e.skill), "warn")
      x.detail = from and L.CRAFT_LEARNS:format(from) or L.CRAFT_LEARNS_LATER
    elseif e.k == "recipe" then
      x.text = L.CRAFT_NO_RECIPE
      x.detail = (e.need and L.CRAFT_RECIPE_NEEDS:format(skill, e.need) or skill) .. (from and ("  ·  " .. from) or "")
    elseif e.k == "gather" then
      x.text, x.detail = paint(L.CRAFT_GATHERS, "info"), L.CRAFT_GOT_ASK:format(skill)
    elseif e.k == "noprof" then
      x.text, x.detail = paint(L.CRAFT_NOBODY_HAS_LONG:format(prof), "bad"), L.CRAFT_GAP_NOTE
    else
      x.text, x.detail = L.CRAFT_NOBODY_YET, L.CRAFT_NOBODY_YET_NOTE
    end
    out[#out + 1] = x
  end
  return out
end

-- The card's What it takes (U324): { { id, text, have } } and whose recipe it is, or nil and a line saying why not.
function CP.MatLines(f, item)
  if Cr.Gatherer(item) then return nil, L.CRAFT_MATS_RAW end
  local mats, from = Cr:Mats(f, item)
  if not mats then return nil, L.CRAFT_MATS_NONE end
  local out, CI = {}, C_Item
  for _, m in ipairs(mats) do
    local have = CI and CI.GetItemCount and CI.GetItemCount(m[1]) or 0
    out[#out + 1] = { id = m[1], text = L.CRAFT_MAT:format(m[2], itemText(m[1])),
      have = have > 0 and L.CRAFT_HAVE:format(have) or L.CRAFT_HAVE_NONE }
  end
  return out, L.CRAFT_MATS_FROM:format(from == ns.Self() and L.CRAFT_YOUR or L.CRAFT_THEIRS:format(ns.Short(from)))
end

-- The card's On it (U323): { text, detail, button } for ask a.
function CP.OnItPart(f, a)
  local me = ns.Self()
  local on, at, mineToo = Cr:OnItFor(f, a.name, a.t)
  if on then
    local back = mineToo and not watching and { L.CRAFT_TAKE_BACK, function() Cr:TakeBack(a.name, a.t) end } or nil
    return { text = paint(L.CRAFT_ON_IT_CLEARS:format(who(on), daysLeft(at)), "gold"),
      detail = on == me and L.CRAFT_ON_IT_UNTIL_YOU or L.CRAFT_ON_IT_UNTIL:format(ns.Short(on)), button = back, name = on }
  end
  if a.name ~= me and Cr:Makes(f, me)[a.i] and not watching then
    return { text = L.CRAFT_ON_IT_NONE_YOU:format(ns.Short(a.name)), button = { L.CRAFT_ON_IT, function() Cr:OnIt(a.name, a.t) end } }
  end
  return { text = L.CRAFT_ON_IT_NONE }
end

-- An item's line under its name: its slot and kind ("Waist · Mail"), or its kind.
function CP.Meta(id)
  local CI = C_Item
  if not (CI and CI.GetItemInfo) then return nil end
  local _, _, _, _, _, kind, sub, _, loc = CI.GetItemInfo(id)
  local slot = type(loc) == "string" and loc ~= "" and _G[loc]
  if type(slot) == "string" and type(sub) == "string" then return slot .. "  ·  " .. sub end
  return type(sub) == "string" and sub or (type(kind) == "string" and kind) or nil
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
-- A row that opens its card: an icon, a line, a smaller one, the page's arrow; picked: the gold under it.
local function pickRow(pf, parent, width)
  local r = CreateFrame("Button", nil, parent)
  r:SetWidth(width)
  r.hl = r:CreateTexture(nil, "HIGHLIGHT")
  r.hl:SetColorTexture(1, 0.9, 0.6, 0.12)
  r.sel = r:CreateTexture(nil, "BACKGROUND", nil, 1)
  r.sel:SetColorTexture(0.72, 0.53, 0.18, 0.22)
  for _, t in ipairs({ r.hl, r.sel }) do t:SetPoint("TOPLEFT", -4, 3); t:SetPoint("BOTTOMRIGHT", 4, -3) end
  r.sel:Hide()
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ICON, ICON); r.icon:SetPoint("TOPLEFT", 0, -1)
  r.text = UI.WrapText(r, 13, "ink", width - ICON - 30, "body")
  r.text:SetPoint("TOPLEFT", ICON + 8, -1)
  r.sub = UI.WrapText(r, 11, "ink2", width - ICON - 30, "body")
  r.sub:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -2)
  r.arrow = r:CreateTexture(nil, "ARTWORK")
  r.arrow:SetSize(18, 18); r.arrow:SetPoint("RIGHT", 0, 0); r.arrow:SetTexture(NEXT)
  r:SetScript("OnClick", function() pf.pick = r.key; ns.Window:Refresh() end)
  r:SetScript("OnEnter", function()
    if not r.item then return end
    GameTooltip:SetOwner(r.icon, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(r.item); GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  function r:Set(key, item, text, sub, pic)
    self.key, self.item = key, item
    self.icon:SetTexture(pic or (item and Hr.ItemIcon(item)) or 134400) -- (the game's question mark)
    self.text:SetText(text)
    self.sub:SetText(sub or "")
    self.sub:SetShown(sub ~= nil)
    self.sel:SetShown(key ~= nil and pf.pick == key)
    local h = math.max(ICON + 2, self.text:GetStringHeight() + (sub and self.sub:GetStringHeight() + 2 or 0) + 2)
    self:SetHeight(h)
    return h
  end
  return r
end

-- A row with a button (Your gear): an icon, a line, a smaller one, a button at the right.
local function buttonRow(parent, width)
  local r = CreateFrame("Frame", nil, parent)
  r:SetWidth(width)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ICON, ICON); r.icon:SetPoint("TOPLEFT", 0, -2)
  r.text = UI.WrapText(r, 13, "ink", width - ICON - 8 - 90, "body")
  r.text:SetPoint("TOPLEFT", ICON + 8, -2)
  r.sub = UI.WrapText(r, 11, "ink2", width - ICON - 8 - 90, "body")
  r.sub:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -2)
  r.a = UI.TextButton(r, "", nil, "plain", 12)
  r.a:SetPoint("TOPRIGHT", 0, 0)
  UI.Tooltip(r.a, function() return r.a.tip end)
  function r:Set(item, text, sub, a, color, pic)
    self.icon:SetTexture(pic or (item and Hr.ItemIcon(item)) or 134400)
    self.icon:SetDesaturated(pic ~= nil)
    self.text:SetText(text)
    self.text:SetTextColor(Theme:RGBA(color or "ink"))
    self.sub:SetText(sub or ""); self.sub:SetShown(sub ~= nil)
    self.a:SetShown(a ~= nil)
    if a then self.a:SetLabel(a[1]); self.a:SetScript("OnClick", a[2]); self.a:SetEnabled(a[3] ~= false); self.a.tip = a[4] end
    local h = math.max(ICON + 6, self.text:GetStringHeight() + (sub and (self.sub:GetStringHeight() + 2) or 0) + 6)
    self:SetHeight(h)
    return h
  end
  return r
end

-- A line of a card: a face (an Adventurer's class) or an icon (an item), its line and a smaller one, a button.
local function cardLine(parent, width)
  local r = CreateFrame("Frame", nil, parent)
  r:SetWidth(width)
  r.face = UI.Round(r, "ARTWORK", 24)
  r.face:SetPoint("TOPLEFT", 0, -1)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(24, 24); r.icon:SetPoint("TOPLEFT", 0, -1)
  r.hit = CreateFrame("Frame", nil, r)
  r.hit:SetAllPoints(r.icon); r.hit:EnableMouse(true)
  r.hit:SetScript("OnEnter", function()
    if r.item then GameTooltip:SetOwner(r.hit, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(r.item); GameTooltip:Show() end
  end)
  r.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r.text = UI.WrapText(r, 13, "ink", width - 32, "body")
  r.text:SetPoint("TOPLEFT", 32, -1)
  r.detail = UI.WrapText(r, 11, "ink2", width - 32, "body")
  r.detail:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -2)
  r.b = UI.TextButton(r, "", nil, "primary", 12)
  r.b:SetPoint("TOPRIGHT", 0, 0)
  UI.Tooltip(r.b, function() return r.b.tip end)
  -- x: { name (a face) or item / pic (an icon) or neither, text, detail, button }. Returns its height.
  function r:Set(f, x)
    local face = x.name ~= nil
    self.face:SetShown(face)
    if face and not ns.SetClassIcon(self.face, select(2, Hr:ClassName(f, x.name))) then UI.SetIcon(self.face, ns.ICONS.heroes) end
    self.item = x.item
    local pic = x.pic or (x.item and Hr.ItemIcon(x.item))
    self.icon:SetShown(not face and pic ~= nil)
    if pic then self.icon:SetTexture(pic) end
    local left = (face or pic) and 32 or 0
    local bw = 0
    self.b:SetShown(x.button ~= nil)
    if x.button then
      self.b:SetLabel(x.button[1]); self.b:SetScript("OnClick", x.button[2]); self.b:SetEnabled(x.button[3] ~= false)
      self.b.tip = x.button[4]
      bw = self.b:GetWidth() + 8
    end
    for _, t in ipairs({ self.text, self.detail }) do t:SetWidth(self:GetWidth() - left - bw) end
    self.text:ClearAllPoints(); self.text:SetPoint("TOPLEFT", left, -1)
    self.text:SetText(face and (("%s  ·  %s"):format(who(x.name), x.text)) or x.text)
    self.detail:SetText(x.detail or ""); self.detail:SetShown(x.detail ~= nil)
    local h = math.max((face or pic) and 26 or 0, self.text:GetStringHeight() + (x.detail and self.detail:GetStringHeight() + 2 or 0) + 2)
    self:SetHeight(h)
    return h
  end
  return r
end

local CARD_HEADS = { "CRAFT_WHO", "CRAFT_TAKES", "CRAFT_ON_IT_HEAD", "CAMP_FIRE_HEAD", "CAMP_BRING_HEAD", "CAMP_BIGGER_HEAD" }

local function build(pf)
  local W = ns.Window
  local width = W.PAGE_W - 8
  pf.lscroll = UI.Scroll(pf.left)
  pf.lscroll:SetAllPoints()
  local Lc = pf.lscroll.child
  -- (Item links are long: room for one, shift-clicked from the bags, a chat line or the Professions window.)
  pf.search = UI.EditBox(Lc, width, 255, L.CRAFT_SEARCH, function() W:Refresh() end)
  pf.search.edit:HookScript("OnTextChanged", function(_, user) if user then W:RefreshSoon() end end)
  pf.results = UI.Pool(function() return pickRow(pf, Lc, width) end)
  pf.searchNone = UI.WrapText(Lc, 12, "ink2", width, "body")
  pf.gearHead = UI.SectionHeader(Lc, width)
  pf.gearHead:SetText(L.CRAFT_GEAR)
  pf.gearHead:SetHelp(L.CRAFT_GEAR_HELP)
  pf.gear = UI.Pool(function() return buttonRow(Lc, width) end)
  pf.needHead = UI.SectionHeader(Lc, width)
  pf.needHead:SetText(L.CRAFT_NEEDS)
  pf.needHead:SetHelp(L.CRAFT_NEEDS_HELP:format(Cr.MAX_NEEDS))
  pf.yours = UI.Text(pf.needHead, 12, "ink2", "body", "RIGHT")
  pf.yours:SetPoint("RIGHT", 0, 1)
  pf.asks = UI.Pool(function() return pickRow(pf, Lc, width) end)
  pf.none = UI.SketchLine(Lc, width, "EmptyJoin")
  pf.none:SetText(L.CRAFT_NEEDS_NONE)
  pf.profHead = UI.SectionHeader(Lc, width)
  pf.profHead:SetText(L.CRAFT_PROFESSIONS)
  pf.profHead:SetHelp(L.CRAFT_PROF_HELP)
  pf.profs = UI.Pool(function()
    local r = CreateFrame("Frame", nil, Lc)
    r:SetWidth(width)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18); r.icon:SetPoint("TOPLEFT", 0, -1)
    r.name = UI.Text(r, 13, "ink", "body")
    r.name:SetPoint("TOPLEFT", 24, -2); r.name:SetWidth(118); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
    r.faces = UI.Faces(r, 16)
    r.faces:SetPoint("TOPRIGHT", 0, -1)
    r.who = UI.WrapText(r, 12, "ink2", width - 146, "body")
    r.who:SetPoint("TOPLEFT", 146, -3)
    return r
  end)
  pf.profNone = UI.WrapText(Lc, 13, "ink2", width, "book")
  pf.profNone:SetText(L.CRAFT_PROF_NONE)
  pf.gaps = UI.WrapText(Lc, 12, "ink2", width, "body")
  pf.camp = pickRow(pf, Lc, width)

  pf.rscroll = UI.Scroll(pf.right)
  pf.rscroll:SetAllPoints()
  local Rc = pf.rscroll.child
  local c = { heads = {} }
  c.icon = Rc:CreateTexture(nil, "ARTWORK")
  c.icon:SetSize(40, 40)
  c.name = UI.WrapText(Rc, 18, "ink", width - 48 - 90, "title")
  c.meta = UI.WrapText(Rc, 12, "ink2", width - 48 - 90, "body")
  c.a = UI.TextButton(Rc, "", nil, "plain", 12)
  c.b = UI.TextButton(Rc, "", nil, "plain", 12)
  UI.Tooltip(c.a, function() return c.a.tip end)
  for i, key in ipairs(CARD_HEADS) do
    c.heads[i] = UI.SectionHeader(Rc, width)
    c.heads[i]:SetText(L[key])
  end
  c.lines = UI.Pool(function() return cardLine(Rc, width) end)
  c.notes = UI.Pool(function() return UI.WrapText(Rc, 12, "ink2", width, "body") end)
  pf.card = c

  -- A shift-click on an item while the search has the focus puts the item there (the game puts it in the chat box
  -- otherwise). Both of the game's ways, whichever it has; the same link twice is the same text.
  local function insert(link)
    if type(link) == "string" and Cr.LinkItem(link) and pf.search.edit:HasFocus() then
      pf.search:SetText(link)
      W:RefreshSoon()
    end
  end
  if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", insert) end
  if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", insert) end
end

local function searchPart(pf, f, s, index, asked)
  local found, waiting = CP.Search(f, pf.search:GetText(), index, asked)
  local n = 0
  for _, x in ipairs(found or {}) do
    local r = pf.results:Get(n + 1)
    if not r then break end
    n = n + 1
    s:Place(r, r:Set("i" .. x.id, x.id, itemText(x.id), x.text), 6)
  end
  pf.results:HideFrom(n + 1)
  pf.found = found
  local none = found ~= nil and n == 0
  pf.searchNone:SetShown(none)
  if none then
    pf.searchNone:SetText(waiting and L.CRAFT_SEARCH_LOADING or L.CRAFT_SEARCH_NONE)
    s:Place(pf.searchNone, pf.searchNone:GetStringHeight(), 4)
  end
end

local function gearPart(pf, f, s, index, asked)
  s:Place(pf.gearHead, 29, 6)
  local n = 0
  for _, g in ipairs(CP.Gear(f, index, asked)) do
    local r = pf.gear:Get(n + 1)
    if not r then break end
    n = n + 1
    -- (Nothing worn: the character sheet's empty slot, greyed, not a red question mark: U309.)
    s:Place(r, r:Set(g.id, g.text, g.sub, g.add, g.warn and "B0321E" or nil, g.empty), 4)
  end
  pf.gear:HideFrom(n + 1)
  s:Skip(10)
end

local function profPart(pf, f, s)
  s:Place(pf.profHead, 29, 6)
  local n = 0
  for _, p in ipairs(CP.ProfRows(f)) do
    local r = pf.profs:Get(n + 1)
    if not r then break end
    n = n + 1
    if not (p.icon and r.icon:SetTexture(p.icon)) then r.icon:SetTexture(134400) end
    r.name:SetText(p.name)
    local faces = {}
    for _, name in ipairs(p.names) do faces[#faces + 1] = ns.Quests:Face(f, name) end
    local fw = r.faces:Set(faces)
    r.who:SetWidth(r:GetWidth() - 146 - fw - 6)
    r.who:SetText(p.who)
    local h = math.max(20, r.who:GetStringHeight() + 4)
    r:SetHeight(h)
    s:Place(r, h, 4)
  end
  pf.profs:HideFrom(n + 1)
  pf.profNone:SetShown(n == 0)
  if n == 0 then s:Place(pf.profNone, pf.profNone:GetStringHeight(), 6) end
  local gap = CP.GapLine(f)
  pf.gaps:SetShown(gap ~= nil)
  if gap then pf.gaps:SetText(gap); s:Place(pf.gaps, pf.gaps:GetStringHeight(), 8) end
end

---------------------------------------------------------------------------
-- The card
---------------------------------------------------------------------------
local function cardTop(pf, s, item, pic, name, meta, a, b)
  local c, Rc = pf.card, pf.rscroll.child
  c.icon:ClearAllPoints(); c.icon:SetPoint("TOPLEFT", Rc, "TOPLEFT", 0, -s.y)
  c.icon:SetTexture(pic or (item and Hr.ItemIcon(item)) or 134400); c.icon:Show()
  c.name:ClearAllPoints(); c.name:SetPoint("TOPLEFT", Rc, "TOPLEFT", 48, -s.y)
  c.name:SetText(name); c.name:Show()
  c.meta:ClearAllPoints(); c.meta:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -2)
  c.meta:SetText(meta or ""); c.meta:SetShown(meta ~= nil)
  for _, x in ipairs({ { c.a, a }, { c.b, b } }) do
    local btn, def = x[1], x[2]
    btn:SetShown(def ~= nil)
    if def then btn:SetLabel(def[1]); btn:SetScript("OnClick", def[2]); btn:SetEnabled(def[3] ~= false); btn.tip = def[4] end
  end
  c.a:ClearAllPoints(); c.a:SetPoint("TOPRIGHT", Rc, "TOPRIGHT", 0, -s.y)
  c.b:ClearAllPoints(); c.b:SetPoint("TOP", c.a, "BOTTOM", 0, -4)
  local h = math.max(42, c.name:GetStringHeight() + (meta and c.meta:GetStringHeight() + 2 or 0))
  s:Skip(h + 6)
end

local function cardHead(pf, s, i)
  s:Skip(4)
  s:Place(pf.card.heads[i], 29, 4)
end

local function cardLines(pf, f, s, list, from)
  local n = from
  for _, x in ipairs(list) do
    local r = pf.card.lines:Get(n + 1)
    if not r then break end
    n = n + 1
    s:Place(r, r:Set(f, x), 6)
  end
  return n
end

local function cardNote(pf, s, text, k)
  local c = pf.card
  c.nNotes = c.nNotes + 1
  local t = c.notes:Get(c.nNotes)
  if not t then return end
  t:SetText(text)
  s:Place(t, t:GetStringHeight(), k or 6)
end

-- An item's card: an ask (a) or a searched item (asked: mine already).
local function itemCard(pf, f, s, item, a, asked)
  local me = ns.Self()
  local made, remove
  if a and not watching then
    if a.name == me or Cr:Makes(f, me)[item] then made = { L.CRAFT_MADE, function() Cr:Made(a.name, a.t) end } end
    if a.name == me then remove = { L.CRAFT_REMOVE, function() Cr:Remove(a.t) end } end
  end
  local add = not a and addButton(f, L.CRAFT_I_NEED, item, nil, asked) or nil
  local meta = CP.Meta(item)
  if a then
    local said = a.name == me and L.CRAFT_YOU_ASKED:format(ago(a.t)) or L.CRAFT_ASKED_BY:format(ns.Short(a.name), ago(a.t))
    meta = meta and (meta .. "\n" .. said) or said
  end
  cardTop(pf, s, item, nil, itemText(item, a and a.n), meta, made or add, remove)
  cardHead(pf, s, 1)
  local n = cardLines(pf, f, s, CP.WhoLines(f, item), 0)
  cardHead(pf, s, 2)
  local mats, note = CP.MatLines(f, item)
  local list = {}
  for _, m in ipairs(mats or {}) do list[#list + 1] = { item = m.id, text = m.text, detail = m.have } end
  n = cardLines(pf, f, s, list, n)
  if note then cardNote(pf, s, note) end
  if a then
    cardHead(pf, s, 3)
    local o = CP.OnItPart(f, a)
    n = cardLines(pf, f, s, { { text = o.text, detail = o.detail, button = o.button } }, n)
  end
  return n
end

-- Our camp's card (U328): the fire, what each can bring, what nobody can, and the bigger features.
local function campCard(pf, f, s)
  local o = ns.Camp:Ours(f)
  cardTop(pf, s, nil, FIRE, L.CAMP_OURS, L.CAMP_OURS_META)
  cardHead(pf, s, 4)
  local list = {}
  for _, x in ipairs(o.fires) do
    list[#list + 1] = { item = x.item, text = L.CAMP_FIRE_LINE:format(itemText(x.item, L["CAMP_" .. x.key:upper()]), x.places),
      detail = #x.who > 0 and L.CAMP_KNOWN_BY:format((nameList(x.who))) or x.where }
  end
  local n = cardLines(pf, f, s, list, 0)
  cardHead(pf, s, 5)
  list = {}
  for _, x in ipairs(o.features) do
    if #x.who > 0 or #x.learn > 0 then
      list[#list + 1] = { item = x.item, text = itemText(x.item, L["CAMP_" .. x.key:upper()]),
        detail = #x.who > 0 and L.CAMP_BRINGS:format((nameList(x.who)))
          or L.CAMP_CAN_LEARN:format((nameList(x.learn)), profName(f, x.line)) }
    end
  end
  n = cardLines(pf, f, s, list, n)
  if o.gapLine then cardNote(pf, s, paint(o.gapLine, "bad")) end
  cardHead(pf, s, 6)
  list = {}
  for _, x in ipairs(o.bigger) do
    list[#list + 1] = { item = x.item, pic = not x.item and FIRE or nil,
      text = L.CAMP_BIGGER_LINE:format(itemText(x.item, L["CAMP_" .. x.key:upper()]), profName(f, x.line), ns.CAMP_SKILL[x.tier]),
      detail = #x.who > 0 and L.CAMP_KNOWN_BY:format((nameList(x.who))) or x.where }
  end
  n = cardLines(pf, f, s, list, n)
  cardNote(pf, s, L.CAMP_MILESTONE_NOTE)
  return n
end

-- What the card shows: nothing picked, or what was picked is gone, the first ask, else Our camp. Settled before the
-- rows are drawn, so the picked one's is marked at once.
local function settle(pf, asks)
  local pick = pf.pick
  for _, x in ipairs(asks) do if x.key == pick then return end end
  for _, x in ipairs(pf.found or {}) do if "i" .. x.id == pick then return end end
  if pick ~= "camp" then pf.pick = asks[1] and asks[1].key or "camp" end
end

local function refreshCard(pf, f, asks, asked)
  local c = pf.card
  local s = UI.Stack(pf.rscroll.child)
  c.nNotes = 0
  local pick, n = pf.pick
  local a, item
  for _, x in ipairs(asks) do if x.key == pick then a = x end end
  for _, x in ipairs(pf.found or {}) do if "i" .. x.id == pick then item = x.id end end
  for _, h in ipairs(c.heads) do h:Hide() end
  if a then
    n = itemCard(pf, f, s, a.id, { name = a.asker, t = a.t, n = a.text })
  elseif item then
    n = itemCard(pf, f, s, item, nil, asked[item])
  else
    n = campCard(pf, f, s)
  end
  c.lines:HideFrom(n + 1)
  c.notes:HideFrom(c.nNotes + 1)
  pf.rscroll:SetContentHeight(s.y + 8)
end

local function refresh(pf, ctx)
  local f = ctx.f
  if not f then return end
  local index, asked = Cr:Index(f), CP.MyAsks(f)
  watching = ctx.watching and true or false
  local s = UI.Stack(pf.lscroll.child)
  -- The search, and what it found.
  s:Place(pf.search, 26, 8)
  searchPart(pf, f, s, index, asked)
  -- (Your gear is the character you play: not while watching another's fellowship.)
  local crafted = ns.Challenges:Has(f, "crafted") and not watching
  pf.gearHead:SetShown(crafted)
  if crafted then gearPart(pf, f, s, index, asked) else pf.gear:HideFrom(1) end
  -- I need: every open ask, a short row each.
  s:Skip(4)
  s:Place(pf.needHead, 29, 6)
  pf.yours:SetText(L.CRAFT_YOURS:format(Cr:Open(f), Cr.MAX_NEEDS))
  local asks = CP.Asks(f, index, ctx.watching)
  settle(pf, asks)
  local k = 0
  for _, x in ipairs(asks) do
    local r = pf.asks:Get(k + 1)
    if not r then break end
    k = k + 1
    s:Place(r, r:Set(x.key, x.id, x.text, x.sub), 6)
  end
  pf.asks:HideFrom(k + 1)
  pf.none:SetShown(k == 0)
  if k == 0 then s:Place(pf.none, pf.none.h, 6) end
  s:Skip(6)
  profPart(pf, f, s)
  -- Our camp (U328).
  s:Place(pf.camp, pf.camp:Set("camp", nil, L.CAMP_OURS, ns.Camp:Row(f), FIRE), 8)
  pf.lscroll:SetContentHeight(s.y + 8)
  refreshCard(pf, f, asks, asked)
  -- (The game's windows make their buttons from the same parts, at any time: watching ends with this page.)
  watching = false
end

-- An item the game had not loaded yet has come, or the wait for one has ended (ITEMS): its name and level on the page.
ns:On("ITEMS", function()
  local W = ns.Window
  if W.current == "crafting" then W:RefreshSoon() end
end)

ns.Pages:Register({ id = "crafting", label = L.NAV_CRAFTING, build = build, refresh = refresh, news = { crafts = true },
  title = function() return L.TITLE_CRAFTING, L.SUB_CRAFTING end })
