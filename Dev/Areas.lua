-- The feature map for /jtf check (Dev/Check.lua): every feature area of the addon with its self-test checks
-- (Dev/SelfTest.lua, steps whose name starts with one of `checks`) and its screenshots (Dev/Tour.lua, shot ids in
-- `shots`). tests/test_check.lua holds the map to the code: every step belongs to exactly one area, every shot to at
-- least one (a picture that shows the screens of two areas is in both, U318), and every id listed here exists. A new
-- feature gets its area here, a step and a shot; then
-- "/jtf check <area>" checks it and takes only its pictures, and tools/check-report.lua shows them together.
-- noShots / noChecks: areas that have nothing to show or nothing to test on their own (with the reason).
-- alone: its checks and shots need nothing set up before them (no fellowship, no pretend Heroes): "/jtf check <area>"
-- with only such areas runs just their checks and shots, in seconds instead of minutes.
-- needs: steps of other areas (prefixes, as checks) that its steps build on, run before them in a check of this area
-- (U253; A.SETUP below are those every area builds on).
local _, ns = ...
local A = {}
ns.CheckAreas = A

A.LIST = {
  { key = "basics", title = "Game, art, boss data, crests; the book in combat",
    checks = { "game APIs", "textures", "boss data", "the presets:", "version notice:", "crests:", "the book in combat",
      "screenshots:", "the check:" },
    noShots = "checks only: game functions and our files" },
  { key = "controls", title = "Buttons and choices (the game's art)", checks = { "controls:" }, shots = { "controls-gallery" } },
  { key = "welcome", title = "Welcome, Your Adventurers and On your own (U241, U272)",
    shots = { "welcome", "characters-panel", "characters-panel-all", "solo-challenges", "solo-review", "solo-chapter", "solo-rules" },
    checks = { "play another character", "welcome:" } },
  { key = "found", title = "Create a fellowship (size, style, journey, your own)",
    checks = { "create:", "found the Selftest fellowship", "rename and banner" },
    needs = { "challenges: Create's step" }, -- (the review lists the challenges chosen there)
    shots = { "create-1", "create-1-filled", "create-2", "create-2-fine", "create-3", "create-3-own", "create-chapters",
      "create-chapters-shelf", "create-chapters-journey", "create-4" } },
  { key = "setup", title = "Setup guide", checks = { "setup guide" }, shots = { "setup-1", "setup-2", "setup-3", "setup-4" } },
  { key = "join", title = "Invitations and joining",
    checks = { "invite pretend Heroes", "the invites were received", "pretend Heroes accept", "invite:" },
    shots = { "join-empty", "join-invite", "toast-invite", "inbox-invite", "heroes-invite-open", "heroes-invite-offline",
      "heroes-invite-suggest" } },
  { key = "member", title = "As a member", checks = { "make a pretend Hero leader", "getting started as an Adventurer" },
    shots = { "member-overview", "member-chapter", "member-heroes", "member-rules" } },
  { key = "overview", title = "Overview: Where we stand, Focus now, Since last time, Coming up (U139)",
    checks = { "getting started (the leader", "levels: below the floor", "level track", "overview look", "the ones ahead", "since last time" },
    shots = { "leader-overview-new", "overview-ready", "overview-catchup", "overview-since" } },
  { key = "together", title = "Playing together: Play now, keep in step, session recap, friends without the addon",
    checks = { "keep in step", "session recap", "friends without the addon" },
    needs = { "the ones ahead see who is behind" }, -- (the Adventurers' levels you pull ahead of)
    shots = { "overview-playnow", "toast-ahead", "toast-session", "chronicle-sessions", "share-window",
      "heroes-invite-group", "share-window-group" } },
  { key = "watch", title = "Following another character's fellowship", checks = { "watch:" },
    shots = { "watch-overview", "watch-chapter", "watch-heroes", "watch-rules", "watch-gatherings", "watch-inspect", "watch-characters" } },
  { key = "friendof", title = "A Friend of another fellowship: the invite, My fellowships, both cards (U378)", checks = { "friendof:" },
    shots = { "toast-friendof", "friendof-own", "friendof-menu", "friendof-heroes", "friendof-overview" } },
  { key = "walkthrough", title = "Show me around (the walkthrough)", checks = { "walkthrough:" },
    shots = { "walk-offer", "walk-intro", "walk-focus", "walk-stand", "walk-header", "walk-tracker", "walk-first-done",
      "walk-lead", "walk-done" } },
  { key = "pagehelp", title = "About this page (the header's ?)", checks = { "page help:" },
    shots = { "page-help", "page-help-right", "page-help-overview" } },
  { key = "bugreport", title = "Report a bug (the header's bug, U166)", checks = { "report a bug:" }, shots = { "bug-report" } },
  { key = "polish", title = "The polish batch: whole lines in lists, drawings, the game's menu, each fact once (U303-U309)", checks = { "polish:" },
    noShots = "its pictures are the pages' own (the tour's shots of each page)" },
  { key = "news", title = "What's New once after each update; Since you were away at login", checks = { "what's new" },
    shots = { "news", "news-away" } },
  { key = "chapter", title = "Chapter, dungeons and clears",
    checks = { "chapter page and Find group", "chapter page:", "clears:", "mark cleared", "prologue:", "catching up:" },
    needs = { "the ones ahead see who is behind" }, -- (Adventurers at the floor and above, for Find group)
    shots = { "leader-chapter-new", "chapter-waiting", "chapter", "chapter-picture", "chapter-next",
      "chapter-later", "find-group", "chapter-partial", "chapter-you-cleared", "undo-reopen-confirm", "chapter-catching", "chapter-capfirst" } },
  { key = "milestones", title = "Milestones", checks = { "milestones" },
    shots = { "chapter-milestones", "admin-milestone-form", "admin-one-level" } },
  { key = "chronicle", title = "Chronicle and the cap", checks = { "Chronicle: three tabs", "Chronicle filters", "Chronicle: chapters", "Chronicle: the fellowship's firsts", "firsts: a real mount", "the cap:" },
    needs = { "the ones ahead see who is behind", "clears: partial, then cleared" }, -- (a run for the Runs filter)
    shots = { "leader-chronicle-empty", "chronicle", "chronicle-runs", "chronicle-firsts" } },
  { key = "challenges", title = "Challenges: chosen at founding; survival, broken rules, the Ring, the race, held at the door (X1-X5, X7)",
    checks = { "challenges:" },
    needs = { "create: each step on both pages", "create: the journey editor" }, -- (Create open at its Challenges step)
    shots = { "create-challenges", "create-challenges-tip", "create-challenges-many", "heroes-fallen", "inspect-fallen",
      "chronicle-fallen", "chronicle-firsts-fallen", "overview-lives", "rules-challenges", "rules-edit-challenges",
      "heroes-broken", "chronicle-broken", "rules-challenges-more", "rules-ring-road", "chapter-ring-bearer", "rules-edit-ironman", "toast-ring-passed",
      "toast-fallen", "toast-broken" } },
  { key = "moments", title = "Moments: the journey's big moments and your pictures", checks = { "moments:" },
    needs = { "the ones ahead see who is behind", "clears: partial, then cleared", "picture moment: take a picture",
      "mark cleared: the next chapter unlocks" }, -- (the final boss that offers the picture, a picture, a chapter)
    shots = { "leader-moments-empty", "moments" } },
  { key = "history", title = "Chronicle: The fellowship, its own story (History until U142)", checks = { "history:" },
    needs = { "tournament: round robin" }, -- (a tournament in its story)
    shots = { "leader-history-alone", "history" } },
  { key = "photo", title = "Group photo: everyone together on the whole screen; scenes, the side panel, poses, pets and mounts (U342)", checks = { "group photo:" },
    shots = { "group-photo", "group-photo-studio", "group-photo-twelve", "group-photo-look", "group-photo-scene",
      "group-photo-poses" } },
  -- (detail: the report lists every line of its checks, not only failed ones: the probes' answers.)
  { key = "probe", title = "The probes: what Forever's own windows offer for Part of the game (U273)", checks = { "probe:" },
    noShots = "checks only: what the game offers (the answers go to docs/ARCHITECTURE.md)", alone = true, detail = true },
  { key = "models", title = "Adventurers in 3D: what the game offers for those near you", checks = { "models:" },
    noShots = "checks only: game functions and settings (the models show in the Adventurers shots)", alone = true },
  { key = "quests", title = "Quests together: the Together tab, the map in the book, the game's quest log (U263-U271); the quest's page (U343-U345)",
    checks = { "quests tab", "quests: Show all", "quests: Together", "quests: History", "quests: the quest's page",
      "quests: They could join you", "the game's quest log:", "other addons" },
    shots = { "leader-quests-empty", "quests", "quests-text", "quests-join", "quests-share", "quests-showall", "quests-chain", "quests-history",
      "questlog-list", "questlog-together", "questlog-crest", "questlog-book" } },
  { key = "dquests", title = "Dungeon quests: the To do's needs, the lists and chains, the Quests tab and its card (U79, U101, U141, U310, U311)", checks = { "dungeon quests:" },
    shots = { "toast-dquest", "dungeon-page-chain", "dungeon-card-map", "dungeon-map", "dungeon-page-class", "dungeon-run", "dungeon-run-hand", "quests-dungeon-log", "quests-dungeon-later", "overview-dquests" } },
  { key = "dungeonpage", title = "The Dungeons page; the Dungeon page, Who is ready, Remind; the game's tabs (U96-U102, U157)",
    checks = { "dungeon page:", "tabs:" }, needs = { "mark cleared: the next chapter unlocks" }, shots = { "dungeons", "dungeons-open", "dungeon-page", "dungeon-page-forever", "dungeon-page-who", "dungeon-page-who-quests", "quests-dungeons-new", "toast-dready", "toast-dallready", "toast-dremind", "toast-dshare" } },
  { key = "room", title = "Room for the dungeon quests, and quests on hold (U275)", checks = { "room:", "hold:" },
    shots = { "overview-room", "chapter-hold", "dungeon-page-room", "toast-room", "toast-handin" } },
  { key = "company", title = "Open to group up (U274); on your quest here too (U372)", checks = { "company:" },
    shots = { "tracker-company", "heroes-company", "toast-company", "toast-near", "tracker-near" } },
  { key = "crafting", title = "Crafting & trade: the list and its card, On it, what it takes, gatherers (U276, U321-U327)",
    checks = { "crafting:" }, shots = { "crafting", "crafting-gear" } },
  { key = "camp", title = "WoW Forever's camps: Our camp, Come to my camp, camp before a dungeon, the camp moment and milestones (U328-U332)",
    checks = { "camp:" }, shots = { "crafting-camp", "toast-camp", "toast-camp-moment" } },
  { key = "campfire", title = "By the fire: the campfire games, challenges, the mode and the Lore quiz (U333, U334); faces, models, watching, wins, the fade, slips and the four new games (U346-U357); the bar and its panels, the Campfire games button, the camera drag, guests (U365-U368)",
    checks = { "campfire:" },
    shots = { "settings-fire", "toast-fire-sit", "fire-bar", "fire-lobby", "fire-wait", "fire-death", "fire-dice", "fire-rps", "fire-ttt", "fire-quiz", "fire-quiz-list", "fire-watch", "fire-won",
      "fire-four", "fire-liar", "fire-bj", "fire-race", "fire-won-many", "fire-door" } },
  { key = "game", title = "Part of the game: our tabs in the game's windows, its popups, menus, tooltips, Esc menu, Settings, calendar (U277-U301, U312-U314, U363)",
    checks = { "game:" }, needs = { "gatherings" }, -- (a Gathering for the calendar)
    shots = { "lives-sheet", "game-map-chapter", "game-map-dungeons", "game-map-quests", "game-map-dungeon", "game-map-dungeon-quests", "game-map-marks", "game-entrances",
      "game-social", "game-social-menu", "game-invite", "game-prof-tab", "game-recipe", "game-popup", "game-tooltip",
      "game-calendar" } },
  { key = "attune", title = "Attunements", checks = { "quests: tabs and attunements", "attunements:" },
    shots = { "quests-attune-none", "quests-attune", "quests-attune-ony", "raid-quests", "tracker-attune", "toast-attune" } },
  { key = "companions", title = "Companions and inspect", checks = { "heroes and inspect", "roles, addon versions", "number tiles", "recent history:" },
    shots = { "leader-heroes-alone", "heroes", "heroes-presence", "heroes-old-yours", "heroes-fellowship", "inspect", "inspect-offline", "inspect-me", "inspect-me-bottom" } },
  { key = "friend", title = "Friend of the fellowship: plays along, never counted (SPEC §1.1)",
    checks = { "friend of the fellowship" }, shots = { "heroes-friend", "heroes-friend-folded", "inspect-friend" } },
  { key = "leader", title = "The Leader's tools on the Adventurers page (U202): three dots, the banner, ranks, away, takeover",
    checks = { "remove a Hero", "ranks:", "away:", "leaving as the leader", "away by the rule", "the founder takes back" },
    shots = { "leader-banner-alone", "heroes-friend-menu", "leave-confirm" } },
  { key = "rules", title = "Rules, votes and editing the rules (U143); go on without them (U376); Own pace (U375)",
    checks = { "rule votes", "pruning:", "rules editing:", "go on without them:", "own pace:" },
    shots = { "leader-rules", "rules-edit", "rules-edit-draft", "rules-vote", "rules-vote-passed", "rules-goon", "chapter-own" } },
  { key = "gatherings", title = "Gatherings", checks = { "gatherings", "gathering form" },
    shots = { "gatherings-empty", "gather-form", "gatherings", "overview-gatherings", "toast-gathering" } },
  { key = "inbox", title = "Inbox, with what needs the Leader's attention (U144)", checks = { "inbox", "ask to group up", "needs attention" },
    shots = { "inbox-attention", "inbox-full", "inbox-size", "inbox-notice" } },
  { key = "admin", title = "Journey Admin", checks = { "Journey Admin", "export and import" },
    shots = { "leader-admin", "admin-chapter-2", "admin-back", "admin-bosses", "admin-shelf", "admin-add-again", "admin-journey", "admin-export", "admin-goals", "admin-goals-pick" } },
  { key = "raids", title = "The Endgame and raids", checks = { "the Endgame" }, shots = { "raids-early", "raids", "raids-mc", "toast-endgame" } },
  { key = "tourney", title = "Guild Master Tournament", checks = { "tournament" },
    shots = { "tourney-signup", "tourney-bracket", "tourney-champion", "tourney-double", "tourney-groups", "tourney-rr", "tourney-20" } },
  { key = "toasts", title = "Toasts, big moments, picture moment", checks = { "picture moment", "progress toasts", "toasts:" },
    needs = { "the ones ahead see who is behind", "clears: partial, then cleared" }, -- (the final boss that offers the picture)
    shots = { "chapter-unlocked", "picture-moment", "toast-move", "toast-clear", "toast-clear-raid", "toast-clear-new", "toast-hero-floor", "toast-chapter", "toast-chapter-settled",
      "toast-journey", "toast-long", "toast-first", "heroes-old-yours" } },
  { key = "tracker", title = "Tracker, journey marks in the quest log and minimap button", checks = { "the tracker", "minimap button" },
    shots = { "tracker", "tracker-all", "tracker-hand", "tracker-docked", "questlog-list", "tracker-hidden", "minimap-tooltip" } },
  { key = "sync", title = "Sync with Adventurers who play at other times (pretend copies)", checks = { "sync:" },
    shots = { "sync-restore", "sync-conflict" } },
  { key = "board", title = "The board for the Discord companion", checks = { "board:" },
    noShots = "saved data for the companion app; nothing on the screen" },
  { key = "access", title = "Realms and trial accounts", checks = { "realms:", "trial account:" }, shots = { "trial-bar" } },
  { key = "settings", title = "Settings", checks = { "settings and themes" }, shots = { "settings", "settings-toast-point", "settings-tracker-off", "settings-fire" } },
  { key = "window", title = "Window: Book, the open book (U335), the tracker as a book (U336), the toasts as slips (U338), a moment's page (U339), the picture banner and the photo pasted in (U340) and the book folding into it (U341); Window: Frame in every theme",
    checks = { "book window:" },
    shots = { "book-offer", "book-overview", "book-settings", "book-night", "book-horde", "book-fullscreen", "book-opening", "book-closing",
      "book-tracker", "book-tracker-folded", "book-toast", "book-toast-solemn", "book-toast-moment", "book-picture", "book-photo",
      "frame-overview", "frame-chapter", "frame-night", "frame-alliance", "frame-horde", "frame-settings", "frame-toast" } },
  { key = "themes", title = "Themes, book sizes and full screen", checks = { "screen:" },
    shots = { "night-overview", "night-chapter", "night-quests", "night-heroes", "alliance-overview", "alliance-chapter",
      "alliance-heroes", "horde-overview", "horde-chapter", "horde-heroes", "horde-chronicle", "horde-quests", "size-80",
      "size-120", "fullscreen", "fullscreen-settings", "fullscreen-heroes",
      "fullscreen-admin" } },
}

local byKey, byShot = {}, {}
for _, a in ipairs(A.LIST) do
  byKey[a.key] = a
  for _, id in ipairs(a.shots or {}) do
    -- (No table library: tools/check-report.lua loads this file with ipairs and pairs only.)
    local list = byShot[id] or {}
    list[#list + 1] = a.key
    byShot[id] = list
  end
end

function A:Get(key) return byKey[key] end

-- What a check of some areas runs of the self-test before their last step (U253, the roadmap review of 17 Nov 2026:
-- a rerun of one late area ran some 260 steps first): their own steps, the steps every area builds on (A.SETUP) and
-- those of other areas that theirs build on (an area's `needs`), each a prefix of step names as in `checks`. The tour
-- still sets up every screen before their last picture: its pictures build on each other (the chapter, levels and
-- clears the earlier screens made). tests/test_check.lua runs every area on its own and holds it to its checks.
A.SETUP = { "found the Selftest fellowship", "getting started (the leader", "invite pretend Heroes",
  "the invites were received", "pretend Heroes accept", "levels: below the floor" }

local function starts(name, list)
  for _, p in ipairs(list or {}) do if name:sub(1, #p) == p then return true end end
  return false
end

function A:Runs(name, set)
  if starts(name, self.SETUP) then return true end
  for _, key in ipairs(self:ForStep(name)) do if set[key] then return true end end
  for key in pairs(set) do if byKey[key] and starts(name, byKey[key].needs) then return true end end
  return false
end

-- Do these areas (a set of keys) all stand alone? Then a check runs only their steps and shots.
function A:Alone(set)
  if not set or next(set) == nil then return false end
  for key in pairs(set) do if not (byKey[key] and byKey[key].alone) then return false end end
  return true
end

-- The area of a tour shot, or nil: its first, or with a set of areas (a check of some) the first of those it is in.
function A:ForShot(id, set)
  return self:ShotAreas(id, set)[1]
end
-- Every area of a tour shot (with a set: of those), in A.LIST's order: tools/check-report.lua files it under each.
function A:ShotAreas(id, set)
  local out = {}
  for _, key in ipairs(byShot[id] or {}) do if not set or set[key] then out[#out + 1] = key end end
  return out
end

-- Self-test steps that only open a page (named "show: ...") belong to no area.
function A.IsShowStep(name) return name:sub(1, 6) == "show: " end

-- The areas of a self-test step (normally exactly one): every area with a check prefix the name starts with.
function A:ForStep(name)
  local out = {}
  for _, a in ipairs(self.LIST) do
    for _, p in ipairs(a.checks or {}) do
      if name:sub(1, #p) == p then out[#out + 1] = a.key break end
    end
  end
  return out
end

-- "setup,join" or "setup join" -> { setup = true, join = true }, and the unknown words.
function A:Parse(text)
  local set, unknown, any = {}, {}, false
  for word in (text or ""):gmatch("[%w_]+") do
    if byKey[word] then set[word] = true; any = true else unknown[#unknown + 1] = word end
  end
  return any and set or nil, unknown
end
