-- Heroes (SPEC §4.8). List view: left the fellowship's banner, its roles, every Adventurer's card (status, level, XP)
-- and Leave (U196, the owner, 14 Nov 2026); right Invite Adventurers, the Friends of the fellowship and the Fallen.
-- The Leader's tools are here since Manage went (U202, SPEC §4.9): a ⋯ on each card (away, Friend, lead, remove), and
-- a click on the banner puts its name, colour and emblem on the right page in place of the invites.
-- Click a Hero to inspect: left who they are, XP, where they stand, this chapter's dungeons, roles, I'm away / I'm
-- back and Play another character (yourself); right their gear, as the game's character window lays it out.
local _, ns = ...
local L = ns.L
local UI, Theme = ns.UI, ns.Theme
local F, P, Hr, J = ns.Fellowship, ns.Permissions, ns.Hero, ns.Journey


local PORTRAIT = 40 -- the 3D head (or class crest) on a card
-- Five slim cards fit the list in a window (suggestion 2 of the check of 29 Nov 2026 19:18, shot 244: name, class and
-- level on one line, the bar under them; since the check of 30 Nov 2026 nothing under the bar); the Social window's
-- narrow card keeps its three lines (NARROW_H). More than fit: "N more below".
local CARD_H, NARROW_H, ALSO_H = 50, 72, 20
local MARK = 18 -- the Fallen's and the Ring-bearer's marks on the portrait's corner
local CARD_GAP, LIST_FOOT = 4, 32
local MEM_CREST_Y = 30 -- the memorial's crest under the stage's top
-- The list's head as a title page's, from UI.PAGE_HEAD (W:PlaceTitle, top = "head"): the banner in the middle between
-- the printed corner suns, the name and its line centred under it, below the corner arcs (no words on the printed art:
-- the check of 29 Nov 2026, note 116; under the arcs as a whole it left no room for a short list's sketch).
local CREST_W, CREST_H = 42, 52
local NAME_Y = CREST_H + 4
local COMP_Y = 98 -- the roles under the banner (U190: where the number tiles were)
local CARDS_Y = COMP_Y + 38 -- the cards under the roles and their line (U196)
local FEW = 3 -- the Friends of the fellowship or the Fallen open at first up to this many (U199)
local OLD = "amberText" -- an old addon: the one amber of "2 to the floor" on parchment (Theme.FIXED; the orange read faint)
local FALLEN_BG = { Hr.FALLEN, 0.16 } -- a Fallen's card: muted violet over the page, in every theme

-- Fallen under a survival challenge (SPEC §9).
local function isFallen(f, name) return f.falls ~= nil and ns.Challenges:Fallen(f, name) ~= nil end

local function inkFor(f, name)
  local _, token = Hr:ClassName(f, name)
  return ns.ClassHex(token, Theme:Current().light)
end

local function setNameColor(fs, f, name)
  local hex = inkFor(f, name)
  if hex then fs:SetTextColor(ns.Hex(hex)) else fs:SetTextColor(Theme:RGBA("ink")) end
end

-- Who takes over if the leader stops playing: the longest-serving Adventurer (two ranks, 27 Oct 2026).
local function takeoverText(f)
  local leader = ns.Short(f.leader)
  if f.rules.takeoverNever then return L.TAKEOVER_NEVER:format(leader) end
  local first = ns.Progress:LongestServing(f)
  if first then return L.TAKEOVER_FIRST:format(leader, f.rules.takeover, ns.Short(first)) end
  return L.TAKEOVER_NOBODY:format(leader, f.rules.takeover)
end

-- The ⋯ on a card: Show gear for everyone (the owner after the check of 26 Nov 2026), then the Leader's (Manage's until
-- U202): Mark away, a Friend of the fellowship and back, Make leader, Remove.
-- Read when it opens, for the member the card holds then (a pooled card may hold another after a redraw; review of
-- 1.7.0). confirm(text, label, fn): asks first (the book's own question; the game's windows pass the game's, U279).
local function memberMenu(who, confirm)
  confirm = confirm or function(text, label, fn) ns.Window:Confirm(text, label, fn) end
  local f, me, list = F:Current(), ns.Me(), {}
  if not f or not f.members[who] then return list end
  if who == me then
    -- The founder takes back the lead, any time, on their own card (the owner, 13 Dec 2026).
    -- (Not as a Friend here from a fellowship of your own: as Make Leader, U378.)
    if f.leader ~= me and F:Founded(f) and F:CanLead(f, me) and not isFallen(f, me)
      and not (F:IsFriend(f, me) and F:Elsewhere(f, me)) then
      local lead = ns.Short(f.leader)
      list[1] = { L.TAKE_LEAD_BACK, function()
        confirm(L.TAKE_LEAD_BACK_CONFIRM:format(lead, lead), L.TAKE_LEAD_BACK, function() F:TakeLeadBack() end)
      end }
    end
    return list
  end
  -- (Not for the Fallen: their page is their memorial and journey, no gear.)
  if not isFallen(f, who) then list[1] = { L.SHOW_GEAR, function() ns.ShowGear(who) end } end
  if who == f.leader then return list end
  if f.leader == me then
    -- (Away by a go-on vote too: the Leader may clear it, U376.)
    local set = f.members[who].away == "forced" or f.members[who].away == "vote"
    list[#list + 1] = { set and L.CLEAR_AWAY or L.MARK_AWAY, function() F:SetAway(who, not set) end }
    -- A Friend of the fellowship and back (the owner, 10 Nov 2026); back only at or below the chapter's cap. Not for
    -- one of the Fallen (the rules refuse it).
    -- (Not one who is a Friend here while in a fellowship of their own, U378.)
    if P.Can(f, me, "friend", who) and not (F:IsFriend(f, who) and F:Elsewhere(f, who)) then
      local friend = F:IsFriend(f, who)
      list[#list + 1] = { friend and L.MAKE_ADVENTURER or L.MAKE_FRIEND, function()
        if friend then
          local ok, why = F:SetFriend(false, who)
          if not ok and why == "offline" then
            ns:Toast(nil, L.MAKE_ADVENTURER, L.MAKE_ADVENTURER_OFFLINE:format(ns.Short(who)))
          elseif not ok and why == "cap" then
            ns:Toast(nil, L.MAKE_ADVENTURER, L.MAKE_ADVENTURER_CAP:format(ns.Short(who),
              J:CapLevel(f, J:Current(f)), Hr:Level(f, who)))
          end
        else
          confirm(L.MAKE_FRIEND_CONFIRM:format(ns.Short(who)), L.MAKE_FRIEND, function() F:SetFriend(true, who) end)
        end
      end }
    end
    -- (Not one who is a Friend here while in a fellowship of their own: the Leader counts, U378.)
    if not (F:IsFriend(f, who) and F:Elsewhere(f, who)) then
      list[#list + 1] = { L.MAKE_LEADER, function()
        confirm(L.MAKE_LEADER_CONFIRM:format(ns.Short(who)), L.MAKE_LEADER, function() F:MakeLeader(who) end)
      end }
    end
  end
  if P.Can(f, me, "remove", who) then
    list[#list + 1] = { L.REMOVE, function()
      confirm(L.REMOVE_CONFIRM:format(ns.Short(who)), L.REMOVE, function() F:Remove(who) end)
    end, true }
  end
  return list
end
ns.MemberMenu = memberMenu

-- XP bar (UI.Bar): the level so far in gold, rested XP as a pale blue band ahead of it (at 0% with rested XP the
-- whole bar was solid blue and read as full; seen in the check, 28 Oct 2026).
local function xpBar(parent, height, gold)
  local bar = UI.Bar(parent, height, gold)
  bar:SetColor("E2B23C")
  return bar
end

-- "Warrior · Tank / Healer · Broke Walk everywhere · 3 campfire wins": lead (the class on the page's card), the roles,
-- a challenge's note and the campfire wins. In the card's tooltip only: the card shows the class (the owner's pick on
-- the check of 30 Nov 2026, "a lot of information on each adventurer frame ... Not campfire stuff").
local function roleLine(f, name, lead)
  local m = f.members[name]
  local roleName = L["ROLE_" .. (m.role or "DPS"):upper()]
  if m.second then roleName = roleName .. " / " .. L["ROLE_" .. m.second:upper()] end
  -- The challenges (SPEC §9): "Ring-bearer", "Broke Walk everywhere".
  local note = f.challenges ~= nil and ns.Challenges:CardNote(f, name, true)
  -- Campfire wins (U333): one notch on their tag by the fire for each.
  local cw = ns.Fireside:Wins(f, name)
  local wins = cw > 0 and (cw == 1 and L.FS_CARD_WINS_1 or L.FS_CARD_WINS:format(cw)) or nil
  return (lead and (lead .. "  ·  ") or "") .. roleName .. (note and ("  ·  " .. note) or "") .. (wins and ("  ·  " .. wins) or "")
end

-- An Adventurer's card (SPEC §4.8), one for the book's page and the Social window's Adventurers tab (§10.5, the owner's
-- pick after the check of 23 Nov 2026: "Book's cards, 1 column"). opts: click(c), menu(c) (the ⋯'s items, read when
-- it opens), hasMenu(c) (whether it has a ⋯, where its items cost more than a look: the review of 24 Nov 2026 found
-- each redraw of the Social window building every Adventurer's whole menu), narrow (the tab's: at about 240 wide a smaller class crest, rank and role under the name, where they are
-- in the tooltip, no tick of your own: the tab's top row has it). c:Fill(f, name, ctx, w) draws name's card w wide and
-- returns its height.
function ns.AdventurerCard(parent, opts)
  local narrow = opts.narrow
  local size = PORTRAIT
  local X = 8 + size + 8 -- where the card's text starts
  local c = UI.Card(parent, "line", "Button")
  c:SetSize(300, narrow and NARROW_H or CARD_H)
  -- Their face in 3D (UI/Models.lua) once the game has drawn them this session; else their class crest. (Narrow: the
  -- crest alone, so a face shown in the book is never taken from its card.)
  c.portrait = CreateFrame("Frame", nil, c)
  c.portrait:SetSize(size, size); c.portrait:SetPoint("TOPLEFT", 8, narrow and -8 or -5)
  c.portrait.bg = UI.Box(c.portrait, 1, "000000", 0.35, "gold", 0.7)
  c.portrait.bg:SetAllPoints()
  c.crest = UI.ClassCrest(c, size)
  c.crest:SetPoint("CENTER", c.portrait)
  -- Their crest while their face loads (UI/Models.lua), never an empty box.
  c.portrait.onFace = function(ready) if c.portrait.model then c.crest:SetShown(not ready) end end
  c.role = UI.RoleIcon(c, narrow and 14 or 18)
  c.name = UI.Text(c, 14, nil, "body")
  c.rank = UI.Text(c, 13, "ink", "body") -- ("Leader" tiny and pale at 11, the check of 29 Nov 2026 19:18, shot 39)
  c.rank:SetPoint("LEFT", c.name, "RIGHT", 8, 0)
  c.level = UI.Text(c, 18, "ink", "title", "RIGHT")
  c.level:SetPoint("TOPRIGHT", -10, -7)
  -- The ⋯ at the top right, the level moved left of it (U202; placed by Fill).
  c.menu = UI.MenuButton(c, function() return opts.menu(c) end)
  c.menu:SetSize(30, 24) -- (clear of "Seen 3 hours ago" under it, at -30)
  c.menu:SetPoint("TOPRIGHT", -4, -3)
  -- Presence (28 Oct 2026): the mark and its word at the top, when last seen (or why away) under them, as in the
  -- game's friends list. Where they stand in the chapter sits after the XP. (Narrow: the mark after the name.)
  c.status = UI.Text(c, 12, nil, "body", "RIGHT")
  c.status:SetPoint("RIGHT", c.level, "LEFT", -10, 0)
  c.presence = UI.Presence(c, 10)
  -- Up for company (U274, SPEC §4.8): on your own card a tick with its words under your status; on another's a
  -- small mark after their name (placed by Fill), which invites them.
  c.upFor = CreateFrame("Frame", nil, c)
  c.upFor:SetSize(130, 16); c.upFor:SetPoint("TOPRIGHT", -8, narrow and -26 or -25)
  c.upFor.label = UI.Text(c.upFor, 11, "ink2", "body", "RIGHT")
  c.upFor.label:SetPoint("RIGHT", 0, 0)
  c.upFor.label:SetText(L.COMPANY_LABEL)
  c.upFor.box = UI.Checkbox(c.upFor, function() return ns.Together.company ~= nil end,
    function(v) ns.Together:SetCompany(v) end)
  c.upFor.box:SetSize(16, 16); c.upFor.box:SetPoint("RIGHT", c.upFor.label, "LEFT", -1, 0)
  c.upFor:EnableMouse(true)
  c.upFor:SetScript("OnMouseUp", function() c.upFor.box:Click() end) -- (its words tick it too)
  UI.Tooltip(c.upFor.box, function() return c.companyTip end)
  c.company = CreateFrame("Button", nil, c)
  c.company:SetSize(14, 14)
  c.company.icon = c.company:CreateTexture(nil, "ARTWORK")
  c.company.icon:SetAllPoints()
  c.company.hasArt = c.company.icon:SetTexture(ns.Together.COMPANY_ICON) ~= false
  c.company:SetScript("OnClick", function() ns.Together:Invite({ c.who }) end)
  UI.Tooltip(c.company, function() return c.companyTip end)
  -- A broken challenge (SPEC §9): a small red mark after the name, which ones in the tooltip (the owner's pick on the
  -- check of 30 Nov 2026, in place of "Broke 2 challenges" on the line).
  c.broke = CreateFrame("Frame", nil, c)
  c.broke:SetSize(16, 16)
  local red = UI.Round(c.broke, "ARTWORK", 16)
  red:SetPoint("CENTER"); Theme:Fill(red, UI.WARN, 1)
  c.broke.icon = UI.Round(c.broke, "OVERLAY", 13)
  c.broke.icon:SetPoint("CENTER")
  UI.SetIcon(c.broke.icon, ns.ICONS.hist_broke)
  c.broke:Hide()
  c.detail = UI.Text(c, 11, "ink2", "body", "RIGHT")
  c.detail:SetPoint("TOPRIGHT", -10, narrow and -30 or -28)
  c.line = UI.Text(c, 12, "ink2")
  -- An older addon than the newest in the fellowship (the versions are in the tooltip).
  c.old = UI.Text(c, 11, "amberText", "body") -- (the amber made for text on the page: the orange read faint, the check of 29 Nov 2026)
  c.old:SetText(L.OLD_ADDON)
  c.bar = xpBar(c, 8)
  c.bar:SetPoint("TOPLEFT", X, narrow and -45 or -31)
  c.xp = UI.Text(c, 11, "ink2") -- (wide: only the Fallen's line, where the bar goes)
  c.xp:SetPoint("TOPLEFT", X, narrow and -56 or -29)
  c.standing = UI.Text(c, 11, nil, "body", "RIGHT")
  c.friendPlate = UI.Plate(c.standing, Hr.FRIEND) -- (a Friend of the fellowship: teal, light words)
  -- Also a Friend of another fellowship (U378, SPEC §1.2): a line under the card, on its teal plate; the card grows.
  c.also = UI.Text(c, 11, "white", "body")
  c.also:SetPoint("TOPLEFT", X + 4, -(narrow and NARROW_H or CARD_H) + 1)
  c.alsoPlate = UI.Plate(c.also, Hr.FRIEND)
  if narrow then
    -- Name, level and ⋯; the role, rank and where they stand under them; the XP; nothing on the right of the XP.
    c.name:SetPoint("TOPLEFT", X, -8)
    c.presence:SetPoint("LEFT", c.name, "RIGHT", 6, 0)
    c.role:SetPoint("TOPLEFT", X, -27)
    c.line:SetPoint("LEFT", c.role, "RIGHT", 4, 0)
    c.old:SetPoint("LEFT", c.line, "RIGHT", 8, 0)
    c.standing:SetPoint("TOPRIGHT", -10, -28)
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  else
    c.role:SetPoint("TOPLEFT", X, -8)
    c.name:SetPoint("LEFT", c.role, "RIGHT", 6, 0)
    c.presence:SetPoint("RIGHT", c.status, "LEFT", -5, 0)
    -- The class line after the name on the top line; Old addon and the standing at the bar's right (placed by Fill).
  end
  -- The Fallen's mark: a skull in a violet ring on the crest's rim (a frame of its own, above the crest). It sits
  -- inside the portrait's corner, clear of the line beside it (it covered the L of "Level 22"; check of 1 Nov 2026,
  -- 11:30).
  c.fallenMark = CreateFrame("Frame", nil, c)
  c.fallenMark:SetSize(MARK, MARK)
  c.fallenMark:SetPoint("CENTER", c.portrait, "BOTTOMRIGHT", -6, 6)
  c.fallenMark:SetFrameLevel(c:GetFrameLevel() + 8)
  local ring = UI.Round(c.fallenMark, "ARTWORK", MARK)
  ring:SetPoint("CENTER"); Theme:Fill(ring, Hr.FALLEN, 1)
  c.fallenMark.icon = UI.Round(c.fallenMark, "OVERLAY", MARK - 3)
  c.fallenMark.icon:SetPoint("CENTER")
  UI.SetIcon(c.fallenMark.icon, ns.ICONS.hist_fallen)
  c.fallenMark:Hide()
  -- The Ring-bearer's mark: the Ring in a gold ring on the same corner (a bearer is never Fallen: the Ring is lost
  -- with them). The check of 3 Nov 2026, 21:57: in place of "Ring-bearer" on the card's line.
  c.ringMark = CreateFrame("Frame", nil, c)
  c.ringMark:SetSize(MARK, MARK)
  c.ringMark:SetPoint("CENTER", c.portrait, "BOTTOMRIGHT", -6, 6)
  c.ringMark:SetFrameLevel(c:GetFrameLevel() + 8)
  local gold = UI.Round(c.ringMark, "ARTWORK", MARK)
  gold:SetPoint("CENTER"); Theme:Fill(gold, "gold", 1)
  c.ringMark.icon = UI.Round(c.ringMark, "OVERLAY", MARK - 3)
  c.ringMark.icon:SetPoint("CENTER")
  UI.SetIcon(c.ringMark.icon, ns.Challenges:Icon("ring"))
  c.ringMark:Hide()
  local hl = c:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 4, -4); hl:SetPoint("BOTTOMRIGHT", -4, 4); hl:SetColorTexture(1, 0.9, 0.6, 0.12)
  c:SetScript("OnClick", function() opts.click(c) end)
  -- The tooltip says what the mark means (and an old addon, when theirs is).
  c:SetScript("OnEnter", function()
    if not c.tip then return end
    GameTooltip:SetOwner(c, "ANCHOR_RIGHT")
    GameTooltip:SetText(ns.Short(c.who), 1, 1, 1)
    for _, line in ipairs(c.tip) do GameTooltip:AddLine(line[1], line[2], line[3], line[4], true) end
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- A text no wider than room (the rest is in the tooltip).
  local function fit(fs, room)
    fs:SetWidth(0)
    if fs:GetStringWidth() > room then fs:SetWidth(math.max(20, room)) end
  end
  function c:Fill(f, name, ctx, w)
    local m = f.members[name]
    self.who, self.f, self.ctx = name, f, ctx
    UI.SetRole(self.role, m.role)
    self.name:SetText(ns.Short(name))
    setNameColor(self.name, f, name)
    self.rank:SetText(not narrow and name == f.leader and L.RANK_LEADER or "")
    self.level:SetText(Hr:Level(f, name))
    if opts.hasMenu then self.menu:SetShown(opts.hasMenu(self)) else self.menu:Update() end
    if ctx.watching then self.menu:Hide() end -- (another character's fellowship only reads)
    self.level:SetPoint("TOPRIGHT", self.menu:IsShown() and -42 or -10, -7)
    -- The Fallen (SPEC §9): a memorial, not a status. No presence or addon version; their class crest greyed with a
    -- skull on its corner (not their face), the card in muted violet, "Fallen" where the standing goes, and in place
    -- of the XP when and where they fell (the foe a best guess: the game does not tell an addon who killed you).
    local fallen = f.falls and ns.Challenges:Fallen(f, name) or nil
    local kind = Hr:Presence(f, name)
    local word, detail, tip = Hr:PresenceText(f, name)
    self.presence:Set(kind)
    self.status:SetText(kind ~= "online" and word or "") -- (online: the green dot alone, the word in the tooltip)
    self.status:SetTextColor(Theme:RGBA(UI.PRESENCE_TEXT[kind]))
    self.detail:SetText(detail or "")
    self.presence:SetShown(not fallen)
    self.status:SetShown(not fallen and not narrow); self.detail:SetShown(not fallen and not narrow)
    local T, myCard = ns.Together, name == ns.Self() and not ctx.watching
    local up = not fallen and T:UpForCompany(f, name)
    local tick = not narrow and myCard and not fallen and T:CanCompany(f)
    self.upFor:SetShown(tick)
    -- (Your own detail, "By the Leader" when marked away, makes room for it and goes to the tooltip.)
    if tick then self.upFor.box:Refresh(); self.detail:Hide(); if detail then tip = tip .. "\n" .. detail end end
    self.company:ClearAllPoints()
    if narrow then self.company:SetPoint("LEFT", self.presence, "RIGHT", 4, 0)
    else self.company:SetPoint("LEFT", name == f.leader and self.rank or self.name, "RIGHT", 6, 0) end
    self.company:SetShown(self.company.hasArt and not ctx.watching and not myCard and up)
    self.broke:ClearAllPoints()
    self.broke:SetPoint("LEFT", self.company:IsShown() and self.company or (narrow and self.presence)
      or (name == f.leader and self.rank or self.name), "RIGHT", 4, 0)
    self.broke:SetShown(not fallen and f.challenges ~= nil and #ns.Challenges:BrokenOf(f, name) > 0)
    local h = Hr:Get(f, name)
    self.companyTip = myCard and (up and L.COMPANY_ON_TIP or L.COMPANY_OFF_TIP)
      or (up and L.COMPANY_CARD_TIP:format(ns.TimeLeft(time() - (h and h.ucAt or time())))) or nil
    self.tip = { { tip, 1, 0.82, 0 } }
    local ver, newestVer = Hr:OldVersion(f, name)
    local lead = (Hr:ClassName(f, name))
    self.tip[#self.tip + 1] = { roleLine(f, name, lead), 1, 1, 1 }
    -- One state at a time: with their addon not heard, the version last heard may be old news, so "Addon not heard"
    -- alone, the version in the tooltip (the check of 29 Nov 2026, shot 103: both at once). Not on your own card: the
    -- line at the page's top says it (Q3 of the check of 29 Nov 2026: "old addon" stood three times on shot 104).
    self.old:SetShown(ver ~= nil and not fallen and not narrow and kind ~= "quiet" and not myCard)
    if ver then self.tip[#self.tip + 1] = { L.OLD_ADDON_TIP:format(ver, newestVer), 1, 0.6, 0.2 } end
    local bearer = ns.Challenges:Bearer(f, name)
    if bearer then self.tip[#self.tip + 1] = { L.CARD_RING_TIP:format(f.ring.item or L.RING_A_RING), 1, 0.82, 0 } end
    local st, color, warn = Hr:Standing(f, name)
    self.standing:SetText(warn and UI.Warn(st) or st or "") -- (red words after their mark, Q2)
    local friend = st ~= nil and color == Hr.FRIEND
    if st then self.standing:SetTextColor(Theme:RGBA(friend and "white" or color)) end
    self.friendPlate:SetShown(friend)
    -- The class (narrow: the rank, which only the Leader's card names; the class is on the crest).
    -- (A Friend from another fellowship of theirs: "Warrior · from Tour", U378.)
    local from = m.friend and h and h.fr
    self.line:SetText(narrow and (name == f.leader and L.RANK_LEADER or "") or (from and L.FRIENDOF_FROM:format(lead or "", from)) or lead or "")
    local also = not fallen and not m.friend and h and h.fo or nil
    self.also:SetText(also and L.FRIENDOF_ALSO:format(also) or "")
    self.also:SetShown(also ~= nil); self.alsoPlate:SetShown(also ~= nil)
    local drawn = false
    if not narrow then
      if fallen then ns.Models:Clear(self.portrait) else drawn = ns.Models:Place(name, "portrait", self.portrait) end
    end
    self.crest:SetShown(not (drawn and self.portrait.model.ready))
    self.crest:Set(select(2, Hr:ClassName(f, name)))
    self.crest.icon:SetDesaturated(fallen ~= nil); self.crest.ring:SetDesaturated(fallen ~= nil)
    self.fallenMark:SetShown(fallen ~= nil)
    self.ringMark:SetShown(bearer and not fallen)
    self.role:SetAlpha(fallen and 0.5 or 1)
    self.level:SetTextColor(Theme:RGBA(fallen and "ink2" or "ink"))
    self.bgRole, self.borderRole = fallen and FALLEN_BG or nil, fallen and Hr.FALLEN or "line"
    self:Paint()
    local pct, rested, text = Hr:XP(f, name)
    if fallen then pct, text = nil, ns.Challenges:FallenLine(fallen) end
    -- ("40% to 23 · rested": the bar shows it, the words in the tooltip; the Fallen's line where they fell stays.)
    self.xp:SetText(fallen and text or "")
    if text and not fallen then self.tip[#self.tip + 1] = { text, 1, 1, 1 } end
    self.xp:SetTextColor(Theme:RGBA(fallen and Hr.FALLEN or "ink2"))
    self.xp:SetWordWrap(false)
    local sw = (self.standing:GetText() or "") ~= "" and self.standing:GetStringWidth() or 0
    -- Wide: one row under the name (the owner's pick on the check of 30 Nov 2026: no empty row under the bar). The bar
    -- (the Fallen: where they fell), then at its right Old addon, the standing, and "Seen 3 hours ago" or your tick.
    -- reach: how far in from the card's right edge that group reaches.
    local reach = 0
    if not narrow then
      local edge = self.upFor:IsShown() and self.upFor.box
        or (self.detail:IsShown() and (self.detail:GetText() or "") ~= "" and self.detail) or nil
      reach = edge == self.upFor.box and self.upFor.label:GetStringWidth() + 25 or edge and self.detail:GetStringWidth() + 10 or 0
      self.standing:ClearAllPoints()
      if edge then self.standing:SetPoint("RIGHT", edge, "LEFT", -10, 0) else self.standing:SetPoint("TOPRIGHT", -10, -29) end
      if sw > 0 then reach = (reach > 0 and reach + 10 or 10) + sw end
      self.old:ClearAllPoints()
      self.old:SetPoint("RIGHT", self.standing, "LEFT", sw > 0 and -8 or 0, 0)
      if self.old:IsShown() then reach = (reach > 0 and reach + (sw > 0 and 8 or 10) or 10) + self.old:GetStringWidth() end
    end
    self.bar:Set(math.max(20, w - X - (reach > 0 and reach + 12 or 8)), pct, rested)
    self.bar:SetShown(pct ~= nil)
    if narrow then
      -- The name before the presence, the mark and the level; the role line before the standing; the XP whole.
      fit(self.name, w - X - (self.menu:IsShown() and 42 or 10) - (self.level:GetStringWidth() or 0) - 8 - 16
        - (self.company:IsShown() and 18 or 0) - (self.broke:IsShown() and 20 or 0))
      fit(self.line, w - X - 18 - 10 - (st and sw + 8 or 0))
      self.xp:SetWidth(math.max(40, w - X - 10))
      -- Where they are, in the tooltip: "Online · Westfall", "Offline · Seen 2 days ago".
      local zone = (name == ns.Me() and GetZoneText()) or (Hr:Online(f, name) and (h or {}).zone) or nil
      -- (Online and offline: that line says it all; under the others, their tip says why: the review of 24 Nov 2026.)
      local join = { ns.DungeonPage.Join(word, detail, zone), 1, 1, 1 }
      if kind == "online" or kind == "offline" then self.tip[1] = join else table.insert(self.tip, 1, join) end
    else
      -- The Fallen's line ends before the standing on its right ("fighting Defias Pillager" ran into "Fallen"; check
      -- of 1 Nov 2026, 01:20): its width is what is left.
      self.xp:SetWidth(math.max(40, w - X - (reach > 0 and reach + 12 or 10)))
      -- The class line after the name (its rank, their mark) on the top line, up to the presence; cut, it is whole in
      -- the tooltip.
      local after = self.broke:IsShown() and self.broke or self.company:IsShown() and self.company
        or (self.rank:GetText() ~= "" and self.rank or self.name)
      self.line:ClearAllPoints(); self.line:SetPoint("LEFT", after, "RIGHT", 8, 0)
      local used = X + 24 + (self.name:GetStringWidth() or 0) + (self.rank:GetText() ~= "" and 8 + self.rank:GetStringWidth() or 0)
        + (self.company:IsShown() and 20 or 0) + (self.broke:IsShown() and 20 or 0) + 8
      local ends = (self.menu:IsShown() and 42 or 10) + (self.level:GetStringWidth() or 0) + 10
        + (self.status:IsShown() and (self.status:GetText() or "") ~= "" and self.status:GetStringWidth() + 5 + 10 or 0) + 8
      local room = w - used - ends
      self.line:SetShown(room >= 30)
      fit(self.line, room)
    end
    if fallen then
      self.tip = { { text, 0.75, 0.65, 0.9 }, { L.FALLEN_CARD_TIP, 1, 1, 1 } }
      for short = 1, 2 do
        if (self.xp:GetStringWidth() or 0) <= (self.xp:GetWidth() or 0) + 1 then break end
        self.xp:SetText(ns.Challenges:FallenLine(fallen, short))
      end
    end
    UI.Dim(self, fallen and 1 or (kind == "away" and 0.6 or (kind == "offline" and 0.8 or 1)))
    local height = (narrow and NARROW_H or CARD_H) + (self.also:IsShown() and ALSO_H or 0)
    self:SetSize(w, height)
    return height
  end
  return c
end

---------------------------------------------------------------------------
-- List view
---------------------------------------------------------------------------
local function buildList(pf, width)
  local left = CreateFrame("Frame", nil, pf.left)
  left:SetAllPoints()
  pf.listL = left
  pf.crest = UI.Crest(left, CREST_W, CREST_H)
  pf.crest:SetPoint("TOP", left, "TOPLEFT", (width - 8) / 2, 0)
  pf.fname = UI.Text(left, 20, "ink", "title", "CENTER")
  pf.fname:SetPoint("TOPLEFT", 0, -NAME_Y)
  -- (Ending where the cards end, width - 8: the line ran past them to the gutter, the check of 26 Nov 2026.)
  pf.fname:SetWidth(width - 8)
  pf.fline = UI.Text(left, 13, "ink2", nil, "CENTER")
  pf.fline:SetPoint("TOPLEFT", pf.fname, "BOTTOMLEFT", 0, -4)
  pf.fline:SetWidth(width - 8); pf.fline:SetWordWrap(false) -- (a long Leader's name ends in "...", not past the page)
  -- The Leader clicks the banner to change it (U202): The fellowship on the right page, a second click or Done back.
  pf.bannerBtn = CreateFrame("Button", nil, left)
  pf.bannerBtn:SetPoint("TOPLEFT"); pf.bannerBtn:SetSize(width - 8, COMP_Y - 4)
  local glow = pf.bannerBtn:CreateTexture(nil, "HIGHLIGHT")
  glow:SetAllPoints(); glow:SetColorTexture(1, 0.9, 0.6, 0.12)
  pf.bannerBtn:SetScript("OnClick", function() ns.Sound("choose"); pf.editing = not pf.editing or nil; ns.Window:Refresh() end)
  UI.Tooltip(pf.bannerBtn, L.BANNER_EDIT_TIP)
  -- (No number tiles since U190, the owner, 14 Nov 2026: the count is in the line under the name (U201), the chapter in
  -- the header's chip, the clears on the Dungeons page.)
  pf.comp = {}
  for i, role in ipairs({ "Tank", "Healer", "DPS" }) do
    local f = CreateFrame("Frame", nil, left)
    f:SetSize((width - 16) / 3, 30)
    f:SetPoint("TOPLEFT", (i - 1) * ((width - 16) / 3 + 8), -COMP_Y)
    local icon = UI.RoleIcon(f, 22)
    icon:SetPoint("LEFT")
    UI.SetRole(icon, role)
    f.n = UI.Text(f, 16, "ink", "title")
    f.n:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    f.label = UI.Text(f, 12, "ink2")
    f.label:SetPoint("LEFT", f.n, "RIGHT", 6, 0)
    f.one, f.many = ({ L.COMP_TANK, L.COMP_HEALER, L.ROLE_DPS })[i], ({ L.COMP_TANKS, L.COMP_HEALERS, L.ROLE_DPS })[i]
    f.role = role
    -- A missing tank or healer: the count in red, and what to do in the tooltip (0 Healers said nothing more).
    f.missingText = ({ L.COMP_NO_TANK, L.COMP_NO_HEALER })[i]
    -- (Drawn short, without the word: "2 Healers" in the tooltip.)
    f:SetScript("OnEnter", function()
      local text = f.missing and f.missingText or (f.short and (f.n:GetText() .. " " .. f.label:GetText()))
      if not text then return end
      GameTooltip:SetOwner(f, "ANCHOR_TOP")
      GameTooltip:SetText(text, 1, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pf.comp[i] = f
  end
  -- The Fallen apart from the roles (SPEC §9): they no longer play one. A skull and how many, after DPS, when
  -- someone has fallen (the four columns are placed by refreshList).
  local fl = CreateFrame("Frame", nil, left)
  fl:SetSize((width - 24) / 4, 30)
  fl.icon = UI.Round(fl, "ARTWORK", 22)
  fl.icon:SetPoint("LEFT")
  UI.SetIcon(fl.icon, ns.ICONS.hist_fallen)
  fl.n = UI.Text(fl, 16, Hr.FALLEN, "title")
  fl.n:SetPoint("LEFT", fl.icon, "RIGHT", 6, 0)
  fl.label = UI.Text(fl, 12, "ink2")
  fl.label:SetPoint("LEFT", fl.n, "RIGHT", 6, 0)
  fl.label:SetText(L.COMP_FALLEN)
  fl:EnableMouse(true)
  UI.Tooltip(fl, L.COMP_FALLEN_TIP)
  pf.compFallen = fl
  -- Friends of the fellowship apart too (SPEC §1.1): they play no counted role. Their mark and how many, in teal,
  -- before the Fallen.
  local fr = CreateFrame("Frame", nil, left)
  fr:SetSize((width - 24) / 4, 30)
  fr.icon = UI.Round(fr, "ARTWORK", 22)
  fr.icon:SetPoint("LEFT")
  UI.SetIcon(fr.icon, ns.ICONS.bn_friend)
  fr.n = UI.Text(fr, 16, Hr.FRIEND, "title")
  fr.n:SetPoint("LEFT", fr.icon, "RIGHT", 6, 0)
  fr.label = UI.Text(fr, 12, "ink2")
  fr.label:SetPoint("LEFT", fr.n, "RIGHT", 6, 0)
  fr:EnableMouse(true)
  UI.Tooltip(fr, L.COMP_FRIEND_TIP)
  pf.compFriend = fr
  local div = UI.Divider(left)
  div:SetPoint("TOPLEFT", 0, -(COMP_Y + 32)); div:SetPoint("TOPRIGHT", 0, -(COMP_Y + 32))
  pf.tourney = UI.WrapText(left, 12, "ink2", width)
  -- (The level track left this page on 10 Nov 2026, U168: its home is the Chapter page, and each card has its level.)
  pf.leave = UI.TextButton(left, L.LEAVE, function()
    local f = F:Current()
    if f then ns.Window:Confirm(F:LeaveQuestion(f), L.LEAVE_SHORT, function() F:Leave() end) end
  end, "plain", 13)
  pf.leave:SetPoint("BOTTOMLEFT", 0, 0)
  -- The group photo on the whole screen (UI/Photo.lua).
  pf.photo = UI.TextButton(left, L.GROUP_PHOTO, function() ns.Photo:Open() end, "primary", 13)
  pf.photo:SetPoint("BOTTOMRIGHT", 0, 0)
  UI.Tooltip(pf.photo, L.GROUP_PHOTO_TIP)
  -- Every Adventurer's card under the roles, above Leave and Group photo (U196); placed by refreshList. A short list
  -- ends in a sketch (the check of 29 Nov 2026, shot 118: the left half bare under three cards).
  pf.lscroll = UI.Scroll(left)
  -- Each card a row: "1 more below", never one silently missing; between Leave and Group photo, so it takes no card's
  -- room.
  pf.lscroll.countMore = true
  pf.lscroll.more.outside = true
  pf.lscroll.more:ClearAllPoints(); pf.lscroll.more:SetPoint("CENTER", left, "BOTTOM", 0, 14)
  pf.lscroll.more:SetWidth(120)
  pf.lArt = UI.PageArt(pf.lscroll, "Join")

  -- Right page: Invite Adventurers, then the Friends of the fellowship and the Fallen.
  pf.scroll = UI.Scroll(pf.right)
  pf.scroll:SetAllPoints()
  pf.art = UI.PageArt(pf.scroll, "Companions")
  pf.listR = pf.scroll
  -- One pool for both pages: each card goes to the page it is placed on (refreshList). A click inspects.
  pf.cards = UI.Pool(function()
    return ns.AdventurerCard(pf.lscroll.child, { menu = function(c) return memberMenu(c.who) end,
      click = function(c) pf.sel = c.who; ns.Window:Refresh() end })
  end)
  -- Invite an Adventurer, for everyone (27 Oct 2026: Adventurers invite; only here since U197, the owner, 14 Nov 2026).
  -- On top of the right page: the name box with friends and guild members as you type, Send invite, the open invites.
  local R = pf.scroll.child
  -- Your addon is older than another Adventurer's: a line at the very top until you update (28 Oct 2026).
  pf.oldNote = UI.Card(R, OLD)
  pf.oldNote:SetWidth(width - 8)
  pf.oldNote.text = UI.WrapText(pf.oldNote, 12, "ink", width - 32)
  pf.oldNote.text:SetPoint("TOPLEFT", 12, -9)
  -- Open at first (U196, the owner, 14 Nov 2026; U108 had it folded): a click on the heading folds the name box, and
  -- that is kept for the character; open invites show either way.
  pf.invHead = UI.FoldHeader(R, width - 8, function()
    ns.char.heroesOpen = ns.char.heroesOpen or {}
    ns.char.heroesOpen.inviteShut = pf.invite:IsShown() or nil
    ns.Window:Refresh()
  end)
  pf.invHead:SetText(L.INVITE_HEROES)
  UI.InviteBox(pf, R, width - 118, width - 8)
  -- Invite your group (U283, SPEC §4.9): in a party or raid, everyone in it not in the fellowship yet, in one click.
  pf.groupBtn = UI.TextButton(R, "", function() if ns.Fellowship:InviteGroup() > 0 then ns.Window:Refresh() end end, "plain", 12)
  UI.Tooltip(pf.groupBtn, L.INVITE_GROUP_TIP)
  pf.invRows = UI.Pool(function()
    local r = CreateFrame("Frame", nil, R)
    r:SetSize(width - 8, 28)
    r.name = UI.Text(r, 13, "ink")
    r.name:SetPoint("LEFT")
    r.cancel = UI.TextButton(r, L.CANCEL, function() F:CancelInvite(r.who) end, "plain", 12)
    r.cancel:SetPoint("RIGHT")
    -- Wraps before Cancel (the time left of an offline invite ran under it; the check of 4 Nov 2026, 20:33).
    r.wait = UI.Text(r, 12, "ink2")
    -- (Its width set in refresh, as on Manage: two lines were read as one; the check of 8 Nov 2026.)
    r.wait:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
    r.wait:SetWordWrap(true); r.wait:SetJustifyH("LEFT")
    -- The time an offline invite still waits, as a thin bar that empties over its day (U57; from Manage, U197).
    r.left = UI.Bar(r, 4)
    r.left:SetPoint("BOTTOMLEFT", 0, 2)
    -- "Offline · 23 hours left" on the row; that it reaches them at login in its tooltip (U204, the owner, 14 Nov 2026).
    r:EnableMouse(true)
    UI.Tooltip(r, function() return r.offline and L.INVITE_OFFLINE:format(ns.Short(r.who)) end)
    return r
  end)
  -- The Friends of the fellowship and the Fallen under headings of their own: open at first while there are a few, closed
  -- above that (U199, the owner, 14 Nov 2026: closed at first, U108, hid a single Fallen's memorial; U108 came from a
  -- fellowship with many Friends scrolling a long way). A click opens or folds it, kept for the character.
  pf.folds = {}
  for g, x in ipairs({ { "friends", L.FOLD_FRIENDS }, { "fallen", L.FOLD_FALLEN } }) do
    local id = x[1]
    pf.folds[g] = UI.FoldHeader(R, width - 8, function()
      ns.char.heroesOpen = ns.char.heroesOpen or {}
      ns.char.heroesOpen[id] = not pf.folds[g].open
      ns.Window:Refresh()
    end)
    pf.folds[g].id, pf.folds[g].label = id, x[2]
  end

  -- The banner's own page, the Leader's (U202; Manage's right page until then): the name, the banner colour and every
  -- emblem (as in Create a Fellowship), each change on the banner at once; Done shows the invites again.
  local E = CreateFrame("Frame", nil, pf.right)
  E:SetAllPoints()
  pf.edit = E
  local w = width - 8
  pf.fHead = UI.SectionHeader(E, w)
  pf.fHead:SetText(L.BANNER_FELLOWSHIP)
  pf.fHead:SetHelp("") -- the "?" made now, not during combat
  pf.fHead:SetPoint("TOPLEFT")
  local function label(text, at)
    local t = UI.Text(E, 13, "ink2")
    t:SetPoint("TOPLEFT", 0, -at)
    t:SetText(text)
    return t
  end
  local y = 35
  label(L.NAME, y)
  pf.rename = UI.EditBox(E, w - 80, 48, "", function(t) F:Rename(t) end)
  pf.rename:SetPoint("TOPLEFT", 0, -(y + 18))
  pf.save = UI.TextButton(E, L.SAVE, function() F:Rename(pf.rename:GetText()) end, "plain", 13)
  pf.save:SetPoint("TOPRIGHT", 0, -(y + 17))
  pf.colourLabel = label(L.BANNER_COLOUR, y + 58) -- (Create's word for the swatches: "Banner" here until 26 Nov 2026)
  pf.swatches = UI.Swatches(E, function() local f = F:Current(); return f and f.color end,
    function(v) local f = F:Current(); if f then F:SetBanner(v, f.emblem) end end)
  pf.swatches:SetPoint("TOPLEFT", 0, -(y + 76))
  label(L.EMBLEM, y + 118)
  pf.emblemGrid = UI.EmblemGrid(E, w - 10, function(n)
    local f = F:Current()
    if f then ns.Sound("choose"); F:SetBanner(f.color, n) end
  end)
  pf.emblemGrid:SetPoint("TOPLEFT", 0, -(y + 138)); pf.emblemGrid:SetPoint("BOTTOMRIGHT", -8, 38)
  pf.editDone = UI.TextButton(E, L.BANNER_DONE, function() pf.editing = nil; ns.Window:Refresh() end, "primary", 13)
  pf.editDone:SetPoint("BOTTOMRIGHT", -8, 0)
end

local function tourneyLine(f)
  local state, guild = F:TournamentState(f)
  if state == "off" then return nil end -- (U190: nothing while it is off)
  if state == "on" then return L.TOURNEY_ON:format(guild or "") end
  return state == "paused-gm" and L.TOURNEY_PAUSED_GM or L.TOURNEY_PAUSED_GUILD
end

-- "4 Adventurers and 1 Friend": the Friends of the fellowship counted apart (SPEC §1.1).
local function countLine(ctx)
  local n, fr = ctx.heroes or 0, ctx.friends or 0
  local s = n == 1 and L.HEROES_1 or L.HEROES_N:format(n)
  if fr == 1 then return L.AND_FRIEND:format(s) end
  return fr > 1 and L.AND_FRIENDS:format(s, fr) or s
end

local function refreshList(pf, ctx, width)
  local f = ctx.f
  -- The head on the printed art: light and outlined (W.HeadOnArt); in ink on the flat sheet.
  local W, art = ns.Window, not ns.Window:IsFlat()
  W.HeadOnArt(pf.fname, art, "titleGold", "ink")
  W.HeadOnArt(pf.fline, art, "white", "ink2")
  for _, c in ipairs({ pf.compFriend, pf.compFallen }) do W.HeadOnArt(c.label, art, "white", "ink2") end
  W.HeadOnArt(pf.compFriend.n, art, "white", Hr.FRIEND) -- (its teal and the violet are too dark to outline: the icon tells)
  W.HeadOnArt(pf.compFallen.n, art, "white", Hr.FALLEN)
  pf.crest:Set(f.color, f.emblem)
  pf.fname:SetText(f.name)
  -- The count beside the banner and the roles it adds up (U201, the owner, 14 Nov 2026: it was the right page's title,
  -- over the invite and away from the cards).
  pf.fline:SetText(L.FELLOWSHIP_LINE:format(countLine(ctx), f.faction or "", ns.Short(f.leader)))
  -- (Too long to end with the cards: without the faction, which every Adventurer shares.)
  if pf.fline:GetUnboundedStringWidth() > width - 8 then
    pf.fline:SetText(L.FELLOWSHIP_LINE_SHORT:format(countLine(ctx), ns.Short(f.leader)))
  end
  -- The Leader's banner page (U202): its fields from the fellowship as it is now.
  pf.bannerBtn:SetShown(pf.canBanner)
  if pf.editing then
    pf.fHead:SetHelp(L.BANNER_HELP .. "\n\n" .. takeoverText(f))
    if not pf.rename.edit:HasFocus() then pf.rename:SetText(f.name) end
    pf.swatches:Refresh()
    pf.emblemGrid:Refresh(f.color, f.emblem)
  end
  -- The roles of the Adventurers who play on; the Friends of the fellowship (SPEC §1.1) and the Fallen (SPEC §9)
  -- counted apart, each in a column after DPS when there are any.
  local counts, fallenN, friendN, living = { Tank = 0, Healer = 0, DPS = 0 }, 0, 0, 0
  for name, m in pairs(f.members) do
    if isFallen(f, name) then fallenN = fallenN + 1
    elseif m.friend then friendN = friendN + 1
    else counts[m.role] = (counts[m.role] or 0) + 1; living = living + 1 end
  end
  -- With both after DPS (five columns), the roles drop their words (kept in their tooltips) to make room.
  local extra = (friendN > 0 and 1 or 0) + (fallenN > 0 and 1 or 0)
  local short = extra == 2
  local roleW = short and 52 or (width - 8 * (2 + extra)) / (3 + extra)
  local extraW = extra > 0 and (width - 3 * (roleW + 8) - 8 * (extra - 1)) / extra or 0
  pf.compShort = short
  for i, c in ipairs(pf.comp) do
    c:ClearAllPoints(); c:SetPoint("TOPLEFT", (i - 1) * (roleW + 8), -COMP_Y); c:SetWidth(roleW)
    c.n:SetText(counts[c.role])
    c.label:SetText(counts[c.role] == 1 and c.one or c.many) -- "1 Tank", not "1 Tanks" (seen in the UI tour)
    c.label:SetShown(not short)
    c.short = short
    c.missing = c.missingText ~= nil and counts[c.role] == 0 and living >= 3
    W.HeadOnArt(c.n, art, c.missing and "FF6A50" or "white", c.missing and "B0321E" or "ink")
    W.HeadOnArt(c.label, art, "white", "ink2")
    c:EnableMouse(c.missing or short)
  end
  local x = 3 * (roleW + 8)
  for _, it in ipairs({ { pf.compFriend, friendN }, { pf.compFallen, fallenN } }) do
    local fr, n = it[1], it[2]
    fr:SetShown(n > 0)
    if n > 0 then
      fr:ClearAllPoints(); fr:SetPoint("TOPLEFT", x, -COMP_Y); fr:SetWidth(extraW)
      fr.n:SetText(n)
      x = x + extraW + 8
    end
  end
  pf.compFriend.label:SetText(friendN == 1 and L.COMP_FRIEND or L.COMP_FRIENDS)
  -- (Recent history left this page in the rebuild: Since last time and the Chronicle hold it, SPEC §4.8.)
  local line = tourneyLine(f)
  pf.tourney:SetShown(line ~= nil)
  pf.tourney:SetText(line or "")
  pf.tourney:ClearAllPoints(); pf.tourney:SetPoint("TOPLEFT", 0, -CARDS_Y)
  local top = line and CARDS_Y + pf.tourney:GetStringHeight() + 10 or CARDS_Y
  pf.lscroll:ClearAllPoints(); pf.lscroll:SetPoint("TOPLEFT", 0, -top); pf.lscroll:SetPoint("BOTTOMRIGHT", 0, LIST_FOOT)
  -- The leader too: leaving hands the fellowship over. Not while watching an alt's fellowship (Fellowship/Watch.lua).
  pf.leave:SetShown(not ctx.watching)
  pf.photo:SetShown(not ctx.watching)

  -- Cards, highest level first (as in the mockup); Friends of the fellowship after those who count, the Fallen last.
  local names = F:Members(f)
  local function group(name) return isFallen(f, name) and 2 or (F:IsFriend(f, name) and 1 or 0) end
  table.sort(names, function(a, b)
    local ga, gb = group(a), group(b)
    if ga ~= gb then return ga < gb end
    local la, lb = Hr:Level(f, a), Hr:Level(f, b)
    if la ~= lb then return la > lb end
    return a < b
  end)
  local stack = UI.Stack(pf.scroll.child)
  -- Your own addon out of date (not while following another character: that one's version is not news).
  local mine, newest, by = Hr:OldVersion(f, ctx.me)
  pf.oldNote:SetShown(mine ~= nil and not ctx.watching)
  if pf.oldNote:IsShown() then
    pf.oldNote.text:SetText(L.OLD_YOURS:format(mine, ns.Short(by), newest))
    pf.oldNote:SetHeight(pf.oldNote.text:GetStringHeight() + 18)
    stack:Place(pf.oldNote, pf.oldNote:GetHeight(), 10)
  end
  -- Invite an Adventurer, on top (28 Oct 2026; it was under the cards). Not while following another character's
  -- fellowship; the walkthrough's veil keeps the sample's box from being used.
  local canInvite = not ctx.watching and P.Can(f, ctx.me, "invite")
  local opened = ns.char and ns.char.heroesOpen or {}
  local boxOpen = canInvite and not opened.inviteShut
  pf.invHead:SetShown(canInvite)
  for _, w in ipairs({ pf.invite, pf.send, pf.asFriend, pf.share }) do w:SetShown(boxOpen) end
  local nGroup = boxOpen and #F:GroupInvitees(f) or 0
  pf.groupBtn:SetShown(nGroup > 0)
  if not boxOpen then pf.suggest:Hide() end
  local nInv = 0
  if canInvite then
    pf.invHead:SetOpen(boxOpen)
    stack:Place(pf.invHead, 29, 6)
    if boxOpen then
      local iy = stack.y
      stack:Place(pf.invite, 28, 4)
      pf.send:ClearAllPoints(); pf.send:SetPoint("TOPRIGHT", pf.scroll.child, "TOPRIGHT", -8, -iy + 3)
      if nGroup > 0 then
        pf.groupBtn:SetLabel(L.INVITE_GROUP:format(nGroup))
        stack:Place(pf.groupBtn, pf.groupBtn:GetHeight(), 4)
      end
      pf.asFriend:Refresh()
      stack:Place(pf.asFriend, 24, 2)
      stack:Place(pf.share, pf.share:GetHeight(), 6)
    end
    local open = {}
    for name in pairs(f.invites) do open[#open + 1] = name end
    table.sort(open)
    for i, name in ipairs(open) do
      local r = pf.invRows:Get(i)
      if not r then break end
      nInv = i
      r.who = name
      r.name:SetText(ns.Short(name) .. (f.inviteFriend and f.inviteFriend[name] and L.INV_AS_FRIEND or ""))
      local st = ns.Sync:InviteStatus(name)
      r.offline = st == "offline"
      r.wait:SetText(st == "received" and L.INV_RECEIVED or (st == "offline" and ns.Sync:OfflineText(f, name))
        or (st == "sending" and L.INV_SENDING or L.WAITING_ANSWER))
      r.wait:SetTextColor(Theme:RGBA(st == "received" and "3E7A3A" or "ink2"))
      r.cancel:SetShown(P.Can(f, ctx.me, "uninvite", name))
      r:SetWidth(width - 8)
      r.wait:SetWidth(math.max(60, width - 8 - r.name:GetStringWidth() - 6 - (r.cancel:IsShown() and r.cancel:GetWidth() + 8 or 0)))
      local left = st == "offline" and ns.Sync:InviteLeft(f, name)
      r.left:SetShown(left ~= nil and left ~= false)
      if left then
        r.left:SetColor(left < 3 * 3600 and "B0321E" or "B8742A")
        r.left:Set(width - 8 - (r.cancel:IsShown() and (r.cancel:GetWidth() + 8) or 0), left / ns.Sync.EXPIRE)
      end
      local h = math.max(28, math.ceil(r.wait:GetStringHeight() or 0) + 10) + (left and 6 or 0)
      r:SetHeight(h)
      stack:Place(r, h, 2)
    end
    stack:Skip(10)
  end
  pf.invRows:HideFrom(nInv + 1)
  -- The cards: the Adventurers on the left page, the Friends of the fellowship and the Fallen on the right, each under
  -- its folding heading.
  local shown = 0
  local function place(name, into)
    local c = pf.cards:Get(shown + 1)
    if not c then return end
    shown = shown + 1
    if c:GetParent() ~= into.parent then
      c:SetParent(into.parent)
      c.fallenMark:SetFrameLevel(c:GetFrameLevel() + 8); c.ringMark:SetFrameLevel(c:GetFrameLevel() + 8)
    end
    into:Place(c, c:Fill(f, name, ctx, width - 8), CARD_GAP)
  end
  local groups = { [0] = {}, {}, {} }
  for _, name in ipairs(names) do local g = groups[group(name)]; g[#g + 1] = name end
  local ls = UI.Stack(pf.lscroll.child)
  for _, name in ipairs(groups[0]) do place(name, ls) end
  pf.lscroll:SetContentHeight(math.max(0, ls.y - CARD_GAP)) -- (no gap after the last: five cards fit a window's page)
  pf.lArt:Fit(ls.y)
  for g = 1, 2 do
    local h, list = pf.folds[g], groups[g]
    h:SetShown(#list > 0)
    if #list > 0 then
      h:SetText(h.label:format(#list))
      local open = opened[h.id]
      if open == nil then open = #list <= FEW end
      h:SetOpen(open)
      stack:Skip(4)
      stack:Place(h, 29, 6)
      if open then for _, name in ipairs(list) do place(name, stack) end end
    end
  end
  pf.cards:HideFrom(shown + 1)
  pf.scroll:SetContentHeight(stack.y + 4)
  pf.art:Fit(stack.y) -- the road ahead under what the right page holds
end

---------------------------------------------------------------------------
-- Inspect
---------------------------------------------------------------------------
-- An Adventurer's gear on the right page, as the game's character window lays it out (the owner after the check of 26
-- Nov 2026: "I also don't see any way of going into the adventurer and see it's gear etc?"). The left page: who they
-- are (their model when near, else their crest card) and the rest (XP, Whisper and Invite to group, This chapter,
-- roles, away). A Fallen's page keeps its memorial on the left and their journey on the right (SPEC §9).
local STAGE_TOP, NEAR_H, FAR_H = 54, 220, 104 -- where the stage starts; its height with the model, and with the crest card
local MODEL_ASPECT = 0.72 -- the 3D model's box, wide to high: the game's own character sheet's (231 x 320)
-- (40 apart: the weapons' names ran onto the right page's printed foot, the check of 29 Nov 2026, shot 106.)
local SLOT, GAP, SLOTS_TOP = 38, 40, 80 -- the gear's slots: size, rows apart, where the columns start
local AS_OF_H = 18 -- the line "Gear as of ..." under the item level, the slots that much lower
local LEFT_N, RIGHT_N, WEAPON_GAP, WEAPON_W = 6, 8, 150, 140 -- head to wrist, hands to trinkets, then the weapons

-- Show gear (each card's ⋯ and the Social window's menu): their inspect page in the book, of your own fellowship (the
-- Social window lists it while the book follows another character's).
function ns.ShowGear(who)
  local W = ns.Window
  W:WhenBuilt(function()
    ns.Watch:Leave()
    W:Open("heroes")
    local pf = W.pageFrames.heroes
    if pf then pf.sel, pf.editing = who, nil; W:Refresh() end
  end)
end

local function buildInspect(pf, width)
  -- Left page: who they are, and the rest under it.
  local left = CreateFrame("Frame", nil, pf.left)
  left:SetAllPoints()
  pf.insL = left
  pf.iRole = UI.RoleIcon(left, 22)
  pf.iRole:SetPoint("TOPLEFT", 0, -4)
  -- The page's heading in its darkest ink (the check of 26 Nov 2026, #47, #77: a class's ink at this size was the
  -- faintest text on the page); the class is in the line under it.
  pf.iName = UI.Text(left, 20, "ink", "title")
  pf.iName:SetPoint("TOPLEFT", 30, 0)
  -- The presence once: its mark by the name, what it means on pointing at it (the line under the name said "online"
  -- again: the check of 29 Nov 2026, shot 254).
  pf.iPresence = UI.Presence(left, 10)
  pf.iPresence:SetPoint("LEFT", pf.iName, "RIGHT", 8, 0)
  pf.iPresence:EnableMouse(true)
  UI.Tooltip(pf.iPresence, function() return pf.iPresenceTip end)
  -- The rank beside the name and its presence, in words that read: "Leader" in ink, a Friend of the fellowship in its
  -- teal (both stood far right and faint, the check of 29 Nov 2026, shots 107, 111).
  pf.iRank = UI.Text(left, 13, "ink2", "body")
  pf.iRank:SetPoint("LEFT", pf.iPresence, "RIGHT", 10, 0)
  pf.iRankPlate = UI.Plate(pf.iRank, Hr.FRIEND)
  pf.iLine = UI.Text(left, 12, "ink2")
  pf.iLine:SetPoint("TOPLEFT", 30, -26)
  pf.iLine:SetWidth(width - 30)
  -- The stage (redone 27 Oct 2026: a flat beige box did not look like the game): one dark stage in the book's gold and
  -- leather frame, the race's dressing-room picture behind the Companion in 3D (UI/Models.lua; drag to turn). As high
  -- as what it holds (placed by refreshInspect).
  pf.stage = CreateFrame("Frame", nil, left)
  pf.stage.back = pf.stage:CreateTexture(nil, "BACKGROUND", nil, -2)
  pf.stage.back:SetAllPoints(); pf.stage.back:SetColorTexture(0.06, 0.045, 0.03, 1)
  pf.stage.race = pf.stage:CreateTexture(nil, "BACKGROUND", nil, -1)
  pf.stage.race:SetAllPoints()
  -- A soft dark edge, so the frame stands out from the picture.
  for _, side in ipairs({ { "LEFT", "HORIZONTAL", 0.85, 0 }, { "RIGHT", "HORIZONTAL", 0, 0.85 } }) do
    local v = pf.stage:CreateTexture(nil, "BACKGROUND", nil, 1)
    v:SetPoint("TOP"); v:SetPoint("BOTTOM"); v:SetPoint(side[1]); v:SetWidth(90)
    UI.SetGradient(v, side[2], { 0, 0, 0, side[3] }, { 0, 0, 0, side[4] })
  end
  local floor = pf.stage:CreateTexture(nil, "BACKGROUND", nil, 1)
  floor:SetPoint("BOTTOMLEFT"); floor:SetPoint("BOTTOMRIGHT"); floor:SetHeight(90)
  UI.SetGradient(floor, "VERTICAL", { 0, 0, 0, 0.9 }, { 0, 0, 0, 0 })
  -- The thin gold line of every picture in a page (the style guide's edges, 28 Nov 2026 evening: the jewelled window
  -- frame round it was the one ornate frame inside a page), over the model's edges.
  pf.stage.edge = UI.Box(pf.stage, UI.PIC_INSET, nil, nil, "gold", 0.85)
  pf.stage.edge:SetAllPoints()
  pf.stage.edge:SetFrameLevel(pf.stage:GetFrameLevel() + 4)
  -- The model in a box shaped as the game's own character sheet's (MODEL_ASPECT wide to 1 high), in the stage's middle:
  -- the game's camera fits the whole character to such a box, head to feet. Across the wide stage it showed the chest
  -- and cut the head and feet (the owner after the check of 28 Nov 2026 19:09, shot 107: "Very hard to see you
  -- character in 3d when the whole character is not visible").
  pf.modelBox = CreateFrame("Frame", nil, pf.stage)
  pf.modelBox:SetPoint("TOP", 0, -12); pf.modelBox:SetPoint("BOTTOM", 0, 12)
  pf.modelBox:SetWidth(math.floor((NEAR_H - 24) * MODEL_ASPECT))
  pf.modelBox:SetFrameLevel(pf.stage:GetFrameLevel() + 1)
  -- U3 (the checks of 29 Oct and 1 Nov 2026): someone not near cannot be drawn (the shared looks probe, 31 Oct 2026),
  -- so in place of the model their class crest and when they were last near (their class and role are in the line
  -- over the stage, their gear on the right page: the check of 26 Nov 2026, #127).
  local card = CreateFrame("Frame", nil, pf.stage)
  card:SetAllPoints()
  card:SetFrameLevel(pf.stage:GetFrameLevel() + 3)
  card.crest = UI.ClassCrest(card, 72)
  card.crest:SetPoint("LEFT", 18, 0)
  card.note = UI.WrapText(card, 12, "chipText", width - 12 - 18 - 72 - 16 - 18)
  card.note:SetPoint("LEFT", card.crest, "RIGHT", 16, 0)
  card:Hide()
  pf.card = card
  -- A Fallen Adventurer (SPEC §9): a memorial in place of the model, over the picture greyed and dimmed, the whole
  -- page down. Their class crest greyed with the skull on its rim, "In memory of", where and when they fell.
  local PAD = 12
  local mem = CreateFrame("Frame", nil, pf.stage)
  mem:SetAllPoints()
  mem:SetFrameLevel(pf.stage:GetFrameLevel() + 2)
  -- (Smaller and higher since U41, to leave room for the stone and its candles at the foot.)
  mem.crest = UI.ClassCrest(mem, 100)
  mem.crest:SetPoint("TOP", 0, -MEM_CREST_Y)
  mem.mark = CreateFrame("Frame", nil, mem)
  mem.mark:SetSize(36, 36)
  mem.mark:SetPoint("CENTER", mem.crest, "BOTTOMRIGHT", -16, 16)
  mem.mark:SetFrameLevel(mem:GetFrameLevel() + 4)
  local ring = UI.Round(mem.mark, "ARTWORK", 36)
  ring:SetPoint("CENTER"); Theme:Fill(ring, Hr.FALLEN, 1)
  mem.skull = UI.Round(mem.mark, "OVERLAY", 30)
  mem.skull:SetPoint("CENTER")
  UI.SetIcon(mem.skull, ns.ICONS.hist_fallen)
  local inner = width - 2 * (PAD + 24)
  mem.title = UI.Text(mem, 22, "goldText", "title", "CENTER")
  mem.title:SetPoint("TOP", mem.crest, "BOTTOM", 0, -20)
  mem.title:SetWidth(inner)
  mem.line = UI.WrapText(mem, 13, "chipText", inner)
  mem.line:SetJustifyH("CENTER")
  mem.line:SetPoint("TOP", mem.title, "BOTTOM", 0, -12)
  mem.honour = UI.Text(mem, 12, "B9A6CF", "body", "CENTER") -- the Fallen's violet, light enough for the dark stage
  mem.honour:SetPoint("TOP", mem.line, "BOTTOM", 0, -12)
  mem.honour:SetText(L.T_FALLEN_HONOURED)
  -- U41 (the check of 1 Nov 2026): Guild Together's memorial stone with its candle (U48), who lit a candle for them,
  -- and Light a candle (each Adventurer once).
  mem.light = UI.TextButton(mem, L.CANDLE_LIGHT, function() if pf.sel then ns.Challenges:LightCandle(pf.sel) end end, "primary", 12)
  mem.light:SetPoint("BOTTOM", 0, 16)
  mem.lit = UI.WrapText(mem, 12, "chipText", inner)
  mem.lit:SetJustifyH("CENTER")
  mem.stone = mem:CreateTexture(nil, "ARTWORK")
  mem.stone:SetSize(88, 88)
  mem.stone:SetPoint("BOTTOM", mem.lit, "TOP", 0, 4)
  mem.stone:SetShown(ns.SetProp(mem.stone, "stone"))
  mem:Hide()
  pf.memorial = mem

  -- Under the stage: XP, Whisper and Invite to group, where they stand, this chapter, roles, away, play another
  -- character. (A Fallen's journey: on the right page, refreshInspect.)
  pf.iscroll = UI.Scroll(left)
  -- A Fallen's short journey on the right page ends in a sketch (the check of 29 Nov 2026, shot 119).
  pf.iArt = UI.PageArt(pf.iscroll, "Companions")
  local R = pf.iscroll.child
  pf.iBar = xpBar(R, 12, true)
  pf.iXp = UI.Text(R, 12, "ink2")
  -- Another Hero: Whisper and Invite to group (SPEC §6).
  pf.whisper = UI.TextButton(R, L.WHISPER, function() if pf.sel then ns.Together:Whisper(pf.sel) end end, "plain", 12)
  pf.inviteBtn = UI.TextButton(R, L.INVITE_TO_GROUP, function() if pf.sel then ns.Together:Invite({ pf.sel }) end end, "plain", 12)
  -- (No number tiles since U205, the owner, 14 Nov 2026: the level and presence are in the line on the left, the
  -- chapter's levels in the header. What only the Status tile said is a line: where they stand, or away by the Leader.)
  pf.iStand = UI.Text(R, 12, "ink2")
  pf.chHead = UI.Text(R, 17, "ink", "title")
  pf.chHead:SetText(L.THIS_CHAPTER)
  pf.dungeons = UI.Pool(function()
    local d = CreateFrame("Frame", nil, R)
    d:SetSize(width - 8, 22)
    d.done = UI.Check(d, 16)
    d.done:SetPoint("LEFT")
    d.wait = d:CreateTexture(nil, "ARTWORK")
    -- Not cleared yet: the yellow dot used for open dungeons and bosses (the ready-check "?" read like a quest).
    d.wait:SetSize(12, 12); d.wait:SetPoint("LEFT", 2, 0)
    d.wait:SetTexture(ns.MARKS.open)
    d.name = UI.Text(d, 13, "ink")
    d.name:SetPoint("LEFT", 22, 0)
    d.note = UI.Text(d, 12, "ink2", "body", "RIGHT")
    d.note:SetPoint("RIGHT")
    return d
  end)
  -- A Fallen Adventurer's journey (SPEC §9), in place of this chapter: when they joined and fell, the dungeons they
  -- cleared and the firsts they earned (named under the row).
  pf.memHead = UI.Text(R, 17, "ink", "title")
  pf.memHead:SetText(L.MEMORIAL_HEAD)
  pf.memRows = {}
  for i, key in ipairs({ "MEMORIAL_JOINED", "MEMORIAL_FELL_ON", "MEMORIAL_DAYS", "MEMORIAL_CLEARED", "MEMORIAL_FIRSTS" }) do
    local r = CreateFrame("Frame", nil, R)
    r:SetSize(width - 8, 22)
    r.label = UI.Text(r, 13, "ink2")
    r.label:SetPoint("LEFT")
    r.label:SetText(L[key])
    r.value = UI.Text(r, 13, "ink", "body", "RIGHT")
    r.value:SetPoint("RIGHT")
    pf.memRows[i] = r
  end
  pf.memFirsts = UI.WrapText(R, 12, "ink", width - 8)
  pf.memNote = UI.WrapText(R, 12, "ink2", width - 8)
  pf.memNote:SetText(L.CHAL_BOOK_ANEW)
  pf.rolesDiv = UI.Divider(R)
  pf.roleLabel = UI.Text(R, 13, "ink")
  pf.roleLabel:SetText(L.ROLE)
  pf.roleChoice = UI.RoleChoice(R, ns.ROLE_CHOICES, function() local f = F:Current(); return f and pf.sel and f.members[pf.sel] and f.members[pf.sel].role end,
    function(v)
      local f = F:Current()
      local m = f and f.members[pf.sel]
      if m then F:SetRoles(pf.sel, v, m.second ~= v and m.second or "") end
    end)
  pf.secondLabel = UI.Text(R, 13, "ink")
  pf.secondLabel:SetText(L.SECOND_ROLE)
  -- One row of secondary roles per primary role (the primary one is left out, as in the mockup).
  pf.seconds = {}
  for _, primary in ipairs({ "Tank", "Healer", "DPS" }) do
    local opts = { { L.NONE, "" } }
    for _, r in ipairs(ns.ROLE_CHOICES) do if r[2] ~= primary then opts[#opts + 1] = r end end
    pf.seconds[primary] = UI.Choice(R, opts, function() local f = F:Current(); local m = f and f.members[pf.sel]; return m and (m.second or "") end,
      function(v) local f = F:Current(); local m = f and f.members[pf.sel]; if m then F:SetRoles(pf.sel, m.role, v) end end)
  end
  pf.awayDiv = UI.Divider(R)
  pf.awayText = UI.WrapText(R, 13, "ink", width - 120)
  pf.awayButton = UI.TextButton(R, L.IM_AWAY, function()
    local f = F:Current()
    if f and f.members[pf.sel] then F:SetAway(pf.sel, not f.members[pf.sel].away) end
  end, "plain", 13)
  -- Friend of the fellowship (SPEC §1.1): become one, or play on as an Adventurer (at or below the chapter's cap).
  pf.friendDiv = UI.Divider(R)
  pf.friendHead = UI.Text(R, 17, "ink", "title")
  pf.friendHead:SetText(L.FRIEND_HEAD)
  pf.friendText = UI.WrapText(R, 13, "ink", width - 8)
  pf.friendButton = UI.TextButton(R, L.FRIEND_BECOME, function()
    local f = F:Current()
    if not f then return end
    if F:IsFriend(f, ns.Me()) then F:SetFriend(false)
    else ns.Window:Confirm(L.FRIEND_ASK, L.FRIEND_BECOME, function() F:SetFriend(true) end) end
  end, "plain", 13)
  pf.altHead = UI.Text(R, 17, "ink", "title")
  pf.altHead:SetText(L.PLAY_ANOTHER)
  pf.altHelp = UI.WrapText(R, 12, "ink2", width - 8)

  -- Right page: back to the list, then their gear.
  local right = CreateFrame("Frame", nil, pf.right)
  right:SetAllPoints()
  pf.insR = right
  pf.back = UI.TextButton(right, L.ALL_HEROES, function() pf.sel = nil; ns.Window:Refresh() end, "link", 13)
  pf.back:SetPoint("TOPLEFT", 0, 0)
  local G = CreateFrame("Frame", nil, right)
  -- The slots hang from their own frame, lower by AS_OF_H while "Gear as of ..." stands under the item level.
  local grid = CreateFrame("Frame", nil, G)
  grid:SetPoint("TOPLEFT"); grid:SetPoint("TOPRIGHT"); grid:SetHeight(1)
  pf.gearGrid = grid
  G:SetAllPoints()
  pf.gearPage = G
  -- The average item level at the top, as the character window has it; its tooltip says what it is.
  local ilvlBox = UI.Card(G)
  ilvlBox:SetSize(84, 46)
  ilvlBox:SetPoint("TOP", 0, -26)
  ilvlBox:EnableMouse(true)
  UI.Tooltip(ilvlBox, function() return ilvlBox.tip or "" end)
  pf.ilvlBox = ilvlBox
  pf.iIlvl = UI.Text(ilvlBox, 20, "ink", "title", "CENTER")
  pf.iIlvl:SetPoint("TOP", 0, -6)
  local ilvlKey = UI.Text(ilvlBox, 9, "ink2", "body", "CENTER")
  ilvlKey:SetPoint("TOP", pf.iIlvl, "BOTTOM", 0, -2)
  ilvlKey:SetText(L.ITEM_LEVEL)
  -- No gear known: one line in its place (no "Item level –" over it: the check of 26 Nov 2026, #127).
  pf.gearNone = UI.WrapText(G, 13, "ink2", width - 40)
  pf.gearNone:SetJustifyH("CENTER")
  pf.gearNone:SetPoint("TOP", 0, -40)
  -- With no gear known the right page ends in a sketch, not bare (the check of 29 Nov 2026, shot 111).
  pf.gearArt = UI.PageArt(G, "Companions")
  -- The slots as in the game's character window: head to wrist down the left, hands to trinkets down the right, the
  -- weapons in a row under them. Each is the game's item button: the icon in a border of the item's quality (the game's
  -- own icon border), the empty ones with the slot's picture; beside it (under it for a weapon) the item's name in its
  -- quality colour and the slot with its item level.
  pf.gear = {}
  local textW = math.floor(width / 2) - SLOT - 16
  for n = 1, #Hr.SLOTS do
    local g = CreateFrame("Button", nil, G)
    g:SetSize(SLOT, SLOT)
    local col
    if n <= LEFT_N then
      col = 0; g:SetPoint("TOPLEFT", grid, "TOPLEFT", 0, -SLOTS_TOP - (n - 1) * GAP)
    elseif n <= LEFT_N + RIGHT_N then
      col = 1; g:SetPoint("TOPRIGHT", grid, "TOPRIGHT", 0, -SLOTS_TOP - (n - LEFT_N - 1) * GAP)
    else
      col = 2
      local k, of = n - LEFT_N - RIGHT_N, #Hr.SLOTS - LEFT_N - RIGHT_N
      g:SetPoint("TOP", grid, "TOPLEFT", width / 2 + (k - (of + 1) / 2) * WEAPON_GAP, -(SLOTS_TOP + RIGHT_N * GAP + 4))
    end
    g.icon = g:CreateTexture(nil, "ARTWORK")
    g.icon:SetAllPoints()
    -- The game's item border (Interface\Common\WhiteIconFrame), tinted by quality; a dark one when empty.
    g.frame = g:CreateTexture(nil, "OVERLAY")
    g.frame:SetAllPoints()
    g.frame:SetTexture("Interface\\Common\\WhiteIconFrame")
    g.hl = g:CreateTexture(nil, "HIGHLIGHT")
    g.hl:SetAllPoints(); g.hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square"); g.hl:SetBlendMode("ADD")
    -- (Two lines at most, so nothing is cut: the slot's line under it still fits the row.)
    g.name = UI.WrapText(G, 12, nil, col == 2 and WEAPON_W or textW)
    if g.name.SetMaxLines then g.name:SetMaxLines(2) end
    g.slot = UI.Text(G, 11, "ink2")
    if col == 0 then
      g.name:SetPoint("TOPLEFT", g, "TOPRIGHT", 8, -1)
      g.slot:SetPoint("TOPLEFT", g.name, "BOTTOMLEFT", 0, -2)
    elseif col == 1 then
      g.name:SetJustifyH("RIGHT"); g.slot:SetJustifyH("RIGHT")
      g.name:SetPoint("TOPRIGHT", g, "TOPLEFT", -8, -1)
      g.slot:SetPoint("TOPRIGHT", g.name, "BOTTOMRIGHT", 0, -2)
    else
      g.name:SetJustifyH("CENTER"); g.slot:SetJustifyH("CENTER")
      g.name:SetPoint("TOP", g, "BOTTOM", 0, -4)
      g.slot:SetPoint("TOP", g.name, "BOTTOM", 0, -2)
    end
    -- The item's tooltip like the game's own: your own items as on the character sheet (no comparison with
    -- themselves), another Hero's from the item link they sent (its level, enchant and bonuses), compared with what you
    -- wear only while Shift is held (it showed the "Equipped" copy at once). An item the game has not loaded yet is
    -- asked for, and its tooltip drawn again when it comes.
    local function tip()
      GameTooltip:SetOwner(g, col == 1 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
      if not g.id then GameTooltip:SetText(g.slot:GetText() or ""); GameTooltip:Show() return end
      if g.mine and GameTooltip.SetInventoryItem then GameTooltip:SetInventoryItem("player", Hr.SLOTS[n][2])
      elseif g.link and GameTooltip.SetHyperlink then
        if C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(g.id) == nil and C_Item.RequestLoadItemDataByID then
          C_Item.RequestLoadItemDataByID(g.id)
        end
        GameTooltip:SetHyperlink(g.link)
      elseif GameTooltip.SetItemByID then GameTooltip:SetItemByID(g.id)
      else GameTooltip:SetText(g.name:GetText()) end
      GameTooltip:Show()
      -- After Show: the game may add its comparison while showing an item.
      local compare = not g.mine and IsModifiedClick and IsModifiedClick("COMPAREITEMS")
      if compare and GameTooltip_ShowCompareItem then GameTooltip_ShowCompareItem(GameTooltip)
      elseif not compare and GameTooltip_HideShoppingTooltips then GameTooltip_HideShoppingTooltips(GameTooltip) end
    end
    g:SetScript("OnEnter", function()
      tip(); g:RegisterEvent("MODIFIER_STATE_CHANGED"); g:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    end)
    g:SetScript("OnLeave", function()
      g:UnregisterEvent("MODIFIER_STATE_CHANGED"); g:UnregisterEvent("GET_ITEM_INFO_RECEIVED"); GameTooltip:Hide()
    end)
    g:SetScript("OnEvent", function(_, event, id)
      if event == "GET_ITEM_INFO_RECEIVED" and id ~= g.id then return end
      if GameTooltip:IsOwned(g) then tip() end
    end)
    pf.gear[n] = g
  end
  -- Someone offline: their gear as of the last time they were online (CLAUDE.md: others' data is as fresh as that).
  -- Under the item level, never on the page's printed foot (the foot rule struck through it: the check of 29 Nov 2026,
  -- shot 106).
  pf.gearAsOf = UI.WrapText(G, 13, "ink2", width) -- (grey words at 13: the readability rule of the check of 29 Nov 2026)
  pf.gearAsOf:SetJustifyH("CENTER")
  pf.gearAsOf:SetPoint("TOP", 0, -78)
end

local function refreshInspect(pf, ctx, width)
  local f, name = ctx.f, pf.sel
  local m = f.members[name]
  -- Watching an alt's fellowship (Fellowship/Watch.lua): nobody there is "you" to act as, the page only reads.
  local mine = name == ctx.me and not ctx.watching
  local h = Hr:Get(f, name) or {}
  local light = Theme:Current().light
  -- A Fallen Adventurer (SPEC §9): their memorial, not their model, gear and chapter.
  local memorial = f.falls and ns.Challenges:Memorial(f, name) or nil
  local fallen = memorial ~= nil
  local level = memorial and memorial.e.lvl or Hr:Level(f, name)

  -- Left: who they are.
  UI.SetRole(pf.iRole, m.role)
  pf.iRole:SetAlpha(fallen and 0.5 or 1)
  pf.iName:SetText(ns.Short(name))
  local friendRank = name ~= f.leader and m.friend == true
  pf.iRank:SetText(name == f.leader and L.RANK_LEADER or (friendRank and L.RANK_FRIEND or ""))
  pf.iRank:SetTextColor(Theme:RGBA(friendRank and "white" or "ink2"))
  pf.iRankPlate:SetShown(friendRank)
  local online = Hr:Online(f, name)
  local kind, inGame = Hr:Presence(f, name) -- inGame: also online when only the game says so (Invite to group works)
  pf.iPresence:Set(kind)
  pf.iPresence:SetShown(not fallen)
  -- The addon version (not a development copy's "@project-version@"); an old one in the page's amber, which reads on
  -- parchment (the card's orange was the faintest text here: the check of 26 Nov 2026, #47).
  local old = Hr:OldVersion(f, name)
  local ver = old and ("|cff" .. Theme:HexFor(Theme.FIXED.amberText) .. L.INSPECT_VERSION_OLD:format(old) .. "|r")
    or (ns.ParseVersion(h.ver) and L.INSPECT_VERSION:format(h.ver)) or ""
  if fallen then pf.iLine:SetText(L.INSPECT_LINE:format(level, Hr:ClassName(f, name), L.STATUS_FALLEN))
  else pf.iLine:SetText(L.INSPECT_LINE_LIVE:format(level, Hr:ClassName(f, name)) .. ver) end
  local word, _, tip = Hr:PresenceText(f, name)
  pf.iPresenceTip = word .. ": " .. tip
  -- The stage: the Companion in 3D, else their class crest card; a Fallen's memorial the whole page down.
  local drawn = not fallen and ns.Models:Place(name, "body", pf.modelBox)
  local card = not fallen and not drawn
  pf.memorial:SetShown(fallen)
  pf.card:SetShown(card)
  pf.modelBox:SetShown(drawn)
  local st = pf.stage
  local stageH = fallen and math.max(FAR_H, (pf.left:GetHeight() or 0) - STAGE_TOP - 6) or (drawn and NEAR_H or FAR_H)
  st:ClearAllPoints()
  st:SetPoint("TOPLEFT", 6, -STAGE_TOP); st:SetPoint("TOPRIGHT", -6, -STAGE_TOP)
  if fallen then st:SetPoint("BOTTOM", 0, 6) else st:SetHeight(stageH) end
  -- The race's dressing-room picture behind them (the game's art, cut to the stage's shape; the chapter's picture,
  -- darkened, without it).
  local race = mine and select(2, UnitRace("player")) or h.race
  local atlas = race and ("dressingroom-background-" .. tostring(race):lower())
  local info = atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
  if info then
    st.race:SetAtlas(atlas); st.race:SetVertexColor(1, 1, 1); st.race:SetAlpha(1)
    if type(info) == "table" and info.leftTexCoord and info.width and info.height and info.height > 0 then
      UI.Cover(st.race, info.width / info.height, width - 12, stageH, 0.35,
        { info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord })
    end
  else
    ns.Pages:SetChapterArt(st.race, ns.Pages:ArtOf(f, ns.Journey:CurrentIndex(f)), width - 12, stageH, 0.5)
    st.race:SetVertexColor(0.45, 0.4, 0.35)
  end
  st.raceAtlas = info and atlas or nil
  st.race:SetDesaturated(fallen)
  if fallen then
    st.race:SetVertexColor(0.4, 0.36, 0.46)
    ns.Models:Clear(pf.modelBox)
    local mem = pf.memorial
    mem.crest:Set(select(2, Hr:ClassName(f, name)))
    mem.crest.icon:SetDesaturated(true); mem.crest.ring:SetDesaturated(true)
    mem.title:SetText(L.MEMORIAL_TITLE:format(ns.Short(name)))
    mem.line:SetText(memorial.line)
    local who = {}
    for _, c in ipairs(ns.Challenges:Candles(f, name)) do who[#who + 1] = c.who == ns.Me() and L.YOU_LABEL or ns.Short(c.who) end
    mem.lit:SetText(#who > 0 and L.CANDLES_LIT:format(table.concat(who, ", ")) or L.CANDLES_NONE)
    local can = not ctx.watching and ns.Challenges:CanLight(f, name)
    mem.light:SetShown(can)
    mem.lit:ClearAllPoints(); mem.lit:SetPoint("BOTTOM", 0, can and 50 or 18)
    -- The stone as large as the room between the words and who lit a candle, at most its own 88 (the stage grew
    -- shorter with the page head under the printed band: its candle covered "Honoured in the Chronicle.", the check
    -- of 29 Nov 2026 19:18, shot 119).
    -- (Worked out from the stage's layout, not read off the screen: built hidden, the places read nothing and the stone
    -- stayed 88, its flame on "the" again, the check of 29 Nov 2026 19:18, shot 119.)
    local function sh(fs) return fs:GetStringHeight() or 0 end
    local words = MEM_CREST_Y + 100 + 20 + sh(mem.title) + 12 + sh(mem.line) + 12 + sh(mem.honour)
    local foot = (can and 50 or 18) + sh(mem.lit) + 4
    local size = math.max(40, math.min(88, math.floor(stageH - words - foot - 10)))
    mem.stone:SetSize(size, size)
  end
  if card then
    pf.card.crest:Set(select(2, Hr:ClassName(f, name)))
    local last = ns.Models:LastNear(name)
    pf.card.note:SetText(L.MODEL_NOT_MET:format(ns.Short(name)) .. " "
      .. (last and L.MODEL_LAST_NEAR:format(ns.TimeAgo(last)) or L.MODEL_NEVER_NEAR))
  end

  -- Right: their gear (your own as you wear it now, also with Share my gear off). A Fallen's page has none: their
  -- journey takes the right page (below).
  pf.gearPage:SetShown(not fallen)
  local gear = (mine and Hr:MyGear()) or h.gear or {}
  -- (An empty set is none known: an older addon passes Share my gear off on as one, without off.)
  local known = mine or next(h.gear or {}) ~= nil
  local total, count = 0, 0
  for n, g in ipairs(pf.gear) do
    -- No gear known: the one line that says why, never an empty character sheet (SPEC §4.8; the check of 29 Nov 2026,
    -- shot 254: the empty slots stood under "No gear shared yet.").
    g:SetShown(known); g.name:SetShown(known); g.slot:SetShown(known)
    local item = gear[n]
    g.slot:SetText(L[Hr.SLOTS[n][1]] .. (item and item.ilvl > 0 and ("  ·  " .. item.ilvl) or ""))
    g.name:SetText(item and item.name or "")
    local q = item and item.q or 0
    g.name:SetTextColor(ns.Hex(ns.QualityHex(q, light)))
    g.id, g.link = item and item.id, item and item.l
    g.mine = mine
    local icon = item and Hr.ItemIcon(item.id)
    g.icon:SetTexture(icon or Hr.SlotPicture(Hr.SLOTS[n][2]))
    -- Quality border as the game shows it (common items keep a plain dark border, as in the character window).
    if item and q >= 2 then g.frame:SetVertexColor(ns.Hex(ns.QualityHex(q, false))); g.frame:SetAlpha(1)
    else g.frame:SetVertexColor(0.55, 0.45, 0.3); g.frame:SetAlpha(item and 0.9 or 0.6) end
    g.slot:SetAlpha(1) -- (an empty slot shows as its empty picture; its name reads)
    if item and item.ilvl > 0 then total, count = total + item.ilvl, count + 1 end
  end
  pf.iIlvl:SetText(count > 0 and math.floor(total / count + 0.5) or "")
  pf.ilvlBox.tip = count > 0 and L.ILVL_TIP:format(count, ns.Short(name)) or nil
  pf.ilvlBox:SetShown(count > 0)
  -- Nothing known: why (not shared yet, or they turned Share my gear off).
  pf.gearNone:SetShown(not known)
  pf.gearNone:SetText(h.gearOff and L.GEAR_OFF:format(ns.Short(name)) or L.GEAR_NONE)
  if known then pf.gearArt:Hide() else pf.gearArt:Fit(40 + pf.gearNone:GetStringHeight()) end
  -- As of: only for someone offline (yours and an online Adventurer's are as they wear it; the check of 26 Nov 2026,
  -- #57: "Gear shared by" yourself said nothing). The last time they were online, by this PC's clock.
  local asOf = known and not mine and not online
  pf.gearAsOf:SetShown(asOf)
  pf.gearGrid:ClearAllPoints()
  pf.gearGrid:SetPoint("TOPLEFT", 0, asOf and -AS_OF_H or 0); pf.gearGrid:SetPoint("TOPRIGHT", 0, asOf and -AS_OF_H or 0)
  pf.gearAsOf:SetText(asOf and L.GEAR_AS_OF:format(ns.TimeAgo(Hr:LastHeard(f, name)), ns.Short(name)) or "")

  -- The rest: on the left page under the stage; a Fallen's journey on the right page, beside the memorial.
  local rest, home = pf.iscroll, fallen and pf.insR or pf.insL
  if rest:GetParent() ~= home then rest:SetParent(home) end
  rest:ClearAllPoints()
  rest:SetPoint("TOPLEFT", 0, fallen and -30 or -(STAGE_TOP + stageH + 12)); rest:SetPoint("BOTTOMRIGHT")
  local R = rest.child
  local s = UI.Stack(R)
  -- (No XP or group for the Fallen: the bar, its line and Invite to group go.)
  local pct, rested, _, way = Hr:XP(f, name)
  if fallen then pct = nil end
  pf.iBar:Set(width - 8, pct, rested)
  pf.iBar:SetShown(pct ~= nil)
  if pct then s:Place(pf.iBar, 12, 4) end
  pf.iXp:SetText(way or "")
  pf.iXp:SetShown(not fallen)
  if not fallen then s:Place(pf.iXp, 14, 12) end
  local reach = not mine and not ctx.watching
  pf.whisper:SetShown(reach); pf.inviteBtn:SetShown(reach and not fallen)
  -- (A Fallen's Whisper on their journey's heading line, not alone above it: the check of 29 Nov 2026 19:18, shot 119.)
  if reach and not fallen then
    pf.inviteBtn:SetEnabled(inGame)
    s:Place(pf.whisper, 24, 12)
    pf.inviteBtn:ClearAllPoints(); pf.inviteBtn:SetPoint("LEFT", pf.whisper, "RIGHT", 8, 0)
  end
  local ch = ctx.chapter
  -- What the line on the left does not say (as Hr:Status): the Leader set them away, or where they stand in the
  -- chapter. (A Friend's rank says Friend; the Fallen have their journey.)
  local away, stand, standColor, warn = ns.Journey:Away(f, name), nil, nil, nil
  if away == "forced" or away == "vote" then stand, standColor = away == "vote" and L.STATUS_AWAY_VOTE or L.STATUS_AWAY_FORCED, "ink2"
  elseif not fallen and not away and not m.friend then stand, standColor, warn = Hr:Standing(f, name) end
  if stand == L.STATUS_DONE then stand = nil end -- (the journey done: the header says it, and a lone "Done" said nothing)
  pf.iStand:SetShown(stand ~= nil)
  if stand then
    pf.iStand:SetText(warn and UI.Warn(stand) or stand); pf.iStand:SetTextColor(Theme:RGBA(standColor)) -- (red after its mark, Q2)
    s:Place(pf.iStand, 14, 12)
  end
  -- The Fallen: their journey, from joining to the fall.
  pf.chHead:SetShown(not fallen)
  pf.memHead:SetShown(fallen); pf.memFirsts:SetShown(fallen); pf.memNote:SetShown(fallen)
  for _, r in ipairs(pf.memRows) do r:SetShown(fallen) end
  if fallen then
    if reach then pf.whisper:ClearAllPoints(); pf.whisper:SetPoint("TOPRIGHT", R, "TOPRIGHT", 0, -(s.y - 2)) end
    s:Place(pf.memHead, 20, 6)
    local firsts = {}
    for _, key in ipairs(memorial.firsts) do firsts[#firsts + 1] = L["FIRSTN_" .. key:upper()] end
    local vals = { memorial.joined and ns.Challenges.Day(memorial.joined) or "-", ns.Challenges.Day(memorial.e.t),
      memorial.days or "-", memorial.cleared, #firsts > 0 and #firsts or L.MEMORIAL_NONE }
    for i, r in ipairs(pf.memRows) do
      r.value:SetText(vals[i])
      r:SetWidth(width - 8)
      s:Place(r, 22, 2)
    end
    if #firsts > 0 then
      pf.memFirsts:SetText(table.concat(firsts, "  ·  "))
      s:Place(pf.memFirsts, pf.memFirsts:GetStringHeight(), 2)
    else pf.memFirsts:Hide() end
    s:Skip(10)
    s:Place(pf.memNote, pf.memNote:GetStringHeight(), 6)
  else
    s:Place(pf.chHead, 20, 6)
  end
  -- This chapter's dungeons, with this Hero's own clears.
  local list = {}
  for key, place in pairs(f.journey.place) do
    if ch and place.ch == ch.n and not fallen then
      local d = ns.Dungeon(key)
      if d then
        local n, of = ns.Clears:Progress(f, key, name)
        list[#list + 1] = { name = d[2], min = d[3], role = place.role, done = J:ClearedBy(f, key)[name] ~= nil, n = n, of = of }
      end
    end
  end
  table.sort(list, function(a, b) return a.min < b.min end)
  local shown = 0
  for i, dg in ipairs(list) do
    local d = pf.dungeons:Get(i)
    if not d then break end
    shown = i
    d.name:SetText(dg.name)
    d.done:SetShown(dg.done); d.wait:SetShown(not dg.done)
    d.note:SetText(dg.done and L.D_CLEARED or (dg.n > 0 and L.D_PARTIAL:format(dg.n, dg.of))
      or (dg.role == "o" and L.D_OPTIONAL or L.D_NOT_YET))
    s:Place(d, 22, 2)
  end
  pf.dungeons:HideFrom(shown + 1)

  -- Roles: yourself, or the leader for anyone.
  local canRoles = P.Can(f, ctx.me, "roles", name) and not ctx.watching and not fallen
  for _, w in ipairs({ pf.rolesDiv, pf.roleLabel, pf.roleChoice, pf.secondLabel }) do w:SetShown(canRoles) end
  for role, c in pairs(pf.seconds) do c:SetShown(canRoles and role == m.role) end
  if canRoles then
    s:Skip(8)
    pf.rolesDiv:ClearAllPoints(); pf.rolesDiv:SetPoint("TOPLEFT", R, "TOPLEFT", 0, -s.y); pf.rolesDiv:SetPoint("TOPRIGHT", R, "TOPRIGHT", 0, -s.y)
    s:Skip(20)
    s:Place(pf.roleLabel, 16, 4)
    pf.roleChoice:Refresh()
    s:Place(pf.roleChoice, pf.roleChoice:GetHeight(), 10)
    s:Place(pf.secondLabel, 16, 4)
    local sc = pf.seconds[m.role]
    if sc then sc:Refresh(); s:Place(sc, 24, 10) end
  end

  -- Yourself: away (not as a Friend of the fellowship: they never count, so are never away), being a Friend, and
  -- how to play another character here.
  -- (The Fallen are never away, nor become Friends of the fellowship.)
  local friend = m.friend == true
  for _, w in ipairs({ pf.awayDiv, pf.awayText, pf.awayButton }) do w:SetShown(mine and not friend and not fallen) end
  for _, w in ipairs({ pf.friendDiv, pf.friendHead, pf.friendText, pf.friendButton }) do w:SetShown(mine and not fallen) end
  for _, w in ipairs({ pf.altHead, pf.altHelp }) do w:SetShown(mine) end
  if mine then
    s:Skip(8)
    if not friend and not fallen then
      pf.awayDiv:ClearAllPoints(); pf.awayDiv:SetPoint("TOPLEFT", R, "TOPLEFT", 0, -s.y); pf.awayDiv:SetPoint("TOPRIGHT", R, "TOPRIGHT", 0, -s.y)
      s:Skip(20)
      pf.awayText:SetText((m.away == "forced" and L.AWAY_FORCED_TEXT) or (m.away == "vote" and L.AWAY_VOTE_TEXT) or (m.away and L.AWAY_SELF_TEXT or L.AWAY_HINT))
      pf.awayButton:SetLabel(m.away and L.IM_BACK or L.IM_AWAY)
      local ay = s.y
      s:Place(pf.awayText, math.max(24, pf.awayText:GetStringHeight()), 14)
      pf.awayButton:ClearAllPoints(); pf.awayButton:SetPoint("TOPRIGHT", R, "TOPRIGHT", 0, -ay)
    end
    if not fallen then
      pf.friendDiv:ClearAllPoints(); pf.friendDiv:SetPoint("TOPLEFT", R, "TOPLEFT", 0, -s.y); pf.friendDiv:SetPoint("TOPRIGHT", R, "TOPRIGHT", 0, -s.y)
      s:Skip(20)
      local why = F:FriendBlock(f, not friend)
      local text = friend and L.FRIEND_ON_TEXT or L.FRIEND_HINT
      if why == "leader" then text = L.FRIEND_NOT_LEADER
      elseif why == "elsewhere" then text = L.FRIENDOF_STAY:format(F:Home() and F:Home().name or "?")
      elseif why == "cap" then
        local cur = ns.Journey:Current(f)
        text = L.FRIEND_ON_TEXT .. " " .. L.FRIEND_OVER_CAP:format(ns.Journey:CapLevel(f, cur), Hr:Level(f, name))
      end
      pf.friendText:SetText(text)
      pf.friendButton:SetLabel(friend and L.FRIEND_BACK or L.FRIEND_BECOME)
      pf.friendButton:SetEnabled(why == nil)
      pf.friendButton:SetAlpha(why == nil and 1 or 0.5)
      -- U47: the Leader keeps the sentence, without a greyed button.
      pf.friendButton:SetShown(why ~= "leader" and why ~= "elsewhere")
      local fy = s.y
      s:Place(pf.friendHead, 20, 6)
      pf.friendButton:ClearAllPoints(); pf.friendButton:SetPoint("TOPRIGHT", R, "TOPRIGHT", 0, -(fy - 4))
      s:Place(pf.friendText, pf.friendText:GetStringHeight(), 14)
    end
    s:Place(pf.altHead, 20, 4)
    -- Switching is done from the other character now (Your characters: Take its place; 27 Oct 2026): this says how.
    pf.altHelp:SetText(L.ALT_HELP)
    s:Place(pf.altHelp, pf.altHelp:GetStringHeight(), 6)
  end
  pf.iscroll:SetContentHeight(s.y + 8)
  if fallen then pf.iArt:Fit(s.y) else pf.iArt:Hide() end
end

---------------------------------------------------------------------------
local function build(pf)
  local width = ns.Window.PAGE_W
  buildList(pf, width)
  buildInspect(pf, width)
end

local function refresh(pf, ctx)
  local f = ctx.f
  if not f then return end
  if pf.sel and not f.members[pf.sel] then pf.sel = nil end
  local inspecting = pf.sel ~= nil
  -- The banner is the Leader's to change, never while following another character's fellowship (U202).
  pf.canBanner = not ctx.watching and P.Can(f, ctx.me, "banner")
  if not pf.canBanner then pf.editing = nil end
  pf.listL:SetShown(not inspecting); pf.listR:SetShown(not inspecting and not pf.editing)
  pf.edit:SetShown(not inspecting and pf.editing == true)
  pf.insL:SetShown(inspecting); pf.insR:SetShown(inspecting)
  local width = ns.Window.PAGE_W
  -- Someone else inspected: their page from its top (Elyra's opened where yours was scrolled to, the check of 29 Nov
  -- 2026 19:18, shot 111).
  if pf.sel ~= pf.shownSel then pf.shownSel = pf.sel; pf.iscroll:ToTop() end
  if inspecting then refreshInspect(pf, ctx, width) else refreshList(pf, ctx, width) end
end

-- No title (U201, the owner, 14 Nov 2026): Invite Adventurers heads the right page, the count is under the banner, and
-- inspect has its own headings. The list's head from UI.PAGE_HEAD, its banner between the corner suns; Inspect's, with
-- its name at the left, under the corner arcs (W:PlaceTitle).
ns.Pages:Register({ id = "heroes", label = L.NAV_HEROES, build = build, refresh = refresh, news = { quests = true, gear = true },
  header = "none", top = function(pf) return pf.sel == nil and "head" or nil end,
}) -- (the banner, name and roles from the page's top, outlined on the printed art: refreshList)
