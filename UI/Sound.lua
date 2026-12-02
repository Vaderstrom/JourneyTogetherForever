-- Sounds (M20): the game's own book and button sounds, so the book feels like the spellbook. Settings → Sounds turns
-- them off. ns.Sound("open" | "close" | "page" | "choose" | "fill" | "ring" | "bell").
local _, ns = ...

-- SOUNDKIT names, with their numbers for clients without the table.
local KIT = {
  open = { "IG_SPELLBOOK_OPEN", 829 },
  close = { "IG_SPELLBOOK_CLOSE", 830 },
  page = { "IG_ABILITY_PAGE_TURN", 836 },
  choose = { "IG_MAINMENU_OPTION_CHECKBOX_ON", 856 },
  fill = { "U_CHAT_SCROLL_BUTTON", 1115 }, -- a name filled in as you type (the soft click of the game's lists)
  ring = { "UI_EPICLOOT_TOAST", 31578 }, -- the Ring passes on (a soft shimmer, the game's epic loot toast)
  -- By the fire (U333): a challenge as the game's invite, the start and the countdown as a battleground's, a die or
  -- a card landing as a coin, the win as the epic loot toast, a loss as a failed quest.
  challenge = { "IG_PLAYER_INVITE", 880 }, start = { "UI_BATTLEGROUND_COUNTDOWN_FINISHED", 25478 },
  count = { "UI_BATTLEGROUND_COUNTDOWN_TIMER", 25477 }, land = { "LOOT_WINDOW_COIN_SOUND", 120 },
  win = { "UI_EPICLOOT_TOAST", 31578 }, lose = { "IG_QUEST_FAILED", 847 },
}

-- The bell for the Fallen (SPEC §9): the toll of the fellowship's side, the game's own BellTollAlliance and
-- BellTollHorde (file numbers: the game has no SOUNDKIT name for them).
local BELL = { Alliance = 566564, Horde = 565853 }
ns.BELL = BELL

-- Plays a sound; true when the game says it plays. ns.lastSound: the last one asked for (the self-test reads it).
function ns.Sound(name)
  if not ns.Settings.data or ns.Settings:Get("sounds") == false then return false end
  ns.lastSound = name
  if name == "bell" then
    if not PlaySoundFile then return false end
    local f = ns.Fellowship and ns.Fellowship:Current()
    local side = (f and f.faction) or (UnitFactionGroup and UnitFactionGroup("player"))
    return PlaySoundFile(BELL[side] or BELL.Alliance, "SFX") and true or false
  end
  local s = KIT[name]
  if not s or not PlaySound then return false end
  local id = SOUNDKIT and SOUNDKIT[s[1]] or s[2]
  PlaySound(id, "SFX")
  return true
end
