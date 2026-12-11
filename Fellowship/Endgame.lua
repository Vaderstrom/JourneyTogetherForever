-- The Endgame (SPEC §2, M18): after the journey, the classic raids (Data/Dungeons.lua, ns.RAIDS). Its big banner
-- comes when the last chapter is complete, and only then (29 Oct 2026: everyone at level 60 no longer opens it; a
-- fellowship of level 70s on retail got the banner in its second chapter). A raid opens for each Adventurer on their
-- own (U373, the owner's grilling of 6 Dec 2026): once they can start its attunement, or reach its level when it has
-- none, or their journey is complete; and on its date. Then the Raids page shows it with who is attuned, boss
-- progress and clears; raid kills count like dungeon kills (Fellowship/Clears.lua), with the same "Heroes needed for
-- a run" (the rest of the raid can be anyone).
local _, ns = ...
local L = ns.L
local F, J = ns.Fellowship, ns.Journey
local E = {}
ns.Endgame = E

function E:Open(f)
  return f ~= nil and J:CurrentIndex(f) > #f.journey.chapters
end

-- Is name's journey complete? (Own pace: their own last chapter, U375.)
function E:DoneFor(f, name)
  if J:OwnPace(f) then return J:ChapterOf(f, name) > #f.journey.chapters end
  return self:Open(f)
end

-- The attunement that opens raid r for this fellowship's side, or nil (Zul'Gurub, Ahn'Qiraj, WoW Forever's own).
function E:Attunement(f, r)
  if not r[5] then return nil end
  for _, a in ipairs(ns.QuestLists:Attunements(f)) do
    if a.key == r[5] and a.kind == "raid" then return a end
  end
end

-- Why raid r is not open for name yet, whatever its date: "Attunement from level 55", "Opens at level 60"; nil when
-- it is (U373: they can start its attunement, or reach its level with none, or their journey is complete).
function E:Why(f, r, name)
  if self:DoneFor(f, name) then return nil end
  local a = self:Attunement(f, r)
  if a then return not ns.QuestLists:CanStart(f, a, name) and L.RAID_WHY_ATTUNE:format(a.level or 1) or nil end
  return ns.QuestLists.LevelOf(f, name) < r[3] and L.RAID_WHY_LEVEL:format(r[3]) or nil
end

-- Is raid key open for name: its date has come and nothing in E:Why holds them back?
function E:OpenFor(f, key, name)
  local r = ns.Raid(key)
  return r ~= nil and ns.IsOpen(key, f) and not self:Why(f, r, name)
end

-- Do kills in key count for this fellowship? A dungeon of its journey, or a raid open for name, the Adventurer whose
-- addon reports the kill (U373); with no name, open for any of its counted Adventurers (not a Friend's or a
-- Fallen's level: the release review of 3.2.0).
function E:Tracked(f, key, name)
  if f.journey.place[key] then return true end
  if name then return self:OpenFor(f, key, name) end
  for n in pairs(f.members) do if not J:Uncounted(f, n) and self:OpenFor(f, key, n) then return true end end
  return false
end

-- What every copy knows alike about key: a dungeon of the journey, or a raid whose day has come. A Leader's mark and
-- a copy's kills are judged by it, never by levels and attunements a copy may hold older (the reporter's addon judged
-- those, E:Tracked with its name; the release review of 3.2.0).
function E:Shared(f, key)
  return f.journey.place[key] ~= nil or (ns.Raid(key) ~= nil and ns.IsOpen(key, f))
end

-- The first raid open for name (the Raids page opens at it and comes into the sidebar with it), or nil.
function E:FirstOpen(f, name)
  for _, r in ipairs(ns.RAIDS) do if self:OpenFor(f, r[1], name) then return r[1] end end
end

-- Does this Hero have what the raid needs? (true when it needs no attunement.)
function E:Attuned(f, raid, name)
  local a = self:Attunement(f, raid)
  return not a or ns.QuestLists:Progress(f, a, name).done
end

-- { attuned = { names }, missing = { names } } among the counted Heroes (this character first).
function E:AttuneStatus(f, raid)
  local out = { attuned = {}, missing = {} }
  for _, name in ipairs(J:Counted(f)) do
    table.insert(self:Attuned(f, raid, name) and out.attuned or out.missing, name)
  end
  return out
end

-- Per boss: { name, have (Heroes who killed it), of (counted) }.
function E:BossProgress(f, key)
  local counted, out, killed = J:Counted(f), {}, {}
  for i, name in ipairs(counted) do killed[i] = ns.Clears:Killed(f, key, name) end
  for _, b in ipairs(ns.Clears:Bosses(key)) do
    local have = 0
    for i in ipairs(counted) do if killed[i][b.tok] then have = have + 1 end end
    out[#out + 1] = { name = b.name, have = have, of = #counted }
  end
  return out
end

-- Find group for a raid: every online Hero who has not cleared it. A raid needs a raid group: in a party it is made
-- a raid first; alone, the first four are invited and a click again (once someone has joined) invites the rest.
function E:FindGroup(f, key)
  local who, list = J:ClearedBy(f, key), {}
  for _, name in ipairs(ns.Together:Online(f)) do
    if not who[name] and not J:Away(f, name) then list[#list + 1] = name end
  end
  local r = ns.Raid(key)
  if #list == 0 then
    ns:Toast(nil, L.FIND_GROUP, L.FIND_NOBODY:format(r and r[2] or key))
    return list
  end
  local inRaid = IsInRaid and IsInRaid()
  local inParty = not inRaid and IsInGroup and IsInGroup()
  if inParty then
    local convert = (C_PartyInfo and C_PartyInfo.ConvertToRaid) or ConvertToRaid
    if convert then convert(); inRaid = true end
  end
  if not inRaid and #list > 4 then
    local first = {}
    for i = 1, 4 do first[i] = list[i] end
    ns.Together:Invite(first)
    ns:Toast(nil, L.FIND_GROUP, L.RAID_INVITE_MORE:format(#list - 4))
    return first
  end
  ns.Together:Invite(list)
  return list
end

-- The first time the Endgame is open for this character's fellowship: a big moment.
function E:Check()
  local f = F:Current()
  if not f or not self:Open(f) then return end
  ns.char.endgameSeen = type(ns.char.endgameSeen) == "table" and ns.char.endgameSeen or {}
  if ns.char.endgameSeen[f.id] then return end
  ns.char.endgameSeen[f.id] = time()
  -- After the "journey complete" banner (a big one stays about seven seconds), not over it.
  ns.After(self.TOAST_AFTER, function() ns:Toast("journey", L.TOAST_ENDGAME, L.TOAST_ENDGAME_TEXT) end)
end
E.TOAST_AFTER = 8

ns:On("FELLOWSHIP", function() E:Check() end)
ns:On("HEROES", function() E:Check() end)
