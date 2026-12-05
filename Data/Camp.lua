-- WoW Forever's camps and the game's professions (U322, U325, U328-U332). The camp facts are docs/ARCHITECTURE.md's
-- (WoW Forever, camping: researched 27 Nov 2026, IDs to confirm in game; /jtf check probe prints what the game says).
-- A tier-2 or tier-3 feature's profession follows the research's order (the tier-1 features' order); to confirm too.
local _, ns = ...

-- Skill lines (GetProfessionInfo's seventh value, the CRAFTS lists' keys).
local P = { ALCH = 171, BS = 164, ENCH = 333, ENG = 202, HERB = 182, LW = 165, MINE = 186, SKIN = 393, TAILOR = 197,
  AID = 129, FISH = 356, COOK = 185 }
ns.PROF_LINE = P

-- Every profession of WoW Forever: its line, its name's key and its icon (the game's), by name.
ns.PROFESSIONS = {
  { P.ALCH, "PROF_ALCHEMY", "Interface\\Icons\\Trade_Alchemy" },
  { P.BS, "PROF_BLACKSMITHING", "Interface\\Icons\\Trade_BlackSmithing" },
  { P.COOK, "PROF_COOKING", "Interface\\Icons\\INV_Misc_Food_15" },
  { P.ENCH, "PROF_ENCHANTING", "Interface\\Icons\\Trade_Engraving" },
  { P.ENG, "PROF_ENGINEERING", "Interface\\Icons\\Trade_Engineering" },
  { P.AID, "PROF_FIRST_AID", "Interface\\Icons\\Spell_Holy_SealOfSacrifice" },
  { P.FISH, "PROF_FISHING", "Interface\\Icons\\Trade_Fishing" },
  { P.HERB, "PROF_HERBALISM", "Interface\\Icons\\Trade_Herbalism" },
  { P.LW, "PROF_LEATHERWORKING", "Interface\\Icons\\Trade_LeatherWorking" },
  { P.MINE, "PROF_MINING", "Interface\\Icons\\Trade_Mining" },
  { P.SKIN, "PROF_SKINNING", "Interface\\Icons\\INV_Misc_Pelt_Wolf_01" },
  { P.TAILOR, "PROF_TAILORING", "Interface\\Icons\\Trade_Tailoring" },
}
ns.PROF_BY_LINE = {}
for _, p in ipairs(ns.PROFESSIONS) do ns.PROF_BY_LINE[p[1]] = p end

-- Which profession makes an item nobody in the fellowship makes, from the game's item class and subclass
-- (C_Item.GetItemInfoInstant), so the card can say "Nobody has Alchemy" (U322). Only the classes one profession makes:
-- a guess, never a recipe list. { [class] = { [subclass] = line } }
ns.PROF_OF_CLASS = {
  [0] = { [1] = P.ALCH, [2] = P.ALCH, [3] = P.ALCH, [5] = P.COOK, [7] = P.AID, [0] = P.ENG }, -- potions, elixirs, flasks, food, bandages, devices
  [4] = { [1] = P.TAILOR, [2] = P.LW, [4] = P.BS }, -- cloth, leather, plate
  [7] = { [1] = P.ENG, [5] = P.TAILOR, [12] = P.ENCH }, -- parts, cloth (bolts), enchanting
}
-- Raw materials (Ask a gatherer, U326): the trade goods a gathering profession brings. { [subclass] = line }
ns.GATHERED = { [7] = P.MINE, [9] = P.HERB, [6] = P.SKIN } -- metal and stone, herbs, leather

-- The campfires (Cooking): key, the kit's item, its places, the Cooking skill, the spell that lights it, and where its
-- blueprint is found (boss, dungeon key).
ns.CAMP_FIRES = {
  { key = "fire3", item = 279981, places = 3, skill = 1, spell = 1307227 },
  { key = "fire5", item = 279961, places = 5, skill = 90, spell = 1307252, boss = "Lord Serpentis", dungeon = "wc" },
  { key = "fire10", item = 279974, places = 10, skill = 200, spell = 1307237, boss = "Slavecrusher Grox", dungeon = "krol" },
}

-- The camp features: key, item, profession, tier (1: skill 20, from a Camping 101 quest or the trainer; 2: 140 and 3:
-- 300, a dungeon boss's blueprint), its buff's aura where it is known, the tier-1 feature it is placed over, and the
-- blueprint's boss and dungeon. A feature with no item found yet has none (it cannot be told from the recipes).
ns.CAMP_FEATURES = {
  { key = "manawell", item = 279956, line = P.ALCH, tier = 1, aura = 1230587 },
  { key = "wheel", item = 279944, line = P.BS, tier = 1 },
  { key = "lute", item = 279976, line = P.ENCH, tier = 1, aura = 1230653 },
  { key = "reagentbot", item = 279950, line = P.ENG, tier = 1 },
  { key = "candle", item = 279962, line = P.HERB, tier = 1, aura = 1229513 },
  { key = "tent", item = 279978, line = P.LW, tier = 1, aura = 1229451 },
  { key = "lodestone", item = 279960, line = P.MINE, tier = 1, aura = 1230164 },
  { key = "chair", item = 279979, line = P.SKIN, tier = 1, aura = 1229519 },
  { key = "banner", item = 279972, line = P.TAILOR, tier = 1, aura = 1229718 }, -- (the Horde's; the Alliance's not found)
  { key = "aidkit", item = 279968, line = P.AID, tier = 1, aura = 1230124 },
  { key = "fishbowl", item = 279967, line = P.FISH, tier = 1, aura = 1230098 },
  { key = "fermenter", item = 279970, line = P.ALCH, tier = 2, over = "manawell", boss = "Rath'mael", dungeon = "rol" },
  { key = "alchlab", item = 279990, line = P.ALCH, tier = 3, over = "manawell", boss = "Ras Frostwhisper", dungeon = "scholo" },
  { key = "anvil", item = 279988, line = P.BS, tier = 2, over = "wheel", boss = "Gilnid", dungeon = "dm" },
  { key = "masterforge", item = 279955, line = P.BS, tier = 3, over = "wheel", boss = "Golem Lord Argelmach", dungeon = "brd" },
  { key = "salvager", item = 279985, line = P.ENCH, tier = 2, over = "lute", boss = "Charlga Razorflank", dungeon = "rfk" },
  { key = "arcaneforge", item = 279987, line = P.ENCH, tier = 3, over = "lute", boss = "Nanaya", dungeon = "shaper" },
  { key = "repairbot", item = 279949, line = P.ENG, tier = 2, over = "reagentbot", boss = "Sneed", dungeon = "dm" },
  { key = "workbench", item = 279989, line = P.ENG, tier = 3, over = "reagentbot", boss = "Ezra Grimm", dungeon = "strat" },
  { key = "greenhouse", item = 279964, line = P.HERB, tier = 2, over = "candle", boss = "Shadetooth", dungeon = "exc" },
  { key = "hybridizer", item = 279947, line = P.HERB, tier = 3, over = "candle", boss = "Tendris Warpwood", dungeon = "dmw" },
  { key = "tanning", item = 279941, line = P.LW, tier = 2, over = "tent", boss = "Razorclaw the Butcher", dungeon = "sfk" },
  { key = "sewing", item = 279945, line = P.LW, tier = 3, over = "tent", boss = "Vectus", dungeon = "scholo" },
  { key = "rockgarden", item = 279948, line = P.MINE, tier = 2, over = "lodestone", boss = "Relic Guardian", dungeon = "exc" },
  { key = "foundry", item = 279952, line = P.MINE, tier = 3, over = "lodestone", boss = "Ambassador Flamelash", dungeon = "brd" },
  { key = "fieldguide", item = 279969, line = P.SKIN, tier = 2, over = "chair", boss = "Lady Anacondra", dungeon = "wc" },
  { key = "trapper", item = 279938, line = P.SKIN, tier = 3, over = "chair", boss = "The Beast", dungeon = "ubrs" },
  { key = "spinning", item = 279943, line = P.TAILOR, tier = 2, over = "banner", boss = "Unstable Sentinel", dungeon = "dal" },
  { key = "loom", item = 279959, line = P.TAILOR, tier = 3, over = "banner", boss = "Baroness Anastari", dungeon = "strat" },
  { key = "toxin", item = 279940, line = P.AID, tier = 2, over = "aidkit", boss = "Commander Springvale", dungeon = "sfk" },
  { key = "plaguelab", item = 279951, line = P.AID, tier = 3, over = "aidkit", boss = "Doctor Theolen Krastinov", dungeon = "scholo" },
  { key = "fishrack", item = 279965, line = P.FISH, tier = 2, over = "fishbowl", boss = "Gelihast", dungeon = "bfd" },
  { key = "fishhut", item = 279966, line = P.FISH, tier = 3, over = "fishbowl", boss = "Jammal'an the Prophet", dungeon = "st" },
  { key = "feast", item = 279957, line = P.COOK, tier = 2, boss = "Cookie", dungeon = "dm" },
  { key = "oven", line = P.COOK, tier = 3, boss = "Quartermaster Zigris", dungeon = "lbrs" }, -- (its item not found)
}
ns.CAMP_SKILL = { 20, 140, 300 } -- the skill each tier needs
ns.CAMP_BY_KEY = {}
for _, x in ipairs(ns.CAMP_FIRES) do ns.CAMP_BY_KEY[x.key] = x end
for _, x in ipairs(ns.CAMP_FEATURES) do ns.CAMP_BY_KEY[x.key] = x end

-- By a campfire now: Welcoming Campfire (the sit timer) or Campfire (15 yards). Camp Benefits comes once you have sat a
-- minute and stays an hour after you walk away, so it never says you are at a fire.
ns.CAMP_NEAR_AURAS = { 1229739, 1229736 }
-- Campfire Nearby (passive, 100 yards): keeps me at the fire I sat down at while the two above come and go, never a
-- reason to sit down (Fs:Check).
ns.CAMP_STAY_AURAS = { 1283391 }
ns.CAMP_BENEFITS = 1229741
