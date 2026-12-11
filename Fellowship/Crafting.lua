-- Crafting & trade (U276, SPEC §4.9b; the owner's grilling of 20 Nov 2026): what the fellowship can make, and what its
-- Adventurers need. Trade is the I need list: no bag or bank lists, and nothing goes to Discord.
--   prof    in STATE: my professions and their skill, { { id = skill line, n = name, s = skill } }, always (as levels)
--   needs   in STATE: my open asks (I need), at most MAX_NEEDS: { { i = item ID, t = when, n = its name } }. t is the
--           server's clock (GetServerTime, the same for everyone): the ask's id with my name, and the list's order.
--   made    in STATE: the asks I made for others, { [asker] = { t, ... } }. Everyone hides them at once; the asker drops
--           them when they hear it, also when they were offline (it goes with my state, which is passed on), and I
--           forget them once the ask is gone.
--   CRAFTS  what I can make: the items of the recipes I know, by profession, { [skill line] = { item ID } }, read when
--           I open my profession window (the game gives the list only then) and when I learn a recipe. Counted like
--           gear (cseq): sent to the others when it changes, and at HELLO and HI (which carry cq, the counts) whoever
--           has newer ones sends them, one message per Adventurer.
--   onit    in STATE: the asks I am on (U323), { { a = asker, t = the ask's t, at = when, the server's clock } }; the
--           first On it wins. Gone with the ask (Made, Remove), when I take it back, or after ON_IT_DAYS.
--   fa      in STATE: what I can tell of the open asks of others (U322, U324): each ask's item I make or have not
--           learned yet, { { i = item, m = { { item, count } } (its reagents), u = true (not learned), l = skill line,
--           s = the skill it needs, w = where it comes from (t trainer, v vendor, d drop, q quest) } }, at most MAX_FOR.
--           From my own window, kept per character: ns.char.unlearned { [line] = { [item] = { s, w } } } and
--           ns.char.reagents { [item] = { { item, count } } }.
-- Each state field is kept when a state passed on by an older addon leaves it out (it knows no such field).
local _, ns = ...
local L = ns.L
local F, Comm, Hr = ns.Fellowship, ns.Comm, ns.Hero
-- (MAX_CRAFTS: what we take of another's list. Two professions at their most, with cooking and first aid, are about
-- 500 items; a list past it would lose a profession's tail.)
-- shortcut: MAX_FOR, the 10 newest asks I can make or learn (fa goes with every state); an older ask's card then
-- leaves me out as one who could learn it. Raise it if fellowships keep more open asks.
local C = { MAX_NEEDS = 10, MAX_CRAFTS = 800, MAX_PROF = 6, MAX_NAME = 60, SEND_AFTER = 3, LOAD_WAIT = 10,
  MAX_FOR = 10, MAX_MATS = 6, MAX_ONIT = 10, ON_IT_DAYS = 7 }
ns.Crafting = C

local function fallen(f, name) return f.falls ~= nil and ns.Challenges:Fallen(f, name) ~= nil end
local DAY = 86400
-- The character I play, in its own fellowship (not one I watch, nor the tour's sample): only then are asks mine.
local function playing(f) return f ~= nil and f == F:Current() and ns.Me() == ns.Self() and not f.sample and not f.solo end

---------------------------------------------------------------------------
-- Mine
---------------------------------------------------------------------------
function C.MyProfessions()
  local out = {}
  if not (GetProfessions and GetProfessionInfo) then return out end
  -- (Two professions, then archaeology, fishing and cooking; any of them may be missing.)
  local list = { GetProfessions() }
  for k = 1, C.MAX_PROF do
    if list[k] then
      local name, _, skill, _, _, _, line = GetProfessionInfo(list[k])
      if type(name) == "string" and tonumber(skill) and tonumber(line) then
        out[#out + 1] = { id = tonumber(line), n = name, s = tonumber(skill) }
      end
    end
  end
  return out
end

local function store(key, f)
  ns.char[key] = ns.char[key] or {}
  ns.char[key][f.id] = ns.char[key][f.id] or {}
  return ns.char[key][f.id]
end

-- My open asks in f (what goes out with my state): a list, never nil outside one's own journey.
function C:MyNeeds(f)
  if not f or f.solo then return nil end
  return store("needs", f)
end

-- The asks I made for others, without those their asker has dropped since: what goes out with my state.
function C:MyMade(f)
  if not f or f.solo then return nil end
  local all = store("made", f)
  for asker, list in pairs(all) do
    local open, h = {}, Hr:Get(f, asker)
    for _, n in ipairs(h and h.needs or {}) do open[n.t] = true end
    for k = #list, 1, -1 do if not open[list[k]] then table.remove(list, k) end end
    if #list == 0 then all[asker] = nil end
  end
  return all
end

-- An item the game has not loaded is asked for once a session. ITEMS goes out as each answer comes, and once more when
-- the wait ends: a name not come LOAD_WAIT seconds after it was asked never will (the review of 26 Nov 2026: one the
-- game never answered kept every search saying the names were loading). GetTime, this PC's clock, against itself.
C.asked = {}
local function waited()
  local left = C.due - GetTime()
  if left > 0 then return ns.After(left, waited) end
  C.due = nil
  ns:Fire("ITEMS")
end
local function requestItem(id)
  if C.asked[id] or not (C_Item and C_Item.RequestLoadItemDataByID) then return end
  C.asked[id] = GetTime()
  C_Item.RequestLoadItemDataByID(id)
  if not C.due then ns.After(C.LOAD_WAIT, waited) end
  C.due = GetTime() + C.LOAD_WAIT
end
-- True while the game may still send id's name.
function C.Loading(id) return C.asked[id] ~= nil and GetTime() - C.asked[id] < C.LOAD_WAIT end
ns:RegisterEvent("GET_ITEM_INFO_RECEIVED", function(_, id) if C.asked[id] then ns:Fire("ITEMS") end end)
local function itemName(id)
  local name = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)
  if type(name) ~= "string" then requestItem(id) end
  return type(name) == "string" and name or nil
end
C.ItemName = itemName

-- I need: id (an item), name (its name, when the game has not loaded it). false when there are MAX_NEEDS already or
-- the item is asked for already.
function C:Add(id, name)
  local f = F:Current()
  id = tonumber(id)
  if not (id and playing(f)) then return false end
  local list = self:MyNeeds(f)
  if #list >= self.MAX_NEEDS then return false end
  local top = 0
  for _, n in ipairs(list) do
    if n.i == id then return false end
    top = math.max(top, n.t)
  end
  name = itemName(id) or name
  list[#list + 1] = { i = id, t = math.max(GetServerTime(), top + 1), n = type(name) == "string" and name:sub(1, self.MAX_NAME) or nil }
  Hr:SendState()
  return true
end

-- Takes my ask t off the list (Remove, or Made on my own).
function C:Remove(t)
  local f = F:Current()
  if not playing(f) then return false end
  local list = self:MyNeeds(f)
  for k = #list, 1, -1 do
    if list[k].t == t then
      table.remove(list, k)
      Hr:SendState()
      return true
    end
  end
  return false
end

-- Made: asker's ask t. My own is taken off; another's goes with my state, so everyone hides it and the asker drops it.
function C:Made(asker, t)
  local f = F:Current()
  if not playing(f) then return false end
  if asker == ns.Self() then return self:Remove(t) end
  local all = store("made", f)
  all[asker] = all[asker] or {}
  for _, x in ipairs(all[asker]) do if x == t then return false end end
  table.insert(all[asker], t)
  Hr:SendState()
  return true
end

---------------------------------------------------------------------------
-- From the others (Hero:Store)
---------------------------------------------------------------------------
local function cleanProf(v)
  if type(v) ~= "table" then return nil end
  local out = {}
  for _, p in ipairs(v) do
    if #out < C.MAX_PROF and type(p) == "table" and tonumber(p.id) and type(p.n) == "string" and tonumber(p.s) then
      out[#out + 1] = { id = tonumber(p.id), n = p.n:sub(1, 40), s = tonumber(p.s) }
    end
  end
  return out
end

local function cleanNeeds(v)
  if type(v) ~= "table" then return nil end
  local out = {}
  for _, n in ipairs(v) do
    if #out < C.MAX_NEEDS and type(n) == "table" and tonumber(n.i) and tonumber(n.t) then
      out[#out + 1] = { i = tonumber(n.i), t = tonumber(n.t), n = type(n.n) == "string" and n.n:sub(1, C.MAX_NAME) or nil }
    end
  end
  return out
end

local function cleanMade(v)
  if type(v) ~= "table" then return nil end
  local out = {}
  for asker, list in pairs(v) do
    if type(asker) == "string" and type(list) == "table" then
      local ts = {}
      for _, t in ipairs(list) do if #ts < C.MAX_NEEDS and tonumber(t) then ts[#ts + 1] = tonumber(t) end end
      out[asker] = ts
    end
  end
  return out
end

-- What I can make: { [item ID] = true }.
function C:Makes(f, name)
  local h, out = Hr:Get(f, name), {}
  for _, ids in pairs(h and h.crafts or {}) do for _, id in ipairs(ids) do out[id] = true end end
  return out
end

local function cleanOnIt(v)
  if type(v) ~= "table" then return nil end
  local out = {}
  for _, x in ipairs(v) do
    if #out < C.MAX_ONIT and type(x) == "table" and type(x.a) == "string" and tonumber(x.t) and tonumber(x.at) then
      out[#out + 1] = { a = x.a, t = tonumber(x.t), at = tonumber(x.at) }
    end
  end
  return out
end

local function cleanMats(v)
  if type(v) ~= "table" then return nil end
  local out = {}
  for _, m in ipairs(v) do
    if #out < C.MAX_MATS and type(m) == "table" and tonumber(m[1]) and tonumber(m[2]) then out[#out + 1] = { tonumber(m[1]), tonumber(m[2]) } end
  end
  return #out > 0 and out or nil
end

local SOURCE = { t = true, v = true, d = true, q = true }
local function cleanFor(v)
  if type(v) ~= "table" then return nil end
  local out = {}
  for _, x in ipairs(v) do
    if #out < C.MAX_FOR and type(x) == "table" and tonumber(x.i) then
      out[#out + 1] = { i = tonumber(x.i), m = cleanMats(x.m), u = x.u == true or nil, l = tonumber(x.l), s = tonumber(x.s),
        w = SOURCE[x.w] and x.w or nil }
    end
  end
  return out
end

function C:Store(f, name, h, s, relayed)
  if s.prof ~= nil or not relayed then h.prof = cleanProf(s.prof) end
  if s.fa ~= nil or not relayed then h.fa = cleanFor(s.fa) end
  if s.onit ~= nil or not relayed then
    h.onit = cleanOnIt(s.onit)
    if name ~= ns.Self() then self:HeardOnIt(f, name, h.onit) end
  end
  if s.made ~= nil or not relayed then
    h.made = cleanMade(s.made)
    -- (Only the fellowship's askers: a list that names others is cut to them.)
    for asker in pairs(h.made or {}) do if not f.members[asker] then h.made[asker] = nil end end
  end
  if s.needs ~= nil or not relayed then
    local old = h.needs
    h.needs = cleanNeeds(s.needs)
    if name ~= ns.Self() then self:Heard(f, name, old, h.needs) end
  end
  if name ~= ns.Self() and h.made and h.made[ns.Self()] then self:Done(f, h.made[ns.Self()]) end
end

-- The gathering profession that brings a raw material (Ask a gatherer, U326: ore and stone, herbs, leather), or nil.
function C.Gatherer(id)
  local CI = C_Item
  if not (CI and CI.GetItemInfoInstant) then return nil end
  local _, _, _, _, _, class, sub = CI.GetItemInfoInstant(id)
  return class == 7 and ns.GATHERED[sub] or nil
end

-- The profession that makes an item, by its class (a guess: only the classes one profession makes), or nil.
function C.MadeWith(id)
  local CI = C_Item
  if not (CI and CI.GetItemInfoInstant) then return nil end
  local _, _, _, _, _, class, sub = CI.GetItemInfoInstant(id)
  return ns.PROF_OF_CLASS[class] and ns.PROF_OF_CLASS[class][sub] or nil
end

local function hasLine(h, line)
  for _, p in ipairs(h and h.prof or {}) do if p.id == line then return p end end
end

local function linkOf(id, name)
  local link = C_Item and C_Item.GetItemInfo and select(2, C_Item.GetItemInfo(id))
  return type(link) == "string" and link or name or L.CRAFT_LOADING
end

-- New asks from name that I can make, or gather (U326): one quiet chat line each (only the asks I had not heard of, so
-- a state heard again or passed on by several Adventurers says nothing more). Then what I can tell of them (fa) goes
-- out with my state, when it changed.
function C:Heard(f, name, old, new)
  if not (new and playing(f)) or fallen(f, name) then return end
  local had, mine, any = {}, nil, false
  for _, n in ipairs(old or {}) do had[n.t] = true end
  for _, n in ipairs(new) do
    if not had[n.t] then
      any = true
      mine = mine or self:Makes(f, ns.Self())
      local gather = not mine[n.i] and self.Gatherer(n.i)
      if mine[n.i] then
        ns:Print(L.CRAFT_CHAT:format(ns.Short(name), linkOf(n.i, n.n)))
      elseif gather and hasLine(Hr:Get(f, ns.Self()), gather) then
        ns:Print(L.CRAFT_CHAT_GATHER:format(ns.Short(name), linkOf(n.i, n.n)))
      end
    end
  end
  if any or #(old or {}) ~= #new then self:Refit() end
end

---------------------------------------------------------------------------
-- What I can tell of the others' asks (fa), and On it (U322-U324)
---------------------------------------------------------------------------
-- An item of a recipe I have not learned, from my own window: { s, w, l } or nil.
local function unlearned(id)
  for line, list in pairs(ns.char.unlearned or {}) do
    local u = list[id]
    if u then return u, line end
  end
end
C.Unlearned = unlearned

-- The open asks of others whose item I make or have not learned yet, with its reagents and, not learned, the skill it
-- needs and where it comes from; newest asks first, at most MAX_FOR.
function C:MyForAsks(f)
  if not playing(f) then return nil end
  local me = ns.Self()
  local mine, out, seen, rg = self:Makes(f, me), {}, {}, ns.char.reagents or {}
  for _, a in ipairs(self:Asks(f)) do
    if a.name ~= me and not seen[a.i] and #out < self.MAX_FOR then
      local u, line = unlearned(a.i)
      if mine[a.i] or u then
        seen[a.i] = true
        local x = { i = a.i, m = rg[a.i] }
        if not mine[a.i] then x.u, x.l, x.s, x.w = true, line, u.s, u.w end
        out[#out + 1] = x
      end
    end
  end
  return out
end

-- What goes out with my state (Hero:MyState), remembered so a change is seen (Refit).
C.lastFit = {}
function C:StateFit(f)
  local fa = self:MyForAsks(f)
  if fa then C.lastFit[f.id] = ns.Serialize.Encode(fa) end
  return fa
end

-- My state goes out again when what I can tell of the asks changed (a moment later: several at once go once).
function C:Refit()
  Hr:Soon("craftFit", 2, function()
    local f = F:Current()
    if not playing(f) then return end
    local now = ns.Serialize.Encode(self:MyForAsks(f) or {})
    if C.lastFit[f.id] ~= now then Hr:SendState() end
  end)
end

-- Is ask (asker, t) still open in f?
local function isOpen(f, asker, t)
  for _, a in ipairs(C:Asks(f)) do if a.name == asker and a.t == t then return true end end
  return false
end

-- The asks I am on: those still open and not older than ON_IT_DAYS (by the server's clock, the same for everyone).
function C:MyOnIt(f)
  if not f or f.solo then return nil end
  local list, now = store("onit", f), GetServerTime()
  for k = #list, 1, -1 do
    local x = list[k]
    if now - x.at > self.ON_IT_DAYS * DAY or not isOpen(f, x.a, x.t) then table.remove(list, k) end
  end
  return list
end

-- I'm on it: asker's ask t. False when I am on it already, or the ask is mine or not open.
function C:OnIt(asker, t)
  local f = F:Current()
  if not (playing(f) and asker ~= ns.Self() and isOpen(f, asker, t)) then return false end
  local list = self:MyOnIt(f)
  for _, x in ipairs(list) do if x.a == asker and x.t == t then return false end end
  if #list >= self.MAX_ONIT then return false end
  list[#list + 1] = { a = asker, t = t, at = GetServerTime() }
  Hr:SendState()
  return true
end

-- Take it back.
function C:TakeBack(asker, t)
  local f = F:Current()
  if not playing(f) then return false end
  local list = store("onit", f)
  for k = #list, 1, -1 do
    if list[k].a == asker and list[k].t == t then
      table.remove(list, k)
      Hr:SendState()
      return true
    end
  end
  return false
end

-- Who is on ask (asker, t): the first by the server's clock (then by name, so every copy agrees), and since when; also
-- whether I am on it. The Fallen's and those older than ON_IT_DAYS are left out.
function C:OnItFor(f, asker, t)
  local best, at, mineToo, now = nil, nil, false, GetServerTime()
  for name in pairs(f.members) do
    local h = Hr:Get(f, name)
    for _, x in ipairs(h and h.onit or {}) do
      if x.a == asker and x.t == t and now - x.at <= self.ON_IT_DAYS * DAY and not fallen(f, name) then
        if name == ns.Self() then mineToo = true end
        if not at or x.at < at or (x.at == at and name < best) then best, at = name, x.at end
      end
    end
  end
  return best, at, mineToo
end

-- An Adventurer is on one of my asks: one chat line for each ask, ever (a state heard again, passed on, or a second
-- crafter's says nothing more).
function C:HeardOnIt(f, name, list)
  if not (list and playing(f)) or fallen(f, name) then return end
  local me = ns.Self()
  local told = store("onitTold", f)
  local open = {}
  for _, n in ipairs(self:MyNeeds(f)) do open[n.t] = n end
  for t in pairs(told) do if not open[t] then told[t] = nil end end
  for _, x in ipairs(list) do
    local n = x.a == me and open[x.t]
    if n and not told[x.t] and GetServerTime() - x.at <= self.ON_IT_DAYS * DAY then
      told[x.t] = true
      ns:Print(L.CRAFT_ONIT_CHAT:format(ns.Short(name), linkOf(n.i, n.n)))
    end
  end
end

-- My asks someone made: off my list (my state goes out a moment later, once for all of them).
function C:Done(f, list)
  if not playing(f) then return end
  local mine, made, any = self:MyNeeds(f), {}, false
  for _, t in ipairs(list) do made[t] = true end
  for k = #mine, 1, -1 do
    if made[mine[k].t] then table.remove(mine, k); any = true end
  end
  if any then Hr:Soon("needs", 1, function() Hr:SendState() end) end
end

---------------------------------------------------------------------------
-- What each Adventurer can make (CRAFTS)
---------------------------------------------------------------------------
-- n: the owner's count; taken only when newer than ours.
function C:StoreCrafts(f, name, c, t, n)
  n = tonumber(n)
  if type(c) ~= "table" or not n or not f.members[name] then return false end
  f.heroes = f.heroes or {}
  f.heroes[name] = f.heroes[name] or {}
  local h = f.heroes[name]
  if n <= (h.cseq or 0) then return false end
  local clean, total = {}, 0
  for line, ids in pairs(c) do
    if tonumber(line) and type(ids) == "table" then
      local list = {}
      for _, id in ipairs(ids) do
        if total < self.MAX_CRAFTS and tonumber(id) then list[#list + 1] = tonumber(id); total = total + 1 end
      end
      clean[tonumber(line)] = list
    end
  end
  h.crafts, h.craftsTime, h.cseq = clean, tonumber(t), n
  return true
end

-- My crafts as this fellowship has them: brought up to what this character read (another fellowship, a new copy).
local function own(f)
  local me = ns.Self()
  local h = Hr:Get(f, me)
  if ns.char.crafts and ns.char.cseq and (not h or (h.cseq or 0) < ns.char.cseq) then
    C:StoreCrafts(f, me, ns.char.crafts, ns.char.craftsTime, ns.char.cseq)
  end
end

-- The counts this addon has of everyone's crafts (with HELLO and HI).
function C:Counts(f)
  if not playing(f) then return nil end
  own(f)
  local out = {}
  for name, h in pairs(f.heroes or {}) do if f.members[name] and h.cseq then out[name] = h.cseq end end
  return out
end

local function send(f, to, name)
  local h = Hr:Get(f, name)
  -- (Not replace: one message per Adventurer, each must go.)
  Comm:SendAll(to, "CRAFTS", { fid = f.id, name = name, c = h.crafts, t = h.craftsTime, n = h.cseq }, false, false)
end

-- At HELLO and HI: to whoever has an older count (an older addon sends none: it knows no crafts), the crafts I have
-- newer, mine too. Also the lists of those who seem online: one who just logged out still seems so for minutes, and
-- their list would be missed. shortcut: every Adventurer online answers with the newer lists it has, so a list may
-- come from each of them (only lists changed since the other last heard, so few); the count keeps one.
function C:Hello(f, to, cq)
  if type(cq) ~= "table" or not playing(f) then return end
  ns.char.cseq = math.max(ns.char.cseq or 0, tonumber(cq[ns.Self()]) or 0) -- never count below what another addon has
  own(f)
  for name, h in pairs(f.heroes or {}) do
    if f.members[name] and name ~= to and h.crafts and (h.cseq or 0) > (tonumber(cq[name]) or 0) then send(f, { to }, name) end
  end
end

Comm:On("CRAFTS", function(sender, d)
  if type(d) ~= "table" then return end
  local f = F:Get(d.fid)
  if not (f and f.members[sender] and f.members[ns.Me()]) or type(d.name) ~= "string" or d.name == ns.Self() then return end
  if C:StoreCrafts(f, d.name, d.c, d.t, d.n) then ns:Fire("HEROES", nil, "crafts") end
end)

-- The item a recipe makes, or nil (an enchant makes none: left out).
function C.Output(recipe)
  local T = C_TradeSkillUI
  local s = T.GetRecipeSchematic and T.GetRecipeSchematic(recipe, false)
  local id = s and s.outputItemID
  if not id and T.GetRecipeOutputItemData then
    local o = T.GetRecipeOutputItemData(recipe)
    id = o and o.itemID
  end
  return tonumber(id), s
end

-- What a recipe takes (U324): its basic reagents, { { item, count } }, at most MAX_MATS, or nil (the optional and
-- finishing ones are the crafter's choice).
local function reagents(s)
  local out, basic = {}, Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
  for _, slot in ipairs(s and s.reagentSlotSchematics or {}) do
    local r = type(slot) == "table" and slot.reagents and slot.reagents[1]
    if r and tonumber(r.itemID) and (slot.reagentType == nil or slot.reagentType == basic) and #out < C.MAX_MATS then
      out[#out + 1] = { tonumber(r.itemID), tonumber(slot.quantityRequired) or 1 }
    end
  end
  return #out > 0 and out or nil
end

-- A recipe not learned yet (U322): the skill it needs and where it comes from, where the game says. Both paths, as the
-- game is not known: a number in its requirements or in its source text ("Requires Blacksmithing (155)"), and the
-- source text's kind (t trainer, v vendor, d drop, q quest). The probe prints what the game gave (C.lastNeeds).
local KINDS = { { "trainer", "t" }, { "vendor", "v" }, { "drop", "d" }, { "quest", "q" } }
function C.Needs(T, r)
  local text = T.GetRecipeSourceText and T.GetRecipeSourceText(r)
  text = type(text) == "string" and text or ""
  local skill
  local req = T.GetRecipeRequirements and T.GetRecipeRequirements(r)
  for _, q in ipairs(type(req) == "table" and req or {}) do
    skill = skill or tonumber(type(q) == "table" and type(q.name) == "string" and q.name:match("%((%d+)%)") or nil)
  end
  skill = skill or tonumber(text:match("%((%d+)%)"))
  local low, kind = text:lower(), nil
  for _, k in ipairs(KINDS) do if not kind and low:find(k[1], 1, true) then kind = k[2] end end
  return skill, kind, text
end

-- Keeps list as what I can make with skill line `line` (nil: unchanged), drops the professions I no longer have,
-- and sends it when it changed. Only a line my professions named when it was read is dropped (craftLines): one the
-- window gives another id than the profession list (the probe tells) is never dropped by mistake, and nothing is
-- dropped while the game has not given the professions yet (at login).
local function keep(line, list)
  local mine, now, known = ns.char.crafts or {}, {}, {}
  for _, p in ipairs(C.MyProfessions()) do known[p.id] = true end
  ns.char.craftLines = ns.char.craftLines or {}
  if line then now[line] = list; if known[line] then ns.char.craftLines[line] = true end end
  for l, ids in pairs(mine) do
    if now[l] == nil and (known[l] or not next(known) or not ns.char.craftLines[l]) then now[l] = ids end
  end
  local S = ns.Serialize
  if S.Encode(now) == S.Encode(mine) then return end
  ns.char.crafts, ns.char.craftsTime = now, GetServerTime()
  ns.char.cseq = (ns.char.cseq or 0) + 1
  local f = F:Current()
  if not playing(f) then return end
  own(f)
  ns:Fire("HEROES", nil, "crafts")
  -- (Sent a moment later: several recipes learned in a row go once.)
  -- (To each fellowship of mine, U378.)
  Hr:Soon("craftSend", C.SEND_AFTER, function()
    F:EachMine(nil, function(g)
      if playing(g) then own(g); send(g, Hr:Reachable(g), ns.Self()) end
    end)
  end)
end

-- My profession window: the items of the recipes I know (an Adventurer's linked window, a guild's or an NPC's are
-- not mine). The game's answer is kept for the probe (/jtf check probe): C.lastRead.
function C:ReadWindow()
  local T = C_TradeSkillUI
  if not (T and T.IsTradeSkillReady and T.GetAllRecipeIDs and T.GetRecipeInfo and T.GetBaseProfessionInfo) then
    self.lastRead = "no C_TradeSkillUI"
    return
  end
  if not T.IsTradeSkillReady() or (T.IsTradeSkillLinked and T.IsTradeSkillLinked())
    or (T.IsTradeSkillGuild and T.IsTradeSkillGuild()) or (T.IsNPCCrafting and T.IsNPCCrafting()) then return end
  local ok, line, list, unl, rg = pcall(function()
    local base = T.GetBaseProfessionInfo()
    local ids, seen, unl, rg = {}, {}, {}, {}
    C.lastNeeds = nil
    for _, r in ipairs(T.GetAllRecipeIDs() or {}) do
      local info = T.GetRecipeInfo(r)
      local id, s
      if info then id, s = C.Output(r) end
      if id then
        rg[id] = rg[id] or reagents(s)
        if info.learned then
          if not seen[id] then seen[id] = true; ids[#ids + 1] = id end
        elseif not unl[id] then
          local skill, kind, text = C.Needs(T, r)
          unl[id] = { s = skill, w = kind }
          if not C.lastNeeds then
            local keys = {}
            for k in pairs(info) do keys[#keys + 1] = tostring(k) end
            table.sort(keys)
            C.lastNeeds = { r = r, s = skill, w = kind, text = text, keys = table.concat(keys, " ") }
          end
        end
      end
    end
    for id in pairs(seen) do unl[id] = nil end -- (learned through another recipe)
    table.sort(ids)
    return base and tonumber(base.professionID), ids, unl, rg
  end)
  if not ok or not line then self.lastRead = ok and "no profession" or tostring(line) return end
  self.lastRead = #list
  -- (The recipes not learned yet and what each takes stay with this character: only what the asks need goes out.)
  ns.char.unlearned = ns.char.unlearned or {}
  ns.char.unlearned[line] = unl
  ns.char.reagents = ns.char.reagents or {}
  for id, m in pairs(rg) do ns.char.reagents[id] = m end
  keep(line, list)
  self:Refit()
end

-- A recipe learned (at a trainer the profession window is closed): its item joins its profession's list.
function C:Learned(recipe)
  local T = C_TradeSkillUI
  if not (T and T.GetTradeSkillLineForRecipe and tonumber(recipe)) then return end
  local ok, id, line = pcall(function()
    local skill, _, parent = T.GetTradeSkillLineForRecipe(recipe)
    return C.Output(recipe), tonumber(parent) or tonumber(skill)
  end)
  if not (ok and id and line) then return end
  local list = {}
  for _, x in ipairs(ns.char.crafts and ns.char.crafts[line] or {}) do
    if x == id then return end
    list[#list + 1] = x
  end
  list[#list + 1] = id
  table.sort(list)
  keep(line, list)
end

local function soon() Hr:Soon("craftRead", 1, function() C:ReadWindow() end) end
ns:RegisterEvent("TRADE_SKILL_SHOW", soon)
ns:RegisterEvent("TRADE_SKILL_LIST_UPDATE", soon)
ns:RegisterEvent("NEW_RECIPE_LEARNED", function(_, recipe) C:Learned(recipe) end)
-- A profession dropped: its list goes with it.
ns:RegisterEvent("SKILL_LINES_CHANGED", function() Hr:Soon("craftKeep", 2, function() if ns.char then keep(nil) end end) end)

---------------------------------------------------------------------------
-- For the page
---------------------------------------------------------------------------
-- Who can make each item, { [item ID] = { names } }: everyone in the fellowship, the Friends of it too, the Fallen not.
function C:Index(f)
  local out = {}
  for name in pairs(f.members) do
    local h = Hr:Get(f, name)
    if h and h.crafts and not fallen(f, name) then
      for _, ids in pairs(h.crafts) do
        for _, id in ipairs(ids) do
          out[id] = out[id] or {}
          if out[id][#out[id]] ~= name then table.insert(out[id], name) end
        end
      end
    end
  end
  for _, list in pairs(out) do table.sort(list) end
  return out
end

-- Every profession with who has it and their skill, highest first: { { n, list = { { name, s } } } }, by name.
function C:Professions(f)
  local by, out = {}, {}
  for name in pairs(f.members) do
    local h = Hr:Get(f, name)
    if h and h.prof and not fallen(f, name) then
      for _, p in ipairs(h.prof) do
        if not by[p.n] then by[p.n] = { n = p.n, id = p.id, list = {} }; out[#out + 1] = by[p.n] end
        table.insert(by[p.n].list, { name = name, s = p.s })
      end
    end
  end
  table.sort(out, function(a, b) return a.n < b.n end)
  for _, p in ipairs(out) do
    table.sort(p.list, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.name < b.name end)
  end
  return out
end

-- The open asks, newest first: { name, i, t, n }; the ones made (by anyone) and the Fallen's left out.
function C:Asks(f)
  local done, out = {}, {}
  for name in pairs(f.members) do
    local h = Hr:Get(f, name)
    for asker, list in pairs(h and h.made or {}) do
      for _, t in ipairs(list) do done[asker .. "\t" .. t] = true end
    end
  end
  for name in pairs(f.members) do
    local h = Hr:Get(f, name)
    if h and h.needs and not fallen(f, name) then
      for _, n in ipairs(h.needs) do
        if not done[name .. "\t" .. n.t] then out[#out + 1] = { name = name, i = n.i, t = n.t, n = n.n } end
      end
    end
  end
  table.sort(out, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.name < b.name end)
  return out
end

-- The professions nobody in the fellowship has (U325; the Friends count, the Fallen not): { line }, by name.
function C:Gaps(f)
  local have, out = {}, {}
  for _, p in ipairs(self:Professions(f)) do have[p.id] = true end
  for _, p in ipairs(ns.PROFESSIONS) do if not have[p[1]] then out[#out + 1] = p[1] end end
  return out
end

-- Who can make an item, for its card (U322, U326): { { name, k, line, skill, need, w } }, k "can" (knows the recipe),
-- "skill" (not learned and below the skill it needs: need), "recipe" (not learned; need where the game said), "gather"
-- (a raw material of their gathering profession). Then the ones who can, the nearest to it, the rest. Nobody: one entry,
-- k "noprof" (the profession its class says, which nobody has) or "none".
local ORDER = { can = 1, skill = 2, recipe = 3, gather = 4 }
function C:Who(f, item)
  local out, gather = {}, self.Gatherer(item)
  for name in pairs(f.members) do
    local h = Hr:Get(f, name)
    if h and not fallen(f, name) then
      local e
      for line, ids in pairs(h.crafts or {}) do
        for _, id in ipairs(ids) do if id == item then e = { name = name, k = "can", line = line } end end
      end
      for _, x in ipairs(not e and h.fa or {}) do
        if x.i == item and x.u then e = { name = name, k = "recipe", line = x.l, need = x.s, w = x.w } end
      end
      if not e and gather and hasLine(h, gather) then e = { name = name, k = "gather", line = gather } end
      if e then
        local p = e.line and hasLine(h, e.line)
        e.skill = p and p.s
        if e.k == "recipe" and e.need and e.skill and e.skill < e.need then e.k = "skill" end
        out[#out + 1] = e
      end
    end
  end
  table.sort(out, function(a, b)
    if ORDER[a.k] ~= ORDER[b.k] then return ORDER[a.k] < ORDER[b.k] end
    if a.k == "skill" and a.need - a.skill ~= b.need - b.skill then return a.need - a.skill < b.need - b.skill end
    return a.name < b.name
  end)
  if #out == 0 then
    local line = gather or self.MadeWith(item)
    local nobody = line ~= nil
    for _, p in ipairs(line and self:Professions(f) or {}) do if p.id == line then nobody = false end end
    out[1] = { k = nobody and "noprof" or "none", line = line }
  end
  return out
end

-- What an item takes (U324): its reagents from a crafter's recipe (one who knows it first), else from mine; and whose.
-- nil when nobody's recipe says.
function C:Mats(f, item)
  local best, from
  for name in pairs(f.members) do
    local h = Hr:Get(f, name)
    for _, x in ipairs(h and not fallen(f, name) and h.fa or {}) do
      if x.i == item and x.m and (not best or (from.u and not x.u) or (from.u == x.u and name < from.name)) then
        best, from = x.m, { name = name, u = x.u }
      end
    end
  end
  local mine = ns.char.reagents and ns.char.reagents[item]
  if not best and mine then return mine, ns.Self() end
  return best, from and from.name
end

-- How many asks of mine are open (Add is greyed out at MAX_NEEDS).
function C:Open(f)
  local list = self:MyNeeds(f)
  return list and #list or 0
end

-- The item in a link ("|Hitem:2851:...|h"), or nil.
function C.LinkItem(text) return tonumber(type(text) == "string" and text:match("|Hitem:(%d+)") or nil) end

-- Fellowship-crafted (X7): the slots a profession makes, as the challenge counts them (Fellowship/ChallengeWatch.lua).
C.SLOT_OF = { INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 3, INVTYPE_CLOAK = 15, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5,
  INVTYPE_WRIST = 9, INVTYPE_HAND = 10, INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8,
  INVTYPE_WEAPON = 16, INVTYPE_2HWEAPON = 16, INVTYPE_WEAPONMAINHAND = 16, INVTYPE_WEAPONOFFHAND = 17,
  INVTYPE_SHIELD = 17, INVTYPE_HOLDABLE = 17, INVTYPE_RANGED = 18, INVTYPE_RANGEDRIGHT = 18, INVTYPE_THROWN = 18 }

-- For each of my slots a profession makes, the best piece the fellowship can make that I can wear at my level (the
-- highest level needed, up to mine): { [slot] = { id, level, names } }. An item the game has not loaded yet is asked
-- for and counted once it is.
-- shortcut: a one-hand weapon is a main hand only (the off hand of who wields two shows none); fine for the list.
function C:ForMySlots(index, level)
  local out, CI = {}, C_Item
  if not (CI and CI.GetItemInfo) then return out end
  for id, names in pairs(index) do
    local name, _, _, _, need, _, _, _, loc = CI.GetItemInfo(id)
    if not name then requestItem(id) end
    local slot = name and self.SLOT_OF[loc]
    need = tonumber(need) or 1
    local usable = not (C_PlayerInfo and C_PlayerInfo.CanUseItem) or C_PlayerInfo.CanUseItem(id)
    if slot and need <= level and usable and (not out[slot] or need > out[slot].level) then
      out[slot] = { id = id, level = need, names = names }
    end
  end
  return out
end
