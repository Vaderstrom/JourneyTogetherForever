-- Part of the game's views (U297, U298; SPEC §10.4b-§10.6): the book's pages as rows for the game's places too small
-- for the book's own page (the map window holds the book's pages since U312: UI/Window.lua, W:Host; the Social window
-- the book's Adventurer cards, UI/GameWindows.lua), drawn by UI/GameKit.lua. Each view reads the same data as its book
-- page, so the two say the same; only the look differs.
local _, ns = ...
local L = ns.L
local GV = {}
ns.GameViews = GV

local RED = { 1, 0.35, 0.3 }

local function head(text, color) return { kind = "head", text = text, color = color } end
local function text(t, faded) return { kind = "text", text = t, faded = faded } end
local function gap(h) return { kind = "gap", h = h } end



-- Opens a page in the book, at a tab (what a game view leaves to the book, §10.11).
function GV.Book(page, tab)
  local W = ns.Window
  W:WhenBuilt(function()
    ns.Watch:Leave()
    W:Open(page)
    local pf = W.pageFrames[page]
    if pf and tab then pf.tab = tab; W:Refresh() end
  end)
end

-- The Leader's banner page in the book (§4.8: the fellowship's name, colour and emblem), from the Adventurers tab.
function GV.EditBanner()
  local W = ns.Window
  W:WhenBuilt(function()
    ns.Watch:Leave()
    W:Open("heroes")
    local pf = W.pageFrames.heroes
    if pf then pf.sel, pf.editing = nil, true; W:Refresh() end
  end)
end

---------------------------------------------------------------------------
-- The Social window's Fellowship tab (§10.5)
---------------------------------------------------------------------------
-- No fellowship yet: one line and Open the book (its Welcome).
function GV.NoFellowship()
  return { text(L.GV_NO_FELLOWSHIP), { kind = "buttons", buttons = { { L.GV_OPEN_BOOK, function() GV.Book("welcome") end } } } }
end

-- A quest in your log that this Adventurer has too (Ask to group up names it, §4.6), or nil.
function GV.SharedQuest(f, name)
  for _, x in ipairs(ns.Quests:Items(f)) do
    if x.mine then for _, o in ipairs(x.others or {}) do if o == name then return x end end end
  end
end

-- What a click on an Adventurer offers (the game's own menu): Invite while they are up for company, Whisper, Ask to
-- group up for a quest you share, the Leader's tools (the card's ⋯) and their card in the book.
function GV.AdventurerMenu(f, name)
  local T, out = ns.Together, {}
  if name ~= ns.Me() and ns.Hero:Online(f, name) then
    if T:UpForCompany(f, name) then out[#out + 1] = { L.COMPANY_INVITE, function() T:Invite({ name }) end } end
    out[#out + 1] = { L.GV_WHISPER, function() T:Whisper(name) end }
    local x = GV.SharedQuest(f, name)
    if x then out[#out + 1] = { L.GV_ASK_FOR:format(x.name), function() ns.Quests:AskGroup(x) end } end
  end
  for _, it in ipairs(ns.MemberMenu(name, ns.GameWays.Confirm)) do out[#out + 1] = it end
  out[#out + 1] = { L.GV_SHOW_CARD, function() GV.Book("heroes") end }
  return out
end

-- The ⋯ on an Adventurer's card in the Adventurers tab, and a click on the card: their menu, never on your own card
-- nor while following another character's fellowship.
function GV.CardItems(f, name, ctx)
  if ctx.watching or name == ns.Me() then return {} end
  return GV.AdventurerMenu(f, name)
end

-- Who the Adventurers tab shows (§4.8): the Adventurers, then the Friends of the fellowship, online first in each. The
-- Fallen are not listed.
function GV.Adventurers(f)
  local Hr, F, me = ns.Hero, ns.Fellowship, ns.Me()
  local adv, friends, on = {}, {}, {}
  for _, n in ipairs(F:Members(f)) do
    if not ns.Challenges:Fallen(f, n) then
      on[n] = n == me or Hr:Online(f, n)
      local list = F:IsFriend(f, n) and friends or adv
      list[#list + 1] = n
    end
  end
  local function byOnline(a, b)
    if on[a] ~= on[b] then return on[a] end
    return a < b
  end
  table.sort(adv, byOnline); table.sort(friends, byOnline)
  return adv, friends
end

---------------------------------------------------------------------------
-- The Professions window (§10.6): its Fellowship tab, and the recipe that shows
---------------------------------------------------------------------------
-- The Crafting tab (U362, §10.6; the owner's picks of 28 Nov 2026: "List left, card right", "By profession", "The game's
-- look always"): as the window's own Recipes tab, a list on the left, grouped and folding as its categories, and the
-- card of the row picked on the right. The book's Crafting parts (UI/Pages/Crafting.lua) in the game's look; their
-- colours, made for the paper, lifted for the game's dark panes. st: { pick, search, fold }; ui: { pick(key), redraw() }.
local function lift(t)
  if type(t) ~= "string" then return t end
  return (t:gsub("|c(%x%x)(%x%x)(%x%x)(%x%x)", function(al, r, g, b)
    local R, G, B = tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
    if 0.2126 * R + 0.7152 * G + 0.0722 * B >= 120 then return nil end
    local function up(v) return math.floor(v + (255 - v) * 0.55 + 0.5) end
    return ("|c%s%02X%02X%02X"):format(al, up(R), up(G), up(B))
  end))
end
GV.Lift = lift
local function whoName(name) return name == ns.Self() and L.CRAFT_YOU or ns.Short(name) end
local function itemIcon(id) return id and ns.Hero.ItemIcon(id) or nil end
local function classIcon(f, name)
  local cls = name == ns.Self() and select(2, UnitClass("player")) or (ns.Hero:Get(f, name) or {}).class
  return cls and ("class:" .. cls) or nil
end

function GV.CraftList(ctx, st, ui)
  if not ctx.f or ctx.f.solo then return GV.NoFellowship() end
  local f, CP, Cr, me = ctx.f, ns.CraftingParts, ns.Crafting, ns.Self()
  local index, asked = Cr:Index(f), CP.MyAsks(f)
  local rows = {}
  local function add(r) rows[#rows + 1] = r end
  local function row(key, r)
    r.kind, r.picked = "row", st.pick == key
    r.text, r.sub = lift(r.text), lift(r.sub)
    r.onClick = function() ui.pick(key) end
    add(r)
  end
  -- A folding header (open unless folded), the game's category bar with its fold mark (suggestion 8 of the check of
  -- 29 Nov 2026: "-  I need (0)" in our hyphens); true when open.
  local function group(key, title, n)
    local open = not st.fold[key]
    add({ kind = "group", text = title .. (n and ("  (" .. n .. ")") or ""), open = open,
      onClick = function() st.fold[key] = open or nil; ui.redraw() end })
    return open
  end
  -- The game's search box, as its Recipes tab has it (no red Search beside it).
  add({ kind = "search", text = L.GV_SEARCH, value = st.search or "", links = true,
    onEnter = function(t) st.search = t; ui.redraw() end })
  local found, waiting = CP.Search(f, st.search or "", index, asked)
  if found and group("search", L.GV_SEARCH) then
    if #found == 0 then add(text(waiting and L.CRAFT_SEARCH_LOADING or L.CRAFT_SEARCH_NONE, true)) end
    for _, x in ipairs(found) do row("i" .. x.id, { text = x.text, icon = itemIcon(x.id) }) end
  end
  if ns.Challenges:Has(f, "crafted") and not ctx.watching and group("gear", L.CRAFT_GEAR) then
    for _, g in ipairs(CP.Gear(f, index, asked)) do
      if g.id then row("i" .. g.id, { text = g.text, sub = g.sub, color = g.warn and RED or nil, icon = itemIcon(g.id) })
      else add(text(g.text, true)) end
    end
  end
  -- The asks: yours under I need, the others' under the profession that makes the item, or Asked for.
  local profs, has = Cr:Professions(f), {}
  for _, p in ipairs(profs) do has[p.id] = true end
  local mine, byLine, other = {}, {}, {}
  for _, x in ipairs(CP.Asks(f, index, ctx.watching)) do
    local line = x.asker ~= me and Cr.MadeWith(x.id) or nil
    if x.asker == me then mine[#mine + 1] = x
    elseif line and has[line] then byLine[line] = byLine[line] or {}; table.insert(byLine[line], x)
    else other[#other + 1] = x end
  end
  if group("need", L.CRAFT_NEEDS, #mine) then
    if #mine == 0 then add(text(L.CRAFT_NEEDS_NONE, true)) end
    for _, x in ipairs(mine) do row(x.key, { text = x.text, sub = x.sub, icon = itemIcon(x.id) }) end
  end
  -- (A row each per profession: one Adventurer under two was two rows picked at once, every "You" on a gold band: the
  -- check of 29 Nov 2026, shot 227. The key names the profession too; the card is the Adventurer's, GV.PersonOf.)
  for _, p in ipairs(profs) do
    if group("p" .. p.id, p.n) then
      for _, x in ipairs(p.list) do
        row("p" .. x.name .. "#" .. p.id, { text = whoName(x.name), right = tostring(x.s), icon = classIcon(f, x.name) })
      end
      for _, x in ipairs(byLine[p.id] or {}) do row(x.key, { text = x.text, sub = x.sub, icon = itemIcon(x.id) }) end
    end
  end
  if #other > 0 and group("asked", L.GV_CRAFT_ASKED, #other) then
    for _, x in ipairs(other) do row(x.key, { text = x.text, sub = x.sub, icon = itemIcon(x.id) }) end
  end
  if #profs == 0 then add(text(L.CRAFT_PROF_NONE, true)) end
  add(gap(4))
  local gaps = CP.GapLine(f)
  if gaps then add(text(gaps, true)) end
  add(text(L.CAMP_OURS_LINE:format(ns.Camp:Row(f)), true))
  return rows
end

-- An Adventurer's card: their level and whether online, their professions, the open asks they can make.
local function personCard(f, name, ctx, asks, ui)
  local Hr, Cr, me = ns.Hero, ns.Crafting, ns.Self()
  local h = Hr:Get(f, name) or {}
  local rows = { head(ns.Short(name)),
    text(L.GV_CRAFT_PERSON:format(Hr:Level(f, name) or 0, (name == me or Hr:Online(f, name)) and L.PRESENCE_ONLINE or L.PRESENCE_OFFLINE), true),
    head(L.CRAFT_PROFESSIONS) }
  for _, p in ipairs(h.prof or {}) do
    local known = ns.PROF_BY_LINE[p.id]
    rows[#rows + 1] = { kind = "row", text = p.n, right = tostring(p.s), icon = known and known[3] or nil }
  end
  rows[#rows + 1] = head(L.GV_CRAFT_CAN_ASKS)
  local makes, any = Cr:Makes(f, name), false
  for _, a in ipairs(asks) do
    if makes[a.id] and a.asker ~= name then
      any = true
      rows[#rows + 1] = { kind = "row", text = lift(a.text), right = whoName(a.asker), icon = itemIcon(a.id),
        onClick = function() ui.pick(a.key) end }
    end
  end
  if not any then rows[#rows + 1] = text(L.GV_CRAFT_NONE_OPEN, true) end
  if name ~= me and not ctx.watching then
    rows[#rows + 1] = gap(6)
    rows[#rows + 1] = { kind = "buttons", buttons = { { L.WHISPER, function() ns.Together:Whisper(name) end } } }
  end
  return rows
end

-- The Adventurer a list row's key names ("p" .. name, with "#" .. its profession's id where they stand under one), or
-- nil.
function GV.PersonOf(key)
  if type(key) ~= "string" or key:sub(1, 1) ~= "p" then return nil end
  return key:match("^p(.+)#%d+$") or key:sub(2)
end

function GV.CraftCard(ctx, st, ui)
  if not ctx.f or ctx.f.solo then return {} end
  local f, CP, Cr, me = ctx.f, ns.CraftingParts, ns.Crafting, ns.Self()
  local key = st.pick
  local asks = CP.Asks(f, Cr:Index(f), ctx.watching)
  -- (An Adventurer who has left since: the line for nothing picked.)
  local who = GV.PersonOf(key)
  if who and f.members[who] then return personCard(f, who, ctx, asks, ui) end
  local a, id
  if key and key:sub(1, 1) == "a" then
    for _, x in ipairs(asks) do if x.key == key then a = x end end
    id = a and a.id
  elseif key then id = tonumber(key:sub(2)) end
  if not id then return { text(L.GV_CRAFT_PICK, true) } end
  local rows = { head(CP.ItemText(id)) }
  local function add(r) rows[#rows + 1] = r end
  local meta = CP.Meta(id)
  if meta then add(text(meta, true)) end
  for _, x in ipairs(asks) do if x.id == id then add(text(lift(x.sub))) end end
  add(head(L.CRAFT_WHO))
  for _, w in ipairs(CP.WhoLines(f, id)) do
    add({ kind = "row", icon = w.name and classIcon(f, w.name) or nil,
      text = lift(w.name and (whoName(w.name) .. "  ·  " .. w.text) or w.text), sub = lift(w.detail) })
  end
  add(head(L.CRAFT_TAKES))
  local mats, from = CP.MatLines(f, id)
  for _, m in ipairs(mats or {}) do add({ kind = "row", icon = itemIcon(m.id), text = lift(m.text), right = m.have }) end
  if from then add(text(lift(from), true)) end
  local buttons = {}
  if a then
    add(head(L.CRAFT_ON_IT_HEAD))
    local o = CP.OnItPart(f, { name = a.asker, t = a.t, i = a.id })
    add(text(lift(o.text)))
    if o.detail then add(text(lift(o.detail), true)) end
    if a.made then buttons[#buttons + 1] = a.made end
    if a.remove then buttons[#buttons + 1] = a.remove end
    if o.button then buttons[#buttons + 1] = o.button end
  end
  if not Cr:Makes(f, me)[id] and not ctx.watching then
    local b = CP.AddButton(f, L.CRAFT_I_NEED, id, nil, CP.MyAsks(f)[id])
    if b then buttons[#buttons + 1] = b end
  end
  if #buttons > 0 then add(gap(6)); add({ kind = "buttons", buttons = buttons }) end
  return rows
end

-- The recipe's part (itemID: what it makes, name: its name for an ask, learned: false for a recipe not learned yet):
-- who else can make it, the asks it answers (Made), and I need when you cannot make it. A recipe not learned yet that
-- another Adventurer asks for says when you learn it (U327): "Elyra needs this · you learn it at 150 (30 to go)", the
-- skill from your own window (Crafting.Unlearned). The heading is the window's (Journey Together).
function GV.Recipe(f, itemID, name, learned)
  local CP, Cr, me = ns.CraftingParts, ns.Crafting, ns.Self()
  local index = Cr:Index(f)
  local u, line = Cr.Unlearned(itemID)
  local skill
  for _, p in ipairs(u and Cr.MyProfessions() or {}) do if p.id == line then skill = p.s end end
  local function needs(asker)
    if learned ~= false then return L.GV_NEEDS_THIS:format(asker) end
    if u and u.s and skill and u.s > skill then return L.GV_LEARN_AT:format(asker, u.s, u.s - skill) end
    return L.GV_LEARN:format(asker)
  end
  local makers = {}
  for _, x in ipairs(index[itemID] or {}) do if x ~= me then makers[#makers + 1] = x end end
  local rows = { text(#makers > 0 and L.GV_ALSO_MADE:format((CP.Names(makers))) or L.GV_ONLY_YOU, #makers == 0) }
  for _, a in ipairs(CP.Asks(f, index, false)) do
    if a.id == itemID and a.asker ~= me then
      rows[#rows + 1] = { kind = "row", text = needs(ns.Short(a.asker)), color = { 1, 0.82, 0 } }
      if a.made then rows[#rows + 1] = { kind = "buttons", buttons = { a.made } } end
    end
  end
  if not Cr:Makes(f, me)[itemID] then
    local add = CP.AddButton(f, L.CRAFT_I_NEED, itemID, name, CP.MyAsks(f)[itemID])
    if add then rows[#rows + 1] = { kind = "buttons", buttons = { add } } end
  end
  return rows
end
