-- /jtf tour: a screenshot of every page, tab, overlay, panel, state, toast, theme and size, as a player would see
-- them, for a review of the UI (docs/TEST-COVERAGE.md lists every feature with its shot). Runs on a character without a fellowship, like /jtf selftest: it visits Welcome,
-- Found a fellowship and Join, joins a pretend fellowship as a member, then founds a "Tour" fellowship with pretend
-- Heroes and goes through everything as the leader, and disbands it at the end. Nothing reaches real players.
-- Each screenshot is listed in JourneyTogetherForeverDB.tour.shots (number, id, title, what it shows, time), saved
-- with the next /reload; tools/tour-manifest.lua prints the list with the matching screenshot files.
local _, ns = ...
local L = ns.L
local TR = { SETTLE = 0.7, GAP = 1.3, SKIP = 0.25, READY_MAX = 5, SAVE_MAX = 5 } -- SKIP: a shot of another area (its screen, no picture)
ns.Tour = TR

local PRETEND = { "Brannic", "Elyra", "Corwin" }
-- The fellowship the tour founds: its name, banner colour and emblem (nil: your side's). /jtf brand gives it a name
-- and a banner that look well in the README's pictures.
TR.TOUR_LOOK = { name = "Tour", color = ns.BANNERS[3] and ns.BANNERS[3][2] }
TR.look = TR.TOUR_LOOK
local W = function() return ns.Window end
local function cur() return ns.Fellowship:Current() end
local function dev(cmd) ns.Dev:Command(cmd) end
local function full(name) return ns.FullName(name) end
local function page(id) W():ShowPage(id) end
local function pf(id) return W().pageFrames[id] end
-- Show on map's world map goes before the next picture and when the tour ends; the book comes back with it. (Not a
-- prep step: a rerun of only some areas skips those.)
local function closeMap()
  if WorldMapFrame and WorldMapFrame:IsShown() and HideUIPanel then HideUIPanel(WorldMapFrame) end
end

-- Scrolls a scroll frame to its end. Returns "same" when there is nothing to scroll (the shot would repeat the one
-- before it, which looked like a skipped picture; seen in a review).
local function bottom(sf)
  if not sf then return "same" end
  local to = math.max(0, (sf.contentHeight or 0) - (sf:GetHeight() or 0))
  if to < 4 then return "same" end
  sf:SetVerticalScroll(to)
  local wheel = sf:GetScript("OnMouseWheel")
  if wheel then wheel(sf, 0) end
end
-- (Through the list's own ToTop, so its lines are judged whole again too.)
local function top(sf) if sf then if sf.ToTop then sf:ToTop() else sf:SetVerticalScroll(0) end end end
-- Scrolls a scroll frame so that y (from its content's top) shows SCROLL_FADE under its upper edge, at most to its end.
local function scrollTo(sf, y)
  local most = math.max(0, (sf.contentHeight or 0) - (sf:GetHeight() or 0))
  sf:SetVerticalScroll(math.min(most, math.max(0, y - ns.UI.SCROLL_FADE)))
  local wheel = sf:GetScript("OnMouseWheel")
  if wheel then wheel(sf, 0) end
end

local function hideOverlays()
  local w = W()
  for _, o in pairs(w.overlays or {}) do o:Hide() end
  if w.confirm then w.confirm:Hide() end
  if GameTooltip then GameTooltip:Hide() end
  -- The minimap shot points at the button. LibDBIcon (from another addon) has a tooltip of its own that only the
  -- button's OnLeave hides: it stayed on every shot after it (check of 7 Nov 2026, 17:25).
  local b = ns.MinimapButton.button
  local leave = b and b:GetScript("OnLeave")
  if leave then leave(b) end
end

---------------------------------------------------------------------------
-- The shots: { id, title, what, fn (sets the screen up), toast = keep the toast, wait = extra seconds before }
---------------------------------------------------------------------------
local shots = {}
TR.shots = shots -- for /jtf check and tests/test_check.lua (every shot belongs to a feature area: Dev/Areas.lua)
local function shot(id, title, what, fn, opts)
  opts = opts or {}
  shots[#shots + 1] = { id = id, title = title, what = what, fn = fn, toast = opts.toast, wait = opts.wait, game = opts.game,
    ready = opts.ready, hold = opts.hold }
end
-- A step without a screenshot (setting things up).
local function prep(fn, wait) shots[#shots + 1] = { fn = fn, wait = wait, prep = true } end

-- Phase A: no fellowship.
shot("welcome", "Welcome", "No fellowship: logo, features, Found / Join / On your own (U241), Your Adventurers (without a fellowship: hidden) with How a journey works right under it, down to the page's foot (U67)", function()
  ns.Characters.showAll = false
  W().startView = "welcome"; W():Open(); W():Refresh()
end)
shot("controls-gallery", "The game's button art (gallery)", "Every candidate template and texture for WoW-style buttons; missing ones say so", function()
  ns.Gallery:Show()
end)
prep(function() ns.Gallery:Hide() end)
shot("characters-panel", "Your Adventurers panel", "The header's characters button over the Join page (none on Welcome, whose right page is the list, U306): characters in a fellowship, the others behind Show; the sheet an old loose page, torn and stained, only as tall as what it holds (suggestion 7 of the check of 29 Nov 2026), with the red bookmark over its top, no gold edge (the owner's pick after the check of 28 Nov 2026 19:09)", function()
  ns.Characters.showAll = false
  W().startView = "join"; W():Refresh()
  W():OpenPanel("characters")
end)
shot("characters-panel-all", "Your Adventurers panel (all shown)", "After Show: the characters without a fellowship under the others, and Hide", function()
  local p = W().panels.characters
  if p and p.list and p.list.toggle:IsShown() and not ns.Characters.showAll then p.list.toggle:Click() end
end)
prep(function() ns.Characters.showAll = false; W():HidePanels(); W().startView = "welcome"; W():Refresh() end)
shot("solo-challenges", "On your own: Create for one, the challenges", "Welcome's third tile (U272): Journey, Challenges, Review in the strip; the three banners without Shared lives, One class only and No healers; Hardcore, Self-found and Ironman by their names for one; Hardcore and Self-found ticked, on the right page too", function()
  W():HidePanels()
  ns.char.solo = nil
  ns.CreateState:StartSolo()
  ns.CreateState.challenges = { hardcore = true, fellowfound = true }
  ns.CreateState:Goto("challenges")
  W().startView = "create"; W():Refresh()
end)
shot("solo-review", "On your own: Create for one, the review", "On your own and how it goes (no fellowship, size or rules), the challenges under it, the journey's chapters on the right page, Start your journey", function()
  ns.CreateState:Goto("review"); W():Refresh()
end)
shot("solo-chapter", "On your own: the Chapter page", "Start your journey (U241, U272): the chapter of your level from the WoW Forever journey, its dungeons with Get ready, no floor, cap or standings (Level up, never together; no stage track in a chapter without dungeons, U256; a drawing on the right page); the sidebar has Chapter, Dungeons, Quests, Chronicle, Rules, Create or join and Journey Admin", function()
  local cp = W().pageFrames.create
  if not ns.Fellowship:Current() and cp and ns.CreateState.solo then cp.create:Click() end
  if not ns.Fellowship:Current() then ns.Fellowship:Solo() end
  W():ShowPage("chapter")
end)
shot("solo-rules", "On your own: the Rules page", "U272: you keep these rules; how a journey of one goes, the challenges as article I; on the right page no votes, each challenge with Turn off", function()
  W():ShowPage("rules")
end)
prep(function() ns.char.solo = nil; W().startView = "welcome"; W():Refresh() end)
shot("create-1", "Create: step 1 (empty)", "Name, role and four size cards; on the right your banner, its colour and every emblem; the book's own title under the printed band (Create a fellowship, \"Everything but the challenges can change later.\"); ‹ Welcome at the left page's foot (the check of 29 Nov 2026)", function()
  W():HidePanels(); ns.CreateState:Reset(); W().startView = "create"; W():Refresh()
end)
shot("create-1-filled", "Create: step 1 (filled)", "With a name and the Tank role", function()
  local C = ns.CreateState
  C.name, C.role, C.color = TR.look.name, TR.look.role or "Tank", TR.look.color or C.color
  C.emblem = TR.look.emblem or C.emblem
  W():Refresh()
end)
shot("create-2", "Create: step 2 (play style)", "Relaxed / Together / Strict with their level strips; the chosen one's levels, key and rules in words; the book's own title under the printed band; the play styles' tiles with their words on a dark band (suggestion 2 of the check of 29 Nov 2026)", function()
  hideOverlays(); ns.CreateState.step = 2; ns.CreateState.fine = false; W():Refresh()
end)
shot("create-2-fine", "Create: step 2 (fine-tune)", "Every rule, left and right page, and the way back to the styles", function()
  ns.CreateState.fine = true; W():Refresh()
end)
shot("create-3", "Create: step 3 (journey)", "Five journey tiles (Forever, Classic, Short, Long, Your own), each with its chapters as a strip; the chosen journey's chapters on the right page; the book's own title under the printed band; the journeys' tiles with their words on a dark band (suggestion 2 of the check of 29 Nov 2026)", function()
  ns.CreateState.fine = false; ns.CreateState.step = 3; W():Refresh()
end)
shot("create-3-own", "Create: step 3 (your own journey)", "Your own journey chosen: six steps, its chapters (a copy of the suggested journey) on the right", function()
  ns.CreateState:ChooseOwn(); W():Refresh()
end)
shot("create-chapters", "Create: Chapters (the journey editor)", "The ruler with its gold marks, Split / Merge / Remove, chapters with dungeon chips; chapter II and its dungeons", function()
  local C = ns.CreateState
  C:Goto("chapters"); C.sel = 2; W():Refresh(); pf("create").editor:ShowTab("chapter")
end)
shot("create-chapters-shelf", "Create: Chapters (Every dungeon)", "The Every dungeon tab: every dungeon by level, gold where it fits chapter II", function()
  pf("create").editor:ScrollToShelf()
end)
shot("create-chapters-journey", "Create: Chapters (Whole journey)", "The Whole journey tab: Start over from a preset, Import", function()
  pf("create").editor:ShowTab("journey")
end)
-- X1 (SPEC §9): the challenges, chosen only here; Hardcore Fellowship on a PvP realm and Shared lives together (the
-- review shows them next).
shot("create-challenges", "Create: Challenges", "Three banners side by side, every challenge in sight: Hardcore PvP Fellowship (the PvP realm tick under it renames it) and Shared lives chosen (they combine), how many lives (the size suggests it); on the right what you take on: a row for each chosen challenge, its icon and name, the rule on hover (U114), the candles for the lives", function()
  local C = ns.CreateState
  C.challenges, C.pvp = { hardcore = true, shared = true }, true
  C:Goto("challenges"); W():Refresh()
end)
-- X3-X5 (the owner, 1 Nov 2026): a challenge hovered, then many across the three banners.
shot("create-challenges-tip", "Create: Challenges (one hovered)", "Hovering Lord of the Rings in the Story and Travel banner: on the right page its icon in a gold ring, STORY AND TRAVEL, its name and its whole rule in the book's type, no tooltip; under it \"Chosen: Hardcore PvP Fellowship · Shared lives (10)\" (U45); a faint emblem low on each banner (a skull, the Ring, a coin)", function()
  local r = W().pageFrames.create.chalRows.ring
  r:GetScript("OnEnter")(r)
end)
shot("create-challenges-many", "Create: Challenges (many at once)", "Lord of the Rings and Walk everywhere; Ironman Fellowship (White gear only greyed, with it; Fellowship-crafted faded: Not with Ironman Fellowship), Pauper with its gold, One class only (your class): every row stays on its banner's cloth, and the right page holds them all above Next, one row each with its icon, no wall of rules (U114)", function()
  local r = W().pageFrames.create.chalRows.ring
  r:GetScript("OnLeave")(r)
  local C = ns.CreateState
  C.challenges.ring, C.challenges.walk, C.challenges.ironman, C.challenges.pauper, C.challenges.oneclass = true, true, true, true, true
  W():Refresh()
end)
-- U283: in a party or raid (pretend: Jory and Kim) the box above Create the fellowship invites them too (the
-- pretend group only while the page is drawn).
shot("create-4", "Create: review", "The fellowship, the rules as rows and the challenges (Change), the journey's chapters, Create the fellowship; above it, in a party or raid (pretend: Jory and Kim), Invite your group (2), ticked; the book's own title under the printed band", function()
  local F = ns.Fellowship
  local real = F.GroupInvitees
  F.GroupInvitees = function() return { full("Jory"), full("Kim") } end
  ns.CreateState:Goto("review"); W():Refresh()
  F.GroupInvitees = real
end)
shot("join-empty", "Join (no invitations)", "How to join", function() W().startView = "join"; W():Refresh() end)
shot("join-invite", "Join (an invitation)", "An invitation with Accept / Decline and the role", function()
  ns.Dev:Invite()
end, { wait = 0.5 })
shot("inbox-invite", "Inbox (an invitation)", "The header's inbox with the invitation: a short sheet, only as tall as its one row, laid on its side", function() W():OpenPanel("inbox") end)

-- Phase B: a member of a pretend fellowship.
prep(function()
  W():HidePanels()
  ns.Fellowship:AcceptInvite(ns.Dev.TEST_ID, "Healer")
end, 1.5)
shot("member-overview", "Member: Overview", "As a new member: Focus now with your first thing to do (no welcome card since U146), no Manage or Leader pages", function()
  W():Open("overview"); page("overview")
end)
shot("member-chapter", "Member: Chapter", "As a member: no Mark cleared; over the pages Frame's header: its picture, the crest, the fellowship's name and \"Chapter 2 of 15 · 15-21\" in its box (the owner's pick after the check of 29 Nov 2026)", function() page("chapter") end)
shot("member-heroes", "Member: Heroes", "The Hero list as a member", function() page("heroes") end)
shot("member-rules", "Member: Rules", "The rulebook (numbered articles, values in colour); Change a rule on the right: open votes, then Propose a change with a rule chosen, its new values without today's (Now: under them), Propose (member-rules-propose until U318)", function() page("rules") end)
prep(function() pf("rules").pkey, pf("rules").pval = "floorTol", nil; ns.Fellowship:Leave() end, 1)

-- Phase C: the leader of a new fellowship (empty states).
prep(function()
  -- Founded at level 1, as a new character would (the Prologue, no firsts or over-the-cap lines brought in): founded at
  -- the real level 25 it started in Chapter II, over the cap (the check of 29 Nov 2026, 19:18, shots 33-37).
  dev("level 1")
  ns.Fellowship:Create({ name = TR.look.name, role = TR.look.role or "Tank", preset = "forever", color = TR.look.color, emblem = TR.look.emblem })
  cur().rules.tCap = false -- (the tour's sign-ups take no notice of your pretend level: the sign-up shot turns it on)
  W():Open("overview")
end, 0.5)
-- The setup guide a new Companion sees once (the tour marks it seen, so here it is opened by hand).
shot("setup-1", "Setup guide: Where it lives", "Where should Journey Together live? Part of the game and Its own book (chosen), each option's words right under its own button, its name not written again (finding 029 of the check of 29 Nov 2026); under Part of the game's words every part of the game's windows with its tick, grouped by window: each window's name with its ? and its parts after it in one column, two to a line, the Esc menu's under its long name in the same columns, or every window's parts on the line under its name where those columns leave a part no room (U377, the check of 8 Dec 2026); the step strip Where, Look, While you play, Reminders (U277); the book's own title, Setup guide, under the printed band", function() ns.SetupGuide:Open("overview") end)
shot("setup-2", "Setup guide: Look", "The theme as picture tiles; the book changes at once; the book's own title under the printed band; the themes' tiles with their words on a dark band", function()
  ns.SetupGuide.step = 2; W():Refresh()
end)
shot("setup-3", "Setup guide: While you play", "Tracker (Always, Hidden, Off; then Its own panel, the default, or Under the game's quest tracker), banners, chat messages and sounds; all above the footer; the book's own title under the printed band", function()
  ns.SetupGuide.step = 3; W():Refresh()
end)
shot("setup-4", "Setup guide: Reminders", "Cap warning, picture moment, minimap button; Start the journey; the book's own title under the printed band", function()
  ns.SetupGuide.step = 4; W():Refresh()
end)
shot("leader-overview-new", "Overview (new fellowship)", "Alone: the title Overview with no line under it (U162); the chapter's banner across the sheet with Where we stand on its dark foot in light words (U158), the Prologue's level track with the cap only and no word of the floor (U236), Focus now on its picture with your first step (Invite your Adventurers), Since last time on the notice board and Coming up (no Gatherings) on the road ahead, three cards alike with light headings; all in view (U139, U148, U149, U155); Coming up's rows on dark bands", function() page("overview") end)
shot("leader-chapter-new", "Chapter (new fellowship)", "The Prologue: your To do starts with your first steps, then Reach level 15, no floor line (its floor is level 1, U236); the stage track Everyone to 15, Complete (no Everyone at 1) and its picture in place of dungeons; on the right, the level track with the cap only, no floor 1 mark", function() page("chapter") end)
shot("leader-quests-empty", "Quests (alone)", "No shared quests", function() page("quests") end)
-- The Chronicle at All (the self-test leaves it at Sessions; seen in the check of 29 Oct 2026).
local function chronicle(filter) page("chronicle"); pf("chronicle").filter = filter; W():Refresh() end
shot("leader-chronicle-empty", "Chronicle (empty)", "Nothing yet; three tabs: The journey, Moments, The fellowship (U142); no count boxes on the right (U198)", function() chronicle("all") end)
shot("leader-moments-empty", "Moments (empty)", "No moments yet: what the tab keeps", function() page("moments") end)
shot("leader-history-alone", "Chronicle: The fellowship (new fellowship)", "The Chronicle's third tab (History until U142): founded, the number tiles, its Leader", function()
  page("history"); pf("history").filter = "all"; W():Refresh()
end)
shot("leader-heroes-alone", "Heroes (alone)", "Your card on the left page under the roles, above Leave and Group photo; Invite Adventurers open on top of the right page, with no title over it (U196, U201); \"1 Adventurer · Alliance · led by\" you under the banner", function() page("heroes") end)
shot("leader-banner-alone", "The banner (Leader, alone)", "After a click on the banner (U202): The fellowship on the right page in place of the invites, its ? by the heading, the name with Save, the banner colour, every emblem and Done at the foot; your card on the left without three dots; no Manage in the sidebar", function()
  page("heroes"); pf("heroes").editing = true; W():Refresh()
end)
prep(function() pf("heroes").editing = nil end)
shot("leader-rules", "Rules (leader)", "The rulebook; no votes yet; Edit the rules in a gold bar on the left (U143)", function() page("rules") end)
shot("leader-admin", "Journey Admin", "The journey editor: the ruler with its gold marks, chapters with dungeon chips, the This chapter tab; the bar at the bottom (Everything is published)", function()
  page("admin"); pf("admin").editor:ShowTab("chapter")
end)

-- Phase D: pretend Heroes, levels, runs, quests, votes, Gatherings, the tournament.
shot("heroes-invite-open", "Adventurers (an open invite)", "Under Invite Adventurers on the right page (only there since U197): Brannic, received, waiting for an answer", function()
  pf("heroes").sel = nil; page("heroes")
  for _, n in ipairs(PRETEND) do ns.Dev:Fake(n) end
  ns.Fellowship:Invite("Brannic")
end, { wait = 0.3 })
prep(function()
  for _, n in ipairs(PRETEND) do dev("hero " .. n .. " accept") end
  -- /jtf brand: roles that fit their classes (they all join as DPS).
  for n, role in pairs(TR.look.roles or {}) do ns.Fellowship:SetRoles(full(n), role) end
  -- Everyone through the Prologue together first (levels 1-15): straight to 17 while the others were still at their
  -- own level put three "over the cap" lines in History (seen in the check run).
  dev("level 15")
  for _, n in ipairs(PRETEND) do dev("hero " .. n .. " level 15") end
  for _, n in ipairs(PRETEND) do dev("hero " .. n .. " level 17") end
  dev("pace 1800"); dev("level 18")
end, 0.5)
-- U140, U250: Coming up's later dungeon and the To do's chains for later dungeons. At these levels none is open (the
-- check of 26 Nov 2026): a stand-in, the first later dungeon with prequest chains, their first steps as if open to you
-- (put back in overview-playnow, or by Finish).
local function laterStandIn()
  local QL = ns.QuestLists
  TR.realLater = TR.realLater or QL.Later
  QL.Later = function(ql, f, n, who)
    local out = TR.realLater(ql, f, n, who)
    if #out > 0 then return out end
    local seen = {}
    for _, x in ipairs(ns.Journey:ChapterList(f, n)) do seen[ns.BaseKey(x.key)] = true end
    for m = n + 1, #f.journey.chapters do
      for _, x in ipairs(ns.Journey:ChapterList(f, m)) do
        local steps, took = {}, {}
        for _, q in ipairs((x.early or seen[ns.BaseKey(x.key)]) and {} or ql:DungeonQuests(f, x.key)) do
          local st = ql:Start(q.id) or {}
          local s = QL.GroupOf(st) == "earlier" and st.after[1]
          if s and not took[s[1]] then
            took[s[1]] = true
            steps[#steps + 1] = { id = s[1], name = ns.Quests.Name(s[1], s[2]), k = 1, of = #st.after, status = "no" }
          end
        end
        if #steps > 0 then return { { x = x, chapter = m, steps = steps, open = #steps } } end
      end
    end
    return out
  end
end
local function laterBack() if TR.realLater then ns.QuestLists.Later, TR.realLater = TR.realLater, nil end end
shot("overview-ready", "Overview (ready)", "The chapter's banner across the sheet, its name in gold Morpheus whole, no floor and cap under it (U229); along its dark foot, in light words, Where we stand (U158): the level track in the book's bar (green from floor to cap, gold ruler marks for floor and cap, U262) with a class face in a gold ring on each marker (a small badge where several share a level), the red stop mark where to stop questing when the room is known, with room to spare too (U179), one line, Where we stand, the room; Focus now on its dungeon's picture: a gold headline, why in light words, one larger button, all readable; Since last time on the Chronicle's notice board and Coming up on the road ahead, the three cards alike, their headings light with a gold rule, Coming up's later dungeon in its small gold frame, \"Prepare for ...\" and its first step (U140; a stand-in, as none is open at this level); all in view, nothing to scroll (U139, U148, U149, U151, U152, U155)", function()
  laterStandIn(); page("overview")
end)
shot("overview-catchup", "Overview (catch-up)", "You below the floor: Focus now says Reach level 15, how far and about how long at your pace; the line under the track does not say it again, only the dungeons cleared (U239)", function()
  dev("level 13"); page("overview")
end)
shot("chapter-waiting", "Chapter (waiting for the floor)", "The stage track, no waiting box under it (U232): Your To do's floor line with your estimate, \"Reach the floor, level 15  ·  about 10 hours at your pace\" (once the game knows your pace), on one line; who is below the floor and how far on the right page; the dungeons dimmed below, each saying what to get ready meanwhile (\"1 chain to start, 3 quests to pick up.\"), not when it opens; the first with quests to get has Get ready in red, the others Get ready dark, none Find group (Q1 of the check of 29 Nov 2026)", function()
  page("chapter"); top(pf("chapter").lscroll)
end)
shot("overview-since", "Overview: someone behind, Since last time", "Someone behind (overview-behind until U318): Focus now says Help Corwin to the floor, with Invite to group; the line under the track does not name him again, only the dungeons cleared (U239). Since last time: on the Chronicle's notice board in light words, Elyra and Brannic levelled, on one line with the level's icon (U169), the only news since the book was marked just before; how long ago at the right; its link opens the Chronicle (U139, U151, U155). (More lines, each whole and the rest counted in the link: the Overview shots before it.)", function()
  dev("level 19"); dev("hero Corwin level 12")
  ns.Since:Mark(); dev("hero Elyra level 19"); dev("hero Brannic level 20"); page("overview")
end)
-- What's New (the check of 1 Nov 2026, 14:32): once after an update, over the book.
shot("news", "What's New", "Exactly as in the live build, 2.1.1 (the owner after the check of 29 Nov 2026, note 48): over the book's dark veil, our dialog frame with its light parchment, What's New in gold across the top over a divider, In this update, the big news in a round picture inside the gold ring with its title and words, two picture cards with their loading screens, Continue; the words at the live build's sizes and inks", function()
  local keep = ns.db.newsSeen
  ns.News:Show()
  ns.db.newsSeen = keep
end)
-- Since you were away (the owner after the check of 26 Nov 2026): at the first login with news, in the same frame. Made
-- up: a snapshot two days old, a chapter and two levels less, nothing of the last week seen; put back once it shows.
shot("news-away", "Since you were away", "The herald's scroll (the owner after the check of 29 Nov 2026 19:18, note 49: \"A heralds scroll\"), on the screen by itself at login, the book shut: a parchment between two wooden rods with gold knobs at their ends, the fellowship's crest on the top rod; under it the fellowship's name in large red letters, \"Since you were away · 2 days\" under that, a gold rule with a diamond in its middle; then the news in parts (The journey, Adventurers, Dungeons, Gatherings; one with no news left out), each under a red head with a gold rule, each line a small red dot, its start in bold and the rest fainter; as tall as its news (no scroll bar for a few lines); at its foot, above the lower rod, Open the book and Close side by side, dark buttons with gold words. Warm, not the grey letter it replaced", function()
  local keep, noted, f = ns.char.since, ns.char.sinceNoted, cur()
  local snap = ns.Since:Snapshot(f)
  snap.t, snap.seen, snap.cur = time() - 2 * 86400 - 60, {}, math.max(0, snap.cur - 1)
  for _, n in ipairs({ "Elyra", "Brannic" }) do
    local lv = snap.levels[full(n)]
    if lv then snap.levels[full(n)] = lv - 1 end
  end
  ns.char.since = snap
  W():Close()
  ns.News:ShowAway()
  ns.char.since, ns.char.sinceNoted = keep, noted
end)
prep(function() hideOverlays(); ns.News:CloseAway(); W():Open() end)
shot("chapter", "Chapter", "The open book on the game's spell book paper (U261); the stage track, its stages joined by the book's bar, green up to the stage reached (U262), the banner, your To do: the floor, then every dungeon as a row with what you need under it, whole on one line (its short form, \"Nothing to get first.\", where the long one does not fit) (Find group or Get ready and ⋯ at the right; a click opens its page), the chains for later dungeons as one line, \"2 chains for later dungeons open now\" (U250; the Overview's stand-in), If you like (U140); the level track with no lines of names under it, where the Adventurers stand with the track's class face before each name (U257; no line for an empty group, U187), the room; the level track in the book's bar, green from floor to cap, floor and cap on gold ruler marks, the markers in gold rings (U262); the mouse on a column of the clears table: its full dungeon name in a tooltip (chapter-tooltip until U318; not in the README's picture); the chapter's number between its arrows, its name and track standing still over the To do; the Clears table's columns headed by the dungeons' short names, no key under it (suggestion 5 of the check of 29 Nov 2026)", function()
  dev("hero Corwin level 17"); page("chapter"); top(pf("chapter").lscroll)
  local cols = pf("chapter").matrix.cols.items
  local col = not TR.brand and (cols[3] or cols[1])
  local enter = col and col:GetScript("OnEnter")
  if enter then enter(col) end
end)
-- M25: everyone at the floor and online: Play now's pick is Focus now's (U139).
shot("overview-playnow", "Overview (Play now)", "Everyone at the floor and online: Focus now is Play now's pick, the first open item of your chapter's To do (its dungeon's Get ready or Find group, why, who still needs it), with one button; Coming up without the later dungeon's stand-in (U139)", function()
  if GameTooltip then GameTooltip:Hide() end -- (the clears column's, from the Chapter shot)
  laterBack(); page("overview")
end)
-- (The Chapter page fits without scrolling since 28 Oct 2026: no scrolled shots of it.) The next ones open the
-- Chapter page themselves: since Play now's shot came before them, they showed the Overview (check of 29 Oct 2026).
shot("chapter-picture", "Chapter (a dungeon's picture on hover)", "The first dungeon's picture large over its row, with its name (U64); the game's default tile shows nothing", function()
  if GameTooltip then GameTooltip:Hide() end
  pf("chapter").sel = nil; page("chapter"); top(pf("chapter").lscroll)
  local row = pf("chapter").rows.items[1]
  local enter = row and row.pic:GetScript("OnEnter")
  if enter then enter(row.pic) end
end)
-- (Chapter numbers count the Prologue, chapter I, since 27 Oct 2026.)
shot("chapter-next", "Chapter (next, not started)", "A chapter that is not open yet", function()
  if GameTooltip then GameTooltip:Hide() end
  if ns.UI.pictureTip then ns.UI.pictureTip:Hide() end
  -- The chapter after opening the page: ShowPage starts it at the current one (both shots showed Chapter III; check
  -- of 29 Oct 2026).
  local p = pf("chapter"); page("chapter"); p.sel = ns.Journey:CurrentIndex(cur()) + 1; W():Refresh()
  top(p.lscroll); top(p.rscroll)
end)
shot("chapter-later", "Chapter XIII (later, Blackrock Depths)", "A chapter far ahead of the fellowship's: Not started, its stage track; Your To do with Reach the floor and its dungeons, Blackrock Depths among them, each \"Open when everyone is level N.\"; on the right everyone below its floor", function()
  local p = pf("chapter"); page("chapter"); p.sel = 13; W():Refresh(); top(p.lscroll); top(p.rscroll)
end)
shot("find-group", "Find group", "The toast after Find group", function()
  local p = pf("chapter"); p.sel = nil; W():Refresh()
  ns.Together:FindGroup(cur(), "dm")
end, { toast = true })
prep(function()
  for _, n in ipairs(PRETEND) do dev("group " .. n) end
  dev("kill dm 2")
end, 0.5)
shot("chapter-partial", "Chapter (a dungeon partly done)", "The Deadmines' row after two kills, hovered: its tooltip says how many bosses are down so far (the row and the clears table show only whole clears) and who is ready in one line, \"0 of 4 ready\" (U186)", function()
  page("chapter"); top(pf("chapter").lscroll)
  -- (The check of 11 Nov 2026, 23:49: the shot showed the row alone; the bosses are in its tooltip since U140.)
  -- (The Deadmines' row, else the first dungeon's: a Horde chapter may not have it.)
  local hover
  for _, r in ipairs(pf("chapter").rows.items) do
    if r:IsShown() and r.key and (r.key == "dm" or not hover) then hover = r end
  end
  if hover then hover:GetScript("OnEnter")(hover) end
end)
-- The owner, 11 Nov 2026: a dungeon you cleared while the clear rule waits for the others (put back after the shot).
local youCleared
shot("chapter-you-cleared", "Chapter (a dungeon you cleared)", "Every Adventurer must clear: the first dungeon's row says \"You cleared it. Still needed by ...\" (or \"You cleared it. 3 more must clear it.\" where the names do not fit) with Find group, not Get ready; its mark still open; Recommended next on the next mandatory dungeon; your mark in the clears table", function()
  if GameTooltip then GameTooltip:Hide() end
  local f, J = cur(), ns.Journey
  local x = J:ChapterList(f, J:CurrentIndex(f))[1]
  youCleared = x and { f = f, key = x.key, runs = f.runs[x.key], mode = f.rules.clearMode }
  if x then f.rules.clearMode, f.runs[x.key] = "all", { [ns.Me()] = time() } end
  local p = pf("chapter"); p.sel = nil; page("chapter"); W():Refresh(); top(p.lscroll)
end)
prep(function()
  local s = youCleared
  if s then s.f.runs[s.key], s.f.rules.clearMode = s.runs, s.mode end
  W():Refresh()
end)
shot("chronicle", "Chronicle (all)", "Runs with counted / not counted; chapters unlocked in a row as one line (U15); each count once, on its filter (U198: no count boxes); the right page headed Summary with its ?, no other heading or line above the tallies (U203); no dungeon list (U170)", function() chronicle("all") end)
shot("chronicle-runs", "Chronicle (runs filter)", "Only runs", function()
  local p = pf("chronicle"); p.filter = "run"; W():Refresh()
end)
-- F1 (SPEC §8): the pretend Adventurers' deeds a little while ago, shared as their state would carry them.
prep(function()
  local f, t = cur(), (GetServerTime and GetServerTime() or time())
  local deeds = { Brannic = { lvl10 = t - 290, fall = t - 250, rare = t - 200, mount = t - 40 },
    Elyra = { lvl10 = t - 280, lvl20 = t - 150, gold100 = t - 100, fire = t - 90 },
    Corwin = { fall = t - 240, epic = t - 20, fire = t - 60, d1k = t - 60 } }
  -- (U353: their wins by the fire, each game's on hover, and the moments they make.)
  local wins = { Elyra = { 4, { death = 1, liar = 3 } }, Corwin = { 2, { death = 2 } } }
  local tally = { Brannic = { falls = 3, quests = 12 }, Elyra = { falls = 1, quests = 20 }, Corwin = { falls = 1, quests = 7 } }
  for n, d in pairs(deeds) do
    local h = f.heroes and f.heroes[full(n)]
    if h then h.deeds, h.tally = d, tally[n]; h.cw, h.cwg = wins[n] and wins[n][1], wins[n] and wins[n][2] end
  end
  ns.Firsts:Check(f); ns.Moments:Check(f)
end)
shot("chronicle-firsts", "Chronicle (Firsts)", "The firsts as medals: Earned (who, when), then Still open, greyed (only the next open level names who is closest, 20 of 30 with a ring of dots lit that far, U42; the newest earned medal glints once as the cabinet opens); the tallies on the right as podiums, the top three in gold, silver, bronze, with Most wins by the fire (Elyra 4, Corwin 2; each game's on hover, U353)", function()
  chronicle("first")
end)
-- M25: a session recap kept for this character (a pretend one with Brannic and Elyra), as the toast's click opens it.
shot("chronicle-sessions", "Chronicle (Sessions)", "Your session recaps: how long, with whom, levels, dungeons, bosses, quests", function()
  local f, me = cur(), ns.Me()
  table.insert(ns.Session:List(), 1, { fid = f.id, start = time() - 5400, stop = time() - 300,
    with = { full("Brannic"), full("Elyra") }, levels = { { me, 18, 19 }, { full("Brannic"), 19, 20 } },
    quests = 6, bosses = 5, runs = { { key = "dm", cleared = false } }, chapters = {} })
  W():Open("chronicle#session")
end)
-- M25: an invite that got no answer from the player's addon (pretend: the no-answer path as after the wait).
shot("share-window", "Share the addon (no answer)", "Kim did not answer: over the book's dark veil, on the Inbox's loose page laid wide, its title in gold on a band in the fellowship's colour with gold edges and a round ✕ at its end (the owner after the check of 29 Nov 2026, notes 62 and 154); the addon's page to copy and Whisper the link, the one red button; the hint names the usual causes (the latest version, a trial account; in WoW Forever their first and last name and the same ruleset)", function()
  page("heroes")
  ns.Share:Open(full("Kim"), true)
end)
-- U283: Invite your group (pretend: Jory and Kim in your party, not in the fellowship), then two who did not answer.
local groupInvitees, inviteShut
shot("heroes-invite-group", "Adventurers: Invite your group", "In a party or raid (pretend: Jory and Kim): Invite your group (2) under the name box, above Invite as a Friend; one click invites both", function()
  hideOverlays()
  local F = ns.Fellowship
  groupInvitees = groupInvitees or F.GroupInvitees
  F.GroupInvitees = function() return { full("Jory"), full("Kim") } end
  ns.char.heroesOpen = ns.char.heroesOpen or {}
  if inviteShut == nil then inviteShut = ns.char.heroesOpen.inviteShut or false end
  ns.char.heroesOpen.inviteShut = nil
  page("heroes")
end)
shot("share-window-group", "Share the addon (two did not answer)", "After Invite your group: Kim and Jory did not answer, one window, 2 did not answer, naming both; Tell your group beside Whisper the link, as in a party or raid (pretend: the party only while the window is drawn)", function()
  if groupInvitees then ns.Fellowship.GroupInvitees, groupInvitees = groupInvitees, nil end
  if inviteShut then ns.char.heroesOpen.inviteShut = true end
  inviteShut = nil
  page("heroes")
  -- (The game's IsInGroup knows no pretend party: the button never showed, the check of 26 Nov 2026.)
  local Sh = ns.Share
  local real = Sh.GroupText
  Sh.GroupText = function() return "/p " .. L.SHARE_MESSAGE:format(Sh.URL) end
  -- (Put back also when a window errors: else every Share window after it offered Tell your group, the review of
  -- 26 Nov 2026.)
  local ok, err = pcall(function() Sh:Open(full("Kim"), true); Sh:Open(full("Jory"), true) end)
  Sh.GroupText = real
  if not ok then error(err, 0) end
end)
-- Everyone to the cap first (U226, the owner, 15 Nov 2026): the chapter's dungeons cleared with the rule on, so it waits
-- for the cap; chapter-unlocked turns it off again, which opens the next chapter.
shot("chapter-capfirst", "Chapter (everyone to the cap first)", "Everyone to the cap first on (U226): every dungeon row cleared and kept, ticked (the owner, 17 Nov 2026: no longer one line); the stage track has no Everyone at the floor (the chapter before held it), then Run the dungeons done and Everyone to the cap current; the line under the name says Level together, and Where we stand has no Stop questing; Your To do has no Reach the floor line, the cleared dungeons each in its row, then Reach the cap with how many are there; the chapter stays, nothing opens yet", function()
  hideOverlays()
  pf("chronicle").filter = "all"
  local f = cur()
  f.rules.capFirst = true
  dev("kill dm")
  for _, x in ipairs(ns.Journey:Required(f, ns.Journey:CurrentIndex(f))) do if not ns.Journey:Cleared(f, x.key) then ns.Clears:Mark(x.key) end end
  ns.Picture:Hide() -- it has its own shot later
  pf("chapter").sel = nil; page("chapter")
end)
shot("chapter-unlocked", "Chapter unlocked (big moment)", "The large banner over the book", function()
  hideOverlays()
  local f = cur()
  f.rules.capFirst = false
  ns.Progress:Check(f)
  dev("group off")
  ns.Picture:Hide() -- it has its own shot later
  page("overview")
end, { toast = true })
shot("undo-reopen-confirm", "Undo clear in an earlier chapter (leader)", "The question says the chapter opens again: over the book's dark veil, the loose page with its band and the fellowship's crest on it; Undo clear the red button, Cancel a dark one (the check of 29 Nov 2026, shot 67)", function()
  page("chapter")
  local d, n = ns.Dungeon("dm"), cur().journey.place.dm and cur().journey.place.dm.ch or 2
  W():Confirm(L.UNDO_CONFIRM_REOPEN:format(d[2], ns.Journey.Roman(n), cur().journey.chapters[n].name), L.UNDO_CLEAR, function() end)
end)
-- Moments after the chapter: the chapter that began and the first clears, with a picture taken in The Deadmines.
shot("moments", "Moments", "The journey's moments as picture tiles; the chosen one large: what happened, who was there, your pictures; each moment's words on a dark band under its picture (suggestion 2 of the check of 29 Nov 2026)", function()
  hideOverlays()
  ns.Moments:Picture(cur(), "dm")
  pf("moments").sel = nil
  page("moments")
end)
-- The group photo (UI/Photo.lua): you standing in for the pretend Adventurers, over the world, then in the studio
-- with poses and one chosen.
-- Its remembered choices (U342) as they first are, for the shots; the owner's own come back after them.
local function photoFresh()
  local PH = ns.Photo
  if not TR.photoKeep then
    TR.photoKeep = { db = ns.db.photo, fields = {} }
    for k in pairs(PH.KEEP) do TR.photoKeep.fields[k] = PH[k] end
  end
  for k, v in pairs(PH.KEEP) do PH[k] = v end
end
local function photoBack()
  local k = TR.photoKeep
  if not k then return end
  for name, v in pairs(k.fields) do ns.Photo[name] = v end
  ns.db.photo, TR.photoKeep = k.db, nil
end
shot("group-photo", "Group photo (the world)", "The interface hidden; everyone side by side at true size, names under their feet (20, with class icons: U16), the crest and name top left, the controls at the bottom", function()
  hideOverlays()
  -- The photo keeps the backdrop it last had (the self-test's was the studio; seen in the check of 30 Oct 2026).
  photoFresh()
  ns.Photo:Open({ standIns = true })
end, { wait = 0.8 })
shot("group-photo-studio", "Group photo (studio, poses)", "The studio backdrop; everyone cheering, the second one chosen (gold name) and saluting", function()
  local PH = ns.Photo
  PH:SetScene("studio")
  PH:Choose(nil)
  PH:StepPose(2)
  -- The salute a moment later, as a click would set it, and close to the shot: it is short, and the shot 0.8 seconds
  -- after it showed Brannic standing again in three checks of 30 Oct 2026 (it played in the lab).
  C_Timer.After(0.5, function()
    if PH:IsOpen() and PH.cast[2] then PH:Choose(2); PH:StepPose(1) end
  end)
end, { wait = 0.9 })
local photoAgain -- (the twelve once more, below)
local function twelve() ns.Photo:Open({ standIns = true, extra = ns.Dev:Crowd(cur(), 12) }) end
shot("group-photo-twelve", "Group photo (twelve)", "Two rows of six, the back row between the heads in front; the camera a little higher; names under the front row's feet and over the back row's heads", function()
  -- Over the studio photo, not closed first: closing brought the whole interface back and opening hid it in the same
  -- frame, and the eight new stand-ins got no model (the check of 22 Nov 2026 19:43).
  ns.Photo.backdrop, ns.Photo.light, photoAgain = "studio", "day", nil
  twelve()
end, { wait = 1.5, ready = function()
  -- Opened right after it closed, the game drew no one and only the four loaded before stood there by name (the check
  -- of 22 Nov 2026 17:52): opened once more, with the scene on the screen.
  local PH = ns.Photo
  -- (The cast holds only the models the game gave us.)
  if #(PH.cast or {}) < 12 and not photoAgain then photoAgain = true; twelve(); return false end -- (drawn from the next frame)
  return PH:Drawn()
end }) -- six new models load for the back row (at 0.8 s only their names stood there, 31 Oct 2026)
shot("group-photo-look", "Group photo (look around)", "Over the world in first person, the controls gone; the hint and Back to the photo at the bottom", function()
  local PH = ns.Photo
  PH:SetBackdrop("world")
  PH:Look(true)
end, { wait = 1.5 }) -- the game's camera glides into first person (the check caught it on the way)
-- U342: a Scene in the bar and Change...'s side panel; then your own mix in the gold frame, with the Poses tab.
shot("group-photo-scene", "Group photo (a scene, Change)", "Scene: Camp at night in the bar: the painted camp behind, everyone in the campfire's glow; Change… open on the right: the side panel's five tabs, Backdrop shown (the world, the chapter's picture, the studio's light, dark and the fellowship's colours, the four painted sets), Camp at night checked", function()
  local PH = ns.Photo
  PH:Look(false)
  PH:SetScene("camp")
  PH.tab = "backdrop"
  PH:Panel(true)
end, { wait = 0.8 })
shot("group-photo-poses", "Group photo (your own mix, poses)", "Scene: Your own: the throne hall at dusk in the game's gold frame (dark round it, the caption in gold under it); the Poses tab: Everyone and each one with a pose (the second applauds), Weapons drawn, Move people, Back in a row, and the note that poses open at Stand", function()
  local PH = ns.Photo
  PH:Pick("backdrop", "throne")
  PH:Pick("light", "dusk")
  PH:Pick("frame", PH.goldOk and "gold" or "leather")
  if PH.cast[2] then PH:StepPose(13 - PH.cast[2].pose + 1, 2) end -- (Applaud, the 14th)
  PH.tab = "poses"
  PH:Panel(true)
end, { wait = 0.9 })
prep(function() ns.Photo:Close(); photoBack() end)
prep(function() hideOverlays() end)
prep(function()
  for _, n in ipairs(PRETEND) do dev("hero " .. n .. " level 22") end
  dev("level 22")
  dev("hero Brannic quests")
  local f = cur()
  ns.Comm:Inject(full("Elyra"), "QUESTS", { fid = f.id, q = { [5121] = { t = "High Chief Winterfall", z = "Winterspring", l = 56, h = 2, g = 8, k = true, o = "Winterfall Shaman slain" } },
    d = { 7848 }, ln = {}, t = time() })
end, 0.5)
-- The Dungeon page at its Quests tab (U310): DP:Open with a quest opens it there, else a click on the tab.
local function questsTab(key, id)
  ns.DungeonPage:Open(key, id)
  local p = pf("dungeon")
  if p.tab ~= "quests" then p.tabs.buttons[2]:Click() end
  return p
end
-- The card's way to the game's map: its map's Open the game's map where the book draws the zone, else Show on map.
local function cardOpen(c) return c.mapCard and c.mapCard:IsShown() and c.mapCard.openMap or c.map end
-- A row of the Quests tab brought into view (below the page's fold, the check of 8 Nov 2026 showed none of them).
local function revealQuest(p, id)
  for _, row in ipairs(p.quests.items) do
    local _, _, _, _, y = row:GetPoint(1)
    if row.id == id and row:IsShown() and y and p.qscroll:Reveal(-y, row:GetHeight()) then return end
  end
  return bottom(p.qscroll)
end
-- The dungeons new in WoW Forever (the owner, 7 Nov 2026): City of Dalaran has quests for both sides.
shot("quests-dungeons-new", "Dungeon page, Quests (a dungeon new in WoW Forever)", "City of Dalaran's page at its Quests tab (U310): on the left its quests for your side under 1. Prequest chains (Heart of Disruption and Starving Arcane, a row each after An Alarming Request) and 2. Pick up before you go, each a short row with no map button: its status icon, its status in words only when it has one (never Not yet, U292), its level only while it is not open to you (\"Opens at level 30\"), no step count for a chain of one quest; the next quest's dot gold; above them The run, picked, its route on the right (U369)", function()
  page("dungeons") -- opened from the Dungeons page, so the sidebar marks Dungeons (the check of 10 Nov 2026 showed Quests)
  questsTab("dal")
end)
-- U123, U310, U311: a prequest chain, its steps under it, the next one's card.
shot("dungeon-page-chain", "Dungeon page, Quests (a prequest chain)", "The Deadmines (Wailing Caverns for the Horde) at its Quests tab, opened at Destruction in Deadmines (Leaders of the Fang): on the left its chain open under its row, a numbered line per step from Alba Fairmoon in Westfall to Sprite Jumpsprocket in Stormwind City (Tonga Runetotem in the Barrens), your status on each, no map buttons, your next step marked; on the right that step's card (U311): its name and status, the zone's map under them where this game draws it (the next shot), Objective, Starts at (who, where, from level N), Hand in, Rewards (XP and the items, a tooltip on each), Who has it with their faces; Show on map at the foot only where there is no map", function()
  local horde = UnitFactionGroup("player") == "Horde"
  page("dungeons") -- opened from the Dungeons page, as a player would (the brand picture of 10 Nov 2026 showed Chronicle)
  local want = horde and 914 or 92753
  revealQuest(questsTab(horde and "wc" or "dm", want), want)
end)
-- U311: the card's map, the zone in the book under its name with the click on the quest, where this game has the zone's
-- art (the owner, 30 Nov 2026: "That should be on by default so you see it immediately").
-- The README's picture (the owner, 3 Dec 2026: "There are two crosses. Simplify with just one marker. Chose a quest for
-- that"): Underground Assault, given and taken back by Shoni the Shilent in Stormwind, one mark (the Horde's chain as
-- before).
shot("dungeon-card-map", "Dungeon page, Quests (the map in the book)", "As before, nothing pressed, Underground Assault picked (Leaders of the Fang's step for the Horde), Brannic on it (made up): under the card's name and status the zone's art in a gold frame, one mark where Shoni the Shilent gives it and takes it back (the Horde: a numbered mark where the quest and each step start, the picked step's gold, the others white, the done ones faded, the hand-in place marked too), those on it at their spots in that zone (you too when you are on it and there), Open the game's map and Set waypoint under it, and Elsewhere: with Brannic, those on it not in that zone; then Objective and the rest, and no Show on map. Where this game has no art for the zone: no picture (the game's map opens instead, the next one)", function()
  local horde = UnitFactionGroup("player") == "Horde"
  local p = questsTab(horde and "wc" or "dm", horde and 914 or 2040)
  local c = p.card
  -- (Nobody else was on the chain: no face and no Elsewhere line, the check of 26 Nov 2026.) Put back after.
  local x = c.q and c.it
  local h = x and x.id and ns.Hero:Get(cur(), full("Brannic"))
  if h then
    h.quests = h.quests or {}
    TR.stepWas = { h = h, id = x.id, was = h.quests[x.id] }
    h.quests[x.id] = { t = x.name, z = "", l = 1, h = 0, g = 1 }
    W():Refresh()
  end
  if not (c.q and c.mapCard and c.mapCard:IsShown()) then return "same" end
end)
prep(function()
  local w = TR.stepWas
  if w then w.h.quests[w.id], TR.stepWas = w.was, nil end
end)
-- Show on map (the owner, 14 Nov 2026): the card's Show on map opens the world map with a mark where the quest and
-- each step start, and the book steps aside. game: the picture is the game's own window, so no check for a window over
-- the book.
shot("dungeon-map", "Show on map (a prequest chain)", "The world map alone, no book over it, open at Stormwind City, where Sprite Jumpsprocket hands out the explosives (SPEC §4.5b; the Barrens for the Horde): a larger gold cross on a dark disc on each spot (U315; the check of 29 Nov 2026), where each step of Destruction in Deadmines (Leaders of the Fang) starts there, the step's number at its corner (several numbers where steps start on one spot), steps done faded, the picked one glowing; the hand-in place marked unnumbered", function()
  local horde = UnitFactionGroup("player") == "Horde"
  page("dungeons")
  local p = questsTab(horde and "wc" or "dm", horde and 914 or 92753)
  local c = p.card
  -- (Where the book draws the zone, its map's Open the game's map: this shot is the game's map.)
  local open = cardOpen(c)
  if not (c.q and open:IsShown()) then error("no Show on map on the chain's card") end
  open:GetScript("OnClick")(open)
end, { game = true, wait = 1.5 }) -- (the zone's map art loads a moment later: blank brown at 0.4 in the check of dquests of 11 Dec 2026)
-- Class quests (the owner, 14 Nov 2026): a guide after the dungeon's own quests; the Sunken Temple has one for every
-- class.
shot("dungeon-page-class", "Dungeon page, Quests (class quests)", "The Sunken Temple at its Quests tab, under its last heading, Class quests with a tome: your class's quest first (\"Paladin quest\" for a Paladin, the class in its colour), then, with Show the other Adventurers' class quests ticked, each other class's in the fellowship naming who (\"Rogue quest, for Brannic\"); each a short row with its status and its level", function()
  page("dungeons")
  local p = questsTab("st")
  p.classOthers = true
  ns.Window:Refresh()
  local _, _, _, _, y = p.classHead:GetPoint(1)
  if not (p.classHead:IsShown() and y and p.qscroll:Reveal(-y, math.huge)) then return bottom(p.qscroll) end
end)
prep(function() local p = pf("dungeon"); if p then p.classOthers = nil end end)
-- U369 (the owner's grilling of 5 Dec 2026, "as drawn"): The run, before the run and after it.
-- Made up both times (Groups as before or after the run, Dev.FakeRun): a character who has done them all has no The run,
-- and the check of 5 Dec 2026 21:39 showed a quest's card in all three pictures. Put back after the who shot, or by Finish.
local function runFake(fresh)
  TR.runGroups = TR.runGroups or ns.QuestLists.Groups
  ns.QuestLists.Groups = ns.Dev.FakeRun(TR.runGroups, fresh)
  local p = pf("dungeon")
  if p then p.pick = { id = "run" } end
  W():Refresh()
end
local function runBack()
  if TR.runGroups then ns.QuestLists.Groups, TR.runGroups = TR.runGroups, nil end
end
shot("dungeon-run", "Dungeon page, Quests (The run)", "The Deadmines (Wailing Caverns for the Horde) at its Quests tab, none of its quests taken yet (made up): The run the first row, above 1. Prequest chains, with a map icon, picked; on the right its card: The run, then the answer (\"All 7 quests in one run once everyone is level 16.\", or \"5 of 6 in one run: ... opens at 58, after this chapter.\"), then a numbered stop per place, the number in gold: the zone, a line per giver with what to take there (a chain's step with its count), the dungeon's own zone last and In the dungeon at the end (what starts inside, what comes from an item); one Show on map: all N stops at the foot (U369)", function()
  page("dungeons")
  questsTab(UnitFactionGroup("player") == "Horde" and "wc" or "dm")
  runFake(true)
end)
shot("dungeon-run-hand", "Dungeon page, Quests (The run, after the run)", "As before, every quest of the dungeon in your log with its objectives done (made up): the row says \"7 to hand in\", the card \"Hand in 7 quests, in 2 stops.\", the dungeon's own zone first, each stop a line per giver with the quests to hand in there, Show on map at the foot (U369)", function()
  runFake(false)
end)
prep(function() runBack(); W():Refresh() end)
-- The Dungeons page (U157).
shot("dungeons", "Dungeons", "Every dungeon of the journey on the flat sheet, chapter by chapter under a heading (Chapter I · its name · Level 15-21), the current chapter's in gold; a picture tile each with its name in gold, its levels and a gold check once cleared. A chapter still hidden from Adventurers reads \"A chapter yet to be revealed\", its dungeons shown without their levels (U157); no subtitle (Show all). The whole sheet on the right page of the open book's paper (shot 91), stretched, as light as the two pages (shot 78 of the check of 28 Nov 2026 19:09); the current chapter's heading after its mark", function()
  ns.Settings:Set("dungeonsShow", "all"); page("dungeons"); top(pf("dungeons").scroll)
end)
shot("dungeons-open", "Dungeons (Only open ones)", "Settings → Dungeons and raids → Dungeons page set to Only open ones: the subtitle \"The dungeons open to the fellowship\", only the dungeons the fellowship may run now; put back to Show all after (U164)", function()
  ns.Settings:Set("dungeonsShow", "open"); page("dungeons"); top(pf("dungeons").scroll)
end)
prep(function() ns.Settings:Set("dungeonsShow", "all") end)
-- The Dungeon page (U96-U100).
shot("dungeon-page", "Dungeon page", "The Deadmines (Ragefire Chasm for the Horde), on one flat sheet: no spine under the title across both halves (U111), two tabs at the top of the left page, The dungeon chosen and Quests (U310). Left: its picture, our story with Read more, the bosses with how many Adventurers were there (no \"Not yet\" beside each before any fell, U161), who cleared it; Find group and Show on map (the entrance) at the foot. Right: the room as the answer (U145), Who is ready folded to a ring for each Adventurer, \"2 of 4 ready\" and Show who (U126); when every prequest is done, a line above the rings: \"Everyone is ready with the prequests. Only quests to pick up are left: 2 can be shared in the group.\" (U177); no quests on this tab (they are on Quests)", function()
  local p = pf("dungeon")
  if p then p.whoOpen = nil end
  ns.DungeonPage:Open(UnitFactionGroup("player") == "Horde" and "rfc" or "dm")
end)
shot("dungeon-page-forever", "Dungeon page (one of WoW Forever's own)", "The Drowned City: its picture and our own story above Read more (\"Off the coast of Stranglethorn Vale, west of Grom'gol, ...\"; U182), whole and readable; with Spoken running and no story of its own there, no Read more at all (not \"install Spoken\"); with neither addon, the line to install one; no Cleared by, as nobody can have cleared it yet (Chapter VII)", function()
  ns.DungeonPage:Open("drown")
end)
shot("dungeon-page-who", "Dungeon page (Show who)", "Show who opened: a row each, saying Ready or what is still missing, \"Needs 1 prequest, 2 quests to pick up\" (U163); Remind on the rows of Adventurers online and not ready (U98, U100, U126)", function()
  ns.DungeonPage:Open(UnitFactionGroup("player") == "Horde" and "rfc" or "dm")
  local p = pf("dungeon")
  p.whoOpen = true; W():Refresh()
end)
shot("dungeon-page-who-quests", "Dungeon page, Quests (another Adventurer's)", "Brannic's row clicked: the Quests tab with Brannic's status on each row, none of the quests taken yet (made up), \"Showing Brannic's quests. Click to see yours.\" over them, and The run's card with Brannic's route (U310, U369)", function()
  local p = pf("dungeon")
  local row = p.readyRows.items[2]
  if not (row and row:IsShown()) then return "same" end
  row:GetScript("OnClick")(row)
  runFake(true)
end)
prep(function() local p = pf("dungeon"); p.who, p.whoOpen = nil, nil; runBack() end)
-- Room for the dungeon quests (U78): a made-up chapter total stands in for this character's (its quests' XP may not
-- be known yet), put back after the three shots.
prep(function()
  local R, ch = ns.Room, ns.Journey:Current(cur())
  local cap = ch and ch.cap or 20
  -- Under the stop and within half a level of it, below where the Adventurers stand (at the cap - 2 it was past the
  -- stop: "Keep questing" against a track before it, the check of 26 Nov 2026).
  local fake = { now = cap - 2.7, levels = 2.4, to = cap - 0.3, cap = cap, tol = 0, limit = cap, stop = cap - 2.4,
    unknown = 1, n = ch and ch.n or 0 }
  R.realChapter = R.realChapter or R.Chapter
  R.Chapter = function() return fake end
end)
shot("overview-room", "Overview (room for the dungeon quests)", "On Where we stand along the banner's dark foot, under its line, the answer in red: \"Hand in quests only until level N, 60% into it, to leave room for the dungeon quests.\" (U85, U145, U174, U275; with room to spare it would be green, \"You have room for the dungeon quests: hand in quests until ...\"); the stop point as a red tick on the level track just past where the Adventurers stand (U82); the figures (the level the quests take you to, the cap level left for the mobs, the quests whose XP is not known yet) only on hover", function()
  page("overview")
end)
-- U275: a made-up hold (your own log decides the real one); put back right after.
shot("chapter-hold", "Chapter (room for the dungeon quests, quests on hold)", "The room (chapter-room until U318): the stop point as a red tick \"stop 26 (60%)\" on the level track (U82); no hand-in line under where the Adventurers stand: the Overview answers it (U235). On hold: in the To do after the cap's line, \"2 quests on hold: 1.3 levels\" in the To do's ink, each quest and its XP on hover, not clickable; in red behind the red cross \"Hold no more quests: they would fill Chapter ... to its cap.\" when they would (U275; the check of 29 Nov 2026)", function()
  local R, n = ns.Room, ns.Journey:CurrentIndex(cur())
  TR.realHold = TR.realHold or R.Hold
  R.Hold = function()
    return { fit = 2, hold = { { id = 1, name = "Report to Gryan Stoutmantle", xp = 1450 },
      { id = 2, name = "The Defias Brotherhood", xp = 2100 } }, holdXP = 3550, levels = 1.3, n = n, next = n + 1 }
  end
  local p = pf("chapter"); p.sel = nil; page("chapter"); W():Refresh(); top(p.rscroll)
end)
prep(function() if TR.realHold then ns.Room.Hold = TR.realHold; TR.realHold = nil end end)
shot("dungeon-page-room", "Dungeon page (the room, Show everyone)", "A dungeon of your chapter with quests for your side: the chapter's room as the answer at the top of the right page, as on the Overview (\"Hand in quests only until ..., to leave room for the dungeon quests.\" or \"You have room for this dungeon's quests.\", U174, U275); none on a dungeon with no quests for your side (U237) and Show everyone ticked with each Adventurer's line (U78, U145)", function()
  local f, J = cur(), ns.Journey
  local key
  for _, x in ipairs(J:ChapterList(f, J:CurrentIndex(f))) do
    if not (x.early or key) and #ns.QuestLists:DungeonQuests(f, x.key) > 0 then key = x.key end
  end
  ns.DungeonPage:Open(key or "dm")
  pf("dungeon").everyone = true; W():Refresh(); top(pf("dungeon").rscroll)
end)
prep(function()
  local R = ns.Room
  if R.realChapter then R.Chapter, R.realChapter = R.realChapter, nil end
  pf("dungeon").everyone = nil
end)
shot("quests", "Quests (Together tab)", "Three folder tabs, Together, Dungeon quests, Attunements & keys (U263), each word inside its tab; no line under the title. On the left Do together now, You could join and They could join you, each with its count and a ?, by zone (the zone you are in first, with You are here; then Nearby); each quest or chain a short row: its icon, its name, Level N or Step N of M on the right, and the faces of who has it (lit when online, a green dot when in the quest's zone; faded who could join you). On the right your quest: its name, zone and type; under it in gold where to pick it up (or In your quest log, or Hand it in) with Set waypoint at its right (U343); the map of its zone drawn in the book, half as tall, the band round its mark, the parts you have explored drawn in as on the game's map (the check of 28 Nov 2026), with its places and your class icon where you stand, Open the game's map with who is elsewhere beside it (a zone without art: the map above it and a line saying so, U344); then two tabs, Together chosen: the answer first (who to do it with, a gold dot before each line), its buttons, then where everyone stands: a bar each, you first; the open quest marked in the list with a gold bar at its left", function()
  page("quests"); local p = pf("quests"); p.tabs.buttons[1]:Click()
  -- (A quest with the book's map, where the one it opens on has none in this game: the check of 30 Nov 2026 14:01.)
  if p.map:IsShown() then return end
  for _, x in ipairs(ns.Quests:Items(cur())) do
    local plan = (x.together or x.join or x.bring) and ns.Quests:MapPlan(x)
    if plan and ns.BookMap.Art(plan.map) then p.sel = x.id; W():Refresh(); break end
  end
end)
-- U343, U345: the same quest at The quest tab.
shot("quests-text", "Quests (The quest tab)", "The same quest at The quest tab (U343, U345): Objectives (the game's summary, then each objective as the quest log shows it, a tick when done), Description (the story in full), Rewards (a choice under \"Choose one of these:\", the rest under \"You will also receive:\", the items two to a row with their icons and the game's tooltip on pointing, then XP, money and reputation on one line). A quest not in your log: the objectives the others' addons send, a dungeon quest's from our data, and \"The story shows once you have the quest.\"", function()
  local p = pf("quests"); p.qtab = "quest"; W():Refresh(); top(p.rscroll)
end)
prep(function() local p = pf("quests"); p.qtab = "together"; W():Refresh() end)
shot("quests-join", "Quests (a quest you could join)", "Another Adventurer's quest you have not done, under You could join: the answer says where to pick it up to do it with them, then where they stand", function()
  local p = pf("quests")
  for _, x in ipairs(ns.Quests:Items(cur())) do
    if x.join and not x.chain then p.sel = x.id; break end
  end
  W():Refresh()
end)
-- U371, U370 (the owner's grilling of 5 Dec 2026): who can share it with you, a group quest, the counts by objective.
-- Made up on the quest of the shot before (its Adventurer's copy put back after).
shot("quests-share", "Quests (one they can share)", "As before, the quest made one its Adventurer can share and a group quest (made up): the type line ends \"Group quest for 3\", the answer's first line \"Elyra can share it with you: group up.\" (the name of who has it), Ask to group up under it; where they stand by objective, \"Gnoll Paw 1/4  ·  Riverpaw Gnoll slain 6/8\" in place of the bar (U370, U371)", function()
  local f, x = cur(), pf("quests").item
  local id = x and not x.chain and tonumber((x.id or ""):match("^q:(%d+)$"))
  local name = x and x.others[1]
  local h = id and name and f.heroes and f.heroes[name]
  local e = h and h.quests and h.quests[id]
  if not e then return "same" end
  TR.shareWas = { e = e, p = e.p, s = e.s, ob = e.ob }
  e.p, e.s, e.ob = true, 3, { { 1, 4, "Gnoll Paw" }, { 6, 8, "Riverpaw Gnoll slain" } }
  W():Refresh()
end)
prep(function()
  local w = TR.shareWas
  if w then w.e.p, w.e.s, w.e.ob, TR.shareWas = w.p, w.s, w.ob, nil; W():Refresh() end
end)
-- (No separate "quest chosen" shot: the Quests tab opens on your own quest's details, the "quests" shot.)
-- As a level 22 character: the level 2 quests are far off, hidden until Show all (on this low character there were
-- none, and the shot looked like the one before).
shot("quests-showall", "Quests (Show all)", "Far-off quests included, and the way back to near ones", function()
  ns.Quests.viewLevel = 22
  local p = pf("quests"); p.all = nil; p.sel = nil; W():Refresh()
  if p.showAll:IsShown() then p.showAll:Click() end
end)
shot("quests-chain", "Quests (a quest chain)", "A chain on Together, chosen (U264): its name, zone and \"Quest chain · N steps\", the answer by how far apart you are (in step, behind, ahead), then its steps as rings joined by the book's bar, green up to the step you are on, each Adventurer's face on their step at its right; the Questie line at the left page's foot (none while Questie runs)", function()
  ns.Quests.viewLevel = nil
  local p = pf("quests"); p.all = nil; p.history = nil; p.tabs.buttons[1]:Click()
  for _, x in ipairs(ns.Quests:Items(cur())) do
    if x.chain and (x.together or x.join or x.bring) then p.sel = x.id; break end
  end
  W():Refresh()
  -- The steps come last on the right page, under the map (the check of 26 Nov 2026 saw only the map).
  bottom(p.rscroll)
end)
-- U188: what you have finished waits under History. A stand-in, as if every chain you are on were done (a character
-- seldom has one finished while another Adventurer is still on it); put back by the next shot, or by Finish.
local realFinished
shot("quests-history", "Quests (History)", "As if every chain on Together were done (a stand-in): they wait under History, \"History (N you have finished) ›\" at the foot; the quests stay", function()
  realFinished = realFinished or ns.Quests.Finished
  ns.Quests.Finished = function(x) return x.chain == true end
  -- (The chosen quest stays in its list: the chain chosen before stayed under Together, the check of 26 Nov 2026.)
  pf("quests").sel = nil
  W():Refresh(); top(pf("quests").rscroll)
end)
-- U268, U270, U271: the game's own quest log and map. game: the picture is the game's window, the book steps aside (as
-- Show on map) and comes back when the map closes before the next picture. details: the shared quest's details.
local function questLogShared(details)
  if realFinished then ns.Quests.Finished = realFinished end
  ns.Settings:Set("questLog", true) -- (turned off, it hides the crest and the section: put back by Finish)
  local QM = ns.QuestLogMarks
  QM.map = nil
  local _, together = QM:Current()
  local id = next(together or {})
  if not WorldMapFrame then return end
  ns.MapMark:Open()
  if details and id and QuestMapFrame_ShowQuestDetails then
    QuestMapFrame_ShowQuestDetails(id)
    -- (Again a moment later if the list came back: opened in the Deeprun Tram, the map showed its list, the check of
    -- 5 Dec 2026 21:39.)
    C_Timer.After(0.2, function()
      local D = QuestMapFrame and QuestMapFrame.DetailsFrame
      if WorldMapFrame:IsShown() and D and not D:IsShown() then QuestMapFrame_ShowQuestDetails(id) end
    end)
  end
  return QM
end
local function chapterDungeons()
  local f, J = cur(), ns.Journey
  return J:ChapterList(f, math.min(J:CurrentIndex(f), #f.journey.chapters))
end
-- U216: with no journey quest in your log (a low character's, the check of 26 Nov 2026) the first quest in it stands
-- in for one of this chapter's dungeon quests. Put back in quests-dungeon-log, or by Finish.
local function marksStandIn()
  local QM = ns.QuestLogMarks
  TR.realMarks = TR.realMarks or QM.Map
  QM.Map = function(self, f)
    local out, log = TR.realMarks(self, f), ns.Quests:MyLog()
    for id in pairs(log) do if out[id] then return out end end
    local id, x = next(log), chapterDungeons()[1]
    if id and x then
      out[id] = L.QLOG_DUNGEON:format(x.d[2], L.CHAPTER_ROMAN:format(ns.Journey.Roman(ns.Journey:CurrentIndex(f))))
    end
    return out
  end
  QM.map = nil
end
local function marksBack()
  if TR.realMarks then ns.QuestLogMarks.Map, TR.realMarks = TR.realMarks, nil; ns.QuestLogMarks.map = nil end
end
shot("questlog-list", "The game's quest log (a crest on shared quests, journey marks)", "The game's world map with its quest list, no book over it: after the title of the quest you share with Brannic a small crest of the fellowship (U271), none on the others; before the title of each quest in your log that is a dungeon quest of the journey or a goal a small map mark (U216, questlog-marks until U318), none on the others (a stand-in on a character without one: the first quest in the log as one of this chapter's dungeon quests); on the map's top right corner our round crest, drawn like the game's map buttons, left of Overlord's round button when Overlord is on", function()
  marksStandIn()
  questLogShared(false)
end, { game = true, wait = 0.6 })
shot("questlog-together", "The game's quest log (Journey Together section)", "The quest you share with Brannic in the details: under its description, above the game's Rewards box and not behind it (U271), in the game's own fonts, a Journey Together heading like the game's Description, a line for Brannic (class icon, name, step or count, online or when last seen), the answer, then Ask to group up (U270, U271); on the map your class icon where you stand (Brannic is made up: no spot of his)", function()
  questLogShared(true)
end, { game = true, wait = 0.6 })
shot("questlog-crest", "The game's quest log (the crest's menu)", "As before, the crest clicked: the game's own menu (drawn like the map's Filter menu, at the mouse pointer) with Journey Together at the top, then Chapter and Quests (U271)", function()
  local QM = questLogShared(true)
  if not QM then return "same" end
  -- (Part of the game has the map's tabs, not the crest: the picture was the last one's, the check of 26 Nov 2026. The
  -- tour runs in Its own book; a missing crest is a problem, not a quiet picture.)
  if not (QM.crest and QM.crest:IsShown()) then error("no crest on the map") end
  QM:OpenMenu(QM.crest)
end, { game = true, wait = 0.6 })
shot("questlog-book", "The game's quest log (Quests from the crest's menu)", "Quests chosen in the crest's menu: the book opens at the shared quest above the game's world map, which stays open under it (the owner, 20 Nov 2026: closing it from our code risks taint)", function()
  local QM = questLogShared(true)
  local items = QM and QM:MenuItems() or {}
  -- (The last shot's menu closes first, as a click on its item closes it: it stayed open under this shot, the check
  -- of 21 Nov 2026 00:38.)
  local mgr = Menu and Menu.GetManager and Menu.GetManager()
  if mgr and mgr.CloseMenus then mgr:CloseMenus() end
  if items[2] then items[2][2]() end
end, { game = true, wait = 0.6 })
-- U213: the dungeon quest log. A stand-in: the first step of your first chain to start earlier done (a character seldom
-- has one under way); put back by the next shot, or by Finish.
local logDone
local function logBack()
  if logDone then logDone.h.questsDone[logDone.id] = logDone.was; logDone = nil end
end
shot("quests-dungeon-log", "Quests (Dungeon quests tab)", "The dungeon quest log as a level 20 sees it (U213; the owner, 17 Nov 2026): on the left First: Chapter N, this chapter's quests to finish first, each dungeon's name once without its chapter; on the right For later dungeons folded (U293): one line per later dungeon, in the journey's order, \"Blackfathom Deeps  ·  Chapter IV  ·  4 quests open to you\" with a + (a click shows its quests under it); in each dungeon the started ones first, the first with a gold dot (U292) (a stand-in: the first step of the first chain done), then the others. Each quest a short row as on the Dungeon page's Quests tab: its status icon and name, the faces of who else has it (U266), its status when it has one, its level only while not open to you, how far along a chain; no map buttons and no steps (a click opens its card on its Dungeon page, U310)", function()
  if realFinished then ns.Quests.Finished = realFinished end
  marksBack() -- (questlog-list's stand-in)
  ns.QuestLists.viewLevel = 20
  local f, me = cur(), ns.Me()
  local h = ns.Hero:Get(f, me)
  -- (A chain's first step in the log itself, Open now: the check of 16 Nov 2026 picked the Deadmines' chain, cleared
  -- by then, and Under way stayed empty.)
  for _, row in ipairs(h and ns.QuestLists:Log(f, me).open or {}) do
    if not logDone and row.step and row.k == 1 then
      h.questsDone = h.questsDone or {}
      logDone = { h = h, id = row.step.id, was = h.questsDone[row.step.id] }
      h.questsDone[logDone.id] = true
    end
  end
  local p = pf("quests"); p.sel = nil; p.tabs.buttons[2]:Click()
end)
-- The first later dungeon with a quest that opens soon, opened; folded back in overview-dquests.
local laterHead
shot("quests-dungeon-later", "Quests (Dungeon quests tab, what opens soon)", "For later dungeons as a level 20 sees it, the first dungeon with a quest that opens within 5 levels opened (the owner, 27 Nov 2026: the Stockades' chain in the Wetlands was left out): its quests open to you first, then those that open later, each saying Opens at level N in red, without the gold dot; a dungeon with nothing open yet says the lowest level in red on its line", function()
  for _, h in ipairs(pf("quests").log[2].heads.items) do
    if not laterHead and h:IsShown() and not h.open then
      for _, r in ipairs(ns.QuestLists:Plan(cur(), ns.Me()).early) do
        if r.key == h.key and r.at then laterHead = h break end
      end
    end
  end
  if laterHead then laterHead:Click() end
end)
shot("overview-dquests", "Overview (Your dungeon quests)", "Your dungeon quests › on the banner's top right opens the dungeon quest log at the book's right side, like the Inbox (U215): First: Chapter N above For later dungeons, as on the tab, a heading per dungeon (U230; under For later dungeons one folded line each, U293), then each quest a short row as on the tab (a click opens its card on its Dungeon page, U310)", function()
  if laterHead and laterHead.open then laterHead:Click() end
  laterHead = nil
  page("overview"); W():OpenPanel("dquests")
end)
shot("quests-attune-none", "Quests (Attunements, level 30)", "None open yet: when the first one opens", function()
  logBack()
  W():HidePanels()
  ns.QuestLists.viewLevel = 30
  page("quests")
  local p = pf("quests"); p.sel = nil; p.tabs.buttons[3]:Click()
end)
-- The row of an attunement on the Attunements tab, by its key (the list is sorted by start level).
local function attRow(key)
  for i, a in ipairs(ns.QuestLists:Attunements(ns.Fellowship:Current(), ns.Me())) do if a.key == key then return i end end
end
-- Made-up progress on one attunement (a character seldom has any): you on its third step, Brannic on its second, Corwin
-- on its first, Elyra through it. Put back in "heroes", or by Finish.
local function attBack() if TR.realProgress then ns.QuestLists.Progress, TR.realProgress = TR.realProgress, nil end end
shot("quests-attune", "Quests (Attunements & keys tab)", "The grid with an icon on each row and every other row banded; the longest chain but Onyxia's chosen, with made-up progress: its steps as boxes joined by lines, as the Attune addon draws a chain (U214): done in green, the step you are on in gold with You are here, the rest plain; who is on each step under it; their cells in the grid (as seen at level 60)", function()
  local QL = ns.QuestLists
  QL.viewLevel = 60
  -- (The first row, the Scarlet Key, has no quest: no steps at all, the check of 26 Nov 2026.)
  local list, sel = QL:Attunements(cur(), ns.Me()), nil
  for i, a in ipairs(list) do
    if a.key ~= "ony" and #a.steps > 1 and (not sel or #a.steps > #list[sel].steps) then sel = i end
  end
  local a = list[sel or 1]
  local n = #(a and a.steps or {})
  local at = { [ns.Me()] = math.min(3, n), [full("Brannic")] = math.min(2, n), [full("Corwin")] = 1, [full("Elyra")] = n + 1 }
  TR.realProgress = TR.realProgress or QL.Progress
  QL.Progress = function(ql, f, x, name)
    local p = TR.realProgress(ql, f, x, name)
    local k = x == a and at[name]
    if not k then return p end
    for i = 1, n do p.steps[i] = i < k end
    p.n, p.at, p.done = k - 1, k <= n and k or nil, k > n
    return p
  end
  pf("quests").attSel = sel or 1; W():Refresh()
end)
shot("quests-attune-ony", "Quests (Onyxia's steps)", "A long attunement chain: a box per step, the line between them green up to the step you are on (U214), none under the last; Track under the steps (U374)", function()
  pf("quests").attSel = attRow("ony"); W():Refresh()
end)
-- U374: a raid's page has its quests; its attunement first, as on the Attunements tab, with the same made-up steps.
shot("raid-quests", "A raid's page, Quests (U374)", "Onyxia's Lair (where the game has it): The raid and Quests tabs; under 1. Attunement its attunement first, a row like a chain's with its steps open and the step you are on picked, then its quests (Victory for the Alliance or the Horde's) under Starts inside; on the right the step's card with Track", function()
  local key = ns.Raid("ony") and "ony" or ns.RAIDS[1][1]
  ns.DungeonPage:Open(key, "att:" .. key)
end)
shot("heroes", "Adventurers", "Banner with the count under its name (\"4 Adventurers · Alliance · led by\", U201), the roles right under it (no number tiles: U190), no title over the right page: Invite Adventurers heads it (U201), no tournament line while it is off, no level track (its home is the Chapter page, U168), every Adventurer with a 3D head (yours) or class crest, status and XP", function()
  ns.QuestLists.viewLevel = nil; attBack()
  local p = pf("quests"); p.attSel = nil; p.tabs.buttons[1]:Click(); page("heroes")
end)
-- Presence and versions (28 Oct 2026): Brannic's addon is older than Elyra's and not heard (the game still shows him
-- online), Elyra is AFK, Corwin offline. Brannic keeps his old version for the rest of the tour (Needs attention).
shot("heroes-presence", "Adventurers (presence, old addon)", "The cards on the left page (U196): green ring with Addon not heard (Brannic; his old version in the card's tooltip only, one state at a time), yellow AFK (Elyra), red Offline (Corwin), green Online (you)", function()
  dev("hero Brannic version 0.9.0"); dev("hero Elyra version 0.9.2")
  dev("hero Brannic quiet"); dev("hero Elyra afk"); dev("hero Corwin offline")
  page("heroes"); top(pf("heroes").scroll); top(pf("heroes").lscroll)
end)
shot("heroes-old-yours", "Adventurers (your addon is old)", "The toast Update the addon, as a newer version heard in the guild or group brings it (toast-version until U318), and the line at the top of the page", function()
  -- A development copy is never old: pretend this one is 0.9.1 for the shot (put back right after).
  TR.realVersion = ns.VERSION
  ns.VERSION, ns.Hero.toldNewer = "0.9.1", nil
  dev("hero Elyra version 0.9.2")
  W():Refresh()
end, { toast = true })
prep(function()
  ns.VERSION = TR.realVersion
  for _, name in ipairs(PRETEND) do dev("hero " .. name .. " online") end
  W():Refresh()
end)
-- A fellowship as it is on an evening (the owner, 3 Dec 2026, for the README: "Retake with actual dummy adventurer data
-- basen on possible scenarios"): four more pretend Adventurers, each class its own, levels apart, the three roles, and
-- the states a fellowship has: online, AFK, offline since two days ago, addon not heard, a Friend of the fellowship.
-- Put straight into the tour's fellowship for this picture (no change sent, nothing in the History), taken out after.
-- { name, class, role, level, presence, friend }
TR.CROWD = {
  { "Fenna", "DRUID", "Healer", 18, "online" },
  { "Darrow", "ROGUE", "DPS", 19, "afk" },
  { "Isolde", "PALADIN", "Tank", 16, "offline" },
  { "Thoren", "HUNTER", "DPS", 21, "quiet", true },
}
shot("heroes-fellowship", "Adventurers (a fellowship of eight)", "Seven Adventurers on the left page, a card each: you, Brannic (Warrior), Elyra (Priest), Corwin (Mage), Fenna (Druid, Healer, online), Darrow (Rogue, AFK), Isolde (Paladin, Tank, Offline, as of 2 days ago); on the right page under Friends of the fellowship (1) Thoren (Hunter, Addon not heard); levels 16 to 21, each with their XP; under the banner 7 Adventurers and 1 Friend, the roles counting the new ones (in the README's run: two Tanks, two Healers)", function()
  local f, now = cur(), time()
  for _, x in ipairs(TR.CROWD) do
    local n = ns.Dev:Fake(x[1])
    f.members[n] = { role = x[3], class = x[2], level = x[4], joined = now - 9 * 86400, friend = x[6] }
    ns.Hero:Store(f, n, { level = x[4], xp = 1400 * (x[4] - 12), xpMax = 1000 * x[4], class = x[2], ver = ns.VERSION }, now)
    if x[5] == "offline" then ns.Hero:Get(f, n).heard = now - 2 * 86400 -- (last heard two days ago)
    elseif x[5] ~= "online" then dev("hero " .. x[1] .. " " .. x[5]) end
  end
  ns:Fire("HEROES", true)
  pf("heroes").sel = nil; page("heroes"); top(pf("heroes").scroll); top(pf("heroes").lscroll)
end)
prep(function()
  local f = cur()
  for _, x in ipairs(TR.CROWD) do
    local n = full(x[1])
    f.members[n] = nil
    if f.heroes then f.heroes[n] = nil end
    ns.Dev.game[n], ns.Dev.fakes[n] = nil, nil
  end
  ns:Fire("HEROES", true)
  W():Refresh()
end)
shot("inspect", "Inspect an Adventurer", "Someone not near (pretend Adventurers cannot be drawn): their class crest and when last near (U3), no empty model box, the name in the page's ink (#47); under it XP, Whisper / Invite, then This chapter (no number tiles, U205). Right: his gear as the game's character window lays it out: head to wrist on the left, hands to trinkets on the right, the weapons under them, each icon in its quality's border with its name and item level, the average item level at the top; nothing said twice (#127)", function()
  -- Brannic shares gear (your items as a stand-in), so the slots and their tooltips (Shift compares) show.
  dev("hero Brannic gear")
  local p = pf("heroes"); p.sel = full("Brannic"); W():Refresh()
end)
shot("inspect-offline", "Inspect an Adventurer who is offline", "Brannic offline: his gear as of the last time he was online, said at the foot of the right page (the owner after the check of 26 Nov 2026)", function()
  dev("hero Brannic offline"); W():Refresh()
end)
prep(function() dev("hero Brannic online"); W():Refresh() end)
shot("inspect-me", "Inspect yourself", "You in 3D on the stage, whole from head to feet in its middle (shot 107 of the check of 28 Nov 2026 19:09), the stage in the thin gold line of every picture in a page (no jewelled frame: the style guide's edges), role, secondary role, I'm away under it; your gear on the right page, with no line about who shared it (#57)", function()
  local p = pf("heroes"); p.sel = ns.Me(); W():Refresh()
end)
shot("inspect-me-bottom", "Inspect yourself (scrolled)", "Friend of the fellowship (the Leader always counts), how to play another character here", function()
  -- (Its heading at the top, not the list's end with the heading scrolled away: the check of 29 Nov 2026 19:18, shot 108.)
  local p = pf("heroes"); local _, _, _, _, y = p.friendHead:GetPoint(1)
  if not (p.friendHead:IsShown() and y and p.iscroll:Reveal(-y, math.huge)) then return bottom(p.iscroll) end
end)
-- A Friend of the fellowship (SPEC §1.1): Elyra becomes one for these two shots.
prep(function() dev("hero Elyra friend") end)
shot("heroes-friend", "Adventurers (a Friend of the fellowship)", "Elyra's card on the right page under Friends of the fellowship (1), open at first while there are a few (U199), in teal; \"1 Friend\" beside the roles, \"... and 1 Friend\" in the line under the banner (U201); the invite box open, with As a Friend of the fellowship", function()
  local p = pf("heroes"); p.sel = nil; ns.char.heroesOpen = nil; page("heroes"); top(p.scroll)
end)
shot("heroes-friend-folded", "Adventurers (Friends folded)", "On the right page, Invite Adventurers folded (a click folds it, U196) and under it Friends of the fellowship (1), folded by a click with the game's plus button (U199); Elyra's card not on the left page", function()
  local p = pf("heroes"); p.sel = nil; ns.char.heroesOpen = { inviteShut = true, friends = false }; page("heroes"); top(p.scroll)
end)
shot("inspect-friend", "Inspect a Friend of the fellowship", "Friend of the fellowship by her name, in teal", function()
  local p = pf("heroes"); p.sel = full("Elyra"); W():Refresh()
end)
prep(function() dev("hero Elyra friend off"); pf("heroes").sel = nil; ns.char.heroesOpen = nil end)
-- Needs attention is in the Inbox since U144 (on Manage until the rebuild).
shot("inbox-attention", "Inbox: what needs attention (Leader)", "Brannic on an older addon: a dimmed row after the answers, with Their card; no row for Corwin below the floor (U240); the Inbox button counts only the answers (U144, U106, U212)", function()
  pf("heroes").sel = nil; dev("hero Corwin level 18"); page("heroes"); W():OpenPanel("inbox")
end)
prep(function() W():HidePanels() end)
-- The Leader makes a member a Friend of the fellowship and back (the owner, 10 Nov 2026): the row's menu, opened.
shot("heroes-friend-menu", "Adventurers: the Leader's three dots", "The Leader's tools here since U202 (heroes-leader until U318): three dots at the top right of every card but yours, the level left of them, nothing overlapping; ADMIN in the sidebar has Journey Admin alone. Elyra's three dots open the game's own menu by her card, Journey Together at its top (U305): Mark away, Make a Friend of the fellowship, Make Leader, Remove in red; the menu whole, over the page", function()
  page("heroes")
  for _, r in ipairs(W().pageFrames.heroes.cards.items) do
    if r:IsShown() and r.who == full("Elyra") then r.menu:Click() end
  end
end)
prep(function()
  local mgr = Menu and Menu.GetManager and Menu.GetManager()
  if mgr and mgr.CloseMenus then mgr:CloseMenus() end
end)
-- U51: an invite to someone offline, sent an hour ago (written straight into this copy: no whisper goes out).
shot("heroes-invite-offline", "Adventurers: an invite waiting for someone offline", "Under Invite Adventurers: Jtfnobodyhere  Offline · 23 hours left on one line (U204), a thin bar under it nearly full (U57, on this page since U197); its tooltip: Jtfnobodyhere is offline. The invite stays open for a day and reaches them when they come online. The Inbox says: The invite to Jtfnobodyhere is still open: 23 hours left (U144)", function()
  local name = full("Jtfnobodyhere")
  cur().invites[name] = time() - 3600
  ns.Sync.sent[name] = { offline = true, at = GetTime() } -- (at: the courier's round reads it, as for a real one)
  pf("heroes").sel = nil; page("heroes")
  for _, r in ipairs(pf("heroes").invRows.items) do if r:IsShown() and r.who == name then r:GetScript("OnEnter")(r) end end
end)
prep(function()
  GameTooltip:Hide()
  local name = full("Jtfnobodyhere")
  cur().invites[name] = nil; ns.Sync.sent[name] = nil
end)
-- Names filled in as in the game's mail box (6 Nov 2026), from a pretend list of people met lately.
-- With two pretend guild members and friends online: in their class colours, with their levels (6 Nov 2026).
shot("heroes-invite-suggest", "Adventurers: names filled in as you type", "\"Zan\" typed: Zanara Moonbrook filled in with the rest highlighted; under the box four names: Zanara (priest white, Level 23 · Guild) and Zandar (warrior brown, Level 31 · Friend) online in their class colours, then Zandor and Zandrel (Played with lately)", function()
  local hp = pf("heroes"); hp.sel = nil; page("heroes")
  ns.Dev.pretendNames = { "Zandrel Brightwater", "Zandor Stonefist" }
  local Fr = ns.Friends
  Fr.all, Fr.allAt, Fr.allMe = {
    { name = ns.FullName("Zanara Moonbrook"), online = true, source = "guild", class = "PRIEST", level = 23 },
    { name = ns.FullName("Zandar Flintbeard"), online = true, source = "friend", class = "WARRIOR", level = 31 },
  }, GetTime(), ns.Me()
  local p = pf("heroes")
  p.invite.edit:SetFocus()
  p.invite:SetText("Zan"); p.invite.edit:GetScript("OnTextChanged")(p.invite.edit, true)
end)
prep(function()
  local p = pf("heroes")
  ns.Dev.pretendNames, ns.Friends.all = nil, nil
  p.invite:SetText(""); p.invite.edit:ClearFocus(); p.suggest:Hide()
end)
-- Editing the rules, from the Rules page's Edit the rules (U143; a tab of Manage until the rebuild).
shot("rules-edit", "Rules: editing (Leader)", "Rules marked in the sidebar; the rules as a draft: size, play style, every rule, from Level together with no summary box above it (U222); at the left page's foot the bar says Changes stay a draft until you publish, with Done; no box over the form saying so (U228); the title Rules and its line under the parchment's printed band of runes and corner arcs, the band and arcs whole; on the right page the list ends above the printed flourish at its foot (option A, the owner's note 116 of the check of 29 Nov 2026)", function()
  local p = pf("rulesadmin")
  if p then p.picks = nil end
  page("rules"); pf("rules").editBar.btn:Click()
end)
-- The Publish bar with a change waiting (7 Nov 2026: the owner found no Publish for the rules).
shot("rules-edit-draft", "Rules: editing (a change waiting)", "One rule changed, the left page scrolled to its foot: the bar stays in sight under it, gold, with 1 change not published, Discard and Publish (both go back to the Rules page)", function()
  local p = pf("rulesadmin")
  if not p then return end
  local ctl = p.form.controls[1]
  for _, b in ipairs(ctl.buttons) do
    if b.value ~= cur().rules.floorTol then b:GetScript("OnClick")(b) break end
  end
  p.lscroll:Reveal(p.lscroll.contentHeight or 0, 1) -- to the foot of the form
end)
prep(function()
  local p = pf("rulesadmin")
  if not p then return end
  p.picks = nil
  p.lscroll:ToTop()
  W():Refresh()
end)
-- X2 (SPEC §9): the Tour fellowship with Hardcore and ten shared lives for these shots; Brannic falls (where you are,
-- fighting a Defias Pillager). Put back after them.
prep(function()
  local f = cur()
  TR.chalKeep = { f.challenges, f.challengesOff, f.falls }
  f.challenges, f.challengesOff, f.falls = { hardcore = true, shared = 10 }, nil, nil
  dev("hero Brannic fall")
  -- The made-up deeds and tallies (F1, above) agree with this one fall: Brannic first to fall, now, and once (the check
  -- of 26 Nov 2026: "First to fall · 7 min ago" and five falls beside 9 of 10 lives).
  local t = GetServerTime and GetServerTime() or time()
  for _, n in ipairs(PRETEND) do
    local h = f.heroes and f.heroes[full(n)]
    if h and h.deeds then h.deeds.fall = n == "Brannic" and t or nil end
    if h and h.tally then h.tally.falls = n == "Brannic" and 1 or nil end
  end
end)
shot("heroes-fallen", "Adventurers (a Fallen Adventurer)", "Hardcore: Brannic's card a memorial (greyed crest with a skull, violet, no Online), on the right page under the Fallen (1), open at first while there are a few (U196, U199); Fallen, with the place, day and foe on the line (his level is the card's number); 1 Fallen beside the roles; no Recent history on the left (its fall is in Since last time)", function()
  -- Open at first with one Fallen (U199: closed at first, U108, hid this card; check of 14 Nov 2026, 14:51).
  pf("heroes").sel = nil; ns.char.heroesOpen = nil; page("heroes"); top(pf("heroes").scroll); top(pf("heroes").lscroll)
end)
shot("inspect-fallen", "Inspect a Fallen Adventurer (his memorial)", "In memory of Brannic: his greyed crest with a skull on the dimmed stage, where, when and fighting whom, honoured in the Chronicle; at the foot Guild Together's memorial stone with its candle, \"Candles lit by Elyra, Corwin.\" and Light a candle (U41, U48); no gear. Right: his journey (joined, fell, days together, dungeons, firsts), no number tiles (U205), no XP or Invite", function()
  -- U41: two pretend Adventurers light a candle (once each; they go with the falls when the challenges are put back),
  -- now: he fell just now (a minute and two before his fall, the check of 26 Nov 2026). Elyra's a second first: at one
  -- time they go by name, Corwin first (the review of 26 Nov 2026).
  local f = cur()
  ns.Fellowship:Apply(f, { k = "candle", name = full("Brannic") }, full("Elyra"), time() - 1)
  ns.Fellowship:Apply(f, { k = "candle", name = full("Brannic") }, full("Corwin"), time())
  local p = pf("heroes"); p.sel = full("Brannic"); W():Refresh()
end)
prep(function() pf("heroes").sel = nil; ns.char.heroesOpen = nil end)
shot("chronicle-fallen", "Chronicle (a memorial)", "In memory of Brannic: level, place, day and foe; a shared life lost, 9 of 10 left; Elyra and Corwin lit a candle for Brannic, with the flame and the chip Candle (U41)", function() chronicle("all") end)
shot("chronicle-firsts-fallen", "Chronicle (Firsts, under a challenge)", "First to fall in violet with a silver ring, not gold; only the next open level medal names who is closest (\"22 of 30\" with its ring of dots, U42), the higher ones Nobody yet", function()
  chronicle("first")
end)
-- The candles as the Overview opens after Brannic's fall: his goes out now (the lives seen were 10), so the shot catches
-- the snuff: dark, with a curl of smoke above it (none with Reduce effects); the lit ones with a warm halo.
shot("overview-lives", "Overview (shared lives)", "On the banner's picture, top left, the shared lives in light words and a row of candles: 9 of 10 lit with a warm halo, Brannic's going dark with a curl of smoke; a click opens the rulebook", function()
  ns.char.livesSeen = ns.char.livesSeen or {}
  ns.char.livesSeen[cur().id] = 10
  page("overview")
end)
shot("rules-challenges", "Rules (the challenges)", "The rulebook's last article: a block for Hardcore and one for Shared lives, each with its icon in a gold ring, the lives left on their own line and the candles under it; the Fallen and starting anew after them. Right, under Propose a change: only the votes, no tiles (U206)", function()
  page("rules"); bottom(pf("rules").rscroll)
  -- (The article from its heading, not the list's end: the check of 29 Nov 2026 19:18, shot 123.)
  local p = pf("rules"); local _, _, _, _, y = p.chal.head:GetPoint(1)
  if not (p.chal.head:IsShown() and y and p.lscroll:Reveal(-y, math.huge)) then bottom(p.lscroll) end
end)
shot("rules-edit-challenges", "Rules: editing (challenges)", "Each challenge with Turn off (for good; it asks first), above the size and the play style", function()
  page("rulesadmin"); top(pf("rulesadmin").lscroll)
end)
-- X3-X5: Ironman Fellowship, Walk everywhere, Lord of the Rings and Race to 60; Brannic takes a flight path and trades
-- outside, and finds the Ring.
prep(function()
  local f = cur()
  f.challenges, f.falls, f.broken, f.ring, f.race = { ironman = true, hardcore = true, white = true, walk = true, ring = true, race = true }, nil, nil, nil, nil
  dev("hero Brannic break taxi")
  dev("hero Brannic break potion")
  dev("hero Brannic ring")
end)
shot("heroes-broken", "Adventurers (broken challenges, the Ring)", "Brannic's card: the Ring in a gold ring on his portrait's corner (U50); a small red mark after his name for his broken challenges (which ones on hover: the check of 30 Nov 2026), no Ring-bearer there", function()
  pf("heroes").sel = nil; page("heroes"); top(pf("heroes").scroll); top(pf("heroes").lscroll)
end)
shot("chronicle-broken", "Chronicle (broken rules, the Ring)", "Brannic took a flight path, breaking Walk everywhere; used a potion, breaking Ironman Fellowship; found the Ring", function() chronicle("all") end)
-- The rulebook's left page from a challenge's block, its icon and name at the top (at the page's foot a block was cut
-- in half under the title, the check of 26 Nov 2026).
local function chalBlock(key)
  local p = pf("rules")
  for _, b in ipairs(p.chal.blocks.items) do
    local _, _, _, _, y = b:GetPoint(1)
    if b:IsShown() and b.key == key and y then return scrollTo(p.lscroll, -y) end
  end
  bottom(p.lscroll)
end
shot("rules-challenges-more", "Rules (the challenges, X3-X5)", "The article from Lord of the Rings down: a block for each challenge with its icon; who carries the Ring, Broken by Brannic in red under Walk everywhere and Ironman Fellowship, Race to 60's clock, each on its own line. No tiles on the right (U206)", function()
  page("rules"); chalBlock("ring"); bottom(pf("rules").rscroll)
end)
-- U49: the Ring went from Brannic to Corwin (written straight into this copy; the prep after puts it back).
shot("rules-ring-road", "Rules (the Ring's road)", "Under Lord of the Rings: The Ring's road as a path, Brannic then Corwin, each with a class icon, a gold line between, the Ring on Corwin (U58); the rule ends with how the Ring passes on (U53)", function()
  local r = cur().ring
  if r then
    r.first = { who = r.who, item = r.item }
    r.passes = { { from = r.who, to = full("Corwin"), t = time() } }
    r.who, r.guid = full("Corwin"), nil
  end
  page("rules"); chalBlock("ring")
end)
-- U55: Corwin carries it now; the standings (on the Chapter page since U139) mark him.
shot("chapter-ring-bearer", "Chapter (the Ring-bearer)", "Where we stand: a small ring after Corwin's name, his presence mark after it; nobody else has one (U55)", function()
  local p = pf("chapter"); p.sel = nil; page("chapter"); top(p.rscroll)
end)
shot("rules-edit-ironman", "Rules: editing (Ironman Fellowship)", "Hardcore Fellowship and White gear only: Held by Ironman Fellowship instead of Turn off", function()
  page("rulesadmin"); top(pf("rulesadmin").lscroll)
end)
prep(function()
  local f, k = cur(), TR.chalKeep
  if k then f.challenges, f.challengesOff, f.falls = k[1], k[2], k[3] end
  f.broken, f.ring, f.race = nil, nil, nil
  TR.chalKeep = nil
  W():Refresh() -- (the editor behind leave-confirm still listed the challenges)
  top(pf("rules").lscroll)
end)
shot("leave-confirm", "Leave as the leader (asks first)", "Who leads after you", function()
  W():Confirm(ns.Fellowship:LeaveQuestion(cur()), L.LEAVE_SHORT, function() end)
end)
shot("rules-vote", "Rules (an open vote)", "Brannic's proposal with Yes / No on the right page; the rulebook on the left", function()
  hideOverlays(); dev("hero Brannic propose"); page("rules"); top(pf("rules").lscroll); top(pf("rules").rscroll)
end)
shot("rules-vote-passed", "Rules (a passed vote)", "Passed, the rule changed", function()
  dev("hero Elyra vote yes"); dev("hero Corwin vote yes"); W():Refresh()
end, { toast = true })
shot("rules-goon", "Rules (go on without them)", "Corwin, below the floor, has held the chapter for 8 days: under Open votes, Go on without them with his line and Start a vote (U376)", function()
  hideOverlays(); TR.goonLevel = ns.Hero:Level(cur(), full("Corwin")); dev("hero Corwin held"); page("rules"); top(pf("rules").rscroll)
end)
prep(function()
  dev("level off")
  if TR.goonLevel then dev(("hero Corwin level %d"):format(TR.goonLevel)) end
  TR.goonLevel = nil
end)
-- U375: Own pace for one picture (put back after).
shot("chapter-own", "Chapter (Own pace)", "The chip says Your chapter; the left page, your chapter's dungeons, each row with the faces of who still needs it and Invite while one of them is online; the right page, Where we stand: who is in which chapter (U375)", function()
  local f = cur()
  TR.ownKeep = { rules = f.rules, reached = f.reached, reopenV = f.reopenV, from = {} }
  for name, m in pairs(f.members) do
    TR.ownKeep.from[name] = m.from
    local h = ns.Hero:Get(f, name)
    if h then h.op = true end
  end
  ns.Fellowship:SetRules(ns.Rules.WithStyle(f.rules, "own"))
  local p = pf("chapter"); p.sel = nil; page("chapter"); top(p.lscroll); top(p.rscroll)
end)
prep(function()
  local f, k = cur(), TR.ownKeep
  if k then
    ns.Fellowship:SetRules(k.rules)
    f.reached, f.reopenV = k.reached, k.reopenV
    for name, m in pairs(f.members) do m.from = k.from[name] end
  end
  TR.ownKeep = nil
end)
shot("gatherings-empty", "Gatherings (none yet)", "The left page: Schedule, the week ahead as seven plain day cards (U4), then no Gatherings yet; the right page: how Gatherings work with the campfire under it (the owner, 26 Nov 2026)", function()
  hideOverlays(); page("gatherings")
end)
shot("gather-form", "Schedule a Gathering", "The form, What on the dungeon to run next, not Something else (U129)", function()
  ns.GatherForm:Open()
end)
shot("gatherings", "Gatherings", "The left page: Schedule, the week ahead as day cards, four to a row, whole, a day with a Gathering on its dungeon's picture with the class icons of who is coming, the chosen one marked (U4), a day without one says when most of you play (U122); then Upcoming, each with its time, name and answer count, no answer buttons on the rows, each a light card, the chosen one in the card's chosen look (U193). The right page: the chosen one with Coming / Maybe / Can't come, who is coming in the same words, Cancel the Gathering on its own line under them, and How it works, nothing cut at its foot (the owner, 26 Nov 2026)", function()
  hideOverlays()
  dev("hero Brannic plays 19-22"); dev("hero Elyra plays 19-22"); dev("hero Corwin plays 20-21")
  ns.Gatherings:Schedule("wc", "bring potions", time() + 26 * 3600)
  ns.Dev:Hero("Brannic", "gather", TR.look.gather)
  page("gatherings")
end)
-- U274: you and Brannic open to group up (made up; put back after heroes-company).
shot("tracker-company", "The tracker (open to group up)", "Your tick right of who is online's count in the tracker's icon row (U307), in colour while you are open to group up; the mouse on that icon: \"3 online: Brannic, Elyra, Corwin\" with Brannic's mark after his name, then \"Click to invite Brannic: open to group up.\" (U274)", function()
  local h = ns.Hero:Get(cur(), full("Brannic"))
  if h then TR.brannicWas = { h.heard, h.offline }; h.uc, h.ucAt, h.heard, h.offline = true, time(), time(), nil end
  ns.Together:SetCompany(true)
  ns.Settings:Set("trackerDock", false)
  ns.Toasts.frame:Hide(); W():Close(); ns.Tracker:SetFolded(false); ns.Tracker:Refresh()
  for _, b in ipairs(ns.Tracker.frame.lines or {}) do
    if b.key == "online" and b:IsShown() and b:GetScript("OnEnter") then b:GetScript("OnEnter")(b) end
  end
end)
shot("heroes-company", "Adventurers (open to group up)", "Your card with Open to group up ticked under your status; Brannic's card with the small mark after his name, \"Open to group up for ... Click to invite.\" on hover; nobody else's (U274)", function()
  GameTooltip:Hide(); W():Open("heroes") -- (the tracker's picture closed the book)
end)
prep(function()
  ns.Together:SetCompany(false)
  local h = ns.Hero:Get(cur(), full("Brannic"))
  if h then
    h.uc, h.ucAt = nil, nil
    if TR.brannicWas then h.heard, h.offline = TR.brannicWas[1], TR.brannicWas[2] end
  end
  TR.brannicWas = nil
  ns.Tracker:Refresh()
end)
-- U276: made-up professions, recipes and asks for Brannic and Elyra (put back after crafting-gear).
local CRAFT_KEYS = { "prof", "needs", "crafts", "craftsTime", "cseq", "fa", "onit" }
shot("crafting", "Crafting", "Left, a list of short rows: the search with a shift-clicked item and who can make it; I need, newest first, each with who needs it and who can make it or is on it, your own marked as picked; the professions with who has them and their skill, and those nobody has; Our camp. Right, the picked ask's card: Made and Remove, Who can make it (Brannic), What it takes from his recipe, On it (\"Brannic: on it · clears in 5 days\"); nothing cut off (U276, U321-U325)", function()
  local f, now = cur(), GetServerTime()
  TR.crafting = {}
  for _, name in ipairs({ full("Brannic"), full("Elyra"), ns.Me() }) do
    local h = ns.Hero:Get(f, name)
    if h then
      local was = {}
      for _, k in ipairs(CRAFT_KEYS) do was[k] = h[k] end
      TR.crafting[name] = was
    end
  end
  local b, e = ns.Hero:Get(f, full("Brannic")), ns.Hero:Get(f, full("Elyra"))
  if b then
    b.prof = { { id = 164, n = "Blacksmithing", s = 145 }, { id = 186, n = "Mining", s = 160 } }
    b.crafts, b.craftsTime = { [164] = { 2851, 3470, 2853, 6214 } }, now - 3 * 86400
    b.needs = { { i = 2580, t = now - 600, n = "Reinforced Linen Cape" } }
  end
  if e then
    e.prof = { { id = 197, n = "Tailoring", s = 80 }, { id = 129, n = "First Aid", s = 110 } }
    e.crafts, e.craftsTime = { [197] = { 2570, 2572, 2580, 4343 } }, now
    e.needs = { { i = 3470, t = now - 60, n = "Rough Grinding Stone" } }
  end
  -- Yours (#67 of the check of 26 Nov 2026: the shot had none): you can make Brannic's ask, and you ask for one he makes.
  local m = ns.Hero:Get(f, ns.Me())
  if m then m.crafts, m.needs = { [197] = { 2580 } }, { { i = 2853, t = now - 30, n = "Copper Bracers" } } end
  -- (Your ask's card: what it takes from Brannic's recipe, and Brannic on it two days ago: U323, U324.)
  if b then
    b.fa = { { i = 2853, m = { { 2840, 6 } } } }
    b.onit = { { a = ns.Me(), t = now - 30, at = now - 2 * 86400 } }
  end
  page("crafting")
  local p = pf("crafting")
  -- (The page keeps the last pick, Our camp from crafting-camp or a Gathering's camp link: the first ask, as the
  -- description says. Shots 139, 140 of the check of 29 Nov 2026 showed Our camp.)
  p.pick = nil
  -- (A link of our own when the game has not loaded the item yet: a name typed then found nothing, #67.)
  p.search:SetText(select(2, C_Item.GetItemInfo(2851)) or "|cffffffff|Hitem:2851|h[Copper Chain Belt]|h|r")
  W():Refresh()
end)
shot("crafting-gear", "Crafting (Fellowship-crafted)", "With Fellowship-crafted: Your gear first, each slot a profession makes with what you wear there, red with \"Nobody in the fellowship made it\" where nobody did, and who can make a piece for it at your level with I need (U276)", function()
  local f = cur()
  f.challenges = f.challenges or {}
  TR.craftedWas = f.challenges.crafted
  f.challenges.crafted = true
  local p = pf("crafting"); p.search:SetText(""); page("crafting"); W():Refresh(); top(p.lscroll)
end)
shot("crafting-camp", "Crafting (Our camp)", "Our camp's card: the fire with its places and who knows it (Brannic's bigger campfire, 5 places), What we can bring (Brannic's Sharpening Wheel, Elyra's banner, who could learn one), the camp features nobody can bring in red, Bigger features with where each blueprint is found; the row at the left's foot marked (U328)", function()
  local f = cur()
  if f.challenges then f.challenges.crafted = TR.craftedWas end
  local b, e = ns.Hero:Get(f, full("Brannic")), ns.Hero:Get(f, full("Elyra"))
  if b and b.crafts then
    b.prof[#b.prof + 1] = { id = 185, n = "Cooking", s = 95 }
    b.crafts[185] = { ns.CAMP_BY_KEY.fire5.item }
    table.insert(b.crafts[164], ns.CAMP_BY_KEY.wheel.item)
  end
  if e and e.crafts then table.insert(e.crafts[197], ns.CAMP_BY_KEY.banner.item) end
  local p = pf("crafting"); p.search:SetText(""); p.pick = "camp"; page("crafting"); W():Refresh(); top(p.rscroll)
end)
prep(function()
  local f = cur()
  if f.challenges then f.challenges.crafted = TR.craftedWas end
  for name, was in pairs(TR.crafting or {}) do
    local h = ns.Hero:Get(f, name)
    if h then for _, k in ipairs(CRAFT_KEYS) do h[k] = was[k] end end
  end
  TR.crafting = nil
end)
shot("overview-gatherings", "Overview (the next Gatherings)", "Coming up, on the road ahead: the next two Gatherings, each with its day, time and how many are coming, readable on the picture; they open the page (U155); Coming up's rows on dark bands (suggestion 2 of the check of 29 Nov 2026)", function()
  page("overview")
end)
shot("inbox-full", "Inbox (several items)", "A Gathering, a vote, an ask to group up, over the Overview: the Overview whole under it, dimmed under its veil (suggestion 7 of the check of 29 Nov 2026; dimmed, not hidden: the owner's pick after the check of 29 Nov 2026 19:18)", function()
  dev("hero Corwin propose"); dev("hero Elyra ask")
  W():OpenPanel("inbox")
end, { wait = 0.3 })
-- The fellowship outgrew its rules' size: Duo rules with four companions (put back right after).
local tourRules
shot("inbox-size", "Inbox (a new size)", "Use the rules for a party? Use them / Keep mine (and the toast)", function()
  local f = cur()
  tourRules = f.rules
  ns.Fellowship:SetRules(ns.Rules.WithSize(f.rules, "duo"))
  ns:Fire("FELLOWSHIP")
  W():OpenPanel("inbox")
end, { toast = true, wait = 0.3 })
shot("admin-chapter-2", "Journey Admin (chapter 2)", "Another chapter selected, its dungeons, each with its picture small and square at the left of its card (6 Nov 2026), Bosses: … on its own line under the roles, inside the card (check of 10 Nov 2026)", function()
  if tourRules then ns.Fellowship:SetRules(tourRules); tourRules = nil end
  if ns.char.sizeToasted then ns.char.sizeToasted[cur().id] = nil end
  -- (Chosen after the page opens: opening it chooses the current chapter, the check of 26 Nov 2026.)
  W():HidePanels(); page("admin"); ns.AdminDraft.sel = 2; W():Refresh(); pf("admin").editor:ShowTab("chapter")
end)
shot("admin-back", "Journey Admin (an earlier chapter)", "The chapter before the current one chosen: after its milestones, Back to this chapter (U231), plain, or greyed with the reason under it (Chapter II is complete under today's rules, so Chapter III would open again at once)", function()
  local A = ns.AdminDraft
  A.sel = math.max(1, ns.Journey:CurrentIndex(cur()) - 1); W():Refresh()
  local ed = pf("admin").editor
  ed:ShowTab("chapter")
  -- (As a wheel would: scrolled straight, its upper fade stayed off, the check of 22 Nov 2026 17:52.)
  bottom(ed.rscroll)
end)
shot("admin-bosses", "Journey Admin (boss picker)", "Which bosses a clear needs: its title whole on the band (\"The Deadmines: bosses for a clear\", the dungeon first), a line for each boss, Done close under them", function()
  ns.AdminDraft:PickBosses(cur(), "dm")
end)
shot("admin-shelf", "Journey Admin (Every dungeon)", "The Every dungeon tab: every dungeon by level, the ones that fit chapter 2 in gold, to drag onto a chapter", function()
  hideOverlays(); pf("admin").editor:ScrollToShelf()
end)
shot("admin-add-again", "Journey Admin (a dungeon again)", "Chapter XV: Blackrock Depths clicked in from the shelf, its third placement (also in XIII, XIV); XV enlarged on the ruler (U11)", function()
  hideOverlays()
  local A = ns.AdminDraft
  A.sel = 15; W():Refresh()
  local ed = pf("admin").editor
  ed:AddHere("brd")
  ed:ShowTab("chapter")
end)
shot("admin-journey", "Journey Admin (Whole journey)", "The Whole journey tab: Start over, Import, Export; the bar in gold with Discard and Publish", function()
  pf("admin").editor:ShowTab("journey")
end)
shot("admin-export", "Journey Admin (export)", "The journey string to copy", function()
  ns.AdminDraft.sel = 1
  hideOverlays(); local p = pf("admin"); p.export:Click()
end)
shot("admin-milestone-form", "Journey Admin (add a milestone)", "Kind, value, name, Required or Optional; Pick from your quests open, its list over the form (the owner, 17 Nov 2026: it opened under it)", function()
  hideOverlays(); ns.AdminDraft:MilestoneForm(cur())
  local o = W().overlays.milestone
  if o and o.pick:IsShown() and not (o.pick.menu and o.pick.menu:IsShown()) then o.pick:Click() end
end)
-- The owner, 17 Nov 2026: WoW Forever's goals into a journey made before them.
shot("admin-goals", "Journey Admin (WoW Forever's goals)", "A draft without WoW Forever's goals (taken out for the shot): the Whole journey tab: Start over, Import and Export each a line with what it does, then Add WoW Forever's milestones (U249), all whole above the page's foot", function()
  hideOverlays()
  local A, f, ids = ns.AdminDraft, cur(), {}
  for _, g in ipairs(ns.FOREVER_GOALS) do ids[g.id] = true end
  A:Discard()
  A:Edit(f, function(j)
    for _, ch in ipairs(j.chapters) do
      local keep = {}
      for _, m in ipairs(ch.milestones or {}) do if not ids[m.id] then keep[#keep + 1] = m end end
      ch.milestones = keep
    end
  end)
  page("admin"); pf("admin").editor:ShowTab("journey")
end)
shot("admin-goals-pick", "Journey Admin: which of WoW Forever's milestones, and where", "Add WoW Forever's milestones clicked: a box over the book on the loose page, its title the button's words on the band, a line for each missing milestone (its name and level, ticked), under each, inside its line, a dropdown with its chapter (\"Chapter III: The Wailing and the Wolf\"), the chapter of its level to start with; Done at its foot (the owner after the check of 27 Nov 2026)", function()
  pf("admin").goals:Click()
end)
shot("admin-one-level", "Journey Admin (a 60-60 chapter)", "A one-level chapter added at the end, ready to publish: on the ruler its part after 60, its number enlarged out over the track's end, the chapters before it whole with their numbers; on the right page's paper of the open book, each chapter on the left in a light card like the Chapter page's To do rows, the chosen one drawn chosen (shot 155 of the check of 28 Nov 2026 19:09)", function()
  hideOverlays()
  local A, f, JE = ns.AdminDraft, cur(), ns.JourneyEdit
  A:Discard() -- (admin-goals left one)
  -- (Split the last chapter, then drag the mark to 60: 58-60 and 60-60.)
  A:Edit(f, function(j) local n = JE.Split(j, #j.chapters); if n then JE.SetBoundary(j, n - 1, 60) end end)
  A.sel = #A:Journey(f).chapters
  page("admin"); pf("admin").editor:ShowTab("chapter")
end)
shot("chapter-milestones", "Chapter (milestones)", "A Required level milestone and an Optional one ticked by hand, after the chapter's own, each a row framed like the dungeon rows, gold or green down its left edge (U224): WoW Forever's goals under If you like (U218)", function()
  hideOverlays(); ns.AdminDraft:Discard()
  local f = cur()
  local j = ns.Journey.Clean(f.journey)
  local n = ns.Journey:CurrentIndex(f)
  -- (Added to the chapter's own, so WoW Forever's goals stay for this shot and tracker-all's For the journey.)
  local ms = j.chapters[n].milestones or {}
  ms[#ms + 1] = { id = "tour1", kind = "level", value = j.chapters[n].cap, name = ns.Milestones.DefaultName("level", j.chapters[n].cap), req = true }
  ms[#ms + 1] = { id = "tour2", kind = "tick", name = "Kill Hogger together", req = false }
  j.chapters[n].milestones = ms
  ns.Fellowship:PublishJourney(j)
  ns.Fellowship:Tick("tour2", true)
  pf("chapter").sel = nil; page("chapter"); return bottom(pf("chapter").lscroll)
end)
-- U373: a raid open for you before the journey is complete, as at its attunement's level (Onyxia's Lair: 50 for the
-- Alliance, 55 for the Horde), opened by date for the shot where its day has not come.
shot("raids-early", "Raids (before the journey is complete)", "At the level of a raid's attunement (U373): Raids in the sidebar, its subtitle \"1 open for you\", that raid chosen and in colour with \"Open for you\" and Find group, the others greyed with why (\"Opens at level 60\"), and the help saying each raid opens for you with its attunement or level, and on its day", function()
  local f, E = cur(), ns.Endgame
  local r
  for _, x in ipairs(ns.RAIDS) do if not r and E:Attunement(f, x) then r = x end end
  TR.raidView, TR.raidKey = ns.QuestLists.viewLevel, r and r[1]
  if r then
    ns.QuestLists.viewLevel = E:Attunement(f, r).level + 2
    ns.db.opened = ns.db.opened or {}
    TR.raidOpened = ns.db.opened[r[1]]
    ns.db.opened[r[1]] = ns.db.opened[r[1]] or time()
  end
  if pf("raids") then pf("raids").raid = nil end
  page("raids")
end)
prep(function()
  ns.QuestLists.viewLevel = TR.raidView
  if TR.raidKey then ns.db.opened[TR.raidKey] = TR.raidOpened end
  TR.raidView, TR.raidKey, TR.raidOpened = nil, nil, nil
end)
-- The Endgame, as if the journey were complete (only for this shot; no "Endgame is open" toast).
local tourReached
shot("raids", "Raids (the Endgame)", "Each raid with its picture (Barrow Deeps its own, 6 Nov 2026), attunement and boss progress; a raid not open yet: its picture large and \"Opens in N days · 9 December\" on the right page (U63), its card's ribbon \"Opens in N days\" and no date on the card (U89)", function()
  local f = cur()
  ns.char.endgameSeen = ns.char.endgameSeen or {}
  ns.char.endgameSeen[f.id] = time()
  tourReached = f.reached
  f.reached = #f.journey.chapters + 1
  -- (No "The journey is complete" banner over the Raids pictures: the check of 10 Dec 2026, shot 169.)
  ns.Progress.snap = nil
  -- The first raid chosen, as a player opening the page sees it (the self-test chose its own raid before, and the
  -- right page showed one far down the list; check of 30 Oct 2026, 22:00).
  if pf("raids") then pf("raids").raid = nil end
  page("raids")
end)
shot("raids-mc", "Raids (one raid chosen)", "Molten Core where the game has it: boss progress after two kills, who is attuned, Find group. In WoW Forever (no Molten Core yet) the raid with the most bosses, not open yet: 0 kills (they count from the day it opens), no Find group", function()
  -- Molten Core where the game has it; in WoW Forever (no Molten Core announced) the raid with the most bosses.
  local key = ns.Raid("mc") and "mc"
  if not key then
    local most = -1
    for _, r in ipairs(ns.RAIDS) do
      local n = #(ns.Clears:DataBosses(r[1]) or {})
      if n > most then key, most = r[1], n end
    end
  end
  for _, n in ipairs(PRETEND) do dev("group " .. n) end
  dev("kill " .. key .. " 2")
  dev("group off")
  ns.Picture:Hide()
  page("raids")
  pf("raids").raid = key; W():Refresh()
  ns.Endgame:FindGroup(cur(), key)
end, { toast = true })
prep(function() local f = cur(); if f then f.reached = tourReached end; ns.Picture:Hide(); page("overview") end, 0.3)
prep(function() hideOverlays(); dev("tourney start") end, 0.3)
local tourLevel -- (your level before the sign-up shot put you over the cap)
shot("tourney-signup", "Tournament (sign-up)", "Sign-up open, entrants and seeds, schedule; you over the cap: Sign up greyed, and the red line that says why (U320)", function()
  local f, J = cur(), ns.Journey
  local mine = ns.Hero:Get(f, ns.Me())
  f.rules.tCap = true
  -- (Set on this copy alone, with no level-up: no toast, and no over the cap line in the Chronicle's shot.)
  if mine then tourLevel, mine.level = mine.level, J:CapLevel(f, J:Current(f)) + 1 end
  for _, n in ipairs(PRETEND) do dev("hero " .. n .. " signup") end
  page("tourney")
end)
shot("tourney-bracket", "Tournament (bracket running)", "The bracket across the whole right page: the semifinals spread down it, the final between them, joined by bracket lines in ink; a class icon on every card (U134); your next duel; cards 60 high with class icons and levels (U17)", function()
  local mine = ns.Hero:Get(cur(), ns.Me())
  cur().rules.tCap = false
  if mine and tourLevel then mine.level = tourLevel end
  ns.Tourney:SignUp(true)
  dev("tourney next"); W():Refresh()
end)
shot("inbox-notice", "Inbox (your next duel)", "Your next duel with Open the tournament, counted on the Inbox button until it is fought (U105, U212)", function()
  W():OpenPanel("inbox")
end, { wait = 0.3 })
prep(function() W():HidePanels() end)
shot("tourney-champion", "Tournament (over)", "The winner, between two gold cups (U48), and the hand-over", function()
  local f = cur()
  for _ = 1, 4 do
    local t = f.tourney
    if not t or t.phase ~= "running" then break end
    dev("tourney next")
  end
  W():Refresh()
end)
shot("history", "Chronicle: The fellowship (its story)", "The Chronicle's third tab (U142): joined, rules, votes, Gatherings and the tournament under their days (U132); founded, the number tiles, the chapters so far (U9) and Leaders; the current chapter: now", function()
  page("history"); pf("history").filter = "all"; W():Refresh()
end)
local function format(fmt)
  return function()
    local f = cur()
    local r = {}
    for k, v in pairs(f.rules) do r[k] = v end
    r.tFormat = fmt
    ns.Fellowship:SetRules(r)
    dev("tourney start"); ns.Tourney:SignUp(true)
    for _, n in ipairs(PRETEND) do dev("hero " .. n .. " signup") end
    dev("tourney next")
    page("tourney")
  end
end
shot("tourney-double", "Tournament (double elimination)", "Winners and losers brackets", format("double"))
shot("tourney-groups", "Tournament (groups, then knockout)", "Group tables and the knockout", format("groups"))
shot("tourney-rr", "Tournament (round robin)", "Standings and schedule", format("rr"))
shot("tourney-20", "Tournament (20 entrants)", "Round by round: round 1's winners and byes, round 2 as cards with You, later rounds", function()
  dev("tourney big"); page("tourney")
end)
prep(function() dev("tourney big off") end)
local toastFolds -- (the toast groups' folds before the settings shot)
shot("settings", "Settings", "Folding sections (U10): on the left In the game open (U377, the owner, 7 Dec 2026: \"parts, not a mode\"): Where it lives with its two choices (Journey Together Book Addon lit: the tour runs in the book alone), then each window's tick, its name and ?, its parts after it in one column, two to a line (the Esc menu's under its long name, in the same columns: the check of 8 Dec 2026), all unticked but In the game's quest log and map, none faded; The book (folded to its theme), By the fire, Messages and Help and commands folded to what is set (they take turns); on the right Banners open under three headings, The journey, The fellowship, Dungeons and raids (U86), each heading with a tick of its own that turns its whole group on or off, in line with the ticks under it (U116); The journey and Dungeons and raids folded to their tick, a fold mark and how many are on (\"6 of 6 on\", \"8 of 8 on\"), The fellowship open with its lines two to a line, the last one whole (U233); the tracker folded with what is set; Dungeons and raids folded: \"dungeons: all · raids: open ones\" (U164, U165); where both columns end early, the Companions sketch across the sheet under them (the style guide's full pages)", function()
  ns.AdminDraft:Discard(); W():OpenSettings(); pf("settings"):Fold("toasts", true); pf("settings"):Fold("ingame", true)
  -- (Your folds put back by the next shot.)
  local st = ns.char.setFold or {}
  ns.char.setFold = st
  toastFolds = toastFolds or { st.toasts1, st.toasts2, st.toasts3 }
  for gi = 1, 3 do pf("settings"):FoldToasts(gi, gi == 2) end
end)
shot("settings-toast-point", "Settings: pointing at a toast's line", "Dungeons and raids open; pointing at A dungeon or raid is cleared shows that toast, The Stockade with its picture, also while it is off; no Show an example toast at the heading (U121)", function()
  W():OpenSettings(); pf("settings"):Fold("toasts", true); pf("settings"):FoldToasts(3, true)
  local row = pf("settings").toastRows.clear:GetParent()
  row:GetScript("OnEnter")(row)
end, { toast = true })
shot("settings-tracker-off", "Settings (tracker off)", "The tracker open (the toasts fold), its lines faded while it is off; on the left Help and commands open (The book folds to its theme), under it The key opens: Chapter (U107) and the commands one to a line, what each does in a column after the longest", function()
  if toastFolds then for gi = 1, 3 do ns.char.setFold["toasts" .. gi] = toastFolds[gi] end; toastFolds = nil end
  W():OpenSettings(); pf("settings"):Fold("tracker", true); pf("settings"):Fold("help", true); ns.Settings:Set("tracker", false); W():Refresh()
end)
shot("settings-fire", "Settings: By the fire", "By the fire open on the left (the others fold): Opening (Ask me), Fade the interface (ticked), Camera (Circling), each with its hint on hover; the left page still fits (U333, the owner, 27 Nov 2026)", function()
  W():OpenSettings(); pf("settings"):Fold("fire", true); W():Refresh()
end)
shot("toast-move", "Toast position (move mode)", "The sample banner to drag; Banners open in Settings, its Move now Done", function()
  ns.Settings:Set("tracker", true); W():OpenSettings(); pf("settings"):Fold("book", true); pf("settings"):Fold("toasts", true)
  ns.Toasts:StartMove(); W():Refresh()
end)

-- Toasts on their own (the book closed).
-- more.dungeon may be a function: the place is looked up when the shot is taken (each game has its own list).
local function toast(kind, title, text, more)
  return function()
    ns.Toasts:StopMove(); W():Close()
    local m = more and { dungeon = more.dungeon, map = more.map, kicker = more.kicker } or nil
    if m and type(m.dungeon) == "function" then m.dungeon = m.dungeon() end
    if m and type(m.map) == "function" then m.map = m.map() end
    -- A text can be a function, made when the shot runs: ns.VERSION, say, is set only at ADDON_LOADED, after this file.
    ns.Toasts:Push(kind, type(title) == "function" and title() or title, type(text) == "function" and text() or text, nil, m)
  end
end
-- Show on map's marks for a toast (U248): the first quests of a dungeon whose start is known.
local function dqMap(key)
  return function()
    local QL, list = ns.QuestLists, {}
    for _, q in ipairs(ns.Dungeon(key) and QL:DungeonQuests(cur(), key) or {}) do
      local st = QL:Start(q.id)
      if st and st.x and #list < 3 then list[#list + 1] = { start = st, name = q.name } end
    end
    return QL:ToastMap(list, ns.Dungeon(key) and ns.Dungeon(key)[2])
  end
end
-- A clear message (U7): the place's picture on the left, its name, and who was there in their class colours.
local function cleared(key)
  return function()
    ns.Toasts:StopMove(); W():Close()
    local names = { ns.Me() }
    for _, n in ipairs(PRETEND) do names[#names + 1] = full(n) end
    local k = key()
    if k then ns.Clears:ClearedToast(cur(), k, names) end
  end
end
-- The Deadmines and Molten Core where this game has them, else its first dungeon and raid with a loading screen
-- (WoW Forever: Onyxia's Lair). Asked when the shot runs: the lists are this game's only once the addon has loaded.
local function first(list, want)
  if ns.Dungeon(want) then return want end
  for _, d in ipairs(list) do if ns.DungeonScreen(d[1]) then return d[1] end end
  return list[1] and list[1][1]
end
shot("toast-clear", "Toast: dungeon cleared", "The dungeon's picture, its name and who was there",
  cleared(function() return first(ns.DUNGEONS, "dm") end), { toast = true })
shot("toast-clear-raid", "Toast: raid cleared", "The raid's picture, its name and who was there",
  cleared(function() return first(ns.RAIDS, "mc") end), { toast = true })
shot("toast-clear-new", "Toast: a new Forever dungeon cleared", "Shaper's Terrace with its own picture (6 Nov 2026); another dungeon where this game has no Shaper's Terrace",
  cleared(function() return first(ns.DUNGEONS, "shaper") end), { toast = true })
shot("toast-hero-floor", "Toast: a Hero reaches the floor", "A normal toast", toast("heroFloor", L.T_HERO_FLOOR:format("Brannic"), L.T_HERO_FLOOR_TEXT:format(21, "Corwin")), { toast = true })
shot("toast-chapter", "Toast: chapter unlocked (big)", "The big banner in the middle of the screen, as the game's Level Up banner (U2)", toast("chapter", L.T_CHAPTER:format("IV"), L.T_CHAPTER_TEXT:format("Chains and Tides", 25, 29)), { toast = true })
shot("toast-journey", "Toast: journey complete (big)", "The biggest moment, mid-screen too (U2)", toast("journey", L.T_JOURNEY, L.T_JOURNEY_TEXT:format("Tour")), { toast = true })
shot("toast-chapter-settled", "Toast: chapter unlocked, settled", "After about three seconds the big banner has slid up to the toasts' place (U2)", toast("chapter", L.T_CHAPTER:format("IV"), L.T_CHAPTER_TEXT:format("Chains and Tides", 25, 29)), { toast = true, wait = 3.3 })
shot("toast-gathering", "Toast: a Gathering soon", "The reminder, with the dungeon's picture (U8)", toast("gathering", L.G_SOON,
  L.G_SOON_TEXT:format("The Deadmines", "20:00"), { dungeon = function() return first(ns.DUNGEONS, "dm") end }), { toast = true })
shot("toast-ahead", "Toast: you pull ahead", "Two or more levels above an Adventurer", toast("ahead", L.T_AHEAD:format(3, "Corwin"),
  L.T_AHEAD_TEXT:format("Corwin")), { toast = true })
shot("toast-session", "Toast: session recap (big)", "After playing together: how long, with whom, what you did; with Window: Book a parchment slip in a dark leather edge with brass corners (shot 183 of the check of 28 Nov 2026 19:09)", function()
  ns.Toasts:StopMove(); W():Close()
  ns.Session:Toast({ start = time() - 5100, stop = time(), with = { full("Brannic"), full("Elyra") },
    levels = { { ns.Me(), 20, 22 }, { full("Brannic"), 21, 22 } }, runs = { { key = "dm", cleared = true } }, bosses = 7,
    quests = 9, chapters = { 3 } })
end, { toast = true })
shot("toast-long", "Toast: a long text", "Wraps to more lines; the banner grows; a clear names its dungeon in its title, with its picture (the check of 29 Nov 2026, shot 184)", toast("clear", function() return ns.Dungeon("dm")[2] end,
  -- (A clear's own words, long: the Endgame's line on it named the raids, the check of 29 Nov 2026 19:18, shot 184.)
  L.TOAST_CLEAR_FOR:format("Brannic, Elyra, Corwin, Thalia, Mirabel, Doran, Kestrel, Rowan and you"), { kicker = L.TOAST_CLEARED, dungeon = "dm" }), { toast = true })
-- (Any attunement when none fits: the shot then shows its words, never an error.)
local function attuned()
  local side = UnitFactionGroup("player") == "Horde" and "H" or "A"
  for _, a in ipairs(ns.ATTUNEMENTS) do
    if a.kind == "raid" and not a.raid and ns.Raid(a.key) and (a.side == nil or a.side == side) then return a end
  end
  return ns.ATTUNEMENTS[1]
end
shot("toast-attune", "Toast: an attunement opens", "At the level where it can be started, with the raid's picture (U8); Show on map, where its first step starts, when that is known (U248)",
  -- A raid attunement this game has, for your side, as the game would push it (WoW Forever has no Molten Core, check
  -- of 6 Nov 2026: Onyxia's Lair; its first raid with a picture, Hyjal Summit, needs none and its toast said "you can
  -- start it", the check of 29 Nov 2026 19:18, shot 185).
  toast("attune", function() return L.TOAST_ATTUNE_TITLE:format(attuned().name) end, L.TOAST_ATTUNE_RAID,
    { dungeon = function() return attuned().key end, map = function() return ns.QuestLists:AttuneMap(attuned()) end }),
  { toast = true })
shot("toast-dquest", "Toast: dungeon quests to pick up", "Once per dungeon of this chapter or the next, when its first quest opens to you, with the dungeon's picture (U79) and Show on map under the text (U248)",
  toast("dquest", function() return ns.Dungeon("dm")[2] end, function()
    return L.TOAST_DQ_PICK_IN:format(L.DQ_N_QUESTS:format(3), "Westfall") .. " " .. L.TOAST_DQ_CHAIN:format("Red Silk Bandanas")
  end, { dungeon = "dm", map = dqMap("dm") }), { toast = true })
-- (The prequests done, two quests still at their givers: Almost ready, the owner, 12-13 Nov 2026.)
local function almost()
  return ns.Ready.ReadyToast(ns.Dungeon("dm")[2], { early = 1, earlyOf = 1, toPick = { { zone = "Westfall" }, { zone = "Westfall" } } })
end
shot("toast-dready", "Toast: ready for a dungeon", "Under \"Ready for a dungeon\": \"Almost ready\", \"You have done the prequests for The Deadmines. Pick up 2 quests in Westfall before the run.\" (then, once they are picked up, \"Ready to go\", \"Ready for The Deadmines\"); each once per dungeon of your chapter, never in combat, with its picture (U98); a click opens its page",
  toast("dready", function() return (almost()) end, function() return select(2, almost()) end, { dungeon = "dm", map = dqMap("dm") }), { toast = true })
shot("toast-dallready", "Toast: everyone is ready", "\"Everyone is ready for The Deadmines\": once per dungeon when every counted Adventurer is (U99)",
  toast("dallready", L.T_ALL_READY, function() return L.T_ALL_READY_TEXT:format(ns.Dungeon("dm")[2]) end, { dungeon = "dm" }), { toast = true })
shot("toast-dshare", "Toast: a quest to share", "In a dungeon, \"Share Collecting Memories: Pata needs it.\" with the Deadmines' picture, Share quest and Not now; it stays until answered, then the next quest (U178)", function()
  ns.Toasts:StopMove(); W():Close()
  ns.Toasts:Push("dshare", L.T_SHARE, L.T_SHARE_1:format("Collecting Memories", "Pata"), nil,
    { dungeon = "dm", actions = { { L.SHARE_QUEST, function() end }, { L.NOT_NOW, function() end } } })
end, { toast = true })
shot("toast-invite", "Toast: an invitation", "\"Lea invites you to Band.\" with Accept and Decline; it stays until answered (U109)", function()
  ns.Toasts:StopMove(); W():Close()
  ns.Toasts:Push("invite", L.T_INVITE, L.INBOX_INVITE:format("Lea", "Band"), nil,
    { icon = ns.ICONS.toast_invite, actions = { { L.ACCEPT, function() end }, { L.DECLINE, function() end } } })
end, { toast = true })
shot("toast-dremind", "Toast: a reminder", "\"Pata reminds you: 2 Deadmines quests to pick up.\" with the dungeon's picture and who sent it (U100), and Show on map (U248)",
  toast("dremind", L.REMIND_TITLE, function() return L.REMIND_N:format("Pata", 2, "Deadmines") end, { dungeon = "dm", who = "Pata", map = dqMap("dm") }), { toast = true })
shot("toast-room", "Toast: leave room for the dungeons", "At the stop point (and half a level before it): the dungeon quests will take you to the cap; keep questing, and hand in when the next chapter opens; one title line, no small caps over it (U78, U275; the check of 29 Nov 2026)",
  toast("room", L.TOAST_ROOM_NOW_TITLE, L.TOAST_ROOM_NOW), { toast = true })
shot("toast-handin", "Toast: hand in your quests", "When a chapter opens: \"Hand in 4 now; keep 2 for later.\", opening the Chapter page; one title line, no small caps over it (U275; the check of 29 Nov 2026)",
  toast("handin", L.HANDIN_TOAST_TITLE, L.HANDIN_TOAST:format(4, 2)), { toast = true })
shot("toast-company", "Toast: open to group up", "\"Brannic is open to group up\", \"They would like to group. Invite them?\" with one Invite button; it keeps the usual time (U274); a dark slip like every small banner, as wide as its words, one title line (no wooden tag: one banner look, suggestion 4 of the check of 29 Nov 2026)", function()
  ns.Toasts:StopMove(); W():Close()
  ns.Toasts:Push("company", L.COMPANY_TOAST:format("Brannic"), L.COMPANY_TOAST_TEXT, "heroes", { quick = { L.COMPANY_INVITE, function() end } })
end, { toast = true })
-- U372 (the owner's grilling of 5 Dec 2026): On your quest here too, the toast and the tracker's line.
shot("toast-near", "Toast: on your quest here too", "\"Brannic is on Gnoll Paws here too\", \"You are both on step 2.\" (for a quest without steps \"Invite them to do it together?\") with one Invite button; a company toast, a dark slip like every small banner (U372)", function()
  ns.Toasts:StopMove(); W():Close()
  ns.Toasts:Push("company", L.NEAR_TOAST:format("Brannic", "Gnoll Paws"), L.NEAR_SAME:format(2), "quests", { quick = { L.COMPANY_INVITE, function() end } })
end, { toast = true })
shot("tracker-near", "The tracker (on your quest here too)", "Brannic (made up) online, not in your group, in your zone and on a quest of yours: the tracker's quests line \"Brannic: <the quest>, here\"; the mouse on it: \"Click to invite Brannic to do it together.\" (U372)", function()
  local f, Q = cur(), ns.Quests
  local h = ns.Hero:Get(f, full("Brannic"))
  local id, mine = next(Q:MyLog())
  if not (h and id) then return "same" end
  h.quests = h.quests or {}
  TR.nearWas = { h = h, id = id, q = h.quests[id], zone = h.zone, heard = h.heard, offline = h.offline,
    line = ns.Settings:TrackerLineOn("quests") }
  h.quests[id] = { t = mine.t, z = mine.z, l = mine.l, h = 0, g = 1 }
  h.zone, h.heard, h.offline = GetZoneText(), time(), nil
  ns.Settings:SetTrackerLine("quests", true)
  ns.Settings:Set("trackerDock", false)
  ns.Toasts.frame:Hide(); ns.Tracker:SetFolded(false); ns.Tracker:Refresh()
  for _, b in ipairs(ns.Tracker.frame.lines or {}) do
    if b.key == "quests" and b:IsShown() and b:GetScript("OnEnter") then b:GetScript("OnEnter")(b) end
  end
end)
prep(function()
  GameTooltip:Hide()
  local w = TR.nearWas
  if w then
    w.h.quests[w.id], w.h.zone, w.h.heard, w.h.offline = w.q, w.zone, w.heard, w.offline
    ns.Settings:SetTrackerLine("quests", w.line)
    TR.nearWas = nil
  end
  ns.Tracker:Refresh()
end)
shot("toast-camp", "Toast: Come to my camp", "\"A CAMPFIRE NEARBY\", \"Brannic lit a campfire\", \"In Ironforge. Room for 5 camp features.\", with Show on map; a company toast (U329); a dark slip (no wooden tag: one banner look)", function()
  ns.Toasts:StopMove(); W():Close()
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  ns.Camp:Heard(full("Brannic"), { zone = GetZoneText(), map = map, x = 48.2, y = 51.6, places = 5, t = GetServerTime() })
end, { toast = true })
-- A toast pushed as its moment, as the game does (Camp.lua, Firsts.lua): the moment's page with the letter's red wax
-- seal (pushed without one, the shot showed the "first" kind's gold coin: the check of 29 Nov 2026, shot 290).
local function momentToast(m, kind, title, text, opens, more)
  ns.Toasts:StopMove(); W():Close()
  local M = ns.Moments
  local find = M.Find
  M.Find = function(self, ff, id) if id == m.id then return m end return find(self, ff, id) end
  M.fresh[m.id] = GetTime()
  more.moment = m.id
  local ok, err = pcall(ns.Toasts.Push, ns.Toasts, kind, title, text, opens, more)
  M.Find, M.fresh[m.id] = find, nil
  if not ok then error(err) end
end
shot("toast-camp-moment", "Toast: the camp moment", "As the game pushes it, the moment's page: \"A MOMENT FOR THE CHRONICLE\", \"Our first camp together\", \"The whole fellowship sat at one campfire.\", the letter's red wax seal with the banner's emblem on a gold rim; Open in the Chronicle a dark button under the words (U331, U339)", function()
  momentToast({ id = "tour:camp", k = "camp", time = time(), names = { full("Brannic") } }, "first", L.MO_CAMP, L.MO_CAMP_TEXT,
    "chronicle", { kicker = L.MO_CAMP_KICKER, actions = { { L.CAMP_PHOTO, function() end } } })
end, { toast = true })
-- By the fire (U333): a pretend fire with Brannic and Elyra at it; their answers and moves come in through
-- ns.Comm:Inject. No /roll, /sit or /cheer is made; the mode, the camera and your win count go back after the last
-- (fireBack, also in TR:Finish).
local function fireSit()
  local Fs, FU = ns.Fireside, ns.FiresideUI
  if not TR.fireWas then
    local cwg = {}
    for k, v in pairs(ns.char.cwg or {}) do cwg[k] = v end
    TR.fireWas = { cw = ns.char.cw, cwg = ns.char.cwg and cwg or nil, here = Fs.here }
  end
  ns.Dev.fire, Fs.here, Fs.satAt = true, true, GetTime() - 24
  for _, n in ipairs({ "Brannic", "Elyra" }) do
    local h = ns.Hero:Get(cur(), full(n))
    if h then h.heard, h.offline = time(), nil end
    Fs.at[full(n)] = {}
  end
  ns.Toasts:StopMove(); W():Close()
  if not FU.on then FU:Enter() end
end
local function fireFrom(who, d) d.fid = cur().id; ns.Comm:Inject(full(who), "FS", d) end
-- A new game against `with` (nil: the quiz), accepted; no kind: only the fire, with no game.
local function fireGame(kind, with, start)
  local Fs, FU = ns.Fireside, ns.FiresideUI
  fireSit()
  Fs:Quit("left")
  for _, x in pairs(Fs.games) do x.mine = nil end
  FU:CloseBox(); FU:HideWon()
  Fs.cur, Fs.lastFirst, Fs.dealt = nil, {}, 0
  if not kind then return nil end
  local g = Fs:Challenge(kind, with and full(with), start)
  if g and with then fireFrom(with, { id = g.id, k = "yes" }) end
  return g
end
-- A group game (U354, U356, U357): Brannic and Elyra join; you, Brannic, Elyra. throw: your dice, deck: the cards on top.
local function fireGroup(kind, throw, deck)
  local Fs = ns.Fireside
  local shake, shuffled = Fs.Shake, Fs.Shuffled
  if throw then Fs.Shake = function(_, g) g.myDice = { r = g.r, v = throw[g.r] or "22" } end end
  if deck then
    local rest = {}
    for i = 1, 52 do local ch = Fs.DECK:sub(i, i); if not deck:find(ch, 1, true) then rest[#rest + 1] = ch end end
    Fs.Shuffled = function() return deck .. table.concat(rest) end
  end
  local g = fireGame(kind, "Brannic")
  if g then fireFrom("Elyra", { id = g.id, k = "yes" }) end
  if throw then
    -- (The throws for the rounds this shot plays, then the game's own again.)
    C_Timer.After(1, function() Fs.Shake = shake end)
  end
  Fs.Shuffled = shuffled
  return g
end
local function fireBack()
  local Fs, FU, w = ns.Fireside, ns.FiresideUI, TR.fireWas
  if FU.on then FU:Leave() end
  FU:CloseBox()
  if not w then return end
  TR.fireWas = nil
  ns.Dev.fire = nil
  Fs.here, Fs.at, Fs.games, Fs.cur, Fs.prompted = w.here, {}, {}, nil, nil
  ns.char.cw, ns.char.cwg = w.cw, w.cwg
  FU:ShowDoor() -- (the Campfire games button follows the fire put back, U366)
end
TR.FireBack = fireBack
shot("toast-fire-sit", "Toast: sit by the fire", "\"BY THE FIRE\", \"Brannic and Elyra sit here too\", \"Play a game while the camp's benefits come.\" with Sit by the fire and Not now; a company toast (U333)", function()
  ns.Toasts:StopMove(); W():Close()
  ns.Fireside:SitToast({ full("Brannic"), full("Elyra") })
end, { toast = true })
shot("fire-bar", "By the fire: the bar", "World first (U365, the owner after the check of 30 Nov 2026 14:01): the interface gone but the chat and your buffs; the camera close and swaying; at the top By the fire, the zone, Camp Benefits, Camera and Leave the games. At the screen's foot only a slim dark bar, the fire and you in sight above it: along its top the nine games as round pictures with their names under them, the 1v1 games, a thin rule, then those open to everyone, none picked; along its foot the players' small plates, your face, name and wins, Brannic's, Elyra's, and Ondrel's (outside the fellowship) saying Guest with his class icon (U368); a dark handle with three gold lines on its top edge (U367); no panel, nothing else on the screen", function()
  local FU, Fs = ns.FiresideUI, ns.Fireside
  fireGame(nil)
  FU.picked, FU.note = nil, nil
  Fs.at[full("Ondrel")] = { out = true, c = "WARRIOR" }
  FU:Refresh("lobby")
end, { wait = 0.6 })
shot("fire-lobby", "By the fire: pick a game", "Deathroll picked on the bar (a gold ring round its picture, its name gold): a panel rises from the bar just the options' size (U365), Deathroll on its ribbon, its rule, Start at (plain words) 500 with 100 / 500 / 1000 and the slider, Challenge (plain words) Brannic, Elyra or Anyone, and one red button; the handle now on the panel's top edge (U367); the plates along the bar's foot, your own with your live 3D face (U347); Elyra's challenge to Tic-tac-toe in its box at the top, her face in a gold ring draining over the 30 seconds (no bar), with Accept red and Decline dark (one red per card, the style guide). The bar and the panel dark mats (the owner on the check of 30 Nov 2026): the spell book's paper blackened inside the book's leather and brass corners, embers rising off the bar's foot, the titles in plain gold (no small caps), the other words cream", function()
  local FU = ns.FiresideUI
  ns.Fireside.at[full("Ondrel")] = nil
  fireGame(nil)
  FU.picked, FU.start, FU.target, FU.note = "death", 500, full("Brannic"), nil
  fireFrom("Elyra", { id = full("Elyra") .. "#" .. GetServerTime() .. ".1", k = "ask", g = "ttt", to = ns.Me() })
  FU:Refresh("lobby")
end, { wait = 0.6 })
shot("fire-wait", "By the fire: waiting for an answer", "In the panel over the bar: Deathroll on its ribbon, \"Waiting for Brannic\", Brannic's face in a gold ring draining over the 30 seconds to answer, Cancel dark under it; Deathroll's ring gold on the bar (the check of 29 Nov 2026, U365)", function()
  local FU = ns.FiresideUI
  fireGame(nil)
  FU.picked, FU.target, FU.note = "death", full("Brannic"), nil
  ns.Fireside:Challenge("death", full("Brannic"), 500)
  FU:Refresh("lobby")
end, { wait = 4 })
shot("fire-death", "By the fire: Deathroll", "Deathroll from 1000: your 412, Brannic's 87, your 23; the rail from 1 to 1000, low on its log scale; the die with 23 beside it in cream; under the header the status line \"You rolled 23 · Brannic's roll: 1 to 23.\", his turn; the game's name on a ribbon at the top; each player on the dark mat (no light card), the turn a ring round the face (U333); a panel just Deathroll's size, the bar folded under it to the players' plates (U365)", function()
  local g = fireGame("death", "Brannic", 1000)
  ns.Fireside:Move(g, 412); fireFrom("Brannic", { id = g.id, k = "mv", n = 2, v = 87 }); ns.Fireside:Move(g, 23)
end, { wait = 2 })
shot("fire-dice", "By the fire: Dice duel", "Round 3 of the best of three: a round each (your 64 to 31, Brannic's 77 to 22), your roll; two lanes, the pips gold for each round won; the game's name and round on a ribbon at the top; each player on the dark mat (no light card), the turn a ring round the face (U333); each lane's die with its number beside it in cream, inside the lane; the status line \"Brannic takes round 2 with 77 · Your roll.\"", function()
  local g = fireGame("dice", "Brannic")
  ns.Fireside:Move(g, 64); fireFrom("Brannic", { id = g.id, k = "mv", n = 2, v = 31 })
  ns.Fireside:Move(g, 22); fireFrom("Brannic", { id = g.id, k = "mv", n = 4, v = 77 })
end, { wait = 2 })
shot("fire-rps", "By the fire: Sword, Shield, Spell", "Round 1 shown: your Sword against Brannic's Spell, on the status line \"Sword stops Spell: you take round 1 · Pick a card.\"; your hand of three cards below, each in the rule's words (stops Spell, blocks Sword, breaks Shield), a pip for you; the game's name and round on a ribbon at the top; each player on the dark mat (no light card), the turn a ring round the face of each who still has to pick (U333)", function()
  local g = fireGame("rps", "Brannic")
  ns.Fireside:Pick(g, "sword")
  fireFrom("Brannic", { id = g.id, k = "lk", r = 1 }); fireFrom("Brannic", { id = g.id, k = "rv", r = 1, v = "spell" })
end, { wait = 2.6 })
shot("fire-ttt", "By the fire: Tic-tac-toe", "Brannic's white chalk X in the middle and a corner, your red chalk O in two corners, you on the left (challenged too); \"Your turn.\" on the status line; the game's name on a ribbon at the top; each player on the dark mat (no light card), the turn a ring round the face (U333)", function()
  local g = fireGame("ttt", "Brannic")
  fireFrom("Brannic", { id = g.id, k = "mv", n = 1, v = 5 }); ns.Fireside:Move(g, 1)
  fireFrom("Brannic", { id = g.id, k = "mv", n = 3, v = 3 }); ns.Fireside:Move(g, 7)
  fireFrom("Brannic", { id = g.id, k = "mv", n = 5, v = 4 })
end, { wait = 1.5 })
shot("fire-quiz", "By the fire: the Lore quiz", "Question 1 of 10 about your zone (or Azeroth), four answers (no subject over the question: it named the answer); shown: the right one green with Brannic's face, yours red; \"Brannic was first with the right answer.\" on the status line, the scores in the middle, Read about <its subject> in Lore Forever and Next question; its time a ring round a flame at the question band's right end, no candle beside it (U333, U334)", function()
  local Fs = ns.Fireside
  local g = fireGame("quiz")
  fireFrom("Brannic", { id = g.id, k = "yes" }); fireFrom("Elyra", { id = g.id, k = "yes" })
  local right = g.o[1] and g.o[1]:find("1", 1, true)
  if not right then return end
  fireFrom("Brannic", { id = g.id, k = "an", q = 1, i = 1 })
  fireFrom("Elyra", { id = g.id, k = "an", q = 1, i = 3 })
  Fs:AnswerQuiz(g, right % 4 + 1)
end, { wait = 1 })
shot("fire-quiz-list", "By the fire: the Lore quiz's earlier questions", "Question 4 of 10 with Earlier questions › opened: questions 1 to 3 over the card, each with its right answer and Read more in Lore Forever ›, and ‹ Back at its foot (the owner, 3 Dec 2026: \"Lore Forever link for each question to be able to backtrack\")", function()
  local Fs, FU = ns.Fireside, ns.FiresideUI
  local g = fireGame("quiz")
  fireFrom("Brannic", { id = g.id, k = "yes" }); fireFrom("Elyra", { id = g.id, k = "yes" })
  for q = 1, 3 do
    local right = g.o[q] and g.o[q]:find("1", 1, true)
    if not right then return end
    fireFrom("Brannic", { id = g.id, k = "an", q = q, i = 1 })
    fireFrom("Elyra", { id = g.id, k = "an", q = q, i = 2 })
    Fs:AnswerQuiz(g, right)
    Fs:Next(g)
  end
  local v = FU.views.quiz
  if v and v.listBtn:IsShown() then v.listBtn:Click() end
end, { wait = 1 })
shot("fire-watch", "By the fire: watching", "Brannic and Elyra's Dice duel, Brannic's 64 thrown; you watch, with Other games next to Camera at the top, back to the lobby (the review, 27 Nov 2026); the status line: \"Elyra's roll.\"", function()
  fireGame(nil)
  local id = full("Brannic") .. "#" .. GetServerTime() .. ".9"
  fireFrom("Brannic", { id = id, k = "go", g = "dice", p = { full("Brannic"), full("Elyra") } })
  fireFrom("Brannic", { id = id, k = "mv", n = 1, v = 64 })
end, { wait = 2.5 })
shot("fire-won", "By the fire: the win", "You win! with the trophy and sparks, \"Deathroll · from 2 down to 1 in 2 rolls\", \"+1 win by the fire\" under it (U350), \"1 win\" on your plate on the bar (the plate cheers, sparks), Rematch and Other games, on the dark mat, no bars behind the lines (U333)", function()
  local g = fireGame("death", "Brannic", 2)
  ns.Fireside:Move(g, 2); fireFrom("Brannic", { id = g.id, k = "mv", n = 2, v = 1 })
end, { wait = 2.2 })
shot("fire-four", "By the fire: Four in a row", "Brannic's red discs and your gold in the seven columns, six high: three of his along the bottom, your turn (a red and a gold disc by your names); Brannic dropped first, the challenged; the game's name on a ribbon at the top; each player on the dark mat (no light card), the turn a ring round the face (U355); you on the left", function()
  local g = fireGame("four", "Brannic")
  if not g then return end
  local Fs = ns.Fireside
  fireFrom("Brannic", { id = g.id, k = "mv", n = 1, v = 4 }); Fs:Move(g, 4)
  fireFrom("Brannic", { id = g.id, k = "mv", n = 3, v = 3 }); Fs:Move(g, 5)
  fireFrom("Brannic", { id = g.id, k = "mv", n = 5, v = 5 }); Fs:Move(g, 3)
  fireFrom("Brannic", { id = g.id, k = "mv", n = 7, v = 2 })
end, { wait = 2.5 })
shot("fire-liar", "By the fire: Liar's dice", "Round 2 with Brannic and Elyra: Elyra called Liar! on Brannic's three 3s; every seat's dice face up as small dice, the ones and 3s on gold dice; on the status line \"4 dice showed 3 (ones count too): Elyra loses a die · Elyra opens the bidding.\"; Elyra with 4 dice has the turn: a gold ring round her face, draining; each player on the dark mat; the result in plain words; your own seat shows your called hand (one hand of yours at a time; no Your dice row), and the bid's -, number, +, the faces 2 to 6 as the game's choice buttons, Bid greyed by the game, Liar! with grey words (U354)", function()
  local g = fireGroup("liar", { "22356", "11245" })
  if not g then return end
  local Fs = ns.Fireside
  Fs:Move(g, 23)
  fireFrom("Brannic", { id = g.id, k = "mv", n = 2, v = 33 }); fireFrom("Elyra", { id = g.id, k = "mv", n = 3, v = 0 })
  fireFrom("Brannic", { id = g.id, k = "dc", r = 1, v = "13456" }); fireFrom("Elyra", { id = g.id, k = "dc", r = 1, v = "23566" })
end, { wait = 1.5 })
shot("fire-bj", "By the fire: Twenty-one", "Every hand face up: your king, 7 and 4 at 21 (stands), Brannic's 10 and 5 at 15 with the turn, a ring round his face draining; your row says stand; Elyra's ace and 8 at 19; Hit and Stand greyed (Stand's words grey); \"Brannic's turn.\" on the status line under the header; one deck, dealt by you (U356)", function()
  local g = fireGroup("bj", nil, "MWnTehD")
  if g then ns.Fireside:Move(g, 1) end
end, { wait = 1.5 })
shot("fire-race", "By the fire: Murloc race", "The 30 squares of the track in three rows round the mat, green shortcuts and red traps, Home at 30: your murloc on 7 (a trap from 13), Elyra's on 4, Brannic's hopping to 15: on the status line \"Brannic rolled 4: a shortcut to 15! · Elyra's roll.\"; Elyra's turn: under the track a face for each racer, hers in a ring draining; Roll greyed for you (U357)", function()
  local g = fireGroup("race")
  if not g then return end
  local Fs = ns.Fireside
  Fs:Move(g, 3); fireFrom("Brannic", { id = g.id, k = "mv", n = 2, v = 6 }); fireFrom("Elyra", { id = g.id, k = "mv", n = 3, v = 4 })
  Fs:Move(g, 5); fireFrom("Brannic", { id = g.id, k = "mv", n = 5, v = 4 })
end, { wait = 1.5 })
shot("fire-won-many", "By the fire: a shared win", "Twenty-one's end, 19 and 19: \"You and Brannic win\" with the trophy and sparks, \"+1 win by the fire\" under it, Rematch and Other games (U356); the score and +1 win in ink, no bars", function()
  local g = fireGroup("bj", nil, "JWVIFiCM")
  if not g then return end
  ns.Fireside:Move(g, 2)
  fireFrom("Brannic", { id = g.id, k = "mv", n = 2, v = 1 }); fireFrom("Brannic", { id = g.id, k = "mv", n = 3, v = 2 })
  fireFrom("Elyra", { id = g.id, k = "mv", n = 4, v = 1 })
end, { wait = 2.2 })
shot("fire-door", "By the fire: Campfire games", "After Leave the games (U366): the game's interface back, you still sitting at the fire; over the chat's tabs a small dark slip with the fire's icon and Campfire games in gold. One click opens the games again, also after Not now on the banner", function()
  local FU = ns.FiresideUI
  FU:Leave()
  FU:ShowDoor()
end, { wait = 0.8 })
prep(function() fireBack() end)
shot("toast-first", "Toast: a fellowship first", "As the game pushes it, the moment's page: \"A MOMENT FOR THE CHRONICLE\", \"A first for Brannic\", \"Brannic is the first to ride a mount.\", the letter's red wax seal with the banner's emblem on a gold rim; Open in the Chronicle a dark button under the words (U339)", function()
  momentToast({ id = "tour:first", k = "first", time = time(), names = { full("Brannic") }, first = "mount" }, "first",
    L.T_FIRST:format("Brannic"), L.FIRST_MOUNT:format("Brannic"), "chronicle", {})
end, { toast = true })
shot("toast-ring-passed", "Toast: the Ring passes on", "Brannic left: the Ring passes to Corwin, shown as the two names with their class icons, Brannic » Corwin (U56), on the dark slip with its brass corners (SPEC §5: the Ring's gold frame went with the style guide's banners), with a soft chime (U52)", function()
  ns.Toasts:StopMove(); W():Close()
  ns.Toasts:Push("challenge", L.T_RING_PASSED, ns.Challenges:HandOver(cur(), full("Brannic"), full("Corwin")), nil,
    ns.Challenges:ToastOf("ring", { framed = true, sound = "ring" }))
end, { toast = true })
shot("toast-fallen", "Toast: an Adventurer has fallen", "Hardcore: Brannic has fallen, his level, the place and the foe; honoured in the Chronicle. The big banner in violet and silver (the moment frame and the chapter picture tinted), mid-screen first, with To the memorial in its corner (U43)", function()
  ns.Toasts:StopMove(); W():Close()
  local e = { who = full("Brannic"), t = time(), lvl = ns.Hero:Level(cur(), full("Brannic")) or 22, zone = GetZoneText and GetZoneText() or nil, foe = L.DEV_FOE, fatal = true, left = 0 }
  ns.Toasts:Push("challenge", ns.Challenges:FallToast(cur(), e))
end, { toast = true })
shot("toast-broken", "Toast: a challenge is broken", "Brannic took a flight path, breaking Walk everywhere: Walk everywhere's boots, not the skull, and WALK EVERYWHERE above the title", function()
  ns.Toasts:StopMove(); W():Close()
  local e = { who = full("Brannic"), t = time(), what = "taxi", key = "walk" }
  ns.Toasts:Push("challenge", L.T_BROKE, ns.Challenges:BreakText(e), "chronicle", ns.Challenges:ToastOf("walk"))
end, { toast = true })
shot("toast-endgame", "Toast: the Endgame is open (big)", "After the journey: the raids", toast("journey", L.TOAST_ENDGAME,
  L.TOAST_ENDGAME_TEXT), { toast = true })

-- (No picture of the Esc menu: our code opening the game's menu would make its buttons in our name, Logout among
-- them, until the next reload; the self-test checks our button under it.)
-- Part of the game (U277-U301, SPEC §10): the game's own windows with our tabs inside them. Each picture turns Part of the game
-- on and the book steps aside (as for the map); before the next picture gameBack closes what it opened, puts the
-- choice back and brings the book back.
local gameWas, gameOpened = nil, {}
-- Where the book lives (Its own book or Part of the game, its places, asked), to put back as it was.
local function livesNow()
  local S = ns.Settings
  local w = { lives = S:Get("lives"), asked = ns.char.livesAsked, places = {}, parts = {} }
  for _, k in ipairs(S.GAME_PLACES) do w.places[k] = S.data.gamePlaces[k] end
  for _, k in ipairs(S.GAME_PARTS) do w.parts[k] = S.data.gameParts[k] end
  return w
end
local function livesBack(w)
  local S = ns.Settings
  S.data.lives = w.lives
  for _, k in ipairs(S.GAME_PLACES) do S.data.gamePlaces[k] = w.places[k] end
  for _, k in ipairs(S.GAME_PARTS) do S.data.gameParts[k] = w.parts[k] end
  ns.char.livesAsked = w.asked
end
local function gameLives()
  local S = ns.Settings
  if not gameWas then
    gameWas = livesNow()
    gameWas.dock = S:Get("trackerDock")
    if type(ns.char.popped) == "table" then
      gameWas.popped = {}
      for k, v in pairs(ns.char.popped) do gameWas.popped[k] = v end
    end
  end
  W():HidePanels()
  S:SetLives("game")
end
local function aside()
  local w = W()
  ns.Toasts:StopMove()
  if w:IsOpen() then w.aside = true; w:Close(); w.aside = nil; TR.aside = true end
end
local function gameBack()
  for fr in pairs(gameOpened) do if fr:IsShown() then HideUIPanel(fr) end end
  gameOpened = {}
  local GW, OW = ns.GameWays, ns.GameWindows
  GW.test, GW.queue = nil, {}
  if StaticPopup_Hide then StaticPopup_Hide("JTF_INVITE_NAME") end
  if ns.Toasts.frame then ns.Toasts.frame.anim:Stop(); ns.Toasts.frame:Hide() end
  for _, k in ipairs({ "map", "social", "prof" }) do if OW[k] then OW[k].cover:Hide() end end
  local mgr = Menu and Menu.GetManager and Menu.GetManager()
  if mgr and mgr.CloseMenus then mgr:CloseMenus() end
  if gameWas then
    local S = ns.Settings
    livesBack(gameWas)
    S:Set("trackerDock", gameWas.dock)
    ns.char.popped = gameWas.popped
    gameWas = nil
    ns:Fire("SETTING", "lives", S.data.lives)
    if GameTooltip then GameTooltip:Hide() end
  end
  if TR.aside then TR.aside = nil; W().frame:Show() end
end
TR.GameBack = gameBack
-- The map window at one of our tabs (and a dungeon's page in it), once the map has opened on Map.
local function mapAt(key, dungeon)
  gameLives()
  if not (WorldMapFrame and ns.MapMark:Open()) then return "same" end
  C_Timer.After(0.2, function() ns.GameWindows:ChooseMap(key, dungeon) end)
end
-- The Social window at the Adventurers tab; closed again before the next picture when this opened it.
local function socialAt()
  gameLives(); aside()
  local OW = ns.GameWindows
  local host = OW.SocialHost()
  local opened = host and not host:IsShown()
  if not OW:OpenSocial() then return false end
  if opened then gameOpened[host] = true end
  return true
end
-- Your first profession with recipes (the game picks the recipe). Fishing, Archaeology and the gathering ones with no
-- recipes of their own have none (the review of 24 Nov 2026: Herbalism first gave a picture with no recipe).
TR.NO_RECIPES = { [356] = true, [794] = true, [182] = true, [393] = true } -- Fishing, Archaeology, Herbalism, Skinning
function TR.CraftProf()
  for _, p in ipairs(ns.Crafting.MyProfessions()) do if not TR.NO_RECIPES[p.id] then return p end end
end
-- Its window: since the check of 27 Nov 2026 the game opens it only for the player (an addon's OpenTradeSkill is
-- ADDON_ACTION_BLOCKED), so Open <profession> asks for one click; the picture waits for it (hold). No profession on
-- this character: no picture ("noprof"); no click: none either ("closed").
local function profOpen() return ProfessionsFrame and ProfessionsFrame:IsShown() end
local function tradeAt()
  gameLives(); aside()
  local prof = TR.CraftProf()
  if not prof then return "noprof" end
  if TR.late == "closed" then return "closed" end -- (no click for the first picture: the second does not wait again)
  if not profOpen() then ns.Dev:AskProfession(prof) end
end
-- Open: the self-test's step that waited for this click runs first (ns.SelfTest:RunLate), then our tab.
local function profHold()
  if not profOpen() then return false end
  ns.Dev:AskProfession(nil)
  if TR.late == nil then
    TR.late = "running"
    local ck = ns.db.check
    if ns.Check.running and ck and ck.selftest then ns.SelfTest:RunLate(function() TR.late = "done" end) else TR.late = "done" end
  end
  return TR.late == "done"
end
-- Whether this check's tour takes a shot (its areas, ns.db.check.areas; none: all).
function TR:Takes(id)
  local ck = ns.db.check
  if not (ck and ck.shots) then return false end
  if not ck.areas then return true end
  local set = {}
  for _, k in ipairs(ck.areas) do set[k] = true end
  return ns.CheckAreas:ForShot(id, set) ~= nil
end
shot("lives-sheet", "Where it lives (the sheet)", "Over the right page: \"Where should Journey Together live?\" with Part of the game and Its own book, each one's words right under its own button (its name not again); under Part of the game's words every part of the game's windows with its tick, grouped by window, each window's name with its ? and its parts after it in one grid, or every window's parts on the line under its name where the grid after the names leaves a part no room, in the same columns everywhere (U377, the check of 8 Dec 2026); that Settings can change it later, then Done and Skip (U277)", function()
  W():Open("overview"); W():TogglePanel("lives", true)
end)
shot("game-map-chapter", "The map window: the Chapter tab", "Part of the game: the world map, no book over it; under its bottom edge (inside it when the map is full screen) four tabs of the game's own kind, Map, Chapter, Dungeons and Quests, Chapter chosen; inside the window, over the map and its quest list, the book's own Chapter page, sized to fit and whole, as in the book (U312; the owner: \"I still like what we built in the book how it looks\"), filling the window with no dark strips beside, over or under it, the extra width as margin beside each page (the owner, 24 Nov 2026: \"Size it so there are no black bars\"); with the map full screen, the page ends above the tabs. Where the window is too small for it: no picture, the book opens instead", function()
  return mapAt("chapter")
end, { game = true, wait = 0.6 })
shot("game-map-dungeons", "The map window: the Dungeons tab", "As before on Dungeons: the book's own Dungeons page filling the window, no dark strips beside or under it (U312)", function()
  return mapAt("dungeons")
end, { game = true, wait = 0.6 })
shot("game-map-quests", "The map window: the Quests tab", "As before on Quests, the fourth tab after Dungeons: the book's whole Quests page filling the window, its tabs Together, Dungeon quests and Attunements and keys, Together's three groups (quests you share, You could join, They could join you) and the picked quest's page on the right, its map first under its name (U363, the owner during the check of 29 Nov 2026: \"Add a new tab for JTF quest page\"). The game's quest list has no Quests together heading at its foot any more", function()
  return mapAt("quests")
end, { game = true, wait = 0.6 })
shot("game-map-dungeon", "The map window: a dungeon's page", "As before on Chapter, with the chapter's first dungeon opened: the book's own Dungeon page filling the window, ‹ Back at its top and its two tabs, The dungeon and Quests (U310, U312); where the right half ends early, the quest sketch under it (the style guide's full pages)", function()
  local x = chapterDungeons()[1]
  if not x then return "same" end
  return mapAt("chapter", x.key)
end, { game = true, wait = 0.6 })
-- The README's picture of the map window (the owner, 3 Dec 2026: "Retake with the dungeons quest in part of the game").
shot("game-map-dungeon-quests", "The map window: a dungeon's quests", "As before, the Deadmines' page (Wailing Caverns for the Horde) at its Quests tab: its quests on the left, Oh Brother... picked (Leaders of the Fang for the Horde), and on the right its card with the zone's map and one mark, where Wilder Thistlenettle gives it and takes it back (U310, U312)", function()
  local horde = UnitFactionGroup("player") == "Horde"
  local key = horde and "wc" or "dm"
  local r = mapAt("chapter", key)
  if r then return r end
  C_Timer.After(0.5, function() questsTab(key, horde and 914 or 167) end)
end, { game = true, wait = 1 })
shot("game-map-marks", "The map window: Show on map", "As before at the dungeon's Quests tab, its card's Open the game's map pressed (under the map in the book; Show on map where the book draws none): the window turns to its own Map at the quest's zone, a gold cross on a dark disc where the quest and each step start (U315), and a small dark ‹ Back to the quest at the map's top, right of its round buttons, which brings the card back (U313). A dungeon of this chapter with no quest the map draws: no picture", function()
  local key
  for _, x in ipairs(chapterDungeons()) do
    if not key and #ns.QuestLists:DungeonQuests(cur(), x.key) > 0 then key = x.key end
  end
  if not key then return "same" end
  gameLives()
  if not (WorldMapFrame and ns.MapMark:Open()) then return "same" end
  C_Timer.After(0.2, function()
    if not ns.GameWindows:ChooseMap("chapter", key) then return end
    local c = questsTab(key, ns.Dev.FirstQuest(key)).card
    local open = cardOpen(c)
    if c.q and open:IsShown() then open:GetScript("OnClick")(open) end
  end)
end, { game = true, wait = 0.8 })
shot("game-entrances", "The game's world map: the chapter's dungeons", "The zone of one of the chapter's dungeons on the Map tab: the fellowship's crest as a small flag standing over its entrance, a thin gold pole from the entrance up to the crest, the entrance's own icon (the game's, or a map addon's, with its level range) in sight under it and nothing drawn over the crest; a click opens its page on Chapter (U295)", function()
  gameLives()
  if not WorldMapFrame then return "same" end
  for _, x in ipairs(chapterDungeons()) do
    local e = ns.DUNGEON_ENTRANCES[ns.BaseKey(x.key)]
    if e and ns.MapMark:Open(e.map) then return end
  end
  return "same"
end, { game = true, wait = 1.5 }) -- (a far zone's map art loads a moment later: blank brown at 0.6, the check of 8 Dec 2026)
-- (No shot of the Esc menu: shown from our code, its buttons would be made in our name and Logout blocked, §10.9.)
shot("game-social", "The Social window: the Adventurers tab", "Part of the game: the game's Social window, our Adventurers tab one of its side tabs, under its last, with the fellowship's crest (U302; after its own tabs at the foot where it has none), chosen, the game's drawn as not chosen; the window's title says Adventurers; inside the window, filling it, on the game's own dark inset (the owner's style guide picks, 28 Nov 2026 evening: \"Book's cards, dark\"; no parchment): at the top the fellowship's crest and its name in the game's gold, under it Open to group up with its tick, then the book's own Adventurer cards in one column as wide as the window, full-size text, online first: a small class crest at the left, the name in its class colour with the online dot after it, the level and the ⋯ at the right (no ⋯ on your own card); under the name the role icon and role (the Leader's card: Leader · Tank), at the right where they stand (2 to the floor, At the cap) when they do; the gold XP bar and its % to the next level; every card dark, its words light, in every theme. The Friends of the fellowship under their heading after the others; no Fallen. A list longer than the window shows whole lines only; nothing overlaps or runs past a card's edge (a long name ends in ...). Invite Adventurers, the game's red button, at the foot (U297)", function()
  if not socialAt() then return "same" end
end, { game = true, wait = 0.4 })
shot("game-social-menu", "The Adventurers tab: an Adventurer's menu", "As before, with Brannic's menu opened from the ⋯ on his card, just under it: the game's own menu, Journey Together at its top, Whisper and Ask to group up while he is online, the Leader's Make Leader and Remove in red, Show in the book (U297)", function()
  if not socialAt() then return "same" end
  local cover, b = ns.GameWindows.social.cover, nil
  for _, card in ipairs(cover.cards.items) do if card:IsShown() and card.who == full("Brannic") then b = card.menu end end
  -- (From Brannic's ⋯, as a click opens it: the check of 22 Nov 2026 12:41 had it at the screen's corner.)
  ns.GameWays:Menu(b or cover, ns.GameViews.AdventurerMenu(cur(), full("Brannic")))
end, { game = true, wait = 0.4 })
shot("game-invite", "The Adventurers tab: Invite Adventurers", "As before, with the game's own popup over it, as the game's Add Friend (shot 215 tidied): the addon's book icon at its left, \"Who do you want to invite to the fellowship?\", under it a wide name box (about twice the game's usual) with the cursor in it and \"First Surname\" in grey inside it, Send invite and Cancel (and Invite your group while you are in a group); the game's own fonts and size (U297)", function()
  if not socialAt() then return "same" end
  ns.GameWays.InviteName()
end, { game = true, wait = 0.4 })
shot("game-prof-tab", "The Professions window: the Crafting tab", "Part of the game: your first profession's window, our Crafting tab after its own tabs and chosen (where it shows none of its own, our Recipes tab before it, the way back), as its Recipes tab in the game's own look (U362): on the left its search box (no Search button) and a list in the game's own category bars with their fold marks, plain rows with only the picked one lit (suggestion 8 of the check of 29 Nov 2026), I need first, then each profession with who has it and their skill and what is asked for in it; on the right the card of the first row picked (who can make it, what it takes, On it, its buttons). No profession on this character: no picture (U298)", function()
  return tradeAt()
end, { game = true, wait = 1.4, hold = function()
  if not profHold() then return false end
  local GW = ns.GameWindows
  GW:ChooseProfessions()
  -- The first row picked, so the card shows.
  local p = GW.prof and GW.prof.cover
  for _, s in ipairs(p and p.view.list.specs or {}) do if s.kind == "row" and s.onClick then s.onClick() break end end
  return true
end })
shot("game-recipe", "The Professions window: a recipe's part", "Part of the game: your first profession's window with the recipe it chose; inside the recipe's details, at their foot, a part under the heading Journey Together in the game's fonts: Also made by (who else in the fellowship makes it) or Nobody else in the fellowship makes this, who needs it, and I need where you cannot make it yourself (U298). No profession on this character: no picture", function()
  return tradeAt()
end, { game = true, wait = 1.2, hold = function()
  if not profHold() then return false end
  gameOpened[ProfessionsFrame] = true -- (closed before the next shot: gameBack)
  return true
end })
-- (Brannic schedules the Deadmines in two hours, as his message would bring it: the sample's own Gathering has no dungeon.)
shot("game-popup", "An ask: a new Gathering", "Part of the game: no game popup; the book's own banner where the toasts show (the owner after the check of 23 Nov 2026, shot 216): on its left the Deadmines' picture in its gold frame (the Gatherings' icon where the game has no picture of it), JOURNEY TOGETHER FOREVER small over \"Brannic schedules a Gathering\", then \"The Deadmines, <day and time>. Are you coming?\", under it Coming with Brannic's class icon, and three buttons in a row, Coming (gold), Maybe and Can't come, inside the banner; every word whole. It waits up to 10 minutes; a click on it leaves it waiting in the Gatherings page (U280, U300)", function()
  gameLives(); aside()
  local GW, f, b = ns.GameWays, cur(), full("Brannic")
  GW.test, ns.char.popped = true, {}
  -- (The sample's Gatherings as seen, so his comes first; gameBack puts the seen list back.)
  for _, g in ipairs(ns.Gatherings:Unanswered(f)) do ns.char.popped["g:" .. g.id] = time() end
  ns.Comm:Inject(b, "OP", { fid = f.id, v = f.v + 1, t = time(), op = { k = "gather", a = "new", id = b .. "-tour-ask", key = "dm",
    at = time() + 2 * 3600 } })
  GW:CheckAsks()
  local T = ns.Toasts
  if not (T.current and T.current.ask and T.frame:IsShown()) then return "same" end
end, { game = true, toast = true })
shot("game-tooltip", "Your tooltip: the rank line", "Part of the game: the game's tooltip on you, one gold line of ours at its foot: \"Leader of Tour\" (U281)", function()
  gameLives(); aside()
  GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
  GameTooltip:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
  GameTooltip:SetUnit("player")
end, { game = true })
shot("game-calendar", "The game's calendar: the Gatherings", "Part of the game: the game's calendar; on the day of each Gathering the fellowship's crest at the day's top right, about the size of the day's number, and the first Gathering's name under the number in the game's small gold event font (over the game's own events on a day that has some); at the calendar's right edge, where the game opens an event's details, our page for the first one's day in the game's frame titled Gatherings, dark on its inset (the style guide's picks: \"Book's cards, dark\"): the date in gold, then for each Gathering of the day the book's own Gathering card drawn dark (the dungeon picture with when and what on it, Set up by, Coming / Maybe / Can't come in full-strength words, your answer with the gold rim where you gave one, Who is coming, maybe, can't come and not answered, each name after its class icon), Schedule after the cards, the page exactly as tall as the game's calendar, its foot on the calendar's foot, more than it holds scrolling inside it (note 229 of the check of 29 Nov 2026 19:18) (a day's right-click puts Schedule in the game's own menu for the day, U299)", function()
  gameLives(); aside()
  if not ToggleCalendar then return "same" end
  if not (CalendarFrame and CalendarFrame:IsShown()) then
    ToggleCalendar()
    if CalendarFrame then gameOpened[CalendarFrame] = true end
  end
  local g = ns.Gatherings:Upcoming(cur())[1]
  if not (CalendarFrame and g) then return "same" end
  local t = date("*t", g.at)
  ns.GameWindows:CalendarDay({ year = t.year, month = t.month, day = t.day })
end, { game = true, wait = 0.6 })
shot("tracker", "The tracker on the screen", "Chapter, status with the dungeons cleared on the same line, 0 of 2 cleared (U159, U223; its own line where they would not fit one, #105), XP bar, you (\"Level 18 · 2.6 to the cap\", one line) with the little bar to the floor or cap, the next step; under them one row of small icons with short words: how many are online, a Gathering soon's time (U307); an icon on each line (U13); the mouse on the title: \"Drag to move · Hold Ctrl to drag by any line\" (U92); the status in the game's bright colour", function()
  ns.Settings:Set("trackerDock", false) -- (its own panel here; docked in "tracker-docked")
  ns.Toasts.frame:Hide(); W():Close(); ns.Tracker:SetFolded(false); ns.Tracker:Refresh()
  local bar = ns.Tracker.frame.bar
  -- Not for the README's picture: the tooltip's foot showed over its top (the check of 13 Nov 2026).
  if not TR.brand then bar:GetScript("OnEnter")(bar) end
end)
shot("tracker-all", "The tracker, every line on", "The status still one line (U223); also For the journey (gold, up to three lines, the second and third in line with the first's words, U217): what to do next for your dungeon quests and one goal of the chapter; shared quests (Settings); the inbox's count in the icon row (U307); where to hand in until, in red on its own line under your little bar, not touching it; the status in the game's bright colour", function()
  GameTooltip:Hide()
  -- A dungeon quest to work on, made up when there is none; put back in tracker-hidden.
  if #ns.Together:ForJourney(ns.Fellowship:Current()) == 0 then TR.groups = ns.QuestLists.Groups; ns.QuestLists.Groups = ns.Dev.FakeChain end
  local S = ns.Settings
  TR.savedLines = {}
  for _, key in ipairs(S.TRACKER_LINES) do TR.savedLines[key] = S:TrackerLineOn(key); S:SetTrackerLine(key, true) end
  dev("hero Brannic propose")
  -- Where to stop questing, in red under your little bar (made up; put back in tracker-hidden).
  local R, ch = ns.Room, ns.Journey:Current(cur())
  local cap = ch and ch.cap or 20
  local fake = { now = cap - 3, levels = 2.4, to = cap + 0.4, cap = cap, tol = 0, limit = cap, stop = cap - 2.4,
    unknown = 0, n = ch and ch.n or 0 }
  TR.roomChapter = R.Chapter
  R.Chapter = function() return fake end
  ns.Tracker:Refresh()
end)
-- U374: an attunement you can start, tracked: its next step first of For the journey's lines.
shot("tracker-attune", "The tracker: a tracked attunement", "Track on the first attunement in the list (Blackrock Depths here, the check of 8 Dec 2026): its next step first of For the journey's lines, as \"Blackrock Depths: Dark Iron Legacy · Franclorn Forgewright, Blackrock Mountain\", before this chapter's (as at level 60)", function()
  local QL = ns.QuestLists
  TR.attView, TR.track = QL.viewLevel, ns.char.trackAtt or false
  QL.viewLevel = 60
  local e = QL:AttuneNext(cur(), ns.Me())[1]
  ns.char.trackAtt = e and e.a.key or nil
  ns.Tracker:Refresh()
end)
prep(function()
  ns.QuestLists.viewLevel = TR.attView
  if TR.track ~= nil then ns.char.trackAtt = TR.track or nil end
  TR.attView, TR.track = nil, nil
end)
shot("tracker-hand", "The tracker: a dungeon quest to hand in", "For the journey with a quest whose objectives are done: \"Hand in: The Defias Brotherhood · Gryan Stoutmantle, Westfall\", the giver and the zone, no longer \"finish it in The Deadmines\" (made up; the owner, 25 Nov 2026); the status in the game's bright colour", function()
  TR.handGroups = ns.QuestLists.Groups -- (put back in tracker-docked: the docked tracker shows your own quests)
  ns.QuestLists.Groups = ns.Dev.FakeHandIn
  ns.Tracker:Refresh()
end)
shot("tracker-docked", "The tracker under the game's quest tracker", "Settings: one more section under the game's quest list, with the game's section header, fold button and fonts; every line on that fits above the game's bag bar, the rest left out as the game leaves out its own; the red stop line clear of the little bar (a client without the game's tracker keeps the panel). With ForeverCore too: under the game's quest list, not in ForeverCore's column at its left (U260)", function()
  if TR.handGroups then ns.QuestLists.Groups, TR.handGroups = TR.handGroups, nil end
  ns.QuestLogMarks.map = nil -- (made again from your own quests)
  ns.Settings:Set("trackerDock", true)
  ns.Tracker:Refresh()
end)
shot("tracker-hidden", "The tracker, hidden", "Nothing on the screen until pointed at; it shows for a moment when something changes", function()
  ns.Settings:Set("trackerDock", false)
  for key, on in pairs(TR.savedLines or {}) do ns.Settings:SetTrackerLine(key, on) end
  TR.savedLines = nil
  if TR.groups then ns.QuestLists.Groups, TR.groups = TR.groups, nil end
  if TR.roomChapter then ns.Room.Chapter, TR.roomChapter = TR.roomChapter, nil end
  ns.Settings:Set("trackerHover", true)
  -- The lines just changed, so the first refresh starts a peek; the second one, after it is cleared, hides it (the
  -- shot showed the whole tracker; seen in the seventh check).
  ns.Tracker:Refresh()
  ns.Tracker.frame.peekUntil = nil; ns.Tracker:Refresh()
end)
shot("picture-moment", "Picture after the final boss", "On the toasts' dark slip (the style guide's banners): Take a picture the one red button; Picture without interface, Group photo and Done dark beside it (U91)", function()
  ns.Settings:Set("trackerHover", false)
  ns.Picture:Show("dm")
end)
shot("minimap-tooltip", "Minimap button", "The button and its tooltip: the fellowship, its chapter, your level against the floor and the cap, the Inbox count and the next Gathering, then click and drag (U131); where a button collector holds the button, the tooltip beside the minimap", function()
  ns.Picture:Hide()
  ns.Settings:Set("minimap", true) -- (put back by Finish)
  local M = ns.MinimapButton
  local b = M.button
  -- A button collector holds it (in the check of 26 Nov 2026 a bar at the top of the screen, hidden until pointed at:
  -- the tooltip floated there alone): the same tooltip beside the minimap.
  if b and Minimap and b:GetParent() ~= Minimap then
    GameTooltip:SetOwner(Minimap, "ANCHOR_LEFT"); M.Tooltip(GameTooltip, true); GameTooltip:Show()
    return
  end
  local enter = b and b:GetScript("OnEnter")
  if enter then enter(b) end
end)

-- Show me around (UI/Walkthrough.lua): the offer, the tour on the sample fellowship (the Overview and what you see
-- first, from the offer and from Settings: U200), and a new Leader's tour (since = "member").
local function walk(rank, id, since)
  local WK = ns.Walkthrough
  if not WK.on or WK.rank ~= rank or WK.since ~= since then WK:Stop(); WK:Start(rank, since) end
  for i, s in ipairs(WK.steps) do if s.id == id then WK:Go(i) return end end
end
shot("walk-offer", "Show me around? (the offer)", "After the setup guide: the card beside the book (right of it where the screen has room, else left; in full screen the book's lower right corner), over nothing on the page (U88); Show me around / Later", function()
  ns.Picture:Hide(); hideOverlays(); W():Open("overview"); ns.Walkthrough:Offer("leader")
end)
shot("walk-intro", "Walkthrough: Welcome", "The sample fellowship in the header, framed; the rest dimmed", function() walk("leader", "INTRO") end)
shot("walk-focus", "Walkthrough: Focus now", "Focus now framed with sparks; the guide card beside it (U146)", function() walk("leader", "FOCUS") end)
shot("walk-stand", "Walkthrough: Where we stand", "The chapter's banner framed whole, its picture and Where we stand along its foot; the guide card beside it, covering neither", function() walk("leader", "STAND") end)
shot("walk-header", "Walkthrough: header buttons", "Your Adventurers, inbox and settings framed together", function() walk("leader", "HEADER") end)
shot("walk-tracker", "Walkthrough: the tracker", "Outside the book: the tracker framed, the book dimmed", function() walk("leader", "TRACKER") end)
shot("walk-first-done", "The tour: the end", "Have a look around: your own fellowship shows again; the ? at the top of the book explains each page; Settings starts this tour again; Done. The same end for an Adventurer (U208; no page steps since U200: each page's ? says it)", function() walk("leader", "DONE") end)
shot("walk-lead", "A new Leader's tour: leading the fellowship", "After a promotion, only what is new: the sample's Adventurers page, its left page framed (U202): the three dots on each card and the banner are yours, what needs you is in the Inbox", function() walk("leader", "LEAD", "member") end)
shot("walk-done", "A new Leader's tour: the end", "That's what your new rank opens; your own fellowship shows again; Done", function() walk("leader", "DONE", "member") end)
prep(function() ns.Walkthrough:Stop() end)
-- About this page: the header's ? (beside Your Adventurers) on your own fellowship.
shot("page-help", "About this page: Chapter", "After the header's ?: Chapter's left page framed, the card says what the page is for, About this page, 1 of 2, Next and Close", function()
  hideOverlays(); W():Open(); page("chapter"); ns.Walkthrough:StartPage("chapter")
end)
shot("page-help-right", "About this page: its right page", "Next: Chapter's right page framed, 2 of 2, Back and Done", function() ns.Walkthrough:Next() end)
prep(function() ns.Walkthrough:Stop() end)
-- The Overview's ? goes part by part (U146): its picture and Where we stand, Focus now, Since last time, Coming up.
shot("page-help-overview", "About this page: the Overview, part by part", "After the ?: Focus now framed, 2 of 4, what it is for; Back, Next and Close", function()
  hideOverlays(); W():Open(); page("overview"); ns.Walkthrough:StartPage("overview"); ns.Walkthrough:Next()
end)
prep(function() ns.Walkthrough:Stop() end)
-- U166: the header's bug, left of the ?.
shot("bug-report", "Report a bug", "After the header's bug (Blizzard's, as its issue reporter has it; left of the ?): Report a bug, what to send, your version and the game's, GitHub's issues and the CurseForge page's comments to copy", function()
  hideOverlays(); W():Open(); page("overview"); ns.ConflictWindow:ToggleBug()
end)
prep(function() hideOverlays() end)

-- Following another character's fellowship (Fellowship/Watch.lua): the pretend alt "Altara" (/jtf debug watch).
prep(function() ns.Picture:Hide(); hideOverlays(); W():Open(); dev("watch") end, 1.5)
-- Its open vote, Brannic's run tomorrow and a run of three before the first viewing shot, so every page of it says the
-- same (the check of 29 Nov 2026, 19:18: the Overview had no Gathering the Gatherings page showed; the Rules asked 4
-- for a run of a fellowship of 3). Gone with it at the end.
prep(function()
  local f, now = ns.Fellowship:Get(ns.Dev.WATCH_ID), time()
  if not f then return end
  f.rules.minHeroes = 3
  f.votes = { tour = { id = "tour", by = full("Brannic"), key = "awayDays", value = 7, old = f.rules.awayDays, t = now,
    ends = now + 2 * 86400, ballots = { [full("Brannic")] = true } } }
  f.gatherings = { tour = { id = "tour", by = full("Brannic"), key = "dm", at = now + 86400, t = now,
    answers = { [full("Brannic")] = "yes" } } }
end)
shot("watch-overview", "Viewing an alt's fellowship: Overview", "The ribbon on the leather says whose fellowship you are viewing and how fresh, with Back to your own; pointing at it says you can answer its Gatherings and plan runs as Altara, the rest read only (the owner, 29 Nov 2026); Focus now names no step of its Leader's", function()
  page("overview")
end)
shot("watch-chapter", "Viewing: Chapter", "Dungeons and clears to read; no Find group, no Mark cleared; no read-only line under the clears (the bar says it, U207)", function() page("chapter") end)
shot("watch-heroes", "Viewing: Adventurers", "Levels as the Adventurers sent them; Altara offline; no Leave; the count under the banner; no invite while viewing, so the right page holds the page's sketch (no title since U201)", function() page("heroes") end)
shot("watch-rules", "Viewing: Rules", "Its rulebook: who sets the rules, no read-only line (the bar says it, U207); Brannic's vote without Yes / No; no Change a rule or Propose a change heading or form: the right page starts with Open votes; a proposed change reads \"Brannic proposes a change. Away after: 7 days (now 14 days)\"", function()
  page("rules")
end)
-- The owner after the check of 28 Nov 2026: Gatherings and runs from an alt, as that character.
shot("watch-gatherings", "Viewing: Gatherings", "The followed fellowship's Gatherings page, answered and planned as Altara (the bar says whose): Brannic's run tomorrow with Coming, Maybe and Can't come; no toast for it; Schedule, the answers and Cancel kept: an alt answers and plans as its main (the owner's pick of 28 Nov 2026, kept on 29 Nov 2026)", function()
  page("gatherings")
end)
shot("watch-inspect", "Viewing: inspect an Adventurer", "No Whisper or Invite: they are not in your group", function()
  page("heroes"); pf("heroes").sel = full("Brannic"); W():Refresh()
end)
shot("watch-characters", "Your Adventurers: View this fellowship", "Another character's fellowship on top, with View this fellowship; the others hidden", function()
  pf("heroes").sel = nil
  ns.Characters.showAll = false
  ns.Watch:Close()
  W():OpenPanel("characters")
  local p = W().panels.characters
  if p and p.list then p.list.selected = full(ns.Dev.WATCH_ALT); W():Refresh() end
end)
prep(function() W():HidePanels(); ns.Dev:WatchForget() end)

-- A Friend of another fellowship (U378, SPEC §1.2): the pretend "Altara's Band" (/jtf debug friendof).
shot("toast-friendof", "Banner: an invitation as a Friend of another fellowship", "\"Altara invites you to Altara's Band as a Friend of the fellowship. You stay in <your fellowship>.\" with Accept and Decline (U378, the approved look E3)", function()
  ns.Toasts:StopMove(); W():Close()
  local home = cur()
  ns.Toasts:Push("invite", L.T_INVITE, L.FRIENDOF_INVITE:format(ns.Dev.FRIEND_LEADER, L.DEV_WATCH_FELLOWSHIP, home and home.name or "?"), nil,
    { icon = ns.ICONS.toast_invite, actions = { { L.ACCEPT, function() end }, { L.DECLINE, function() end } } })
end, { toast = true })
prep(function() ns.Toasts:StopMove(); ns.Picture:Hide(); hideOverlays(); W():Open(); dev("friendof"); ns.Hero:SendState() end, 1)
shot("friendof-own", "My fellowships: your own book", "A small arrow after the fellowship's name on the banner (My fellowships); your card: \"Also a Friend of Altara's Band\" on a teal plate under it, the card one line taller (U378, the approved look E1)", function()
  page("heroes")
end)
shot("friendof-menu", "My fellowships: the menu", "The arrow opens the game's own menu, \"My fellowships\": your fellowship ticked with Adventurer, Altara's Band with Friend of the fellowship in teal (U378, E1)", function()
  page("heroes")
  ns.GameWays:Menu(W().frame.header.mine, W():MineItems(), L.FRIENDOF_MENU)
end, { wait = 0.4 })
shot("friendof-heroes", "A Friend of the fellowship: its Adventurers", "Altara's Band picked in My fellowships: its name on the banner with the arrow, the cover silver-blue, the ribbon \"A Friend of the fellowship\" with Back to your own; your card \"<class> · from <your fellowship>\" with Friend of the fellowship, Leave the fellowship at the page's foot (U378, E2)", function()
  local mgr = Menu and Menu.GetManager and Menu.GetManager()
  if mgr and mgr.CloseMenus then mgr:CloseMenus() end
  ns.Watch:OpenFriend(); page("heroes")
end)
shot("friendof-overview", "A Friend of the fellowship: its Overview", "Altara's Band's Overview as you see it as its Friend: its chapter, where it stands, the ribbon and Back to your own (U378)", function()
  page("overview")
end)
prep(function() ns.Watch:Close(); dev("friendof off") end)

-- Newcomers, trial accounts and a restore (27 Oct 2026).
shot("chapter-catching", "Chapter: a newcomer catching up", "Fenna joined far below the floor: one grey line under the list, Catching up: Fenna (level 2), not a red Below the floor row (U252)", function()
  hideOverlays(); W():Open()
  local f = cur()
  if not f then return end
  local fen = full("Fenna")
  if not f.members[fen] then
    ns.Dev:Fake("Fenna")
    ns.Fellowship:Do({ k = "invite", name = fen })
    ns.Comm:Inject(fen, "ACC", { fid = f.id, role = "DPS", class = "DRUID", level = 2 })
  end
  -- (Past the first real chapter she is marked at once; earlier the tour marks her so the screen shows it, and
  -- tells the tracker.)
  if f.members[fen] then f.members[fen].catching = true end
  ns.Fellowship:Changed()
  page("chapter")
end)
prep(function() local f = cur(); if f and f.members[full("Fenna")] then ns.Fellowship:Remove(full("Fenna")) end end)
shot("trial-bar", "Trial account warning", "A red bar across the book: the game blocks this account's addon messages", function()
  ns.Dev.pretendTrial = true; page("overview")
end)
prep(function() ns.Dev.pretendTrial = false; W():Refresh() end)
shot("sync-restore", "Restore a lost fellowship", "The question after the saved data was lost and an Adventurer still lists you: the boxes' look, the band on the loose page over the dark veil, Restore the red button (the check of 29 Nov 2026, shot 261)", function()
  local f = cur()
  W():Confirm(L.RESTORE_Q:format("Brannic", f and f.name or TR.look.name), L.RESTORE_OK, function() end)
end)
prep(function() hideOverlays() end)
-- Conflicts (3 Nov 2026): what was found, the report to copy and where to post it.
shot("sync-conflict", "Something does not match", "Two copies named other Ring-bearers: the report window; what differs one line each with its icon (U54): the One Ring, the votes; Select the report clicked, \"Selected: press Ctrl+C\" beside it (U59)", function()
  local f = cur()
  ns.ConflictWindow:Open({ t = time(), kind = "disagree", with = full("Brannic"), parts = { "ring", "votes" },
    details = { ring = { here = ns.Short(ns.Me()), theirs = "Brannic" } }, fid = f and f.id, name = f and f.name or TR.look.name,
    v = f and f.v or 1, ver = ns.VERSION, game = ns.Game() })
  ns.ConflictWindow:SelectReport()
end)
prep(function() hideOverlays() end)

-- Themes and sizes. The themes in Book, whatever window the player keeps (Frame's own: the Frame group below), so one
-- check shows every theme in both windows (the owner's style guide picks, 28 Nov 2026 evening).
local function themed(theme, id, pageId, label)
  shot(id, label, "The " .. pageId .. " page in this theme, in Book", function()
    if GameTooltip then GameTooltip:Hide() end
    ns.Settings:Set("window", "book")
    -- The faction themes are forced, so a Horde character's tour also shows the Alliance theme (and the other way).
    ns.Theme.forceKey = (theme == "horde" or theme == "alliance") and theme or nil
    ns.Settings:Set("theme", ns.Theme.forceKey and "faction" or theme)
    ns.Theme:Apply()
    W():Open(); W():HidePanels(); page(pageId); ns.Book:FinishAll()
  end)
end
for _, p in ipairs({ "overview", "chapter", "quests", "heroes" }) do themed("night", "night-" .. p, p, "Night theme: " .. p) end
for _, p in ipairs({ "overview", "chapter", "heroes" }) do themed("alliance", "alliance-" .. p, p, "Alliance theme: " .. p) end
-- The Horde: every page with Horde header art (roster, council, board) and the chapters' pictures.
for _, p in ipairs({ "overview", "chapter", "heroes", "chronicle", "quests" }) do themed("horde", "horde-" .. p, p, "Horde theme: " .. p) end
shot("size-80", "Book at 80%", "The smallest size", function()
  ns.Settings:Set("window", TR.saved.window)
  ns.Theme.forceKey = nil; ns.Settings:Set("theme", "journal"); ns.Theme:Apply()
  ns.Settings:Set("size", 0.8); page("overview")
end)
shot("size-120", "Book at 120%", "The largest size (no bigger than the screen allows)", function() ns.Settings:Set("size", 1.2); page("overview") end)
shot("fullscreen", "Full screen", "The book fills the whole screen, its leather at the edges; the logo in the header; the Overview's sheet across both halves, everything in view, nothing to scroll (U139); the seal on the cover's corner, whole on the screen", function()
  ns.Settings:Set("size", 1); ns.Settings:Set("fullscreen", true); page("overview")
end)
shot("fullscreen-settings", "Full screen: Settings", "The flat sheet in full screen: both columns together in the middle, Back over the left one; the condense button beside Close (Full screen is the header's button only, U301)", function()
  W():OpenSettings()
end)
-- Five more pretend Adventurers make the list long (the tour's four left most of the page empty, the check of 26 Nov
-- 2026); they leave after fullscreen-admin.
shot("fullscreen-heroes", "Full screen: Adventurers", "A long list on the taller page (five more pretend Adventurers for this shot); the crest and name right of the logo", function()
  W():CloseSettings()
  for i = 1, 5 do local n = ns.Dev.CROWD[i]; dev("hero " .. n .. " accept"); dev("hero " .. n .. " level 22") end
  page("heroes")
end, { wait = 0.5 })
shot("fullscreen-admin", "Full screen: Journey Admin", "The ruler across the whole width, the chapter list filling the left half, the chapter's pane in the middle of the right half (U94)", function()
  page("admin")
end)
prep(function()
  ns.Settings:Set("fullscreen", false)
  local f = cur()
  for i = 1, 5 do local n = full(ns.Dev.CROWD[i]); if f and f.members[n] then ns.Fellowship:Remove(n) end end
end)
-- Window: Book (U335, U341): the open book in three themes, the flat sheet, full screen, and the cover growing out of
-- the tracker and flying back to it (each move held for its picture).
local function bookPage(id) page(id); ns.Book:FinishAll() end
shot("book-offer", "Window: Book: the new look", "Once, for who played before (the book is the default since 28 Nov 2026): a loose page over the book, The book has a new look, a line on going back, where to change it later, Keep the book and Back to the frame", function()
  W():Open("overview")
  ns.News:BuildOffer():Show(); local o = ns.News:BuildOffer(); local f = cur(); o.front:Paint(f and f.color, f and f.emblem, f and f.name, nil)
end)
prep(function() local o = W().overlays and W().overlays.bookoffer; if o then o:Hide() end end)
shot("book-overview", "Window: Book", "The open book: the leather cover with brass corners, ribbons for the pages over its left edge (the Overview's pulled out), bookmarks hanging over the header, the seal on the corner, Frame's header over the pages inside the leather (the chapter's picture, the crest, the name, the chapter's box: the owner's pick after the check of 29 Nov 2026), set into the leather's opening in a slim brass rim with the leather's soft shadow on it (the owner: \"slightly frame it\"), the leather dark as Frame's stitched strip, brighter ribbons, page stacks, folded corners", function()
  ns.Theme.forceKey = nil; ns.Settings:Set("theme", "journal"); ns.Theme:Apply()
  ns.Settings:Set("window", "book"); W():Open(); W():HidePanels(); bookPage("overview")
end)
shot("book-settings", "Window: Book: Settings", "The flat sheet in the book under Frame's header; Window: Book under Theme", function()
  W():OpenSettings(); ns.Book:FinishAll()
end)
shot("book-night", "Window: Book, Night theme", "The leather in the Night theme's colour, the brass as it is", function()
  W():CloseSettings(); ns.Settings:Set("theme", "night"); ns.Theme:Apply(); bookPage("chapter")
end)
shot("book-horde", "Window: Book, Horde theme", "The leather in Horde red; the Adventurers page", function()
  ns.Theme.forceKey = "horde"; ns.Settings:Set("theme", "faction"); ns.Theme:Apply(); bookPage("heroes")
end)
shot("book-fullscreen", "Window: Book in full screen", "The whole screen: the ribbons and bookmarks on it, the seal on the cover's corner, whole on the screen (the check of 29 Nov 2026)", function()
  ns.Theme.forceKey = nil; ns.Settings:Set("theme", "journal"); ns.Theme:Apply()
  ns.Settings:Set("fullscreen", true); bookPage("overview")
end)
shot("book-opening", "Window: Book: opening", "The closed cover, grown out of the tracker, swinging open over the spine (held part way)", function()
  local B = ns.Book
  ns.Settings:Set("fullscreen", false); ns.Settings:Set("trackerDock", false)
  W():Close(); B:FinishAll()
  B.play = true
  W():Open()
  local j = B.jobs.cover
  if j and (j.dur == B.FLY or j.dur == B.FLY_QUICK) then B:Finish("cover") end -- (the flight: then the swing)
  B:Hold("cover", 0.35)
end)
shot("book-closing", "Window: Book: closing", "Closed: the cover on its way to the tracker (held half way), the tracker waiting for it", function()
  ns.Book:FinishAll(); W():Close(); ns.Book:Hold("cover", 0.5)
end)
shot("book-tracker", "Window: Book: the tracker", "The tracker in Book (note 232 of the check of 29 Nov 2026): its lines see-through over the world on a dark ground, in light words; its top a closed book lying on its side, the cover's leather as a spine with brass ends, the crest and the chapter in gold on it; the status in the game's bright colour", function()
  ns.Book:FinishAll(); ns.Book.play = nil
  if ns.Toasts.frame then ns.Toasts.frame:Hide() end
  ns.Tracker:SetFolded(false); ns.Tracker:Refresh()
end)
shot("book-tracker-folded", "Window: Book: the tracker folded", "Folded, a small closed book (90 wide): the owner's front cover with the banner in its ring and the chapter's number under it, a short red ribbon hanging under it, no dark strip beside or under them (the check of 30 Nov 2026); the mouse on the book: the chapter and \"Click to open the book · Drag to move\"", function()
  ns.Tracker:SetFolded(true)
  local cv = ns.Tracker.frame.cover
  if cv:IsShown() then cv:GetScript("OnEnter")(cv) end
end)
shot("book-toast", "Window: Book: a toast", "Brannic reached the floor as a dark slip (U338; the style guide's banners, 28 Nov 2026 evening): the cover's dark leather with its brass corners round black paper, the icon in a brass ring, the title in gold, the words light; the same in Frame (frame-toast); as wide as its words (suggestion 4 of the check of 29 Nov 2026)", function()
  GameTooltip:Hide(); ns.Tracker:SetFolded(false)
  toast("heroFloor", L.T_HERO_FLOOR:format("Brannic"), L.T_HERO_FLOOR_TEXT:format(21, "Corwin"))()
  ns.Book:FinishAll()
end, { toast = true })
shot("book-toast-solemn", "Window: Book: the Ring is lost", "The solemn one as a slip (U338): its violet and silver, the leather and the brass silvered, no parchment", function()
  ns.Toasts:StopMove()
  ns.Toasts:Push("challenge", L.T_RING_LOST, ns.Challenges:RingText(cur()), nil, ns.Challenges:ToastOf("ring", { solemn = true }))
end, { toast = true })
-- (A pretend moment, given to the toast alone: nothing is kept in the fellowship's Moments.)
shot("book-toast-moment", "Window: Book: a moment's page", "A first clear as the moment's slip (U339): \"A MOMENT FOR THE CHRONICLE\", the moment's title in gold and text light on the dark slip, the letter's red wax seal with the banner's emblem on a gold rim; Open in the Chronicle a dark button under the words (suggestion 4 of the check of 29 Nov 2026)", function()
  ns.Toasts:StopMove()
  local M, key, f = ns.Moments, first(ns.DUNGEONS, "dm"), cur()
  local p = f and f.journey.place[key]
  local m = { id = "tour", k = "clear", key = key, time = time(), ch = p and p.ch or 1 }
  local find = M.Find
  M.Find = function(self, ff, id) if id == m.id then return m end return find(self, ff, id) end
  M.fresh.tour = GetTime()
  local ok, err = pcall(ns.Toasts.Push, ns.Toasts, "clear", ns.Dungeon(key) and ns.Dungeon(key)[2] or key, L.TOAST_CLEAR_ALL,
    "chapter", { dungeon = key, moment = m.id })
  M.Find, M.fresh.tour = find, nil
  if not ok then error(err) end
end, { toast = true })
shot("book-picture", "Window: Book: picture after the final boss", "The picture banner as the toasts' dark slip (U340), the same in Frame: the dark leather with its brass corners round black paper, the title in gold; Take a picture the one red button, the others dark", function()
  ns.Toasts:StopMove(); if ns.Toasts.frame then ns.Toasts.frame:Hide() end
  ns.Picture:Show("dm")
end)
shot("book-photo", "Window: Book: the group photo", "The photo as a picture pasted into the Chronicle (U340): a parchment border round the world, brass photo corners, the crest, name and place in ink under it; the controls at the bottom", function()
  ns.Picture:Hide()
  photoFresh()
  ns.Photo:Open({ standIns = true })
end, { wait = 0.8 })
prep(function()
  ns.Photo:Close()
  photoBack()
  GameTooltip:Hide(); ns.Tracker:SetFolded(false)
  ns.Book:FinishAll(); ns.Book.play = nil
  ns.Settings:Set("window", TR.saved.window); ns.Settings:Set("trackerDock", TR.saved.trackerDock)
  W():Open()
end)
-- Window: Frame in the four themes, and a banner in it (the owner's style guide picks, 28 Nov 2026 evening: the check
-- pictured only the window the player keeps; Frame was last seen on 27 Nov).
local function framed(theme, id, pageId, label, desc)
  shot(id, label, desc, function()
    GameTooltip:Hide()
    ns.Settings:Set("window", "frame")
    ns.Theme.forceKey = (theme == "horde" or theme == "alliance") and theme or nil
    ns.Settings:Set("theme", ns.Theme.forceKey and "faction" or theme)
    ns.Theme:Apply()
    W():Open(); W():HidePanels(); page(pageId)
  end)
end
framed("journal", "frame-overview", "overview", "Window: Frame: the Overview", "The game's window frame with the header picture and the side list; the Overview on the spell book's right page, as in Book; Close and full screen inside the window, left of the gold corner")
framed("journal", "frame-chapter", "chapter", "Window: Frame: Chapter", "The spell book's two pages in the game's frame; the light cards; while the chapter waits for the floor its rows dimmed, with Get ready where there is something to get (SPEC §4.5); Close and full screen inside the window, left of the gold corner")
framed("night", "frame-night", "chapter", "Window: Frame, Night theme", "The frame and the pages in the Night theme's colours, the inks light; Close and full screen inside the window, left of the gold corner")
framed("alliance", "frame-alliance", "heroes", "Window: Frame, Alliance theme", "The frame in Alliance blue; the Adventurers page, its sketch on the bare right page; Close and full screen inside the window, left of the gold corner")
framed("horde", "frame-horde", "quests", "Window: Frame, Horde theme", "The frame in Horde red; the Quests page; Close and full screen inside the window, left of the gold corner")
shot("frame-settings", "Window: Frame: Settings", "The flat sheet in Frame, its sketch under the columns where they end early; Close and full screen inside the window, left of the gold corner", function()
  ns.Theme.forceKey = nil; ns.Settings:Set("theme", "journal"); ns.Theme:Apply()
  W():OpenSettings()
end)
shot("frame-toast", "Window: Frame: a toast", "The same dark slip as in Book (the style guide: banners the same in both windows): dark leather and brass round black paper, the title in gold, the words light; as wide as its words", function()
  W():CloseSettings()
  toast("heroFloor", L.T_HERO_FLOOR:format("Brannic"), L.T_HERO_FLOOR_TEXT:format(21, "Corwin"))()
end, { toast = true })
prep(function()
  if ns.Toasts.frame then ns.Toasts.frame:Hide() end
  ns.Theme.forceKey = nil; ns.Settings:Set("theme", TR.saved.theme); ns.Theme:Apply()
  ns.Settings:Set("window", TR.saved.window)
  W():Open()
end)

---------------------------------------------------------------------------
-- Running
---------------------------------------------------------------------------
local function trace(err) return tostring(err) .. "\n" .. (debugstack and debugstack(2, 10, 0) or "") end

-- /jtf brand hides the game's interface (chat, bars, the minimap: UIParent faded out) and keeps the addon's own
-- frames on the screen: the book and the toasts, and the tracker only in its own picture (behind the book, a strip
-- of it showed past the book's edge; seen in the brand run of 30 Oct 2026).
local function keepOurs(on, tracker)
  -- (The herald's scroll too: it stands on the screen by itself, and its README picture was the world alone, the check
  -- of 1 Dec 2026.)
  for _, f in ipairs({ W().frame or false, ns.Toasts.frame or false, ns.News.scroll or false }) do
    if f and f.SetIgnoreParentAlpha then f:SetIgnoreParentAlpha(on) end
  end
  local t = ns.Tracker.frame
  if t and t.SetIgnoreParentAlpha then t:SetIgnoreParentAlpha(on and tracker or false) end
end
function TR:HideGameUI()
  self.uiAlpha = UIParent:GetAlpha() or 1
  UIParent:SetAlpha(0)
  keepOurs(true)
end
function TR:ShowGameUI()
  if not self.uiAlpha then return end
  keepOurs(false)
  UIParent:SetAlpha(self.uiAlpha)
  self.uiAlpha = nil
end

-- The game's HDR output dims every screenshot (the check of 7 Nov 2026: the parchment at about half its brightness):
-- off while the tour takes them, then as it was. The old value is kept in the saved data, so after a /reload in the
-- middle it is put back at login.
local HDR = "HDROutput"
local function cvar(k) return C_CVar and C_CVar.GetCVar and C_CVar.GetCVar(k) or nil end
function TR:HdrOff()
  local v = cvar(HDR)
  if v and v ~= "0" then
    ns.db.hdrWas = ns.db.hdrWas or v
    pcall(C_CVar.SetCVar, HDR, "0")
  end
  return v
end
function TR:HdrBack()
  if not ns.db.hdrWas then return end
  pcall(C_CVar.SetCVar, HDR, ns.db.hdrWas)
  ns.db.hdrWas = nil
end
-- Where the book lives, as before the tour (TR:Run).
function TR:LivesBack()
  if not ns.char.tourLives then return end
  livesBack(ns.char.tourLives); ns.char.tourLives = nil
  ns:Fire("SETTING", "lives", ns.Settings.data.lives)
end
ns:RegisterEvent("PLAYER_ENTERING_WORLD", function() if not TR.running then TR:HdrBack(); TR:LivesBack() end end)
-- When the game has written each picture, in the order they were taken (late while it is busy: seven 10 to 20 seconds
-- after their shot, the check of 22 Nov 2026 10:08): the report finds its file by this time; false: not saved.
local function saved(ok)
  local rec = TR.running and TR.rec
  if not rec then return end
  rec.savedN = (rec.savedN or 0) + 1
  for i = rec.savedN, #rec.shots do
    local s = rec.shots[i]
    if s.n then s.saved, rec.savedN, TR.savedAt = ok and time() or false, i, time(); return end
  end
end
ns:RegisterEvent("SCREENSHOT_SUCCEEDED", function() saved(true) end)
ns:RegisterEvent("SCREENSHOT_FAILED", function() saved(false) end)

function TR:Finish(keep)
  local r = self.rec
  if self.FireBack then self.FireBack() end -- (the fire's shots: the mode and the camera, if the tour stopped there)
  self:ShowGameUI()
  self:HdrBack()
  hideOverlays()
  closeMap()
  gameBack()
  self:LivesBack()
  ns.Toasts:StopMove()
  ns.Theme.forceKey = nil
  for k, v in pairs(self.saved or {}) do ns.Settings:Set(k, v) end
  ns.Theme:Apply()
  ns.char.setupDone = self.savedSetup
  -- The walkthrough shots start and stop tours: what this character has seen, as it was.
  ns.char.walk = self.savedWalk.walk
  dev("pace off"); dev("level off"); dev("group off"); dev("tourney off")
  -- The pretend Altara's Band too: a run that ended on the friendof area kept it, and the book showing it hid the
  -- tour's own fellowship from the clean-up below (the check of 11 Dec 2026 left Tour behind).
  ns.Watch:Close(); dev("friendof off")
  ns.Dev:WatchForget()
  ns.Dev.pretendTrial = nil
  ns.Dev.pretendNames = nil
  if realFinished then ns.Quests.Finished = realFinished end -- (the History shot's stand-in, if the tour stopped there)
  laterBack(); attBack(); marksBack() -- (and the later dungeon's, the attunement's and the quest log mark's)
  runBack() -- (The run's made-up quests)
  -- The tracker shots' made-up quests, stop line and lines all on, if the tour stopped among them (the latest first).
  if TR.handGroups then ns.QuestLists.Groups, TR.handGroups = TR.handGroups, nil end
  if TR.groups then ns.QuestLists.Groups, TR.groups = TR.groups, nil end
  if TR.roomChapter then ns.Room.Chapter, TR.roomChapter = TR.roomChapter, nil end
  for key, on in pairs(TR.savedLines or {}) do ns.Settings:SetTrackerLine(key, on) end
  TR.savedLines = nil
  logBack() -- (and the dungeon quest log's)
  W():HidePanels() -- (a run of the dquests area ends on the side panel)
  if ns.Walkthrough then ns.Walkthrough:Stop() end
  ns.quiet = nil
  -- The pretend Heroes go, then you leave: alone, leaving ends the fellowship.
  local f = ns.Fellowship:Home()
  if not keep and f and f.name == TR.look.name then
    -- The pretend session recap and pictures go with it.
    ns.Moments:Forget(f.id)
    local sessions = ns.Session:List()
    for i = #sessions, 1, -1 do if sessions[i].fid == f.id then table.remove(sessions, i) end end
    for name in pairs(f.members) do if name ~= ns.Me() then ns.Fellowship:Remove(name) end end
    ns.Fellowship:Leave()
    -- Its copy and op log go too: each run left them in the saved data, which grew past what the report could read
    -- (the check of 21 Nov 2026).
    ns.db.fellowships[f.id] = nil
    if ns.db.oplog then ns.db.oplog[f.id] = nil end
  end
  ns.Check:SoloBack()
  r.finished = time()
  self.running = false
  local done = self.onDone
  self.onDone = nil
  -- Within /jtf check the check says when all is done: a "Type /reload" between its tour and the README's pictures
  -- would cut them short.
  if not done then ns:Print((self.brand and L.BRAND_DONE or L.TOUR_DONE):format(#r.shots), true) end
  self.brand, self.look = nil, self.TOUR_LOOK
  if done then done(self.stopped) end
  -- Said last, after "Check done", so it is not missed.
  if self.stopped then ns:Print(L.CHECK_COVERED:format(self.stopped), true) end
end

-- Is this shot taken in this run? opts.areas (a set of area keys): only theirs; opts.ids (shot ids, /jtf brand):
-- only those. The other shots still set their screen up (the next ones build on it), quickly and without a picture.
local function wanted(s, areas, ids)
  if ids then return ids[s.id] ~= nil end
  if not areas then return true end
  return ns.CheckAreas ~= nil and ns.CheckAreas:ForShot(s.id, areas) ~= nil -- (a shot in two areas: either one, U318)
end

-- opts: { areas = { key = true } or nil for all, ids = { [shot id] = its entry of TR.BRAND } (only these),
-- brand = a look (TR.BRAND_LOOK: the founded fellowship and the theme; the game's interface hidden),
-- only = { key = true } (areas that stand alone, Dev/Areas.lua): only their shots, nothing else set up,
-- onDone = function }.
function TR:Run(arg, opts)
  if self.running then return end
  TR.late = nil -- (the self-test's step that waits for the Professions click: not run yet)
  if ns.Combat:InCombat() then ns:Print(L.SELFTEST_COMBAT, true) return end
  if ns.Fellowship:Real() then ns:Print(L.SELFTEST_IN_FELLOWSHIP, true) return end
  -- The journey on your own waits aside, as in /jtf check: founding the pretend fellowship would end it, and /jtf
  -- brand refused on a character with one (the owner, 1 Dec 2026). Back in Finish, or at the next login (Dev/Check.lua).
  if ns.char.solo then ns.char.soloKept, ns.char.solo = ns.char.solo, nil end
  local keep = arg == "keep"
  opts = opts or {}
  local areas, ids = opts.areas, opts.ids
  self.look, self.brand = opts.brand or self.TOUR_LOOK, opts.brand
  self.onDone, self.stopped = opts.onDone, nil
  self.running = true
  self.saved = { theme = ns.Settings:Get("theme"), size = ns.Settings:Get("size"), chat = ns.Settings:Get("chat"),
    trackerHover = ns.Settings:Get("trackerHover"), trackerDock = ns.Settings:Get("trackerDock"), fullscreen = ns.Settings:Get("fullscreen"),
    minimap = ns.Settings:Get("minimap"), window = ns.Settings:Get("window"), questLog = ns.Settings:Get("questLog") }
  -- The pictures are of Its own book (the check of 26 Nov 2026 ran with Part of the game chosen: the setup guide,
  -- the map's crest and Settings showed it); the game's own shots turn it on for themselves. Put back by Finish, or
  -- at the next login after a tour cut short (a crash or a reload; kept in the saved data, as HDR is).
  ns.char.tourLives = livesNow()
  if ns.Settings:Get("lives") == "game" then ns.Settings:SetLives("book") end
  -- The setup guide would take over after joining and founding: seen for the tour, as it was afterwards.
  self.savedSetup = ns.char.setupDone
  local copy = function(t) return t and ns.Serialize.Decode(ns.Serialize.Encode(t)) end
  self.savedWalk = { walk = copy(ns.char.walk) }
  ns.char.setupDone = true
  -- A branding run keeps its own list (JourneyTogetherForeverDB.brand), so /jtf check and /jtf brand can run one
  -- after the other before a single /reload.
  local rec = { started = time(), shots = {}, problems = {}, areas = areas, brand = opts.brand and true or nil }
  self.rec, self.lastShot, self.savedAt = rec, nil, nil
  if opts.brand then ns.db.brand = rec else ns.db.tour = rec end
  rec.peakBefore = ns.Dev:PeakRose() -- (the game's worst frame for us before the pictures: the self-test's, the login)
  if opts.brand then
    ns:Print(L.BRAND_START:format(TR:Count(areas, ids)), true)
    -- One theme from the first picture to the last.
    ns.Settings:Set("theme", opts.brand.theme)
    if opts.brand.window then ns.Settings:Set("window", opts.brand.window) end
    ns.Theme:Apply()
    self:HideGameUI()
  else
    ns:Print(L.TOUR_START:format(TR:Count(areas)), true)
  end
  ns.Settings:Set("chat", "off")
  ns.quiet = true
  -- HDR as it was and as it is now, for the report: was "1", now "0" when the tour turned it off.
  rec.hdr = { was = self:HdrOff(), now = cvar(HDR) }
  -- The pages as a full account sees them (on an account without game time the warning bar covered every shot); the
  -- "trial-bar" shot shows it on its own.
  ns.Dev.pretendTrial = false
  -- With ids, or some areas (U209, the owner, 14 Nov 2026), the run ends after the last of their shots.
  local last = #shots
  if ids or areas then
    last = 0
    for k, s in ipairs(shots) do if not s.prep and wanted(s, areas, ids) then last = k end end
  end
  local i, n = 0, 0
  local function nextShot()
    i = i + 1
    local s = shots[i]
    if not s or i > last then return TR:Finish(keep) end
    if opts.only and (s.prep or not wanted(s, areas, ids)) then return nextShot() end
    -- (Each part timed for the long frames' report, Dev/Debug.lua: the game's own code we call is no module's.)
    local Tm = ns.Dev.Time
    ns.Dev:TraceNote(s.id and "shot " .. s.id or "a step between shots")
    Tm("tour: close the map", closeMap)
    Tm("tour: put the game's windows back", gameBack)
    -- (A self-test step's picture moment stayed over the book in the first four pictures of the check of 15 Nov 2026;
    -- picture-moment offers its own.)
    ns.Picture:Hide()
    local res
    local ok, err = xpcall(function() res = Tm("tour: set the shot up", s.fn) end, trace)
    if not ok then
      local list = rec.problems
      list[#list + 1] = { id = s.id or "prep", err = err }
      ns:LogError("tour", s.id or "prep", err)
    end
    if s.prep then return C_Timer.After(s.wait or 0.3, nextShot) end
    if not wanted(s, areas, ids) then
      -- (A Professions picture's set-up asks for its click, which only its own wait takes back: Open Leatherworking
      -- stayed over every picture after it in the check of dquests and friendof of 11 Dec 2026.)
      ns.Dev:AskProfession(nil)
      return C_Timer.After(TR.SKIP + (s.wait or 0), nextShot)
    end
    -- /jtf brand: the README file this picture becomes and the part of the screen it keeps.
    local b = ids and ids[s.id]
    if TR.brand then
      keepOurs(true, type(b) == "table" and b.crop == "tracker") -- (the toasts' frame is made by the first toast)
      -- (The group photo shows the interface again as it closes: the README pictures after it had the game's bars and
      -- chat, the check of 26 Nov 2026.)
      if TR.uiAlpha then UIParent:SetAlpha(type(b) == "table" and b.ui and TR.uiAlpha or 0) end
    end
    -- No picture when the screen could not be set up, or would be the same as the one before: the report says so
    -- (both made pictures that looked like a skipped shot; seen in a review).
    if not ok or res == "same" or res == "noprof" or res == "closed" then
      local list = rec.shots
      list[#list + 1] = { id = s.id, title = s.title, what = s.what, t = time(), area = ns.CheckAreas and ns.CheckAreas:ForShot(s.id, areas),
        none = ok and res or "error" }
      return C_Timer.After(TR.SKIP, nextShot)
    end
    -- ready(): the picture also waits for it, up to READY_MAX seconds more (the twelve models of the group photo:
    -- none drawn after 1.5 seconds in the busy check of 22 Nov 2026 10:08).
    local waited, held = 0, 0
    local function take()
      if s.ready and waited < TR.READY_MAX and not s.ready() then
        waited = waited + 0.25
        return C_Timer.After(0.25, take)
      end
      -- One picture at a time, each in a second of its own: the game names the file by the second it takes it, and a
      -- second picture in that second writes over the first (the check of 22 Nov 2026 17:52: six lost, the game holding
      -- some 10 to 40 seconds, and the report's pictures shifted by one). So after the game said it wrote the last one
      -- (up to SAVE_MAX seconds), in a later second.
      local prior = TR.lastShot
      if prior and (prior.saved == nil or time() <= (TR.savedAt or 0)) then
        if held < TR.SAVE_MAX then
          held = held + 0.25
          return C_Timer.After(0.25, take)
        end
        -- (No word from the game on it: the next word is this picture's, not that one's, or each would wait the most.)
        if prior.saved == nil then rec.savedN = #rec.shots end
      end
      if not s.toast and ns.Toasts.frame and not ns.Toasts.moving then ns.Toasts.frame:Hide() end
      ns.Dev:TraceNote("shot " .. s.id .. ", the picture")
      n = n + 1
      -- The game's error window covered 118 of 147 pictures on 29 Oct 2026: it is closed before each one (what it
      -- said is in the error log, and the shot notes that it was open).
      local errWin = ScriptErrorsFrame and ScriptErrorsFrame:IsShown() or nil
      if errWin then ScriptErrorsFrame:Hide() end
      -- Another window over the book would be in every picture from here on (the game's Choose your Input Device
      -- window covered all 222 of the check of 10 Nov 2026, 14:31): the run stops and says which.
      local okCover, cover = pcall(TR.Covering, TR)
      if okCover and cover and not s.game then
        rec.problems[#rec.problems + 1] = { id = s.id, err = "stopped: " .. cover .. " was open over the book" }
        TR.stopped = cover
        return TR:Finish(keep)
      end
      -- The layout check (Dev/Layout.lua): what the game measures on this screen, before the picture.
      local okScan, layout = pcall(ns.Layout.Scan, ns.Layout)
      -- A toast's picture: its banner too, on the screen beside the book (shot 217's cut line had no layout line).
      local tf = s.toast and ns.Toasts.frame
      if okScan and tf and tf:IsShown() then
        local okT, more = pcall(ns.Layout.Scan, ns.Layout, tf)
        if okT then for _, line in ipairs(more) do layout[#layout + 1] = "toast: " .. line end end
      end
      local okCrop, crop = true, nil
      if type(b) == "table" then okCrop, crop = pcall(TR.CropFor, TR, b) end
      -- (How long the game's Screenshot took where it held the game a second or more. The check of 22 Nov 2026 19:43
      -- measured it under a second at the 23 and 40 second frames, so those are ours: the long frames, Dev/Debug.lua.)
      local at, t0 = time(), debugprofilestop() -- (taken: before the call, which can hold the game past the second)
      if Screenshot then Screenshot() end
      local ms = debugprofilestop() - t0
      local list = rec.shots
      list[#list + 1] = { n = n, id = s.id, title = s.title, what = s.what, t = at, peak = ns.Dev:PeakRose(),
        area = ns.CheckAreas and ns.CheckAreas:ForShot(s.id, areas), layout = okScan and #layout > 0 and layout or nil,
        errWin = errWin, file = type(b) == "table" and b.file or nil, kind = type(b) == "table" and (b.crop or "book") or nil,
        crop = okCrop and crop or nil, slow = ms >= 1000 and math.floor(ms) or nil }
      TR.lastShot = list[#list]
      C_Timer.After(TR.GAP - TR.SETTLE, nextShot)
    end
    -- hold(): a picture that waits for the player first (the Professions window, one click), up to ASK_SECS; no click:
    -- no picture, and the report says why ("closed").
    local start = GetTime()
    local function holding()
      if not s.hold or s.hold() then return C_Timer.After(TR.SETTLE + (s.wait or 0), take) end
      if GetTime() - start < ns.Dev.ASK_SECS then return C_Timer.After(0.25, holding) end
      ns.Dev:AskProfession(nil)
      TR.late = "closed"
      ns.SelfTest:SkipLate("Open <profession> was not clicked")
      local list = rec.shots
      list[#list + 1] = { id = s.id, title = s.title, what = s.what, t = time(), area = ns.CheckAreas and ns.CheckAreas:ForShot(s.id, areas),
        none = "closed" }
      C_Timer.After(TR.SKIP, nextShot)
    end
    holding()
  end
  ns.Window:WhenBuilt(nextShot)
end

-- How many screenshots the tour takes (for the start message and tests).
function TR:Count(areas, ids)
  local c = 0
  for _, s in ipairs(shots) do if not s.prep and wanted(s, areas, ids) then c = c + 1 end end
  return c
end

---------------------------------------------------------------------------
-- /jtf brand: the README's pictures (.github/screenshots)
---------------------------------------------------------------------------
-- The tour's shots the README shows, the file each becomes, and what of the screen it keeps (the book with what hangs
-- outside it, the default; the toast, the tracker, or the whole screen). Plain pictures: the walkthrough's gold frame
-- around each subject was tried and dropped (30 Oct 2026). tools/brand-shots.lua cuts them.
-- 0.11 and after (the owner, 1 Nov 2026): the challenges, the rulebook's challenge article, the memorial page, the
-- firsts' cabinet and What's New. 1.4 (the owner, 8 Nov 2026): the Quests page and the Dungeon page with a prequest
-- chain. 1.5 (the rebuild, U144): the Quests page's shared quests, since its Dungeon quests tab went.
TR.BRAND = {
  { id = "create-2", file = "play-style" },
  { id = "create-challenges-tip", file = "challenges" },
  { id = "create-chapters", file = "journey-editor" },
  { id = "overview-ready", file = "overview" },
  { id = "chapter", file = "chapter" },
  { id = "quests", file = "quests" },
  -- (The dungeon tab, the story and the bosses: dungeon-page-chain is on the Quests tab since U310, which
  -- dungeon-quests shows; the check of 1 Dec 2026.)
  { id = "dungeon-page", file = "dungeon-page" },
  { id = "rules-challenges-more", file = "challenges-rulebook" },
  { id = "inspect-fallen", file = "memorial" },
  { id = "chronicle-firsts", file = "firsts" },
  { id = "news", file = "whats-new" },
  { id = "moments", file = "moments" },
  { id = "group-photo", file = "group-photo", crop = "screen" },
  { id = "quests-attune", file = "attunements" },
  { id = "heroes-fellowship", file = "adventurers" }, -- (the owner, 3 Dec 2026: "actual dummy adventurer data")
  { id = "rules-vote", file = "rules" },
  { id = "gatherings", file = "gatherings" },
  { id = "raids", file = "raids" },
  { id = "tourney-bracket", file = "tournament" },
  { id = "toast-chapter", file = "chapter-unlocked", crop = "toast" },
  { id = "tracker", file = "tracker", crop = "tracker" },
  -- 3.0 (the owner, 1 Dec 2026: "Gallery should cover everything"): a picture for each part of the README. ui: the
  -- game's interface stays (its own windows, and the campfire, which fades it itself), the whole screen kept. Not the
  -- Professions window's tab: it opens only on your click, and only with a profession.
  { id = "dungeons", file = "dungeons" },
  { id = "dungeon-card-map", file = "dungeon-quests" },
  { id = "chapter-catching", file = "catching-up" },
  { id = "heroes-company", file = "open-to-group" },
  { id = "inspect", file = "gear" },
  { id = "news-away", file = "since", crop = "frame", frame = function() return ns.News.scroll end },
  { id = "chronicle", file = "chronicle" },
  { id = "settings", file = "settings" },
  { id = "crafting", file = "crafting" },
  { id = "crafting-camp", file = "camp" },
  { id = "fire-bar", file = "campfire", crop = "screen", ui = true }, -- (the owner, 3 Dec 2026: "the campfire's starting screen")
  -- (frame: cut to the game's window, its tabs in the room around it; the Social window was too small to read on the
  -- whole screen, the check of 1 Dec 2026.)
  { id = "game-map-dungeon-quests", file = "game-map", crop = "frame", ui = true, frame = function() return WorldMapFrame end },
  { id = "game-social", file = "game-social", crop = "frame", ui = true, frame = function() return ns.GameWindows.SocialHost() end },
}
-- Window: Book, what a new player gets (the owner, 1 Dec 2026, for 3.0). The Journal theme on an Alliance character (chosen 30 Oct 2026): the Alliance's header art and blue icons, and a
-- fellowship with a blue banner and the lion. Only an Alliance character takes them (your name and model are in some).
-- Roles that fit the classes (you DPS, Brannic the Warrior tanks, Elyra the Priest heals) and a Gathering with a
-- player's name for it, instead of the tour's Tank leader, no healer and "Testing together" (30 Oct 2026).
TR.BRAND_LOOK = { name = L.SAMPLE_NAME, color = ns.BANNERS[1][2], emblem = "Her_Lion", theme = "journal", window = "book",
  role = "DPS", roles = { Brannic = "Tank", Elyra = "Healer" }, gather = L.BRAND_GATHER_TEXT, quest = L.BRAND_QUEST_TEXT }
-- Room around what a picture keeps, in UIParent units.
TR.BRAND_PAD = { book = 4, toast = 28, tracker = 14, frame = 40 }

-- onDone (optional): called when the pictures are done (/jtf check takes them after its tour).
function TR:Brand(onDone)
  if UnitFactionGroup("player") ~= "Alliance" then ns:Print(L.BRAND_FACTION, true)
  else
    local ids = {}
    for _, b in ipairs(self.BRAND) do ids[b.id] = b end
    self:Run(nil, { ids = ids, brand = self.BRAND_LOOK, onDone = onDone })
  end
  -- Not started (another faction, in combat): the caller still hears that it is over.
  if not self.running and onDone then onDone() end
end

-- A part of the screen in the screenshot's pixels, from UIParent units (left, bottom, right, top) with room around
-- it: { x, y (from the top), w, h, sw, sh (the screen's size) }.
function TR:PixelRect(l, b, r, t, pad)
  local uw, uh = UIParent:GetWidth(), UIParent:GetHeight()
  local sw, sh
  if GetPhysicalScreenSize then sw, sh = GetPhysicalScreenSize() end
  if not sw or not sh or sh <= 0 then sw, sh = uw, uh end
  local k, fl = sh / uh, math.floor
  pad = pad or 0
  l, b = math.max(0, l - pad), math.max(0, b - pad)
  r, t = math.min(uw, r + pad), math.min(uh, t + pad)
  return { x = fl(l * k + 0.5), y = fl((uh - t) * k + 0.5), w = fl((r - l) * k + 0.5), h = fl((t - b) * k + 0.5), sw = sw, sh = sh }
end

-- A shown frame's or text's rectangle in UIParent units: left, bottom, right, top.
local function uiRect(f)
  if not f or not f.IsShown or not f:IsShown() then return nil end
  local l, b = f:GetLeft(), f:GetBottom()
  if not l or not b then return nil end
  local es = f.GetEffectiveScale and f:GetEffectiveScale() or f:GetParent():GetEffectiveScale()
  local s = es / UIParent:GetEffectiveScale()
  return l * s, b * s, (l + f:GetWidth()) * s, (b + f:GetHeight()) * s
end

-- l, b, r, t grown to hold each shown frame or texture in list.
local function around(l, b, r, t, list)
  for _, f in ipairs(list) do
    local fl, fb, fr, ft = uiRect(f)
    if fl and l then l, b, r, t = math.min(l, fl), math.min(b, fb), math.max(r, fr), math.max(t, ft) end
  end
  return l, b, r, t
end

-- What a branding picture keeps (nil: the whole screen). The book's logo hangs past its clamp insets and the toast's
-- ornaments past its banner: both are kept (they were cut in the README pictures, the check of 26 Nov 2026).
function TR:CropFor(b)
  local kind = b.crop or "book"
  local l, bo, r, t
  if kind == "book" then
    local f = W().frame
    l, bo, r, t = W():Extents()
    l, bo, r, t = around(l, bo, r, t, { f and f.logo or nil })
  elseif kind == "toast" then
    local f = ns.Toasts.frame
    l, bo, r, t = uiRect(f)
    l, bo, r, t = around(l, bo, r, t, f and f.frame or {})
  elseif kind == "tracker" then l, bo, r, t = uiRect(ns.Tracker.frame)
  elseif kind == "frame" then l, bo, r, t = uiRect(b.frame and b.frame()) end
  if not l then return nil end
  return self:PixelRect(l, bo, r, t, self.BRAND_PAD[kind])
end

-- The name of a window over the book (over the screen's middle while the book is closed), or nil: one of the game's
-- or another addon's, named, shown, taking the mouse and drawn above the book (a strata above its HIGH, or HIGH at a
-- higher level; tooltips left out). The game's error window is not one: the tour closes it before each picture.
local ABOVE = { DIALOG = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true }
-- One of UIParent's frames: its name when it covers the point x, y above the book's level, else nil.
local function covers(f, x, y, level)
  if f.IsForbidden and f:IsForbidden() then return nil end
  local name = f.GetName and f:GetName()
  local strata = name and f:GetFrameStrata()
  if name and name ~= "ScriptErrorsFrame" and not name:find("^JourneyTogetherForever") and f:IsVisible()
    and f:IsMouseEnabled() and (ABOVE[strata] or strata == "HIGH" and (f:GetFrameLevel() or 0) > level)
    and (f:GetEffectiveAlpha() or 1) > 0.5 then
    local fl, fb, fr, ft = uiRect(f)
    if fl and x > fl and x < fr and y > fb and y < ft then return name end
  end
end

function TR:Covering()
  local book = W().frame
  local l, b, r, t = uiRect(book and book:IsVisible() and book or UIParent)
  if not l then return nil end
  local x, y = (l + r) / 2, (b + t) / 2
  local level = book and book:GetFrameLevel() or 0
  for _, f in ipairs({ UIParent:GetChildren() }) do
    -- A frame the game forbids addons to read, or one whose place is secret, errors: it is left out (the first
    -- /jtf check in the game, 10 Nov 2026, stopped here without a word).
    local ok, name = pcall(covers, f, x, y, level)
    if ok and name then return name end
  end
end
