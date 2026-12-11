-- Toasts: a banner on the screen (SPEC §5). They show at any time, also during combat, at the place the
-- player chose (Settings → Toast position). Adapted from GuildHall_Core/Util.lua (AH:Toast).
local _, ns = ...
local L = ns.L
local UI, Theme, Combat, Settings = ns.UI, ns.Theme, ns.Combat, ns.Settings
local T = { shownCount = 0, exampleN = 0, moving = false }
ns.Toasts = T

-- The names in Settings' examples: the fellowship's own Adventurers (not you: "you" has its own place in a clear's
-- line; not the Fallen nor Friends of the fellowship, as the rest of the book: J:Uncounted), then names from the texts
-- where it has fewer than three (the check of 29 Nov 2026, shot 170: "you, Hannes and Lina" in a fellowship of
-- Brannic, Corwin and Elyra).
function T:ExampleNames()
  local f, out, me = ns.Fellowship:Current(), {}, ns.Me()
  for _, n in ipairs(f and ns.Fellowship:Members(f) or {}) do
    if n ~= me and #out < 3 and not ns.Journey:Uncounted(f, n) then out[#out + 1] = ns.Short(n) end
  end
  for _, n in ipairs({ L.EX_NAME_1, L.EX_NAME_2, L.EX_NAME_3 }) do if #out < 3 then out[#out + 1] = n end end
  return out[1], out[2], out[3]
end

-- Each kind's example (Settings: pointing at its line, U121): { title, text, more }, in the toast's own words with
-- the names of T:ExampleNames (the first six from the mockup; the clear with its picture, U7).
function T:ExampleOf(kind)
  local dd, at = ns.Dungeon("dm") or ns.DUNGEONS[1], ns.ATTUNEMENTS[1]
  local a, b, c = self:ExampleNames()
  local key, dn = dd[1], dd[2]
  local d = { dungeon = key }
  local E = {
    chapter = { L.EX_CHAPTER_TITLE, L.EX_CHAPTER_TEXT }, floor = { L.EX_FLOOR_TITLE, L.EX_FLOOR_TEXT },
    clear = { L.EX_CLEAR_TITLE, L.EX_CLEAR_TEXT, { dungeon = "stocks", kicker = L.TOAST_CLEARED,
      who = L.TOAST_CLEAR_GROUP:format(L.NAME_YOU .. ", " .. a .. L.AND .. b) } },
    heroFloor = { L.T_HERO_FLOOR:format(a), L.T_HERO_FLOOR_TEXT:format(25, b) },
    heroCap = { L.T_HERO_CAP:format(b), L.T_HERO_CAP_TEXT:format(29) },
    overCap = { L.T_OVER_CAP:format(c), L.T_OVER_CAP_TEXT:format(31, 29, 0) },
    ahead = { L.T_AHEAD:format(3, a), L.T_AHEAD_TEXT:format(a) },
    session = { L.T_SESSION:format(ns.Session.Duration(7800)),
      ns.Session:Text({ with = { a, b }, levels = { { a, 24, 25 } }, runs = { { key = key, cleared = true } } }, true) },
    gathering = { L.G_SOON, L.G_SOON_TEXT:format(dn, ns.Gatherings.When(time() + 3600)), d },
    attune = { L.TOAST_ATTUNE_TITLE:format(at and at.name or dn), L.TOAST_ATTUNE_RAID },
    dquest = { dn, ns.QuestLists.PickText({ {} }), d },
    dready = { L.T_READY, L.T_READY_TEXT:format(dn), d },
    dallready = { L.T_ALL_READY, L.T_ALL_READY_TEXT:format(dn), d },
    dremind = { L.REMIND_TITLE, L.REMIND_1:format(a, (dn:gsub(L.REMIND_ARTICLE, ""))), d },
    dshare = { L.T_SHARE, L.T_SHARE_1:format(L.EX_QUEST, b), d },
    room = { L.TOAST_ROOM_NOW_TITLE, L.TOAST_ROOM_NOW },
    handin = { L.HANDIN_TOAST_TITLE, L.HANDIN_TOAST:format(4, 2) },
    company = { L.COMPANY_TOAST:format(a), L.COMPANY_TOAST_TEXT },
    version = { L.TOAST_VERSION_TITLE, L.TOAST_VERSION_LINE:format(ns.VersionText(ns.VERSION), a, L.EX_VERSION) },
    first = { L.T_FIRST:format(a), ns.Firsts.Text({ key = "lvl20", name = a }) },
    invite = { L.T_INVITE, L.INBOX_INVITE:format(a, L.EX_FELLOWSHIP) },
    challenge = { L.T_RING, L.CH_RING_CLAIMED:format(a, L.RING_A_RING), ns.Challenges:ToastOf("ring") },
  }
  return E[kind]
end

-- The kinds whose Settings line only says their title again ("AN ADVENTURER REACHES THE CAP" over "Brannic reached the
-- cap", "HOLD YOUR HAND-INS" over "Hold your hand-ins now", "QUESTS TO HAND IN" over "Hand in your quests", "READY FOR
-- A DUNGEON" over "Ready to go" with the dungeon's picture beside it): one title line, no small caps over it (the
-- owner's pick after the check of 29 Nov 2026, shots 192 and 193; each kind's checked against its titles in the review
-- of b67dc88). The others keep it where it says what the title does not: DUNGEON CLEARED over The Deadmines, a
-- challenge's name, A FELLOWSHIP FIRST, SESSION RECAP, A CAMPFIRE NEARBY, BY THE FIRE.
-- Also "A DUNGEON OR RAID IS CLEARED" over "Dungeon cleared", "AN INVITATION TO A FELLOWSHIP" over "An invitation",
-- "REMINDERS FROM YOUR FELLOWSHIP" over "A reminder", "COMPANY AND CAMPFIRES" over "Brannic is open to group up" (the
-- check of 29 Nov 2026, shots 184, 190, 191, 194; a real clear keeps its own DUNGEON CLEARED over the dungeon's name).
T.ECHO = { chapter = true, floor = true, heroFloor = true, heroCap = true, overCap = true, ahead = true, gathering = true,
  dready = true, dallready = true, dshare = true, room = true, handin = true, clear = true, invite = true, dremind = true,
  company = true }
-- Small caps line above the title: the toast's own (own), else the event's name, or the addon's name (rawget: L gives
-- back the key for a missing text, and Since last time showed TOAST_SINCE, shot 217). nil where it would only repeat
-- the title: a kind of T.ECHO, or words the title holds (THE JOURNEY over The journey is complete).
function T:Kicker(kind, own, title)
  if not own and kind and self.ECHO[kind] then return nil end
  local label = own or (kind and rawget(L, "TOAST_" .. kind:upper())) or L.ADDON_NAME
  if type(title) == "string" and title:lower():find(label:lower(), 1, true) then return nil end
  return label:upper()
end

-- Returns "off" (Reduce effects or this event turned off; Settings' example shows through both) or "shown". page (optional): the book's page a click opens.
-- more (optional): { dungeon = key (its picture on the left), kicker = text, who = a line under the text,
-- example = true (Settings' example: shown also while its kind is off), solemn = true (a Fallen, the last shared life: darker, slower, with a bell; SPEC §9), icon = a path of ns.ICONS (in
-- place of its kind's: a challenge's own), framed = true (the big moments' gold frame at the normal size: the Ring
-- passing on), sound = a name for ns.Sound, big = true (a big moment's banner for another kind: a Fallen, U43),
-- go = a line in the lower right that says where a click leads, actions = { { label, fn }, ... } (up to three buttons
-- under the text: the toast stays until one is pressed or the banner is clicked away; an invitation, U109), still =
-- a function that says whether the answers still apply (answered elsewhere: the toast goes), map = Show on map's
-- marks (QuestLists:ToastMap; a button that, unlike answers, keeps the toast's usual time: U248), quick = { label, fn }
-- (one button that keeps the usual time too: Invite on Open to group up, U274), ask = true (an ask of Part of the game,
-- GameWays:Popup: also with Reduce effects, and nothing takes its place while it waits), moment = the id of the
-- Chronicle moment the event is (a first clear: "clear:dm"; its toast is the moment's page sealed in wax, U339),
-- slip = true (By the fire's own, U346; a dark slip as every banner since the check of 29 Nov 2026) }.
function T:Push(kind, title, text, page, more)
  -- (Settings' example shows with Reduce effects too, calm: pointing at a line showed nothing; release review of 2.0.)
  if kind and not Settings:ToastOn(kind) and not (more and more.example) then return "off" end
  more = more or {}
  -- From the fellowship you are a Friend of (its scope, U378, SPEC §1.2): only what asks something of you, its
  -- Gatherings and the asks marked friend.
  if ns.scope == "friend" and kind ~= "gathering" and not more.friend and not more.example then return "off" end
  -- Part of the game (U279, SPEC §10.7): an invitation is an ask, queued with the others (GameWays:Popup). Only the
  -- asks SPEC names: the share on entering a dungeon stays a toast.
  if more.actions and self.POPUP[kind] and not more.example and not more.ask and ns.GameWays
    and ns.GameWays:Popup(kind, title, text, page, more) then return "popup" end
  -- (An ask is a question, not an effect: it shows with Reduce effects too, calm.)
  if Settings:Get("reduce") and not more.example and not more.ask then return "off" end
  local t = { kind = kind, title = title, text = text, page = page, dungeon = more.dungeon, kicker = more.kicker, who = more.who,
    solemn = more.solemn, icon = more.icon, framed = more.framed, sound = more.sound, big = more.big, go = more.go,
    actions = more.actions, still = more.still, map = more.map, quick = more.quick, example = more.example,
    ask = more.ask, torn = self:Moment(more.moment), slip = more.slip }
  -- The banner is made at login. Only after a /reload during combat can it be missing: then it shows after combat.
  if not self.frame and Combat:InCombat() then
    Combat:AfterCombat(function() T:Show(t) end)
  else
    self:Show(t)
  end
  return "shown"
end

function ns:Toast(kind, title, text, page, more) return T:Push(kind, title, text, page, more) end

-- Settings → pointing at a toast's line shows that toast (U121, the roadmap review of 17 Nov 2026; it replaced Show an
-- example toast), also while it is off, to see it before turning it off or on. Without a kind (/jtf debug toast), the
-- next kind in turn.
function T:Example(kind)
  if not kind then
    local all = Settings.TOAST_EVENTS
    kind = all[self.exampleN % #all + 1]
    self.exampleN = self.exampleN + 1
  end
  local e = self:ExampleOf(kind)
  local more = e[3] or {}
  more.example = true
  return self:Push(kind, e[1], e[2], nil, more)
end

---------------------------------------------------------------------------
-- Position
---------------------------------------------------------------------------
-- The toasts' place: TOP below the screen's top, a framed one's frame too (its leaves and gem stand above the banner:
-- the settled chapter banner was flush with the top, cut, the check of 29 Nov 2026 19:18, shot 180).
T.TOP = 26
function T:Place()
  local f = self.frame
  if not f then return end
  f:ClearAllPoints()
  local p = ns.char.toastPos
  if p and p.point then f:SetPoint(p.point, UIParent, p.rel or p.point, p.x or 0, p.y or 0)
  else f:SetPoint("TOP", UIParent, "TOP", 0, -T.TOP - (f.frameUp or 0)) end
end

-- Settings → Move: a sample banner stays on screen and can be dragged until Done.
function T:StartMove()
  local f = self:Build()
  -- (An ask on the banner goes back to the head of the queue: it shows again after Done.)
  -- (The sample is no ask: answered elsewhere meanwhile, Still would hide the sample mid-Move; the review of the fixes.)
  local c = self.current
  if c and type(c.ask) == "table" and self:Waiting() then table.insert(ns.GameWays.queue, 1, c.ask) end
  self.current = nil
  self.moving = true
  f.anim:Stop()
  self:Fill({ kind = nil, title = L.TOAST_MOVE_TITLE, text = L.TOAST_MOVE_TEXT })
  f:SetAlpha(1)
  f:Show()
end

function T:StopMove()
  self.moving = false
  -- (Hidden already, its OnHide asks for nothing: what waits shows now.)
  if self.frame and self.frame:IsShown() then self.frame:Hide() else self:Next() end
end

function T:ResetPosition()
  ns.char.toastPos = nil
  self:Place()
end

---------------------------------------------------------------------------
-- The banner
---------------------------------------------------------------------------
-- Clear messages (U7, 31 Oct 2026): the dungeon's or raid's picture on the left, the same art as the Chapter page's
-- dungeon rows and the Raids page (ns.SetDungeonArt), at 2:1 so it still reads at a glance on a 4K screen. A place
-- with no picture of its own (the game's default tile, or nothing: some of WoW Forever's own dungeons) shows the
-- message as usual, with the icon.
T.PIC_W, T.PIC_H, T.PIC_PAD = 176, 88, 10

-- The place's picture on tex. true when it has one of its own.
function T:SetPlace(tex, key)
  local inset = 2 * UI.PIC_INSET
  local ok, default = ns.SetDungeonArt(tex, key, self.PIC_W - inset, self.PIC_H - inset)
  return ok == true and not default
end

function T:Build()
  if self.frame then return self.frame end
  local f = UI.Box(UIParent, 2, nil, nil, "gold", 1)
  f:SetSize(560, 86)
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  local bg = UI.GradientTex(f, "BACKGROUND", "VERTICAL", { "dark", 0.97 }, { "toastTop", 0.97 })
  bg:SetPoint("TOPLEFT", 2, -2); bg:SetPoint("BOTTOMRIGHT", -2, 2)
  f.bg = bg
  -- A solemn one (SPEC §9): night violet over the banner, darker at the foot.
  f.solemnBg = f:CreateTexture(nil, "BACKGROUND", nil, 1)
  f.solemnBg:SetPoint("TOPLEFT", 2, -2); f.solemnBg:SetPoint("BOTTOMRIGHT", -2, 2)
  UI.SetGradient(f.solemnBg, "VERTICAL", { 0.05, 0.03, 0.07, 0.98 }, { 0.2, 0.15, 0.27, 0.96 })
  f.solemnBg:Hide()
  -- Big moments show the chapter's picture behind the text, darker on the left where the text is.
  f.pic = f:CreateTexture(nil, "BACKGROUND", nil, 2)
  f.pic:SetPoint("TOPLEFT", 2, -2); f.pic:SetPoint("BOTTOMRIGHT", -2, 2)
  f.picFade = f:CreateTexture(nil, "BACKGROUND", nil, 3)
  f.picFade:SetAllPoints(f.pic)
  UI.SetGradient(f.picFade, "HORIZONTAL", { 0.07, 0.04, 0.02, 0.92 }, { 0.07, 0.04, 0.02, 0.25 })
  local glow = UI.Box(f, 1, nil, nil, "gold", 0.35)
  glow:SetPoint("TOPLEFT", 3, -3); glow:SetPoint("BOTTOMRIGHT", -3, 3)
  f.glow = glow
  T:BuildFrame(f)
  T:BuildSlip(f)
  local disc = UI.Round(f, "ARTWORK", 54, 1)
  disc:SetPoint("LEFT", 16, 0)
  -- A moment's seal in a gold rim, so its dark red wax reads on the black slip (the check of 29 Nov 2026, shots 196, 212,
  -- 293: the seal almost vanished): a gold disc, the slip's black inside it, the seal on that.
  f.sealRim = UI.Round(f, "OVERLAY", T.SEAL_RIM, 0)
  f.sealRim:SetPoint("CENTER", disc)
  Theme:Fill(f.sealRim, "gold", 1)
  f.sealRim:Hide()
  f.sealBack = UI.Round(f, "OVERLAY", T.SEAL_RIM - 5, 1)
  f.sealBack:SetPoint("CENTER", disc)
  f.sealBack:SetColorTexture(0.06, 0.04, 0.03, 1)
  f.sealBack:Hide()
  Theme:Gradient(disc, "VERTICAL", { "iconDark", 1 }, { "iconLight", 1 })
  f.icon = UI.Round(f, "ARTWORK", 36, 2)
  f.icon:SetPoint("CENTER", disc)
  f.disc = disc
  -- On a slip (U338): the icon in a brass ring like the front cover's.
  f.ring = f:CreateTexture(nil, "OVERLAY", nil, 1)
  f.ring:SetSize(56, 56)
  f.ring:SetPoint("CENTER", disc)
  f.hasRing = f.ring:SetTexture(ns.MEDIA .. "BookRing") ~= false
  f.ring:Hide()
  -- A moment's page (U339): the banner as a wax seal with its emblem, when the seal's picture is there.
  f.seal = f:CreateTexture(nil, "OVERLAY", nil, 2)
  f.seal:SetSize(68, 68)
  f.seal:SetPoint("CENTER", disc)
  f.hasSeal = f.seal:SetTexture(ns.MEDIA .. "BookSeal") ~= false
  f.seal:SetDesaturated(true)
  f.seal:Hide()
  f.sealEmblem = UI.Emblem(f, 30, "OVERLAY")
  f.sealEmblem.frame:SetPoint("CENTER", disc)
  f.sealEmblem.bare = true
  f.sealEmblem.frame:SetFrameLevel(f:GetFrameLevel() + 3)
  f.sealEmblem:Set(nil)
  -- Big moments carry the fellowship's own crest (they showed the generic book icon; seen in the tour).
  f.crest = UI.Crest(f, 64, 64)
  f.crest:SetPoint("CENTER", disc)
  f.crest:SetFrameLevel(f:GetFrameLevel() + 3)
  f.crest:Hide()
  -- A clear's picture (U7) takes the icon's place: the dungeon's or raid's, in the book's gold picture frame.
  f.place = CreateFrame("Frame", nil, f)
  f.place:SetSize(T.PIC_W, T.PIC_H)
  f.place:SetPoint("LEFT", T.PIC_PAD, 0)
  f.place.tex = f.place:CreateTexture(nil, "ARTWORK")
  UI.FramePicture(f.place, f.place.tex)
  f.place:Hide()
  f.kicker = UI.Text(f, 11, "gold", "body")
  f.kicker:SetPoint("TOPLEFT", 86, -14)
  f.title = UI.Text(f, 20, "goldText", "title")
  f.title:SetPoint("TOPLEFT", f.kicker, "BOTTOMLEFT", 0, -3)
  f.title:SetShadowOffset(0, -1); f.title:SetShadowColor(0, 0, 0, 1)
  -- Wraps to a second line: one line cut long texts off (seen in game). Fill sizes the banner to it.
  f.text = UI.Text(f, 13, "toastText", "body")
  f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
  f.text:SetWordWrap(true)
  if f.text.SetMaxLines then f.text:SetMaxLines(T.LINES) end
  f.text:SetJustifyV("TOP")
  -- Who was there, under the text of a clear (U7): the names in their class colours.
  f.who = UI.Text(f, 13, "toastText", "body")
  f.who:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", 0, -4)
  f.who:SetWordWrap(true)
  if f.who.SetMaxLines then f.who:SetMaxLines(2) end
  f.who:SetJustifyV("TOP")
  f.who:Hide()
  f.go = UI.Text(f, 12, "goldText", "title", "RIGHT")
  f.go:SetPoint("BOTTOMRIGHT", -40, 12)
  f.go:Hide()
  -- Answers on the banner (U109; three for a Gathering's Yes, Maybe and No, §10.7): a press runs it and the toast goes.
  -- (Read first: the next ask fills these buttons once the toast goes. Not one answered elsewhere meanwhile.)
  f.acts = {}
  for i = 1, 3 do
    f.acts[i] = UI.TextButton(f, "", function(b)
      local t, fn = T.current, b.fn
      T.mid = nil
      f.anim:Stop(); f:Hide()
      if fn and not (t and t.still and not t.still()) then fn() end
    end, "plain", 12) -- (Coming, Yes and Accept in gold words too: the owner's pick on the check of 29 Nov 2026 19:18, shot 227)
    f.acts[i]:Hide()
  end
  -- Where a click leads, on a slip a dark button after its answers ("Open in the Chronicle" was bare light words in a
  -- corner: the check of 29 Nov 2026, shots 196, 212, 293); a big banner keeps its line in the corner (To the memorial).
  f.goBtn = UI.TextButton(f, "", function() T:Click() end, "plain", 12)
  f.goBtn:Hide()
  -- Fades in, stays, fades out: 4.2 seconds in all (as in the mockup).
  local ag = f:CreateAnimationGroup()
  -- (A solemn one fades in and out slowly and stays longer: Fill sets the times.)
  local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(0); a1:SetToAlpha(1); a1:SetDuration(0.35); a1:SetOrder(1)
  f.fadeIn = a1
  local a2 = ag:CreateAnimation("Alpha"); a2:SetFromAlpha(1); a2:SetToAlpha(1); a2:SetDuration(3.05); a2:SetOrder(2)
  f.hold = a2
  local a3 = ag:CreateAnimation("Alpha"); a3:SetFromAlpha(1); a3:SetToAlpha(0); a3:SetDuration(0.8); a3:SetOrder(3)
  f.fadeOut = a3
  ag:SetScript("OnFinished", function() if not T.moving then f:Hide() end end)

  f.anim = ag
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  -- A click hides a toast and opens what it is about (it only hid; seen in game); while moving, dragging places it.
  -- With Ctrl held any toast is dragged instead, like the tracker (the owner, 7 Nov 2026): it stays while it is
  -- dragged, then shows its time again where it was dropped and fades.
  f:SetScript("OnMouseDown", function() if not (T.moving or IsControlKeyDown()) then T:Click() end end)
  f:SetScript("OnDragStart", function()
    if not (T.moving or IsControlKeyDown()) then return end
    T.dragging, T.mid = true, nil
    if not T.moving then f.anim:Stop(); f:SetAlpha(1) end
    f:StartMoving()
  end)
  f:SetScript("OnDragStop", function() T:Drop() end)
  -- Hidden while dragged there is no OnDragStop: the drag is let go and it goes back to its place (code review of
  -- 1.3.0: until a /reload no toast showed any more).
  -- And what waits shows once it goes (T:Next).
  f:SetScript("OnHide", function()
    ns.After(0, function() T:Next() end)
    if not T.dragging then return end
    T.dragging, T.waiting = nil, nil
    f:StopMovingOrSizing()
    T:Place()
  end)
  f:Hide()
  self.frame = f
  self:Place()
  -- (After the words' own painters: a slip's words stay in ink when the book repaints its colours.)
  Theme:Register(function() T:PaintSlip() end)
  return f
end

-- Every banner but the big moments is a dark slip, in Book and Frame alike (the owner's style guide picks, 28 Nov 2026
-- evening: "Banners should be the same in Book and Frame mode", then "make the slips more readable like the Frame,
-- small. But with the new textures ... Make the parchment black with golden text"): the cover's leather with its brass
-- corners round black paper, the words in the Frame banner's gold and light, the icon in a brass ring. The solemn one
-- keeps its violet and silver, By the fire's own their wooden tag. Shown by Fill.
T.SLIP_EDGE, T.SLIP_BRASS = 12, 22
-- The leather edge as dark as the cover's darkest, on the slip and the tag alike (the owner after the check of 28 Nov
-- 2026 19:09, shots 183 and 212: "Would be nice if the frame were darker"; picked "Dark leather edge"): the picture's
-- own colour at 0.5, wider by 2.
T.SLIP_SHADE = 0.5
-- The slip's paper blackened: the spell book's plain middle at this colour comes to the Frame banner's dark (120A04 to
-- 2A1C10), its grain still showing.
T.SLIP_DARK = { 0.17, 0.14, 0.12 }
function T:BuildSlip(f)
  local s = ns.Book.Slip(f, self.SLIP_EDGE, self.SLIP_BRASS)
  f.slip, f.slipPaper, f.slipWash, f.leather, f.brass = s.all, s.paper, s.wash, s.leather, s.brass -- (painted by PaintSlip)
end

-- A slip's paper black (the toasts' and the picture banner's), its light wash out of sight: run after the paper's own
-- painter, as that tints it in the pages' tone.
function T.Blacken(paper, wash)
  paper:SetVertexColor(unpack(T.SLIP_DARK))
  if wash then wash:SetAlpha(0) end
end

-- A moment's own toast (U339, the owner's pick "A Chronicle page"): a toast that is also a Chronicle moment (more.moment,
-- its id) and that Moments found within PAGE_WAIT seconds, before or with the toast. Returns the moment, once: its
-- toast is the page, and an event that comes again (a clear of the same dungeon) is no moment. The moment is
-- each addon's own (Fellowship/Moments.lua), so five Adventurers each get one page.
T.PAGE_WAIT = 30
function T:Moment(id)
  local M, f = ns.Moments, ns.Fellowship:Current()
  if not (id and M and f and f.journey) then return nil end
  local m = M:Find(f, id) -- (finds what is new first)
  local at = m and M.fresh[id]
  if not (at and GetTime() - at <= self.PAGE_WAIT) then return nil end
  M.fresh[id] = nil
  return m
end

-- A slip's colours: black paper with the Frame banner's gold and light words (a solemn one's in its violet and silver),
-- the leather and brass silvered for a solemn one.
function T:PaintSlip()
  local f = self.frame
  if not (f and f.slipOn) then return end
  local solemn = f.solemn
  f.slipPaper:SetShown(not solemn)
  T.Blacken(f.slipPaper, f.slipWash)
  local r, g, b = ns.Book.Tint(Theme:Key())
  for _, t in ipairs(f.leather) do
    t:SetDesaturated(solemn or r ~= nil)
    local k = T.SLIP_SHADE
    if solemn then t:SetVertexColor(0.36, 0.3, 0.46) else t:SetVertexColor((r or 1) * k, (g or 1) * k, (b or 1) * k) end
  end
  for _, t in ipairs(f.brass) do
    t:SetDesaturated(solemn)
    if solemn then t:SetVertexColor(0.85, 0.82, 0.95) else t:SetVertexColor(1, 1, 1) end
  end
  f.ring:SetDesaturated(solemn)
  if solemn then f.ring:SetVertexColor(0.85, 0.82, 0.95) else f.ring:SetVertexColor(1, 1, 1) end
  local words = solemn and T.SOLEMN.title or "toastText"
  f.kicker:SetTextColor(Theme:RGBA(solemn and T.SOLEMN.kicker or "gold"))
  f.title:SetTextColor(Theme:RGBA(solemn and T.SOLEMN.title or "titleGold"))
  f.title:SetShadowOffset(0, -1)
  f.text:SetTextColor(Theme:RGBA(words))
  f.who:SetTextColor(Theme:RGBA(words))
  f.go:SetTextColor(Theme:RGBA(solemn and T.SOLEMN.title or "goldText"))
end

-- Big moments (SPEC §6): a chapter unlocks, the journey is complete, and the session recap (M25). A larger banner
-- that stays longer; the first two with a sound (a fanfare after the group parted would be out of place).
T.BIG = { chapter = true, journey = true }
-- Every other banner one look, the dark slip (the owner's pick of the check of 29 Nov 2026, suggestion 4: "One banner
-- look"; Company's, the camp's and By the fire's wooden tag merged into it), the violet one for a solemn one; the big
-- gold banner for T.BIG. A slip is as wide as its words, from SLIP_MIN (shots 291, 302: twice as wide as them).
T.SLIP_MIN = 300
-- A kind with no icon of its own: the one named here (Company showed the hand-in scroll's: shot 194).
T.ICON_OF = { company = "heroes" }
T.SEAL_RIM = 74 -- the moment's seal's gold rim (the seal is 68)
T.POPUP = { invite = true } -- the toasts that are asks under Part of the game (Gatherings and votes have no toast)
T.LINES = 3 -- the text's lines on a banner
T.BIG_SOUND = 888 -- the game's level-up fanfare
T.SOUND = { chapter = true, journey = true }
-- U2 (the checks of 31 Oct and 1 Nov 2026): a chapter unlocked, the journey complete and the Endgame open show first
-- in the middle of the screen, like the game's Level Up banner, then slide up to the toasts' place.
T.MID = { chapter = true, journey = true }
T.MID_Y, T.MID_HOLD, T.SLIDE = 160, 2.5, 0.45
-- A solemn banner (a Fallen, the last shared life; SPEC §9): violet and silver instead of gold, a slower fade, longer
-- on screen, and the bell (ns.Sound).
-- A toast with answers (U109) stays this long unless answered or clicked away (the Inbox keeps it after).
T.ANSWER_HOLD = 600
T.SOLEMN = { hold = 5.5, fadeIn = 1, fadeOut = 2.2, edge = "8C7AA6", kicker = "D6CCE8", title = "E8E2F0" } -- (kicker: lighter, shot 214)

-- The big moments' gold and leather frame (our art, Media\MomentFrame, A9): one picture about 3.2 wide to 1 high,
-- stored stretched in a 1024 x 512 file. Drawn in five pieces across, so the corners and the gem keep their shape
-- and only the plain stretches between them grow: left corner, stretch, gem, stretch, right corner. Its opening (the
-- part between the borders) holds the banner; the borders lie over the banner's edge by OVERLAP pixels.
local FRAME = { aspect = 3.204, cuts = { 0, 0.12, 0.40, 0.60, 0.88, 1 }, top = 0.266, bottom = 0.75, left = 0.086,
  right = 0.906, OVERLAP = 10 }
T.FRAME = FRAME

function T:BuildFrame(f)
  local probe = f:CreateTexture(nil, "OVERLAY")
  if not probe:SetTexture(ns.MEDIA .. "MomentFrame") then probe:Hide(); return end
  f.frame = {}
  for i = 1, 5 do
    local t = i == 1 and probe or f:CreateTexture(nil, "OVERLAY")
    t:SetTexture(ns.MEDIA .. "MomentFrame")
    t:SetTexCoord(FRAME.cuts[i], FRAME.cuts[i + 1], 0, 1)
    t:Hide()
    f.frame[i] = t
  end
end

-- Lays the frame around a banner h high (or hides it). Returns true when it shows.
function T:LayoutFrame(f, show, h)
  if not f.frame then return false end
  for _, t in ipairs(f.frame) do t:SetShown(show) end
  if not show then f:SetClampRectInsets(0, 0, 0, 0); f.frameUp = 0; return false end
  local o, c = FRAME.OVERLAP, FRAME.cuts
  local H = (h - 2 * o) / (FRAME.bottom - FRAME.top)
  local unit = FRAME.aspect * H -- screen width of the whole picture at its own shape
  local up = FRAME.top * H - o
  f.frameUp = up
  local p = f.frame
  local function w(i) return (c[i + 1] - c[i]) * unit end
  for _, i in ipairs({ 1, 3, 5 }) do p[i]:SetSize(w(i), H) end
  p[1]:ClearAllPoints(); p[1]:SetPoint("TOPLEFT", f, "TOPLEFT", o - FRAME.left * unit, up)
  p[5]:ClearAllPoints(); p[5]:SetPoint("TOPRIGHT", f, "TOPRIGHT", (1 - FRAME.right) * unit - o, up)
  p[3]:ClearAllPoints(); p[3]:SetPoint("TOP", f, "TOP", 0, up)
  p[2]:ClearAllPoints(); p[2]:SetPoint("TOPLEFT", p[1], "TOPRIGHT"); p[2]:SetPoint("BOTTOMRIGHT", p[3], "BOTTOMLEFT")
  p[4]:ClearAllPoints(); p[4]:SetPoint("TOPLEFT", p[3], "TOPRIGHT"); p[4]:SetPoint("BOTTOMRIGHT", p[5], "BOTTOMLEFT")
  -- The banner stays on screen with its frame.
  local side = FRAME.left * unit - o
  f:SetClampRectInsets(-side, side, up, -((1 - FRAME.bottom) * H - o))
  return true
end

function T:Fill(t)
  local f = self.frame
  f:SetScale(ns.Window:BaseScale())
  local big = (t.kind ~= nil and self.BIG[t.kind] == true) or t.big == true
  -- A slip in both windows (T.SLIP_DARK); a moment's toast (U339) is a slip sealed in wax, its words the moment's.
  local slip = not big
  local fs =(big or (slip and t.torn ~= nil)) and ns.Fellowship:Current() or nil
  -- A moment's page (its words the moment's, a click opens Moments).
  local moment = slip and t.torn ~= nil and fs ~= nil and fs.journey ~= nil
  local title, text, who, go, kicker = t.title, t.text, t.who, t.go, t.kicker
  if moment then
    title, text, who, go, kicker = ns.Moments:Title(t.torn), ns.Moments:Text(fs, t.torn), nil, L.TOAST_MOMENT_GO, L.TOAST_MOMENT
  end
  -- (On a slip the brass corners in place of the gold frame a toast may ask for, the Ring; set before the text's width.)
  local framed = not slip and (big or (t.framed == true and t.solemn ~= true))
  -- (Only a moment's page has no place picture: the seal takes it.)
  local pictured = not big and not moment and t.dungeon ~= nil and self:SetPlace(f.place.tex, t.dungeon)
  f.place:SetShown(pictured)
  local most = big and 680 or (pictured and 640 or 560)
  local left = pictured and (self.PIC_PAD + self.PIC_W + 16) or 86
  -- More room on the right of a big one: its frame is thicker (the text ran into it; seen in the seventh check).
  local right = framed and 52 or 22
  f.title:SetFont(Theme.FONT_TITLE, big and 28 or 20, "")
  f.text:SetFont(Theme.FONT_BODY, big and 15 or 13, "")
  if f.text.SetMaxLines then f.text:SetMaxLines(T.LINES) end
  local kick = self:Kicker(t.kind, kicker, title)
  f.kicker:SetText(kick or ""); f.title:SetText(title or "")
  -- Show on map (U248): the quests the toast names on the world map; in combat their place goes to chat.
  local acts = t.actions or (t.map and { { L.DG_WAYPOINT, function() ns.QuestLists:Pin(nil, t.map.title or t.title, t.map) end } })
    or (t.quick and { t.quick })
  -- Where a click leads: on a slip a dark button after the answers; a big one's line in its corner.
  local goBtn = go ~= nil and not big
  f.goBtn:SetShown(goBtn)
  local row = 0 -- (the buttons' row: its width)
  for i, b in ipairs(f.acts) do
    local a = acts and acts[i]
    b:SetShown(a ~= nil)
    if a then b.fn = a[2]; b:SetLabel(a[1]); row = row + b:GetWidth() + 8 end
  end
  if goBtn then f.goBtn:SetLabel(go); row = row + f.goBtn:GetWidth() + 8 end
  -- As wide as its words (a slip; a big one keeps its width), the text wrapping at the most it may have.
  local w = most
  if not big then
    local function width(s) return (s:GetText() or "") ~= "" and math.ceil(s:GetUnboundedStringWidth()) or 0 end
    f.text:SetWidth(most - left - right); f.text:SetText(text or "")
    f.who:SetWidth(most - left - right); f.who:SetText(who or "")
    local need = math.max(width(f.title), width(f.kicker), width(f.text), who and width(f.who) or 0, row - 8)
    w = ns.Clamp(left + need + right, self.SLIP_MIN, most)
  end
  f.text:SetWidth(w - left - right)
  f.text:SetText(text or "")
  f.who:SetWidth(w - left - 22)
  f.who:SetText(who or "")
  f.who:SetShown(who ~= nil)
  -- Taller when the text takes more than one line, and for the line of who was there.
  local extra = math.max(0, math.ceil((f.text:GetStringHeight() or 0) - (big and 17 or 15)))
  if who then extra = extra + math.ceil(f.who:GetStringHeight() or 0) + 4 end
  f.go:SetText(go or "")
  -- (The buttons' row under the words: a moment's last line ran into "Open in the Chronicle", the check of 28 Nov 2026.)
  if acts or goBtn then extra = extra + 30 end
  local h = (big and 112 or 86) + extra
  -- With a picture the banner is as tall as it with its margins, and the words sit in the middle beside it.
  local top = 14
  if pictured and h < self.PIC_H + 2 * self.PIC_PAD then
    top = top + math.floor((self.PIC_H + 2 * self.PIC_PAD - h) / 2)
    h = self.PIC_H + 2 * self.PIC_PAD
  end
  -- No small caps (T.ECHO): the title takes their line, and the words move down by half of it, to the middle again.
  f.kicker:SetText("X")
  if not kick then top = top + math.floor((f.kicker:GetStringHeight() + 3) / 2) end
  f.kicker:ClearAllPoints(); f.kicker:SetPoint("TOPLEFT", left, -top)
  f.title:ClearAllPoints()
  if kick then f.title:SetPoint("TOPLEFT", f.kicker, "BOTTOMLEFT", 0, -3) else f.title:SetPoint("TOPLEFT", f.kicker, "TOPLEFT") end
  f:SetSize(w, h)
  -- (A big one is solemn only when it asks to be: a Fallen, U43.)
  local solemn = t.solemn == true and (not big or t.big == true)
  -- (One with answers stays until it is answered or clicked away.)
  f.hold:SetDuration(t.actions and T.ANSWER_HOLD or (big and 6 or (solemn and T.SOLEMN.hold or 3.05)))
  local x = 0
  for _, b in ipairs(f.acts) do
    if b:IsShown() then
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", f.who:IsShown() and f.who or f.text, "BOTTOMLEFT", x, -8)
      x = x + b:GetWidth() + 8
    end
  end
  if goBtn then f.goBtn:ClearAllPoints(); f.goBtn:SetPoint("TOPLEFT", f.who:IsShown() and f.who or f.text, "BOTTOMLEFT", x, -8) end
  f.fadeIn:SetDuration(solemn and T.SOLEMN.fadeIn or 0.35)
  f.fadeOut:SetDuration(solemn and T.SOLEMN.fadeOut or 0.8)
  f.big, f.solemn = big, solemn
  f.slipOn, f.tornOn = slip, moment
  for _, tex in ipairs(f.slip) do tex:SetShown(slip) end
  -- The frame takes the place of the thin gold border on big moments (decided 27 Oct 2026: the frame marks them as
  -- special; normal toasts keep the plain banner), and on a toast that asks for it (the Ring passing on; the check of
  -- 3 Nov 2026, 21:57).
  framed = self:LayoutFrame(f, framed, h)
  -- A solemn big one: the frame and the picture in the Fallen's violet and silver (U43).
  for _, tex in ipairs(f.frame or {}) do
    tex:SetDesaturated(solemn)
    if solemn then tex:SetVertexColor(0.8, 0.74, 0.92) else tex:SetVertexColor(1, 1, 1) end
  end
  f.glow:SetShown(not framed and not slip)
  local edge = solemn and T.SOLEMN.edge or "gold"
  f:SetBackdropBorderColor(Theme:RGBA(edge, (framed or slip) and 0 or 1))
  f.glow:SetBackdropBorderColor(Theme:RGBA(edge, 0.35))
  f.solemnBg:SetShown(solemn)
  f.kicker:SetTextColor(Theme:RGBA(solemn and T.SOLEMN.kicker or "gold"))
  -- The small capitals with a black shadow, so they read over a big banner's picture too ("THE JOURNEY" over its busy
  -- art, "HARDCORE FELLOWSHIP" grey on violet: the check of 29 Nov 2026, shots 214, 216).
  f.kicker:SetShadowOffset(1, -1); f.kicker:SetShadowColor(0, 0, 0, 1)
  f.title:SetTextColor(Theme:RGBA(solemn and T.SOLEMN.title or "goldText"))
  f.title:SetShadowOffset(0, -1)
  f.text:SetTextColor(Theme:RGBA("toastText")); f.who:SetTextColor(Theme:RGBA("toastText"))
  f.pic:SetShown(big); f.picFade:SetShown(big)
  if big then
    ns.Pages:SetChapterArt(f.pic, fs and ns.Pages:ArtOf(fs, ns.Journey:CurrentIndex(fs)), 676, 108, 0.45)
    f.pic:SetDesaturated(solemn)
    if solemn then
      f.pic:SetVertexColor(0.7, 0.62, 0.82)
      UI.SetGradient(f.picFade, "HORIZONTAL", { 0.05, 0.03, 0.08, 0.94 }, { 0.12, 0.08, 0.18, 0.35 })
    else
      f.pic:SetVertexColor(1, 1, 1)
      UI.SetGradient(f.picFade, "HORIZONTAL", { 0.07, 0.04, 0.02, 0.92 }, { 0.07, 0.04, 0.02, 0.25 })
    end
  end
  f.go:SetShown(go ~= nil and big)
  f.go:SetTextColor(Theme:RGBA(solemn and T.SOLEMN.title or "goldText"))
  -- Its own icon, else its kind's (also when the game does not have its own).
  if not (t.icon and UI.SetIcon(f.icon, t.icon)) then
    local own = T.ICON_OF[t.kind or ""]
    UI.SetIcon(f.icon, ns.ICONS["toast_" .. (t.kind or "default")] or (own and ns.ICONS[own]) or ns.ICONS.toast_default)
  end
  -- A big one's crest; a moment's page: the banner as a wax seal, its emblem pressed in (else the banner's crest).
  local seal = moment and f.hasSeal and not pictured
  f.crest:SetShown(fs ~= nil and (big or (moment and not seal and not pictured)))
  f.seal:SetShown(seal); f.sealRim:SetShown(seal); f.sealBack:SetShown(seal)
  -- The letter's red wax (Since you were away, ns.News.LETTER), not the banner's colour (the check of 29 Nov 2026,
  -- shot 290: a green seal on the slip beside the letter's red one).
  if seal then f.seal:SetVertexColor(unpack(ns.News.LETTER.wax)) end
  f.sealEmblem:Set(seal and fs.emblem or nil)
  local badge = not f.crest:IsShown() and not pictured and not seal
  -- (On a slip the brass ring takes the disc's place, when the ring's picture is there.)
  local ring = badge and slip and f.hasRing
  f.icon:SetShown(badge); f.disc:SetShown(badge and not ring); f.ring:SetShown(ring)
  if f.crest:IsShown() then f.crest:Set(fs.color, fs.emblem) end
  f.kicker:SetText(kick or "")
  f.kicker:SetShown(kick ~= nil)
  f.title:SetText(title or "")
  f.text:SetText(text or "")
  self:PaintSlip()
end

-- A click on the banner: it goes, and the book opens at its page (when it has one). page may be a function that
-- opens what the toast is about (the share window after an invite got no answer).
function T:Click()
  local f, t = self.frame, self.current
  self.mid = nil
  local page = t and (f.tornOn and "moments" or t.page)
  f.anim:Stop(); f:Hide()
  if not (page and ns.Fellowship:Current()) then return end
  local left = ns.Watch:Leave() -- (a toast is about your own fellowship)
  local W = ns.Window
  if type(page) ~= "function" then
    W:Open(page)
    -- (A moment's page opens at that moment, U339: after W:Open, which opens a page at its top.)
    local pf = page == "moments" and W.pageFrames.moments
    if pf then pf.sel = t.torn.id; W:Refresh() end
    return
  end
  local drawn = W.drawn
  page()
  -- (A page of its own that draws nothing, such as the share box's overlay, left the tour's sample under it as yours:
  -- the review of 25 Nov 2026. One that draws, a dungeon's page, is not drawn twice.)
  if left and W:IsOpen() and W.drawn == drawn then W:Refresh() end
end

-- The end of a drag: the place is kept, then the toast shows its time again, or the one that came meanwhile shows.
function T:Drop()
  if not self.dragging then return end
  self.dragging, self.mid = nil, nil
  local f = self.frame
  f:StopMovingOrSizing()
  local point, _, rel, x, y = f:GetPoint()
  ns.char.toastPos = { point = point, rel = rel, x = x, y = y }
  if self.moving then return end
  local t = self.waiting
  self.waiting = nil
  if t then return self:Show(t) end
  -- (Fill sets the fade-in again for the next toast.)
  f.fadeIn:SetDuration(0); f.anim:Play()
end

-- A toast that waits for an answer is up (an invitation, a share).
function T:Waiting()
  local c, f = self.current, self.frame
  return (c and c.actions and f and f:IsShown() and not (c.still and not c.still())) and true or false
end

T.AFTER_MAX = 5

-- Once the banner goes: the next ask of Part of the game first (§10.7), then the toasts that waited for an answered
-- one (U109), oldest first (the review of 24 Nov 2026: both at once put the waiting ones back at the end of the line
-- behind each ask, in a new order every time).
function T:Next()
  if not self.frame or self.frame:IsShown() or self.moving then return end
  local GW = ns.GameWays
  if GW and GW:ShowNext() then return end
  local t = self.after and table.remove(self.after, 1)
  -- (One answered elsewhere while it waited goes: the next.)
  while t and t.still and not t.still() do t = table.remove(self.after, 1) end
  if t then self:Show(t) end
end

-- A drag the game never ended (the button let go where the game did not see it) is a drop now (code review of 1.3.0);
-- fresh: a new toast comes, so the one that waited for the drop does not show.
function T:Unstick(fresh)
  if self.dragging and IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
    if fresh then self.waiting = nil end
    self:Drop()
  end
end

function T:Show(t)
  local f = self:Build()
  if self.moving then return end
  self:Unstick(true)
  -- While one is dragged a new toast would fade and hide it under the mouse: the newest waits for the drop (as
  -- toasts replace each other, only the newest).
  if self.dragging then self.waiting = t return end
  -- An invitation or a share waiting for its answer (U109, U178) is not replaced: toasts without answers wait until it
  -- goes (answered, clicked away or faded), the newest AFTER_MAX (review of 1.7.0: a share left up for a whole run
  -- kept only the last, and a cap warning was lost). An ask (§10.7) waits for nothing else's answers either. A big
  -- moment up is not replaced by a smaller one either (the check of 27 Nov 2026: Chapter III unlocked was gone at once
  -- under "Hand in your quests", which the same unlock set off): it waits too, but for Settings' examples.
  local bigUp = f:IsShown() and f.big and not (self.BIG[t.kind] or t.big or t.example)
  if bigUp or (not t.actions or (self.current and self.current.ask)) and self:Waiting() then
    self.after = self.after or {}
    table.insert(self.after, t)
    -- (Past AFTER_MAX the oldest goes, a big moment and one with answers last: a chapter unlocked outlasts the small
    -- ones behind asks, and an invitation that waits behind a big moment is not lost; code review of 27 Nov 2026.)
    if #self.after > self.AFTER_MAX then
      local drop = 1
      for i, x in ipairs(self.after) do if not (self.BIG[x.kind] or x.big or x.actions) then drop = i break end end
      table.remove(self.after, drop)
    end
    return
  end
  self:Fill(t)
  self.current = t
  local calm = Settings:Get("reduce") -- (only an example gets here then: no fade and no slide)
  if calm then f.fadeIn:SetDuration(0) end
  self:Settle(f, not calm and (self.MID[t.kind] == true or t.big == true))
  self.shownCount = self.shownCount + 1
  f:SetAlpha(1)
  f:Show()
  f.anim:Stop()
  f.anim:Play()
  if f.big and T.SOUND[t.kind] and PlaySound then PlaySound(T.BIG_SOUND, "Master") end
  -- A solemn one tolls the bell once (Settings → Sounds turns it off).
  if f.solemn then ns.Sound("bell") end
  if t.sound then ns.Sound(t.sound) end
end

-- A big moment starts in the middle of the screen and, after MID_HOLD, slides to the toasts' place (a click or a drag
-- ends that; another toast waits for it, T:Show); any other toast shows at the place at once.
function T:Settle(f, mid)
  f:SetScript("OnUpdate", nil)
  local token = mid and {} or nil
  self.mid = token
  if not mid then return self:Place() end
  f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", 0, self.MID_Y)
  ns.After(self.MID_HOLD, function()
    if self.mid ~= token or not f:IsShown() then return end
    -- Where the place puts its centre, as an offset from the screen's centre in the banner's own scale.
    local k = UIParent:GetEffectiveScale() / f:GetEffectiveScale()
    local ux, uy = UIParent:GetCenter()
    self:Place()
    local x1, y1 = f:GetCenter()
    local dx, dy, t0 = x1 - ux * k, y1 - uy * k - self.MID_Y, GetTime()
    f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", 0, self.MID_Y)
    f:SetScript("OnUpdate", function()
      local p = math.min(1, (GetTime() - t0) / self.SLIDE)
      if self.mid ~= token or p >= 1 then
        f:SetScript("OnUpdate", nil)
        if self.mid == token then self.mid = nil; self:Place() end
        return
      end
      p = 1 - (1 - p) * (1 - p)
      f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", dx * p, self.MID_Y + dy * p)
    end)
  end)
end

ns:On("LOGIN", function() Combat:AfterCombat(function() T:Build() end) end)

-- Answered elsewhere (the Join page, the Inbox; Ask to group up's on HEROES): the toast with answers goes, and what
-- waited shows.
function T:Still()
  local c, f = self.current, self.frame
  if f and f:IsShown() and c and c.still and not c.still() then f.anim:Stop(); f:Hide() end
end
ns:On("FELLOWSHIP", function() T:Still() end)
ns:On("HEROES", function() T:Still() end)
