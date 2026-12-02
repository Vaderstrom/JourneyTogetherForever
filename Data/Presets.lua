-- Journey presets (from the mockup's PRESETS, CLASSIC and buildJourney).
local _, ns = ...
local L = ns.L

-- Classic chapters: name, floor, cap.
ns.CLASSIC = {
  { "Heroes Awaken", 15, 21 }, { "The Wailing and the Wolf", 21, 25 }, { "Chains and Tides", 25, 29 }, { "Of Titans and Wizards", 29, 33 },
  { "Gnomes to the Monastery", 33, 37 }, { "Tides & the Scarlet Crusade", 37, 41 }, { "Into the Riverglades", 41, 45 }, { "Sand and Titans", 45, 48 },
  { "The Crystal Caves", 48, 50 }, { "Isle of Chains", 50, 52 }, { "Echoes of Hakkar", 52, 54 }, { "Into the Mountain", 54, 56 },
  { "Heart of the Mountain", 56, 58 }, { "Trials of the Champions", 58, 60 },
}

ns.PALETTE = { "4D8ECB", "4DC4CB", "4DCB9C", "4DCB66", "69CB4D", "9FCB4D", "CBC14D", "CB8B4D", "CB564D", "CB4D79", "CB4DAF", "B14DCB", "4D54CB", "22C3E6", "E2B857" }

-- Banner colours: label key, hex.
ns.BANNERS = { { "BANNER_BLUE", "2A5BB8" }, { "BANNER_CRIMSON", "A52A1E" }, { "BANNER_FOREST", "2E7A3E" }, { "BANNER_VIOLET", "6A3A9A" },
  { "BANNER_GOLD", "B8860B" }, { "BANNER_IRON", "4A5560" } }

-- The Classic preset (the owner, 6 Nov 2026: "Classic should be the classic dungeons"): Classic's own dungeons in
-- the Forever preset's chapters. A chapter that held only Forever's new dungeons (Into the Riverglades, Isle of
-- Chains) joins the next one, which keeps its name and picture, so its dungeons are still played at their best level.
-- Each entry: the first and last Forever chapter it covers, and a name where the old one no longer fits.
ns.CLASSIC_ONLY = {
  { 1, 1 }, { 2, 2 }, { 3, 3 }, { 4, 4, name = "Thorns of the Razorfen" }, { 5, 5 },
  { 6, 6, name = "The Scarlet Crusade" }, { 7, 8 }, { 9, 9 }, { 10, 11 }, { 12, 12 }, { 13, 13 }, { 14, 14 },
}

local function foreverBands()
  local out = {}
  for i, c in ipairs(ns.CLASSIC) do out[i] = { c[2], c[3] } end
  return out
end

local function classicBands()
  local out = {}
  for i, s in ipairs(ns.CLASSIC_ONLY) do out[i] = { ns.CLASSIC[s[1]][2], ns.CLASSIC[s[2]][3] } end
  return out
end

-- The Forever preset is what Classic was until 6 Nov 2026: every dungeon, Classic's and Forever's new ones.
ns.PRESET_ORDER = { "forever", "classic", "short", "long", "scratch" }
ns.PRESETS = {
  forever = { title = L.PRESET_FOREVER, text = L.PRESET_FOREVER_TEXT, bands = foreverBands() },
  classic = { title = L.PRESET_CLASSIC, text = L.PRESET_CLASSIC_TEXT, bands = classicBands() },
  short = { title = L.PRESET_SHORT, text = L.PRESET_SHORT_TEXT, bands = { { 15, 19 }, { 19, 22 }, { 22, 25 }, { 25, 28 }, { 28, 31 }, { 31, 34 }, { 34, 37 }, { 37, 40 }, { 40, 43 }, { 43, 46 }, { 46, 49 }, { 49, 52 }, { 52, 55 }, { 55, 58 }, { 58, 60 } } },
  long = { title = L.PRESET_LONG, text = L.PRESET_LONG_TEXT, bands = { { 15, 20 }, { 20, 25 }, { 25, 30 }, { 30, 35 }, { 35, 40 }, { 40, 45 }, { 45, 50 }, { 50, 54 }, { 54, 58 }, { 58, 60 } } },
  scratch = { title = L.PRESET_SCRATCH, text = L.PRESET_SCRATCH_TEXT, bands = { { 15, 60 } } },
}

-- Is the dungeon in a preset for this faction's fellowships ("Alliance", "Horde"; anything else: both)? Ragefire
-- Chasm only for the Horde, Hall of Thanes and The Stockade only for the Alliance (ns.DUNGEON_FACTION).
function ns.ForFaction(key, faction)
  local only = ns.DUNGEON_FACTION[ns.BaseKey(key)]
  if not only or (faction ~= "Alliance" and faction ~= "Horde") then return true end
  return only == faction
end

-- Chapters and dungeon places for a preset, for a fellowship of a faction (default: this character's). Dungeons go
-- to the chapter that matches their best level; outside the Forever and Classic presets bridges become mandatory. The presets plan with the catalog's levels and chapters
-- (Data/Dungeons.lua), with the dungeons Blizzard has announced for WoW Forever (ns.FOREVER_SCHEDULE; "Build the
-- classic preset only with the dungeons and raids blizzard has announced", the owner, 4 Nov 2026), so a place only in
-- the game's files stays out. A journey keeps a placement the game later drops (its chapter then finishes on level
-- until the place is back).
-- Every preset but Start from scratch begins with the Prologue (27 Oct 2026): levels 1-15, no dungeons, done when
-- everyone reaches 15. Each chapter keeps its picture (art: the preset chapter's number, or "prologue"), so the
-- pictures do not move when chapters are added in front.
-- WoW Forever's own goals (U218, the owner, 15 Nov 2026: "mile stones to the journey that is unique to WoW forever such
-- as sleeping bag Touch etc."; picked "Optional goals", the bag in chapter III): Optional quest milestones in the
-- chapter of their level, in every preset but Start from scratch. The quest IDs are from Wowhead's WoW Forever pages
-- and the Warcraft Wiki; the library's later levels are a guess from Wowhead (to confirm in game).
-- WoW Forever's goals the chapters lack (by id, or by quest: one added by hand from Pick from your quests; the release
-- review of 17 Nov 2026), each with the number of the chapter of its level, or of its dungeon where the journey places
-- it (place: the journey's; a camp item's blueprint): { { g, i } }.
function ns.ForeverGoalsMissing(chapters, place)
  local have, quests, out = {}, {}, {}
  for _, c in ipairs(chapters) do
    for _, m in ipairs(c.milestones or {}) do
      have[m.id] = true
      if m.kind == "quest" then quests[tonumber(m.value) or m.value] = true end
    end
  end
  for _, g in ipairs(ns.FOREVER_GOALS) do
    if not have[g.id] and not (g.quest and quests[g.quest]) then
      local at = g.dungeon and place and place[g.dungeon]
      if at and chapters[at.ch] then
        out[#out + 1] = { g = g, i = at.ch }
      else
        for i, c in ipairs(chapters) do
          if g.level >= c.floor and g.level < c.cap then out[#out + 1] = { g = g, i = i }; break end
        end
      end
    end
  end
  return out
end
-- Adds them, Optional, and returns them: a new journey, and Journey Admin's Add WoW Forever's goals for one made
-- before them (the owner, 17 Nov 2026). pick (Journey Admin's list; the owner after the check of 27 Nov 2026: "select
-- which ones and where they should be placed in what chapter"): { [goal id] = chapter number }, only those, each in its
-- chapter; nil: all, each in the chapter of its level. A chapter with the most milestones (Rules/Milestones.lua) takes
-- no more: its goal stays in the list.
function ns.AddForeverGoals(chapters, faction, pick, place)
  local out, most = {}, ns.Milestones and ns.Milestones.MAX or 10
  for _, x in ipairs(ns.ForeverGoalsMissing(chapters, place)) do
    local g = x.g
    if pick then x.i = pick[g.id] end
    local c = x.i and chapters[x.i]
    if c and #(c.milestones or {}) < most then
      c.milestones = c.milestones or {}
      -- (A camp goal without a quest is a tick the Leader's addon makes when it is done: Fellowship/Camp.lua.)
      c.milestones[#c.milestones + 1] = { id = g.id, kind = g.quest and "quest" or "tick", value = g.quest,
        name = ns.ForeverGoalName(g, faction), req = false }
      out[#out + 1] = x
    end
  end
  return out
end
-- A goal's milestone name for a faction (the bag's note is in Westfall or in the Barrens). A camp item's: its name,
-- profession and skill, and where it is found.
function ns.ForeverGoalName(g, faction)
  local x = g.camp and ns.CAMP_BY_KEY[g.camp]
  if x and x.dungeon then
    local d = ns.Dungeon(x.dungeon)
    local prof = ns.PROF_BY_LINE[x.line or ns.PROF_LINE.COOK]
    return L.MS_CAMP_ITEM:format(L["CAMP_" .. x.key:upper()], L[prof[2]], x.skill or ns.CAMP_SKILL[x.tier], d and d[2] or x.dungeon)
  end
  return L[type(g.name) == "table" and (g.name[faction] or g.name.Alliance) or g.name]
end
ns.FOREVER_GOALS = {
  { id = "fbag", quest = 79976, level = 22, name = { Alliance = "MS_F_BAG_A", Horde = "MS_F_BAG_H" } }, -- This Must Be The Place
  { id = "ftorch", quest = 98372, level = 22, name = "MS_F_TORCH" }, -- An Unfortunate End
  { id = "flib", quest = 78150, level = 22, name = "MS_F_LIB" }, -- Friend of the Library
  { id = "flib2", quest = 79536, level = 35, name = "MS_F_LIB2" }, -- Greater Friend of the Library
  { id = "flib3", quest = 82208, level = 46, name = "MS_F_LIB2" }, -- Greater Friend of the Library (the third)
  -- Camping (U332, the owner, 27 Nov 2026: the camp items "should be part of the milestones. And where you find them").
  { id = "fcamp1", quest = 96606, level = 5, name = "MS_CAMP_FIRST" }, -- The Great Outdoors: sit at a Basic Campfire
  { id = "fcampb", level = 10, name = "MS_CAMP_BRING", camp = "bring" },
  { id = "fcampf", level = 16, name = "MS_CAMP_FULL", camp = "moment" },
}
-- The bigger campfires and every feature with a blueprint, each in the chapter of its dungeon (Data/Camp.lua; the Iron
-- Oven's item is not known, so its tick is by hand).
ns.CAMP_GOAL_BY_ID = {}
for _, x in ipairs(ns.CAMP_FIRES) do
  if x.dungeon then table.insert(ns.FOREVER_GOALS, { id = "fc" .. x.key, level = 60, camp = x.key, dungeon = x.dungeon }) end
end
for _, x in ipairs(ns.CAMP_FEATURES) do
  if x.dungeon then table.insert(ns.FOREVER_GOALS, { id = "fc" .. x.key, level = 60, camp = x.key, dungeon = x.dungeon }) end
end
for _, g in ipairs(ns.FOREVER_GOALS) do
  if g.camp then
    ns.CAMP_GOAL_BY_ID[g.id] = g
    -- (Its level, where the journey does not place its dungeon: the dungeon's best.)
    local d = g.dungeon and ns.Dungeon(g.dungeon)
    if d then g.level = math.floor((d[3] + d[4]) / 2) end
  end
end

function ns.BuildJourney(key, faction)
  local P = ns.PRESETS[key] and key or "forever"
  local preset = ns.PRESETS[P]
  faction = faction or (UnitFactionGroup and UnitFactionGroup("player"))
  local chapters = {}
  local off = P == "scratch" and 0 or 1
  -- Forever and Classic: the catalog's chapters (ns.CLASSIC), Classic's merged as ns.CLASSIC_ONLY says.
  local byChapter = P == "forever" and {} or nil
  if P == "classic" then
    byChapter = {}
    for i, s in ipairs(ns.CLASSIC_ONLY) do for c = s[1], s[2] do byChapter[c] = i end end
  elseif byChapter then
    for i = 1, #ns.CLASSIC do byChapter[i] = i end
  end
  -- (The Prologue in a quiet parchment brown; the chapters keep their colours.)
  if off == 1 then chapters[1] = { name = L.PROLOGUE_NAME, floor = 1, cap = 15, color = "9A8A6A", art = "prologue" } end
  for i, b in ipairs(preset.bands) do
    local name, art, color = P == "scratch" and L.JOURNEY_NAME or L.CHAPTER_N:format(i + off), i, (i - 1) % #ns.PALETTE + 1
    if P == "forever" then name = ns.CLASSIC[i][1] end
    if P == "classic" then
      -- A merged chapter keeps the picture and colour of the chapter whose dungeons it has (the last one).
      local s = ns.CLASSIC_ONLY[i]
      art, color = s[2], s[2]
      name = s.name or ns.CLASSIC[s[2]][1]
    end
    chapters[i + off] = { name = name, floor = b[1], cap = b[2], color = ns.PALETTE[color], art = art }
  end
  local place = {}
  for _, d in ipairs(ns.DUNGEONS) do
    local k, min, max, ch, role = d[1], d[3], d[4], d[5], d[6]
    local skip = ch == 0 or P == "scratch" or not ns.ForFaction(k, faction) or (P == "classic" and ns.FOREVER_OWN[k])
    if not skip then
      if byChapter and ns.DUNGEON_SPLITS[k] then
        -- One dungeon over several chapters, each with its part of the bosses (Blackrock Depths: XII and XIII).
        for i, part in ipairs(ns.DUNGEON_SPLITS[k]) do
          place[ns.PartKey(k, i)] = { ch = byChapter[part.ch] + off, role = role, bosses = ns.Journey.SplitTokens(k, i) }
        end
      elseif byChapter then
        place[k] = { ch = byChapter[ch] + off, role = role }
      else
        local mid = (min + max) / 2
        local idx = #chapters
        for i = 1 + off, #chapters do
          local c = chapters[i]
          if mid >= c.floor and mid < c.cap then idx = i; break end
        end
        place[k] = { ch = idx, role = role == "b" and "m" or role }
      end
    end
  end
  -- A chapter with dungeons but none mandatory makes them mandatory (Classic's Razorfen Kraul, alone in its chapter).
  if P == "classic" then
    local hasMust = {}
    for _, p in pairs(place) do if p.role == "m" then hasMust[p.ch] = true end end
    for _, p in pairs(place) do if not hasMust[p.ch] then p.role = "m" end end
  end
  if P ~= "scratch" then ns.AddForeverGoals(chapters, faction, nil, place) end
  return { chapters = chapters, place = place }
end
