-- /jtf commands (SPEC §4.14).
local _, ns = ...
local L = ns.L
local W = ns.Window

ns.COMMANDS = {
  { "/jtf", L.CMD_TOGGLE }, { "/jtf chapter", L.CMD_CHAPTER }, { "/jtf adventurers", L.CMD_HEROES },
  { "/jtf quests", L.CMD_QUESTS }, { "/jtf photo", L.CMD_PHOTO }, { "/jtf settings", L.CMD_SETTINGS },
}
-- In the help only (Settings' list of commands has no room for it; What's New shows by itself after an update).
ns.COMMAND_NEWS = { "/jtf news", L.CMD_NEWS }
ns.COMMAND_COMPANY = { "/jtf company", L.CMD_COMPANY } -- Up for company on or off (U274; in the help only, too)
-- Command word -> page. Members are called Adventurers since 27 Oct 2026; "heroes" and "companions" still work.
local PAGES = { chapter = "chapter", heroes = "heroes", companions = "heroes", adventurers = "heroes", quests = "quests" }

-- The copy that stays off (Core/Init.lua) leaves /jtf to the one that runs.
if ns.off then return end
SLASH_JOURNEYTOGETHERFOREVER1 = "/jtf"
-- The key binding's texts in Key Bindings (Bindings.xml, U107): the game reads them as globals by these names.
BINDING_HEADER_JOURNEYTOGETHERFOREVER = L.BIND_HEADER
BINDING_NAME_JOURNEYTOGETHERFOREVER_OPEN = L.BIND_OPEN

-- Shift+J by default (the owner, 10 Nov 2026), once per set of key bindings (the account's, or this character's when it
-- keeps its own) and only while the game has nothing on it: a key the player gave the book, or took from it, stays
-- theirs. A few seconds after login, when the game's own bindings are surely loaded; never in combat (tried again at
-- the next login).
ns.DEFAULT_KEY = "SHIFT-J"
function ns.GiveDefaultKey()
  if not (SetBinding and GetCurrentBindingSet) or InCombatLockdown() then return false end
  local set = GetCurrentBindingSet()
  local db = set == 2 and ns.char or ns.db
  if db.keyGiven then return false end
  db.keyGiven = true
  if GetBindingKey("JOURNEYTOGETHERFOREVER_OPEN") or (GetBindingAction(ns.DEFAULT_KEY) or "") ~= "" then return false end
  if not SetBinding(ns.DEFAULT_KEY, "JOURNEYTOGETHERFOREVER_OPEN") then return false end
  SaveBindings(set)
  return true
end
ns:On("LOGIN", function() C_Timer.After(5, ns.GiveDefaultKey) end)
SlashCmdList.JOURNEYTOGETHERFOREVER = function(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
  cmd = cmd:lower()
  if cmd == "" then W:Toggle()
  elseif PAGES[cmd] then W:Open(PAGES[cmd]) -- shows the start page when that page is not yours
  elseif cmd == "settings" then W:OpenSettings()
  -- The key binding: the book at the page Settings chose, or closed when it is open; not in the help.
  elseif cmd == "key" then
    if W:IsOpen() then W:Toggle() else W:Open(ns.Settings:Get("keyPage")) end
  elseif cmd == "photo" then ns.Photo:Open()
  elseif cmd == "news" then ns.News:Open()
  elseif cmd == "company" then
    local T = ns.Together
    local want = not T.company
    local now = T:SetCompany(want)
    ns:Print(want and not now and L.COMPANY_CANNOT or (now and L.COMPANY_NOW_ON or L.COMPANY_NOW_OFF), true)
  elseif cmd == "debug" and ns.Dev then ns.Dev:Command(rest)
  elseif cmd == "check" and ns.Check then ns.Check:Run(rest)
  elseif cmd == "perf" and ns.Dev then ns.Dev:Perf() -- the performance report (Dev/Debug.lua, U70); not in the help
  elseif cmd == "tests" and ns.Manual then ns.Manual:Command(rest)
  elseif cmd == "selftest" and ns.SelfTest then ns.SelfTest:Run(rest:lower())
  elseif cmd == "tour" and ns.Tour then ns.Tour:Run(rest:lower())
  elseif cmd == "brand" and ns.Tour then ns.Tour:Brand() -- the README's pictures (Dev/Tour.lua); not in the help
  elseif cmd == "lab" and ns.Lab then ns.Lab:Toggle() -- the developer's test lab (Dev/Lab.lua); not in the help
  else
    for _, c in ipairs(ns.COMMANDS) do ns:Print(c[1] .. "  -  " .. c[2], true) end
    ns:Print(ns.COMMAND_NEWS[1] .. "  -  " .. ns.COMMAND_NEWS[2], true)
    ns:Print(ns.COMMAND_COMPANY[1] .. "  -  " .. ns.COMMAND_COMPANY[2], true)
  end
end
