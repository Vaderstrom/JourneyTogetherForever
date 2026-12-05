-- Personal settings: the account's (U301, the owner, 21 Nov 2026: alts set everything again), except where the book
-- and the tracker stand and where Journey Together lives (S.CHAR), kept per character. Defaults follow the mockup.
local _, ns = ...
local S = {}
ns.Settings = S

S.TOAST_EVENTS = { "chapter", "floor", "clear", "heroFloor", "heroCap", "overCap", "ahead", "session", "gathering", "attune", "dquest", "dready", "dallready", "dremind", "dshare", "room", "version", "first", "invite",
  "challenge", "handin", "company" }
-- Settings shows them under three headings (U86); every event is in one group (tests/test_aaa_batch5.lua). Each group
-- has an even count, two to a line: one more line and the right page needs scrolling (U274, U275 put the room's toast
-- with the dungeons; the right page has no room for another line: a campfire nearby, U329, is a company toast).
S.TOAST_GROUPS = {
  { "TOAST_GROUP_JOURNEY", { "chapter", "floor", "ahead", "handin", "session", "version" } },
  { "TOAST_GROUP_FELLOWSHIP", { "invite", "company", "heroFloor", "heroCap", "overCap", "gathering", "first", "challenge" } },
  { "TOAST_GROUP_DUNGEONS", { "clear", "dquest", "room", "dready", "dallready", "dremind", "dshare", "attune" } },
}

S.DEFAULTS = {
  theme = "journal", size = 1, fullscreen = false,
  window = "book", -- Window: the book as an open book ("book", U335, UI/Book.lua) or in its frame ("frame")
  chat = "all", warnCap = true, warnPct = 75, reduce = false, minimap = true,
  picture = true, -- the picture moment after a dungeon's final boss (UI/Picture.lua)
  sharePlay = true, -- the hours this account plays, shared with the fellowship (U122, Fellowship/Gatherings.lua)
  shareGear = true, -- what you wear, shared with the fellowship (Fellowship/Hero.lua SendGear; the Adventurers page)
  sounds = true, -- the book's sounds (UI/Sound.lua)
  questLog = true, -- what the addon adds to the game's quest log and world map (U216, U268; UI/QuestLog.lua)
  -- By the fire (U333; the owner, 27 Nov 2026): how the campfire screen opens ("ask": a banner, "auto": by itself,
  -- "off": only from the tracker), whether the interface fades, the camera ("circle", "still", "off": not moved) and the
  -- hide's size (UI/Fireside.lua).
  fireOpen = "ask", fireFade = true, fireCamera = "circle", fireOthers = true, fireSize = "small", -- (fireSize: read once as the board's first size, U337)
  storyFrom = "spoken", -- the story button: Spoken first, or Lore Forever ("lore") (UI/OtherAddons.lua; 6 Nov 2026)
  tracker = true, -- the on-screen tracker (UI/Tracker.lua)
  trackerHover = false, -- hidden mode: the tracker is invisible until the mouse is over it
  trackerPeek = true, -- hidden mode: it shows for a few seconds when something in it changes
  trackerHideCombat = false, -- not shown in combat
  trackerHideInstance = false, -- not shown in dungeons, raids, battlegrounds and arenas
  keyPage = "chapter", -- the page the key binding opens (U107)
  dungeonsShow = "all", -- the Dungeons page: every dungeon, or only those open to the fellowship ("open", U164)
  raidsShow = "open", -- Raids in the sidebar once the journey is complete, or from the start ("all", U165)
  -- Where Journey Together lives (U277, SPEC §10.1): "book" (Its own book, the default) or "game" (Part of the game),
  -- and under Part of the game each game place on or off (S.GAME_PLACES).
  lives = "book",
  gamePlaces = { questlog = true, social = true, professions = true, popups = true, menus = true, esc = true },
  trackerDock = false, -- under the game's quest tracker, as one more section of it (off: its own panel, the default
  -- since the owner's word of 8 Nov 2026; the setup guide offers both)
  trackerLines = { status = true, you = true, bar = true, next = true, clears = true, run = true, quests = true,
    online = true, gather = true, duel = true, inbox = true },
  toasts = { chapter = true, floor = true, clear = true, heroFloor = true, heroCap = true, overCap = true, gathering = true,
    attune = true, version = true, -- version: your addon is older than another Adventurer's (once per session)
    ahead = true, session = true, -- M25: you pull ahead of an Adventurer; the recap of a session played together
    journey = true }, -- journey: the journey is complete and the Endgame opens (not a row in Settings)
}

S.SIZE_MIN, S.SIZE_MAX = 0.8, 1.2
S.WARN_MIN, S.WARN_MAX, S.WARN_STEP = 50, 95, 5

local function fill(target, defaults)
  for k, v in pairs(defaults) do
    if type(v) == "table" then
      if type(target[k]) ~= "table" then target[k] = {} end
      fill(target[k], v)
    elseif target[k] == nil then
      target[k] = v
    end
  end
end

-- Kept per character (SPEC §4.12): the book's size and full screen, the tracker under the game's quest tracker, and
-- Where it lives with its ticks (asked once per character, §10.1). The rest is the account's.
S.CHAR = { size = true, fullscreen = true, trackerDock = true, lives = true, gamePlaces = true }

-- Fills in missing settings, so saved data from older versions keeps working. At the first login after U301 the
-- character's settings become the account's (its own copy stays, for an older version of the addon).
function S:Init(char, db)
  db = db or ns.db
  -- (Played before: settings saved on the account or this character.)
  local before = type(db.settings) == "table" or (type(char.settings) == "table" and next(char.settings) ~= nil)
  if type(char.settings) ~= "table" then char.settings = {} end
  local own = char.settings
  if type(db.settings) ~= "table" then
    db.settings = {}
    local function copy(v)
      if type(v) ~= "table" then return v end
      local t = {}
      for k, x in pairs(v) do t[k] = copy(x) end
      return t
    end
    for k, v in pairs(own) do if not self.CHAR[k] then db.settings[k] = copy(v) end end
  end
  local acc = db.settings
  -- Window: Book for everyone (the owner, 28 Nov 2026: "make the book frame the default"). Who played before moves to
  -- it once, and the book's next opening offers the way back (UI/News.lua, N:ShowOffer): bookOffer "due", then "seen".
  -- A new player starts with Book, nothing to offer; nor one who already picked it (the review of 28 Nov 2026).
  if acc.bookOffer == nil then
    if before and acc.window ~= "book" then acc.window, acc.bookOffer = "book", "due" else acc.bookOffer = "seen" end
  end
  -- The tracker's quests line became On your quest here (U372, on by default; it was a count, off by default): on once.
  if acc.nearLine == nil then
    if type(acc.trackerLines) == "table" then acc.trackerLines.quests = true end
    acc.nearLine = true
  end
  for k, v in pairs(self.DEFAULTS) do
    local t = self.CHAR[k] and own or acc
    if type(v) == "table" then
      if type(t[k]) ~= "table" then t[k] = {} end
      fill(t[k], v)
    elseif t[k] == nil then
      t[k] = v
    end
  end
  local CHAR = self.CHAR
  -- One table to read and write, each key in its home.
  self.data = setmetatable({}, {
    __index = function(_, k) return (CHAR[k] and own or acc)[k] end,
    __newindex = function(_, k, v) (CHAR[k] and own or acc)[k] = v end })
  -- (English only since 26 Nov 2026: an older version's saved lang and langPicked are left unread.)
  ns.Theme:UseFonts()
end

function S:Get(key) return self.data[key] end

function S:Set(key, value)
  self.data[key] = value
  ns:Fire("SETTING", key, value)
end

-- The game places of Part of the game (SPEC §10.1), in Settings' order: the map window's tabs and the quest list's foot
-- (§10.4, "questlog"), the Social window's Fellowship tab (§10.5), the Professions window (§10.6), popups and the
-- calendar (§10.7), menus and tooltips (§10.8), the Esc menu and the game's Settings (§10.9).
S.GAME_PLACES = { "questlog", "social", "professions", "popups", "menus", "esc" }

-- Part of the game, and (with a place) that place's tick on.
function S:InGame(place)
  if self.data.lives ~= "game" then return false end
  return place == nil or self.data.gamePlaces[place] ~= false
end

-- The choice (asked once per character; Settings switches it): Part of the game turns every place on and docks the
-- tracker under the game's quest tracker; Its own book turns them off and leaves the tracker where it is.
function S:SetLives(v)
  local game = v == "game"
  self.data.lives = game and "game" or "book"
  for _, k in ipairs(self.GAME_PLACES) do self.data.gamePlaces[k] = game end
  if ns.char then ns.char.livesAsked = true end
  if game and not self.data.trackerDock then self:Set("trackerDock", true) end
  ns:Fire("SETTING", "lives", self.data.lives)
end

function S:SetGamePlace(key, on)
  self.data.gamePlaces[key] = on and true or false
  ns:Fire("SETTING", "lives", self.data.lives)
end

function S:ToastOn(kind) return self.data.toasts[kind] ~= false end

-- The tracker's lines, each on or off (Settings → Tracker).
S.TRACKER_LINES = { "status", "you", "bar", "next", "early", "clears", "run", "quests", "online", "gather", "duel", "inbox" }
function S:TrackerLineOn(key) return self.data.trackerLines[key] ~= false end
function S:SetTrackerLine(key, on)
  self.data.trackerLines[key] = on and true or false
  ns:Fire("SETTING", "tracker", self.data.tracker)
end

function S:SetToast(kind, on)
  self.data.toasts[kind] = on and true or false
  ns:Fire("SETTING", "toasts", self.data.toasts)
end

-- The setup guide's simple choices, made of the settings above (no settings of their own).
-- Tracker: "always" (on), "hover" (details on mouse-over only) or "off".
function S:TrackerMode()
  if not self.data.tracker then return "off" end
  return self.data.trackerHover and "hover" or "always"
end
function S:SetTrackerMode(mode)
  self.data.trackerHover = mode == "hover"
  self:Set("tracker", mode ~= "off")
end

-- Banners (toasts): "all", "big" (only the big moments: a chapter unlocks, the journey is complete), "off", or
-- "custom" when the toasts were set one by one in Settings.
function S:ToastMode()
  local on, total = 0, #self.TOAST_EVENTS
  for _, kind in ipairs(self.TOAST_EVENTS) do if self:ToastOn(kind) then on = on + 1 end end
  local journey = self:ToastOn("journey")
  if on == total and journey then return "all" end
  if on == 0 and not journey then return "off" end
  if on == 1 and self:ToastOn("chapter") and journey then return "big" end
  return "custom"
end
function S:SetToastMode(mode)
  for _, kind in ipairs(self.TOAST_EVENTS) do
    self.data.toasts[kind] = mode == "all" or (mode == "big" and kind == "chapter")
  end
  self.data.toasts.journey = mode ~= "off"
  ns:Fire("SETTING", "toasts", self.data.toasts)
end

-- Window size: 80% to 120%, set by dragging the book's corner (whole percents); never larger than the screen allows
-- (ns.Window:Scale). Full screen ignores it.
function S:SetSize(v)
  v = math.floor(v * 100 + 0.5) / 100
  self:Set("size", ns.Clamp(v, self.SIZE_MIN, self.SIZE_MAX))
end

-- Warn at: 50% to 95% in steps of 5%.
function S:SetWarn(v)
  v = math.floor(v / self.WARN_STEP + 0.5) * self.WARN_STEP
  self:Set("warnPct", ns.Clamp(v, self.WARN_MIN, self.WARN_MAX))
end
