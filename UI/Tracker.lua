-- The tracker (M22, SPEC §5): a small panel on the screen, outside the book, like the game's quest tracker. It shows
-- the chapter, its status, where you stand, the next step, who is online and the next Gathering, so the book need
-- not be opened to know what to do. Drag it by its title, or by any line with Ctrl held; click the title to fold it to
-- one line; click a line to open the book there. Settings → Tracker turns it off. Built at login, out of combat (it is
-- not a secure frame, so it shows and updates during combat too).
-- Under the game's quest tracker (Settings, on by default; the owner, 2 Nov 2026): one more section under the
-- game's quest list, with the game's own section header and fold button, its fonts and its background. A real
-- section of the game's tracker would taint it (its quest item buttons then fail in combat), so this is our own
-- frame anchored under it and following it with hooks only: nothing of the game's tracker is changed. Also with
-- ForeverCore (U260): since its 1.15.0 the quests are in the game's tracker again and its column sits beside it.
-- shortcut: a ForeverCore before 1.15 that shows its own quest list hides the game's tracker, and ours then sits where
-- that tracker stood, over the list; CurseForge moves players to 1.15, so nothing is done for it.
-- With Window: Book (U336), the panel is a page of the book (parchment in a thin leather edge with the cover's brass
-- corners, its words in ink), and folded it is a small closed book with a short ribbon under it: a click on the book
-- opens the book, which grows out of it (U341), the ribbon unfolds the lines.
local _, ns = ...
local L = ns.L
local UI, Theme, Combat, Settings = ns.UI, ns.Theme, ns.Combat, ns.Settings
-- 280 wide and a short title ("II · The Wailing and the Wolf"): "Chapter 2: The Wailing and th..." was cut off.
-- (Narrower, nearer a page's shape: the owner after the check of 29 Nov 2026, shot 229, "Make the tracker more like page. Now
-- it's to wide"; it was 280. At 244 the row of icons still fits one line; the status and its clears wrap sooner.)
local TK = { WIDTH = 244, EVERY = 30, SOON = 24 * 3600 }
ns.Tracker = TK
-- Each line's icon (U13): the book's own painted icons for what the line is about.
TK.ICON = 14
TK.LINE_ICONS = { status = "chapter", you = "heroes", next = "overview", early = "toast_dquest", clears = "toast_clear", run = "raids",
  quests = "quests", fire = "campfire", online = "characters", gather = "gatherings", duel = "tourney", inbox = "inbox" }
-- Who is online, the next Gathering, your duel and the inbox: one row of small icons, each with a short count, its
-- full line as its tooltip (U307, the check review of 22 Nov 2026: they were four lines of seven). 8 apart: at 12 the
-- inbox's count went alone onto a second line (the check of 29 Nov 2026 19:18, shots 174, 230, 287).
TK.ROW, TK.ROW_GAP = { online = true, gather = true, duel = true, inbox = true }, 8
-- The title: a long chapter name in a smaller size (TITLE, then TITLE_SMALL) rather than cut ("III · The Wailing and
-- the...", the same shots).
TK.TITLE, TK.TITLE_SMALL = 13, 11
-- Docked under the game's tracker: the game's section header (26 high), how far its background reaches left of its
-- sections (when the game cannot say), how dark our background is at the game's Opacity 100%, and the game's line
-- colours, one step brighter so they read over the world without a background (the owner, 2 Nov 2026: the grey and
-- the blue were hard to see over grass): white lines, light grey for the quieter ones, gold lines in the game's gold.
TK.DOCK_TEMPLATE, TK.DOCK_HEAD, TK.DOCK_X, TK.DOCK_SHADE = "ObjectiveTrackerModuleHeaderTemplate", 26, 30, 0.75
TK.DOCK_COLORS = { toastText = { 1, 1, 1 }, muted = { 0.8, 0.8, 0.8 }, goldText = { 1, 0.82, 0 } }
-- The chapter's status in the game's own bright colours, by stage (the book's are dark, for its paper; its blue was
-- hard to read over the world): the game's yellow while levelling together, orange below the floor, green when the
-- dungeons are open or the chapter is done, grey before it starts.
TK.STATUS_COLORS = { level = { 1, 0.82, 0 }, milestones = { 1, 0.82, 0 }, floor = { 1, 0.5, 0.25 }, run = { 0.25, 1, 0.25 },
  done = { 0.25, 1, 0.25 }, ["end"] = { 0.25, 1, 0.25 }, later = { 0.75, 0.75, 0.75 } }
-- In Book (U336; the owner after the check of 29 Nov 2026, note 232: as a page it "distracts you from the world. I
-- actually think a translucent one is better. But maybe the top is like a book laying on a side"): its lines on a
-- see-through dark ground (BOOK_SHADE), in the panel's light words with a shadow, and its title on a closed book lying
-- on its side, the cover's leather as a spine SPINE_H high with the cover's brass at its ends. The small closed book:
-- as wide as the closed cover the window flies to (U341), its ribbon showing this much under it.
TK.BOOK_SHADE, TK.SPINE_H = 0.55, 30
TK.BOOK_W, TK.TAB = 90, 26

-- Its place, kept by the corner nearest the screen's edges: the top one in the screen's upper half, the bottom one in
-- the lower, the right one in its right half, so it grows away from the edges, toward the screen's middle, as lines
-- come and go and as the small closed book opens. (Kept by its top low on the screen, it grew down behind the game's
-- bag bar: #230 of the check of 28 Nov 2026 12:03. Kept by its left at the right, the folded book opened past the
-- screen's edge and was pushed back in: the owner during the check of 30 Nov 2026, picked "Opens away from its edge".)
-- A place kept by its top or its left before then, in the lower or the right half, turns to where the tracker ends now.
local function corner(f)
  local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
  if not (l and r and t and b) then return nil end
  local low, right = (t + b) / 2 < UIParent:GetHeight() / 2, (l + r) / 2 > UIParent:GetWidth() / 2
  return { point = (low and "BOTTOM" or "TOP") .. (right and "RIGHT" or "LEFT"), rel = "BOTTOMLEFT", x = right and r or l,
    y = low and b or t }
end

local function place(f)
  f:ClearAllPoints()
  local p = ns.char.trackerPos
  local w, h = f:GetWidth() or 0, f:GetHeight() or 0
  -- (Only a place kept from the screen's bottom left, as corner() keeps it.)
  if p and p.point and p.x and p.y and h > 1 and p.rel == "BOTTOMLEFT" then
    local v, s, x, y = p.point:find("^BOTTOM") and "BOTTOM" or "TOP", p.point:find("RIGHT$") and "RIGHT" or "LEFT", p.x, p.y
    if s == "LEFT" and x + w / 2 > UIParent:GetWidth() / 2 then s, x = "RIGHT", x + w end
    if v == "TOP" and y - h / 2 < UIParent:GetHeight() / 2 then v, y = "BOTTOM", y - h end
    if v .. s ~= p.point then
      p = { point = v .. s, rel = "BOTTOMLEFT", x = x, y = y }
      ns.char.trackerPos = p
    end
  end
  if p and p.point then f:SetPoint(p.point, UIParent, p.rel or p.point, p.x or 0, p.y or 0)
  -- Under the minimap's height: at -260 it lay over the minimap's left edge (seen in the check, 29 Oct 2026).
  else f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -240, -390) end
end

function TK:Build()
  if self.frame then return self.frame end
  local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
  f:SetWidth(self.WIDTH)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:SetBackdrop({ bgFile = ns.WHITE, edgeFile = ns.WHITE, edgeSize = 1 })
  Theme:Backdrop(f, "dark", 0.72, "gold", 0.55)
  -- The title bar: crest, chapter, fold mark. Drag to move, click to fold.
  local bar = CreateFrame("Button", nil, f)
  bar:SetPoint("TOPLEFT"); bar:SetPoint("TOPRIGHT"); bar:SetHeight(30)
  bar:SetFrameLevel(f:GetFrameLevel() + 3) -- (over the spine, Book's)
  TK:Draggable(bar, true) -- (the title: no Ctrl needed)
  bar:SetScript("OnClick", function() TK:SetFolded(not ns.char.trackerFolded) end)
  -- How to move it, for players who look for it as in Questie (U92).
  UI.Tooltip(bar, L.TRACKER_MOVE_TIP)
  local shade = UI.GradientTex(bar, "BACKGROUND", "VERTICAL", { "band2", 0.9 }, { "band1", 0.9 })
  shade:SetPoint("TOPLEFT", 1, -1); shade:SetPoint("BOTTOMRIGHT", -1, 0)
  f.barShade = shade
  f.crest = UI.Crest(bar, 20, 24)
  f.crest:SetPoint("LEFT", 6, 0)
  f.title = UI.Text(bar, self.TITLE, "goldText", "title")
  f.title:SetPoint("LEFT", 36, 0); f.title:SetWidth(self.WIDTH - 60)
  f.title:SetShadowOffset(1, -1); f.title:SetShadowColor(0, 0, 0, 1)
  f.fold = UI.Text(bar, 13, "gold", "title", "CENTER")
  f.fold:SetPoint("RIGHT", -8, 0)
  f.bar = bar
  -- Your XP toward the next level: a slim bar under the title (Settings: "Your XP bar").
  f.xp = CreateFrame("StatusBar", nil, f)
  f.xp:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 1, 0); f.xp:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", -1, 0)
  f.xp:SetHeight(3)
  f.xp:SetStatusBarTexture(ns.WHITE)
  f.xp:SetMinMaxValues(0, 1)
  Theme:Register(function() f.xp:SetStatusBarColor(Theme:RGBA("gold", 0.9)) end)
  f.xp.bg = f.xp:CreateTexture(nil, "BACKGROUND")
  f.xp.bg:SetAllPoints(); f.xp.bg:SetColorTexture(0, 0, 0, 0.6)
  -- The lines: { key, size, role, page }. A click opens the book on the page the line is about.
  f.lines = {}
  -- ("stop": where to stop questing, red, under your little bar and in line with your words; no icon of its own.)
  for i, spec in ipairs({ { "status", 12, nil, "chapter" }, { "you", 12, "toastText", "overview" }, { "stop", 12, nil, "overview" },
    { "next", 12, "toastText", "overview" }, { "early", 11, "goldText", "dungeon" }, { "early2", 11, "goldText", "dungeon" },
    { "early3", 11, "goldText", "dungeon" }, { "clears", 11, "toastText", "chapter" }, { "run", 12, "goldText", "chapter" },
    { "fire", 12, "goldText", "fire" },
    { "quests", 11, "toastText", "quests" }, { "online", 11, "muted", "heroes" }, { "gather", 11, "muted", "gatherings" },
    { "duel", 11, "goldText", "tourney" }, { "inbox", 11, "goldText", "inbox" } }) do
    local b = CreateFrame("Button", nil, f)
    b:SetWidth(self.WIDTH - 20)
    -- Each line's small round icon in front (U13, 31 Oct 2026: the tracker read as a block of small text).
    b.icon = UI.Round(b, "ARTWORK", TK.ICON)
    b.icon:SetPoint("TOPLEFT", 0, -1)
    -- (Where to stop and For the journey's second and third lines stand in line with the words above them.)
    local inLine = spec[1] == "stop" or spec[1] == "early2" or spec[1] == "early3"
    b.hasIcon = not inLine and UI.SetIcon(b.icon, ns.ICONS[TK.LINE_ICONS[spec[1]] or "toast_default"])
    b.icon:SetShown(b.hasIcon)
    b.row = TK.ROW[spec[1]]
    local indent = (b.hasIcon or inLine) and TK.ICON + (b.row and 4 or 6) or 0
    b.indent = indent
    b.text = UI.WrapText(b, spec[2], spec[3], self.WIDTH - 20 - indent, "body")
    b.text:SetPoint("TOPLEFT", indent, 0)
    if b.row then
      b.text:SetWordWrap(false)
      b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT")
      b.text:ClearAllPoints(); b.text:SetPoint("LEFT", indent, 0)
      UI.Tooltip(b, function() return TK:RowTip(b.key) end)
    end
    b.key, b.page, b.role, b.font = spec[1], spec[4], spec[3], { b.text:GetFont() }
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(); hl:SetColorTexture(1, 0.85, 0.45, 0.08)
    b:SetScript("OnClick", function()
      -- (Someone up for company, U274: the online line invites them.)
      if b.key == "online" and TK.invite and #TK.invite > 0 then return ns.Together:Invite(TK.invite) end
      if b.key == "quests" and TK.near then return ns.Together:Invite(TK.near) end
      ns.Watch:Leave() -- (the tracker is yours: your own pages, not another character's)
      if b.page == "inbox" then ns.Window:OpenPanel("inbox")
      elseif b.page == "fire" then ns.FiresideUI:Enter()
      elseif b.page == "dungeon" then
        -- For the journey: a dungeon quest opens on its Dungeon page, a goal on the Chapter page.
        local t = TK.journey and TK.journey[b.key == "early" and 1 or b.key == "early2" and 2 or 3]
        if t and t.key then ns.DungeonPage:Open(t.key, t.id, t.k) elseif t then ns.Window:Open("chapter") end
      else ns.Window:Open(b.page) end
    end)
    TK:Draggable(b)
    f.lines[i] = b
    -- Up for company (U274): your own tick at the online line's right; the line's tip names whom a click invites.
    if spec[1] == "online" then
      b.company = CreateFrame("Button", nil, b)
      b.company:SetSize(16, 16); b.company:SetPoint("TOPRIGHT", 0, 1)
      b.company.icon = b.company:CreateTexture(nil, "ARTWORK")
      b.company.icon:SetAllPoints()
      b.company.hasArt = b.company.icon:SetTexture(ns.Together.COMPANY_ICON) ~= false
      b.company:SetScript("OnClick", function() ns.Together:SetCompany(not ns.Together.company) end)
      UI.Tooltip(b.company, function() return ns.Together.company and L.COMPANY_ON_TIP or L.COMPANY_OFF_TIP end)
    end
  end
  -- Under "you": a little bar to the floor (below it, red) or from the floor to the cap (U13).
  f.floorBar = UI.Bar(f, 6)
  f.floorBar:Hide()
  -- Window: Book: the closed book lying on its side across the top (TK.SPINE_H): the cover's leather, its top and
  -- bottom bands meeting in the middle, and the cover's brass on its four corners (shown in Book only: f.page, its
  -- pieces).
  local B = ns.Book
  local spine = CreateFrame("Frame", nil, f)
  spine:SetPoint("TOPLEFT"); spine:SetPoint("TOPRIGHT"); spine:SetHeight(self.SPINE_H)
  spine:SetFrameLevel(f:GetFrameLevel() + 2)
  f.spine = spine
  f.page = {}
  for _, t in ipairs(B.Nine(spine, ns.MEDIA .. "BookCover", B.COVER_CUT, self.SPINE_H / 2, "BORDER", 1) or {}) do B.Leather(t); f.page[#f.page + 1] = t end
  for _, t in ipairs(B.Nine(spine, ns.MEDIA .. "BookCoverBrass", B.COVER_CUT, 16, "ARTWORK", 7, true) or {}) do f.page[#f.page + 1] = t end
  -- (Without the cover's picture: a band of the leather's colour.)
  if #f.page == 0 then
    local band = spine:CreateTexture(nil, "BORDER")
    band:SetAllPoints(); band:SetColorTexture(0.2, 0.12, 0.07, 1)
    f.page[1] = band
  end
  -- Folded in Book: the small closed book (the banner in its ring, the chapter's number under it). A click opens the
  -- book; dragged, it moves.
  local cover = CreateFrame("Button", nil, f)
  cover:SetFrameLevel(f:GetFrameLevel() + 4)
  cover:SetPoint("TOPLEFT")
  cover.front = B:Front(cover, self.BOOK_W, 14)
  cover.front:SetPoint("TOPLEFT")
  cover:SetSize(cover.front:GetSize())
  cover:SetScript("OnClick", function() ns.Watch:Leave(); ns.Window:Open() end)
  TK:Draggable(cover, true)
  UI.Tooltip(cover, function() return (TK.content and (TK.content.title .. "\n") or "") .. L.TRACKER_BOOK_TIP end)
  cover:Hide()
  f.cover = cover
  -- Its ribbon, hanging from between the pages: a click unfolds the lines.
  local tab = CreateFrame("Button", nil, f)
  tab:SetFrameLevel(f:GetFrameLevel() + 2)
  tab:SetSize(18, 36)
  tab:SetPoint("TOP", cover, "BOTTOMLEFT", self.BOOK_W * 0.7, 36 - self.TAB)
  tab.cloth = tab:CreateTexture(nil, "ARTWORK")
  tab.cloth:SetAllPoints()
  if tab.cloth:SetTexture(ns.MEDIA .. "BookRibbon") == false then tab.cloth:SetColorTexture(1, 1, 1) else B.Hang(tab.cloth, 0.5) end
  B.Dye(tab.cloth, "journey")
  local thl = tab:CreateTexture(nil, "HIGHLIGHT")
  thl:SetAllPoints(); thl:SetColorTexture(1, 0.9, 0.7, 0.18)
  tab:SetScript("OnClick", function() TK:SetFolded(false) end)
  TK:Draggable(tab, true)
  UI.Tooltip(tab, L.TRACKER_UNFOLD)
  tab:Hide()
  f.tab = tab
  -- Hidden mode (Settings): a light check of whether the mouse is over the tracker's place, a few times a second
  -- (its lines take the mouse too, so OnEnter/OnLeave of the frame alone flicker; and an invisible tracker takes no
  -- clicks, so the mouse falls through to the world).
  f.hoverCheck = 0
  f:SetScript("OnUpdate", function(_, elapsed)
    if not Settings:Get("trackerHover") then return end
    f.hoverCheck = f.hoverCheck + elapsed
    if f.hoverCheck < 0.1 then return end
    f.hoverCheck = 0
    local over = f:IsMouseOver() and true or false
    if over ~= f.over then f.over = over; TK:Refresh() end
  end)
  f:SetScript("OnHide", function() TK:DragCut() end)
  f:Hide()
  self.frame = f
  place(f)
  -- After the panel's colours above (painters run in order): docked, its own look comes back after every repaint.
  Theme:Register(function() TK:Paint() end)
  if Settings:Get("trackerDock") then self:BuildDock() end
  return f
end

-- Moving it (the owner, 7 Nov 2026: "by holding down CTRL", as Questie's tracker): the panel by its title; with Ctrl
-- held, by any line or the docked header too. Dragged away from under the game's tracker, it becomes its own panel
-- where it is dropped (Settings → Under the game's quest tracker docks it again).
function TK:Draggable(w, noCtrl)
  w:RegisterForDrag("LeftButton")
  w:SetScript("OnDragStart", function()
    -- (Set at every start: one left over from a drag the game never ended must not turn a Ctrl drag into a click.)
    w.pressed = not (noCtrl or IsControlKeyDown()) or nil
    if w.pressed then return end
    TK.moving = true
    -- Docked, it hangs from the game's tracker: it is let go of that first, where it is.
    local fr = TK.frame
    local x, y = fr:GetLeft(), fr:GetTop()
    fr:ClearAllPoints(); fr:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    fr:StartMoving()
  end)
  -- A click that moves a little starts a drag, and after one the game sends no OnClick: without Ctrl it was a click,
  -- so let go over the line it is one (code review of 1.3.0: such a click opened nothing).
  w:SetScript("OnDragStop", function()
    if not w.pressed then return TK:StopMove() end
    w.pressed = nil
    local click = w:GetScript("OnClick")
    if click and w:IsMouseOver() then click(w, "LeftButton") end
  end)
end

function TK:StopMove()
  if not self.moving then return end
  self.moving = nil
  local fr = self.frame
  fr:StopMovingOrSizing()
  ns.char.trackerPos = corner(fr) or ns.char.trackerPos
  if not self:Docked() then return self:Place() end
  Settings:Set("trackerDock", false)
  -- (An open Settings page shows the box turned off.)
  ns.Window:Refresh()
end

-- Hidden while dragged (combat with "Hide in combat", the game's tracker folded): the drag is let go, back in its place.
function TK:DragCut()
  if not self.moving then return end
  self.moving = nil
  self.frame:StopMovingOrSizing()
  self:Place()
end

-- The game's quest tracker (Blizzard_ObjectiveTracker, the same in Forever), when it has the parts we sit under: its
-- background (NineSlice) and its header. nil in a client without them: the panel then stays where it is.
function TK:GameTracker()
  local ot = ObjectiveTrackerFrame
  if type(ot) == "table" and ot.NineSlice and ot.Header and ot.IsCollapsed then return ot end
  return nil
end

-- Our section's header: our own copy of the game's section header. Made the first time it is wanted, out of combat;
-- then the hooks that follow the game's tracker (observed only: it is never written to).
function TK:BuildDock()
  local fr, ot = self.frame, self:GameTracker()
  if not fr or fr.dock or fr.noDock or not ot or (InCombatLockdown and InCombatLockdown()) then return end
  if not (C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo(self.DOCK_TEMPLATE)) then return end
  local head = CreateFrame("Frame", nil, fr, self.DOCK_TEMPLATE)
  head:Hide()
  -- A header made differently: the panel stays, and no new header is made at every refresh (code review, 2 Nov 2026).
  if not (head.Text and head.MinimizeButton and head.SetCollapsed) then fr.noDock = true return end
  head:SetPoint("TOPLEFT")
  local function fold() TK:SetFolded(not ns.char.trackerFolded) end
  head.MinimizeButton:SetScript("OnClick", fold)
  -- The title folds it too, like the panel's title bar.
  head.click = CreateFrame("Button", nil, head)
  head.click:SetPoint("TOPLEFT"); head.click:SetPoint("BOTTOMRIGHT", -24, 0)
  head.click:SetScript("OnClick", fold)
  self:Draggable(head.click)
  UI.Tooltip(head.click, L.TRACKER_MOVE_TIP_DOCK)
  fr.dock = head
  -- The game's tracker shown or hidden: ours fades in at its new place instead of jumping (the owner, 6 Nov 2026).
  fr.fadeIn = fr:CreateAnimationGroup()
  local a = fr.fadeIn:CreateAnimation("Alpha")
  a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.3)
  local function follow() TK:Follow() end
  hooksecurefunc(ot, "SetCollapsed", function() if TK:Docked() then TK:Refresh() end end)
  ot:HookScript("OnShow", follow); ot:HookScript("OnHide", follow)
  ot.NineSlice:HookScript("OnShow", follow); ot.NineSlice:HookScript("OnHide", follow)
  -- Its list grown or shrunk: the room left under it too (TK:Room).
  ot.NineSlice:HookScript("OnSizeChanged", function() if TK:Docked() then TK:RefreshSoon() end end)
  -- Given its place (Edit Mode, after a login): ours goes under it, a frame later when its place can be read (once
  -- for a burst of moves).
  hooksecurefunc(ot, "SetPoint", function()
    if not (TK:Docked() and fr.waiting) or fr.placeSoon then return end
    fr.placeSoon = true
    ns.After(0, function() fr.placeSoon = nil; TK:Place() end)
  end)
  -- Edit Mode's Opacity and Text Size for the game's tracker: ours follows them (the lines' heights change with the
  -- text size).
  for _, method in ipairs({ "SetOpacity", "SetTextSize" }) do
    if ObjectiveTrackerManager and ObjectiveTrackerManager[method] then
      hooksecurefunc(ObjectiveTrackerManager, method, function() if TK:Docked() then TK:Refresh() end end)
    end
  end
end

-- Docked, after the game's tracker showed or hid: placed again, faded in (not when hidden, nor with Reduce effects).
-- TK.fadedAt: when it last faded (the self-test reads it).
function TK:Follow()
  local fr = self.frame
  if not self:Docked() then return end
  self:Place()
  if fr:IsShown() and not fr.invisible and not Settings:Get("reduce") then
    fr.fadeIn:Stop(); fr.fadeIn:Play(); self.fadedAt = GetTime()
  end
end

-- Under the game's quest tracker now: asked for in Settings, and the game's tracker is there to sit under.
function TK:Docked()
  return Settings:Get("trackerDock") == true and self.frame ~= nil and self.frame.dock ~= nil and self:GameTracker() ~= nil
end

function TK:DockWidth()
  local w = self:GameTracker():GetWidth()
  return (w and w >= 200 and w <= 400) and math.floor(w + 0.5) or 260
end

-- How tall the docked tracker may be, in its own units: from where it hangs (its anchor, not where the screen's edge
-- may have pushed it) down to the top of the game's bag bar and micro menu where they stand across it, else to the
-- screen's foot. Only a bar wholly above the tracker is left out (as a micro menu moved to the screen's top: the review
-- of b67dc88); one whose top the game's list already reaches past still counts (the review of ec2f0a8), and the room
-- is then below 0. nil while its place is not known. (The states: tests/test_tracker.lua.)
TK.FLOORS = { "BagsBar", "MicroMenuContainer", "MicroButtonAndBagsBar", "MainMenuBarBackpackButton" }
function TK:Room()
  local fr = self.frame
  local _, rel, relPoint, _, y = fr:GetPoint(1)
  local rb = relPoint == "BOTTOMLEFT" and type(rel) == "table" and rel.GetBottom and rel:GetBottom()
  -- (Across from the game's list we hang under, which shows: a hidden frame of ours may have no place in the game, and
  -- read so, the tracker left out for want of room came back full height at the next refresh; the review of 370cbf5.)
  local s = fr:GetEffectiveScale()
  local rs = rb and rel:GetEffectiveScale() / s
  local l, r = rb and rel:GetLeft(), rb and rel:GetRight()
  if not (rb and l and r) then return nil end
  l, r = l * rs, r * rs
  local top, floor = rb * rs + (y or 0), 0
  for _, name in ipairs(self.FLOORS) do
    local x = rawget(_G, name)
    if type(x) == "table" and x.IsVisible and x:IsVisible() then
      local xs, xt, xb, xl, xr = x:GetEffectiveScale(), x:GetTop(), x:GetBottom(), x:GetLeft(), x:GetRight()
      local t, b = xt and xt * xs / s, xb and xb * xs / s
      if t and b and xl and xr and b < top and xl * xs < r * s and xr * xs > l * s then floor = math.max(floor, t) end
    end
  end
  return top - floor
end

-- Where the tracker is: its own place, or docked right under the game's quest list (where its background ends; under
-- its header when the list is empty, as in Edit Mode; in its place when the game's tracker is hidden). Anchored to the
-- game's tracker, so it follows it as it grows, shrinks and moves.
function TK:Place()
  local fr = self.frame
  -- (Not while it is dragged: anchored again to the game's tracker, it jumped from under the mouse.)
  if not fr or self.moving then return end
  fr.waiting = nil
  if not self:Docked() then place(fr) return end
  local ot = self:GameTracker()
  fr:ClearAllPoints()
  -- With no quests the game hides its tracker, and its layout then leaves it without a place: anchored to it, ours
  -- went to the top left corner of the screen (the owner, 6 Nov 2026). It stays where the game's tracker last stood
  -- (kept per character, for a login without quests), else in its own place.
  local left, top = ot:GetLeft(), ot:GetTop()
  if ot:IsVisible() and left and top then
    local s = ot:GetEffectiveScale() / UIParent:GetEffectiveScale()
    ns.char.trackerDockAt = { math.floor(left * s + 0.5), math.floor(top * s + 0.5) }
  end
  -- Waiting there, it goes under the game's tracker once that has a place: after a login the game lays it out after
  -- us, and ours stayed on its header (the owner, 21 Nov 2026).
  fr.waiting = not ot:IsVisible() or not left or nil
  if fr.waiting then
    local at = ns.char.trackerDockAt
    if at then fr:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1], at[2]) else place(fr) end
  elseif ot.NineSlice:IsShown() then
    local a, b = ot:GetLeft(), ot.NineSlice:GetLeft()
    fr:SetPoint("TOPLEFT", ot.NineSlice, "BOTTOMLEFT", (a and b) and (a - b) or self.DOCK_X, 0)
  else
    fr:SetPoint("TOPLEFT", ot.Header, "BOTTOMLEFT", 0, -4)
  end
end

-- The look for where it is (look): our panel ("panel": title bar, crest, dark box with a gold edge, the book's fonts),
-- a page of the book ("book", Window: Book, U336) or the game's section ("dock": its header, its fonts, no edge). Run
-- when it moves from one to another.
function TK:Restyle(look)
  local fr = self.frame
  local docked, book = look == "dock", look == "book"
  local head = docked and fr.dock or fr.bar
  if fr.dock then fr.dock:SetShown(docked) end
  fr:SetFrameStrata(docked and "LOW" or "MEDIUM")
  fr:SetWidth(docked and self:DockWidth() or self.WIDTH)
  -- In Book the title sits on the spine, clear of its brass ends.
  fr.barShade:SetShown(not book)
  fr.bar:ClearAllPoints()
  fr.bar:SetPoint("TOPLEFT"); fr.bar:SetPoint("TOPRIGHT")
  local tl = book and 44 or 36
  fr.crest:SetPoint("LEFT", book and 18 or 6, 0)
  fr.title:SetPoint("LEFT", tl, 0)
  fr.fold:SetPoint("RIGHT", book and -18 or -8, 0)
  -- (Clear of the fold mark: "...the Wolf -" ran into it, the check of 29 Nov 2026, shot 232.)
  fr.title:SetWidth(self.WIDTH - tl - (book and 36 or 26))
  fr.title:SetShadowOffset(1, -1)
  local inset = book and 8 or 1
  fr.xp:ClearAllPoints()
  fr.xp:SetPoint("TOPLEFT", head, "BOTTOMLEFT", docked and 1 or inset, (docked or book) and -2 or 0)
  fr.xp:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", docked and -10 or -inset, (docked or book) and -2 or 0)
  -- The game's line font follows its Text Size setting; back in the panel, the book's font (without the game's shadow;
  -- over the world in Book, with one).
  for _, b in ipairs(fr.lines) do
    if docked and ObjectiveTrackerLineFont then
      b.text:SetFontObject(ObjectiveTrackerLineFont)
      -- A solid black shadow, so the words stand out from bright ground.
      b.text:SetShadowColor(0, 0, 0, 1); b.text:SetShadowOffset(1, -1)
    elseif not docked and b.font[1] then
      b.text:SetFont(b.font[1], b.font[2], b.font[3])
      b.text:SetShadowColor(0, 0, 0, 1); b.text:SetShadowOffset(book and 1 or 0, book and -1 or 0)
      if b.role then b.text:SetTextColor(Theme:RGBA(b.role)) end
    end
  end
  self:Paint()
end

-- The look's colours, also after every repaint of the book's colours (the book repaints them when its page changes,
-- its accent, and that turned the docked tracker into the dark panel with a gold edge; the owner's check, 2 Nov 2026).
-- Docked: a background only as dark as the game tracker's Opacity, no edge, the lines in the game's bright colours
-- (the status line has its own). In Book: a see-through dark ground without an edge, the title in the game's gold on
-- the spine, the lines in the panel's light words. The panel: the dark box with a gold edge, the title and the XP bar
-- in gold.
function TK:Paint()
  local fr, ot = self.frame, self:GameTracker()
  if not fr then return end
  if fr.look == "dock" and ot then
    fr:SetBackdropColor(0, 0, 0, self.DOCK_SHADE * (ot.NineSlice:GetAlpha() or 0))
    fr:SetBackdropBorderColor(0, 0, 0, 0)
    for _, b in ipairs(fr.lines) do
      if b.key ~= "status" then b.text:SetTextColor(unpack(self.DOCK_COLORS[b.role] or self.DOCK_COLORS.toastText)) end
    end
  elseif fr.look == "book" then
    -- (Folded, the small closed book and its ribbon alone: no ground under them, the owner during the check of
    -- 30 Nov 2026, "Track folded does not clip that good".)
    fr:SetBackdropColor(0, 0, 0, fr.small and 0 or self.BOOK_SHADE); fr:SetBackdropBorderColor(0, 0, 0, 0)
    fr.title:SetTextColor(Theme:RGBA("titleGold")); fr.fold:SetTextColor(Theme:RGBA("gold"))
    fr.xp:SetStatusBarColor(Theme:RGBA("gold", 0.9))
    for _, b in ipairs(fr.lines) do
      if b.key ~= "status" and b.role then b.text:SetTextColor(Theme:RGBA(b.role)) end
    end
  elseif fr.look == "panel" then
    fr:SetBackdropColor(Theme:RGBA("dark", 0.72)); fr:SetBackdropBorderColor(Theme:RGBA("gold", 0.55))
    fr.title:SetTextColor(Theme:RGBA("goldText")); fr.fold:SetTextColor(Theme:RGBA("gold"))
    fr.xp:SetStatusBarColor(Theme:RGBA("gold", 0.9))
  end
end

-- What the tracker says now: { title, status, statusColor, you, next, online, gather }, or nil outside a fellowship.
function TK:Content(f)
  if not f then return nil end
  local J, T, G = ns.Journey, ns.Together, ns.Gatherings
  local cur = J:CurrentIndex(f)
  local ch = f.journey.chapters[cur]
  local banner = J:Banner(f, cur)
  local you = T:You(f)
  local online = {}
  -- (The Ring-bearer with the ring after the name, U55; Up for company's mark after it, U274.)
  for _, name in ipairs(T:Online(f)) do
    online[#online + 1] = ns.Short(name) .. (ns.Challenges:Bearer(f, name) and (" " .. ns.RingMark(11)) or "")
      .. (T:UpForCompany(f, name) and (" " .. ns.CompanyMark(11)) or "")
  end
  local gather, gatherAt
  for _, g in ipairs(G:Upcoming(f)) do
    if g.at >= time() - 3600 and g.at - time() <= self.SOON then
      gather, gatherAt = L.TRACK_GATHER:format(G.When(g.at), G.What(g)), date("%H:%M", g.at)
      break
    end
  end
  -- The next step is the Overview's Focus now (U139). After the last chapter the title already says the journey is
  -- complete (the tour showed it four times): the status points at the Endgame instead, and there is no next step.
  local focus = ch and T:Focus(f)
  local status, nextText = banner.title, focus and focus.head or nil
  if not ch then status = L.TOAST_ENDGAME end
  -- Waiting for the floor: the status line says what to do about it, once (U251, the owner, 17 Nov 2026: "Waiting for
  -- the floor" above "Help Corwin to the floor" said it twice; the Overview does the same since U239).
  if focus and focus.floor and banner.stage == "floor" then status, nextText = focus.head, nil end
  -- For the journey (U217, the owner, 15 Nov 2026; it was one Prequest line, U124): up to three things to do next for
  -- your dungeon quests and this chapter's goals; after the last chapter too, for the raids' attunements and quests
  -- (U374; the release review of 3.2.0).
  local journey = Settings:TrackerLineOn("early") and T:ForJourney(f) or {}
  TK.journey = journey
  local me = ns.Me()
  -- Where to stop questing for the dungeon quests (U85), in red on its own line under your little bar (it ran into
  -- the bar under the game's tracker), and "now" once you are past it, as the Overview says (the owner's check, 9 Nov
  -- 2026). Its red is laid on where it is drawn (Refresh: the ground decides it).
  local room = ch and ns.Room:Chapter(f, me)
  local stop
  if you.head and room and room.stop then
    stop = room.now >= room.stop and L.TRACK_STOP_NOW or L.TRACK_STOP:format(ns.Room.StopAt(room.stop))
  end
  -- The chapter's required dungeons cleared.
  local clears
  if ch then
    local req, done = J:Required(f, cur), 0
    for _, x in ipairs(req) do if J:Cleared(f, x.key) then done = done + 1 end end
    if #req > 0 then clears = L.TRACK_CLEARS:format(done, #req) end
  end
  -- Inside a dungeon of the journey (or a raid of the Endgame): your bosses there.
  local run
  local inside = IsInInstance()
  if inside then
    local iname, _, _, _, _, _, _, instID = GetInstanceInfo()
    for _, base in ipairs(ns.Clears:KeysHere(instID, iname)) do
      for _, key in ipairs(ns.Clears:Placements(f, base)) do
        if not run and ns.Endgame:Tracked(f, key, me) then
          local n, of = ns.Clears:Progress(f, key, me)
          local d = ns.Dungeon(key)
          if of > 0 then run = L.TRACK_RUN:format(d and d[2] or key, n, of) end
        end
      end
    end
  end
  -- On your quest here (U372): who is on one of your quests in your zone now; a click invites them. Only for its line.
  local quests
  TK.near = nil
  if Settings:TrackerLineOn("quests") then
    local e = ns.Quests:Nearby(f)[1]
    if e then
      TK.near = e.names
      quests = L.TRACK_QUESTS:format(ns.Quests.NameList(e.names), ns.Quests.NearName(e))
    end
  end
  -- The tournament: your next duel.
  local duel, rival
  if f.tourney and f.tourney.phase == "running" then
    local m, other = ns.Tourney:MyMatch(f, me)
    if m and other then rival = ns.Short(other); duel = L.TRACK_DUEL:format(rival) end
  end
  local waiting = ns.Inbox and ns.Inbox:Count() or 0
  local pct = ns.Hero:XP(f, me)
  -- The little bar under "you" (U13): below the floor, the way from the chapter before's floor to this one; else
  -- from the floor to the cap. Your XP into the level counts.
  local bar
  if ch and not J:NoCap(f) then -- (on your own no floor or cap, U241; nor in Own pace, U375)
    local lvl = ns.Hero:Level(f, me) + (pct or 0)
    local fl = J:FloorLevel(f, ch)
    if lvl < fl then
      local prev = cur > 1 and f.journey.chapters[cur - 1] and J:FloorLevel(f, f.journey.chapters[cur - 1]) or 1
      bar = { value = (lvl - prev) / math.max(1, fl - prev), color = "B0321E" }
    else
      bar = { value = (lvl - fl) / math.max(1, ch.cap - fl), color = lvl >= ch.cap and "D8B060" or "3E9A52" }
    end
    bar.value = ns.Clamp(bar.value, 0, 1)
  end
  return {
    title = ch and L.TRACKER_TITLE:format(ns.Journey.Roman(cur), ch.name) or L.BN_JOURNEY_DONE,
    roman = ch and ns.Journey.Roman(cur) or nil, -- (under the small book's ring, U336)
    status = status, statusColor = banner.color, stage = banner.stage,
    you = you.head, stop = stop, next = nextText, clears = clears, run = run, quests = quests,
    fire = ns.Fireside:Line(), -- (at a campfire: its games, U333)
    early = journey[1] and journey[1].text, early2 = journey[2] and journey[2].text, early3 = journey[3] and journey[3].text,
    online = #online > 0 and L.TRACK_ONLINE:format(#online, table.concat(online, ", ")) or (not f.solo and L.TRACK_NOBODY or nil),
    gather = gather, duel = duel, inbox = waiting > 0 and (waiting == 1 and L.TRACK_INBOX_1 or L.TRACK_INBOX_N:format(waiting)) or nil,
    -- (The icon row's short words: how many are online, the Gathering's time, your rival, how many things wait.)
    short = { online = tostring(#online), gather = gatherAt, duel = rival, inbox = tostring(waiting) },
    xp = pct, color = f.color, emblem = f.emblem, bar = bar,
    company = T:CompanyList(f), canCompany = T:CanCompany(f), mine = T.company ~= nil,
  }
end

-- An icon's tooltip in the row: its whole line, and for who is online whom a click invites (Up for company, U274).
function TK:RowTip(key)
  local t = self.content and self.content[key]
  if key == "online" and self.invite and #self.invite > 0 then
    t = (t and (t .. "\n") or "") .. L.COMPANY_LINE_TIP:format(ns.Quests.NameList(self.invite))
  end
  if key == "quests" and self.near then t = (t and (t .. "\n") or "") .. L.NEAR_LINE_TIP:format(ns.Quests.NameList(self.near)) end
  return t
end

-- Is the tracker hidden now, whatever it says (Settings: in combat, inside dungeons)?
function TK:Away()
  if Settings:Get("trackerHideCombat") and (Combat:InCombat() or (InCombatLockdown and InCombatLockdown())) then return true end
  if Settings:Get("trackerHideInstance") then
    local inside, kind = IsInInstance()
    if inside and kind ~= "none" then return true end
  end
  return false
end

TK.PEEK = 6 -- seconds the hidden tracker shows itself after a change

-- A line Settings shows (where to stop goes with your line).
local ALIAS = { stop = "you", early2 = "early", early3 = "early" }
local function lineOn(key) return Settings:TrackerLineOn(ALIAS[key] or key) end

function TK:Refresh()
  -- (Your own fellowship's, also while the book shows one you are a Friend of: U378, ns.InScope.)
  if ns.char.friendOf and ns.scope ~= "home" then return ns.InScope("home", self.Refresh, self) end
  local fr = self.frame
  if not fr then return end
  fr.held = nil
  local f = ns.Fellowship:Current()
  local c = Settings:Get("tracker") ~= false and not self:Away() and self:Content(f)
  if not c then fr:Hide() return end
  if Settings:Get("trackerDock") and not fr.dock then self:BuildDock() end
  local docked = self:Docked()
  -- Window: Book: a page of the book (U336); under the game's tracker it stays the game's own (SPEC §10.3).
  local book = not docked and ns.Book ~= nil and ns.Book:On()
  local look = docked and "dock" or book and "book" or "panel"
  if look ~= fr.look then
    fr.look, fr.docked = look, docked
    self:Restyle(look)
    self:Place()
  elseif docked and fr.waiting then
    local ot = self:GameTracker()
    if ot:IsVisible() and ot:GetLeft() then self:Place() end -- (given its place some other way than the hooks see)
  end
  -- Docked, it folds away with the game's tracker, like the game's own sections.
  if docked and self:GameTracker():IsCollapsed() then fr:Hide() return end
  -- On its own panel with Window: Book, it waits inside the book while that is open (U341, UI/Book.lua).
  -- (In Hidden mode it comes back unseen: the book then closes where it lies, with no tracker to fly to.)
  if not docked and ns.Book and ns.Book:Holds() then
    fr.held, fr.invisible = true, Settings:Get("trackerHover") == true
    fr:Hide() return
  end
  local folded = ns.char.trackerFolded == true
  local small = book and folded -- (folded in Book: the small closed book, U336)
  fr.bar:SetShown(not docked and not small)
  fr.cover:SetShown(small); fr.tab:SetShown(small)
  if small ~= fr.small then fr.small = small; self:Paint() end
  for _, t in ipairs(fr.page) do t:SetShown(book and not small) end
  if book then fr:SetWidth(small and self.BOOK_W or self.WIDTH) end
  if docked then
    fr.dock.Text:SetText(c.title)
    fr.dock:SetCollapsed(folded)
    self:Paint()
  elseif small then
    fr.cover.front:Paint(c.color, c.emblem, c.roman)
  else
    fr.crest:Set(c.color, c.emblem)
    fr.title:SetText(c.title)
    local path, _, flags = fr.title:GetFont()
    fr.title:SetFont(path, self.TITLE, flags or "")
    if fr.title:GetUnboundedStringWidth() > fr.title:GetWidth() then fr.title:SetFont(path, self.TITLE_SMALL, flags or "") end
    fr.fold:SetText(folded and "+" or "-")
  end
  -- Hidden mode: completely invisible (and letting clicks through) until pointed at; when something in it changes,
  -- it shows itself for PEEK seconds (Settings), then goes again. (It used to stay as a faint title bar.)
  local parts = {}
  for _, b in ipairs(fr.lines) do parts[#parts + 1] = tostring(lineOn(b.key) and c[b.key] or "") end
  local sig = c.title .. "|" .. table.concat(parts, "|")
  local hiddenMode = Settings:Get("trackerHover") == true
  if hiddenMode and Settings:Get("trackerPeek") ~= false and fr.sig and sig ~= fr.sig then
    fr.peekUntil = GetTime() + self.PEEK
    ns.After(self.PEEK + 0.1, function() TK:Refresh() end)
  end
  fr.sig = sig
  local peeking = fr.peekUntil and GetTime() < fr.peekUntil
  local invisible = hiddenMode and not fr.over and not peeking
  fr:SetAlpha(invisible and 0 or 1)
  fr.bar:EnableMouse(not invisible); fr.cover:EnableMouse(not invisible); fr.tab:EnableMouse(not invisible)
  if fr.dock then fr.dock.click:EnableMouse(not invisible); fr.dock.MinimizeButton:EnableMouse(not invisible) end
  for _, b in ipairs(fr.lines) do b:EnableMouse(not invisible) end
  fr.invisible = invisible
  local showBar = not folded and Settings:TrackerLineOn("bar") and c.xp ~= nil
  fr.xp:SetShown(showBar)
  if showBar then fr.xp:SetValue(c.xp) end
  -- Docked: the line icons stand where the game's quest map buttons do, the words in line with its quest titles.
  local top, left = docked and self.DOCK_HEAD or book and self.SPINE_H + 2 or 30, docked and 0 or 10
  local right = 10
  local width = docked and self:DockWidth() or self.WIDTH
  local y = top + (showBar and 8 or 4)
  fr.floorBar:Hide()
  -- The chapter's status and its dungeons cleared on one line when both are on (U159: the tracker was ten lines).
  local merged = c.status and c.clears and lineOn("status") and lineOn("clears")
  local rowX, rowH -- (the icon row, after the lines: where its next icon goes, and its height)
  for _, b in ipairs(fr.lines) do
    local text = not folded and lineOn(b.key) and c[b.key] or nil
    if merged and b.key == "status" and text then
      text = text .. "  ·  " .. c.clears
      -- Only where it stays one line (U223): a longer name ran "dungeons" onto a second one (#30, #105 of the check
      -- of 26 Nov 2026). Then the dungeons cleared take their own line under it.
      b.text:SetText(text)
      if b.text:GetUnboundedStringWidth() > width - left - right - b.indent then text, merged = c.status, false end
    end
    if merged and b.key == "clears" then text = nil end
    if b.row and text then text = c.short[b.key] or "" end
    b:SetShown(text ~= nil)
    if text then
      local indent = b.indent
      local tick = b.company and c.canCompany and b.company.hasArt
      if b.company then
        b.company:SetShown(tick and true or false)
        b.company.icon:SetDesaturated(not c.mine); b.company.icon:SetAlpha(c.mine and 1 or 0.55)
      end
      if b.row then
        -- Icon, short words, and for who is online your tick; under the row where it does not fit (cut only where a
        -- row of its own is too narrow).
        rowX = rowX or 0
        b.text:SetText(text)
        local avail, fixed = width - left - right, indent + (tick and 20 or 0)
        local tw = math.ceil(b.text:GetUnboundedStringWidth()) + 2
        if rowX > 0 and rowX + fixed + tw > avail then y, rowX = y + rowH + 5, 0 end
        tw = math.max(20, math.min(tw, avail - rowX - fixed))
        b.text:SetWidth(tw)
        local w = fixed + tw
        b:SetSize(w, self.ICON + 2)
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", fr, "TOPLEFT", left + rowX, -y)
        rowX, rowH = rowX + w + self.ROW_GAP, self.ICON + 2
        b.foot = y + rowH
      else
        b:SetWidth(width - left - right); b.text:SetWidth(width - left - right - indent - (tick and 20 or 0))
        -- Where to stop: the lighter red, on dark ground in every look (the tracker has no paper since note 232).
        if b.key == "stop" then text = ("|cff%s%s|r"):format(UI.WARN_DARK, text) end
        b.text:SetText(text)
        -- The status in the game's own bright colours, on the dark ground of every look: the panel, Book's see-through
        -- one, docked over the world ("Help Corwin to the floor" was a pale orange on the page's parchment, reported in
        -- three checks: the last of 29 Nov 2026, shots 232, 137, 289).
        local bright = b.key == "status" and self.STATUS_COLORS[c.stage]
        if bright then b.text:SetTextColor(unpack(bright))
        elseif b.key == "status" then b.text:SetTextColor(ns.Hex(Theme:HexFor(c.statusColor or "D8B060"))) end
        local h = math.max(b.text:GetStringHeight(), b.hasIcon and self.ICON or 0)
        b:SetHeight(h)
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", fr, "TOPLEFT", left, -y)
        y = y + h + 5
        b.foot = y - 5
        if b.key == "you" and c.bar then
          local bw = width - left - right - indent
          fr.floorBar:ClearAllPoints(); fr.floorBar:SetPoint("TOPLEFT", fr, "TOPLEFT", left + indent, -(y - 2))
          fr.floorBar:SetColor(c.bar.color)
          fr.floorBar:Set(bw, c.bar.value)
          fr.floorBar:Show()
          y = y + 8
          b.foot = y - 2
        end
      end
    end
  end
  if rowX then y = y + rowH + 5 end
  -- Docked, it ends above the game's bag bar (or the screen's foot): the lines that do not fit there are left out, as
  -- the game's own tracker leaves out what does not fit. Taller, it ran under the bag buttons, and the screen's edge
  -- pushed it up over the game's last quest (the check of 29 Nov 2026, shot 232). The lines go from the bottom, the
  -- least important first, so the status and your line (your bar with it) are the last to go, but go too where they do
  -- not fit (kept whatever the room, they ran over the bag bar again: the review of ec2f0a8). With no room even for
  -- its header the section is left out whole, as the game leaves out its own. (The states: tests/test_tracker.lua.)
  local room = docked and self:Room()
  if room then
    local last
    for _, b in ipairs(fr.lines) do
      -- (Its foot, the gap under it and the frame's own 4 above the floor.)
      if b:IsShown() and b.foot + 9 > room then b:Hide() end
      if b:IsShown() then last = math.max(last or 0, b.foot) end
      if b.key == "you" and not b:IsShown() then fr.floorBar:Hide() end
    end
    y = last and math.min(y, last + 5) or top
  end
  if small then fr:SetHeight(fr.cover:GetHeight() + self.TAB)
  elseif folded or y <= top + 8 then fr:SetHeight(book and self.SPINE_H + (showBar and 4 or 0) or (showBar and top + 4 or top))
  else fr:SetHeight(y + (book and 6 or 4)) end
  self.invite, self.content = c.company, c
  if room and fr:GetHeight() > room then fr:Hide() return end
  fr:Show()
end

-- Where the closed book lands and grows from (U341): the tracker's top left corner, on the screen (UIParent's
-- units), when it is on its own panel and on the screen, or waiting in the open book; nil otherwise. Folded, that is
-- the small closed book itself (U336).
function TK:BookRect()
  local fr = self.frame
  if not fr or fr.docked or fr.invisible or not (fr:IsShown() or fr.held) then return nil end
  local l, t = fr:GetLeft(), fr:GetTop()
  if not l or not t then return nil end
  local s, w = fr:GetEffectiveScale() / UIParent:GetEffectiveScale(), self.BOOK_W
  return { x = (l + w / 2) * s, y = (t - w / ns.Book.FRONT_ASPECT / 2) * s, w = w * s }
end

function TK:SetFolded(on)
  ns.char.trackerFolded = on and true or nil
  self:Refresh()
end

function TK:ResetPosition()
  ns.char.trackerPos = nil
  self:Place()
end

ns:On("LOGIN", function()
  Combat:AfterCombat(function()
    TK:Build(); TK:Refresh()
    ns.NewTicker(TK.EVERY, function() TK:Refresh() end)
  end)
end)
-- Like the book: one redraw per burst of news from other Heroes.
function TK:RefreshSoon()
  if self.soon or not self.frame then return end
  self.soon = true
  ns.After(ns.Window.SOON, function() self.soon = nil; self:Refresh() end)
end

-- A change from another Adventurer's message draws once a second, like the book (U74): the changes of four
-- Adventurers come in one burst after a dungeon, and a redraw for each, a few ms apiece, made the game stutter. Your
-- own changes show at once.
for _, event in ipairs({ "FELLOWSHIP", "JOINED" }) do
  ns:On(event, function() if ns.Comm.receiving then TK:RefreshSoon() else TK:Refresh() end end)
end
ns:On("HEROES", function(now) if now then TK:Refresh() else TK:RefreshSoon() end end)
ns:On("FIRESIDE", function(what) if what == "here" or what == "who" then TK:RefreshSoon() end end)
ns:On("SETTING", function(key) if key == "theme" or key == "toasts" or tostring(key):find("^tracker") then TK:Refresh() end end)
-- Entering and leaving dungeons (hide there), and XP and the inbox (its lines). Combat only when it hides then: else
-- the start of every fight brought a redraw a second in, for nothing. And when docking was turned on in combat: the
-- dock is made after it.
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_XP_UPDATE" }) do
  ns:RegisterEvent(event, function() TK:RefreshSoon() end)
end
for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
  ns:RegisterEvent(event, function()
    local fr = TK.frame
    if Settings:Get("trackerHideCombat") or (Settings:Get("trackerDock") and fr and not fr.dock and not fr.noDock) then
      TK:RefreshSoon()
    end
  end)
end
