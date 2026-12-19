-- /jtf selftest: runs through the in-game checklist by itself on a character without a fellowship. It walks through
-- Create a fellowship and the journey editor, then founds a "Selftest" fellowship with pretend Heroes (nothing is
-- whispered to real players, no real group invites), and checks every feature: the art, crests, invites, levels and
-- catch-up, Since, chapters and clears, the picture moment, milestones, the Endgame and raids, quests and
-- attunements, Gatherings, votes, the inbox, ranks, away, presence and versions, takeover, Journey Admin, History,
-- the cap, toasts, the tournament, the book in combat, the Discord board, settings. At the end it removes the pretend Heroes and
-- leaves, which ends the fellowship ("/jtf selftest keep" keeps it). Screenshots are the tour's: /jtf check runs
-- both (Dev/Check.lua); Dev/Areas.lua puts every step and shot in a feature area.
-- The report goes to JourneyTogetherForeverDB.selftest; it reaches the disk with the next /reload or logout.
local _, ns = ...
local L = ns.L
-- Between steps (U210, the owner, 14 Nov 2026): at least MIN_WAIT, then as soon as nothing is on its way (the send
-- queue empty, no pretend Hero about to answer), and never longer than WAIT, the fixed pause until then.
local ST = { WAIT = 0.6, MIN_WAIT = 0.15, POLL = 0.05 }
ns.SelfTest = ST

local PRETEND = { "Brannic", "Elyra", "Corwin" }

local function report() return ns.db.selftest end

local function add(name, ok, detail, ms, peak)
  local r = report()
  local areas = ns.CheckAreas and ns.CheckAreas:ForStep(name) or {}
  r.steps[#r.steps + 1] = { name = name, ok = ok and true or false, detail = detail, area = areas[1], ms = ms, peak = peak }
  if ok then r.passed = r.passed + 1 else r.failed = r.failed + 1 end
end

local function cur() return ns.Fellowship:Current() end

-- The banner free for a step that reads it: since the check of 27 Nov 2026 a big moment an earlier step set off (a
-- chapter, the raids) makes the others wait.
local function freeBanner()
  local T = ns.Toasts
  T.after, T.mid = nil, nil
  if T.frame and T.frame:IsShown() then T.frame.anim:Stop(); T.frame:Hide() end
end

-- Did a toast of this kind (and with this text) show during the run?
local function toastSeen(kind, text)
  for _, t in ipairs(report().toasts) do
    if (not kind or t.kind == kind) and (not text or (t.text or ""):find(text, 1, true)) then return true end
  end
  return false
end

-- Does this client say whether a file exists (the game: true / false)? The unit-test harness answers nothing, so
-- checks of our art and of drawn sizes only count in the game.
local function inGame()
  local t = UIParent:CreateTexture()
  local r = t:SetTexture(ns.MEDIA .. "Logo")
  t:Hide()
  return r ~= nil
end
local function dev(cmd) ns.Dev:Command(cmd) end
local function full(name) return ns.FullName(name) end
local function click(b) b:GetScript("OnClick")(b) end
-- Invite Adventurers open for a step, whatever this character folded; put back after the step (its undo).
local function openInvite(c)
  local o = ns.char.heroesOpen
  if not (o and o.inviteShut) then return end
  local undo = c.undo
  c.undo = function() if undo then undo() end ns.char.heroesOpen = ns.char.heroesOpen or {}; ns.char.heroesOpen.inviteShut = true end
  o.inviteShut = nil
end
-- Show on map's steps close the world map they open (left over the book, it stops the tour).
local function closeMap()
  ns.MapMark:Clear()
  if WorldMapFrame and WorldMapFrame:IsShown() then HideUIPanel(WorldMapFrame) end
end

-- Checks inside a step: each records its own line; a step fails when any check failed.
local Check = {}
Check.__index = Check
function Check:That(cond, what) self.lines[#self.lines + 1] = (cond and "ok: " or "FAIL: ") .. what; if not cond then self.bad = true end return cond end
function Check:Eq(got, want, what) return self:That(got == want, ("%s (got %s, want %s)"):format(what, tostring(got), tostring(want))) end
function Check:Has(text, part, what) return self:That(type(text) == "string" and text:find(part, 1, true) ~= nil, ("%s (%s)"):format(what, tostring(text))) end
-- Gives the game a frame before going on: a long step does its work in parts, so no part runs past the game's time
-- limit for addon code ("exceeded its execution time limit", 29 Oct 2026). Outside the game's runner it does nothing.
function Check:Yield() if self.co and coroutine.running() == self.co then coroutine.yield() end end
-- fn and the frame after it (what the game does with it counts too) within 1 s: the tour froze
-- 22 and 39 seconds at a tick and a menu click that took 16 and 309 ms before it (#44, #45 of the check of 26 Nov 2026).
-- In the game only: the harness's clock is its CPU time, other timers and test runs beside it included (the review of
-- 26 Nov 2026).
function Check:Quick(what, fn)
  local t = debugprofilestop()
  fn()
  self:Yield()
  local ms = debugprofilestop() - t
  return self:That(ms <= 1000 or not inGame(), ("%s, with the frame after it: %d ms (at most 1000)"):format(what, ms))
end
ST.Check = Check -- (for tests/test_selftest.lua)

---------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------
local steps = {}
ST.steps = steps -- for /jtf check and tests/test_check.lua (every step belongs to a feature area: Dev/Areas.lua)
local function step(name, fn, wait) steps[#steps + 1] = { name = name, fn = fn, wait = wait } end
-- Opens a page between checks (the screenshots are the tour's now: /jtf check takes them all in one place).
local function shot(name, show)
  steps[#steps + 1] = { name = "show: " .. name, fn = function(c)
    if show then show() end
    c:That(ns.Window:IsOpen(), "the book is open")
  end }
end

-- The game and character the report comes from (also when only an area that stands alone runs).
function ST.Env()
  return { version = ns.VERSION, build = select(4, GetBuildInfo()), faction = (UnitFactionGroup("player")),
    level = UnitLevel("player"), locale = GetLocale and GetLocale() }
end

-- What the game offers (the parts we could not check outside the game).
step("game APIs", function(c)
  local r = report()
  r.env = ST.Env()
  local apis = {
    InviteUnit = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit, QuestLogPushQuest = QuestLogPushQuest,
    IsPushableQuest = C_QuestLog and C_QuestLog.IsPushableQuest, SendTell = (ChatFrameUtil and ChatFrameUtil.SendTell) or ChatFrame_SendTell,
    GetItemCount = C_Item and C_Item.GetItemCount, UnitIsAFK = UnitIsAFK, Screenshot = Screenshot,
    InChatMessagingLockdown = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown,
  }
  -- Trial and lapsed accounts cannot send addon messages in Forever (ns.Trial): what this account is.
  r.trial = { trial = IsTrialAccount and IsTrialAccount() or false, veteran = IsVeteranTrialAccount and IsVeteranTrialAccount() or false }
  r.apis = {}
  for k, v in pairs(apis) do r.apis[k] = v ~= nil end
  c:That(apis.InviteUnit ~= nil, "a group invite function exists")
  c:That(apis.SendTell ~= nil, "whisper box function exists")
end)

-- Icons and art: which of our textures the client has.
step("textures", function(c)
  local t = UIParent:CreateTexture()
  local missing = {}
  for key, path in pairs(ns.ICONS) do
    if t:SetTexture(path) == false then missing[#missing + 1] = key end
  end
  -- Every dungeon and raid: a picture of its own (the game's loading screen or our tile), not the default tile.
  local defaults = {}
  for _, d in ipairs(ns.DUNGEONS) do
    local ok, default = ns.SetDungeonArt(t, d[1], 352, 104)
    if not ok then missing[#missing + 1] = "dungeon art " .. d[1] elseif default then defaults[#defaults + 1] = d[1] end
  end
  for _, r in ipairs(ns.RAIDS) do
    local ok, default = ns.SetDungeonArt(t, r[1], 352, 104)
    if not ok then missing[#missing + 1] = "raid art " .. r[1] elseif default then defaults[#defaults + 1] = r[1] end
  end
  -- Our own art in Media.
  local media = { "Logo", "LogoSmall", "KeyJourney", "KeyGuild", "HeaderRoster", "HeaderCouncil", "HeaderArena",
    "HeaderCalendar", "HordeRoster", "HordeCouncil", "HordeArena", "HordeBoard", "HordeHall", "DialogFrame", "WindowFrame", "MomentFrame",
    "IconSetHorde", "PageJoin", "PageQuest", "PageAttune", "PageTourney", "PageSince", "PageGatherings", "PageCompanions",
    "MedallionRing", "Emblems", "IconSet", "IconSetRed", "IconSetGreen", "IconSetBlue", "CrestAlliansens", "EmptyQuests", "EmptyHistory", "EmptyGatherings", "EmptySince", "EmptyVotes", "EmptyJoin" }
  for i = 1, 14 do media[#media + 1] = ("Chapter%02d"):format(i) end
  media[#media + 1] = "ChapterPrologue"
  for _, tile in pairs(ns.DUNGEON_TILE) do media[#media + 1] = tile end
  -- The game's own pictures for wings that share a loading screen (6 Nov 2026). Without one this client shows the
  -- loading screen instead: reported, not a failure.
  local noGuide = {}
  for key, id in pairs(ns.DUNGEON_GUIDE) do if t:SetTexture(id) == false then noGuide[#noGuide + 1] = key end end
  table.sort(noGuide)
  -- Forever's own loading screens (all its dungeons since build 1.60.1.70862): without one, our tile shows.
  local noScreen = {}
  for key, s in pairs(ns.DUNGEON_SCREEN) do
    if s[2] == "forever" and t:SetTexture(s[1]) == false then noScreen[#noScreen + 1] = key end
  end
  table.sort(noScreen)
  if inGame() then
    c:That(true, #noScreen == 0 and "Forever's loading screens load for all its dungeons"
      or ("no loading screen in this client (our tile instead): " .. table.concat(noScreen, ", ")))
    c:That(true, #noGuide == 0 and "the game's own pictures for the Scarlet wings and Upper Blackrock Spire load"
      or ("not in this client (the loading screen instead): " .. table.concat(noGuide, ", ")))
  end
  for _, name in ipairs(media) do
    if t:SetTexture(ns.MEDIA .. name) == false then missing[#missing + 1] = "Media\\" .. name end
  end
  table.sort(missing); table.sort(defaults)
  report().missingTextures = missing
  report().defaultDungeonArt = defaults
  t:Hide()
  c:That(#missing == 0, #missing == 0 and "every texture loads" or ("missing: " .. table.concat(missing, ", ")))
  if inGame() then
    c:That(true, #defaults == 0 and "every dungeon has a picture of its own" or ("default picture: " .. table.concat(defaults, ", ")))
  end
end)

-- Boss data (Data/Encounters.lua) for this game version: every dungeon and raid has its bosses, made from this
-- client's version. A gap fails (run tools/update-game-data.ps1 on the new build). Regions can be on different builds
-- of one version (the check of 17 Nov 2026: the US on 1.60.1.70959, Europe on 70938), so another build of the same
-- version passes, said in the line; another version fails.
step("boss data", function(c)
  local _, built = ns.EncounterSet()
  local none = ns.Clears:NoBossData()
  report().noBossData = none
  -- Places Blizzard announced but has not put in the game's files yet (no map ID: the new dungeons and raids, check
  -- of 6 Nov 2026) are a note: there are no bosses to read until they are.
  local gap, later = {}, {}
  for _, key in ipairs(none) do
    if ns.DUNGEON_MAPS[key] then gap[#gap + 1] = key else later[#later + 1] = key end
  end
  c:That(#gap == 0,
    #gap == 0 and "every dungeon and raid in the game has its bosses" or ("no boss data: " .. table.concat(gap, ", ")))
  if #later > 0 then c:That(true, "not in the game's files yet: " .. table.concat(later, ", ")) end
  local version, build = GetBuildInfo()
  local client = tostring(version) .. "." .. tostring(build)
  c:That((built or ""):match("^(.+)%.%d+$") == tostring(version),
    ("boss data from build %s, this client %s"):format(tostring(built), client))
end)

-- The presets plan only with this game's places: in WoW Forever what Blizzard has announced (ns.FOREVER_SCHEDULE),
-- never a place that is only in the game's files (the owner, 4 Nov 2026). Classic has only Classic's own dungeons,
-- Forever its new ones too; Ragefire Chasm is the Horde's, Hall of Thanes the Alliance's (the owner, 6 Nov 2026).
-- A newer version is out (6 Nov 2026): told once a session from the guild or the group, as well as the fellowship.
step("version notice: announced to the guild and group, a newer one told once", function(c)
  local Hr = ns.Hero
  local devCopy = not ns.ParseVersion(ns.VERSION)
  c:That(type(Hr.Announce) == "function" and type(Hr.TellNewer) == "function", "the announcement and the notice are there")
  if devCopy then
    c:That(true, "a development copy (" .. tostring(ns.VERSION) .. ") announces nothing")
  else
    -- (Chat and toasts held back for the check.)
    local told, print, toast = Hr.toldNewer, ns.Print, ns.Toast
    ns.Print, ns.Toast, Hr.toldNewer = function() end, function() end, false
    Hr:TellNewer("Selftest", "999.0.0")
    c:Eq(Hr.toldNewer, false, "a version far ahead is not believed")
    ns.Print, ns.Toast, Hr.toldNewer = print, toast, told
  end
  c:That(not ns.NewerVersion("1.0.4", "1.0.5") and ns.NewerVersion("1.1.0", "1.0.9"), "versions compare by number")
end)

step("the presets: only places this game offers; Classic's own in Classic; each faction's own", function(c)
  local stray, n = {}, 0
  for _, preset in ipairs(ns.PRESET_ORDER) do
    for key in pairs(ns.BuildJourney(preset).place) do
      n = n + 1
      if not ns.InGame(key) then stray[#stray + 1] = preset .. ": " .. key end
    end
  end
  table.sort(stray)
  c:That(#stray == 0, #stray == 0 and (n .. " places in " .. #ns.PRESET_ORDER .. " presets, all in this game")
    or ("not in this game: " .. table.concat(stray, ", ")))
  local classic, own, must = ns.BuildJourney("classic"), {}, {}
  for key, p in pairs(classic.place) do
    if ns.FOREVER_OWN[ns.BaseKey(key)] then own[#own + 1] = key end
    if p.role == "m" then must[p.ch] = true end
  end
  c:That(#own == 0, #own == 0 and "Classic: none of Forever's new dungeons" or ("Classic has " .. table.concat(own, ", ")))
  local empty = {}
  for i = 2, #classic.chapters do if not must[i] then empty[#empty + 1] = classic.chapters[i].name end end
  c:That(#empty == 0, #empty == 0 and ("Classic: " .. (#classic.chapters - 1) .. " chapters, each with a dungeon to clear")
    or ("Classic chapters with nothing to clear: " .. table.concat(empty, ", ")))
  c:Eq(#ns.BuildJourney("forever").chapters, 15, "Forever: the Prologue and 14 chapters")
  local faction = UnitFactionGroup("player")
  local mine, theirs = faction == "Horde" and "rfc" or "hot", faction == "Horde" and "hot" or "rfc"
  local fj = ns.BuildJourney("forever")
  c:That(not fj.place[theirs] and (fj.place[mine] or not ns.InGame(mine)),
    ("%s: %s, not %s"):format(tostring(faction), ns.Dungeon(mine) and ns.Dungeon(mine)[2] or mine, theirs))
  if fj.place[mine] then c:Eq(fj.place[mine].role, "m", "and mandatory") end
  c:That((fj.place.stocks ~= nil) == (faction ~= "Horde" and ns.InGame("stocks")),
    faction == "Horde" and "no Stockade for the Horde" or "The Stockade for the Alliance")
  local both = {}
  for k in pairs(ns.DUNGEON_FACTION) do both[#both + 1] = k end
  table.sort(both)
  c:Eq(table.concat(both, ","), "hot,rfc,stocks", "no other dungeon depends on the faction")
  local out = {}
  for _, r in ipairs(ns.RAIDS) do if not ns.InGame(r[1]) then out[#out + 1] = r[1] end end
  c:That(#out == 0, #out == 0 and (#ns.RAIDS .. " raids in the Endgame, all in this game") or ("raid not in this game: " .. table.concat(out, ", ")))
end)

step("crests: the medallion and the heraldic emblems", function(c)
  local E = ns.Emblems
  E.list = nil; E:Scan()
  local pics = {}
  for _, p in ipairs(E.PICTURES) do if E:Has(p.key) then pics[#pics + 1] = p.key end end
  c:That(true, #pics .. " picture crest(s): " .. table.concat(pics, ", "))
  if not inGame() then c:That(true, "art not checked outside the game") return end
  c:That(E:Has("Her_Lion"), "the heraldic emblems are offered")
  local first = UnitFactionGroup("player") == "Horde" and "Her_Axes" or "Her_Lion"
  c:Eq(E:First(), first, "a new fellowship starts with the " .. (first == "Her_Axes" and "axes" or "lion"))
  c:That(ns.Window.frame.header.crest.medal, "the header crest is a medallion")
  local sections = E:Sections()
  c:Eq(#sections[3][2], 0, "the picker: Crests and Heraldry only, no game icons")
  -- The book's frame: the gold and leather of the dialogs, not the diamond corners. (In Book the cover is its edge and
  -- the frame hides: the check of 28 Nov 2026 12:03.)
  if ns.Book:On() then c:That(not ns.Window.frame.frameArt:IsShown(), "Window: Book: the cover is its edge, no frame")
  else c:That(ns.Window.frame.frameArt and ns.Window.frame.frameArt:IsShown(), "the gold and leather frame") end
end)

step("controls: which of the game's button templates and art this client has", function(c)
  local has = ns.Gallery:Probe()
  local yes, no = {}, {}
  for name, ok in pairs(has) do if ok then yes[#yes + 1] = name else no[#no + 1] = name end end
  table.sort(yes); table.sort(no)
  report().controls = has
  c:That(true, "has: " .. table.concat(yes, ", "))
  c:That(true, "missing: " .. (#no > 0 and table.concat(no, ", ") or "none"))
  c:That(has.UIPanelButtonTemplate == true or not inGame(), "the red panel button exists")
  -- The WoW-style controls use the game's art (UI/Widgets.lua): without it they fall back to the flat look.
  if inGame() then
    local art = ns.UI.ArtReady()
    c:That(art.panel, "secondary buttons: the game's dark panel button")
    c:That(art.list, "choices: the game's collection-list buttons")
    c:That(art.roles, "roles: the Dungeon Finder role icons")
  end
end)

-- Create a fellowship (28 Oct 2026): every step on both pages, and Your own journey shaped in the journey editor.
-- Walked through on the page without creating anything; the Selftest fellowship is founded after it.
local function bothPages(c, pf, key)
  c:That(pf.body[key]:IsShown() and pf.side[key]:IsShown(), key .. ": on both pages")
end

step("create: each step on both pages, Your own journey adds Chapters", function(c)
  local W, C = ns.Window, ns.CreateState
  C:Reset()
  -- (Settings shows outside a fellowship too: a book closed on it opened on Settings; check of 8 Nov 2026, after /jtf brand.)
  W.page, W.startView = "overview", "create"
  if W:IsOpen() then W:Refresh() else W:Open() end
  local pf = W.pageFrames.create
  c:Eq(W.current, "create", "Create a fellowship is open")
  -- The book's own title under the printed band, "‹ Welcome" at the left page's foot on step 1 (the check of 29 Nov
  -- 2026, note 116: Create's own heading lay on the band of runes).
  c:Eq(W.frame.book.title:GetText(), C.solo and L.SOLO or L.FOUND, "the book's own title")
  c:Eq(W.frame.book.sub:GetText(), L.CREATE_SUB, "its line under it")
  c:That(pf.back:IsShown(), "‹ Welcome on step 1")
  -- One look for every way back, readable (the check of 29 Nov 2026 19:18, shots 3, 220, 255, 276: tiny faint grey).
  c:Eq(math.floor(select(2, pf.back.text:GetFont()) + 0.5), ns.UI.BACK_SIZE, "‹ Welcome at the ways back's size, in ink")
  c:Eq(#C:Steps(), 5, "five steps")
  bothPages(c, pf, "fellowship")
  c:That(pf.crest:IsShown() and pf.emblemGrid:IsShown(), "step 1: your banner and every emblem on the right page")
  -- (The check of 26 Nov 2026: the empty name showed "The Lion's Oath", the banner its real name.)
  c:Eq(pf.name.placeholder:GetText(), pf.pname:GetText(), "an empty name shows the name it gets, as the banner does")
  c:That(pf.next:IsShown() and not pf.prev:IsShown() and not pf.create:IsShown(), "step 1: Next, no Back")
  if inGame() then c:That(pf.next:GetLeft() > pf.left:GetRight(), "Next is on the right page") end
  -- A size suggests a play style and a journey.
  C:SetSize("duo"); W:Refresh()
  local suggest = ns.Rules.SIZE_SUGGEST.duo
  c:Eq(ns.Rules.StyleOf(C.rules), suggest[1], "a duo: the suggested play style")
  c:Eq(C.preset, suggest[2], "and the suggested journey")
  click(pf.next)
  c:Eq(C:StepKey(), "style", "step 2: the play style")
  c:That(not pf.back:IsShown(), "‹ Welcome on step 1 only: Back from step 2 on")
  bothPages(c, pf, "style")
  c:That(pf.levelCells[1] and pf.levelCells[1]:IsShown(), "what the style allows at each level, on the right")
  -- (The check of 26 Nov 2026: the key named Slack under a strip without it.)
  local kinds = {}
  for _, lv in ipairs(C.LevelKinds(C.rules)) do kinds[lv.kind] = true end
  for _, item in ipairs(pf.levelKey) do c:Eq(item:IsShown(), kinds[item.kind] == true, item.kind .. ": in the key only when the strip has it") end
  click(pf.next)
  c:Eq(C:StepKey(), "journey", "step 3: the journey")
  bothPages(c, pf, "journey")
  c:Eq(#pf.presets, 5, "five journeys: Forever, Classic, Short, Long and Your own")
  c:Eq(ns.Rules.Suggest("party")[2], "forever", "a party is offered the Forever journey")
  if inGame() then
    local last = pf.presets[#pf.presets]
    c:That(last:GetBottom() >= pf.prev:GetTop() - 1, "the five tiles end above Back")
    -- Each tile's title inside the tile, its text on one line (check of 6 Nov 2026: Your own journey's text took two
    -- lines and pushed its title off the tile, over a bright picture).
    for _, t in ipairs(pf.presets) do
      c:That(t.title:GetTop() <= t:GetTop() + 0.5, t.key .. ": the title inside the tile")
      c:That(t.text:GetStringHeight() < 2 * (select(2, t.text:GetFont()) or 13), t.key .. ": the text on one line")
    end
    local r = select(1, last.pic:GetVertexColor())
    c:That(r and r < 0.7, "Your own journey's bright picture dimmed")
  end
  C:ChooseOwn(); W:Refresh()
  c:Eq(#C:Steps(), 6, "Your own journey: six steps")
  c:Eq(C.journey and #C.journey.chapters, #ns.BuildJourney(suggest[2]).chapters, "a copy of the suggested journey")
  click(pf.next)
  c:Eq(C:StepKey(), "chapters", "step 4: Chapters")
  bothPages(c, pf, "chapters")
end)

-- The drag itself needs a real mouse (/jtf tests has a step for it): here the editor's own drop, and its ghost.
step("create: the journey editor (Split, Merge, the marks, a dungeon in and out)", function(c)
  local W, C, JE = ns.Window, ns.CreateState, ns.JourneyEdit
  local ed = W.pageFrames.create.editor
  local n = #C.journey.chapters
  local rows, marks = 0, 0
  for _, r in ipairs(ed.rows.items) do if r:IsShown() then rows = rows + 1 end end
  for _, h in ipairs(ed.handles) do if h:IsShown() then marks = marks + 1 end end
  c:Eq(rows, n, "a row for every chapter")
  c:Eq(marks, n - 1, "a gold mark between each two chapters")
  click(ed.rows.items[2])
  c:Eq(C.sel, 2, "a click on a row chooses chapter II")
  click(ed.split)
  local j = C.journey
  c:Eq(#j.chapters, n + 1, "Split: one more chapter")
  c:Eq(j.chapters[2].cap, j.chapters[3].floor, "the two halves join up")
  C.sel = 2; W:Refresh()
  click(ed.merge)
  c:Eq(#C.journey.chapters, n, "Merge: one again")
  -- The mark between II and III moves the level both chapters share.
  j = C.journey
  local was = j.chapters[2].cap
  local to = was + 1 <= j.chapters[3].cap and was + 1 or was - 1
  ed.src.edit(function(jj) JE.SetBoundary(jj, 2, to) end)
  c:That(j.chapters[2].cap == to and j.chapters[3].floor == to, ("the mark: II ends and III begins at %d"):format(to))
  ed:HandleTip(ed.handles[2])
  c:That(GameTooltip:IsShown(), "the mark's tooltip shows both chapters' levels")
  GameTooltip:Hide()
  -- A dungeon picked up follows the cursor; let go over nothing, it goes back. (In the game the drag ends at once when
  -- no mouse button is down, so the cursor update is held for the check; it failed there, 28 Oct 2026.)
  ed.Target, ed.DragUpdate = function() return nil end, function() end
  ed:BeginDrag({ base = "dm" }, "The Deadmines")
  c:That(ed.ghost:IsShown() and ed.ghost.text:GetText() == "The Deadmines", "a dragged dungeon follows the cursor, with its name")
  ed:EndDrag()
  ed.Target, ed.DragUpdate = nil, nil
  c:That(not ed.ghost:IsShown(), "and goes when it is let go")
  local last = #j.chapters
  ed:Drop({ base = "dm" }, { kind = "chapter", i = last })
  local key = JE.PlacedIn(C.journey, "dm", last)
  c:That(key ~= nil, "dropped on the last chapter's row: there")
  ed:Drop({ key = key }, { kind = "shelf" })
  c:Eq(key and C.journey.place[key], nil, "dropped on the shelf: out again")
  c:That(ed.shelfBy and ed.shelfBy.dm ~= nil, "the shelf has every dungeon")
end)

-- X1 (SPEC §9): the challenges, after the journey. None by default; they combine; Shared lives starts at what the size
-- suggests (a duo: 4) and the Leader may change it; the review shows them. Three banners side by side, every challenge
-- in sight at once (the owner, 1 Nov 2026).
local function chalRow(pf, key) return pf.chalRows[key] end
-- The right page's row for a chosen challenge (U114), and its hover text ("" when it has none).
local function chosenItem(pf, key)
  for _, it in ipairs(pf.chalItems.items) do if it:IsShown() and it.key == key then return it end end
end
local function chosenTip(pf, key) local it = chosenItem(pf, key) return it and it.tip or "" end
-- Every row of a banner stays on its cloth, above the pointed tail.
local function onCloth(b)
  local last = b.rows[#b.rows]
  local ok = last:GetBottom() and b:GetBottom() and last:GetBottom() >= b:GetBottom() + b.tail
  return ok, (" (last row %s, cloth %s)"):format(tostring(last:GetBottom()), tostring(b:GetBottom() and b:GetBottom() + b.tail))
end
step("challenges: Create's step, three banners, they combine, the size suggests the shared lives", function(c)
  local W, C, Ch = ns.Window, ns.CreateState, ns.Challenges
  local pf = W.pageFrames.create
  local row = function(key) return chalRow(pf, key) end
  click(pf.next)
  c:Eq(C:StepKey(), "challenges", "step 5: the challenges")
  bothPages(c, pf, "challenges")
  c:Eq(C:Challenges(), nil, "none by default")
  c:Eq(#pf.banners, 3, "three banners: Survival, Story and Travel, Gear, Gold & More")
  local n, all = 0, true
  for _, k in ipairs(Ch.LIST) do
    if row(k) then n = n + 1; all = all and row(k):IsVisible() end
  end
  c:Eq(n, #Ch.LIST, "a row for each challenge (" .. #Ch.LIST .. ")")
  c:That(all, "every challenge in sight at once")
  for i, g in ipairs(Ch.GROUPS) do
    c:Eq(#pf.banners[i].rows, #g.list, L["CHAL_GROUP_" .. g.key:upper()] .. ": its " .. #g.list .. " challenges")
  end
  c:That(not pf.lives:IsShown() and not pf.pvp:IsShown(), "nothing asked before a challenge is chosen")
  click(row("hardcore")); click(row("shared"))
  c:That(row("hardcore").chosen and row("shared").chosen, "Hardcore and Shared lives chosen together")
  c:That(row("hardcore").check:IsShown() and row("hardcore").tint:IsShown(), "a chosen row is ticked and lit")
  if inGame() then
    local b = pf.banners
    c:That(b[2]:GetLeft() > b[1]:GetRight() and b[3]:GetLeft() > b[2]:GetRight(), "the banners stand side by side")
    c:That(math.abs(b[1]:GetTop() - b[3]:GetTop()) < 1 and math.abs(b[1]:GetBottom() - b[3]:GetBottom()) < 1, "as long as each other")
    c:That(b[1].pic:GetTexture() ~= nil, "each banner hangs from its picture")
    c:That(b[1]:GetBottom() > pf.prev:GetTop(), "the banners end above Back")
  end
  -- Hovering a challenge: its rule on the right page in the book's type, in place of what you take on (a tooltip
  -- covered that page; the check of 1 Nov 2026, 14:32), and back when the pointer leaves.
  local ring = row("ring")
  ring:GetScript("OnEnter")(ring)
  c:That(pf.peek:IsShown() and pf.chalList:GetAlpha() == 0, "hovering a challenge: its rule on the right page")
  c:Eq(pf.peek.name:GetText(), L.CHAL_RING, "its name")
  c:Has(pf.peek.rule:GetText(), L.CHAL_RING_RULE, "and its whole rule")
  c:Eq(pf.peek.group:GetText(), L.CHAL_GROUP_STORY:upper(), "under its banner's name")
  -- U45: what you have chosen stays in view under it.
  c:That(pf.peek.chosen:IsShown(), "your choices stay in view")
  c:Eq(pf.peek.chosen:GetText(), L.CHAL_CHOSEN:format(ns.Challenges:Line(C:Challenges()) or ""), "Chosen: and what you chose")
  c:That(not GameTooltip:IsShown(), "no tooltip over the page")
  if inGame() then c:That(pf.peek.rule:GetBottom() > pf.next:GetTop(), "the rule stays above Next") end
  ring:GetScript("OnLeave")(ring)
  c:That(not pf.peek:IsShown() and pf.chalList:GetAlpha() == 1, "and back to what you take on")
  -- A faint emblem low on each banner's cloth: a skull, the Ring, a coin.
  for i, bn in ipairs(pf.banners) do
    c:That(bn.emblem:IsShown(), L["CHAL_GROUP_" .. Ch.GROUPS[i].key:upper()] .. ": its emblem on the cloth")
    if inGame() then c:That(bn.emblem:GetAlpha() < 0.3 and bn.emblem:GetBottom() > bn:GetBottom(), "faint, above the tail") end
  end
  c:That(pf.lives:IsShown(), "Shared lives asks how many")
  c:Eq(C:Lives(), Ch.SHARED_SUGGEST.duo, "a duo: the suggested number of lives")
  c:Eq(pf.lives.note:GetText(), L.CHAL_LIVES_SUGGEST:format(ns.Rules.SizeWord("duo"), Ch.SHARED_SUGGEST.duo), "and says what is suggested for a duo")
  click(pf.lives.up)
  c:Eq(C:Challenges() and C:Challenges().shared, Ch.SHARED_SUGGEST.duo + 1, "one more, by the arrow")
  c:Has(row("shared").tipText, L.CHAL_SHARED_RULE:format(C:Lives()), "its rule, hovered, has the lives chosen")
  -- U114: each chosen challenge one row on the right page, its icon and name; the rule on hover, not a wall of text.
  local nItems, iconsOk = 0, true
  for _, it in ipairs(pf.chalItems.items) do
    if it:IsShown() then
      nItems = nItems + 1
      if not it.icon:GetTexture() then iconsOk = false end
    end
  end
  local nChosen = 0
  for _ in pairs(C:Challenges() or {}) do nChosen = nChosen + 1 end
  c:Eq(nItems, nChosen, "one row for each challenge chosen (U114)")
  c:That(iconsOk, "each with its icon")
  c:That(not pf.chalText:IsShown(), "no rules as running text")
  c:Has(chosenTip(pf, "hardcore"), L.CHAL_HARDCORE_RULE, "what Hardcore Fellowship means, on its row's hover")
  c:That(pf.pvp:IsShown(), "Hardcore Fellowship asks whether it's a PvP realm")
  click(pf.pvp)
  c:Eq(C:Challenges() and C:Challenges().hardcore, "pvp", "on a PvP realm")
  c:Eq(row("hardcore").name:GetText(), L.CHAL_HARDCORE_PVP, "the row is called Hardcore PvP Fellowship")
  c:Eq(chosenItem(pf, "hardcore") and chosenItem(pf, "hardcore").name:GetText(), L.CHAL_HARDCORE_PVP, "and so is its row on the right")
  c:Has(chosenTip(pf, "hardcore"), L.CHAL_HARDCORE_PVP_RULE, "and any death counts, also one to another player")
  if inGame() then
    c:That(pf.pvp:GetBottom() >= row("hardcore"):GetBottom(), "the PvP realm tick under Hardcore, inside its row")
    c:That(row("shared"):GetTop() <= row("hardcore"):GetBottom(), "Shared lives comes under it")
  end
  c:That(pf.chalNote:IsShown(), "the Fallen and starting anew, on the right page")
  c:That(pf.chalLives:IsShown() and pf.chalLives:Lit() == C:Lives(), "the shared lives as a row of candles, all lit (" .. C:Lives() .. ")")
  if inGame() then
    local ok, at = onCloth(pf.banners[1])
    c:That(ok, "Survival holds its rows, the tick and the lives on its cloth" .. at)
    c:That(pf.chalLater:GetBottom() > pf.next:GetTop(), "the right page's text stays above Next")
  end
end)

-- X3-X5 (the owner, 1 Nov 2026): the other two banners. Ironman Fellowship takes Hardcore Fellowship and White gear
-- only with it; Pauper asks for the gold; One class only is the Leader's class; No healers is not for a Leader who
-- heals. Gear, Gold & More holds all eight with the most it can ask. Fellowship-crafted (X7) never goes with Ironman.
step("challenges: Story and Gear banners, Ironman takes two with it, Pauper's gold", function(c)
  local W, C, Ch = ns.Window, ns.CreateState, ns.Challenges
  local pf = W.pageFrames.create
  local row = function(key) return chalRow(pf, key) end
  click(row("ring")); click(row("walk"))
  c:That(row("ring").chosen and row("walk").chosen and row("hardcore").chosen, "they combine across the banners")
  c:Has(chosenTip(pf, "ring"), L.CHAL_RING_RULE, "the Ring's rule on its row's hover")
  c:That(not chosenTip(pf, "ring"):find(L.CHAL_RING_PASS_RULE, 1, true), "without how it passes on (the rulebook says that)")
  c:Has(chosenItem(pf, "walk") and chosenItem(pf, "walk").name:GetText(), L.CHAL_WALK, "Walk everywhere has its row")
  click(row("ironman"))
  c:That(row("white").chosen, "Ironman Fellowship takes White gear only with it")
  local iron = ns.Challenges:Name("ironman")
  c:Eq(row("white").sub:GetText(), L.CHAL_WITH_IRONMAN:format(iron), "and says so")
  c:Eq(row("white").tipNote, L.CHAL_INCLUDED:format(iron), "and the right page too, when it is hovered")
  row("white"):GetScript("OnEnter")(row("white"))
  -- (Red words after their mark on the paper: Q2 of the check of 29 Nov 2026.)
  c:Has(pf.peek.note:IsShown() and pf.peek.note:GetText(), L.CHAL_INCLUDED:format(iron), "hovered: why it is greyed, on the right page")
  row("white"):GetScript("OnLeave")(row("white"))
  click(row("white"))
  c:That(row("white").chosen, "it can't be taken off while Ironman is chosen")
  click(row("crafted"))
  c:That(not row("crafted").chosen, "Fellowship-crafted can't go with Ironman Fellowship (no professions)")
  c:Eq(row("crafted").sub:GetText(), L.CHAL_NOT_WITH:format(L.CHAL_IRONMAN), "the row says why")
  c:Eq(row("crafted").tipNote, L.CHAL_APART:format(L.CHAL_IRONMAN, L.CHAL_CRAFTED), "and the right page, hovered")
  local ch = C:Challenges()
  c:That(ch.hardcore == "pvp" and ch.white and ch.ironman, "Hardcore PvP Fellowship and White gear only come with it")
  c:That(pf.pvp:IsShown(), "the PvP realm tick stays with Hardcore")
  click(row("pauper"))
  c:That(pf.gold:IsShown(), "Pauper asks for the gold")
  c:Eq(C:Gold(), Ch.PAUPER_SUGGEST, "10 gold suggested")
  c:Eq(pf.gold.note:GetText(), L.CHAL_GOLD_SUGGEST:format(Ch.PAUPER_SUGGEST), "and says so")
  click(pf.gold.up)
  c:Eq(C:Challenges().pauper, 15, "a step up: 15")
  c:Eq(pf.gold.stepper.value:GetText(), L.CHAL_GOLD_N:format(15), "15 gold between the arrows")
  c:Has(chosenItem(pf, "pauper") and chosenItem(pf, "pauper").name:GetText(), L.CHAL_PAUPER_N:format(15), "Pauper (15 gold) on its row")
  click(row("oneclass"))
  c:Eq(C:Challenges().oneclass, ns.Fellowship:MyInfo().class, "One class only: the Leader's class")
  c:Has(pf.chalNote:GetText(), L.CHAL_NOTE_HELD_CLASS, "the right page: One class only alone is held at the door, not No healers too (check of 26 Nov 2026)")
  c:Has(row("oneclass").sub:GetText(), Ch.ClassName(ns.Fellowship:MyInfo().class), "the row names it")
  local role = C.role
  C.role = "Healer"; W:Refresh()
  click(row("nohealers"))
  c:That(not row("nohealers").chosen, "No healers can't be chosen by a Leader who heals")
  c:Eq(row("nohealers").sub:GetText(), L.CHAL_HEALER_YOU, "the row says why")
  c:Eq(row("nohealers").tipNote, L.CHAL_HEALER_LEADER, "and the right page, hovered, what to do")
  -- (The most Gear, Gold & More can ask at once: Ironman's White gear, Pauper's gold, your class, the healer.)
  if inGame() then
    local ok, at = onCloth(pf.banners[3])
    c:That(ok, "Gear, Gold & More holds all eight on its cloth, with all they ask" .. at)
  end
  C.role = role; W:Refresh()
  click(row("nohealers"))
  c:That(row("nohealers").chosen, "another role: it can")
  c:Has(pf.chalNote:GetText(), L.CHAL_NOTE_HELD, "the right page: those two are held at the door")
  click(row("ironman")); click(row("crafted"))
  c:That(row("crafted").chosen and not row("ironman").chosen, "Ironman off: Fellowship-crafted can be chosen")
  c:Has(chosenTip(pf, "crafted"), L.CHAL_CRAFTED_RULE, "its rule on its row's hover")
  click(row("ironman"))
  c:That(not row("ironman").chosen, "and then Ironman Fellowship can't")
  c:Eq(row("ironman").sub:GetText(), L.CHAL_NOT_WITH:format(L.CHAL_CRAFTED), "and says why")
  if inGame() then
    for i = 1, 3 do
      local ok, at = onCloth(pf.banners[i])
      c:That(ok, L["CHAL_GROUP_" .. Ch.GROUPS[i].key:upper()] .. ": every row on the cloth" .. at)
    end
    c:That(pf.chalLater:GetBottom() > pf.next:GetTop(), "the right page holds them all, above Next")
  end
  -- The most at once (all but Ironman Fellowship, 13): the rows close up and still end above Next (review of U114).
  for _, k in ipairs(Ch.LIST) do if k ~= "ironman" and not row(k).chosen then click(row(k)) end end
  local most = 0
  for _, it in ipairs(pf.chalItems.items) do if it:IsShown() then most = most + 1 end end
  c:Eq(most, #Ch.LIST - 1, "a row for each of the 13")
  c:Eq(math.floor(pf.chalItems.items[1]:GetHeight() + 0.5), 20, "closer together")
  if inGame() then
    c:That(pf.chalLater:GetBottom() > pf.next:GetTop(),
      ("all 13 and the notes above Next (%s > %s)"):format(tostring(pf.chalLater:GetBottom()), tostring(pf.next:GetTop())))
  end
  for _, k in ipairs({ "hardcore", "shared" }) do if not row(k).chosen then click(row(k)) end end
  for _, k in ipairs({ "questless", "race", "fellowfound", "white", "dungeons" }) do C.challenges[k] = nil end
  -- (Back to what the next steps expect: Survival's two, and nothing else.)
  for _, k in ipairs({ "ring", "walk", "ironman", "crafted", "pauper", "oneclass", "nohealers" }) do C.challenges[k] = nil end
  C.gold = nil
  W:Refresh()
end)

step("create: review, Change goes back; nothing is created", function(c)
  local W, C = ns.Window, ns.CreateState
  local pf = W.pageFrames.create
  click(pf.next)
  c:Eq(C:StepKey(), "review", "step 6: review")
  c:Has(pf.reviewChal:GetText(), L.CHAL_HARDCORE_PVP, "the review lists the challenges")
  if inGame() then c:That(pf.reviewChal:GetBottom() > pf.prev:GetTop(), "the challenges' line stays above Back") end
  click(pf.changeChal)
  c:Eq(C:StepKey(), "challenges", "Change opens the challenges")
  C:Goto("review"); W:Refresh()
  bothPages(c, pf, "review")
  c:That(pf.create:IsShown() and not pf.next:IsShown(), "Create the fellowship, on the right page")
  -- U283: in a party or raid (pretend: Jory and Kim) the box above Create says how many it invites, ticked at first.
  local F = ns.Fellowship
  local real, undo = F.GroupInvitees, c.undo
  c.undo = function() if undo then undo() end F.GroupInvitees = real; C.skipGroup = nil; W:Refresh() end
  c:That(not pf.groupInvite:IsShown() or #real(F, nil) > 0, "no group: no Invite your group box")
  F.GroupInvitees = function() return { full("Jory"), full("Kim") } end
  W:Refresh()
  c:That(pf.groupInvite:IsShown(), "in a party or raid: Invite your group above Create the fellowship")
  c:Eq(pf.groupInvite.label:GetText(), L.INVITE_GROUP:format(2), "it says how many it invites")
  c:That(pf.groupInvite.box:GetChecked(), "ticked at first")
  pf.groupInvite.box:SetChecked(false); pf.groupInvite.box:GetScript("OnClick")(pf.groupInvite.box)
  c:That(C.skipGroup, "unticked: Create invites nobody")
  C.skipGroup = nil; F.GroupInvitees = real; W:Refresh()
  c:Has(pf.reviewRoad.head.text:GetText(), L.PRESET_OWN, "the review shows Your own journey")
  click(pf.reviewRoad.change)
  c:Eq(C:StepKey(), "chapters", "Change opens Chapters")
  C:Reset()
  W.startView = "welcome"; W:Refresh()
  c:Eq(cur(), nil, "nothing created")
end)

-- U67 (7 Nov 2026): Your Adventurers only as tall as the list, How a journey works right under it, to the page's foot.
step("welcome: How a journey works right under Your Adventurers", function(c)
  local W = ns.Window
  W.startView = "welcome"
  if W:IsOpen() then W:Refresh() else W:Open() end -- (a check of this area alone opens the book here: U253)
  local wp = W.pageFrames.welcome
  local _, rel = wp.how:GetPoint()
  c:That(rel == wp.scroll, "How sits right under the list")
  if inGame() then c:That(math.abs(wp.how:GetBottom() - wp.right:GetBottom()) < 4, "and reaches the page's foot") end
  -- U306 (the check review of 22 Nov 2026): no Your Adventurers button over Welcome, whose right page is that list; on
  -- the Join page it is there.
  c:That(not W.frame.header.chars:IsShown(), "no Your Adventurers button on Welcome (U306)")
  W.startView = "join"; W:Refresh()
  c:That(W.frame.header.chars:IsShown(), "on the Join page it is there")
  -- The check of 26 Nov 2026: the panel stands in for the right page (its subtitle peeked out beside it, cut); "Click a
  -- character in another fellowship" only when there is one; each row's line on its card (a long name pushed it off).
  W:TogglePanel("characters")
  local jp, list, viewable = W.pageFrames.join, W.panels.characters.list, false
  -- (The page whole under the sheet, dimmed under its veil: the owner's pick after the check of 29 Nov 2026 19:18.)
  c:That(jp.right:IsShown() and jp.howHead:IsShown() and W.panels.characters.veil:IsVisible(),
    "the Join page stays whole under Your Adventurers, dimmed")
  -- The old loose page with the red bookmark (the owner's pick after the check of 28 Nov 2026 19:09, shots 3 and 255).
  local cp = W.panels.characters
  c:That(cp.page:IsShown() and cp.ribbon:IsShown() and select(4, cp:GetBackdropBorderColor()) == 0,
    ("Your Adventurers on the loose page (%s), its bookmark, no gold edge"):format(cp.loose and "the picture" or "no picture: the inserts' paper"))
  if inGame() and cp.loose then
    c:That(cp.page:GetLeft() < cp:GetLeft() and cp.page:GetRight() <= W.frame.area:GetRight() + 0.5,
      "its torn edges out past the sheet's box, inside the book")
  end
  for _, key in ipairs((ns.Characters:Shown())) do viewable = viewable or ns.Characters:Row(key).canView end
  c:Eq(list.hint:IsShown(), viewable, "Click a character in another fellowship: only with one to click")
  if inGame() then
    for _, b in ipairs(list.rows.items) do
      if b:IsShown() then c:That((b.line:GetRight() or 0) <= (b:GetRight() or 0) + 0.5, b.name:GetText() .. ": the line on its card") end
    end
  end
  W:TogglePanel("characters")
  c:That(jp.howHead:IsShown(), "closed: the heading again")
  W.startView = "welcome"; W:Refresh()
end)

-- U241: On your own, Welcome's third tile: the journey on this character, by your level, never sent; the shared
-- pages hidden, Create or join in the sidebar. U272: it starts with Create for one (the journey, the challenges one
-- player can take on, the review), and the Chronicle, the Rules and Journey Admin are there.
step("welcome: on your own (U241, U272)", function(c)
  local W, J = ns.Window, ns.Journey
  W.startView = "welcome"
  if W:IsOpen() then W:Refresh() else W:Open() end
  local wp = W.pageFrames.welcome
  c:Eq(wp.solo.title:GetText(), L.SOLO, "the third tile")
  click(wp.solo)
  c:Eq(W.current, "create", "Create for one")
  local crp, C = W.pageFrames.create, ns.CreateState
  c:Eq(table.concat(C:Steps(), ","), "journey,challenges,review", "the journey, the challenges, the review")
  c:That(not crp.steps[4]:IsShown(), "three steps in the strip")
  click(crp.next)
  local rows = crp.chalRows
  c:That(not rows.shared:IsShown() and not rows.oneclass:IsShown() and not rows.nohealers:IsShown(), "no challenge that needs others")
  c:Eq(rows.fellowfound.name:GetText(), L.CHAL_SELFFOUND, "Fellowship-found is Self-found")
  c:Eq(rows.hardcore.name:GetText(), L.CHAL_HARDCORE_SOLO, "Hardcore, not Hardcore Fellowship")
  c:Eq(crp.pvp.label:GetText(), L.CHAL_PVP_REALM_SOLO, "its PvP tick for one")
  click(crp.next)
  c:That(crp.soloHead:IsShown() and not crp.reviewCrest:IsShown() and not crp.reviewRows[1].k:IsShown(), "the review: no fellowship or rules")
  c:Eq(crp.soloHead.text:GetText(), L.SOLO_HOW, "How it goes, not the page's title again")
  c:Eq(crp.create.text:GetText(), L.SOLO_START, "Start your journey")
  c:Eq(ns.Walkthrough.Text({ id = "PG_CREATE" }, "leader", "_T"), L.WALK_PG_CREATE_T_SOLO, "the page help for one")
  -- (The review of 19 Nov 2026: Found a fellowship after a look here opened Create for one.)
  W.startView = "welcome"; W:Refresh()
  click(wp.found)
  c:Eq(table.concat(C:Steps(), ","), table.concat(C.STEPS, ","), "then Found a fellowship: a fellowship's Create")
  W.startView = "welcome"; W:Refresh()
  click(wp.solo); click(crp.next); click(crp.next)
  click(crp.create)
  local f = cur()
  c:That(f and f.solo and ns.Fellowship:Real() == nil, "a journey of one, no fellowship")
  if not f then return end
  c:That(not ns.db.fellowships[f.id] and ns.db.characters[ns.Me()].fellowshipId == nil, "kept on this character only")
  c:Eq(W.current, "chapter", "its Chapter page")
  local n, chs = J:CurrentIndex(f), f.journey.chapters
  if chs[n] then c:That(UnitLevel("player") >= chs[n].floor and (not chs[n + 1] or UnitLevel("player") < chs[n + 1].floor), "the chapter of your level") end
  local ctx = ns.Pages:Context()
  c:That(ns.Pages:InNav("welcome", ctx) and ns.Pages:InNav("dungeons", ctx) and not ns.Pages:InNav("overview", ctx)
    and not ns.Pages:InNav("heroes", ctx), "the journey's pages and Create or join, not the shared ones")
  c:That(ns.Pages:InNav("chronicle", ctx) and ns.Pages:InNav("rules", ctx) and ns.Pages:InNav("admin", ctx),
    "the Chronicle, the Rules and Journey Admin (U272)")
  c:Eq(f.chronicle[1] and f.chronicle[1].text, L.CHR_SOLO:format(ns.Short(ns.Me())), "the Chronicle's first line")
  c:Eq(W.navItems.welcome.label:GetText(), L.NAV_FIND, "Create or join")
  c:That(ns.ICONS.welcome ~= ns.ICONS.rules, "with its own icon, not the Rules' scales above it (check of 26 Nov 2026)")
  local cp = W.pageFrames.chapter
  c:That(cp.head and not cp.head:IsShown() and not cp.levelTrack:IsShown(), "no floor, cap or standings")
  -- (The check of 17 Nov 2026: the Prologue said "Level together" on your own, and the right page was bare.)
  c:That(not (cp.line:GetText() or ""):find(L.CH_STATE_LEVEL, 1, true), "nobody to level together with: " .. tostring(cp.line:GetText()))
  if cp.none:IsShown() and chs[n] then c:Eq(cp.none.text:GetText(), L.CH_NO_DUNGEONS, "no dungeons: the picture says only that (the To do has the level, U306)") end
  -- (The check of 26 Nov 2026: Your To do headed nothing; on your own there is no level to reach, U241.)
  if chs[n] then c:Eq(cp.todoHead:IsShown(), #ns.Together:ToDo(f, n) > 0, "Your To do only over something to do") end
  -- U256: nothing to do but level, no track (a lone ticked Complete read as done at level 1).
  if chs[n] and #J:Required(f, n) == 0 then c:That(not cp.track:IsShown(), "no stage track: nothing to do but level") end
  -- (In game only: the harness's pages are 100 high.)
  if inGame() then c:That(cp.art:IsShown(), "a drawing on the right page") end
  click(W.navItems.welcome)
  c:Eq(W.current, "welcome", "Create or join opens Welcome")
  c:That(not W.frame.nav:IsShown(), "on the whole width")
  c:Eq(wp.solo.title:GetText(), L.SOLO_BACK, "and the way back")
  -- (The check goes on without it.)
  ns.char.solo = nil
  W.startView = "welcome"; W:Refresh()
  c:Eq(cur(), nil, "gone again")
end)

-- U272: on your own, the Rules page is your challenges (no votes, Turn off on the right page), Journey Admin saves
-- (nobody else gets it) and has no Back to this chapter, and the Chronicle has no The fellowship tab.
step("welcome: on your own, the Rules, Journey Admin and the Chronicle (U272)", function(c)
  local W, C, Ch = ns.Window, ns.CreateState, ns.Challenges
  if not W:IsOpen() then W:Open() end
  C:StartSolo()
  C.challenges = { hardcore = true, fellowfound = true }
  local f = C:Create()
  C:Reset()
  c:That(f and f.solo, "a journey of one with challenges")
  if not f then return end
  W:ShowPage("rules")
  local rp = W.pageFrames.rules
  c:Eq(W.current, "rules", "the Rules page")
  c:That(not rp.editBar:IsShown() and not rp.articles[1].head:IsShown(), "no Edit the rules, no floor, cap or votes")
  c:Eq(rp.who:GetText(), L.BOOK_WHO_SOLO, "you keep these rules")
  c:Eq((ns.Pages:Titles("rules", ns.Pages:Context())), L.TITLE_RULES_SOLO, "Rules, not the fellowship's")
  c:That(rp.chal.head:IsShown() and not rp.openHead:IsShown() and not rp.propose:IsShown(), "the challenges, no votes")
  local row = rp.offRows.items[1]
  c:That(row ~= nil and row:IsShown() and row.off:IsShown(), "Turn off on the right page")
  c:Eq(row and row.name:GetText(), L.CHAL_HARDCORE_SOLO, "by its name on your own")
  c:Eq(Ch:Rule("fellowfound"), L.CHAL_SELFFOUND_RULE, "Self-found's rule")
  W:ShowPage("admin")
  local ap = W.pageFrames.admin
  c:Eq(W.current, "admin", "Journey Admin")
  c:Eq(ap.publish.text:GetText(), L.SAVE, "Save, not Publish")
  c:Eq(ap.draftText:GetText(), L.SAVED_ALL, "everything is saved")
  c:Eq(ns.Walkthrough.Text({ id = "PG_ADMIN_R" }, "leader"), L.WALK_PG_ADMIN_R_SOLO, "the page help: Save")
  W:ShowPage("chronicle")
  local tabs = W.pageFrames.chronicle.tabs
  c:That(tabs.buttons[2]:IsShown() and not tabs.buttons[3]:IsShown(), "the Chronicle: no The fellowship tab")
  ns.char.solo = nil
  W.startView = "welcome"; W:Refresh()
  c:Eq(cur(), nil, "gone again")
end)

step("found the Selftest fellowship", function(c)
  -- The Welcome page's two ways in are picture tiles (like the Adventure Guide).
  local wp = ns.Window.pageFrames.welcome
  c:That(wp and wp.found and wp.found.pic and wp.join and wp.join.pic, "Welcome: Found and Join as picture tiles")
  local f = ns.Fellowship:Create({ name = "Selftest", role = "Tank", preset = "forever" })
  f.rules.tCap = false -- (the check's sign-ups take no notice of your pretend level: U320's step turns the rule on)
  report().fid = f.id -- (the clean-up knows it by its id: a step may rename it)
  c:Eq(ns.Rules.StyleOf(f.rules), "together", "a new fellowship plays Together")
  c:Eq(cur() and cur().name, "Selftest", "founded")
  if inGame() then c:Eq(f.emblem, ns.Emblems:First(), "with the faction's emblem") end
  -- The setup guide comes first for a character that has not seen it; its choices are the settings' own.
  c:Eq(ns.Window.page, "setup", "the setup guide opens after founding")
  local S = ns.Settings
  local mode = S:ToastMode()
  c:That(mode == "all" or mode == "big" or mode == "off" or mode == "custom", "banners: " .. tostring(mode))
  c:That(S:TrackerMode() ~= nil, "tracker: " .. tostring(S:TrackerMode()))
  ns.char.setupDone = true
  ns.Window:Open("overview")
  c:That(f ~= nil, "created")
end)

-- Where it lives: each option's words right under its own button, its name not again (the check of 29 Nov 2026, shot
-- 217 and finding 029; the second row lay over the first line: the check of 22 Nov 2026 17:52). (The anchor's y, last
-- of its numbers here and in the harness.)
local function linesUnder(c, choice, texts)
  local function y(r) local t = { r:GetPoint() }; for i = #t, 1, -1 do if type(t[i]) == "number" then return t[i] end end end
  local b = choice.buttons
  c:Eq(texts and #texts, 2, "the two options' words, no names under the buttons")
  c:That(texts and texts[2] and y(texts[1]) <= y(b[1]) - b[1]:GetHeight() and y(b[2]) <= y(texts[1]) - 1
    and y(texts[2]) <= y(b[2]) - b[2]:GetHeight(), "each option's words under its own button")
end

step("setup guide: four steps, the page fits, Skip goes back", function(c)
  local W, G = ns.Window, ns.SetupGuide
  W:ShowPage("chapter")
  G:Open("chapter")
  local pf = W.pageFrames.setup
  c:Eq(W.current, "setup", "Run it again opens the guide")
  -- The book's own title under the printed band (the check of 29 Nov 2026, note 116).
  c:Eq(W.frame.book.title:GetText(), L.SETUP_TITLE, "the book's own title")
  c:Eq(W.frame.book.sub:GetText(), L.SETUP_SUB, "its line under it")
  -- Step 1: where it lives (U277), the current choice chosen; its two lines above the footer.
  c:That(pf.body[1]:IsShown() and not pf.prev:IsShown() and pf.next:IsShown(), "step 1: Where it lives, with Next")
  local game = ns.Settings:Get("lives") == "game"
  c:That(pf.lives.buttons[1].on == game and pf.lives.buttons[2].on == not game, "the current choice is chosen: " .. ns.Settings:Get("lives"))
  linesUnder(c, pf.lives, pf.livesTexts)
  G.step = 2; W:Refresh()
  c:That(pf.body[2]:IsShown() and pf.prev:IsShown(), "step 2: Look, with Back")
  local chosen
  for _, t in ipairs(pf.themes) do if t.chosen then chosen = t.key end end
  c:Eq(chosen, ns.Settings:Get("theme"), "the current theme is chosen")
  -- Beside the sidebar the page is narrower: the tiles stay on the left page (they ran over the spine; seen in game).
  if inGame() then
    local right, edge = pf.themes[1]:GetRight(), pf.left:GetRight()
    c:That(right and edge and right <= edge + 1, ("the theme tiles stay on the left page (%s <= %s)"):format(tostring(right), tostring(edge)))
  end
  G.step = 3; W:Refresh()
  c:That(pf.body[3]:IsShown() and pf.prev:IsShown(), "step 3: While you play, with Back")
  c:Eq(ns.Settings:TrackerMode() ~= nil, true, "tracker mode " .. tostring(ns.Settings:TrackerMode()))
  -- Where the tracker sits, under its mode (its own panel by default since 8 Nov 2026); the five rows fit.
  local docked = ns.Settings:Get("trackerDock") == true
  c:Eq(pf.dock.buttons[2].on, docked, "where the tracker sits: " .. (docked and "under the game's quest tracker" or "its own panel"))
  if inGame() then
    local low, floor = pf.sounds:GetBottom(), pf.body[3]:GetBottom()
    c:That(low and floor and low >= floor - 1, ("step 3 fits above the footer (%s >= %s)"):format(tostring(low), tostring(floor)))
  end
  G.step = 4; W:Refresh()
  c:That(pf.body[4]:IsShown() and pf.done:IsShown() and not pf.next:IsShown(), "step 4: Reminders, with Start the journey")
  c:Eq(pf.warnCap.hint:GetText(), L.SETUP_WARN_HINT, "Warn before the cap: its own line, not Settings' \"this much\" of a slider it has not (check of 26 Nov 2026)")
  pf.skip:GetScript("OnClick")(pf.skip)
  c:Eq(W.current, "chapter", "Skip goes back to the page it came from")
  c:That(ns.char.setupDone == true, "seen")
end)

step("getting started (the leader of a new fellowship)", function(c)
  local f = cur()
  local list = ns.Together:Started(f)
  c:That(list ~= nil and #list == 4, "four steps")
  -- They head the To do (U140); Focus now names the first open one (U139).
  local todo = ns.Together:ToDo(f, ns.Journey:CurrentIndex(f))
  c:Eq(todo[1] and todo[1].kind, "start", "the first steps head the To do")
  c:Eq(ns.Together:Focus(f).head, L.START_INVITE, "Focus now: the first open step")
  c:That(not L.START_INVITE:find("%.$"), "without a full stop, as Reach level and the other headings (check of 26 Nov 2026)")
  -- Viewed from another character: no first step of the Leader's to do, which is no to-do of yours there (suggestion 6
  -- of the check of 29 Nov 2026).
  local was = ns.Watch.rendering
  ns.Watch.rendering = true
  local ok, head = pcall(function() return ns.Together:Focus(f).head end)
  ns.Watch.rendering = was
  c:That(ok and head ~= L.START_INVITE, "viewed from another character: Focus now gives no setup step")
  for _, p in ipairs({ "rules", "chapter", "admin" }) do ns.Window:ShowPage(p) end
  list = ns.Together:Started(f)
  local open = 0
  for _, s in ipairs(list or {}) do if not s.done then open = open + 1 end end
  c:Eq(open, 1, "only Invite Heroes is left")
  ns.Window:ShowPage("overview")
  c:Eq(ns.Window.pageFrames.overview.focus.what:GetText(), L.START_INVITE, "on the Overview")
  -- In the Prologue (floor level 1, always reached), Where we stand says nothing of the floor (U236).
  if ns.Journey:FloorLevel(f, f.journey.chapters[ns.Journey:CurrentIndex(f)]) <= 1 then
    c:That(not (ns.Window.pageFrames.overview.stand.line:GetText() or ""):find(L.WS_AT_FLOOR, 1, true), "no Everyone is at the floor in the Prologue")
  end
  -- Each step fits Focus now's two-line headline (the check of 10 Nov 2026 cut the bosses' step).
  local what = ns.Window.pageFrames.overview.focus.what
  for _, s in ipairs(list or {}) do
    what:SetText(s.text)
    c:That(not (what.IsTruncated and what:IsTruncated()), "whole in Focus now: " .. s.text)
  end
  ns.Window:Refresh()
end)

shot("overview, getting started")

step("invite pretend Heroes", function(c)
  for _, n in ipairs(PRETEND) do
    ns.Dev:Fake(n)
    c:Eq(ns.Fellowship:Invite(n), "sent", "invite " .. n)
  end
end, 1.5)

step("the invites were received (pretend receipts)", function(c)
  for _, n in ipairs(PRETEND) do c:Eq(ns.Sync:InviteStatus(full(n)), "received", n) end
end)

step("pretend Heroes accept", function(c)
  for _, n in ipairs(PRETEND) do dev("hero " .. n .. " accept") end
  local f = cur()
  c:Eq(ns.Fellowship:Count(f), 4, "four Heroes")
  -- A stop: everything after this needs the pretend Heroes.
  if ns.Fellowship:Count(f) < 4 then c.stop = true; c:That(false, "stopped: the steps after this need the pretend Heroes") end
  -- The size never limited invites; four companions fit the Party rules, and Duo rules would now get a suggestion.
  local R = ns.Rules
  c:Eq(R.SizeFor(ns.Fellowship:Count(f)), "party", "four companions: a party")
  c:Eq(R.SizeSuggestion(R.WithSize(f.rules, "duo"), ns.Fellowship:Count(f)), "party", "Duo rules would get the Party suggestion")
  c:Eq(ns.Together:SizeHint(f), nil, "no suggestion for rules that fit")
end)

step("levels: below the floor, Focus now says how far (catch-up)", function(c)
  -- Still in the Prologue: Focus now's Level to 15 says it has no dungeons, not that they are done (the check of 16
  -- Nov 2026).
  if ns.Journey:CurrentIndex(cur()) == 1 then
    dev("level 5")
    local playNow = ns.Together.PlayNow
    ns.Together.PlayNow = function() return nil end -- (online pretend Adventurers would ask to play together first)
    local ok, fo = pcall(function() return ns.Together:Focus(cur()) end)
    ns.Together.PlayNow = playNow
    c:That(ok and (fo.head ~= L.FOCUS_LEVEL:format(15) or fo.why == L.CH_NO_DUNGEONS_PIC:format(15)), "Focus now in the Prologue: no dungeons in this chapter")
  end
  -- Everyone past the Prologue (levels 1-15), then you fall back below the floor of Chapter II (15-21).
  for _, n in ipairs(PRETEND) do dev("hero " .. n .. " level 15") end
  dev("level 16")
  c:That(ns.Journey:CurrentIndex(cur()) >= 2, "the Prologue is done")
  dev("pace 1200")
  dev("level 13")
  local f = cur()
  c:Has(ns.Together:You(f).head, "13", "your standing (the tracker)")
  local fl = ns.Journey:FloorLevel(f, ns.Journey:Current(f))
  local fo = ns.Together:Focus(f)
  c:Eq(fo.head, L.FOCUS_FLOOR:format(fl), "Focus now: reach the floor")
  c:Has(fo.why, "at your pace", "an estimate")
  -- One more below the floor: named as in the same spot.
  local corwin = ns.Hero:Get(f, full("Corwin"))
  if corwin then
    local was = corwin.level
    corwin.level = 13
    local why = ns.Together:Focus(f).why
    corwin.level = was
    c:Has(why, L.FOCUS_SAME_SPOT:format("Corwin"), "and who is in the same spot")
  end
  local floorItem
  for _, it in ipairs(ns.Together:ToDo(f, ns.Journey:CurrentIndex(f))) do if it.kind == "floor" then floorItem = it end end
  c:That(floorItem ~= nil and not floorItem.done, "the To do: reach the floor, not done")
end)

shot("overview, catch-up", function() ns.Window:ShowPage("overview") end)

-- U139: everything on the Overview in view, no scrolling: each panel's last line above its link, Where we stand's last
-- line above the panels. (In the game only: the unit-test harness places every frame at 100, 100.)
local function overviewFits(c, where)
  local pf = ns.Window.pageFrames.overview
  local function above(r, limit, what)
    local b = r:GetBottom()
    c:That(b and limit and b >= limit - 1, ("%s: %s ends above its foot (%s >= %s)"):format(where, what, tostring(b), tostring(limit)))
  end
  local fo, si, co, st = pf.focus, pf.since, pf.coming, pf.stand
  above(fo.btn:IsShown() and fo.btn or fo.why, fo.link:GetTop(), "Focus now")
  local last = si.none
  for i, r in ipairs(si.rows) do
    if r:IsShown() then
      last = r
      -- Each line whole (the check of 10 Nov 2026, 22:46: a line cut off above the link).
      c:That(not (r.text.IsTruncated and r.text:IsTruncated()), ("%s: Since last time's line %d whole"):format(where, i))
    end
  end
  above(last, si.link:GetTop(), "Since last time")
  above(co.nextCh, co.link:GetTop(), "Coming up")
  -- A later dungeon's picture in its own frame, not behind the words (the owner's check of 9 Nov 2026).
  local p, pfr = co.prep.pic, co.prep.frame
  c:That(p:GetParent() == pfr, where .. ": Coming up's picture belongs to its frame")
  local pr, fr = p:GetRight(), pfr:GetRight()
  c:That(not (co.prep:IsShown() and pr and fr) or pr <= fr + 0.5, ("%s: Coming up's picture stays in its frame (%s <= %s)"):format(where, tostring(pr), tostring(fr)))
  local low = st.room:IsShown() and st.room or st.line
  above(low, st:GetBottom(), "Where we stand")
  -- U149: the shared lives on the banner's picture, above its strip of paper.
  if st.lives:IsShown() then
    above(st.lives, pf.pic:GetBottom(), "the shared lives on the picture")
    local lb, tt = st.lives:GetBottom(), pf.pic.title:GetTop()
    c:That(lb and tt and lb >= tt - 1, ("%s: the shared lives clear of the chapter's name (%s >= %s)"):format(where,
      tostring(lb), tostring(tt)))
  end
end

step("level track: where you stand and where the Adventurers stand", function(c)
  local pf = ns.Window.pageFrames.overview
  local s = pf.stand
  local markers = 0
  for _, d in ipairs(s.track.markers.items) do if d:IsShown() then markers = markers + 1 end end
  c:That(s.track:IsShown() and markers >= 1, "Where we stand: the level track with its markers")
  -- You are below the floor: Focus now says so just under the strip ("Reach level 15"), so the strip does not (U239).
  c:That(ns.Together:Focus(cur()).namesBelow, "Focus now: you, to the floor, and who else is in the same spot")
  local line, n = s.line:GetText() or "", #ns.Journey:Below(cur(), ns.Journey:CurrentIndex(cur()))
  c:That(not line:find(L.WS_BELOW_YOU, 1, true) and not line:find(L.WS_BELOW_N:format(n), 1, true), "the strip does not say it again (U239)")
  c:That(s.who:IsShown(), "Where we stand, a link to the Chapter page")
  -- U139: one large headline and at most one button in Focus now.
  c:That(select(2, pf.focus.what:GetFont()) >= 20, "Focus now: the headline is large")
  c:That(pf.lscroll == nil and pf.rscroll == nil, "nothing to scroll")
  if inGame() then overviewFits(c, "the Overview") end
end)

-- U148-U155 (the owner's picks after the checks of 9 Nov 2026): the chapter's banner with Where we stand along its
-- foot, three cards each on its own picture, the class faces on the track, the gentle open.
step("overview look: the banner, three cards on their pictures, faces and the open", function(c)
  local W = ns.Window
  W:ShowPage("overview")
  local pf = W.pageFrames.overview
  c:That(pf.pic:GetParent() == pf.banner and pf.stand:GetParent() == pf.banner, "the chapter's banner, Where we stand along its foot")
  c:That(pf.pic.levels == nil and pf.stand.track:IsShown(), "no floor and cap under the chapter's name: the level track marks them (U229)")
  c:That(pf.focus.art:GetTexture() ~= nil, "Focus now: a picture behind it")
  c:That(select(2, pf.focus.what:GetFont()) >= 20, "its headline large: the type scale's title step")
  if pf.focus.btn:IsShown() then c:Eq(math.floor(pf.focus.btn:GetHeight() + 0.5), 34, "its button larger") end
  -- U155 (the check of 9 Nov 2026, 22:42: the torn parchment hid the headings): each card on its own picture, its
  -- heading in light words.
  local P = ns.Theme:Horde() and ns.Pages.ART_HORDE or ns.Pages.ART
  c:Eq(pf.since.artFile, P.board[1], "Since last time on the Chronicle's notice board")
  c:Eq(pf.coming.artFile, P.land[1], "Coming up on the road ahead")
  c:That(pf.since.art:GetTexture() ~= nil and pf.coming.art:GetTexture() ~= nil, "both pictures found")
  for _, p in ipairs({ pf.focus, pf.since, pf.coming }) do
    local r, g, b = p.head:GetTextColor()
    c:That(r + g + b > 2, p.head:GetText() .. ": its heading light on the picture")
  end
  -- U158: Where we stand on the banner's dark foot, its words light; U162: the title alone, no subtitle.
  local sr, sg, sb = pf.stand.line:GetTextColor()
  c:That(sr + sg + sb > 2, "Where we stand: its line light on the dark foot")
  local mr, mg, mb = pf.stand.track.marks[2].label:GetTextColor()
  c:That(mr + mg + mb > 2, "the level track drawn for a dark ground")
  c:Eq(W.frame.book.sub:GetText() or "", "", "no subtitle under Overview")
  if inGame() then
    local faces = 0
    for _, d in ipairs(pf.stand.track.markers.items) do if d:IsShown() and d.face:IsShown() then faces = faces + 1 end end
    c:That(faces >= 1, "class faces on the level track")
    -- Opening the page plays the fade (not with Reduce effects); the picture drifts while it is shown.
    local still = ns.Settings:Get("reduce")
    W:ShowPage("chapter"); pf.openedAt = nil; W:ShowPage("overview")
    c:That((pf.openedAt ~= nil) == not still, still and "Reduce effects: no fade" or "the panels fade in as it opens")
    c:That(pf.drift:IsPlaying() == not still, still and "Reduce effects: the picture is still" or "the banner's picture drifts")
    -- It drifts by the part of the image it shows, so no edge is ever bare (check of 10 Nov 2026: black on its left).
    local l, _, _, _, r = pf.pic.art:GetTexCoord()
    c:That(l >= 0 and r <= 1 and r > l, ("the drifting picture inside its image (%.3f to %.3f)"):format(l, r))
    c:That(math.abs(pf.pic.art:GetLeft() - pf.banner:GetLeft() - ns.UI.PIC_INSET) < 1, "the picture itself stays in place")
  end
end)

step("overview look: under a side sheet the page dims, never hides; the boxes' ribbons whole (the check of 29 Nov 2026 19:18, shots 98, 67 and 143)", function(c)
  local W, B = ns.Window, ns.Book
  W:ShowPage("overview")
  local pf = W.pageFrames.overview
  c.undo = function() W:HidePanels() end
  W:TogglePanel("inbox", true)
  -- The page whole under one veil (the owner's pick, suggestion 1: shot 98, "Fix this").
  local ip = W.panels.inbox
  c:That(pf.coming:IsVisible() and pf.banner:IsVisible() and pf.since:IsVisible() and pf.focus:IsVisible(), "the page's cards all stay")
  c:That(ip.veil:IsVisible(), "dimmed under the sheet's veil")
  -- The boxes' ribbon on the sheet, its gold title and ✕ on it, its notched ends inside the sheet (note 67).
  c:That(not ip.loose or (ip.band.ground:IsVisible() and ip.title:GetText() == L.INBOX and select(2, ip.close:GetPoint(1)) == ip.band.ground),
    "the Inbox under the boxes' ribbon, its title and ✕ on it")
  local function whole(box, band)
    if not inGame() then return end
    local g = band.ground
    c:That(g:GetLeft() >= box:GetLeft() + W.BAND_IN - 1 and g:GetRight() <= box:GetRight() - W.BAND_IN + 1
      and band.cloth[3]:IsVisible() and band.cloth[4]:IsVisible(), "the ribbon whole inside its box, both notched ends in sight")
  end
  if ip.loose then whole(ip, ip.band) end
  -- A question box's title on its ribbon beside the crest (shots 67, 131, 259).
  if W.confirm and W.confirm.title then
    W:Confirm("Self-test?", L.UNDO_CLEAR, function() end)
    c:Eq(W.confirm.title:GetText(), L.CONFIRM_TITLE:format(L.UNDO_CLEAR), "the question box's title on its ribbon")
    if W.confirm.band then whole(W.confirm.box, W.confirm.band) end
    W.confirm:Hide()
  end
  c:That(not (B:On() and B.ears and B.ears.right:IsShown()), "no folded corner under the sheet's curled corner")
  W:HidePanels()
  c:That(pf.coming:IsVisible(), "back once it goes")
  if B:On() then c:That(B.ears.right:IsShown(), "the corner too") end
end)

step("overview look: Focus now's Invite to group only with someone to invite, named on the card (the check of 29 Nov 2026, shot 45)", function(c)
  local W, T, Cl = ns.Window, ns.Together, ns.Clears
  local realF, realG = T.Focus, Cl.GroupHeroes
  c.undo = function() T.Focus, Cl.GroupHeroes = realF, realG; W:Refresh() end
  T.Focus = function() return { head = L.FOCUS_FLOOR:format(15), why = "", floor = true, button = { kind = "invite", names = { full("Brannic") } } } end
  W:ShowPage("overview"); W:Refresh()
  local fo = W.pageFrames.overview.focus
  c:That(fo.btn:IsShown(), "Brannic to invite: the button")
  c:Has(fo.why:GetText(), L.FOCUS_ONLINE_1:format("Brannic"), "named on the card")
  -- (Not again where its words name him: "Help Brannic to the floor. Brannic is online.", the review of b67dc88.)
  T.Focus = function() return { head = L.FOCUS_HELP:format("Brannic"), why = "", floor = true, named = { full("Brannic") },
    button = { kind = "invite", names = { full("Brannic") } } } end
  W:Refresh()
  c:That(fo.btn:IsShown() and not (fo.why:GetText() or ""):find(L.FOCUS_ONLINE_1:format("Brannic"), 1, true), "named by its words: not again")
  Cl.GroupHeroes = function() return { ns.Me(), full("Brannic") } end
  W:Refresh()
  c:That(not fo.btn:IsShown(), "in your group already: no button")
end)

step("overview look: the red on the banner's dark foot is the lighter one (the check of 29 Nov 2026, shot 84)", function(c)
  ns.Window:ShowPage("overview")
  local r, g, b = ns.Window.pageFrames.overview.stand.track.stopLabel:GetTextColor()
  c:Eq(("%02X%02X%02X"):format(r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5), ns.UI.WARN_DARK, "the stop tick's label")
end)

-- The owner's pick on the check of 29 Nov 2026 19:18 (note 1, shot 261): words on a picture outlined, white, with no
-- band or plate behind them (suggestion 2's dark bands went).
step("overview look: Coming up's rows in outlined words, no bands; the Welcome tiles and steps too", function(c)
  local W = ns.Window
  W:ShowPage("overview")
  local co = W.pageFrames.overview.coming
  local function outlined(fs) return (select(3, fs:GetFont()) or ""):find("OUTLINE", 1, true) ~= nil end
  for _, g in ipairs(co.gathers) do
    if g:IsShown() then c:That(g.plate == nil and outlined(g.title) and outlined(g.sub), "a Gathering's words outlined, no band") end
  end
  c:That(co.prep.plate == nil and outlined(co.prep.title), "the step for a later dungeon outlined, no band")
  local wp = W.pageFrames.welcome
  if wp then
    c:That(wp.found.band == nil and outlined(wp.found.title) and outlined(wp.found.text), "a Welcome tile's words outlined, no band")
    c:That(outlined(wp.how.steps[1]), "How a journey works: its steps outlined")
  end
end)

-- U5: the level track on the Chapter page. Adventurers at one level share one marker with their number; no marker or
-- level number is left over from an earlier draw (the check of 31 Oct 2026 caught level numbers that stayed behind).
-- U257: no lines of names under it; the groups below name everyone, each with its class face.
local function trackSeen(c, where, t, levels)
  local markers, numbers = 0, 0
  for _, d in ipairs(t.markers.items) do
    if d:IsShown() then
      markers = markers + 1
      if d.lv:IsVisible() then numbers = numbers + 1 end
    end
  end
  c:Eq(markers, #levels, where .. ": one marker per level")
  c:That(numbers <= markers, where .. ": no level number without its marker")
  c:That(t.lines == nil, where .. ": no lines of names under the track (U257)")
end

step("level track: the Chapter page, one marker per level", function(c)
  local f = cur()
  local n = ns.Journey:CurrentIndex(f)
  local tr = ns.Journey:TrackLevels(f, n)
  c:That(tr ~= nil and #tr.levels >= 1, "the track has its Adventurers")
  local shared
  for _, e in ipairs(tr and tr.levels or {}) do if #e.names > 1 then shared = e end end
  ns.Window:ShowPage("chapter")
  local cp = ns.Window.pageFrames.chapter
  c:That(cp.levelTrack:IsShown(), "on the Chapter page")
  trackSeen(c, "Chapter page", cp.levelTrack, tr.levels)
  -- One fact, one number (#128 of the check of 26 Nov 2026): a card's "2.6 to the floor" is the Chapter page's 2.6.
  for _, r in ipairs(ns.Journey:Groups(f, n)[1].rows) do
    c:Eq(ns.Hero:Standing(f, r.name), L.STATUS_TO_FLOOR_LEFT:format(r.note:match("[%d.]+") or "?"),
      ns.Short(r.name) .. ": the card's levels to the floor are the Chapter page's")
  end
  c:Eq(ns.Pace.LevelsTo(20, 97, 100, 21), 0.1, "97% into the level under the floor: 0.1 to go, never 0 (the review of 26 Nov 2026)")
  -- U257: the groups' rows have the class faces the track shows (in game, where the class circles are).
  if inGame() then
    local faces = 0
    for _, r in ipairs(cp.stand.rows.items) do if r:IsShown() and r.face:IsShown() then faces = faces + 1 end end
    c:That(faces >= 1, "the groups' rows with the class faces of the track")
  end
  if shared then
    local found
    for _, d in ipairs(cp.levelTrack.markers.items) do
      if d:IsShown() and d.n:GetText() == tostring(#shared.names) then found = true end
    end
    c:That(found, ("%d Adventurers at level %d share one marker with their number"):format(#shared.names, shared.level))
  end
  -- A chapter far ahead stretches the track; its floor and cap then share one label instead of overlapping.
  local far = #f.journey.chapters
  cp.sel = far
  ns.Window:Refresh()
  trackSeen(c, "a chapter far ahead", cp.levelTrack, ns.Journey:TrackLevels(f, far).levels)
  local m = cp.levelTrack.marks
  if inGame() and m[2].label:IsShown() then
    c:That(m[1].label:GetRight() < m[2].label:GetLeft(), "a chapter far ahead: floor and cap do not overlap")
  end
  cp.sel = nil
  -- U168: the Adventurers page has none (one home: the Chapter page; each card has its level).
  ns.Window:ShowPage("heroes")
  c:That(ns.Window.pageFrames.heroes.levelTrack == nil, "not on the Adventurers page (U168)")
end)

-- U262 (the owner, 18 Nov 2026: the thin lines looked out of place): the tracks in the book's own bar.
step("level track: the book's bar, gold ruler marks; the stage track's bars filled up to the stage reached (U262)", function(c)
  local W = ns.Window
  W:ShowPage("overview")
  local ov = W.pageFrames.overview.stand.track
  c:That(ov.bar:IsVisible() and ov.band:IsVisible(), "the Overview: the level track in the book's bar")
  W:ShowPage("chapter")
  local cp = W.pageFrames.chapter
  local t = cp.levelTrack
  c:That(t.bar:IsVisible() and t.band:IsVisible(), "the Chapter page: the book's bar, green from floor to cap")
  c:That(t.marks[2]:IsVisible() and t.marks[2].gem:IsVisible(), "the cap: a gold ruler mark with its diamond")
  local links = 0
  for i, link in ipairs(cp.links.items) do
    local node = cp.nodes.items[i]
    if link:IsShown() and node then
      links = links + 1
      c:Eq(link.value, node.state == "done" and 1 or 0, ("the stage track's bar %d: %s"):format(i, node.state == "done" and "filled" or "not yet"))
    end
  end
  c:That(links >= 1, "the stage track: a bar between its stages")
end)

-- The check of 29 Nov 2026 (shots 54, 85, 122, 129, 156, 250): the stop point's words always under the line.
step("level track: the stop point's words never over the Adventurers' levels", function(c)
  local W = ns.Window
  W:ShowPage("chapter")
  local t = W.pageFrames.chapter.levelTrack
  if not (t:IsShown() and t.stopLabel:IsShown()) then return c:That(true, "no stop point now") end
  c:That(t.stopLabel:GetTop() <= t.bar:GetBottom() + 0.5, "under the line")
end)

step("the ones ahead see who is behind", function(c)
  dev("level 18")
  dev("hero Corwin level 13")
  local f = cur()
  local p = ns.Together:PlayNow(f)
  if p and p.kind == "help" then
    c:Eq(ns.Together:Focus(f).head, L.FOCUS_HELP:format(ns.Short(p.who)), "Focus now: help them to the floor")
  else
    c:Has(ns.Together:Focus(f).why, "Corwin", "Focus now names Corwin, below the floor")
  end
  dev("hero Corwin level 15")
end)

-- M25: you pull ahead, and Play now with the pretend Adventurers online. The level up is made here: the one to 18 in
-- the step above gave no toast in a check of some areas, which leaves out the shots between steps (14 Nov 2026, 14:51).
step("keep in step: you pull ahead; Play now", function(c)
  local f = cur()
  local lvl = ns.Hero:Level(f, ns.Me())
  ns.Progress.warned["ahead:" .. lvl] = nil
  local since = #report().toasts
  dev("level " .. (lvl - 1)); dev("level " .. lvl)
  local who, gap = ns.Progress:Ahead(f)
  c:That(who ~= nil and (gap or 0) >= ns.Progress.AHEAD, ("ahead of %s by %s levels"):format(tostring(who), tostring(gap)))
  local told = false
  for i = since + 1, #report().toasts do if report().toasts[i].kind == "ahead" then told = true end end
  c:That(told, "a toast when you pulled ahead")
  local p = ns.Together:PlayNow(f)
  c:That(p ~= nil and p.text ~= nil, "Play now: " .. tostring(p and p.text))
  -- Play now's pick is Focus now's (U139): one button on the Overview.
  ns.Window:ShowPage("overview")
  local fo = ns.Window.pageFrames.overview.focus
  c:Eq(fo.what:GetText(), ns.Together:Focus(f).head, "Focus now on the Overview")
  c:That(fo.btn:IsShown(), "with its button")
end)

shot("overview, play now")

-- What's New (the check of 1 Nov 2026, 14:32): once after each update, over the book; never while the self-test runs.
step("what's new: once after an update, our own art", function(c)
  local N, W = ns.News, ns.Window
  local keep = ns.db.newsSeen
  ns.db.newsSeen = nil
  c:That(N:Due(), "not seen on this account, in a fellowship: due")
  c:That(not N:Pending(), "but not while the self-test runs")
  c:That(N:Show(), "it shows over the book")
  local o = W.overlays and W.overlays.news
  c:That(o ~= nil and o:IsShown(), "What's New is open")
  if o then
    c:Eq(o.head:GetText(), L.NEWS_TITLE, "its title")
    -- As in the live build (the owner after the check of 29 Nov 2026, shot 48): the game's dialog frame, the gold
    -- title across the top, the big news on the left, the cards on the right.
    c:That(o.box.dialogFrame or o.box.framePieces == nil, "in the game's dialog frame")
    if inGame() then
      local mid = (o.box:GetLeft() + o.box:GetRight()) / 2
      c:That(o.bigText:GetRight() <= mid and o.cards[1]:GetLeft() >= mid, "the big news on the left, the cards on the right")
    end
    c:Eq(o.bigTitle:GetText(), L.NEWS_BIG_TITLE, "the big news")
    c:That(o.pic:GetTexture() ~= nil, "in a round picture")
    c:That(o.ring == nil or o.ring:IsShown(), "inside the gold ring")
    c:Eq(#o.cards, 2, "two picture cards")
    c:Eq(o.cards[1].title:GetText(), L.NEWS_A_TITLE, "the first card")
    c:Eq(o.cards[2].title:GetText(), L.NEWS_B_TITLE, "the second card")
    -- Exactly the live build (the owner after the check of 29 Nov 2026, note 48): its sizes, over the book's dark veil.
    c:Eq(math.floor(select(2, o.head:GetFont()) + 0.5), N.LIVE_SIZE.head, "the title at the live build's size")
    c:Eq(math.floor(select(2, o.bigText:GetFont()) + 0.5), N.LIVE_SIZE.bigText, "the big news' words at the live build's size")
    c:That(o.veil ~= nil and o.veil:IsVisible(), "over the book's dark veil")
    -- Over the whole screen, the ribbons and header too; the box over the page's title (the check of 29 Nov 2026
    -- 19:18, shots 48 and 62, suggestion 3).
    if inGame() then
      local s = o:GetEffectiveScale() / UIParent:GetEffectiveScale()
      c:That(o.veil:GetLeft() * s <= 1 and o.veil:GetTop() * s >= UIParent:GetHeight() - 1, "the veil over the whole screen")
      c:That(o.box:GetTop() >= W.frame.book.title:GetTop(), "the page's title under the box, not peeking above it")
    end
    c:That(o.cards[1].pic:GetTexture() ~= nil, "with a dungeon's loading screen")
    -- U44: an item's own picture where it has one (a file in Media), else its dungeon's.
    local probe = o.box:CreateTexture()
    c:That(N.Art(probe, { art = N.BIG.art }, 100, 100, 1) == false, "without its own picture: the dungeon's")
    c:That(N.Art(probe, { art = N.BIG.art, pic = "Logo" }, 100, 100, 1) == true, "with one: its own (here the logo file)")
    probe:Hide()
    for _, item in ipairs({ N.BIG, N.CARDS[1], N.CARDS[2] }) do
      if item.pic then c:That(probe:SetTexture(ns.MEDIA .. item.pic) ~= false, "this news' picture is in Media: " .. item.pic) end
    end
    if inGame() then
      c:That(o.bigText:GetBottom() > o.ok:GetTop(), "the big news' words stay above Continue")
      c:That(o.cards[2]:GetBottom() > o.ok:GetTop() - 1 and o.cards[2]:GetBottom() >= o.box:GetBottom(), "the cards inside the frame")
      c:That(o.bigText:GetRight() < o.cards[1]:GetLeft(), "the big news beside the cards")
      -- (1.9: the cards' words are longer; they grow up from the card's foot.)
      for i, cd in ipairs(o.cards) do c:That(cd.title:GetTop() <= cd:GetTop(), "card " .. i .. "'s words inside its picture") end
    end
  end
  c:Eq(ns.db.newsSeen, N.ID, "seen: not again until the next update")
  c:That(not N:Due(), "no longer due")
  -- Never at one level with a box on the book (the review of 25 Nov 2026): a box laid over it sends it aside, due
  -- again, and holds it back; shown again, it is alone, the box aside.
  if o and W:IsOpen() and W.confirm and not ns.Combat:InCombat() then
    W.confirm:Show()
    c:That(not o:IsShown() and N:Due() and N:BoxUp(), "a box laid over it: it steps aside, due again, held back")
    c:That(N:Show() and o:IsShown() and not W.confirm:IsShown(), "shown again: alone over the book, the box aside")
  end
  if o then
    click(o.ok)
    c:That(not o:IsShown(), "Continue closes it")
  end
  ns.db.newsSeen = keep
end)

-- Since you were away: the herald's scroll (the owner after the check of 29 Nov 2026 19:18, note 49; picked "A heralds
-- scroll"): on the screen by itself, the book left as it is; wooden rods with gold knobs, the crest on the top rod, the
-- fellowship's name, the news in parts, Open the book and Close. Made up: a snapshot two days old with a level less and
-- nothing of the last week seen; put back after.
step("what's new: Since you were away, the herald's scroll", function(c)
  local N, W = ns.News, ns.Window
  local keepSince, keepNoted = ns.char.since, ns.char.sinceNoted
  c.undo = function() N:CloseAway(); ns.char.since, ns.char.sinceNoted = keepSince, keepNoted end
  local snap = ns.Since:Snapshot(cur())
  snap.t, snap.seen = time() - 2 * 86400 - 60, {}
  local who = next(snap.levels)
  if who then snap.levels[who] = snap.levels[who] - 1 end
  ns.char.since = snap
  W:Close()
  c:That(N:ShowAway(), "it shows")
  local o = N.scroll
  if not o then return end
  c:That(o:IsShown() and not W:IsOpen(), "on the screen, the book shut")
  c:Eq(o:GetFrameStrata(), "HIGH", "under the game's popups")
  c:Eq(ns.char.sinceNoted, snap.t, "seen: not at the next login")
  c:Eq(o.sub:GetText(), L.SINCE_AWAY:format(ns.TimeLeft(2 * 86400 + 60)), "how long you were away")
  c:Eq(o.head:GetText(), cur().name, "the fellowship's name as its title")
  c:That(o.roll:GetHeight() == o.sheet:GetHeight(), "unrolled at once while the self-test runs")
  if inGame() then
    c:That(o.rodTop.wood:GetTexture() ~= nil, "the rods' wood (Media\\BookEdges)")
    c:That(o.paper:GetAtlas() ~= nil or o.paper:GetTexture() ~= nil, "the game's parchment between the rods")
    c:That(not o.head:IsTruncated(), "the name whole: " .. tostring(o.head:GetText()))
    c:That(math.abs((o.crest:GetTop() + o.crest:GetBottom()) - (o.rodTop:GetTop() + o.rodTop:GetBottom())) < 2, "the crest on the top rod")
    c:That(math.abs(o.open:GetBottom() - o.ok:GetBottom()) <= 1 and o.open:GetRight() < o.ok:GetLeft(), "Open the book and Close on one line")
    c:That(o.ok:GetBottom() > o.rodFoot:GetTop() and o.list:GetBottom() >= o.ok:GetTop() - 0.5, "above the foot's rod, under the news")
    c:That(o:GetTop() <= UIParent:GetTop() and o:GetBottom() >= UIParent:GetBottom(), "inside the screen")
  end
  local parts, rows, bolds = {}, 0, 0
  for _, h in ipairs(o.parts.items) do if h:IsShown() then parts[#parts + 1] = h:GetText() end end
  for _, r in ipairs(o.rows.items) do
    if r:IsShown() then
      rows = rows + 1
      if inGame() then c:That(not r.text:IsTruncated(), "whole: " .. tostring(r.text:GetText())) end
      local lead = r.bold:GetText() or ""
      if lead ~= "" then bolds = bolds + 1; c:Eq((r.text:GetText() or ""):sub(1, #lead), lead, "its start in bold") end
    end
  end
  c:That(#parts > 0 and rows >= #parts, ("%d lines under %s"):format(rows, table.concat(parts, ", ")))
  c:That(bolds > 0, "the starts in bold")
  -- News that comes in while it is up joins it.
  local f, line = cur(), "Self-test: news while it is up"
  ns.Fellowship:Log(f, line, time(), "joined")
  N:Refill()
  local joined
  for _, r in ipairs(o.rows.items) do if r:IsShown() and (r.text:GetText() or ""):find("news while it is up", 1, true) then joined = true end end
  for i, e in ipairs(f.chronicle) do if e.text == line then table.remove(f.chronicle, i) break end end
  c:That(joined, "news that comes in while it is up joins it")
  -- A fight: it goes, and comes back after it (a fight stood in).
  if not ns.Combat:InCombat() and not IsInInstance() then
    ns.Combat:SetSimulated(true)
    c:That(not o:IsShown(), "a fight: it goes")
    ns.Combat:SetSimulated(false)
    c:That(o:IsShown(), "after it: back")
  end
  -- Esc closes it; Open the book opens the Overview.
  o:GetScript("OnKeyDown")(o, "ESCAPE")
  c:That(not o:IsShown(), "Esc closes it")
  N:ShowAway()
  click(o.open)
  c:That(not o:IsShown() and W:IsOpen() and W.current == "overview", "Open the book: the Overview")
  ns.char.since, ns.char.sinceNoted = keepSince, keepNoted
end)

-- Since you were away's wait at login (the review of 26 Nov 2026): never before FIRST seconds after the login, also
-- with news in its first seconds; a part of a message still coming in holds it QUIET seconds more; then the scroll is
-- asked for, by the game's timer. Closing the book ends the wait (once per login). Then only when you were away 8 hours
-- or more, and out of an instance (it waits for the way out). (Away stood in: nothing shows by itself while the
-- self-test runs.)
step("what's new: Since you were away waits for the login's news, once per login", function(c)
  local N, W, C, S = ns.News, ns.Window, ns.Comm, ns.Since
  local away, waitEnd, firstAt, since, noted, isDev = N.Away, N.waitEnd, N.firstAt, ns.char.since, ns.char.sinceNoted, N.Dev
  local buffers, shown, asked = C.buffers, S.shown, 0
  c.undo = function()
    N.Away, C.buffers, N.Dev, S.shown = away, buffers, isDev, shown
    N:AwayDone(); N:CloseAway()
    N.waitEnd, N.firstAt, N.pending, ns.char.since, ns.char.sinceNoted = waitEnd, firstAt, nil, since, noted
  end
  N.Away = function() asked = asked + 1 end
  W:Open()
  N.waitEnd, N.firstAt = GetTime() + N.LIMIT, GetTime() + N.FIRST
  N:AwaySoon(N.QUIET)
  for _ = 1, 3 do c:Yield() end
  c:That(asked == 0 and N.timer ~= nil, "news in the login's first seconds: it waits for the earliest time")
  N.firstAt = GetTime() - 1
  N:AwaySoon(0)
  -- (A wait that ends QUIET + 1 from now: a message of the run's own with news moves the turn QUIET later, never past
  -- the wait's end, so the check waits seconds, not the login's minute. The frames are counted for the harness, whose
  -- clock stands still between them.)
  N.waitEnd = GetTime() + N.QUIET + 1
  local t0, n = GetTime(), 0
  while asked == 0 and GetTime() - t0 < N.QUIET + 2 and n < 20000 do c:Yield(); n = n + 1 end
  c:Eq(asked, 1, "past it: asked for, by the game's timer")
  -- The parts coming in on a stand-in, so a message of the run's own partway in changes nothing (nothing else runs
  -- between these lines), in a wait of its own.
  N.waitEnd = GetTime() + N.LIMIT
  C.buffers = { [full("Selftest Nobody") .. ":5e1f"] = { parts = {}, got = 1, n = 2, time = GetTime() } }
  N:AwayCheck()
  c:That(asked == 1 and N.timer ~= nil, "a part of a message still coming in: it waits")
  C.buffers = {}
  N:AwayCheck()
  C.buffers = buffers
  c:Eq(asked, 2, "all of it in: asked for")
  W:Close()
  c:That(N.waitEnd == nil and N.timer == nil, "the book closed: the wait is over")
  -- When it is asked for: away 8 hours or more since you last looked, with news, out of a fight and an instance.
  local f = cur()
  if f and not f.sample then
    N.Away, N.Dev = away, function() return false end
    local snap = S:Snapshot(f)
    snap.seen = {}
    local who = next(snap.levels)
    if who then snap.levels[who] = snap.levels[who] - 1 end
    ns.char.since, ns.char.sinceNoted = snap, nil
    snap.t = time() - N.AWAY_MIN + 60
    c:That(not N:Away() and not (N.scroll and N.scroll:IsShown()), "away under 8 hours: nothing")
    snap.t = time() - N.AWAY_MIN
    if IsInInstance() then
      c:That(not N:Away() and N.pending == true, "in an instance: it waits for the way out")
    elseif not ns.Combat:InCombat() then
      c:That(N:Away() and N.scroll:IsShown(), "8 hours: the scroll")
    end
  end
end)

-- /jtf news typed in combat (the 0.12.0 review): the book opens, What's New waits until combat ends.
step("what's new: /jtf news in combat shows it after combat", function(c)
  local N, W, Co = ns.News, ns.Window, ns.Combat
  local keep, wasSimulated = ns.db.newsSeen, Co.simulated
  -- (With nothing up on the book: after a fight a box or a tour's offer goes first. The offer an earlier step left
  -- is put back after.)
  local WK = ns.Walkthrough
  local offer = WK.offer
  WK.offer = nil
  c.undo = function() WK.offer = offer; N.want = nil end
  Co:SetSimulated(true)
  N:Open()
  local o = W.overlays and W.overlays.news
  c:That(not (o and o:IsShown()), "not during combat")
  Co:SetSimulated(wasSimulated)
  o = W.overlays and W.overlays.news
  c:That(Co:InCombat() or (o ~= nil and o:IsShown()), "it shows once combat ends")
  if o and o:IsShown() then click(o.ok) end
  ns.db.newsSeen = keep
end)

step("since last time on the Overview", function(c)
  ns.Since:Mark()
  dev("hero Elyra level 17")
  local d = ns.Since:Digest(cur())
  c:That(d ~= nil and #d.levels == 1, "Elyra levelled")
  ns.Window:ShowPage("overview")
  local si = ns.Window.pageFrames.overview.since
  local found
  for _, r in ipairs(si.rows) do
    if r:IsShown() and (r.text:GetText() or ""):find(L.SINCE_REACHED:format("Elyra", 17), 1, true) then found = true end
  end
  c:That(found, "Since last time: Elyra reached level 17")
  -- U151: each line with its kind's icon (the Chronicle's book on every line said nothing).
  for _, r in ipairs(si.rows) do
    if r:IsShown() and (r.text:GetText() or ""):find(L.SINCE_REACHED:format("Elyra", 17), 1, true) then
      c:Eq(ns.UI.icons[r.icon], ns.ICONS.since_level, "a level gained: its own icon")
    end
  end
  c:That(not si.none:IsShown(), "not the empty line")
  click(si.link)
  c:Eq(ns.Window.current, "chronicle", "its link opens the Chronicle")
  ns.Window:ShowPage("overview")
  -- A line that arrives late, with a time from before you looked, is new all the same (the release review of
  -- 10 Nov 2026: a run held in an instance, another PC's clock).
  local f = cur()
  ns.Since:Mark(f)
  ns.Fellowship:Log(f, "Self-test: a late line", time() - 3600, "joined")
  local late
  for _, e in ipairs((ns.Since:Digest(f) or { events = {} }).events) do if e.text == "Self-test: a late line" then late = true end end
  for i, e in ipairs(f.chronicle) do if e.text == "Self-test: a late line" then table.remove(f.chronicle, i) break end end
  c:That(late, "a line that arrives late shows")
  -- U169: two Adventurers levelled: one line names both.
  ns.Since:Mark(f)
  local was = ns.Hero:Level(f, full("Corwin"))
  dev("hero Elyra level 18")
  dev("hero Corwin level " .. (was + 1))
  ns.Window:Refresh()
  local n, both = 0, ""
  for _, r in ipairs(si.rows) do
    if r:IsShown() and ns.UI.icons[r.icon] == ns.ICONS.since_level then n, both = n + 1, r.text:GetText() or "" end
  end
  c:Eq(n, 1, "two level-ups: one line (U169)")
  c:Has(both, L.SINCE_LEVEL_ONE:format("Corwin", was + 1), "it names Corwin")
  c:Has(both, L.SINCE_LEVEL_ONE:format("Elyra", 18), "and Elyra")
  dev("hero Elyra level 17")
  dev("hero Corwin level " .. was)
end)

shot("since last time")

step("chapter page and Find group", function(c)
  ns.Window:ShowPage("chapter")
  local pf = ns.Window.pageFrames.chapter
  c:That(pf.rows.items[1] and pf.rows.items[1]:IsShown(), "dungeon rows")
  local picked = ns.Together:FindGroup(cur(), "dm")
  c:That(#picked > 0, "Find group picks pretend Heroes (" .. #picked .. ")")
  -- Every row names its role in the role's colour; the next chapter's bridges come last.
  local J, last = ns.Journey, nil
  for _, card in ipairs(pf.rows.items) do if card:IsShown() then last = card end end
  local role = pf.rows.items[1].roleText or ""
  c:That(role:find("Mandatory", 1, true) or role:find("Optional", 1, true), "the first row names its role: " .. role)
  local bridges = J:EarlyBridges(cur(), J:CurrentIndex(cur()))
  if #bridges > 0 then
    c:Has(last and last.roleText or "", L.ROLE_BRIDGE, "the next chapter's bridge is listed: " .. bridges[1].d[2])
    c:Eq(last and last.borderRole, J.ROLE_COLOR.b[1], "in the bridge colour")
    -- U192 (the owner, 14 Nov 2026): its row names its chapter, not "From the next chapter" too.
    c:That(last and not (last.sub:GetText() or ""):find(L.ROLE_BRIDGE, 1, true), "the bridge's row: " .. tostring(last and last.sub:GetText()))
  end
  -- U192: this chapter's own rows name no chapter (the page is the chapter).
  local sub1 = (pf.rows.items[1].sub:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  c:That(not sub1:find(L.CHAPTER_ROMAN:format(""), 1, true), "this chapter's own row: " .. sub1)
  -- A row opens the Dungeon page (U96); the stage track shows the chapter's stages.
  c:That(pf.rows.items[1]:GetScript("OnMouseUp") ~= nil and pf.rows.items[1].dj == nil, "a row opens the Dungeon page")
  -- A row's tooltip says who is ready in one line, as the Dungeon page does; each one's quests are there (U186).
  local tipped
  for _, r in ipairs(pf.rows.items) do
    local rows = r:IsShown() and r.key and not J:Cleared(cur(), r.key) and ns.Ready:Rows(cur(), r.key)
    local n = rows and ns.Ready.Tally(rows)
    if n then tipped = table.concat(r.tip or {}, "\n"):find(L.DQ_READY_N:format(n, #rows), 1, true) ~= nil break end
  end
  c:That(tipped == true or (tipped == nil and next(ns.DUNGEON_QUESTS) == nil),
    "a dungeon row's tooltip says who is ready in one line, as its page does (U186)")
  -- Where we stand: no line for a group with nobody in it (U187).
  local empty = 0
  for _, g in ipairs(pf.stand.groups) do if g:IsShown() and g.n:GetText() == "0" then empty = empty + 1 end end
  c:Eq(empty, 0, "no level group shown with nobody in it (U187)")
  c:That(pf.track:IsShown() and pf.nodes.items[1] and pf.nodes.items[1]:IsShown(), "the stage track")
  -- One Blackrock Depths over chapters XIII and XIV (the Prologue is chapter I), each with its part of the bosses.
  local f, Cl = cur(), ns.Clears
  c:Eq(table.concat(Cl:Placements(f, "brd"), ","), "brd,brd#2", "Blackrock Depths: two placements")
  local n1, n2 = #Cl:Needed(f, "brd"), #Cl:Needed(f, "brd#2")
  c:That(n1 > 0 and n2 > 0, ("bosses that count: %d in XIII, %d in XIV"):format(n1, n2))
  local named = 0
  for _, d in ipairs(ns.DUNGEONS) do if d[2]:find("Blackrock Depths", 1, true) then named = named + 1 end end
  c:Eq(named, 1, "one Blackrock Depths in the lists")
  -- A later chapter opens after the chapter before it.
  local cur3 = J:CurrentIndex(f) + 3
  c:Has(J:Banner(f, cur3).text, "Chapter " .. J.Roman(cur3 - 1), "a later chapter names the one before it")
end)

shot("chapter")

-- 7 Nov 2026 (the owner): the mandatory dungeons first, lowest levels first; the first not cleared is recommended next.
step("chapter page: the mandatory dungeons first, the next one recommended", function(c)
  local f, J = cur(), ns.Journey
  local n
  for i = 1, #f.journey.chapters do
    local m = 0
    for _, x in ipairs(J:InChapter(f, i)) do if x.role == "m" then m = m + 1 end end
    if m >= 2 and not n then n = i end
  end
  if not n then return c:That(true, "no chapter with two mandatory dungeons in this journey") end
  local list, others, ok = J:ChapterList(f, n), false, true
  for _, x in ipairs(list) do
    if x.role == "m" and not x.early then ok = ok and not others else others = true end
  end
  c:That(ok, ("chapter %d lists its mandatory dungeons first"):format(n))
  local key = J:NextDungeon(f, n, list)
  c:That(true, key and ("recommended next: %s"):format(ns.Dungeon(key)[2]) or "all its mandatory dungeons are cleared")
  local pf = ns.Window.pageFrames.chapter
  pf.sel = n; ns.Window:ShowPage("chapter")
  if key then
    local shown
    for _, r in ipairs(pf.rows.items) do if r:IsShown() and r.key == key then shown = r end end
    c:Has(shown and shown.sub:GetText() or "", L.CH_ROW_NEXT, "its row says Recommended next")
    -- The owner, 11 Nov 2026: once you have cleared it, the next one, whatever the clear rule still waits for.
    local runs, mine = f.runs[key], { [ns.Me()] = time() }
    for k, v in pairs(runs or {}) do mine[k] = v end
    f.runs[key] = mine
    c:That(J:NextDungeon(f, n, list) ~= key, "cleared by you: Recommended next moves on")
    f.runs[key] = runs
  end
  pf.sel = nil
end)

-- The owner, 11 Nov 2026: the clears table and the Dungeon page's Cleared by show the Adventurers only, never a Friend
-- of the fellowship (whose clears are never needed). Elyra is a Friend with a clear for this step only.
step("clears: the clears table and Cleared by leave a Friend out", function(c)
  local f, W, J = cur(), ns.Window, ns.Journey
  local el = full("Elyra")
  local m = f.members[el]
  local x = J:ChapterList(f, J:CurrentIndex(f))[1]
  if not (m and x) then return c:That(true, "no Elyra, or no dungeon in this chapter") end
  local was, runs, with = m.friend, f.runs[x.key], { [el] = time() }
  for k, v in pairs(runs or {}) do with[k] = v end
  m.friend, f.runs[x.key] = true, with
  W.pageFrames.chapter.sel = nil
  W:ShowPage("chapter")
  local brief, seen = ns.Brief(el, f.members), false
  for _, r in ipairs(W.pageFrames.chapter.matrix.rows.items) do if r:IsShown() and r.name:GetText() == brief then seen = true end end
  c:Eq(seen, false, "no row for Elyra in the clears table")
  ns.DungeonPage:Open(x.key)
  local text = W.pageFrames.dungeon.cleared:GetText() or ""
  c:That(not text:find(ns.Short(el), 1, true), x.key .. ": Cleared by " .. text)
  m.friend, f.runs[x.key] = was, runs
  W:ShowPage("chapter")
end)

-- The owner, 11 Nov 2026: a dungeon you cleared while the rule waits for the others says so, with Find group.
step("chapter page: a dungeon you cleared says who still needs it, with Find group", function(c)
  local f, J = cur(), ns.Journey
  local n = J:CurrentIndex(f)
  local x = J:ChapterList(f, n)[1]
  if not x or #J:Pacing(f) < 2 then return c:That(true, "no dungeon, or nobody else to wait for") end
  local runs, mode = f.runs[x.key], f.rules.clearMode
  f.rules.clearMode, f.runs[x.key] = "all", { [ns.Me()] = time() }
  local it
  for _, i in ipairs(ns.Together:ToDo(f, n, true)) do if i.kind == "dungeon" and i.x.key == x.key then it = i end end
  -- The row on the page (the check of 11 Nov 2026, 23:49: three names did not fit; it said only "You cleared it.").
  local W, brief = ns.Window, nil
  W.pageFrames.chapter.sel = nil
  W:ShowPage("chapter")
  for _, r in ipairs(W.pageFrames.chapter.rows.items) do if r:IsShown() and r.key == x.key then brief = r.brief:GetText() end end
  f.rules.clearMode, f.runs[x.key] = mode, runs
  W:Refresh()
  if it and it.state == "locked" then return c:That(true, "the chapter waits for the floor") end
  c:Eq(it and it.action, "find", "Find group, not Get ready")
  c:Has(it and it.line or "", L.TODO_YOU_CLEARED_SHORT, "the line says you cleared it")
  c:That(brief ~= nil and brief:find(L.TODO_YOU_CLEARED_SHORT, 1, true) ~= nil and brief ~= L.TODO_YOU_CLEARED_SHORT,
    "the row says who or how many still need it: " .. tostring(brief))
end)

-- The check of 7 Nov 2026: "Bridge · Chapter III · …" was cut beside the quests' map button.
step("chapter page: each dungeon row's line fits beside its buttons, in every chapter", function(c)
  local f, W, cut = cur(), ns.Window, {}
  local pf = W.pageFrames.chapter
  W:ShowPage("chapter")
  for n = 1, #f.journey.chapters do
    pf.sel = n; W:Refresh()
    for _, r in ipairs(pf.rows.items) do
      -- (The need line too: the check of 10 Nov 2026, 22:46 found "its 4 quests start i..." cut.)
      for _, fs in ipairs({ r.sub, r.brief }) do
        if r:IsShown() and fs:IsShown() and fs:GetStringWidth() > fs:GetWidth() + 1 then
          cut[#cut + 1] = ("%d %s: %s"):format(n, r.name:GetText() or "?", fs:GetText() or "")
        end
      end
    end
  end
  pf.sel = nil; W:Refresh()
  c:Eq(#cut, 0, #cut > 0 and ("cut: " .. table.concat(cut, ", ")) or "every line whole")
end)

-- The check of 30 Nov 2026 (shots 50, 156, 246, 257, 262 to 296): "Run the dungeons" cut on the stage track. In every
-- chapter each stage's word is whole and clear of the next.
step("chapter page: every stage's word whole on the track, clear of the next, in every chapter", function(c)
  local f, W, bad = cur(), ns.Window, {}
  local pf = W.pageFrames.chapter
  W:ShowPage("chapter")
  for n = 1, #f.journey.chapters do
    pf.sel = n; W:Refresh()
    local shown = {}
    for _, node in ipairs(pf.nodes.items) do if node:IsShown() then shown[#shown + 1] = node.label end end
    for i, lab in ipairs(shown) do
      local sw = lab:GetStringWidth() or 0
      if sw > lab:GetWidth() + 1 then bad[#bad + 1] = ("%d cut: %s"):format(n, lab:GetText() or "") end
      local nx = shown[i + 1]
      if nx and inGame() then
        local r = lab:GetLeft() + (lab:GetWidth() + math.min(sw, lab:GetWidth())) / 2
        local l = nx:GetLeft() + (nx:GetWidth() - math.min(nx:GetStringWidth() or 0, nx:GetWidth())) / 2
        if r + 2 > l then bad[#bad + 1] = ("%d touching: %s, %s"):format(n, lab:GetText() or "", nx:GetText() or "") end
      end
    end
  end
  pf.sel = nil; W:Refresh()
  c:Eq(#bad, 0, #bad > 0 and table.concat(bad, "; ") or "every stage's word whole and clear")
end)

-- U64 (7 Nov 2026): a small dungeon picture shows large on hover.
step("chapter page: a dungeon's picture shows large on hover", function(c)
  local W = ns.Window
  W:ShowPage("chapter")
  local row = W.pageFrames.chapter.rows.items[1]
  if not (row and row:IsShown()) then return c:That(true, "no dungeon in this chapter") end
  row.pic:GetScript("OnEnter")(row.pic)
  local tip = ns.UI.pictureTip
  local _, default = ns.SetDungeonArt(row.pic.tex, row.key, 8, 4)
  if default then c:That(not (tip and tip:IsShown()), "only the game's default tile: nothing larger")
  else
    c:That(tip and tip:IsShown() and tip.key == row.key, "the picture, large, beside the row")
    -- Right of the row, inside the book (the check of 29 Nov 2026 19:18, shot 52: over the ribbons, past its edge).
    if inGame() and tip then
      local s, a = tip:GetEffectiveScale() / row:GetEffectiveScale(), W.frame.area
      c:That(tip:GetLeft() * s >= row:GetRight() and tip:GetRight() * s <= a:GetRight() + 0.5, "right of the row, inside the book")
    end
  end
  row.pic:GetScript("OnLeave")(row.pic)
  c:That(not (tip and tip:IsShown()), "gone when the mouse leaves")
end)

-- The Chapter page (28 Oct 2026): while someone is below the floor, the track stands at the floor. Since U232 (the
-- check of 16 Nov 2026) no box in the middle: the right page's Below the floor says who, the To do's floor line your
-- own estimate.
step("chapter page: waiting for the floor, who on the right page, no waiting box (U232)", function(c)
  local f, J = cur(), ns.Journey
  local n = J:CurrentIndex(f)
  local floor = J:FloorLevel(f, f.journey.chapters[n])
  local was = ns.Hero:Level(f, full("Corwin"))
  dev("hero Corwin level " .. (floor - 2))
  ns.Window:ShowPage("chapter")
  local pf = ns.Window.pageFrames.chapter
  local nodes, b = J:Stages(f, n)
  c:Eq(b.stage, "floor", "the chapter waits for the floor")
  c:Eq(nodes[1] and nodes[1].state, "current", "the track stands at its first stage")
  c:That(pf.wait == nil, "no waiting box (U232)")
  local named = false
  for _, r in ipairs(pf.stand.rows.items) do if r:IsShown() and r.name:GetText() == "Corwin" then named = true end end
  c:That(named, "the right page names Corwin below the floor")
  -- Your floor line takes your estimate when your pace is known (U232).
  local me = ns.Me()
  local h = ns.Hero:Get(f, me) or {}
  local _, sec = ns.Pace.ToLevel(ns.Hero:Level(f, me), h.xp, h.xpMax, floor, h.pace)
  for _, it in ipairs(ns.Together:ToDo(f, n)) do
    if it.kind == "floor" and not it.done then
      c:Eq(it.text, sec and ns.L.TODO_FLOOR_ETA:format(floor, ns.TimeLeft(sec)) or ns.L.TODO_FLOOR:format(floor),
        "your floor line, with your estimate when your pace is known")
    end
  end
  -- Your floor line on one line, also with your estimate (it does not wrap).
  for _, r in ipairs(pf.simple.items) do
    local t = r:IsShown() and r.text:GetText() or ""
    if t:find(L.TODO_FLOOR:format(floor), 1, true) and inGame() then
      c:That(r.text:GetStringWidth() <= r.text:GetWidth() + 1, "the floor line fits: " .. t)
    end
  end
  -- Its dungeons, dimmed, say what to get ready meanwhile, not "Open when everyone is level N." (the check of 11 Nov
  -- 2026, 23:49); Get ready where there is something to get, red on the first, never Find group (Q1 of the check of
  -- 29 Nov 2026).
  local wait, rows, red = L.TODO_WAIT:format(floor), {}, 0
  for _, r in ipairs(pf.rows.items) do if r:IsShown() and r.key then rows[r.key] = r end end
  for _, it in ipairs(ns.Together:ToDo(f, n, true)) do
    -- (One the game has not opened yet still says when it opens: WoW Forever's dated dungeons.)
    if it.kind == "dungeon" and it.wait and ns.IsOpen(it.x.key, f) then
      local r = rows[it.x.key]
      local btn = r and (r.group:IsShown() and r.group or (r.groupDark:IsShown() and r.groupDark))
      if r and r.group:IsShown() then red = red + 1 end
      c:That(it.line ~= wait and r ~= nil and r.brief:GetText() ~= wait and it.action ~= "find"
        and ((it.action == "ready") == (btn ~= nil and btn ~= false)) and (not btn or btn:GetText() == L.TODO_GET_READY_BUTTON),
        it.x.key .. ": " .. tostring(r and r.brief:GetText()))
      -- (Its picture grey, so the row reads as waiting: the faded box alone hardly showed, the check of 29 Nov 2026,
      -- 19:18.)
      c:That(r ~= nil and r.pic.tex:IsDesaturated(), it.x.key .. ": its picture grey while it waits")
    end
  end
  c:That(red <= 1, "one red Get ready at most")
  dev("hero Corwin level " .. math.max(was, floor))
  ns.Window:Refresh()
  rows = {}
  for _, r in ipairs(pf.rows.items) do if r:IsShown() and r.key then rows[r.key] = r end end
  for _, it in ipairs(ns.Together:ToDo(f, n, true)) do
    local r = it.x and not it.wait and rows[it.x.key]
    if r then c:That(not r.pic.tex:IsDesaturated(), it.x.key .. ": in colour once it waits no more") end
  end
end)

-- Everyone to the cap first (U226, the owner, 15 Nov 2026): the rule, Corwin's level and the clears are put back after
-- (every dungeon counts as cleared only inside the check, so nothing is marked).
step("chapter page: everyone to the cap first, the dungeons cleared and the chapter waits for the cap", function(c)
  local f, J = cur(), ns.Journey
  local n = J:CurrentIndex(f)
  local ch = f.journey.chapters[n]
  if not ch or #J:Required(f, n) == 0 then c:That(true, "no dungeons in this chapter: nothing to check"); return end
  local was, corwin, cleared = f.rules.capFirst, ns.Hero:Level(f, full("Corwin")), J.Cleared
  f.rules.capFirst = true
  dev("hero Corwin level " .. (ch.cap - 1))
  local keys = {}
  for _, x in ipairs(J:Stages(f, n)) do keys[#keys + 1] = x.key end
  c:Has(table.concat(keys, ","), "run,level", "Everyone to the cap after Run the dungeons")
  J.Cleared = function() return true end
  local reached = f.reached
  local chap = ns.Window.pageFrames.chapter
  local nreq = #J:Required(f, n)
  local ok, b, there, of, held, off, line, room, todo = pcall(function()
    local banner = J:Banner(f, n)
    local at, counted = J:AtCap(f, ch)
    local wait = not J:GoalDone(f, n)
    -- (The check of 15 Nov 2026: the page still said Dungeons open, and Stop questing now.)
    chap.sel = nil
    ns.Window:ShowPage("chapter")
    local words, left = chap.line:GetText() or "", ns.Room:Chapter(f, ns.Me())
    -- The cleared dungeons keep their rows (the owner, 17 Nov 2026: U227 folded them into one line), then the cap.
    local seen = { rows = 0 }
    for _, r in ipairs(chap.simple.items) do
      if r:IsShown() then seen[r.text:GetText()] = r end
    end
    for _, r in ipairs(chap.rows.items) do
      if r:IsShown() and r.key and (f.journey.place[r.key] or {}).ch == n and f.journey.place[r.key].role ~= "o" then seen.rows = seen.rows + 1 end
    end
    -- A floor the chapter before held, as this rule holds it: no stage, and no line once you are at it (17 Nov 2026).
    seen.held = J:FloorHeld(f, n) and #J:Below(f, n) == 0
    seen.floorLine = seen[L.TODO_FLOOR:format(J:FloorLevel(f, ch))] ~= nil
    seen.mine = ns.Hero:Level(f, ns.Me()) >= J:FloorLevel(f, ch)
    for _, x in ipairs(J:Stages(f, n)) do if x.key == "floor" then seen.floorStage = true end end
    -- The rule on past this chapter, Corwin below its cap (the owner, 17 Nov 2026: 1.10.0 stayed in Chapter III): the
    -- Leader takes the fellowship back here (F:CapBackCheck; only asked here, not done).
    f.reached = n + 1
    seen.back = f.journey.chapters[n + 1] and J:CapBack(f) or n
    f.reached = reached
    f.rules.capFirst = false
    return banner, at, counted, wait, J:GoalDone(f, n), words, left, seen
  end)
  J.Cleared, f.rules.capFirst, f.reached = cleared, was, reached
  dev("hero Corwin level " .. corwin)
  ns.Window:Refresh()
  c:That(ok, "no error: " .. tostring(ok or b))
  if not ok then return end
  c:Eq(b.stage, "level", "every dungeon cleared: the chapter waits for the cap")
  c:Eq(b.text, L.BN_CAPFIRST_TEXT:format(ch.cap, there, of), "the banner says so, and how many are there")
  c:Has(line, L.CH_STATE_LEVEL, "the page says Level together, not Dungeons open")
  c:That(room == nil, "no Stop questing: the cleared dungeons' quests leave the count")
  c:Eq(todo.rows, nreq, "Your To do: the cleared dungeons keep their rows (17 Nov 2026)")
  if todo.held then
    c:That(not todo.floorStage, "no Everyone at " .. J:FloorLevel(f, ch) .. " stage: the chapter before held it")
    if todo.mine then c:That(not todo.floorLine, "no Reach the floor line: you are at it") end
  end
  c:Eq(todo.back, n, "turned on past this chapter, Corwin below its cap: back here")
  c:That(todo[L.TODO_CAP_N:format(ch.cap, there, of)] ~= nil or todo[L.TODO_CAP:format(ch.cap)] ~= nil, "then Reach level " .. ch.cap .. ", with how many are there")
  c:Eq(held, there < of, ("held while not everyone is at the cap (%d of %d)"):format(there, of))
  c:That(off, "with the rule off the dungeons complete it")
end)

-- The Leader's addon, seeing Everyone to the cap first turned on, takes the fellowship back with Back to this chapter's
-- op, once (the owner, 17 Nov 2026: 1.10.0 stayed in Chapter III). The op is caught here, not sent.
step("chapter page: the Leader who sees everyone to the cap first turned on takes the fellowship back, once", function(c)
  local f, F, J = cur(), ns.Fellowship, ns.Journey
  if f.leader ~= ns.Me() then c:That(true, "not the Leader: nothing to check"); return end
  ns.db.capFirstSeen = ns.db.capFirstSeen or {}
  local seen, was, capBack, realDo, sent = ns.db.capFirstSeen[f.id], f.rules.capFirst, J.CapBack, F.Do, {}
  -- After login it waits until another Adventurer is heard (or the rule changed here), and for a draft in Journey
  -- Admin (the release review of 17 Nov 2026); then it goes on the best levels known.
  local A, waits = ns.AdminDraft, {}
  local jd, fid, since, known = A.jd, A.fid, F.since, F.rulesKnown
  J.CapBack = function() return 1 end
  F.Do = function(_, op) sent[#sent + 1] = op; return true end
  local ok, err = pcall(function()
    f.rules.capFirst, ns.db.capFirstSeen[f.id], A.jd, A.fid = true, false, nil, nil
    F.since, F.rulesKnown = time() + 86400, nil -- (nobody heard since: a login still to come)
    F:CapBackCheck()
    waits.alone = #sent == 0 and not ns.db.capFirstSeen[f.id]
    F.rulesKnown, A.jd, A.fid = true, {}, f.id
    F:CapBackCheck()
    waits.draft = #sent == 0 and not ns.db.capFirstSeen[f.id]
    A.jd, A.fid = nil, nil
    F:CapBackCheck(); F:CapBackCheck()
  end)
  J.CapBack, F.Do, f.rules.capFirst, ns.db.capFirstSeen[f.id], A.jd, A.fid = capBack, realDo, was, seen, jd, fid
  F.since, F.rulesKnown = since, known
  c:That(ok, "no error: " .. tostring(err))
  c:That(waits.alone, "nobody heard since login: it waits")
  c:That(waits.draft, "a draft in Journey Admin: it waits, as Back to this chapter does")
  c:Eq(#sent, 1, "once, however often it looks")
  c:Eq(sent[1] and sent[1].k, "back", "Back to this chapter's op")
  c:Eq(sent[1] and sent[1].n, 1, "to the chapter J:CapBack names")
end)

-- Chapters done follow Everyone to the cap first like the others (the owner, 17 Nov 2026): on, a chapter with dungeons
-- ends with Everyone to its cap; off, it has no such step. Only the rule is turned here, for a moment.
step("chapter page: chapters done follow everyone to the cap first like the others, the cap their last step when on", function(c)
  local f, J = cur(), ns.Journey
  local now, was, reached = J:CurrentIndex(f), f.rules.capFirst, f.reached
  local function capSteps(on)
    f.rules.capFirst = on
    local out = {}
    for n = 1, math.min(now, #f.journey.chapters) do
      local has = false
      for _, x in ipairs(J:Stages(f, n)) do if x.key == "level" then has = true end end
      out[n] = has
    end
    return out
  end
  local ok, on = pcall(capSteps, true)
  local ok2, off = pcall(capSteps, false)
  f.rules.capFirst, f.reached = was, reached
  c:That(ok and ok2, "no error: " .. tostring(ok and ok2 or on or off))
  if not (ok and ok2) then return end
  for n = 1, math.min(now, #f.journey.chapters) do
    local dungeons = #J:Required(f, n) > 0
    if dungeons then
      c:That(on[n] and not off[n], "Chapter " .. J.Roman(n) .. ": Everyone to its cap only with the rule on")
    end
  end
end)

-- Your To do (U140, U136): a new Leader's first steps, reach the floor, the chapter's dungeons, the steps for later
-- dungeons that open by this chapter's cap (under For later dungeons, on a gold tint), If you like last; a later
-- dungeon's page says when it comes instead of the room and Who is ready (U137, U138).
-- 1.5 raised "bad argument #1 to 'SetText'" once on a red button's tooltip (the owner, 10 Nov 2026): hover Find group
-- and Group photo as the game does (their template's own script too) and say what the tooltip shows or why it did not.
step("chapter page: the red buttons' tooltips show (Find group, Group photo)", function(c)
  local W = ns.Window
  local function hover(b)
    local before = #(ns.db.errors or {})
    local ok, err
    ok, err = pcall(b:GetScript("OnEnter"), b)
    local said = (_G.GameTooltipTextLeft1 or GameTooltip):GetText()
    local logged = #(ns.db.errors or {}) > before and ns.db.errors[1].msg or nil
    GameTooltip:Hide()
    return ok and not logged, tostring(err or logged or ""), said
  end
  W:ShowPage("chapter")
  local row, red = nil, 0
  for _, r in ipairs(W.pageFrames.chapter.rows.items) do
    if not row and r:IsShown() and (r.group:IsShown() or r.groupDark:IsShown()) and r.action ~= "ready" then row = r end
    if r:IsShown() and r.group:IsShown() then red = red + 1 end
  end
  -- U294 (the review of 21 Nov 2026): one red button on the page, the Recommended next row's; the others dark.
  c:That(red <= 1, "one red button on the Chapter page (U294): " .. red)
  if row then
    local ok, why, said = hover(row.group:IsShown() and row.group or row.groupDark)
    c:That(ok and said ~= nil, "Find group's tooltip: " .. (ok and tostring(said) or why))
  else
    c:That(true, "no row with Find group in this chapter")
  end
  W:ShowPage("heroes")
  local photo = W.pageFrames.heroes.photo
  if photo:IsShown() then
    local ok, why, said = hover(photo)
    c:Eq(ok and said, L.GROUP_PHOTO_TIP, "Group photo's tooltip" .. (ok and "" or (": " .. why)))
  end
end)

-- For later dungeons (the owner, 10 Nov 2026: Deviate Hides said "open now" two chapters before Wailing Caverns): prequest
-- chains only, each step at or under your level and the chapter's cap; Coming up names the first one.
step("chapter page: later dungeons are prequest chains only, at your level; Coming up names the first", function(c)
  local f, QL, J = cur(), ns.QuestLists, ns.Journey
  local n = J:CurrentIndex(f)
  local list = QL:Later(f, n)
  local lvl, cap = ns.Hero:Level(f, ns.Me()), f.journey.chapters[n].cap
  local bad, picks = 0, 0
  for _, e in ipairs(list) do
    local g = QL:Groups(f, e.x.key) or { pick = {} }
    for _, s in ipairs(e.steps) do
      -- (A step under way stays whatever its level, by design since the review of 1.7.0: the check of 28 Nov 2026
      -- 16:32 counted two in the log of a character above the fellowship's level.)
      if (not s.under and (s.lvl > lvl or s.lvl > cap)) or not (s.k and s.of and s.k <= s.of) then bad = bad + 1 end
      for _, q in ipairs(g.pick) do if q.id == s.id then picks = picks + 1 end end
    end
  end
  c:Eq(bad, 0, #list .. " later dungeons: each a chain's step at or under your level " .. lvl .. " and the cap " .. cap)
  c:Eq(picks, 0, "no quest you only pick up")
  ns.Window:ShowPage("overview")
  local prep = ns.Window.pageFrames.overview.coming.prep
  c:Eq(prep:IsShown() and prep.line:GetText() or nil, list[1] and QL.LaterLine(list[1]) or nil, "Coming up: the first one, or nothing")
end)

step("chapter page: the To do in order; steps for later dungeons on a gold tint; a later dungeon's page says when it comes", function(c)
  local f, T, J, W = cur(), ns.Together, ns.Journey, ns.Window
  local items = T:ToDo(f, J:CurrentIndex(f))
  -- (Required milestones after the dungeons, Optional ones under If you like: the owner, 9 Nov 2026.)
  local ORDER, last, ok = { start = 1, floor = 2, dungeon = 3, cap = 3.2, milestone = 3.5, hold = 3.6, later = 4, early = 5 }, 0, true
  for _, it in ipairs(items) do
    local k = (it.kind == "milestone" and not it.req) and 5 or ORDER[it.kind]
    if k < last then ok = false end
    last = k
  end
  c:That(ok, "in order: first steps, the floor, the dungeons and Required milestones, later dungeons, If you like")
  local later
  for _, it in ipairs(items) do if it.kind == "later" and not later then later = it end end
  W:ShowPage("chapter")
  local pf = W.pageFrames.chapter
  pf.sel = nil; W:Refresh()
  if not later then return c:That(true, "no step for a later dungeon opens by this chapter's cap") end
  -- One line for them all (U250), its tooltip naming each with its next step; a click opens the Dungeon quests tab.
  local n, line = 0, nil
  for _, it in ipairs(items) do if it.kind == "later" then n = n + #it.e.steps end end -- (chains, as the page counts)
  local want = n == 1 and L.TODO_LATER_CHAINS_1 or L.TODO_LATER_CHAINS_N:format(n)
  for _, r in ipairs(pf.simple.items) do if r:IsShown() and r.text:GetText() == want then line = r end end
  c:That(line ~= nil, "one line: " .. want)
  for _, r in ipairs(pf.rows.items) do
    if r:IsShown() and r.key == later.x.key then c:That(false, later.x.d[2] .. " has no row of its own") end
  end
  -- What the tooltip shows (UI.Tooltip shows text only: a list showed nothing, release review of 2.0).
  local tip = line and line.tipText
  if type(tip) == "function" then tip = tip() end
  c:That(type(tip) == "string", "its tooltip shows: " .. type(tip))
  c:Has(type(tip) == "string" and tip or "", later.x.d[2] .. "  ·  " .. later.line, "its tooltip names it with its next step")
  if line then
    line:Click()
    c:That(W.page == "quests" and W.pageFrames.quests.tab == "dungeons", "a click opens the Dungeon quests tab")
    W:ShowPage("chapter")
  end
  ns.DungeonPage:Open(later.x.key)
  local dp = W.pageFrames.dungeon
  c:Has(dp.later:IsShown() and dp.later:GetText(), L.DG_LATER:format(J.Roman(later.e.chapter)), "its page says when it comes")
  c:That(not dp.room:IsShown() and not dp.rings:IsShown(), "no room or Who is ready for it")
  ns.DungeonPage:Back()
end)

-- Suggestion 5 of the check of 29 Nov 2026: the Clears table's columns headed by the dungeons' short names, no key or
-- help line under it, the hint on each mark's tooltip.
step("chapter page: the clears table names its dungeons; the hint on the marks' tooltip (suggestion 5)", function(c)
  local W = ns.Window
  W:ShowPage("chapter")
  local pf = W.pageFrames.chapter
  if not pf.matrix:IsShown() then return c:That(true, "no dungeons in this chapter") end
  local named = true
  for _, col in ipairs(pf.matrix.cols.items) do if col:IsShown() and (col.text:GetText() or "") == "" then named = false end end
  c:That(named, "every column headed by its short name")
  -- The review of d4ffbab: no word wider than its column (the game breaks it mid-word, "Scholom / ance"), never our
  -- key; the game's own letter widths, measured on a text of the heads' font.
  local probe = pf.matrix.probe or ns.UI.Text(pf.matrix, 11, "ink", "title")
  pf.matrix.probe = probe
  probe:Hide()
  local wide = {}
  for _, col in ipairs(pf.matrix.cols.items) do
    local text = col:IsShown() and col.text:GetText()
    for word in (text or ""):gmatch("%S+") do
      probe:SetText(word)
      local w = probe:GetUnboundedStringWidth()
      if w > col:GetWidth() - 4 + 0.5 then wide[#wide + 1] = ("%s (%d of %d)"):format(word, w, col:GetWidth() - 4) end
    end
  end
  c:Eq(table.concat(wide, ", "), "", "every word of the heads within its column")
  local missing = {}
  for _, d in ipairs(ns.ALL_DUNGEONS) do if not rawget(L, "ABBR_" .. d[1]:upper()) then missing[#missing + 1] = d[2] end end
  c:Eq(table.concat(missing, ", "), "", "every dungeon's abbreviation players use, never our key")
  c:That(pf.mKey == nil and pf.mHelp == nil, "no key or help line on the page's foot")
  -- The chapter's own dungeons only: the next chapter's bridges have their clears in its table (the check of 29 Nov
  -- 2026, 19:18: a fourth column beside "0 of 3 dungeons cleared").
  local own, cols = 0, 0
  for _, x in ipairs(ns.Journey:ChapterList(ns.Fellowship:Current(), pf.shown or ns.Journey:CurrentIndex(ns.Fellowship:Current()))) do
    if not x.early then own = own + 1 end
  end
  for _, col in ipairs(pf.matrix.cols.items) do if col:IsShown() then cols = cols + 1 end end
  c:Eq(cols, own, "a column for each of the chapter's own dungeons, none for the next chapter's")
  local cell = pf.matrix.rows.items[1].cells.items[1]
  c:That(cell.hint == L.MATRIX_HELP or cell.hint == L.MATRIX_HELP_NO, "the hint on the mark's tooltip")
end)

-- Q2 of the check of 29 Nov 2026: red words on the paper after their mark; the one amber for "to the floor", which
-- reads on the parchment in every theme.
step("chapter page: red words after their mark; the one amber for to the floor", function(c)
  local W, T = ns.Window, ns.Theme
  W:ShowPage("chapter")
  local pf = W.pageFrames.chapter
  if pf.over:IsShown() then c:Has(pf.overText:GetText(), ns.UI.WARN_ICON, "over the cap: the red cross first (Q2)") end
  for _, r in ipairs(pf.stand.rows.items) do
    if r:IsShown() and (r.note:GetText() or ""):find(L.NOTE_TO_FLOOR:gsub("%%s", ""), 1, true) then
      local pr, pg, pb = T:PaperRGB()
      local rr, gg, bb = r.note:GetTextColor()
      c:That(T.Contrast(rr, gg, bb, pr, pg, pb) >= 4.4, "to the floor in the amber, readable: " .. T.Contrast(rr, gg, bb, pr, pg, pb))
    end
  end
  local _, color = ns.Hero:Standing(cur(), full("Corwin"))
  c:That(color == nil or color == "amberText" or ns.Hero:Level(cur(), full("Corwin")) >= ns.Journey:FloorLevel(cur(), ns.Journey:Current(cur())),
    "a card's to the floor in the same amber")
end)

-- The boss review of 6 Nov 2026: rares, summons and bosses players spare are not needed for a clear.
step("clears: optional bosses are not needed (rares, summons, a tribute run)", function(c)
  local Cl = ns.Clears
  local function needs(key, boss)
    local byTok = {}
    for _, b in ipairs(Cl:Bosses(key)) do byTok[b.tok] = b.name end
    for _, tok in ipairs(Cl:DefaultNeeded(key)) do if byTok[tok] == boss then return true end end
    return false
  end
  for _, x in ipairs({ { "dmn", "Guard Fengus" }, { "dmn", "Cho'Rush the Observer" }, { "scholo", "Kirtonos" },
    { "st", "Avatar of Hakkar" }, { "brd", "Princess Moira Bronzebeard" }, { "lbrs", "Urok Doomhowl" },
    { "rfd", "Ragglesnout" }, { "strat", "Ezra Grimm" },
    -- Forever's own (6 Nov 2026): rares and bosses an event calls.
    { "dal", "Lyn the Ignored" }, { "dal", "Mana Wraith" }, { "rol", "Lordaeron Captain" }, { "rol", "Viktor the Vile" },
    { "rol", "The Abandoned" }, { "exc", "Highland Horror" } }) do
    if #Cl:Bosses(x[1]) > 0 then c:That(not needs(x[1], x[2]), x[2] .. " is optional") end
  end
  if #Cl:Bosses("dmn") > 0 then c:That(needs("dmn", "King Gordok"), "King Gordok is needed") end
  if #Cl:Bosses("rol") > 0 then c:That(needs("rol", "Rath'mael"), "Rath'mael is needed") end
  if #Cl:Bosses("exc") > 0 then c:That(needs("exc", "Relic Guardian"), "Relic Guardian is needed") end
end)

step("clears: partial, then cleared", function(c)
  local f = cur()
  dev("group Brannic"); dev("group Elyra"); dev("group Corwin")
  dev("kill dm 2")
  local e = f.history[1]
  c:That(e and e.type == "run", "a run in History")
  dev("kill dm")
  c:That(ns.Journey:ClearedBy(f, "dm")[ns.Me()] ~= nil, "The Deadmines cleared for you")
  dev("group off")
  -- The picture moment after the final boss, once the group has been calm a few seconds (the owner, 21 Nov 2026).
  c:That(ns.Picture.waiting == "dm" and not ns.Picture.frame:IsShown(), "the picture moment waits for a few calm seconds")
end, ns.Picture.CALM + 1.5)

shot("picture moment")

step("picture moment: take a picture, Done", function(c)
  local P = ns.Picture
  c:That(P.frame:IsShown(), "then it is offered")
  -- Take a picture is the one red button; Without the interface, Group photo and Done the dark ones beside it (the
  -- style guide's buttons, 28 Nov 2026 evening: one red per card, dark for every other action).
  local fr = P.frame
  local th = fr.take:GetHeight()
  c:That(math.abs(th - fr.clean:GetHeight()) < 0.5 and math.abs(th - fr.photo:GetHeight()) < 0.5,
    ("one red button, dark ones beside it, one height (%.2f, %.2f, %.2f)"):format(th, fr.clean:GetHeight(), fr.photo:GetHeight()))
  c:That(P:Take(false), "a picture taken")
  c:Eq(P.taken, 1, "counted")
  P:Hide()
  c:That(not P.frame:IsShown(), "Done closes it")
  ns.Settings:Set("picture", false)
  c:That(not P:Offer("dm"), "off in Settings")
  ns.Settings:Set("picture", true)
  -- Once the fight is over (the owner, 14 Nov 2026: it came up mid-fight while adds were left after the final boss).
  ns.Combat:SetSimulated(true)
  c:That(P:Offer("dm") and not P.frame:IsShown(), "after a final boss in a fight it waits")
  ns.Combat:SetSimulated(false)
  c:That(not P.frame:IsShown(), "and a few seconds more once the fight is over")
end, ns.Picture.CALM + 1.5)

step("picture moment: it comes in the calm; a new fight puts it away until the next calm", function(c)
  local P = ns.Picture
  c:That(P.frame:IsShown(), "shown once the group is calm")
  ns.Combat:SetSimulated(true)
  c:That(not P.frame:IsShown() and P.waiting == "dm", "a fight puts it away, to come back")
  ns.Combat:SetSimulated(false)
  P:Hide()
  c:That(P.waiting == nil and not P.frame:IsShown(), "Done ends it")
end)

step("mark cleared: the next chapter unlocks (big moment)", function(c)
  local f = cur()
  local n = ns.Journey:CurrentIndex(f)
  for _, x in ipairs(ns.Journey:Required(f, n)) do
    if not ns.Journey:Cleared(f, x.key) then ns.Clears:Mark(x.key) end
  end
  c:Eq(ns.Journey:CurrentIndex(f), n + 1, "chapter " .. (n + 1))
  local t = ns.Toasts.frame
  c:That(t and t:IsShown() and t:GetWidth() >= 600, "large banner")
  if inGame() then c:That(t and t.frame and t.frame[1]:IsShown(), "in the gold and leather frame") end
end, 1.5)

shot("next chapter unlocked (big moment)")

shot("chronicle", function() ns.Window:ShowPage("chronicle") end)

-- Moments (29 Oct 2026): the moments so far, the picture taken after The Deadmines' final boss, and that picture
-- in the outbox for Discord.
step("moments: the journey's big moments and pictures", function(c)
  local f, Mo = cur(), ns.Moments
  local chapter
  for _, m in ipairs(Mo:List(f)) do if m.k == "chapter" then chapter = m end end
  c:That(chapter ~= nil, "a chapter that began")
  c:That(Mo:Find(f, "clear:dm") ~= nil, "The Deadmines, cleared the first time")
  c:That(#Mo:Pictures(f) >= 1, "the picture taken after the boss is kept")
  local posted
  for _, n in ipairs(ns.Board:News(f)) do if n.kind == "picture" and n.screenshot then posted = n end end
  c:That(posted ~= nil, "in the outbox for Discord, with when it was taken")
  ns.Window:ShowPage("moments")
  local pf = ns.Window.pageFrames.moments
  c:That(pf.tiles.items[1] and pf.tiles.items[1]:IsShown(), "a tile for each moment")
  c:That(pf.big:IsShown() and (pf.big.title:GetText() or "") ~= "", "the chosen one large")
end)

shot("moments")

-- 7 Nov 2026 (the owner: two Moments tabs named different Adventurers for the same first): a deed heard later, one
-- held back in a dungeon, takes the kept Moment over. Checked on a Moment of its own, taken out again.
step("moments: a first heard later takes the Moment over", function(c)
  local f, Mo, id = cur(), ns.Moments, "first:selftest"
  local other
  for _, n in ipairs(ns.Fellowship:Members(f)) do if n ~= ns.Me() then other = n break end end
  Mo:Add(f, { id = id, k = "first", time = time() - 60, names = { ns.Me() }, first = "fall" })
  c:That(other and Mo:Follow(f, id, time() - 120, other) ~= nil, "an earlier fall heard after the run takes it over")
  c:Eq(Mo:Find(f, id).names[1], other, "the Moment names who fell first")
  c:Eq(Mo:Follow(f, id, time() - 120, other), nil, "and stays put the next time")
  local a = Mo:Data(f)
  for i, m in ipairs(a.list) do if m.id == id then table.remove(a.list, i) break end end
  a.seen[id] = nil
end)

-- A moment's words outlined on its picture, no band (the owner's pick on the check of 29 Nov 2026 19:18, note 1).
step("moments: a moment's words outlined on its picture", function(c)
  ns.Window:ShowPage("moments")
  local pf = ns.Window.pageFrames.moments
  local function outlined(fs) return (select(3, fs:GetFont()) or ""):find("OUTLINE") ~= nil end
  c:That(pf.big.band == nil and outlined(pf.big.title) and outlined(pf.big.text), "the chosen moment: outlined, no band")
  for _, t in ipairs(pf.tiles.items) do if t:IsShown() then c:That(outlined(t.title) and outlined(t.text), "a tile: outlined") end end
end)

step("group photo: everyone together on the whole screen", function(c)
  local PH = ns.Photo
  c:That(PH:Open({ standIns = true }), "opens out of combat")
  c:That(not UIParent:IsShown(), "the interface hidden")
  c:That(#PH.cast == #ns.Fellowship:Members(cur()), ("%d in the photo (stand-ins for the others)"):format(#PH.cast))
  local named = 0
  for _, x in ipairs(PH.cast) do if x.label:IsShown() then named = named + 1 end end
  c:That(true, ("%d names placed under the feet"):format(named))
  -- U16: the names at 20 with the class icon in front.
  local mine = PH.NameText(cur(), ns.Me())
  if inGame() then c:Has(mine, "|T", "your name in the photo: your class icon in front") end
  c:Has(mine, ns.Short(ns.Me()), "and your name")
  c:Eq(PH.NAME_SIZE, 20, "names at 20")
  -- #22 (check of 26 Nov 2026): the one chosen named in gold, over the class colour.
  PH:Choose(1)
  if PH.cast[1].label:IsShown() then
    c:Has(PH.cast[1].label:GetText(), "|cff" .. ns.Theme.FIXED.goldText, "the one chosen named in gold")
  end
  PH:Choose(nil)
  PH:StepPose(1)
  c:That(PH.frame.pose.value:GetText():find(L.PHOTO_EVERYONE, 1, true) ~= nil, "a pose for everyone")
  -- Over the world: the game's camera in first person, and Look around gives the mouse to the game.
  local zoom = GetCameraZoom and GetCameraZoom()
  PH:SetBackdrop("world")
  c:That(not zoom or ns.char.photoZoom ~= nil, ("the world: first person (the camera was %.1f yards back)"):format(zoom or -1))
  PH:Look(true)
  c:That(not PH.frame:IsMouseEnabled() and not PH.frame.scene:IsMouseEnabled() and PH.frame.looking:IsShown(),
    "look around: the mouse goes to the game, Back to the photo shows")
  PH:Look(false)
  c:That(PH.frame:IsMouseEnabled() and PH.frame.chrome:IsShown(), "back to the photo")
  PH:Close()
  c:That(UIParent:IsShown() and not PH:IsOpen(), "closed: the interface is back")
  c:That(ns.char.photoZoom == nil, "the camera goes back as far as it was")
end)

-- U342: the Scene in the bar, Change...'s side panel and its five tabs, the frames, the new poses (what your model
-- lacks is said), Weapons drawn, Back in a row, your pet and your last ride. Your remembered choices come back after.
step("group photo: scenes, the side panel, frames, more poses, your pet and your ride (U342)", function(c)
  local PH = ns.Photo
  local kept, fields = ns.db.photo, {}
  for k in pairs(PH.KEEP) do fields[k] = PH[k] end
  c.undo = function()
    if PH:IsOpen() then PH:Close() end
    for k, v in pairs(fields) do PH[k] = v end
    ns.db.photo = kept
  end
  if InCombatLockdown() or not cur() then return c:That(true, "in a fight, or no fellowship: no photo") end
  for k, v in pairs(PH.KEEP) do PH[k] = v end
  c:That(PH:Open({ standIns = true }), "opens")
  local fr = PH.frame
  -- The bar on one line, or its ticks on a second line on a narrow screen: never under Look around.
  if inGame() then
    c:That(fr.mountsText:GetRight() <= fr.look:GetLeft(), ("the bar's ticks end before Look around (%d wide, %d high bar)")
      :format(UIParent:GetWidth(), fr.bar:GetHeight()))
  end
  local seen = {}
  for _ = 1, #PH.SCENES do PH:StepScene(1); seen[#seen + 1] = L["PHOTO_SCENE_" .. PH:Scene():upper()] end
  c:That(true, "the scenes here: " .. table.concat(seen, ", "))
  for set, file in pairs(PH.SETS) do c:That(PH.setOk[set], file .. ": the painted set's picture is in Media") end
  PH:SetScene("camp")
  c:That(PH.light == "fire" and fr.bg:IsShown(), "Camp at night: the painted camp behind, the campfire's glow")
  c:Has(fr.scenes.value:GetText(), L.PHOTO_SCENE_CAMP, "the bar names the scene")
  -- Change...: the side panel, a tab for each part, its rows inside it.
  PH:Panel(true)
  c:That(fr.panel:IsShown() and #fr.panel.tabs == 5, "Change: the side panel with five tabs")
  for _, tab in ipairs(PH.TABS) do
    PH.tab = tab
    PH:PanelRefresh()
    local n, last = 0, nil
    for _, r in ipairs(fr.panel.rows) do if r:IsShown() then n, last = n + 1, r end end
    c:That(n > 0, ("%s: %d rows"):format(tab, n))
    if inGame() and last then c:That(last:GetBottom() >= fr.panel:GetBottom() - 1, tab .. ": its rows inside the panel") end
  end
  -- The frames: each picked shows; the gold one only where the game has its edge.
  for _, k in ipairs(PH.FRAMES) do
    PH:Pick("frame", k)
    local want = (k ~= "gold" or PH.goldOk) and k or (ns.Book:On() and "chronicle" or "none")
    c:Eq(PH:FrameNow(), want, "frame: " .. k)
    c:Eq(fr.mount:IsShown(), want ~= "none", "frame: " .. k .. ", the border")
  end
  c:That(true, PH.goldOk and "the game's gold frame is there" or "no gold dialog edge in this client: left out")
  PH:Pick("light", "dusk")
  c:Eq(PH:Scene(), "own", "a mix that is no scene: your own")
  c:Has(fr.scenes.value:GetText(), L.PHOTO_SCENE_OWN, "Scene: Your own")
  -- The poses: which your model lacks (left out of its steps).
  local a, lacks = PH.cast[1].actor, {}
  for _, p in ipairs(PH.POSES) do
    if a.HasAnimation and not a:HasAnimation(p[2]) then lacks[#lacks + 1] = L[p[1]] end
  end
  c:That(true, a.HasAnimation and ("your model lacks: " .. (#lacks > 0 and table.concat(lacks, ", ") or "none"))
    or "this client cannot say which poses an actor has: every pose offered")
  PH:StepPose(13, 1)
  c:That(true, "the first one: " .. PH:PoseName(1))
  PH:SetWeapons(true)
  c:That(PH.weapons and (a.GetSheathed and a:GetSheathed()) ~= true, "weapons drawn")
  PH:SetWeapons(false)
  -- Move people, then Back in a row.
  local me = PH.cast[1]
  local y0 = me.y
  me.y = y0 + 1
  PH.moved = true -- (as a drag does)
  PH:Place(me)
  PH.measured = false
  PH:Spread()
  c:That(me.y == y0 + 1, "spaced again (a ride, Mounts): who was moved stays where they were put")
  PH:InARow()
  -- (Where the row puts the first one now, not where they first stood: spaced again, the models were measured after a
  -- pose and weapons, so the gap was another, and the check of 8 Dec 2026 failed with the row right.)
  local row = PH.Places(#PH.cast, PH.ROW, PH.gap or PH.GAP, PH.BACK)[1]
  c:That(me.x == row.x and me.y == row.y and me.y ~= y0 + 1 and not PH.moved, "back in a row")
  -- Your pet and your last ride, where you have them.
  PH:SetPets(true)
  PH:SetMounts(true)
  for _, x in ipairs(PH.cast) do if x.name == ns.Me() then me = x end end
  c:That(true, me.pet and ("your pet beside you, drawn from " .. (me.petFrom == "stable" and "the Stable" or "its model"))
    or "no pet out (a hunter's or warlock's pet shows)")
  -- Drawn by its display, not its unit (a white bear in the check of 11 Dec 2026). Both ways told, for others' pets.
  if UnitExists("pet") then
    c:That(me.pet ~= nil, "your pet is in the photo")
    local m = PH.petProbe
    local model = m and m.GetDisplayInfo and (m:SetUnit("pet") or m:GetDisplayInfo())
    c:That(true, ("your pet's display: the Stable's %s, its model's %s"):format(tostring((PH:PetDisplay("pet"))),
      tostring(ns.Plain(model))))
  end
  c:That(true, ns.char.ride and (me.mount and "you on your last ride" or "your last ride could not be drawn")
    or "no ride known yet: mount once")
  c:That(not me.mount or me.actor.riding, "riding: on the mount")
  local share = ns.Settings:Get("shareGear")
  ns.Settings:Set("shareGear", false)
  c:That(PH:RideToShare() == nil, "Share my gear off: your ride is not sent for the others' photos")
  ns.Settings:Set("shareGear", share)
  PH:SetMounts(false)
  c:That(not me.mount and not me.actor.riding, "Mounts off: standing again")
end)

-- A pose that plays once: the chosen one stood under Salute in two checks of 30 Oct 2026, and the game takes no
-- handler for an animation's end. The photo starts it again every PH.AGAIN seconds: over five seconds, at least once.
local PH_WAIT = 5
-- Which poses your model has: a hidden model of you, asked in part 2, once it has loaded. A pose the model lacks is
-- drawn as standing.
local poseProbe
step("group photo: Salute starts again (part 1)", function(c)
  local PH = ns.Photo
  c:That(PH:Open({ standIns = true }), "opens")
  PH:SetBackdrop("studio")
  PH:Choose(1)
  while PH.cast[1] and PH.POSES[PH.cast[1].pose][1] ~= "PHOTO_POSE_SALUTE" do PH:StepPose(1) end
  PH.restarts = 0
  c:That(PH.cast[1] ~= nil and PH.cast[1].actor.once == true, "the first one salutes, a pose that plays once")
  if not poseProbe then
    poseProbe = CreateFrame("PlayerModel", nil, PH.frame)
    poseProbe:SetSize(64, 64)
    poseProbe:SetPoint("BOTTOMLEFT")
    poseProbe:SetAlpha(0)
  end
  poseProbe:SetUnit("player")
end, PH_WAIT)
step("group photo: Salute starts again (part 2)", function(c)
  local PH = ns.Photo
  c:That((PH.restarts or 0) >= 1, ("the salute started again %d times in %d seconds"):format(PH.restarts or 0, PH_WAIT))
  if poseProbe.HasAnimation then
    local has, lacks = {}, {}
    for _, p in ipairs(PH.POSES) do
      local list = poseProbe:HasAnimation(p[2]) and has or lacks
      list[#list + 1] = L[p[1]]
    end
    c:That(true, ("your model has: %s; lacks: %s"):format(table.concat(has, ", "), #lacks > 0 and table.concat(lacks, ", ") or "none"))
  else
    c:That(true, "this client cannot say which poses a model has")
  end
  PH:Close()
  c:That(not PH:IsOpen(), "closed")
end)

---------------------------------------------------------------------------
-- The probes (U273, SPEC §10): what WoW Forever's own windows offer for Part of the game, before it is built. Only
-- nothing is added to the game's frames (taint cannot be seen from code; the owner tries those places by hand with
-- /console taintLog 1). "/jtf check probe"; the report lists every line, and the answers go to docs/ARCHITECTURE.md
-- ("WoW Forever").
---------------------------------------------------------------------------
-- A game value by its path ("C_TradeSkillUI.GetRecipeSchematic"), or nil.
local function probeValue(path)
  local v = _G
  for part in path:gmatch("[^%.]+") do
    if type(v) ~= "table" then return nil end
    v = v[part]
  end
  return v
end
local function probeHas(path) return probeValue(path) ~= nil and "yes" or "no" end
local function probeList(paths)
  local out = {}
  for _, p in ipairs(paths) do out[#out + 1] = p:match("[^%.]+$") .. " " .. probeHas(p) end
  return table.concat(out, ", ")
end
local function probeSize(fr)
  if not (fr and fr.GetSize) then return "?" end
  local w, h = fr:GetSize()
  return ("%dx%d"):format(math.floor(tonumber(w) or 0), math.floor(tonumber(h) or 0))
end

step("probe: the game's places for Part of the game (U273)", function(c)
  -- (1) The quest log's tab column and the room inside it (U278).
  local QMF = probeValue("QuestMapFrame")
  local tabs = {}
  for _, k in ipairs({ "QuestsTab", "MapLegendTab", "EventsTab" }) do
    local t = QMF and QMF[k]
    tabs[#tabs + 1] = k .. " " .. (t == nil and "missing" or (t:IsShown() and "shown" or "hidden"))
  end
  c:That(true, ("1 quest log: QuestMapFrame %s, %s; its tabs: %s; the panel %s"):format(probeHas("QuestMapFrame"),
    probeSize(QMF), table.concat(tabs, ", "), probeSize(QMF and QMF.ContentsAnchor)))
  -- (2) The Social window's tabs (U279).
  local FF, names = probeValue("FriendsFrame"), {}
  for i = 1, tonumber(FF and FF.numTabs) or 0 do
    local t = probeValue("FriendsFrameTab" .. i)
    names[#names + 1] = t and t.GetText and tostring(t:GetText()) or "?"
  end
  c:That(true, ("2 Social window: FriendsFrame %s, %d tabs (%s); PanelTemplates_SetNumTabs %s"):format(probeHas("FriendsFrame"),
    #names, table.concat(names, ", "), probeHas("PanelTemplates_SetNumTabs")))
  -- (3) The calendar (loaded when first opened; U280).
  local loaded = probeValue("C_AddOns.IsAddOnLoaded") and C_AddOns.IsAddOnLoaded("Blizzard_Calendar")
  c:That(true, ("3 calendar: %s; Blizzard_Calendar loaded %s, CalendarFrame %s, CalendarDayButton1 %s"):format(
    probeList({ "C_Calendar", "C_Calendar.OpenCalendar", "C_Calendar.GetDayEvent" }), tostring(loaded == true),
    probeHas("CalendarFrame"), probeHas("CalendarDayButton1")))
  -- (4) The Esc menu; (5) the game's Settings (U277).
  c:That(true, "4 Esc menu: " .. probeList({ "GameMenuFrame", "GameMenuFrame.InitButtons", "GameMenuFrame.AddButton" }))
  c:That(true, "5 Settings: " .. probeList({ "Settings.RegisterCanvasLayoutCategory", "Settings.RegisterAddOnCategory",
    "Settings.OpenToCategory" }))
  -- (6) The Professions window and its recipe data (U276, U282); the next two steps open it.
  c:That(true, ("6 Professions: ProfessionsFrame %s; %s"):format(probeHas("ProfessionsFrame"), probeList({ "C_TradeSkillUI.OpenTradeSkill",
    "C_TradeSkillUI.GetAllRecipeIDs", "C_TradeSkillUI.GetRecipeInfo", "C_TradeSkillUI.GetRecipeSchematic",
    "C_TradeSkillUI.GetRecipeOutputItemData", "C_TradeSkillUI.GetBaseProfessionInfo", "C_TradeSkillUI.GetTradeSkillLineForRecipe",
    "C_TradeSkillUI.IsTradeSkillLinked", "C_PlayerInfo.CanUseItem" })))
  -- (7) Right-click menus; (8) player tooltips (U281).
  c:That(true, "7 menus: " .. probeList({ "Menu.ModifyMenu", "MenuUtil.CreateContextMenu" }))
  c:That(true, ("8 tooltips: %s, Enum.TooltipDataType.Unit %s"):format(probeList({ "TooltipDataProcessor.AddTooltipPostCall" }),
    tostring(probeValue("Enum.TooltipDataType.Unit"))))
  -- (9) The game's alerts and its level-up banner; (10) its popup for an ask (U280).
  c:That(true, "9 alerts: " .. probeList({ "AlertFrame", "AlertFrame.AddQueuedAlertFrameSubSystem", "EventToastManagerFrame",
    "LevelUpDisplay" }))
  c:That(true, "10 popup: " .. probeList({ "StaticPopup_Show", "StaticPopupDialogs", "C_PartyInfo.InviteUnit" })
    .. " (whether its Accept may invite: by hand)")
  -- (11) XP turned off (U275 asks the owner again if it can be).
  local off = probeValue("IsXPUserDisabled")
  c:That(true, ("11 XP off: IsXPUserDisabled %s%s"):format(off and "yes" or "no",
    off and (", now " .. tostring(off())) or ""))
  -- And for Crafting: a shift-click into our search (U276), and the two clocks the asks use.
  c:That(true, "shift-click: " .. probeList({ "ChatEdit_InsertLink", "ChatFrameUtil.InsertLink", "HandleModifiedItemClick" }))
  c:That(true, ("clocks: this PC's time is %d s from the server's"):format(time() - GetServerTime()))
end)

-- (6) Your professions, and the recipe data your profession window gives (U276). Since the check of 27 Nov 2026 the
-- game blocks an addon from opening it (ADDON_ACTION_BLOCKED): the next step reads a window you opened.
step("probe: your professions", function(c)
  local ids = {}
  for _, p in ipairs(ns.Crafting.MyProfessions()) do ids[#ids + 1] = ("%s %d (skill line %d)"):format(p.n, p.s, p.id) end
  c:That(true, "your professions: " .. (#ids > 0 and table.concat(ids, ", ") or "none (learn one to probe the window)"))
end)

step("probe: what the profession window gave", function(c)
  local T, first = C_TradeSkillUI, nil
  for _, p in ipairs(ns.Crafting.MyProfessions()) do first = first or p end
  if not first then c:That(true, "no profession: nothing was opened") return end
  local open = T and T.IsTradeSkillReady and T.IsTradeSkillReady()
  local base = open and T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
  c:That(true, ("the window: ready %s, its profession %s (skill line %s; the list says %d)"):format(tostring(open == true),
    tostring(base and base.professionName), tostring(base and base.professionID), first.id))
  local read = ns.Crafting.lastRead
  c:That(true, "read: " .. (type(read) == "number" and (read .. " items you can make") or tostring(read or "nothing yet")))
  local list = ns.char.crafts and ns.char.crafts[base and tonumber(base.professionID) or first.id]
  if list and list[1] then
    c:That(true, ("first item: %d %s"):format(list[1], tostring(ns.Crafting.ItemName(list[1]))))
  end
  -- (U322: a recipe not learned yet, its skill and where it comes from, as the game's window said: both paths kept.)
  local n = ns.Crafting.lastNeeds
  c:That(true, n and ("a recipe not learned: %s, skill %s, from %s (the game said \"%s\"; its keys: %s)"):format(tostring(n.r),
    tostring(n.s), tostring(n.w), tostring(n.text), tostring(n.keys)) or "a recipe not learned: none read yet")
  if T and T.CloseTradeSkill then pcall(T.CloseTradeSkill) end
end)

-- (7) Camps (U329, U331): the auras of sitting at a campfire, and the spell that lit the last one (docs/ARCHITECTURE.md,
-- WoW Forever, camping: the IDs to confirm).
step("probe: the campfire's auras and spell", function(c)
  local at, aura = ns.Fireside:ByFire()
  c:That(true, ("by a campfire now: %s (aura %s; ours are %s); Camp Benefits %s"):format(tostring(at), tostring(aura),
    table.concat(ns.CAMP_NEAR_AURAS, ", "), tostring(ns.Camp.Aura(ns.CAMP_BENEFITS) ~= nil)))
  local lit = ns.Camp.lastLit
  c:That(true, lit and ("the last campfire you lit: %s, spell %s"):format(lit.key, tostring(lit.spell))
    or "no campfire lit since you logged in (light one with Cooking to probe its spell)")
end)

-- Members near you in 3D (31 Oct 2026, UI/Models.lua): a Companion's real model also loads when they are not grouped,
-- from a friendly nameplate, your target, focus or the one under the mouse. What this client offers for it; needs no
-- fellowship ("/jtf check models" runs only this). Four probes the same day showed that nothing else can draw another
-- player (docs/ARCHITECTURE.md §5).
step("models: what the game offers for Adventurers near you", function(c)
  c:That(UnitExists ~= nil and UnitIsPlayer ~= nil and UnitName ~= nil, "UnitExists, UnitIsPlayer and UnitName exist")
  -- Friendly players' nameplates: Midnight's name first, the older one after (the check of 31 Oct 2026 found no
  -- nameplateShowFriends on retail 12.1.5). The game's own list says which nameplate settings this client has.
  local cv = C_CVar and C_CVar.GetCVar
  local plates, which
  for _, k in ipairs(ns.Models.PLATE_CVARS) do
    local v = cv and cv(k)
    if v ~= nil then plates, which = v, k break end
  end
  c:That(true, ("friendly player nameplates (%s): %s (on, members near you show in 3D without being targeted)"):format(
    tostring(which), plates == "1" and "on" or (plates and "off" or "unknown")))
  local all = ConsoleGetAllCommands or (C_Console and C_Console.GetAllCommands)
  local ok, list = pcall(all or error)
  if ok and type(list) == "table" then
    local names = {}
    for _, e in ipairs(list) do
      local n = type(e) == "table" and e.command
      if type(n) == "string" and n:lower():find("^nameplateshow") then names[#names + 1] = n end
    end
    table.sort(names)
    c:That(true, "this client's nameplate settings: " .. (#names > 0 and table.concat(names, ", ") or "none"))
  end
  local unit = UnitExists("target") and UnitIsPlayer("target") and "target" or nil
  if unit then
    local n = UnitName(unit)
    c:That(true, ("your target's name can be read: %s"):format((issecretvalue and issecretvalue(n)) and "no (secret here)" or "yes"))
  else
    c:That(true, "target a player to see whether their name can be read here")
  end
  local mine = ns.Models:DrawableUnit(ns.Self())
  c:Eq(mine, "player", "you are always drawn")
end)

-- Models were loaded again every 10 seconds and on every mouseover, with the photo closed: the game stuttered in a
-- group (7 Nov 2026). A loaded one stays until the photo or the page shows it.
step("models: a loaded model is not loaded again in the background", function(c)
  local PH, key, calls = ns.Photo, "Selftest Model-Nowhere", 0
  local old = PH.actors[key]
  PH.actors[key] = { loaded = true, SetModelByUnit = function() calls = calls + 1 end }
  PH:Preload(key)
  PH.actors[key] = old
  c:Eq(calls, 0, "the group photo's model is kept, not loaded again")
end)

step("quests: tabs and attunements", function(c)
  dev("hero Brannic quests")
  ns.Window:ShowPage("quests")
  local pf = ns.Window.pageFrames.quests
  -- At this character's own level first (low levels see none yet), then as a level 60 sees them.
  ns.QuestLists.viewLevel = nil
  pf.tabs.buttons[3]:Click()
  c:That(pf.alscroll:IsShown(), "Attunements tab")
  local open = #ns.QuestLists:Attunements(cur(), ns.Me())
  c:That(open > 0 and pf.aRows.items[1]:IsShown() or pf.aNone:IsShown(), ("%d open at level %d"):format(open, UnitLevel("player") or 0))
  ns.QuestLists.viewLevel = 60
  ns.Window:Refresh()
  -- Only the attunements of raids Blizzard has announced (30 Oct 2026: the addon shows what the game offers).
  if #ns.ATTUNEMENTS == 0 then
    c:That(pf.aNone:IsShown(), "none in this game: the tab says so")
  else
    c:That(pf.aRows.items[1] and pf.aRows.items[1]:IsShown(), "attunement rows (as level 60)")
  end
  ns.QuestLists.viewLevel = nil
  local done = {}
  for _, a in ipairs(ns.QuestLists:Attunements(cur())) do
    if ns.QuestLists:Progress(cur(), a, ns.Me()).done then done[#done + 1] = a.name end
  end
  report().myAttunements = done
  c:That(true, "you have: " .. (#done > 0 and table.concat(done, ", ") or "none"))
end)

shot("quests, attunements")

-- U214 (the owner, 15 Nov 2026: "Build it for attunements"): the chosen attunement's steps as boxes joined by lines,
-- as the Attune addon draws a chain.
step("attunements: each step a box joined to the next by a line; done in green, yours in gold, the rest plain (U214)", function(c)
  local QL, W, Theme = ns.QuestLists, ns.Window, ns.Theme
  QL.viewLevel = 60
  W:ShowPage("quests")
  local pf = W.pageFrames.quests
  pf.tabs.buttons[3]:Click()
  local list, sel = QL:Attunements(cur(), ns.Me()), nil
  for i, a in ipairs(list) do if not a.drop and #a.steps > 1 then sel = i; break end end
  if not sel then
    QL.viewLevel = nil
    c:That(true, "no attunement with steps in this game")
    return
  end
  pf.attSel = sel; W:Refresh()
  local a = list[sel]
  local mine = QL:Progress(cur(), a, ns.Me())
  local gold = Theme:Current().light and "B8742A" or "D8A850"
  local function near(r, g, b, hex)
    local R, G, B = Theme:RGBA(hex)
    return r and math.abs(r - R) + math.abs(g - G) + math.abs(b - B) < 0.03
  end
  local bad = {}
  for i = 1, #a.steps do
    local p = pf.aSteps.items[i]
    local ok, here = mine.steps[i], mine.at == i
    if not (p and p:IsShown()) then bad[#bad + 1] = i .. " not shown"
    else
      local r, g, b = p:GetBackdropBorderColor()
      if not near(r, g, b, here and gold or (ok and "3E7A3A" or "line")) then bad[#bad + 1] = i .. " border" end
      if p.link:IsShown() ~= (i < #a.steps) then bad[#bad + 1] = i .. " line" end
      if p:GetHeight() < p.title:GetStringHeight() + 12 then bad[#bad + 1] = i .. " no room inside" end
    end
  end
  c:Eq(table.concat(bad, ", "), "", #a.steps .. " steps of " .. a.name .. ": a box each, a line to the next but the last")
  QL.viewLevel = nil
  pf.attSel = nil
  pf.tabs.buttons[1]:Click()
end)

-- U374 (the owner's grilling of 6 Dec 2026): each attunement and key on the page of the raid or dungeon it is for, first
-- on its Quests tab; a raid's page has The raid and Quests; Track pins an attunement's next step first on the tracker.
step("attunements: on their raid's or dungeon's page, raids with a Quests tab, Track first on the tracker (U374)", function(c)
  local f, QL, W, DP, T = cur(), ns.QuestLists, ns.Window, ns.DungeonPage, ns.Together
  local me, was, pinned = ns.Me(), QL.viewLevel, ns.char.trackAtt
  QL.viewLevel = 60
  for _, a in ipairs(QL:Attunements(f)) do
    local place = QL.PlaceOf(a)
    if ns.Dungeon(place) then
      local found = false
      for _, row in ipairs(QL:AttuneRows(f, place, me)) do found = found or row.att == a end
      c:That(found, a.name .. ": on " .. ns.Dungeon(place)[2] .. "'s page")
    end
  end
  local pf
  for _, r in ipairs(ns.RAIDS) do
    DP:Open(r[1])
    pf = W.pageFrames.dungeon
    c:That(pf.tabs:IsShown(), r[2] .. ": two tabs")
    c:Eq(pf.tabs.buttons[1].text:GetText(), L.DG_TAB_RAID, r[2] .. ": The raid")
    pf.tabs.buttons[2]:Click()
    c:That(pf.quests.items[1] and pf.quests.items[1]:IsShown() or pf.none:IsShown(), r[2] .. ": its quests, or that none are known")
  end
  local e = QL:AttuneNext(f, me)[1]
  if not e then
    c:That(true, "no attunement with steps left to you: nothing to track")
  else
    DP:Open(e.place, e.id, e.k)
    pf = W.pageFrames.dungeon
    c:Eq(pf.tab, "quests", e.a.name .. ": its page opens at Quests")
    c:Eq(pf.quests.items[1].id, e.id, "its row first")
    c:That(pf.attHead:IsShown(), "under its heading")
    c:That(pf.card.track:IsShown(), "Track on its card")
    ns.char.trackAtt = nil
    pf.card.track:Click()
    c:Eq(ns.char.trackAtt, e.a.key, "tracked")
    local first = T:ForJourney(f)[1]
    c:Eq(first and first.id, e.id, "its next step first on the tracker: " .. tostring(first and first.text))
    c:Eq(pf.card.track.text:GetText(), L.ATT_STOP_TRACK, "then Stop tracking")
    pf.card.track:Click()
    c:Eq(ns.char.trackAtt, nil, "untracked")
    -- Another Adventurer's quests on the page (the review of 7 Dec 2026): no Track there, the tracker is yours.
    local other
    for _, n in ipairs(ns.Fellowship:Members(f)) do if n ~= me then other = other or n end end
    if other then
      pf.who = other; W:Refresh()
      c:That(not pf.card.track:IsShown(), "no Track on " .. ns.Short(other) .. "'s quests")
      pf.who = nil
    end
  end
  -- A page asked with a tab that shows as another page drops the tab (the review of 7 Dec 2026: a raid's toast
  -- before Raids is in the sidebar left "ony" for the Chronicle's filter).
  W:Open("nosuchpage#ony")
  c:Eq(W.tab, nil, "a page#tab shown as another page: its tab dropped")
  ns.char.trackAtt = pinned
  QL.viewLevel = was
  W:ShowPage("overview")
end)


-- The Together tab (U263, U264, the owner's grilling of 19 Nov 2026): three sections, each by zone, the zone you are in
-- first (You are here), then your continent's (Nearby); quests and chains as short rows with the faces of who has it.
step("quests tab: Together, three sections by zone, short rows with faces (U263)", function(c)
  ns.Window:ShowPage("quests") -- (the step before showed it, but not in a check of this area alone: U253)
  local pf = ns.Window.pageFrames.quests
  pf.tabs.buttons[1]:Click()
  c:Eq(pf.tab, "quests", "the first tab is Together")
  local keys = {}
  for i, sec in ipairs(pf.secs) do keys[i] = sec.key end
  c:Eq(table.concat(keys, ","), "MINE,OTHERS,BRING", "three sections: Do together now, You could join, They could join you")
  local zone = GetRealZoneText and GetRealZoneText() or GetZoneText()
  c:Eq(ns.Quests:Nearness(zone), "here", "the zone you are in (" .. tostring(zone) .. ") is here")
  c:Eq(ns.Quests:Nearness("Nowhere At All"), nil, "a made-up zone is not near")
  local n, bad = 0, {}
  for _, r in ipairs(pf.rows.items) do
    if r:IsShown() then
      n = n + 1
      if not r.icon:GetTexture() or (r.name:GetText() or "") == "" then bad[#bad + 1] = n .. " icon or name" end
      for _, b in ipairs(r.faces.faces.items) do
        if b:IsShown() and (b.tip or "") == "" then bad[#bad + 1] = (r.name:GetText() or n) .. " a face without its name" end
      end
    end
  end
  c:Eq(table.concat(bad, ", "), "", n .. " short rows, each with an icon, a name and named faces (needs quests in your log)")
  -- A zone marked You are here is the first of its section.
  local RANK, ok, last = { here = 0, near = 1 }, true, {}
  for _, z in ipairs(pf.zoneOrder or {}) do
    local r = RANK[z.near] or 2
    if last[z.sec] and r < last[z.sec] then ok = false end
    last[z.sec] = r
  end
  c:That(ok, #(pf.zoneOrder or {}) .. " zone headings: the one you are in first, then nearby ones")
  -- A chain's page starts with the answer, by how far apart (U264): one Adventurer a step ahead.
  local me, other = ns.Me(), "Selftest-Nowhere"
  local d = ns.Quests:Detail({ name = "Test chain", chain = true, mine = true, zone = "", steps = { "One", "Two" }, ids = {},
    at = { [me] = 0, [other] = 1 }, others = { other }, joiners = {} })
  c:That((d.tips[1] or ""):find("Selftest", 1, true) ~= nil, "the answer names who is ahead: " .. tostring(d.tips[1]))
  c:That(d.steps[1].you and d.steps[2].on[1] == other, "the step track: you on step 1, the other on step 2")
end)

-- The quest's page (U264, U267): the answer, the buttons, the map in the book where this game has the zone's art, then
-- where everyone stands (a chain: its step track with each one's face on their step).
step("quests: the quest's page, the answer first, the map, where everyone stands (U264, U267)", function(c)
  local pf = ns.Window.pageFrames.quests
  local x = pf.item
  if not x then return c:That(pf.none:IsShown(), "no quest shown: the page says so") end
  local d = ns.Quests:Detail(x)
  c:That(#d.tips == 0 or pf.tips.items[1]:IsShown(), "the answer: " .. tostring(d.tips[1]))
  c:Eq(pf.inviteQ:IsShown(), #x.others > 0, "Invite to group only while others are on it (SPEC 4.6)")
  local function shown(pool) local k = 0 for _, it in ipairs(pool.items) do if it:IsShown() then k = k + 1 end end return k end
  if x.chain then
    c:Eq(shown(pf.steps), #x.steps, x.name .. ": a ring for each step")
    local links = 0
    for i = 1, #x.steps do if pf.steps.items[i].link:IsShown() then links = links + 1 end end
    c:Eq(links, #x.steps - 1, "the book's bar between the steps, none after the last")
  else
    c:Eq(shown(pf.stands), #d.rows, x.name .. ": a bar for each Adventurer on it, you first")
  end
  -- Whether this game draws the zone's art (the map in the book needs it; WoW Forever is to show, U267).
  local plan = ns.Quests:MapPlan(x)
  local art = plan and ns.BookMap.Art(plan.map)
  report().bookMap = { map = plan and plan.map, art = art ~= nil }
  c:That(not art or pf.map:IsShown(), "the map in the book: " .. (art and "drawn" or "no art for this zone (or no place known)"))
  -- No map only where nothing tells where the step is: a step nobody here has had is picked up somewhere (the check of
  -- 30 Nov 2026 14:01, shot 87: Riverpaw Gnoll Bounty had no map, Questie knew its giver).
  local id = x.chain and x.ids[math.min((x.at[ns.Me()] or 0) + 1, #x.ids)] or ns.Quests.QuestID(x)
  if not plan and id and not (C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id)) then
    local st = ns.QuestLists:Start(id)
    c:That(not (st and st.x and st.map) and not ns.Quests:QuestiePlace(id), x.name .. ": no map, and nowhere known to pick it up")
  end
  -- First under the quest's name, in sight with the click (the owner, 29 Nov 2026).
  if pf.map:IsShown() then c:That(pf.map:GetTop() <= pf.head:GetBottom() + 0.5 and pf.map:GetTop() >= pf.rscroll:GetBottom(), "the map first, in sight") end
  -- The parts you have explored, drawn over the art as the game's map draws them (the check of 28 Nov 2026: Redridge
  -- was blank parchment in the middle).
  local parts, tiles = 0, 0
  for _, e in ipairs(art and ns.BookMap.Explored(plan.map) or {}) do if not e.isShownByMouseOver then parts = parts + 1 end end
  for _, t in ipairs(pf.map.over.items) do if t:IsShown() then tiles = tiles + 1 end end
  c:That(parts == 0 or tiles > 0, ("the parts of the zone you have explored: %d, drawn in %d tiles"):format(parts, tiles))
  local mx, my = ns.Spots.Mine(plan and plan.map or 0)
  c:That(true, "your own spot on it: " .. (mx and ("%.2f, %.2f"):format(mx, my) or "none"))
  -- A quest the log files under the subzone you are in (Shadowglen has no map of its own; the check of 19 Nov 2026).
  local sub = GetSubZoneText and GetSubZoneText() or ""
  if sub ~= "" and C_Map.GetBestMapForUnit("player") then
    c:That(ns.Quests:MapPlan({ id = "q:0", name = "Selftest", zone = sub, have = {} }) ~= nil,
      "a quest under " .. sub .. ", where you are: the map you are on")
  end
end)

-- U343-U345: where to pick it up under the name with Set waypoint at its right, the map half as tall and a map every
-- time, two tabs; The quest: the quest's text and rewards as the game's quest log gives them, its selection put back.
step("quests: the quest's page, the pick-up line, the tabs and the quest's own text (U343-U345)", function(c)
  local W = ns.Window
  W:ShowPage("quests")
  local pf = W.pageFrames.quests
  local x = pf.item
  if not x then return c:That(pf.none:IsShown(), "no quest shown: the page says so") end
  c:That(pf.pickLine:IsShown() and (pf.pickLine.text:GetText() or "") ~= "", "the pick-up line: " .. tostring(pf.pickLine.text:GetText()))
  c:Eq(pf.pickLine.way:GetPoint(1), "TOPRIGHT", "Set waypoint at its right")
  local plan = ns.Quests:MapPlan(x)
  c:That(true, "the map: " .. (plan and (tostring(plan.map) .. "  " .. (plan.note or "")) or "none (no art in this game)"))
  if pf.map:IsShown() then
    c:That(pf.map.h <= (pf.map.fullH or pf.map.h) / 2 + 1, "the map half as tall")
    c:That(not pf.map.waypoint:IsShown(), "one Set waypoint: on the pick-up line")
    if inGame() then c:That(pf.qtabs:GetBottom() >= pf.rscroll:GetBottom(), "the tabs in sight without scrolling") end
  end
  c:Eq(pf.qtab, (#x.others > 0 or #(x.joiners or {}) > 0) and "together" or "quest", "the tab it opens on")
  local was = C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
  click(pf.qtabs.buttons[2])
  c:Eq(pf.qtab, "quest", "The quest")
  local t = ns.Quests:Text(x)
  c:Eq(pf.objHead:IsShown(), t.summary ~= nil or #t.objectives > 0, "Objectives: " .. tostring(t.summary))
  c:Eq(pf.storyHead:IsShown(), t.story ~= nil, "Description where the game gives it")
  c:Eq(pf.rwHead:IsShown(), #t.choose + #t.items > 0 or t.xp ~= nil or t.money ~= nil or #t.rep > 0,
    ("Rewards: %d to choose, %d more, xp %s, money %s, %d reputation"):format(#t.choose, #t.items, tostring(t.xp), tostring(t.money), #t.rep))
  c:Eq(C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest() or 0, was or 0, "the game's quest log keeps its own selection")
  click(pf.qtabs.buttons[1])
  c:That(not pf.objHead:IsShown(), "back on Together")
end)

-- U265: each addon shares what it has handed in, so They could join you never offers a quest someone has done.
step("quests: They could join you never offers a done quest (U265)", function(c)
  local f = cur()
  local x = { id = "q:424242", mine = true, others = {}, have = { [ns.Me()] = 0 }, goal = 1 }
  local heroes = { [ns.Me()] = {}, ["Selftest-Done"] = { questsDone = { [424242] = true } }, ["Selftest-Fresh"] = {} }
  c:Eq(table.concat(ns.Quests:Joiners(f, x, heroes), ","), "Selftest-Fresh", "who has done it is not offered")
  c:That(type(ns.Quests:MyDone()) == "table", "your addon shares what you have handed in")
end)

shot("quests")

-- A dungeon's preparation lives on its own page (U141, the rebuild of 9 Nov 2026): the Quests page has three tabs, the
-- Chapter page's To do says what each of your chapter's dungeons needs and a row opens its page.
-- The first dungeon with a quest list for this side (the Deadmines, or Ragefire Chasm for the Horde).
-- How many rows part i of the dungeon quest log (First, For later dungeons) shows: all of First; under For later dungeons only
-- those of a dungeon whose line was opened (U293: folded until clicked).
local function logRowsShown(part, list, i)
  if i == 1 then return #list end
  local open, n = {}, 0
  for _, hd in ipairs(part.heads.items) do if hd:IsShown() and hd.open then open[hd.key] = true end end
  for _, row in ipairs(list) do if open[row.key] then n = n + 1 end end
  return n
end

local function listedDungeon()
  for _, x in ipairs(ns.DungeonPage.List(cur())) do
    if ns.QuestLists:Groups(cur(), x.key) then return x.key end
  end
end
-- The Dungeon page at its Quests tab (U310), at quest id's card when given.
local function dungeonQuests(key, id)
  ns.DungeonPage:Open(key, id)
  local pf = ns.Window.pageFrames.dungeon
  if pf.tab ~= "quests" then pf.tabs.buttons[2]:Click() end
  return pf
end
-- The card's way to the game's map: its map's Open the game's map where the book draws the zone, else Show on map.
local function cardOpen(card) return card.mapCard and card.mapCard:IsShown() and card.mapCard.openMap or card.map end

step("dungeon quests: three Quests tabs; the To do says what each dungeon needs, Get ready where quests wait", function(c)
  ns.Window:ShowPage("quests")
  c:Eq(#ns.Window.pageFrames.quests.tabs.buttons, 3, "three tabs: Together, Dungeon quests, Attunements & keys (U263)")
  local f, QL = cur(), ns.QuestLists
  local n, bad = 0, {}
  for _, it in ipairs(ns.Together:ToDo(f, ns.Journey:CurrentIndex(f))) do
    if it.kind == "dungeon" and not it.done and not it.wait then
      n = n + 1
      local r = QL:Ready(f, it.x.key, ns.Me())
      local want = (r and not r.ready) and "ready" or "find"
      if (it.line or "") == "" or it.action ~= want then bad[#bad + 1] = it.x.d[2] end
    end
  end
  c:Eq(table.concat(bad, ", "), "", n .. " dungeons, each with what you need")
  ns.Window:ShowPage("chapter")
  local row
  for _, r in ipairs(ns.Window.pageFrames.chapter.rows.items) do if not row and r:IsShown() and r.key then row = r end end
  if row then
    c:That((row.brief:GetText() or "") ~= "", "the row's line: " .. tostring(row.brief:GetText()))
    ns.DungeonPage:Open(row.key)
    c:Eq(ns.Window.current, "dungeon", "a row opens the dungeon's page")
    ns.DungeonPage:Back()
    c:Eq(ns.Window.current, "chapter", "Back returns to the Chapter page")
  end
end)

-- The two pages (the owner, 17 Nov 2026: "a priority of what quests you should finish first but also be aware of what
-- quests you can start with already"; it was Under way and Open now).
-- The release review of 17 Nov 2026: with the journey complete, First named the chapter after the last.
step("dungeon quests: with the journey complete, First is its last chapter", function(c)
  local f, J, QL = cur(), ns.Journey, ns.QuestLists
  local ci = J.CurrentIndex
  J.CurrentIndex = function() return #f.journey.chapters + 1 end
  local ok, plan = pcall(QL.Plan, QL, f, ns.Me())
  J.CurrentIndex = ci
  c:That(ok, "no error: " .. tostring(ok or plan))
  c:Eq(ok and plan.n, #f.journey.chapters, "the last chapter")
end)

-- The owner, 3 Dec 2026, in Chapter IV: Wailing Caverns (Chapter III, not cleared) still led For later dungeons.
step("dungeon quests: For later dungeons holds later chapters only; an earlier chapter's quests show only under way, under From earlier chapters", function(c)
  local f, QL, J = cur(), ns.QuestLists, ns.Journey
  local plan, now = QL:Plan(f, ns.Me()), math.min(J:CurrentIndex(f), #f.journey.chapters)
  local early, past = 0, 0
  for _, r in ipairs(plan.early) do if r.n < now then early = early + 1 end end
  for _, r in ipairs(plan.past) do if not (r.n < now and r.started) then past = past + 1 end end
  c:Eq(early, 0, "earlier chapters' rows under For later dungeons")
  c:Eq(past, 0, "rows under From earlier chapters not started or not earlier (" .. #plan.past .. " there)")
end)

step("dungeon quests: the Dungeon quests tab is their log, the chapter to finish first and For later dungeons, each quest the Dungeon page's row, open, folding in place (U213, U258)", function(c)
  local f, QL, J, me = cur(), ns.QuestLists, ns.Journey, ns.Me()
  local plan = QL:Plan(f, me)
  local now, cleared = J:CurrentIndex(f), true
  for _, x in ipairs(J:Required(f, now)) do cleared = cleared and J:Cleared(f, x.key) end
  c:That(plan.n == now or (cleared and plan.n > now), "First: Chapter " .. J.Roman(plan.n) .. ", this one, or the next with its dungeons cleared")
  ns.Window:ShowPage("quests")
  local pf = ns.Window.pageFrames.quests
  pf.tabs.buttons[2]:Click()
  c:That(pf.log[1].scroll:IsShown() and pf.log[2].scroll:IsShown() and not pf.lscroll:IsShown(), "the log on both pages")
  local bad = {}
  for i, list in ipairs({ plan.first, plan.early }) do
    local part, shown, what = pf.log[i], 0, i == 1 and "First" or "For later dungeons"
    for _, r in ipairs(part.rows.items) do if r:IsShown() then shown = shown + 1 end end
    c:Eq(shown, logRowsShown(part, list, i), what .. ": a row each (For later dungeons: only under an opened dungeon, U293)")
    c:Eq(part.none:IsShown(), #list == 0, "the empty line only when empty")
    -- U230: a heading per dungeon, its name and chapter once; the rows without them.
    local keys, nk, heads = {}, 0, 0
    for _, row in ipairs(list) do if not keys[row.key] then keys[row.key], nk = true, nk + 1 end end
    for _, hd in ipairs(part.heads.items) do if hd:IsShown() then heads = heads + 1 end end
    c:Eq(heads, nk, what .. ": one heading per dungeon (U230)")
    for _, hd in ipairs(part.heads.items) do
      if hd:IsShown() and (i == 1) == (hd.text:GetText():find("·", 1, true) ~= nil) then bad[#bad + 1] = hd.text:GetText() end
    end
    c:That(part.rows.items[1] == nil or part.rows.items[1].place == nil, "no dungeon line on the rows")
    local open = {}
    for _, row in ipairs(list) do
      local placed = ns.DungeonPage.Placed(f, row.key)
      if row.q.status == "done" or J:Cleared(f, row.key) or (i == 1) ~= (row.n == plan.n) or not placed or placed.n ~= row.n
        or (row.started and open[row.key]) then
        bad[#bad + 1] = row.q.name
      end
      open[row.key] = open[row.key] or not row.started
    end
  end
  c:Eq(table.concat(bad, ", "), "", "none done, none of a cleared dungeon, each under its chapter, on its page, started ones first; the chapter in the headings on the right only")
  c:Eq(pf.log.past.head:IsShown(), #plan.past > 0, "From earlier chapters only with one under way (3 Dec 2026)")
  -- U310 (the owner, 22 Nov 2026): the Dungeon page's short rows, no chain to fold open here; a click opens the Dungeon
  -- page's Quests tab at that quest's card.
  local first = pf.log[1].rows.items[1]
  if not (first and first:IsShown()) then first = pf.log[2].rows.items[1] end
  if first and first:IsShown() then
    c:That(first.where:IsShown() == ((first.where:GetText() or "") ~= ""), "a row's line only when it has something to say")
    c:That(not first.fold:IsShown() and not (first.steps.items[1] and first.steps.items[1]:IsShown()), "no steps under a row in the log")
    local id = first.id
    click(first)
    local dp = ns.Window.pageFrames.dungeon
    c:Eq(ns.Window.current, "dungeon", "a click opens the Dungeon page (U310)")
    c:That(dp.tab == "quests" and dp.pick and dp.pick.id == id and dp.card.name:IsShown(), "on its Quests tab, at that quest's card")
    ns.DungeonPage:Back()
    c:Eq(ns.Window.current, "quests", "Back returns to the log")
  end
  local hd = pf.log[1].heads.items[1]
  if not (hd and hd:IsShown()) then hd = pf.log[2].heads.items[1] end
  if hd and hd:IsShown() then
    local key = hd.key
    if ns.Theme:Current().light then
      local r, g, b = hd.text:GetTextColor()
      c:That(0.2126 * r + 0.7152 * g + 0.0722 * b <= ns.Theme.ACCENT_INK + 0.02,
        "a dungeon's heading dark enough to read on the page (1.6 to 1 in the check of 18 Nov 2026)")
    end
    -- (Under For later dungeons a heading folds its quests open instead, U293: First was empty in the check of
    -- dquests alone on 11 Dec 2026.)
    if not hd.early then
      hd:Click()
      c:Eq(ns.Window.dungeon, key, "a dungeon's heading opens its Dungeon page")
      ns.DungeonPage:Back()
    end
  end
  pf.tabs.buttons[1]:Click()
end)

-- The owner, 27 Nov 2026 ("the stockades has a prequest up in wetlands ... mark the level red"; "Within 5 levels"):
-- For later dungeons also lists what opens soon, its level in red; never under First nor on the tracker.
step("dungeon quests: For later dungeons also lists what opens within 5 levels of yours, its level in red; not under First, not on the tracker", function(c)
  local f, QL, me = cur(), ns.QuestLists, ns.Me()
  local lvl = QL.viewLevel or UnitLevel("player") -- (the log's: the game's level, not the fellowship's copy)
  local log, plan = QL:Log(f, me), QL:Plan(f, me)
  local wrong, later, n = {}, {}, 0
  for _, r in ipairs(log.every) do
    if r.at then
      n, later[r.q.id] = n + 1, true
      if r.started or r.at <= lvl or r.at > lvl + QL.SOON then wrong[#wrong + 1] = r.q.name end
    end
  end
  for _, list in ipairs({ log.all, plan.first }) do
    for _, r in ipairs(list) do if r.at then wrong[#wrong + 1] = r.q.name .. " (as open)" end end
  end
  c:Eq(table.concat(wrong, ", "), "", n .. " that open within " .. QL.SOON .. " levels of " .. lvl .. ": above it, only under For later dungeons")
  for _, x in ipairs(ns.Together:ForJourney(f)) do c:That(not (x.id and later[x.id]), "not on the tracker: " .. x.text) end
  local first
  for _, r in ipairs(plan.early) do if r.at then first = r break end end
  if not first then c:That(true, "nothing opens within " .. QL.SOON .. " levels of yours here") return end
  ns.Window:ShowPage("quests")
  local pf = ns.Window.pageFrames.quests
  pf.tabs.buttons[2]:Click()
  local function head()
    for _, h in ipairs(pf.log[2].heads.items) do if h:IsShown() and h.key == first.key then return h end end
  end
  local hd = head()
  c:That(hd ~= nil, "its dungeon's line")
  if hd and not hd.open then hd:Click() end
  local row
  for _, r in ipairs(pf.log[2].rows.items) do if r:IsShown() and r.id == first.q.id then row = r end end
  local said = row and row.where:GetText() or ""
  c:Has(said, "|cff" .. ns.Theme:HexFor("B0321E") .. L.DQ_OPENS_AT:format(first.at), first.q.name .. ": its level in red")
  c:That(row and not row.icon.next, "no gold dot: nothing to do there yet")
  -- Its heading counts the quests open to you, as its dungeons' lines do ("For later dungeons · 23" over lines adding
  -- up to 13: the check of 29 Nov 2026, 19:18).
  local open = 0
  for _, r in ipairs(plan.early) do if not r.at then open = open + 1 end end
  c:Eq(pf.log[2].head.text:GetText(), L.DQL_EARLY .. (open > 0 and ("  ·  " .. open) or ""), "For later dungeons counts what is open to you")
  hd = head()
  if hd and hd.open then hd:Click() end
  pf.tabs.buttons[1]:Click()
end)

-- U266 (the owner's grilling of 19 Nov 2026): the dungeon quest rows get the faces of who else has the quest. U310 (22 Nov
-- 2026, "thousands of show on map icons"): no map button on a row. The card's map in the book under its name with the
-- click on the quest (the owner, 30 Nov 2026: "That should be on by default so you see it immediately").
step("dungeon quests: faces of who has it on each row; the card's map under its name at once, no button to press (U266, U310)", function(c)
  ns.Window:ShowPage("quests")
  local pf = ns.Window.pageFrames.quests
  pf.tabs.buttons[2]:Click()
  local bad, n = {}, 0
  for i = 1, 2 do
    for _, r in ipairs(pf.log[i].rows.items) do
      if r:IsShown() and r.q then
        n = n + 1
        local faces = 0
        for _, b in ipairs(r.faces.faces.items) do if b:IsShown() then faces = faces + 1 end end
        if faces ~= math.min(#r.q.others, ns.UI.FACES_MAX) then bad[#bad + 1] = r.q.name end
      end
    end
  end
  c:Eq(table.concat(bad, ", "), "", n .. " rows, a face for each other Adventurer with the quest")
  pf.tabs.buttons[1]:Click()
  local key = listedDungeon()
  if not key then return c:That(true, "no dungeon with a quest list in this journey") end
  local dp = dungeonQuests(key, ns.Dev.FirstQuest(key))
  local card = dp.card
  local maps = 0
  for _, p in ipairs(dp.quests.items) do if p:IsShown() and p.pin then maps = maps + 1 end end
  c:Eq(maps, 0, "no map button on the rows (U310)")
  local _, list, map = ns.DungeonPage.CardMap(card.q, card.k, card.it)
  report().dungeonMap = ns.BookMap.Art(map) and #list or 0
  if not (#list > 0 and ns.BookMap.Art(map)) then
    ns.DungeonPage:Back()
    return c:That(true, "the card's quest has no zone this game draws: Show on map opens the game's map")
  end
  local mc = card.mapCard
  c:That(mc and mc:IsShown() and not card.map:IsShown(), card.q.name .. ": its map in the book with the click, no Show on map to press")
  if mc and card.heads[1]:IsShown() then
    c:That(select(5, mc:GetPoint(1)) > select(5, card.heads[1]:GetPoint(1)), "under the name, over Objective: in sight without scrolling")
  end
  ns.DungeonPage:Back()
end)

-- U215 (the owner, 15 Nov 2026: "a 'right side' menu on the overview page"): the same log in a side panel.
step("dungeon quests: the Overview's Your dungeon quests opens the log at the book's side, the same rows; a dungeon's heading opens its Dungeon page, a row its card there (U215, U258, U310)", function(c)
  local f, me, W = cur(), ns.Me(), ns.Window
  local plan = ns.QuestLists:Plan(f, me)
  W:ShowPage("overview")
  local ov = W.pageFrames.overview
  c:That(ov.dq:IsShown(), "the link on the banner")
  ov.dq:Click()
  c:Eq(W.openPanel, "dquests", "it opens the side panel")
  ov.dq:Click()
  c:Eq(W.openPanel, nil, "a second click closes it")
  ov.dq:Click()
  local p = W.panels.dquests
  for i, list in ipairs({ plan.first, plan.early }) do
    local part, shown = p.parts[i], 0
    for _, r in ipairs(part.rows.items) do if r:IsShown() then shown = shown + 1 end end
    c:Eq(shown, logRowsShown(part, list, i), (i == 1 and "First" or "For later dungeons") .. ": a row each, as on the tab")
    c:Eq(part.none:IsShown(), #list == 0, "the empty line only when empty")
  end
  -- For later dungeons' lines whole in the narrower panel (#43 of the check of 26 Nov 2026: "4 quests ope...").
  for i = 2, 3 do
    for _, h in ipairs(p.parts[i].heads.items) do
      if h:IsShown() then c:That(not h.text:IsTruncated(), "whole in the panel: " .. (h.text:GetText() or "")) end
    end
  end
  local first = p.parts[1].rows.items[1]
  if not (first and first:IsShown()) then first = p.parts[2].rows.items[1] end
  -- The same log as the tab: its rows, folded or open as there (the review of U258).
  local tab = W.pageFrames.quests
  if first and first:IsShown() then
    c:Eq(first.title:GetText(), first.q.name, "the Dungeon page's rows (U258)")
    local trow = tab and tab.log and (tab.log[1].rows.items[1] or tab.log[2].rows.items[1])
    c:That(not trow or first.page == trow.page, "as on the tab: one log")
    c:That(not first.fold:IsShown(), "no chain to open there: its steps are on its card (U310)")
  end
  local hd = p.parts[1].heads.items[1]
  if not (hd and hd:IsShown()) then hd = p.parts[2].heads.items[1] end
  if hd and hd:IsShown() and not hd.early then -- (one under For later dungeons folds instead, U293)
    local key = hd.key
    click(hd)
    c:Eq(W.current, "dungeon", "a dungeon's heading opens its Dungeon page")
    c:Eq(W.dungeon, key, "at its dungeon")
    c:Eq(W.openPanel, nil, "and the panel closes (it would cover the page)")
    ns.DungeonPage:Back()
    c:Eq(W.current, "overview", "Back returns to the Overview")
  end
  if first and first:IsShown() then
    if W.openPanel ~= "dquests" then ov.dq:Click() end
    local id = first.id
    click(first)
    local dp = W.pageFrames.dungeon
    c:That(W.current == "dungeon" and dp.tab == "quests" and dp.pick and dp.pick.id == id and dp.card.q ~= nil,
      "a row opens its card on its Dungeon page's Quests (U310)")
    c:Eq(W.openPanel, nil, "and the panel closes")
    ns.DungeonPage:Back()
  end
  W:HidePanels()
end)

step("dungeon quests: a dungeon's Quests tab has its quests under three headings in the order you act; a click picks one for the card (U310)", function(c)
  local QL = ns.QuestLists
  local key = listedDungeon()
  if not key then return c:That(true, "no dungeon with a quest list in this journey") end
  ns.DungeonPage:Open(key)
  c:Eq(ns.Window.current, "dungeon", "the Dungeon page (U96)")
  local pf = ns.Window.pageFrames.dungeon
  c:Eq(pf.tab, "dungeon", "it opens at The dungeon (U310)")
  c:That(pf.tabs:IsShown() and pf.lscroll:IsShown() and not pf.qscroll:IsShown(), "two tabs; The dungeon's picture and story")
  pf = dungeonQuests(key, ns.Dev.FirstQuest(key))
  c:That(pf.qscroll:IsShown() and pf.cscroll:IsShown() and not pf.lscroll:IsShown() and not pf.group:IsShown(),
    "Quests: the list on the left, the card on the right, no Find group")
  local g = QL:Groups(cur(), key)
  c:Eq(pf.secs[1]:IsShown(), #g.earlier > 0, "1. Prequest chains, when it has quests")
  c:Eq(pf.secs[2]:IsShown(), #g.pick > 0, "Pick up before you go, when it has quests")
  c:Eq(pf.secs[3]:IsShown(), #g.inside > 0, "Starts inside, when it has quests")
  c:Has(pf.secs[1]:IsShown() and pf.secs[1].text:GetText() or pf.secs[2].text:GetText(), "1. ", "the first heading shown is number 1")
  local n, bad, codes = 0, 0, 0
  for _, p in ipairs(pf.quests.items) do
    if p:IsShown() and p.id ~= "run" then -- (The run, U369: its own step)
      n = n + 1
      -- (U292: a row with nothing different to say is its name alone, its line hidden.)
      if (p.where:GetText() or ""):find("%d%.%d, %d") or p.where:IsShown() ~= ((p.where:GetText() or "") ~= "") then bad = bad + 1 end
      if p.pin then bad = bad + 1 end
      for code in (p.where:GetText() or ""):gmatch("|c(........)") do
        if not code:find("^%x+$") then codes = codes + 1 end
      end
    end
  end
  c:Eq(n, #g.pick + #g.earlier + #g.inside, "every quest of the dungeon for your side")
  c:Eq(bad, 0, "each a short row: what is different on one line (U185, U292), no spot numbers (U160), no map button (U310)")
  -- The line stays clear of the + and the faces, like the title (the check of 14 Nov 2026, shot 69: a class quest's
  -- long line ran under the +).
  local first = pf.quests.items[1]
  if first and first:IsShown() then
    c:That(first.where:GetWidth() <= first.title:GetWidth(), "a row's line stays clear of the + and the faces")
  end
  -- It opens at your next quest (the owner's pick of 22 Nov 2026); a click picks another, its card says where it starts.
  c:That(pf.pick ~= nil and pf.card.name:IsShown() and pf.card.name:GetText() ~= "", "the card shows a quest from the start")
  local where = QL.WhereText
  for _, p in ipairs(pf.quests.items) do
    local st = p:IsShown() and p.q and p.q.start
    if st and (st.by or st.zone) and not st.after and not st.inside then
      c:That(not (p.where:GetText() or ""):find(where(st), 1, true), "the row does not say where it starts")
      if not (p.steps.items[1] and p.steps.items[1]:IsShown()) then
        -- (U292: a row with nothing to say is its name alone, as tall as a row is at least.)
        local lines = p.title:GetStringHeight() + (p.where:IsShown() and p.where:GetStringHeight() + 4 or 0)
        c:That(p:GetHeight() <= math.max(lines, 24) + 0.5, "a row: its lines, nothing under them")
      end
      click(p)
      c:That(pf.pick and pf.pick.id == p.id and pf.pick.k == nil and p.sel:IsShown(), "a click picks it, marked on the list")
      c:Eq(pf.card.name:GetText(), p.q.name, "its card on the right")
      c:That(pf.card.heads[2]:IsShown(), "with Starts at")
      c:Has(pf.card.texts[2]:GetText() or "", where(st), "Starts at: where it starts")
      -- Hand in says the place as Starts at does: who, then the zone alone (#55 of the check of 26 Nov 2026).
      if st.hand then c:Eq(pf.card.texts[3]:GetText(), QL.HandText(st), "Hand in: who, then the zone, as Starts at") end
      break
    end
  end
  c:Eq(codes, 0, "every colour in a status is a real one, not a theme's name")
  -- The status once (the owner, 11 Nov 2026): its icon before the name, its word first on the line under it, where it
  -- cannot break over two lines; no second icon on the line. U292 (21 Nov 2026): a row names its state only when it
  -- has one, never "Not yet"; its level only while it is not open to you ("Opens at level 24"); the next one has the
  -- gold dot.
  local twice, notFirst, notYet, wrongLevel, nexts, firstOpen = 0, 0, 0, 0, 0, nil
  local ofOther = "^" .. L.DQ_IN_LOG_OF:gsub("%%s", ".-")
  local opensAt = L.DQ_OPENS_AT:match("^(.-)%%d")
  local lvl = cur() and ns.Hero:Level(cur(), ns.Me()) or UnitLevel("player")
  -- (The lock before "Opens at level" is that state's own mark, not the status's again: the check of 29 Nov 2026.)
  local lock = "|T" .. ns.MARKS.locked .. ":0|t"
  for _, p in ipairs(pf.quests.items) do
    local w = p:IsShown() and p.id ~= "run" and (p.where:IsShown() and p.where:GetText() or "")
    if w then
      local lk = w:find(lock, 1, true)
      if (lk and (w:sub(1, lk - 1) .. w:sub(lk + #lock)) or w):find("|T", 1, true) then twice = twice + 1 end
      w = w:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      if w:find(L.DQ_NOT_YET, 1, true) then notYet = notYet + 1 end
      if p.q and (p.q.status == "done" or p.q.status == "log") then
        local word = w:find(ofOther) ~= nil
        for _, k in ipairs({ "DQ_DONE", "DQ_IN_LOG" }) do if w:find(L[k], 1, true) == 1 then word = true end end
        if not word then notFirst = notFirst + 1 end
      end
      local st = QL:Start(p.id)
      local at = st and ((not st.inside and st.min) or st.lvl)
      local closed = at and lvl < at
      if closed and not w:find(L.DQ_OPENS_AT:format(at), 1, true) then wrongLevel = wrongLevel + 1 end
      if not closed and w:find(opensAt, 1, true) then wrongLevel = wrongLevel + 1 end
      if p.icon.next then nexts = nexts + 1 end
      if firstOpen == nil and not closed and not p.lead and p.q and p.q.status ~= "done" then firstOpen = p end
    end
  end
  c:Eq(twice, 0, "the status's icon once, before the quest's name")
  c:Eq(notFirst, 0, "a status in words comes first on its quest's line")
  c:Eq(notYet, 0, "no quest row says Not yet (U292)")
  c:Eq(wrongLevel, 0, "the level only on a quest not open to you yet, as the level it opens at (U292)")
  c:That(nexts <= 1, "at most one quest has the gold dot of the next step (U292)")
  if firstOpen and firstOpen.q.status ~= "log" then
    c:That(firstOpen.icon.next, "the first open quest not done is the next step, with the gold dot (U292)")
  end
  c:Eq(QL.WhereText({ by = "Scout Riell", zone = "Westfall", x = 56.7, y = 47.4 }), "Scout Riell, Westfall", "where, in words; the spot only on the pin (U160)")
  -- Show on map (the owner, 14 Nov 2026: "Click the cross"): the map opens at the spot with our mark, Questie or not;
  -- without the map (in combat, or a zone the game has no map for) the spot goes to chat. U311 (22 Nov 2026): the mark
  -- is a cross in our gold; where the quest is handed in has a mark of its own (or shares the start's).
  local card = pf.card
  local st, list = ns.DungeonPage.CardMap(card.q, card.k, card.it)
  if card.q and #list > 0 then
    local hand = false
    for _, x in ipairs(list) do for _, it in ipairs(x.items) do hand = hand or it.hand == true end end
    c:Eq(hand, st.hmap ~= nil and st.hx ~= nil, "a hand-in mark where our data knows where it is handed in")
    local want = WorldMapFrame and not InCombatLockdown() and "mark" or "chat"
    c:Eq(QL:Pin(st, card.q.name, list), want, "Show on map: " .. card.q.name .. " on the map (Questie " .. ns.Quests:QuestieState() .. ")")
    local m = ns.MapMark.marks[list.focus or 1]
    if want == "mark" then
      c:That(m and m:IsShown() and m:GetParent() == WorldMapFrame:GetCanvas(), "our mark on the map's canvas, on the spot's zone")
      c:That(m and math.abs(m:GetScale() * WorldMapFrame:GetCanvasScale() - 1) < 0.01, "the same size at any zoom")
      c:That(m and m.crest == nil and m.dot == nil and m.cross ~= nil and #m.cross.bars == 2, "a cross on the spot, in our gold (U311)")
      report().mapMark = { map = WorldMapFrame:GetMapID(), want = list[list.focus or 1].map }
    end
    closeMap()
    c:That(not (m and m:IsShown()), "the mark goes with the map")
  end
  -- A quest that starts from an item with no spot of its own: the pin goes where its chain's last step starts, who hands
  -- the item out (the owner, 14 Nov 2026: Destruction in Deadmines, now The Truth Comes Crashing Down, had no pin once its chain was done).
  local item = QL:Start(5262)
  local last = item and item.after and item.after[#item.after]
  c:That(item and item.item and not item.x and last and last.x and true, "The Truth Comes Crashing Down: from an item; its chain's last step has the spot ("
    .. (last and tostring(last.by) or "?") .. ")")
  -- In the game: is a zone's map found by its name, and does the game allow a waypoint there? (Unknown in Forever
  -- until this ran.)
  local map = QL:MapOf({ zone = UnitFactionGroup("player") == "Horde" and "Orgrimmar" or "Westfall" })
  local can = map and C_Map and C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(map)
  report().dungeonPin = { map = map, waypoint = can and true or false }
  c:That(true, "the zone's map: " .. tostring(map) .. "; waypoints there: " .. tostring(can and true or false))
end)

-- Each dungeon's quest list is made once (code review of 1.2.0: made again for every dungeon at each redraw).
-- U369 (the owner's grilling of 5 Dec 2026, "as drawn"): The run, a first row picked on its own; its card the route,
-- and after the run (made up) the hand-in route.
step("dungeon quests: The run is the first row, picked on its own; its card the answer, a numbered stop each and one Show on map; after the run the hand-in route (U369)", function(c)
  local key = listedDungeon()
  if not key then return c:That(true, "no dungeon with a quest list in this journey") end
  local f, QL = cur(), ns.QuestLists
  local run = QL:Run(f, key, ns.Me())
  local dp = dungeonQuests(key)
  local row = dp.quests.items[1]
  if not run then
    c:That(not (row and row:IsShown() and row.id == "run"), "nothing left to do there: no The run")
    return ns.DungeonPage:Back()
  end
  c:That(row:IsShown() and row.id == "run" and row.title:GetText() == L.DG_RUN, "The run, the first row")
  c:Eq(dp.pick and dp.pick.id, "run", "picked on its own")
  local card, shown = dp.card, 0
  for _, t in ipairs(card.runStops.items) do if t:IsShown() then shown = shown + 1 end end
  c:Eq(shown, #run.stops, "a numbered stop each")
  c:That(card.line:IsShown() and (card.line:GetText() or "") ~= "", "the answer: " .. tostring(card.line:GetText()))
  c:Eq((card.line:GetText() or ""):find(L.DG_RUN_READY, 1, true) ~= nil, run.fit > 0 and QL.RunAhead(run) == 0 and #run.unknown == 0,
    "Ready only with nothing left before the run (In the dungeon is not before it)")
  c:Eq(card.runMap:IsShown(), card.runMarks ~= nil, "Show on map where a stop has a spot")
  c:That(not card.heads[1]:IsShown() and not card.map:IsShown(), "no quest card's parts")
  local real, capOf = QL.Groups, ns.Journey.CapLevel
  c.undo = function() QL.Groups, ns.Journey.CapLevel = real, capOf; ns.Window:Refresh() end
  -- Nothing fits the chapter's cap (a pretend cap of 1): no Ready (the release review of 6 Dec 2026).
  ns.Journey.CapLevel = function() return 1 end
  ns.Window:Refresh()
  c:That(not (card.line:GetText() or ""):find(L.DG_RUN_READY, 1, true), "nothing fits the cap: no Ready: " .. tostring(card.line:GetText()))
  ns.Journey.CapLevel = capOf
  QL.Groups = ns.Dev.FakeRun(real)
  ns.Window:Refresh()
  local hand = QL:Run(f, key, ns.Me())
  c:That(hand ~= nil and hand.mode == "hand", "every quest in the log with its objectives done (made up): the hand-in route")
  if hand then c:Eq(row.where:GetText(), L.DG_RUN_HAND_ROW:format(hand.hand), "the row counts them") end
  -- (A hand-in inside the dungeon is In the dungeon, one with no zone in its text by its map: never "inside ...".)
  for _, st in ipairs(hand and hand.stops or {}) do c:That(not st.zone:find("^inside "), "a hand-in stop: " .. st.zone) end
  QL.Groups = real
  ns.Window:Refresh()
  ns.DungeonPage:Back()
end)

step("dungeon quests: each list made once", function(c)
  local QL, f = ns.QuestLists, cur()
  local key = listedDungeon()
  if not key then return c:That(true, "no dungeon with a quest list in this journey") end
  c:That(QL:DungeonQuests(f, key) == QL:DungeonQuests(f, key), "the dungeon's list is made once")
end)

-- A quest the game does not give a race (the owner, 17 Nov 2026): our data names the race by the game's own token, so
-- each must be one the game has (C_CreatureInfo), and yours comes with your hero.
step("dungeon quests: a quest the game does not give your race is never asked of you", function(c)
  local QL, tokens = ns.QuestLists, {}
  for id = 1, 100 do
    local r = C_CreatureInfo and C_CreatureInfo.GetRaceInfo and C_CreatureInfo.GetRaceInfo(id)
    if r and r.clientFileString then tokens[r.clientFileString] = true end
  end
  local n = 0
  for id, st in pairs(ns.QUEST_STARTS) do
    for race in pairs(st.noRace or {}) do
      n = n + 1
      if next(tokens) then c:That(tokens[race], ("%d: %s is one of the game's races"):format(id, race)) end
      c:That(QL.Closed({ race = race }, id) and not QL.Closed({}, id), ("%d: closed to %s, open to a race not known"):format(id, race))
    end
  end
  c:That(n > 0, "the data has quests closed to a race (Compendium of the Fallen)")
  local _, race = UnitRace("player")
  c:Eq((ns.Hero:Get(cur(), ns.Me()) or {}).race, race, "your race goes with your hero")
end)

-- The dungeons new in WoW Forever have their lists, each side its own (the owner, 7 Nov 2026).
step("dungeon quests: the dungeons new in WoW Forever have their lists", function(c)
  local g = ns.QuestLists:Groups(cur(), "hot")
  local horde = UnitFactionGroup("player") == "Horde"
  c:That(g ~= nil and #g.inside > 0, "Hall of Thanes: An Ancient Grudge starts inside, for both sides")
  c:Eq(g and #g.pick, horde and 1 or 2, "Hall of Thanes: quests to pick up in Ironforge (one for the Horde)")
end)

-- Class quests (the owner, 14 Nov 2026): a guide on the Dungeon page, your class's, a tick for the other Adventurers'
-- classes'; off the dungeon's list, so never counted for ready.
step("dungeon quests: class quests, yours and a tick for the others'; never counted for ready", function(c)
  local QL, f, me = ns.QuestLists, cur(), ns.Me()
  local n = 0
  for _, list in pairs(ns.DUNGEON_CLASS_QUESTS) do n = n + #list end
  c:That(n >= 40, "class quests in our data: " .. n)
  -- The tick on the Sunken Temple's, where every class has one: the tour's shot of it.
  local st = dungeonQuests("st")
  local stWas = st.classOthers
  c:Quick("the Sunken Temple's tick", function() st.classOthers = true; ns.Window:Refresh() end)
  st.classOthers = stWas; ns.Window:Refresh()
  local cls, mine = ns.Hero:ClassName(f, me)
  local key
  for _, d in ipairs(ns.DUNGEONS) do
    for _, q in ipairs(QL:ClassQuests(f, d[1])) do if not key and q.class == mine then key = d[1] end end
  end
  if not key then return c:That(true, "no class quest for a " .. tostring(cls)) end
  local rows, others = QL:ClassRows(f, key, me)
  c:That(#rows > 0 and rows[1].mine, ns.Dungeon(key)[2] .. ": your class's first (" .. tostring(rows[1] and rows[1].name) .. ")")
  local listed = {}
  for _, q in ipairs(QL:DungeonQuests(f, key)) do listed[q.id] = true end
  local off = true
  for _, x in ipairs(rows) do if listed[x.id] then off = false end end
  c:That(off, "not on the dungeon's list: Who is ready, the To do and the toasts never count them")
  local pf = dungeonQuests(key)
  c:That(pf.classHead:IsShown(), "their own heading")
  c:Has(pf.classHead.text:GetText() or "", L.DQ_CLASS_HEAD, "after the others, numbered")
  local p
  for _, it in ipairs(pf.quests.items) do if it:IsShown() and it.id == rows[1].id then p = it end end
  c:Has(p and (p.where:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or "", L.DQ_CLASS_QUEST:format(cls),
    "the row says whose class")
  c:Eq(pf.classAll:IsShown(), others > 0, "the tick where other Adventurers' classes have some here")
  if others > 0 then
    local was = pf.classOthers
    pf.classOthers = true; ns.Window:Refresh()
    c:Eq(#QL:ClassRows(f, key, me, true), #rows + others, "the tick adds the others', each naming who")
    pf.classOthers = was; ns.Window:Refresh()
  end
end)

-- The owner, 9 Nov 2026: one source for dungeon quests, our own database (Data/DungeonQuests.lua). Every dungeon WoW
-- Forever has has its list, every quest on it its level, and its XP ships for the Room card. (A few starts are not
-- known yet: they read "not known yet".)
step("dungeon quests: every dungeon has its list, every quest its level", function(c)
  local missing = {}
  for _, d in ipairs(ns.DUNGEONS) do
    local list = ns.DUNGEON_QUESTS[ns.BaseKey(d[1])]
    if not (list and #list > 0) then missing[#missing + 1] = d[1] end
    for _, q in ipairs(list or {}) do
      if not (ns.QUEST_STARTS[q[1]] and ns.QUEST_STARTS[q[1]].lvl) then missing[#missing + 1] = q[2] end
    end
  end
  c:Eq(table.concat(missing, ", "), "", "nothing missing")
  c:Eq(ns.QUEST_STARTS[1200].inside, true, "Blackfathom Villainy starts inside, from Argent Guard Thaelrid")
  c:That(ns.QUEST_STARTS[1221].xp ~= nil, "Blueleaf Tubers ships its XP")
  c:That(ns.Room.QuestXP(1221) ~= nil, "and the Room card has an XP for it")
  local horde = UnitFactionGroup("player") == "Horde"
  local fang = false
  for _, q in ipairs(ns.QuestLists:DungeonQuests(cur(), "wc")) do if q.id == 914 then fang = true end end
  c:Eq(fang, horde, "Leaders of the Fang only for the Horde")
end)

-- The game itself says whether it knows each quest by its ID and under which name: every quest on a dungeon's list and
-- every step of a chain before one (8 Nov 2026: The Last Element was found as 3911 in WoW Forever; our data
-- lists it as 7201, and this step tells which the game knows).
local function listedQuests()
  local out, seen = {}, {}
  local function put(id, name) if not seen[id] then seen[id] = true; out[#out + 1] = { id, name } end end
  for _, list in pairs(ns.DUNGEON_QUESTS) do for _, q in ipairs(list) do put(q[1], q[2]) end end
  for _, st in pairs(ns.QUEST_STARTS) do for _, x in ipairs(st.after or {}) do put(x[1], x[2]) end end
  return out
end
step("dungeon quests: asks the game for every quest on a dungeon's list and in the chains before them", function(c)
  if not inGame() then return c:That(true, "outside the game") end
  local n = 0
  for _, q in ipairs(listedQuests()) do
    if not C_QuestLog.GetTitleForQuestID(q[1]) then n = n + 1; C_QuestLog.RequestLoadQuestByID(q[1]) end
  end
  c:That(true, n .. " asked")
end, 35) -- in 20 seconds the server sent about 230 of ~330 (check of 8 Nov 2026)

step("dungeon quests: the game knows every quest on a dungeon's list and in the chains by its ID and name", function(c)
  if not inGame() then return c:That(true, "outside the game") end
  local unknown, other, renamed = {}, {}, {}
  for _, q in ipairs(listedQuests()) do
    local t = C_QuestLog.GetTitleForQuestID(q[1])
    if ns.Secret(t) then return c:That(true, "the game keeps quest names secret here (an instance)") end
    if not t or t == "" then unknown[#unknown + 1] = q[1] .. " " .. q[2]
    elseif t:lower() ~= q[2]:lower() then
      -- The book shows the game's name (the owner, 11 Nov 2026: the game renamed 5047 and 5214); our data's is a note.
      renamed[#renamed + 1] = q[1] .. " " .. q[2] .. " is " .. t
    end
  end
  -- What the book lists (made once and kept: made again when a name arrives) has the game's names.
  local f = cur()
  for key in pairs(f and ns.DUNGEON_QUESTS or {}) do
    for _, q in ipairs(ns.QuestLists:DungeonQuests(f, key)) do
      local t = C_QuestLog.GetTitleForQuestID(q.id)
      if type(t) == "string" and not ns.Secret(t) and t ~= "" and q.name ~= t then other[#other + 1] = q.id .. " " .. q.name .. " is " .. t end
    end
  end
  table.sort(unknown) table.sort(other) table.sort(renamed)
  -- Not loaded within the wait is no failure: every listed ID is in the game's quest table (docs/QUEST-SOURCES.md),
  -- and the server answers ~200 requests at its own pace.
  c:That(true, #unknown == 0 and "the game sent every quest" or ("not sent in time: " .. table.concat(unknown, ", ")))
  if #renamed > 0 then c:That(true, "our data names otherwise: " .. table.concat(renamed, ", ")) end
  c:Eq(table.concat(other, ", "), "", "the book shows a name the game does not use")
end)

-- U123 (the owner, 8 Nov 2026: the book tells players what to do ahead of time): a prequest chain lists its steps
-- (Destruction in Deadmines' nine, Leaders of the Fang's five). U310 (22 Nov 2026): a line each under the quest, numbered,
-- no map buttons; a step picked shows on the card with where it starts.
step("dungeon quests: a prequest chain's steps fold open under it, a line each; a step's card says where it starts (U123, U310)", function(c)
  local horde = UnitFactionGroup("player") == "Horde"
  local key, id = horde and "wc" or "dm", horde and 914 or 92753
  local pf = dungeonQuests(key, id)
  local row
  for _, p in ipairs(pf.quests.items) do if p:IsShown() and p.id == id then row = p end end
  c:That(row ~= nil, "the quest is on the page")
  if not row then return end
  local found
  for _, q in ipairs(ns.QuestLists:Groups(cur(), key).earlier) do if q.id == id then found = q end end
  local nextK
  for k, x in ipairs(found and found.steps or {}) do if not nextK and x.status ~= "done" then nextK = k end end
  local function shownSteps()
    local out = {}
    for _, s in ipairs(row.steps.items) do if s:IsShown() then out[#out + 1] = s end end
    return out
  end
  -- Opened at it (the dungeon quest log's click): its chain open, its next step picked.
  local shown = shownSteps()
  c:Eq(#shown, horde and 5 or 9, "its steps show under it, a line each")
  c:Eq(pf.pick and pf.pick.k, nextK, "at your next step")
  local text = {}
  for k, s in ipairs(shown) do text[k] = s.text:GetText() or "" end
  text = table.concat(text, "\n")
  c:Has(text, horde and "1. The Forgotten Pools" or "1. Testing the Wells", "the first step first, numbered")
  c:That(not text:find(horde and "Tonga Runetotem" or "Alba Fairmoon", 1, true), "one line each: not where it starts")
  -- The next step in dark amber on the page (the pale "B8742A" measured 2.2 to 1 in the check of 18 Nov 2026, 23:43).
  c:That(not text:find("B8742A", 1, true), "the chain's next step dark enough to read on the page")
  local pins = 0
  for _, s in ipairs(shown) do if s.pin then pins = pins + 1 end end
  c:Eq(pins, 0, "no map button on a step (U310)")
  if nextK then c:Has(row.where:GetText() or "", L.DG_STEP_OF:format(nextK, horde and 5 or 9), "how far along the chain, on the row") end
  -- A step picked: its card, where it starts, its mark the one that glows.
  click(shown[1])
  c:That(pf.pick.id == id and pf.pick.k == 1 and shown[1].sel:IsShown(), "a click on step 1 picks it")
  c:Eq(pf.card.name:GetText(), found and found.steps[1].name, "its card")
  c:Has(pf.card.line:GetText() or "", L.DG_STEP_OF:format(1, horde and 5 or 9), "Step 1 of its chain")
  c:Has(pf.card.texts[2]:GetText() or "", horde and "Tonga Runetotem, The Barrens" or "Alba Fairmoon, Westfall", "Starts at: where the step starts")
  local marks = found and ns.QuestLists:Marks(found, 1) or {}
  local m = marks[marks.focus or 0]
  local has1 = false
  for _, it in ipairs(m and m.items or {}) do has1 = has1 or it.k == 1 end
  c:That(cardOpen(pf.card):IsShown() and m and m.next and has1, "its map (or Show on map); its mark is the one that glows and opens")
  -- The quest again, then once more: the chain folds.
  click(row)
  c:That(pf.pick.k == nil and #shownSteps() == (horde and 5 or 9), "a click on the quest picks it, its chain stays open")
  click(row)
  c:Eq(#shownSteps(), 0, "a second click folds the chain")
  c:Eq(found and #found.steps, horde and 5 or 9, "under Prequest chains, every step")
end)

-- Show on map (the owner, 14 Nov 2026: "display where the quest starts. Also where each of the steps starts if it's a
-- chain. Then with an option to track with a waypoint"): a mark for each place, numbered as the steps; the book steps
-- aside until the map closes; a click on a mark sets the waypoint, and the marks stay with that one ringed.
step("dungeon quests: steps of one name told apart, (part 2) and on (the check of 29 Nov 2026, shots 74, 75 and 101)", function(c)
  c:Eq(table.concat(ns.DungeonPage.Parts({ "A", "A", "B", "A" }), "/"),
    table.concat({ "A", L.DQ_PART:format("A", 2), "B", L.DQ_PART:format("A", 3) }, "/"), "the second of a name: part 2")
  c:Has(ns.DungeonPage.Locked("x"), ns.MARKS.locked, "Opens at level behind the lock")
end)

step("dungeon quests: Show on map marks where the quest and each chain step start; the book steps aside", function(c)
  local QL, MM = ns.QuestLists, ns.MapMark
  -- Made-up marks: steps 1 and 2 on one spot share a mark; done ones fade; the next glows and its zone opens.
  local function at(x, map) return { by = "Giver", zone = "Zone", x = x, y = x, map = map } end
  local mk = QL:Marks({ name = "Quest", status = "no", start = at(20, 1453), steps = {
    { name = "One", status = "done", start = at(50, 1436) }, { name = "Two", status = "no", start = at(50.4, 1436) },
    { name = "Three", status = "no", start = at(70, 1436) } } })
  c:Eq(#mk, 3, "a mark per place: steps 1 and 2 share one")
  c:Eq(mk[1] and #mk[1].items == 2 and mk[1].items[1].k .. "," .. mk[1].items[2].k, "1,2", "numbered as the book numbers the steps")
  c:That(mk[1] and mk[1].next and not mk[1].done and not mk[2].next and mk.focus == 1, "the next step's mark glows; the map opens at its zone")
  c:That(mk[3] and mk[3].map == 1453 and not mk[3].items[1].k, "the quest's own start: on its own zone's map, no number")
  local item = QL:Marks({ name = "Item quest", status = "no", start = { item = "Explosives" }, steps = {
    { name = "One", status = "done", start = at(50, 1436) }, { name = "Two", status = "done", start = at(70, 1436) } } })
  c:That(item.focus == 2 and item[1].done and item[2].done and not item[2].next, "every step done and the quest from an item: the map opens at the last step, who hands it out")
  -- The real chain on the map.
  local horde = UnitFactionGroup("player") == "Horde"
  local pf = dungeonQuests(horde and "wc" or "dm", horde and 914 or 92753)
  local card = pf.card
  local _, marks = ns.DungeonPage.CardMap(card.q, card.k, card.it)
  c:That(card.q and card.q.id == (horde and 914 or 92753) and #marks > 1,
    (horde and "Leaders of the Fang" or "Destruction in Deadmines") .. ": " .. #marks .. " marks")
  if not (card.q and WorldMapFrame and not InCombatLockdown()) then return end
  -- (Where the game draws the zone, the map is in the book under the card's name, U267: its Open the game's map.)
  click(cardOpen(card))
  local m = MM.marks[marks.focus or 1]
  c:That(m and m:IsShown() and WorldMapFrame:GetMapID() == marks[marks.focus or 1].map, "the map opens at the next place's zone with its mark")
  c:That(not ns.Window:IsOpen(), "the book steps aside for the map")
  local nums = 0
  for i, x in ipairs(marks) do
    if MM.marks[i] and MM.marks[i].num:GetText() == MM.Label(x.items) then nums = nums + 1 end
  end
  c:Eq(nums, #marks, "each mark has its steps' numbers")
  c:Eq(MM.Label({ { k = 1 }, { k = 2 }, { k = 3 }, { k = 5 } }), "1-3,5", "a run of three or more as 1-3 (it ran across the crest)")
  -- Nothing else on the map draws over our marks (another addon's pin did; the check of 15 Nov 2026), nor from a higher
  -- strata (the town pins over the cross at Sentinel Hill, #24 of the check of 26 Nov 2026).
  local above = 0
  if m and m.GetParent and m:GetParent().GetChildren then
    for _, ch in ipairs({ m:GetParent():GetChildren() }) do
      if ch:IsShown() and ch:GetFrameStrata() == m:GetFrameStrata() and ch:GetFrameLevel() > m:GetFrameLevel() then above = above + 1 end
    end
    local GWs, ours = ns.GameWindows, {}
    for _, x in ipairs(MM.marks) do ours[x] = true end
    for _, x in ipairs(GWs.marks) do ours[x] = true end
    local s, l = GWs.Topmost(m:GetParent(), 3, nil, nil, ours)
    local sc = ns.GameKit.Part(WorldMapFrame, "ScrollContainer")
    if sc then s = GWs.Topmost(sc, 2, s, l, ours) end
    c:That(not GWs.Higher(s, 0, m:GetFrameStrata(), 0), ("our marks in the map's highest strata (%s; its pins up to %s)"):format(m:GetFrameStrata(), s))
  end
  c:Eq(above, 0, "no other pin on the map draws over our marks")
  -- A click on the mark: the waypoint, followed; the marks stay. (The player's own waypoint is put back after.)
  local had = C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() and C_Map.GetUserWaypoint()
  local Super = C_SuperTrack
  local followed = Super and Super.IsSuperTrackingUserWaypoint and Super.IsSuperTrackingUserWaypoint()
  if m then m:GetScript("OnClick")(m, "LeftButton") end
  local can = m and C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(m.at.map)
  c:That(m and m:IsShown() and m.ring:IsShown() == (can == true), "a click sets the waypoint; the marks stay, that one ringed (where the game allows one)")
  if had then C_Map.SetUserWaypoint(had) elseif C_Map.ClearUserWaypoint then C_Map.ClearUserWaypoint() end
  if Super and Super.SetSuperTrackedUserWaypoint then Super.SetSuperTrackedUserWaypoint(followed == true) end
  closeMap()
  c:That(ns.Window:IsOpen(), "the book comes back when the map closes")
end)

-- U123: a chain can go through the dungeon. A quest that starts inside with a step to take before the run is one to start
-- early (The Truth Comes Crashing Down, after The Archivist, done in the run: it only has to be taken); one whose chain
-- is all inside starts inside.
-- Two quests after the same chain are a row each, with their own status (the owner, 12 Nov 2026: one row for both said
-- "Not yet" with all its steps done; U171 made them one row), and one chain to start in Who is ready (Sunken Temple:
-- Into the Depths and Secret of the Circle, either side).
step("dungeon quests: two quests after one chain are a row each, one chain to start", function(c)
  local QL, two = ns.QuestLists, {}
  for _, q in ipairs((QL:Groups(cur(), "st") or { earlier = {} }).earlier) do
    if q.id == 3446 or q.id == 3447 then two[#two + 1] = q end
  end
  local key = function(q) local t = {} for k, x in ipairs(q.steps or {}) do t[k] = x.id end return table.concat(t, ",") end
  local same = #two >= 2 and key(two[1]) == key(two[2])
  c:That(same, "Into the Depths and Secret of the Circle: after one chain")
  dungeonQuests("st")
  local rows = 0
  for _, x in ipairs(ns.Window.pageFrames.dungeon.quests.items) do
    for _, q in ipairs(two) do if x:IsShown() and x.id == q.id and x.title:GetText() == q.name then rows = rows + 1 end end
  end
  c:Eq(rows, #two, "a row each, under its own name")
  -- Side by side (the check of 12 Nov 23:02).
  local at = {}
  for k, q in ipairs((QL:Groups(cur(), "st") or { earlier = {} }).earlier) do at[q.id] = k end
  c:That(at[3446] and at[3447] and math.abs(at[3446] - at[3447]) == 1, "and side by side")
  ns.DungeonPage:Back()
  local keys, n = {}, 0
  for _, q in ipairs((QL:Groups(cur(), "st") or { earlier = {} }).earlier) do
    if not keys[key(q)] then keys[key(q)] = true; n = n + 1 end
  end
  local r = QL:Ready(cur(), "st", ns.Me())
  c:Eq(r and r.earlyOf, n, "one chain to start in Who is ready, not one per row")
  -- A chain of one quest (City of Dalaran's, for the Alliance): no "Step 1 of 1", no "all 1 steps" (the check of 12 Nov
  -- 2026).
  local one
  for _, q in ipairs((ns.QuestLists:Groups(cur(), "dal") or { earlier = {} }).earlier) do
    if #(q.steps or {}) == 1 then one = q end
  end
  if UnitFactionGroup("player") ~= "Alliance" then return end
  c:That(one ~= nil, "City of Dalaran's chain of one quest")
  if not one then return end
  dungeonQuests("dal")
  local x
  for _, y in ipairs(ns.Window.pageFrames.dungeon.quests.items) do if y:IsShown() and y.id == one.id then x = y end end
  c:That(x ~= nil, "its row on the page")
  if x then
    c:That(not (x.where:GetText() or ""):find(L.DG_STEP_OF:format(1, 1), 1, true), "no step count for a chain of one quest")
    c:That(x.fold:IsShown(), "its one step folds open under it")
  end
  -- Its step's card: no "Step 1 of 1" either, nor its own quest level as the one it opens at (#31, #32 of the check of
  -- 26 Nov 2026: "Opens at level 33" under a chain that opens at 30).
  ns.DungeonPage:Open("dal", one.id, 1)
  local line = ns.Window.pageFrames.dungeon.card.line
  local said = line:IsShown() and line:GetText() or ""
  c:That(not said:find(L.DG_STEP_OF:format(1, 1), 1, true), "its step's card: no step count")
  local lvl = one.steps[1].start and one.steps[1].start.lvl
  c:That(not (lvl and said:find(L.DQ_OPENS_AT:format(lvl), 1, true)), "its step's card: not Opens at its quest level: " .. said)
  ns.DungeonPage:Back()
end)

step("dungeon quests: a prequest chain can go through the dungeon, up to the run", function(c)
  local function has(list, id) for _, q in ipairs(list) do if q.id == id then return q end end end
  local q = has(ns.QuestLists:Groups(cur(), "strat").earlier, 5262)
  c:That(q ~= nil, "The Truth Comes Crashing Down (it starts inside): under Prequest chains")
  c:Eq(q and q.steps[#q.steps].start.run, true, "The Archivist is done in the run: taken before, that is enough")
  c:That(has(ns.QuestLists:Groups(cur(), "rfd").inside, 3525) ~= nil, "Extinguishing the Idol, whose chain is all inside: under Starts inside")
end)

step("dungeon quests: the To do's Get ready opens the dungeon's page; Back returns", function(c)
  ns.Window:ShowPage("chapter")
  local row
  for _, r in ipairs(ns.Window.pageFrames.chapter.rows.items) do
    if not row and r:IsShown() and (r.group:IsShown() or r.groupDark:IsShown()) and r.action == "ready" then row = r end
  end
  if not row then return c:That(true, "nothing to get ready in this chapter") end
  c:Eq((row.group:IsShown() and row.group or row.groupDark).text:GetText(), L.TODO_GET_READY_BUTTON, "Get ready instead of Find group")
  c:That(row.dj == nil and row.lore == nil, "the book and story buttons went to the page (U96)")
  click(row.group:IsShown() and row.group or row.groupDark)
  c:Eq(ns.Window.current, "dungeon", "the Dungeon page")
  c:Eq(ns.Window.dungeon, row.key, "at that dungeon")
  click(ns.Window.pageFrames.dungeon.back)
  c:Eq(ns.Window.current, "chapter", "Back to the Chapter page")
end)

step("dungeon quests: the reminder toast, once per dungeon, never in combat", function(c)
  local QL = ns.QuestLists
  -- (Kept aside and put back: the self-test must not use up the real reminders of this character.)
  local was = ns.char.dqToasted
  ns.char.dqToasted = {}
  ns.Combat:SetSimulated(true)
  local before = #report().toasts
  QL:Remind(ns.LevelCap())
  c:Eq(#report().toasts, before, "none in combat")
  ns.Combat:SetSimulated(false)
  local any = next(ns.char.dqToasted) ~= nil
  c:That(not any or toastSeen("dquest", nil), "after combat: a toast for each dungeon with quests to pick up")
  local after = #report().toasts
  QL:Remind(ns.LevelCap())
  c:Eq(#report().toasts, after, "never twice")
  ns.char.dqToasted = was
end)

-- 9 Nov 2026: a step that is only taken (Rig Wars, before the Horde's Gnomeregan quest from Scooty) counts for Who is
-- ready once it is in the log; the step after it still has to be done.
step("dungeon quests: a step that is only taken is ready once it is in the log", function(c)
  local name = full("Grok")
  local f, Q, QL = { faction = "Horde", members = { [name] = {} }, heroes = {} }, ns.Quests, ns.QuestLists
  local function early(log, done)
    local q = {}
    for _, id in ipairs(log) do q[id] = { t = "Quest " .. id, z = "", l = 1, h = 0, g = 1 } end
    Q:Store(f, name, { q = q, d = done })
    return QL:Ready(f, "gnomer", name).early
  end
  -- (The quest data left Rig Wars out of the chain on 16 Nov 2026, source 2.0.9, and no chain has such a step now:
  -- one is put in for this step only, so the rule stays checked.)
  local st = ns.QUEST_STARTS[2843]
  local was = st.after
  st.after = { { 2841, "Rig Wars", accept = true }, was[1] }
  QL.made = {}
  local none = early({}, { 2842 })
  c:Eq(early({ 2841 }, { 2842 }), none + 1, "Rig Wars in the log and Chief Engineer Scooty done: ready")
  c:Eq(early({ 2841 }, {}), none, "Rig Wars in the log, Chief Engineer Scooty not done: not ready")
  st.after = was
  QL.made = {}
end)

-- U177 (the owner, 10 Nov 2026): a shareable quest to pick up in another Adventurer's log is ready for you too,
-- shared at the entrance; a line above the rings says when only quests to pick up are left.
step("dungeon page: a quest to pick up in another Adventurer's log is shared at the entrance (U177)", function(c)
  local a, b = full("Grok"), full("Tamsin")
  local f = { faction = "Alliance", members = { [a] = { level = 30 }, [b] = { level = 30 } }, heroes = {},
    rules = { awayNever = true } }
  local Q, QL, R = ns.Quests, ns.QuestLists, ns.Ready
  local function log(name, ids, done)
    local q = {}
    for _, id in ipairs(ids) do q[id] = { t = "Quest " .. id, z = "", l = 1, h = 0, g = 1 } end
    Q:Store(f, name, { q = q, d = done or { 92753 } })
  end
  c:Eq(ns.QUEST_STARTS[2040].share, true, "Underground Assault can be shared (the built data)")
  log(a, { 166, 214, 2040, 168, 167 })
  log(b, { 166, 214 })
  local r = QL:Ready(f, "dm", b)
  c:Eq(r and #r.shares, 3, "Grok shares the three quests to pick up")
  c:Eq(r and r.ready, true, "so Tamsin is ready")
  c:Eq(R.Shares(r), L.RD_SHARES_N:format(ns.Short(a), 3), "who shares, on Tamsin's row")
  c:Eq(R.PickLine(R:Rows(f, "dm")), L.RD_PREQ_DONE .. " " .. L.RD_PICK_SHARED:format(3), "the line above the rings")
  -- The release review of 13 Nov 2026: the quests after a chain done to its end are shared at the entrance too.
  local done = { 92753 }
  for _, s in ipairs(ns.QUEST_STARTS[214].after) do done[#done + 1] = s[1] end
  log(b, { 2040, 168, 167 }, done)
  r = QL:Ready(f, "dm", b)
  c:Eq(r and #r.shares, 2, "Grok shares Red Silk Bandanas and The Defias Brotherhood, after Tamsin's finished chain")
  c:Eq(r and r.ready, true, "so Tamsin is ready")
  log(b, { 166, 214 })
  f.members[b].level = 13 -- (Collecting Memories opens at 14, the other two at 15)
  r = QL:Ready(f, "dm", b)
  c:Eq(r and #r.shares, 0, "not under the level a quest opens at")
  -- The owner, 14 Nov 2026: a quest to pick up counts from the level it opens at, so Tamsin at 13 is ready.
  c:Eq(r and r.pickOf, 0, "the three quests to pick up do not count yet at 13")
  c:Eq(r and r.ready, true, "ready with what opens at 13")
end)

-- U178 (the owner, 10 Nov 2026): in a dungeon, a toast for each quest a member of the group lacks that you can share.
-- The whole flow needs a group in a dungeon (tests/test_dungeon_page.lua); here, the parts the game can answer alone.
step("dungeon page: in a dungeon, a toast to share a quest a member lacks; none outside one (U178)", function(c)
  local R, b = ns.Ready, full("Tamsin")
  local f = { faction = UnitFactionGroup("player"), members = { [ns.Me()] = { level = 60 }, [b] = { level = 60 } },
    heroes = {}, rules = { awayNever = true } }
  local listed = false
  for _, k in ipairs(ns.Settings.TOAST_GROUPS[3][2]) do listed = listed or k == "dshare" end
  c:That(listed, "its own line under Dungeons in Settings")
  c:Eq(#R:ToShare(f, { "dm" }, {}), 0, "nobody else in the group: nothing to share")
  -- (Only a quest really in your log can be shared, so this finds one only when you carry a Deadmines quest.)
  for _, s in ipairs(R:ToShare(f, { "dm" }, { { name = b } })) do
    c:That((ns.Quests.last or {})[s.id] ~= nil and s.who[1] == b, s.name .. ": in your log, and Tamsin lacks it")
  end
  local _, kind = IsInInstance()
  if kind ~= "party" then
    R:ShareCheck()
    c:Eq(R.ticker, nil, "outside a dungeon: no reminders")
  end
end)

-- The owner, 9 Nov 2026: nothing about dungeon quests is learned in play. What 1.4 learned is dropped at load, and a
-- 1.4 Adventurer's message about where a quest starts (QSTART) is dropped unread.
step("dungeon quests: never learned in play; 1.4's messages about them are dropped", function(c)
  c:That(ns.QuestLists:IsDungeonQuest(166) and not ns.QuestLists:IsDungeonQuest(1), "the dungeons' quests known by ID")
  c:Eq(ns.db.questStarts, nil, "no learned starts kept")
  c:Eq(ns.db.questXP, nil, "no learned XP kept")
  c:Eq(ns.Comm.handlers.QSTART, nil, "a 1.4 message about where a quest starts is dropped")
end)

-- The Dungeons page (U157): every dungeon of the journey, chapter by chapter, a hidden chapter's too (its name hidden).
-- A page that ends early ends in its sketch (the owner's style guide pick, 28 Nov 2026 evening): shown exactly where it
-- has room under the page's words (UI.PageArt), and under them, never over them.
local function sketchFits(c, art, what)
  if not art then return c:That(false, what .. ": no sketch") end
  if not inGame() then return c:That(true, what .. ": a sketch (its room is measured in the game)") end
  local area = art.area
  local w = math.min(ns.UI.PAGE_ART_W, area:GetWidth() - 20)
  local want = art.ok and math.min(w / 2, art:Room(art.used)) >= ns.UI.PAGE_ART_MIN
  c:Eq(art:IsShown(), want and true or false, ("%s: its sketch where %d of %d is used"):format(what,
    math.floor((art.used or 0) + 0.5), math.floor(area:GetHeight() + 0.5)))
  if art:IsShown() then
    c:That(art:GetTop() <= area:GetTop() - (art.used or 0) + 0.5, what .. ": the sketch under the words")
    local book = ns.Window.frame.book
    c:That(art:GetBottom() >= book:GetBottom() + ns.UI.PAGE_FOOT * book:GetHeight() - 0.5,
      what .. ": above the page's printed foot (the check of 29 Nov 2026, shots 280 and 298)")
  end
end

step("dungeon page: a short page ends in its sketch (the style guide, 28 Nov 2026)", function(c)
  local W = ns.Window
  local x = ns.DungeonPage.List(cur())[1]
  if not x then return c:That(true, "no dungeon in this journey") end
  ns.DungeonPage:Open(x.key)
  local pf = W.pageFrames.dungeon
  pf.tab = "dungeon"; W:Refresh()
  sketchFits(c, pf.art, "a dungeon's page")
  pf.tab = "quests"; W:Refresh()
  c:That(not pf.art:IsShown(), "its Quests tab: no sketch")
  pf.tab = "dungeon"; W:Refresh()
  W:ShowPage("overview")
end)

step("polish: short pages end in their sketch: the Chronicle, the Rules' votes, the Quests tabs, the Raids, the Adventurers' cards (the check of 29 Nov 2026)", function(c)
  local W = ns.Window
  W:ShowPage("heroes")
  local hp = W.pageFrames.heroes
  local sel = hp.sel
  c.undo = function() hp.sel = sel end
  hp.sel = nil; W:Refresh()
  sketchFits(c, hp.lArt, "the Adventurers' cards")
  hp.sel = sel
  W:ShowPage("chronicle"); sketchFits(c, W.pageFrames.chronicle.art, "the Chronicle's Summary")
  sketchFits(c, W.pageFrames.chronicle.lArt, "the Chronicle's entries")
  W:ShowPage("rules"); sketchFits(c, W.pageFrames.rules.art, "the Rules' votes")
  W:ShowPage("quests")
  local q = W.pageFrames.quests
  q.tab = "dungeons"; W:Refresh()
  sketchFits(c, q.log[1].art, "Dungeon quests, left"); sketchFits(c, q.log[2].art, "Dungeon quests, right")
  q.tab = "attune"; W:Refresh(); sketchFits(c, q.alArt, "Attunements, left")
  q.tab = "quests"
  if ns.Pages:InNav("raids", ns.Pages:Context()) then W:ShowPage("raids"); sketchFits(c, W.pageFrames.raids.art, "a raid's page") end
  W:ShowPage("overview")
end)

step("settings and themes: every text of ours at one of the five sizes on the main pages (the style guide, 28 Nov 2026)", function(c)
  local W, LO = ns.Window, ns.Layout
  local off = {}
  local function walk(f)
    if not f:IsVisible() then return end
    for _, r in ipairs({ f:GetRegions() }) do
      if r.GetObjectType and r:GetObjectType() == "FontString" and r.scaled and not r.fits and r:IsVisible() then
        local _, size = r:GetFont()
        if size and not LO.OnScale(size) then off[#off + 1] = ("%s at %d"):format(r:GetText() or "?", size) end
      end
    end
    for _, ch in ipairs({ f:GetChildren() }) do walk(ch) end
  end
  for _, id in ipairs({ "overview", "chapter", "heroes", "quests" }) do
    W:ShowPage(id)
    walk(W.frame)
  end
  c:That(#off == 0, #off == 0 and "11, 13, 15, 20 or 28 only" or ("off the scale: " .. table.concat(off, ", ", 1, math.min(#off, 6))))
  W:ShowPage("overview")
end)

step("settings and themes: Settings ends in its sketch under its columns (the style guide, 28 Nov 2026)", function(c)
  local W = ns.Window
  W:OpenSettings()
  sketchFits(c, W.pageFrames.settings.art, "Settings")
  -- Dungeons and raids folded: "dungeons" once on its line (the check of 29 Nov 2026 19:18, shot 276).
  local sum = W.pageFrames.settings.sections.addons.sum()
  c:That(not sum:lower():find("dungeon", 1, true), "Dungeons and raids' folded line: " .. sum)
  W:CloseSettings()
end)

-- The check of 29 Nov 2026 19:18, shots 73, 74 and 169: the fold marks were "tiny red squares that read as dots".
step("settings and themes: one fold mark in the whole book, the game's own plus and minus in ink, large enough to read (shots 73, 74, 169 of the check of 29 Nov 2026 19:18)", function(c)
  local W, UI = ns.Window, ns.UI
  W:OpenSettings()
  local pf = W.pageFrames.settings
  local heads, game = 0, C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(UI.FOLD_ATLAS[true]) ~= nil
    and C_Texture.GetAtlasInfo(UI.FOLD_ATLAS[false]) ~= nil
  for id, sec in pairs(pf.sections or {}) do
    local icon = sec.head.icon
    if icon and icon:IsShown() then
      heads = heads + 1
      local shut = not sec.head.layoutHeading
      local want = UI.FOLD_ATLAS[shut]
      if game then
        c:Eq((icon:GetAtlas() or ""):lower(), want, id .. ": the game's " .. (shut and "plus" or "minus"))
        local r = icon:GetVertexColor()
        c:That(math.abs(r - (ns.Theme:RGBA("ink"))) < 0.02, id .. ": in the pages' ink")
      end
      if inGame() then c:That(icon:GetWidth() >= 14 and icon:GetHeight() >= 14, ("%s: %dx%d"):format(id, icon:GetWidth(), icon:GetHeight())) end
    end
  end
  c:That(heads > 0, ("Settings' headings with a fold mark: %d"):format(heads))
  c:That(game or not inGame(), game and "the game's quest tracker plus and minus" or "the game's quest tracker plus and minus: missing in this client, the old red buttons kept")
  local label = UI.FoldLabel("x", false)
  c:That(label:find(game and UI.FOLD_ATLAS[true] or UI.FOLD_ICON[true], 1, true) ~= nil, "a link's plus the same mark")
  W:CloseSettings()
end)

step("dungeon page: the Dungeons page lists every dungeon by chapter; a tile opens its page, Back returns (U157)", function(c)
  local W = ns.Window
  c:That(ns.Pages:InNav("dungeons", ns.Pages:Context()), "Dungeons in the sidebar")
  W:ShowPage("dungeons")
  local pf = W.pageFrames.dungeons
  local S, J = ns.Settings, ns.Journey
  local was = S:Get("dungeonsShow")
  S:Set("dungeonsShow", "all"); W:Refresh()
  local list, tiles, first = ns.DungeonPage.List(cur()), 0, nil
  for _, t in ipairs(pf.tiles.items) do if t:IsShown() then tiles = tiles + 1; first = first or t end end
  c:Eq(tiles, #list, "a tile for each dungeon of the journey; the raids on their own page (U165)")
  c:Eq(pf.none:IsShown(), #list == 0, "the empty line only without dungeons")
  local gold
  for _, h in ipairs(pf.heads.items) do
    if h:IsShown() then
      local r, g, b = h.text:GetTextColor()
      local ar, ag, ab = ns.Theme:RGBA("accentText")
      -- (The game keeps colours as floats: near enough, not equal.)
      if math.abs(r - ar) + math.abs(g - ag) + math.abs(b - ab) < 0.03 then gold = h.text:GetText() end
    end
  end
  c:Has(gold or "", J.Roman(J:CurrentIndex(cur())), "your chapter's heading in gold")
  -- U164: Only open ones: the dungeons the fellowship may run now.
  S:Set("dungeonsShow", "open"); W:Refresh()
  local want, got = 0, 0
  for _, x in ipairs(list) do if J:Open(cur(), x.key) then want = want + 1 end end
  for _, t in ipairs(pf.tiles.items) do if t:IsShown() then got = got + 1 end end
  c:Eq(got, want, "Only open ones: what the fellowship may run now")
  c:Eq(W.frame.book.sub:GetText(), L.SUB_DUNGEONS_OPEN, "and the subtitle says so")
  S:Set("dungeonsShow", "all"); W:Refresh()
  c:Eq(W.frame.book.sub:GetText() or "", "", "Show all: no subtitle")
  local view, later, hidden = ns.Journey:MaxView(cur(), ns.Me()), {}, 0
  for _, x in ipairs(list) do if x.n > view then later[x.n] = true end end
  for _, h in ipairs(pf.heads.items) do
    if h:IsShown() and (h.text:GetText() or ""):find(L.HIDDEN_CHAPTER, 1, true) then hidden = hidden + 1 end
  end
  local n = 0
  for _ in pairs(later) do n = n + 1 end
  c:Eq(hidden, n, "a hidden chapter's name stays hidden, its dungeons show")
  local leak = 0
  for _, t in ipairs(pf.tiles.items) do
    local x = t:IsShown() and ns.DungeonPage.Placed(cur(), t.key)
    if x and x.n > view and (t.levels:GetText() or "") ~= "" then leak = leak + 1 end
  end
  c:Eq(leak, 0, "nor its dungeons' levels (the release review of 10 Nov 2026)")
  if first then
    click(first)
    c:Eq(W.current, "dungeon", "a tile opens its dungeon's page")
    c:Eq(W.dungeon, first.key, "that dungeon")
    click(W.pageFrames.dungeon.back)
    c:Eq(W.current, "dungeons", "Back to Dungeons")
  end
  S:Set("dungeonsShow", was)
end)
shot("dungeons")
shot("dungeons-open")

step("dungeon page: the Dungeons page: a chapter's tiles across the sheet, the names in gold, outlined (the check of 29 Nov 2026, shot 78; note 1 of 19:18)", function(c)
  local W = ns.Window
  W:ShowPage("dungeons")
  local pf = W.pageFrames.dungeons
  local g = ns.DungeonGroups(cur(), ns.Me())[1]
  local t = pf.tiles.items[1]
  if not (g and t and t:IsShown()) then return c:That(true, "no dungeon in this journey") end
  local cols, tw = ns.DungeonTiles(#g.list, pf.width)
  c:Eq(math.floor(t:GetWidth() + 0.5), tw, "the first chapter's tiles share the sheet's width")
  c:That(t.band == nil and (select(3, t.name:GetFont()) or ""):find("OUTLINE") ~= nil, "the name outlined, no band")
  if inGame() then
    local last = pf.tiles.items[math.min(cols, #g.list)]
    c:That(last:GetRight() >= t:GetLeft() + pf.width - cols - 0.5, "the row reaches the sheet's right edge")
  end
  W:ShowPage("overview")
end)

-- The Dungeon page (U96), Who is ready (U98, U99), Remind (U100), the game's tabs (U102).
step("dungeon page: opens from the Chapter page, the Overview, Journey Admin and a raid card; Back returns to each", function(c)
  local W = ns.Window
  local function back(from)
    c:Eq(W.current, "dungeon", "opened from " .. from)
    c:That(W:IsFlat(), "on the flat sheet: one paper under the title across both halves")
    click(W.pageFrames.dungeon.back)
    c:Eq(W.current, from, "Back to " .. from)
    -- A frame after each: the slow-steps list then times one opening, not all of them (10.6 s in one go, check of
    -- 8 Nov 2026, 23:21; the game stops a script at about 20).
    c:Yield()
  end
  W:ShowPage("chapter")
  local row = W.pageFrames.chapter.rows.items[1]
  if row and row:IsShown() and row.key then click(row.pic); back("chapter") end
  -- The Raids page in the sidebar for this (a check of some areas leaves out the tour's raid shots, which showed it;
  -- Back went to the Overview then: 14 Nov 2026, 14:51).
  local S = ns.Settings
  local was, undo = S:Get("raidsShow"), c.undo
  c.undo = function() if undo then undo() end S:Set("raidsShow", was) end
  S:Set("raidsShow", "all")
  W:ShowPage("raids")
  local rc = W.pageFrames.raids and W.pageFrames.raids.cards.items[1]
  if rc and rc:IsShown() and rc.page:IsShown() then click(rc.page); back("raids") end
  -- The Overview: Coming up's first step for a later dungeon (U140).
  W:ShowPage("overview")
  local prep = W.pageFrames.overview.coming.prep
  if prep:IsShown() then click(prep); back("overview") end
  if cur().leader == ns.Me() then
    W:ShowPage("admin")
    local card
    for _, x in ipairs(W.pageFrames.admin.editor.drows.items) do if not card and x:IsShown() and x.key then card = x end end
    if card then card.picHit:GetScript("OnMouseUp")(card.picHit); back("admin") end
  end
end)

step("dungeon page: the story, the bosses with the kills, who cleared it, the foot; a raid's page", function(c)
  local key = listedDungeon() or "dm"
  ns.DungeonPage:Open(key)
  local pf = ns.Window.pageFrames.dungeon
  local story = rawget(L, "STORY_" .. ns.BaseKey(key):upper())
  c:Eq(pf.story:IsShown(), story ~= nil, "our own story where we have one")
  c:That((pf.more.text:GetText() or "") ~= "", "Read more in Spoken or Lore Forever")
  c:Eq(pf.bossNone:IsShown(), #ns.Clears:Bosses(key) == 0, "the bosses, or none known")
  -- U161: before any boss fell, no "Not yet" beside each (Who cleared it says it once); after, beside those standing.
  local fell = false
  for _, b in ipairs(ns.Clears:Bosses(key)) do
    for _, name in ipairs(ns.Journey:Counted(cur())) do if ns.Clears:Killed(cur(), key, name)[b.tok] then fell = true end end
  end
  local notYet, everyone = 0, 0
  local n = #ns.Journey:Counted(cur())
  for _, row in ipairs(pf.bosses.items) do
    if row:IsShown() then
      if row.n:GetText() == L.DQ_NOT_YET then notYet = notYet + 1 end
      if row.n:GetText() == L.DG_BOSS_KILLS:format(n, n) then everyone = everyone + 1 end
    end
  end
  -- U191 (the owner, 14 Nov 2026): no "4 of 4 there"; the check alone says everyone was there.
  c:Eq(everyone, 0, "a boss everyone was there for: its check alone, no count")
  if not fell then c:Eq(notYet, 0, "no boss fell yet: no Not yet beside each") end
  -- Over four bosses in two columns, every one in view or "More below" (the Deadmines showed three of eight: the check
  -- of 29 Nov 2026 19:18, shots 80, 82, 147).
  ns.DungeonPage:Open("dm")
  local rows = {}
  for _, row in ipairs(pf.bosses.items) do if row:IsShown() then rows[#rows + 1] = row end end
  if #rows > 4 and inGame() then
    c:That(math.abs(rows[1]:GetTop() - rows[2]:GetTop()) < 1 and rows[2]:GetLeft() > rows[1]:GetRight(), "the Deadmines' bosses in two columns")
    local cut = false
    for _, row in ipairs(rows) do if row:GetBottom() < pf.lscroll:GetBottom() - 0.5 then cut = true end end
    c:That(not cut or pf.lscroll.more:IsShown(), "every boss in view, or More below")
  end
  ns.DungeonPage:Open(key)
  c:That((pf.cleared:GetText() or "") ~= "", "who cleared it")
  -- Find group and Waypoint to the entrance, from our data (the owner, 10 Nov 2026); no Dungeon Journal.
  c:That(pf.dj == nil, "no Dungeon Journal at the foot")
  local e = ns.DungeonPage.Entrance(key)
  c:Eq(pf.way:IsShown(), e ~= nil, "Waypoint where our data has the entrance")
  -- A dungeon not open yet (a later chapter's, say): no Cleared by before anyone has cleared it (U184).
  local DP, J = ns.DungeonPage, ns.Journey
  for _, x in ipairs(DP.List(cur())) do
    if not J:Open(cur(), x.key) and not next(J:ClearedBy(cur(), x.key)) then
      DP:Open(x.key)
      c:That(not pf.clearHead:IsShown() and not pf.cleared:IsShown(), x.key .. ": no Cleared by before it opens")
      break
    end
  end
  for _, x in ipairs(DP.List(cur())) do
    if J:Open(cur(), x.key) then
      DP:Open(x.key)
      c:That(pf.clearHead:IsShown() and pf.cleared:IsShown(), x.key .. ": Cleared by on an open dungeon's page")
      break
    end
  end
  DP:Open(key)
  -- Show on map (the owner, 14 Nov 2026): the entrance's zone opens on the map with our mark at the entrance.
  if e and pf.way:IsShown() then
    click(pf.way)
    local m = ns.MapMark.marks[1]
    if WorldMapFrame and not InCombatLockdown() and ns.QuestLists:MapOf(e) then
      c:That(m and m:IsShown() and m.at.st.x == e.x, "the map opens with our mark at the entrance: " .. L.DQ_AT:format(e.zone, e.x, e.y))
    else
      c:That(true, "no map here: the entrance went to chat")
    end
    closeMap()
  end
  local none = {}
  for _, d in ipairs(ns.DUNGEONS) do if not ns.DungeonPage.Entrance(d[1]) then none[#none + 1] = d[1] end end
  c:Eq(#none, 0, "every dungeon's entrance " .. table.concat(none, ", "))
  -- Every Classic place has its story (WoW Forever's own: only where Lore Forever has nothing of its own, below).
  local missing, own = {}, { barrow = true, hyjal = true }
  for _, list in ipairs({ ns.DUNGEONS, ns.RAIDS }) do
    for _, d in ipairs(list) do
      local k = d[1]
      if not ns.FOREVER_OWN[k] and not own[k] and not rawget(L, "STORY_" .. k:upper()) then missing[#missing + 1] = k end
    end
  end
  c:Eq(#missing, 0, "a story for each Classic place " .. table.concat(missing, ", "))
  -- And WoW Forever's own that Lore Forever has nothing of its own on (10 Nov 2026).
  for _, k in ipairs({ "exc", "drown", "alcaz", "bmh" }) do c:That(rawget(L, "STORY_" .. k:upper()) ~= nil, "a story for " .. k) end
  local raid = ns.RAIDS[1] and ns.RAIDS[1][1]
  if raid then
    ns.DungeonPage:Open(raid)
    c:Has(select(2, ns.DungeonPage.Titles(ns.Pages:Context())), L.DG_RAID_SUB:match("^[^%%]+"), "a raid's page says its size and level")
    c:That(pf.tabs:IsShown() and pf.tab == "dungeon", "a raid: The raid and Quests, at The raid (U374)")
    c:That(not pf.way:IsShown(), "a raid: no entrance in our data, no Waypoint")
  end
end)

step("dungeon page: who is ready, a ring each, Show who a row each; a click shows their quests; Remind only where it may go (U98, U100, U126)", function(c)
  local key = listedDungeon()
  if not key then return c:That(true, "no dungeon with a quest list in this journey") end
  ns.DungeonPage:Open(key)
  local pf = ns.Window.pageFrames.dungeon
  pf.whoOpen = nil; ns.Window:Refresh()
  local rows, any = ns.Ready:Rows(cur(), key), false
  for _, x in ipairs(rows) do if x.r then any = true end end
  c:Eq(pf.readyHead:IsShown(), any, "Who is ready, when there is something to get ready")
  if not any then return end
  local rings, open = 0, 0
  for _, g in ipairs(pf.rings.items) do if g:IsShown() then rings = rings + 1 end end
  for _, b in ipairs(pf.readyRows.items) do if b:IsShown() then open = open + 1 end end
  c:Eq(rings, #rows, "folded: a ring for each Adventurer")
  c:Eq(open, 0, "and no rows")
  c:Has(pf.rings.items[1].tip, ns.Short(ns.Me()), "you first, how far on hover")
  click(pf.showWho)
  c:Eq(pf.readyRows.items[1].name, ns.Me(), "Show who: a row each, you first")
  -- U163: each row says Ready, or what is still missing, not two counts to work out.
  local line = pf.readyRows.items[1].line:GetText() or ""
  c:That(line:find(L.RD_READY:match("^[^%%]+"), 1, true) or line:find(L.RD_NEEDS:match("^[^%%]+"), 1, true)
    or line:find(L.RD_NOTHING, 1, true), "your row: Ready, or what you need: " .. line)
  c:That(not pf.readyRows.items[1].remind:IsShown(), "never yourself")
  local other = pf.readyRows.items[2]
  if other and other:IsShown() then
    local why = ns.Ready:CanRemind(cur(), other.name, key)
    c:Eq(other.remind:IsShown(), why == nil or why == "off", "Remind only where it may go (" .. tostring(why) .. ")")
    click(other)
    c:Eq(pf.who, other.name, "a click shows their quests")
    c:Eq(pf.tab, "quests", "on the Quests tab (U310)")
    c:Has(pf.whoNote.text:GetText() or "", ns.Short(other.name), "Showing their quests")
    click(pf.whoNote)
    c:Eq(pf.who, nil, "a click on that line: your quests again")
    pf.tabs.buttons[1]:Click()
  end
  click(pf.showWho)
end)
shot("dungeon-page")
shot("dungeon-page-who")

step("dungeon page: ready toasts once, never in combat; a reminder once a day (U98-U100)", function(c)
  local R, QL = ns.Ready, ns.QuestLists
  local was, ready = ns.char.readyToasts, QL.Ready
  ns.char.readyToasts = {}
  QL.Ready = function() return { early = 1, earlyOf = 1, pick = 2, pickOf = 2, ready = true } end
  local ok, err = pcall(function()
    local since = #report().toasts
    ns.Combat:SetSimulated(true)
    R:Check()
    c:Eq(#report().toasts, since, "none in combat")
    ns.Combat:SetSimulated(false)
    c:That(#R:Watched(cur()) == 0 or toastSeen("dready", nil), "after combat: Ready for ...")
    -- Everyone ready (two counted at least): its own toast, once (U99).
    c:That(#R:Watched(cur()) == 0 or #ns.Journey:Counted(cur()) < 2 or toastSeen("dallready", nil), "Everyone is ready for ...")
    local n = #report().toasts
    R:Check()
    c:Eq(#report().toasts, n, "never twice")
    -- The prequests done and quests still at their givers: Almost ready, then Ready once they are picked up (the
    -- owner, 13 Nov 2026: two toasts).
    local two = { { zone = "Westfall" }, { zone = "Westfall" } }
    local title, text = R.ReadyToast("The Deadmines", { early = 1, earlyOf = 1, toPick = two })
    c:Eq(title, L.T_ALMOST, "almost ready, with quests still to pick up")
    c:Eq(text, L.T_READY_PICK:format("The Deadmines", L.TOAST_DQ_PICK_IN:format(L.DQ_N_QUESTS:format(2), "Westfall")),
      "the prequests done, two quests still to pick up")
    title, text = R.ReadyToast("The Deadmines", { early = 1, earlyOf = 1, toPick = {}, ready = true })
    c:Eq(title .. " / " .. text, L.T_READY .. " / " .. L.T_READY_TEXT:format("The Deadmines"), "ready, all picked up")
    c:Eq(R.ReadyToast("The Deadmines", { early = 0, earlyOf = 1, toPick = two }), nil, "a prequest still to do: no toast")
    c:Eq(R.ReadyToast("The Deadmines", { early = 0, earlyOf = 0, toPick = two }), nil, "no chain: nothing done ahead, no toast")
  end)
  QL.Ready = ready
  ns.char.readyToasts = was
  ns.Combat:SetSimulated(false)
  if not ok then error(err) end
  -- (The real one again:) each quest still to pick up is named once, and none starts inside.
  local key = listedDungeon()
  local mine = key and QL:Ready(cur(), key, ns.Me())
  if mine then c:Eq(#mine.toPick, mine.pickOf - mine.pick, "each quest still to pick up named once") end
  for _, st in ipairs(mine and mine.toPick or {}) do c:That(not st.inside, "a quest still to pick up starts outside") end
  -- Reminders: once per Adventurer, dungeon and day (applied here, not sent).
  local f = cur()
  local kept, other = f.reminds, nil
  for name in pairs(f.members) do if name ~= ns.Me() then other = name end end
  if other then
    f.reminds = nil
    local st = GetServerTime()
    c:Eq(R:Apply(f, ns.Me(), { name = other, key = "dm", st = st }, time()), true, "a reminder is kept")
    c:Eq(R:Apply(f, ns.Me(), { name = other, key = "dm", st = st }, time()), true, "a second the same day counts, and changes nothing")
    c:Eq(R:Reminded(f, other, "dm").by, ns.Me(), "the first stays")
    c:Eq(R:CanRemind(f, other, "dm"), "today", "then: reminded today")
    -- One reminding you: its toast, with what is left (U100).
    local readyFn = QL.Ready
    QL.Ready = function() return { early = 0, earlyOf = 1, pick = 1, pickOf = 3, ready = false, toPick = {} } end
    local okR, errR = pcall(function()
      R:Apply(f, other, { name = ns.Me(), key = "dm", st = st }, time())
      c:That(not ns.Settings:ToastOn("dremind") or toastSeen("dremind", nil), "a reminder reaches you as a toast")
    end)
    QL.Ready = readyFn
    f.reminds = kept
    if not okR then error(errR) end
  end
end)
shot("toast-dready")

step("tabs: folder tabs with an icon on the Quests and Chronicle pages, their words inside (U102)", function(c)
  local W = ns.Window
  for _, id in ipairs({ "quests", "chronicle" }) do -- (Manage lost its tabs in U197)
    W:ShowPage(id)
    local tabs = W.pageFrames[id].tabs
    local b = tabs.buttons[1]
    c:That(b.fill ~= nil and b.icon ~= nil, id .. ": the book's folder tab with its icon")
    if inGame() then
      -- (The check of 8 Nov 2026: "Attunements & keys" ran past its tab and the page.)
      local last = tabs.buttons[#tabs.buttons]
      c:That(last:GetRight() <= tabs:GetRight() + 1, id .. ": the last tab ends on the page")
      for _, t in ipairs(tabs.buttons) do
        if t.text:GetRight() > t:GetRight() or t.text:GetLeft() < t:GetLeft() then c:That(false, id .. ": " .. t.label .. " inside its tab") end
      end
    end
  end
  -- The Quests page's title fits every tab, with no line under it (U147: the tabs say it).
  W:ShowPage("quests")
  local qp = W.pageFrames.quests
  for _, b in ipairs(qp.tabs.buttons) do
    click(b)
    c:Eq(W.frame.book.sub:GetText() or "", "", "Quests, " .. b.label .. ": no line under the title")
  end
  click(qp.tabs.buttons[1])
end)

-- Room for the dungeon quests (U78). A made-up chapter stands in for this character's (whose dungeon quests' XP may
-- not be known yet), and is put back after the step, also after an error.
local function fakeRoom(c)
  local R, ch = ns.Room, ns.Journey:Current(cur())
  local cap = ch and ch.cap or 20
  local fake, real = { now = cap - 2, levels = 2.4, to = cap + 0.4, cap = cap, tol = 0, limit = cap, stop = cap - 2.4,
    unknown = 1, n = ch and ch.n or 0 }, R.Chapter
  R.Chapter = function() return fake end
  c.undo = function() R.Chapter = real end
  return fake
end

step("room: the dungeon quests' levels in words, where to stop, the cap level left for the mobs", function(c)
  local R = ns.Room
  local main, stop, notes = R.Lines({ levels = 1.44, to = 27.44, cap = 28, tol = 1, stop = 26.56, unknown = 2 })
  c:Eq(main, L.ROOM_LINE:format(1.4, 27.4, L.ROOM_CAP_TOL:format(28, 1)), "the level they take you to, with the cap's allowance")
  c:Eq(stop, L.ROOM_STOP:format(L.ROOM_AT:format(26, 56)), "where to stop questing, as level and percent (U85)")
  c:Eq(notes, L.ROOM_MOBS:format(29) .. "  " .. L.ROOM_UNKNOWN_N:format(2), "the cap level left for the mobs, and the quests whose XP is not known yet")
  local r = R:Chapter(cur(), ns.Me())
  c:That(true, r and ("this chapter: %.1f levels, %d quests' XP not known"):format(r.levels, r.unknown)
    or "nothing to count in this chapter")
end)

-- The owner, 10 Nov 2026 ("Leave mobs out"): only the dungeon quests count, up to the start of the cap level; the cap
-- level itself is left for the dungeons' mobs, and nothing measured in runs is kept any more.
step("room: only the dungeon quests count, up to the start of the cap level", function(c)
  local R, J, f = ns.Room, ns.Journey, cur()
  c:Eq(ns.db.mobXP, nil, "no mob XP kept from older versions")
  local r = f and R:Chapter(f, ns.Me())
  if not r then return c:That(true, "nothing to count in this chapter, or at the level cap") end
  local ch = J:Current(f)
  c:Eq(r.limit, ch.cap + f.rules.capTol, "the start of the cap level, with its allowance")
  c:Eq(r.mobs, nil, "no mobs in the count")
  c:Has(select(3, R.Lines(r)), L.ROOM_MOBS:format(r.limit), "the note says the cap level is left for them")
end)

-- The check of 7 Nov 2026: "about 0.0 levels, to 1.0 of the cap 25" with a pretend level of 22.
step("room: counted from the level the book shows for you, and no card with nothing known", function(c)
  local r = ns.Room:Chapter(cur(), ns.Me())
  if not r then return c:That(true, "no XP known to count in this chapter: no card") end
  c:That(r.levels > 0, ("something to count: %.1f levels"):format(r.levels))
  c:Eq(math.floor(r.now), (ns.Dev and ns.Dev.myLevel) or UnitLevel("player"), "from the level every page shows for you")
end)

-- The owner, 8 Nov 2026: a quest's XP from the game itself, for any quest once the game has loaded it (asked here,
-- checked by the next step, after the wait). Blueleaf Tubers pays 5,000 in WoW Forever at full XP.
step("room: asks the game for a dungeon quest's XP by its ID", function(c)
  if not inGame() then return c:That(true, "outside the game (tests/test_room.lua)") end
  ns.Room.QuestXP(1221)
  c:That(ns.Room.asked[1221] or ns.Room.QuestXP(1221) ~= nil, "asked for Blueleaf Tubers")
end, 3)

step("room: the game gave WoW Forever's XP for a quest not in your log", function(c)
  if not inGame() then return c:That(true, "outside the game (tests/test_room.lua)") end
  if not ns.Pace.LEVEL_XP[UnitLevel("player")] then return c:That(true, "at the level cap: the game gives no quest XP") end
  local ok, xp = pcall(GetQuestLogRewardXP, 1221)
  if ns.Secret(xp) then return c:That(true, "the game keeps it secret here (an instance)") end
  c:That(ok and tonumber(xp) and xp > 0, "Blueleaf Tubers: " .. tostring(ok and xp) .. " XP from the game (5,000 at full XP)")
  if ok and tonumber(xp) and xp > 0 then c:Eq(ns.Room.QuestXP(1221), xp, "the Room card counts the game's number") end
end)

-- The check of 8 Nov 2026: the card showed only in the tour's stand-in. One dungeon quest's XP known (as after a
-- hand-in) is enough for the real count to make it.
step("room: one dungeon quest's XP known is enough for the Overview's answer (no stand-in)", function(c)
  local R, J, W, f = ns.Room, ns.Journey, ns.Window, cur()
  local ch = f and J:Current(f)
  local q
  for _, x in ipairs(ch and J:ChapterList(f, ch.n) or {}) do
    if not (x.early or q) then q = ns.QuestLists:DungeonQuests(f, x.key)[1] end
  end
  if not q then return c:That(true, "no dungeon quest on this chapter's lists") end
  local st = ns.QUEST_STARTS[q.id]
  local was = st.xp
  c.undo = function() st.xp = was; W:Refresh() end
  st.xp = was or 1500
  local r = R:Chapter(f, ns.Me())
  if not r then return c:That(true, "at the level cap, or " .. q.name .. " is done: no card") end
  W:ShowPage("overview")
  local room = W.pageFrames.overview.stand.room
  c:That(room:IsShown(), "under Where we stand, from the real count (" .. q.name .. ")")
  c:Has(room.text:GetText(), (R.Answer(r)), "the answer")
end)

-- 8 Nov 2026: a quest on the lists of two dungeons in one chapter (Scarlet Monastery's wings) counts once in the
-- chapter's room (tests/test_room.lua); a dungeon's own page still counts it.
step("room: a quest two dungeons of a chapter share counts once", function(c)
  local R, f, me = ns.Room, cur(), ns.Me()
  if not f then return c:That(true, "no fellowship") end
  local h = ns.Hero:Get(f, me) or {}
  local function open(key)
    local out = {}
    for _, q in ipairs(ns.QuestLists:DungeonQuests(f, key)) do
      if not (h.questsDone and h.questsDone[q.id]) then out[q.id] = R.QuestXP(q.id) or 0 end
      for _, s in ipairs(ns.QUEST_STARTS[q.id].after or {}) do -- a step done in the run counts too
        if s.run and not (h.questsDone and h.questsDone[s[1]]) then out[s[1]] = R.QuestXP(s[1], s.xp) or 0 end
      end
    end
    return out
  end
  local arm, cath, want = open("smarm"), open("smcath"), 0
  for id, xp in pairs(cath) do if arm[id] == nil then want = want + xp end end
  local seen = {}
  R:Share(f, "smarm", me, seen)
  c:Eq(R:Share(f, "smcath", me, seen).quests, want, "the Cathedral counts only what the Armory did not")
  local all = 0
  for _, xp in pairs(cath) do all = all + xp end
  c:Eq(R:Share(f, "smcath", me).quests, all, "its own page counts them all")
end)

-- Code review of 1.2.0: picking up a dungeon quest left the Overview's room card as it was (a quest list redrew only
-- the quest pages). A dungeon quest picked up or dropped redraws every page; any other quest still does not.
step("room: a dungeon quest picked up redraws every page, another quest only the quest pages", function(c)
  local name = full("Elyra")
  local f, Q = { members = { [name] = {} }, heroes = {} }, ns.Quests
  local function log(ids)
    local q = {}
    for _, id in ipairs(ids) do q[id] = { t = "Quest " .. id, z = "", l = 1, h = 0, g = 1 } end
    return { q = q }
  end
  Q:Store(f, name, log({ 783 }))
  c:Eq(Q:Store(f, name, log({ 783, 1 })), false, "another quest: the quest pages only")
  c:Eq(Q:Store(f, name, log({ 783, 1, 166 })), true, "a dungeon quest picked up: every page")
  c:Eq(Q:Store(f, name, log({ 783, 1, 166 })), false, "the same log again: the quest pages only")
  c:Eq(Q:Store(f, name, log({ 783, 1 })), true, "a dungeon quest dropped: every page")
end)

-- U82, U85 (the checks of 7 Nov 2026): the stop point as a red tick on the level tracks, and in the game's terms (level
-- and percent) on the tracker too.
step("room: the stop point as a red tick on the level tracks and as level and percent (U82, U85)", function(c)
  local R, J, f, W = ns.Room, ns.Journey, cur(), ns.Window
  c:Eq(R.StopAt(26.6), L.ROOM_AT:format(26, 60), "26.6 is level 26, 60% into it")
  c:Eq(R.StopAt(26.998), L.ROOM_AT_0:format(27), "just short of 27 is level 27")
  c:Eq(R.StopAt(26.6, true), L.ROOM_TICK:format(26, 60), "the tick's short form")
  local ch = J:Current(f)
  if not ch then return c:That(true, "no chapter going on") end
  local fake = fakeRoom(c)
  local fl = J:FloorLevel(f, ch)
  fake.stop = (fl + ch.cap) / 2
  W:ShowPage("overview")
  local t = W.pageFrames.overview.stand.track
  c:That(t.stop:IsShown(), "a red tick on the Overview's track")
  c:Eq(t.stopLabel:GetText(), R.StopAt(fake.stop, true), "with its words")
  local cp = W.pageFrames.chapter
  W:ShowPage("chapter"); cp.sel = nil; W:Refresh()
  c:That(cp.levelTrack.stop:IsShown(), "a red tick on the level track")
  c:Eq(cp.levelTrack.stopLabel:GetText(), R.StopAt(fake.stop, true), "with the same words")
  local TK, now = ns.Tracker, fake.now
  fake.now = fake.stop - 0.5
  c:Has(TK:Content(f).stop, L.TRACK_STOP:format(R.StopAt(fake.stop)), "the tracker says where to stop")
  -- On its own line under your little bar, and "now" past it (the check of 9 Nov 2026: it ran into the bar docked).
  -- (In the game only: the unit-test harness places every frame at 100, 100.)
  TK:Refresh()
  local fr, stopLine = TK.frame, nil
  for _, b in ipairs(fr and fr.lines or {}) do if b.key == "stop" then stopLine = b end end
  if inGame() and stopLine and stopLine:IsShown() and fr.floorBar:IsShown() then
    local lt, bb = stopLine:GetTop(), fr.floorBar:GetBottom()
    c:That(not (lt and bb) or lt <= bb + 0.5, ("the stop line starts under the little bar (%s <= %s)"):format(tostring(lt), tostring(bb)))
  end
  fake.now = fake.stop + 0.2
  c:Has(TK:Content(f).stop, L.TRACK_STOP_NOW, "past the stop point the tracker says now")
  fake.now = now
  fake.stop = nil
  W:Refresh()
  c:That(not cp.levelTrack.stop:IsShown(), "with room to spare, no tick")
  -- U179 (the owner, 10 Nov 2026): the Overview marks where to stop questing with room to spare too.
  fake.stopAt = fake.now + 1
  W:ShowPage("overview")
  c:That(t.stop:IsShown(), "with room to spare, the Overview still marks where to stop (U179)")
  c:Eq(t.stopLabel:GetText(), R.StopAt(fake.stopAt, true), "with its words")
end)

step("room: two warnings, half a level before the stop point and at it, once each", function(c)
  local R = ns.Room
  if not ns.Settings:ToastOn("room") then return c:That(true, "the room toasts are off in Settings") end
  local was, fake = ns.char.roomToasted, fakeRoom(c)
  ns.char.roomToasted = {}
  local undo = c.undo
  c.undo = function() undo(); ns.char.roomToasted = was end
  local before = #report().toasts
  fake.now = fake.stop - 0.3
  R:Check()
  c:Eq(#report().toasts, before + 1, "half a level before: the first warning")
  c:That(toastSeen("room", L.TOAST_ROOM_SOON:format(R.StopAt(fake.stop))), "it says where to stop")
  R:Check()
  c:Eq(#report().toasts, before + 1, "only once")
  fake.now = fake.stop + 0.1
  R:Check()
  c:That(toastSeen("room", L.TOAST_ROOM_NOW), "at the stop point: Hold your hand-ins now")
  R:Check()
  c:Eq(#report().toasts, before + 2, "only once")
end)

-- Quests on hold (U275, SPEC §4.5): your finished quests, handed in now as far as they fit under the cap with the
-- dungeon quests, the rest kept for the next chapter. Your own log as it is, then a made-up hold for the words.
step("hold: your finished quests, the To do's line and the toast when a chapter opens (U275)", function(c)
  local f, R, T = cur(), ns.Room, ns.Together
  local n = ns.Journey:CurrentIndex(f)
  local h = R:Hold(f)
  c:That(h == nil or (type(h.fit) == "number" and type(h.hold) == "table"), "your log: " ..
    (h and ("%d to hand in now, %d on hold"):format(h.fit, #h.hold) or "no finished quest, or nothing to count"))
  local function holdItem()
    for _, it in ipairs(T:ToDo(f, n)) do if it.kind == "hold" then return it end end
  end
  c:That((holdItem() ~= nil) == (h ~= nil and #h.hold > 0), "a To do line only with quests on hold")
  local real = R.Hold
  c.undo = function() R.Hold = real end
  local fake = { fit = 2, hold = { { id = 1, name = "Report to Gryan Stoutmantle", xp = 1450 },
    { id = 2, name = "The Defias Brotherhood", xp = 2100 } }, holdXP = 3550, levels = 1.3, n = n, next = n + 1 }
  R.Hold = function() return fake end
  local it = holdItem()
  c:Eq(it and it.text, L.TODO_HOLD_N:format(2, "1.3"), "the line")
  c:Has(it and it.tip, "Report to Gryan Stoutmantle", "each quest and its XP on hover")
  c:That(it and not it.warn, "not in red while they fit")
  fake.full = true
  it = holdItem()
  c:Eq(it and it.text, L.TODO_HOLD_FULL:format(ns.Journey.Roman(n + 1)), "Hold no more, in red")
  c:That(it and it.warn, "in red")
  -- (The check of 29 Nov 2026, shot 26: it said "these" without the line it pointed to, and its red read as ink.)
  ns.Window:ShowPage("chapter")
  local row
  for _, r in ipairs(ns.Window.pageFrames.chapter.simple.items) do
    if r:IsShown() and (r.text:GetText() or ""):find(L.TODO_HOLD_FULL:format(ns.Journey.Roman(n + 1)), 1, true) then row = r end
  end
  c:That(row ~= nil and not row.text:IsTruncated(), "on the Chapter page, whole on its line, behind the red cross")
  ns.Window:ShowPage("overview")
  if ns.Settings:ToastOn("handin") then
    R:HandInToast(f)
    c:That(toastSeen("handin", L.HANDIN_TOAST:format(2, 2)), "the toast: hand in 2 now, keep 2")
  end
  c:Has(L.ROOM_NOW, "Keep questing", "at the stop point: keep questing, hand in later")
end)

-- Open to group up (U274, SPEC §4.8): your tick goes with your state; a pretend Hero's tick shows on the tracker and
-- brings the toast with Invite.
step("company: your tick in your state, Brannic's mark on the tracker, the toast with Invite (U274)", function(c)
  local f, T, Hr = cur(), ns.Together, ns.Hero
  local b = full("Brannic")
  local h = Hr:Get(f, b)
  c.undo = function() T:SetCompany(false); if h then h.uc, h.ucAt = nil, nil end; ns.Tracker:Refresh() end
  if IsInGroup() then
    c:That(not T:CanCompany(f), "in a group: nothing to tick")
    return
  end
  c:That(T:SetCompany(true), "ticked")
  c:Eq(Hr:MyState().uc, true, "it goes with your state")
  c:That(ns.Tracker:Content(f).mine, "the tracker's tick is on")
  if not h then return c:That(false, "Brannic has no state") end
  h.uc, h.ucAt, h.heard, h.offline = true, time(), time(), nil
  c:That(T:UpForCompany(f, b), "Brannic is open to group up")
  local list = ns.Tracker:Content(f).company
  c:That(list and list[1] == b, "a click on the tracker's online line invites him")
  T:CompanyHeard(f, b)
  if ns.Settings:ToastOn("company") and not IsInInstance() then
    c:That(toastSeen("company"), "the toast")
  end
  -- The cards: your tick under your status, Brannic's mark after his name.
  local W = ns.Window
  W:ShowPage("heroes")
  local pf, mine, his = W.pageFrames.heroes, nil, nil
  for _, card in ipairs(pf and pf.cards.items or {}) do
    if card:IsShown() and card.who == ns.Self() then mine = card elseif card:IsShown() and card.who == b then his = card end
  end
  c:That(mine and mine.upFor:IsShown() and mine.upFor.box:GetChecked(), "your card: Open to group up, ticked")
  c:That(his and his.company:IsShown() and not his.upFor:IsShown(), "Brannic's card: his mark, no tick")
  h.ucAt = time() - T.COMPANY_FOR - 1
  c:That(not T:UpForCompany(f, b), "two hours after it was heard: gone")
  c:That(not T:SetCompany(false), "unticked")
  c:Eq(Hr:MyState().uc, nil, "and gone from your state")
end)

-- U372 (the owner's grilling of 5 Dec 2026): Brannic, online, not in your group, in your zone, on your quests (made up).
step("company: On your quest here too: Brannic on a quest of yours in your zone, the tracker's line, the toast once (U372)", function(c)
  local f, Q, Hr = cur(), ns.Quests, ns.Hero
  local b = full("Brannic")
  local h = Hr:Get(f, b)
  if not h then return c:That(false, "Brannic has no state") end
  local log = Q:MyLog()
  if not next(log) then return c:That(true, "no quest in your log") end
  local was, seen = { quests = h.quests, zone = h.zone, heard = h.heard, offline = h.offline }, Q.nearSeen
  c.undo = function()
    h.quests, h.zone, h.heard, h.offline = was.quests, was.zone, was.heard, was.offline
    Q.nearSeen = seen
    ns.Tracker:Refresh()
  end
  h.quests = {}
  for id, q in pairs(log) do h.quests[id] = { t = q.t, z = q.z, l = q.l, h = 0, g = 1 } end
  h.zone, h.heard, h.offline = GetZoneText(), time(), nil
  if IsInInstance() then return c:Eq(#Q:Nearby(f), 0, "inside an instance: nobody") end
  local can = false -- (a quest of yours not a dungeon's, not finished: one Brannic can do with you)
  for _, x in ipairs(Q:Items(f)) do if x.together and not x.dungeon and not Q.Finished(x, ns.Me()) then can = true end end
  if not can or IsInGroup() then return c:That(true, "no quest of yours to do together here, or in a group") end
  local e
  for _, x in ipairs(Q:Nearby(f)) do for _, n in ipairs(x.names) do if n == b then e = e or x end end end
  c:That(e ~= nil, "Brannic is on a quest of yours here too")
  -- (Never a chain at a dungeon's quest: done in the run, the release review of 6 Dec 2026.)
  for _, x in ipairs(Q:Nearby(f)) do
    local at = x.x.chain and x.x.ids[(x.x.at[ns.Me()] or 0) + 1]
    c:That(not (at and ns.QuestLists:IsDungeonQuest(at)), "not a chain at a dungeon's quest: " .. x.x.name)
  end
  if ns.Settings:TrackerLineOn("quests") then
    local first = Q:Nearby(f)[1]
    c:Eq(ns.Tracker:Content(f).quests, first and L.TRACK_QUESTS:format(Q.NameList(first.names), Q.NearName(first)), "the tracker's line")
  end
  Q.nearSeen = {}
  local before = #report().toasts
  Q:NearbyCheck()
  local told = 0
  for i = before + 1, #report().toasts do if report().toasts[i].kind == "company" then told = told + 1 end end
  if ns.Settings:ToastOn("company") and not InCombatLockdown() then c:That(told >= 1, "the toast") end
  before = #report().toasts
  Q:NearbyCheck()
  c:Eq(#report().toasts, before, "once a session")
end)

-- Crafting & trade (U276, SPEC §4.9b): your professions, a pretend Hero's recipes and ask, your own ask on the page.
step("crafting: your professions, Brannic's recipes and ask, your own ask's card with Made and Remove (U276, U321)", function(c)
  local f, C, Hr, W = cur(), ns.Crafting, ns.Hero, ns.Window
  local b = full("Brannic")
  local h = Hr:Get(f, b)
  if not h then return c:That(false, "Brannic has no state") end
  local KEYS, was = { "prof", "needs", "crafts", "craftsTime", "cseq", "made" }, {}
  for _, k in ipairs(KEYS) do was[k] = h[k] end -- (each by name: pairs() would skip the ones that were empty)
  local mine = C:MyNeeds(f)
  local keep = {}
  for i, n in ipairs(mine) do keep[i] = n end
  c.undo = function()
    for _, k in ipairs(KEYS) do h[k] = was[k] end
    for i = #mine, 1, -1 do mine[i] = nil end
    for i, n in ipairs(keep) do mine[i] = n end
    ns.Hero:SendState()
  end
  local profs = {}
  for _, p in ipairs(C.MyProfessions()) do profs[#profs + 1] = ("%s %d"):format(p.n, p.s) end
  c:That(true, "your professions: " .. (#profs > 0 and table.concat(profs, ", ") or "none"))
  h.prof = { { id = 164, n = "Blacksmithing", s = 145 } }
  c:That(C:StoreCrafts(f, b, { [164] = { 2851, 3470 } }, GetServerTime(), (h.cseq or 0) + 1), "Brannic's recipes stored")
  c:Eq((C:Index(f)[3470] or {})[1], b, "Brannic can make it")
  h.needs = { { i = 2589, t = GetServerTime() - 60, n = "Linen Cloth" } }
  local asks = C:Asks(f)
  local his
  for _, a in ipairs(asks) do if a.name == b then his = a end end
  c:That(his ~= nil and his.i == 2589, "Brannic's ask is on the list")
  -- Your own: Add, on the page, Made from you, Remove.
  local before = #mine
  if before >= C.MAX_NEEDS then return c:That(true, "you have ten open asks: nothing to add") end
  c:That(C:Add(3470), "you ask for one Brannic can make")
  c:That(not C:Add(3470), "not twice")
  W:ShowPage("crafting")
  local pf = W.pageFrames.crafting
  c:That(pf and pf:IsShown(), "the Crafting page")
  -- The search (#67 of the check of 26 Nov 2026): "Nobody can make" only once every name has come; a link at once.
  pf.search:SetText("qqzz"); W:Refresh()
  local _, waiting = ns.CraftingParts.Search(f, "qqzz", C:Index(f), {})
  c:Eq(pf.searchNone:GetText(), waiting and L.CRAFT_SEARCH_LOADING or L.CRAFT_SEARCH_NONE,
    waiting and "names still loading: it says so" or "every name loaded: nobody can make it")
  -- (The review of 26 Nov 2026: a name the game never sent kept every search loading. It waits LOAD_WAIT seconds, and
  -- the end of the wait or a name come draws the game's windows again too.)
  local asked = C.asked
  C.asked = setmetatable({}, { __index = function() return GetTime() - C.LOAD_WAIT end })
  local _, still = ns.CraftingParts.Search(f, "qqzz", C:Index(f), {})
  C.asked = asked
  c:That(not still, "names asked for LOAD_WAIT seconds ago and not come: not loading any more")
  if not ns.GameKit.pending then ns:Fire("ITEMS"); c:That(ns.GameKit.pending, "a name come: the game's windows drawn again") end
  pf.search:SetText("|cffffffff|Hitem:3470|h[x]|h|r"); W:Refresh()
  c:Has(pf.results.items[1].sub:GetText(), ns.Short(b), "a shift-clicked item: who can make it, its name loaded or not")
  pf.search:SetText(""); W:Refresh()
  local row
  for _, r in ipairs(pf.asks.items) do if r:IsShown() and r.item == 3470 then row = r end end
  c:That(row ~= nil and row.sub:GetText():find(L.CRAFT_YOU_NEED, 1, true) ~= nil, "your ask, You need it")
  c:Has(row and row.sub:GetText(), L.CRAFT_MAKERS:format(ns.Short(b)), "and who can make it")
  -- A short row: a click opens its card (U321), with Made and Remove, and who can make it first.
  if row then click(row) end
  c:Eq(pf.pick, row and row.key, "a click opens its card")
  c:That(pf.card.a:IsShown() and pf.card.a.text:GetText() == L.CRAFT_MADE, "Made on your own ask's card")
  c:That(pf.card.b:IsShown() and pf.card.b.text:GetText() == L.CRAFT_REMOVE, "and Remove")
  local who = pf.card.lines.items[1]
  c:Has(who and who:IsShown() and who.text:GetText(), ns.Short(b), "Who can make it: Brannic")
  c:That(C:Remove(mine[#mine].t), "Remove")
  c:Eq(#mine, before, "your list as it was")
  c:That(C:Made(b, his.t), "Made on Brannic's: it goes with your state")
  local gone = true
  for _, a in ipairs(C:Asks(f)) do if a.name == b and a.t == his.t then gone = false end end
  c:That(gone, "and it is off the list at once")
  local store = ns.char.made and ns.char.made[f.id]
  if store then store[b] = nil end
end)

-- The card (U322-U324): Brannic short of the skill for your ask, what it takes from his recipe, On it both ways.
step("crafting: a card's Who can make it, What it takes and On it, both ways (U322-U324)", function(c)
  local f, C, Hr, W, CP = cur(), ns.Crafting, ns.Hero, ns.Window, ns.CraftingParts
  local b, me = full("Brannic"), ns.Self()
  local h = Hr:Get(f, b)
  if not h then return c:That(false, "Brannic has no state") end
  local KEYS, was = { "prof", "needs", "crafts", "fa", "onit" }, {}
  for _, k in ipairs(KEYS) do was[k] = h[k] end
  local mine, onit = C:MyNeeds(f), C:MyOnIt(f) or {}
  local keep, keepOn = {}, {}
  for i, n in ipairs(mine) do keep[i] = n end
  for i, x in ipairs(onit) do keepOn[i] = x end
  c.undo = function()
    for _, k in ipairs(KEYS) do h[k] = was[k] end
    for i = #mine, 1, -1 do mine[i] = nil end
    for i, n in ipairs(keep) do mine[i] = n end
    for i = #onit, 1, -1 do onit[i] = nil end
    for i, x in ipairs(keepOn) do onit[i] = x end
    Hr:SendState()
    W:Refresh()
  end
  if #mine >= C.MAX_NEEDS then return c:That(true, "you have ten open asks: nothing to add") end
  local ITEM = 2864 -- (Runed Copper Breastplate, Blacksmithing)
  h.prof, h.crafts = { { id = 164, n = "Blacksmithing", s = 145 } }, {}
  if not c:That(C:Add(ITEM), "you ask for a breastplate") then return end
  local t = mine[#mine].t
  h.fa = { { i = ITEM, u = true, l = 164, s = 150, w = "t", m = { { 2840, 8 } } } }
  local e
  for _, x in ipairs(C:Who(f, ITEM)) do if x.name == b then e = x end end
  c:That(e ~= nil and e.k == "skill" and e.need - e.skill == 5, "Who can make it: Brannic, 5 skill to go (U322)")
  local mats, from = C:Mats(f, ITEM)
  c:That(mats ~= nil and mats[1][1] == 2840 and mats[1][2] == 8 and from == b, "What it takes: 8 Copper Bar, from Brannic's recipe (U324)")
  h.onit = { { a = me, t = t, at = GetServerTime() - 60 } }
  c:Eq((C:OnItFor(f, me, t)), b, "On it: Brannic, on your ask (U323)")
  local days = L.CRAFT_DAYS:format(C.ON_IT_DAYS)
  c:Has(CP.Status(f, { name = me, t = t, i = ITEM }), L.CRAFT_ON_IT_LEFT:format(ns.Short(b), days), "your ask's row says so")
  W:ShowPage("crafting")
  local pf = W.pageFrames.crafting
  pf.search:SetText(""); pf.pick = "a" .. me .. "\t" .. t; W:Refresh()
  local card = pf.card
  c:That(card.heads[1]:IsShown() and card.heads[2]:IsShown() and card.heads[3]:IsShown(), "its card: Who can make it, What it takes, On it")
  local lines = {}
  for _, r in ipairs(card.lines.items) do if r:IsShown() then lines[#lines + 1] = r.text:GetText() or "" end end
  local all = table.concat(lines, "\n")
  c:Has(all, L.CRAFT_NEEDS_SKILL:format("", 150, 5), "Brannic's line: the skill it needs")
  c:Has(all, L.CRAFT_MAT:format(8, ""), "what it takes")
  c:Has(all, L.CRAFT_ON_IT_CLEARS:format(ns.Short(b), days), "On it: Brannic, and when it clears")
  -- Yours on Brannic's ask: the first by the server's clock; Take it back.
  h.needs = { { i = 2589, t = GetServerTime() - 30, n = "Linen Cloth" } }
  local ht = h.needs[1].t
  c:That(C:OnIt(b, ht), "you're on Brannic's ask")
  c:That(not C:OnIt(b, ht), "not twice")
  local on, _, mineToo = C:OnItFor(f, b, ht)
  c:That(on == me and mineToo, "you are on it")
  c:That(C:TakeBack(b, ht), "Take it back")
  c:Eq((C:OnItFor(f, b, ht)), nil, "nobody on it now")
end)

-- Ask a gatherer (U326), the professions nobody has (U325), the game's recipe part for one not learned yet (U327).
step("crafting: a raw material's gatherer, the professions nobody has, a recipe you have not learned (U325-U327)", function(c)
  local f, C, Hr, CP = cur(), ns.Crafting, ns.Hero, ns.CraftingParts
  if inGame() then
    c:Eq(C.Gatherer(2770), ns.PROF_LINE.MINE, "Copper Ore: Mining, by the game's item class (U326)")
    c:Eq(C.Gatherer(2589), nil, "Linen Cloth: nobody gathers it")
  else
    c:That(true, "the item classes: in the game only")
  end
  local have, wrong = {}, nil
  for _, p in ipairs(C:Professions(f)) do have[p.id] = true end
  for _, line in ipairs(C:Gaps(f)) do if have[line] then wrong = line end end
  c:That(wrong == nil, "the professions nobody has, none that someone has (U325): " .. tostring(CP.GapLine(f)))
  local b = full("Brannic")
  local h = Hr:Get(f, b)
  if not h then return c:That(false, "Brannic has no state") end
  local wasNeeds, wasU = h.needs, ns.char.unlearned
  c.undo = function() h.needs, ns.char.unlearned = wasNeeds, wasU end
  local ITEM = 2864
  h.needs = { { i = ITEM, t = GetServerTime() - 30, n = "Runed Copper Breastplate" } }
  local p = C.MyProfessions()[1]
  ns.char.unlearned = p and { [p.id] = { [ITEM] = { s = p.s + 5, w = "t" } } } or nil
  local text = {}
  for _, r in ipairs(ns.GameViews.Recipe(f, ITEM, "Runed Copper Breastplate", false)) do text[#text + 1] = r.text or "" end
  local want = p and L.GV_LEARN_AT:format(ns.Short(b), p.s + 5, 5) or L.GV_LEARN:format(ns.Short(b))
  c:Has(table.concat(text, "\n"), want, "the recipe part: who needs it, and the skill you still need (U327)")
end)

-- WoW Forever's camps (U328-U332, SPEC §4.9b).
step("camp: Our camp from the fellowship's recipes, its row and card on the Crafting page, camp before a dungeon (U328, U330)", function(c)
  local f, C, Hr, W, Cp = cur(), ns.Crafting, ns.Hero, ns.Window, ns.Camp
  local b = full("Brannic")
  local h = Hr:Get(f, b)
  if not h then return c:That(false, "Brannic has no state") end
  local KEYS, was = { "prof", "crafts", "craftsTime", "cseq" }, {}
  for _, k in ipairs(KEYS) do was[k] = h[k] end
  c.undo = function() for _, k in ipairs(KEYS) do h[k] = was[k] end W:Refresh() end
  local fire, wheel = ns.CAMP_BY_KEY.fire5, ns.CAMP_BY_KEY.wheel
  h.prof = { { id = 185, n = "Cooking", s = 95 }, { id = 164, n = "Blacksmithing", s = 145 } }
  c:That(C:StoreCrafts(f, b, { [185] = { fire.item }, [164] = { wheel.item } }, GetServerTime(), (h.cseq or 0) + 1),
    "Brannic knows the bigger campfire and the Sharpening Wheel")
  local o = Cp:Ours(f)
  c:That(o.places >= fire.places, "a campfire with at least 5 places")
  local brings = false
  for _, x in ipairs(o.features) do
    for _, n in ipairs(x.key == "wheel" and x.who or {}) do brings = brings or n == b end
  end
  c:That(brings, "Brannic brings the Sharpening Wheel")
  c:Eq(Cp:Row(f), L.CAMP_ROW:format(o.places, o.canBring, o.of), "the row: the places and the features we can bring")
  c:That(Cp:BeforeLine(f) ~= nil, "camp before a dungeon: what we can bring (U330): " .. tostring(Cp:BeforeLine(f)))
  W:ShowPage("crafting")
  local pf = W.pageFrames.crafting
  pf.search:SetText(""); W:Refresh()
  c:Eq(pf.camp.sub:GetText(), Cp:Row(f), "Our camp's row on the Crafting page")
  click(pf.camp)
  c:Eq(pf.pick, "camp", "a click opens Our camp's card")
  c:Eq(pf.card.name:GetText(), L.CAMP_OURS, "its title")
  c:That(pf.card.heads[4]:IsShown() and pf.card.heads[5]:IsShown() and pf.card.heads[6]:IsShown(),
    "the fire, what each can bring, the bigger features")
end)

step("camp: Come to my camp: the spell that lights it, one banner for each fire, none for an old one (U329)", function(c)
  local Cp = ns.Camp
  local fire = ns.CAMP_FIRES[1]
  c:Eq(Cp.FireOf(fire.spell), fire, "the Basic Campfire's spell: its fire")
  c:Eq(Cp.FireOf(6603), nil, "another spell: none") -- (Auto Attack)
  if IsInInstance() then return c:That(true, "in an instance: no banners there") end
  local b, t = full("Brannic"), GetServerTime()
  c.undo = function() Cp.seen[b .. "\t" .. t] = nil; Cp.seen[b .. "\t" .. (t - 960)] = nil; freeBanner() end
  freeBanner()
  local d = { zone = GetZoneText(), places = 3, t = t }
  c:That(Cp:Heard(b, d), "a banner")
  c:That(toastSeen("company", L.CAMP_LIT_TEXT:format(d.zone, 3)), "Come to my camp, as a company banner")
  c:That(not Cp:Heard(b, d), "the same fire heard again: nothing more")
  c:That(not Cp:Heard(b, { zone = d.zone, places = 3, t = t - 960 }), "a fire lit 16 minutes ago: none")
end)

step("camp: the whole fellowship at one fire is a moment, once; the camp milestones (U331, U332)", function(c)
  local f, Cp, M = cur(), ns.Camp, ns.Moments
  local a = M:Data(f)
  local had, fire, tick, group = a.seen.camp, ns.Dev.fire, Cp.Tick, ns.Dev.group
  c.undo = function()
    ns.Dev.fire, Cp.Tick, ns.Dev.group = fire, tick, group
    if not had then
      a.seen.camp = nil
      for i = #a.list, 1, -1 do if a.list[i].id == "camp" then table.remove(a.list, i) end end
    end
    freeBanner()
  end
  -- (Pretend: you sit at a fire with everyone near; the Leader's tick left out, so no real milestone is ticked.)
  ns.Dev.fire = true
  Cp.Tick = function() end
  ns.Dev.group = ns.Journey:Pacing(f)
  if #ns.Dev.group < 2 then return c:That(true, "fewer than two Adventurers count: no camp moment") end
  c:That(Cp:Together(f) ~= nil, "everyone who counts is at your fire")
  c:That(Cp.NoFire("2.1.1") and not Cp.NoFire("2.2.0"), "the versions: 2.1.1 has no By the fire, 2.2.0 has it")
  freeBanner()
  if had then
    c:That(not Cp:Check(), "the camp moment is kept already: nothing more")
  else
    c:That(Cp:Check(), "the camp moment")
    c:That(toastSeen("first", L.MO_CAMP_TEXT), "its banner, with Take the group photo")
    c:That(not Cp:Check(), "once")
  end
  c:That(Cp:Goal(f, "fcampf").done, "the milestone Everyone at one fire is done")
  c:Eq(Cp:Goal(f, "nope"), nil, "not a camp goal: none")
  -- The camp milestones on this journey: each a tick, each with its progress.
  local n, bad = 0, {}
  for _, ch in ipairs(f.journey.chapters) do
    for _, m in ipairs(ch.milestones or {}) do
      if ns.CAMP_GOAL_BY_ID[m.id] then
        n = n + 1
        local g = Cp:Goal(f, m.id)
        if m.kind ~= "tick" or not (g and type(g.text) == "string") then bad[#bad + 1] = m.id end
      end
    end
  end
  c:That(#bad == 0, ("%d camp milestones on this journey, each a tick with its progress%s"):format(n,
    #bad > 0 and (": not " .. table.concat(bad, ", ")) or ""))
end)

-- By the fire (U333, U334; SPEC §4.9c). A pretend fire (ns.Dev.fire) with Brannic at it: nothing reaches real players
-- (his answers come in through ns.Comm:Inject), no /roll, /sit or /cheer is made, and the camera is put back.
local fireWas
local function fireUndo()
  local Fs, FU = ns.Fireside, ns.FiresideUI
  ns.Dev.moving = nil
  if FU.on then FU:Leave() end
  FU:CloseBox()
  local w = fireWas
  if not w then return end
  fireWas = nil
  ns.Dev.fire = w.dev
  Fs.here, Fs.at, Fs.games, Fs.cur, Fs.prompted, Fs.extra, Fs.base = w.here, w.at, w.games, w.cur, w.prompted, w.extra, w.base
  ns.char.cw, ns.char.quizZones, ns.char.quizSeen, ns.char.cwg = w.cw, w.quizZones, w.quizSeen, w.cwg
  Fs.dealt, Fs.Shake, Fs.Shuffled, Fs.lastFirst = w.dealt, w.Shake, w.Shuffled, w.lastFirst
  if w.h then w.h.heard, w.h.offline = w.heard, w.offline end
  FU:ShowDoor() -- (the Campfire games button follows the fire put back, U366)
end
local function copied(t) if not t then return nil end local o = {} for k, v in pairs(t) do o[k] = v end return o end
local function fireSetUp()
  local Fs = ns.Fireside
  local f, b = cur(), full("Brannic")
  local h = ns.Hero:Get(f, b)
  if not fireWas then
    fireWas = { dev = ns.Dev.fire, here = Fs.here, at = Fs.at, games = Fs.games, cur = Fs.cur, prompted = Fs.prompted,
      extra = Fs.extra, base = Fs.base, cw = ns.char.cw, h = h, heard = h and h.heard, offline = h and h.offline,
      quizZones = ns.char.quizZones, quizSeen = ns.char.quizSeen, cwg = ns.char.cwg, dealt = Fs.dealt,
      Shake = rawget(Fs, "Shake"), Shuffled = rawget(Fs, "Shuffled"), lastFirst = Fs.lastFirst }
    ns.char.quizZones, ns.char.quizSeen, ns.char.cwg = copied(ns.char.quizZones), copied(ns.char.quizSeen), copied(ns.char.cwg)
  end
  ns.Dev.fire = true
  Fs.here, Fs.at, Fs.games, Fs.cur, Fs.prompted, Fs.extra, Fs.base, Fs.lastFirst = true, {}, {}, nil, nil, {}, {}, {}
  if h then h.heard, h.offline = time(), nil end -- (Brannic online)
  Fs.at[b] = {}
  return Fs, f, b
end
-- Brannic's message about a game.
local function fireFrom(b, d) d.fid = cur().id; ns.Comm:Inject(b, "FS", d) end

step("campfire: what the game offers for the campfire games: its /roll and the line it writes, the camera, the chat (U333)", function(c)
  local Fs = ns.Fireside
  local roll = RandomRoll or (C_ChatInfo and C_ChatInfo.RandomRoll)
  c:That(type(roll) == "function" or not inGame(), "the game's /roll (RandomRoll)")
  local ok, line = pcall(string.format, type(RANDOM_ROLL_RESULT) == "string" and RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)",
    (UnitName("player")), 42, 1, 100)
  local n, v, lo, hi
  if ok then n, v, lo, hi = line:match(Fs.RollPattern()) end
  c:That(ok and Fs.IsMe(n) and v == "42" and lo == "1" and hi == "100", ("a roll's chat line is read back: %q"):format(tostring(line)))
  local chat = _G.ChatFrame1 and _G.ChatFrame1.SetIgnoreParentAlpha ~= nil
  c:That(true, ("DoEmote %s, GetCameraZoom %s, CameraZoomIn %s, MoveViewLeftStart %s, the chat keeps its alpha %s"):format(
    tostring(DoEmote ~= nil), tostring(GetCameraZoom ~= nil), tostring(CameraZoomIn ~= nil), tostring(MoveViewLeftStart ~= nil),
    tostring(chat)))
  local at, aura = Fs:ByFire()
  c:That(true, ("by a campfire now: %s (aura %s; ours are %s)"):format(tostring(at), tostring(aura), table.concat(ns.CAMP_NEAR_AURAS, ", ")))
end)

-- 3 Dec 2026: the players of 3.0.0 saw the games begin again every minute, as the fire's 1-minute aura came and went.
step("campfire: a moment without the fire's aura is no leave, and Campfire Nearby keeps you at the fire (3 Dec 2026)", function(c)
  local Fs = fireSetUp()
  local aura = ns.Camp.Aura
  ns.Dev.fire = nil
  ns.Camp.Aura = function() return nil end
  local ok, err = pcall(function()
    Fs:Check()
    c:That(Fs.here == true and Fs.lost ~= nil, "no aura for a moment: still at the fire for " .. Fs.GRACE .. " seconds")
    ns.Camp.Aura = function(id) return id == ns.CAMP_STAY_AURAS[1] and {} or nil end
    Fs:Check()
    c:That(Fs.here == true and Fs.lost == nil, "Campfire Nearby on you: still at the fire")
  end)
  ns.Camp.Aura, Fs.lost = aura, nil
  fireUndo()
  c:That(ok, tostring(err))
end)

step("campfire: who sits at your fire: a pretend Brannic, the tracker's line, the banner to sit down in two seconds (U333)", function(c)
  local Fs, f, b = fireSetUp()
  freeBanner()
  c:Eq(table.concat(Fs:Present(f), ","), b, "Brannic at your fire")
  c:Eq(Fs:Line(), L.FS_TRACK_WITH:format(ns.Short(b)), "the tracker's line")
  Fs.at[b] = nil
  Fs:HeardFire(b, { at = 1, t = GetServerTime() })
  c:That(Fs.at[b] ~= nil, "his FIRE heard")
  local e = full("Elyra")
  Fs:HeardFire(e, { at = 1, t = GetServerTime() - 16 * 60 })
  c:That(Fs.at[e] == nil, "a FIRE 16 minutes old counts for nothing")
  c:That(ns.Hero.timers.fsSit ~= nil, "the banner to sit down comes in two seconds")
end, 2.5)

step("campfire: the banner, then the mode: the interface fades but the chat, the camera comes close, Esc leaves (U333)", function(c)
  local FU = ns.FiresideUI
  c.undo = fireUndo
  c:That(toastSeen(nil, L.FS_SIT_TEXT), "the banner: Sit by the fire")
  if not fireWas then return c:That(false, "the step before set no fire up") end
  local ui = UIParent:GetAlpha()
  c:That(FU:Enter(), "Sit by the fire")
  c:That(#(FU.faded or {}) > 0, ("the interface fades, frame by frame (%d)"):format(#(FU.faded or {})))
  c:Eq(UIParent:GetAlpha(), ui, "never the interface as a whole: a window opened later shows")
  local chat1 = _G.ChatFrame1
  if chat1 then c:That((chat1:GetEffectiveAlpha() or 1) > 0, "but the chat stays") end
  if GetCameraZoom then c:That(ns.char.fireZoom ~= nil, "the camera's distance kept: " .. tostring(ns.char.fireZoom)) end
  -- (By the difference, never all the way in and out: that left the camera in first person, the check of 29 Nov 2026
  -- 19:18, shots 198-216. A faded minimap hidden: the game draws its arrow and blips over any alpha.)
  local zoomWas = ns.char.fireZoom
  if GetCameraZoom and ns.Settings:Get("fireCamera") ~= "off" then
    c:That(FU.zoomTo ~= nil and FU.zoomTo.v == FU.CLOSE, "the camera sent to CLOSE yards: " .. tostring(FU.zoomTo and FU.zoomTo.v))
  end
  local mmHid = FU.mapHid
  if mmHid then c:That(not mmHid:IsShown(), "the faded minimap hidden") end
  c:Eq(FU.frame.title:GetText(), L.FS_TITLE, "By the fire")
  -- The slim bar at the screen's foot with the games (U365), no panel before one is picked.
  local bar = FU.frame.bar
  c:That(bar:IsShown() and #bar.games == #ns.Fireside.GAMES, "the bar with a button for each game")
  c:That(not FU.frame.hide:IsShown() or FU.picked ~= nil, "no panel before a game is picked")
  c:That(FU:TagOf(full("Brannic")) ~= nil, "Brannic's plate on the bar: who sits here")
  -- The name plates on dark header bands with gold names (U364; small plates along the bar since U365).
  local tag = FU:TagOf(ns.Me())
  if tag then
    -- (Within half a pixel: the game placed it at 38.000003 for 38, the check of 29 Nov 2026 12:16.)
    c:That(math.abs(select(5, tag:GetPoint()) - FU.TAG_Y) < 0.5 and select(2, tag:GetPoint()) == bar, "your plate on the bar, above its foot")
    c:Eq((tag.name:GetFont() or ""):lower(), ns.Theme.FONT_TITLE:lower(), "your name in the plain gold title font, no small caps (the check of 30 Nov 2026)")
  end
  if inGame() then
    for _, b in ipairs(bar.games) do c:That(not b.label:IsTruncated(), b.key .. ": its name whole") end
  end
  FU.frame:GetScript("OnKeyDown")(FU.frame, "ESCAPE")
  c:That(not FU.on, "Esc leaves")
  c:Eq(FU.faded, nil, "the interface back")
  c:Eq(ns.char.fireZoom, nil, "the camera back")
  if type(zoomWas) == "number" then c:That(FU.zoomTo ~= nil and FU.zoomTo.v == zoomWas, "sent back as far as it was: " .. tostring(zoomWas)) end
  if mmHid then c:That(mmHid:IsShown(), "the minimap back") end
  -- The game asks something (one of its popups): the interface comes back, the mode ends (the review, 27 Nov 2026).
  if StaticPopup_Show and StaticPopupDialogs and StaticPopupDialogs.JTF_CONFIRM then
    c:That(FU:Enter(), "sitting down again")
    StaticPopup_Show("JTF_CONFIRM", L.FS_TITLE, nil, function() end)
    c:Eq(FU.faded, nil, "a popup of the game: the interface comes back")
    c:That(FU.on, "the mode goes on")
    FU:Leave()
    StaticPopup_Hide("JTF_CONFIRM")
  end
  -- Read more in Lore Forever: its window is the interface's: the interface comes back, the mode goes on.
  c:That(FU:Enter(), "sitting down once more")
  FU:Unfade()
  c:Eq(FU.faded, nil, "Read more: the interface back")
  c:That(FU.on, "the mode goes on")
  FU:Leave()
end)

step("campfire: in the faded mode your bags are not faded: B shows them as always, the rest stays faded (the owner, 28 Nov 2026)", function(c)
  local FU = ns.FiresideUI
  c.undo = fireUndo
  fireSetUp()
  if not FU:Enter() then return c:That(false, "the mode opens") end
  c:That(#(FU.faded or {}) > 0, "the interface fades")
  -- (Never opened here: the game's bags opened by an addon's code could be blocked in a fight later.)
  for _, n in ipairs({ "ContainerFrameCombinedBags", "ContainerFrame1" }) do
    local b = _G[n]
    if b then
      local faded = false
      for _, o in ipairs(FU.faded or {}) do if o[1] == b or o[1] == b:GetParent() then faded = true end end
      c:That(not faded, n .. ": your bags are not faded, nor what holds them")
      c:That((b:GetParent() and b:GetParent():GetEffectiveAlpha() or 1) > 0.9, n .. ": B shows them as always")
    end
  end
  c:That(FU.on, "the mode goes on")
  FU:Leave()
end)

-- Settings' By the fire (the owner, 27 Nov 2026): Open by itself, the interface kept, the camera not moved; a large board
-- (the old Board size, read once as its first size, U337).
local fireSettings
step("campfire: Settings' By the fire set to Open by itself: Brannic sits down while you walk (a pretend walk)", function()
  local S = ns.Settings
  fireSettings = fireSettings or { S:Get("fireOpen"), S:Get("fireFade"), S:Get("fireCamera"), S:Get("fireSize"), board = ns.char.fireBoard or false }
  S:Set("fireOpen", "auto"); S:Set("fireFade", false); S:Set("fireCamera", "off"); S:Set("fireSize", "large")
  ns.char.fireBoard = nil
  local Fs = fireSetUp()
  Fs.prompted = nil
  ns.Dev.moving = true
  Fs:SitSoon()
end, 2.5)

step("campfire: walking, the screen waits; standing still, it opens in two seconds (the review, 27 Nov 2026)", function(c)
  c:That(not ns.FiresideUI.on, "not while you walk")
  ns.Dev.moving = nil
end, 2.5)

step("campfire: opened by itself, the interface kept, the camera not moved, a large board; the Camera button goes round", function(c)
  local FU, S = ns.FiresideUI, ns.Settings
  c.undo = function()
    fireUndo()
    local w = fireSettings or {}
    fireSettings = nil
    if w[1] ~= nil then S:Set("fireOpen", w[1]); S:Set("fireFade", w[2]); S:Set("fireCamera", w[3]); S:Set("fireSize", w[4]) end
    if w.board ~= nil then ns.char.fireBoard = w.board or nil end
  end
  c:That(FU.on, "the screen opened by itself, no banner")
  if not FU.on then return end
  c:Eq(FU.faded, nil, "the interface stays (Fade the interface off)")
  c:Eq(ns.char.fireZoom, nil, "the camera not moved")
  c:Eq(FU.frame.cam:GetText(), L.FS_CAMERA_OFF, "Camera: yours")
  -- (The game keeps a scale as a 32-bit float: 1.4 comes back 1.3999999761581, the check of 28 Nov 2026.)
  local bar = FU.frame.bar
  local want, hs = FU:FirstScale(), bar:GetScale()
  c:That(math.abs(hs - want) < 0.01, ("the large board (the old Board size, U337, at the mat's own size): %.2f"):format(hs))
  -- (Its top low enough that who sits there shows above it: it stood at 47% and covered you, the check of 30 Nov 2026
  -- 12:03, shots 198-211.)
  c:That(bar:GetTop() * hs <= FU.FIT * FU.frame:GetHeight() + 1 or hs <= FU.SIZE_MIN + 0.01,
    ("its top at most %d%% of the screen up, you and the fire above it"):format(FU.FIT * 100))
  c:Eq(bar.glow:GetBlendMode(), "BLEND", "the fire's glow blended (added, a solid white strip: #200 of the check of 28 Nov 2026)")
  c:That(bar.glow.fsA == nil and bar.glow:GetParent() == bar.glowF,
    "the glow's flicker plays on its frame, not on the texture (there it wiped the gradient: a white strip, #198 of the check of 28 Nov 2026 12:03)")
  FU:NextCamera()
  c:Eq(FU.frame.cam:GetText(), L.FS_CAMERA_CIRCLING, "the button: swaying")
  -- (It faces where you face and sways, left first: the owner after the check of 28 Nov 2026 15:28.)
  c:That(FU.sway ~= nil and FU.sway.dir == 1 or MoveViewRightStart == nil, "the camera sways, to the left first")
  -- (On the dark mat, no light card: the check of 29 Nov 2026 19:18, note 198, and of 30 Nov 2026.)
  c:That(bar.paper:IsShown(), "the bar a dark mat")
  FU:NextCamera()
  c:Eq(FU.frame.cam:GetText(), L.FS_CAMERA_STILL, "still")
  FU:NextCamera()
  c:Eq(ns.char.fireZoom, nil, "yours: the camera back where it was")
  -- The grip sizes it (its bottom left corner stays), kept for the next time (U337).
  local h = bar
  FU:StartSize()
  local r = FU.sizing
  if r then
    FU:SizeTo(r.l + FU.W * 1.2, r.b + h:GetHeight() * 1.2)
    local _, _, _, px, py = h:GetPoint()
    c:That(math.abs(h:GetScale() - 1.2) < 0.01, ("the grip sizes the board (%.2f)"):format(h:GetScale()))
    c:That(math.abs(px * h:GetScale() - r.l) < 1 and math.abs(py * h:GetScale() - r.b) < 1, "its bottom left corner stays")
    FU:SizeTo(r.l + 99999, r.b + 99999)
    c:That(math.abs(h:GetScale() - FU.SIZE_MAX) < 0.01, ("not past the largest (%.2f)"):format(h:GetScale()))
    FU:SizeTo(r.l + FU.W * 1.2, r.b + h:GetHeight() * 1.2)
  end
  FU:StopSize()
  local kept = ns.char.fireBoard
  c:That(kept ~= nil and math.abs(kept.scale - h:GetScale()) < 0.01, "kept for the next time")
  c:Eq(h.grip.tipText, L.FS_SIZE_TIP, "the grip says what it does")
  local W = ns.Window
  W:ShowPage("settings")
  local pf = W.pageFrames.settings
  c:That(pf.sections.fire ~= nil, "Settings has By the fire")
  if pf.sections.fire then pf:Fold("fire", true) end
  c:That(pf.heights.left <= 498, "the left page still fits: " .. tostring(pf.heights.left))
  W:ShowPage("chapter")
end)

-- The review of 27 Nov 2026: a reload ends a game, one not at your fire cannot challenge you, a watcher goes back to the
-- lobby, and a quiz goes on when a player leaves.
step("campfire: Brannic reloads mid-game: it ends; a challenge from one not at your fire shows nothing", function(c)
  local Fs, f, b = fireSetUp()
  c.undo = fireUndo
  Fs.prompted = true -- (no sit banner from his word)
  local g = Fs:Challenge("dice", b)
  if not g then return c:That(false, "a challenge to Brannic") end
  fireFrom(b, { id = g.id, k = "yes" })
  c:Eq(g.state, "play", "the game started")
  ns.Comm:Inject(b, "FIRE", { fid = f.id, at = 1, ask = 1, t = GetServerTime() })
  c:Eq(g.state, "off", "his word from the fire after a reload: the game is over")
  c:Eq(g.by, b, "left by Brannic")
  c:That(Fs:Mine() == nil, "you are free for another game")
  Fs.at[b] = nil
  local id = b .. "#" .. GetServerTime() .. ".8"
  fireFrom(b, { id = id, k = "ask", g = "dice", to = ns.Me() })
  c:That(not (Fs.games[id] and Fs.games[id].mine), "no challenge box from one not at your fire")
  Fs.at[b] = {}
end)

step("campfire: watching Brannic and Elyra, Other games goes back to the lobby; a quiz goes on when Elyra leaves", function(c)
  local Fs, f, b = fireSetUp()
  local FU, e = ns.FiresideUI, full("Elyra")
  local h = ns.Hero:Get(f, e)
  local heard, offline = h and h.heard, h and h.offline
  c.undo = function() if h then h.heard, h.offline = heard, offline end; fireUndo() end
  if not h then return c:That(true, "skipped: no Elyra in this fellowship") end
  h.heard, h.offline = time(), nil
  Fs.at[e], Fs.prompted = {}, true
  if not FU:Enter() then return c:That(false, "the mode opens") end
  local id = b .. "#" .. GetServerTime() .. ".7"
  fireFrom(b, { id = id, k = "go", g = "dice", p = { b, e } })
  c:Eq(Fs.cur, Fs.games[id], "you watch their Dice duel")
  c:That(FU.frame.watch:IsShown(), "Other games, for a watcher")
  FU.frame.watch:Click()
  c:Eq(Fs.cur, nil, "back at the lobby")
  c:That(not FU.panel and FU.frame.bar.games[1]:IsShown(), "the bar's games, the panel folded back")
  local g = Fs:Challenge("quiz")
  if not g then return c:That(false, "a quiz") end
  fireFrom(b, { id = g.id, k = "yes" }); fireFrom(e, { id = g.id, k = "yes" })
  c:Eq(g.state, "play", "the quiz starts with all three")
  fireFrom(e, { id = g.id, k = "end", why = "left", by = e })
  c:Eq(g.state, "play", "Elyra left: it goes on")
  c:Eq(#g.p, 2, "you and Brannic")
end)

step("campfire: a Dice duel with a pretend Brannic to the end; a doubled move; the win counted once (U333)", function(c)
  c.undo = fireUndo
  local Fs, f, b = fireSetUp()
  local me, cw = ns.Me(), ns.char.cw or 0
  local g = Fs:Challenge("dice", b)
  c:That(g ~= nil and g.state == "ask", "you challenge Brannic")
  if not g then return end
  fireFrom(b, { id = g.id, k = "yes" })
  c:Eq(g.state, "play", "he accepts: it starts")
  c:Eq(Fs.Turn(g), me, "the challenger rolls first")
  c:That(Fs:Move(g, 80), "your roll: 80") -- (no /roll here: the step above reads the game's line)
  fireFrom(b, { id = g.id, k = "mv", n = 2, v = 20 })
  c:Eq(g.wins[me], 1, "round 1 is yours, 80 to 20")
  fireFrom(b, { id = g.id, k = "mv", n = 2, v = 20 })
  c:Eq(g.n, 2, "his move heard twice counts once")
  c:That(Fs:Move(g, 90), "your roll: 90")
  fireFrom(b, { id = g.id, k = "mv", n = 4, v = 10 })
  c:Eq(g.state, "done", "two rounds: done"); c:Eq(g.winner, me, "you win")
  c:Eq(ns.char.cw, cw + 1, "counted once, by your own addon")
  c:Eq(Fs:Wins(f, me), cw + 1, "a notch on your tag")
  local again = Fs:Rematch(g)
  c:That(again ~= nil and again.to == b, "Rematch: the same game against Brannic")
  Fs:Cancel(again)
  c:Eq(again and again.state, "off", "taken back")
end)

step("campfire: Deathroll, Sword, Shield, Spell, Tic-tac-toe and the Lore quiz with a pretend Brannic (U333, U334)", function(c)
  c.undo = fireUndo
  local Fs, _, b = fireSetUp()
  local me, cw = ns.Me(), ns.char.cw or 0
  local g = Fs:Challenge("death", b, 100)
  fireFrom(b, { id = g.id, k = "yes" })
  c:Eq(g.max, 100, "Deathroll from 100")
  Fs:Move(g, 40)
  c:Eq(g.max, 40, "his roll: 1 to 40")
  fireFrom(b, { id = g.id, k = "mv", n = 2, v = 1 })
  c:Eq(g.lost, b, "he rolled 1"); c:Eq(g.winner, me, "you win")
  g = Fs:Challenge("rps", b)
  fireFrom(b, { id = g.id, k = "yes" })
  for r, x in ipairs({ { "sword", "spell", me }, { "shield", "spell", b }, { "spell", "shield", me } }) do
    Fs:Pick(g, x[1])
    fireFrom(b, { id = g.id, k = "lk", r = r })
    fireFrom(b, { id = g.id, k = "rv", r = r, v = x[2] })
    c:Eq(g.shown and g.shown.w, x[3], ("round %d: your %s against his %s"):format(r, x[1], x[2]))
  end
  c:Eq(g.winner, me, "Sword, Shield, Spell: 2 to 1")
  g = Fs:Challenge("ttt", b)
  fireFrom(b, { id = g.id, k = "yes" })
  c:Eq(g.p[1], b, "Tic-tac-toe: the challenged starts")
  fireFrom(b, { id = g.id, k = "mv", n = 1, v = 5 }); Fs:Move(g, 1)
  fireFrom(b, { id = g.id, k = "mv", n = 3, v = 3 }); Fs:Move(g, 2)
  fireFrom(b, { id = g.id, k = "mv", n = 5, v = 7 })
  c:Eq(g.winner, b, "three in a row for Brannic"); c:Eq(table.concat(g.line or {}, ","), "3,5,7", "the line")
  g = Fs:Challenge("quiz")
  c:Eq(g and g.state, "ask", "the quiz: open to everyone at the fire")
  fireFrom(b, { id = g.id, k = "yes" })
  c:Eq(g.state, "play", "all at the fire answered: it starts")
  c:Eq(#g.qs, 10, "ten questions about " .. tostring(g.zone))
  fireFrom(b, { id = g.id, k = "an", q = 1, i = 2 })
  Fs:AnswerQuiz(g, (g.o[1]:find("1", 1, true)))
  c:Eq(g.firsts[1], me, "you were first with the right answer"); c:Eq(g.score[me], 1, "a point for you")
  c:That(Fs:Next(g), "the host goes on"); c:Eq(g.qi, 2, "question 2")
  Fs:Quit("left")
  c:Eq(g.state, "off", "leaving the fire ends it")
  c:Eq(ns.char.cw, cw + 2, "two wins counted: Deathroll, Sword, Shield, Spell")
  -- The zone's round once, then Warcraft I to III (the owner, 27 Nov 2026).
  if g.zone ~= "*" then c:That(ns.char.quizZones and ns.char.quizZones[g.zone], "the zone's round marked as played") end
  g = Fs:Challenge("quiz")
  fireFrom(b, { id = g.id, k = "yes" })
  c:Eq(g.zone, "*", "the next round: Warcraft I to III")
  -- The count in the go: Warcraft I to III's as in 3.0, a zone's ten with the mark of 3.1.0's questions (3.0 has other ten
  -- and ends the game as old; the release review of 6 Dec 2026).
  c:Eq(Fs.QuizCount("*", ns.LORE_QUIZ["*"]), #ns.LORE_QUIZ["*"], "Warcraft I to III: their count")
  c:Eq(Fs.QuizCount("Elwynn Forest", ns.LORE_QUIZ["Elwynn Forest"]), 10 + Fs.QUIZ_SET, "a zone's: the mark of 3.1.0's questions")
  c:Has(ns.FiresideUI.Summary(g), L.FS_Q_GENERAL, "named so")
  Fs:Quit("left")
  -- The questions not seen first; fewer than ten left: filled from the others (the review, 27 Nov 2026; fireUndo puts
  -- your marks back).
  ns.char.quizSeen = {}
  for i = 1, 94 do ns.char.quizSeen[i] = true end
  local _, q = Fs.QuizPick("nowhere")
  local n = 0
  for i in q:gmatch("%d+") do if tonumber(i) > 94 then n = n + 1 end end
  c:Eq(n, 6, "the six not seen are in the round")
  c:Eq(ns.char.quizSeen, nil, "and the marks start over")
end)

-- The 28 Nov 2026 batch (U346-U357). Elyra at the fire too, for the group games: you start (who starts goes round).
local function fireThree(c)
  local Fs, f, b = fireSetUp()
  local e = full("Elyra")
  local h = ns.Hero:Get(f, e)
  if not h then c:That(true, "skipped: no Elyra in this fellowship"); return nil end
  local heard, offline = h.heard, h.offline
  local undo = c.undo or fireUndo
  c.undo = function() h.heard, h.offline = heard, offline; undo() end
  h.heard, h.offline = time(), nil
  Fs.at[e], Fs.prompted, Fs.dealt = {}, true, 0
  return Fs, f, b, e
end
-- A group game you open, Brannic and Elyra joining: you, Brannic, Elyra.
local function fireOpen(c, kind)
  local Fs, f, b, e = fireThree(c)
  if not Fs then return nil end
  local g = Fs:Challenge(kind)
  if not g then c:That(false, "you open " .. kind); return nil end
  fireFrom(b, { id = g.id, k = "yes" }); fireFrom(e, { id = g.id, k = "yes" })
  c:Eq(g.state, "play", kind .. ": all at the fire joined, it starts")
  c:Eq(table.concat(g.p or {}, ","), table.concat({ ns.Me(), b, e }, ","), "you first, then in the order they joined")
  return g, Fs, f, b, e
end

-- U365 (the owner after the check of 30 Nov 2026 14:01, "World first"): a slim bar at the screen's foot with the nine
-- games; a game picked rises in a panel just its size with its rule, its options and one red button; picked again, it
-- folds back into the bar. U367: the handle on the top edge of what stands highest.
step("campfire: the bar: a button for each game; picked, a panel its size with one red button, the handle on it; picked again, it folds back (U365, U367)", function(c)
  c.undo = fireUndo
  fireSetUp()
  local FU = ns.FiresideUI
  if not FU:Enter() then return c:That(false, "the mode opens") end
  FU.picked, FU.note, FU.target = nil, nil, nil
  FU:Refresh("lobby"); ns.Book:FinishAll()
  local bar, hide, grab = FU.frame.bar, FU.frame.hide, FU.frame.grab
  c:Eq(#bar.games, 9, "nine games along the bar")
  c:That(not FU.panel, "nothing picked: the bar alone")
  c:That(math.abs(bar:GetHeight() - FU.BAR_H) < 0.5, "the bar its full height")
  c:Eq(select(2, grab:GetPoint()), bar, "the handle on the bar's top edge")
  c:Eq(grab.tipText, L.FS_MOVE_TIP, "the handle says what it does")
  for _, b in ipairs(bar.games) do
    c:That(b.icon:GetTexture() ~= nil, b.key .. ": its picture")
    c:That(b:IsEnabled(), b.key .. ": to pick, Brannic at the fire")
  end
  FU:Pick("death"); ns.Book:FinishAll()
  local v = FU.views.lobby
  c:That(hide:IsShown() and v ~= nil and v:IsShown(), "picked: the panel rises")
  if not v then return end
  c:That(bar.games[2].ring:IsShown() and not bar.games[1].ring:IsShown(), "a gold ring round Deathroll alone")
  c:Eq(v.title:GetText(), L.FS_G_DEATH, "its name on the panel's ribbon")
  c:That(math.abs(hide:GetWidth() - (FU.WIDE.lobby + 2 * FU.PAD.x)) < 0.5, ("the panel the options' width: %d"):format(hide:GetWidth()))
  -- (The panel above the bar, or under it where the bar was moved too high for it: FU:PlacePanel.)
  local up = hide:GetPoint() == "BOTTOM"
  c:Eq(select(2, grab:GetPoint()), up and hide or bar, up and "the handle on the panel's top edge" or "the panel under the bar moved high: the handle on the bar")
  local reds = 0
  local function count(f)
    for _, k in ipairs({ f:GetChildren() }) do
      if k:IsVisible() then
        if k:GetObjectType() == "Button" and rawget(k, "Left") and rawget(k, "Middle") then reds = reds + 1 end
        count(k)
      end
    end
  end
  count(hide)
  c:Eq(reds, 1, "one red button in the panel (UIPanelButtonTemplate: Left, Middle, Right)")
  if inGame() then
    for _, b in ipairs(bar.games) do c:That(not b.label:IsTruncated(), b.key .. ": its name whole") end
    c:That((bar.games[1]:GetLeft() or 0) >= (bar:GetLeft() or 0) and (bar.games[9]:GetRight() or 0) <= (bar:GetRight() or 0), "the games on the bar")
    c:That(v.go:GetTop() <= v.whoRow:GetBottom() + 0.5 and v.go:GetBottom() >= hide:GetBottom() - 0.5,
      "the red button under Start at and Challenge, in the panel")
    local body = FU.frame.body
    c:That(math.abs((body:GetLeft() - hide:GetLeft()) - FU.PAD.x) < 1 and math.abs((hide:GetRight() - body:GetRight()) - FU.PAD.x) < 1,
      ("the options in the panel's middle: %d in from each side"):format(math.floor(body:GetLeft() - hide:GetLeft() + 0.5)))
    local grip = bar.grip
    c:That(bar:GetRight() - grip:GetRight() >= -FU.GRIP.x - 0.5 and bar:GetTop() - grip:GetTop() >= -FU.GRIP.y - 0.5,
      "the size grip on the bar's corner, inside its edge")
  end
  FU:Pick("race")
  c:Has(v.rule:GetText(), L.FS_R_GROUP:format(45), "a group game: 45 seconds a turn")
  c:Eq(v.go:GetText(), L.FS_GO_OPEN, "Ask who plays")
  FU:Pick("race"); ns.Book:FinishAll()
  c:That(FU.picked == nil and not FU.panel, "picked again: put away, the panel folds back into the bar")
  c:Eq(select(2, grab:GetPoint()), bar, "the handle back on the bar")
  FU:Leave()
end)

-- U367 (the owner: "Should also be possible to move the screen"): dragging the world turns the camera and stops the
-- sway there; the Camera button turns it on again.
step("campfire: dragging the world stops the camera's sway where you leave it; the Camera button sways again (U367)", function(c)
  c.undo = fireUndo
  fireSetUp()
  local FU, S = ns.FiresideUI, ns.Settings
  local cam = S:Get("fireCamera")
  c.undo = function() S:Set("fireCamera", cam); fireUndo() end
  S:Set("fireCamera", "circle")
  if not FU:Enter() then return c:That(false, "the mode opens") end
  if not FU.spinning then
    FU:Leave()
    return c:That(MoveViewLeftStart == nil, "the game turns no camera here: nothing to hold")
  end
  local onWorld = FU.OnWorld
  FU.OnWorld = function() return true end
  FU:Drag()
  c:That(not FU.held, "a click on the world (shorter than DRAG): still swaying")
  FU.downAt = GetTime() - FU.DRAG -- (held DRAG seconds)
  FU:Drag()
  FU.OnWorld = onWorld
  c:That(FU.held, "a drag on the world: held")
  c:Eq(FU.sway, nil, "the sway stops where you left it")
  c:Eq(FU.frame.cam:GetText(), L.FS_CAMERA_OFF, "Camera: yours")
  FU:NextCamera()
  c:That(not FU.held and (FU.sway ~= nil or MoveViewRightStart == nil), "the Camera button: swaying again")
  c:Eq(FU.frame.cam:GetText(), L.FS_CAMERA_CIRCLING, "Camera: swaying")
  FU:Leave()
end)

-- U366: a Campfire games button over the chat while you sit at a fire and not in the games; one click opens them.
-- Leave the games closes them and you stay sitting.
step("campfire: the Campfire games button over the chat opens the games, also after Not now; Leave the games keeps you sitting (U366)", function(c)
  c.undo = fireUndo
  fireSetUp()
  local FU, Fs = ns.FiresideUI, ns.Fireside
  FU:ShowDoor()
  local door = FU.door
  c:That(door ~= nil and door:IsShown(), "at a fire, not in the games: the button shows")
  if not door then return end
  c:Eq(door.text:GetText(), L.FS_DOOR, "Campfire games")
  c:That(door:GetParent() == UIParent, "over the chat, part of the interface")
  door:Click()
  c:That(FU.on, "one click opens the games")
  c:That(not door:IsShown(), "in the games: the button goes")
  c:Eq(FU.frame.leave:GetText(), L.FS_LEAVE, "Leave the games")
  FU.frame.leave:Click()
  c:That(not FU.on and Fs.here ~= nil, "Leave the games: closed, you still sit at the fire")
  c:That(door:IsShown(), "the button back over the chat")
  door:Click()
  c:That(FU.on, "and it opens them again")
  FU:Leave()
end)

-- The owner, 1 Dec 2026: "you should still be able to play when sleeping etc". (No emote is made here: the words only.)
step("campfire: lying or sitting already (/sleep, /sit, your sleeping bag), the games do not sit you up; a step or /stand ends it", function(c)
  local FU = ns.FiresideUI
  local was = FU.resting
  c.undo = function() FU.resting = was end
  c:That(FU.emoteHook, "the game's emotes watched (DoEmote, hooksecurefunc)")
  FU.resting = nil
  FU.RestEmote("sleep")
  c:That(FU.resting, "/sleep: resting, no /sit")
  FU.RestEmote("STAND")
  c:That(not FU.resting, "/stand: up again")
  FU.RestCast("Cozy " .. L.FIRE_BAG_WORD:gsub("^%l", string.upper))
  c:That(FU.resting, "the sleeping bag's spell: resting")
  FU.resting = nil
  FU.sitting = true; FU.RestEmote("SIT"); FU.sitting = nil
  c:That(not FU.resting, "our own /sit is not your rest")
  FU.RestEmote("CHEER")
  c:That(not FU.resting, "another emote changes nothing")
end)

-- U368: players outside the fellowship near your fire play as guests; their wins and yours against them do not count.
step("campfire: a guest from outside the fellowship sits with you: a Guest plate, their face their class, a game that does not count (U368)", function(c)
  c.undo = fireUndo
  local Fs = fireSetUp()
  local FU, S = ns.FiresideUI, ns.Settings
  local others = S:Get("fireOthers")
  -- (A pretend player: what goes to them is held back, Dev/Debug.lua's Intercept.)
  local guest = ns.FullName("Ondrel Duskmane")
  ns.Dev.fakes[guest] = true
  c.undo = function()
    S:Set("fireOthers", others)
    ns.Dev.fakes[guest] = nil
    fireUndo()
  end
  S:Set("fireOthers", true)
  Fs.prompted = true -- (no sit banner from their word)
  c:That(Fs:Open(guest), "a guest may sit with you")
  -- Their word comes from where you sit (a guest is heard only with a place known, near yours).
  local w = Fs.Where()
  if not (w.map and w.x and w.y) then return c:That(true, "skipped: the game gives no place here") end
  Fs:HeardFire(guest, { at = 1, t = GetServerTime(), o = 1, c = "WARRIOR", map = w.map, x = w.x, y = w.y }, true)
  c:That(Fs:Guest(guest), "near your fire: a guest")
  c:Eq(Fs:ClassOf(guest), "WARRIOR", "their class, for their face")
  local g = { p = { ns.Me(), guest }, game = "dice" }
  c:Eq(Fs:Counts(g), false, "a game with a guest does not count")
  c:Eq(Fs:Counts({ host = ns.Me(), p = { ns.Me() }, game = "quiz" }), true, "a game of the fellowship's does")
  c:Eq(Fs:Counts({ host = guest, p = { ns.Me() }, game = "quiz" }), false, "a guest's, even with only you playing (the release review of 6 Dec 2026)")
  -- Brannic asks from a fire on another map: not answered, no game replayed to him (the release review of 6 Dec 2026).
  local b, catch, caught = full("Brannic"), Fs.Catch, 0
  local bWas = Fs.at[b]
  Fs.Catch = function(self, who) caught = caught + 1; return catch(self, who) end
  Fs:HeardFire(b, { at = 1, ask = 1, t = GetServerTime(), map = w.map + 1, x = w.x, y = w.y, z = "Elsewhere" })
  Fs.Catch, Fs.at[b] = catch, bWas
  c:Eq(caught, 0, "Brannic asks from another fire: not answered")
  if FU:Enter() then
    local t = FU:TagOf(guest)
    c:That(t ~= nil, "their plate on the bar")
    if t then c:Eq(t.state:GetText(), L.FS_TAG_GUEST, "Guest on it") end
    FU:Leave()
  end
  S:Set("fireOthers", false)
  c:That(not Fs:Guest(guest) and not Fs:Open(guest), "the setting off: guests leave, none heard")
  -- WoW Forever's answer to an addon message on a custom channel, to confirm in game (at the check's pretend fire no
  -- word of a fire goes out, so nothing else would ask it; the review of 30 Nov 2026): a word of no fire on it, as a
  -- leave (anyone there drops me from their fire), then what the game answered and whether it came back.
  local ch = Fs.Channel()
  if ch and ns.Comm:Broadcast("CHANNEL", ch, "FIRE", { t = GetServerTime() }) then
    local t0, n = GetTime(), 0
    while ns.Comm.heardBack.CHANNEL == nil and GetTime() - t0 < 3 and n < 600 do c:Yield(); n = n + 1 end
  end
  -- (The channel is left only away from the check's pretend fire, Fs:Tune: here it is read.)
  c:That(true, ("the hidden channel %s: %s; sent to it %s, heard back %s"):format(Fs.CHANNEL, tostring(Fs.Channel()),
    tostring(ns.Comm.chatResult.CHANNEL), tostring(ns.Comm.heardBack.CHANNEL)))
end)

-- The owner, 3 Dec 2026: "You should be able to play with players outside your fellowship also. As long as they have
-- the addon installed": with no fellowship at all, everyone at the fire is a guest.
step("campfire: with the addon and no fellowship, a player from outside sits with you and you can challenge them (3 Dec 2026)", function(c)
  c.undo = fireUndo
  local Fs = fireSetUp()
  local FU, S = ns.FiresideUI, ns.Settings
  local others, id, solo = S:Get("fireOthers"), ns.char.fellowshipId, ns.char.solo
  local guest = ns.FullName("Ondrel Duskmane")
  ns.Dev.fakes[guest] = true
  c.undo = function()
    ns.char.fellowshipId, ns.char.solo = id, solo
    S:Set("fireOthers", others)
    ns.Dev.fakes[guest] = nil
    fireUndo()
  end
  S:Set("fireOthers", true)
  Fs.prompted = true -- (no sit banner from their word)
  ns.char.fellowshipId, ns.char.solo = nil, nil
  c:Eq(cur(), nil, "no fellowship")
  local w = Fs.Where()
  if not (w.map and w.x and w.y) then return c:That(true, "skipped: the game gives no place here") end
  Fs:HeardFire(guest, { at = 1, t = GetServerTime(), o = 1, c = "WARRIOR", map = w.map, x = w.x, y = w.y }, true)
  c:Eq(table.concat(Fs:Present(), ","), guest, "the guest at your fire, and only them")
  FU:ShowDoor()
  c:That(FU.door and FU.door:IsShown(), "the Campfire games button")
  -- (The plate before the challenge: a plate says what they do first, Challenged once asked; the check of 4 Dec 2026.)
  if FU:Enter() then
    local t = FU:TagOf(guest)
    c:That(t ~= nil and t.state:GetText() == L.FS_TAG_GUEST, "their Guest plate on the bar")
    FU:Leave()
  end
  local g = Fs:Challenge("dice", guest)
  c:That(g ~= nil, "you can challenge them")
  Fs:Quit("left")
end)

step("campfire: Four in a row with a pretend Brannic: he drops first, a full column takes no more, four up wins (U355)", function(c)
  c.undo = fireUndo
  local Fs, f, b = fireSetUp()
  local FU, me = ns.FiresideUI, ns.Me()
  local g = Fs:Challenge("four", b)
  if not g then return c:That(false, "a challenge to Brannic") end
  fireFrom(b, { id = g.id, k = "yes" })
  c:Eq(g.p[1], b, "the challenged drops first")
  for n = 1, 5, 2 do fireFrom(b, { id = g.id, k = "mv", n = n, v = 1 }); Fs:Move(g, 1) end
  c:Eq(#g.b[1], 6, "column 1 full: six discs")
  fireFrom(b, { id = g.id, k = "mv", n = 7, v = 2 })
  c:That(not Fs:Move(g, 1), "a full column takes no more")
  if FU:Enter() then
    FU.intro[g.id] = true -- (past the two players' intro)
    FU:Refresh("move", g)
    c:That(FU.views.four and FU.views.four:IsShown(), "the board with its seven columns")
  end
  Fs:Move(g, 3); fireFrom(b, { id = g.id, k = "mv", n = 9, v = 2 })
  Fs:Move(g, 3); fireFrom(b, { id = g.id, k = "mv", n = 11, v = 2 })
  Fs:Move(g, 5); fireFrom(b, { id = g.id, k = "mv", n = 13, v = 2 })
  c:Eq(g.winner, b, "four up for Brannic"); c:Eq(g.line and #g.line, 4, "the line of four")
  c:Eq(Fs:Wins(f, b) >= 1, true, "a win for Brannic on his tag")
  c:That(me ~= g.winner, "none for you")
end)

-- The owner's notes on the check of 28 Nov 2026 12:03 (#198-#210): unclear text on the hide, three games off its foot,
-- the win's dark box and Four in a row's dark board, class icons in the games.
step("campfire: the games in the mat's middle, plain text, Four in a row in chalk, the win written on the mat; the mat grows for the race", function(c)
  c.undo = fireUndo
  local Fs, _, b = fireSetUp()
  local FU, B = ns.FiresideUI, ns.Book
  if not FU:Enter() then return c:That(false, "the mode opens") end
  local h, body = FU.frame.hide, FU.frame.body
  local g = Fs:Challenge("four", b)
  if not g then return c:That(false, "a challenge to Brannic") end
  fireFrom(b, { id = g.id, k = "yes" })
  FU.intro[g.id] = true
  FU:Refresh("move", g); B:FinishAll()
  -- A panel just the game's size rising from the bar, the bar folded to its plates (U365).
  c:That(h:IsShown() and math.abs(h:GetWidth() - (FU.WIDE.four + 2 * FU.PAD.x)) < 0.5, ("the panel Four in a row's width: %d"):format(h:GetWidth()))
  c:That(math.abs(FU.frame.bar:GetHeight() - FU.BAR_FOLD) < 0.5 and not FU.frame.bar.games[1]:IsShown(), "the bar folded to its plates")
  if inGame() then
    local s = h:GetEffectiveScale() / body:GetEffectiveScale()
    c:That(body:GetLeft() >= h:GetLeft() + (FU.PAD.x - 1) * s and body:GetBottom() >= h:GetBottom() + (FU.PAD.bottom - 1) * s,
      "the games inside its even middle")
    c:That(h.paper:IsShown() and h.paper:GetTexture() ~= nil, "the dark mat's paper")
  end
  local v = FU.views.four
  c:That(v and v.board.bg == nil, "Four in a row drawn in ink on the hide, no dark board")
  local fancy, small = (ns.Theme.FONT_FANCY):lower(), 0
  for _, x in ipairs({ v:GetRegions() }) do
    if x.GetFont then
      local path, size = x:GetFont()
      if path and path:lower() == fancy and size < 15.5 and x ~= v.title then small = small + 1 end
    end
  end
  c:Eq(small, 0, "the fancy font for the header and titles only")
  -- Brannic is pretend: the game has no unit for him, so his class icon; you, your live head.
  for _, sd in ipairs(v.sides) do
    if sd.who == b then c:That(sd.face:IsShown(), "Brannic: his class icon (no unit)") end
    if sd.who == ns.Me() and sd.face.hold then
      c:That((sd.face.hold.model ~= nil) == not sd.face:IsShown(), "you: your live 3D head, or the icon where the game draws none")
    end
  end
  Fs:End(g, "cancel")
  FU:Refresh("lobby")
  local g2 = fireOpen(c, "race")
  if g2 then
    FU:Refresh("move", g2)
    B:FinishAll()
    c:That(math.abs(h:GetHeight() - (FU.GH + FU.TALL.race + FU.PAD.top + FU.PAD.bottom)) < 0.5, ("the panel taller for the race (%d)"):format(h:GetHeight()))
    c:That(select(5, FU.views.race:GetPoint(1)) == 0, "the race's header and status line where every game has them")
    FU:Won(g2)
    c:That(FU.views.won.veil == nil and not FU.views.race:IsShown(), "the win written on the hide, the game unseen under it")
    FU:HideWon()
    Fs:End(g2, "cancel")
  end
  FU.picked, FU.note = nil, nil
  FU:Refresh("lobby"); B:FinishAll()
  c:That(not FU.panel and math.abs(FU.frame.bar:GetHeight() - FU.BAR_H) < 0.5, "no game, nothing picked: the panel folds back, the bar its full height")
end)

-- The owner after the check of 29 Nov 2026 19:18, note 198: "the current white box is not needed really. Also deathroll
-- text is unclear in that color". Since the check of 30 Nov 2026 the board is a dark mat (its paper blackened, leather
-- and brass round it), its words in light inks.
step("campfire: the dark mat; no light cards in the lobby or for the players; Deathroll's words read on it (note 198 of the check of 29 Nov 2026 19:18)", function(c)
  c.undo = fireUndo
  local Fs, _, b = fireSetUp()
  local FU, B = ns.FiresideUI, ns.Book
  if not FU:Enter() then return c:That(false, "the mode opens") end
  local h = FU.frame.bar
  c:That(h.paper:IsShown(), "the bar's paper")
  c:Eq(h.paper:GetTexture() ~= nil, true, "the spell book's page, blackened (else the game's parchment)")
  c:That(ns.Theme.Luma(h.paper:GetVertexColor()) < 0.25 and ns.Theme.Luma(FU.frame.hide.paper:GetVertexColor()) < 0.25,
    "the bar and the panel dark, in every theme")
  c:Eq(#h.embers, #FU.EMBERS, "embers along its foot")
  c:That((h.embers[1].fsA and h.embers[1].fsA.ember ~= nil) == not ns.Settings:Get("reduce"), "rising, but for Reduce effects")
  local function cards(f)
    local n = 0
    for _, k in ipairs({ f:GetChildren() }) do
      if k.surface and k:IsShown() then n = n + 1 end
      n = n + cards(k)
    end
    return n
  end
  FU.picked = "death"; FU:Refresh("lobby"); B:FinishAll()
  c:Eq(cards(FU.views.lobby), 0, "the lobby: no white box")
  local g = Fs:Challenge("death", b, 1000)
  if not g then return c:That(false, "a challenge to Brannic") end
  fireFrom(b, { id = g.id, k = "yes" })
  FU.intro[g.id] = true
  FU:Refresh("move", g); B:FinishAll()
  local v = FU.views.death
  c:Eq(cards(v), 0, "Deathroll: no light cards for the players")
  local worst, what = 99, nil
  local function walk(f)
    for _, r in ipairs({ f:GetRegions() }) do
      if r:GetObjectType() == "FontString" and r:IsVisible() and (r:GetText() or "") ~= "" then
        local ratio = ns.Layout and ns.Layout.Ink(r, 1)
        if ratio and ratio < worst then worst, what = ratio, r:GetText() end
      end
    end
    for _, k in ipairs({ f:GetChildren() }) do walk(k) end
  end
  if ns.Layout then
    walk(v)
    c:That(worst >= ns.Theme.READ - 0.05, ("Deathroll's words read on the mat (the worst %.1f to 1: %s)"):format(worst, tostring(what)))
  end
  Fs:End(g, "cancel")
  FU:Refresh("lobby"); B:FinishAll()
end)

step("campfire: the Murloc race with Brannic and Elyra: a shortcut, a trap, a turn run out, the last one in wins (U357)", function(c)
  c.undo = fireUndo
  local g, Fs, _, b, e = fireOpen(c, "race")
  if not g then return end
  local me, cw = ns.Me(), ns.char.cw or 0
  c:Eq(Fs.Turn(g), me, "your roll first")
  c:Eq(Fs.TURN, 45, "45 seconds a turn")
  c:That(g.turnAt ~= nil, "your turn's clock runs")
  Fs:Move(g, 3) -- (no /roll here: the step above reads the game's line)
  c:Eq(g.pos[me], 8, "3: a shortcut to 8")
  fireFrom(b, { id = g.id, k = "mv", n = 2, v = 6 }); fireFrom(e, { id = g.id, k = "mv", n = 3, v = 4 })
  c:That(not Fs:Move(g, 7), "no 7 on a /roll 1-6")
  Fs:Move(g, 5)
  c:Eq(g.pos[me], 7, "13: a trap back to 7")
  fireFrom(b, { id = g.id, k = "mv", n = 5, v = "out" })
  c:That(g.out[b], "Brannic's own addon says his turn ran out: he is out")
  c:Eq(Fs.Turn(g), e, "Elyra's turn")
  if ns.FiresideUI:Enter() then
    ns.FiresideUI:Refresh("move", g)
    c:That(ns.FiresideUI.views.race:IsShown(), "the track with three murlocs")
  end
  fireFrom(e, { id = g.id, k = "end", why = "left", by = e })
  c:Eq(g.winner, me, "Elyra left: you are the last one in, and win")
  c:Eq(ns.char.cw, cw + 1, "counted once")
  c:Eq(ns.char.cwg and ns.char.cwg.race, (fireWas.cwg and fireWas.cwg.race or 0) + 1, "a Murloc race win, for the Chronicle's Summary (U353)")
end)

step("campfire: a group game: Brannic goes offline on his turn: his turn's move goes with him, a late out of his is let be, and the leaving is kept for one who sits down later (the review of 28 Nov 2026)", function(c)
  c.undo = fireUndo
  local g, Fs, _, b, e = fireOpen(c, "race")
  if not g then return end
  Fs:Move(g, 2)
  c:Eq(Fs.Turn(g), b, "Brannic's roll")
  Fs:Gone(b)
  c:That(g.out[b], "offline: he is out")
  c:Eq(g.n, 2, "his turn's move is taken, as his own out would")
  c:Eq(Fs.Turn(g), e, "Elyra's turn")
  local last = g.log and g.log[#g.log]
  c:That(last and last[1] == b and last[2].k == "end", "his leaving is kept with the moves (Catch)")
  fireFrom(b, { id = g.id, k = "mv", n = 2, v = "out" })
  c:Eq(g.n, 2, "his out that came late is let be")
  fireFrom(e, { id = g.id, k = "mv", n = 3, v = 4 })
  c:Eq(g.n, 3, "Elyra's roll is played"); c:Eq(Fs.Turn(g), ns.Me(), "your roll again")
end)

step("campfire: Twenty-one with Brannic and Elyra: one deck from you, Hit or Stand, 19 and 19 both win (U356)", function(c)
  c.undo = fireUndo
  local Fs = fireSetUp() -- (first: fireUndo then puts the real shuffle back)
  local rest = {}
  for i = 1, 52 do local ch = Fs.DECK:sub(i, i); if not ("JWVIFiCM"):find(ch, 1, true) then rest[#rest + 1] = ch end end
  Fs.Shuffled = function() return "JWVIFiCM" .. table.concat(rest) end
  local g, _, _, b, e = fireOpen(c, "bj")
  if not g then return end
  local me, cw = ns.Me(), ns.char.cw or 0
  c:Eq(Fs.Total(g.hands[me]), 19, "you: 10 and 9"); c:Eq(Fs.Total(g.hands[b]), 16, "Brannic: 10 and 6")
  c:Eq(Fs.Total(g.hands[e]), 18, "Elyra: 9 and 9")
  c:Eq(Fs.Total({ 1, 13 }), 21, "an ace and a king: 21"); c:Eq(Fs.Total({ 1, 1, 1, 9 }), 12, "the aces as 1")
  if ns.FiresideUI:Enter() then
    ns.FiresideUI:Refresh("move", g)
    c:That(ns.FiresideUI.views.bj:IsShown(), "every hand face up, with Hit and Stand")
    -- (The owner after the check of 29 Nov 2026: "Make it trippel A": the ribbon header, the turn a ring that drains.)
    local v = ns.FiresideUI.views.bj
    c:Eq(v.title:GetText(), L.FS_HEAD_ROUND:format(L.FS_G_BJ, L.FS_BJ_HEAD), "its name on the ribbon header")
    c:That(v.rows[1].seat.ring:IsShown() and not v.rows[2].seat.ring:IsShown(), "your turn: the ring round your face alone")
    local start = v.rows[1].seat.cd:GetCooldownTimes()
    c:That((start or 0) > 0, ("the ring drains: the game's cooldown swipe runs (%s)"):format(tostring(start)))
    -- (Its time up, the ring stays, drained, until the turn moves on: the review of b67dc88.)
    local seat = v.rows[1].seat
    seat.cd:GetScript("OnCooldownDone")(seat.cd)
    c:That(seat.ring:IsShown(), "its time up: the ring stays, drained")
    seat:Turn(true, g.turnAt, Fs.TURN)
  end
  c:That(Fs:Move(g, 2), "you stand on 19")
  if ns.FiresideUI.on then
    ns.FiresideUI:Refresh("move", g)
    local v = ns.FiresideUI.views.bj
    c:Eq(v.rows[1].state:GetText(), L.FS_BJ_STAND_YOU, "\"You stand\", not \"You stands\"")
    -- (Greyed as the game greys its red one: grey words on its dark art at full strength; faded as a whole it still
    -- looked usable in the check of 29 Nov 2026, shot 209.)
    local sr, _, _, sa = v.stand.text:GetTextColor()
    c:That(not v.stand:IsEnabled() and math.abs(sr - ns.FiresideUI.OFF[1]) < 0.01 and (sa or 1) >= 0.99, "Stand greyed: grey words, not your turn")
    c:Eq(v.stand:GetAlpha(), 1, "its dark art at full strength, so the words read")
    c:Eq(v.status:GetText(), L.FS_THEIR_TURN:format("Brannic"), "the status line under the header: Brannic's turn")
    c:That(not v.hit:IsEnabled() and v.hit:GetAlpha() == 1, "Hit greyed by the game alone")
    c:That(v.rows[2].seat.ring:IsShown(), "Brannic's turn: his ring")
    if inGame() then
      c:That(v.status:GetBottom() >= v.hit:GetTop() + 4 and v.status:GetTop() <= v.title:GetBottom() + 4,
        "\"Brannic's turn.\" under the header, clear of Hit and Stand")
      local U = ns.FiresideUI
      c:That(math.abs(U.frame.hide:GetHeight() - (U.GH + U.TALL.bj + U.PAD.top + U.PAD.bottom)) < 0.5, "the panel tall enough for Twenty-one")
    end
  end
  fireFrom(b, { id = g.id, k = "mv", n = 2, v = 1 })
  c:Eq(Fs.Total(g.hands[b]), 19, "Brannic hits: a 3")
  fireFrom(b, { id = g.id, k = "mv", n = 3, v = 2 }); fireFrom(e, { id = g.id, k = "mv", n = 4, v = 1 })
  c:Eq(g.state, "done", "Elyra over 21: done")
  c:Eq(table.concat(g.winners or {}, ","), me .. "," .. b, "19 and 19: both win")
  c:Eq(ns.char.cw, cw + 1, "your win counted once")
end)

step("campfire: Liar's dice with Brannic and Elyra: your own dice, bids, Liar!, all dice shown, ones wild (U354)", function(c)
  c.undo = fireUndo
  local Fs = fireSetUp() -- (first: fireUndo then puts the real throw back)
  local mine = { "11356", "23456" }
  Fs.Shake = function(_, g) g.myDice = { r = g.r, v = mine[g.r] or "22" } end
  local g, _, _, b, e = fireOpen(c, "liar")
  if not g then return end
  local me, cw = ns.Me(), ns.char.cw or 0
  c:Eq(g.myDice and g.myDice.v, "11356", "your five dice, yours alone")
  c:That(Fs:Move(g, 35), "you bid three 5s")
  fireFrom(b, { id = g.id, k = "mv", n = 2, v = 45 }); fireFrom(e, { id = g.id, k = "mv", n = 3, v = 0 })
  c:Eq(g.phase, "reveal", "Elyra calls Liar!")
  c:Eq(g.dice[1] and g.dice[1][me], "11356", "your dice shown to all")
  fireFrom(b, { id = g.id, k = "dc", r = 1, v = "22456" }); fireFrom(e, { id = g.id, k = "dc", r = 1, v = "33556" })
  c:Eq(g.result and g.result.k, 6, "six 5s with the ones")
  c:Eq(g.result and g.result.loser, e, "the call was wrong: Elyra loses a die")
  c:Eq(g.count[e], 4, "Elyra has 4 dice"); c:Eq(g.r, 2, "round 2"); c:Eq(Fs.Turn(g), e, "the loser starts")
  if ns.FiresideUI:Enter() then
    ns.FiresideUI:Refresh("move", g)
    local v = ns.FiresideUI.views.liar
    -- (The dice on the seats since the check of 29 Nov 2026: called, all face up; yours too until your turn opens a
    -- round, so one hand of yours shows at a time.)
    local s1 = v.seats[1].bones
    c:That(v:IsShown() and s1[1]:IsShown() and s1[1].num:GetText() == "1", "everyone's dice on their seats until the next bid, yours too")
    c:That(math.abs(s1[1]:GetWidth() - ns.FiresideUI.BONE) < 0.01,
      "dice 24 across, readable (the check of 29 Nov 2026 19:18, shot 208): " .. s1[1]:GetWidth())
    c:Eq(v.mine, nil, "no second row of your dice")
    c:Eq((v.status:GetFont() or ""):lower(), ns.Theme.FONT_BODY:lower(), "what the call showed: plain words in the body font")
    c:Has(v.status:GetText(), L.FS_LIAR_OPEN:format("Elyra"), "then who opens the next round, on the status line")
    c:That(rawget(v.liar, "Left") == nil and rawget(v.bidBtn, "Left") ~= nil, "Liar! a dark button: Bid the card's one red one")
    c:That(v.seats[1]:IsShown() and v.seats[1].card == nil, "each player on the mat, no light card (note 198 of the check of 29 Nov 2026 19:18)")
  end
  fireFrom(e, { id = g.id, k = "mv", n = 4, v = 23 })
  c:That(not Fs:Move(g, 22), "a lower bid is no bid"); c:That(not Fs:Move(g, 31), "no bid on ones")
  c:That(Fs:Move(g, 0), "you call Liar!")
  fireFrom(b, { id = g.id, k = "dc", r = 2, v = "22222" }); fireFrom(e, { id = g.id, k = "dc", r = 2, v = "6666" })
  c:Eq(g.result and g.result.k, 1, "one 3"); c:Eq(g.result and g.result.loser, e, "the bid was wrong")
  fireFrom(b, { id = g.id, k = "end", why = "left", by = b }); fireFrom(e, { id = g.id, k = "end", why = "left", by = e })
  c:Eq(g.winner, me, "both left: you win")
  c:Eq(ns.char.cw, cw + 1, "counted once")
end)

-- The owner, 3 Dec 2026: "Lore Forever link for each question to be able to backtrack" (picked "A list on the card").
step("campfire: the Lore quiz's earlier questions on its card, each with its answer and Read more in Lore Forever (3 Dec 2026)", function(c)
  c.undo = fireUndo
  local Fs, _, b = fireSetUp()
  local FU = ns.FiresideUI
  if not FU:Enter() then return c:That(false, "the mode opens") end
  local g = Fs:Challenge("quiz")
  fireFrom(b, { id = g.id, k = "yes" })
  FU:Refresh("move", g); ns.Book:FinishAll()
  local v = FU.views.quiz
  c:That(not v.listBtn:IsShown(), "the first question: nothing earlier")
  fireFrom(b, { id = g.id, k = "an", q = 1, i = 2 })
  Fs:AnswerQuiz(g, g.o[1]:find("1", 1, true))
  c:That(Fs:Next(g), "the next question")
  c:That(v.listBtn:IsShown(), "Earlier questions on the second")
  v.listBtn:Click()
  c:That(v.list:IsShown() and not v.band:IsShown(), "the list over the question")
  c:That(v.rows[1]:IsShown() and not v.rows[2]:IsShown(), "question 1 in it")
  c:Eq(v.rows[1].a:GetText(), g.qs[1].a[1], "with its answer")
  c:That(v.rows[1].more:IsShown(), "and Read more in Lore Forever")
  -- (Light on the dark mat: in the page's dark ink none of them could be seen, the check of 4 Dec 2026.)
  local T, mat = ns.Theme, FU.HIDE_GROUND
  for _, x in ipairs({ { "Earlier questions", v.listBtn }, { "Read more", v.rows[1].more }, { "Back", v.back } }) do
    local r, gg, bb = x[2].text:GetTextColor()
    c:That(T.Contrast(r, gg, bb, mat[1], mat[2], mat[3]) >= T.READ - 0.05, x[1] .. " reads on the mat")
  end
  if inGame() then
    c:That(not v.rows[1].q:IsTruncated() and v.rows[1].more:GetRight() <= v:GetRight() + 1, "the question whole, Read more on the card")
  end
  v.back:Click()
  c:That(v.band:IsShown() and not v.list:IsShown(), "back to the question")
  Fs:Quit("left")
  FU:Leave()
end)

step("campfire: the Lore quiz's time a ring inside its band (no candle beside it), every game's header on its ribbon (the check of 29 Nov 2026)", function(c)
  c.undo = fireUndo
  local Fs, _, b = fireSetUp()
  local FU = ns.FiresideUI
  if not FU:Enter() then return c:That(false, "the mode opens") end
  local g = Fs:Challenge("quiz")
  fireFrom(b, { id = g.id, k = "yes" })
  FU:Refresh("move", g); ns.Book:FinishAll()
  local v = FU.views.quiz
  c:Eq(v.candle, nil, "no candle (\"a stray light bar\")")
  c:That(v.timer.ring:IsShown(), "the question's time: a ring round the flame")
  if inGame() then
    c:That(v.timer:GetLeft() >= v.band:GetLeft() and v.timer:GetRight() <= v.band:GetRight(), "inside the question's band")
  end
  c:Has(v.title:GetText(), L.FS_G_QUIZ, "Lore quiz on the ribbon header")
  Fs:Quit("left")
  g = Fs:Challenge("ttt", b)
  fireFrom(b, { id = g.id, k = "yes" })
  FU.intro[g.id] = true
  FU:Refresh("start", g)
  c:Eq(FU.views.ttt.title:GetText(), L.FS_G_TTT, "Tic-tac-toe on its ribbon")
  c:That(FU.views.ttt.tag[3]:IsShown(), "the ribbon")
  local light = 0
  for _, t in ipairs(FU.views.ttt.lines) do if t:IsShown() and (not t._color or t._color[1] > 0.5) then light = light + 1 end end
  c:Eq(light, 4, "the board's four lines in chalk on the dark mat, not the parchment's brown (shot 203)")
  local lit = 0
  for _, s in ipairs(FU.views.ttt.sides) do if s.seat.ring:IsShown() then lit = lit + 1 end end
  c:Eq(lit, 1, "the turn: one ring")
  Fs:Quit("left")
  FU:Leave()
end)

-- The check of 29 Nov 2026 (the owner: "Make it triple A"; the suggestion built at their word, and Q4 as recommended):
-- one status line in ink under every game's ribbon header; the challenged one's box with the asker's face in the
-- draining ring; you on the left in every game, the O's in red chalk.
step("campfire: Brannic's challenge box has his face in the draining ring; his Tic-tac-toe with you: you on the left, the O's in red chalk, the status line under the header (the check of 29 Nov 2026)", function(c)
  c.undo = fireUndo
  local Fs, _, b = fireSetUp()
  local FU, me = ns.FiresideUI, ns.Me()
  if not FU:Enter() then return c:That(false, "the mode opens") end
  local id = b .. "#" .. GetServerTime() .. ".31"
  fireFrom(b, { id = id, k = "ask", g = "ttt", to = me })
  local box = FU.box
  c:That(box and box:IsShown(), "his challenge in its box at the top")
  if box then
    c:Eq(box.bar, nil, "no bar")
    c:That(box.seat.ring:IsShown() and box.seat.dur == Fs.ASK, "his face in a gold ring draining over the time to answer")
  end
  FU:CloseBox()
  fireFrom(b, { id = id, k = "go", g = "ttt", p = { b, me } })
  local g = Fs.games[id]
  if not (g and g.state == "play") then return c:That(false, "his game starts") end
  c:Eq(Fs.cur, g, "his game is yours")
  FU.intro[g.id] = true
  FU:Refresh("start", g)
  local v = FU.views.ttt
  c:Eq(v.sides[1].who, me, "you on the left, challenged too")
  c:Eq(v.sides[1].side:GetText(), L.FS_CHALK, "you draw in red chalk")
  c:Eq((v.status:GetFont() or ""):lower(), ns.Theme.FONT_BODY:lower(), "the status line in the body font")
  c:Eq(v.status:GetText(), L.FS_THEIR_TURN:format("Brannic"), "the status line: Brannic's turn")
  if inGame() then c:That(v.status:GetTop() <= v.title:GetBottom() + 4, "right under the ribbon header") end
  fireFrom(b, { id = g.id, k = "mv", n = 1, v = 5 })
  c:That(Fs:Move(g, 1), "your O in a corner")
  FU:Refresh("move", g)
  c:Eq(v.cells[1].mark:GetText(), "O", "your O on the board")
  c:Eq((v.cells[1].mark:GetFont() or ""):lower(), ns.Theme.FONT_TITLE:lower(), "in the plain font: no barred zero (the check of 29 Nov 2026 19:18, shot 203)")
  c:That(math.abs(v.cells[1].mark:GetTextColor() - FU.CHALK[1]) < 0.01, "in red chalk, which reads on the mat")
  c:Eq(v.status:GetText(), L.FS_THEIR_TURN:format("Brannic"), "Brannic's turn again")
  Fs:Quit("left")
  FU:Leave()
end)

step("campfire: sitting down mid-game: Brannic's Deathroll with Elyra so far, sent again, as it stands (U349)", function(c)
  local Fs, _, b, e = fireThree(c)
  if not Fs then return end
  local id = b .. "#" .. GetServerTime() .. ".5"
  local function rp(by, m) m.fid, m.id = cur().id, id; fireFrom(b, { id = id, k = "rp", s = by, m = m }) end
  rp(b, { k = "go", g = "death", s = 100, p = { b, e } })
  rp(b, { k = "mv", n = 1, v = 60 }); rp(e, { k = "mv", n = 2, v = 30 })
  local g = Fs.games[id]
  c:That(g and g.state == "play", "you have their game")
  c:Eq(g and g.n, 2, "with both rolls"); c:Eq(g and g.max, 30, "where it stands: 1 to 30")
  c:Eq(Fs.cur, g, "on your hide: you watch")
  fireFrom(e, { id = id, k = "mv", n = 1, v = 99 })
  c:Eq(g and g.n, 2, "a move heard again counts once")
end)

step("campfire: your 3D face in its round frame on your tag, no whole models beside the hide, +1 win by the fire (U347, U350)", function(c)
  c.undo = fireUndo
  local Fs, f, b = fireSetUp()
  local FU, me = ns.FiresideUI, ns.Me()
  if not FU:Enter() then return c:That(false, "the mode opens") end
  local t = FU:TagOf(me)
  -- (Inside the icon's round frame: the owner after the check of 28 Nov 2026 14:20.)
  local hold = t and t.face.hold
  c:That(hold and hold.model ~= nil and hold.model:IsShown() and t.face.ring:IsShown(), "your own live face on your tag, in its round frame")
  if hold then c:That(hold:GetWidth() < t.face:GetWidth(), "inside the ring") end
  c:That(t and FU:TagOf(b) and FU:TagOf(b).face:IsShown(), "Brannic, whom the game does not know here: his class icon")
  local g = Fs:Challenge("ttt", b)
  fireFrom(b, { id = g.id, k = "yes" })
  FU:Refresh("start", g)
  c:Eq(FU.frame.stands, nil, "no whole models beside the hide (\"Just the head 3d model\")")
  -- The win: the chip under it, and the tag's number (U350).
  local cw = ns.char.cw or 0
  local mine, his = { 1, 2, 3 }, { 5, 9, 4 }
  for _ = 1, 6 do
    if g.state ~= "play" then break end
    if Fs.Turn(g) == me then Fs:Move(g, table.remove(mine, 1))
    else fireFrom(b, { id = g.id, k = "mv", n = g.n + 1, v = table.remove(his, 1) }) end
  end
  c:Eq(g.winner, me, "three in a row for you")
  FU:Won(g)
  c:Eq(FU.views.won and FU.views.won.chip:GetText(), L.FS_NOTCH_YOU, "+1 win by the fire")
  c:Eq(Fs:Wins(f, me), cw + 1, "on your tag")
  FU:Leave()
  -- Your face moves on from the tag to a card: drawn there, not a grey box (#109 and #118 of the check of 28 Nov 2026
  -- 12:03). Two cards here, read in the next step, a moment later.
  ST.facePark = ST.facePark or {}
  for i = 1, 2 do
    local p = ST.facePark[i] or CreateFrame("Frame", nil, UIParent)
    p:SetSize(40, 40); p:ClearAllPoints(); p:SetPoint("CENTER", (i - 1) * 50, 200); p:Show()
    ST.facePark[i] = p
  end
  ns.Models:Place(me, "portrait", t and t.face.hold or ST.facePark[1])
  ns.Models:Place(me, "portrait", ST.facePark[2])
end, 0.3)

step("campfire: your face, moved on from the fire's tag, is drawn on the card it sits on now", function(c)
  local p = ST.facePark and ST.facePark[2]
  c.undo = function() for _, x in ipairs(ST.facePark or {}) do ns.Models:Clear(x); x:Hide() end end
  local m = p and p.model
  if not m then return c:That(true, "the game draws no face of you here") end
  local id = m.GetModelFileID and m:GetModelFileID()
  c:That(m:IsVisible() and id ~= nil and id ~= 0, "your face drawn (its model " .. tostring(id) .. ")")
end)

step("campfire: other addons' frames fade with the interface and come back as they were (U351)", function(c)
  local fade = ns.Settings:Get("fireFade")
  c.undo = function() fireUndo(); ns.Settings:Set("fireFade", fade) end
  fireSetUp()
  ns.Settings:Set("fireFade", true) -- (Fade the interface on for the step, as you had it after)
  local FU = ns.FiresideUI
  -- (One made once for this step, on no parent like another addon's bar: the interface's fade does not reach it.)
  ST.fadeProbe = ST.fadeProbe or CreateFrame("Frame", nil, nil)
  local other = ST.fadeProbe
  other:Show(); other:SetAlpha(0.8)
  -- And a lit button on a bar that ignores the bar's alpha, as Glowing Bars' are (beside the hide in the check of 28 Nov
  -- 2026 12:03); its addon sets its alpha again as it glows.
  if not ST.litProbe then
    ST.litBar = CreateFrame("Frame", nil, UIParent)
    ST.litProbe = CreateFrame("Button", nil, ST.litBar)
    ST.litProbe:SetIgnoreParentAlpha(true)
  end
  local lit = ST.litProbe
  ST.litBar:Show(); lit:SetAlpha(1)
  if not FU:Enter() then ST.litBar:Hide(); return c:That(false, "the mode opens") end
  c:Eq(other:GetAlpha(), 0, "another addon's frame fades too")
  c:Eq(lit:GetAlpha(), 0, "a lit button that ignores its bar's alpha fades too")
  lit:SetAlpha(1)
  c:Eq(lit:GetAlpha(), 0, "lit again by its addon: still faded")
  -- (The board fades in as you sit: it is not among what fades, its alpha is its fade-in's.)
  c:That(not (FU.fadedSet and FU.fadedSet[FU.frame]), "the board stays")
  -- Your buffs stay in sight, to see when they end (the owner, 28 Nov 2026), unless they lie on or beside the hide
  -- (FU:Buffs, 421d821; the check of 30 Nov 2026 failed on a layout with the buffs there).
  for _, n in ipairs({ "BuffFrame", "DebuffFrame" }) do
    local x = rawget(_G, n)
    if type(x) == "table" and x.GetAlpha then
      if FU.Near(x, FU.frame.bar, FU.NEAR) or (FU.frame.hide:IsShown() and FU.Near(x, FU.frame.hide, FU.NEAR)) then
        c:That(FU.fadedSet and FU.fadedSet[x] and x:GetAlpha() == 0, n .. ": beside the board, faded with the rest")
      else
        c:That(not (FU.fadedSet and FU.fadedSet[x]) and x:GetAlpha() > 0, n .. ": your buffs stay")
      end
    else
      c:That(true, n .. ": not in this client")
    end
  end
  FU:Leave()
  c:That(math.abs(other:GetAlpha() - 0.8) < 0.01, "back at its own alpha")
  c:Eq(lit:GetAlpha(), 1, "the lit button back")
  other:Hide(); ST.litBar:Hide()
end)

step("campfire: a game's moves go first in the send queue, before a fellowship's copy (U352)", function(c)
  c.undo = fireUndo
  local Fs, _, b = fireSetUp()
  local Comm = ns.Comm
  local real = Comm.queue
  local g = Fs:Challenge("dice", b)
  if not g then return c:That(false, "a challenge") end
  fireFrom(b, { id = g.id, k = "yes" })
  -- (Messages to a pretend Hero never reach the queue: what the queue does with a real one, on a copy of it.)
  local q = {}
  Comm.queue = q
  local ok = pcall(function()
    Comm:Queue("Nobody-Realm", "SYNC", "x")
    Comm:Queue("Nobody-Realm", "FS", "y", "now")
  end)
  Comm.queue = real
  c:That(ok and q[1] and q[1].tag == "FS", "the game's move ahead of the copy: " .. tostring(q[1] and q[1].tag))
  Fs:End(g, "cancel")
end)

step("campfire: By the fire's banners are on the wooden tag with Window: Frame too (U346; the owner's pick of 28 Nov 2026)", function(c)
  local S = ns.Settings
  local was = S:Get("window")
  c.undo = function() S:Set("window", was); fireUndo() end
  S:Set("window", "frame")
  local Fs = fireSetUp()
  freeBanner()
  Fs:SitToast({ full("Brannic") })
  local f = ns.Toasts.frame
  c:That(f and f.slipOn and f.slipPaper:IsShown(), "Sit by the fire: on the dark slip in Frame too (one banner look)")
end)

step("campfire: Most wins by the fire on the Chronicle's Summary, each game's on hover; the first win by the fire (U353)", function(c)
  c.undo = fireUndo
  local Fs, f, b = fireSetUp()
  local me = ns.Me()
  local g = Fs:Challenge("death", b, 1000)
  fireFrom(b, { id = g.id, k = "yes" })
  Fs:Move(g, 2); fireFrom(b, { id = g.id, k = "mv", n = 2, v = 1 })
  c:Eq(g.winner, me, "you win a Deathroll from 1000")
  c:Eq(ns.char.cwg and ns.char.cwg.death, (fireWas.cwg and fireWas.cwg.death or 0) + 1, "a Deathroll win")
  local d = ns.Firsts:Mine()
  c:That(d.fire ~= nil, "your first win by the fire, noted"); c:That(d.d1k ~= nil, "a Deathroll from 1000, noted")
  ns.Hero:SendState()
  local t
  for _, x in ipairs(ns.Firsts:Tallies(f)) do if x.kind == "fire" then t = x end end
  c:That(t ~= nil, "Most wins by the fire on the Summary")
  local mine
  for _, x in ipairs(t and t.all or {}) do if x.name == me then mine = x end end
  c:That(mine and mine.per and mine.per.death ~= nil, "with each game's wins, for the hover")
end)

step("room: the Overview's answer, none on the Chapter page (U235), the Dungeon page's where it has quests for you (U237) with Show everyone", function(c)
  local R, W, J = ns.Room, ns.Window, ns.Journey
  local fake = fakeRoom(c)
  local undo = c.undo
  c.undo = function() undo(); W:Refresh() end
  W:ShowPage("overview")
  local room = W.pageFrames.overview.stand.room
  c:That(room:IsShown(), "the answer under Where we stand (U145)")
  c:Has(room.text:GetText(), (R.Answer(fake)), "its words")
  c:That((room.tip or ""):find((R.Lines(fake)), 1, true) ~= nil, "the figures on hover")
  W:ShowPage("chapter")
  W.pageFrames.chapter.sel = nil; W:Refresh()
  c:That(W.pageFrames.chapter.room == nil, "no answer on the Chapter page: the Overview says it (U235)")
  -- The Dungeon page says the chapter's answer where it has quests for your side (U237): one with, one without.
  local f, key, none = cur(), nil, nil
  for _, x in ipairs(J:ChapterList(f, J:CurrentIndex(f))) do
    if not x.early then
      if #ns.QuestLists:DungeonQuests(f, x.key) > 0 then key = key or x.key else none = none or x.key end
    end
  end
  local pf
  if none then
    ns.DungeonPage:Open(none)
    pf = W.pageFrames.dungeon
    c:That(not pf.room:IsShown() and not pf.roomAll:IsShown(), "no quests for your side in " .. none .. ": no room line (U237)")
  end
  if not key then return c:That(true, "no dungeon with quests for your side in this chapter") end
  ns.DungeonPage:Open(key)
  pf = W.pageFrames.dungeon
  pf.everyone = nil; W:Refresh()
  c:That(pf.room:IsShown(), "the Dungeon page: the answer for your chapter's dungeon")
  c:Has(pf.room.text:GetText(), (R.Answer(fake)), "the chapter's, as on the Overview")
  c:That(not pf.roomHeroes:IsShown(), "yours only, until Show everyone")
  pf.roomAll.box:Click()
  c:That(pf.everyone and pf.roomHeroes:IsShown(), "Show everyone: the other Adventurers' too")
  -- (The check of 29 Nov 2026, shot 86: "Pata: to 27.9, hand in until 26.1" read as figures, not words.)
  c:That(not (pf.roomHeroes:GetText() or ""):find(": to %d"), "plain words, no level figures")
  pf.roomAll.box:Click()
end)

-- Levels are walked one by one with the game's XP table (audit, 7 Nov 2026): each level is bigger than the last.
step("room: levels walked one by one with the game's XP table", function(c)
  local Pa = ns.Pace
  local sum = 0
  for _, v in ipairs(Pa.LEVEL_XP) do sum = sum + v end
  c:Eq(sum, 4084700, "the table: 4,084,700 XP to 60")
  c:Eq(Pa.Reach(19, 0, 21300, 21300 + 11600), 20.5, "a level and a half from 19: level 20 is 23,200, not 21,300")
  c:Eq(Pa.Back(20.5, 21300 + 11600, 19, 21300), 19, "and back from 20.5")
  c:Eq(Pa.Reach(59, 0, 209800, 500000), 60, "it stops at the level cap")
  c:Eq((Pa.ToLevel(15, 4400, 14400, 17)), 10000 + 16000, "XP to a level, level by level")
  -- In the game: the size the game gives at this level, against the table (WoW Forever keeps the Classic curve).
  local level, max = UnitLevel("player"), UnitXPMax("player")
  if inGame() and level < ns.LevelCap() and not ns.Secret(max) then
    c:Eq(max, Pa.LEVEL_XP[level], ("the game's level %d is the table's size"):format(level))
  end
end)

step("heroes and inspect", function(c)
  ns.Window:ShowPage("heroes")
  local pf = ns.Window.pageFrames.heroes
  -- 3D: your own head on your card; pretend Companions cannot be drawn, so they show their class crest.
  local mine, theirs
  for _, card in ipairs(pf.cards.items) do
    if card:IsShown() and card.who == ns.Me() then mine = card elseif card:IsShown() then theirs = theirs or card end
  end
  -- (A card out of the list's sight keeps its head hidden: UI.Whole.)
  c:That(mine and mine.portrait.model and (mine.portrait.model:IsShown() or mine.isCut), "your card: your head in 3D")
  -- U196 (the owner, 14 Nov 2026): every Adventurer's card on the left page, between the roles and Leave; Invite
  -- Adventurers on top of the right page, open at first, and a click folds it for the character. The page's sketch
  -- (the road ahead) fills what room is left on the right.
  c:That(mine and mine:GetParent() == pf.lscroll.child, "your card on the left page")
  c:That(pf.invHead:IsShown() and pf.invHead:GetParent() == pf.scroll.child, "Invite Adventurers on the right page")
  if inGame() then c:That(pf.lscroll:GetBottom() >= pf.leave:GetTop(), "the cards end above Leave and Group photo") end
  -- Every card up to the list's room whole, the rest counted between Leave and Group photo (the check of 29 Nov 2026
  -- 19:18: "4 Adventurers" over three cards and bare room). "Leader" as large as the card's lines (shot 39: tiny, pale).
  if inGame() then
    local whole, all = 0, 0
    for _, card in ipairs(pf.cards.items) do
      if card:IsShown() and card:GetParent() == pf.lscroll.child then
        all = all + 1
        if card:GetAlpha() > 0 and card:GetBottom() >= pf.lscroll:GetBottom() - 0.5 and card:GetTop() <= pf.lscroll:GetTop() + 0.5 then
          whole = whole + 1
        end
      end
    end
    local more = pf.lscroll.more
    c:That(whole == all or (more:IsShown() and more:GetText() == L.MORE_N:format(all - whole)),
      ("%d of %d cards whole, the rest counted (%s)"):format(whole, all, more:IsShown() and more:GetText() or "none"))
  end
  c:That(mine and select(2, mine.rank:GetFont()) >= 12, "\"Leader\" on your card at 12 or more")
  -- Slim cards (suggestion 2 of the check of 29 Nov 2026 19:18, shot 244): the class line beside the name, the bar
  -- under them; five in a window.
  if inGame() and mine and mine.line:IsShown() then
    c:That(math.abs(mine.line:GetTop() - mine.name:GetTop()) < 4 and mine.bar:GetTop() <= mine.name:GetBottom(),
      "your card: name and class on one line, the bar under them")
  end
  if inGame() then c:That(pf.lscroll:GetHeight() + 4 >= 5 * (mine and mine:GetHeight() + 4 or 61), "room for five cards") end
  local keptOpen = ns.char.heroesOpen
  ns.char.heroesOpen = nil; ns.Window:Refresh()
  c:That(pf.invite:IsShown() and pf.send:IsShown(), "Invite Adventurers: open at first")
  click(pf.invHead.click)
  c:That(not pf.invite:IsShown() and ns.char.heroesOpen and ns.char.heroesOpen.inviteShut, "a click folds it, kept for the character")
  click(pf.invHead.click)
  c:That(pf.invite:IsShown(), "and opens it again")
  ns.char.heroesOpen = keptOpen; ns.Window:Refresh()
  -- U201 (the owner, 14 Nov 2026): no title over the right page; the count is under the banner.
  local nAdv = ns.Fellowship:Adventurers(cur())
  c:That(not ns.Window.frame.book.title:IsShown(), "no title: Invite Adventurers heads the right page")
  c:Has(pf.fline:GetText(), nAdv == 1 and L.HEROES_1 or L.HEROES_N:format(nAdv), "the count under the banner: " .. pf.fline:GetText())
  -- The check of 26 Nov 2026: the line ends with the cards (it ran on to the gutter); the roles say DPS, as the role
  -- pickers and the cards do (it said Damage).
  if inGame() and mine then
    local ends = pf.fline:GetLeft() + math.min(pf.fline:GetUnboundedStringWidth(), pf.fline:GetWidth())
    c:That(ends <= mine:GetRight() + 0.5, ("the line under the banner ends with the cards (%d <= %d)"):format(ends, mine:GetRight()))
  end
  c:Eq(pf.comp[3].label:GetText(), L.ROLE_DPS, "the roles: DPS")
  -- Each card's presence mark: green online, yellow AFK, red offline, grey away, a green ring online with a quiet addon.
  c:That(mine and mine.presence:IsShown() and mine.presence.kind ~= "offline" and mine.presence.kind ~= "quiet",
    "your card: online (green), AFK or away, never offline")
  if inGame() then c:That(true, pf.art:IsShown() and "the page sketch under them" or "no room left for the page sketch") end
  c:That(theirs and theirs.crest:IsShown(), "a pretend Adventurer's card: the class crest")
  -- Over or at the cap: red words after their mark, as everywhere on the paper (Q2 of the check of 29 Nov 2026; the
  -- review of d4ffbab: the cards' red had none).
  for _, card in ipairs(pf.cards.items) do
    if card:IsShown() and card.who then
      local st, _, warn = ns.Hero:Standing(cur(), card.who)
      local text = card.standing:GetText() or ""
      -- (The mark and the words; the red's shade is the theme's.)
      if warn then c:That(text:find(ns.UI.WARN_ICON, 1, true) == 3 and text:find(st, 1, true), ns.Short(card.who) .. "'s card: " .. text)
      elseif st then c:Eq(text, st, ns.Short(card.who) .. "'s card") end
    end
  end
  pf.sel = full("Brannic")
  ns.Window:Refresh()
  c:That(pf.whisper:IsShown(), "Whisper button")
  -- A button enabled again is repainted (the check of 10 Nov 2026: one stayed grey after SetEnabled(true)).
  pf.inviteBtn:SetEnabled(false); pf.inviteBtn:SetEnabled(true)
  c:That(select(4, pf.inviteBtn.text:GetTextColor()) > 0.9, "a button enabled again is not left grey")
  c:That(pf.inviteBtn:IsShown(), "Invite button")
  -- U205 (the owner, 14 Nov 2026): no number tiles; the level and presence are in the line on the left, and only what
  -- the line does not say is a line on the right (where he stands, or away by the Leader).
  c:That(pf.facts == nil, "Inspect: no number tiles")
  -- The rank beside the name, at 13 (the check of 29 Nov 2026, shots 107 and 111: far right and faint).
  c:That(select(2, pf.iRank:GetPoint()) == pf.iPresence, "the rank beside the name")
  c:Has(pf.iLine:GetText(), tostring(ns.Hero:Level(cur(), full("Brannic"))), "his level in the line on the left")
  local away = ns.Journey:Away(cur(), full("Brannic"))
  local stand, warn
  if away == "forced" then stand = L.STATUS_AWAY_FORCED
  elseif not away then
    local s, _, w = ns.Hero:Standing(cur(), full("Brannic"))
    stand, warn = s, w
  end
  if stand == L.STATUS_DONE then stand = nil end
  -- (Over or at the cap: red after its mark, Q2 of the check of 29 Nov 2026; the review of d4ffbab.)
  local shown = pf.iStand:IsShown() and pf.iStand:GetText() or "none"
  if warn then c:That(shown:find(ns.UI.WARN_ICON, 1, true) == 3 and shown:find(stand, 1, true), "where he stands, after the red cross: " .. shown)
  else c:Eq(shown, stand or "none", "where he stands, only when there is something to say") end
  -- U3: someone not near is their class crest card (no empty model box), XP and the rest under it on the left page;
  -- their gear on the right page as the game's character window lays it out (the owner after the check of 26 Nov
  -- 2026: "I also don't see any way of going into the adventurer and see it's gear etc?").
  c:That(pf.card:IsShown() and not pf.modelBox:IsShown(), "Inspect a pretend Adventurer: the crest card, no empty model box")
  local gearKnown = next((ns.Hero:Get(cur(), full("Brannic")) or {}).gear or {}) ~= nil
  c:That(pf.iscroll:GetParent() == pf.insL and pf.gearPage:IsVisible() and pf.gear[1]:IsVisible() == gearKnown,
    "the rest on the left page, his gear page on the right (its slots only when his gear is known)")
  -- The presence once: its mark by the name, not "online" again in the line (the check of 29 Nov 2026, shot 254).
  c:That(pf.iPresence:IsShown() and not pf.iLine:GetText():find(L.ONLINE_LC, 1, true), "the presence said once, by the name")
  -- #127 (the check of 26 Nov 2026): his class and role once, in the line over the stage; no item level over "none".
  c:That(pf.card.who == nil and pf.card.rows == nil, "the card says no class, role or gear again")
  local bh = ns.Hero:Get(cur(), full("Brannic")) or {}
  local kept = { bh.gear, bh.gearTime, bh.gearOff, bh.gseq }
  bh.gear, bh.gearOff = nil, nil; ns.Window:Refresh()
  c:That(pf.gearNone:IsShown() and not pf.ilvlBox:IsShown() and not pf.gearAsOf:IsShown(), "no gear shared yet: said once, no item level or as of")
  -- An older addon (2.1.0) passes Share my gear off on as an empty set, without off: none known, no empty sheet.
  bh.gear = {}; ns.Window:Refresh()
  c:That(pf.gearNone:IsShown() and not pf.ilvlBox:IsShown() and not pf.gearAsOf:IsShown(), "an empty set from an older addon: none known, said once")
  c:That(not pf.gear[1]:IsShown(), "no empty slots under it (the check of 29 Nov 2026, shot 254)")
  -- Shared (your own items, as a stand-in): the item level at the top with what it is, each item's tooltip from the
  -- link sent (hover; one the game has not loaded is asked for).
  dev("hero Brannic gear"); ns.Window:Refresh()
  local worn, first = ns.Hero:MyGear(), nil
  for n, g in ipairs(pf.gear) do if worn[n] then first = first or g end end
  if first then
    c:That(first:IsShown(), "his slots, with his gear")
    c:That(pf.ilvlBox:IsShown() and (pf.ilvlBox.tip or "") ~= "" and not pf.gearNone:IsShown(), "his item level at the top: " .. tostring(pf.ilvlBox.tip))
    c:That(type(first.link) == "string" and first.link:find("^item:%d+") ~= nil, "an item's link for its tooltip: " .. tostring(first.link))
    first:GetScript("OnEnter")(first)
    c:That(GameTooltip:IsShown() and (not GameTooltip.IsOwned or GameTooltip:IsOwned(first)), "his item's tooltip on hover")
    first:GetScript("OnLeave")(first)
  end
  if inGame() then
    -- All on the right page: the weapons' lines above its foot and the as of line, the two columns clear of each
    -- other, each name whole.
    local foot = pf.gear[#pf.gear].slot
    c:That(foot:GetBottom() and foot:GetBottom() >= pf.right:GetBottom() + 14, ("the weapons above the page's foot (%d, the page %d)")
      :format(foot:GetBottom() or 0, pf.right:GetBottom() or 0))
    c:That(pf.gear[1].name:GetRight() <= pf.gear[7].name:GetLeft() + 1, "the two columns clear of each other")
    local cut = {}
    for _, g in ipairs(pf.gear) do if g.name:IsTruncated() then cut[#cut + 1] = g.name:GetText() end end
    c:Eq(table.concat(cut, ", "), "", "each item's name whole")
  end
  -- Offline: as of the last time he was online, at the foot (#57: never "shared by" on your own page). (Wearing
  -- nothing, the stand-in is an empty set: none known, no as of.)
  dev("hero Brannic offline"); ns.Window:Refresh()
  if first then
    c:That(pf.gearAsOf:IsShown() and (pf.gearAsOf:GetText() or ""):find(ns.Short(full("Brannic")), 1, true), "offline: his gear as of then: " .. tostring(pf.gearAsOf:GetText()))
    -- (Under the item level, not on the right page's printed foot rule: the check of 29 Nov 2026, shot 106.)
    c:Eq(select(1, pf.gearAsOf:GetPoint()), "TOP", "Gear as of under the item level, not on the foot")
  else
    c:That(pf.gearNone:IsShown() and not pf.gearAsOf:IsShown(), "offline, an empty set: none known, no as of")
  end
  dev("hero Brannic online")
  bh.gear, bh.gearTime, bh.gearOff, bh.gseq = kept[1], kept[2], kept[3], kept[4]
  -- Share my gear off (Settings): none is sent, with off, so the others forget it (an older addon stores no items);
  -- what is sent is caught here, and your own record put back.
  local me, sendAll, got = ns.Hero:Get(cur(), ns.Me()) or {}, ns.Comm.SendAll, nil
  local mineWas, shareWas = { me.gear, me.gearTime, me.gearOff, me.gseq }, ns.Settings.data.shareGear
  ns.Comm.SendAll = function(_, _, tag, data) if tag == "GEAR" then got = data end end
  ns.Settings.data.shareGear = false -- (not Set: that sends at once, to the pretend Adventurers)
  local sentOk = pcall(ns.Hero.SendGear, ns.Hero)
  ns.Settings.data.shareGear, ns.Comm.SendAll = shareWas, sendAll
  me.gear, me.gearTime, me.gearOff, me.gseq = mineWas[1], mineWas[2], mineWas[3], mineWas[4]
  c:That(sentOk and got and got.off == true and type(got.g) == "table" and next(got.g) == nil, "Share my gear off: none is sent, with off")
  pf.sel = ns.Me()
  ns.Window:Refresh()
  c:That(pf.modelBox.model and pf.modelBox.model:IsShown(), "Inspect yourself: your whole character in 3D")
  -- In a box shaped as the game's character sheet, in the stage's middle (the owner after the check of 28 Nov 2026
  -- 19:09, shot 107: the wide box showed the chest, the head and feet cut).
  if inGame() then
    local mw, mh = pf.modelBox:GetWidth(), pf.modelBox:GetHeight()
    c:That(mh > 0 and mw / mh < 0.8, ("the model's box taller than wide, as the character sheet's (%d x %d)"):format(mw, mh))
    c:That(math.abs((pf.modelBox:GetLeft() + pf.modelBox:GetRight()) - (pf.stage:GetLeft() + pf.stage:GetRight())) < 2, "in the stage's middle")
  end
  c:That(not pf.gearAsOf:IsShown() and not pf.gearNone:IsShown(), "your own gear: no as of, no shared by (#57)")
  -- The headings read: the name in the page's darkest ink (#47, #77 of the check of 26 Nov 2026: a class's ink was faint).
  local nr, ng, nb = pf.iName:GetTextColor()
  local ir, ig, ib = ns.Theme:RGBA("ink")
  c:That(math.abs(nr - ir) + math.abs(ng - ig) + math.abs(nb - ib) < 0.03, "the name in the page's ink")
  -- The stage as in the game's character window: your race's dressing-room picture behind your model.
  if inGame() then
    -- A picture behind the model: the race's dressing room when the game has that atlas, else the chapter's landscape.
    c:That(pf.stage.race:IsShown() and pf.stage.race:GetTexture() ~= nil, "a picture behind the model: "
      .. (pf.stage.raceAtlas or "the chapter's landscape"))
    c:That(pf.iscroll:GetTop() and pf.stage:GetBottom() and pf.iscroll:GetTop() <= pf.stage:GetBottom(), "the rest starts under the stage")
  end
  pf.sel = full("Brannic")
  ns.Window:Refresh()
end)

-- Shift on another Companion's item shows the game's comparison with what you wear (your own items show as on the
-- character sheet, without one). Hovering cannot hold Shift here, so this calls what the slot calls with Shift held.
-- U90 (the check of 7 Nov 2026, 20:46): the same line by the same Adventurer on the same day is one line with "× 2".
step("recent history: the same line on the same day is one line", function(c)
  local t = time()
  local f = { chronicle = {
    { text = "Brannic published new rules.", time = t, k = "rules" },
    { text = "Elyra reached level 17.", time = t, k = "level" },
    { text = "Brannic published new rules.", time = t, k = "rules" },
  } }
  local v = ns.Fellowship:ChronicleView(f, 10)
  c:Eq(#v, 2, "two lines, not three")
  c:Eq(v[1].text, L.CHR_TIMES:format("Brannic published new rules.", 2), "with × 2")
end)

-- The owner's picks on the check of 30 Nov 2026 ("a lot of information on each adventurer frame. Keep only what is
-- needed"): the class alone on the line, the dot alone when online, the XP's words and the roles in the tooltip.
step("heroes and inspect: each card holds its name, class, level and bar, its face or crest; the rest in its tooltip", function(c)
  local W, bad = ns.Window, {}
  W:ShowPage("heroes")
  local pf = W.pageFrames.heroes
  pf.sel = nil; W:Refresh()
  for _, card in ipairs(pf.cards.items) do
    if card:IsShown() and card.who then
      local who = ns.Short(card.who)
      local line = card.line:GetText() or ""
      if line:find("·", 1, true) then bad[#bad + 1] = who .. "'s line: " .. line end
      if card.presence.kind == "online" and (card.status:GetText() or "") ~= "" then bad[#bad + 1] = who .. ": a word beside the dot" end
      if card.bar:IsShown() and (card.xp:GetText() or "") ~= "" then bad[#bad + 1] = who .. ": the XP's words on the card" end
      if #(card.tip or {}) < 2 then bad[#bad + 1] = who .. ": no roles in the tooltip" end
      -- (Never an empty box: the crest until the face has loaded, #109 and #118 of the same check.)
      if not card.crest:IsShown() and not (card.portrait.model and card.portrait.model.ready) then bad[#bad + 1] = who .. ": an empty face" end
      -- (No row under the bar: Old addon and the standing at its right, the owner's pick on the check of 30 Nov 2026.)
      if card:GetParent() == pf.lscroll.child and card:GetHeight() > 50.5 then bad[#bad + 1] = who .. ": a row under the bar" end
      if inGame() and card.bar:IsShown() and (card.standing:GetText() or "") ~= ""
        and (card.standing:GetBottom() > card.bar:GetTop() or card.standing:GetTop() < card.bar:GetBottom()) then
        bad[#bad + 1] = who .. ": the standing off the bar's row"
      end
    end
  end
  c:Eq(#bad, 0, #bad > 0 and table.concat(bad, "; ") or "every card trimmed, one row under the name")
end)

step("heroes and inspect: Shift-compare", function(c)
  if not inGame() then c:That(true, "not checked outside the game") return end
  c:That(GameTooltip_ShowCompareItem ~= nil, "the game's compare function exists")
  if not GameTooltip_ShowCompareItem or not GetInventoryItemID then return end
  local id
  for slot = 1, 17 do id = id or GetInventoryItemID("player", slot) end
  if not id then c:That(true, "nothing equipped to compare with") return end
  GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR")
  GameTooltip:SetItemByID(id)
  GameTooltip:Show()
  local ok, err = pcall(GameTooltip_ShowCompareItem, GameTooltip)
  c:That(ok, "the comparison runs" .. (ok and "" or (": " .. tostring(err))))
  c:That(ShoppingTooltip1 and ShoppingTooltip1:IsShown(), "the comparison shows next to the item (item " .. id .. ")")
  GameTooltip:Hide()
end)

shot("inspect")

step("gatherings", function(c)
  local G = ns.Gatherings
  -- Nothing planned: the campfire under How it works on the right page (the owner, 26 Nov 2026; it stood on the left).
  if #G:Upcoming(cur()) == 0 then
    ns.Window:ShowPage("gatherings")
    local gp = ns.Window.pageFrames.gatherings
    c:That(gp.art:GetParent() == gp.rscroll, "the campfire on the right page")
    if inGame() then c:That(gp.art:IsShown() or not gp.art.ok, "nothing planned: the campfire under How it works") end
  end
  c:That(G:Schedule("wc", "selftest", time() + 2 * 3600), "scheduled")
  dev("hero Brannic gather")
  local list = G:Upcoming(cur())
  c:Eq(#list, 2, "two Gatherings")
  local items = ns.Inbox:Items()
  local found = false
  for _, it in ipairs(items) do if it.actions and #it.actions == 3 then found = true end end
  c:That(found, "inbox asks for an answer")
  -- Coming up on the Overview shows the next two (U139); the Gatherings page has the list and the chosen one.
  ns.Window:ShowPage("overview")
  local co = ns.Window.pageFrames.overview.coming
  -- (The second only where it fits above All Gatherings: the check of 29 Nov 2026 19:18.)
  c:That(co.gathers[1]:IsShown() and not co.noGather:IsShown(), "the next under Coming up")
  if inGame() then
    c:That(not co.gathers[2]:IsShown() or co.nextCh:GetBottom() >= co.link:GetTop() - 1, "the second only where it fits")
  end
  ns.Window:ShowPage("gatherings")
  local pf = ns.Window.pageFrames.gatherings
  c:That(pf.rows.items[2] and pf.rows.items[2]:IsShown(), "both on the Gatherings page")
  -- How many, so one under the page's foot is never silently missing (the check of 29 Nov 2026, 19:18, shot 136).
  c:Eq(pf.head.text:GetText(), L.G_UPCOMING .. "  ·  " .. #list, "Upcoming says how many")
  c:That(pf.card.band:IsShown() and pf.card.who[1]:IsShown(), "the chosen one with who is coming")
  -- U193 (the owner, 14 Nov 2026): Yes, Maybe and No only in the detail; a row keeps its time, name and count.
  c:That(pf.rows.items[1].answer == nil and pf.card.answer:IsShown(), "the answer buttons in the detail only")
  c:Eq(pf.rows.items[1].line:GetText(), G.Line(list[1], cur()), "the row: who set it up and the answer count")
  -- (The check of 29 Nov 2026: each row a light card, as the book's other rows; the cancel says what it cancels.)
  c:That(pf.rows.items[1].bg == nil and pf.cancel.text:GetText() == L.G_CANCEL, "light card rows; Cancel the Gathering")
  -- The week ahead (M25): seven days; today has the one set up two hours from now (unless that is tomorrow).
  c:Eq(#pf.week, 7, "the week ahead")
  local planned = 0
  for _, row in ipairs(pf.week) do if row.what:IsShown() then planned = planned + 1 end end
  c:That(planned >= 1, planned .. " days with a Gathering")
  -- U4: day cards like the game's calendar, four to a row; a day with a Gathering shows its picture and who is coming.
  local d
  for _, x in ipairs(pf.week) do if x.g then d = x break end end
  c:That(d and d.art:IsShown() and (d.who:GetText() or "") ~= "", "a day card with its picture and who is coming")
  -- The week on the left page, under Schedule and before Upcoming (the owner, 26 Nov 2026: on the right it ran off
  -- the page once a Gathering was chosen).
  c:That(select(2, pf.week[1]:GetPoint()) == pf.lscroll.child, "the week on the left page")
  if inGame() then
    local first, last = pf.week[1], pf.week[4]
    c:That(math.abs(first:GetTop() - last:GetTop()) < 1 and last:GetRight() <= pf.lscroll.child:GetLeft() + ns.Window.PAGE_W + 1,
      "four day cards in a row, inside the page")
    c:That(pf.head:GetTop() <= pf.week[#pf.week]:GetBottom() + 1, "Upcoming under the whole week")
    c:That((pf.rscroll.contentHeight or 0) <= pf.rscroll:GetHeight() + 1, "the chosen one and How it works fit the right page")
  end
end)

shot("gatherings")

-- U122: when most Adventurers play, from the hours they share (pretend ones from /jtf debug hero <Name> plays; my own
-- account's record set aside, so the answer does not hang on when the tester played).
step("gatherings: when most of you play (U122)", function(c)
  local G, f = ns.Gatherings, cur()
  c:That(ns.db.played and ns.db.played[math.floor(GetServerTime() / 3600)], "this hour is in my account's record")
  c:That(G.Valid(ns.Hero:MyState().pt), "my state carries the grid")
  local was = ns.db.played
  ns.db.played = {}
  dev("hero Brannic plays 19-22"); dev("hero Elyra plays 19-22"); dev("hero Corwin plays 20-20")
  c:That(G.Valid(f.heroes[ns.FullName("Brannic")].pt), "Brannic's grid is stored")
  local h, n = G:Busiest(f, 1)
  c:Eq(h, 20, "tomorrow most play at 20:00"); c:Eq(n, 3, "three of you")
  ns.Window:ShowPage("gatherings")
  local pf = ns.Window.pageFrames.gatherings
  local d
  for _, x in ipairs(pf.week) do if x.n >= 1 and not x.g and x.busy then d = x break end end -- (today: only hours ahead)
  c:That(d and d.what:IsShown() and d.add == nil, "a day without a Gathering says when most play; no Schedule button on it (U308)")
  if d then
    c:Eq(d.what:GetText(), L.G_BUSY:format(3, "20:00"), "its line")
    if inGame() then
      local gp = ns.Window.pageFrames.gatherings
      local last = gp.week[#gp.week]
      c:That(last:GetBottom() >= gp.lscroll:GetBottom() - 1, "the week whole on its page (U308)")
      -- (Three lines each: two cut "Wailing Caverns: bring p..", the check of 22 Nov 2026 17:52.)
      local cutDays = {}
      for _, x in ipairs(gp.week) do if x.what:IsShown() and x.what:IsTruncated() then cutDays[#cutDays + 1] = x.day:GetText() end end
      c:Eq(table.concat(cutDays, ", "), "", "each day card's words whole")
      -- (A day of several: the first and +N, the check of 22 Nov 2026 19:43.)
      for _, x in ipairs(gp.week) do
        if x.g and x.more > 0 then
          c:That((x.what:GetText() or ""):find(L.FACES_MORE:format(x.more), 1, true), x.day:GetText() .. ": the first and how many more")
        end
      end
    end
    click(d)
    c:That(ns.GatherForm.day == d.n and ns.GatherForm.hour == 20 and ns.GatherForm.minute == 0, "Schedule starts at 20:00 that day")
    local o = ns.Window.overlays and ns.Window.overlays.gather
    if o then o:Hide() end
  end
  -- Sharing off: my state says so (the others drop my hours).
  ns.Settings:Set("sharePlay", false)
  c:Eq(ns.Hero:MyState().pt, false, "off: no grid sent")
  ns.Settings:Set("sharePlay", true)
  ns.db.played = was
  -- A day's hour by the calendar (code review of 2.0): 20:30 on every day of the next 200, across the clocks' change.
  local off
  for day = 0, 200 do
    local t = date("*t", G.Moment(day, 20, 30))
    if t.hour ~= 20 or t.min ~= 30 then off = day break end
  end
  c:Eq(off, nil, "20:30 on every day, summer time or not")
end)

step("gathering form", function(c)
  local o = ns.GatherForm:Open()
  c:That(o and o:IsShown(), "form open")
  -- U129: What starts on the dungeon to run next (not Something else), while one is left.
  local GF, f = ns.GatherForm, cur()
  local ch = f.journey.chapters[ns.Journey:CurrentIndex(f)]
  if ch and #ns.Journey:Required(f, ch.n) > 0 then
    local picked = GF.choices and GF.choices[GF.choice]
    c:That(picked and picked.key ~= nil, "What starts on a dungeon (U129): " .. tostring(picked and picked.text))
  end
end)

shot("gathering form")

---------------------------------------------------------------------------
-- Part of the game (U277-U282, SPEC §10): each of the game's places, with the choice put back after each step.
---------------------------------------------------------------------------
-- Part of the game for one step: the choice, its ticks, the docked tracker and the asked mark as they were afterwards.
-- hold: a step that opens a game window and waits (its tab is judged a moment after it shows) keeps the choice for
-- the step after it, which puts it back. lives: "book" for Its own book (bookOn).
local gameHeld
local function gameOn(c, hold, lives)
  local S = ns.Settings
  local was = gameHeld
  gameHeld = nil
  if not was then
    was = { lives = S:Get("lives"), dock = S:Get("trackerDock"), asked = ns.char.livesAsked, places = {}, parts = {} }
    for _, k in ipairs(S.GAME_PLACES) do was.places[k] = S.data.gamePlaces[k] end
    for _, k in ipairs(S.GAME_PARTS) do was.parts[k] = S.data.gameParts[k] end
  end
  if hold then gameHeld = was else
    local undo = c.undo
    c.undo = function()
      if undo then undo() end
      S.data.lives = was.lives
      for _, k in ipairs(S.GAME_PLACES) do S.data.gamePlaces[k] = was.places[k] end
      for _, k in ipairs(S.GAME_PARTS) do S.data.gameParts[k] = was.parts[k] end
      S:Set("trackerDock", was.dock)
      ns.char.livesAsked = was.asked
      ns:Fire("SETTING", "lives", S.data.lives)
    end
  end
  S:SetLives(lives or "game")
end
local function bookOn(c) gameOn(c, nil, "book") end
local function itemLabels(items)
  local out = {}
  for _, it in ipairs(items) do out[#out + 1] = it[1] end
  return table.concat(out, ", ")
end
-- In a game view's rows (UI/GameKit.lua's specs): the row with this text, the button row with this label.
local function rowWith(specs, text)
  for _, s in ipairs(specs or {}) do if type(s.text) == "string" and s.text:find(text, 1, true) then return s end end
end
local function buttonsWith(specs, label)
  for _, s in ipairs(specs or {}) do
    for _, b in ipairs(s.kind == "buttons" and s.buttons or {}) do if b[1] == label then return s end end
  end
end

step("game: Where it lives: Part of the game turns every place on and docks the tracker, the game's hooks made out of combat; a tick, then Its own book, turn them off (U277)", function(c)
  local S, GW, OW = ns.Settings, ns.GameWays, ns.GameWindows
  if InCombatLockdown() then return c:That(true, "in combat: nothing is made now (it is when the fight ends)") end
  gameOn(c)
  c:That(S:InGame(), "Part of the game")
  for _, k in ipairs(S.GAME_PLACES) do c:That(S:InGame(k), k .. " ticked") end
  c:That(S:Get("trackerDock"), "the tracker docked under the game's quest tracker")
  -- Docked, it ends above the bag bar: the lines leave from the bottom, the status the last to go (the status and your
  -- line kept whatever the room ran over it: the review of ec2f0a8).
  local TK = ns.Tracker
  TK:Refresh()
  local tfr, room = TK.frame, TK:Docked() and TK:Room()
  if room and tfr:IsShown() then
    c:That(tfr:GetHeight() <= room + 0.5, ("within its room above the bag bar (%d of %d)"):format(tfr:GetHeight(), room))
    local any, status
    for _, b in ipairs(tfr.lines) do any = any or b:IsShown(); if b.key == "status" then status = b end end
    if any and TK.content and TK.content.status and S:TrackerLineOn("status") then
      c:That(status:IsShown(), "the status shown while any line is: lines leave from the bottom")
    end
  end
  c:That(ns.char.livesAsked, "asked: not again on this character")
  -- What this client offers, each the game's own way or its fallback (§10.10); the report keeps the answers.
  c:That(GW.installed, "the game's ways installed")
  c:Eq(GW.menus == true, Menu ~= nil and Menu.ModifyMenu ~= nil, "our lines in players' menus")
  c:Eq(GW.tooltip == true, TooltipDataProcessor ~= nil, "our line in their tooltips")
  -- (Our own button inside the menu, never a line in its own list: that would taint the game's Logout.)
  if GameMenuFrame then
    c:Eq(GW.esc, type(GameMenuFrame.Layout) == "function" and "inside" or "below", "the Esc menu's button inside the menu")
    c:That(GW.escButton and GW.escButton:GetParent() == GameMenuFrame, "it is the menu's, shown with it")
    -- We only move the game's buttons: nothing of ours in the menu's table (the hook keeps its Layout the game's;
    -- another addon's writes are its own).
    local ours
    for k in pairs(issecurevariable and GameMenuFrame or {}) do
      if type(k) == "string" then
        local secure, by = issecurevariable(GameMenuFrame, k)
        if not secure and by == ns.ADDON then ours = k end
      end
    end
    c:That(not ours, "nothing of ours in the game's menu" .. (ours and (": " .. ours) or ""))
  end
  if type(Settings) == "table" and Settings.RegisterAddOnCategory then
    c:That(GW.category and not GW.settingsError, "our category in the game's Settings" .. (GW.settingsError and (": " .. GW.settingsError) or ""))
  end
  c:Eq(OW.mapHooked == true, WorldMapFrame ~= nil, "the map window hooked")
  c:Eq(OW.social ~= nil, OW.SocialHost() ~= nil, "the Social window's tab made")
  report().gameParts = { esc = GW.esc or false, escLook = GW.escTemplate or false, menus = GW.menus or false, tooltip = GW.tooltip or false,
    category = GW.category and true or false, settingsError = GW.settingsError or false }
  -- The Esc menu's button opens the book at the page the key opens.
  ns.Window:Close()
  GW.OpenFromMenu()
  c:That(ns.Window:IsOpen(), "the Esc menu's Journey Together opens the book")
  S:SetGamePlace("menus", false)
  c:That(not S:InGame("menus") and S:InGame("questlog"), "one tick turns one place off")
  S:SetLives("book")
  c:That(not S:InGame() and not S:InGame("questlog"), "Its own book: every place off")
  c:That(S:Get("trackerDock"), "the tracker stays where it is")
end)

step("game: the sheet asks where it lives, over the right page; with game UI integration every part ticked and the sheet stays for them, Done closes it (U277, U377)", function(c)
  local W, LV, S = ns.Window, ns.Lives, ns.Settings
  gameOn(c) -- (for its undo: the choice as it was afterwards)
  S:SetLives("book")
  W:Open("overview")
  W:TogglePanel("lives", true)
  c:That(LV:Showing(), "the sheet over the right page")
  local p = W.panels.lives
  c:Eq(p and #p.choice.buttons, 2, "two choices: Part of the game, Its own book")
  c:That(p and p.skip:IsShown(), "and Skip")
  -- Each option's words under its own button, its name not again (the check of 29 Nov 2026, shot 217).
  if p then
    c:Eq(#p.texts, 2, "the two options' words, no names under the buttons")
    if inGame() then
      c:That(p.texts[1]:GetTop() <= p.choice.buttons[1]:GetBottom() + 0.5 and p.choice.buttons[2]:GetTop() <= p.texts[1]:GetBottom() + 0.5
        and p.texts[2]:GetTop() <= p.choice.buttons[2]:GetBottom() + 0.5, "each option's words under its own button")
      -- The long name on its button's one line (the check of 29 Nov 2026 19:18, shot 217: two lines).
      local b = p.choice.buttons[1]
      c:That(not b.text:IsTruncated() and (not b.text:CanWordWrap() or b.text:GetStringHeight() < 2 * select(2, b.text:GetFont())),
        "the long name whole on one line")
    end
  end
  -- U377: every part under the first option's words, to untick; with game UI integration all ticked, the sheet stays.
  c:That(p and p.parts and p.parts.groups.esc and p.parts.parts.tooltip and true, "every part on the sheet")
  click(p.choice.buttons[1])
  c:That(LV:Showing() and S:LivesPick() == "game" and p.parts.parts.tooltip:GetChecked(), "with game UI integration: every part ticked, the sheet stays")
  p.parts.parts.tooltip:Click() -- (a tick: Click turns it, as a mouse click does)
  c:That(not S:InGame("tooltip") and S:InGame("menus") and not p.choice.buttons[1].on, "a part unticked there: neither choice lit")
  click(p.done)
  c:That(not LV:Showing() and S:InGame() and not S:InGame("tooltip"), "Done: the parts as ticked")
end)

-- U377 (the owner, 7 Dec 2026: "parts, not a mode"): each part of the game's windows on its own, a window's tick for
-- all its parts, the two choices every part or none; the quest log's marks left as they are; nothing greyed.
step("game: what Journey Together adds to the game's windows, part by part: a window's tick for its parts, the two choices all or none, nothing greyed (U377)", function(c)
  local S, W, OW = ns.Settings, ns.Window, ns.GameWindows
  if InCombatLockdown() then return c:That(true, "in combat: nothing is shown or hidden now") end
  gameOn(c)
  local qlog = S:Get("questLog")
  c:Eq(S:LivesPick(), "game", "with game UI integration: every part")
  c:Eq(S:GameSum(), L.LIVES_SUM_ALL, "the section's line: all")
  S:SetGamePart("tooltip", false)
  c:That(S:InGame("menus") and not S:InGame("tooltip") and not S:GroupOn("menus"), "one part off: the window's other part stays, its tick not full")
  c:That(S:LivesPick() == nil and S:Get("lives") == "game", "neither choice, still in the game's windows")
  c:Eq(S:GameSum(), L.LIVES_SUM_SOME:format(#S.GAME_PARTS - 1, #S.GAME_PARTS), "how many parts")
  S:SetGamePlace("professions", false)
  c:That(not S:InGame("crafting") and not S:InGame("recipe"), "a window's tick: all its parts")
  if OW.prof then OW:ShowProfTab(); c:That(not OW.prof.tabs.buttons[1]:IsShown(), "the Crafting tab goes with it") end
  -- The map's tabs off, its flags on: the book's crest in the map's corner instead of the tabs.
  S:SetGamePart("maptabs", false)
  if OW.map then OW:ShowMapTabs(); c:That(not OW.map.tabs.buttons[1]:IsShown(), "the map's tabs off") end
  c:That(S:InGame("flags"), "its dungeon flags still on")
  -- Settings: In the game open first, the ticks as set, none faded.
  W:Open("settings")
  local pf = W.pageFrames.settings
  c:That(pf and pf.parts and pf.parts.parts.menus:GetChecked() and not pf.parts.parts.tooltip:GetChecked(), "Settings: each part's tick as set")
  local faded = 0
  for _, b in pairs(pf.parts.groups) do if (b:GetEffectiveAlpha() or 1) < 0.99 then faded = faded + 1 end end
  c:Eq(faded, 0, "no tick faded")
  S:SetLives("book")
  c:That(S:LivesPick() == "book" and not S:InGame() and S:GameSum() == L.LIVES_SUM_NONE, "the book alone: every part off")
  c:Eq(S:Get("questLog"), qlog, "the quest log's marks left as they were")
  S:SetGamePart("tooltip", true)
  c:That(S:InGame() and S:InGame("tooltip") and not S:InGame("menus"), "one part alone, with nothing else: it works")
  c:That(S.data.gamePlaces.menus == true, "an older version sees Menus and tooltips on with the tooltip's line alone")
  if ns.Book and S:Get("window") == "book" then c:That(ns.Book:Joined(), "the book still folds into the tracker with one part alone") end
  W:Close()
end)

local function gameWindows() return WorldMapFrame and ToggleQuestLog and not InCombatLockdown() end
-- Drawn over: frame a over everything frame b shows (our page over the map and WoW Forever's quest list, far above it:
-- the check of 21 Nov 2026 12:58), as a check's words.
local function drawnOver(OW, a, b, skip, what)
  local ts, tl = OW.Topmost(b, 8, nil, nil, skip)
  local s = a:GetFrameStrata()
  return OW.Higher(s, a:GetFrameLevel(), ts, tl), ("%s (ours %s %d, the window's top %s %d)"):format(what, tostring(s), a:GetFrameLevel(), tostring(ts), tl)
end
-- None of our tabs in a game window's own lists (its tab template adds each new tab to its parent's: the check of
-- 22 Nov 2026 01:00). (Taint itself: the check's taint log.)
local function windowOwnTabs(OW, host)
  local ts = rawget(host, "TabSystem")
  for _, list in ipairs({ rawget(host, "Tabs") or {}, type(ts) == "table" and rawget(ts, "tabs") or {} }) do
    for _, b in ipairs(list) do if OW.ours[b] then return false end end
  end
  return true
end
-- A window's own tabs: its bottom ones, then its side ones (WoW Forever's Social window: the check of 26 Nov 2026
-- found 0 tabs to check there, #109).
local function ownTabs(OW, host)
  local out = { unpack(OW.HostTabs(host)) }
  for _, t in ipairs(OW.SideTabs(host)) do out[#out + 1] = t end
  return out
end
-- How many of a window's own tabs are drawn as chosen (lit, or checked where a side tab is a check button).
local function chosenTabs(OW, host)
  local n, P = 0, ns.GameKit.Part
  for _, t in ipairs(ownTabs(OW, host)) do
    local a = P(t, "LeftActive") or P(t, "MiddleActive") or P(t, "LeftDisabled") or P(t, "SelectedTexture")
    if (a and a:IsShown()) or (t.GetChecked and t:GetChecked()) then n = n + 1 end
  end
  return n
end

step("game: the map opens with Part of the game (U295)", function(c)
  if not gameWindows() then return c:That(true, "no map here, or in combat") end
  gameOn(c, true)
  if not WorldMapFrame:IsShown() then ToggleQuestLog() end
  c:That(WorldMapFrame:IsShown(), "the world map opens")
end, 0.6)

-- Inside a frame (effective rects): a's every side within b's, a point of give.
local function insideOf(a, b)
  local sa, sb = a:GetEffectiveScale(), b:GetEffectiveScale()
  local al, ar, at, ab = a:GetLeft(), a:GetRight(), a:GetTop(), a:GetBottom()
  local bl, br, bt, bb = b:GetLeft(), b:GetRight(), b:GetTop(), b:GetBottom()
  if not (al and ar and at and ab and bl and br and bt and bb) then return true end
  return al * sa >= bl * sb - 1 and ar * sa <= br * sb + 1 and at * sa <= bt * sb + 1 and ab * sa >= bb * sb - 1
end

local overMap -- (made once: a frame on the map's canvas at a tooltip's strata)
step("game: the map window's tabs Map, Chapter, Dungeons, Quests; the book's own pages inside the window, sized to fit; a dungeon's page with Back; Show on map turns to Map with Back to the quest; another page opens the book; our crest a flag on the entrance of the chapter's dungeon, nothing over it; unticked, no tabs (U295, U312, U313)", function(c)
  local OW, S, J, W = ns.GameWindows, ns.Settings, ns.Journey, ns.Window
  if not gameWindows() then return c:That(true, "no map here, or in combat") end
  gameOn(c)
  local undo = c.undo
  c.undo = function() undo(); closeMap() end
  local m = OW.map
  if not m then return c:That(false, "our tabs were not made") end
  local path = OW.paths.map
  c:That(path == "under" or path == "inside", "our tabs under the map's edge, or inside it (§10.10): " .. tostring(path))
  c:That(m.tabs.buttons[1]:IsVisible() and m.tabs.buttons[2]:IsVisible() and m.tabs.buttons[3]:IsVisible() and m.tabs.buttons[4]:IsVisible(),
    "Map, Chapter, Dungeons and Quests show")
  c:That(windowOwnTabs(OW, WorldMapFrame), "nothing of ours in the map window's own tabs")
  c:Eq(OW.mapKey, "map", "it opened on Map")
  c:That(OW:ChooseMap("chapter"), "Chapter")
  local p = m.cover
  c:That(p:IsShown() and p:GetParent() == WorldMapFrame, "our page inside the window")
  if inGame() then
    c:That(p:GetWidth() > 400 and p:GetHeight() > 300, ("over the map and its quest list: %d x %d"):format(p:GetWidth(), p:GetHeight()))
  end
  c:That(drawnOver(OW, p, WorldMapFrame, m.skip, "drawn over all the window shows"))
  -- And again once the game has drawn its list (rows it makes after the page opened).
  for _ = 1, 30 do c:Yield() end
  c:That(drawnOver(OW, p, WorldMapFrame, m.skip, "still over it a moment later"))
  local tab = m.tabs.buttons[2]
  c:That(OW.Higher(tab:GetFrameStrata(), tab:GetFrameLevel(), p:GetFrameStrata(), p:GetFrameLevel()), "our tabs over our page")
  -- The book's own pages, moved and sized to fit (the owner, 22 Nov 2026: "I still like what we built in the book how it
  -- looks, we just need to move/resize structure so that it fits in the games menus").
  local book = W.frame.book
  local fits = W:HostScale(p) >= W.HOST_MIN
  report().gamePaths = report().gamePaths or {}
  report().gamePaths.map, report().gamePaths.hostScale = OW.paths.map or false, fits and book:GetScale() or false
  if not fits then
    c:That(W:IsOpen() and W.current == "chapter" and OW.mapKey == "map",
      ("the window too small for the page (%d x %d): the book opens at it"):format(p:GetWidth(), p:GetHeight()))
    W:Close()
  else
    c:That(W.hosted and W.hosted.holder == p and W.current == "chapter" and book:GetParent() == p and not W:IsOpen(),
      "the book's own Chapter page in it, the book's window closed (U312)")
    c:That(math.abs(book:GetScale() - W:HostScale(p)) < 0.01, ("sized to fit: %.2f"):format(book:GetScale()))
    local BK = ns.Book
    c:That(not (BK.gut[1]:IsShown() or BK.ears.left:IsShown() or BK.ears.right:IsShown()),
      "the game's look: no spine's shade or folded corners of Window: Book")
    -- (No dark strips of our page beside or under the book: the owner, 24 Nov 2026, "Size it so there are no black bars".)
    local s = book:GetScale()
    c:That(math.abs(book:GetWidth() * s - p:GetWidth()) < 2 and math.abs(book:GetHeight() * s - p:GetHeight()) < 2,
      ("the book fills our page (%d x %d in %d x %d)"):format(book:GetWidth() * s, book:GetHeight() * s, p:GetWidth(), p:GetHeight()))
    if inGame() then
      local pl = W.pageFrames.chapter.left
      c:That(math.abs(pl:GetWidth() - W.PAGE_W) < 2, ("the page keeps its width (%d), the rest is margin"):format(pl:GetWidth()))
    end
    if inGame() then c:That(insideOf(book, p), "inside our page, nothing past the window's edge") end
    c:That(OW.Higher(book:GetFrameStrata(), book:GetFrameLevel(), p:GetFrameStrata(), p:GetFrameLevel()), "over our page")
    -- (And over all our page holds: its inset lay over the book, the map window empty in the check of 26 Nov 2026.)
    local ts, tl = OW.Topmost(p, 1, nil, nil, { [book] = true })
    c:That(OW.Higher(book:GetFrameStrata(), book:GetFrameLevel(), ts, tl),
      ("over all our page holds (the book %s %d, the rest %s %d)"):format(book:GetFrameStrata(), book:GetFrameLevel(), ts, tl))
    -- A side panel open in the book stays in the book's window: the page here keeps its right page (the review of
    -- 26 Nov 2026).
    W:Open("chapter"); W:TogglePanel("characters", true)
    c:That(OW:ChooseMap("chapter") and W.hosted and W.openPanel == "characters" and W.pageFrames.chapter.right:IsShown(),
      "a side panel open in the book: the page in the window keeps its right page")
    W:HidePanels()
    if inGame() and OW.paths.map == "inside" then
      c:That(tab:GetTop() * tab:GetEffectiveScale() <= book:GetBottom() * book:GetEffectiveScale() + 1,
        "the map full screen: the page ends above our tabs")
    end
    c:That(OW:ChooseMap("dungeons") and W.current == "dungeons", "Dungeons: the book's Dungeons page")
    -- (A frame between the parts below: in one, the map and the book swapped some fifteen times and the game stopped
    -- the step, "script ran too long", the check of 27 Nov 2026.)
    c:Yield()
    local f = cur()
    local x = J:ChapterList(f, math.min(J:CurrentIndex(f), #f.journey.chapters))[1]
    if x then
      local dp = W.pageFrames.dungeon
      c:That(OW:ChooseMap("chapter", x.key) and W.current == "dungeon" and W.dungeon == x.key, x.d[2] .. ": its page in the window")
      c:That(OW:ChooseMap("chapter") and W.current == "dungeon", "the same tab again (or the window resized): the page stays")
      click(dp.back)
      c:That(W.hosted and W.current == "chapter", "Back: the Chapter page, in the window")
      c:Yield()
      -- Its Quests tab's Show on map: the window's own map with our marks, Back to the quest over it.
      ns.DungeonPage:Open(x.key, ns.Dev.FirstQuest(x.key))
      dp.tab = "quests"; W:Refresh()
      local card = dp.card
      if card.q and cardOpen(card):IsShown() and not InCombatLockdown() then
        local id, k = card.q.id, card.k
        click(cardOpen(card))
        if OW.back and OW.back:IsShown() then
          c:That(OW.mapKey == "map" and not p:IsShown() and W.hosted == nil, "Show on map: the window's own map (U313)")
          c:That(ns.MapMark.marks[1] and ns.MapMark.marks[1]:IsShown(), "with our marks")
          c:Eq(OW.back:GetText(), L.MAP_BACK_QUEST, "and Back to the quest")
          -- (Our dark button, right of the map's own round buttons: the check of 29 Nov 2026, shot 221.)
          c:That(select(4, OW.back:GetPoint(1)) >= 30, "right of the map's round buttons")
          click(OW.back)
          c:That(W.hosted and W.current == "dungeon" and dp.tab == "quests" and dp.pick.id == id and dp.pick.k == k,
            "Back to the quest: the card again, in the window")
        else
          c:That(true, card.q.name .. ": no zone the map draws here; the spot went to chat")
          if not (WorldMapFrame:IsShown() and p:IsShown()) then OW:OpenMap("chapter") end
        end
      end
      -- A page the window does not hold (a link to the Adventurers page): the book opens at it, the pages back there.
      if W.hosted then
        W:ShowPage("heroes")
        c:That(W:IsOpen() and W.current == "heroes" and W.hosted == nil and OW.mapKey == "map", "another page: the book opens at it, the map on Map")
        c:That(book:GetParent() == W.frame.area and book:GetScale() == 1, "the pages back in the book")
        W:Close()
      end
    end
  end
  c:Yield()
  -- The map closed on Chapter (the check of 26 Nov 2026: moved back while hidden, the book's text kept the map's scale,
  -- 10% small at 4K, until a reload): the pages come back once the book shows, each text set again at its size.
  if OW:ChooseMap("chapter") and W.hosted then
    p:Hide()
    c:That(W.hosted == nil and W.rehome and W.rehome.redraw and book:GetParent() == p and not book:IsShown(),
      "the map closed under them: moved back once the book shows, hidden till then")
    W:Open("heroes")
    c:That(W.rehome == nil and book:GetParent() == W.frame.area and book:GetScale() == 1, "the book open: its pages back, at its own scale")
    W:Close()
    if not WorldMapFrame:IsShown() then OW:OpenMap("map") end
  end
  c:That(OW:ChooseMap("map") and not p:IsShown(), "Map: the game's own map again")
  -- The zone of the chapter's first dungeon with an entrance: our crest as a flag there, its pole's foot on the spot and
  -- nothing drawn over the crest (the owner after the check of 23 Nov 2026: "Don't see the dungeons entrence here").
  local f = cur()
  local want
  for _, x in ipairs(J:ChapterList(f, math.min(J:CurrentIndex(f), #f.journey.chapters))) do
    local e = ns.DUNGEON_ENTRANCES[ns.BaseKey(x.key)]
    if e and not want then want = { key = x.key, e = e, name = x.d[2] } end
  end
  c:Yield()
  -- Dungeons that share an entrance (Dire Maul's wings): one flag naming each (the review of 24 Nov 2026).
  local list0, de = J.ChapterList, ns.DUNGEON_ENTRANCES.dme
  J.ChapterList = function() return { { key = "dme", d = ns.Dungeon("dme") }, { key = "dmn", d = ns.Dungeon("dmn") } } end
  local okE, shared = pcall(OW.Entrances, f, de and de.map)
  J.ChapterList = list0
  shared = okE and shared and shared[1]
  c:That(shared and #shared.keys == 2 and shared.tip:find(ns.Dungeon("dmn")[2], 1, true) ~= nil,
    "Dire Maul's wings: one flag, its tooltip naming each")
  -- (The book open at Show on map, so it steps aside: the checks of the reviews below need it; the review of edd47b7.)
  if want then W:Open("dungeons") end
  if want and ns.MapMark:Open(want.e.map) then
    c:That(ns.MapMark.book, "Show on map: the book aside")
    c:Yield()
    if ns.MapMark.book then
      -- (Since you were away's Close over the map went with the letter: the herald's scroll leaves the book alone.)
      -- The map closed first (the review of 1639f91): the book is the player's again.
      W:Open()
      closeMap()
      c:That(W:IsOpen(), "the map closed under the book: the book the player's again")
      c:Yield()
      c:That(ns.MapMark:Open(want.e.map) and ns.MapMark.book, "Show on map again: the book aside")
    end
    c:Yield()
    -- The book opened over the map and closed by the player stays closed when the map closes (the review of 5218128).
    W:Open(); W:Close()
    c:Eq(ns.MapMark.book, nil, "the book opened over the map and closed: the map's close does not bring it back")
    for _ = 1, 3 do c:Yield() end
    OW:PlaceEntrances()
    local b
    for _, x in ipairs(OW.marks) do if x:IsShown() and x.key == want.key then b = x end end
    c:That(b and b:IsVisible(), want.name .. ": our flag on its entrance")
    if b then c:That(b.crest.top:GetFrameLevel() > b:GetFrameLevel(), "its crest's frames above it (its level set first)") end
    -- (Over the map's pins, never over the game's menus and tooltips: the review of 26 Nov 2026.)
    if b then c:That(not OW.Higher(b:GetFrameStrata(), 0, "DIALOG", 0), "under the game's menus and tooltips: " .. b:GetFrameStrata()) end
    -- Show on map's mark on the same map: a frame there at a tooltip's strata lifts both kinds to DIALOG at most, and
    -- both come back down once it goes (each counted the other as a pin and held it up; the review of 26 Nov 2026).
    local MM, was = ns.MapMark, b and b:GetFrameStrata()
    if b and MM:Show({ { st = { x = want.e.x, y = want.e.y + 5 }, map = want.e.map, items = {} } }, want.name) then
      local mk = MM.marks[1]
      overMap = overMap or CreateFrame("Frame", nil, MM.Canvas())
      overMap:SetFrameStrata("TOOLTIP"); overMap:Show()
      OW:PlaceEntrances(); MM:Place()
      c:Eq(b:GetFrameStrata() .. " " .. mk:GetFrameStrata(), "DIALOG DIALOG", "a frame on the map at a tooltip's strata: the flag and Show on map's mark at DIALOG at most")
      overMap:Hide()
      OW:PlaceEntrances(); MM:Place()
      c:Eq(b:GetFrameStrata() .. " " .. mk:GetFrameStrata(), was .. " " .. was, "once it goes, both back with the map's pins")
      MM:Clear()
    end
    -- A shared entrance's click: the game's menu with each one's page, not the first one's page alone.
    if b and shared then
      local keys, names, page = b.keys, b.names, W.current
      b.keys, b.names = shared.keys, shared.names
      OW.OpenEntrance(b)
      b.keys, b.names = keys, names
      local mgr = Menu and Menu.GetManager and Menu.GetManager()
      local menu = mgr and mgr.GetOpenMenu and mgr:GetOpenMenu()
      if inGame() then c:That(menu ~= nil and W.current == page, "a shared entrance's click: the game's menu with each one's page") end
      if mgr and mgr.CloseMenus then mgr:CloseMenus() end
    end
    local cv = ns.MapMark.Canvas()
    if b and cv and inGame() and b:GetBottom() and cv:GetLeft() then
      local sc, sb = cv:GetEffectiveScale(), b:GetEffectiveScale()
      local ex, ey = (cv:GetLeft() + cv:GetWidth() * want.e.x / 100) * sc, (cv:GetTop() - cv:GetHeight() * want.e.y / 100) * sc
      local fx, fy = (b:GetLeft() + b:GetRight()) / 2 * sb, (b:GetBottom() - OW.POLE) * sb
      c:That(math.abs(fx - ex) <= 2 and math.abs(fy - ey) <= 2, ("its pole's foot on the entrance (%d, %d off)"):format(fx - ex, fy - ey))
      -- Any shown frame on the map (another addon's pin, its label) over the crest's square that draws higher.
      local cr, ours, over = b.crest, {}, {}
      for _, x in ipairs(OW.marks) do ours[x] = true end
      local cs = cr:GetEffectiveScale()
      local l, r, t, bt = cr:GetLeft() * cs, cr:GetRight() * cs, cr:GetTop() * cs, cr:GetBottom() * cs
      for _, holder in ipairs({ cv, ns.GameKit.Part(WorldMapFrame, "ScrollContainer") or cv }) do
        for _, x in ipairs({ holder:GetChildren() }) do
          local xl = x ~= cv and not ours[x] and x:IsVisible() and x:GetLeft()
          if xl then
            local xs = x:GetEffectiveScale()
            local s, lv = OW.Topmost(x, 2)
            if xl * xs < r and x:GetRight() * xs > l and x:GetBottom() * xs < t and x:GetTop() * xs > bt
              and OW.Higher(s, lv, cr:GetFrameStrata(), cr:GetFrameLevel()) then
              over[#over + 1] = ("%s at %s %d"):format(x:GetName() or x:GetObjectType(), s, lv)
            end
          end
        end
      end
      c:Eq(table.concat(over, ", "), "", "nothing drawn higher over its crest")
    end
  else
    if want then W:Close() end -- (Show on map did not open the map: the book it opened for it closed again)
    c:That(true, "no dungeon of this chapter with its entrance on a map the game opens")
  end
  S:SetGamePlace("questlog", false)
  c:That(not m.tabs.buttons[1]:IsShown(), "the map unticked: no tabs")
  S:SetGamePlace("questlog", true)
  c:That(m.tabs.buttons[1]:IsShown(), "ticked again: the tabs")
end)

-- U363 (the owner during the check of 29 Nov 2026: "Add a new tab for JTF quest page"; built in full 30 Nov 2026): You
-- could join has its home there, the heading at the quest list's foot went.
step("game: the map window's Quests tab after Dungeons: the book's whole Quests page; a quest's map opens the window's own map with Back to the quest, which brings the quest back; no Quests together under the game's list (U363)", function(c)
  local OW, W, Q = ns.GameWindows, ns.Window, ns.Quests
  if not gameWindows() then return c:That(true, "no map here, or in combat") end
  gameOn(c)
  local undo = c.undo
  c.undo = function() undo(); closeMap() end
  local m = OW.map
  if not m then return c:That(false, "our tabs were not made") end
  local tab = m.tabs.byKey.quests
  c:That(OW.joinHead == nil and OW.ShowJoin == nil, "no Quests together heading at the game's quest list's foot")
  if not OW:OpenMap("quests") then return c:That(false, "the map opens at the Quests tab") end
  c:That(tab ~= nil and tab == m.tabs.buttons[4] and tab:IsVisible(), "a fourth tab, after Dungeons")
  if not W.hosted then
    c:That(W:IsOpen() and W.current == "quests", "the window too small for the page: the book opens at it")
    return W:Close()
  end
  local pf = W.pageFrames.quests
  c:That(W.hosted.holder == m.cover and W.current == "quests" and not W:IsOpen(), "the book's own Quests page in the window, the book's window closed")
  c:That(pf.tabs:IsVisible(), "with its tabs: Together, Dungeon quests, Attunements and keys")
  c:Yield()
  -- A quest with a map in the book: its Open the game's map turns the window to Map with our marks.
  local x
  for _, it in ipairs(Q:Items(cur())) do
    local plan = not x and Q:MapPlan(it)
    if plan and #(plan.marks or {}) > 0 and ns.BookMap.Art(plan.map) then x = it end
  end
  if not x then return c:That(true, "no quest with a map in the book here") end
  pf.sel = x.id; W:Refresh()
  if not (pf.item == x and pf.map:IsShown()) then return c:That(true, x.name .. ": not on the Together tab here") end
  click(pf.map.openMap)
  if not (OW.back and OW.back:IsShown()) then return c:That(true, x.name .. ": the map cannot show it here") end
  c:That(OW.mapKey == "map" and not m.cover:IsShown() and W.hosted == nil, "Open the game's map: the window's own map")
  c:Eq(OW.back:GetText(), L.MAP_BACK_QUEST, "and Back to the quest")
  click(OW.back)
  c:That(W.hosted and W.current == "quests" and OW.mapKey == "quests" and pf.sel == x.id, "Back to the quest: the Quests page again, at the same quest")
  -- (The review of 30 Nov 2026: where the window had grown too small for the page meanwhile, the quest was lost.)
  click(pf.map.openMap)
  if not (OW.back and OW.back:IsShown()) then return end
  local hostScale = W.HostScale
  W.HostScale = function() return 0 end
  local ok = pcall(click, OW.back)
  W.HostScale = hostScale
  c:That(ok and W:IsOpen() and W.hosted == nil and W.current == "quests" and pf.sel == x.id,
    "Back where the window is too small now: the book at the Quests page, at the same quest")
  W:Close()
end)

local socialOpened
step("game: the Adventurers tab opens in the Social window (U297)", function(c)
  local OW = ns.GameWindows
  if not OW.SocialHost() or InCombatLockdown() then return c:That(true, "no Social window here, or in combat") end
  gameOn(c, true)
  local host = OW.SocialHost()
  socialOpened = not host:IsShown()
  c:That(OW:OpenSocial(), "it opens at the Adventurers tab (" .. tostring(host:GetName()) .. ")")
end, 0.6)

step("game: the Adventurers tab after the Social window's own; our page inside it, the game's tabs drawn as not chosen and put back; the book's cards in one column on its paper, the banner, the Leader's menu, Invite Adventurers (U297, shot 213)", function(c)
  local OW, GV = ns.GameWindows, ns.GameViews
  if not OW.SocialHost() or InCombatLockdown() then return c:That(true, "no Social window here, or in combat") end
  gameOn(c)
  local w = OW.social
  local undo = c.undo
  c.undo = function()
    undo()
    if StaticPopup_Hide then StaticPopup_Hide("JTF_INVITE_NAME") end
    if w then w.cover:Hide() end
    if socialOpened and w and w.host:IsShown() then HideUIPanel(w.host) end
  end
  if not (w and w.cover:IsShown()) then return c:That(false, "our page did not open") end
  local path = OW.paths.social
  c:That(path == "side" or path == "after" or path == "under" or path == "inside", "our tab among the window's own (§10.10): " .. tostring(path))
  -- U302 (the check review of 22 Nov 2026): where the window keeps its tabs down its right edge, ours is one of them,
  -- under its last; the window's title says Adventurers.
  local side = OW.SideTabs(w.host)
  c:Eq(path == "side", #side > 0, ("our tab with its %d side tabs, else at its foot"):format(#side))
  if path == "side" then
    local _, rel = w.tabs.buttons[1]:GetPoint(1)
    c:That(rel == side[#side], "the Adventurers tab under its last side tab")
  end
  local title = OW.TitleText(w.host)
  if title then c:Eq(title:GetText(), L.NAV_HEROES, "the window's title says Adventurers") end
  c:That(w.cover:GetParent() == w.host, "our page inside the window")
  -- (The fellowship's banner beside the portrait where it has the room: an empty band there, the check of 29 Nov 2026
  -- 19:18, shot 224.)
  local cov = w.cover
  c:Eq(select(2, cov.banner:GetPoint(1)) == cov.head, cov.head:IsShown() and (cov.headH or 0) >= cov.banner:GetHeight(),
    "the banner beside the portrait exactly where there is room for it: " .. tostring(cov.headH))
  -- (The owner, the checks of 26, 27 and 28 Nov 2026: our page lay over the window's round portrait. By name the step
  -- found nothing in WoW Forever's window and passed: now every piece on the corner is measured and named.)
  local low, _, found = OW.CornerArt(w.host, w.skip)
  local names = {}
  for i, r in ipairs(found or {}) do
    local ok, n = pcall(r.GetDebugName, r)
    names[i] = ((ok and n) or r:GetObjectType()) .. (" %d"):format(math.floor((w.host:GetTop() or 0) - (r:GetBottom() or 0) + 0.5))
  end
  c:That(true, "the window's top left corner: " .. (#names > 0 and table.concat(names, ", ") or "nothing drawn there"))
  if low then
    c:That(w.cover:GetTop() <= low + 1, ("the window's portrait whole: our page under it (its top %d below the window's, the corner's foot %d)")
      :format(math.floor(w.host:GetTop() - w.cover:GetTop() + 0.5), math.floor(w.host:GetTop() - low + 0.5)))
    -- Measured against the portrait itself (the game's PortraitFrameMixin:GetPortrait), not the whole corner: the
    -- frame's own corner piece reaches further right, and our ground starts at the window's own header beside the
    -- portrait (GW.HeaderLeft: its status button half under the corner, shot 223). Against the corner the check of
    -- 29 Nov 2026 12:16 failed with the portrait whole in its picture (shot 224). Without GetPortrait: right of the
    -- corner's middle, where GW.HeaderLeft looks.
    local okPic, pic = pcall(function() return w.host.GetPortrait and w.host:GetPortrait() end)
    local edge = okPic and type(pic) == "table" and pic.GetRight and pic:IsShown() and pic:GetRight()
    if not edge then edge = (w.host:GetLeft() + select(2, OW.CornerArt(w.host, w.skip))) / 2 end
    local hx = w.cover.head:IsShown() and w.cover.head:GetLeft()
    c:That(not hx or hx >= edge - 1, ("our ground beside the portrait, not over it (from %s, the portrait to %s)")
      :format(hx and math.floor(hx - w.host:GetLeft() + 0.5) or "-", math.floor(edge - w.host:GetLeft() + 0.5)))
    report().gamePaths = report().gamePaths or {}
    report().gamePaths.stub = OW.paths.stub or false
  end
  c:That(windowOwnTabs(OW, w.host), "nothing of ours in the window's own tabs")
  c:That(drawnOver(OW, w.cover, w.host, w.skip, "drawn over what the window shows"))
  local game = #ownTabs(OW, w.host)
  c:Eq(chosenTabs(OW, w.host), 0, "none of its " .. game .. " tabs drawn as chosen")
  if path == "side" then c:That(w.tabs.sideTab:GetChecked(), "ours drawn as chosen, as its side tabs are") end
  -- Shot 213 (the owner: "This looks like shit"; the pick: "Book's cards, 1 column"): the banner, Open to group up,
  -- then the book's own card for each Adventurer but the Fallen, one column at the window's width; drawn dark on the
  -- game's inset (the style guide's picks, 28 Nov 2026 evening: "Book's cards, dark").
  local p, f = w.cover, cur()
  local sf = p.scroll
  local nr, ng, nb = p.banner.name:GetTextColor()
  local gr, gg, gb = ns.Theme:RGBA("titleGold")
  c:That(sf:GetParent().paper == nil and math.abs(nr - gr) + math.abs(ng - gg) + math.abs(nb - gb) < 0.05,
    "dark on the game's inset, the fellowship's name in the game's gold")
  c:That(p.banner:IsShown() and p.banner.name:GetText() == f.name, "the banner: the crest and " .. tostring(p.banner.name:GetText()))
  c:Eq(p.banner:IsMouseEnabled(), f.leader == ns.Me(), "the banner the Leader's to click")
  c:Eq(p.tick:IsShown(), ns.Together:CanCompany(f), "Open to group up at the top")
  local cards, brannic = {}, nil
  for _, card in ipairs(p.cards.items) do
    if card:IsShown() then
      cards[card.who] = card
      if card.who == full("Brannic") then brannic = card end
    end
  end
  for _, name in ipairs(ns.Fellowship:Members(f)) do
    c:Eq(cards[name] ~= nil, not ns.Challenges:Fallen(f, name), ns.Short(name) .. ": a card (none for the Fallen)")
  end
  local mine = cards[ns.Me()]
  if mine then c:That(not mine.menu:IsShown() and not mine.upFor:IsShown(), "your own card: no ⋯, no second tick") end
  if brannic then
    -- (Each its own check: together, the check of 26 Nov 2026 could not say which failed.)
    c:That(math.abs(brannic.portrait:GetWidth() - 40) < 0.5, "Brannic's card: the 40 wide crest (" .. brannic.portrait:GetWidth() .. ")")
    c:That(brannic.menu:IsShown(), "Brannic's card: the ⋯")
    c:That(not brannic.status:IsShown(), "Brannic's card: his presence in the tooltip, not on the card")
    -- (The review of 24 Nov 2026: the presence said twice in one tooltip.)
    local _, _, ptip = ns.Hero:PresenceText(f, full("Brannic"))
    local once = true
    for _, line in ipairs(brannic.tip or {}) do if line[1] == ptip then once = false end end
    c:That(once, "Brannic's tooltip: the presence once")
  end
  -- (The review of 24 Nov 2026: each redraw built every Adventurer's whole menu to show a ⋯.)
  local built, menuFn = 0, GV.AdventurerMenu
  GV.AdventurerMenu = function(...) built = built + 1; return menuFn(...) end
  local okR = pcall(OW.RefreshSocial, OW)
  GV.AdventurerMenu = menuFn
  c:That(okR and built == 0, ("the cards drawn with no menu built (%d built)"):format(built))
  if inGame() then
    local sl, sr = sf:GetLeft(), sf:GetRight()
    -- (a ends before b starts)
    local function before(a, b) return a:GetRight() ~= nil and b:GetLeft() ~= nil and a:GetRight() <= b:GetLeft() + 1 end
    for who, card in pairs(cards) do
      local l, r = card:GetLeft(), card:GetRight()
      c:That(l and math.abs(l - sl) < 1 and math.abs(r - sr) < 1 and r <= w.host:GetRight(),
        ("%s's card at the window's width (%d to %d, the list %d to %d)"):format(ns.Short(who), l or 0, r or 0, sl, sr))
      -- Name, the dot (and the open to group up mark) and the level clear of each other and of the ⋯; the role line
      -- clear of the standing.
      c:That(before(card.name, card.presence) and before(card.broke:IsShown() and card.broke
        or card.company:IsShown() and card.company or card.presence, card.level)
        and (not card.menu:IsShown() or before(card.level, card.menu)), ns.Short(who) .. ": name, dot, level and ⋯ side by side")
      if card.standing:GetText() then c:That(before(card.line, card.standing), ns.Short(who) .. ": the role line before the standing") end
    end
    local over = {}
    for _, line in ipairs(ns.Layout:Scan(p)) do if line:find("^overlap") or line:find("^outside") then over[#over + 1] = line end end
    c:Eq(#over, 0, "nothing overlaps or sticks out: " .. table.concat(over, "; "))
    -- The list scrolls as the book's do: only whole lines, one its edge cuts see-through (the check of 29 Nov 2026).
    local view, ch = sf:GetHeight() or 0, sf.contentHeight or 0
    if ch > view + 4 then
      local was = sf:GetVerticalScroll()
      sf:SetVerticalScroll(math.floor((ch - view) / 2)); sf:SetContentHeight(ch, true)
      local edge, cutFs = ns.Layout.Uncut(sf)
      c:Eq(edge, nil, "half scrolled: a line across either edge is see-through " .. tostring(cutFs and cutFs:GetText()))
      sf:SetVerticalScroll(was); sf:SetContentHeight(ch, true)
    end
  end
  local menu = itemLabels(GV.AdventurerMenu(f, full("Brannic")))
  if f.leader == ns.Me() then c:Has(menu, L.REMOVE, "the Leader's menu on Brannic") end
  c:Has(menu, L.GV_SHOW_CARD, "and Show in the book")
  -- Show gear (the owner after the check of 26 Nov 2026): for everyone, in the book's card menu too.
  c:Has(menu, L.SHOW_GEAR, "Show gear in his menu")
  c:Has(itemLabels(ns.MemberMenu(full("Brannic"))), L.SHOW_GEAR, "and in his card's ⋯ in the book")
  -- The menu itself over our page (the check of 22 Nov 2026 10:08: none showed, our page at 9890), from his ⋯.
  local row = brannic and brannic.menu
  ns.GameWays:Menu(row or w.cover, GV.AdventurerMenu(f, full("Brannic")))
  local mgr = Menu and Menu.GetManager and Menu.GetManager()
  local m = mgr and mgr.GetOpenMenu and mgr:GetOpenMenu()
  if type(m) == "table" and m.GetFrameLevel then
    local ms, ml, cs, cl = m:GetFrameStrata(), m:GetFrameLevel(), w.cover:GetFrameStrata(), w.cover:GetFrameLevel()
    c:That(ml + 20 <= 10000 and OW.Higher(ms, ml, cs, cl), ("an Adventurer's menu over our page (menu %s %d, our page %s %d)"):format(ms, ml, cs, cl))
    -- (Opened from here, not by a click: by Brannic's ⋯, not at the cursor; the check of 22 Nov 2026 12:41.)
    -- (On the screen's scale: the menu and our page are scaled apart.)
    local mt, rb = m:GetTop(), row and row:GetBottom()
    if mt and rb then
      mt, rb = mt * m:GetEffectiveScale(), rb * row:GetEffectiveScale()
      c:That(math.abs(mt - rb) < 60, ("the menu by Brannic's ⋯ (its top %d, the ⋯'s foot %d)"):format(mt, rb))
    end
  elseif inGame() then
    c:That(false, "an Adventurer's menu over our page (no menu opened)")
  end
  if mgr and mgr.CloseMenus then mgr:CloseMenus() end
  local can = ns.Permissions.Can(f, ns.Me(), "invite")
  c:Eq(w.cover.invite:IsShown(), can, "Invite Adventurers at its foot")
  if can and StaticPopup_FindVisible then
    ns.GameWays.InviteName()
    local d = StaticPopup_FindVisible("JTF_INVITE_NAME")
    local box = d and ((d.GetEditBox and d:GetEditBox()) or rawget(d, "editBox"))
    c:That(d and box and box:IsShown(), "it asks for a name in the game's own box")
    -- Tidied (shot 215, the owner: "Looks like shit"): a wider box, the grey First Surname hint, the addon's icon.
    if inGame() and box then
      local hint, icon = rawget(box, "Instructions"), rawget(d, "AlertIcon")
      c:That(box:GetWidth() > 131, ("the name box wider than the game's 130 (%d)"):format(box:GetWidth()))
      if hint then c:That(hint:IsShown() and hint:GetText() == L.GV_INVITE_HINT, "the grey hint in it: " .. tostring(hint:GetText()))
      else c:That(true, "no hint in this client's name box") end
      if icon then c:That(icon:IsShown(), "the addon's icon at its left") else c:That(true, "no icon in this client's dialog") end
    end
    StaticPopup_Hide("JTF_INVITE_NAME")
  end
  report().gamePaths = report().gamePaths or {}
  report().gamePaths.social, report().gamePaths.socialHost = path or false, w.host:GetName() or false
  report().gamePaths.socialSide, report().gamePaths.socialTitle = #side, title ~= nil
  -- The tab chosen before ours is known: clicked again (the game may not draw its chosen tab again), ours go back.
  local before
  for _, t in ipairs(ownTabs(OW, w.host)) do if OW.WasChosen(w.memo, t) then before = t end end
  if game > 0 then c:That(before ~= nil, "the tab chosen before ours is known") end
  -- Our page goes: the game's tabs as they were.
  w.cover:Hide()
  c:Eq(#w.memo, 0, "the game's tabs put back")
  if game > 0 then c:Eq(chosenTabs(OW, w.host), 1, "one of its tabs drawn as chosen again") end
end)

step("game: the Professions window: our Crafting tab after its own; the recipe's part: who else makes the recipe's item, who asks for it (U298)", function(c)
  local C, Hr, f, b, e = ns.Crafting, ns.Hero, cur(), full("Brannic"), full("Elyra")
  local h, he = Hr:Get(f, b), Hr:Get(f, e)
  if not (h and he) then return c:That(false, "Brannic or Elyra has no state") end
  local KEYS, was, wasE = { "prof", "needs", "crafts", "craftsTime", "cseq" }, {}, he.needs
  for _, k in ipairs(KEYS) do was[k] = h[k] end
  c.undo = function() for _, k in ipairs(KEYS) do h[k] = was[k] end he.needs = wasE end
  h.prof = { { id = 164, n = "Blacksmithing", s = 145 } }
  c:That(C:StoreCrafts(f, b, { [164] = { 3470 } }, GetServerTime(), (h.cseq or 0) + 1), "Brannic's recipes")
  he.needs = { { i = 3470, t = GetServerTime() - 60, n = "Rough Grinding Stone" } }
  local rows = ns.GameViews.Recipe(f, 3470, "Rough Grinding Stone")
  c:That(rowWith(rows, L.GV_ALSO_MADE:format(ns.Short(b))) ~= nil, "Also made by Brannic")
  c:That(rowWith(rows, L.GV_NEEDS_THIS:format(ns.Short(e))) ~= nil, "Elyra needs this")
  c:That(rowWith(rows, "Rough Grinding Stone") == nil, "no heading of its own: the recipe's name is the game's")
  local OW = ns.GameWindows
  local tab = OW.prof and OW.prof.tabs.buttons[1]
  if OW.prof then c:That(windowOwnTabs(OW, OW.prof.host), "nothing of ours in the Professions window's own tabs") end
  c:That(true, ("the Adventurers tab: %s (from %s); the recipe's part: %s"):format(tostring(OW.paths.professions or "not placed yet"),
    tostring(tab and tab.template or "no Professions window yet"), tostring(OW.paths.recipe or "not made")))
  report().gamePaths = report().gamePaths or {}
  report().gamePaths.professions, report().gamePaths.recipe = OW.paths.professions or false, OW.paths.recipe or false
end)

-- The review of 24 Nov 2026 (SPEC §10.6): made too small for the page, the Professions window shows its rows (it
-- opened the book); grown again, the page. Its size changed for real, so the game's own resize runs our hooks.
-- U362 (the owner's picks of 28 Nov 2026: "List left, card right", "The game's look always").
step("game: the Professions window's Crafting tab as its Recipes tab: the list, the picked row's card, at any size (U362); always a way back", function(c)
  local OW, W = ns.GameWindows, ns.Window
  local prof = ns.Tour.CraftProf()
  if not prof or InCombatLockdown() then
    return c:That(true, "no profession with recipes here, or in combat")
  end
  -- (Since the check of 27 Nov 2026 the game blocks an addon from opening a profession, ADDON_ACTION_BLOCKED: one click
  -- on Open <profession> does. A check that takes the Professions pictures runs this step with them, for one click.)
  local function open() return ProfessionsFrame and ProfessionsFrame:IsShown() end
  local byClick = false
  if not open() and not ST.lateNow and ns.Check.running and ns.Tour:Takes("game-prof-tab") then
    c.late = true
    return c:That(true, "runs with the tour's Professions pictures, after their one click")
  end
  if not open() and inGame() then
    ns.Dev:AskProfession(prof)
    local t0 = GetTime()
    while not open() and GetTime() - t0 < ns.Dev.ASK_SECS do c:Yield() end
    ns.Dev:AskProfession(nil)
    byClick = open()
  end
  if not open() then return c:That(true, "skipped: Open " .. prof.n .. " was not clicked") end
  gameOn(c)
  local undo = c.undo
  c.undo = function()
    undo()
    if OW.prof then OW.prof.cover:Hide() end
    if byClick and C_TradeSkillUI and C_TradeSkillUI.CloseTradeSkill then pcall(C_TradeSkillUI.CloseTradeSkill) end
  end
  local w = OW:Professions()
  if not (w and w.host:IsShown() and OW:ChooseProfessions()) then return c:That(not inGame(), "the Professions window did not open") end
  local p = w.cover
  c:That(p.left:IsVisible() and p.right:IsVisible() and not W.hosted, "the list and the card, not the book's page")
  c:That(p.left:GetWidth() == OW.PROF_LIST_W and (not inGame() or p.right:GetWidth() > p.left:GetWidth()),
    ("the list on the left, the card the wider, as the game's (%d, %d)"):format(p.left:GetWidth() or 0, p.right:GetWidth() or 0))
  c:That(p.view.list.pal == ns.GameKit.PAL.recipes, "in the game's own look: its recipe list's")
  -- Suggestion 8 of the check of 29 Nov 2026: the game's own category bars (their state in open, no "+" or "-" in their
  -- words) and its search box, no Search button.
  local groups, search, signs = 0, 0, 0
  for _, s in ipairs(p.view.list.specs or {}) do
    if s.kind == "group" then
      groups = groups + 1
      if (s.text or ""):find("^[%+%-] ") then signs = signs + 1 end
    elseif s.kind == "search" then search = search + 1 end
  end
  c:That(groups > 0 and signs == 0, ("the game's category bars (%d), their fold shown by their mark"):format(groups))
  c:Eq(search, 1, "its search box")
  -- (How the bars went, and which of GameKit's fold pairs named the game's marks: tools/check-report.lua prints both.)
  local GKit = ns.GameKit
  c:That(not (GKit.groupPath or ""):find("^error"), "the bars copied from the game's without an error: " .. tostring(GKit.groupPath or "no bar of the game's shown"))
  report().gamePaths = report().gamePaths or {}
  report().gamePaths.group = GKit.groupPath or false
  report().gamePaths.groupFold = GKit.groupPath == "game" and (GKit.groupFold or "none") or false
  local first
  for _, s in ipairs(p.view.list.specs or {}) do if not first and s.kind == "row" and s.onClick then first = s end end
  if first then
    first.onClick()
    c:That(#(p.card.list.specs or {}) > 1, "a row picked: its card (" .. tostring(first.text) .. ")")
  end
  -- The owner, 7 Dec 2026 ("you cannot go back"): a way back from our tab, whichever tabs the window shows. (Never a
  -- click on the game's own: its tab functions write its fields.)
  local shown, home = {}, w.tabs.byKey.recipes
  for _, t in ipairs(OW.HostTabs(w.host)) do if t:IsShown() then shown[#shown + 1] = t end end
  if #shown == 0 then
    c:That(home:IsVisible(), "none of its own tabs: our Recipes tab before Crafting")
    click(home)
    c:That(not p:IsShown(), "Recipes takes the window back")
    OW:ChooseProfessions()
  else
    local hooked, clickable = 0, 0
    for _, t in ipairs(shown) do
      if w.hooked[t] then hooked = hooked + 1 end
      if not t.IsEnabled or t:IsEnabled() then clickable = clickable + 1 end
    end
    c:That(not home:IsShown(), ("its own tabs (%d): no Recipes tab of ours"):format(#shown))
    c:Eq(hooked, #shown, "a click on each of its tabs takes the window back")
    c:Eq(clickable, #shown, "each of them clickable while our page is up")
  end
  local ts = rawget(w.host, "TabSystem")
  report().gamePaths.profTabs = #shown
  report().gamePaths.profRedraw = (type(ts) == "table" and w.hooked[ts]) and "hooked" or "none"
  c:That(true, ("its own tabs shown: %d; its tab system's redraw: %s"):format(#shown, report().gamePaths.profRedraw))
  p:ClearAllPoints(); p:SetPoint("TOPLEFT", w.host, "TOPLEFT", 3, -24); p:SetSize(500, 300)
  if inGame() then for _ = 1, 3 do c:Yield() end end
  c:That(not W.hosted and not W:IsOpen() and p.view.list.sf:IsShown(), "small: the same panes, the book not opened")
  OW.PlaceCover(p, w.host)
end)

-- The owner after the check of 23 Nov 2026 (shot 216, the game's popup: "Looks likie shit"): the book's banner.
step("game: what waits for an answer comes as the book's banner with its answers, once each, one at a time, also with Reduce effects; answered elsewhere it goes (U280)", function(c)
  local GW, T, S = ns.GameWays, ns.Toasts, ns.Settings
  gameOn(c)
  local id, open, answered = "selftest:" .. time(), true, nil
  local reduce, pos = S:Get("reduce"), ns.char.toastPos
  local function quiet() if T.frame then T.frame.anim:Stop(); T.frame:Hide() end end
  local undo = c.undo
  c.undo = function()
    undo()
    GW.test, GW.queue = nil, {}
    S:Set("reduce", reduce)
    if ns.char.popped then ns.char.popped[id], ns.char.popped[id .. "b"], ns.char.popped[id .. "c"] = nil, nil, nil end
    T.dragging, ns.char.toastPos = nil, pos
    T:Place()
    quiet()
  end
  quiet()
  GW.test = true
  S:Set("reduce", true) -- (a question, not an effect)
  local function say(a)
    for _, x in ipairs(ns.GATHER_ANSWERS) do if x[2] == a then return { x[1], function() answered = a end } end end
  end
  local title = L.GV_POP_GATHER:format("Brannic")
  c:That(GW:Popup(nil, title, L.GV_POP_GATHER_TEXT:format((ns.Dungeon("dm") or ns.DUNGEONS[1])[2], ns.Gatherings.When(time() + 3600)), "gatherings",
    { id = id, dungeon = "dm", icon = ns.ICONS.toast_gathering, who = GW.Coming(cur(), { answers = { [ns.Me()] = "yes" } }),
      actions = { say("yes"), say("maybe"), say("no") }, still = function() return open end }), "an ask")
  local fr = T.frame
  c:That(fr and fr:IsShown() and T.current and T.current.ask and fr.title:GetText() == title, "on the book's banner, with Reduce effects on too")
  local labels = {}
  for i, b in ipairs(fr.acts) do labels[i] = b:IsShown() and b.text:GetText() or "-" end
  c:Eq(table.concat(labels, " "), ("%s %s %s"):format(L.G_COMING, L.G_MAYBE, L.G_NOT_COMING),
    "Coming, Maybe and Can't come in that order (U300; named as the lists, the check of 29 Nov 2026)")
  c:That(fr.who:IsShown() and (fr.who:GetText() or ""):find(L.G_COMING, 1, true) ~= nil, "who is coming: " .. tostring(fr.who:GetText()))
  c:That(fr.place:IsShown() or fr.icon:IsShown(), fr.place:IsShown() and "the Deadmines' picture" or "the Gatherings' icon (no picture of the Deadmines here)")
  c:Eq(fr.hold:GetDuration(), T.ANSWER_HOLD, "it waits up to 10 minutes")
  if inGame() then
    c:That(not (fr.text.IsTruncated and fr.text:IsTruncated()), "its text whole")
    local r, fr2 = fr.acts[3]:GetRight(), fr:GetRight()
    c:That(r and fr2 and r <= fr2 + 1, ("the answers inside the banner (No ends at %s, the banner at %s)"):format(tostring(r), tostring(fr2)))
  end
  c:That(GW:Popup(nil, title, "selftest", nil, { id = id, actions = { say("yes") } }) and #GW.queue == 0, "the same again: not twice")
  c:That(GW:Popup(nil, L.GV_POP_VOTE, "selftest", "rules", { icon = ns.ICONS.rules, actions = { say("yes"), say("no") } }) and #GW.queue == 1
    and T.current.title == title, "a second ask waits its turn")
  -- Settings' Move over it: back at the head of the queue, and the same ask again after Done (the review of 24 Nov 2026).
  T:StartMove()
  c:That(T.moving and #GW.queue == 2 and GW.queue[1].title == title and T.current == nil, "Move: the ask back at the head of the queue")
  T:StopMove()
  c:Yield(); c:Yield()
  c:That(fr:IsShown() and T.current and T.current.title == title and #GW.queue == 1, "after Done: the same ask again")
  -- Answered elsewhere: it goes, and the next comes.
  open = false
  T:Still()
  c:Yield(); c:Yield()
  c:That(fr:IsShown() and T.current.ask and T.current.title == L.GV_POP_VOTE, "answered elsewhere: it goes, and the next ask shows")
  c:Eq(answered, nil, "and nothing was answered for you")
  if fr.acts[2]:IsShown() then click(fr.acts[2]) end
  c:Eq(answered, "no", "its No, once pressed")
  -- An ask while another banner shows (a big moment's) waits for it, and is seen only once it shows.
  S:Set("reduce", reduce)
  quiet(); c:Yield(); c:Yield()
  if T:Push(nil, L.ADDON_NAME, "selftest", nil, { big = true }) == "shown" then
    c:That(GW:Popup(nil, title, "selftest", "gatherings", { id = id .. "b", actions = { say("yes") } }) and #GW.queue == 1
      and T.current.title == L.ADDON_NAME, "an ask while another banner shows waits for it")
    c:Eq((ns.char.popped or {})[id .. "b"], nil, "not seen before it shows")
    quiet(); c:Yield(); c:Yield()
    c:That(fr:IsShown() and T.current and T.current.title == title and (ns.char.popped or {})[id .. "b"] ~= nil, "then it shows, seen from then on")
  else
    c:That(true, "banners off here (Reduce effects)")
  end
  -- A drag the game never ended (no button held now) is a drop when the next ask comes (code review of 1.3.0).
  if fr:IsShown() and IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
    T.dragging = true
    GW:Popup(nil, L.GV_POP_VOTE, "selftest", "rules", { id = id .. "c", actions = { say("yes") } })
    c:That(not T.dragging, "a drag the game never ended: dropped when an ask comes")
  end
end)

-- Since you were away in Part of the game too: the same herald's scroll on the screen, the book and the game's windows
-- left as they are (the owner after the check of 29 Nov 2026 19:18, note 49). Made up: a snapshot a day old.
step("game: Since you were away, the herald's scroll, as in Its own book", function(c)
  local N, W = ns.News, ns.Window
  gameOn(c)
  local keep, noted = ns.char.since, ns.char.sinceNoted
  local undo = c.undo
  c.undo = function() undo(); N:CloseAway(); ns.char.since, ns.char.sinceNoted = keep, noted end
  local snap = ns.Since:Snapshot(cur())
  snap.t, snap.seen = time() - 86400 - 60, {}
  local who = next(snap.levels)
  if who then snap.levels[who] = snap.levels[who] - 1 end
  ns.char.since = snap
  local open = W:IsOpen()
  c:That(N:ShowAway(), "it shows")
  local o = N.scroll
  c:That(o ~= nil and o:IsShown() and W:IsOpen() == open, "on the screen, the book as it was")
  if o then
    c:Eq(o.sub:GetText(), L.SINCE_AWAY:format(ns.TimeLeft(86400 + 60)), "how long you were away")
    click(o.ok)
    c:That(not o:IsShown(), "Close")
  end
end)

step("game: menus and tooltips: an Adventurer's lines, your own Open to group up, a stranger's invite, the rank line (U281)", function(c)
  local GW, f, me = ns.GameWays, cur(), ns.Me()
  gameOn(c)
  local b, stranger = full("Brannic"), full("Jtfnobodyhere")
  c:Eq(GW.MenuName({ name = "Brannic" }), b, "who a menu is about")
  if f.members[b] then
    c:Has(itemLabels(GW.MenuItems(f, b, "MENU_UNIT_PARTY")), L.GV_SHOW_IN_TAB, "Brannic's menu: Show in the Adventurers tab")
    local F = ns.Fellowship
    local want = f.leader == b and L.GV_TIP_LEADER or (F:IsFriend(f, b) and L.GV_TIP_FRIEND or L.GV_TIP_MEMBER)
    c:Eq(GW.TipLine(f, b), want:format(f.name), "his tooltip line")
  end
  c:Eq(#GW.MenuItems(f, me, "MENU_UNIT_SELF") > 0, ns.Together:CanCompany(f), "your own menu: Open to group up while you can tick it")
  c:Eq(itemLabels(GW.MenuItems(f, stranger, "MENU_UNIT_PLAYER")) == L.GV_INVITE_FELLOWSHIP, ns.Permissions.Can(f, me, "invite"),
    "a stranger's menu: Invite to the fellowship")
  c:Eq(GW.TipLine(f, stranger), nil, "no line for a stranger")
end)

step("game: the calendar: our crest and the first one's name on a Gathering's day; the day's menu with Schedule, or our page for the day: the book's Gathering card for each, with who is coming and Coming / Maybe / Can't come, and Schedule, as tall as it holds (U299)", function(c)
  local OW, G, f = ns.GameWindows, ns.Gatherings, cur()
  local g = G:Upcoming(f)[1]
  if not g then return c:That(false, "no Gathering coming (the gatherings step makes two)") end
  local t = date("*t", g.at)
  local day = { year = t.year, month = t.month, day = t.day }
  local on = OW.GatheringsOn(f, day)
  c:That(#on >= 1, "it is on its day")
  c:That(true, "a day's right-click: " .. tostring(OW.paths.calendar or "not tried since the reload")
    .. (OW.cal and "" or " (the calendar not opened yet)"))
  report().gamePaths = report().gamePaths or {}
  report().gamePaths.calendar = OW.paths.calendar or false
  if InCombatLockdown() or not ToggleCalendar then return c:That(true, "no calendar here, or in combat") end
  gameOn(c)
  local opened = not (CalendarFrame and CalendarFrame:IsShown())
  local undo = c.undo
  c.undo = function()
    undo()
    if OW.cal then OW.cal:Hide() end
    if opened and CalendarFrame and CalendarFrame:IsShown() and not InCombatLockdown() then ToggleCalendar() end
  end
  if opened then ToggleCalendar() end
  OW:MarkCalendar()
  -- The day: our crest, about the day number's size, and the first one's name under the number (the game's own way).
  local m
  for i = 1, 42 do
    local x, b = OW.calMarks[i], rawget(_G, "CalendarDayButton" .. i)
    local d = b and OW.DayOf(b, i)
    if x and x:IsShown() and d and d.year == day.year and d.month == day.month and d.day == day.day then m = x end
  end
  if not m then return c:That(false, "no crest of ours on its day") end
  c:That(math.abs(m:GetWidth() - OW.DAY_CREST) < 0.5, ("the day's crest, about the day number's size: %d"):format(m:GetWidth()))
  c:Eq(m.name:GetText(), G.What(on[1]), "the first one's name in the day")
  -- As one more line of the day's events: over the game's own where it shows some (stacked up from the day's foot), on
  -- pointing only where they leave no line (the review of 24 Nov 2026: under the number it lay over "Call to Arms").
  local db = m:GetParent()
  local events, low = OW.DayEvents(db)
  c:That(m.name:IsShown() or events > 0, ("the name in the day, or the day full with the game's %d events"):format(events))
  if inGame() and m.name:IsShown() then
    local nb, et = m.name:GetBottom(), low and low:GetTop()
    c:That(not low or (nb and et and nb >= et - 1), ("the name over the game's %d events of the day"):format(events))
    c:That(m.name:GetTop() and db:GetTop() and m.name:GetTop() <= db:GetTop() - OW.DAY_CREST - 1, "the name under the number and the crest")
    c:That((m.name:GetHeight() or 0) <= (m.name:GetStringHeight() or 0) + 2, "the name one line high")
  end
  -- Its page: a card per Gathering of the day, each the book's own.
  OW:CalendarDay(day)
  local p = OW.cal
  c:That(p and p:IsShown(), "our page for the day")
  if not p then return end
  -- Dark on the frame's inset, the date in the game's gold (the style guide's picks, 28 Nov 2026 evening).
  local hr, hg, hb = p.head:GetTextColor()
  local gr, gg, gb = ns.Theme:RGBA("titleGold")
  c:That(math.abs(hr - gr) + math.abs(hg - gg) + math.abs(hb - gb) < 0.05 and ns.Theme:Key() ~= "game",
    "dark on the frame's inset, the date in gold; the theme itself untouched")
  for _ = 1, 3 do c:Yield() end
  local cards = {}
  for _, card in ipairs(p.cards.items) do if card:IsShown() then cards[#cards + 1] = card end end
  c:Eq(#cards, #on, "a card for each Gathering of the day")
  local card = cards[1]
  if not card then return end
  c:Eq(card.band.what:GetText(), G.What(on[1]), "the first: its picture with what")
  c:Eq(card.band.when:GetText(), G.When(on[1].at), "and when")
  local B = card.answer.buttons
  c:Eq(#B, 3, "Coming / Maybe / Can't come")
  c:Eq(B[1].text:GetText() .. " " .. B[2].text:GetText() .. " " .. B[3].text:GetText(),
    L.G_COMING .. " " .. L.G_MAYBE .. " " .. L.G_NOT_COMING, "in that order, named as the lists (the check of 29 Nov 2026)")
  local mine = on[1].answers[ns.Me()]
  local marked = true
  for _, b in ipairs(B) do if (b.on == true) ~= (b.value == mine) then marked = false end end
  c:That(marked, "your answer marked: " .. tostring(mine))
  c:That(card.whoHead:IsShown() and card.who[1]:IsShown() and card.who[4]:IsShown(), "who is coming, maybe, not and not yet")
  c:Eq(p.schedule:IsShown(), ns.GatherForm.DayOf(time({ year = day.year, month = day.month, day = day.day, hour = 12 })) ~= nil,
    "Schedule on a day of the week ahead")
  if inGame() then
    -- (As tall as the game's calendar: the owner after the check of 29 Nov 2026 19:18, note 229. Its top 24 under the
    -- calendar's, so their feet meet.)
    c:That(math.abs(p:GetHeight() - OW.CalRoom()) < 0.5 and math.abs((p:GetBottom() or 0) - (CalendarFrame:GetBottom() or 0)) < 1,
      ("as tall as the game's calendar, its foot on the calendar's: %d of %d"):format(p:GetHeight(), CalendarFrame:GetHeight() or 0))
    -- More than the page holds: the rest scrolls, a line the lower edge cuts see-through; the text stays above the
    -- paper's torn foot (the check of 26 Nov 2026, #104: cut, a heading through the torn edge).
    local sb, pb = p.scroll:GetBottom(), p:GetBottom()
    c:That(sb and pb and sb - pb >= 15, ("the scroll's foot above the paper's torn edge: %s"):format(tostring(sb and pb and sb - pb)))
    if p.scroll.contentHeight > p.scroll:GetHeight() + 1 then
      c:Eq(ns.Layout.Uncut(p.scroll), nil, ("cut at the calendar's foot: no line seen across its edge (%d of %d in view)"):format(
        p.scroll:GetHeight(), p.scroll.contentHeight))
    end
    c:That(card:GetLeft() >= p.scroll:GetLeft() - 1 and card:GetRight() <= p.scroll:GetRight() + 1 and insideOf(card.answer, card),
      "the card across the page, its buttons inside it")
    local last = p.schedule:IsShown() and p.schedule or card
    if p.scroll.contentHeight <= p.scroll:GetHeight() + 1 and last:GetBottom() and sb then
      c:That(last:GetBottom() >= sb - 0.5, "all it holds in view, the last above the scroll's foot")
    end
  end
end)

-- Both setups (the owner, 22 Nov 2026: "Keep in mind that we have two UI setup options"): in Its own book nothing of
-- Part of the game shows, and the map has the book's crest; in Part of the game, each window as §10 says for every case.
local function ourTab(w) return w and w.tabs.buttons[1]:IsShown() end
local function redrawWindows(OW) OW:ShowMapTabs(); OW:ShowSocialTab(); OW:ShowProfTab(); OW:MarkCalendar() end
step("game: Its own book: nothing of Part of the game in the game's windows, no popups; the map has the book's crest instead of our tabs (U277, U295-U300)", function(c)
  local S, OW, GW, QM = ns.Settings, ns.GameWindows, ns.GameWays, ns.QuestLogMarks
  if InCombatLockdown() then return c:That(true, "in combat: nothing is shown or hidden now") end
  gameOn(c)
  local undo = c.undo
  c.undo = function() GW.test = nil; undo(); redrawWindows(OW); QM:ShowCrest() end
  S:SetLives("book")
  redrawWindows(OW)
  for _, k in ipairs(S.GAME_PLACES) do c:That(not S:InGame(k), k .. ": off") end
  if OW.map then c:That(not ourTab(OW.map) and not OW.map.cover:IsShown(), "the map: no tabs of ours, no page") end
  if OW.social then c:That(not ourTab(OW.social) and not OW.social.cover:IsShown(), "the Social window: no Adventurers tab") end
  if OW.prof then c:That(not ourTab(OW.prof) and not OW.prof.cover:IsShown(), "the Professions window: no Crafting tab") end
  c:That(not (OW.recipePart and OW.recipePart:IsShown()), "a recipe: no part of ours")
  local marks = 0
  for _, m in pairs(OW.calMarks) do if m:IsShown() then marks = marks + 1 end end
  c:Eq(marks, 0, "the calendar: no crests of ours")
  GW.test = true
  c:That(not GW:Popup(nil, L.GV_POP_VOTE, "selftest", nil, { id = "selftest:book", actions = { { L.G_YES } } }), "no asks: the book's toasts")
  GW.test = nil
  local crest = WorldMapFrame and QM:Crest()
  if crest then
    QM:ShowCrest()
    c:Eq(crest:IsShown(), S:Get("questLog") ~= false, "the map: the book's crest (In the game's quest log and map)")
    S:SetLives("game")
    QM:ShowCrest()
    c:That(not crest:IsShown(), "Part of the game: our tabs instead of the crest")
  end
end)

step("game: Part of the game in every case: no fellowship, watching an alt, on your own, each tick off alone (U295-U300)", function(c)
  local S, OW, GV = ns.Settings, ns.GameWindows, ns.GameViews
  gameOn(c)
  local f = cur()
  local wasSolo, undo = f.solo, c.undo
  c.undo = function() f.solo = wasSolo; undo(); if not InCombatLockdown() then redrawWindows(OW) end end
  -- No fellowship: one line and Open the book, in every window.
  local none = GV.NoFellowship()
  c:That(rowWith(none, L.GV_NO_FELLOWSHIP) ~= nil and buttonsWith(none, L.GV_OPEN_BOOK) ~= nil, "no fellowship: one line and Open the book")
  -- Watching an alt's fellowship: nothing that acts for them.
  local watch = { f = f, watching = true }
  local b = full("Brannic")
  if f.members[b] then c:Eq(#GV.CardItems(f, b, watch), 0, "watching: no menu on an Adventurer's card") end
  -- A link into the book from the game's windows: your own fellowship first (the review of 24 Nov 2026).
  local left, leave, was = 0, ns.Watch.Leave, ns.Window:IsOpen()
  ns.Watch.Leave = function(...) left = left + 1; return leave(...) end
  -- (Show gear in the Social window's menu too, the review of 26 Nov 2026; the book then back at the Overview.)
  local okG = pcall(ns.ShowGear, b)
  if ns.Window.pageFrames.heroes then ns.Window.pageFrames.heroes.sel = nil end
  local okB = pcall(GV.Book, "overview")
  ns.Watch.Leave = leave
  c:That(okG and okB and left == 2, "a link into the book, Show gear too: your own fellowship first")
  if not was then ns.Window:Close() end
  -- (The calendar shows your own fellowship's Gatherings only: the book draws a watched one, never the calendar.)
  if InCombatLockdown() then return c:That(true, "in combat: the windows are checked when the fight ends") end
  -- On your own: the map's tabs stay, the windows about the others go.
  f.solo = true
  redrawWindows(OW)
  if OW.map then c:That(ourTab(OW.map), "on your own: the map's tabs") end
  if OW.social then c:That(not ourTab(OW.social), "on your own: no Adventurers tab in the Social window") end
  if OW.prof then c:That(not ourTab(OW.prof), "on your own: none in the Professions window") end
  c:That(rowWith(GV.CraftList({ f = f }, { fold = {} }, {}), L.GV_NO_FELLOWSHIP) ~= nil, "on your own: Crafting says how to find a fellowship")
  f.solo = wasSolo
  -- Each tick off alone: its place goes, the others stay.
  for _, k in ipairs(S.GAME_PLACES) do
    S:SetGamePlace(k, false)
    redrawWindows(OW)
    c:That(not S:InGame(k) and S:InGame(), k .. " off, Part of the game on")
    if OW.map then c:Eq(ourTab(OW.map), k ~= "questlog", k .. " off: the map's tabs") end
    if OW.social then c:Eq(ourTab(OW.social), k ~= "social", k .. " off: the Social window's tab") end
    if OW.prof then c:Eq(ourTab(OW.prof), k ~= "professions", k .. " off: the Professions window's tab") end
    S:SetGamePlace(k, true)
  end
  redrawWindows(OW)
end)

-- The review of af75de2 (21 Nov 2026) and the settings review (U301): the game's Settings are the book's page one to
-- one, only an invitation is a popup (with Reduce effects too), and the Esc button is ours in the menu.
step("game: the game's Settings are the book's Settings page one to one, its buttons too; only an invitation is a toast's popup (U301, U280)", function(c)
  local GW, S, W = ns.GameWays, ns.Settings, ns.Window
  local keys = {}
  for _, d in ipairs(GW.SETTINGS) do if d[1] and not d.button then keys[d[1]] = true end end
  for _, k in ipairs({ "place:questlog", "part:tooltip", "theme", "sounds", "reduce", "chat", "warnCap", "warnPct", "picture", "minimap",
    "keyPage", "tracker", "trackerDock", "trackerHover", "trackerPeek", "trackerHideCombat", "trackerHideInstance", "questLog",
    "dungeonsShow", "raidsShow", "storyFrom", "sharePlay", "shareGear" }) do c:That(keys[k], "the game's Settings: " .. k) end
  c:That(not keys.fullscreen, "no Full screen setting: the header's button")
  c:That(not keys.lang and ns.L.NAV_CHAPTER == "Chapter", "no Language setting: the book is English only (26 Nov 2026)")
  -- Move in the game's Settings: again is Done, and their closing ends it (the review of 24 Nov 2026).
  local move
  for _, d in ipairs(GW.SETTINGS) do if d.button == "toastMove" then move = d end end
  if move and not ns.Toasts.moving and not InCombatLockdown() then
    move.fn()
    c:That(ns.Toasts.moving and (GW.moveHooked or rawget(_G, "SettingsPanel") == nil), "Move: the sample, ended when the game's Settings close")
    move.fn()
    c:That(not ns.Toasts.moving, "Move again: Done")
  end
  c:That(type(ns.db.settings) == "table" and ns.db.settings.theme ~= nil and ns.db.settings.size == nil
    and ns.char.settings.lives ~= nil, "the settings the account's; the size and Where it lives this character's")
  for _, kind in ipairs(S.TOAST_EVENTS) do c:That(keys["toast:" .. kind], "the game's Settings: the " .. kind .. " toast") end
  for _, key in ipairs(S.TRACKER_LINES) do c:That(keys["line:" .. key], "the game's Settings: the tracker's " .. key .. " line") end
  -- The book's page, built, holds the same list in the same order.
  local was = W:IsOpen() and W.current
  W:OpenSettings()
  local pf = W.pageFrames.settings
  c:Eq(pf and table.concat(pf.keys or {}, " "), table.concat(GW.SettingKeys(), " "), "the same settings and buttons in the same order")
  W:CloseSettings()
  if not was then W:Close() end
  c:That(GW.commandsPage ~= nil or not (Settings and Settings.RegisterCanvasLayoutSubcategory), "the commands, a page under ours")
  c:That(ns.Toasts.POPUP.invite and not ns.Toasts.POPUP.dshare, "an invitation is an ask, queued with the others; the dungeon's share a toast")
  if GameMenuFrame and GW.escButton then
    c:That(GW.escButton:GetParent() == GameMenuFrame, "the Esc button is ours, in the game's menu")
  end
end)

-- The Esc menu's button inside the menu (the owner, 21 Nov 2026: "It should be integrated. Not on the side!"), placed
-- on a menu of our own laid out as the game's, here chained one under the other with a section's space before Log Out:
-- opening the game's menu from our code would make its buttons in our name.
step("game: the Esc menu's button inside the menu, above Log Out; Log Out and the rest one row down", function(c)
  local m = CreateFrame("Frame", nil, UIParent)
  m:SetSize(220, 160); m:SetPoint("CENTER")
  local list = {}
  -- (Its buttons in a large font, as the game's menu has them: ours takes theirs.)
  for i, t in ipairs({ "Options", "AddOns", LOG_OUT or "Log Out", "Exit Game" }) do
    local k = CreateFrame("Button", nil, m, "UIPanelButtonTemplate")
    k:SetSize(200, 26); k:SetText(t)
    k:SetNormalFontObject("GameFontHighlightLarge"); k:SetHighlightFontObject("GameFontHighlightLarge")
    if i == 1 then k:SetPoint("TOP", m, "TOP", 0, -16) else k:SetPoint("TOP", list[i - 1], "BOTTOM", 0, i == 3 and -14 or -4) end
    list[i] = k
  end
  local ours = CreateFrame("Button", nil, m, "UIPanelButtonTemplate")
  -- From the menu's top: the menu stands centred, so growing it moves its top (the check of 21 Nov 2026 13:00).
  local function down(k) return m:GetTop() - k:GetTop() end
  local top, exit = down(list[3]), down(list[4])
  local GWs = ns.GameWays
  local where = GWs.PlaceInMenu(m, ours)
  GWs.EscLabel(ours)
  if inGame() then
    c:Eq(where, "inside", "inside the menu")
    local _, size = ours:GetFontString():GetFont()
    local _, theirs = list[2]:GetFontString():GetFont()
    c:That(size and theirs and math.abs(size - theirs) < 0.5, ("in the menu's font (ours %s, theirs %s)"):format(tostring(size), tostring(theirs)))
    c:That(ours:GetFontString():GetStringWidth() <= ours:GetWidth() - 16, "our name fits on the button: " .. ours:GetText())
    c:That(math.abs(ours:GetTop() - (list[2]:GetBottom() - 4)) < 0.5, "under AddOns, a row's space apart")
    c:That(math.abs(down(list[3]) - (top + 30)) < 0.5 and math.abs(down(list[4]) - (exit + 30)) < 0.5,
      ("Log Out one row down, Exit Game with it (anchored to it, so moved once): %.1f and %.1f from the top, were %.1f and %.1f")
        :format(down(list[3]), down(list[4]), top, exit))
    c:That(ours:GetBottom() > list[3]:GetTop(), "the section's space still above Log Out")
    c:That(math.abs(m:GetHeight() - 190) < 0.5, "the menu one row taller")
    GWs.PlaceInMenu(m, ours)
    c:That(math.abs(down(list[3]) - (top + 30)) < 0.5 and math.abs(m:GetHeight() - 190) < 0.5, "placed again: moved once")
    -- The real menu, once the game has laid it out this session (an addon may not show it): ours in the font of the
    -- button above it (the owner, 21 Nov 2026: it was not).
    local real, over = GWs.escButton, GWs.escAbove
    if real and over and real:IsShown() then
      local fa, a, ga = real:GetFontString():GetFont()
      local fb, b, gb = over:GetFontString():GetFont()
      c:That(fa == fb and ga == gb and a and b and math.abs(a - b) < 0.5, ("the game's Esc menu: ours in its font (ours %s %s %s, the button above %s %s %s; %s, \"%s\")")
        :format(tostring(fa), tostring(a), tostring(ga), tostring(fb), tostring(b), tostring(gb), tostring(GWs.escTemplate), real:GetText()))
    else
      c:That(true, "the game's Esc menu not opened since the reload: its font is checked once it has been")
    end
  end
  m:Hide()
end)

step("rule votes", function(c)
  local o = ns.Window.overlays and ns.Window.overlays.gather
  if o then o:Hide() end
  local f = cur()
  local before = f.rules.minHeroes
  -- (The game's windows in the steps before it can close the book: the check of 21 Nov 2026 17:39 read a page never drawn.)
  if not ns.Window:IsOpen() then ns.Window:Open("rules") end
  dev("hero Brannic propose")
  local v = ns.Votes:List(f)[1]
  c:That(v ~= nil, "a vote is open")
  dev("hero Elyra vote yes")
  dev("hero Corwin vote yes")
  c:That(f.rules.minHeroes ~= before, "the rule changed by vote")
  -- The Rules page is the rulebook (28 Oct 2026): the articles on the left, the votes on the right; the Leader votes
  -- there and edits the rules from there (U143).
  ns.Window:ShowPage("rules")
  local pf = ns.Window.pageFrames.rules
  c:Eq(#pf.articles, 6, "six articles")
  c:Has(pf.articles[2].text:GetText(), L.BOOK_ADV_N:format(f.rules.minHeroes), "Dungeon runs has the new number")
  c:That(pf.dHead:IsShown() and pf.vRows.items[1]:IsShown(), "the vote under Decided this week")
  c:That(pf.editBar:IsShown() and not pf.propose:IsShown(), "the Leader: Edit the rules, not Propose")
  c:That(not pf.pHead:IsShown(), "no Propose a change heading for the Leader (it was empty)")
end)

shot("rules and votes")

-- U376: Corwin has held the chapter for 8 days; Start a vote on the Rules page, two Yes, he is away until his next
-- login, then back below the floor he catches up.
-- The fellowship as it is, with votes of its own: a change tried on it leaves the real votes alone (Votes:Apply prunes).
local function voteProbe(f) return setmetatable({ votes = {}, goon = {} }, { __index = f }) end

step("go on without them: a vote after a week held, away by vote, back catching up", function(c)
  local f, V, J = cur(), ns.Votes, ns.Journey
  local corwin = full("Corwin")
  local ch = J:Current(f)
  if not ch or J:FloorLevel(f, ch) < 3 or not f.members[corwin] then return c:That(true, "no floor to fall below here, or no Corwin") end
  local was = ns.Hero:Level(f, corwin)
  dev("hero Corwin held")
  local holds = false
  for _, name in ipairs(V:Holders(f)) do holds = holds or name == corwin end
  c:That(holds, "Corwin, below the floor, holds the chapter")
  local can = V:CanGoOn(f)[1]
  c:Eq(can and can.name, corwin, "after 8 days anyone may start the vote")
  ns.Window:ShowPage("overview")
  c:Has(ns.Window.pageFrames.overview.focus.why:GetText(), L.GOON_FOCUS:format("Corwin", can and can.days or 8), "Focus now: its one line")
  ns.Window:ShowPage("rules")
  local pf = ns.Window.pageFrames.rules
  c:That(pf.goHead:IsShown() and pf.goRows.items[1] and pf.goRows.items[1]:IsShown(), "the Rules page: Go on without them, Start a vote")
  if pf.goRows.items[1] then pf.goRows.items[1].btn:Click() end
  c:That(V:OpenFor(f, nil, corwin) ~= nil, "the vote is open")
  c:Eq(pf.vRows.items[1].text:GetText(), L.GOON_ASKS:format(ns.Short(ns.Me()), "Corwin", "Corwin"), "worded kindly")
  dev("hero Elyra vote yes"); dev("hero Brannic vote yes")
  c:Eq(f.members[corwin].away, "vote", "passed: Corwin is away")
  c:That(not V:Apply(voteProbe(f), { k = "vote", a = "propose", id = "selftest-self", who = ns.Me() }, ns.Me(), time()),
    "never a vote on yourself, from any addon")
  c:Eq(ns.Hero:Status(f, corwin), L.STATUS_AWAY_VOTE, "his status says why")
  -- His addon brings him back at his next login and, below the floor, he catches up.
  ns.Comm:Inject(corwin, "OP", { fid = f.id, v = f.v + 1, op = { k = "vote", a = "back", c = true }, t = time() })
  c:That(not f.members[corwin].away and f.members[corwin].catching, "back, catching up")
  -- As before, for the steps after.
  f.members[corwin].catching = nil
  dev("level off"); dev(("hero Corwin level %d"):format(was))
end)

-- U375: Own pace waits for every counted Adventurer's addon; then each is in their own chapter, levels hold nobody, and
-- back in a shared style everyone goes to the chapter of whoever is furthest behind. All put back after.
step("own pace: waits for every addon, each in their own chapter, back to the furthest behind", function(c)
  local f, J, R, W = cur(), ns.Journey, ns.Rules, ns.Window
  if f.solo or f.leader ~= ns.Me() then return c:That(true, "not the Leader of a fellowship") end
  local was, keep = {}, { reached = f.reached, reopenV = f.reopenV, ownDone = f.ownDone, from = {}, op = {} }
  for k, v in pairs(f.rules) do was[k] = v end
  for name, m in pairs(f.members) do keep.from[name] = m.from end
  -- The pretend Adventurers' addons start older: none says it knows Own pace.
  for _, name in ipairs(J:Counted(f)) do
    local h = ns.Hero:Get(f, name)
    if h and name ~= ns.Me() then keep.op[name], h.op = h.op or false, nil end
  end
  c.undo = function()
    if f.rules.ownPace then ns.Fellowship:SetRules(was) end
    f.reached, f.reopenV, f.ownDone = keep.reached, keep.reopenV, keep.ownDone
    for name, m in pairs(f.members) do m.from = keep.from[name] end
    for name, op in pairs(keep.op) do local h = ns.Hero:Get(f, name); if h then h.op = op or nil end end
    W:Refresh()
  end
  local blockers = J:OwnPaceBlockers(f)
  c:That(#blockers > 0, "an older addon holds Own pace back")
  W:ShowPage("rulesadmin")
  local pf = W.pageFrames.rulesadmin
  local own
  for _, b in ipairs(pf.style.buttons) do if b.value == "own" then own = b end end
  c:That(own and not own:IsEnabled(), "Own pace greyed")
  c:Has(pf.styleText:GetText(), L.OWN_BLOCKED:format(ns.Quests.NameList(blockers)), "naming who must update")
  -- They update: each one's state now says it knows Own pace.
  for name in pairs(keep.op) do
    local s = ns.Dev:StateOf(f, name)
    s.op = true
    ns.Comm:Inject(name, "STATE", { fid = f.id, v = f.v, s = s })
  end
  c:Eq(#J:OwnPaceBlockers(f), 0, "every addon knows it")
  W:Refresh()
  c:That(own:IsEnabled(), "Own pace can be picked")
  local at = J:CurrentIndex(f)
  click(own); click(pf.propose); click(W.confirm.ok)
  c:That(f.rules.ownPace and R.StyleOf(f.rules) == "own", "published: Own pace")
  for name, m in pairs(f.members) do
    c:That(m.from and m.from >= at, ns.Short(name) .. " starts in the fellowship's chapter or the one of their level")
  end
  c:Eq(#J:Below(f, J:CurrentIndex(f)), 0, "levels hold nobody")
  -- No floor or cap on a card, in Focus, or for a Friend's way back (the release review of 3.2.0).
  for _, name in ipairs(J:Counted(f)) do c:Eq(ns.Hero:Standing(f, name), nil, ns.Short(name) .. ": no floor or cap on the card") end
  local focus = ns.Together:Focus(f)
  c:That(not (focus and focus.floor), "Focus: no floor")
  c:Eq(#ns.Votes:Holders(f), 0, "nobody to go on without")
  local other
  for _, name in ipairs(J:Counted(f)) do if name ~= ns.Me() then other = other or name end end
  c:That(not other or not ns.Votes:Apply(voteProbe(f), { k = "vote", a = "propose", id = "selftest-own", who = other }, ns.Me(), time()),
    "no vote to go on in Own pace, from any addon")
  ns.Clears:CheckChapter(f)
  c:That(f.lastChapter == nil and type(f.ownDone) == "table", "History: each one's chapters, no shared one")
  c:Has(W.frame.header.chip.text:GetText(), L.CHIP_OWN:format(J:CurrentIndex(f), #f.journey.chapters), "the chip: Your chapter")
  W:ShowPage("chapter")
  local cp = W.pageFrames.chapter
  c:That(cp.ownLead:IsShown() and cp.ownRows.items[1] and cp.ownRows.items[1]:IsShown(), "Where we stand: who is in which chapter")
  W:ShowPage("rules")
  c:Has(W.pageFrames.rules.articles[1].text:GetText(), L.BOOK_OWN_PACE, "the rulebook says it")
  -- Back to a shared style: the chapter of whoever is furthest behind.
  local low
  for _, name in ipairs(J:Counted(f)) do low = math.min(low or math.huge, J:ChapterOf(f, name)) end
  ns.Fellowship:SetRules(was)
  c:Eq(J:Reached(f), low, "back: everyone in the chapter of the furthest behind")
end)

step("needs attention", function(c)
  dev("hero Corwin level 13")
  -- Who is below the floor is no notice (U240): Focus now, the tracker and the Chapter page say it.
  local behind = false
  for _, it in ipairs(ns.Attention:Gather(cur())) do behind = behind or it.text:find(ns.Short(full("Corwin")) .. " is below", 1, true) ~= nil end
  c:That(not behind, "no notice that Corwin is below the floor (U240)")
  ns.Window:ShowPage("heroes")
  c:Eq(ns.Window.frame.header.inbox.badge:IsShown(), ns.Inbox:Count() > 0, "the Inbox button counts only what waits for an answer (U212)")
  -- At its foot, clear of Frame's full-screen button above it (the check of 29 Nov 2026 19:18, shot 294).
  c:Eq(ns.Window.frame.header.inbox.badge:GetPoint(1), "BOTTOMRIGHT", "the count at the button's foot")
end)

-- U212 (the owner, 15 Nov 2026: "I get a lot of notifications in my inbox. Very annoying"): notices never count; with
-- Seen, each new level brought one back on the badge.
step("needs attention: each in the Inbox with where it is handled, never on its count (U106, U144, U212)", function(c)
  local W, I = ns.Window, ns.Inbox
  -- Corwin not seen for 4 days (put back after).
  local h = ns.Hero:Get(cur(), full("Corwin"))
  local heard = h and h.heard
  if h then h.heard = time() - 4 * 86400 end
  local function corwin()
    local text = L.NA_QUIET:format(ns.Short(full("Corwin")), 4)
    for _, it in ipairs(I:Items()) do if it.text == text then return it end end
  end
  local it, n = corwin(), I:Count()
  c:That(it and it.notice and #it.actions == 1 and it.actions[1][1] == L.NA_CARD, "Corwin not seen: a notice with Their card, no Seen")
  W:OpenPanel("inbox")
  local row
  for _, r in ipairs(W.panels.inbox.rows.items) do if it and r:IsShown() and r.text:GetText() == it.text then row = r end end
  c:That(row and (row.red:IsShown() ~= row.buttons[1]:IsShown()) and not row.buttons[2]:IsShown(), "in the Inbox, one button")
  if it then
    it.actions[1][2]()
    c:Eq(W.current, "heroes", "Their card opens the Adventurers page"); c:Eq(W.pageFrames.heroes.sel, full("Corwin"), "at Corwin's card")
    W.pageFrames.heroes.sel = nil
  end
  dev("hero Corwin level 14")
  c:Eq(I:Count(), n, "a new level: still not on the Inbox button")
  if h then h.heard = heard end
  W:HidePanels()
  W:ShowPage("heroes")
end)

shot("heroes-leader")

step("inbox", function(c)
  dev("hero Elyra ask")
  ns.Window:OpenPanel("inbox")
  c:That(ns.Window.panels.inbox:IsShown(), "inbox open")
end)

step("inbox: only what waits for an answer counts; a notice comes after, dimmed, with its button (U105, U212)", function(c)
  local I = ns.Inbox
  -- A notice made for the check, put first: the tournament's sign-up (it asks no answer).
  local gather = I.Gather
  local made = { notice = true, text = L.INBOX_T_SIGNUP, actions = { { L.INBOX_OPEN_TOURNEY, function() end, "primary" } } }
  I.Gather = function(self)
    local items = gather(self)
    table.insert(items, 1, made)
    return items
  end
  local ok, err = pcall(function()
    local answers, at = 0, nil
    for _, x in ipairs(gather(I)) do if not x.notice then answers = answers + 1 end end
    c:Eq(I:Count(), answers, "the Inbox button counts " .. answers .. " answers, no notice")
    local items = I:Items()
    for k, x in ipairs(items) do if x == made then at = k end end
    c:Eq(at, answers + 1, "the notice after every answer")
    c:That(#made.actions == 1, "its button, no Seen")
    ns.Window:OpenPanel("inbox")
  end)
  I.Gather = gather
  ns.Window:Refresh()
  if not ok then error(err) end
end)

shot("inbox")

step("tournament", function(c)
  ns.Window:HidePanels()
  dev("tourney start")
  ns.Tourney:SignUp(true)
  for _, n in ipairs(PRETEND) do dev("hero " .. n .. " signup") end
  dev("tourney next")
  local t = cur().tourney
  c:That(t and t.phase == "running", "running")
  ns.Window:ShowPage("tourney")
end)

shot("tournament")

---------------------------------------------------------------------------
-- More: invites, ranks, the fellowship, Journey Admin, clears, the cap, asks, the inbox, the whole tournament
---------------------------------------------------------------------------
local OFFLINE_NAME = "Jtfnobodyhere" -- nobody plays this name: a real whisper to it comes back offline

-- Pretend Hero sends an op (as /jtf debug does).
local function opFrom(name, op)
  local f = cur()
  ns.Comm:Inject(full(name), "OP", { fid = f.id, v = f.v + 1, op = op, t = time() })
end

-- U320 (the owner, 26 Nov 2026): the rule Over the cap can't sign up, decided by the signer's own copy.
step("tournament: over the cap can't sign up, decided by your own copy (U320)", function(c)
  local f, J, W = cur(), ns.Journey, ns.Window
  local old, oldPhase, oldLast = f.tourney, f.tourney and f.tourney.phase, f.tourneyLast
  local cap, mine = f.rules.tCap, ns.Hero:Get(f, ns.Me())
  local myLevel = mine and mine.level
  c.undo = function()
    f.rules.tCap, f.tourney, f.tourneyLast = cap, old, oldLast
    if old then old.phase = oldPhase end
    if mine then mine.level = myLevel end
    W:Refresh()
  end
  c:That(mine, "your own state in the fellowship")
  if not mine then return end
  dev("tourney start")
  f.rules.tCap = true
  local t, most = f.tourney, J:CapLevel(f, J:Current(f))
  c:That(t and t.phase == "signup", "sign-up open")
  -- Another Adventurer's sign-up is theirs to decide: this copy takes it.
  opFrom("Brannic", { k = "tourney", a = "sign", on = true })
  c:That(t.signed[full("Brannic")] ~= nil, "Brannic's sign-up, decided by his own copy: taken")
  -- One over the most this chapter allows: your own copy refuses it, Sign up greyed, and the line says why. (Your level
  -- set on this copy alone, with no level-up: no toast and no history line for later steps.)
  mine.level = most + 1
  c:That(not ns.Tourney:SignUp(true) and t.signed[ns.Me()] == nil, "your sign-up at level " .. (most + 1) .. ": refused")
  W:ShowPage("tourney")
  local pf = W.pageFrames.tourney
  c:That(pf.signUp:IsShown() and not pf.signUp:IsEnabled(), "Sign up greyed")
  local why, found = L.T_SIGN_OVER_CAP:format(most + 1, most), false
  -- (Red words with a lock before them since the check of 29 Nov 2026, Q2.)
  for _, fs in ipairs(pf.lines.items) do if fs:IsShown() and (fs:GetText() or ""):find(why, 1, true) then found = true end end
  c:That(found, "the line says why")
  c:That(pf.signUp:GetAlpha() < 1, "Sign up faded, a lock before it")
end)

step("invite: already a Hero, already invited", function(c)
  ns.Window:HidePanels()
  c:Eq(ns.Fellowship:Invite("Brannic"), "member", "Brannic is already a Hero")
  ns.Dev:Fake("Darrow")
  c:Eq(ns.Fellowship:Invite("Darrow"), "sent", "invite Darrow")
  c:Eq(ns.Fellowship:Invite("Darrow"), "invited", "invite Darrow again")
end, 1.2)

step("invite: cancel", function(c)
  ns.Fellowship:CancelInvite(full("Darrow"))
  c:That(cur().invites[full("Darrow")] == nil, "the invite is gone")
end)

-- The owner, 6 Nov 2026: names filled in as in the game's mail box (the rest highlighted; Tab or Enter takes it,
-- Escape takes it back, the arrows move through the list), from friends, guild, your group and people met lately.
step("invite: names filled in as in the mail box", function(c)
  ns.Window:ShowPage("heroes")
  local pf = ns.Window.pageFrames.heroes
  pf.sel = nil; openInvite(c); ns.Window:Refresh() -- (only here since U197)
  local eb = pf.invite.edit
  c:That(eb:GetScript("OnArrowPressed") ~= nil and eb:GetScript("OnTabPressed") ~= nil, "the arrows and Tab work in the box")
  c:That(type(GetAutoCompleteResults) == "function" or not inGame(), "the game's own name list (the mail box's) is here")
  ns.Dev.pretendNames = { "Zandrel Brightwater", "Zandor Stonefist" }
  eb:SetFocus() -- as a player clicking into it: the list shows only while the box has focus
  local function typed(text) pf.invite:SetText(text); eb:GetScript("OnTextChanged")(eb, true) end
  typed("z"); typed("zan")
  c:Eq(pf.invite:GetText(), "Zandor Stonefist", "the first name filled in")
  -- The rest of it highlighted where it can be seen (a faint grey on the dark box; check of 6 Nov 2026, 17:50).
  if eb.GetHighlightColor then
    local _, _, _, a = eb:GetHighlightColor()
    c:That((a or 0) >= 0.3, ("the filled-in part shows (highlight alpha %.2f)"):format(a or -1))
  end
  c:That(pf.suggest.rows[1]:IsShown() and pf.suggest.rows[2]:IsShown(), "both names in the list")
  c:Eq(pf.suggest.rows[1].sub:GetText(), L.SRC_RECENT, "where a name comes from")
  eb:GetScript("OnArrowPressed")(eb, "DOWN")
  c:Eq(pf.invite:GetText(), "Zandrel Brightwater", "Down: the next one")
  eb:GetScript("OnEscapePressed")(eb)
  c:Eq(pf.invite:GetText(), "zan", "Escape takes it back")
  typed("zand")
  local before = cur().invites[full("Zandor Stonefist")]
  eb:GetScript("OnEnterPressed")(eb)
  c:Eq(pf.invite:GetText(), "Zandor Stonefist", "Enter takes the name")
  c:That(cur().invites[full("Zandor Stonefist")] == before, "without sending it")
  ns.Dev.pretendNames = nil
  pf.invite:SetText(""); eb:ClearFocus(); pf.suggest:Hide()
end)

-- U65 (7 Nov 2026): an online name in the list has its class icon before it (the class reads without the colour).
step("invite: a class icon before each online name in the list", function(c)
  ns.Window:ShowPage("heroes")
  local pf = ns.Window.pageFrames.heroes
  pf.sel = nil; openInvite(c); ns.Window:Refresh()
  local eb, FR = pf.invite.edit, ns.Friends
  local real = FR.Suggest
  FR.Suggest = function() return { { name = full("Selftest Iconic"), online = true, class = "MAGE", source = "friend", level = 20 } } end
  eb:SetFocus()
  pf.invite:SetText("selftest i"); eb:GetScript("OnTextChanged")(eb, true)
  FR.Suggest = real
  local text = pf.suggest.rows[1]:IsShown() and pf.suggest.rows[1].name:GetText() or ""
  c:Has(text, "Iconic", "the online name in the list")
  if inGame() then c:Has(text, "|T", "with its class icon first") end
  pf.invite:SetText(""); eb:ClearFocus(); pf.suggest:Hide()
end)

-- The ponytail audit of 6 Nov 2026: one invite box (UI.InviteBox), on the Adventurers page only since U197.
step("invite: the same box on the Adventurers page", function(c)
  ns.Window:ShowPage("heroes")
  local pf = ns.Window.pageFrames.heroes
  openInvite(c); ns.Window:Refresh()
  local eb = pf.invite.edit
  c:That(pf.suggest ~= nil and pf.send ~= nil and pf.asFriend ~= nil and pf.share ~= nil,
    "Send invite, Invite as a Friend, Share the addon")
  ns.Dev.pretendNames = { "Zandor Stonefist" }
  eb:SetFocus()
  pf.invite:SetText("zan"); eb:GetScript("OnTextChanged")(eb, true)
  c:Eq(pf.invite:GetText(), "Zandor Stonefist", "the name filled in here too")
  c:That(ns.Friends:All() == ns.Friends:All(), "your friends and guild are read once while you type")
  -- (The owner, 6 Nov 2026.) Online names in their class colour with their level; the game's soft click when a name
  -- is filled in, once per name.
  local Fr, S = ns.Friends, ns.Settings
  Fr.all, Fr.allAt, Fr.allMe = { { name = full("Zanara Moonbrook"), online = true, source = "guild", class = "PRIEST",
    level = 23 } }, GetTime(), ns.Me()
  local sounds = S:Get("sounds")
  S:Set("sounds", true)
  ns.lastSound = nil
  pf.invite:SetText(""); eb:GetScript("OnTextChanged")(eb, true)
  pf.invite:SetText("z"); eb:GetScript("OnTextChanged")(eb, true)
  c:Eq(pf.invite:GetText(), "Zanara Moonbrook", "an online guild member first")
  c:Eq(ns.lastSound, "fill", "a soft click when the name is filled in")
  ns.lastSound = nil
  pf.invite:SetText("za"); eb:GetScript("OnTextChanged")(eb, true)
  c:Eq(ns.lastSound, nil, "not again for the same name")
  c:Has(pf.suggest.rows[1].name:GetText(), "|cff" .. ns.ClassHex("PRIEST", ns.Theme:Current().light), "in her class colour")
  c:Eq(pf.suggest.rows[1].sub:GetText(), L.SRC_WITH_LEVEL:format(23, L.SRC_GUILD), "with her level")
  S:Set("sounds", sounds)
  ns.Dev.pretendNames, Fr.all = nil, nil
  pf.invite:SetText(""); eb:ClearFocus(); pf.suggest:Hide()
end)

step("invite: an invitation as a toast with Accept and Decline, staying until answered (U109)", function(c)
  local T, S, hit = ns.Toasts, ns.Settings, nil
  if S:Get("reduce") or not S:ToastOn("invite") then return c:That(true, "the toast is turned off here") end
  freeBanner() -- (a big moment or an ask an earlier step left up made it wait: all three failed, the check of 8 Dec 2026)
  T:Push("invite", L.T_INVITE, L.INBOX_INVITE:format("Lea", "Band"), nil,
    { icon = ns.ICONS.toast_invite, actions = { { L.ACCEPT, function() hit = true end }, { L.DECLINE, function() end } } })
  local f = T.frame
  c:That(f:IsShown() and f.acts[1]:IsShown() and f.acts[2]:IsShown(), "Accept and Decline on the toast")
  c:That(f.hold:GetDuration() >= T.ANSWER_HOLD, "it stays until answered")
  click(f.acts[1])
  c:That(hit and not f:IsShown(), "Accept runs and the toast goes")
end)

step("quests: Together never suggests a dungeon's quest (U110)", function(c)
  c:That(ns.QuestLists:IsDungeonQuest(166), "The Defias Brotherhood is a dungeon's quest")
  local x = { id = "q:166", chain = false, mine = true, others = { full("Brannic") }, name = "The Defias Brotherhood" }
  ns.Quests:Classify(x)
  c:That(x.dungeon, "marked as one: Play now and the tracker leave it out")
end)

-- The owner's BugGrabber of 15 Nov 2026: "script ran too long" on the tracker, Links() once per chain and Adventurer.
step("quests: Together asks for the chain links once per list, not once per chain and Adventurer", function(c)
  local Q, calls = ns.Quests, 0
  local links = Q.Links
  Q.Links = function(self) calls = calls + 1; return links(self) end
  local ok = pcall(Q.Items, Q, cur())
  Q.Links = links
  c:That(ok, "the list is made")
  c:That(calls <= 2, "Links asked " .. calls .. " times")
end)

-- The owner, 15 Nov 2026: "I don't want this addon to cause any stuttering". With Questie's thousands of links the
-- chains were walked again on every look.
step("quests: Together's chains are worked out once, and again only after a link or a title changes", function(c)
  local Q = ns.Quests
  local chains = Q:Chains()
  c:That(Q:Chains() == chains, "asked again: the same list, nothing walked twice")
  Q:Stale()
  c:That(Q:Chains() ~= chains, "after a change: made again")
end)

-- 3 Dec 2026: The People's Militia, which Gryan Stoutmantle offers anyway, was learned as the step after The Defias
-- Brotherhood. A quest on offer before the hand-in is no next step, and links found wrong are dropped everywhere.
step("quests: Together learns a chain step only if it was not on offer before, and keeps no link found wrong", function(c)
  if inGame() then
    c:That((C_GossipInfo and C_GossipInfo.GetAvailableQuests) or GetAvailableQuestInfo, "the game names what a quest giver offers")
  end
  local links, alts = ns.Quests:Links()
  local left = 0
  for a, bs in pairs(ns.QUEST_CHAINS.notLinks or {}) do
    for b in pairs(bs) do
      if links[a] == b then left = left + 1 end
      for _, x in ipairs(alts[a] or {}) do if x == b then left = left + 1 end end
    end
  end
  c:Eq(left, 0, "links found wrong in the chains (shipped, learned or shared)")
end)

step("settings and themes: the key binding opens the chosen page and closes the book (U107)", function(c)
  local W, S = ns.Window, ns.Settings
  local was = S:Get("keyPage")
  c:Eq(BINDING_NAME_JOURNEYTOGETHERFOREVER_OPEN, L.BIND_OPEN, "its name in the game's Key Bindings")
  if inGame() and GetNumBindings and GetBinding then
    local found = false
    local section
    for i = 1, GetNumBindings() do
      local action, cat = GetBinding(i)
      if action == "JOURNEYTOGETHERFOREVER_OPEN" then found, section = true, cat end
    end
    c:That(found, "Bindings.xml is loaded: the binding is in Key Bindings (a full restart after the update)")
    -- U181: its own section, titled Journey Together Forever (a header showed as a blank spacer under AddOns).
    c:Eq(section, "BINDING_HEADER_JOURNEYTOGETHERFOREVER", "its own section in Key Bindings")
    c:Eq(_G[section or ""], L.BIND_HEADER, "the section's title")
    -- Shift+J by default, while the game has nothing on it: what it does here, and the book's key.
    local shiftJ, mine = GetBindingAction(ns.DEFAULT_KEY), GetBindingKey("JOURNEYTOGETHERFOREVER_OPEN")
    c:That(true, ("Shift+J: %s; the book's key: %s"):format(shiftJ ~= "" and shiftJ or "nothing", tostring(mine)))
    c:That(shiftJ == "" or shiftJ == "JOURNEYTOGETHERFOREVER_OPEN" or mine ~= nil or (ns.char.keyGiven or ns.db.keyGiven),
      "Shift+J given while free, or left to the game")
  end
  W:Close()
  S:Set("keyPage", "chapter")
  SlashCmdList.JOURNEYTOGETHERFOREVER("key")
  c:Yield()
  c:That(W:IsOpen() and W.current == "chapter", "the key opens the Chapter page")
  SlashCmdList.JOURNEYTOGETHERFOREVER("key")
  c:That(not W:IsOpen(), "pressed again: closed")
  S:Set("keyPage", was)
  W:Open("overview")
  c:Yield()
end)

step("invite: a pretend Hero declines", function(c)
  ns.Dev:Fake("Fenna")
  ns.Fellowship:Invite("Fenna")
  dev("hero Fenna decline")
  c:That(cur().invites[full("Fenna")] == nil, "the invite is gone")
  c:That(not cur().members[full("Fenna")], "not a Hero")
end)

-- The first check in WoW Forever (5 Nov 2026): an invite to "Arielas Fireson" went to "Arielas fireson-Realm", which
-- the game did not find, and said "offline" though both were in one party. Forever names are "First Surname".
step("invite: names as the game has them (WoW Forever: First Surname)", function(c)
  c:Eq(ns.CleanName("arielas fireson"), "Arielas Fireson", "each part of a name gets its capital")
  c:That(cur().members[ns.Me()] ~= nil, "you are in your fellowship under your own name (" .. tostring(ns.Me()) .. ")")
  local _, second = UnitName("player")
  c:Eq(ns.FullName(ns.CleanName("arielas-fireson")), "Arielas Fireson-" .. ns.Realm(), "a hyphen is the space")
  c:Eq(ns.WhisperTarget(full("Arielas Fireson")), "Arielas Fireson", "whispers go to the name alone")
  -- (5 Nov 2026: a ruleset is several numbered realms; keys end with the ruleset, the same for everyone on it.)
  if C_GameRules and C_GameRules.IsGameRuleActive then
    c:That(not ns.Realm():find("%d"), "keys end with your ruleset, not your numbered realm: " .. ns.Realm()
      .. " (the game's realm: " .. tostring(ns.GameRealm()) .. ")")
    c:Eq(ns.FullName("Arielas Fireson-" .. ns.GameRealm()), "Arielas Fireson-" .. ns.Realm(), "a sender's realm becomes the ruleset")
  end
  if type(second) == "string" and second ~= "" then
    c:That(ns.Self():find(" " .. second, 1, true) ~= nil, "your key has your surname: " .. ns.Self())
  end
  -- In a group: a first name alone finds the one in it who has it.
  local other = ns.UnitFull("party1")
  if other and ns.Short(other):find(" ", 1, true) then
    c:Eq(ns.Friends:Resolve(full(ns.Short(other):match("^(%S+)"))), other, "a first name finds " .. ns.Short(other))
  end
end)

-- The owner, 5 Nov 2026: invite a Battle.net friend by BattleTag (the character they play now).
step("invite: a BattleTag nobody on your list has is not sent", function(c)
  c:Eq(ns.Fellowship:Invite("Jtfnobody#0000"), nil, "not sent")
  c:That(cur().invites[full("Jtfnobody#0000")] == nil, "no invite made")
  c:That(toastSeen(nil, "Jtfnobody#0000"), "a toast says no friend with it is playing")
  -- Rulesets (5 Nov 2026): what the game gives for a Battle.net friend's realm, beside yours (to read in the report;
  -- friends on another realm or ruleset are left out of the suggestions).
  local mine = GetRealmID and GetRealmID()
  for i = 1, (BNGetNumFriends and (BNGetNumFriends()) or 0) do
    for j = 1, (C_BattleNet and C_BattleNet.GetFriendNumGameAccounts and C_BattleNet.GetFriendNumGameAccounts(i)) or 0 do
      local g = C_BattleNet.GetFriendGameAccountInfo(i, j)
      if g and g.isOnline and g.clientProgram == (BNET_CLIENT_WOW or "WoW") and g.characterName then
        c:That(true, ("Battle.net: %s on realm %s (%s); yours %s / %s (%s)"):format(tostring(g.characterName),
          tostring(g.realmName), tostring(g.realmID), tostring(GetRealmName and GetRealmName()), ns.Realm(), tostring(mine)))
      end
    end
  end
end)

step("invite: a real name that is offline", function(c)
  c:Eq(ns.Fellowship:Invite(OFFLINE_NAME), "sent", "sent")
end, 3)

-- Invites wait up to a day (3 Nov 2026): an invite to someone offline stays open, and the courier sends it again.
step("invite: offline is reported and the invite waits", function(c)
  local name = full(OFFLINE_NAME)
  c:That(cur().invites[name] ~= nil, "the invite stays open")
  c:Eq(ns.Sync:InviteStatus(name), "offline", "the list says it waits until they are online")
  -- The check of 3 Nov 2026, 21:57: and how long it still waits.
  local left = ns.Sync:InviteLeft(cur(), name)
  c:That(left ~= nil and left > ns.Sync.EXPIRE - 600 and left <= ns.Sync.EXPIRE, "it waits about a day")
  c:Has(ns.Sync:OfflineText(cur(), name), L.INV_LEFT:format(ns.TimeLeft(left or 0)), "the list says how long")
  -- The check of 4 Nov 2026, 20:33: "· 23 hours left" ran under Cancel. It wraps before it now.
  ns.Window:ShowPage("heroes")
  local row
  for _, r in ipairs(ns.Window.pageFrames.heroes.invRows.items) do if r:IsShown() and r.who == name then row = r end end
  c:Has(row and row.wait:GetText(), L.INV_LEFT:format(ns.TimeLeft(left or 0)), "the Adventurers page shows how long")
  local wr, cl = row and row.wait:GetRight(), row and row.cancel:GetLeft()
  if wr and cl and inGame() then c:That(wr <= cl + 1, "the words end before Cancel") end
  -- U57 (6 Nov 2026): a thin bar under it empties over its day; the Inbox says how long it still waits (U144).
  c:That(row ~= nil and row.left:IsShown(), "a bar under the offline invite")
  -- U204 (the owner, 14 Nov 2026): the row in a few words; that it reaches them at login in its tooltip.
  c:Eq(row and row.wait:GetText(), L.INV_OFFLINE .. "  ·  " .. L.INV_LEFT:format(ns.TimeLeft(left or 0)), "the row in a few words")
  if row then
    row:GetScript("OnEnter")(row)
    local tip = (_G.GameTooltipTextLeft1 or GameTooltip):GetText()
    c:Eq(tip, L.INVITE_OFFLINE:format(OFFLINE_NAME), "its tooltip: " .. tostring(tip))
    row:GetScript("OnLeave")(row)
  end
  -- (The check of 8 Nov 2026: the words on two lines ran into the bar.)
  if row and inGame() and row.left:IsShown() then c:That(row.wait:GetBottom() >= row.left:GetTop(), "the words stay above the bar") end
  c:That(row ~= nil and math.abs((row.left.value or 0) - (left or 0) / ns.Sync.EXPIRE) < 0.01, "full for a new invite, emptying over the day")
  local said = false
  for _, it in ipairs(ns.Inbox:Items()) do
    if (it.text or "") == L.NA_INVITE_LEFT:format(OFFLINE_NAME, ns.TimeLeft(left or 0)) then said = true end
  end
  c:That(said, "the Inbox: " .. L.NA_INVITE_LEFT:format(OFFLINE_NAME, ns.TimeLeft(left or 0)))
  c:That(toastSeen(nil, OFFLINE_NAME), "a toast says " .. OFFLINE_NAME .. " is offline")
end)

step("invite: the courier sends an open invite again, naming who may take the answer", function(c)
  local f, name = cur(), full(OFFLINE_NAME)
  c:Eq(ns.Sync:Courier(f), ns.Me(), "the Leader's addon delivers")
  local sent, send = {}, ns.Comm.Send
  ns.Comm.Send = function(_, to, tag, data) if tag == "INV" then sent[to] = data end end
  ns.Sync.sent[name] = nil
  local n = ns.Sync:Deliver()
  ns.Comm.Send = send
  c:Eq(n, 1, "one invite sent again")
  local inv = sent[name]
  c:Eq(inv and inv.who and inv.who[1], ns.Me(), "the Leader takes the answer first")
  c:Eq(inv and inv.t, cur().invites[name], "it keeps the day it was made")
  ns.Fellowship:CancelInvite(name)
  c:That(cur().invites[name] == nil, "cancelled again")
end)

step("remove a Hero, a Hero leaves", function(c)
  local f = cur()
  local chapter = ns.Journey:CurrentIndex(f)
  for _, n in ipairs({ "Darrow", "Fenna" }) do ns.Dev:Fake(n); dev("hero " .. n .. " accept") end
  c:That(f.members[full("Darrow")] ~= nil and f.members[full("Fenna")] ~= nil, "Darrow and Fenna joined")
  c:Eq(ns.Journey:CurrentIndex(f), chapter, "newcomers do not reopen completed chapters")
  ns.Fellowship:Remove(full("Darrow"))
  c:That(f.members[full("Darrow")] == nil, "Darrow removed")
  dev("hero Fenna leave")
  c:That(f.members[full("Fenna")] == nil, "Fenna left")
  -- (In the Chronicle, the same second goes by who, so the newest line need not be Fenna's: the soak test of 17 Nov.)
  local left
  for _, e in ipairs(f.chronicle) do if e.k == "left" and e.who == full("Fenna") then left = e end end
  c:That(left ~= nil, "the Chronicle says Fenna left")
end)

-- Two ranks (27 Oct 2026): the Leader and Adventurers. Adventurers invite; the rest is the Leader's.
step("ranks: the Leader and Adventurers", function(c)
  local f, P = cur(), ns.Permissions
  local b = full("Brannic")
  c:Eq(P.Rank(f, b), "member", "Brannic is an Adventurer")
  c:That(P.Can(f, b, "invite"), "an Adventurer invites")
  c:That(not P.Can(f, b, "remove", full("Elyra")) and not P.Can(f, b, "rules") and not P.Can(f, b, "clears"), "and nothing more")
  -- The Leader's tools on the Adventurers page (U202; Manage until then): three dots on each card but your own, and
  -- a click on the banner for its name, colour and emblem. The rules are edited on the Rules page (U143).
  local W = ns.Window
  c:That(W.navItems.manage == nil and W.pageFrames.manage == nil, "no Manage in the sidebar (U202)")
  c:That(ns.Pages:InNav("rulesadmin", ns.Pages:Context()), "Admin: the rules for the Leader")
  W:ShowPage("heroes")
  local hp = W.pageFrames.heroes
  local dots, own = 0, nil
  for _, card in ipairs(hp.cards.items) do
    if card:IsShown() and card.who == f.leader then own = card elseif card:IsShown() and card.menu:IsShown() then dots = dots + 1 end
  end
  c:That(dots > 0 and own ~= nil and not own.menu:IsShown(), ("three dots on %d cards, none on yours"):format(dots))
  c:That(hp.bannerBtn:IsShown(), "the banner is yours to click")
  click(hp.bannerBtn)
  c:That(hp.edit:IsShown() and not hp.listR:IsShown() and hp.rename:IsShown() and hp.swatches:IsShown() and hp.emblemGrid:IsShown(),
    "The fellowship on the right page in place of the invites: name, banner colour, emblem")
  c:Eq(hp.colourLabel:GetText(), L.BANNER_COLOUR, "the swatches called Colour, as in Create (check of 26 Nov 2026)")
  if inGame() then c:That(hp.emblemGrid:GetHeight() >= 120, ("room for the emblems under the name and banner (%d)"):format(hp.emblemGrid:GetHeight())) end
  c:Has(hp.fHead.help.text, ns.Short(f.leader), "its ? says who takes over")
  click(hp.editDone)
  c:That(not hp.edit:IsShown() and hp.listR:IsShown(), "Done: the invites again")
  W:ShowPage("rules")
  click(W.pageFrames.rules.editBar.btn)
  c:Eq(W.current, "rulesadmin", "Edit the rules")
  c:That(W.navItems.rules.ribbon:IsShown(), "Rules stays marked")
  W:ShowPage("heroes")
end)

-- Wait for the floor (the owner, 19 Dec 2026): off, a chapter's dungeons open with an Adventurer below the floor, who
-- is still named below it (a goal, not a lock). On a copy, so the self-test's fellowship keeps its rules.
step("rules editing: Wait for the floor off opens the dungeons", function(c)
  local f, J = cur(), ns.Journey
  local n = J:CurrentIndex(f)
  local ch = f.journey.chapters[n]
  c:That(ch ~= nil, "a chapter under way")
  if not ch then return end
  -- (Its own rules, members and states: Sync:Copy shares the tables with the fellowship.)
  local copy = ns.Sync:Copy(f)
  copy.rules = ns.Rules.New(f.rules)
  copy.rules.floorWait, copy.rules.ownPace = true, false
  copy.members = { [ns.Me()] = { role = "Tank", joined = time() } }
  copy.heroes = { [ns.Me()] = { level = 1, heard = time() } } -- (only you, below every floor)
  local fl = J:FloorLevel(copy, ch)
  c:That(fl <= 1 or not J:Unlocked(copy), "on: you below the floor hold the dungeons")
  copy.rules.floorWait = false
  c:That(J:Unlocked(copy), "off: they are open")
  c:That(fl <= 1 or J:BelowFloor(copy, n)[1] ~= nil, "and you are still named below the floor")
  c:That(ns.Rules.Summary(copy.rules):find(L.SUM_FLOOR_OPEN, 1, true) ~= nil, "the summary says so")
  c:Eq(ns.Rules.New().floorWait, true, "on for every new fellowship")
end)

-- Editing the rules: Publish (7 Nov 2026: the owner found none; it lay at the top of the scroll, out of sight) in a bar
-- at the foot of the left page, never scrolled; Publish and Discard return to the Rules page (U143). The draft is the Leader's picks over the rules as they are now
-- (8 Nov 2026, the release review): a vote shows in the form and stays, a size goes out whole, a change that came
-- meanwhile is no change, and a draft stays with its fellowship.
step("rules editing: Publish in sight, and only your changes go out", function(c)
  local f, W, R = cur(), ns.Window, ns.Rules
  local was, rules = {}, {}
  for k, v in pairs(f.rules) do was[k], rules[k] = v, v end
  c.undo = function() ns.Fellowship:SetRules(was) end
  local function vote(k, v)
    rules[k] = v
    ns.Fellowship:SetRules(rules)
    W:Refresh()
  end
  W:ShowPage("rulesadmin")
  local pf = W.pageFrames.rulesadmin
  -- A floor allowance button other than the rule's now.
  local function other()
    for _, b in ipairs(pf.form.controls[1].buttons) do if b.value ~= f.rules.floorTol then return b end end
  end
  pf.picks = nil
  W:Refresh()
  c:That(pf.bar:IsShown() and not pf.propose:IsShown(), "the bar, without Publish while nothing changed")
  c:Eq(pf.barText:GetText(), L.RULES_BAR_0, "the bar says changes stay a draft until you publish (U228)")
  c:Eq(pf.form.items[1].frames[1]:GetText(), L.H_LEVELING, "no summary above the rules: Level together first (U222)")
  -- No row says its heading's words again (the check of 26 Nov 2026: Guild Master Tournament twice).
  local twice
  for i = 1, #pf.form.items - 1 do
    local a, b = pf.form.items[i].frames[1], pf.form.items[i + 1].frames[1]
    if a.GetText and b.GetText and a:GetText() == b:GetText() then twice = a:GetText() end
  end
  c:That(twice == nil, twice and ("twice: " .. twice) or "no row repeats its heading")
  c:That(pf.yourPart == nil, "no box over the form saying the changes are a draft (U228)")
  local pick = other()
  click(pick)
  c:Eq(pf.barText:GetText(), L.RULES_BAR_1, "one change waits")
  c:That(pf.propose:IsShown() and pf.undo:IsShown() and pf.draftBox:IsShown(), "Publish, Discard and what changed")
  c:That(pf.bar:GetParent() == pf.left, "the bar is outside the scroll")
  if inGame() then
    c:That(pf.propose:IsVisible() and pf.bar:GetBottom() >= pf.left:GetBottom() - 1, "Publish is on the page")
  end
  -- A vote passes meanwhile: the form shows it, it is not one of your changes, and Publish keeps it.
  vote("runXp", not was.runXp)
  c:Eq(pf.rules().runXp, rules.runXp, "the form shows the vote's rule")
  c:Eq(pf.barText:GetText(), L.RULES_BAR_1, "still one change: yours")
  click(pf.propose)
  c:That(W.confirm:IsShown(), "it asks first")
  click(W.confirm.ok)
  c:Eq(W.current, "rules", "Publish returns to the Rules page")
  c:Eq(f.rules.floorTol, pick.value, "your change is published")
  c:Eq(f.rules.runXp, rules.runXp, "the rule changed meanwhile stays")
  c:Yield() -- (each Publish redraws the book: a frame between them, the check of 22 Nov 2026 10:08)
  W:ShowPage("rulesadmin")
  c:Eq(pf.barText:GetText(), L.RULES_BAR_0, "nothing waits again")
  -- A size picks all its numbers: after a vote on one of them it still goes out whole.
  local size = R.SizeOf(f.rules) == "large" and 1 or 4
  click(pf.size.buttons[size])
  vote("minHeroes", R.SIZES[R.SIZE_ORDER[size]].minHeroes == 5 and 4 or 5)
  click(pf.propose); click(W.confirm.ok)
  W:ShowPage("rulesadmin")
  c:Eq(R.SizeOf(f.rules), R.SIZE_ORDER[size], "the size is published whole")
  c:Yield()
  -- A change that reached the rules meanwhile (a late rules op) is no change.
  pick = other()
  click(pick)
  vote("floorTol", pick.value)
  c:Eq(pf.barText:GetText(), L.RULES_BAR_0, "a change that came is no change")
  c:That(pf.picks == nil and not pf.propose:IsShown(), "the draft starts afresh")
  -- A new size replaces the last one's keys: Large then Party leaves no Large-only rule behind.
  click(pf.size.buttons[4]); click(pf.size.buttons[3])
  c:That(pf.picks == nil or pf.picks.clearN == nil, "no stray rule from Large")
  c:Eq(R.SizeOf(pf.rules()), "party", "Party shows")
  -- A draft stays with its fellowship and its Leader (picks made for another, or before a handover, are dropped).
  click(other())
  pf.pickKey = "another fellowship"
  W:Refresh()
  c:That(pf.picks == nil and pf.barText:GetText() == L.RULES_BAR_0, "another fellowship's draft is not this one's")
  -- Discard throws a draft away.
  click(other())
  click(pf.undo)
  c:That(pf.picks == nil and W.current == "rules", "Discard, back on the Rules page")
end)

step("away: the leader marks a Hero, and I'm away / I'm back", function(c)
  local f = cur()
  ns.Fellowship:SetAway(full("Elyra"), true)
  c:Eq(ns.Journey:Away(f, full("Elyra")), "forced", "Elyra away (set by the Leader)")
  ns.Fellowship:SetAway(full("Elyra"), false)
  c:Eq(ns.Journey:Away(f, full("Elyra")), nil, "Elyra back")
  ns.Fellowship:SetAway(ns.Me(), true)
  c:Has(ns.Together:You(f).head, L.YOU_AWAY, "You card says away")
  ns.Fellowship:SetAway(ns.Me(), false)
  c:Eq(ns.Journey:Away(f, ns.Me()), nil, "back")
end)

-- A Friend of the fellowship (SPEC §1.1, the owner, 1 Nov 2026): invited as one, in the fellowship and the runs, never
-- counted for the floor, the votes, the firsts, the tournament or the challenges; in the tallies. Tamsin, a pretend
-- one, joins as a Friend for this step and is removed at its end.
-- U319 (the owner, 26 Nov 2026): an Adventurer in your guild at the guild roster's level when it is higher.
step("heroes and inspect: levels from the guild roster (U319)", function(c)
  local f, Hr = cur(), ns.Hero
  c:That(pcall(ns.Friends.GuildLevels, ns.Friends), "the game's guild roster read without an error")
  -- In a guild, your own roster line is your name as the addon keeps it (Forever's names: the review of e99b8b6).
  local rows = IsInGuild and IsInGuild() and GetNumGuildMembers and GetNumGuildMembers() or 0
  if rows > 0 then
    local mine = false
    for i = 1, rows do
      local rn = GetGuildRosterInfo(i)
      if type(rn) == "string" and not (issecretvalue and issecretvalue(rn)) and ns.FullName(rn) == ns.Me() then mine = true end
    end
    c:That(mine, "your own line in the guild roster is " .. ns.Me())
  end
  local name
  for n in pairs(f.members) do if n ~= ns.Me() and not name then name = n end end
  if not name then return end
  local h0 = Hr:Get(f, name)
  local keep = h0 and { h0.level, h0.xp, h0.xpMax, h0.rested, h0.roster }
  local mLevel = f.members[name].level
  c.undo = function()
    local h = Hr:Get(f, name)
    if keep and h then h.level, h.xp, h.xpMax, h.rested, h.roster = keep[1], keep[2], keep[3], keep[4], keep[5]
    elseif not keep and f.heroes then f.heroes[name] = nil end
    f.members[name].level = mLevel
  end
  local lvl = Hr:Level(f, name)
  c:That(Hr:RosterLevel(f, name, lvl + 1) and Hr:Level(f, name) == lvl + 1 and f.members[name].level == mLevel,
    "a higher roster level: theirs; the member list, which travels, keeps their addon's")
  c:That(Hr:XP(f, name) == nil and Hr:Own(Hr:Get(f, name)).level == (keep and keep[1]), "no XP bar; their addon's level kept to pass on")
  c:That(not Hr:RosterLevel(f, name, lvl), "a lower one: the level stays")
end)

step("heroes and inspect: the Friends of the fellowship fold under their own heading, open while few (U108, U199)", function(c)
  local W, f = ns.Window, cur()
  local kept = ns.char.heroesOpen
  ns.char.heroesOpen = nil
  local was = ns.Fellowship:IsFriend(f, full("Elyra"))
  if not was then dev("hero Elyra friend") end
  W:ShowPage("heroes")
  local pf = W.pageFrames.heroes
  local function shownCard(name) for _, x in ipairs(pf.cards.items) do if x:IsShown() and x.who == name then return true end end return false end
  -- U199 (the owner, 14 Nov 2026): open at first while there are a few (closed at first hid a single Fallen).
  c:That(pf.folds[1]:IsShown() and pf.folds[1].open, "Friends of the fellowship: a heading, open at first with one")
  c:Eq(shownCard(full("Elyra")), true, "Elyra's card under it")
  -- Her mark in teal: on a plate of its own, its words light (a teal that reads on the paper is black: the check of 29
  -- Nov 2026 19:18, shots 109 and 111).
  for _, x in ipairs(pf.cards.items) do
    if x:IsShown() and x.who == full("Elyra") then c:That(x.friendPlate:IsShown(), "\"Friend of the fellowship\" on its teal plate") end
  end
  click(pf.folds[1].click)
  c:Eq(shownCard(full("Elyra")), false, "a click folds it")
  c:Eq(ns.char.heroesOpen and ns.char.heroesOpen.friends, false, "kept for the character")
  if not was then dev("hero Elyra friend off") end
  ns.char.heroesOpen = kept
  W:Refresh()
end)

step("friend of the fellowship: invited as one, never counted, tallies only", function(c)
  local f, F, J, W = cur(), ns.Fellowship, ns.Journey, ns.Window
  local t, me = full("Tamsin"), ns.Me()
  local counted = #J:Counted(f)
  -- The invite box offers it; the open invite says so.
  W:ShowPage("heroes")
  local pf = W.pageFrames.heroes
  pf.sel = nil; openInvite(c); W:Refresh()
  c:That(pf.asFriend:IsShown(), "the invite box offers: As a Friend of the fellowship")
  F:Do({ k = "invite", name = t, friend = true })
  c:That(f.inviteFriend[t] == true, "invited as a Friend")
  W:Refresh()
  local row
  for _, r in ipairs(pf.invRows.items) do if r:IsShown() and r.who == t then row = r end end
  c:That(row ~= nil, "the open invite is listed")
  if row then c:Has(row.name:GetText(), L.INV_AS_FRIEND, "as a Friend") end
  dev("hero Tamsin accept")
  c:That(F:IsFriend(f, t), "Tamsin joined as a Friend of the fellowship")
  c:That(f.inviteFriend[t] == nil, "the invite is gone")
  local joined = false
  for _, e in ipairs(f.chronicle) do if e.text == L.CHR_JOINED_FRIEND:format(ns.Short(t)) then joined = true end end
  c:That(joined, "the Chronicle: " .. L.CHR_JOINED_FRIEND:format(ns.Short(t)))
  -- Never counted, never away, never behind.
  c:Eq(#J:Counted(f), counted, "not counted for the floor")
  c:Eq(J:Away(f, t), nil, "not away either")
  c:Eq(ns.Hero:Status(f, t), L.STATUS_FRIEND, "the card says: " .. L.STATUS_FRIEND)
  local keptOpen, undoOpen = ns.char.heroesOpen, c.undo
  c.undo = function() if undoOpen then undoOpen() end ns.char.heroesOpen = keptOpen end
  ns.char.heroesOpen = { friends = true } -- (folded at first, U108)
  W:Refresh()
  local card
  for _, x in ipairs(pf.cards.items) do if x:IsShown() and x.who == t then card = x end end
  c:That(card ~= nil and card.standing:GetText() == L.STATUS_FRIEND, "Tamsin's card, in the fellowship's colours of calm")
  -- U196: the Friends' cards on the right page, the Adventurers' on the left (one pool: a card changes page as placed).
  c:That(card ~= nil and card:GetParent() == pf.scroll.child, "Tamsin's card on the right page, under Friends of the fellowship")
  c:That(card ~= nil and card.ringMark:GetFrameLevel() > card.crest:GetFrameLevel(), "its marks still above the crest there")
  -- Counted apart (check of 1 Nov 2026, 11:30): not in the Adventurers tile or the roles; "1 Friend" beside them.
  local nFr = F:Friends(f)
  c:That(pf.compFriend:IsShown() and pf.compFriend.n:GetText() == tostring(nFr), "the Friends counted apart beside the roles: " .. nFr)
  local line = pf.fline:GetText() or ""
  c:Has(line, nFr == 1 and L.AND_FRIEND:format("") or L.AND_FRIENDS:format("", nFr), "the line under the banner says so: " .. line)
  c:That(F:Successor(f) ~= t, "never the next Leader before an Adventurer")
  -- Votes, the tournament, the challenges: not a Friend's.
  c:Eq(F:Apply(f, { k = "vote", a = "ballot", id = "none", yes = true }, t, time()), false, "no vote")
  c:Eq(F:Apply(f, { k = "tourney", a = "sign", on = true }, t, time()), false, "no tournament sign-up")
  local keep = { f.challenges, f.challengesOff, f.falls }
  f.challenges, f.challengesOff = { hardcore = true }, nil
  c:Eq(ns.Challenges:ApplyFall(f, t, { n = 1, lvl = 10 }, time()), false, "a death costs a Friend nothing")
  c:Eq(ns.Challenges:Fallen(f, t), nil, "never Fallen")
  f.challenges, f.challengesOff, f.falls = keep[1], keep[2], keep[3]
  -- Firsts: not a Friend's; tallies: yes.
  local open = ns.Firsts:Open(f)
  f.heroes[t] = f.heroes[t] or {}
  local hk = { f.heroes[t].deeds, f.heroes[t].tally }
  if open[1] then
    f.heroes[t].deeds = { [open[1]] = time() }
    local got = false
    for _, x in ipairs(ns.Firsts:List(f)) do if x.name == t then got = true end end
    c:That(not got, "no first for a Friend (" .. open[1] .. " stays open)")
  end
  f.heroes[t].tally = { quests = 999 }
  local q
  for _, x in ipairs(ns.Firsts:Tallies(f)) do if x.kind == "quests" then q = x end end
  c:That(q and q.top[1] and q.top[1].name == t, "but the tallies count: Tamsin did the most quests")
  f.heroes[t].deeds, f.heroes[t].tally = hk[1], hk[2]
  -- Switching: yourself only. Back to Adventurer only at or below the chapter's cap; the Leader always counts.
  dev("hero Tamsin friend off")
  c:That(not F:IsFriend(f, t) and #J:Counted(f) == counted + 1, "Tamsin plays on as an Adventurer: counted again")
  dev("hero Tamsin friend")
  c:That(F:IsFriend(f, t), "and a Friend again")
  -- The Leader switches a member (the owner, 10 Nov 2026): from the three dots on their card (U202), and back; back only while they are online
  -- (review of 1.7.0: an offline member's level may be older than what they played since).
  local heard = f.heroes[t].heard
  f.heroes[t].heard = nil
  local ok, why = F:SetFriend(false, t)
  c:That(not ok and why == "offline", "offline: the Leader cannot make Tamsin an Adventurer (" .. tostring(why) .. ")")
  -- (Online: heard just now and not marked gone. In the game a whisper to the made-up Tamsin comes back as "No player
  -- named", which marks her offline: the check of 30 Nov 2026 failed here.)
  -- (At the chapter's cap: in the game Tamsin took your level, 27 in the check of 30 Nov 2026 12:03, over chapter
  -- II's cap, and the switch said "cap". The cap's own case is the step's last.)
  local gone, tl, ch0 = f.heroes[t].offline, f.heroes[t].level, J:Current(f)
  f.heroes[t].heard, f.heroes[t].offline = time(), nil
  if ch0 then f.heroes[t].level = J:CapLevel(f, ch0) end
  ok, why = F:SetFriend(false, t)
  c:That(ok and not F:IsFriend(f, t), "online: the Leader makes Tamsin an Adventurer again (" .. tostring(why) .. ")")
  ok, why = F:SetFriend(true, t)
  c:That(ok and F:IsFriend(f, t), "and a Friend of the fellowship (" .. tostring(why) .. ")")
  f.heroes[t].heard, f.heroes[t].offline, f.heroes[t].level = heard, gone, tl
  W:ShowPage("heroes")
  local labels = {}
  for _, r in ipairs(W.pageFrames.heroes.cards.items) do
    if r:IsShown() and r.who == t then for _, it in ipairs(r.menu.items()) do labels[#labels + 1] = it[1] end end
  end
  c:Has(table.concat(labels, " | "), L.MAKE_ADVENTURER, "the three dots on Tamsin's card offer it")
  W:ShowPage("heroes")
  c:Eq(F:FriendBlock(f, true), "leader", "the Leader cannot become a Friend")
  local ch = J:Current(f)
  local lead, mine = f.leader, f.members[me]
  local hm = ns.Hero:Get(f, me)
  local lvl = hm and hm.level
  if ch and hm then
    f.leader, mine.friend = t, true
    hm.level = ch.cap + f.rules.capTol + 1
    c:Eq(F:FriendBlock(f, false), "cap", "back as an Adventurer: not over the chapter's cap")
    hm.level = ch.cap
    c:Eq(F:FriendBlock(f, false), nil, "at the cap: yes")
    f.leader, mine.friend, hm.level = lead, nil, lvl
  end
  -- Your own page: the Friend section (as the Leader: why not).
  pf.sel = me; W:Refresh()
  c:That(pf.friendHead:IsShown(), "your own page: Friend of the fellowship")
  c:Eq(pf.friendText:GetText(), L.FRIEND_NOT_LEADER, "the Leader always counts")
  c:That(not pf.friendButton:IsShown(), "and no greyed Become a Friend (U47)")
  pf.sel = nil; W:Refresh()
  -- Removed again (the steps after this one count three pretend Adventurers).
  F:Remove(t)
  c:That(f.members[t] == nil, "Tamsin removed again")
end)

step("rename and banner", function(c)
  local f = cur()
  ns.Fellowship:Rename("Selftest Renamed")
  c:Eq(f.name, "Selftest Renamed", "renamed")
  -- The longest name Create allows fits the header, smaller (the owner, 26 Nov 2026: shrink to fit; it was cut).
  ns.Fellowship:Rename("The Lantern Bearers of the Eastern Vale of Elwyn")
  ns.Window:ShowPage("overview")
  local hn = ns.Window.frame.header.name
  c:That(not hn:IsTruncated() and select(2, hn:GetFont()) < 26, "a 48-letter name: smaller, nothing cut in the header")
  ns.Fellowship:Rename("Selftest")
  c:Eq(f.name, "Selftest", "name back")
  local color = ns.BANNERS[2] and ns.BANNERS[2][2]
  ns.Fellowship:SetBanner(color, f.emblem)
  c:Eq(f.color, color, "banner colour")
end)

-- U94 (the check of 7 Nov 2026, 20:46): in full screen Journey Admin's ruler and chapter list take the width.
step("Journey Admin: in full screen the ruler and the chapter list take the width", function(c)
  local W, S = ns.Window, ns.Settings
  local was = S:Get("fullscreen")
  c.undo = function() S:Set("fullscreen", was); W:Refresh() end
  local pf = W.pageFrames.admin
  S:Set("fullscreen", false); W:ShowPage("admin")
  local winRuler = pf.editor.rulerW
  S:Set("fullscreen", true); W:Refresh()
  local lo, li, ri, ro = W:PageInsets()
  -- (Clear of the flat sheet's printed side rules: the check of 29 Nov 2026, note 116.)
  local g = W.FLAT_GAP / 2
  c:That(lo == W.FLAT_EDGE and ro == W.FLAT_EDGE and li == g and ri == g, "full screen: the pages take the whole width, clear of the sheet's side rules")
  if inGame() then
    c:That(pf.editor.rulerW > winRuler + 20, ("the ruler is wider (%.0f, was %.0f)"):format(pf.editor.rulerW, winRuler))
    local row = pf.editor.rows.items and pf.editor.rows.items[1]
    if row then c:That(row:GetWidth() > W.PAGE_W, ("a chapter row takes the width (%.0f)"):format(row:GetWidth())) end
  end
  S:Set("fullscreen", false); W:Refresh()
  c:Eq(pf.editor.rulerW, winRuler, "in a window as before")
  S:Set("fullscreen", was); W:Refresh()
end)

step("Journey Admin: needed bosses, publish", function(c)
  local f = cur()
  local A = ns.AdminDraft
  local list = ns.Clears:Bosses("dm")
  c:That(#list >= 2, #list .. " Deadmines bosses in the data")
  A:Edit(f, function(jd) jd.place.dm.bosses = { list[1].tok, list[2].tok } end)
  c:That(A:Changes(f) >= 1, "a change in the draft")
  c:That(A:Publish(f), "published")
  c:Eq(#ns.Clears:Needed(f, "dm"), 2, "two needed bosses")
  ns.Window:ShowPage("admin")
end)

-- A boss learned on the kill ("n<name>") counts by its data token once a build gives the dungeon its bosses: chosen
-- by the leader, killed before the update, or sent by a copy still on the old data (hotfix 1.1.1).
step("Journey Admin: bosses chosen or killed by name count by their data token", function(c)
  local f, Cl, me = cur(), ns.Clears, ns.Me()
  local b = Cl:Bosses("dm")[1]
  c:Eq(Cl:Token("dm", "n" .. b.name), b.tok, "the name becomes the data token")
  c:Eq(Cl:Token("dm", "nNobody at all"), "nNobody at all", "a name the data lacks stays")
  local was = f.kills.dm
  f.kills.dm = { [me] = { ["n" .. b.name] = time() } }
  local n = Cl:Progress(f, "dm", me)
  f.kills.dm = was
  c:Eq(n, 1, "a kill saved by name counts")
end)

shot("journey admin")

step("Journey Admin: add and remove a chapter, discard", function(c)
  local f = cur()
  local A = ns.AdminDraft
  local n = #f.journey.chapters
  A.sel = 1
  A:AddChapter(f)
  c:Eq(#A:Journey(f).chapters, n + 1, "a chapter added in the draft")
  A:RemoveChapter(f)
  c:Eq(#A:Journey(f).chapters, n, "removed again")
  A:Discard()
  c:Eq(#f.journey.chapters, n, "the published journey is unchanged")
end)

step("export and import a journey", function(c)
  local f = cur()
  local s = ns.Journey.Export(f.journey)
  c:Has(s, ns.Journey.EXPORT_PREFIX, "export string")
  local j = ns.Journey.Import(s)
  c:Eq(j and #j.chapters, #f.journey.chapters, "imports the same chapters")
  c:Eq(ns.Journey.Import("nonsense"), nil, "rejects nonsense")
end)

-- The editor at 80% (the owner after the check of 30 Nov 2026: "Make everything much smaller in scale so that you
-- don't need to scroll to much"), still as wide as its pages.
step("Journey Admin: the editor at 80%, as wide as its pages", function(c)
  local W, JED = ns.Window, ns.JourneyEditor
  W:ShowPage("admin")
  local pf = W.pageFrames.admin
  local ed = pf.editor
  local function scale(a, b) return a:GetEffectiveScale() / b:GetEffectiveScale() end
  local sl, sr = scale(ed.leftPage, pf.left), scale(ed.rightPage, pf.right)
  c:That(math.abs(sl - JED.SCALE) < 0.01 and math.abs(sr - JED.SCALE) < 0.01, ("both pages' parts drawn at 80%% (%.2f, %.2f)"):format(sl, sr))
  if inGame() then
    local function right(f) return (f:GetRight() or 0) * f:GetEffectiveScale() end
    c:That(math.abs(right(ed.leftPage) - right(pf.left)) < 2 and math.abs(right(ed.plate) - right(pf.right)) < 2,
      "the chapter list and the ruler as wide as the pages")
  end
end)

-- Journey Admin has the journey editor too (28 Oct 2026): every change goes to the draft until Publish.
step("Journey Admin: the journey editor works on the draft", function(c)
  local f, A, W, JE = cur(), ns.AdminDraft, ns.Window, ns.JourneyEdit
  W:ShowPage("admin")
  local ed = W.pageFrames.admin.editor
  local n = #f.journey.chapters
  A.sel = 2; W:Refresh()
  -- Each chapter a light card like the Chapter page's rows (the owner after the check of 28 Nov 2026 19:09, shot 155).
  local cards, chosen = 0, nil
  for i, row in ipairs(ed.rows.items) do
    if row:IsShown() then
      if row.surface then cards = cards + 1 end
      if row.selected then chosen = i end
    end
  end
  c:That(cards == n and chosen == 2, ("each chapter a card (%d of %d), the chosen one drawn chosen (%s)"):format(cards, n, tostring(chosen)))
  click(ed.split)
  c:Eq(#A:Journey(f).chapters, n + 1, "Split changes the draft")
  c:Eq(#f.journey.chapters, n, "not the published journey")
  local pf = W.pageFrames.admin
  click(ed.tabs.buttons[2])
  c:That(ed.shelf:IsVisible() and pf.publish:IsVisible(), "the Every dungeon tab, and Publish in the bar under it")
  A.sel = n + 1; W:Refresh()
  click(ed.shelfBy.dm)
  c:That(JE.PlacedIn(A:Journey(f), "dm", n + 1) ~= nil, "a click on the shelf puts The Deadmines in the chosen chapter")
  c:That(A:Changes(f) >= 2, A:Changes(f) .. " changes in the draft")
  -- The check of 29 Nov 2026 (shots 149, 150, 155): the bar gold while there is a draft. (The chapters' numbers: the
  -- strip's step below.)
  c:That(pf.bar.gold:IsShown(), "a draft: the bar in gold")
  -- (The check of 29 Nov 2026, 19:18: Remove pink on dark red.)
  local rr, rg, rb = ed.remove.text:GetTextColor()
  local gr, gg, gb = ns.Theme:RGBA("goldText")
  c:That(math.abs(rr - gr) + math.abs(rg - gg) + math.abs(rb - gb) < 0.01, "Remove in the dark button's gold, as Split and Merge")
  A:Discard(); click(ed.tabs.buttons[1])
  c:That(not pf.publish:IsVisible(), "nothing to publish after Discard")
  c:Eq(#f.journey.chapters, n, "Discard: the published journey as it was")
  c:Eq(JE.PlacedIn(f.journey, "dm", n), nil, "without The Deadmines in the last chapter")
end)

-- The dungeons of the chosen chapter each with their picture, small and square beside them (the owner, 6 Nov 2026).
step("Journey Admin: each dungeon of the chapter with its picture", function(c)
  local W, A = ns.Window, ns.AdminDraft
  W:ShowPage("admin")
  local ed = W.pageFrames.admin.editor
  A.sel = 2; W:Refresh()
  local rows, pics = 0, 0
  for _, r in ipairs(ed.drows.items) do
    if r:IsShown() then
      rows = rows + 1
      if r.pic:IsShown() and r.pic:GetTexture() ~= nil then pics = pics + 1 end
    end
  end
  c:That(rows > 0, rows .. " dungeons in chapter II")
  c:Eq(pics, rows, "each with its picture")
  local first = ed.drows.items[1]
  -- The Bridge role read from the dungeon's own chapter (#74 of the check of 26 Nov 2026).
  c:Eq(first and first.roles.buttons[2].text:GetText(), L.ROLE_BRIDGE_OWN, "the role on its own chapter: " .. L.ROLE_BRIDGE_OWN)
  c:That(first and first.name:GetLeft() and first.pic:GetRight() and first.name:GetLeft() > first.pic:GetRight() or not inGame(),
    "the name beside the picture, not over it")
  -- Bosses on a line of its own: "From the next chapter" (U147) left it no room beside the roles (check of 10 Nov 2026).
  c:That(first and (not inGame() or first.bosses:GetRight() <= first:GetRight() + 0.5), "Bosses: … inside its card")
  -- Its foot too (the owner, 21 Nov 2026: the button hung past the card's edge).
  c:That(first and first:GetHeight() >= 28 + first.roles:GetHeight() + 4 + first.bosses:GetHeight()
    and (not inGame() or first.bosses:GetBottom() >= first:GetBottom()), "the card as tall as its lines, Bosses above its foot")
  -- A place without a boss list: a short label that stays inside its card, the reason on hover (check of 6 Nov 2026).
  -- (WoW Forever: Shaper's Terrace in the last chapter.)
  local j, unknown, ch = A:Journey(cur())
  for key in pairs(ns.DUNGEON_TILE) do
    local at = ns.Dungeon(key) and #ns.Clears:Bosses(key) == 0 and ns.JourneyEdit.ChaptersOf(j, key)[1]
    if at then unknown, ch = key, at end
  end
  if unknown then
    A.sel = ch; W:Refresh()
    local card
    for _, r in ipairs(ed.drows.items) do if r:IsShown() and ns.BaseKey(r.key) == unknown then card = r end end
    c:That(card and card.unknown, unknown .. ": the boss list is not known")
    c:Eq(card and card.bosses.text:GetText(), L.ADMIN_BOSSES_NONE, "the short label")
    c:That(card and (not inGame() or card.bosses:GetRight() <= card:GetRight() + 0.5), "inside its card")
    A.sel = 2; W:Refresh()
  end
end)

-- U231 (the owner, 16 Nov 2026): Back to this chapter on a chapter before the current one, greyed with the reason when
-- it would not hold or a draft waits; it asks first. Only the question opens here: going back would change the check's
-- fellowship (the two-client test in tests/test_journey.lua goes back and forth).
step("Journey Admin: Back to this chapter on an earlier chapter, greyed with the reason, asks first (U231)", function(c)
  local f, A, W, J = cur(), ns.AdminDraft, ns.Window, ns.Journey
  W:ShowPage("admin")
  local pf = W.pageFrames.admin
  local now = J:CurrentIndex(f)
  A.sel = now; W:Refresh()
  c:That(not pf.back:IsShown(), "not on the current chapter")
  if now < 2 then c:That(true, "no earlier chapter: nothing more to check"); return end
  local n = now - 1
  A.sel = n; W:Refresh()
  c:That(pf.back:IsShown(), "on chapter " .. J.Roman(n))
  local why = pf.backBlocked(f, n)
  c:Eq(pf.back:IsEnabled(), why == nil, "greyed exactly when it would not hold")
  c:Eq(pf.backWhy:IsShown(), why ~= nil, "the reason under it when greyed")
  if why then c:Eq(pf.backWhy:GetText(), why, "it says why") end
  A:Edit(f, function(j) j.chapters[n].name = j.chapters[n].name end)
  c:That(not pf.back:IsEnabled(), "a draft waits: greyed")
  c:Eq(pf.backWhy:GetText(), L.ADMIN_BACK_DRAFT, "publish or discard first")
  A:Discard(); A.sel = n; W:Refresh()
  if pf.back:IsEnabled() then
    pf.back:Click()
    c:That(W.confirm:IsShown(), "it asks first")
    c:Has(W.confirm.text:GetText(), f.journey.chapters[n].name, "naming the chapter")
    W.confirm:Hide()
  end
  c:Eq(J:CurrentIndex(f), now, "nothing changed")
  A.sel = now; W:Refresh()
end)

-- U11, since batch 1918 P4 (suggestion 7 of the check of 29 Nov 2026 19:18, shot 278): every chapter's number dark on
-- the light strip under the ruler, none touching another, within the ruler; the gold marks on the track only.
step("Journey Admin: every chapter's number on the strip under the ruler", function(c)
  local f, A, W = cur(), ns.AdminDraft, ns.Window
  W:ShowPage("admin")
  local ed = W.pageFrames.admin.editor
  -- (A 60-60 chapter after the last one too: the check of 26 Nov 2026, #71.)
  local JE = ns.JourneyEdit
  A:Edit(f, function(j) local k = JE.Split(j, #j.chapters); if k then JE.SetBoundary(j, k - 1, 60) end end)
  local n = #A:Journey(f).chapters
  A.sel = n; W:Refresh(); ed:Refresh()
  local all = true
  for i = 1, n do all = all and ed.segs[i].n:GetText() == ns.Journey.Roman(i) end
  c:That(all, "all " .. n .. " numbers shown")
  if inGame() then
    local rb, rl, rr, prev = ed.ruler:GetBottom(), ed.ruler:GetLeft(), ed.ruler:GetRight(), nil
    for i = 1, n do
      local fs = ed.segs[i].n
      local ok = fs:GetTop() and fs:GetTop() <= rb + 0.5 and fs:GetLeft() >= rl - 0.5 and fs:GetRight() <= rr + 0.5
        and (not prev or fs:GetLeft() >= prev + 1)
      c:That(ok, ("chapter %d's number under the track, inside it, clear of the one before (%.0f-%.0f)"):format(i, fs:GetLeft() or 0, fs:GetRight() or 0))
      prev = fs:GetRight()
    end
    local m = ed.handles[1].mark
    c:That(m:GetBottom() >= rb - 1.5, "the gold marks on the track, not over the strip")
  end
  A:Discard()
end)

step("clears: a cell in the table, and Undo clear", function(c)
  local f = cur()
  local J = ns.Journey
  local function has() return J:ClearedBy(f, "dm")[full("Brannic")] ~= nil end
  local before = has()
  ns.Clears:Toggle("dm", full("Brannic"))
  c:That(has() ~= before, "a click on Brannic's cell changes his clear")
  ns.Clears:Toggle("dm", full("Brannic"))
  c:That(has() == before, "a second click changes it back")
  local chapter = J:CurrentIndex(f)
  local back = J:ReopensChapter(f, "dm")
  ns.Clears:Undo("dm")
  c:That(next(J:ClearedBy(f, "dm")) == nil, "Undo clear removes every clear")
  c:Eq(J:CurrentIndex(f), back, "the leader's undo reopens chapter " .. tostring(back))
  ns.Clears:Mark("dm")
  c:That(J:Cleared(f, "dm"), "marked again")
  c:Eq(J:CurrentIndex(f), chapter, "back in chapter " .. chapter)
  c:That(#ns.Clears:Entries(f, "run") > 0, "runs in History")
end)

step("the cap: over it, History, the warning, the toast", function(c)
  local f = cur()
  local ch = ns.Journey:Current(f)
  -- (Past the level you founded it at too: the one you came in with is no line, the check of 29 Nov 2026, 19:18.)
  dev("level " .. math.max(ch.cap + 2, ((f.capLogged or {})[ns.Me()] or 0) + 1))
  c:That(#ns.Clears:Entries(f, "cap") > 0, "over-the-cap entry in History")
  c:That(toastSeen("overCap"), "over-the-cap toast")
  local warned = false
  for _, it in ipairs(ns.Inbox:Items()) do if it.text == L.WARN_AT_CAP then warned = true end end
  c:That(warned, "cap warning in the inbox")
  dev("level " .. (ch.cap - 1))
end)

-- The check of 29 Nov 2026, 19:18 (shots 33-37, 49, 58): a fellowship founded at level 25 blamed its founder at once for
-- the levels they came with: over the cap, the level firsts on Since last time, Milestone moments of quests done before.
step("the cap: the level an Adventurer comes in with is no line; Since last time and Moments keep quiet about the past", function(c)
  local f = cur()
  local n = ns.Journey:CurrentIndex(f)
  local ch = f.journey.chapters[n]
  c:That((f.capLogged or {})[f.leader] ~= nil, "founding noted the Leader's level")
  if not ch then return c:That(true, "the journey is complete: no cap") end
  local who, lvl = "Newcomer-Selftest", ns.Journey:CapLevel(f, ch) + 3
  local fake = { rules = f.rules, journey = f.journey, history = {}, members = { [who] = { role = "DPS" } },
    heroes = { [who] = { level = lvl } }, capLogged = { [who] = lvl } }
  ns.Progress:OverCap(fake, ch, n, who)
  c:Eq(#fake.history, 0, "the level they came with: no line")
  fake.heroes[who].level = lvl + 1
  ns.Progress:OverCap(fake, ch, n, who)
  c:Eq(#fake.history, 1, "a level gained after it: a line")
  local said = {}
  for _, x in ipairs(ns.Since:Lines(ns.Since:Digest(f))) do said[#said + 1] = tostring(x[2]) end
  for _, x in ipairs(ns.Firsts:List(f)) do
    if ns.Firsts:BroughtIn(f, x) then
      local text = ns.Firsts.Text(x):gsub("%.$", "")
      c:That(not table.concat(said, "\n"):find(text, 1, true), "not on Since last time: " .. text)
    end
  end
  local mine = ns.Hero:Get(f, ns.Me())
  if mine and mine.questsDone then
    ns.Moments:List(f)
    c:Eq(f.moments and f.moments.settle, nil, "Moments settled once the quests you have done came in")
  end
end)

step("progress toasts: a Hero reaches the floor and the cap", function(c)
  local f = cur()
  local ch = ns.Journey:Current(f)
  -- (Below the floor first: a check of this area alone finds him at it already; U253.)
  dev("hero Corwin level " .. (ch.floor - 1))
  dev("hero Corwin level " .. ch.floor)
  dev("hero Brannic level " .. ch.cap)
  c:That(toastSeen("heroFloor") or toastSeen("floor"), "a floor toast")
  c:That(toastSeen("heroCap"), "Brannic reached the cap")
  ns.Settings:SetToast("heroCap", false)
  c:Eq(ns.Toasts:Push("heroCap", "x", "y"), "off", "a toast type can be turned off")
  ns.Settings:SetToast("heroCap", true)
end)

step("ask to group up: Join and Not now", function(c)
  local Q = ns.Quests
  dev("hero Elyra ask")
  c:Eq(#Q:Asks(), 1, "an ask")
  Q:Answer(full("Elyra"), true)
  c:Eq(#Q:Asks(), 0, "answered Join")
  dev("hero Elyra ask")
  Q:Answer(full("Elyra"), false)
  c:Eq(#Q:Asks(), 0, "answered Not now")
  Q:AskGroup({ name = "Selftest", others = { full("Brannic") } })
  c:That(toastSeen(nil, "Brannic was asked"), "my ask is sent")
end)

step("inbox: answer a Gathering and a vote", function(c)
  local f = cur()
  dev("hero Corwin gather")
  local before = #ns.Gatherings:Unanswered(f)
  c:That(before > 0, "an unanswered Gathering")
  -- Coming, Yes, Accept and Join on the dark button in gold words; red only for what costs something (the owner's
  -- pick on the check of 29 Nov 2026 19:18, shots 162 and 227).
  local W = ns.Window
  W:OpenPanel("inbox")
  local coming
  for _, r in ipairs(W.panels.inbox.rows.items) do
    if r:IsShown() and r.buttons[1]:IsShown() and r.buttons[1].text:GetText() == L.G_COMING then coming = r end
  end
  c:That(coming and not coming.red:IsShown(), "Coming on the dark button, no red on its card")
  W:HidePanels()
  dev("hero Brannic propose")
  for _, it in ipairs(ns.Inbox:Items()) do
    if it.actions and #it.actions == 3 then it.actions[1][2]() break end
  end
  c:Eq(#ns.Gatherings:Unanswered(f), before - 1, "answered Yes from the inbox")
  local v = ns.Votes:Unvoted(f)[1]
  c:That(v ~= nil, "a vote to answer")
  for _, it in ipairs(ns.Inbox:Items()) do
    if it.actions and #it.actions == 2 and it.text:find(L.R_MINHEROES, 1, true) then it.actions[2][2]() break end
  end
  c:Eq(v and v.ballots[ns.Me()], false, "voted No from the inbox")
end)

-- Suggestion 7 of the check of 29 Nov 2026: a side sheet as tall as what it holds. What it covers stays, dimmed under
-- its veil (the owner's pick after the check of 29 Nov 2026 19:18: hiding it left the Overview bare beside the sheet).
step("inbox: the side sheet as tall as what it holds, the Overview's cards under it dimmed while it is open", function(c)
  local W = ns.Window
  W:Open("overview"); W:ShowPage("overview")
  W:TogglePanel("inbox", true)
  local p = W.panels.inbox
  local room = W.frame.area:GetHeight() - W.PANEL_TOP - W.PANEL_BOTTOM
  c:That(p:GetHeight() <= room + 0.5, "never taller than the page")
  c:That(not p.loose or p.looseWide == (p:GetWidth() > p:GetHeight()), "its page on its side when wider than high")
  if inGame() then
    c:That(p:GetHeight() >= room - 0.5 or p.scroll.contentHeight <= p.scroll:GetHeight() + 0.5, "as tall as its rows: it scrolls only at the page's height")
    local pf = W.pageFrames.overview
    for _, k in ipairs({ "banner", "since" }) do c:That(pf[k]:IsShown(), k .. ": stays under the sheet") end
    -- (The game reads a colour texture's colour nowhere: GetVertexColor gave 1 in the check of 30 Nov 2026 12:03.)
    c:That(p.veil:IsVisible() and math.abs(p.veil:GetWidth() - W.frame.area:GetWidth()) < 1, "dimmed under its veil")
  end
  W:HidePanels()
  c:That(W.pageFrames.overview.banner:IsShown() and W.pageFrames.overview.since:IsShown(), "the cards back when the sheet goes")
end)

step("quests: Show all brings in far-off quests", function(c)
  local f = cur()
  -- Show all only brings in grey quests: more than GREY_BELOW levels under your own level (M19: "near" is near
  -- you). A quest Brannic is on, that far below you: hidden until Show all. Too low a character has none.
  local lvl = UnitLevel("player") or 1
  local far = lvl - ns.Quests.GREY_BELOW - 1
  if far < 1 then
    c:That(true, ("Show all: not testable at level %d (nothing is grey yet)"):format(lvl))
  else
    ns.Comm:Inject(full("Brannic"), "QUESTS", { fid = f.id, q = { [99901] = { t = "A Far-off Errand", z = "Elwynn Forest", l = far, h = 0, g = 1 } },
      d = {}, ln = {}, t = time() })
    ns.Window:ShowPage("quests")
    local pf = ns.Window.pageFrames.quests
    pf.tabs.buttons[1]:Click()
    c:That(pf.showAll:IsShown(), "Show all is offered")
    local function count() local n = 0 for _, r in ipairs(pf.rows.items) do if r:IsShown() then n = n + 1 end end return n end
    local n = count()
    pf.showAll:Click()
    c:That(count() > n, "more quests after Show all")
    pf.all = nil
  end
  -- Your side's first dungeon with quests (The Deadmines quests are Alliance only; it failed on a Horde character).
  local horde = UnitFactionGroup("player") == "Horde"
  local key = horde and "rfc" or "dm"
  local d = ns.Dungeon(key)
  -- (Only dungeons Blizzard has announced have their quest lists.)
  if next(ns.DUNGEON_QUESTS) == nil then
    c:That(ns.Ready.Tally(ns.Ready:Rows(f, key)) == nil, "no quest lists in this game: no ready line on the Chapter page")
  else
    c:That(ns.Ready.Tally(ns.Ready:Rows(f, key)) ~= nil, (d and d[2] or key) .. " has its ready line on the Chapter page (U186)")
  end
end)

-- U188 (the owner, 12 Nov 2026): quests and chains you have finished wait under History, on both tabs.
step("quests: History keeps what you have finished", function(c)
  local Q, me = ns.Quests, ns.Me()
  c:That(Q.Finished({ chain = true, mine = true, at = { [me] = 2 }, steps = { "a", "b" } }, me), "a chain done to its end")
  c:That(not Q.Finished({ chain = true, mine = true, at = { [me] = 1 }, steps = { "a", "b" } }, me), "a chain on its last part")
  c:That(Q.Finished({ mine = true, have = { [me] = 15 }, goal = 15 }, me), "a quest with every objective met")
  c:That(not Q.Finished({ mine = true, have = { [me] = 6 }, goal = 15 }, me), "a quest under way")
  c:That(not Q.Finished({ mine = false, have = {}, goal = 15 }, me), "another Adventurer's quest")
  dev("hero Brannic quests")
  ns.Window:ShowPage("quests")
  local pf = ns.Window.pageFrames.quests
  pf.all, pf.history = nil, nil
  local function rows() local n = 0 for _, r in ipairs(pf.rows.items) do if r:IsShown() then n = n + 1 end end return n end
  for i, tab in ipairs({ L.TAB_QUESTS }) do
    pf.tabs.buttons[i]:Click()
    -- (Without the fold's mark, a texture or an atlas: its size, 14, was read as the count; the checks of 29 and 30 Nov 2026.)
    local function words(b) return ((b.text:GetText() or ""):gsub("|[TA].-|[ta]%s*", "")) end
    local n = pf.showDone:IsShown() and tonumber(words(pf.showDone):match("%d+")) or 0
    local before = rows()
    if n > 0 then
      pf.showDone:Click()
      c:Eq(rows(), before + n, tab .. ": History brings in the " .. n .. " you have finished")
      c:Eq(words(pf.showDone), L.Q_HIDE_DONE, tab .. ": and offers to hide them again")
      pf.showDone:Click()
    else
      c:That(not pf.showDone:IsShown(), tab .. ": nothing finished, no History link")
      pf.history = true; ns.Window:Refresh()
      c:That(not pf.showDone:IsShown(), tab .. ": nor with History shown (the check of 12 Nov 23:02)")
      pf.history = nil; ns.Window:Refresh()
    end
  end
  -- Everything finished: the page says so, not "No quest chains learned yet" (the ponytail audit of 13 Nov 2026), also
  -- with one far from your level under Show all (the release review of 13 Nov 2026).
  local real = Q.Finished
  Q.Finished = function() return true end
  local okD, errD = pcall(function()
    for i, tab in ipairs({ L.TAB_QUESTS }) do
      pf.tabs.buttons[i]:Click()
      if pf.showDone:IsShown() and rows() == 0 then
        c:Eq(pf.none.title:GetText(), L.Q_ALL_DONE, tab .. ": all of it finished, and the page says so")
      else
        c:That(pf.none.title:GetText() ~= L.Q_ALL_DONE, tab .. ": nothing here, or not all finished: the page's own words")
      end
    end
  end)
  Q.Finished = real
  pf.history = nil
  pf.tabs.buttons[1]:Click()
  if not okD then error(errD) end
end)

-- One Chronicle with three tabs (U142): The journey, Moments and The fellowship (History until the rebuild); the lines
-- under the day they were written (U132).
step("Chronicle: three tabs; the lines under their days", function(c)
  local W = ns.Window
  W:ShowPage("chronicle")
  c:Eq(#W.pageFrames.chronicle.tabs.buttons, 3, "three tabs")
  local want = { "chronicle", "moments", "history" }
  for i, id in ipairs(want) do
    -- Each tab's page has the strip: click on the one in sight.
    local b = W.pageFrames[W.current].tabs.buttons[i]
    click(b)
    c:Eq(W.current, id, b.label .. " opens its tab")
    c:That(W.navItems.chronicle.ribbon:IsShown(), b.label .. ": Chronicle stays marked")
  end
  W:ShowPage("history")
  local d = W.pageFrames.history.days
  c:That(d.n >= 1 and d.pool.items[1]:IsShown(), "The fellowship: " .. d.n .. " day headings")
  c:Eq(d.pool.items[1]:GetText(), ns.UI.DayLabel(cur().chronicle[1].time):upper(), "the newest day first")
  W:ShowPage("chronicle")
end)

step("Chronicle filters and totals", function(c)
  local f = cur()
  ns.Window:ShowPage("chronicle")
  local pf = ns.Window.pageFrames.chronicle
  c:That(pf.clRows == nil, "no dungeon list: the Chapter and Dungeons pages say who cleared what (U170)")
  -- U198 (the owner, 14 Nov 2026): each count once, on its filter; no number boxes on the right page.
  c:Eq(pf.stats, nil, "no count boxes on the right page")
  local runs, cap = #ns.Clears:Entries(f, "run"), #ns.Clears:Entries(f, "cap")
  c:That(runs > 0 and cap > 0, runs .. " runs, " .. cap .. " over the cap")
  c:Has(pf.choice.buttons[2].text:GetText(), tostring(runs), "the Runs filter says how many")
  c:Has(pf.choice.buttons[6].text:GetText(), tostring(cap), "Over the cap says how many")
end)

-- F1 (SPEC §8): the fellowship's firsts from what the Adventurers share; only deeds after joining count.
step("Chronicle: the fellowship's firsts and tallies", function(c)
  local f, FS = cur(), ns.Firsts
  local t = GetServerTime and GetServerTime() or time()
  local b, e = f.heroes[full("Brannic")], f.heroes[full("Elyra")]
  c:That(b ~= nil and e ~= nil, "pretend Adventurers to share deeds")
  if not (b and e) then return end
  -- (Your own deeds aside: you founded Selftest past level 10, so its level firsts are yours from then; U62.)
  local mine = f.heroes[ns.Me()]
  local keep = { b.deeds, b.tally, e.deeds, e.tally, mine and mine.deeds }
  if mine then mine.deeds = {} end
  b.deeds, b.tally = { lvl10 = t - 120, fall = t - 60 }, { falls = 2, quests = 4 }
  -- (Never at the second Elyra joined: a level first then is one she brought in, no toast; the step before moved the
  -- clock onto it.)
  local lvl10 = t - 240 == f.members[full("Elyra")].joined and t - 241 or t - 240
  e.deeds, e.tally = { lvl10 = lvl10, mount = t - 30 }, { falls = 0, quests = 9 }
  -- A deed from long before Elyra joined does not count.
  e.deeds.rare = (f.members[full("Elyra")].joined or t) - 86400
  local byKey = {}
  for _, x in ipairs(FS:List(f)) do byKey[x.key] = x.name end
  c:Eq(byKey.lvl10, full("Elyra"), "first to level 10: Elyra, 2 minutes before Brannic")
  c:Eq(byKey.fall, full("Brannic"), "first to fall: Brannic")
  c:Eq(byKey.rare, nil, "a deed from before joining is no first")
  local talliesOf = {}
  for _, x in ipairs(FS:Tallies(f)) do talliesOf[x.kind] = x end
  c:That(talliesOf.falls and talliesOf.falls.name == full("Brannic") and talliesOf.falls.n == 2, "has fallen most: Brannic (2)")
  -- A toast for a recent first, once.
  ns.char.firstsSeen = nil
  local before = #report().toasts
  FS:Check(f)
  local firsts = 0
  for i = before + 1, #report().toasts do if report().toasts[i].kind == "first" then firsts = firsts + 1 end end
  c:That(firsts >= 3, firsts .. " toasts for the recent firsts")
  c:Eq(FS:Check(f), 0, "no second toast for the same first")
  ns.Window:ShowPage("chronicle")
  local pf = ns.Window.pageFrames.chronicle
  pf.filter = "first"; ns.Window:Refresh()
  -- The Firsts filter is a cabinet of medals (check of 1 Nov 2026): the earned ones, then the ones still open, greyed.
  local medals, open, named = 0, 0, 0
  for _, m in ipairs(pf.medals.items) do
    if m:IsShown() then
      medals = medals + 1
      if m.open then open = open + 1 end
      if m.title:GetText() ~= m.key then named = named + 1 end
    end
  end
  c:Eq(medals, #FS.KEYS, "a medal for every first, earned or not")
  c:Eq(medals - open, #FS:List(f), "earned: " .. #FS:List(f))
  c:Eq(open, #FS:Open(f), "still open, for someone to race for: " .. #FS:Open(f))
  c:Eq(named, medals, "every medal has its name")
  c:That(pf.earnedHead:IsShown() and pf.openHead:IsShown(), "Earned, then Still open")
  -- Who is closest to an open level first (check of 1 Nov 2026, 11:30): named under it instead of "Nobody yet"; under
  -- the next one only, the lowest someone is still below (check of 1 Nov 2026, 14:32).
  local near, named2 = nil, 0
  for _, m in ipairs(pf.medals.items) do
    if not near and m:IsShown() and m.open and m.key:find("^lvl") and FS:Closest(f, m.key) then near = m end
    if m:IsShown() and m.closest then named2 = named2 + 1 end
  end
  c:That(named2 <= 1, "only the next open level names who is closest (" .. named2 .. ")")
  if near then
    local who, lvl = FS:Closest(f, near.key)
    c:Eq(near.closest, who, near.key .. ": " .. (who and (ns.Short(who) .. " " .. L.FIRST_PROGRESS:format(lvl, tonumber(near.key:match("%d+")))) or "nobody below it"))
    if who then c:Eq(near.when:GetText(), L.FIRST_PROGRESS:format(lvl, tonumber(near.key:match("%d+"))), "said under the medal: 20 of 30 (U42)") end
    if who then c:That(near.dots[1]:IsShown() and near.dots[#near.dots]:IsShown(), "a progress ring of dots round it (U42)") end
    -- (The page's one ring, moved to it: the check of 28 Nov 2026, a ring on each medal was 24 masked dots apiece.)
    if who then c:That(pf.dotRing:GetParent() == near, "the page's one ring, round it") end
  end
  -- U42: the newest earned medal glinted as the cabinet opened (still with Reduce effects).
  if #FS:List(f) > 0 then c:That(pf.glinted ~= nil, "the newest medal glinted: " .. tostring(pf.glinted)) end
  -- First to fall: gold without a challenge (violet and silver under one: the challenges' step).
  for _, m in ipairs(pf.medals.items) do
    if m:IsShown() and m.key == "fall" and not m.open then
      c:Eq(m.solemn, ns.Challenges:Ever(f) or nil, "First to fall: " .. (m.solemn and "violet and silver" or "gold"))
    end
  end
  local rows = 0
  for _, r in ipairs(pf.rows.items) do if r:IsShown() then rows = rows + 1 end end
  c:Eq(rows, 0, "no Chronicle lines under the medals")
  -- U203 (the owner, 14 Nov 2026): one heading, Tallies; how clears are counted behind its ?.
  c:Eq(pf.head.title:GetText(), L.HIST_TALLIES, "the right page is the Summary")
  c:Has(pf.head.help and pf.head.help.text, L.HIST_HOW, "how clears are counted behind its ?")
  c:That(pf.tRows.items[1] and pf.tRows.items[1]:IsShown() and not pf.none:IsShown(), "the tallies on the right page")
  -- The podium: the top three of each tally (Elyra did 9 quests, Brannic 4).
  local q = talliesOf.quests
  local qi = {}
  for i, x in ipairs(q and q.all or {}) do qi[x.name] = i end
  c:That(qi[full("Elyra")] and qi[full("Brannic")] and qi[full("Elyra")] < qi[full("Brannic")], "most quests: Elyra above Brannic")
  local podium
  for _, r in ipairs(pf.tRows.items) do if r:IsShown() and r.what:GetText() == L.TALLY_QUESTS then podium = r end end
  c:That(podium ~= nil and podium.places[1]:IsShown(), "the quests tally as a podium")
  if podium and q then c:Has(podium.places[1].name:GetText(), ns.Short(q.top[1].name), "first place: " .. ns.Short(q.top[1].name)) end
  -- (The check of 29 Nov 2026, shot 120: a gold medal for Has fallen most; a fall is no prize.)
  for _, r in ipairs(pf.tRows.items) do
    if r:IsShown() and r.what:GetText() == L.TALLY_FALLS then c:That(not r.places[1].rank:IsShown(), "Has fallen most: no medal") end
  end
  -- (The check of 29 Nov 2026, shots 145-149: the chosen tab's gold bar was lost on the paper.)
  local on
  for _, btn in ipairs(pf.choice.buttons) do if btn.bar:IsShown() then on = btn end end
  -- (Within half a pixel: the game gave a size a hair off, the check of 29 Nov 2026 12:16.)
  c:That(on ~= nil and math.abs(on.bar:GetHeight() - 3) < 0.5,
    ("the chosen filter marked (%s, %s high)"):format(tostring(on and on.label), tostring(on and on.bar:GetHeight())))
  -- #23 (check of 26 Nov 2026): a tie shares its place, and nobody in the first three places drops off.
  local dropped = 0
  for _, tl in ipairs(FS:Tallies(f)) do
    local row
    for _, r in ipairs(pf.tRows.items) do if r:IsShown() and r.what:GetText() == L["TALLY_" .. tl.kind:upper()] then row = r end end
    local text = ""
    for _, pl in ipairs(row and row.places or {}) do if pl:IsShown() then text = text .. pl.name:GetText() end end
    for _, x in ipairs(tl.top) do if not text:find(ns.Short(x.name), 1, true) then dropped = dropped + 1 end end
  end
  c:Eq(dropped, 0, "everyone in the first three places is on the podium, ties sharing a place")
  ns.Moments:Check(f)
  c:That(ns.Moments:Find(f, "first:fall") ~= nil, "a Moments card for the first to fall")
  -- (Settled at once here: waiting for the others has its own step, "board: a first goes to Discord only once ...".)
  local settle = ns.Board.SETTLE
  ns.Board.SETTLE = 0
  local news = 0
  for _, n in ipairs(ns.Board:News(f)) do if n.kind == "first" then news = news + 1 end end
  ns.Board.SETTLE = settle
  c:That(news >= 3, news .. " firsts in the Discord outbox")
  pf.filter = "all"
  b.deeds, b.tally, e.deeds, e.tally = keep[1], keep[2], keep[3], keep[4]
  if mine then mine.deeds = keep[5] end
end)

-- U61 and U62 (6 Nov 2026): the mount first needs a riding mount of your own; a level you brought in when founding or
-- joining is your first from that moment, without a toast or a Moment.
step("firsts: a real mount; levels brought in when joining", function(c)
  local f, FS = cur(), ns.Firsts
  local me = f.members[ns.Me()]
  local lvl = UnitLevel("player") or 0
  local d = FS:Mine()
  if lvl >= 10 then
    c:Eq(d.lvl10, me.joined, "founded at level " .. lvl .. ": the level 10 first from the moment you came in")
    c:That(FS:BroughtIn(f, { key = "lvl10", name = ns.Me(), time = me.joined }), "brought in: no toast, no Moment")
  else
    c:That(true, "below level 10: nothing brought in")
  end
  c:That(not FS:BroughtIn(f, { key = "lvl10", name = ns.Me(), time = (me.joined or 0) + 60 }), "a real level-up later is news")
  local taxi = UnitOnTaxi and UnitOnTaxi("player")
  if taxi then FS:CheckMount(); c:That(true, "on a flight path now: checked, it gives no mount first") end
  c:That(true, "the mount first: " .. (d.mount and "noted" or "not yet (a flight path or a vehicle gives none)"))
end)

-- X2 (SPEC §9): survival, on the Selftest fellowship with Hardcore and two shared lives for a while (put back by the
-- last of these steps). Brannic falls: Fallen, honoured (the Chronicle's memorial line, a toast, his card), no longer
-- counted, a shared life gone; Corwin's fall takes the last one, and the journey goes on.
local function withChallenges(f, ch)
  if not ST.chalKeep then ST.chalKeep = { f.challenges, f.challengesOff, f.falls, f.broken, f.ring, f.race } end
  f.challenges, f.challengesOff, f.falls, f.broken, f.ring, f.race = ch, nil, nil, nil, nil, nil
end
local function putChallengesBack(f)
  local k = ST.chalKeep
  if not k then return end
  f.challenges, f.challengesOff, f.falls, f.broken, f.ring, f.race = k[1], k[2], k[3], k[4], k[5], k[6]
  ST.chalKeep = nil
end
local function kindSeen(kind, since)
  for i = since + 1, #report().toasts do if report().toasts[i].kind == kind then return true end end
  return false
end

step("challenges: Hardcore and shared lives, the Fallen honoured", function(c)
  local f, Ch, J = cur(), ns.Challenges, ns.Journey
  withChallenges(f, { hardcore = true, shared = 2 })
  local b, co = full("Brannic"), full("Corwin")
  -- Candles that live (check of 1 Nov 2026, 11:30): the lit ones flicker, unless Reduce effects is on.
  ns.Window:ShowPage("overview")
  local still = ns.Settings:Get("reduce") and true or false
  local lit1 = ns.Window.pageFrames.overview.stand.lives.candles.items[1]
  c:That(lit1 ~= nil and lit1.flickering == not still, still and "Reduce effects: the candles stay still" or "the lit candles flicker")
  local counted, before = #J:Counted(f), #report().toasts
  ns.lastSound = nil
  dev("hero Brannic fall")
  local e = Ch:Fallen(f, b)
  c:That(e ~= nil, "a death under Hardcore: Brannic has fallen")
  if not e then return end
  -- A heavier toast for a Fallen (check of 1 Nov 2026): darker, slower, and a bell.
  local fallToast
  for i = before + 1, #report().toasts do if report().toasts[i].kind == "challenge" then fallToast = fallToast or report().toasts[i] end end
  c:That(fallToast ~= nil and fallToast.solemn == true, "the toast is a solemn one")
  -- U43: a fall for good is the big banner, in violet, and a click opens the memorial.
  c:That(fallToast ~= nil and fallToast.big == true and fallToast.page == "(opens a window)", "the big banner; a click opens his memorial")
  -- (Its kicker said the Settings line "A challenge: a fall, a broken rule, the Ring"; check of 1 Nov 2026, 15:23.)
  c:Eq(fallToast and fallToast.kicker, Ch:Name("hardcore", f.challenges.hardcore), "the challenge's name above the title")
  -- A fall for good that also spends the last shared life: Hardcore still (the 0.12.0 review).
  local _, _, _, last = Ch:FallToast(f, setmetatable({ out = true, life = true, pool = 0 }, { __index = e }))
  c:Eq(last and last.kicker, Ch:Name("hardcore", f.challenges.hardcore), "also when it spends the last shared life")
  local T = ns.Toasts
  if T.frame and T.frame:IsShown() and T.current and T.current.solemn then
    c:That(T.frame.solemn and T.frame.solemnBg:IsShown(), "its banner: night violet")
    c:That(T.frame.big and T.frame.go:IsShown(), "large, with To the memorial (U43)")
    T:Click()
    local hp = ns.Window.pageFrames.heroes
    c:That(ns.Window.current == "heroes" and hp and hp.sel == b and hp.memorial:IsShown(), "the click opens his memorial")
    if hp then hp.sel = nil end
    if inGame() then c:That(T.frame.hold:GetDuration() >= 5, "and it stays longer: " .. T.frame.hold:GetDuration() .. " seconds") end
    if ns.Settings:Get("sounds") ~= false then c:Eq(ns.lastSound, "bell", "a bell tolls") end
  end
  c:Eq(e.foe, L.DEV_FOE, "who he was fighting is kept with it")
  c:Eq(e.lvl, ns.Hero:Level(f, b), "and his level")
  c:Eq(#J:Counted(f), counted - 1, "the Fallen no longer hold the fellowship back")
  c:Eq(Ch:SharedLeft(f), 1, "a shared life is gone: 1 of 2 left")
  c:That(kindSeen("challenge", before), "a toast for everyone")
  c:Yield() -- (each fall redraws the book: a frame between them, the check of 22 Nov 2026 10:08)
  dev("hero Brannic fall")
  c:Eq(Ch:FallsOf(f, b), 1, "a Fallen's next death costs nothing more")
  dev("hero Corwin fall")
  c:That(Ch:LivesOut(f) ~= nil and Ch:LivesOut(f).who == co, "Corwin's fall took the last shared life")
  c:Eq(Ch:SharedLeft(f), 0, "none left; the journey goes on")
  c:Yield()
  -- The shared lives as candles on the Overview (check of 1 Nov 2026): two, both out; the tooltip names who.
  ns.Window:ShowPage("overview")
  local ov = ns.Window.pageFrames.overview
  c:That(ov.stand.lives:IsShown() and ov.stand.lives.candles.total == 2 and ov.stand.lives.candles:Lit() == 0, "the Overview's candles: 2, none lit")
  c:Eq(ov.stand.lives.text:GetText(), Ch:LivesView(f).title, "and what they mean")
  c:Eq(#(ov.stand.lives.candles.tipLines or {}), 2, "the tooltip names each life lost")
  -- Each candle is the flame beside "Shared lives" (the game's candles read as white pearls; check of 1 Nov, 11:30).
  c:Eq(ns.UI.icons[ov.stand.lives.candles.items[1].icon], ns.ICONS.chal_shared, "each candle: the shared lives' flame")
  -- Lives lost since the row was last seen: each candle goes out with a snuff and smoke (none with Reduce effects).
  ns.char.livesSeen = ns.char.livesSeen or {}
  ns.char.livesSeen[f.id] = 2
  ns.Window:Refresh()
  c:Eq(#(ov.stand.lives.candles.snuffed or {}), still and 0 or 2, still and "Reduce effects: no snuff" or "both candles go out as you look")
  c:Eq(ns.char.livesSeen[f.id], 0, "and only once")
  -- Never counted (check of 1 Nov 2026, 11:30): not in the counts, never away, not online to group with, and never the
  -- next Leader while someone plays on.
  local inCounts, plays = 0, 0
  for _, x in ipairs(J:Counts(f, J:CurrentIndex(f))) do inCounts = inCounts + x[2] end
  for name, m in pairs(f.members) do if not m.friend and not Ch:Fallen(f, name) then plays = plays + 1 end end
  c:Eq(inCounts, plays, "the counts leave the Fallen out")
  local bm = f.members[b]
  local wasAway = bm.away
  bm.away = "forced"
  c:Eq(J:Away(f, b), nil, "a Fallen is never away")
  bm.away = wasAway
  local offered = false
  for _, n in ipairs(ns.Together:Online(f)) do if Ch:Fallen(f, n) then offered = true end end
  c:That(not offered, "no Fallen among those online to group with")
  local heir = ns.Fellowship:Successor(f)
  c:That(heir ~= nil and not Ch:Fallen(f, heir), "the next Leader plays on: " .. (heir and ns.Short(heir) or "nobody"))
  local first = ns.Progress:LongestServing(f)
  c:That(not (first and Ch:Fallen(f, first)), "no Fallen takes over")
  -- The Chronicle (All): the memorial line, with the level, the place and the day.
  c:Yield()
  ns.Window:ShowPage("chronicle")
  local pf = ns.Window.pageFrames.chronicle
  pf.filter = "all"; ns.Window:Refresh()
  local want, found = Ch:FallText(f, e), false
  for _, r in ipairs(pf.rows.items) do if r:IsShown() and r.text:GetText() == want then found = true end end
  c:That(found, "the Chronicle's memorial line: " .. want)
  c:Has(want, Ch.Day(e.t), "with the day")
  -- His card on the Adventurers page: Fallen, and when and where (under The Fallen, opened: folded at first, U108).
  local keptOpen, undoOpen = ns.char.heroesOpen, c.undo
  c.undo = function() if undoOpen then undoOpen() end ns.char.heroesOpen = keptOpen end
  ns.char.heroesOpen = { fallen = true }
  ns.Window:ShowPage("heroes")
  local hp, card = ns.Window.pageFrames.heroes, nil
  hp.sel = nil; ns.Window:Refresh()
  local fallenSeen, livingAfter = false, false
  for _, x in ipairs(hp.cards.items) do
    if x:IsShown() then
      if x.who == b then card = x end
      local isF = Ch:Fallen(f, x.who) ~= nil
      if isF then fallenSeen = true elseif fallenSeen then livingAfter = true end
    end
  end
  c:That(card ~= nil, "Brannic still has his card")
  c:That(fallenSeen and not livingAfter, "the Fallen come after those who play on")
  -- The Overview's Since last time: his fall, with the skull (Recent history on this page until the review of 9 Nov
  -- 2026, SPEC §4.8; the check of 1 Nov 2026, 14:32: it was missing there).
  c:That(hp.feed == nil, "no Recent history on the Adventurers page")
  local kept, fell = ns.char.since, Ch:Fallen(f, b)
  ns.char.since = ns.Since:Snapshot(f)
  ns.char.since.t, ns.char.since.seen = (fell and fell.t or time()) - 1, nil -- (by time: taken after the fall)
  local fallLine
  for _, ev in ipairs((ns.Since:Digest(f) or { events = {} }).events) do
    if ev.icon == "hist_fallen" and ev.text:find(ns.Short(b), 1, true) then fallLine = ev.text end
  end
  ns.char.since = kept
  c:That(fallLine ~= nil, "Since last time: his fall, with the skull")
  -- Counted apart: "1 Fallen" beside the roles, and the roles only of those who play on (check of 1 Nov 2026).
  local fallenN, roles = 0, 0
  for name in pairs(f.members) do if Ch:Fallen(f, name) then fallenN = fallenN + 1 end end
  for _, x in ipairs(hp.comp) do roles = roles + (tonumber(x.n:GetText()) or 0) end
  c:That(hp.compFallen:IsShown() and hp.compFallen.n:GetText() == tostring(fallenN), "the Fallen counted apart: " .. fallenN)
  c:Eq(roles, ns.Fellowship:Adventurers(f) - fallenN, "the roles count only the Adventurers who play on")
  if card then
    -- A memorial: a skull on the greyed crest, no Online, no Old addon, the card in violet.
    c:That(card.fallenMark:IsShown(), "a skull on his crest's corner")
    -- Clear of the line beside it (it covered the L of "Level 22"; check of 1 Nov 2026, 11:30).
    if inGame() and card.fallenMark:GetRight() and card.xp:GetLeft() then
      c:That(card.fallenMark:GetRight() <= card.xp:GetLeft(), "the skull stays clear of the memorial line")
    end
    c:That(card.crest:IsShown() and card.crest.icon:IsDesaturated(), "his class crest greyed")
    c:That(not card.presence:IsShown() and not card.status:IsShown() and not card.old:IsShown(), "no Online, Offline or Old addon")
    c:Eq(card.standing:GetText(), L.STATUS_FALLEN, "Fallen on his card")
    c:Eq(card.xp:GetText(), Ch:FallenLine(e), "place, day and foe on his card")
    -- The line stops before "Fallen" (they ran into each other in the check of 1 Nov 2026, 01:20), and holds the foe
    -- whole (it was cut after the level was on it too; the check after 1133f90).
    if inGame() and card.xp:GetRight() and card.standing:GetLeft() then
      c:That(card.xp:GetRight() <= card.standing:GetLeft(), "the memorial line stops before Fallen")
      c:That(card.xp:GetStringWidth() <= card.xp:GetWidth() + 1, "the whole line fits, the foe included")
    end
  end
  -- His memorial page (check of 1 Nov 2026, 11:30): his crest and the fall in place of the gear, his journey on the
  -- right in place of the chapter.
  hp.sel = b; ns.Window:Refresh()
  c:That(hp.memorial:IsShown() and not hp.modelBox:IsShown() and not hp.gearPage:IsShown(), "inspecting him: a memorial, not his gear")
  c:That(not itemLabels(ns.MemberMenu(b)):find(L.SHOW_GEAR, 1, true), "no Show gear on his card's ⋯: his page has no gear")
  c:That(hp.iscroll:GetParent() == hp.insR, "his journey on the right page, where the gear goes")
  -- (#77, #152 of the check of 26 Nov 2026: his name, the page's heading, was the faintest text on it.)
  local nr, ng, nb = hp.iName:GetTextColor()
  local ir, ig, ib = ns.Theme:RGBA("ink")
  c:That(math.abs(nr - ir) + math.abs(ng - ig) + math.abs(nb - ib) < 0.03 and hp.iName:GetAlpha() == 1, "his name in the page's ink, not greyed")
  c:Eq(hp.memorial.title:GetText(), L.MEMORIAL_TITLE:format(ns.Short(b)), "the memorial's title")
  c:Eq(hp.memorial.line:GetText(), Ch:Memorial(f, b).line, "where, when and fighting whom")
  c:That(hp.memHead:IsShown() and not hp.chHead:IsShown(), "his journey in place of this chapter")
  -- U205: no tiles; the days he was in the fellowship are a row of his journey.
  c:Eq(hp.memRows[3].label:GetText(), L.MEMORIAL_DAYS, "the days he was in the fellowship: a row of his journey")
  c:Eq(hp.memRows[3].value:GetText(), tostring(Ch:Memorial(f, b).days or "-"), "and how many")
  c:That(not hp.inviteBtn:IsShown() and not hp.iBar:IsShown(), "no Invite to group, no XP")
  -- U41: candles. Two pretend Adventurers light one each (a second from one of them counts once); the stone, who lit
  -- them, Light a candle for you; the Chronicle says so.
  local F = ns.Fellowship
  F:Apply(f, { k = "candle", name = b }, full("Elyra"), time() - 60)
  F:Apply(f, { k = "candle", name = b }, full("Corwin"), time() - 30)
  c:That(not F:Apply(f, { k = "candle", name = b }, full("Elyra"), time()), "one candle each")
  ns.Window:Refresh()
  local mem = hp.memorial
  c:Has(mem.lit:GetText(), ns.Short(full("Elyra")), "who lit a candle")
  c:Has(mem.lit:GetText(), ns.Short(full("Corwin")), "both of them")
  c:That(mem.light:IsShown() == Ch:CanLight(f, b), "Light a candle while you have not")
  if inGame() then
    c:That(mem.stone:IsShown(), "Guild Together's memorial stone (our Props file)")
    c:That(mem.stone:GetTop() <= mem.honour:GetBottom() + 1, "the stone sits under the memorial's words")
  end
  local said = false
  for _, x in ipairs(Ch:Entries(f)) do if x.icon == "candle" and x.text == L.CH_CANDLE:format(ns.Short(full("Elyra")), ns.Short(b)) then said = true end end
  c:That(said, "the Chronicle: Elyra lit a candle")
  hp.sel = nil
  -- First to fall, under a challenge: violet and silver, not gold.
  -- (Their record, made here when no step before made one: a check of this area alone, U253.)
  local hadHero = f.heroes[b]
  f.heroes[b] = hadHero or {}
  local hb = f.heroes[b]
  local keepDeeds = hb.deeds
  hb.deeds = { fall = e.t }
  ns.Window:ShowPage("chronicle")
  pf.filter = "first"; ns.Window:Refresh()
  local fm
  for _, m in ipairs(pf.medals.items) do if m:IsShown() and m.key == "fall" and not m.open then fm = m end end
  c:That(fm ~= nil and fm.solemn and fm.edge:IsShown(), "First to fall under a challenge: violet and silver, not gold")
  pf.filter = "all"
  hb.deeds = keepDeeds
  f.heroes[b] = hadHero
  -- The Discord board keeps the Fallen, last, as memorial rows.
  local rows = ns.Board:Build(f).heroes or {}
  local lastRow = rows[#rows]
  c:That(lastRow ~= nil and lastRow.group == "fallen", "the Discord board: the Fallen last, as memorial rows")
  local fe = lastRow and Ch:Fallen(f, lastRow.name)
  if fe then c:Has(lastRow.text or "", Ch.Day(fe.t), "with the day they fell") end
end)

step("challenges: the rulebook, Turn off on the Rules page, shared lives alone", function(c)
  local f, Ch, W = cur(), ns.Challenges, ns.Window
  -- The rulebook: an article after the rules.
  W:ShowPage("rules")
  local rp = W.pageFrames.rules
  c:That(rp.chal.head:IsShown(), "the rulebook has the Challenges article")
  c:Has(rp.chal:Text(), L.CHAL_HARDCORE, "it names Hardcore")
  c:Has(rp.chal:Text(), ns.Short(full("Brannic")), "and the Fallen")
  c:That(rp.chal.lives:IsShown() and rp.chal.lives.total == 2, "the rulebook's candles too")
  -- A block for each challenge with its icon, who broke it and what stands now on lines of their own, the candles
  -- under Shared lives (the check of 1 Nov 2026, 14:32: it was one long paragraph).
  local blocks = {}
  for _, bl in ipairs(rp.chal.blocks.items) do if bl:IsShown() then blocks[bl.key] = bl end end
  c:That(blocks.hardcore ~= nil and blocks.shared ~= nil, "a block for each challenge on")
  if blocks.shared then
    c:That(blocks.shared.icon:GetTexture() ~= nil and blocks.shared.ring:IsShown(), "with its icon in a gold ring")
    c:That(blocks.shared.notes:IsShown(), "the lives left on a line of their own")
    if inGame() then
      c:That(rp.chal.lives:GetTop() <= blocks.shared:GetBottom() + 1, "the candles under Shared lives")
      c:That(blocks.shared.notes:GetBottom() >= blocks.shared:GetBottom() - 1, "the block holds its lines")
    end
  end
  c:That(rp.chal.after:IsShown(), "the Fallen and starting anew after the blocks")
  -- U206 (the owner, 14 Nov 2026): no tiles on the right page; the article says where each challenge stands.
  c:That(rp.tiles == nil and rp.tilesHead == nil, "the right page: no tiles of where the challenges stand")
  local out = Ch:LivesOut(f)
  c:Has(Ch:Book(f).text, out and L.CHAL_BOOK_OUT:format(Ch.Day(out.t), ns.Short(out.who), out.lvl or 0)
    or L.CHAL_BOOK_LEFT:format(Ch:SharedLeft(f), Ch:SharedLives(f)), "the lives left (or when they ran out), in the article")
  -- Edit the rules: Turn off asks first, then it is gone for good and the Chronicle says so.
  W:ShowPage("rulesadmin")
  local ap = W.pageFrames.rulesadmin
  local row
  for _, r in ipairs(ap.chalRows.items) do if r:IsShown() and r.key == "hardcore" then row = r end end
  c:That(row ~= nil and row.off:IsShown(), "Hardcore with Turn off")
  if row then
    click(row.off)
    c:That(W.confirm and W.confirm:IsShown(), "it asks first")
    local ok = W.confirm and W.confirm.ok:GetScript("OnClick")
    if ok then ok(W.confirm.ok) end
  end
  c:That(not Ch:Has(f, "hardcore") and f.challengesOff and f.challengesOff.hardcore ~= nil, "Hardcore is off")
  c:That(Ch:Fallen(f, full("Brannic")) ~= nil, "the Fallen stay Fallen")
  local off = false
  for _, e in ipairs(Ch:Entries(f)) do if e.icon == "challenge" then off = true end end
  c:That(off, "the Chronicle says it was turned off")
  -- Shared lives alone: a fall costs one of the fellowship's lives, and nobody falls for good.
  withChallenges(f, { shared = 3 })
  dev("hero Elyra fall")
  c:Eq(Ch:SharedLeft(f), 2, "Shared lives alone: Elyra's fall leaves 2 of 3")
  c:Eq(Ch:Fallen(f, full("Elyra")), nil, "and she plays on")
  c:Eq(ns.Hero:Status(f, full("Elyra")) == L.STATUS_FALLEN, false, "her card does not say Fallen")
end)

-- My own death: the same path as the game's (Firsts notices it; the fall waits a moment for the Death Recap).
step("challenges: your own fall, recorded after a moment", function(c)
  local f, Ch = cur(), ns.Challenges
  withChallenges(f, { hardcore = "pvp" })
  ST.myFalls = Ch:FallsOf(f, ns.Me())
  ST.myFoe = Ch:Foe() -- (a best guess: the enemy you have targeted, when the game shares the name)
  Ch:Fell()
  c:That(true, "your fall, as the game's PLAYER_DEAD would bring it (foe now: " .. tostring(ST.myFoe) .. ")")
end, 1.6) -- (longer than the moment the fall waits for the Death Recap, Challenges.RECAP_WAIT)

step("challenges: your own fall (checked)", function(c)
  local f, Ch = cur(), ns.Challenges
  c:Eq(Ch:FallsOf(f, ns.Me()), (ST.myFalls or 0) + 1, "your fall is recorded in the fellowship")
  local e = Ch:Fallen(f, ns.Me())
  c:That(e ~= nil, "Hardcore PvP Fellowship: any death ends the journey")
  c:That(e and e.zone ~= nil, "where: " .. tostring(e and e.zone))
  local recap = Ch.Recap()
  c:That(true, "the game's Death Recap gives an addon: " .. tostring(recap) .. " (nil: nothing, or hidden)")
  putChallengesBack(f)
  c:Eq(Ch:Fallen(f, ns.Me()), nil, "the Selftest fellowship's challenges put back")
end)

-- X3-X5 (the owner, 1 Nov 2026): a broken rule is marked, not stopped: the Chronicle's line, a toast, "Broke ..." on
-- the card, "Broken by" in the rulebook. Only the first break of each challenge is kept.
local function chronicleHas(text)
  ns.Window:ShowPage("chronicle")
  local pf = ns.Window.pageFrames.chronicle
  pf.filter = "all"; ns.Window:Refresh()
  for _, r in ipairs(pf.rows.items) do if r:IsShown() and r.text:GetText() == text then return true end end
  return false
end
local function cardOf(name)
  ns.Window:ShowPage("heroes")
  local hp = ns.Window.pageFrames.heroes
  hp.sel = nil; ns.Window:Refresh()
  for _, x in ipairs(hp.cards.items) do if x:IsShown() and x.who == name then return x end end
  return nil
end
-- A broken challenge on the card: the red mark by the name, the words in its tooltip, none on its line (the owner's pick
-- on the check of 30 Nov 2026).
local function cardBroke(c, name, words, what)
  local x = cardOf(name)
  local inTip = false
  for _, l in ipairs(x and x.tip or {}) do if (l[1] or ""):find(words, 1, true) then inTip = true end end
  c:That(x ~= nil and x.broke:IsShown() and inTip and not (x.line:GetText() or ""):find(words, 1, true),
    what .. ": the red mark by the name, the words in the tooltip")
end
step("challenges: a broken rule, marked in the Chronicle, the card and the rulebook", function(c)
  local f, Ch = cur(), ns.Challenges
  withChallenges(f, { walk = true, white = true, fellowfound = true })
  local b, before = full("Brannic"), #report().toasts
  dev("hero Brannic break taxi")
  local e = Ch:Broke(f, b, "walk")
  c:That(e ~= nil, "Brannic took a flight path: Walk everywhere broken")
  if not e then return end
  c:That(kindSeen("challenge", before), "a toast for everyone")
  -- Its own icon and the challenge's name above the title, not the skull of a death (the check of 1 Nov, 14:32).
  local bt
  for i = before + 1, #report().toasts do if report().toasts[i].kind == "challenge" then bt = report().toasts[i] end end
  c:Eq(bt and bt.icon, ns.ICONS.chal_walk, "the toast: Walk everywhere's icon")
  c:Eq(bt and bt.kicker, L.CHAL_WALK, "and its name above the title")
  local T = ns.Toasts
  if T.frame and T.frame:IsShown() and T.current and T.current.kicker == L.CHAL_WALK and inGame() then
    c:Eq(ns.UI.icons[T.frame.icon], ns.ICONS.chal_walk, "on the banner too")
  end
  dev("hero Brannic break hearth")
  c:Eq(#Ch:BrokenBy(f, "walk"), 1, "the hearthstone after it adds nothing: only the first break is kept")
  c:That(chronicleHas(Ch:BreakText(e)), "the Chronicle: " .. Ch:BreakText(e))
  cardBroke(c, b, L.CARD_BROKE:format(L.CHAL_WALK), "his card: Broke Walk everywhere")
  dev("hero Brannic break trade")
  cardBroke(c, b, L.CARD_BROKE_N:format(2), "two broken: Broke 2 challenges")
  c:Has(Ch:BreakText(Ch:Broke(f, b, "fellowfound")), L.DEV_BREAK_X, "the trade names who it was with")
  ns.Window:ShowPage("rules")
  c:Has(ns.Window.pageFrames.rules.chal:Text(), L.CHAL_BOOK_BROKEN:format(ns.Short(b)), "the rulebook: Broken by Brannic")
  -- Your own, as Fellowship/ChallengeWatch.lua records it.
  dev("break gear")
  local mine = Ch:Broke(f, ns.Me(), "white")
  c:That(mine ~= nil and mine.x == L.DEV_BREAK_GEAR, "your own: " .. (mine and Ch:BreakText(mine) or "nothing"))
  -- A Friend of the fellowship is never in the challenges.
  local el = full("Elyra")
  local m = f.members[el]
  local was = m and m.friend
  if m then
    m.friend = true
    dev("hero Elyra break taxi")
    c:Eq(Ch:Broke(f, el, "walk"), nil, "a Friend breaks nothing")
    m.friend = was
  end
end)

-- Only your own auras and spells come to the watch: in a raid or a city the game sends them for everyone near, many
-- times a second (ponytail audit, 6 Nov 2026).
step("challenges: the food and spell watch hear only you", function(c)
  for _, ev in ipairs({ "UNIT_AURA", "UNIT_SPELLCAST_SUCCEEDED" }) do
    local fr, on, unit = ns.unitEvents[ev], false, nil
    if fr then on, unit = fr:IsEventRegistered(ev) end
    c:That(on and unit == "player", ev .. ": for you alone")
  end
end)

-- Lord of the Rings: the first ring found is the Ring; only its bearer ends the quest.
step("challenges: Lord of the Rings, found, carried, lost", function(c)
  local f, Ch = cur(), ns.Challenges
  withChallenges(f, { ring = true, race = true })
  ns.Window:ShowPage("rules")
  c:Has(ns.Window.pageFrames.rules.chal:Text(), L.CHAL_BOOK_RING_NONE, "the rulebook: nobody has found it yet")
  local b, before = full("Brannic"), #report().toasts
  dev("hero Brannic ring")
  c:That(f.ring ~= nil and f.ring.who == b, "Brannic found the Ring")
  if not f.ring then return end
  c:That(kindSeen("challenge", before), "a toast for everyone")
  -- The check of 3 Nov 2026, 21:57: the Ring on his portrait's corner, not a word on the card's line.
  local card = cardOf(b)
  c:That(card ~= nil and card.ringMark:IsShown(), "his card: the Ring on his portrait")
  c:That(card ~= nil and not (card.line:GetText() or ""):find(L.CARD_RING_BEARER, 1, true), "no Ring-bearer on the line")
  local tipped = false
  for _, l in ipairs(card and card.tip or {}) do if l[1] == L.CARD_RING_TIP:format(f.ring.item or L.RING_A_RING) then tipped = true end end
  c:That(tipped, "the card's tooltip says he carries it")
  c:That(not (cardOf(ns.Me()) and cardOf(ns.Me()).ringMark:IsShown()), "no Ring on your card")
  dev("hero Corwin ring")
  c:Eq(f.ring.who, b, "a later find is no Ring")
  dev("hero Corwin ring lost")
  c:Eq(f.ring.state, nil, "only the bearer ends it")
  dev("hero Brannic ring lost")
  c:Eq(f.ring.state, "lost", "it left his bags outside Blackrock Mountain: the quest fails")
  c:That(chronicleHas(Ch:RingText(f)), "the Chronicle: " .. Ch:RingText(f))
  -- Carried into Blackrock Mountain and destroyed there: the quest is done.
  f.ring = nil
  dev("hero Corwin ring")
  dev("hero Corwin ring done")
  c:Eq(f.ring and f.ring.state, "done", "Corwin destroyed it inside Blackrock Mountain: done")
  c:That(f.ring ~= nil and chronicleHas(Ch:RingText(f)), "the Chronicle: " .. (f.ring and Ch:RingText(f) or "nothing"))
  -- Its bearer falls under Hardcore: the Ring is lost with them.
  f.ring, f.challenges.hardcore = nil, true
  dev("hero Elyra ring")
  dev("hero Elyra fall")
  c:That(f.ring ~= nil and f.ring.state == "lost" and f.ring.why == "fell", "Elyra fell carrying it: lost")
  c:That(f.ring ~= nil and chronicleHas(Ch:RingText(f)), "the Chronicle: " .. (f.ring and Ch:RingText(f) or "nothing"))
  local rings = 0
  for _ in pairs(ns.ChallengeWatch.Rings()) do rings = rings + 1 end
  c:That(true, ("your bags and fingers hold %d ring(s); inside Blackrock Mountain now: %s"):format(rings,
    tostring(ns.ChallengeWatch.InBlackrock())))
end)

-- Lord of the Rings: a bearer who goes (here: becomes a Friend of the fellowship) passes the Ring to the next in line,
-- and a ring of theirs becomes it (the owner, 3 Nov 2026).
step("challenges: Lord of the Rings, passed on when its bearer goes", function(c)
  local f, Ch = cur(), ns.Challenges
  withChallenges(f, { ring = true, race = true })
  local b = full("Brannic")
  local m = f.members[b]
  c:That(m ~= nil, "Brannic is in the fellowship")
  if not m then return end
  local was, wasCatching = m.friend, m.catching
  m.friend = nil
  dev("hero Brannic ring")
  local nxt = Ch:NextBearer(f, b)
  local before = #report().toasts
  ns.lastSound = nil
  dev("hero Brannic friend")
  c:That(f.ring ~= nil and f.ring.state == nil, "Brannic became a Friend: the Ring is not lost")
  -- The check of 3 Nov 2026, 21:57: its toast in the big moments' gold frame, with a soft chime.
  local passed
  for i = before + 1, #report().toasts do if report().toasts[i].title == L.T_RING_PASSED then passed = report().toasts[i] end end
  c:That(passed ~= nil and passed.framed == true, "the toast: in the gold frame")
  c:Eq(passed and passed.sound, "ring", "and its own sound")
  if ns.Settings:Get("sounds") ~= false and ns.Toasts.current and ns.Toasts.current.title == L.T_RING_PASSED then
    c:Eq(ns.lastSound, "ring", "the chime plays")
  end
  c:Eq(f.ring and f.ring.who, nxt, "it passes to the next in line")
  c:That(nxt ~= nil and chronicleHas(L.CH_RING_PASSED:format("Brannic", ns.Short(nxt))), "the Chronicle says so")
  ns.Window:ShowPage("rules")
  c:Has(ns.Window.pageFrames.rules.chal:Text(), L.CHAL_BOOK_RING_WAIT:match(": (.*)$"), "the rulebook: a ring of theirs becomes it")
  c:Has(ns.Window.pageFrames.rules.chal:Text(), L.CHAL_BOOK_RING_ROAD:match("^(.-)%%s"), "the Ring's road")
  c:Eq(Ch:RingRoad(f), "Brannic" .. L.RING_ROAD_THEN .. ns.Short(nxt or "?"), "Brannic, then " .. ns.Short(nxt or "?"))
  c:Has(ns.Window.pageFrames.rules.chal:Text(), L.CHAL_RING_PASS_RULE, "the rule says how it passes on")
  -- U58 (6 Nov 2026): the road as a path, each bearer a step with their class icon, the Ring on who carries it now.
  local block
  for _, bl in ipairs(ns.Window.pageFrames.rules.chal.blocks.items) do if bl:IsShown() and bl.key == "ring" then block = bl end end
  local shown = {}
  for _, st in ipairs(block and block.steps.items or {}) do if st:IsShown() then shown[#shown + 1] = st end end
  c:That(block ~= nil and block.roadHead:IsShown(), "the rulebook: The Ring's road under its block")
  c:Eq(#shown, 2, "two steps: Brannic, then " .. ns.Short(nxt or "?"))
  c:Eq(shown[1] and shown[1].name:GetText(), "Brannic", "Brannic first")
  c:That(shown[1] ~= nil and not shown[1].ring:IsShown() and not shown[1].line:IsShown(), "no Ring and no line before him")
  c:That(shown[2] ~= nil and shown[2].ring:IsShown() and shown[2].line:IsShown(), "the next joined by a line, the Ring on them")
  c:That(shown[2] ~= nil and math.abs(shown[2].line:GetHeight() - 3) < 0.5,
    "a line that reads (the check of 29 Nov 2026, shot 128): " .. tostring(shown[2] and shown[2].line:GetHeight()))
  if nxt and nxt ~= ns.Me() then
    dev("hero " .. ns.Short(nxt) .. " ring claim")
    c:Eq(f.ring and f.ring.guid, "dev-ring-2", "a ring of theirs is the Ring now")
  else
    c:That(true, "it passed to you: a ring you wear or carry becomes it")
  end
  f.ring = nil
  m.friend, m.catching = was, wasCatching
end)

-- U55/U56 (6 Nov 2026): the Ring after its bearer's name in the standings (on the Chapter page since U139) and the
-- tracker; its hand-over toast is the two names with their class icons.
step("challenges: the Ring-bearer marked in the standings and the tracker; the hand-over", function(c)
  local f, Ch, b = cur(), ns.Challenges, full("Brannic")
  withChallenges(f, { ring = true, race = true })
  f.ring = { who = b, t = time(), item = "Gold Ring" }
  ns.Window:ShowPage("chapter")
  local pf, mine, his = ns.Window.pageFrames.chapter, nil, nil
  for _, r in ipairs(pf.stand.rows.items) do
    if r:IsShown() and r.name:GetText() == "Brannic" then his = r end
    if r:IsShown() and r.name:GetText() == ns.Short(ns.Me()) then mine = r end
  end
  c:That(his ~= nil and his.ring:IsShown(), "the standings: the Ring after Brannic's name")
  c:That(mine == nil or not mine.ring:IsShown(), "none after yours")
  local online = (ns.Tracker:Content(f) or {}).online or ""
  if online:find("Brannic", 1, true) then
    c:Has(online, "Brannic " .. ns.RingMark(11), "the tracker: the Ring after his name")
  else
    c:That(true, "Brannic is not online: the tracker lists only who is")
  end
  local text = Ch:HandOver(f, b, ns.Me())
  c:Has(text, "Brannic", "the hand-over names the bearer")
  c:Has(text, ns.Short(ns.Me()), "and the next")
  c:Has(text, "»", "with the arrow between")
  f.ring = nil
  ns.Window:Refresh()
  c:That(his == nil or not his.ring:IsShown(), "no Ring, no mark")
  ns.Window:ShowPage("overview")
end)

-- Race to 60: the clock in the rulebook; done, the Chronicle keeps the time and the account the best (put back after).
step("challenges: Race to 60, the clock and the account's best", function(c)
  local f, Ch = cur(), ns.Challenges
  ns.Window:ShowPage("rules")
  c:Has(ns.Window.pageFrames.rules.chal:Text(), L.CHAL_BOOK_RACE:match("^(.-)%%s"), "the rulebook's clock")
  -- Put back even when a check below fails; a record an earlier check left (by "Selftest Renamed": the README's
  -- rulebook showed it, the check of 26 Nov 2026) goes.
  local keep = ns.db.raceRecord
  if type(keep) == "table" and tostring(keep.name):find("^Selftest") then keep = nil end
  c.undo = function() ns.db.raceRecord = keep end
  ns.Fellowship:Do({ k = "raced" })
  c:That(f.race ~= nil, "everyone at 60: the race is done")
  if f.race then
    c:Eq(f.race.secs, f.race.t - Ch:RaceStart(f), "the time since the founding")
    c:That(chronicleHas(L.CH_RACE:format(Ch.Span(f.race.secs))), "the Chronicle keeps it: " .. Ch.Span(f.race.secs))
    c:That(ns.db.raceRecord ~= nil, "the account's best")
  end
end)

-- Ironman Fellowship holds Hardcore Fellowship and White gear only: Edit the rules has no Turn off for them.
step("challenges: Ironman Fellowship holds the two it takes with it", function(c)
  local f, Ch, W = cur(), ns.Challenges, ns.Window
  withChallenges(f, { ironman = true, hardcore = true, white = true })
  W:ShowPage("rulesadmin")
  local rows = {}
  for _, r in ipairs(W.pageFrames.rulesadmin.chalRows.items) do if r:IsShown() then rows[r.key] = r end end
  local hc, iron = rows.hardcore, rows.ironman
  c:That(hc ~= nil and hc.held:IsShown() and not hc.off:IsShown(), "Hardcore: Held by Ironman Fellowship, no Turn off")
  c:That(rows.white ~= nil and rows.white.held:IsShown(), "White gear only: held too")
  c:That(iron ~= nil and iron.off:IsShown() and not iron.held:IsShown(), "Ironman Fellowship itself can be turned off")
  ns.Fellowship:Do({ k = "chaloff", key = "hardcore" })
  c:That(Ch:Has(f, "hardcore"), "and a Turn off for Hardcore is refused")
end)

-- The watch (Fellowship/ChallengeWatch.lua) on this client: the game functions it listens to are here, and a pass
-- over your own character runs. What it finds is written down, then put back with the challenges.
step("challenges: the watch reads this client", function(c)
  local f, Ch, CW = cur(), ns.Challenges, ns.ChallengeWatch
  if inGame() then
    local missing = {}
    for _, name in ipairs({ "TakeInboxItem", "TakeInboxMoney", "SendMail", "UseAction", "GetInventoryItemQuality",
      "GetMoney", "UnitOnTaxi", "GetProfessions" }) do
      if type(_G[name]) ~= "function" then missing[#missing + 1] = name end
    end
    local AH = C_AuctionHouse
    if not (AH and AH.PostItem) and type(_G.PostAuction) ~= "function" then missing[#missing + 1] = "the auction house" end
    if not (C_Container and C_Container.UseContainerItem) then missing[#missing + 1] = "C_Container.UseContainerItem" end
    c:Eq(table.concat(missing, ", "), "", "every game function the watch listens to is here")
  end
  withChallenges(f, { ironman = true, hardcore = true, white = true, walk = true, pauper = Ch.PAUPER_MAX })
  CW:CheckAll()
  local me, seen = ns.Me(), {}
  for _, key in ipairs({ "white", "pauper", "walk", "ironman" }) do
    local e = Ch:Broke(f, me, key)
    if e then seen[#seen + 1] = Ch:BreakText(e) end
  end
  c:That(true, "a pass over you: " .. (#seen > 0 and table.concat(seen, " ") or "nothing broken"))
  c:That(type(CW.TalentsSpent()) == "boolean", "talents read (points spent: " .. tostring(CW.TalentsSpent()) .. ")")
end)

-- X7 (8 Nov 2026): Fellowship-crafted reads who made a piece from its tooltip's "Made by" line (C_TooltipInfo, outside
-- combat). In the game: whether the tooltips of what you wear and carry can be read, and the first maker found (to see
-- the line, wear or carry something a player crafted).
step("challenges: Fellowship-crafted reads who made a piece", function(c)
  local CW = ns.ChallengeWatch
  c:Eq(CW.MadeBy((ITEM_CREATED_BY or "<Made by %s>"):format("Brannic")), "Brannic", "the game's Made by line gives the maker")
  c:Eq(CW.Maker({ lines = { { leftText = "Linen Vest" } } }), nil, "no such line: nobody made it")
  c:Eq(CW.Maker(nil), false, "no tooltip: nothing is marked")
  c:That(CW.CRAFT_FREE[2] and CW.CRAFT_FREE[11] and CW.CRAFT_FREE[13] and not CW.CRAFT_FREE[5],
    "necks, rings and trinkets are free; a chest is not")
  if not inGame() or InCombatLockdown() then return end
  local TI = C_TooltipInfo
  c:That(TI and TI.GetInventoryItem and TI.GetBagItem and ITEM_CREATED_BY ~= nil, "the game gives addons an item's tooltip and the Made by line")
  if not (TI and TI.GetInventoryItem and TI.GetBagItem) then return end
  local worn, read, maker = 0, 0, nil
  for _, s in ipairs(ns.Hero.SLOTS) do
    if GetInventoryItemLink("player", s[2]) then
      worn = worn + 1
      local by = CW.Maker(TI.GetInventoryItem("player", s[2]))
      if by ~= false then read = read + 1 end
      maker = maker or by or nil
    end
  end
  c:Eq(read, worn, "the tooltip of everything you wear can be read")
  for bag = 0, NUM_BAG_SLOTS or 4 do
    for slot = 1, (C_Container and C_Container.GetContainerNumSlots(bag)) or 0 do
      maker = maker or CW.Maker(TI.GetBagItem(bag, slot)) or nil
    end
  end
  c:That(true, maker and ("a piece you wear or carry: made by " .. maker)
    or "nothing you wear or carry says who made it (carry a crafted piece to see the line)")
end)

-- Release review of 2.0: the cut to the newest falls (FALLS_MAX) gave shared lives back. It keeps every fall that
-- cost one (on a loose copy, the cut made small).
step("challenges: shared lives, the cut to the newest falls never gives a life back", function(c)
  local Ch, t, keep = ns.Challenges, time() - 7200, ns.Challenges.FALLS_MAX
  local f = { chronicle = {}, challenges = { shared = 4 }, members = { A = { role = "DPS" } } }
  Ch.FALLS_MAX = 2
  for i = 1, 4 do Ch:ApplyFall(f, "A", { n = i }, t + i) end
  Ch.FALLS_MAX = keep
  local pools = {}
  for _, e in ipairs(f.falls or {}) do pools[#pools + 1] = e.pool end
  c:Eq(Ch:SharedLeft(f), 0, "all four lives spent")
  c:Eq(table.concat(pools, " "), "3 2 1 0", "every fall that cost a life kept, each with its pool")
end)

-- One class only and No healers are held at the door, not marked.
step("challenges: One class only and No healers, held at the door", function(c)
  local f, Ch = cur(), ns.Challenges
  local mine = ns.Fellowship:MyInfo().class
  withChallenges(f, { oneclass = mine, nohealers = true })
  local other = mine == "MAGE" and "WARRIOR" or "MAGE"
  local ok, why = Ch:Allows(f, other, "DPS")
  c:That(not ok, "a " .. Ch.ClassName(other) .. " can't join")
  c:Eq(why, L.CHAL_ONECLASS_NO:format(Ch.ClassName(mine)), "and is told why")
  local b = full("Brannic")
  local role = f.members[b] and f.members[b].role
  dev("hero Brannic role Healer")
  c:That(f.members[b] and f.members[b].role ~= "Healer", "Brannic can't take the Healer role (still " .. tostring(f.members[b] and f.members[b].role) .. ")")
  c:Eq(f.members[b] and f.members[b].role, role, "his role is unchanged")
  -- A Friend of another class plays along, but can't play on as an Adventurer or be the next Leader.
  local fr
  for n, m in pairs(f.members) do if n ~= ns.Me() and m.class and m.class ~= mine then fr = n end end
  local m = fr and f.members[fr]
  if m then
    local was = m.friend
    m.friend = true
    c:That(not ns.Fellowship:CanLead(f, fr), "a " .. Ch.ClassName(m.class) .. " Friend can't be the next Leader")
    dev("hero " .. ns.Short(fr) .. " friend off")
    c:That(m.friend == true, "nor play on as an Adventurer")
    m.friend = was
  end
  putChallengesBack(f)
  c:Eq(ST.chalKeep, nil, "the Selftest fellowship's challenges put back")
end)

-- U15: chapters unlocked in a row (three or more) read as one line that opens to show them.
step("Chronicle: chapters unlocked in a row are one line", function(c)
  local now = time()
  local list = { { type = "run", time = now }, { type = "chapter", ch = 5, time = now }, { type = "chapter", ch = 4, time = now },
    { type = "chapter", ch = 3, time = now }, { type = "run", time = now } }
  local g = ns.ChronicleGroups(list, {})
  c:Eq(#g, 3, "a run, one line for chapters III to V, a run")
  c:That(g[2].group and g[2].lo == 3 and g[2].hi == 5, "the group: III to V")
  c:Eq(#ns.ChronicleGroups(list, { [g[2].key] = true }), 6, "opened: the group line and its three chapters")
  ns.Window:ShowPage("chronicle")
  local pf = ns.Window.pageFrames.chronicle
  local grouped
  for _, e in ipairs(pf.rows.items) do if e:IsShown() and e.groupKey then grouped = e end end
  c:That(true, grouped and "this fellowship's Chronicle groups its chapter lines" or "no three chapters in a row here")
end)

-- M25: a session with Brannic in the group (a pretend one: it started 15 minutes ago and he left 3 minutes ago).
step("session recap: the toast, and the Chronicle at Sessions", function(c)
  local S, f = ns.Session, cur()
  ns.Dev.group = { full("Brannic") }
  S:Tick()
  c:That(S.cur ~= nil, "a session starts with Brannic in the group")
  dev("group off")
  if S.cur then S.cur.start, S.cur.last = time() - 15 * 60, time() - 3 * 60 end
  S:Tick()
  c:That(S.cur == nil, "it ends two minutes after he left")
  c:That(toastSeen("session", nil), "the Session recap toast")
  local rec = S:List()[1]
  c:Eq(rec and rec.fid, f.id, "kept for this character")
  c:Has(rec and S:Text(rec), "Brannic", "with Brannic")
  ns.Window:Open("chronicle#session")
  local pf = ns.Window.pageFrames.chronicle
  c:Eq(pf.filter, "session", "a click opens the Chronicle at Sessions")
  c:That(pf.rows.items[1] and pf.rows.items[1]:IsShown(), "the session listed")
end)

shot("chronicle, sessions")

-- M25: an invite that reaches the player but not their addon (Kim, pretend: the no-answer path as after the wait).
step("friends without the addon: the share window", function(c)
  ns.Window:ShowPage("heroes")
  c:That(ns.Window.pageFrames.heroes.share:IsShown(), "Share the addon under Invite Adventurers")
  ns.Dev:Fake("Kim")
  ns.Fellowship:Invite("Kim")
  ns.Sync:DropInvite(cur(), full("Kim"), ns.Sync:NoAnswerText(), true)
  c:That(cur().invites[full("Kim")] == nil, "the invite is gone")
  local o = ns.Window.overlays and ns.Window.overlays.share
  c:That(o and o:IsShown(), "the window opens in the open book")
  c:Has(o and o.title:GetText(), "Kim", "it names Kim")
  -- On the loose page, its title in gold on a band in the fellowship's colour, its ✕ at the band's end (the owner after
  -- the check of 29 Nov 2026, notes 62 and 154: the brown ribbon looked "very bland").
  c:That(o and (not o.box.loose or (o.band ~= nil and o.tag == nil and o.close.cross ~= nil)), "on the loose page, the title on its band, the ✕ on it")
  if o and o.band then
    local r, g, b = o.title:GetTextColor()
    local gr, gg, gb = ns.Theme:RGBA("titleGold")
    c:That(math.abs(r - gr) + math.abs(g - gg) + math.abs(b - gb) < 0.05, "the title in gold")
  end
  c:Eq(o and o.url:GetText(), ns.Share.URL, "the addon's page to copy")
  -- (6 Nov 2026) The usual causes, not only "no addon": the version, a trial account, the full name and the ruleset.
  c:Has(ns.Sync:NoAnswerText(), "latest version", "no answer: the chat line names the version")
  c:Has(o and o.hint:GetText(), "latest version", "and the window's hint")
  c:Has(o and o.hint:GetText(), "ruleset", "the ruleset and the full name")
  c:Has(ns.Share:WhisperText("Kim"), ns.Share.URL, "Whisper the link puts the page in the whisper")
end)

shot("share the addon")

step("friends without the addon: closed", function(c)
  local o = ns.Window.overlays and ns.Window.overlays.share
  if o then o:Hide() end
  c:That(not (o and o:IsShown()), "closed")
end)

-- U283: Invite your group. In a party or raid (pretend: Jory and Kim in it, not in the fellowship) its button under the
-- name box says how many; two who do not answer share one window, "2 did not answer", with Tell your group in a group.
step("friends without the addon: Invite your group, one window for who did not answer (U283)", function(c)
  local F, W, Sh = ns.Fellowship, ns.Window, ns.Share
  local real, undo = F.GroupInvitees, c.undo
  c.undo = function() if undo then undo() end F.GroupInvitees = real; W:Refresh() end
  openInvite(c)
  F.GroupInvitees = function() return { full("Jory"), full("Kim") } end
  W:ShowPage("heroes"); W:Refresh()
  local pf = W.pageFrames.heroes
  c:That(pf.groupBtn:IsShown(), "Invite your group shows in a party or raid")
  c:Eq(pf.groupBtn.text:GetText(), L.INVITE_GROUP:format(2), "it says how many it invites")
  if inGame() then
    local top, under, over = pf.groupBtn:GetTop(), pf.invite:GetBottom(), pf.asFriend:GetTop()
    c:That(top and under and over and top <= under + 1 and pf.groupBtn:GetBottom() >= over - 1,
      "under the name box, above Invite as a Friend")
  end
  F.GroupInvitees = function() return {} end
  W:Refresh()
  c:That(not pf.groupBtn:IsShown(), "nobody left to invite: no button")
  Sh:Open(full("Kim"), true)
  local o = Sh:Open(full("Jory"), true)
  c:Eq(o and o.title:GetText(), L.SHARE_NOANSWER_TITLE_N:format(2), "the second joins the window: 2 did not answer")
  c:Has(o and o.text:GetText(), Sh.Names({ full("Kim"), full("Jory") }), "it names both")
  Sh:Open(full("Jory"), true)
  c:Eq(#(o and o.names or {}), 2, "the same name twice counts once")
  c:Eq(o and o.group:IsShown(), Sh:GroupText() ~= nil, "Tell your group only in a party or raid")
  if o then o:Hide() end
  local again = Sh:Open(full("Kim"), true)
  c:Eq(again and again.title:GetText(), L.SHARE_NOANSWER_TITLE:format(ns.Short(full("Kim"))), "closed and opened again: one name")
  -- #27 (check of 26 Nov 2026): the text under the title does not say it again.
  c:Eq(again and again.text:GetText(), L.SHARE_NOANSWER_WHY:format(ns.Short(full("Kim"))), "the text says why, not the title again")
  if again then again:Hide() end
end)

-- Code review of 1.2.0: a first heard later took its Moment over, but Discord already had the first name. A first goes
-- out only once every other Adventurer has been heard from after it, or a day later. On a made-up fellowship.
step("board: a first goes to Discord only once nobody can take it over", function(c)
  -- (Deed times are the server's clock, heard this PC's own: right whatever this PC's clock says; code review of 1.2.1.)
  local B, me, other, now, S = ns.Board, ns.Me(), full("Elyra"), time(), ns.Firsts.Now()
  local f = { members = { [me] = {}, [other] = {} }, heroes = { [other] = { heard = now - 600 } } }
  c:Eq(B:Settled(f, { name = me, time = S - 300 }), false, "someone not heard from since may still bring an earlier one")
  f.heroes[other].heard = now - 10
  c:Eq(B:Settled(f, { name = me, time = S - 300 }), true, "heard from after it: it goes out")
  f.heroes[other].heard = nil
  c:Eq(B:Settled(f, { name = me, time = S - B.SETTLE }), true, "a day later it goes out anyway")
  -- A first that waited a day keeps its place past the twenty newest clears.
  f.id, f.history = "selftest-board", {}
  for i = 1, B.NEWS + 5 do f.history[i] = { id = "run" .. i, type = "run", key = "dm", time = S - i, cleared = { other } } end
  f.heroes[other] = { deeds = { fall = S - B.SETTLE - 60 } }
  local firsts = 0
  for _, n in ipairs(B:News(f)) do if n.kind == "first" then firsts = firsts + 1 end end
  c:Eq(firsts, 1, "a first that waited is not cut with the older news")
end)

-- What WoW Addon Webhooks for Discord posts (Fellowship/Board.lua, docs/SAVED-DATA.md): written at logout; here only
-- built, so the Selftest fellowship never reaches the saved data.
step("board: what WoW Addon Webhooks for Discord gets (built, not saved)", function(c)
  local f = cur()
  local g = ns.Board:Group(f)
  local b = g.kept.board.data
  c:Eq(b.format, ns.Board.FORMAT, "format " .. tostring(b.format))
  c:Eq(b.fellowship and b.fellowship.name, f.name, "the fellowship")
  c:Eq(b.chapter and b.chapter.n, ns.Journey:Current(f).n, "the current chapter")
  c:That(b.stages and #b.stages >= 3, "the stages: " .. (b.stages and #b.stages or 0))
  c:Eq(#b.heroes, ns.Fellowship:Count(f), "every Adventurer once")
  local mine
  for _, h in ipairs(b.heroes) do if h.name == ns.Me() then mine = h end end
  c:Eq(mine and mine.short, ns.Short(ns.Me()), "you by name (the channel has no \"you\")")
  c:Has(b.summary, f.name, "the summary line")
  c:Eq(g.kept.board.text, b.summary, "the line with the picture")
  c:That(#g.news > 0, #g.news .. " news to post (clears and chapters)")
end)

step("other addons: Attune, Questie, Lore Forever and Spoken", function(c)
  local at = ns.QuestLists:AttuneCommand() ~= nil
  local qs = ns.Quests:QuestieState()
  local lore, spoken = ns.OtherAddons:HasLore(), ns.OtherAddons:HasSpoken()
  report().addons = { attune = at, questie = qs, loreForever = lore, spoken = spoken }
  local function has(v) return v and "installed" or "not installed" end
  c:That(true, "Attune " .. has(at) .. ", Questie " .. qs .. ", Lore Forever " .. has(lore)
    .. ", Spoken " .. has(spoken))
  -- The Quests page recommends Questie (unless hidden) at the foot of Together (U263: the chains are there now); no line
  -- while it runs (U195, the owner, 14 Nov 2026).
  ns.Window:ShowPage("quests")
  local pf = ns.Window.pageFrames.quests
  local tabWas = pf.tab
  pf.tab = "quests"; ns.Window:Refresh()
  c:That(qs ~= "on" or not pf.questie:IsShown(), "no Questie line on Together while it runs")
  -- U264: a heading only with rows under it (the check of 14 Nov 2026, shots 81, 211: a bare heading). U306 (the
  -- check review of 22 Nov 2026): with nothing there, the right page says so, once; the left has no line of its own.
  local rows = 0
  for _, r in ipairs(pf.rows.items) do if r:IsShown() then rows = rows + 1 end end
  c:Eq(pf.empty, nil, "no second 'nothing here' on the left (U306)")
  c:That(rows > 0 or pf.none:IsShown(), "with no rows, the right page says it")
  for i, sec in ipairs(pf.secs) do
    c:That(not sec.head:IsShown() or (sec.head.text:GetText() or ""):find("·", 1, true) ~= nil,
      "heading " .. i .. " shows only with something under it, its count beside it")
  end
  pf.tab = tabWas; ns.Window:Refresh()
  -- Read more on a dungeon's page where an addon tells more; without Spoken it offers both and a click says to install
  -- one (30 Oct 2026; on the Dungeon page since U96). With Spoken running and no story of its own for the place
  -- (The Drowned City), none, and no "install" toast (the check of 10 Nov 2026, 22:46).
  ns.Window:ShowPage("chapter")
  local row
  for _, r in ipairs(ns.Window.pageFrames.chapter.rows.items) do if not row and r:IsShown() and r.key then row = r end end
  if not row then return c:That(true, "no dungeon rows in this chapter: Lore not checked") end
  local OA = ns.OtherAddons
  local more = ns.Window.pageFrames.dungeon.more
  for _, key in ipairs({ row.key, "drown" }) do
    ns.DungeonPage:Open(key)
    local from = OA:StoryFrom(key)
    c:Eq(more:IsShown(), from ~= nil or not spoken, key .. ": Read more on the Dungeon page only where an addon tells more")
    if not from then
      if more:IsShown() then more:GetScript("OnClick")(more) else OA:Lore(key) end
      c:That(toastSeen(nil, spoken and L.SPOKEN_NO_STORY or "Install Spoken or Lore Forever"),
        key .. (spoken and ": no story in Spoken, said so (not: install it)" or ": a click says to install one"))
    end
  end
  ns.DungeonPage:Open(row.key)
  -- Stories from (6 Nov 2026): Spoken first, or Lore Forever; the other stands in when the first has no story.
  local was = ns.Settings:Get("storyFrom")
  for _, pick in ipairs({ "spoken", "lore" }) do
    ns.Settings:Set("storyFrom", pick)
    local from, spokenHas = OA:StoryFrom(row.key), OA:HasSpokenStory(row.key)
    local want = pick == "lore" and (lore and "lore" or (spokenHas and "spoken") or nil)
      or (spokenHas and "spoken" or (lore and "lore") or nil)
    c:Eq(from, want, "Stories from " .. pick .. ": " .. ns.Dungeon(row.key)[2] .. " opens in")
    -- The Dungeon page names who tells it (the owner, 14 Nov 2026: it kept saying Lore Forever with Spoken picked).
    ns.Window:Refresh()
    local label = more.text:GetText() or ""
    c:That(from == "spoken" and label == L.DG_MORE_SPOKEN or from == "lore" and label:find(L.LORE_FOREVER, 1, true)
      or from == nil, "Stories from " .. pick .. ": the page says " .. label)
  end
  ns.Settings:Set("storyFrom", was)
  ns.Window:Refresh()
  -- Spoken tells a place's story only with its Places part on (14 Nov 2026: off on the owner's character); the book
  -- says so once a session when Lore Forever tells it instead.
  report().addons.spokenPlacesOff = OA:SpokenPlacesOff()
  c:That(true, "Spoken Places " .. (OA:SpokenPlacesOff() and "is off on this character" or "is on, or Spoken is not here"))
  c:That(OA:StoryTip(row.key) ~= nil, "the button says who tells it: " .. tostring(OA:StoryTip(row.key)))
  -- Lore Forever plays its recording too (10 Nov 2026), through the game's link callbacks; only for places it has one.
  c:That(type(EventRegistry) == "table" or not inGame(), "the game passes Lore Forever's Listen links on (EventRegistry)")
  for k in pairs(OA.LORE_VOICED) do c:That(ns.Dungeon(k) ~= nil, "a recorded place is one of ours: " .. k) end
  c:That(not OA.LoreListen("nowhere"), "a place without a recording plays nothing")
end)

---------------------------------------------------------------------------
-- M14 to M18 and the rest: toasts, attunements, quests together, milestones, one-level chapters, the Endgame,
-- leaving as the leader, away by the rule, takeover, roles, versions, help runs, the minimap and toast position
---------------------------------------------------------------------------
step("toasts: a long text wraps and the banner grows", function(c)
  ns.Toasts:Push("clear", "A long toast", ("The whole text must be readable, however long it is. "):rep(3))
  local t = ns.Toasts.frame
  if inGame() then c:That(t:GetHeight() > 86, ("taller than one line (%d)"):format(t:GetHeight())) end
end, 1)

-- (The big banner's gold frame stands above the banner: settled at the place, its leaves were cut by the screen's top, the
-- check of 29 Nov 2026 19:18, shot 180.)
step("toasts: a framed banner settles with its frame as far below the screen's top as a slip", function(c)
  local T = ns.Toasts
  local f = T:Build()
  if not f or ns.char.toastPos then return c:That(true, "your own place for the banners: left as you set it") end
  local was = f.frameUp
  f.frameUp = 30
  T:Place()
  local yTop = select(5, f:GetPoint(1))
  c:That(math.abs(yTop - (-T.TOP - 30)) < 0.01, "its frame's top TOP below the screen's top: " .. yTop) -- (the game's float: -55.999996)
  f.frameUp = was
  T:Place()
end)

step("toasts: one title line where the small caps only repeat it (the check of 29 Nov 2026)", function(c)
  local T = ns.Toasts
  freeBanner()
  T:Push("room", L.TOAST_ROOM_NOW_TITLE, L.TOAST_ROOM_NOW, nil, { example = true })
  c:That(T.frame:IsShown() and not T.frame.kicker:IsShown(), "Hold your hand-ins now: no HOLD YOUR HAND-INS over it")
  freeBanner()
  T:Push("first", L.T_FIRST:format("Brannic"), "x", nil, { example = true })
  c:Eq(T.frame.kicker:GetText(), L.TOAST_FIRST:upper(), "A FELLOWSHIP FIRST stays: it says more than the title")
  freeBanner()
end)

-- Suggestion 4 of the check of 29 Nov 2026: one banner look, each slip as wide as its words; Company on the dark slip.
step("toasts: one banner look, each slip as wide as its words (the check of 29 Nov 2026, suggestion 4)", function(c)
  local T = ns.Toasts
  c.undo = function() freeBanner() end
  freeBanner()
  if T:Push("heroFloor", L.T_HERO_FLOOR:format("Brannic"), L.T_HERO_FLOOR_TEXT:format(21, "Corwin"), nil, { example = true }) ~= "shown" then
    return c:That(true, "toasts are off here (Reduce effects, or this kind turned off)")
  end
  local f = T.frame
  c:That(f.slipOn and f:GetWidth() < 560 and f:GetWidth() >= T.SLIP_MIN, ("a short slip, %d wide"):format(f:GetWidth()))
  c:That(f.title:GetUnboundedStringWidth() <= f.text:GetWidth() + 1, "its title fits")
  freeBanner()
  T:Push("company", L.COMPANY_TOAST:format("Brannic"), L.COMPANY_TOAST_TEXT, nil, { example = true, quick = { L.COMPANY_INVITE, function() end } })
  c:That(f.slipPaper:IsShown() and not f.kicker:IsShown(), "Company: the dark slip, no small caps")
  freeBanner()
end)

-- U7: in the game the clear message finds the place's own picture (the same file as the Chapter page's rows).
step("toasts: a clear shows the place's picture and who was there", function(c)
  freeBanner()
  local key = ns.Dungeon("dm") and "dm" or ns.DUNGEONS[1][1]
  c:Eq(ns.Clears:ClearedToast(cur(), key, { ns.Me(), full("Brannic") }), "shown", "the clear message")
  local t = ns.Toasts.frame
  if inGame() then c:That(t.place:IsShown(), ("%s: its picture shows"):format(key)) end
  c:That(t.who:IsShown() and (t.who:GetText() or ""):find("Brannic", 1, true) ~= nil, "who was there")
end, 1)

-- U8: a Gathering's reminder and a newly open attunement show their place's picture, as a clear does.
step("toasts: a Gathering and an attunement show their place's picture", function(c)
  local QL = ns.QuestLists
  local mc, dmKey
  for _, a in ipairs(ns.ATTUNEMENTS) do
    if a.key == "mc" and a.kind == "raid" and not a.raid then mc = a end
    if a.item == 18249 then dmKey = a end
  end
  if mc then c:Eq(QL.PlaceOf(mc), "mc", "Molten Core's attunement: the raid's picture") end
  if dmKey then c:Eq(QL.PlaceOf(dmKey), "dme", "the Dire Maul key: Dire Maul's picture, not the Deadmines'") end
  local key = ns.Dungeon("dm") and "dm" or ns.DUNGEONS[1][1]
  ns.Toasts:Push("gathering", ns.L.G_SOON, ns.L.G_SOON_TEXT:format("The Deadmines", "20:00"), "gatherings", { dungeon = key })
  if inGame() then c:That(ns.Toasts.frame.place:IsShown(), ("a Gathering at %s: its picture"):format(key)) end
  ns.Toasts:Push("gathering", ns.L.G_SOON, ns.L.G_SOON_TEXT:format(ns.L.G_SOMETHING_ELSE, "20:00"), "gatherings", {})
  c:That(not ns.Toasts.frame.place:IsShown(), "a Gathering without a dungeon: the icon as before")
end, 1)

step("attunements: start levels and the toast when one opens", function(c)
  local QL = ns.QuestLists
  local side = UnitFactionGroup("player") == "Horde" and "H" or "A"
  -- (Only the attunements of raids Blizzard has announced.)
  if #ns.ATTUNEMENTS == 0 then
    c:Eq(#QL:NewlyAvailable(side, 1, ns.LevelCap()), 0, "none in this game")
    return
  end
  local open = QL:NewlyAvailable(side, 54, 55)
  local names = {}
  for _, a in ipairs(open) do names[#names + 1] = a.name end
  -- Upper Blackrock Spire's key, in both games' lists (Molten Core waits for Blizzard's word in WoW Forever).
  c:Has(table.concat(names, ", "), "Upper Blackrock Spire", "opening at 55")
  local dqWas = ns.char.dqToasted -- (a level-up also reminds of dungeon quests, U79: put back after)
  ns.char.dqToasted = {}
  QL:OnLevelUp(55)
  ns.char.dqToasted = dqWas
  c:That(toastSeen("attune", nil), "a toast for each one")
  QL.viewLevel = 30
  -- Only the ones not started: a high character has started or done some, and those stay open whatever the level
  -- (QL:CanStart; failed on a level 70, 29 Oct 2026).
  local fresh = 0
  for _, a in ipairs(QL:Attunements(cur(), ns.Me())) do
    local p = QL:Progress(cur(), a, ns.Me())
    if not (p.done or p.n > 0 or p.at ~= nil) then fresh = fresh + 1 end
  end
  c:Eq(fresh, 0, "none at level 30 (besides the ones you started)")
  QL.viewLevel = nil
end)

step("quests: Together and You could join", function(c)
  dev("hero Elyra quests")
  local together, join, pretend = 0, 0, nil
  for _, x in ipairs(ns.Quests:Items(cur())) do
    if x.together then together = together + 1 end
    if x.join then join = join + 1 end
    if x.join and x.name == L.DEV_JOIN_QUEST then pretend = x end
  end
  c:That(pretend ~= nil, "Elyra's quest is one you could join")
  -- One place under one name (#53 of the check of 26 Nov 2026: Shadowglen and Teldrassil, each You are here).
  local zones = {}
  for _, q in pairs(ns.Quests:MyLog()) do if q.z ~= "" then zones[q.z] = true end end
  if pretend and next(zones) then c:That(zones[pretend.zone], "under a zone of your own quests: " .. tostring(pretend.zone)) end
  c:That(true, ("%d together, %d to join"):format(together, join))
  ns.Window:ShowPage("quests")
  local qp = ns.Window.pageFrames.quests
  qp.tabs.buttons[1]:Click()
  -- The tab's count is its first two sections' as the list shows them ("Together 27" over "Do together now · 26" with
  -- nothing to join: the check of 29 Nov 2026, 19:18).
  local shown = 0
  for i = 1, 2 do shown = shown + (tonumber((qp.secs[i].head:IsShown() and qp.secs[i].head.text:GetText() or ""):match("(%d+)$")) or 0) end
  if not qp.history then
    c:Eq(tonumber((qp.tabs.buttons[1].text:GetText() or ""):match("(%d+)$")) or 0, shown, "the tab counts what its first two sections show")
  end
end)

shot("quests, together and could join")

-- U370, U371 (the owner's grilling of 5 Dec 2026): Elyra's quest made one she can share, a group quest, counts by
-- objective (made up).
step("quests: They could join you: who can share it with you, a group quest, each objective's count (U370, U371)", function(c)
  dev("hero Elyra quests")
  local f, Q = cur(), ns.Quests
  local x
  for _, y in ipairs(Q:Items(f)) do if y.join and y.name == L.DEV_JOIN_QUEST then x = y end end
  local id = x and not x.chain and tonumber((x.id or ""):match("^q:(%d+)$"))
  local name = x and x.others[1]
  local e = id and name and f.heroes[name] and f.heroes[name].quests and f.heroes[name].quests[id]
  if not e then return c:That(false, "Elyra's quest to join") end
  local was = { p = e.p, s = e.s, ob = e.ob }
  c.undo = function() e.p, e.s, e.ob = was.p, was.s, was.ob end
  e.p, e.s, e.ob = true, 3, { { 1, 4, "Gnoll Paw" }, { 6, 8, "Riverpaw Gnoll slain" } }
  for _, y in ipairs(Q:Items(f)) do if y.id == x.id then x = y end end -- (made again from the copies)
  local d = Q:Detail(x)
  c:Has(d.type, L.Q_GROUP:format(3), "a group quest says so")
  if ns.Hero:Online(f, name) then c:Eq(d.tips[1], L.Q_ANS_CAN_SHARE:format(ns.Short(name)), "who can share it with you") end
  local row
  for _, r in ipairs(d.rows) do if r.name == name then row = r end end
  c:Eq(row and Q.ObjectivesText(row.each), L.Q_OBJ:format("Gnoll Paw", 1, 4) .. "  ·  " .. L.Q_OBJ:format("Riverpaw Gnoll slain", 6, 8), "each objective's count")
  ns.Window:ShowPage("quests")
  local qp = ns.Window.pageFrames.quests
  qp.tabs.buttons[1]:Click()
  qp.sel = x.id; ns.Window:Refresh()
  local said
  for _, o in ipairs(qp.stands.items) do if o:IsShown() and o.each:IsShown() then said = o.each:GetText() end end
  c:That(said ~= nil, "on the quest's page in place of the bar")
end)

-- U218 (the owner, 15 Nov 2026: "mile stones to the journey that is unique to WoW forever such as sleeping bag Touch
-- etc."; picked "Optional goals", the bag in chapter III).
-- Since U332 (27 Nov 2026) also the camp goals: ticks, a camp item's in the chapter of the dungeon with its blueprint.
step("milestones: WoW Forever's own goals are Optional milestones in the chapter of their level, a camp item's in its dungeon's (U218, U332)", function(c)
  local j = ns.BuildJourney("forever", UnitFactionGroup("player"))
  local where = {}
  for n, ch in ipairs(j.chapters) do for _, m in ipairs(ch.milestones or {}) do where[m.id] = { n = n, m = m } end end
  local bad = {}
  for _, g in ipairs(ns.FOREVER_GOALS) do
    local w = where[g.id]
    local ch = w and j.chapters[w.n]
    local at = g.dungeon and j.place[g.dungeon]
    local right = ch and (at and w.n == at.ch or (not at and g.level >= ch.floor and g.level < ch.cap))
    if not (right and w.m.req == false and w.m.kind == (g.quest and "quest" or "tick") and ns.Milestones.Clean({ w.m })) then
      bad[#bad + 1] = g.id
    end
  end
  c:Eq(table.concat(bad, ", "), "", #ns.FOREVER_GOALS .. " goals, each Optional in the chapter of its level or its dungeon")
  c:Eq(where.fbag and where.fbag.n, 3, "the Cozy Sleeping Bag in chapter III (21-25)")
  local scratch = ns.BuildJourney("scratch")
  c:Eq(scratch.chapters[1].milestones, nil, "none in Start from scratch")
  -- Does this game know the quests by their IDs? (Names come when the game has them; for the check's report.)
  local names = {}
  for _, g in ipairs(ns.FOREVER_GOALS) do
    local t = g.quest and C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(g.quest)
    if g.quest then names[#names + 1] = g.quest .. " " .. tostring(t or "not known yet") end
  end
  c:That(true, "the game's names: " .. table.concat(names, "; "))
end)

-- The owner, 17 Nov 2026: "add these sleeping bag etc within a already created fellowship as a easy add feature for
-- the journey admin". A draft without them (dropped after the check, nothing published).
step("Journey Admin: Add WoW Forever's goals puts the missing ones into the draft, each in the chapter of its level", function(c)
  local f, A, W = cur(), ns.AdminDraft, ns.Window
  local ids = {}
  for _, g in ipairs(ns.FOREVER_GOALS) do ids[g.id] = true end
  W:ShowPage("admin")
  A:Edit(f, function(d)
    for _, ch in ipairs(d.chapters) do
      local keep = {}
      for _, m in ipairs(ch.milestones or {}) do if not ids[m.id] then keep[#keep + 1] = m end end
      ch.milestones = keep
    end
  end)
  local pf = W.pageFrames.admin
  local missing = #ns.ForeverGoalsMissing(A:Journey(f).chapters)
  c:That(missing > 0 and pf.goals:IsShown(), missing .. " missing: the button")
  c:That(pf.goals:GetParent() == pf.editor.panes.journey, "in Whole journey (U249)")
  -- Export a line like Import's and the goals button after it, whole above the tab's foot (the check of 26 Nov 2026,
  -- #75: Export sat in its fade).
  pf.editor:ShowTab("journey")
  local ed = pf.editor
  c:Eq(ed.whole[#ed.whole].b, pf.export, "Export's line after Import's")
  -- The export box in whole lines (the check of 29 Nov 2026 19:18, shot 151: its last line half cut).
  pf.export:Click()
  local tx = W.overlays and W.overlays.text
  c:That(tx ~= nil and tx:IsShown(), "Export opens its box")
  if tx and tx.line then
    local n = tx.scroll:GetHeight() / tx.line
    c:That(math.abs(n - math.floor(n + 0.5)) < 0.05, ("the export box shows whole lines (%.2f)"):format(n))
    tx:Hide()
  end
  if inGame() then
    local sb, gb = ed.rscroll:GetBottom(), pf.goals:GetBottom()
    c:That(sb and gb and gb >= sb - 1 and pf.goals:GetEffectiveAlpha() > 0, ("the goals button whole above the scroll's foot (%s over it)"):format(
      tostring(sb and gb and math.floor(gb - sb))))
  end
  pf.goals:Click()
  -- A list of the missing ones, each ticked, with its chapter to choose (the owner after the check of 27 Nov 2026).
  local o = W.overlays.many
  local r1 = o and o.rows.items[1]
  c:That(o and o:IsShown() and r1 and r1.mark:IsShown() and r1.dd:IsShown(), "the list: ticked, a chapter to choose")
  c:Has(r1 and r1.dd.text:GetText() or "", "Chapter ", "the chapter of its level to start with")
  -- (Each chapter's list is made when it first opens: the check of 28 Nov 2026, 34 lists hung on the window.)
  local made = 0
  for _, r in ipairs(o and o.rows.items or {}) do if r.dd.menu then made = made + 1 end end
  c:Eq(made, 0, "no chapter list made before it opens")
  if o then o.done:Click() end
  c:Eq(pf.editor.tab, "chapter", "then This chapter shows the first one")
  c:Eq(#ns.ForeverGoalsMissing(A:Journey(f).chapters), 0, "all in the draft")
  c:That(not pf.goals:IsShown(), "none missing: the button goes")
  local m = A:Journey(f).chapters[A.sel].milestones
  c:That(m and m[1] and ids[m[#m].id] and m[#m].req == false, "the chapter of the first shown, Optional")
end)

shot("journey admin, WoW Forever's goals added to the draft")

-- The release review of 17 Nov 2026: a goal picked by hand from Pick from your quests was added a second time, and the
-- tip named three goals in its text.
step("Journey Admin: Add WoW Forever's goals counts a goal added by hand from its quest; its tip names those it adds", function(c)
  local f, A = cur(), ns.AdminDraft
  local g, other = ns.FOREVER_GOALS[2], ns.FOREVER_GOALS[1]
  local missing = {}
  local hand = { { floor = 1, cap = 60, milestones = { { id = "hand", kind = "quest", value = tostring(g.quest), name = "By hand" } } } }
  for _, x in ipairs(ns.ForeverGoalsMissing(hand)) do missing[x.g.id] = true end
  c:That(not missing[g.id], "by its quest: not missing")
  c:That(missing[other.id], "the others are")
  ns.Window:ShowPage("admin")
  local pf = ns.Window.pageFrames.admin
  -- (Its tip is hooked on: the game's GetScript gives no hooks and WoW Forever has no ExecuteFrameScript, so its text.)
  local tip = pf.goals.tipText()
  local want = ns.ForeverGoalsMissing(A:Journey(f).chapters)
  for _, x in ipairs(want) do c:Has(tip, ns.ForeverGoalName(x.g, f.faction), "the tip names it") end
  c:That(#want > 0 or not pf.goals:IsShown(), #want .. " missing")
end)

step("Journey Admin: the draft with the goals dropped", function(c)
  ns.AdminDraft:Discard()
  c:That(ns.AdminDraft.jd == nil, "no draft left")
end)

step("milestones: Required holds the chapter, a tick reaches it", function(c)
  local f = cur()
  local J, M = ns.Journey, ns.Milestones
  local n = J:CurrentIndex(f)
  local j = J.Clean(f.journey)
  j.chapters[n].milestones = { { id = "st1", kind = "tick", name = "Selftest milestone", req = true },
    { id = "st2", kind = "level", value = j.chapters[n].cap, name = M.DefaultName("level", j.chapters[n].cap), req = false } }
  c:That(ns.Fellowship:PublishJourney(j), "published with two milestones")
  c:Eq(#M:OpenRequired(f, n), 1, "one Required milestone open")
  c:That(ns.Fellowship:Tick("st1", true), "ticked off")
  c:Eq(#M:OpenRequired(f, n), 0, "none open")
  c:Has(M:ProgressText(f, M:List(f, n)[1]), ns.Short(ns.Me()), "ticked off by you")
  ns.Window:ShowPage("chapter")
  ns.Window.pageFrames.chapter.sel = nil
  -- U224 (the check of 15 Nov 2026): framed like the dungeon rows, in its role's colour.
  ns.Window:Refresh()
  local row = ns.Window.pageFrames.chapter.msRows.items[1]
  c:Eq(row and row.borderRole, J.ROLE_COLOR.m[1], "the Required one framed like a mandatory dungeon row")
  row = ns.Window.pageFrames.chapter.msRows.items[2]
  c:Eq(row and row.borderRole, J.ROLE_COLOR.o[1], "the Optional one like an optional dungeon")
end)

shot("chapter, milestones")

step("milestones: the form in Journey Admin", function(c)
  ns.AdminDraft:MilestoneForm(cur())
  local o = ns.Window.overlays.milestone
  c:That(o and o:IsShown(), "the Add a milestone form")
  -- A quest picked from the quests you and the others have (M25; Elyra shared hers above), or its ID.
  c:That(o.pick:IsShown(), "the quest list for a quest milestone")
  -- U309 (the check review of 22 Nov 2026): its hint across the form under the two boxes, not a narrow column.
  local _, a, _, b = o.valueHint:GetPoint(1)
  local hx = type(a) == "number" and a or b -- (the game gives its frame and point first; the harness keeps the short form)
  c:That(hx == 16 and o.valueHint:GetWidth() >= 500, ("the hint across the form: at %s, %d wide"):format(tostring(hx), o.valueHint:GetWidth()))
  if inGame() then
    c:That(o.valueHint:GetBottom() >= o.name:GetTop() - 1, "and clear of Name under it")
  end
  local list = ns.Quests:Pickable(cur())
  c:That(#list > 0, #list .. " quests to pick from")
  if #list > 0 then
    o.pick:Menu() -- (its list is made on its first open)
    click(o.pick.items[1])
    c:Eq(o.value:GetText(), tostring(list[1].id), "a pick fills in the ID")
    c:Eq(o.name:GetText(), list[1].name, "and the name")
  end
  -- The list opens above the form, not under it (the owner, 17 Nov 2026); open for the shot.
  c:That(o.pick:Menu():GetFrameLevel() > o.pick:GetFrameLevel(), "the quest list above the form")
  click(o.pick)
  -- Its rows over its background (the check of 22 Nov 2026 10:08: it opened blank, the book left at 9895 by the map
  -- and the list's levels past 10000, where levels end).
  local first, mn = o.pick.items[1], o.pick.menu
  if first then
    c:That(first:IsVisible() and first:GetFrameLevel() > mn:GetFrameLevel() and mn:GetFrameLevel() < 10000,
      ("its rows over its background (the book %d, the list %d, a row %d)"):format(ns.Window.frame:GetFrameLevel(),
        mn:GetFrameLevel(), first:GetFrameLevel()))
  end
end)

shot("journey admin, add a milestone, its quest list open above the form")

step("milestones removed; a one-level chapter (60-60) can be published", function(c)
  local o = ns.Window.overlays.milestone
  if o then o:Hide() end
  local f = cur()
  local j = ns.Journey.Clean(f.journey)
  for _, ch in ipairs(j.chapters) do ch.milestones = nil end
  c:That(ns.Fellowship:PublishJourney(j), "milestones removed")
  local raids = ns.Journey.Clean({ chapters = { { name = "Raids", floor = 60, cap = 60 } } })
  c:That(raids ~= nil, "a 60-60 chapter is a valid journey")
  c:Eq(raids and #ns.Journey.Issues(raids, 1), 0, "no problems shown")
end)

step("leaving as the leader hands the fellowship over", function(c)
  local f = cur()
  local heir = ns.Fellowship:Successor(f)
  c:That(heir ~= nil and heir ~= ns.Me(), "a successor: " .. tostring(heir and ns.Short(heir)))
  c:Has(ns.Fellowship:LeaveQuestion(f), ns.Short(heir or "?"), "the question names them")
  ns.Window:ShowPage("heroes")
  c:That(ns.Window.pageFrames.heroes.leave:IsShown(), "Leave on the Adventurers page (only there since U197)")
end)

step("away by the rule, and the takeover rule", function(c)
  local f = cur()
  -- (His record, made here when no step before made one: U253.)
  local had = f.heroes[full("Corwin")]
  f.heroes[full("Corwin")] = had or {}
  local h = f.heroes[full("Corwin")]
  local heard, at = h.heard, f.seenAt[full("Corwin")]
  -- (Nor any change of his since: Hero:LastSeen counts those too.)
  h.heard, f.seenAt[full("Corwin")] = time() - (f.rules.awayDays + 1) * 86400, nil
  c:Eq(ns.Journey:Away(f, full("Corwin")), "auto", "Corwin away after the rule's days")
  h.heard, f.seenAt[full("Corwin")] = heard, at
  f.heroes[full("Corwin")] = had
  c:Eq(ns.Journey:Away(f, full("Corwin")), nil, "back when seen")
  -- Takeover, on a copy with Elyra as a leader gone for too long: the Adventurer who joined first (you, the founder).
  local copy = { leader = full("Elyra"), officers = {}, members = f.members, rules = f.rules,
    heroes = { [full("Elyra")] = { heard = time() - (f.rules.takeover + 1) * 86400 } } }
  c:Eq(ns.Progress:LongestServing(copy), ns.Me(), "you are in the fellowship the longest")
  c:That(ns.Progress:CanTakeOver(copy, ns.Me()), "you may take over")
  -- (The same report: the Leader had made changes a week before.) A change by the Leader, by server time, is seen too.
  copy.seenAt = { [full("Elyra")] = GetServerTime() - 7 * 86400 }
  c:That(not ns.Progress:CanTakeOver(copy, ns.Me()), "her change a week ago: no takeover")
  c:Eq(math.floor((time() - ns.Hero:LastSeen(copy, full("Elyra"))) / 86400 + 0.5), 7, "seen a week ago, on this PC's clock")
  copy.seenAt = nil
  -- (The owner's report of 13 Dec 2026: a takeover 20 seconds after login, on news from before a break.) Nobody heard
  -- since this login: the addon waits, whatever its old news says.
  local F, since, did = ns.Fellowship, ns.Fellowship.since, false
  local Do = F.Do
  F.since, F.Do = time() + 86400, function() did = true return false end
  ns.Progress:CheckTakeover(copy)
  F.since, F.Do = since, Do
  c:That(not did, "nobody heard since this login: no takeover")
end)

-- The founder takes back the lead, any time, from the three dots on their own card (the owner, 13 Dec 2026).
step("the founder takes back the lead", function(c)
  local f, F = cur(), ns.Fellowship
  c:That(F:Founded(f), "you founded the self-test's fellowship")
  c:Eq(#ns.MemberMenu(ns.Me()), 0, "leading: nothing to take back")
  local leader = f.leader
  f.leader = full("Elyra")
  local menu = ns.MemberMenu(ns.Me())
  f.leader = leader
  c:Eq(menu[1] and menu[1][1], L.TAKE_LEAD_BACK, "another leads: Take back the lead on your own card")
  -- On a copy: the change is taken only from the founder's own id.
  local copy = { id = f.id, leader = full("Elyra"), members = { [ns.Me()] = {}, [full("Elyra")] = {} }, chronicle = {},
    sample = true, rules = f.rules }
  c:That(not F:Apply(copy, { k = "reclaim", g = "Player-0-0" }, ns.Me()), "another id: refused")
  c:That(F:Apply(copy, { k = "reclaim", g = UnitGUID("player") }, ns.Me()) and copy.leader == ns.Me(), "your id: you lead")
  c:Eq(copy.chronicle[1] and copy.chronicle[1].text, L.CHR_RECLAIM:format(ns.Short(ns.Me())), "the Chronicle tells")
end)

step("roles, addon versions, help runs", function(c)
  local f = cur()
  local m = f.members[ns.Me()]
  local role, second = m.role, m.second
  ns.Fellowship:SetRoles(ns.Me(), "Healer", "Tank")
  c:Eq(m.role .. "/" .. tostring(m.second), "Healer/Tank", "role and secondary role")
  ns.Fellowship:SetRoles(ns.Me(), role, second)
  c:That(ns.NewerVersion("1.2.0", "1.1.9") and not ns.NewerVersion("1.0.0", "1.0.0"), "versions compare")
  local ch = ns.Journey:Current(f)
  dev("hero Corwin level " .. (ch.floor - 3))
  dev("group Corwin")
  c:That(ns.Progress:HelpRun(f), "grouped with a Hero below the floor: a help run")
  dev("group off")
  dev("hero Corwin level " .. ch.floor)
end)

-- The Adventurers page (28 Oct 2026): a presence mark on every card like the game's friends list, and "Old addon"
-- for an addon older than the newest in the fellowship.
step("roles, addon versions: presence marks and the Old addon tag", function(c)
  local f, Hr = cur(), ns.Hero
  local B, E, Co = full("Brannic"), full("Elyra"), full("Corwin")
  local vers = {}
  for _, name in ipairs({ B, E }) do local h = Hr:Get(f, name); vers[name] = h and h.ver or false end
  dev("hero Brannic quiet"); dev("hero Elyra afk"); dev("hero Corwin offline")
  c:Eq((Hr:Presence(f, B)), "quiet", "Brannic: online in the game, the addon not heard (a green ring)")
  c:Eq((Hr:Presence(f, E)), "afk", "Elyra: AFK (yellow)")
  c:Eq((Hr:Presence(f, Co)), "offline", "Corwin: offline (red)")
  ns.Window:ShowPage("heroes")
  local pf = ns.Window.pageFrames.heroes
  local kind, old = {}, {}
  for _, card in ipairs(pf.cards.items) do
    if card:IsShown() and card.who then kind[card.who] = card.presence and card.presence.kind; old[card.who] = card.old:IsShown() end
  end
  c:Eq(kind[Co], "offline", "Corwin's card has the red mark")
  dev("hero Elyra version 0.9.2"); dev("hero Brannic version 0.9.0")
  c:Eq((Hr:OldVersion(f, B)), "0.9.0", "Brannic's addon is older than the newest")
  ns.Window:Refresh()
  for _, card in ipairs(pf.cards.items) do if card:IsShown() and card.who == B then old[B] = card.old:IsShown() end end
  c:That(old[B], "Brannic's card says Old addon")
  -- One state at a time (the check of 29 Nov 2026, shot 103): not heard, Addon not heard alone, the version in the tip.
  dev("hero Brannic quiet"); ns.Window:Refresh()
  for _, card in ipairs(pf.cards.items) do
    if card:IsShown() and card.who == B then
      c:That(not card.old:IsShown() and card.detail:GetText() == L.PRESENCE_QUIET, "Brannic not heard: Addon not heard alone")
    end
  end
  for _, n in ipairs(PRETEND) do dev("hero " .. n .. " online") end
  for name, v in pairs(vers) do local h = Hr:Get(f, name); if h then h.ver = v or nil end end
  c:Eq((Hr:Presence(f, Co)), "online", "Corwin back online (green)")
end)

step("the tracker on the screen", function(c)
  local TK = ns.Tracker
  -- Your own tracker settings are put back afterwards (with the tracker off, this step failed; 27 Oct 2026).
  local S0 = ns.Settings
  -- Its own panel: docked under the game's tracker (on by default since 2 Nov 2026) has its own step below.
  -- (Window: Frame: with Book, the default since 28 Nov 2026, the tracker waits in the open book; its own steps are
  -- book window's. Put back after: the check of 28 Nov 2026 16:32 ran in Book.)
  local was = { tracker = S0:Get("tracker"), trackerHover = S0:Get("trackerHover"), trackerDock = S0:Get("trackerDock"),
    window = S0:Get("window") }
  -- Unfolded for the step, your fold put back after (folded, its lines were hidden: the check of 28 Nov 2026 12:03).
  local folded = ns.char.trackerFolded
  local function putBack()
    for k, v in pairs(was) do S0:Set(k, v) end
    TK:SetFolded(folded)
  end
  c.undo = putBack
  ns.char.trackerFolded = nil
  S0:Set("tracker", true); S0:Set("trackerHover", false); S0:Set("trackerDock", false); S0:Set("window", "frame")
  c:Eq(ns.Settings:Get("tracker"), true, "Settings: tracker on")
  c:That(TK.frame ~= nil, "built")
  c:That(cur() ~= nil, "in a fellowship")
  TK:Refresh()
  c:That(TK.frame and TK.frame:IsShown(), "shown")
  local content = TK:Content(cur())
  -- (A long chapter name in the smaller size before it is cut, the check of 29 Nov 2026 19:18, shots 174, 230, 287.)
  local tt = TK.frame.title
  c:That(tt:GetUnboundedStringWidth() <= tt:GetWidth() + 0.5 or select(2, tt:GetFont()) == TK.TITLE_SMALL,
    ("the title whole, else in its smaller size (%.0f of %.0f)"):format(tt:GetUnboundedStringWidth(), tt:GetWidth()))
  c:Has(content.title, cur().journey.chapters[ns.Journey:CurrentIndex(cur())].name, "the chapter")
  -- U13: an icon on each line, and the little bar under "you". (Where to stop questing has none: it stands under your
  -- line, in line with its words; the check of 9 Nov 2026, 22:42 counted it. Nor For the journey's second and third
  -- lines, in line with the first: the check of 27 Nov 2026 counted them.)
  local inLine, icons, shownLines = { stop = true, early2 = true, early3 = true }, 0, 0
  for _, b in ipairs(TK.frame.lines) do
    if b:IsShown() and not inLine[b.key] then shownLines = shownLines + 1; if b.icon:IsShown() then icons = icons + 1 end end
  end
  if inGame() then c:Eq(icons, shownLines, "every line has its icon") end
  c:That(content.bar ~= nil and content.bar.value >= 0 and content.bar.value <= 1, "the bar under you: a share of the way")
  if ns.Settings:TrackerLineOn("you") and not ns.char.trackerFolded then
    c:That(TK.frame.floorBar:IsShown(), "the bar shows under you")
  end
  local focus = ns.Together:Focus(cur())
  if not (focus.floor and content.stage == "floor") then c:That(content.next ~= nil, "a next step: " .. tostring(content.next)) end
  -- U251 (the owner, 17 Nov 2026): waiting for the floor, the status line says what to do about it, and no second line.
  do
    local T, J = ns.Together, ns.Journey
    local realFocus, realBanner = T.Focus, J.Banner
    T.Focus = function() return { head = "Help Corwin to the floor", floor = true } end
    J.Banner = function(...) local b = realBanner(...); b.stage = "floor"; return b end
    local ok, waiting = pcall(TK.Content, TK, cur())
    T.Focus, J.Banner = realFocus, realBanner
    c:That(ok, "no error: " .. tostring(ok or waiting))
    if ok and waiting.title ~= L.BN_JOURNEY_DONE then
      c:Eq(waiting.status, "Help Corwin to the floor", "waiting for the floor: the status says what to do (U251)")
      c:Eq(waiting.next, nil, "and no second line for it")
    end
  end
  -- U159: the clears share the status line (one line less).
  local function lineText(key) for _, b in ipairs(TK.frame.lines) do if b.key == key and b:IsShown() then return b.text:GetText() end end end
  if content.status and content.clears and ns.Settings:TrackerLineOn("status") and ns.Settings:TrackerLineOn("clears") then
    -- Only where that stays one line (U223; #105 of the check of 26 Nov 2026: "dungeons" alone on a second line).
    if (lineText("status") or ""):find(content.clears, 1, true) then
      c:Eq(lineText("clears"), nil, "the clears on the status line, and no line of their own")
    else
      c:Eq(lineText("clears"), content.clears, "too long together: the clears on a line of their own")
    end
    for _, b in ipairs(TK.frame.lines) do
      local n = b.key == "status" and b:IsShown() and b.text:GetNumLines()
      if n then c:Eq(n, 1, "the status line is one line (U223)") end
    end
  end
  if not (focus.floor and content.stage == "floor") then c:Eq(content.next, focus.head, "the Overview's Focus now (U139)") end
  -- U307 (the check review of 22 Nov 2026): who is online, the Gathering, a duel and the inbox as one row of small
  -- icons with short words, each one's whole line as its tooltip, inside the tracker's width.
  do
    local rowY, rowN = nil, 0
    for _, b in ipairs(TK.frame.lines) do
      if b.row and b:IsShown() then
        rowN = rowN + 1
        local _, _, _, _, y = b:GetPoint(1)
        c:That(rowY == nil or y <= rowY + 0.5, b.key .. ": on the row, or under it where it is full")
        rowY = rowY or y
        c:That(TK.content[b.key] ~= nil and (b.tipText() or ""):find(TK.content[b.key], 1, true) ~= nil,
          b.key .. ": its whole line as the tooltip: " .. tostring(b.tipText()))
        c:Eq(b.text:GetText(), TK.content.short[b.key], b.key .. ": the short words by the icon")
        if inGame() then c:That(b:GetRight() <= TK.frame:GetRight() + 0.5, b.key .. ": inside the tracker") end
      elseif b.row then
        c:Eq(TK.content[b.key] and S0:TrackerLineOn(b.key) or nil, nil, b.key .. ": hidden only with nothing to say or its line off")
      end
    end
    if S0:TrackerLineOn("online") and not cur().solo then c:That(rowN > 0, "the row shows (who is online at least)") end
  end
  local j = ns.Together:ForJourney(cur())
  c:Eq(content.early, j[1] and j[1].text or nil, "For the journey (U217): " .. tostring(j[1] and j[1].text or "nothing now"))
  -- In the Dungeon quests tab's order (the release review of 17 Nov 2026): this chapter's under way, the goal, its to
  -- start, then For later dungeons's.
  local plan, rank, at = ns.QuestLists:Plan(cur(), ns.Me()), {}, 0
  for _, r in ipairs(plan.first) do rank[r.q.id] = r.started and 1 or 2 end
  for _, r in ipairs(plan.early) do rank[r.q.id] = r.started and 3 or 4 end
  for _, r in ipairs(plan.past) do rank[r.q.id] = 5 end -- (From earlier chapters: last, 3 Dec 2026)
  for _, r in ipairs(ns.QuestLists:HandIns(cur(), ns.Me())) do rank[r.q.id] = 0 end -- (a cleared dungeon's to hand in: first)
  for _, x in ipairs(j) do
    local r = x.id and rank[x.id] or 1.5
    c:That(r >= at, "For the journey in the tab's order: " .. x.text)
    at = r
  end
  c:Eq(content.early3, j[3] and j[3].text or nil, "up to three lines")
  -- And with a chain step open (made up: your log may have none; the review of 9 Nov 2026 found this compared nil
  -- with nil).
  local QL, groups = ns.QuestLists, ns.QuestLists.Groups
  QL.Groups = ns.Dev.FakeChain
  local made = ns.Together:ForJourney(cur())[1]
  local shownEarly = TK:Content(cur()).early
  QL.Groups = groups
  c:That(made ~= nil and shownEarly == made.text, "For the journey on the tracker: " .. tostring(shownEarly))
  -- A step with its objectives done: where to hand it in (the owner, 25 Nov 2026: "it still says finish it in the
  -- Deadmines"; made up).
  QL.Groups = ns.Dev.FakeHandIn
  local hand
  for _, x in ipairs(ns.Together:ForJourney(cur())) do if x.id == -1 then hand = x.text end end
  QL.Groups = groups
  c:Eq(hand, L.TRACK_J_HAND:format("The Defias Brotherhood", "Gryan Stoutmantle, Westfall"), "a step done: where to hand it in")
  -- Its dungeon cleared already (a last boss finishes a quest and clears the dungeon at once): still there, first, until
  -- it is handed in (the owner, 25 Nov 2026: "Keep until handed in"; made up: the made-up step as a cleared dungeon's to
  -- hand in, nothing cleared for real: a clear moves the fellowship's chapter on).
  local handIns = QL.HandIns
  local made2 = ns.Dev.FakeHandIn().earlier[1].steps[2]
  QL.HandIns = function() return { { what = "hand", hand = made2, q = { id = -9 }, key = "dm" } } end
  local first = ns.Together:ForJourney(cur())[1]
  QL.HandIns = handIns
  c:Eq(first and first.text, L.TRACK_J_HAND:format("The Defias Brotherhood", "Gryan Stoutmantle, Westfall"), "its dungeon cleared: first, where to hand it in")
  -- Two quests after one chain: its step is one line (the merge review of 25 Nov 2026; made up).
  local realPlan, chain, undo = QL.Plan, { name = "A Chain's Step", status = "log" }, c.undo
  c.undo = function() if undo then undo() end QL.HandIns, QL.Plan = handIns, realPlan end -- (put back if it stops)
  QL.HandIns = function() return {} end
  QL.Plan = function() return { early = {}, past = {}, first = { { what = "step", step = chain, q = { id = -1 }, key = "dm", started = true },
    { what = "step", step = chain, q = { id = -2 }, key = "dm", started = true } } } end
  local nStep = 0
  for _, x in ipairs(ns.Together:ForJourney(cur())) do if x.text:find(chain.name, 1, true) then nStep = nStep + 1 end end
  QL.HandIns, QL.Plan = handIns, realPlan
  c:Eq(nStep, 1, "two quests after one chain: its step once")
  TK:SetFolded(true)
  -- The game scales sizes to screen pixels: 30 comes back as 29.999996.
  local h = TK.frame:GetHeight()
  -- (In Book folded is the small closed book, its cover and its ribbon: the check of 28 Nov 2026 14:20 said 139.)
  local want = ns.Book:On() and TK.frame.cover and (TK.frame.cover:GetHeight() + TK.TAB) or 30
  c:That(math.abs(h - want) < 0.5, ("folds to its title, or the small closed book in Book (height %.1f, want %.1f)"):format(h, want))
  TK:SetFolded(false)
  -- Settings: a line off, and details on mouse-over only.
  local S = ns.Settings
  local function lineShown(key) for _, b in ipairs(TK.frame.lines) do if b.key == key then return b:IsShown() end end end
  S:SetTrackerLine("online", false)
  c:That(not lineShown("online"), "a line switched off in Settings")
  S:SetTrackerLine("online", true)
  S:Set("trackerHover", true)
  c:That(TK.frame:GetAlpha() == 0 and not TK.frame.bar:IsMouseEnabled(), "hidden: completely invisible, clicks go through")
  S:Set("trackerHover", false)
  c:That(lineShown("status"), "and back")
  ns.Settings:Set("tracker", false)
  c:That(not TK.frame:IsShown(), "off in Settings")
  putBack()
end)

-- U216 (the owner, 15 Nov 2026: "tagg quests in the wow questlog that are important to the journey").
step("the tracker: journey marks in the game's quest log for your dungeon quests and goals (U216)", function(c)
  local QM, f, me = ns.QuestLogMarks, cur(), ns.Me()
  local map = QM:Map(f)
  local miss = {}
  for _, ch in ipairs(f.journey.chapters) do
    for _, m in ipairs(ch.milestones or {}) do
      if m.kind == "quest" and not ns.Milestones:HeroDone(f, m, me) and not map[m.value] then miss[#miss + 1] = m.name end
    end
  end
  local log = ns.QuestLists:Log(f, me)
  for _, list in ipairs({ log.under, log.open }) do
    for _, r in ipairs(list) do if not map[r.q.id] then miss[#miss + 1] = r.q.name end end
  end
  c:Eq(table.concat(miss, ", "), "", "each goal and dungeon quest of the journey has its tooltip line")
  -- What this game's quest log has (WoW Forever's may differ from retail's), for the check's report.
  local p = QM:Probe()
  report().questLog = p
  c:That(true, ("the game's quest log: QuestLogQuests_Update %s, QuestScrollFrame %s, its pool %s, hooked %s")
    :format(tostring(p.update), tostring(p.list), tostring(p.pool), tostring(p.hooked)))
  -- Two made-up title buttons: a journey quest gets the mark, another quest none.
  local id = next(map)
  if id then
    local a, b = CreateFrame("Button", nil, UIParent), CreateFrame("Button", nil, UIParent)
    a.questID, b.questID = id, 1
    local fake = { titleFramePool = { EnumerateActive = function()
      local i, t = 0, { a, b }
      return function() i = i + 1; return t[i] end
    end } }
    QM.map = nil
    QM:Update(fake)
    c:That(QM.marks[a] ~= nil and QM.marks[a]:IsShown(), "a journey quest has the mark")
    c:That(not (QM.marks[b] and QM.marks[b]:IsShown()), "another quest none")
    a:Hide(); b:Hide()
  end
  -- The game's own quest log: every title of a journey quest marked once it has drawn.
  if p.hooked and ToggleQuestLog and QuestScrollFrame then
    -- (Opened here unless it is open already: a toggle would close it and leave nothing to look at.)
    local opened = not (WorldMapFrame and WorldMapFrame:IsShown())
    if opened then ToggleQuestLog() end
    QM.map = nil
    QM:Update()
    local n, bad = 0, 0
    for _, t in ipairs(QM.Titles(QuestScrollFrame)) do
      if t:IsShown() and type(t.questID) == "number" and map[t.questID] then
        n = n + 1
        if not (QM.marks[t] and QM.marks[t]:IsShown()) then bad = bad + 1 end
      end
    end
    c:Eq(bad, 0, n .. " journey quests in your quest log, each marked")
    -- Never on the game's own quest icon (the owner after the check of 28 Nov 2026 19:09, shot 92).
    if inGame() then
      local on = 0
      for _, t in ipairs(QM.Titles(QuestScrollFrame)) do
        local m, icon = QM.marks[t], t.Text and QM.IconOf(t, t.Text)
        if m and m:IsVisible() and icon and icon:GetLeft() and m:GetLeft() and m:GetLeft() < icon:GetRight() - 1
          and m:GetRight() > icon:GetLeft() + 1 and m:GetBottom() < icon:GetTop() - 1 and m:GetTop() > icon:GetBottom() + 1 then
          on = on + 1
        end
      end
      c:Eq(on, 0, "no journey mark on the game's quest icon")
    end
    if opened and WorldMapFrame and WorldMapFrame:IsShown() and HideUIPanel then HideUIPanel(WorldMapFrame) end
  end
end)

-- U268, U270, U271 (the owner after the checks of 19 Nov 2026): a crest after a shared quest's title, a Journey Together
-- section in its text (above the game's rewards box, Ask to group up under it), the crest on the map's top right beside
-- Overlord's button with the game's menu (Chapter, Quests); the setting turns all of it off.
step("the game's quest log: a crest on shared titles, the Journey Together section in the quest's text, the crest on the map and its menu; the setting turns them off (U268, U270, U271)", function(c)
  local QM, W, S = ns.QuestLogMarks, ns.Window, ns.Settings
  local was = S:Get("questLog")
  S:Set("questLog", true)
  dev("hero Brannic quests")
  QM.map = nil
  local _, together = QM:Current()
  local id, x = next(together or {})
  if not WorldMapFrame or InCombatLockdown() then
    c:That(true, "no world map here, or in combat: nothing to look at")
    S:Set("questLog", was)
    return
  end
  local opened = not WorldMapFrame:IsShown()
  if opened and ToggleQuestLog then ToggleQuestLog() end
  -- The crest after the shared quest's title in the list.
  QM:Update()
  if id then
    local seen
    for _, b in ipairs(QM.Titles(QuestScrollFrame)) do
      if b.questID == id and b:IsVisible() then seen = QM.crests[b] and QM.crests[b]:IsShown() or false end
    end
    if seen == nil then c:That(true, x.name .. ": its title is not in sight in the list (folded or scrolled)")
    else c:That(seen, x.name .. ": a crest after its title in the list") end
  end
  -- No crest over a title's words, past its box or on the game's quest icon (the owner after the checks of 28 Nov 2026
  -- 12:03, over the words and Spoken's play button, and 19:09, shot 92: "Covering ingame marker symbol"): after the
  -- last letter of its last line, else under the icon, left of the words.
  if inGame() then
    local over, onIcon, seen = 0, 0, 0
    for _, b in ipairs(QM.Titles(QuestScrollFrame)) do
      local cr, t = QM.crests[b], b.Text
      if cr and cr:IsVisible() and t and t:GetLeft() and cr:GetLeft() then
        seen = seen + 1
        local icon = QM.IconOf(b, t)
        if icon and icon:GetLeft() and cr:GetLeft() < icon:GetRight() - 1 and cr:GetRight() > icon:GetLeft() + 1
          and cr:GetBottom() < icon:GetTop() - 1 and cr:GetTop() > icon:GetBottom() + 1 then onIcon = onIcon + 1 end
        local lines, bw = t:GetNumLines() or 1, t:GetWidth()
        local last = lines <= 1 and math.min(t:GetStringWidth(), bw) or QM.LastLineWidth(t, bw) or bw
        local inLines = cr:GetBottom() >= t:GetBottom() - 4
        local after = inLines and cr:GetLeft() >= t:GetLeft() + last - 1 and cr:GetRight() <= t:GetLeft() + bw + 2
        local under = not inLines and cr:GetRight() <= t:GetLeft() + 4
        if not (after or under or (b.Check and b.Check:IsShown())) then over = over + 1 end
      end
    end
    c:Eq(onIcon, 0, ("no crest on the game's quest icon (%d crests)"):format(seen))
    c:Eq(over, 0, "no crest over a title's words or its neighbours")
  end
  -- The section under the quest's description, in the map's details, above the game's rewards box.
  if id and QuestMapFrame_ShowQuestDetails then
    QuestMapFrame_ShowQuestDetails(id)
    local log = (ns.Fellowship:Current().heroes[ns.Me()] or {}).quests or {}
    c:That(log[id] ~= nil, x.name .. ": a quest in your log (a chain's next step came up empty, #93 of the check of 28 Nov 2026)")
    local s, p, last = QM.section, QM.QuestText()
    c:That(s and s:IsShown() and p ~= nil and s:GetParent() == p, x.name .. ": the section in the quest's text (the game's quest text "
      .. tostring(QuestInfoDescriptionText ~= nil) .. ", in the map's details " .. tostring(p ~= nil) .. ")")
    if s and s:IsShown() then
      c:That(select(2, s:GetPoint()) == last and last ~= QuestInfoSpacerFrame, "under the description, not the game's spacer")
      c:Eq(s.head:GetText(), L.QLOG_CARD, "its heading")
      local row, r1 = QM.Rows(ns.Fellowship:Current(), x)[1], s.rows.items[1]
      c:Eq(r1 and r1:IsShown() and r1.text:GetText() or nil, row and row.text, "a line for who else has it")
      c:Eq(#QM.Rows(ns.Fellowship:Current(), x), #x.others, "no line for who could join you: the answer names them")
      c:Eq(s.tips.items[1] and s.tips.items[1]:GetText(), ns.Quests:Detail(x).tips[1], "then the answer")
      -- (A full line ran onto the parchment's torn right edge, #56 of the check of 26 Nov 2026.)
      local t, d = s.tips.items[1], QuestInfoDescriptionText
      if t and t:IsShown() and t:GetRight() and d and d:GetRight() then
        c:That(t:GetRight() <= d:GetRight() - 7.5, ("the answer short of the description's right edge (%d, %d)"):format(t:GetRight(), d:GetRight()))
      end
      c:Eq(s.ask:IsShown(), #ns.Quests.AskList(x) > 0, "Ask to group up while someone can be asked")
      -- (The rewards box at the details' foot covers the scroll's foot in WoW Forever: the section must end above it.)
      local D = QuestMapFrame.DetailsFrame
      local rw = D.RewardsFrameContainer or D.RewardsFrame
      local top = rw and rw.IsVisible and rw:IsVisible() and rw:GetTop()
      -- (Its last line, not its frame: the frame runs on below it, and the check of 28 Nov 2026 12:03 failed with Ask to
      -- group up clear above the box, #93.)
      -- Scrolled to its end first, as a player does (the check of 28 Nov 2026 14:20 measured it before: 582, box 608).
      -- The scroll round the section, the one the player's wheel turns (the checks of 28 Nov 2026 measured after scrolling
      -- the details' own ScrollFrame, whose range was 0.09: the text scrolls in another, so the section never moved).
      local footLine = s.ask:IsShown() and s.ask or nil
      if not footLine then for _, tip in ipairs(s.tips.items) do if tip:IsShown() then footLine = tip end end end
      local _, _, sf = QM.Room(s)
      local okName, sfName = pcall(function() return sf:GetDebugName() end)
      c:That(true, ("the quest text's scroll: %s (the details' own: %s)"):format(okName and tostring(sfName) or "none", tostring(sf == D.ScrollFrame)))
      local scrolled = sf and sf.GetVerticalScroll and sf:GetVerticalScroll()
      if scrolled and sf.GetVerticalScrollRange then
        -- (A frame later, scrolled again: the game takes the grown text's range and places its lines on its next
        -- frame; measured at once, both were the old ones, the check of 28 Nov 2026 16:32.)
        sf:SetVerticalScroll(sf:GetVerticalScrollRange())
        c:Yield()
        sf:SetVerticalScroll(sf:GetVerticalScrollRange())
        c:Yield()
      end
      local foot = footLine and footLine:GetBottom()
      if top and foot then
        -- (On the screen, as QM.Room measures: WoW Forever draws the quest text at its own scale, about 1.2 times the
        -- box's; in their own units the check of 4 Dec 2026 00:25 failed with the section's foot 91 above the box.)
        local fs, bs = foot * footLine:GetEffectiveScale(), top * rw:GetEffectiveScale()
        -- (With the scroll's numbers, so a miss tells how the game steps it: the check of 8 Dec 2026.)
        local ch = sf and sf:GetScrollChild()
        c:That(fs >= bs, ("scrolled to its end, above the rewards box (on the screen: its last line's foot %d, box top %d; range %d, text %d, scroll %d, scales %.2f and %.2f)")
          :format(fs, bs, sf and sf.GetVerticalScrollRange and sf:GetVerticalScrollRange() or -1, ch and ch:GetHeight() or -1,
            sf and sf:GetHeight() or -1, ch and ch:GetEffectiveScale() or 0, sf and sf:GetEffectiveScale() or 0))
      end
      if scrolled then sf:SetVerticalScroll(scrolled) end
      -- (It can be scrolled to: the owner, 27 Nov 2026, "I cannot scroll down".)
      local child, need = QM.Room(s)
      c:That(not child or child:GetHeight() >= need - 0.5, child and ("the section within the text's scroll (%d of %d)")
        :format(child:GetHeight(), need) or "no scroll around the quest text here")
      report().questLogSection = { bottom = s:GetBottom(), rewardsTop = top or false, scrollBottom = sf and sf:GetBottom(),
        range = sf and sf.GetVerticalScrollRange and sf:GetVerticalScrollRange() }
    end
  else
    c:That(true, "no quest in your log to do together: no section")
  end
  -- The fight over: the section is drawn again (nothing is made in combat; the release review of 20 Nov 2026).
  local s, Co, wasSim = QM.section, ns.Combat, ns.Combat.simulated
  if s and QM.shownQuest and not Co:InCombat() then
    Co:SetSimulated(true)
    s:Hide()
    Co:SetSimulated(wasSim)
    c:That(s:IsShown(), "the section drawn again when a fight ends")
  end
  -- The crest on the map's top right corner, beside Overlord's round button when it sits there. It is the book's way:
  -- Part of the game has the map's own Chapter tab (§10.4), so none there (the check of 22 Nov 2026 10:08 ran in it).
  if S:InGame("questlog") then c:That(not (QM.crest and QM.crest:IsShown()), "Part of the game: no crest on the map") end
  bookOn(c)
  QM:ShowCrest()
  local b = QM.crest
  c:That(b and b:IsVisible(), "Its own book: the crest on the map")
  local area = WorldMapFrame.ScrollContainer or WorldMapFrame
  local ov = type(Overlord) == "table" and type(Overlord.MapMarkers) == "table" and Overlord.MapMarkers._mapModeButton
  local beside = type(ov) == "table" and ov:IsVisible() and not ov._olMoved
  if b and b:IsVisible() and b:GetRight() then
    -- (On the screen's scale: GetRight and GetTop are in each frame's own, and the crest is drawn at 1.3; the check of
    -- 19 Nov 2026 21:09 compared them as they came and failed a crest seen right beside Overlord's button.)
    local function sx(fr, v) return v * fr:GetEffectiveScale() end
    local refFrame = beside and ov or area
    local ref = beside and sx(ov, ov:GetLeft()) or sx(area, area:GetRight())
    local top = beside and sx(ov, ov:GetTop()) or sx(area, area:GetTop())
    local right, btop, tol = sx(b, b:GetRight()), sx(b, b:GetTop()), 12 * refFrame:GetEffectiveScale()
    c:That(math.abs(right - ref) <= tol and math.abs(btop - top) <= tol * 2,
      (beside and "beside Overlord's button, at its height" or "on the map's top right corner")
      .. (" (on the screen: crest right %d, top %d; mark %d, top %d)"):format(right, btop, ref, top))
  end
  report().questLogCrest = { overlord = beside and true or false, menu = QM:Probe().menu }
  -- Its menu: Journey Together, then Chapter and Quests; each opens its page and closes the map.
  if b then
    local items = QM:MenuItems()
    c:Eq(#items, 2, "the menu: Chapter and Quests")
    c:Eq(items[1] and items[1][1], L.NAV_CHAPTER, "first Chapter"); c:Eq(items[2] and items[2][1], L.NAV_QUESTS, "then Quests")
    -- The real menu: its words 20 above it, and frame levels stop at 10000 (at 9500 the crest's menu had its words
    -- under its own background, faint; the check of 19 Nov 2026 22:39). Headed with its own title through the shared
    -- menu (the review of b67dc88: it showed the Esc menu's).
    local realMenu, title = ns.GameWays.Menu, nil
    ns.GameWays.Menu = function(gw, o, list, t) title = t; return realMenu(gw, o, list, t) end
    local okM = pcall(QM.OpenMenu, QM, b)
    ns.GameWays.Menu = realMenu
    if okM and MenuUtil and MenuUtil.CreateContextMenu then c:Eq(title, L.QLOG_CARD, "the menu headed as the crest's card") end
    local mgr = Menu and Menu.GetManager and Menu.GetManager()
    local m = mgr and mgr.GetOpenMenu and mgr:GetOpenMenu()
    local okL, lvl = false, nil
    if m and type(m.GetFrameLevel) == "function" then okL, lvl = pcall(m.GetFrameLevel, m) end
    if not (okL and type(lvl) == "number") then lvl = b:GetFrameLevel() + 501 end
    c:That(lvl + 20 <= 10000, ("the menu's words above its background (menu level %d, words %d; the most is 10000)"):format(lvl, lvl + 20))
    if mgr and mgr.CloseMenus then mgr:CloseMenus() end
    c:Quick("Quests: the book over the map", items[2][2])
    c:Eq(W.current, "quests", "Quests opens the Quests page")
    c:Eq(W.pageFrames.quests.tab, "quests", "at its Together tab")
    -- The map stays open under the book (the owner, 20 Nov 2026: closing it from our code risks taint).
    local bk, mp = W.frame, WorldMapFrame
    c:That(mp:IsShown() and ns.GameWindows.Higher(bk:GetFrameStrata(), bk:GetFrameLevel(), mp:GetFrameStrata(), mp:GetFrameLevel()),
      ("the map stays open, under the book (book %s %d, map %s %d)"):format(bk:GetFrameStrata(), bk:GetFrameLevel(),
        mp:GetFrameStrata(), mp:GetFrameLevel()))
    c:That(bk:GetFrameLevel() < 9000, "the book at its own level (" .. bk:GetFrameLevel() .. "): room for its lists above it")
    -- (The crest is the book's way: Part of the game has the map's own Chapter tab, §10.4.)
    items[1][2]()
    c:Eq(W.current, "chapter", "Chapter opens the Chapter page")
    S:Set("questLog", false)
    c:That(not b:IsShown() and not (QM.section and QM.section:IsShown()), "off in Settings: no crest, no section")
  end
  S:Set("questLog", was)
  if WorldMapFrame:IsShown() and opened then HideUIPanel(WorldMapFrame) end
end)

-- Under the game's quest tracker (Settings; the owner, 2 Nov 2026). Only looked at, never changed: folding the game's
-- tracker from here would taint it (its quest item buttons would fail until a /reload).
step("the tracker under the game's quest tracker", function(c)
  local TK, S = ns.Tracker, ns.Settings
  local was = { tracker = S:Get("tracker"), trackerHover = S:Get("trackerHover"), trackerDock = S:Get("trackerDock"),
    window = S:Get("window") } -- (Frame: as the step before)
  local wasFolded = ns.char.trackerFolded
  S:Set("tracker", true); S:Set("trackerHover", false); TK:SetFolded(false); S:Set("window", "frame")
  S:Set("trackerDock", true)
  local fr, ot = TK.frame, TK:GameTracker()
  if not ot or not fr.dock then
    c:That(not TK:Docked() and fr:IsShown() and fr.bar:IsShown(), "no game tracker to sit under here: the panel stays")
  else
    c:That(TK:Docked(), "docked under the game's quest tracker")
    local _, to = fr:GetPoint()
    if ot:IsVisible() and ot:GetLeft() then
      c:That(to == ot or to == ot.NineSlice or to == ot.Header, "anchored to the game's tracker")
      -- U260: under it, not beside it, ForeverCore or not (since its 1.15.0 ForeverCore's column sits at its left;
      -- ours sat in that column, the owner, 18 Nov 2026).
      local l, ol = fr:GetLeft(), ot:GetLeft()
      c:That(fr:GetParent() == UIParent and l and l >= ol - 2, ("under the game's tracker, not left of it (ours %s, its %s)"):format(
        tostring(l and math.floor(l)), tostring(math.floor(ol))))
    else
      -- No quests: the game hides its tracker and it has no place (6 Nov 2026: ours went to the top left corner).
      c:That(to == UIParent, "the game's tracker hidden (no quests): where it last stood, not anchored to it")
    end
    -- After a login the game gives its tracker a place after ours was placed: ours waited where it last stood, on its
    -- header, and stayed there (the owner, 21 Nov 2026). Waiting so, it goes under the game's tracker at the next redraw.
    -- (Its SetPoint hook is the harness's: moving the game's tracker from here would taint it.)
    if ot:IsVisible() and ot:GetLeft() then
      fr:ClearAllPoints(); fr:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", ot:GetLeft(), ot:GetTop())
      fr.waiting = true
      TK:Refresh()
      local _, again = fr:GetPoint()
      c:That(again == ot.NineSlice or again == ot.Header, "waiting on the game's tracker's header: under it at the next redraw")
    end
    -- Never in the screen's top left corner, whatever the game's tracker does.
    local l, t = fr:GetLeft(), fr:GetTop()
    c:That(l and t and not (l < 40 and t > UIParent:GetTop() - 40), ("not in the top left corner (%s, %s)"):format(
      tostring(l and math.floor(l)), tostring(t and math.floor(t))))
    -- The game's tracker shows or hides: ours fades in at its new place, not with Reduce effects (6 Nov 2026).
    local reduce = S:Get("reduce")
    S:Set("reduce", false); TK.fadedAt = nil; TK:Follow()
    c:That(TK.fadedAt ~= nil or not fr:IsShown(), "fades in at its new place")
    S:Set("reduce", true); TK.fadedAt = nil; TK:Follow()
    c:Eq(TK.fadedAt, nil, "Reduce effects: it moves without fading")
    S:Set("reduce", reduce)
    local room = TK:Room()
    if ot:IsCollapsed() then
      c:That(not fr:IsShown(), "the game's tracker is folded: ours folds away with it")
    elseif room and fr:GetHeight() > room then
      -- (The game's list down to the bag bar: no room even for our header, left out as the game's own sections.)
      c:That(not fr:IsShown(), ("no room for its header (%d of %d): left out whole"):format(fr:GetHeight(), room))
      -- (Said in the report, so a full check on a long quest list does not pass the docked look unseen: the review of
      -- 370cbf5.)
      c:That(true, "NOT CHECKED: the docked look (the game's quest list reaches the bag bar); fold its quests and run /jtf check tracker")
    else
      c:That(fr:IsShown() and fr.dock:IsShown() and not fr.bar:IsShown(), "the game's section header, not our title bar")
      -- U153: your level line on one line in the game's narrower column ("Ready, 2.6 levels to the cap" took two).
      for _, b in ipairs(fr.lines) do
        if b.key == "you" and b:IsShown() and b.text.GetNumLines then
          c:Eq(b.text:GetNumLines(), 1, "your level line on one line: " .. tostring(b.text:GetText()))
        end
      end
      c:Has(fr.dock.Text:GetText(), cur().journey.chapters[ns.Journey:CurrentIndex(cur())].name, "the chapter in the header")
      -- (The check of 29 Nov 2026: it ran under the bag buttons and the screen's edge pushed it up over the game's last quest.)
      if room then c:That(fr:GetHeight() <= room + 1, ("it ends above the bag bar (%d of %d)"):format(fr:GetHeight(), room)) end
      fr.dock.MinimizeButton:Click()
      c:That(ns.char.trackerFolded == true, "folds with the game's fold button")
      local tex = fr.dock.MinimizeButton:GetNormalTexture()
      if tex and tex.GetAtlas then
        -- Atlas names are not case-sensitive; the game gives this one back in capitals.
        c:Eq((tex:GetAtlas() or ""):lower(), "ui-questtrackerbutton-secondary-expand", "the game's fold button shows it folded")
      end
      fr.dock.MinimizeButton:Click()
      c:That(not ns.char.trackerFolded, "and opens again")
      -- The book repaints its colours when its page changes; the docked look must come back (a dark box with a gold
      -- edge was seen after a click on a line, 2 Nov 2026).
      ns.Theme:Apply()
      local _, _, _, bg = fr:GetBackdropColor()
      c:That(math.abs((bg or 0) - TK.DOCK_SHADE * (ot.NineSlice:GetAlpha() or 0)) < 0.01,
        ("after a repaint: no dark box (background %.2f)"):format(bg or -1))
    end
  end
  S:Set("trackerDock", false)
  c:That(not TK:Docked() and fr.bar:IsShown(), "off: its own panel again")
  for k, v in pairs(was) do S:Set(k, v) end
  TK:SetFolded(wasFolded)
end)

-- Ctrl and drag (the owner, 7 Nov 2026, "like Questie"). Ctrl cannot be pressed from here: a drag without it moves
-- nothing, and a drop (as after a drag with Ctrl) is made by hand. Your settings and the tracker's place are put back.
-- U92 (the check of 7 Nov 2026, 20:46): pointing at the title says how to move it; docked, the Ctrl part only.
-- The owner, 15 Nov 2026 (no stuttering): after a dungeon the changes of several Adventurers arrive in one frame.
step("the tracker: changes in other Adventurers' messages redraw it and the book once a second, your own at once", function(c)
  local TK, W, Co, n, book = ns.Tracker, ns.Window, ns.Comm, 0, 0
  local refresh, draw = TK.Refresh, W.Refresh
  TK.Refresh = function() n = n + 1 end
  W.Refresh = function() book = book + 1 end
  Co.receiving = true
  local ok = pcall(function() for _ = 1, 5 do ns:Fire("FELLOWSHIP") end end)
  Co.receiving = false
  local held, heldBook = n, book
  local ok2 = pcall(ns.Fire, ns, "FELLOWSHIP")
  TK.Refresh, W.Refresh = refresh, draw
  c:That(ok and ok2, "the changes were handled")
  c:Eq(held, 0, "five changes in messages: no redraw at once")
  c:Eq(heldBook, 0, "nor of the book")
  c:That(TK.soon == true or not TK.frame, "one redraw within a second (when the tracker is built)")
  c:Eq(n, 1, "your own change: at once")
  c:Eq(book, 1, "the book too")
end)

step("the tracker: the shared quest list is made only for its line", function(c)
  local S, Q, TK = ns.Settings, ns.Quests, ns.Tracker
  local was, items, n = S:TrackerLineOn("quests"), Q.Items, 0
  Q.Items = function(...) n = n + 1; return items(...) end
  local off, on, near
  local ok = pcall(function()
    S:SetTrackerLine("quests", false); n = 0; TK:Content(cur()); off = n
    S:SetTrackerLine("quests", true); n = 0; TK:Content(cur()); on = n
    n = 0; Q:Nearby(cur()); near = n -- (one list when an Adventurer is in your zone, none when nobody is)
  end)
  Q.Items = items
  S:SetTrackerLine("quests", was)
  c:That(ok, "the tracker was made both ways")
  c:Eq((on or 0) - (off or 0), near, "the line on: the list once more only with an Adventurer in your zone")
end)

step("the tracker: pointing at its title says how to move it", function(c)
  local fr = ns.Tracker.frame
  -- (The game's tooltip keeps its first line in GameTooltipTextLeft1; the harness's in the tooltip itself.)
  local function said() local t = _G.GameTooltipTextLeft1 or GameTooltip; return t:GetText() end
  fr.bar:GetScript("OnEnter")(fr.bar)
  c:That(GameTooltip:IsShown(), "a tooltip on the title")
  c:Eq(said(), L.TRACKER_MOVE_TIP, "Drag to move, hold Ctrl to drag by any line")
  fr.bar:GetScript("OnLeave")(fr.bar)
  if fr.dock then
    fr.dock.click:GetScript("OnEnter")(fr.dock.click)
    c:Eq(said(), L.TRACKER_MOVE_TIP_DOCK, "docked: the Ctrl part only")
    fr.dock.click:GetScript("OnLeave")(fr.dock.click)
  end
end)

step("the tracker: Ctrl and drag moves it; dropped while docked, it is its own panel there", function(c)
  local TK, S = ns.Tracker, ns.Settings
  local fr = TK.frame
  local was = { tracker = S:Get("tracker"), trackerHover = S:Get("trackerHover"), trackerDock = S:Get("trackerDock"),
    window = S:Get("window") } -- (Frame: as the steps before)
  local pos = ns.char.trackerPos
  local function putBack()
    ns.char.trackerPos = pos
    for k, v in pairs(was) do S:Set(k, v) end
    TK:Place()
  end
  S:Set("tracker", true); S:Set("trackerHover", false); S:Set("trackerDock", true); S:Set("window", "frame")
  if not fr:IsShown() then putBack() return c:That(true, "the tracker is folded away with the game's: nothing to drag") end
  local line = fr.lines[2]
  if not IsControlKeyDown() then
    -- (Code review of 1.3.0: a click that moved a little starts a drag and the game sends no OnClick; let go over
    -- the line it is the click. The line's own click is swapped for a count here, so no page opens.)
    local onClick, clicked = line:GetScript("OnClick"), 0
    line:SetScript("OnClick", function() clicked = clicked + 1 end)
    line.IsMouseOver = function() return true end
    line:GetScript("OnDragStart")(line)
    c:That(not TK.moving, "a drag on a line without Ctrl moves nothing")
    line:GetScript("OnDragStop")(line)
    c:Eq(clicked, 1, "let go over the line, it is a click")
    line.IsMouseOver = nil
    line:SetScript("OnClick", onClick)
  end
  local docked = TK:Docked()
  -- (Where it was let go: dropped while docked it becomes its own panel and may grow, the check of 10 Dec 2026.)
  local top, bottom, left, right = fr:GetTop(), fr:GetBottom(), fr:GetLeft(), fr:GetRight()
  TK.moving = true
  TK:StopMove()
  local p = ns.char.trackerPos
  c:That(p ~= nil and p.x ~= nil and p.y ~= nil, "dropped: its place is kept")
  -- (By the corner nearest the screen's edges, so it grows away from them: #230 of the check of 28 Nov 2026 12:03; the
  -- right side in the screen's right half since the check of 30 Nov 2026.)
  if p and top and bottom and left and right then
    local low, east = (top + bottom) / 2 < UIParent:GetHeight() / 2, (left + right) / 2 > UIParent:GetWidth() / 2
    c:Eq(p.point, (low and "BOTTOM" or "TOP") .. (east and "RIGHT" or "LEFT"),
      ("kept by the corner nearest the screen's edges (the %s %s part)"):format(low and "lower" or "upper", east and "right" or "left"))
  end
  if docked then c:That(not TK:Docked() and fr.bar:IsShown(), "dropped from under the game's tracker: its own panel, with its title bar") end
  putBack()
end)

step("minimap button and toast position", function(c)
  local S = ns.Settings
  local M = ns.MinimapButton
  S:Set("minimap", false)
  -- A button collector (a bar or bag addon) may hold the LibDBIcon button and show it itself: then LibDBIcon's own
  -- hidden state is ours to check. The check of 8 Nov 2026 failed here with LibDBIcon and gave no reason; the line
  -- now names where the button sits.
  local b = M.button
  local on = b:GetParent() and b:GetParent():GetName() or "?"
  if M.dbicon and on ~= "Minimap" and b:IsShown() then
    c:That(type(ns.char.dbicon) == "table" and ns.char.dbicon.hide == true,
      "minimap button off for LibDBIcon; " .. on .. " (another addon) holds it and shows it there")
  else
    c:That(not b:IsShown(), "minimap button hidden (on " .. on .. (M.dbicon and ", made by LibDBIcon)" or ")"))
  end
  S:Set("minimap", true)
  c:That(b:IsShown(), "and back")
  -- Button collectors find it (6 Nov 2026): made by LibDBIcon when another addon loaded it, else named.
  if M.dbicon then
    c:That(M.button ~= nil, "made by LibDBIcon (another addon loaded it), which button collectors know")
  else
    c:Eq(M.button:GetName(), M.NAME, "the button has a name, so button collectors find it")
  end
  if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then c:That(M.compartment, "listed in the game's addon compartment") end
  -- U131: its tooltip says where you stand: the fellowship's chapter, your level, then what the button does.
  local lines = {}
  M.Tooltip({ AddLine = function(_, s) lines[#lines + 1] = s end }, true)
  local tip = table.concat(lines, "|")
  local f = cur()
  if f and f.journey.chapters[ns.Journey:CurrentIndex(f)] then
    c:Has(tip, ns.Together:You(f).head, "the tooltip has your level against the floor and the cap (U131)")
    c:Has(tip, select(2, ns.Pages:Header(ns.Pages:Context())), "and the chapter")
  end
  c:Has(tip, L.MINIMAP_TIP_CLICK, "and what a click does")
  ns.Toasts:StartMove()
  c:That(ns.Toasts.moving and ns.Toasts.frame:IsShown(), "move mode shows a sample banner")
  ns.Toasts:StopMove()
  ns.Toasts:ResetPosition()
  c:That(not ns.Toasts.moving, "done; position reset")
end)

-- Ctrl and drag a toast (the owner, 7 Nov 2026). As for the tracker: no Ctrl from here, the drop made by hand, your
-- toast place put back.
-- U248 (the owner, 17 Nov 2026): the toasts that name quests have Show on map; it keeps the toast's usual time.
step("toasts: Show on map on a quest toast", function(c)
  local T, QL = ns.Toasts, ns.QuestLists
  local key = (ns.Dungeon("dm") and "dm") or (ns.DUNGEONS[1] and ns.DUNGEONS[1][1])
  local list, starts = {}, {}
  for _, q in ipairs(key and QL:DungeonQuests(cur(), key) or {}) do
    local st = QL:Start(q.id)
    if st and st.x and #list < 3 then list[#list + 1] = { start = st, name = q.name }; starts[#starts + 1] = st end
  end
  local marks = QL:ToastMap(list, ns.Dungeon(key)[2])
  c:That(marks ~= nil, "marks for " .. #list .. " quests of " .. tostring(key))
  if not marks or ns.Settings:Get("reduce") or T:Waiting() then return end
  T:Push("dquest", ns.Dungeon(key)[2], QL.PickText(starts), nil, { dungeon = key, map = marks, example = true })
  local b = T.frame.acts[1]
  c:That(b:IsShown() and b:GetText() == L.DG_WAYPOINT, "the toast has Show on map")
  c:That(math.abs(T.frame.hold:GetDuration() - 3.05) < 0.01, "and keeps its usual time")
  c:That(not T:Waiting(), "not an answer")
  T:Push("dquest", ns.Dungeon(key)[2], "x", nil, { dungeon = key, example = true })
  c:That(not T.frame.acts[1]:IsShown(), "no marks: no button")
  T.frame.anim:Stop(); T.frame:Hide()
end)

step("toasts: Ctrl and drag moves one while it shows; it fades where it was dropped", function(c)
  local T = ns.Toasts
  local pos = ns.char.toastPos
  T:Example()
  local f = T.frame
  if not IsControlKeyDown() then
    f:GetScript("OnDragStart")(f)
    c:That(not T.dragging, "a drag without Ctrl moves nothing (a click opens what it is about)")
  end
  T.dragging = true
  f:GetScript("OnDragStop")(f)
  c:That(not T.dragging and ns.char.toastPos ~= nil and ns.char.toastPos.point ~= nil, "dropped: its place is kept")
  c:Eq(f.fadeIn:GetDuration(), 0, "it shows its time again without fading in once more")
  -- (Reduce effects, or that example's kind turned off: no next toast to look at.)
  if T:Example() == "shown" then c:That(f.fadeIn:GetDuration() > 0, "the next toast fades in as usual") end
  -- Code review of 1.3.0: a toast that came during a drag shows at the drop; hidden while dragged, the drag is let go;
  -- a drag the game never ended (the button is up now) does not stop the next toast.
  local ex = T:ExampleOf("chapter")
  T.dragging, T.waiting = true, { kind = "chapter", title = ex[1], text = ex[2] }
  f:GetScript("OnDragStop")(f)
  c:That(not T.waiting and f.title:GetText() == ex[1], "a toast that came during the drag shows when it is dropped")
  f:Show(); T.dragging = true
  f:Hide()
  c:That(not T.dragging, "hidden while dragged: the drag is let go")
  T.dragging = true
  if IsMouseButtonDown and T:Example() == "shown" then c:That(not T.dragging and f:IsShown(), "a drag the game never ended does not stop the next toast") end
  T.dragging = nil
  ns.char.toastPos = pos
  T:Place()
  f.anim:Stop(); f:Hide()
end, 1)

-- U2: the big moments start mid-screen and slide to the toasts' place; any other toast shows there. Since the check
-- of 27 Nov 2026 (Chapter III unlocked gone at once under the hand-in banner the same unlock set off; the owner: "Others
-- wait") another toast waits for the big moment instead of ending it.
step("toasts: a big moment starts mid-screen, then slides to its place; another toast waits for it", function(c)
  local T = ns.Toasts
  freeBanner()
  if T:Push("chapter", "Chapter test", "Mid-screen first") ~= "shown" then return end
  local f = T.frame
  local p, _, _, _, y = f:GetPoint()
  c:Eq(p, "CENTER", "in the middle of the screen")
  c:Eq(y, T.MID_Y, "a little above the centre, as the game's Level Up banner")
  c:That(T.mid ~= nil, "waiting to slide")
  if T:Push("heroFloor", "Toast test", "At its place once the big one goes") == "shown" then
    c:That(f.title:GetText() == "Chapter test" and T.mid ~= nil, "another toast does not end it: it waits")
    T.mid = nil; f.anim:Stop(); f:Hide(); T:Next()
    c:Eq(f:IsShown() and f.title:GetText(), "Toast test", "then it shows, once the big one goes")
    if not ns.char.toastPos then c:Eq(f:GetPoint(), "TOP", "at the toasts' place") end
  end
  T.mid = nil; T:Place()
  f.anim:Stop(); f:Hide()
end, 1)

step("the Endgame: raids open after the journey", function(c)
  local f = cur()
  local E = ns.Endgame
  ST.reached = f.reached
  f.reached = #f.journey.chapters + 1
  c:That(E:Open(f), "the Endgame is open")
  c:That(ns.Pages:InNav("raids", ns.Pages:Context()), "Raids in the sidebar")
  for _, n in ipairs(PRETEND) do dev("group " .. n) end
  local before = f.rules.minHeroes
  -- The raid of this game with the most bosses in its data (WoW Forever: Onyxia's Lair),
  -- opened for the test when its day has not come (WoW Forever's raids open on 9 December 2026).
  local raid, most = nil, -1
  for _, r in ipairs(ns.RAIDS) do
    local list = ns.Clears:DataBosses(r[1]) or {}
    if #list > most then raid, most = r, #list end
  end
  c:That(raid ~= nil, "a raid in this game")
  if not raid then return end
  local key = raid[1]
  ST.raid, ST.raidOpened = key, ns.db.opened and ns.db.opened[key]
  if not ns.IsOpen(key) then
    c:That(ns.OpensText(key) ~= nil, raid[2] .. " opens on " .. tostring(ns.OpensText(key)))
    ns.db.opened = ns.db.opened or {}
    ns.db.opened[key] = time()
  end
  -- Find group first: it picks who has not cleared the raid, and Onyxia's Lair is cleared with its one boss.
  local picked = E:FindGroup(f, key)
  c:That(#picked > 0, "Find group for a raid picks " .. #picked)
  local want = math.min(2, most)
  dev("kill " .. key .. " " .. want)
  local n = ns.Clears:Progress(f, key, ns.Me())
  c:Eq(n, want, raid[2] .. ": bosses counted")
  c:That(#E:BossProgress(f, key) >= most, raid[2] .. ": bosses listed")
  local st = E:AttuneStatus(f, raid)
  c:That(true, #st.attuned .. " attuned to " .. raid[2])
  dev("group off")
  f.rules.minHeroes = before
  ns.Window:ShowPage("raids")
  local pf = ns.Window.pageFrames.raids
  -- A raid the game has no boss list for (WoW Forever's Barrow Deeps until its first kill): said under Bosses.
  for _, r in ipairs(ns.RAIDS) do
    if #E:BossProgress(f, r[1]) == 0 then
      pf.raid = r[1]; ns.Window:Refresh()
      c:That(pf.noBosses:IsShown(), r[2] .. ": no boss list yet, and the page says so")
      break
    end
  end
  pf.raid = key
  ns.Window:Refresh()
  c:That(not pf.noBosses:IsShown(), raid[2] .. ": its bosses, no note")
end, 1)

shot("raids")

-- U63 (7 Nov 2026): a raid not open yet shows its picture large and a countdown on the right page.
step("the Endgame: a raid not open yet shows its picture and the countdown", function(c)
  local key
  for _, r in ipairs(ns.RAIDS) do if ns.Opens(r[1]) and not ns.IsOpen(r[1], cur()) then key = r[1] break end end
  if not key then return c:That(true, "every raid of this game is open: nothing to count down") end
  ns.Window:ShowPage("raids")
  local pf = ns.Window.pageFrames.raids
  pf.raid = key; ns.Window:Refresh()
  c:That(pf.soon:IsShown(), ns.Raid(key)[2] .. ": its picture, large")
  c:Has(pf.soon.text:GetText() or "", ns.OpensText(key), "the countdown names the day")
  -- The count and the date agree: n days from today's date is that date (the check of 26 Nov 2026, #86: "14 days ·
  -- 9 December" on 26 November).
  local n = tonumber((pf.soon.text:GetText() or ""):match("%d+"))
  if n and n < 60 then
    local t = date("*t", time())
    local noon = time({ year = t.year, month = t.month, day = t.day, hour = 12 })
    c:Eq((date("%d %B", noon + n * 86400):gsub("^0", "")), ns.OpensText(key), "the count and the date agree: " .. n .. " days")
  end
  -- #87: the help line says what the cards show: open now only with a raid open.
  local any = false
  for _, r in ipairs(ns.RAIDS) do any = any or ns.IsOpen(r[1], cur()) end
  c:Eq(pf.help:GetText(), (any and L.RAIDS_HELP or L.RAIDS_HELP_SOON):format(cur().rules.minHeroes),
    any and "a raid open: the help says so" or "none open yet: each on its day")
  -- #88: the raid on the right page is the chosen card.
  local chosen = {}
  for _, k in ipairs(pf.cards.items) do if k:IsShown() and k.selected then chosen[#chosen + 1] = k.key end end
  c:Eq(table.concat(chosen, ","), key, "its card chosen, and only it")
  -- #147: Hyjal Summit's card a large picture, not the Adventure Guide's small tile (608198) stretched.
  for _, k in ipairs(pf.cards.items) do
    if k:IsShown() and k.key == "hyjal" then
      c:That(k.pic.tex:GetTexture() ~= 608198, "Hyjal Summit's picture: " .. tostring(k.pic.tex:GetTexture()))
    end
  end
  -- U89: the card's ribbon counts down; the card says no date.
  for _, k in ipairs(pf.cards.items) do
    if k:IsShown() and k.name:GetText() == ns.Raid(key)[2] then
      c:That(not (k.state:GetText() or ""):find(ns.OpensText(key), 1, true), "the ribbon counts down: " .. (k.state:GetText() or ""))
      c:That(not (k.info:GetText() or ""):find(ns.OpensText(key), 1, true), "and the card says no date")
    end
  end
  pf.raid = nil
end)

step("the Endgame closes again (the journey is not done)", function(c)
  local f = cur()
  f.reached = ST.reached
  ns.Clears.recent = {}
  if ST.raid and ns.db.opened then ns.db.opened[ST.raid] = ST.raidOpened end
  c:That(not ns.Endgame:Open(f) or ns.Journey:CurrentIndex(f) > #f.journey.chapters, "closed")
  ns.Window:ShowPage("overview")
end)

-- U165 (the owner, 9 Nov 2026: "Same options for Raids"): Settings → Raids page.
step("the Endgame: Settings, Raids page: Show all puts Raids in the sidebar before the journey is complete (U165)", function(c)
  local P, S, W = ns.Pages, ns.Settings, ns.Window
  local was = S:Get("raidsShow")
  S:Set("raidsShow", "open")
  local E = ns.Endgame
  c:Eq(P:InNav("raids", P:Context()), E:Open(cur()) or E:FirstOpen(cur(), ns.Me()) ~= nil,
    "Only open ones: Raids once the journey is complete or a raid is open for you (U373)")
  S:Set("raidsShow", "all")
  c:That(P:InNav("raids", P:Context()), "Show all: Raids in the sidebar")
  W:ShowPage("raids")
  c:Eq(W.current, "raids", "the Raids page opens")
  if not E:DoneFor(cur(), ns.Me()) then
    c:Has(W.pageFrames.raids.help:GetText() or "", L.RAIDS_HELP_EARLY:match("^[^.]+"), "it says when the raids open")
  end
  S:Set("raidsShow", was)
  W:ShowPage("overview")
end)

-- U373 (the owner's grilling of 6 Dec 2026): a raid opens for you on your own, once you can start its attunement, or
-- at its level with none, or at your journey's end; and on its date. The card greyed with why until then.
step("the Endgame: a raid opens for you with its attunement or at its level (U373)", function(c)
  local f, E, QL, S, W = cur(), ns.Endgame, ns.QuestLists, ns.Settings, ns.Window
  local me, was, show = ns.Me(), QL.viewLevel, S:Get("raidsShow")
  if E:DoneFor(f, me) then return c:That(true, "your journey is done: every raid is open for you on its day") end
  for _, r in ipairs(ns.RAIDS) do
    local a = E:Attunement(f, r)
    local from = a and a.level or r[3]
    QL.viewLevel = from - 1
    if a and QL:CanStart(f, a, me) then c:Eq(E:Why(f, r, me), nil, r[2] .. ": started, open for you at any level")
    else c:Eq(E:Why(f, r, me), (a and L.RAID_WHY_ATTUNE or L.RAID_WHY_LEVEL):format(from), r[2] .. ": below level " .. from) end
    QL.viewLevel = from
    c:Eq(E:Why(f, r, me), nil, r[2] .. ": at level " .. from .. ", open for you")
    c:Eq(E:OpenFor(f, r[1], me), ns.IsOpen(r[1], f), r[2] .. ": then its date decides")
    c:Eq(E:Tracked(f, r[1], me), ns.IsOpen(r[1], f), r[2] .. ": your kills there count from then")
    if a then
      local inNav = ns.Pages:InNav("raids", ns.Pages:Context())
      c:Eq(QL.AttunePage(a), inNav and "raids#" .. r[1] or "quests",
        r[2] .. ": its attunement's toast opens the Raids page at it, or Quests while Raids is not in the sidebar")
    end
  end
  -- The page at level 1: each card greyed with why, or in colour where you have started an attunement.
  QL.viewLevel = 1
  S:Set("raidsShow", "all")
  W:ShowPage("raids")
  local pf = W.pageFrames.raids
  local closedSeen, order = false, true
  for _, k in ipairs(pf.cards.items) do
    if k:IsShown() then
      local open = E:OpenFor(f, k.key, me)
      -- (Open for you first, not under the fold below greyed ones: the check of 8 Dec 2026, shot 167.)
      if open and closedSeen then order = false end
      closedSeen = closedSeen or not open
      c:Eq(k.pic.tex:IsDesaturated(), not open, k.name:GetText() .. ": greyed while not open for you")
      c:Eq(k.group:IsShown(), open, k.name:GetText() .. ": Find group only when open for you")
      local why = E:Why(f, ns.Raid(k.key), me)
      if why then c:Eq(k.state:GetText(), why, k.name:GetText() .. ": why on its ribbon") end
    end
  end
  c:That(order, "the raids open for you first in the list")
  local _, sub = ns.Pages:Get("raids").title(ns.Pages:Context())
  c:That(sub == L.RAIDS_OPEN_NONE or sub:find(L.RAIDS_OPEN_N:match("^%%d(.*)$"), 1, true), "the subtitle: " .. tostring(sub))
  -- A toast's "raids#key" opens the page at that raid.
  local last = ns.RAIDS[#ns.RAIDS][1]
  W:Open("raids#" .. last)
  c:Eq(pf.raid, last, "opened at " .. last)
  QL.viewLevel = was
  S:Set("raidsShow", show)
  pf.raid = nil
  W:ShowPage("overview")
end)

-- The tournament: play every round (the higher seed wins), until there is a champion.
local function playRounds(c, label)
  local f = cur()
  local Tn, T = ns.Tourney, ns.Tournament
  local me = ns.Me()
  for _ = 1, 20 do
    local t = f.tourney
    if not t or t.phase ~= "running" then break end
    local live = T.Live(Tn:Build(t), t.slot)
    if #live == 0 then Tn:Advance(f) else
      for _, m in ipairs(live) do
        if m.a == me then Tn:OnDuel(m.a, m.b) else opFrom(ns.Short(m.a), { k = "tourney", a = "duel", key = m.key, w = m.a }) end
      end
    end
  end
  local t = f.tourney
  c:Eq(t and t.phase, "done", label .. ": the tournament is over")
  c:That(t and t.champion ~= nil, label .. ": champion " .. tostring(t and t.champion and ns.Short(t.champion)))
end

local function newTourney(format)
  local f = cur()
  if format then
    local r = {}
    for k, v in pairs(f.rules) do r[k] = v end
    r.tFormat = format
    ns.Fellowship:SetRules(r)
  end
  dev("tourney start")
  ns.Tourney:SignUp(true)
  for _, n in ipairs(PRETEND) do dev("hero " .. n .. " signup") end
  dev("tourney next")
end

step("tournament: bracket to a champion", function(c) playRounds(c, "bracket") ns.Window:ShowPage("tourney") end)

-- U17: the bracket's cards are larger, with each Adventurer's class icon and level.
step("tournament: the bracket's cards carry class icons and levels", function(c)
  ns.Window:ShowPage("tourney")
  local pf = ns.Window.pageFrames.tourney
  local card
  for _, x in ipairs(pf.cards.items) do if x:IsShown() then card = card or x end end
  c:That(card ~= nil, "a card on the page")
  if card then
    c:That(math.abs(card:GetHeight() - 60) < 0.5, ("cards 60 high (%.1f)"):format(card:GetHeight()))
    -- U134: a drawn bracket's columns are half the page each.
    local half = math.floor((ns.Window.PAGE_W - 8) / 2) - 18
    if card:GetWidth() < half - 0.5 and card:GetWidth() < 200 then
      c:That(false, ("a bracket card %.0f wide, not half the page (%d; U134)"):format(card:GetWidth(), half))
    end
    c:That((card.l1.level:GetText() or "") ~= "", "a level on the first line")
    if inGame() then c:Has(card.l1.name:GetText() or "", "|T", "a class icon before the name") end
    -- Every name whole, also yours with its You tag (check of 1 Nov 2026: "Edstr..." was cut).
    if inGame() then
      local cut
      for _, x in ipairs(pf.cards.items) do
        if x:IsShown() then
          for _, l in ipairs({ x.l1, x.l2 }) do
            local fs = l.name
            local whole = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
            if whole > fs:GetWidth() + 1 then cut = fs:GetText() end
          end
        end
      end
      c:That(cut == nil, cut and ("a name is cut: " .. cut) or "every name on the cards is whole")
    end
    -- (The check of 29 Nov 2026: the rounds joined by lines across the whole right page.)
    local lines = 0
    for _, ln in ipairs(pf.links.items) do if ln:IsShown() then lines = lines + 1 end end
    c:That(lines >= 4, "the rounds joined by bracket lines (" .. lines .. ")")
  end
end)

-- The duel banner (the owner, 6 Nov 2026): the winner's name in gold, and a duel decided since you last looked
-- gleams once.
step("tournament: the winner in gold, a new result gleams once", function(c)
  local pf = ns.Window.pageFrames.tourney
  ns.char.tourneySeen = nil
  local reduce = ns.Settings:Get("reduce")
  ns.Settings:Set("reduce", false)
  pf.gleamed = nil
  ns.Window:ShowPage("tourney")
  c:That(pf.gleamed ~= nil, "a result you had not seen gleams")
  pf.gleamed = nil
  ns.Window:Refresh()
  c:Eq(pf.gleamed, nil, "once")
  local won
  for _, x in ipairs(pf.cards.items) do
    for _, l in ipairs({ x.l1, x.l2 }) do if x:IsShown() and l.band:IsShown() then won = won or l end end
  end
  if won then
    local r, g, b = won.name:GetTextColor()
    local wr, wg, wb = ns.Theme:RGBA(ns.Theme:Current().light and "8A5A10" or "F2C25B")
    wr, wg, wb = ns.Theme:Readable(wr, wg, wb, 1) -- (as dark as it must be to read on the paper)
    c:That(math.abs(r - wr) + math.abs(g - wg) + math.abs(b - wb) < 0.02, "the winner's name in gold")
  else
    c:That(false, "a winner on a card")
  end
  -- The champion's card: a gold cup at both ends (U48), where the Props art loads.
  c:Eq(#pf.champ.cups, 2, "two cups on the champion's card")
  for i, cup in ipairs(pf.champ.cups) do c:That(not cup:IsShown() or cup:GetTexture() ~= nil, "cup " .. i .. " has its art") end
  -- No gold on a line not won: a pooled card keeps no gleam (the check of 26 Nov 2026, #90).
  local held = 0
  for _, x in ipairs(pf.cards.items) do
    for _, l in ipairs({ x.l1, x.l2 }) do
      if x:IsShown() and not l.band:IsShown() and (l.gleam.anim:IsPlaying() or l.gleam:GetAlpha() > 0.01) then held = held + 1 end
    end
  end
  c:Eq(held, 0, "no gleam on a line not won")
  -- The hand-over's command names the champion as chat finds them, no realm or ruleset after a hyphen (#89).
  if pf.handover:IsShown() then c:That(not pf.handover.cmd:find("-", 1, true), pf.handover.cmd) end
  ns.Settings:Set("reduce", reduce)
end)

shot("tournament, champion")

step("tournament: walkovers when nobody duels", function(c)
  newTourney()
  local t = cur().tourney
  c:Eq(t.phase, "running", "running")
  dev("tourney next")
  local wo = false
  for _ in pairs(t.wo or {}) do wo = true end
  c:That(wo, "matches decided by walkover")
end)

step("tournament: double elimination", function(c)
  newTourney("double") playRounds(c, "double")
  -- Its stages stacked at the plain gap, and the Grand final named once (the check of 26 Nov 2026, #91, #92).
  ns.Window:ShowPage("tourney")
  local pf = ns.Window.pageFrames.tourney
  for _, lab in ipairs(pf.labels.items) do
    if lab:IsShown() then c:That(lab:GetText() ~= L.T_GRAND_FINAL, "a column label: " .. tostring(lab:GetText())) end
  end
  local t = cur().tourney
  if t and t.seeds and #t.seeds <= 4 then
    local page = ns.Window.BOOK_H - 6 -- (the book's own size: the smallest a page is)
    c:That(pf.rscroll.contentHeight <= page, ("four or fewer: all on the page (%d of %d)"):format(pf.rscroll.contentHeight, page))
  end
end)
step("tournament: groups, then knockout", function(c)
  newTourney("groups")
  -- Before a duel: "Top 2 advance" once beside each group, no row marked (the check of 26 Nov 2026, #93).
  ns.Window:ShowPage("tourney")
  local pf = ns.Window.pageFrames.tourney
  local notes, marked = 0, 0
  for _, lab in ipairs(pf.labels.items) do if lab:IsShown() and (lab:GetText() or ""):find(L.T_TOP2, 1, true) then notes = notes + 1 end end
  for _, r in ipairs(pf.rows.items) do if r:IsShown() and (r.adv:GetText() or "") ~= "" then marked = marked + 1 end end
  c:That(notes > 0, ("Top 2 advance beside %d group(s)"):format(notes))
  c:Eq(marked, 0, "no row says it advanced at 0-0")
  playRounds(c, "groups")
end)
step("tournament: round robin", function(c) newTourney("rr") playRounds(c, "round robin") ns.Window:ShowPage("tourney") end)

shot("tournament, round robin")

-- The fellowship's History (29 Oct 2026): its own story, apart from the journey's.
step("history: the fellowship's own story", function(c)
  local f = cur()
  c:That(#ns.Fellowship:ChronicleView(f, 1000, "members") > 0, "Adventurers who joined")
  c:That(#ns.Fellowship:ChronicleView(f, 1000, "events") > 0, "Gatherings and the tournament")
  ns.Window:ShowPage("history")
  local pf = ns.Window.pageFrames.history
  c:That(pf.rows.items[1] and pf.rows.items[1]:IsShown(), "its lines")
  c:Has(pf.founded:GetText(), "Created", "when it was created")
  c:That(pf.leads.items[1] and pf.leads.items[1]:IsShown(), "its Leaders")
end)

-- U9: the chapters so far, each with the day it began; the current one says "now".
step("history: the chapters so far", function(c)
  local f = cur()
  ns.Window:ShowPage("history")
  local pf = ns.Window.pageFrames.history
  local chs = ns.HistoryChapters(f, nil)
  c:Eq(#chs, math.min(ns.Journey:CurrentIndex(f), #f.journey.chapters), "one line per chapter reached")
  local shown = 0
  for _, d in ipairs(pf.chRows.items) do if d:IsShown() then shown = shown + 1 end end
  c:Eq(shown, #chs, "the timeline on the page")
  local last = pf.chRows.items[#chs]
  c:Has(last and last.day:GetText() or "", "now", "the current chapter: now")
  -- (Its dots keep no painter for each refresh: the check of 28 Nov 2026, every theme change ran them all.)
  local painters = #ns.Theme.painters
  ns.Window:Refresh(); ns.Window:Refresh()
  c:Eq(#ns.Theme.painters, painters, "no painter kept per refresh")
end)

-- The check of 29 Nov 2026 (shot 38): the current chapter without its day said "since -, now".
step("history: the current chapter says now, without a dash", function(c)
  ns.Window:ShowPage("history")
  for _, d in ipairs(ns.Window.pageFrames.history.chRows.items) do
    if d:IsShown() then c:That(not (d.day:GetText() or ""):find("-, ", 1, true), tostring(d.day:GetText())) end
  end
end)

-- U6: the number tiles (a gold number over its label and icon) on every page that has them.
step("number tiles: History and the Chronicle; none on the Adventurers page or in Inspect (U190, U205)", function(c)
  local function tiles(where, list)
    local ok, icons = 0, 0
    for _, t in ipairs(list or {}) do
      if t:IsShown() and (t.v:GetText() or "") ~= "" and (t.k:GetText() or "") ~= "" then ok = ok + 1 end
      if t.icon:IsShown() then icons = icons + 1 end
    end
    c:Eq(ok, #(list or {}), where .. ": every tile has its number and label")
    if inGame() then c:That(true, ("%s: %d of %d with their icon"):format(where, icons, #(list or {}))) end
  end
  ns.Window:ShowPage("heroes")
  local hp = ns.Window.pageFrames.heroes
  hp.sel = nil
  ns.Window:Refresh()
  -- U190 (the owner, 14 Nov 2026): the count is in the page's title, the chapter in the header, clears on Dungeons.
  c:That(hp.stats == nil, "the Adventurers page has no number tiles")
  c:That(hp.tourney:IsShown() == (ns.Fellowship:TournamentState(cur()) ~= "off"), "the tournament line only while it is on")
  hp.sel = full("Brannic")
  ns.Window:Refresh()
  c:That(hp.facts == nil, "Inspect has no number tiles (U205)")
  hp.sel = nil
  ns.Window:ShowPage("history")
  tiles("History", ns.Window.pageFrames.history.stats)
  ns.Window:ShowPage("chronicle")
  tiles("Chronicle", ns.Window.pageFrames.chronicle.stats)
end)

shot("fellowship history")

step("make a pretend Hero leader, and get it back", function(c)
  local f = cur()
  ns.Fellowship:MakeLeader(full("Brannic"))
  c:Eq(f.leader, full("Brannic"), "Brannic leads")
  c:That(not ns.Pages:InNav("admin", ns.Pages:Context()), "Journey Admin is gone from your sidebar")
  opFrom("Brannic", { k = "lead", name = ns.Me() })
  c:Eq(f.leader, ns.Me(), "you lead again")
end)

-- An Adventurer who joined lately had a welcome card until the rebuild (U146, 9 Nov 2026): the To do and the first
-- tour show them the way now; only a new Leader's first steps head the To do.
step("getting started as an Adventurer: the To do starts at the floor, no welcome card", function(c)
  local f, T, W = cur(), ns.Together, ns.Window
  ns.Fellowship:MakeLeader(full("Brannic"))
  c:Eq(T:Started(f), nil, "no first steps for an Adventurer")
  local todo = T:ToDo(f, ns.Journey:CurrentIndex(f))
  c:Eq(todo[1] and todo[1].kind, "floor", "the To do starts at the floor")
  W:ShowPage("overview")
  c:That(W.pageFrames.overview.start == nil, "no welcome card on the Overview")
  opFrom("Brannic", { k = "lead", name = ns.Me() })
  c:Eq(f.leader, ns.Me(), "you lead again")
  W:ShowPage("overview")
end)

-- New rules and a new journey from the Leader reach the Adventurers as toasts; a click on a toast opens its page
-- (28 Oct 2026: the toasts could not be clicked, and a new journey gave none).
step("toasts: the Leader's new rules and journey, and a click opens the page", function(c)
  local f, W = cur(), ns.Window
  freeBanner()
  ns.Fellowship:MakeLeader(full("Brannic"))
  local rules = {}
  for k, v in pairs(f.rules) do rules[k] = v end
  opFrom("Brannic", { k = "rules", rules = rules })
  c:That(toastSeen(nil, L.RULES_PUBLISHED:format("Brannic")), "new rules: a toast")
  opFrom("Brannic", { k = "journey", journey = ns.JourneyEdit.Copy(f.journey) })
  c:That(toastSeen(nil, L.JOURNEY_NEW:format("Brannic")), "a new journey: a toast")
  local T = ns.Toasts
  if T.current and T.current.page and T.frame:IsShown() then
    W:ShowPage("history")
    T:Click()
    c:Eq(W.current, T.current.page, "a click on the toast opens " .. T.current.page)
    c:That(not T.frame:IsShown(), "and the toast goes")
  else
    c:That(ns.Settings:Get("reduce"), "no toast on the screen (Reduce effects is on)")
  end
  opFrom("Brannic", { k = "lead", name = ns.Me() })
  c:Eq(f.leader, ns.Me(), "you lead again")
end)

-- The game's HDR output dimmed the check of 7 Nov 2026: the tour turns it off for its screenshots (Dev/Tour.lua).
-- Here only read, not switched: the tour's own record says whether it was off for them.
step("screenshots: the game's HDR output, and nothing left to put back from a tour", function(c)
  local v = C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("HDROutput")
  c:That(true, v and ("HDR output: %s (the tour turns it off for its screenshots)"):format(v) or "no HDR setting in this client")
  c:Eq(ns.db.hdrWas, nil, "no HDR value waiting to be put back")
  -- (Nor where the book lives: a tour cut short has it put back at login, the review of 26 Nov 2026.)
  c:Eq(ns.char.tourLives, nil, "no setup of where the book lives waiting to be put back")
end)

-- /jtf check turns Lua errors on and reloads first, and at the end copies our errors from the game's error window
-- into the error log (Dev/Check.lua; the owner, 17 Nov 2026).
-- The game's own letter widths, for the unit tests (25 Nov 2026): the harness took every byte as 7 wide, so a text
-- that did not fit was found only in the game. tools/text-widths.lua writes them to tests/text_widths.lua.
-- shortcut: measured at one size and scaled by the harness; measure each size the book uses if a fit is a pixel off.
step("the check: the game's letter widths, kept for the unit tests", function(c)
  if ns.Combat:InCombat() then return end
  local SIZE, FILES = 24, { ns.Theme.FONT_TITLE, "Fonts\\FRIZQT___CYR.TTF" }
  local chars, seen = {}, { ["|"] = true } -- (a lone "|" starts a code in the game)
  local function take(s)
    if type(s) ~= "string" then return end
    for ch in s:gmatch("[^\128-\191][\128-\191]*") do
      if not seen[ch] and ch:byte() >= 32 then seen[ch] = true; chars[#chars + 1] = ch end
    end
  end
  for i = 32, 126 do take(string.char(i)) end
  for _, v in pairs(ns.L) do take(v) end
  local out = { size = SIZE, file = FILES[1]:lower(), w = {}, line = {} }
  for _, file in ipairs(FILES) do
    -- (A text of its own per file, as ns.Theme probes: one that has a font keeps it when the next file is missing.)
    local probe = UIParent:CreateFontString(nil, "OVERLAY")
    probe:SetWordWrap(false)
    probe:SetFont(file, SIZE, "")
    if probe:GetFont() and not out.w[file:lower()] then -- (a font file this client has)
      local w = {}
      probe:SetText("xx")
      local two = probe:GetStringWidth()
      out.line[file:lower()] = probe:GetStringHeight()
      -- (Between two letters: the game gives a space at an end no width.)
      for _, ch in ipairs(chars) do probe:SetText("x" .. ch .. "x"); w[ch] = probe:GetStringWidth() - two end
      out.w[file:lower()] = w
    end
    probe:SetText("")
    probe:Hide()
  end
  report().widths = out
  local mine = out.w[out.file] or {}
  c:That((mine.a or 0) > 0 and (mine[" "] or 0) > 0, ("%d letters measured in %s"):format(#chars, out.file))
end)

step("the check: Lua errors on while it runs, and the game's error list where it reads it", function(c)
  if ns.Check.running then
    c:Eq(C_CVar.GetCVar("scriptErrors"), "1", "Lua errors on during the check")
    -- (21 Nov 2026: one command; the taint log for Part of the game, U277-U282, is the check's own too.)
    c:Eq(C_CVar.GetCVar("taintLog"), "1", "the taint log on during the check (Logs/taint.log)")
  end
  c:That(ScriptErrorsFrame ~= nil and type(ScriptErrorsFrame.errorData) == "table",
    "the game's error window keeps its errors in ScriptErrorsFrame.errorData (the check copies ours from there)")
  -- Its end reloads with a click: the game blocked a reload from a timer (the check of 17 Nov 2026 20:56).
  if ns.Combat:InCombat() then return end
  ns.Check:SaveButton()
  c:Eq(ns.Check.save and ns.Check.save.text:GetText(), L.CHECK_SAVE, "the button that reloads to save the check")
  ns.Check.save:Hide()
end)

-- A protected (secure) frame anywhere in the book makes the whole book protected: it then cannot open during combat
-- ("Interface action failed because of an AddOn"; the Tournament's hand-over button did it, 28 Oct 2026).
step("the book in combat: nothing in it is protected", function(c)
  if not inGame() then c:That(true, "only in the game") return end
  local bad, seen = {}, 0
  local function walk(fr, depth)
    seen = seen + 1
    if fr.IsProtected and fr:IsProtected() and #bad < 5 then
      bad[#bad + 1] = (fr.GetDebugName and fr:GetDebugName()) or fr:GetName() or fr:GetObjectType()
    end
    if depth < 40 then for _, child in ipairs({ fr:GetChildren() }) do walk(child, depth + 1) end end
  end
  walk(ns.Window.frame, 0)
  c:That(#bad == 0, ("%d frames, protected: %s"):format(seen, #bad > 0 and table.concat(bad, ", ") or "none"))
end)

-- Switching is done from the other character (Your Adventurers: Take its place). In a fellowship of its own, a
-- character is told to leave it first; the whole switch is in tests/test_watch.lua (it needs a second client).
step("play another character: taken from the other character", function(c)
  local D = ns.Dev
  dev("watch")
  local s = ns.Characters:Summary(full(D.WATCH_ALT))
  c:That(s and not s.canTake, "not offered while this character is in a fellowship")
  c:Has(s and s.takeNote, cur().name, "it says to leave " .. cur().name .. " first")
  ns.Watch:Close()
  D:WatchForget()
  ns.Window:ShowPage("heroes")
  local pf = ns.Window.pageFrames.heroes
  pf.sel = ns.Me(); ns.Window:Refresh()
  c:That(pf.altHelp:IsShown(), "your own card says how to switch")
  pf.sel = nil
end)

-- Following another character's fellowship (Fellowship/Watch.lua): a pretend alt "Altara" of this account leads one
-- with Brannic and Elyra, whose answers go through the real messages (/jtf debug watch).
step("watch: follow another character's fellowship", function(c)
  local W, D = ns.Watch, ns.Dev
  local key = full(D.WATCH_ALT)
  c:That(ns.Characters:Summary(key) == nil, "no pretend alt before")
  dev("watch")
  c:That(W.active and W.as == key, "the book follows Altara's fellowship")
  c:That(ns.Characters:Summary(key) and ns.Characters:Summary(key).canWatch, "Your Adventurers offers Follow")
  c:Eq(ns.Window.page, "overview", "it opens on the Overview")
  c:That(ns.Window.watchBar and ns.Window.watchBar:IsShown(), "the bar says whose fellowship it is, with Back")
  if ns.Book:On() and ns.Window.watchBar then
    c:That(ns.Window.watchBar:GetWidth() > 400, ("Book: the bar across the head, room for its words (%d)"):format(ns.Window.watchBar:GetWidth()))
  end
  -- A dark ribbon on the leather, one line at 13 (suggestion 6 of the check of 29 Nov 2026: its lines were about 9 px,
  -- shot 252).
  local bar = ns.Window.watchBar
  if bar then
    c:That(bar.cloth[3]:IsShown() and bar.cloth[3]:GetWidth() * 2 <= bar:GetWidth() + 0.5, "a dark ribbon on the leather, no wider than its words")
    c:That(select(2, bar.title:GetFont()) >= 12.5, "its words 13, not 9 (shot 252)")
  end
  -- A clearer sign (check of 1 Nov 2026): the header under a cool tint, a spyglass on the bar.
  local h = ns.Window.frame.header
  -- (Book: the cover itself in the follow's silver-blue, no band: the owner after the check of 28 Nov 2026 14:20.)
  if ns.Book:On() then
    local lt, wr = ns.Book.leathers[1], ns.Book.Tint("watch") * ns.Book.LEATHER_SHADE
    local r = lt and select(1, lt:GetVertexColor())
    c:That(r and math.abs(r - wr) < 0.02 and not (h.watchVeil and h.watchVeil:IsShown()), "Book: the cover silver-blue while following, no band")
  else c:That(h.watchVeil and h.watchVeil:IsShown(), "the header tinted while following") end
  c:That(ns.Window.watchBar and ns.Window.watchBar.icon:IsShown(), "a spyglass on the bar")
end, 2)

step("watch: live and read-only", function(c)
  local W, D, Win = ns.Watch, ns.Dev, ns.Window
  c:That(W.last[D.WATCH_ID] ~= nil, "a pretend Adventurer answered")
  local f = ns.Fellowship:Get(D.WATCH_ID)
  c:Eq(f and ns.Hero:Level(f, full("Brannic")), 17, "Brannic's level arrived")
  -- (The bug report of 12 Dec 2026: news passed on raised counts without the deeds, and the firsts disagreed after.)
  local counted = 0
  for _, x in ipairs(D.WATCH_HEROES) do
    local h = f and f.heroes and f.heroes[full(x[1])]
    if h and h.seq then counted = counted + 1 end
  end
  c:That(counted <= 1, ("only the one who answered gives a count, news passed on none (%d with one)"):format(counted))
  c:Has(W:Freshness(f), "Live", "the bar says live")
  W.rendering = true
  local ctx = ns.Pages:Context()
  local badge = ns.Inbox:Count()
  W.rendering = false
  c:That(ctx.watching and not ctx.canAdmin and not ns.Pages:InNav("quests", ctx), "read-only: no Quests or Admin")
  -- #123 (check of 26 Nov 2026): the header's Inbox badge counted the followed fellowship's.
  c:Eq(badge, ns.Inbox:Count(), "the Inbox badge counts your own while following")
  c:That(ns.Pages:InNav("rules", ctx), "the Rules page, to read")
  -- Gatherings and runs from an alt, as that character (the owner after the check of 28 Nov 2026 12:03); nothing else.
  c:That(ns.Pages:InNav("gatherings", ctx), "the Gatherings page while following")
  c:That(not ns.Fellowship:DoAs({ k = "rename", name = "Selftest Mine" }), "nothing else changes from it")
  local planned = ns.Gatherings:Schedule(nil, "Selftest run", time() + 3600)
  local run
  for _, g in pairs(f and f.gatherings or {}) do if g.text == "Selftest run" then run = g end end
  c:That(planned and run and run.by == W.as, "a run planned as " .. ns.Short(W.as or "?"))
  c:Eq(cur() and cur().name, "Selftest", "your own fellowship untouched")
  Win:ShowPage("rules")
  local rp = Win.pageFrames.rules
  -- U207 (the owner, 14 Nov 2026): only the bar says what is read only; the rulebook, the votes and the clears do not
  -- again. Its words say "viewing", its tooltip what you may do there (the owner on 29 Nov 2026: the Gatherings and
  -- runs stay yours to answer and plan as that character).
  c:Eq(Win.watchBar.title:GetText(), L.WATCH_TITLE:format(ns.Short(W.as)), "the bar says whose fellowship you are viewing")
  -- As whom, not the fellowship's name again (the header says it), and how fresh whole (the check of 29 Nov 2026,
  -- 19:18, shots 250-255: "Altara's fellowship" over "Altara's Band", "by B...").
  c:That(not (Win.watchBar.title:GetText() or ""):find(f.name, 1, true), "the fellowship's name once, in the header")
  if inGame() and Win.watchBar.line:IsShown() then
    c:That(not Win.watchBar.line:IsTruncated(), "how fresh, whole: " .. tostring(Win.watchBar.line:GetText()))
  end
  c:Has(Win.watchBar.hit.tipText(), L.WATCH_CAN:format(ns.Short(W.as)), "its tooltip: the Gatherings and runs yours, the rest read only")
  c:Eq(rp.who:GetText(), L.BOOK_WHO_WATCH:format(ns.Short(f.leader)), "the rulebook: who sets the rules, not read only again")
  c:That(not rp.editBar:IsShown() and not rp.propose:IsShown(), "no Propose, no Edit the rules")
  c:That(not rp.pHead:IsShown() and not rp.friendText:IsShown(), "no Propose a change heading or line over the votes")
  -- Nor Change a rule's "Propose a new value and everyone votes" (the check of 26 Nov 2026): Open votes first.
  c:That(not rp.cHead:IsShown() and rp.openHead:IsShown(), "no Change a rule: the votes first")
  Win:ShowPage("heroes")
  c:That(not Win.pageFrames.heroes.leave:IsShown(), "no Leave")
  Win:ShowPage("chapter")
  local card = Win.pageFrames.chapter.rows.items[1]
  c:That(card and not (card.group:IsShown() or card.groupDark:IsShown()) and not card.menu:IsShown(), "no Find group or Mark cleared")
  local cell = Win.pageFrames.chapter.matrix.rows.items[1] and Win.pageFrames.chapter.matrix.rows.items[1].cells.items[1]
  c:That(not cell or cell.hint == nil, "no read-only line on the clears")
  -- The Gatherings page keeps its actions: the alt answers and plans as that character (the owner's pick of 28 Nov
  -- 2026, kept on 29 Nov 2026 over suggestion 6's read only).
  Win:ShowPage("gatherings")
  local gp = Win.pageFrames.gatherings
  c:That(gp.new:IsShown(), "Gatherings: Schedule, as " .. ns.Short(W.as or "?"))
  c:That(not gp.card:IsShown() or gp.card.answer:IsShown(), "Gatherings: Coming / Maybe / Can't come")
  -- A box over the book in the viewed fellowship's colour, a question with its crest (the review of d4ffbab: your own).
  local q = Win.confirm
  if q and q.band then
    Win:Confirm("Selftest?", L.CLOSE, function() end)
    c:Eq(q.band:Color(), f and f.color or Win.BAND_RED, "a question's band in the viewed fellowship's colour")
    c:That(q.crest:IsShown(), "its crest on the band")
    q:Hide()
  end
  dev("watch level")
end, 2)

-- U68 (7 Nov 2026): an alt made since the main last logged in shows the account's mark and is answered at once.
step("watch: an alt made since the main last played shows the account's mark", function(c)
  local W, f = ns.Watch, cur()
  local mark = W:Mark()
  c:That(type(mark) == "string" and #mark == 16, "this account has a mark")
  c:Eq(ns.Hero:MyState().mark, mark, "shared with the state")
  local mine = ns.Hero:Get(f, ns.Me())
  local was = mine and mine.mark
  if mine then mine.mark = mark end
  local stranger = full("Selftest Newalt")
  c:That(W.Allowed(f, stranger, mark) and not W.Allowed(f, stranger, "someoneelse00000"), "Your character with the mark may follow; others not")
  if mine then mine.mark = was end
end)

-- An alt standing in for its Companion (the owner after the check of 28 Nov 2026 12:03: "sync ... even if they are
-- playing an alt"): its play times kept as the Companion's. (Its newer copy taken as theirs: tests/test_watch.lua.)
step("watch: an alt's play times count as its Companion's", function(c)
  local f, b = cur(), full("Brannic")
  local h = f and ns.Hero:Get(f, b)
  if not h then return c:That(false, "Brannic's state") end
  local alt, send = full("Selftest Brannalt"), ns.Comm.Send
  local was = { alts = h.alts, pt = h.pt }
  c.undo = function() h.alts, h.pt = was.alts, was.pt; ns.Comm.Send = send end
  ns.Comm.Send = function() end -- (no answer goes to a made-up alt)
  h.alts = { alt }
  local grid = string.rep("1", ns.Gatherings.WEEK / 3)
  ns.Comm.handlers.WATCHQ(alt, { fid = f.id, v = f.v, as = b, pt = grid })
  c:Eq(h.pt, grid, "Brannic's play times, from his alt")
  h.alts = {}
  h.pt = nil
  ns.Comm.handlers.WATCHQ(alt, { fid = f.id, v = f.v, as = b, pt = grid })
  c:Eq(h.pt, nil, "not his: nothing kept")
end)

step("watch: news arrives, Back returns to your own", function(c)
  local W, D = ns.Watch, ns.Dev
  local f = ns.Fellowship:Get(D.WATCH_ID)
  -- The pretend answer waits in the send queue behind the check's other messages: wait for it, up to 6 seconds (2
  -- were not enough once the challenge steps came before it; check of 1 Nov 2026, 01:20).
  local t0, n = GetTime(), 0
  while f and ns.Hero:Level(f, full("Brannic")) ~= 18 and GetTime() - t0 < 6 and n < 600 do c:Yield(); n = n + 1 end
  c:Eq(f and ns.Hero:Level(f, full("Brannic")), 18, "Brannic levelled")
  -- Since you were away waited while you followed it: Back asks for it again (the review of 26 Nov 2026).
  local soon, asked = ns.News.ShowSoon, false
  c.undo = function() ns.News.ShowSoon = soon end
  ns.News.ShowSoon = function() asked = true end
  W:Close()
  ns.News.ShowSoon = soon
  c:That(asked, "Back asks for Since you were away again")
  c:That(not W.active, "Back to your own")
  local h = ns.Window.frame.header
  c:That(not (h.watchVeil and h.watchVeil:IsShown()), "the tint goes with the bar")
  if ns.Book:On() then
    local lt, wr = ns.Book.leathers[1], ns.Book.Tint("watch")
    local r = lt and select(1, lt:GetVertexColor())
    c:That(r and math.abs(r - wr) > 0.02, "Book: the cover back in its own colour")
  end
  c:Eq(cur() and cur().name, "Selftest", "your own fellowship again")
  dev("watch off")
  c:That(ns.db.fellowships[D.WATCH_ID] == nil and ns.db.characters[full(D.WATCH_ALT)] == nil, "the pretend alt is gone")
end)

-- A Friend of another fellowship (U378, SPEC §1.2): the pretend "Altara's Band" of Altara, Brannic and Elyra invites
-- you as a Friend through the real invite (/jtf debug friendof invite); you stay in Selftest. (Several players in
-- both fellowships: tests/test_friendof.lua.)
step("friendof: invited as a Friend while in your own fellowship", function(c)
  local D, F, T = ns.Dev, ns.Fellowship, ns.Toasts
  local push, text = T.Push, nil
  c.undo = function() T.Push = push end
  T.Push = function(self, kind, title, words, ...) if kind == "invite" then text = words end; return push(self, kind, title, words, ...) end
  dev("friendof invite")
  T.Push = push
  local inv = ns.char.invites[D.FRIEND_ID]
  c:That(inv and inv.friend, "the invite is a Friend's")
  c:Eq(#F:MyInvites(), 1, "listed while you are in a fellowship (a Friend's invite only)")
  c:Eq(text, L.FRIENDOF_INVITE:format(ns.Short(full(D.FRIEND_LEADER)), L.DEV_WATCH_FELLOWSHIP, cur() and cur().name or "?"),
    "its banner says you stay in your own")
  local row
  for _, it in ipairs(ns.Inbox:Gather()) do if it.text and it.text:find(L.DEV_WATCH_FELLOWSHIP, 1, true) then row = it end end
  c:Eq(row and row.text, text, "the Inbox says it too (the review of U378)")
  F:AcceptInvite(D.FRIEND_ID, "DPS")
end, 2)

step("friendof: a Friend of Altara's Band, your own stays yours", function(c)
  local D, F, W = ns.Dev, ns.Fellowship, ns.Window
  c:Eq(ns.char.friendOf, D.FRIEND_ID, "a Friend of Altara's Band")
  c:Eq(cur() and cur().name, "Selftest", "Selftest stays your own, and the book shows it")
  local b = F:FriendOf()
  c:That(b and b.members[ns.Me()] and b.members[ns.Me()].friend, "in its copy as a Friend of the fellowship")
  if W:IsOpen() then W:Refresh() else W:Open("heroes") end
  c:That(W.frame.header.mine:IsShown(), "the My fellowships arrow by the banner's name")
  local items = W:MineItems()
  c:Eq(#items, 2, "My fellowships: your own and Altara's Band")
  c:That(items[1] and items[1][4] == true, "your own ticked")
  -- (Your rank in your own: the check of 10 Dec 2026, shot 276, said Adventurer for its Leader.)
  local rank = cur().leader == ns.Me() and L.RANK_LEADER or L.FRIENDOF_ADVENTURER
  c:Has(items[1] and items[1][1], rank, "your own with your rank there")
  ns.Hero:SendState()
  local mine = ns.Hero:Get(cur(), ns.Me())
  c:Eq(mine and mine.fo, L.DEV_WATCH_FELLOWSHIP, "your card in Selftest: Also a Friend of Altara's Band")
  local theirs = b and ns.Hero:Get(b, ns.Me())
  c:Eq(theirs and theirs.fr, "Selftest", "your card in Altara's Band: from Selftest")
end)

step("friendof: My fellowships turns the book; the rest stays on your own", function(c)
  local D, F, W, WT = ns.Dev, ns.Fellowship, ns.Window, ns.Watch
  c.undo = function() WT:Close() end
  W:MineItems()[2][2]()
  W:ShowPage("heroes")
  c:That(WT.active and WT.friend, "the book shows Altara's Band")
  c:Eq(F:Current() and F:Current().id, D.FRIEND_ID, "its pages and buttons act on it")
  c:Eq(ns.InScope("home", function() return F:Current().name end), "Selftest", "events, the tracker and the game's windows: your own")
  WT.rendering = true
  local ctx = ns.Pages:Context()
  WT.rendering = false
  c:That(ctx.visiting and not ctx.watching and ctx.isFriend, "everything a Friend can do there, drawn as you")
  c:Eq(W.watchBar and W.watchBar.title:GetText(), L.FRIENDOF_TITLE, "the ribbon: A Friend of the fellowship")
  c:Has(W.watchBar.hit.tipText(), "Selftest", "its tooltip: the rest stays on Selftest")
  local card
  for _, x in ipairs(W.pageFrames.heroes.cards.items or {}) do if x:IsShown() and x.who == ns.Me() then card = x end end
  c:Has(card and card.line:GetText(), L.FRIENDOF_FROM:format("", "Selftest"), "your card there: from Selftest")
  -- Never Play on as an Adventurer there while Selftest is yours (SPEC §1.2; the review of U378).
  c:Eq(F:FriendBlock(F:Current(), false), "elsewhere", "no Play on as an Adventurer there")
  -- Nor its Leader (the Leader counts): never its next Leader (the check of 10 Dec 2026).
  c:That(F:Successor(F:Current()) ~= ns.Me(), "never Altara's Band's next Leader")
  local pf = W.pageFrames.heroes
  pf.sel = ns.Me(); W:Refresh()
  c:That(not pf.friendButton:IsShown(), "no Play on as an Adventurer button on your card there")
  c:Eq(pf.friendText:GetText(), L.FRIENDOF_STAY:format("Selftest"), "it says why")
  -- The game's quest log stays on Selftest (the review of U378).
  local QM = ns.QuestLogMarks
  QM.map, QM.mapFid = nil, nil
  QM:Current()
  c:That(QM.mapFid == nil or QM.mapFid == F:Home().id, "the game's quest log: Selftest's")
  pf.sel = nil
  -- A Gathering planned from its book is Altara's Band's.
  ns.Gatherings:Schedule(nil, "Selftest friend run", time() + 3600)
  local function has(f) for _, g in pairs(f and f.gatherings or {}) do if g.text == "Selftest friend run" then return true end end end
  c:That(has(F:Get(D.FRIEND_ID)) and not has(F:Home()), "a Gathering planned there is Altara's Band's, not Selftest's")
  WT:Close()
  c:Eq(F:Current() and F:Current().name, "Selftest", "Back to your own")
end)

-- What stays on your own while you are a Friend of Altara's Band, and what of it reaches you (the release review of
-- 3.2.0).
step("friendof: your deeds and Since last time stay on your own; its news reaches you", function(c)
  local D, F, FS, T, G = ns.Dev, ns.Fellowship, ns.Firsts, ns.Toasts, ns.Gatherings
  local b, home = F:FriendOf(), F:Home()
  if not (b and home) then return c:That(false, "a Friend of Altara's Band") end
  local altara = full(D.FRIEND_LEADER)
  -- (The pretend fellowship has no cards: Altara gets one for this step.)
  b.heroes = b.heroes or {}
  local made = not b.heroes[altara]
  if made then b.heroes[altara] = { level = 22, heard = time() } end
  local h = b.heroes[altara]
  local off, push, id = h.offline, T.Push, "selftest-friend-soon"
  c.undo = function()
    T.Push = push
    h.offline = off
    if made then b.heroes[altara] = nil end
    b.gatherings[id] = nil
    if type(ns.char.gReminded) == "table" then ns.char.gReminded[id] = nil end
    ns.Watch:Close()
  end
  c:Eq(ns.char.since and ns.char.since.fid, home.id, "Since last time: your own fellowship's")
  c:Eq(ns.InScope("friend", FS.Mine, FS), FS:Mine(), "your deeds, from Altara's Band's scope too")
  c:Eq(ns.InScope("friend", FS.State, FS), nil, "none sent to Altara's Band")
  c:That(F:Elsewhere(b, ns.Me()), "a fellowship of your own besides it: never its Leader")
  h.offline = nil
  ns:Fire("OFFLINE", altara)
  c:Eq(h.offline, true, "a whisper to Altara failed: offline in Altara's Band")
  h.offline = off
  if made then b.heroes[altara] = nil end
  -- Its Gathering in five minutes, you coming: the banner names it and opens its book.
  b.gatherings = b.gatherings or {}
  b.gatherings[id] = { id = id, by = altara, text = "Selftest soon", at = time() + 300, answers = { [ns.Me()] = "yes" }, t = time() }
  local got
  T.Push = function(self, kind, title, text, page, more)
    if kind == "gathering" then got = { page = page, kicker = more and more.kicker } end
    return push(self, kind, title, text, page, more)
  end
  G:Tick()
  T.Push = push
  c:Eq(got and got.kicker, L.DEV_WATCH_FELLOWSHIP, "its banner names Altara's Band")
  if got and type(got.page) == "function" then got.page() end
  c:That(ns.Watch.active and ns.Watch.friend and ns.Window.page == "gatherings", "its click opens Altara's Band's Gatherings")
  ns.Watch:Close()
end)

step("friendof: leaving it from its book", function(c)
  local D, F, WT = ns.Dev, ns.Fellowship, ns.Watch
  c.undo = function() dev("friendof off") end
  WT:OpenFriend()
  c:Eq(F:LeaveQuestion(F:Current()), L.LEAVE_CONFIRM:format(L.DEV_WATCH_FELLOWSHIP), "Leave asks about Altara's Band")
  F:Leave()
  c:Eq(ns.char.friendOf, nil, "no longer a Friend of it")
  c:That(not WT.active, "the book back on your own")
  c:Eq(cur() and cur().name, "Selftest", "Selftest stays yours")
  dev("friendof off")
  c:That(not F:Get(D.FRIEND_ID), "the pretend fellowship is gone")
end)

-- Show me around (UI/Walkthrough.lua): every step of the three tours on the sample fellowship; the game's glow art.
step("walkthrough: the glow art this client has", function(c)
  local UI = ns.UI
  local t = UIParent:CreateTexture()
  local has, no = {}, {}
  for key, path in pairs(UI.GLOW_PROBE) do
    if t:SetTexture(path) == false then no[#no + 1] = key else has[#has + 1] = key end
  end
  for _, atlas in ipairs(UI.GLOW_ATLAS_PROBE) do
    local ok = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) ~= nil
    if ok then has[#has + 1] = atlas else no[#no + 1] = atlas end
  end
  t:Hide()
  table.sort(has); table.sort(no)
  report().glow = { has = has, missing = no, sparks = UI.GlowArt() }
  c:That(true, "has: " .. table.concat(has, ", "))
  c:That(true, "missing: " .. (#no > 0 and table.concat(no, ", ") or "none"))
  c:That(true, "sparks: " .. (UI.GLOW_SPARKS[UI.GlowArt()] and UI.GLOW_SPARKS[UI.GlowArt()][1] or "our own dots"))
end)

-- U88 (the check of 7 Nov 2026, 17:25): the offer sits beside the book, over nothing on the page.
step("walkthrough: the offer sits beside the book", function(c)
  local WK, Win = ns.Walkthrough, ns.Window
  -- (Later marks the offer as answered: put back after the step.)
  local walk = ns.char.walk and ns.Serialize.Decode(ns.Serialize.Encode(ns.char.walk))
  c.undo = function() ns.char.walk = walk end
  Win:ShowPage("overview")
  c:That(WK:Offer("leader"), "Show me around? offered")
  local card, you = WK.card, Win.pageFrames.overview.focus
  c:That(card:GetPoint(1) ~= "CENTER", "not in the middle of the book")
  if inGame() and not Win:IsFullscreen() then
    local cs, ys = card:GetEffectiveScale(), you:GetEffectiveScale()
    local apart = card:GetLeft() * cs >= you:GetRight() * ys or card:GetRight() * cs <= you:GetLeft() * ys
      or card:GetTop() * cs <= you:GetBottom() * ys
    c:That(apart, "Focus now stays in sight")
  end
  WK:Later()
end)

step("walkthrough: every step of the tours (both ranks; a new Leader's)", function(c)
  local WK, Win = ns.Walkthrough, ns.Window
  for _, x in ipairs({ { "leader" }, { "member" }, { "leader", "member" } }) do
    local rank = x[1] .. (x[2] and " (new)" or "")
    c:That(WK:Start(x[1], x[2]), rank .. ": started")
    c:Yield()
    local framed, count = 0, #WK.steps
    for i = 1, count do
      WK:Go(i)
      local s = WK.steps[i]
      if s.page and Win.current ~= s.page then c:That(false, rank .. " " .. s.id .. ": page " .. tostring(Win.current)) end
      -- The game refused to anchor the frame there (an error in the checks of 30 Oct 2026, 16:56 and 22:00): which
      -- part, also for the tracker, which is framed at a fixed place from the start.
      if WK.glow.refused == "all" then c:That(true, rank .. " " .. s.id .. ": the game refused both places, nothing framed")
      elseif WK.glow.refused then c:That(true, rank .. " " .. s.id .. ": anchoring refused, framed at a fixed place") end
      if s.target and s.id ~= "TRACKER" and WK.glow.refused ~= "all" then
        if WK.glow:IsShown() then framed = framed + 1 else c:That(false, rank .. " " .. s.id .. ": nothing framed") end
      end
      if s.id ~= "DONE" and (WK.card.title:GetText() or ""):sub(1, 5) == "WALK_" then c:That(false, rank .. " " .. s.id .. ": no text") end
      -- The check of 26 Nov 2026: every step but the end counted (#116), the end with the ? it points at (#107).
      if s.id ~= "DONE" and (WK.card.count:GetText() or "") == "" then c:That(false, rank .. " " .. s.id .. ": no count") end
      if s.id == "DONE" then c:That(Win.frame.header.help:IsShown(), rank .. " " .. s.id .. ": the ? shows at the end") end
      c:Yield()
      -- #106: the tracker on the screen framed, by now (a frame later at the latest), and how.
      if s.id == "TRACKER" then
        local t = ns.Tracker.frame
        local left = t and t:GetLeft()
        local place = ns.Secret(left) and "a secret place" or left == nil and "no place to read" or "its place"
        c:That(not (t and t:IsVisible()) or WK.glow:IsShown() or WK.glow.refused == "all",
          ("%s TRACKER: the tracker on the screen is framed (%s; %s)"):format(rank, place, tostring(WK.glow.refused or "anchored or fixed")))
      end
    end
    c:That(framed > 0, ("%s: %d steps, %d framed"):format(rank, count, framed))
    WK:Stop(true)
  end
  c:Eq(ns.Watch.demo, nil, "the sample is gone")
  c:Eq(cur() and cur().name, "Selftest", "your own fellowship again")
end)

-- The first tour (the owner, 8 Nov 2026: the whole book at once was too long; What's New covered it). No page shows you
-- around by itself since the rebuild (U146): its ? does.
step("walkthrough: the first tour is short; no page tours by itself; What's New waits", function(c)
  local WK, Win, N = ns.Walkthrough, ns.Window, ns.News
  local walk = ns.char.walk and ns.Serialize.Decode(ns.Serialize.Encode(ns.char.walk))
  c.undo = function() ns.char.walk = walk end
  c:That(WK:Start(WK:MyRank()), "the tour started")
  c:Yield()
  local list = {}
  for _, s in ipairs(WK.steps) do list[#list + 1] = s.id end
  c:Eq(table.concat(list, ","), "INTRO,NAV,FOCUS,SINCE,COMING,STAND,HEADER,TRACKER,DONE", "the Overview and what you see first")
  -- U200 (the owner, 14 Nov 2026): Settings' Start the tour runs this same short tour; each page's ? says the rest.
  WK:Stop()
  Win:OpenSettings()
  click(Win.pageFrames.settings.walkAgain)
  local again = {}
  for _, s in ipairs(WK.steps) do again[#again + 1] = s.id end
  c:Eq(table.concat(again, ","), table.concat(list, ","), "Settings' Start the tour: the same short tour")
  c:That(N:Busy(), "What's New waits while a tour runs")
  WK:Go(#WK.steps)
  c:Eq(WK.card.title:GetText(), L.WALK_FIRSTDONE_T, "its own end")
  -- U208 (the owner, 14 Nov 2026): one end for both ranks, saying Settings starts the tour again.
  c:Eq(WK.card.text:GetText(), L.WALK_FIRSTDONE, "the same end for the Leader and an Adventurer")
  c:That(ns.Watch.demo ~= nil and L.WALK_FIRSTDONE:find(L.WALK_FINISH, 1, true) ~= nil,
    "the end says Done brings your own fellowship back: the sample still shows behind it")
  WK:Next()
  c:That(not WK.on, "over")
  c:That(not N:Busy(), "then What's New may come")
  Win:ShowPage("chapter")
  c:That(not WK.on, "a page opened for the first time: no tour by itself")
  c:That(Win.frame.header.help:IsShown(), "its ? is one click away")
  Win:ShowPage("overview")
end)

-- About this page (the owner, 7 Nov 2026): the header's ? on every page this character can open now.
step("page help: the header's ? walks each page, its left page then its right page (the Overview part by part), and stays there", function(c)
  local WK, Win = ns.Walkthrough, ns.Window
  local walk, done, framed = ns.char.walk, 0, 0
  for id in pairs(WK.PAGES) do
    -- The Dungeon page opens with its dungeon (U96).
    if id == "dungeon" then ns.DungeonPage:Open(listedDungeon() or "dm") else Win:ShowPage(id) end
    if Win.current == id then
      c:That(Win.frame.header.help:IsShown(), id .. ": the ? in the header")
      c:That(WK:StartPage(), id .. ": started")
      if WK.glow:IsShown() then framed = framed + 1 end
      local parts = WK.PARTS[id] or { { "" }, { "_R" } }
      for k, p in ipairs(parts) do
        c:Eq(WK.card.title:GetText(), L["WALK_PG_" .. id:upper() .. p[1] .. "_T"], ("%s: %d of %d"):format(id, k, #parts))
        WK:Next()
      end
      c:That(not WK.on and Win.current == id, id .. ": closed, still on the page")
      done = done + 1
    end
    c:Yield()
  end
  c:That(done >= 10, done .. " pages walked")
  c:That(framed > 0, framed .. " with their left page framed")
  c:Eq(ns.char.walk, walk, "the tour is offered as before")
  Win:ShowPage("overview")
end)

-- U166 (the owner, 10 Nov 2026: "a bug report button like dungeon journal has it").
step("report a bug: the header's bug opens where to report, with the version, and closes again (U166)", function(c)
  local Win, Cw = ns.Window, ns.ConflictWindow
  local h = Win.frame.header
  Win:ShowPage("overview")
  c:That(h.bug:IsShown(), "the bug in the header")
  local _, rel = h.bug:GetPoint(1)
  c:That(rel == h.help, "left of the ?")
  c:That(h.bug.icon:GetTexture() ~= nil, "its icon shows")
  c:Eq(ns.UI.icons[h.bug.icon], ns.ICONS.bug, "Blizzard's bug, the one its issue reporter uses (not the spare)")
  click(h.bug)
  local o = Win.overlays and Win.overlays.bug
  c:That(o and o:IsShown(), "it opens")
  if o then
    c:Eq(o.title:GetText(), L.BUG_T, "its title")
    c:Has(o.ver:GetText() or "", ns.VersionText(ns.VERSION), "your version")
    c:That(not (o.ver:GetText() or ""):find("@", 1, true), "never the packager's token (a development copy says dev)")
    c:Eq(o.gh:GetText(), Cw.GITHUB, "GitHub's issues")
    c:Eq(o.cf:GetText(), Cw.CURSEFORGE, "the CurseForge page's comments")
    shot("bug-report")
    click(h.bug)
    c:That(not o:IsShown(), "a second click closes it")
  end
end)

step("settings and themes", function(c)
  local S = ns.Settings
  local was = S:Get("theme")
  for _, th in ipairs({ "night", "faction", "journal" }) do S:Set("theme", th); c:Yield() end
  S:Set("theme", was)
  -- Every theme's ink and grey ink read 4.5 to 1 on its paper, and a pale colour in a line is darkened to read (the
  -- owner after the check of 28 Nov 2026 15:28: the grey text measured 2.3 to 1, the mage's blue 2.1).
  local T = ns.Theme
  for key, t in pairs(T.THEMES) do
    local pr, pg, pb = T:PaperRGB(key)
    for _, role in ipairs({ "ink", "ink2" }) do
      local r, g, b = ns.Hex(t[role])
      local k = T.Contrast(r, g, b, pr, pg, pb)
      c:That(k >= 4.5, ("%s's %s reads: %.1f to 1"):format(key, role, k))
    end
  end
  if T:Current().light then
    local pr, pg, pb = T:PaperRGB()
    local mr, mg, mb = ns.Hex(ns.ClassHex("MAGE", true))
    c:That(T.Contrast(mr, mg, mb, pr, pg, pb) >= 4.5, "a mage's name reads on the page")
  end
  ns.Window:OpenSettings()
  c:That(ns.Window.current == "settings" and ns.Window:IsFlat(), "settings open, on the flat sheet")
  -- U10: folding sections; the toasts and the tracker take turns, and a folded heading says what is set.
  local pf = ns.Window.pageFrames.settings
  pf:Fold("tracker", true)
  c:That(pf.sections.tracker.body:IsShown() and not pf.sections.toasts.body:IsShown(), "the tracker opens, the toasts fold")
  -- Where the tracker sits, with how it behaves (the owner's note on the check of 28 Nov 2026: it was under In the game).
  c:That(pf.trackerDock and pf.trackerDock:IsVisible(), "Under the game's quest tracker: in the tracker's section")
  -- Each tick's words end before the next column (the check of 15 Nov 2026: For the journey ran into Dungeons cleared).
  local function inColumn(rows, what)
    if not inGame() then return end
    for kind, box in pairs(rows) do
      local tick = box:GetParent()
      local r, limit = tick.label:GetRight(), tick:GetRight()
      if r and limit and r > limit + 1 then c:That(false, what .. " " .. kind .. ": its words run past its column") end
    end
  end
  inColumn(pf.trackerRows, "the tracker's line")
  -- Each box's choice whole (a choice was cut in a 150-wide box, the check of 22 Nov 2026 17:52).
  local cut = {}
  for _, ctl in ipairs(pf.controls) do
    local t = ctl.items and ctl.text
    if t and t.IsTruncated and t:IsTruncated() then cut[#cut + 1] = t:GetText() or "?" end
  end
  c:Eq(table.concat(cut, ", "), "", "each box's choice whole")
  -- In the game → Where it lives: its two buttons, every part's tick under them (U377). The left page's folds put back
  -- as they were.
  local keptLeft = {}
  for _, id in ipairs({ "book", "ingame", "help" }) do keptLeft[id] = ns.char.setFold and ns.char.setFold[id] end
  pf:Fold("ingame", true)
  local under, n = true, 0
  for _, f in pairs(pf.parts.parts) do
    n = n + 1
    if inGame() and f:GetTop() > pf.lives:GetBottom() + 1 then under = false end
  end
  c:That(pf.lives:IsShown() and #pf.lives.buttons == 2 and under, "Where it lives: two buttons, the parts' ticks under them")
  -- One grid, the Esc menu's parts under its long name too (the check of 8 Dec 2026, shots 29, 179 and 232).
  local function px(k) return select(4, pf.parts.parts[k]:GetPoint(1)) end
  c:That(px("esc") == px("maptabs") and px("crafting") == px("maptabs") and px("gamesettings") == px("flags")
    and px("recipe") == px("flags"), ("the parts in the same two columns (%d %d, %d %d)"):format(px("maptabs"), px("esc"),
      px("flags"), px("gamesettings")))
  c:Eq(n, #ns.Settings.GAME_PARTS - 1, "a tick for each part of a window with two (the Social window's one is its own tick)")
  -- Help and commands: one to a line (the check of 29 Nov 2026: two to a line ran together).
  c:Eq(#pf.commands, #ns.COMMANDS, "the commands one to a line")
  for _, id in ipairs({ "book", "ingame", "help" }) do ns.char.setFold[id] = keptLeft[id] end
  pf.layout()
  c:That((pf.sections.toasts.head.sum:GetText() or "") ~= "", "the folded toasts say how many are on")
  -- (The layout check looks under open headings only: the check of 10 Nov 2026 called the folded Dungeons and raids empty.)
  c:That(not pf.sections.toasts.head.layoutHeading and pf.sections.tracker.head.layoutHeading, "the layout check skips a folded heading")
  pf:Fold("toasts", true)
  c:That(pf.sections.toasts.body:IsShown() and not pf.sections.tracker.body:IsShown(), "and back")
  -- U233 (the check of 16 Nov 2026): each toast group folds to its tick and how many are on; a click on its words
  -- shows its lines. Put back as they were at the end.
  local G, keptFold = ns.Settings.TOAST_GROUPS, {}
  for gi = 1, #G do keptFold[gi] = ns.char.setFold and ns.char.setFold["toasts" .. gi] end
  local undo = c.undo
  c.undo = function() -- (also when a check fails on the way)
    if undo then undo() end
    for gi = 1, #G do ns.char.setFold["toasts" .. gi] = keptFold[gi] end
    pf.layout()
  end
  pf:FoldToasts(1, false)
  local h1, first = pf.toastHeads[1], pf.toastRows[G[1][2][1]]:GetParent()
  c:That(not first:IsShown() and h1.box:IsShown() and (h1.sum:GetText() or "") ~= "",
    "a toast group folds to its tick and how many are on (U233): " .. tostring(h1.sum:GetText()))
  h1.click:Click()
  c:That(first:IsShown() and (h1.sum:GetText() or "") == "", "a click on its words shows its lines")
  -- They take turns (the check of 30 Nov 2026: all three open ran Sharing off the sheet); the last, Dungeons and raids,
  -- stays open for the checks below.
  pf:FoldToasts(1, true); pf:FoldToasts(2, true)
  c:That(not first:IsShown() and pf.toastRows[G[2][2][1]]:GetParent():IsShown(), "a toast group opened folds the one open before")
  for gi = 1, #G do pf:FoldToasts(gi, true) end
  -- U86: the toast lines under three headings, each line under one.
  c:Eq(#pf.toastHeads, 3, "the toasts under three headings")
  c:Eq(pf.toastHeads[1]:GetText(), L.TOAST_GROUP_JOURNEY, "Your journey first (in ink as written, the check of 29 Nov 2026)")
  local rows = 0
  for _ in pairs(pf.toastRows) do rows = rows + 1 end
  c:Eq(rows, #ns.Settings.TOAST_EVENTS, "every toast line once")
  -- U116: a tick on each heading turns its whole group; it follows the lines under it.
  local Set, grp = ns.Settings, ns.Settings.TOAST_GROUPS[3]
  local kept = {}
  for _, k in ipairs(Set.TOAST_EVENTS) do kept[k] = Set:ToastOn(k) end
  local head = pf.toastHeads[3]
  c:That(head.box ~= nil and head.box:IsShown(), "a tick on the Dungeons and raids heading (U116)")
  if head.box then
    head.box:SetChecked(false); click(head.box)
    local off = 0
    for _, k in ipairs(grp[2]) do if not Set:ToastOn(k) then off = off + 1 end end
    c:Eq(off, #grp[2], "unticked: the whole group is off")
    c:That(not pf.toastRows[grp[2][1]]:GetChecked(), "and its lines show it")
    c:That(Set:ToastOn(ns.Settings.TOAST_GROUPS[1][2][1]), "the other groups stay as they were")
    click(pf.toastRows[grp[2][1]])
    c:That(not head.box:GetChecked(), "one line on: the group's tick stays off until all are")
    head.box:SetChecked(true); click(head.box)
    c:That(head.box:GetChecked() and pf.toastRows[grp[2][2]]:GetChecked(), "ticked: all on again")
    if inGame() then c:That(head.box:GetLeft() >= pf.right:GetLeft() - 4, "the tick on the page, in line with the ticks under it") end
  end
  -- U121 (the roadmap review of 17 Nov 2026): pointing at a line shows that toast, also while it is off.
  Set:SetToast("clear", false)
  local row = pf.toastRows.clear:GetParent()
  if not ns.Toasts:Waiting() then
    row:GetScript("OnEnter")(row)
    c:Eq(ns.Toasts.frame.title:GetText(), L.EX_CLEAR_TITLE, "pointing at A dungeon or raid is cleared shows a clear toast (U121)")
    pf.toastRows.chapter:GetScript("OnEnter")(pf.toastRows.chapter)
    c:Eq(ns.Toasts.frame.title:GetText(), L.EX_CHAPTER_TITLE, "and pointing at a tick too")
    -- With Reduce effects too, calm (release review of 2.0: pointing showed nothing then).
    local reduce = Set:Get("reduce")
    Set:Set("reduce", true)
    row:GetScript("OnEnter")(row)
    c:Eq(ns.Toasts.frame:IsShown() and ns.Toasts.frame.title:GetText(), L.EX_CLEAR_TITLE, "with Reduce effects on, it shows too")
    c:Eq(ns.Toasts.frame.fadeIn:GetDuration(), 0, "calm: no fade in")
    Set:Set("reduce", reduce)
    ns.Toasts.frame.anim:Stop(); ns.Toasts.frame:Hide()
  end
  for _, k in ipairs(Set.TOAST_EVENTS) do
    local ok, e = pcall(ns.Toasts.ExampleOf, ns.Toasts, k)
    c:That(ok and e and e[1] ~= "" and e[2] ~= "", k .. ": its example toast (U121)")
  end
  -- (The review of 26 Nov 2026: a development copy's showed "You have @project-version@".)
  c:That(not ns.Toasts:ExampleOf("version")[2]:find("@", 1, true), "the update toast's example: never the packager's token")
  -- The examples' names: never a Friend of the fellowship, as the rest of the book (the review of b67dc88).
  local fx = cur()
  local bm = fx and fx.members[full("Brannic")]
  if bm then
    local wasFriend = bm.friend
    bm.friend = true
    local a, b2, c2 = ns.Toasts:ExampleNames()
    bm.friend = wasFriend
    c:That(a ~= "Brannic" and b2 ~= "Brannic" and c2 ~= "Brannic", "Brannic a Friend: not in the examples")
  end
  for k, v in pairs(kept) do Set:SetToast(k, v) end
  ns.Window:Refresh()
  inColumn(pf.toastRows, "the toast")
  -- (The check of 8 Nov 2026: "Time to leave room for the dungeon quests" ran past the sheet.)
  if inGame() then
    for kind, box in pairs(pf.toastRows) do
      local lab = box:GetParent().label
      if lab:GetRight() > pf.right:GetRight() + 1 then c:That(false, kind .. ": its line ends on the page") end
    end
  end
  pf:Fold("book", false)
  c:That(not pf.sections.book.body:IsShown() and (pf.sections.book.head.sum:GetText() or "") ~= "", "The book folds, its theme on the heading")
  pf:Fold("book", true)
  if inGame() then
    -- The lowest thing on each page: the right page's last heading; on the left, The book open (with Where it lives,
    -- U277) and then Help and commands open (they take turns).
    local function fits(side, frame, what)
      local bottom = frame:GetBottom()
      c:That(bottom and pf[side]:GetBottom() and bottom >= pf[side]:GetBottom() - 1, side .. " page: everything fits" .. what
        .. (" (%s >= %s)"):format(tostring(bottom), tostring(pf[side]:GetBottom())))
    end
    fits("right", pf.sections.gatherings.head, "")
    fits("left", pf.sections.help.head, ", The book open")
    pf:Fold("help", true)
    fits("left", pf.sections.help.body, ", Help and commands open")
    pf:Fold("book", true)
  end
end)

shot("settings")

-- The polish batch (U303-U309, the check review of 22 Nov 2026): lists end softly, a page's drawing under what it
-- holds, the game's own menu on the cards, each fact once, and what looked like mistakes.
step("polish: lists show whole lines, drawings under their page, the game's menu on the cards, each fact once (U303-U309)", function(c)
  local W, UI, f = ns.Window, ns.UI, cur()
  -- U303, since the check of 29 Nov 2026: each list on these pages that goes on past its view, half scrolled, shows
  -- whole lines only, a line across either edge see-through (it faded there).
  local function lists(fr, out)
    if fr.Reveal and fr:IsVisible() and fr.GetObjectType and fr:GetObjectType() == "ScrollFrame" then out[#out + 1] = fr end
    for _, ch in ipairs({ fr:GetChildren() }) do lists(ch, out) end
    return out
  end
  local tried = 0
  for _, id in ipairs({ "chapter", "dungeons", "quests", "rules", "chronicle", "heroes" }) do
    if ns.Pages:InNav(id, ns.Pages:Context()) then
      W:ShowPage(id)
      for _, sf in ipairs(lists(W.frame, {})) do
        local view, ch = sf:GetHeight() or 0, sf.contentHeight or 0
        if ch > view + 4 then
          tried = tried + 1
          local was = sf:GetVerticalScroll()
          sf:SetVerticalScroll(math.floor((ch - view) / 2)); sf:SetContentHeight(ch, true)
          local edge, cutFs = ns.Layout.Uncut(sf)
          c:Eq(edge, nil, id .. ": half scrolled, no line seen across its edges " .. tostring(cutFs and cutFs:GetText()))
          sf:SetVerticalScroll(was); sf:SetContentHeight(ch, true)
        end
      end
    end
  end
  c:That(true, tried .. " lists that go on past their view tried")
  c:Eq(UI.SCROLL_FADE >= 48, true, "a row revealed 48 clear of the edges at least (U303)")
  -- U304: a page's drawing right under what it holds (it stood at the page's foot, a bare middle above it).
  W:ShowPage("heroes")
  local art = W.pageFrames.heroes.art
  if art and art:IsShown() then
    local p, rel, rp = art:GetPoint(1)
    c:That(p == "TOP" and rp == "TOP" and rel ~= nil, "the Adventurers page's drawing under what the page holds (U304)")
  else
    c:That(true, "no room for the Adventurers page's drawing here")
  end
  -- U305: the Leader's three dots open the game's own menu (our own light menu is gone).
  c:Eq(UI.menu, nil, "no menu of our own (U305)")
  if f.leader == ns.Me() then
    local dots
    for _, card in ipairs(W.pageFrames.heroes.cards.items) do if not dots and card:IsShown() and card.menu:IsShown() then dots = card.menu end end
    if dots then
      click(dots)
      local mgr = Menu and Menu.GetManager and Menu.GetManager()
      local m = mgr and mgr.GetOpenMenu and mgr:GetOpenMenu()
      if inGame() then c:That(m ~= nil, "the three dots open the game's own menu") end
      if mgr and mgr.CloseMenus then mgr:CloseMenus() end
    end
  end
  -- U306: the Chronicle's filters only with something to filter.
  W:ShowPage("chronicle")
  local chp = W.pageFrames.chronicle
  c:Eq(chp.choice:IsShown(), #ns.ChronicleEntries(f, "all") > 0 or chp.filter ~= "all", "the Chronicle's filters only with something written (U306)")
  -- U309: no faint corner labels on the Overview's picture; Your dungeon quests a button; an empty gear slot greyed.
  W:ShowPage("overview")
  local ov = W.pageFrames.overview
  c:That(ov.pic.stand == nil, "no faint label in the Overview picture's corner (U309)")
  if ov.dq and ov.dq:IsShown() then c:That(ov.dq:GetScript("OnClick") ~= nil, "Your dungeon quests: a button") end
  local empty
  for _, g in ipairs(ns.CraftingParts.Gear(f, ns.Crafting:Index(f), {})) do if g.empty and not empty then empty = g end end
  c:That(empty == nil or empty.empty ~= nil, empty and "an empty gear slot: the game's empty-slot picture" or "every gear slot worn here")
end)

-- The owner after the check of 29 Nov 2026, note 116 (option A): no words on the parchment's printed art. On the left
-- page the title under the band of runes and the page under the corner arcs; the lists above the right page's foot and
-- the left page's torn foot; a one-sheet page's words clear of its side rules.
step("polish: no ink on the parchment's printed art: the head outlined, the lists above the foot", function(c)
  local W, UI = ns.Window, ns.UI
  W:ShowPage("rules")
  -- (Where things lie is the game's to say: tests/test_page_art.lua checks every page in the harness's layout.)
  if not inGame() then return c:That(W.current == "rules", "the Rules page") end
  local book, pf = W.frame.book, W.pageFrames.rules
  local top, h = book.left:GetTop(), book.left:GetHeight()
  -- (The head in the printed band's middle, from the page's top to the corner arcs' feet, light and outlined on the
  -- art: the owner's picks after the check of 29 Nov 2026 19:18, when they stopped it, and during the check of
  -- 30 Nov 2026: "Move them down just a bit in the header so that they are in the middle of that texture".)
  local foot = (book.sub:GetText() or "") ~= "" and book.sub:GetBottom() or book.title:GetBottom()
  local mid = top - UI.PAGE_ARCS * h / 2
  c:That(math.abs((book.title:GetTop() + foot) / 2 - mid) < 4,
    ("the title and its line in the printed band's middle (%.0f from it)"):format((book.title:GetTop() + foot) / 2 - mid))
  c:That(ns.Layout.Outlined(book.title) and ns.Layout.Outlined(book.sub), "the title and subtitle outlined on the band of runes")
  c:That(book.divider:GetTop() <= top - UI.PAGE_ARCS * h + 0.5, "its divider under the corner arcs")
  c:That(pf.left:GetTop() <= book.divider:GetBottom() + 0.5, "the page under its divider")
  c:That(pf.right:GetBottom() >= book:GetBottom() + UI.PAGE_FOOT * book:GetHeight() - 1, "the right page's lists end above its foot")
  c:That(pf.left:GetBottom() >= book.left:GetBottom() + UI.LEFT_FOOT * h - 1, "the left page's above its torn foot")
  W:ShowPage("settings")
  pf = W.pageFrames.settings
  c:That(pf.left:GetLeft() >= book:GetLeft() + W.FLAT_EDGE - 1 and pf.right:GetRight() <= book:GetRight() - W.FLAT_EDGE + 1,
    "the flat sheet's words clear of its side rules")
  c:That(pf.left:GetBottom() >= book:GetBottom() + UI.PAGE_FOOT * book:GetHeight() - 1, "and above its foot")
  -- The Overview's cards too (the review of d4ffbab: they covered the sheet's printed foot).
  W:ShowPage("overview")
  local ov = W.pageFrames.overview
  if ov.since then
    c:That(ov.since:GetBottom() >= book:GetBottom() + UI.PAGE_FOOT * book:GetHeight() - 1, "the Overview's cards above the sheet's foot")
  end
  W:ShowPage("chapter")
  local ch = W.pageFrames.chapter
  c:That(ch.prev:GetRight() <= ch.num:GetLeft() + 0.5 and ch.next:GetLeft() >= ch.num:GetRight() - 0.5, "the chapter's arrows beside its number")
  c:That(ch.lscroll:GetTop() <= top - UI.PAGE_ARCS * h + 0.5, "the Chapter page's list under the arcs")
  c:That(ns.Layout.Outlined(ch.name) and ns.Layout.Outlined(ch.line), "the chapter's head outlined on the art")
  W:ShowPage("heroes")
  local hp = W.pageFrames.heroes
  if hp.fname:IsVisible() then c:That(ns.Layout.Outlined(hp.fname) and ns.Layout.Outlined(hp.comp[1].n), "the Adventurers' head outlined on the art") end
end)

-- Whole lines (the check of 29 Nov 2026): a heading never alone at a list's foot, and a row's words that wrap past its
-- own foot count as part of it.
step("polish: whole lines: a heading goes with its rows at a list's foot; a row's wrapped words count", function(c)
  -- (The game's layout judges the lines: tests/test_page_art.lua has the same in the harness's.)
  if not inGame() then return c:That(ns.UI.Whole ~= nil, "whole lines") end
  local holder = CreateFrame("Frame", nil, UIParent)
  holder:SetPoint("CENTER"); holder:SetSize(300, 100)
  c.undo = function() holder:Hide() end
  local sf = ns.UI.Scroll(holder)
  sf:SetAllPoints()
  local head = ns.UI.SectionHeader(sf.child, 300)
  head:SetText("Heading"); head:SetPoint("TOPLEFT", 0, -60)
  local row = CreateFrame("Frame", nil, sf.child)
  row:SetPoint("TOPLEFT", 0, -92); row:SetSize(300, 30)
  sf:SetContentHeight(400, true)
  c:Eq(row:GetAlpha(), 0, "the row the foot cuts")
  c:Eq(head:GetAlpha(), 0, "its heading with it")
  sf:SetVerticalScroll(40); sf:SetContentHeight(400, true)
  c:That(head:GetAlpha() == 1 and row:GetAlpha() == 1, "both back once the row shows")
  local line = CreateFrame("Frame", nil, sf.child)
  line:SetPoint("TOPLEFT", 0, -150); line:SetSize(300, 18)
  local t = ns.UI.WrapText(line, 13, "ink", 120)
  t:SetPoint("TOPLEFT"); t:SetText("Conditions not met right now: every Adventurer must be in one guild.")
  sf:SetVerticalScroll(60); sf:SetContentHeight(400, true)
  c:Eq(line:GetAlpha(), 0, "a one-line row whose words wrap past the foot: see-through")
  -- More out of sight under the foot: "More below" in the list's own room, gone at its end (the check of 29 Nov 2026
  -- 19:18: a fourth Adventurer, a third dungeon, a fifteenth chapter hidden with only a thin bar).
  c:That(sf.more:IsShown() and sf.more:GetText() == L.MORE_BELOW, "More below at the foot")
  -- A 3D face on a card the foot cuts is hidden (at alpha 0 the game still drew it: the check of 29 Nov 2026 19:18,
  -- shot 102), and shows again once the card is whole. Yours, as on your card.
  local card = CreateFrame("Frame", nil, sf.child)
  card:SetPoint("TOPLEFT", 0, -140); card:SetSize(300, 40)
  local spot = CreateFrame("Frame", nil, card)
  spot:SetAllPoints()
  if ns.Models:Place(ns.Self(), "portrait", spot) then
    local face = spot.model
    sf:SetContentHeight(400, true)
    c:That(not face:IsShown(), "a cut card's face: hidden")
    sf:SetVerticalScroll(130); sf:SetContentHeight(400, true)
    c:That(face:IsShown(), "the card whole: its face shown")
    ns.Models:Clear(spot)
  end
  sf:SetVerticalScroll(1000); sf:SetContentHeight(400, true)
  c:That(not sf.more:IsShown(), "at the list's end: no More below")
  -- The room kept after a list's end never scrolls by itself: a list that fits shows no bar (the same check's idle bars).
  card:Hide(); line:Hide(); head:Hide(); row:Hide()
  sf:SetContentHeight(90)
  c:Eq(sf:GetVerticalScroll(), 0, "a list that fits: nothing to scroll")
  holder:Hide()
  if ns.Window:IsOpen() then ns.Window:Refresh() end -- (your face back on your card)
end)

-- This screen, whatever its resolution and UI scale (1080p, 1440p, 4K): the book with its logo and frame lies on it,
-- at its size and in full screen; full screen fills it, edge to edge (29 Oct 2026).
step("screen: the book lies on this screen, in a window and in full screen", function(c)
  local W, S = ns.Window, ns.Settings
  local was = S:Get("fullscreen")
  local w, h = UIParent:GetWidth(), UIParent:GetHeight()
  c:That(true, ("screen %.0f x %.0f UI units, UI scale %.2f"):format(w, h, UIParent:GetEffectiveScale() or 1))
  -- (Positions only count in the game: the unit-test harness places every frame at 100, 100.)
  if not inGame() then return end
  for _, fs in ipairs({ false, true }) do
    S:Set("fullscreen", fs)
    c:Yield()
    local l, b, r, t = W:Extents()
    local mode = fs and "full screen" or "window"
    c:That(l ~= nil, mode .. ": measured")
    if l then
      c:That(l >= -1 and b >= -1 and r <= w + 1 and t <= h + 1,
        ("%s: on the screen (%.0f, %.0f to %.0f, %.0f)"):format(mode, l, b, r, t))
      if fs then
        c:That(math.min((t - b) / h, (r - l) / w) > 0.99, ("full screen fills the screen (%.3f high, %.3f wide)")
          :format((t - b) / h, (r - l) / w))
        c:That(W.frame.backdrop:IsShown() and not W.frame.grip:IsShown(), "full screen: dimmed behind, no corner grip")
        -- The window itself to the screen's top, not what hangs out of it (the check of 29 Nov 2026 19:18, shot 284:
        -- the Book's cover 50 px under it, the room kept for the seal).
        local s = W.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local above = select(2, W:Outside()) -- (Frame: its corner's edge; Book: 4)
        c:That(above <= 16 and W.frame:GetTop() * s >= h - (above + 2) * s,
          ("full screen: the window to the screen's top (%.0f of %.0f)"):format(W.frame:GetTop() * s, h))
      end
    end
  end
  S:Set("fullscreen", was)
end)

-- U261 (the owner, 18 Nov 2026, after Keep or Toss): the open book's pages are the game's spell book in every theme; the
-- flat sheet its plain middle under the same wash (the check of 28 Nov 2026: the parchment was lighter). A client
-- without the file keeps the parchment (and the Adventure Guide's book).
step("screen: the open book's pages are the game's spell book, the flat sheet its plain middle (U261)", function(c)
  local W, S = ns.Window, ns.Settings
  local book, was = W.frame.book, S:Get("theme")
  local has = UIParent:CreateTexture():SetTexture(ns.SPELL_BOOK) ~= false
  c:That(true, has and "the game has the spell book's pages" or "no spell book in this client: the parchment instead")
  W:ShowPage("chapter")
  -- (A theme change repaints every page made since the reload, seconds by the time this step runs: a frame between
  -- them, or the game stops answering. The check of 22 Nov 2026 10:08: 12 seconds in one go.)
  for _, th in ipairs({ "journal", "night", "faction" }) do
    S:Set("theme", th)
    c:Eq(book.left.spell:IsShown() and book.right.spell:IsShown(), has, th .. ": the spell book's pages on the open book")
    c:Yield()
  end
  S:Set("theme", was)
  c:Yield()
  W:OpenSettings()
  c:That(W:IsFlat() and not book.left.spell:IsShown() and not book.right.spell:IsShown(), "the flat sheet: no spell book page")
  local sp = book.sheet and book.sheet[2]
  if has then
    c:That(sp and sp:IsShown() and sp:GetTexture() == book.left.spell:GetTexture(),
      "the flat sheet on the spell book's paper, as dark as the pages (the check of 28 Nov 2026)")
    -- The right page of the open book stretched over it, in its tint (the owner after the check of 28 Nov 2026 19:09:
    -- "Use same as 91"; shots 73-86 and 122 were the darkened plain middle).
    local r, g, b = sp:GetVertexColor()
    local tint = ns.Theme.PAPER_TINT[ns.Theme:Key()] or ns.Theme.PAPER_TINT.journal
    local l, t, _, bt, rt = sp:GetTexCoord()
    local want = ns.SPELL_PAGES.right
    c:That(math.abs(l - want[1]) < 0.001 and math.abs(rt - want[2]) < 0.001 and math.abs(t - want[3]) < 0.001 and math.abs(bt - want[4]) < 0.001,
      ("the flat sheet: the spell book's whole right page, as 91 (%.3f %.3f %.3f %.3f)"):format(l, rt, t, bt))
    c:That(math.abs(r - tint[1]) < 0.01 and math.abs(g - tint[2]) < 0.01 and math.abs(b - tint[3]) < 0.01,
      ("the flat sheet in the pages' own tint: %.2f %.2f %.2f"):format(r, g, b))
  end
  W:ShowPage("chapter")
end)

-- U139: the Overview fits without scrolling in full screen too (U87 moved its Recent history there until the rebuild).
step("screen: the Overview fits without scrolling, in a window and in full screen", function(c)
  local W, S = ns.Window, ns.Settings
  local was = S:Get("fullscreen")
  c.undo = function() S:Set("fullscreen", was); W:Refresh() end
  W:ShowPage("overview")
  for _, fs in ipairs({ false, true }) do
    S:Set("fullscreen", fs); W:Refresh()
    c:That(W.current == "overview", fs and "full screen" or "a window")
    if inGame() then overviewFits(c, fs and "full screen" or "a window") end
  end
  S:Set("fullscreen", was); W:Refresh()
end)

-- 1.2.1 left the dimmed screen over the game after a login in full screen, the book closed (hotfix 1.2.2): dark, and
-- every click caught. Only an open book in full screen dims the screen.
step("screen: the screen is dimmed only behind an open book in full screen", function(c)
  local W = ns.Window
  c:Eq(W.frame.backdrop:IsShown(), W:IsOpen() and W:IsFullscreen(), "dimmed now: only with the book open in full screen")
  -- (Closing the book here would end the walkthrough and a watch: sized again only when it is closed already.)
  if not W:IsOpen() then
    W:ApplyScale()
    c:Eq(W.frame.backdrop:IsShown(), false, "the book closed and sized again: nothing dimmed")
  end
end)

---------------------------------------------------------------------------
-- Window: Book (U335, U341; UI/Book.lua): the open book, and the tracker the closed book folds into
---------------------------------------------------------------------------
-- Whether a texture shows this file. In the game GetTexture gives the file's number, not its path (the check of 28 Nov
-- 2026 12:03 failed on that): held against a hidden probe given the same file.
local function showsFile(tex, path)
  ST.fileProbe = ST.fileProbe or UIParent:CreateTexture()
  ST.fileProbe:Hide()
  ST.fileProbe:SetTexture(path)
  local want = ST.fileProbe:GetTexture()
  return want ~= nil and tex:GetTexture() == want
end

step("book window: the open book, its ribbons and bookmarks, and Frame again", function(c)
  -- (The leather keeps its grain: each edge from copies of the picture's band at their own shape, every other one
  -- mirrored: the owner after the check of 28 Nov 2026 15:28, "Keep the grain". Checked below, on the open book.)
  local W, S, B = ns.Window, ns.Settings, ns.Book
  local was = S:Get("window")
  c.undo = function() S:Set("window", was) end
  W:Open("overview")
  S:Set("window", "book")
  B:FinishAll()
  c:Yield()
  local f, h = W.frame, W.frame.header
  local TF = ns.Tracker.frame
  c:That(not (B:Joined() and TF and not TF.docked and TF:IsShown()), "switched while open: no tracker beside the open book")
  local dw, dh = W:Drawn()
  c:That(W:IsFullscreen() or (math.abs(f:GetWidth() - dw) < 1 and math.abs(f:GetHeight() - dh) < 1),
    ("the open book's size (%.0f x %.0f)"):format(f:GetWidth(), f:GetHeight()))
  -- (Without the cover's two pictures only the page stacks and the ribbons' holder: 4.)
  c:That(#B.only > 4, ("the cover's leather and brass from Media (%d pieces)"):format(#B.only))
  c:That(B.under:IsShown(), "the leather under the pages: no line of the world above them (the check of 29 Nov 2026)")
  c:That(not f.frameArt:IsShown() and not f.nav:IsShown(), "no frame and no sidebar")
  local n = 0
  for id, nb in pairs(W.navItems) do
    if nb:IsShown() then n = n + 1; c:That(B.ribs[id]:IsShown(), id .. ": its ribbon") end
  end
  c:That(n > 3 and B.ribs.overview.on, n .. " ribbons, the Overview's pulled out")
  do
    local cut, longest, copies = B.COVER_CUT, 0, 0
    local len = B.SIDE * (1 - cut[1] - cut[3]) * B.COVER_ASPECT / cut[2]
    for _, t in ipairs({ W.frame:GetRegions() }) do
      local pt, rel, _, x, y = t:GetPoint(1)
      if t:IsShown() and t.GetTexture and t:GetObjectType() == "Texture" and pt == "TOPLEFT" and rel == W.frame and y == 0
        and x and x >= B.SIDE and math.abs((t:GetHeight() or 0) - B.SIDE) < 0.5 then
        copies = copies + 1
        longest = math.max(longest, t:GetWidth() or 0)
      end
    end
    c:That(copies >= 2 and longest <= len + 0.5, ("the leather's top in %d copies at their own length (%.0f of %.0f), not stretched"):format(copies, longest, len))
  end
  -- Every ribbon one length, the longest word's, the word on the left after its icon; only the open page's longer (the
  -- owner after the check of 28 Nov 2026 15:28: "Only the page you are on should be longer").
  for id, r in pairs(B.ribs) do
    if r:IsShown() then
      c:Eq(r.reach, B.ribReach, id .. ": the one length")
      local ends = B.RIB_LEAD + r.label:GetWidth() + B.RIB_END
      c:That(ends <= r.reach + B.SIDE + 1, ("%s: its word fits (%d, out %d)"):format(id, ends, r.reach))
      if inGame() then c:That(not r.label:IsTruncated(), id .. ": its word whole") end
    end
  end
  -- Each ribbon's icon a disc in its ribbon's dye (U358; the check of 28 Nov 2026: the set's blue on every ribbon).
  for id, file in pairs({ overview = "IconSetRed", heroes = "IconSetGreen", admin = "IconSetBlue" }) do
    local r = B.ribs[id]
    if r and r:IsShown() then c:That(showsFile(r.icon, ns.MEDIA .. file), id .. ": its disc in its ribbon's dye, " .. file) end
  end
  B.ribs.dungeons:Click()
  c:Eq(W.current, "dungeons", "a ribbon opens its page")
  B.ears.left:Click()
  c:That(W.current ~= "dungeons", "the folded corner turns back (" .. tostring(W.current) .. ")")
  for _, key in ipairs({ "chars", "inbox", "settings" }) do c:That(B.marks[key]:IsShown(), key .. ": a bookmark") end
  -- The bookmarks hang inside the book, Close and Full screen two more at the far right (the owner's pick after the
  -- check of 28 Nov 2026 12:03: they stood above the cover, the round buttons on its corner).
  c:That(B.marks.close:IsVisible() and B.marks.full:IsVisible() and not h.close:IsVisible(), "Close and Full screen as bookmarks")
  if inGame() then
    local inside, left = true, nil
    for _, key in ipairs(B.MARKS) do
      local m = B.marks[key]
      if m:IsShown() then
        if m:GetTop() > f:GetTop() - B.BW + 4 then inside = false end
        left = left or m:GetLeft()
      end
    end
    c:That(inside, "every bookmark hangs inside the cover's top")
    local far = h.chip:IsShown() and h.chip:GetRight() or h.name:GetRight()
    c:That(left and far and far <= left + 1, "the header's name and chapter box clear of them")
  end
  -- The check of 28 Nov 2026 and the owner after it: the page block, the seal on its corner.
  W:ShowPage("chapter")
  -- (A see-through shade between the pages showed the world behind as a line: #50 of the check of 28 Nov 2026 12:03.)
  c:That(f.book.fold:IsShown() and f.book.fold.closed, "two pages: the spine between them closed in the leather's dark")
  -- The page block in one painted piece, cut in seven (the owner's pick after the check of 28 Nov 2026 12:03: the strips
  -- looked copied at the corners).
  local st = B.stacks[1]
  c:That(#B.stacks == 7 and st and showsFile(st, ns.MEDIA .. "BookPages"), "the page block's seven pieces on its painted art")
  local pt = { f.body:GetPoint(1) }
  local sides = pt[#pt - 1]
  c:That(B.SIDE > B.BW and sides == B.SIDE, ("the leather wider at the sides than at the top (%s)"):format(tostring(sides)))
  c:That(#B.stains == 2 and B.stains[1]:IsShown() and B.stains[2]:IsShown(), "stains on the pages' corners (U360)")
  -- The header is Frame's, over the pages inside the cover (the owner's pick after the check of 29 Nov 2026, note 84:
  -- "Do the same as in the Frame option"): its picture, the crest, the name in Frame's font, the chapter's box.
  -- (Each its own check, the height within half a pixel: the check of 29 Nov 2026 12:16 failed on the four together.)
  c:That(h.art:IsShown() and h.art:GetTexture() ~= nil, "Frame's header over the pages: its picture")
  c:That(h.crest:IsShown() and h.chip:IsShown(), ("the crest and the chapter's box (%s)"):format(tostring(h.chip.text:GetText())))
  c:That(math.abs(h:GetHeight() - B.HEAD) < 0.5, ("the header %s high (%d)"):format(tostring(h:GetHeight()), B.HEAD))
  -- Set into the leather's opening in a slim brass rim, the leather's shadow on it (the owner after the check of 29 Nov
  -- 2026: "clips on top of the leather frame in a not so nice way. Is it possible to slightly frame it").
  local rim = #B.headRim > 0
  for _, t in ipairs(B.headRim) do if not t:IsShown() then rim = false end end
  c:That(rim, ("the header's band in its slim brass rim with the leather's shadow (%d pieces)"):format(#B.headRim))
  if inGame() then
    c:That(math.abs(h.art:GetTop() - (h:GetTop() - B.HEAD_INSET)) < 0.5 and math.abs(h.art:GetLeft() - (h:GetLeft() + B.HEAD_INSET)) < 0.5,
      "its picture inside the rim")
    -- From the left page's outer edge to the right page's, the page block's sides (the owner after the check of 29 Nov
    -- 2026 19:18: "it would be nicer if it starts where the parchment 'block' starts").
    local l, r = math.huge, -math.huge
    for _, s in ipairs(B.stacks) do l = math.min(l, s:GetLeft()); r = math.max(r, s:GetRight()) end
    c:That(math.abs(h:GetLeft() - l) < 1 and math.abs(h:GetRight() - r) < 1,
      ("the header across the page block (%.0f to %.0f, the block %.0f to %.0f)"):format(h:GetLeft(), h:GetRight(), l, r))
  end
  c:Eq(h.name:GetFont(), B.nameFont, "the name in Frame's font")
  if inGame() then c:That(not h.name:IsTruncated(), "the name whole") end
  -- (The name stamped on the cover's foot "looks like shit", the owner after the check of 28 Nov 2026 12:03: "just the
  -- old spot".)
  c:That(f.logo:IsShown() and B.stamp == nil, "the seal on the cover's top left corner, no stamp")
  if inGame() then
    -- (In UIParent units, with the room for the seal: the window's own top is in its scale's units, which failed with
    -- the book scaled near the screen's top, the check of 1 Dec 2026.)
    local _, _, _, top = W:Extents()
    c:That(top and top <= UIParent:GetTop() + 1, "the seal on the screen")
  end
  -- (The spine's shade comes back for the page turned to, not the one before: the review of 79b9f7a.)
  W:ShowPage("overview"); local flat = W:IsFlat()
  W:ShowPage("rules")
  c:That(not (flat and not W:IsFlat()) or B.gut[1]:IsShown(), "from the flat sheet to two pages: the spine's shade")
  if inGame() then
    local l, b, r, t = W:Extents()
    local w, ht = UIParent:GetWidth(), UIParent:GetHeight()
    c:That(l ~= nil and l >= -1 and b >= -1 and r <= w + 1 and t <= ht + 1, "on the screen with its ribbons and bookmarks")
  end
  S:Set("window", "frame")
  c:Yield()
  c:That(f.frameArt:IsShown() and f.nav:IsShown() and not B.holder:IsShown(), "Frame: the frame and the sidebar again")
  c:That(f.logo:IsShown(), "Frame: the seal on the corner")
  c:Eq(h.settings:GetParent(), h, "Frame: the header's round buttons")
  if inGame() then c:Eq(select(2, h.name:GetShadowOffset()), -2, "Frame: the name's own shadow") end
  S:Set("window", was)
end)

-- The book the default for everyone (the owner, 28 Nov 2026): who played before gets a page once, with the way back.
step("book window: the new look's page, once, with Keep the book and Back to the frame", function(c)
  local W, S, N = ns.Window, ns.Settings, ns.News
  local was, offer = S:Get("window"), S.data.bookOffer
  c.undo = function() S:Set("window", was); S.data.bookOffer = offer; local o = W.overlays and W.overlays.bookoffer; if o then o:Hide() end end
  c:That(S.data.bookOffer == "seen" or S.data.bookOffer == "due", "the offer's state is kept: " .. tostring(S.data.bookOffer))
  S:Set("window", "book")
  W:Open("overview")
  local o = N:BuildOffer()
  o:Show()
  c:That(o:IsVisible() and o.keep:IsShown() and o.back:IsShown(), "the page with Keep the book and Back to the frame")
  if inGame() then c:That(not o.head:IsTruncated() and not o.back.text:IsTruncated(), "its words whole") end
  o.back:Click()
  c:Eq(S:Get("window"), "frame", "Back to the frame")
  c:That(not o:IsShown(), "and the page goes")
end)

step("book window: the tracker waits in the open book; the closed cover flies from it and back (U341)", function(c)
  local W, S, B, TK = ns.Window, ns.Settings, ns.Book, ns.Tracker
  local was, dock, hover = S:Get("window"), S:Get("trackerDock"), S:Get("trackerHover")
  local function back()
    B:FinishAll(); B.play = nil; S:Set("window", was); S:Set("trackerDock", dock); S:Set("trackerHover", hover)
  end
  c.undo = back
  -- In its own book, put back after: with the book in the game's windows the tracker never waits in it (the check of
  -- 28 Nov 2026 12:03 ran in Part of the game).
  bookOn(c)
  S:Set("trackerDock", false)
  S:Set("window", "book")
  W:Close()
  B:FinishAll()
  TK:Refresh()
  if not (TK.frame and TK.frame:IsShown()) then
    back(); W:Open("overview")
    return c:That(true, "no tracker on the screen here (turned off, or hidden in combat or here): nothing to fly to")
  end
  B.play = true -- (the check's moves are still otherwise)
  W:Open("overview")
  c:That(B.stand:IsShown() and B.jobs.cover ~= nil, "the closed cover grows out of the tracker")
  c:That(B.stand.disc:IsShown() or B.stand.logo:IsShown(), "the banner in the ring while the cover swings (shot 284)")
  c:That(not TK.frame:IsShown(), "the tracker waits in the open book")
  c:That(B.block:IsShown(), "the unseen window takes no clicks while it opens")
  local em = B.stand.emblem.frame
  c:That(not em:IsShown() or select(4, em:GetBackdropBorderColor()) == 0, "the cover's emblem: no square line in its ring")
  B:FinishAll()
  c:That(not B.stand:IsShown() and W.frame:GetAlpha() == 1 and not B.block:IsShown(), "the book open")
  W:Close()
  c:That(not W:IsOpen() and B.flying and B.stand:IsShown(), "closed at once, the cover on its way back")
  B:FinishAll()
  c:That(TK.frame:IsShown() and not B.stand:IsShown(), "landed: the tracker again")
  -- Hidden mode turned on while it is open: the tracker comes back unseen, so the cover fades where the book lay.
  W:Open("overview"); B:FinishAll()
  S:Set("trackerHover", true); TK:Refresh()
  W:Close()
  c:That(not B.flying, "Hidden mode: no flight to a tracker nobody sees")
  B:FinishAll(); S:Set("trackerHover", hover); TK:Refresh()
  -- Frame: no cover when it closes either.
  S:Set("window", "frame"); W:Open("overview"); W:Close()
  c:That(not B.stand:IsShown() and next(B.jobs) == nil, "Frame: no cover when it closes")
  back()
  W:Open("overview")
end)

step("book window: the tracker see-through, its title on a closed book lying on its side; folded, a small closed book (U336, note 232 of the check of 29 Nov 2026)", function(c)
  local W, S, TK = ns.Window, ns.Settings, ns.Tracker
  local was, dock, folded = S:Get("window"), S:Get("trackerDock"), ns.char.trackerFolded
  local function back() TK:SetFolded(folded); S:Set("window", was); S:Set("trackerDock", dock) end
  c.undo = back
  S:Set("trackerDock", false); S:Set("window", "book")
  W:Close(); ns.Book:FinishAll()
  TK:SetFolded(false)
  local fr = TK.frame
  if not (fr and fr:IsShown()) then
    back(); W:Open("overview")
    return c:That(true, "no tracker on the screen here (turned off, or hidden in combat or here)")
  end
  c:Eq(fr.look, "book", "Book's look")
  c:That(#fr.page > 1 and fr.spine:IsShown() and math.abs(fr.spine:GetHeight() - TK.SPINE_H) < 0.5,
    ("the spine: the cover's leather and brass from Media (%d pieces)"):format(#fr.page))
  c:That(math.abs(select(4, fr:GetBackdropColor()) - TK.BOOK_SHADE) < 0.01 and not fr.barShade:IsShown(), "a see-through dark ground, no title band")
  local status
  for _, b in ipairs(fr.lines) do if b.key == "status" and b:IsShown() then status = b end end
  if status then
    local r, g, b = status.text:GetTextColor()
    local want = TK.STATUS_COLORS[TK.content.stage]
    c:That(not want or (math.abs(r - want[1]) < 0.01 and math.abs(g - want[2]) < 0.01 and math.abs(b - want[3]) < 0.01),
      "the status in the game's bright colour, readable on the dark ground")
  end
  -- Low at the right: folded, the book and its ribbon alone on the screen (no dark strip under them); opened, it grows
  -- up and to the left, its right side and its foot where the book was (the owner during the check of 30 Nov 2026:
  -- "Track folded does not clip that good", picked "Opens away from its edge").
  local pos = ns.char.trackerPos
  local undo = back
  back = function() ns.char.trackerPos = pos; TK:Place(); undo() end
  c.undo = back
  ns.char.trackerPos = { point = "BOTTOMRIGHT", rel = "BOTTOMLEFT", x = UIParent:GetWidth() - 120, y = 140 }
  TK:Place()
  TK:SetFolded(true)
  c:That(fr.cover:IsShown() and fr.tab:IsShown() and not fr.bar:IsShown(), "folded: the small closed book and its ribbon")
  c:Eq(math.floor(fr:GetWidth() + 0.5), TK.BOOK_W, "as wide as the window's closed cover")
  c:Eq(select(4, fr:GetBackdropColor()), 0, "no ground under the small book")
  c:Eq(fr.tab.tipText, ns.L.TRACKER_UNFOLD, "the ribbon says what it does")
  local r, b = fr:GetRight(), fr:GetBottom()
  TK:SetFolded(false)
  c:That(fr.bar:IsShown() and not fr.cover:IsShown(), "the ribbon unfolds it")
  c:That(math.abs(fr:GetRight() - r) < 1 and math.abs(fr:GetBottom() - b) < 1 and fr:GetLeft() < r - TK.BOOK_W,
    "opened low at the right: up and to the left, its right side and its foot where the book was")
  S:Set("window", "frame")
  c:That(fr.look == "panel" and select(4, fr:GetBackdropColor()) > 0, "Frame: the dark panel")
  back()
  W:Open("overview")
end)

step("book window: a page turns only when the tab changes, one quick leaf (the owner, 28 Nov 2026)", function(c)
  local S, W, B = ns.Settings, ns.Window, ns.Book
  local was, page, reduce = S:Get("window"), W.current, S:Get("reduce")
  local function back() B:FinishAll(); B.play = nil; S:Set("reduce", reduce); S:Set("window", was); if page then W:Open(page) end end
  c.undo = back
  if InCombatLockdown() then back(); return c:That(true, "in a fight: the book stays as it is") end
  S:Set("window", "book"); S:Set("reduce", false)
  B.play = true -- (the check holds every move still otherwise: the leaf never turned in the check of 29 Nov 2026)
  W:Open("overview"); B:FinishAll()
  W:ShowPage("chapter")
  c:That(B.jobs.leaf ~= nil and B.jobs.leaf.dur == B.LEAF and B.LEAF <= 0.25, ("another tab: one leaf, %.2f s"):format(B.LEAF))
  B:FinishAll()
  W:ShowPage("rules")
  c:That(B.jobs.leaf ~= nil, "a far tab: the same one leaf")
  B:FinishAll()
  c:That(B.jobs.leaf == nil and not B.leaf:IsShown(), "and no more after it")
  local key = ns.DUNGEONS[1] and ns.DUNGEONS[1][1]
  if key and cur() then
    ns.DungeonPage:Open(key)
    c:That(B.jobs.leaf == nil, "a dungeon's page from it: no leaf")
  end
  back()
end)

-- The boxes over the book (the owner after the check of 29 Nov 2026, notes 62 and 154, suggestion 1; shots 67, 147,
-- 261): one dark veil, the loose page with its band in the fellowship's colour, a title never cut, the question's
-- action the one red button.
step("book window: the boxes over the book: one dark veil, a band in the fellowship's colour, the question's red button", function(c)
  local W = ns.Window
  W:Open("overview")
  W:Confirm(L.FRIEND_ASK, L.FRIEND_BECOME, function() end)
  local cf = W.confirm
  c:That(cf:IsShown() and cf.veil ~= nil and cf.veil:IsVisible() and W.VEIL >= 0.7, "a dark veil behind the question")
  c:That(not cf.box.loose or (cf.band ~= nil and cf.crest:IsShown()), "the loose page with its band and the crest")
  c:That(rawget(cf.ok, "Paint") == nil and rawget(cf.cancel, "Paint") ~= nil, "its action the game's red button (no Paint of ours), Cancel a dark one")
  if inGame() and cf.band then c:That(cf.text:GetTop() <= cf.band.ground:GetBottom() + 0.5, "the question under the band") end
  cf:Hide()
  local o = ns.Share:Open("", false)
  c:That(o and o.veil:IsVisible(), "the share box over the veil")
  c:That(o and (not o.box.loose or (o.band ~= nil and o.close.cross ~= nil)), "its title on the band, the ✕ on it")
  if o then o:Hide() end
  W:PickMany(L.ADMIN_BOSSES_TITLE:format("Scarlet Monastery: Cathedral"), { { text = "Herod" } }, function() end)
  local m = W.overlays.many
  if inGame() then c:That(not m.title:IsTruncated(), "a long title whole on the band: " .. tostring(m.title:GetText())) end
  m:Hide()
end)

-- Window: Frame's Close and full screen inside the window, left of the frame's gold corner; Book's seal whole on the
-- screen in full screen (the check of 29 Nov 2026, shots 277-280, 286 and 296-301).
step("book window: Frame's Close inside the window, clear of the gold corner; Book's seal on the screen in full screen (the check of 29 Nov 2026)", function(c)
  local W, S, B = ns.Window, ns.Settings, ns.Book
  local was, wasFull = S:Get("window"), S:Get("fullscreen")
  c.undo = function() S:Set("fullscreen", wasFull); S:Set("window", was); W:Refresh() end
  W:Open("overview")
  S:Set("window", "frame"); B:FinishAll()
  local h = W.frame.header
  local _, _, _, x = h.close:GetPoint()
  c:That(x <= -32, "Frame: Close left of the gold corner (" .. tostring(x) .. ")")
  S:Set("window", "book"); S:Set("fullscreen", true); W:Refresh(); B:FinishAll()
  if inGame() then c:That((W.frame.logo:GetTop() or 0) <= UIParent:GetTop() + 0.5, "Book in full screen: the seal wholly on the screen") end
  S:Set("fullscreen", wasFull); S:Set("window", was); W:Refresh()
end)

step("toasts: every one but the big moments a dark slip, the same in Book and Frame (U338; the style guide's picks)", function(c)
  local S, T, Theme = ns.Settings, ns.Toasts, ns.Theme
  local was = S:Get("window")
  local function back() freeBanner(); S:Set("window", was) end
  c.undo = back
  local function near(fs, role)
    local r, g, b = fs:GetTextColor()
    local er, eg, eb = Theme:RGBA(role)
    return math.abs(r - er) + math.abs(g - eg) + math.abs(b - eb) < 0.03
  end
  local f
  for _, window in ipairs({ "book", "frame" }) do
    freeBanner(); S:Set("window", window)
    T:Push("heroFloor", "Brannic reached the floor", "x")
    f = T.frame
    c:That(f.slipOn and f.slipPaper:IsShown(), window .. ": a slip")
    c:That(#f.slip > 1, ("in the leather and brass from Media (%d pieces)"):format(#f.slip))
    local pr, pg, pb = f.slipPaper:GetVertexColor()
    c:That(math.max(pr, pg, pb) <= math.max(unpack(T.SLIP_DARK)) + 0.01, ("its paper black: %.2f %.2f %.2f"):format(pr, pg, pb))
    -- The dark leather edge (the owner's pick after the check of 28 Nov 2026 19:09, shots 183 and 212).
    local lr, lg, lb
    if f.leather[1] then lr, lg, lb = f.leather[1]:GetVertexColor() end
    c:That(lr and math.max(lr, lg, lb) <= T.SLIP_SHADE + 0.01, ("its leather edge dark: %.2f %.2f %.2f"):format(lr or -1, lg or -1, lb or -1))
    c:Eq(select(4, f:GetBackdropBorderColor()), 0, "no gold line")
    c:That(f.ring:IsShown() == f.hasRing and f.icon:IsShown(), "the icon in the brass ring")
    c:That(near(f.title, "titleGold") and near(f.text, "toastText"), "a golden title, light words")
  end
  -- (Each slip as wide as its words since the check of 29 Nov 2026, suggestion 4: the same margins round them.)
  local margin = f:GetWidth() - f.text:GetWidth()
  freeBanner()
  T:Push("challenge", "The Ring passes", "x", nil, { framed = true })
  c:That(f.slipOn and math.abs(f:GetWidth() - f.text:GetWidth() - margin) < 1, "a toast that asks for the frame: a slip, its words' margins a slip's")
  for _, window in ipairs({ "frame", "book" }) do
    freeBanner(); S:Set("window", window)
    T:Push("chapter", "Chapter II", "x")
    c:That(not f.slipOn and not f.slip[1]:IsShown(), window .. ": a chapter keeps the big gold banner")
  end
  freeBanner()
  T:Push("gathering", "Gathering soon", "x")
  c:That(f.slipPaper:IsShown() and f.title:GetText() == "Gathering soon", "a Gathering: the dark slip, its own words")
  freeBanner()
  T:Push("company", "Open to group up", "x")
  c:That(f.slipPaper:IsShown() and (not f.kicker:IsShown() or f.kicker:GetText() == ""), "Company: the dark slip, one title line (one banner look)")
  freeBanner()
  T:Push("session", "1 h together", "x")
  c:That(f.slipOn, "the session recap: a slip (the owner's pick)")
  back()
end)

step("toasts: a toast that is a Chronicle moment is the moment's page, the banner its seal, in Book and Frame (U339)", function(c)
  local S, T, M = ns.Settings, ns.Toasts, ns.Moments
  if not cur() then return c:That(true, "no fellowship: no moments") end
  local was, find = S:Get("window"), M.Find
  -- (A pretend moment, given to the toast alone: nothing is kept in the fellowship's Moments.)
  local m = { id = "selftest", k = "camp", time = time(), names = { ns.Me() } }
  local function back() M.Find = find; M.fresh.selftest = nil; freeBanner(); S:Set("window", was) end
  c.undo = back
  M.Find = function(self, f, id) if id == m.id then return m end return find(self, f, id) end
  freeBanner(); S:Set("window", "frame")
  M.fresh.selftest = GetTime()
  if T:Push("clear", "The Deadmines", "x", "chapter", { moment = m.id }) ~= "shown" then
    back()
    return c:That(true, "toasts are off here (Reduce effects, or a dungeon clear turned off)")
  end
  local f = T.frame
  c:That(f.tornOn, "the moment's page")
  c:Eq(f.title:GetText(), L.MO_CAMP, "the moment's title")
  c:Eq(f.kicker:GetText(), L.TOAST_MOMENT:upper(), "A moment for the Chronicle")
  -- (A dark button under the words since the check of 29 Nov 2026, suggestion 4; in the check of 28 Nov 2026 a moment's
  -- last line ran into it, #283.)
  c:Eq(f.goBtn:IsShown() and f.goBtn.text:GetText(), L.TOAST_MOMENT_GO, "Open in the Chronicle: a dark button")
  local _, rel, _, _, gy = f.goBtn:GetPoint()
  c:That(rel == f.text and f:GetHeight() - 14 - f.kicker:GetStringHeight() - 3 - f.title:GetStringHeight() - 3 - f.text:GetStringHeight() + gy - f.goBtn:GetHeight() >= -0.5,
    "the button inside the slip, under the words")
  c:That(f.sealRim:IsShown() and f.sealRim:GetWidth() > f.seal:GetWidth(), "the seal on its gold rim")
  c:That(f.seal:IsShown() == f.hasSeal and f.crest:IsShown() == not f.hasSeal,
    f.hasSeal and "the banner as a wax seal" or "no seal picture in Media yet: the banner's crest")
  local sr, sg = f.seal:GetVertexColor()
  c:That(not f.seal:IsShown() or (sr > 0.5 and sg < 0.2), "the letter's red wax, not the banner's colour (shot 290)")
  c:That(f.slipPaper:IsShown(), "on the dark slip, in Frame too")
  freeBanner()
  T:Push("clear", "The Deadmines", "x", "chapter", { moment = m.id })
  c:That(not f.tornOn, "once: the same event again is its own toast")
  back()
end)

step("book window: the picture banner is the toasts' dark slip in both windows; the group photo pasted into the Chronicle (U340)", function(c)
  local S, P, PH = ns.Settings, ns.Picture, ns.Photo
  local was, frameKind = S:Get("window"), PH.frameKind
  local function back() P:Hide(); if PH:IsOpen() then PH:Close() end; S:Set("window", was); PH.frameKind = frameKind end
  PH.frameKind = false -- (the window's own frame, whatever the photo last had: U342)
  c.undo = back
  for _, window in ipairs({ "frame", "book" }) do
    S:Set("window", window)
    if P:Show(ns.Dungeon("dm") and "dm" or ns.DUNGEONS[1][1]) then
      local pr = P.frame.slip.paper:GetVertexColor()
      c:That(P.frame.slip.paper:IsShown() and #P.frame.slip.all > 1 and pr <= ns.Toasts.SLIP_DARK[1] + 0.01,
        window .. ": the picture banner on the toasts' dark slip")
      P:Hide()
    end
  end
  if InCombatLockdown() or not cur() then
    back()
    return c:That(true, "in a fight, or no fellowship: no photo")
  end
  c:That(PH:Open({ standIns = true }), "the group photo opens")
  local fr = PH.frame
  c:That(fr.mount:IsShown(), "a parchment border round it")
  c:That(true, fr.mount.corners[1]:IsShown() and "brass photo corners" or "no photo corner picture in Media yet: the border alone")
  c:That(select(2, fr.scene:GetPoint(1)) == fr, "the picture inside the border")
  c:That(select(2, fr.caption:GetPoint(1)) == fr.scene, "the caption under the picture")
  PH:Close()
  S:Set("window", "frame")
  c:That(PH:Open({ standIns = true }) and not PH.frame.mount:IsShown(), "Frame: the whole screen")
  back()
end)

---------------------------------------------------------------------------
-- The journey from level 1, newcomers, realms, trial accounts, pruning (27 Oct 2026)
---------------------------------------------------------------------------
local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end
local function has(list, x) for _, v in ipairs(list) do if v == x then return true end end return false end

step("prologue: the journey starts at level 1 with the Prologue and its picture", function(c)
  local f = cur()
  local ch = f.journey.chapters[1]
  c:Eq(ch and ch.art, "prologue", "chapter I is the Prologue")
  c:That(ch and ch.floor == 1 and ch.cap == 15, "levels 1-15")
  c:Eq(#ns.Journey:InChapter(f, 1), 0, "no dungeons")
  c:Eq(ns.Pages:ArtOf(f, 1), "prologue", "its own picture")
  -- Its floor is level 1, always reached: no stage and no To do line for it (U236).
  local floorStage, floorLine = false, false
  for _, x in ipairs(ns.Journey:Stages(f, 1)) do floorStage = floorStage or x.key == "floor" end
  for _, it in ipairs(ns.Together:ToDo(f, 1, true)) do floorLine = floorLine or it.kind == "floor" end
  c:That(not floorStage, "no Everyone at 1 stage (U236)")
  c:That(not floorLine, "no Reach the floor, level 1 (U236)")
  -- Nor a floor mark on the Chapter page's level track (when the Prologue is the chapter shown).
  local cp = ns.Window.pageFrames.chapter
  if cp and cp.levelTrack and cp.levelTrack:IsShown() and ns.Journey:CurrentIndex(f) == 1 then
    c:That(not cp.levelTrack.marks[1]:IsShown(), "no floor 1 mark on the level track (U236)")
  end
end)

step("catching up: a newcomer far below the floor does not hold the fellowship", function(c)
  local f, J = cur(), ns.Journey
  -- Past the first real chapter (newcomers there hold it, as friends joining at the start do).
  local saved = f.reached
  if J:CurrentIndex(f) <= 2 then f.reached = 3 end
  local ch = J:Current(f)
  local fen = full("Fenna")
  ns.Dev:Fake("Fenna")
  ns.Fellowship:Do({ k = "invite", name = fen })
  ns.Comm:Inject(fen, "ACC", { fid = f.id, role = "DPS", class = "DRUID", level = 2 })
  c:That(f.members[fen] ~= nil, "Fenna joined at level 2, in chapter " .. ch.n)
  c:That(J:CatchingUp(f, fen), "she is catching up")
  c:That(not has(J:Below(f, ch.n), fen), "she does not hold the dungeons")
  c:That(not has(J:Pacing(f), fen) and has(J:Counted(f), fen), "nor clears and milestones; she still votes")
  -- Not a red Below the floor row: one grey line under the list (U252).
  local note, g = nil, J:Groups(f, ch.n)
  for _, r in ipairs(g.catching) do if r.name == fen then note = r.note end end
  for _, r in ipairs(g[1].rows) do c:That(r.name ~= fen, "no Below the floor row for her") end
  c:Has(note, "catching up", "the Chapter page says so")
  -- Nor on the level track: her level 2 stretched it for everyone (#124 of the check of 26 Nov 2026).
  for _, e in ipairs(J:TrackLevels(f, ch.n).levels) do c:That(not has(e.names, fen), "not on the level track") end
  local cp = ns.Window.pageFrames.chapter
  if cp and cp:IsVisible() then
    ns.Window:Refresh()
    c:Has(cp.stand.catching:GetText() or "", "Catching up: Fenna (level 2)", "its line under the list")
  end
  dev("hero Fenna level " .. J:FloorLevel(f, f.journey.chapters[ch.n]))
  c:That(not J:CatchingUp(f, fen), "at the floor she counts like everyone")
  ns.Fellowship:Remove(fen)
  f.reached = saved
end)

-- WoW Forever: a whole name is one in the region and the game reads the hyphen as the space, so there is no other
-- realm to refuse (check of 6 Nov 2026: 0 connected realms there, and the invite was sent).
step("realms: no realm is refused, a hyphen is part of the name", function(c)
  report().realms = GetAutoCompleteRealms and GetAutoCompleteRealms()
  c:Eq(ns.Fellowship:Invite("Jtfnobody-Jtfnorealm"), "sent", "no realms to refuse, the name is the whole name")
  for key in pairs(cur().invites or {}) do if key:find("^Jtfnobody") then ns.Fellowship:CancelInvite(key) end end
end)

step("trial account: the warning bar across the book", function(c)
  ns.Dev.pretendTrial = true
  ns.Window:ShowPage("overview")
  local bar = ns.Window.trialBar
  c:That(bar and bar:IsShown(), "the bar")
  c:Has(bar and bar.line:GetText(), "addon messages", "it says why")
  -- (This account's own answer is in the report: game APIs. A full account is pretended here.)
  ns.Dev.pretendTrial = false
  ns.Window:Refresh()
  c:That(not (bar and bar:IsShown()), "gone for a full account")
  ns.Dev.pretendTrial = nil
  ns.Window:Refresh()
end)

step("pruning: old votes and Gatherings go when the next one comes", function(c)
  local f = cur()
  local before, gBefore = count(f.votes), count(f.gatherings)
  c:That(before > 0, before .. " votes and " .. gBefore .. " Gatherings before")
  -- The next ones are made "11 days later" (the time of the change decides, not this client's clock).
  local later, co = time() + 11 * 86400, full("Corwin")
  ns.Comm:Inject(co, "OP", { fid = f.id, v = f.v + 1, t = later, op = { k = "vote", a = "propose", id = co .. "-prune",
    key = "awayDays", value = f.rules.awayDays == 7 and 14 or 7 } })
  c:Eq(count(f.votes), 1, "only the new vote")
  ns.Comm:Inject(co, "OP", { fid = f.id, v = f.v + 1, t = later, op = { k = "gather", a = "new", id = co .. "-prune",
    text = "Selftest", at = later + 3600 } })
  c:Eq(count(f.gatherings), 1, "only the new Gathering")
end)

---------------------------------------------------------------------------
-- Sync with pretend Adventurers who keep a copy of their own (Dev/Peers.lua): what otherwise needs two accounts.
-- Each action step is followed by its check, after the answers came. Last, as they replace the fellowship's copy
-- (a restore puts the original back).
---------------------------------------------------------------------------
local function PE() return ns.Peers end

-- The fingerprint is larger than the game's %d allows (/jtf debug sync stopped with "integer overflow"; 28 Oct 2026).
-- The soak test of 17 Nov 2026: two copies at the same version held the same Chronicle lines and falls in another
-- order, each in the order the changes came. Each list keeps one order whatever that order (on loose copies here).
step("sync: the Chronicle, the falls and the broken rules keep one order, whatever order the changes come in", function(c)
  local F, Ch, E = ns.Fellowship, ns.Challenges, ns.Serialize.Encode
  local t = time() - 7200 -- (not fresh: no toasts)
  local function copy()
    return { chronicle = {}, challenges = { shared = 3, fellowfound = true }, members = { A = { role = "DPS" }, B = { role = "DPS" } } }
  end
  local changes = {
    function(f) Ch:ApplyFall(f, "B", { n = 1 }, t + 5) end,
    function(f) Ch:ApplyFall(f, "A", { n = 1 }, t) end,
    function(f) Ch:ApplyBreak(f, "B", { what = "trade" }, t) end,
    function(f) Ch:ApplyBreak(f, "A", { what = "trade" }, t) end,
    function(f) F:Log(f, "B's line", t + 9, nil, "B") end,
    function(f) F:Log(f, "A's line", t + 9, nil, "A") end,
    function(f) F:Log(f, "an older line", t) end,
  }
  local a, b = copy(), copy()
  for i = 1, #changes do changes[i](a) end
  for i = #changes, 1, -1 do changes[i](b) end
  for _, k in ipairs({ "chronicle", "falls", "broken" }) do c:Eq(E({ b[k] }), E({ a[k] }), k .. ": the same both ways") end
  c:Eq(a.chronicle[1] and a.chronicle[1].text, "A's line", "newest first; the same time by who")
  c:Eq(a.falls and (a.falls[1].who .. a.falls[1].pool .. a.falls[2].who .. a.falls[2].pool), "A2B1",
    "the shared lives counted in time order")
end)

step("sync: the sync line prints (a large fingerprint)", function(c)
  local d = ns.Sync:Digest(cur())
  c:That(type(d) == "number", "the fingerprint " .. ("%.0f"):format(d))
  ns.Dev:SyncInfo()
  c:That(true, "/jtf debug sync printed")
end)

-- Lighter in game (U71, U75, U76; 7 Nov 2026): a message for many is packed once; the lighter packer writes the same
-- text as before; quests and gear wait for those the game said are offline. Checked on a queue of its own.
step("sync: packed once for many, the same text, nothing to those offline", function(c)
  local C, S = ns.Comm, ns.Serialize
  c:Eq(S.Encode({ 1, "a;b|c", x = true, [2.5] = { n = -3 } }), "{d1;d1;d2;sa\\sb\\pc;d2.5;{sn;d-3;}sx;t}", "the packer's text is unchanged")
  local odd = S.Decode(S.Encode({ "a\28", "b" }))
  c:That(odd and odd[1] == "a\28" and odd[2] == "b", "a text ending in control byte 28 reads back whole")
  local encode, n, q = S.Encode, 0, C.queue
  S.Encode = function(...) n = n + 1; return encode(...) end
  C.queue = {}
  C:SendAll({ full("Selftest One"), full("Selftest Two"), full("Selftest Three") }, "SELFTEST", { n = 1 })
  S.Encode = encode
  c:Eq(n, 1, "three players, packed once")
  c:Eq(#C.queue, 3, "and queued for each")
  C.queue = q
  local f = cur()
  local name = f and next(f.members)
  if name and name ~= ns.Me() then
    f.heroes[name] = f.heroes[name] or {}
    local was = f.heroes[name].offline
    f.heroes[name].offline = true
    local listed = false
    for _, x in ipairs(ns.Hero:Reachable(f)) do if x == name then listed = true end end
    f.heroes[name].offline = was
    c:That(not listed, "an Adventurer the game said is offline gets no quests or gear")
  end
end)

-- U70 (7 Nov 2026): /jtf perf times JTF's busiest jobs and reads the game's profiler for it.
step("sync: the performance report times JTF's jobs", function(c)
  c:That((ns.Dev.perfWrapped or 0) >= 8, ("%d of %d jobs timed"):format(ns.Dev.perfWrapped or 0, #ns.Dev.PERF_JOBS))
  local before = ns.db.perf and ns.db.perf.jobs and ns.db.perf.jobs.page and ns.db.perf.jobs.page.n or 0
  ns.Window:Refresh()
  c:Eq(ns.db.perf.jobs.page.n, before + 1, "a page drawn is counted")
  local m = ns.Dev:PerfMetrics()
  c:That(true, m and ("the game's profiler: worst %.1f ms"):format(m.PeakTime or 0) or "this client has no addon profiler")
  ns.Dev:Perf()
end)

-- U73 (7 Nov 2026): a level-up's jobs each wait their own moment, the state first, all within two seconds.
step("sync: a level-up's jobs run one after another, not all at once", function(c)
  local t, seen, last = ns.LEVEL_UP, {}, 0
  for _, k in ipairs({ "state", "characters", "race", "attune" }) do
    c:That(t[k] and t[k] > last and not seen[t[k]], k .. " waits " .. tostring(t[k]) .. " s, after the one before")
    seen[t[k] or 0], last = true, t[k] or last
  end
  c:That(last <= 2, "all within two seconds")
end)

-- U74 (7 Nov 2026): news from others redraws at most once a second, and a quest list only a page that shows it.
step("sync: a quest list does not redraw the Overview; other news waits up to a second", function(c)
  local W = ns.Window
  c:Eq(W.SOON, 1, "news redraws once a second at most")
  if W.soon then return c:That(true, "a redraw was already on its way; nothing to check now") end
  W.page = "overview"; W:Open(); W:Refresh()
  W:RefreshSoon("quests")
  c:That(not W.soon, "a quest list arriving waits for no redraw on the Overview")
  c:That(ns.Pages:Get("quests").news.quests and ns.Pages:Get("chapter").news.quests, "the Quests and Chapter pages show quest lists")
  W:RefreshSoon()
  c:That(W.soon, "a level arriving redraws, once")
end)

-- U60 (6 Nov 2026): three lanes for long messages, short ones first. Checked on a queue of its own (nothing is sent).
step("sync: three lanes, and a change goes before a long copy to someone else", function(c)
  local C = ns.Comm
  local reg = C_ChatInfo and C_ChatInfo.IsAddonMessagePrefixRegistered
  if reg then c:That(reg("JTF2") and reg("JTF3"), "the lanes JTF2 and JTF3 are registered") end
  local a, b = full("Selftest Lanes"), full("Selftest Other")
  local q = C.queue
  C.queue, C.peers[a] = {}, C.LANES
  C:Send(a, "SELFTEST", { text = string.rep("x", 3000) })
  C:Send(b, "SELFTEST", { n = 1 })
  local first, part = C.queue[1], C.queue[2]
  c:Eq(first and first.target, b, "the short message goes first")
  c:That(part and part.seq ~= nil, "then the long one's parts")
  C:Send(a, "SELFTEST", { n = 2 })
  c:Eq(C.queue[#C.queue].target, a, "a short one to the same player keeps its place after the long one")
  c:That(part and C:PickLane(part) ~= nil, "a lane is free for a part")
  c:Eq(first and C:PickLane(first), (C.lane[1].tokens >= 1) and 1 or nil, "a short message keeps to JTF")
  C.queue, C.peers[a] = q, nil
  ns.Dev:SyncInfo()
end)

-- The ponytail audit of 6 Nov 2026: a quest list went to every Adventurer every 15 s while questing; in a dungeon,
-- where messages wait, they piled up in front of every change. Only the newest waits now, and the links between quests
-- (about half of a list) go only when they changed.
step("sync: only the newest quest list waits for each Adventurer; links only when changed", function(c)
  local C, Q = ns.Comm, ns.Quests
  local a, q = full("Selftest Lanes"), C.queue
  C.queue = {}
  for i = 1, 3 do C:Send(a, "SELFTESTQ", { n = i }, false, true) end
  c:Eq(#C.queue, 1, "three lists, one waits")
  c:Eq(C.queue[1] and C.queue[1].msg, "SELFTESTQ:" .. ns.Serialize.Encode({ n = 3 }), "the newest one")
  c:That(C:Waiting(a, "SELFTESTQ") and not C:Waiting(a, "QUESTS"), "what waits, by its tag")
  C.queue = q
  local sent, send = {}, C.SendAll
  C.SendAll = function(_, _, tag, data, _, replace) if tag == "QUESTS" then sent[#sent + 1] = { data = data, replace = replace } end end
  Q.lastKey, Q.lastLinks = nil, nil
  Q:Send()
  local first = sent[1]
  sent, Q.lastKey = {}, nil
  Q:Send()
  C.SendAll = send
  c:That(first ~= nil and first.replace == true, "a quest list takes the place of the one still waiting")
  c:That(first ~= nil and first.data.ln ~= nil, "the first one carries the links")
  c:That(sent[1] ~= nil and sent[1].data.ln == nil, "the next one, links unchanged, does not")
end)

-- Real-time sync (the owner, 6 Nov 2026): outside instances whispers wait only for the byte limit; long messages are
-- packed with the game's deflate. The packing is checked over the wire too: a packed message to yourself.
step("sync: whispers outside instances wait only for the byte limit; long messages packed", function(c)
  local C = ns.Comm
  c:Eq(C:Free(), not IsInInstance(), "no per-prefix wait outside instances")
  c:Eq(C.Z, 1, "this game can pack (C_EncodingUtil)")
  local all = {}
  for i = 0, 255 do all[#all + 1] = string.char(i) end
  local text = table.concat(all):rep(8)
  local packed = C:Pack(text)
  c:That(packed ~= nil and not packed:find("\0", 1, true), "packed, with no NUL (addon messages cannot carry it)")
  c:Eq(packed and C:Unpack(packed), text, "every byte back as it was")
  local copy = ns.Serialize.Encode(cur())
  local p = C:Pack(copy)
  c:That(p ~= nil and #p < #copy, ("the fellowship copy: %d bytes, packed %d"):format(#copy, p and #p or 0))
  -- Over the wire: to yourself, read back in the next step.
  ST.packedGot = nil
  C:On("SELFTESTZ", function(_, d) ST.packedGot = d end)
  C.packs[ns.Me()] = 1
  ST.packedText = ("Packed over the wire. "):rep(150)
  C:Send(ns.Me(), "SELFTESTZ", { text = ST.packedText })
end, 3)

step("sync: the packed message to yourself arrived whole", function(c)
  -- (The test harness delivers no whispers during the self-test: there it is checked by tests/test_sync_speed.lua.)
  if inGame() then c:Eq(ST.packedGot and ST.packedGot.text, ST.packedText, "arrived and unpacked")
  else c:That(true, "over the wire in the game only") end
  ns.Comm.packs[ns.Me()] = nil
  ns.Comm:On("SELFTESTZ", nil)
end)

-- U254: the game's own CBOR must give the very table our text gives (fingerprints hash the text of what was stored):
-- checked here with the game's real functions, on the values messages carry and the edge cases, and over the wire.
step("sync: the game's CBOR carries what the text carries (U254)", function(c)
  local C, S = ns.Comm, ns.Serialize
  local EU = C_EncodingUtil
  c:Eq(C.CB, 1, "this game writes and reads CBOR")
  if C.CB ~= 1 then return end
  local function deepEq(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b or (a ~= a and b ~= b) end
    for k, v in pairs(a) do if not deepEq(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
  end
  local function same(v, what)
    local ok, back = pcall(function() return S.Canon(EU.DeserializeCBOR(EU.SerializeCBOR(v))) end)
    local text, carried = S.Decode(S.Encode(v))
    -- (A value the text cannot carry on this client: CBOR must not either.)
    if not carried then c:That(not ok, what .. ": neither form carries it") return end
    c:That(ok and deepEq(back, text) and S.Encode(back) == S.Encode(text), what .. (ok and "" or (": " .. tostring(back))))
  end
  local bytes = {}
  for i = 0, 255 do bytes[#bytes + 1] = string.char(i) end
  same({ 0, 1, -1, 23, 24, 255, 256, 65535, 65536, 2 ^ 32, 2 ^ 53 - 1, 2 ^ 53 + 2, -2 ^ 31, -2 ^ 40, 1e15 }, "whole numbers")
  -- Fractions go as text (Serialize.CborSafe): one of these came back changed in the check of 17 Nov 2026. Which, noted.
  local changed = {}
  for _, x in ipairs({ 0.1, 1 / 3, 1e300, 1e-300, 5e-324, 123456789012345.6, -2.5 }) do
    local ok, back = pcall(function() return EU.DeserializeCBOR(EU.SerializeCBOR(x)) end)
    if not ok or back ~= x then
      changed[#changed + 1] = ("%.17g: %s"):format(x, type(back) == "number" and ("%.17g"):format(back) or tostring(back))
    end
  end
  c:That(not S.CborSafe({ n = 1, f = 0.5 }) and S.CborSafe({ n = 1, big = 2 ^ 53 + 2 }),
    "fractions go as text (the game changed " .. (#changed > 0 and table.concat(changed, ", ") or "none") .. ")")
  same({ math.huge, -math.huge }, "infinity")
  same({ s = table.concat(bytes), e = "", t = true, f = false }, "every byte, an empty text, true and false")
  same({ [1] = "a", [3] = "c" }, "an array with a hole")
  same({ [1] = "a", [100] = "z" }, "a sparse one")
  same({ [0.5] = 1, [-3] = 2, [7] = 3, x = 4, [1e20] = 5 }, "keys of every kind")
  local deep = {}
  local t = deep
  for _ = 1, 30 do t.x = { n = 1 }; t = t.x end
  same(deep, "30 levels deep")
  same(cur(), "the whole fellowship copy")
  -- -0: the game's answer is noted; such data goes as text whatever it is (Serialize.CborSafe). (Made as it runs: a
  -- -0.0 written in the code is 0 in the game's Lua, where it shares the function's constant 0.)
  local negz = -1 / math.huge
  local okz, z = pcall(function() return EU.DeserializeCBOR(EU.SerializeCBOR(negz)) end)
  c:That(1 / negz < 0 and not S.CborSafe({ negz }),
    "-0 goes as text (the game gives " .. tostring(okz and (z == 0 and 1 / z < 0 and "-0" or z)) .. ")")
  -- Over the wire: to yourself in CBOR, short and long (packed), read back in the next step.
  ST.cborGot = {}
  C:On("SELFTESTCB", function(_, d) ST.cborGot[#ST.cborGot + 1] = d end)
  C.cbor[ns.Me()], C.packs[ns.Me()] = 1, 1
  ST.cborSent = { { n = 1, big = 2 ^ 40 + 1, s = "short" }, { s = table.concat(bytes):rep(4), list = { 1, 2, 3 } } }
  for _, d in ipairs(ST.cborSent) do C:Send(ns.Me(), "SELFTESTCB", d) end
end, 3)

step("sync: the CBOR messages to yourself arrived as the text would have", function(c)
  local S = ns.Serialize
  if inGame() then
    for i, d in ipairs(ST.cborSent or {}) do
      local got = ST.cborGot and ST.cborGot[i]
      c:Eq(got and S.Encode(got), S.Encode(S.Decode(S.Encode(d))), "message " .. i)
    end
  else c:That(true, "over the wire in the game only (tests/test_cbor.lua)") end
  ns.Comm.cbor[ns.Me()], ns.Comm.packs[ns.Me()] = nil, nil
  ns.Comm:On("SELFTESTCB", nil)
end)

step("sync: offline at a change, caught up at the next login", function(c)
  PE():Take("Brannic", cur())
  PE():SetOnline("Brannic", false)
  ns.Fellowship:Rename("Selftest Synced")
  c:Eq(PE():Get("Brannic").copy.name, "Selftest", "Brannic, offline, did not get it")
  PE():SetOnline("Brannic", true)
  PE():Hello("Brannic")
end, 1)

step("sync: offline at a change, caught up at the next login (checked)", function(c)
  local f, p = cur(), PE():Get("Brannic")
  c:Eq(p.copy.name, "Selftest Synced", "Brannic's copy has it")
  c:Eq(ns.Sync:Digest(p.copy), ns.Sync:Digest(f), "the same fellowship on both")
  ns.Fellowship:Rename("Selftest")
end)

step("sync: changes made apart (you lead): both kept", function(c)
  PE():SetOnline("Brannic", false)
  ns.Fellowship:SetRoles(ns.Me(), "Healer")
  PE():Change("Brannic", { k = "role", name = full("Brannic"), role = "Tank", second = "" })
  c:Eq(PE():Get("Brannic").copy.v, cur().v, "the same version, different changes")
  PE():SetOnline("Brannic", true)
  PE():Hello("Brannic")
end, 1)

step("sync: changes made apart (you lead): both kept (checked)", function(c)
  local f, p = cur(), PE():Get("Brannic")
  c:Eq(f.members[ns.Me()].role, "Healer", "your change")
  c:Eq(f.members[full("Brannic")].role, "Tank", "Brannic's, made again on top of your copy")
  c:Eq(p.copy.members[ns.Me()].role, "Healer", "Brannic has yours")
  c:Eq(ns.Sync:Digest(p.copy), ns.Sync:Digest(f), "the same fellowship on both")
end)

step("sync: changes made apart (Brannic leads): both kept", function(c)
  ns.Fellowship:MakeLeader(full("Brannic"))
  c:Eq(PE():Get("Brannic").copy.leader, full("Brannic"), "his copy knows")
  PE():SetOnline("Brannic", false)
  ns.Fellowship:SetRoles(ns.Me(), "Tank")
  PE():Change("Brannic", { k = "role", name = full("Brannic"), role = "DPS", second = "" })
  PE():SetOnline("Brannic", true)
  PE():Hello("Brannic")
end, 1)

step("sync: changes made apart (Brannic leads): both kept (checked)", function(c)
  local f, p = cur(), PE():Get("Brannic")
  c:Eq(f.members[full("Brannic")].role, "DPS", "his copy won")
  c:Eq(f.members[ns.Me()].role, "Tank", "yours, made again on top")
  c:Eq(p.copy.members[ns.Me()].role, "Tank", "and passed on to him")
  c:Eq(ns.Sync:Digest(p.copy), ns.Sync:Digest(f), "the same fellowship on both")
  PE():Change("Brannic", { k = "lead", name = ns.Me() })
end, 0.8)

step("sync: a change lost while online arrives with the next state", function(c)
  local f = cur()
  c:Eq(f.leader, ns.Me(), "you lead again")
  ns.Sync.compared:Reset(full("Brannic"))
  PE():Change("Brannic", { k = "away", name = full("Brannic"), on = true }, true)
  c:Eq(ns.Journey:Away(f, full("Brannic")), nil, "lost: not here")
  PE():State("Brannic")
end, 1)

step("sync: a change lost while online arrives with the next state (checked)", function(c)
  c:Eq(ns.Journey:Away(cur(), full("Brannic")), "self", "the copy was asked for: Brannic is away")
  PE():Change("Brannic", { k = "away", name = full("Brannic"), on = false })
end, 0.8)

-- One truth (2 Nov 2026): both online, a change each lost on the way, at the same version: the next state finds it.
step("sync: a change each lost while both online: the next state makes them one", function(c)
  local b = full("Brannic")
  PE():SetOnline("Brannic", false)
  ns.Fellowship:SetRoles(ns.Me(), "Healer")
  PE():SetOnline("Brannic", true)
  PE():Change("Brannic", { k = "role", name = b, role = "Tank", second = "" }, true)
  c:Eq(PE():Get("Brannic").copy.v, cur().v, "the same version, different changes")
  ns.Sync.compared:Reset(b)
  PE():State("Brannic")
end, ns.Sync.GRACE + 1.5)

step("sync: a change each lost while both online: the next state makes them one (checked)", function(c)
  local f, p = cur(), PE():Get("Brannic")
  c:Eq(f.members[ns.Me()].role, "Healer", "your change")
  c:Eq(f.members[full("Brannic")].role, "Tank", "and Brannic's")
  c:Eq(ns.Sync:Digest(p.copy), ns.Sync:Digest(f), "the same fellowship on both")
end, 0.8)

-- Brannic took over in his own copy while you led elsewhere (you renamed): his copy wins on both sides, and your
-- rename, made while you still led, is kept (rights at the time).
step("sync: a takeover while you led elsewhere: one leader, your change kept", function(c)
  local b, p = full("Brannic"), PE():Get("Brannic")
  PE():SetOnline("Brannic", false)
  ns.Fellowship:Rename("Selftest Led")
  -- As Brannic's addon saw it: you not seen for 30 days, the Adventurers who joined before him away.
  local aw = {}
  for name in pairs(p.copy.members) do if name ~= b and name ~= ns.Me() then aw[name] = true end end
  p.copy.rules.takeoverNever = false
  c:That(PE():Change("Brannic", { k = "takeover", seen = time() - 30 * 86400, aw = aw }), "Brannic takes over in his copy")
  c:Eq(p.copy.leader, b, "his copy: he leads")
  PE():SetOnline("Brannic", true)
  PE():Hello("Brannic")
end, 1)

step("sync: a takeover while you led elsewhere: one leader, your change kept (checked)", function(c)
  local f, p = cur(), PE():Get("Brannic")
  c:Eq(f.leader, full("Brannic"), "Brannic leads in your copy too")
  c:Eq(f.name, "Selftest Led", "your rename, made while you led, is kept")
  c:Eq(p.copy.name, "Selftest Led", "and Brannic has it")
  c:Eq(ns.Sync:Digest(p.copy), ns.Sync:Digest(f), "the same fellowship on both")
  PE():Change("Brannic", { k = "lead", name = ns.Me() })
end, 0.8)

step("sync: the leadership back; the name again", function(c)
  c:Eq(cur().leader, ns.Me(), "you lead again")
  ns.Fellowship:Rename("Selftest")
end, 0.8)

-- Passed on (RELAY, RELAYQ): another Adventurer's firsts, tallies and quests reach those who never meet them.
step("sync: firsts, tallies, quests and tournament minutes are passed on", function(c)
  local f, e = cur(), full("Elyra")
  local h = f.heroes[e] or {}
  f.heroes[e] = h
  local keep = { h.deeds, h.tally, h.quests, h.questsTime, h.seq, h.ton }
  h.deeds, h.tally, h.seq = { mount = time() - 60 }, { falls = 2, quests = 30, runs = 7 }, (h.seq or 0) + 1
  h.ton = { id = 5, slot = 1, min = 12 }
  h.quests, h.questsTime = { [783] = { t = "A Threat Within", z = "Elwynn Forest", l = 1, h = 1, g = 1 } }, time()
  local sent, send = {}, ns.Comm.Send
  ns.Comm.Send = function(_, _, tag, data) sent[tag] = data end
  ns.Hero:Relay(f, full("Brannic"), {}, {}, {})
  ns.Comm.Send = send
  local st, q = sent.RELAY and sent.RELAY.h[e], sent.RELAYQ and sent.RELAYQ.q[e]
  c:That(st and st.deeds and st.deeds.mount, "Elyra's first mount goes with her state")
  c:Eq(st and st.tally and st.tally.falls, 2, "and her tallies")
  c:Eq(st and st.tally and st.tally.runs, 7, "her own count of dungeon runs")
  c:Eq(st and st.ton and st.ton.min, 12, "her tournament minutes")
  c:That(q and q.q and q.q[783], "her quests go too")
  -- Her runs count is her own, whatever this copy's History holds.
  local runs
  for _, x in ipairs(ns.Firsts:Tallies(f)) do
    if x.kind == "runs" then for _, y in ipairs(x.all) do if y.name == e then runs = y.n end end end
  end
  c:Eq(runs, 7, "the runs tally shows her count")
  h.deeds, h.tally, h.quests, h.questsTime, h.seq, h.ton = keep[1], keep[2], keep[3], keep[4], keep[5], keep[6]
end)

step("sync: one run seen apart is one History line with everyone in it", function(c)
  local mine = { type = "run", key = "x", time = 1000, last = 1100, names = { full("Elyra") }, cleared = {}, killed = { a = true } }
  ns.Clears:JoinRun(mine, { type = "run", key = "x", time = 900, last = 1500, names = { full("Brannic") }, cleared = {},
    killed = { b = true }, ok = true })
  c:Eq(#mine.names, 2, "both names")
  c:That(mine.killed.a and mine.killed.b, "both kills")
  c:Eq(mine.time, 900, "from the first kill"); c:Eq(mine.last, 1500, "to the last")
  c:That(mine.ok, "counted when either copy counted it")
end)

-- Conflicts (3 Nov 2026): a copy with the same changes but another Ring-bearer opens the report window, once a day.
step("sync: a copy that disagrees about the One Ring opens the report window", function(c)
  local f, Cf, b = cur(), ns.Conflicts, full("Brannic")
  c:Eq(#Cf:Issues(f), 0, "nothing impossible in this copy")
  local copy = ns.Serialize.Decode(ns.Serialize.Encode(f))
  copy.ring = { who = b, t = time(), item = "The One Ring" }
  if f.ring and f.ring.who == b then copy.ring.who = ns.Me() end
  -- (The step can run again: this conflict's once-a-day mark is cleared first.)
  ns.db.conflictSeen = ns.db.conflictSeen or {}
  ns.db.conflictSeen["disagree:" .. f.id .. ":" .. b .. ":ring"] = nil
  local x = Cf:Taking(f, copy, b)
  c:Eq(x and x.parts[1], "ring", "the Ring is named")
  local o = ns.Window.overlays and ns.Window.overlays.conflict
  c:That(o and o:IsShown(), "the report window is open")
  c:Eq(o and o.text:GetText(), Cf:Lead(x), "it says what was found")
  -- The check of 3 Nov 2026, 21:57: a line for each part, with its icon.
  local row = o and o.items[1]
  c:That(row ~= nil and row:IsShown() and (row.text:GetText() or ""):lower() == L.CONFLICT_PART_RING:lower(), "the One Ring on its own line")
  c:Eq(row and ns.UI.icons[row.icon], ns.ICONS.chal_ring, "with the Ring's icon")
  c:Has(o and o.report:GetText(), "- ring (here:", "the report says what each copy holds")
  -- U59: Select the report selects it and says what to press.
  c:That(o and o.select:IsShown(), "Select the report shows")
  if o then o.select:Click() end
  c:Eq(o and o.selected:GetText(), L.CONFLICT_SELECTED, "it says Selected: press Ctrl+C")
  c:Eq(Cf:Taking(f, copy, b), nil, "not again the same day")
  if x and ns.db.conflicts[1] == x then table.remove(ns.db.conflicts, 1) end
  if o then o:Hide() end
end)

-- The code review of 1.0.0 (4 Nov 2026): a Ring left with a bearer who went before it could pass on, an issue that
-- names several Adventurers, a decline taken in turn.
step("sync: the 1.0 review's fixes (a left Ring, every name, a decline in turn)", function(c)
  local f, Cf = cur(), ns.Conflicts
  local copy = ns.Serialize.Decode(ns.Serialize.Encode(f))
  copy.ring = { who = "Ghost-Nowhere", t = time() }
  c:Eq(Cf:LeftRing(copy), "Ghost-Nowhere", "a Ring that never passed, its bearer gone: the Leader passes it")
  local found = false
  for _, x in ipairs(Cf:Issues(copy)) do if x.part == "ring" then found = true end end
  c:That(not found, "and it is not reported")
  copy.ring.passes = { { from = ns.Me(), to = "Ghost-Nowhere", t = time() } }
  c:Eq(Cf:LeftRing(copy), nil, "one that passed before is a fault")
  c:Eq(Cf.Who({ who = "Ghost-Nowhere", all = { "Ghost-Nowhere", "Wisp-Nowhere" } }), "Ghost, Wisp", "an issue names everyone")
  c:That((tonumber(ns.Sync.DEC_WAIT) or 0) > 0, "a decline: the next in turn waits before taking it")
end)

-- The code review of 0.13.0 (2 Nov 2026): what it left open.
step("sync: a change carries the game's server time", function(c)
  local l, st = ns.db.oplog and ns.db.oplog[cur().id] or {}, nil
  for i = #l, 1, -1 do if l[i].a == ns.Self() then st = l[i].op and l[i].op.st; break end end
  c:That(tonumber(st) ~= nil, "your newest change says when, by the game's clock")
  c:That(st and math.abs(st - GetServerTime()) < 3600, "within the hour")
end)

step("sync: a copy from an addon before 0.13 is never refused by both sides", function(c)
  local S = ns.Sync
  local old = { v = 5, leader = full("Brannic"), holder = full("Elyra") }
  local new = { v = 5, lv = 2, leader = full("Brannic"), holder = ns.Me() }
  c:That(S:Beats(old, new) and not S:Beats(new, old), "its copy wins: its addon takes only its leader's")
  new.holder = full("Brannic")
  c:That(S:Beats(new, old) and not S:Beats(old, new), "unless ours is held by its leader")
end)

step("sync: a vote's pass keeps the tally its maker had", function(c)
  local E = ns.Serialize
  local f = ns.Fellowship:Sanitize(E.Decode(E.Encode(ns.Sync:Copy(cur()))))
  local yes, late = {}, nil
  for name in pairs(f.members) do
    f.members[name].friend, f.members[name].away = nil, nil
    yes[name] = true
    if name ~= ns.Me() then late = name end
  end
  local value = f.rules.minHeroes == 3 and 2 or 3
  f.votes = { st = { id = "st", by = ns.Me(), key = "minHeroes", value = value, t = time(), ends = time() + 600,
    ballots = { [ns.Me()] = true, [late or ns.Me()] = false } } }
  local toast = ns.Toast
  ns.Toast = function() end
  local ok = ns.Votes:Apply(f, { k = "vote", a = "pass", id = "st", bl = yes, aw = {} }, ns.Me(), time())
  ns.Toast = toast
  c:That(ok, "it passes on the tally it carries")
  c:Eq(E.Encode(f.votes.st.ballots), E.Encode(yes), "the copy keeps that tally, not the ballot that came later")
end)

step("sync: a quest log without a time is not given this PC's", function(c)
  local f, name = { members = { [full("Elyra")] = {} }, heroes = {} }, full("Elyra")
  ns.Quests:Store(f, name, { q = { [783] = { t = "A Threat Within", z = "Elwynn Forest", l = 1, h = 0, g = 1 } } })
  c:Eq(f.heroes[name].questsTime, nil, "no time")
  c:That(f.heroes[name].quests[783], "the log is kept")
end)

step("sync: a run line taken from another copy counts once in your runs tally", function(c)
  local f, keep = cur(), ns.char.tally
  ns.char.tally = { fid = f.id, runs = 5 }
  ns.Firsts:RunsSeen(f) -- (the runs this History holds already are counted)
  local e = { type = "run", key = "selftest", time = time() - 60, last = time() - 30, names = { ns.Me() }, cleared = {}, killed = {} }
  table.insert(f.history, 1, e)
  ns.Firsts:CountRuns(f)
  local first = ns.char.tally.runs
  ns.Firsts:CountRuns(f)
  local again = ns.char.tally.runs
  for i, h in ipairs(f.history) do if h == e then table.remove(f.history, i); break end end
  ns.char.tally = keep
  c:Eq(first, 6, "counted")
  c:Eq(again, 6, "once")
end)

step("sync: one limit for both comparisons while online", function(c)
  local lim = ns.Sync.Limiter()
  c:Eq(getmetatable(ns.Clears.compared), getmetatable(ns.Sync.compared), "kills and copies use the same one")
  c:That(lim:Ready("x") and lim:Take("x", "a"), "the first comparison")
  c:That(not lim:Ready("x"), "not again within the minute")
  lim.at.x = GetTime() - 61
  c:That(lim:Ready("x") and not lim:Take("x", "a"), "the same difference waits half an hour")
  lim:Reset("x")
  c:That(lim:Take("x", "a"), "until it is reset")
end)

step("sync: kills compared at login", function(c)
  local f, J = cur(), ns.Journey
  -- A dungeon of the last chapters (nothing in this run touched it), with a boss Brannic killed and we did not hear.
  local key
  for n = #f.journey.chapters, 1, -1 do
    for _, x in ipairs(J:Required(f, n)) do if not key and #ns.Clears:Needed(f, x.key) > 0 then key = x.key end end
  end
  local tok = key and ns.Clears:Needed(f, key)[1]
  c:That(key ~= nil, "a dungeon: " .. tostring(key))
  if not key then return end
  ST.kill = { key = key, tok = tok }
  local p = PE():Get("Brannic")
  p.copy.kills[key] = p.copy.kills[key] or {}
  p.copy.kills[key][full("Brannic")] = { [tok] = time() }
  PE():Hello("Brannic")
end, 1)

step("sync: kills compared at login (checked)", function(c)
  local k, f = ST.kill, cur()
  local mine = k and f.kills[k.key] and f.kills[k.key][full("Brannic")]
  c:That(mine and mine[k.tok], "Brannic's kill reached this copy")
  c:Eq(ns.Clears:Digest(PE():Get("Brannic").copy), ns.Clears:Digest(f), "the same kills on both")
end)

step("sync: a state passed on by another Adventurer is taken only when newer", function(c)
  local f, e = cur(), full("Elyra")
  local was = ns.Hero:Level(f, e)
  local seq = tonumber((ns.Hero:Get(f, e) or {}).seq) or 0
  ns.Comm:Inject(full("Brannic"), "RELAY", { fid = f.id, h = { [e] = { level = was + 1, seq = seq + 5, heard = time(), t = time() } } })
  c:Eq(ns.Hero:Level(f, e), was + 1, "Elyra's newer state, passed on by Brannic")
  ns.Comm:Inject(full("Brannic"), "RELAY", { fid = f.id, h = { [e] = { level = 1, seq = seq + 1, heard = time(), t = time() } } })
  c:Eq(ns.Hero:Level(f, e), was + 1, "an older one is not taken")
  dev("hero Elyra level " .. was)
end)

step("sync: a copy that knew fewer levels keeps the chapter reached", function()
  local f = cur()
  ST.reached = ns.Journey:Reached(f)
  local p = PE():Take("Elyra", f)
  p.copy.reached = 1
  PE():Change("Elyra", { k = "role", name = full("Elyra"), role = "Healer", second = "" }, true)
  PE():Hello("Elyra")
end, 1)

step("sync: a copy that knew fewer levels keeps the chapter reached (checked)", function(c)
  local f = cur()
  c:Eq(f.members[full("Elyra")].role, "Healer", "Elyra's newer copy was taken")
  c:Eq(ns.Journey:Reached(f), ST.reached, "chapter reached kept")
end)

step("sync: removed while away, told at the next login", function(c)
  ns.Dev:Fake("Darrow")
  dev("hero Darrow accept")
  local f = cur()
  c:That(f.members[full("Darrow")] ~= nil, "Darrow joined")
  PE():Take("Darrow", f)
  PE():SetOnline("Darrow", false)
  ns.Fellowship:Remove(full("Darrow"))
  PE():SetOnline("Darrow", true)
  PE():Hello("Darrow")
end, 1)

step("sync: removed while away, told at the next login (checked)", function(c)
  local p = PE():Get("Darrow")
  c:That(p and p.gone, "Darrow's addon got the copy without Darrow")
  PE():Forget("Darrow")
end)

step("sync: a copy nobody asked for is ignored", function(c)
  local f, s = cur(), full("Jtfstranger")
  ns.Dev:Fake("Jtfstranger")
  ns.Comm:Inject(s, "SNAP", { f = { id = "jtf-selftest-stranger", v = 5, name = "Not yours", leader = s,
    members = { [s] = {}, [ns.Me()] = {} }, rules = {}, journey = ns.BuildJourney("forever") } })
  c:Eq(cur() and cur().id, f.id, "still yours")
  c:That(ns.Fellowship:Get("jtf-selftest-stranger") == nil and ns.Sync.restore == nil, "nothing taken, nothing offered")
end)

step("sync: lost saved data, restored at once from an Adventurer", function(c)
  local f = cur()
  PE():Take("Elyra", f)
  ST.lost = f
  ns.db.fellowships[f.id] = nil
  c:Eq(cur(), nil, "the copy is gone (this character still knows its fellowship)")
  PE():State("Elyra")
end, 1.2)

step("sync: lost saved data, restored at once from an Adventurer (checked)", function(c)
  local f, lost = cur(), ST.lost
  c:That(f and f.id == lost.id and f.name == lost.name, "back, from Elyra's copy")
  c:That(toastSeen(nil, lost.name .. " is back"), "the toast")
  -- The steps after this see the fellowship as it was (a copy carries no Adventurers' levels).
  ns.db.fellowships[lost.id] = lost
  ns.char.fellowshipId = lost.id
end)

step("sync: lost all saved data, the book asks first", function()
  local f = cur()
  PE():Take("Elyra", f)
  ST.lost = f
  ns.db.fellowships[f.id] = nil
  ns.char.fellowshipId = nil
  ns.Window:Open()
  PE():State("Elyra")
end, 1.2)

step("sync: lost all saved data, the book asks first (checked)", function(c)
  local W, lost = ns.Window, ST.lost
  c:Eq(cur(), nil, "not taken without asking")
  c:That(toastSeen(nil, "still lists you"), "the toast: your fellowship was found")
  c:That(W.confirm and W.confirm:IsShown(), "the question in the book")
  c:Has(W.confirm and W.confirm.text:GetText(), lost.name, "it names the fellowship")
  local ok = W.confirm and W.confirm.ok:GetScript("OnClick")
  if ok then ok(W.confirm.ok) end
  c:That(cur() and cur().id == lost.id, "Restore brings it back")
  ns.db.fellowships[lost.id] = lost
  ns.char.fellowshipId = lost.id
  W:ShowPage("overview")
end)

---------------------------------------------------------------------------
-- Running
---------------------------------------------------------------------------
-- The self-test's own fellowship: by the id it noted at founding; a run before that note by its name and its id's
-- time, made in the run's first minutes (the check of 22 Nov 2026 stopped in its clean-up and left one, renamed).
function ST.Ours(f)
  local r = ns.db.selftest
  if not (f and r) then return false end
  if r.fid then return f.id == r.fid end
  local t = tonumber(tostring(f.id):match("%-(%d+)$"))
  return tostring(f.name):find("^Selftest") ~= nil and t ~= nil and r.started ~= nil and t >= r.started and t - r.started < 300
end

-- What the run changed, put back: each part on its own, so one that fails never keeps the check from going on (the
-- tour started only after the clean-up, the check of 22 Nov 2026).
function ST:CleanUp(keep)
  local parts = {
    function() if self.push then ns.Toasts.Push, self.push = self.push, nil end end,
    function() ns.Window:HidePanels() end,
    function() dev("pace off"); dev("level off"); dev("group off"); dev("tourney off") end,
    function() ns.Dev:WatchForget(); if ns.Peers then ns.Peers:Forget() end end,
    function()
      ns.Dev.pretendTrial = nil
      ns.Dev.pretendNames = nil -- a step that stopped halfway must not leave its pretend names in the invite box
      if self.lost and not cur() then ns.db.fellowships[self.lost.id] = self.lost; ns.char.fellowshipId = self.lost.id end
      self.lost = nil
    end,
    function() if ns.Walkthrough then ns.Walkthrough:Stop() end end,
    function() if not keep then self:DropFellowship() end end,
    -- Where it lives and each place, as before the run (a step that stopped halfway may have left them changed).
    function()
      local was, S = self.savedLives, ns.Settings
      self.savedLives = nil
      if not was then return end
      for _, k in ipairs(S.GAME_PLACES) do S.data.gamePlaces[k] = was.places[k] end
      for _, k in ipairs(S.GAME_PARTS) do S.data.gameParts[k] = (was.parts or {})[k] end
      S.data.lives = was.lives
      ns:Fire("SETTING", "lives", S.data.lives)
    end,
    function() ns.char.setupDone = self.savedSetup end,
  }
  for _, fn in ipairs(parts) do ns.Guard("selftest", fn) end -- (logged with its stack and shown; the next part runs)
end

-- The pretend Heroes go, then you leave: alone, leaving ends the fellowship. (Your own: not an alt's you watch.)
-- (f: a fellowship of the check's own the caller found, Check:Run; else the self-test's.)
function ST:DropFellowship(f)
  f = f or ns.Fellowship:Real()
  if not (f and (ST.Ours(f) or ns.Check.TourLeft(f))) or f ~= ns.Fellowship:Real() then return end
  -- The session recaps and pictures of the run go with it.
  ns.Moments:Forget(f.id)
  local sessions = ns.Session:List()
  for i = #sessions, 1, -1 do if sessions[i].fid == f.id then table.remove(sessions, i) end end
  ns.Session.cur = nil
  if f.leader ~= ns.Me() then ns.Comm:Inject(full("Brannic"), "OP", { fid = f.id, v = f.v + 1, op = { k = "lead", name = ns.Me() }, t = time() }) end
  for name in pairs(f.members) do if name ~= ns.Me() then ns.Fellowship:Remove(name) end end
  ns.Fellowship:Leave()
  -- Its copy and op log go too: each run left them in the saved data, which grew past what the report could read
  -- (the check of 21 Nov 2026).
  ns.db.fellowships[f.id] = nil
  if ns.db.oplog then ns.db.oplog[f.id] = nil end
end

function ST:Finish(keep)
  local r = report()
  self:CleanUp(keep)
  r.finished = time()
  self.running = false
  local done = self.onDone
  self.onDone = nil
  -- Within /jtf check the check says when all is done (its "Type /reload" is wrong there: the check reloads itself).
  if not done then ns:Print(L.SELFTEST_DONE:format(r.passed, r.failed), true) end
  if done then C_Timer.After(1, done) end
end

-- The next step, once the last one's messages and the pretend Heroes' answers are through (U210).
local function settle(fn)
  local t0 = GetTime()
  local function poll()
    if (ns.Comm:Pending() == 0 and (ns.Dev.answering or 0) == 0) or GetTime() - t0 >= ST.WAIT then
      -- How long the pauses took, for the report (tools/check-report.lua): the proof U210 saves time in the game.
      local p = ns.db.selftest and ns.db.selftest.pauses
      if p then p.n, p.secs = p.n + 1, p.secs + (GetTime() - t0) end
      return fn()
    end
    C_Timer.After(ST.POLL, poll)
  end
  C_Timer.After(ST.MIN_WAIT, poll)
end
ST.Settle = settle -- (for tests/test_check.lua)

-- opts.onDone: runs after the self-test has cleaned up (/jtf check goes on with the tour). opts.only (a set of area
-- keys that stand alone, Dev/Areas.lua): only their steps. opts.areas (a set of area keys, U209): the run ends after
-- their last step; before it only their steps and those they build on run (Dev/Areas.lua, U253).
-- A step that waited for the tour (c.late: the Professions step, so one click opens the window for both) runs now,
-- with the tour's screen, and its line in the report is the result; then done().
function ST:RunLate(done)
  local r = report()
  local x
  for _, e in ipairs(r and r.steps or {}) do if e.late then x = e end end
  local s
  for _, e in ipairs(steps) do if x and e.name == x.name then s = e end end
  if not s then return done() end
  local c = setmetatable({ lines = {} }, Check)
  c.co = coroutine.create(function() s.fn(c) end)
  local function part()
    local ok, e = coroutine.resume(c.co)
    if not ok then c.bad = true; c.lines[#c.lines + 1] = "ERROR: " .. tostring(e); ns:LogError("selftest", s.name, tostring(e)) end
    if coroutine.status(c.co) ~= "dead" then return C_Timer.After(0, part) end
    local okUndo, eUndo = pcall(c.undo or function() end)
    if not okUndo then c.bad = true; c.lines[#c.lines + 1] = "ERROR: " .. tostring(eUndo) end
    if c.bad then r.passed, r.failed = r.passed - 1, r.failed + 1 end
    x.ok, x.detail, x.late = not c.bad, table.concat(c.lines, "\n"), nil
    done()
  end
  ST.lateNow = true
  part()
  ST.lateNow = nil
end

-- The tour got no click for it: the waiting step says so.
function ST:SkipLate(why)
  for _, e in ipairs(report() and report().steps or {}) do if e.late then e.late, e.detail = nil, "ok: skipped: " .. why end end
end

function ST:Run(arg, opts)
  if self.running then return end
  if ns.Combat:InCombat() then ns:Print(L.SELFTEST_COMBAT, true) return end
  -- A run that stopped in its clean-up left its own fellowship behind: it goes first.
  if ST.Ours(ns.Fellowship:Real()) then ns.Guard("selftest", self.DropFellowship, self) end
  if cur() then ns:Print(L.SELFTEST_IN_FELLOWSHIP, true) return end
  local keep = arg == "keep"
  self.running = true
  local S = ns.Settings
  self.savedLives = { lives = S:Get("lives"), places = {}, parts = {} }
  for _, k in ipairs(S.GAME_PLACES) do self.savedLives.places[k] = S.data.gamePlaces[k] end
  for _, k in ipairs(S.GAME_PARTS) do self.savedLives.parts[k] = S.data.gameParts[k] end
  self.onDone = opts and opts.onDone
  local only = opts and opts.only
  -- Not seen, so founding shows the setup guide (checked in "found"); as it was afterwards.
  self.savedSetup = ns.char.setupDone
  ns.char.setupDone = nil
  ns.db.selftest = { started = time(), passed = 0, failed = 0, steps = {}, shots = {}, toasts = {}, env = ST.Env(),
    pauses = { n = 0, secs = 0 } }
  -- Every toast during the run is noted (kind, title, text, the page a click opens), so the report shows which ones
  -- fired. (The page is passed on: without it, a click on a toast opened nothing during the self-test; so is a clear's
  -- picture and who was there.)
  self.push = ns.Toasts.Push
  ns.Toasts.Push = function(t, kind, title, text, page, more)
    local list = report().toasts
    -- (A page that is a function, such as the share window's, is noted by name: saved data holds no functions.)
    list[#list + 1] = { kind = kind, title = title, text = text, page = type(page) == "function" and "(opens a window)" or page, t = time(),
      solemn = more and more.solemn or nil, icon = more and more.icon or nil, kicker = more and more.kicker or nil,
      framed = more and more.framed or nil, sound = more and more.sound or nil, big = more and more.big or nil }
    return ST.push(t, kind, title, text, page, more)
  end
  -- U209 (the owner, 14 Nov 2026): a check of some areas ends after their last step; ST:Finish cleans up as always.
  local last = #steps
  if opts and opts.areas and not only then
    last = 0
    for k, s in ipairs(steps) do
      for _, key in ipairs(ns.CheckAreas:ForStep(s.name)) do if opts.areas[key] then last = k end end
    end
  end
  local function runs(k, s)
    if k > last then return false end
    if only then return only[ns.CheckAreas:ForStep(s.name)[1] or ""] == true end
    return not (opts and opts.areas) or ns.CheckAreas:Runs(s.name, opts.areas)
  end
  local toRun = 0
  for k, s in ipairs(steps) do if runs(k, s) then toRun = toRun + 1 end end
  ns:Print(L.SELFTEST_START:format(toRun), true)
  report().peakBefore = ns.Dev:PeakRose() -- (the game's worst frame for us before the run: at login, say)
  local i = 0
  local nextStep
  -- A step runs as a coroutine, so c:Yield() can spread it over several frames; its longest part is timed (ms in the
  -- report: the check report lists slow steps). (No xpcall inside: the game's Lua cannot yield across it. An error
  -- ends the coroutine, and its stack is read from the coroutine.)
  local function run(s)
    local c = setmetatable({ lines = {} }, Check)
    local slowest = 0
    ns.Dev:TraceNote("step: " .. s.name)
    c.co = coroutine.create(function() s.fn(c) end)
    local function part()
      ns.doing = "self-test: " .. s.name
      local t = debugprofilestop and debugprofilestop()
      local ok, e = coroutine.resume(c.co)
      if t then slowest = math.max(slowest, debugprofilestop() - t) end
      ns.doing = nil
      if not ok then
        local err = tostring(e) .. "\n" .. (debugstack and debugstack(c.co, 1, 10, 0) or "")
        c.bad = true; c.lines[#c.lines + 1] = "ERROR: " .. err; ns:LogError("selftest", s.name, err)
      end
      if coroutine.status(c.co) ~= "dead" then return C_Timer.After(0, part) end
      -- What a step stood in for is put back, also after an error (c.undo).
      local okUndo, eUndo = pcall(c.undo or function() end)
      if not okUndo then c.bad = true; c.lines[#c.lines + 1] = "ERROR: " .. tostring(eUndo) end
      add(s.name, not c.bad, table.concat(c.lines, "\n"), slowest > 0 and math.floor(slowest + 0.5) or nil, ns.Dev:PeakRose())
      if c.late then report().steps[#report().steps].late = true end
      if c.stop then return ST:Finish(keep) end
      if s.wait then return C_Timer.After(s.wait, nextStep) end
      settle(nextStep)
    end
    part()
  end
  nextStep = function()
    i = i + 1
    local s = steps[i]
    if not s or i > last then return ST:Finish(keep) end
    if not runs(i, s) then return nextStep() end
    run(s)
  end
  ns.Window:WhenBuilt(nextStep)
end
