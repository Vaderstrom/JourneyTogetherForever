-- Raids (SPEC §2, M18): the classic raids. Left: each as a card with its picture, who is attuned, your boss progress
-- and Find group; one not open for you greyed, its ribbon saying why (U373). Right: the chosen raid's bosses with how
-- many Heroes have killed each, and its attunement per Hero. In the sidebar once a raid is open for you
-- (Fellowship/Endgame.lua), or from the start with Settings → Raids page: Show all.
local _, ns = ...
local L = ns.L
local UI = ns.UI
local E = ns.Endgame
local OA = ns.OtherAddons

local PIC_H = 96
local SOON_H = 200 -- U63: a raid not open yet, its picture large on the right page

-- "Opens in 33 days  ·  9 December" (U63); nil when it is open or has no date. short: the card's ribbon, "Opens in 33
-- days" (U89: the date once, on the right page). Days on this PC's calendar, as the date is shown: from 26 November
-- to 9 December is 13 (the check of 26 Nov 2026, #86: 13.4 days rounded up said 14 beside the 9th). One clock: the
-- day it opens is a fixed moment, read as this PC's date, as ns.IsOpen reads it.
local function countdown(key, f, short)
  local at = ns.Opens(key)
  if not at or ns.IsOpen(key, f) then return nil end
  local a, b = date("*t", time()), date("*t", at)
  local days = math.floor((time({ year = b.year, month = b.month, day = b.day, hour = 12 })
    - time({ year = a.year, month = a.month, day = a.day, hour = 12 })) / 86400 + 0.5) -- (noon to noon: a DST day is 23 or 25 hours)
  if short then return days <= 0 and L.RAID_OPENS_TODAY or days == 1 and L.RAID_OPENS_TOMORROW or L.RAID_OPENS_IN:format(days) end
  if days <= 0 then return L.RAID_COUNTDOWN_0:format(ns.OpensText(key)) end
  if days == 1 then return L.RAID_COUNTDOWN_1:format(ns.OpensText(key)) end
  return L.RAID_COUNTDOWN:format(days, ns.OpensText(key))
end

local function names(list, me)
  local out = {}
  for _, n in ipairs(list) do
    if n == me then table.insert(out, 1, L.YOU_LABEL) else out[#out + 1] = ns.Short(n) end -- you first
  end
  return table.concat(out, ", ")
end

-- "40-player raid".
local function size(r) return L.RAID_SIZE:format(r[4]) end

-- A raid's card in words: { open (for me, U373), done, state (the ribbon), info (who is attuned, and your bosses once
-- it is open) }.
function ns.RaidLines(f, r, me)
  local J, key = ns.Journey, r[1]
  local counted, who, cleared = J:Counted(f), J:ClearedBy(f, key), 0
  for _, name in ipairs(counted) do if who[name] then cleared = cleared + 1 end end -- (of the counted only: no Friends)
  -- Not open for you yet (U373): why, "Attunement from level 55", "Opens at level 60", or its date, instead of
  -- progress, and no Find group. Open before your journey is done: "Open for you".
  local open = E:OpenFor(f, key, me)
  local st = E:AttuneStatus(f, r)
  local att = not r[5] and L.RAID_NO_ATTUNE
    or (#st.attuned > 0 and L.RAID_ATTUNED:format(names(st.attuned, me)) or L.RAID_NOBODY_ATTUNED)
  local n, of = ns.Clears:Progress(f, key, me)
  return { open = open, done = J:Cleared(f, key),
    state = open and (E:DoneFor(f, me) and L.RAID_CLEARED_BY:format(cleared, #counted) or L.RAID_OPEN_FOR_YOU)
      or E:Why(f, r, me) or countdown(key, f, true),
    -- (Not open yet: the ribbon says when; the right page has the date.)
    info = open and (att .. "\n" .. (of == 1 and L.RAID_YOU_BOSS or L.RAID_YOU_BOSSES):format(n, of)) or att }
end

local function build(pf)
  local W = ns.Window
  local width = W.PAGE_W - 8
  pf.lscroll = UI.Scroll(pf.left)
  pf.lscroll:SetAllPoints()
  local Lc = pf.lscroll.child
  pf.help = UI.WrapText(Lc, 12, "ink2", width)
  pf.cards = UI.Pool(function()
    local c = UI.Card(Lc)
    c.whole = true -- (one row at a list's edge, picture and all: UI.Whole)
    c:SetWidth(width)
    c.pic = CreateFrame("Button", nil, c)
    c.pic:SetHeight(PIC_H); c.pic:SetPoint("TOPLEFT", 4, -4); c.pic:SetPoint("TOPRIGHT", -4, -4)
    c.pic.tex = c.pic:CreateTexture(nil, "ARTWORK")
    local hl = c.pic:CreateTexture(nil, "HIGHLIGHT")
    hl:SetColorTexture(1, 0.9, 0.6, 0.1)
    UI.FramePicture(c.pic, c.pic.tex, hl)
    local p = UI.PIC_INSET
    local fade = c.pic:CreateTexture(nil, "ARTWORK", nil, 2)
    fade:SetPoint("BOTTOMLEFT", p, p); fade:SetPoint("BOTTOMRIGHT", -p, p); fade:SetHeight(PIC_H * 0.6)
    UI.SetGradient(fade, "VERTICAL", { 0.05, 0.03, 0.01, 0.9 }, { 0.05, 0.03, 0.01, 0 })
    local top = c.pic:CreateTexture(nil, "ARTWORK", nil, 2)
    top:SetPoint("TOPLEFT", p, -p); top:SetPoint("TOPRIGHT", -p, -p); top:SetHeight(26)
    UI.SetGradient(top, "VERTICAL", { 0.05, 0.03, 0.01, 0 }, { 0.05, 0.03, 0.01, 0.6 })
    c.pic:SetScript("OnClick", function() pf.raid = c.key; W:Refresh() end)
    c.mark = UI.Mark(c.pic, 14)
    c.mark:SetPoint("BOTTOMLEFT", 10, 11)
    c.name = UI.Text(c.pic, 18, "goldText", "fancy")
    c.name:SetPoint("BOTTOMLEFT", 30, 9)
    c.name:SetShadowOffset(1, -1); c.name:SetShadowColor(0, 0, 0, 1)
    c.size = UI.Text(c.pic, 11, "E8C878")
    c.size:SetPoint("LEFT", c.name, "RIGHT", 8, 0)
    c.size:SetShadowOffset(1, -1); c.size:SetShadowColor(0, 0, 0, 1)
    c.state = UI.Text(c.pic, 12, "goldText", "body", "RIGHT")
    c.state:SetPoint("TOPRIGHT", -8, -6)
    c.state:SetShadowOffset(1, -1); c.state:SetShadowColor(0, 0, 0, 1)
    c.info = UI.WrapText(c, 12, "ink2", width - 24)
    c.info:SetPoint("TOPLEFT", 12, -(PIC_H + 10))
    c.group = UI.TextButton(c, L.FIND_GROUP, function()
      local f = ns.Fellowship:Current()
      if f and c.key then E:FindGroup(f, c.key) end
    end, "primary", 12)
    -- The raid's story in Lore Forever; without it, a click says to install it (UI/OtherAddons.lua).
    c.lore = UI.RoundButton(c, 28, "lore", function() OA:Lore(c.key) end)
    UI.Tooltip(c.lore, function() return OA:StoryTip(c.key) end)
    -- The raid's own page (U96): its story, bosses with the kills, and who cleared it.
    c.page = UI.TextButton(c, L.DG_OPEN, function() if c.key then ns.DungeonPage:Open(c.key) end end, "link", 12)
    c.page:SetPoint("LEFT", c.lore, "RIGHT", 10, 0)
    return c
  end)

  pf.rscroll = UI.Scroll(pf.right)
  pf.rscroll:SetAllPoints()
  local R = pf.rscroll.child
  -- The chosen raid's page ends in a sketch where it ends early (the style guide; the check of 29 Nov 2026, shot 157).
  pf.art = UI.PageArt(pf.rscroll, "Attune")
  pf.head = UI.Heading(R, width, "", nil, 20)
  -- U63: a raid not open yet, its picture large with the countdown on it.
  pf.soon = CreateFrame("Frame", nil, R)
  pf.soon:SetSize(width, SOON_H)
  pf.soon.tex = pf.soon:CreateTexture(nil, "ARTWORK")
  UI.FramePicture(pf.soon, pf.soon.tex)
  local fade = pf.soon:CreateTexture(nil, "ARTWORK", nil, 2)
  fade:SetPoint("BOTTOMLEFT", UI.PIC_INSET, UI.PIC_INSET); fade:SetPoint("BOTTOMRIGHT", -UI.PIC_INSET, UI.PIC_INSET)
  fade:SetHeight(math.floor(SOON_H * 0.45))
  UI.SetGradient(fade, "VERTICAL", { 0.05, 0.03, 0.01, 0.92 }, { 0.05, 0.03, 0.01, 0 })
  pf.soon.text = UI.Text(pf.soon, 18, "goldText", "fancy")
  pf.soon.text:SetPoint("BOTTOMLEFT", 14, 12)
  pf.soon.text:SetShadowOffset(1, -1); pf.soon.text:SetShadowColor(0, 0, 0, 1)
  pf.attHead = UI.SectionHeader(R, width)
  pf.attHead:SetText(L.RAID_ATTUNE_HEAD)
  pf.attText = UI.WrapText(R, 13, "ink", width, "book")
  pf.bossHead = UI.SectionHeader(R, width)
  pf.bossHead:SetText(L.RAID_BOSSES_HEAD)
  pf.noBosses = UI.WrapText(R, 13, "ink2", width, "book")
  pf.noBosses:SetText(L.BOSSES_UNKNOWN)
  pf.bosses = UI.Pool(function()
    local b = CreateFrame("Frame", nil, R)
    b:SetSize(width, 22)
    b.mark = UI.Mark(b, 12)
    b.mark:SetPoint("LEFT", 2, 0)
    b.name = UI.Text(b, 13, "ink")
    b.name:SetPoint("LEFT", 22, 0)
    b.n = UI.Text(b, 12, "ink2", "body", "RIGHT")
    b.n:SetPoint("RIGHT")
    return b
  end)
end

local function refresh(pf, ctx)
  local f = ctx.f
  if not f then return end
  local width = ns.Window.PAGE_W - 8
  local me = ctx.me
  local s = UI.Stack(pf.lscroll.child)
  -- (Shown before the journey is complete with Settings → Raids page: Show all, U165: it says when they open. Done,
  -- with no raid open yet: each opens on its day (the check of 26 Nov 2026, #87: "open now" over locked cards).)
  local any = false
  for _, r in ipairs(ns.RAIDS) do any = any or ns.IsOpen(r[1], f) end
  local help = not E:DoneFor(f, me) and L.RAIDS_HELP_EARLY or any and L.RAIDS_HELP or L.RAIDS_HELP_SOON
  pf.help:SetText(help:format(f.rules.minHeroes))
  s:Place(pf.help, pf.help:GetStringHeight(), 10)
  -- The chosen raid, kept while the book is used (pf.sel is cleared each time a page opens): first the one a toast
  -- opened it at ("raids#ony"), else the first open for you (U373).
  if ns.Window.tab then pf.raid = ns.Window.tab; ns.Window.tab = nil end
  pf.raid = pf.raid or E:FirstOpen(f, me) or ns.RAIDS[1][1]
  -- The raids open for you first (the check of 8 Dec 2026, shot 167: "1 open for you" sat under the fold, below two
  -- greyed ones), each group in the game's order.
  local order, later = {}, {}
  for _, r in ipairs(ns.RAIDS) do table.insert(E:OpenFor(f, r[1], me) and order or later, r) end
  for _, r in ipairs(later) do order[#order + 1] = r end
  local chosen
  for i, r in ipairs(order) do
    local c = pf.cards:Get(i)
    if not c then break end
    local key = r[1]
    c.key = key
    if key == pf.raid then chosen = r end
    c.name:SetText(r[2])
    c.size:SetText(size(r))
    local ok, default = ns.SetDungeonArt(c.pic.tex, key, width - 8 - 2 * UI.PIC_INSET, PIC_H - 2 * UI.PIC_INSET)
    if default then ns.Pages:SetChapterArt(c.pic.tex, nil, width - 8 - 2 * UI.PIC_INSET, PIC_H - 2 * UI.PIC_INSET, 0.5); ok = true end
    c.pic.tex:SetShown(ok)
    local rl = ns.RaidLines(f, r, me)
    local open = rl.open
    c.pic.tex:SetDesaturated(not open) -- (greyed: not open for you, U373)
    c.mark:SetMark(not open and "locked" or (rl.done and "cleared" or "open"))
    c.state:SetText(rl.state)
    c:SetSelected(key == pf.raid) -- (the book's chosen card: #88, a thin line under the picture went unseen)
    c.info:SetText(rl.info)
    local h = PIC_H + 10 + c.info:GetStringHeight() + 8
    c.group:ClearAllPoints(); c.group:SetPoint("TOPLEFT", 12, -h)
    -- Watching an alt's fellowship (Fellowship/Watch.lua): no Find group, it would form your own.
    local group = open and not ctx.watching
    c.group:SetShown(group)
    c.lore:ClearAllPoints()
    if group then c.lore:SetPoint("LEFT", c.group, "RIGHT", 6, 0) else c.lore:SetPoint("TOPLEFT", 12, -h) end
    h = h + 34
    c:SetHeight(h)
    s:Place(c, h, 8)
  end
  pf.cards:HideFrom(#ns.RAIDS + 1)
  pf.lscroll:SetContentHeight(s.y + 8)

  -- Right: the chosen raid.
  local r = UI.Stack(pf.rscroll.child)
  chosen = chosen or ns.RAIDS[1]
  pf.head:Set(chosen[2], size(chosen))
  r:Place(pf.head, pf.head:GetHeight(), 6)
  local soon = countdown(chosen[1], f)
  pf.soon:SetShown(soon ~= nil)
  if soon then
    local w, h = width - 2 * UI.PIC_INSET, SOON_H - 2 * UI.PIC_INSET
    local _, default = ns.SetDungeonArt(pf.soon.tex, chosen[1], w, h)
    if default then ns.Pages:SetChapterArt(pf.soon.tex, nil, w, h, 0.5) end
    pf.soon.text:SetText(soon)
    r:Place(pf.soon, SOON_H, 10)
  end
  r:Place(pf.attHead, 29, 4)
  local st = E:AttuneStatus(f, chosen)
  if not chosen[5] then pf.attText:SetText(L.RAID_NO_ATTUNE)
  else
    pf.attText:SetText((#st.attuned > 0 and L.RAID_ATTUNED:format(names(st.attuned, me)) or L.RAID_NOBODY_ATTUNED)
      .. (#st.missing > 0 and ("\n" .. L.RAID_NOT_ATTUNED:format(names(st.missing, me))) or ""))
  end
  r:Place(pf.attText, pf.attText:GetStringHeight(), 10)
  r:Place(pf.bossHead, 29, 4)
  local list = E:BossProgress(f, chosen[1])
  for i, b in ipairs(list) do
    local row = pf.bosses:Get(i)
    if not row then break end
    row.name:SetText(b.name)
    row.n:SetText((b.of == 1 and L.RAID_BOSS_HEROES_1 or L.RAID_BOSS_HEROES):format(b.have, b.of))
    row.mark:SetMark(b.of > 0 and b.have >= b.of and "cleared" or "open")
    r:Place(row, 22, 2)
  end
  pf.bosses:HideFrom(#list + 1)
  -- A raid the game has no boss list for yet (WoW Forever's new ones): said, not an empty heading.
  pf.noBosses:SetShown(#list == 0)
  if #list == 0 then r:Place(pf.noBosses, pf.noBosses:GetStringHeight(), 4) end
  pf.rscroll:SetContentHeight(r.y + 8)
  pf.art:Fit(r.y)
end

-- "1 open for you" before your journey is done (U373); "After the journey" once it is.
ns.Pages:Register({ id = "raids", label = L.NAV_RAIDS, build = build, refresh = refresh,
  title = function(ctx)
    local f = ctx and ctx.f
    if not f or E:DoneFor(f, ctx.me) then return L.TITLE_RAIDS, L.SUB_RAIDS end
    local n = 0
    for _, r in ipairs(ns.RAIDS) do if E:OpenFor(f, r[1], ctx.me) then n = n + 1 end end
    return L.TITLE_RAIDS, n == 0 and L.RAIDS_OPEN_NONE or L.RAIDS_OPEN_N:format(n)
  end })
