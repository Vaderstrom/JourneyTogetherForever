-- Part of the game: the game's own ways (U279-U281, SPEC §10.7-§10.9). What waits for an answer comes as the book's
-- banner with its answers, one at a time; a player's right-click menu and tooltip get a line of ours; the Esc menu a
-- Journey Together button; the game's Settings our category. Each only while Settings → Where it lives says Part of
-- the game with its place ticked (Settings:InGame).
-- Taint: nothing of the game's is replaced. The menus, the tooltip, the Esc menu and the Settings take our lines
-- through the game's own hooks for addons (Menu.ModifyMenu, TooltipDataProcessor, GameMenuFrame:AddButton,
-- Settings.RegisterAddOnCategory); the question and the name box are our own StaticPopup dialogs.
local _, ns = ...
local L = ns.L
local S = ns.Settings
local GW = { queue = {} }
ns.GameWays = GW

---------------------------------------------------------------------------
-- The game's question and menu (for our game views)
---------------------------------------------------------------------------
-- Asks first in the game's own dialog: text, the button's label, what it does.
local makeDialogs
function GW.Confirm(text, label, fn)
  makeDialogs()
  local d = StaticPopupDialogs and StaticPopupDialogs.JTF_CONFIRM
  if not d then return end -- (never without asking)
  d.button1 = label
  StaticPopup_Show("JTF_CONFIRM", text, nil, fn)
end

-- The game's own menu at owner: items = { { label, fn, danger } }.
-- The game's menu stands 501 levels above its owner and its words 20 above that, and levels end at 10000: from our page
-- in a game window (up to 9890, GameWindows.Lift) it never showed (the check of 22 Nov 2026 10:08). There a stand-in
-- of ours owns it, low in the strata above.
GW.MENU_ROOM = 521
function GW.MenuOwner(owner)
  if owner:GetFrameLevel() + GW.MENU_ROOM <= 10000 or (InCombatLockdown() and not GW.stand) then return owner end
  local st = GW.stand or CreateFrame("Frame", nil, UIParent)
  GW.stand = st
  st:SetFrameStrata(ns.GameWindows.Above(owner:GetFrameStrata()))
  st:SetFrameLevel(1)
  st:ClearAllPoints(); st:SetAllPoints(owner)
  st:Show()
  return st
end
-- A click opens it at the cursor, as the game's own menus; opened with the mouse elsewhere (the check's shots: at the
-- screen's bottom right, the check of 22 Nov 2026 12:41), under its owner, where the game lets a menu be anchored.
-- title: its heading, L.GAME_MENU_SHORT unless said (the quest log's crest: L.QLOG_CARD).
function GW:Menu(owner, items, title)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end -- (12.0 has it; never an action nobody chose)
  local at = GW.MenuOwner(owner)
  local function gen(_, root)
    root:CreateTitle(title or L.GAME_MENU_SHORT)
    -- (it[4] true or false: a radio row, ticked when true; U378's My fellowships.)
    for _, it in ipairs(items) do
      local label = it[3] and ("|cffff4040%s|r"):format(it[1]) or it[1]
      if it[4] ~= nil and root.CreateRadio then root:CreateRadio(label, function() return it[4] end, it[2])
      else root:CreateButton(label, it[2]) end
    end
  end
  local mgr = not owner:IsMouseOver() and Menu and Menu.GetManager and Menu.GetManager()
  if mgr and mgr.OpenMenu and MenuUtil.CreateRootMenuDescription and MenuVariants and MenuVariants.GetDefaultContextMenuMixin and CreateAnchor then
    local desc = MenuUtil.CreateRootMenuDescription(MenuVariants.GetDefaultContextMenuMixin())
    gen(at, desc)
    if pcall(mgr.OpenMenu, mgr, at, desc, CreateAnchor("TOPLEFT", owner, "BOTTOMLEFT", 0, 0)) then return end
  end
  MenuUtil.CreateContextMenu(at, gen)
end

-- Invite Adventurers (the Social window's Fellowship tab, §10.5): the game's own name box, as its Add Friend, with
-- Invite your group while you are in a group with players outside the fellowship. The box as wide as the dialog with
-- its icon allows (above 260 the game makes the dialog wider; its default is 130).
GW.NAME_W = 260
function GW.InviteName()
  makeDialogs()
  local d = StaticPopupDialogs and StaticPopupDialogs.JTF_INVITE_NAME
  if not d then return end
  local f = ns.Fellowship:Home() -- (your own: the game's windows never act on the one you are a Friend of, U378)
  local n = f and IsInGroup() and #ns.Fellowship:GroupInvitees(f) or 0
  d.button3 = n > 0 and L.INVITE_GROUP:format(n) or nil
  StaticPopup_Show("JTF_INVITE_NAME")
end

---------------------------------------------------------------------------
-- Asks (§10.7): what waits for an answer, on the book's banner
---------------------------------------------------------------------------
-- The owner after the check of 23 Nov 2026 (the game's popup "Looks likie shit"): the book's banner, as the
-- toasts, where toasts show, for up to 10 minutes (Toasts.ANSWER_HOLD), one at a time.
GW.KEEP = 30 * 86400
local function popped()
  if not ns.char then return {} end
  ns.char.popped = type(ns.char.popped) == "table" and ns.char.popped or {}
  return ns.char.popped
end

-- The next ask that still applies, once the banner is free: never over another banner (a big
-- moment's), nor while it is moved or dragged (the review of 24 Nov 2026: the ask took Since last time's place
-- for good, and one pushed during Move was lost). The banner's hide asks again (Toasts:Next). True when one shows; it is
-- seen from then on (an ask that never showed is asked again at the next login).
function GW:ShowNext()
  local T = ns.Toasts
  T:Unstick()
  if T.moving or T.dragging or (T.frame and T.frame:IsShown()) then return false end
  if not T.frame then
    if InCombatLockdown() then ns.Combat:AfterCombat(function() GW:ShowNext() end) return false end
    T:Build()
  end
  while #self.queue > 0 do
    local p = table.remove(self.queue, 1)
    if not p.more.still or p.more.still() then
      p.more.ask = p -- (which ask the banner holds: Move gives it back to the queue)
      T:Push(p.kind, p.title, p.text, p.page, p.more)
      if T.frame:IsShown() and T.current and T.current.ask == p then
        if p.more.id then popped()[p.more.id] = time() end
        return true
      end
    end
  end
  return false
end

-- Shows (or queues) an ask; true when it is ours (so no other toast), false when popups are off. kind, title, text,
-- page (a click on the banner: no answer, the book at it) and more as Toasts:Push: more.actions its answers, a
-- button each in that order (a Gathering's Coming, Maybe, Can't come, U300), more.still() false: answered elsewhere, it goes;
-- more.id: shown once per character, whoever sends it again (five Adventurers' copies, a message hours late, a login
-- catching up).
function GW:Popup(kind, title, text, page, more)
  -- (Not during /jtf check or the tour: their sample toasts stay toasts; the tests set GW.test.)
  if not S:InGame("banners") or (ns.News.Dev() and not self.test) then return false end
  if more.id then
    if popped()[more.id] then return true end
    for _, q in ipairs(self.queue) do if q.more.id == more.id then return true end end
  end
  self.queue[#self.queue + 1] = { kind = kind, title = title, text = text or "", page = page, more = more }
  self:ShowNext()
  return true
end

-- Who is coming to a Gathering, as its page draws them: each one's class icon (the name where the game has none).
function GW.Coming(f, g)
  local yes = {}
  for name, a in pairs(g.answers) do if a == "yes" and f.members[name] then yes[#yes + 1] = name end end
  table.sort(yes)
  for i, n in ipairs(yes) do
    local icon = ns.ClassIconMarkup(select(2, ns.Hero:ClassName(f, n)), 16)
    yes[i] = icon ~= "" and icon or ns.Short(n)
  end
  return L.G_COMING .. "  " .. table.concat(yes, " ")
end

-- Our two entries in the game's table of dialogs, as every addon adds its own: made again before each shows (the
-- table may come after our files load), and at load for a client that looks them up early.
function makeDialogs()
  if not StaticPopupDialogs then return end
  StaticPopupDialogs.JTF_CONFIRM = { text = "%s", button1 = L.YES, button2 = L.CANCEL, timeout = 0, whileDead = 1,
    hideOnEscape = 1, preferredIndex = 3, OnAccept = function(_, fn) if fn then fn() end end }
  -- Invite Adventurers in the Social window's Fellowship tab: the game's name box, as its Add Friend (§10.5); its third
  -- button, Invite your group, is set as it opens (GW.InviteName). Tidied with the dialog's own fields (the owner after
  -- the check of 23 Nov 2026: "Looks like shit"): the addon's icon as its alert (the crest is drawn in layers, the
  -- dialog takes one picture), a wider box, and the grey hint inside it (12.0 reads editBoxInstructions: GameDialog.lua).
  local function boxOf(d) return (d.GetEditBox and d:GetEditBox()) or rawget(d, "editBox") end
  local function invite(self)
    local box = boxOf(self)
    local name = box and strtrim(box:GetText() or "")
    if name and name ~= "" then ns.InScope("home", ns.Fellowship.Invite, ns.Fellowship, name) end
  end
  StaticPopupDialogs.JTF_INVITE_NAME = { text = L.GV_INVITE_NAME, button1 = L.SEND_INVITE, button2 = L.CANCEL, hasEditBox = 1,
    editBoxWidth = GW.NAME_W, editBoxInstructions = L.GV_INVITE_HINT, customAlertIcon = ns.MEDIA .. "LogoSmall",
    maxLetters = 60, timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3, OnAccept = invite,
    OnAlt = function() ns.InScope("home", ns.Fellowship.InviteGroup, ns.Fellowship) end,
    OnShow = function(self)
      local box = boxOf(self)
      if box then box:SetText(""); box:SetFocus() end
    end,
    EditBoxOnEnterPressed = function(box) local d = box:GetParent(); invite(d); d:Hide() end,
    EditBoxOnEscapePressed = function(box) box:GetParent():Hide() end }
end
makeDialogs()

-- New Gatherings and rule votes have no toast: their asks come from the fellowship's state, once each. Not your own
-- (you answered them as you made them), not one that started already, not a vote that closed.
function GW:CheckAsks()
  local f = ns.Fellowship:Home() -- (your own: U378)
  -- (During /jtf check or the tour each ask refuses, as GW:Popup says, so nothing is marked seen.)
  if not f or f.solo or not S:InGame("banners") then return end
  local me, G, V = ns.Me(), ns.Gatherings, ns.Votes
  for _, g in ipairs(G:Unanswered(f)) do
    if g.by ~= me then
      local id = g.id
      -- (Coming / Maybe / Can't come, as the Gathering's own card: ns.GATHER_ANSWERS.)
      local answers = {}
      for i, a in ipairs(ns.GATHER_ANSWERS) do answers[i] = { a[1], function() G:Answer(id, a[2]) end } end
      -- (Its dungeon's picture where the game has one, else the Gatherings' icon.)
      self:Popup(nil, L.GV_POP_GATHER:format(ns.Short(g.by)), L.GV_POP_GATHER_TEXT:format(G.What(g), G.When(g.at)), "gatherings",
        { id = "g:" .. id, dungeon = g.key, icon = ns.ICONS.toast_gathering, who = GW.Coming(f, g),
          actions = answers,
          still = function()
            -- (The fellowship as it is now: a snapshot replaces its table.)
            local x = ns.Fellowship:Get(f.id)
            x = x and x.gatherings[id]
            return x ~= nil and x.answers[me] == nil
          end })
    end
  end
  for _, v in ipairs(V:Unvoted(f)) do
    if v.by ~= me then
      local id = v.id
      self:Popup(nil, v.who and L.GV_POP_GOON or L.GV_POP_VOTE, V:Text(f, v), "rules", { id = "v:" .. id, icon = ns.ICONS.rules,
        actions = { { L.G_YES, function() V:Vote(id, true) end }, { L.G_NO, function() V:Vote(id, false) end } },
        still = function()
          local now = ns.Fellowship:Get(f.id)
          local x = now and V:Get(now, id)
          return x ~= nil and V:Status(now, x) == "open" and x.ballots[me] == nil
        end })
    end
  end
  -- (Old ids go after a month: a Gathering is two weeks ahead at most, a vote days.)
  local seen, now = popped(), time()
  for k, t in pairs(seen) do if type(t) ~= "number" or now - t > self.KEEP then seen[k] = nil end end
end
local function asksSoon()
  if GW.asksQueued then return end
  GW.asksQueued = true
  ns.After(1, function() GW.asksQueued = false; GW:CheckAsks() end)
end
ns:On("FELLOWSHIP", asksSoon)
ns:On("LOGIN", function() ns.After(8, asksSoon) end)

---------------------------------------------------------------------------
-- Menus and tooltips (§10.8)
---------------------------------------------------------------------------
GW.MENUS = { "MENU_UNIT_SELF", "MENU_UNIT_PLAYER", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_FRIEND",
  "MENU_UNIT_TARGET", "MENU_UNIT_FOCUS", "MENU_UNIT_COMMUNITIES_GUILD_MEMBER", "MENU_UNIT_GUILD", "MENU_UNIT_CHAT_ROSTER" }

-- Who a menu is about, as a fellowship key; nil where the game keeps the name secret (instances) or does not say.
function GW.MenuName(data)
  if type(data) ~= "table" then return nil end
  if data.unit then
    if ns.Secret(data.unit) then return nil end
    return ns.UnitFull(data.unit)
  end
  local name = data.name
  if ns.Secret(name) or type(name) ~= "string" or name == "" then return nil end
  return ns.FullName(name)
end

-- Our lines in a player's menu: { { label, fn } } or a check { label, get, set }. Everyone may invite (§4.8).
function GW.MenuItems(f, name, tag)
  local me, T, out = ns.Me(), ns.Together, {}
  if not f or not name then return out end
  if name == me or tag == "MENU_UNIT_SELF" then
    if T:CanCompany(f) then out[#out + 1] = { L.COMPANY_LABEL, check = true,
      get = function() return T:UpForCompany(f, me) end, set = function() T:SetCompany(not T:UpForCompany(f, me)) end } end
    return out
  end
  if f.members[name] then
    if not f.solo and ns.Settings:InGame("social") then out[#out + 1] = { L.GV_SHOW_IN_TAB, function()
      -- (In combat the game's Social window may not be opened by an addon: the book's page instead.)
      if not ns.GameWindows:OpenSocial() then ns.GameViews.Book("heroes") end
    end } end
    local x = ns.Hero:Online(f, name) and ns.GameViews.SharedQuest(f, name)
    if x then out[#out + 1] = { L.ASK_GROUP, function() ns.Quests:AskGroup(x) end } end
  elseif not f.solo and ns.Permissions.Can(f, me, "invite") then
    out[#out + 1] = { L.GV_INVITE_FELLOWSHIP, function() ns.Fellowship:Invite(name) end }
  end
  return out
end

local function menuHook(tag)
  return function(_, root, data)
    if not S:InGame("menus") then return end
    local f = ns.Fellowship:Home() -- (the game's menus: your own, U378)
    local items = GW.MenuItems(f, GW.MenuName(data), tag)
    if #items == 0 then return end
    root:CreateDivider()
    root:CreateTitle(L.GAME_MENU_SHORT) -- (headed as the game's own sections, U300)
    for _, it in ipairs(items) do
      if it.check then root:CreateCheckbox(it[1], it.get, it.set) else root:CreateButton(it[1], it[2]) end
    end
  end
end

-- A player's tooltip: their rank in your fellowship, one line (§10.8).
function GW.TipLine(f, name)
  if not f or not name or not f.members[name] or f.solo then return nil end
  if name == f.leader then return L.GV_TIP_LEADER:format(f.name) end
  if ns.Fellowship:IsFriend(f, name) then return L.GV_TIP_FRIEND:format(f.name) end
  return L.GV_TIP_MEMBER:format(f.name)
end

local function tipHook(tip)
  if tip ~= GameTooltip or not S:InGame("tooltip") or not tip.GetUnit then return end
  local _, unit = tip:GetUnit()
  if ns.Secret(unit) or not unit then return end
  local player = UnitIsPlayer(unit)
  if ns.Secret(player) or not player then return end
  local line = GW.TipLine(ns.Fellowship:Home(), ns.UnitFull(unit))
  if line then tip:AddLine(line, 1, 0.82, 0) end
end

---------------------------------------------------------------------------
-- The Esc menu and the game's Settings (§10.9)
---------------------------------------------------------------------------
-- The book at the page the key opens (§4.14). The game's menu goes first, as its own buttons do; not in combat, where
-- the game's panels may not be moved by an addon.
function GW.OpenFromMenu()
  if GameMenuFrame and GameMenuFrame:IsShown() and not InCombatLockdown() then HideUIPanel(GameMenuFrame) end
  ns.Window:Open(S:Get("keyPage"))
end

-- Our button inside the game's menu, at the end of the group above Log Out (the owner, 21 Nov 2026: "It should be
-- integrated. Not on the side!"). Never a line in the menu's own list: the game makes its buttons anew each time it
-- opens, and a line an addon adds there (GameMenuFrame:AddButton) leaves our code in that list, so the game's own
-- buttons are made in our name from then on, and Logout (which only the game may call) is blocked (the review of
-- af75de2, 21 Nov 2026). So once the game has laid out its buttons, Log Out and the buttons under it move down one row
-- and the menu grows by one: its buttons are only moved, nothing of ours goes into its tables or lists.
local placed = setmetatable({}, { __mode = "k" }) -- per menu: where its buttons stood once we had moved them

-- Places b (ours) in menu. Returns "inside" and the button above ours, or "below" where the menu is not as expected (b then sits under it): no
-- Log Out with a button above it, in combat, a menu or button the game protects, a button anchored twice, a menu that
-- reacts to its size.
function GW.PlaceInMenu(menu, b)
  local list, at, row = {}, nil, nil
  for _, k in ipairs({ menu:GetChildren() }) do
    if k ~= b and k:IsShown() and k:IsObjectType("Button") and k:GetTop() then list[#list + 1] = k end
  end
  table.sort(list, function(x, y) return x:GetTop() > y:GetTop() end)
  for i, k in ipairs(list) do
    if k:GetText() == LOG_OUT then at = i end
    local step = list[i + 1] and k:GetTop() - list[i + 1]:GetTop()
    if step and step > 1 and (not row or step < row) then row = step end -- a row: a button and the space under it
  end
  local ok = at and at > 1 and row and not InCombatLockdown() and not menu:IsProtected()
    and not menu:GetScript("OnSizeChanged")
  for i = at or 1, ok and #list or 0 do ok = ok and list[i]:GetNumPoints() == 1 and not list[i]:IsProtected() end
  b:ClearAllPoints()
  if not ok then
    b:SetSize(180, 26); b:SetPoint("TOP", menu, "BOTTOM", 0, -2)
    return "below"
  end
  local function where()
    local t = {}
    for _, k in ipairs(list) do
      local _, rel, _, _, y = k:GetPoint(1)
      t[#t + 1] = tostring(rel) .. (k:GetText() or "") .. ("%.1f"):format(y or 0)
    end
    return table.concat(t, "|")
  end
  if placed[menu] ~= where() then -- laid out anew since we moved them (a button anchored to a moved one goes with it)
    local moving = {}
    for i = at, #list do
      local k = list[i]
      local p, rel, rp, x, y = k:GetPoint(1)
      if not moving[rel] then k:ClearAllPoints(); k:SetPoint(p, rel, rp, x, y - row) end
      moving[k] = true
    end
    menu:SetHeight(menu:GetHeight() + row)
    placed[menu] = where()
  end
  local above = list[at - 1]
  b:SetSize(above:GetWidth(), above:GetHeight())
  b:SetPoint("TOP", above, "BOTTOM", 0, above:GetHeight() - row)
  GW.LikeButton(b, above)
  return "inside", above
end

-- b in other's font (the owner, 21 Nov 2026: "We are not adding them. We are integrating them into the game"): its
-- state fonts, else the font its text was given, so a hover changes ours as it changes theirs.
function GW.LikeButton(b, other)
  local theirs = other:GetFontString()
  local text = theirs and theirs:GetFontObject()
  for _, s in ipairs({ "Normal", "Highlight" }) do
    local o = other["Get" .. s .. "FontObject"](other) or text
    if o then b["Set" .. s .. "FontObject"](b, o) end
  end
  local mine = b:GetFontString()
  if mine and theirs and not text then
    local file, size, flags = theirs:GetFont()
    if file then mine:SetFont(file, size, flags); mine:SetTextColor(theirs:GetTextColor()) end
  end
end

-- Our name on the menu's button in the menu's font; where it would run past the button, the short one (never a
-- smaller font: the check of 21 Nov 2026 13:00 found ours in another font than the game's buttons).
function GW.EscLabel(b)
  b:SetText(L.ADDON_NAME)
  local fs = b:GetFontString()
  if fs and fs:GetStringWidth() > b:GetWidth() - 16 then b:SetText(L.GAME_MENU_SHORT) end
end

-- The game's own menu button where this client has it (its art and font), else the plain one; the check reports which.
GW.MENU_TEMPLATES = { "MainMenuFrameButtonTemplate", "GameMenuButtonTemplate" }

function GW:EscButton()
  if self.esc ~= nil or not GameMenuFrame or InCombatLockdown() then return self.esc end
  local b
  for _, t in ipairs(self.MENU_TEMPLATES) do
    b = C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo(t) and ns.GameKit.Try("Button", GameMenuFrame, t)
    if b then self.escTemplate = t break end
  end
  if not b then
    b = ns.GameKit.Try("Button", GameMenuFrame, "UIPanelButtonTemplate") or CreateFrame("Button", nil, GameMenuFrame)
    self.escTemplate = "UIPanelButtonTemplate"
  end
  b:SetText(L.ADDON_NAME)
  b:SetScript("OnClick", GW.OpenFromMenu)
  local function place()
    b:SetShown(S:InGame("esc"))
    if b:IsShown() then GW.esc, GW.escAbove = GW.PlaceInMenu(GameMenuFrame, b); GW.EscLabel(b) end
  end
  -- After the game's own layout (hooksecurefunc keeps its code the game's); a menu without one: when it shows.
  local laid = type(GameMenuFrame.Layout) == "function"
  if laid then hooksecurefunc(GameMenuFrame, "Layout", place) end
  GameMenuFrame:HookScript("OnShow", laid and function() b:SetShown(S:InGame("esc")) end or place)
  self.escButton, self.esc = b, laid and "inside" or "below"
  return self.esc
end

-- Our Settings in the game's Settings → AddOns: the book's Settings page one to one (U301, SPEC §10.9: the same groups
-- in the same order with the same names, its buttons too), so tests/test_game.lua can hold the two lists side by side
-- (the page notes its keys in pf.keys). { key, label, hint, options }, slider = { min, max, step }, get / set / default
-- for a setting kept in a table; { head = label }; { button = key, label, text, hint, fn } for the page's buttons.
local SHOW = { { "DUNGEONS_SHOW_ALL", "all" }, { "DUNGEONS_SHOW_OPEN", "open" } }
-- The book over the game's Settings, which stays open (an addon closing a game panel risks taint, as the map's crest).
local function inBook(fn)
  return function()
    if InCombatLockdown() then return end
    fn()
    local W, panel = ns.Window, rawget(_G, "SettingsPanel")
    if not (W.frame and panel and panel:IsShown()) then return end
    local OW = ns.GameWindows
    if not OW.Higher(W.frame:GetFrameStrata(), W.frame:GetFrameLevel(), panel:GetFrameStrata(), panel:GetFrameLevel()) then
      local s = panel:GetFrameStrata()
      local up = OW.Above(s)
      W:Lift(up, up == s and panel:GetFrameLevel() + 20 or nil, panel)
    end
  end
end
local function add(list) for _, d in ipairs(list) do GW.SETTINGS[#GW.SETTINGS + 1] = d end end
GW.SETTINGS = {}
add({
  { head = "SET_BOOK" },
  { "theme", "THEME", "THEME_HINT", { { "THEME_JOURNAL", "journal" }, { "THEME_NIGHT", "night" }, { "THEME_FACTION", "faction" } } },
  { "window", "WINDOW", "WINDOW_HINT", { { "WINDOW_BOOK", "book" }, { "WINDOW_FRAME", "frame" } } },
  { "sounds", "SOUNDS", "SOUNDS_HINT" },
  { "reduce", "REDUCE_EFFECTS", "REDUCE_EFFECTS_HINT" },
  { head = "SET_INGAME" },
  -- (U377: the two choices tick every part or none; each window's tick with its parts under it, never greyed.)
  { button = "livesGame", "LIVES_GAME", "LIVES_ALL", "LIVES_HINT", fn = function() S:SetLives("game") end },
  { button = "livesBook", "LIVES_BOOK", "LIVES_NONE", fn = function() S:SetLives("book") end },
})
for _, g in ipairs(S.GAME_GROUPS) do
  if g.setting then
    add({ { g.setting, "SET_QLOG", "SET_QLOG_HINT" } })
  else
    add({ { "place:" .. g.key, "LIVES_" .. g.key:upper(), "LIVES_" .. g.key:upper() .. "_HINT", default = false,
      get = function() return S:GroupOn(g.key) end, set = function(v) S:SetGamePlace(g.key, v) end } })
    for _, k in ipairs(#g.parts > 1 and g.parts or {}) do
      add({ { "part:" .. k, "PART_" .. k:upper(), nil, default = false, under = "place:" .. g.key,
        get = function() return S:InGame(k) end, set = function(v) S:SetGamePart(k, v) end } })
    end
  end
end
add({
  { head = "SET_FIRE" },
  { "fireOpen", "FIRE_OPEN", "FIRE_OPEN_HINT", { { "FIRE_OPEN_ASK", "ask" }, { "FIRE_OPEN_AUTO", "auto" }, { "FIRE_OPEN_OFF", "off" } } },
  { "fireFade", "FIRE_FADE", "FIRE_FADE_HINT" },
  { "fireCamera", "FIRE_CAMERA", "FIRE_CAMERA_HINT",
    { { "FIRE_CAMERA_CIRCLE", "circle" }, { "FIRE_CAMERA_STILL", "still" }, { "FIRE_CAMERA_OFF", "off" } } },
  { "fireOthers", "FIRE_OTHERS", "FIRE_OTHERS_HINT" },
  { head = "SET_MESSAGES" },
  { "chat", "CHAT_MESSAGES", nil, { { "CHAT_ALL", "all" }, { "CHAT_IMPORTANT", "important" }, { "CHAT_OFF", "off" } } },
  { "warnCap", "WARN_CAP", "WARN_CAP_HINT" },
  { "warnPct", "WARN_PCT", "WARN_CAP_HINT", slider = { S.WARN_MIN, S.WARN_MAX, S.WARN_STEP } },
  { "picture", "PICTURE_PROMPT", "PICTURE_PROMPT_HINT" },
  { head = "SET_HELP" },
  { button = "setup", "SETUP_GUIDE", "SETUP_AGAIN", "SETUP_AGAIN_HINT", fn = inBook(function()
    if ns.Fellowship:Real() then ns.SetupGuide:Open() end
  end) },
  { button = "walk", "WALK_SETTING", "WALK_AGAIN", "WALK_AGAIN_HINT", fn = inBook(function() ns.Walkthrough:Start() end) },
  { "minimap", "MINIMAP_BUTTON", "MINIMAP_HINT" },
  { "keyPage", "KEY_PAGE", "KEY_PAGE_HINT", { { "NAV_CHAPTER", "chapter" }, { "NAV_OVERVIEW", "overview" }, { "NAV_HEROES", "heroes" },
    { "NAV_QUESTS", "quests" }, { "NAV_GATHERINGS", "gatherings" }, { "NAV_CHRONICLE", "chronicle" }, { "NAV_RAIDS", "raids" } } },
  { head = "PROGRESS_TOASTS" },
})
-- The toasts under the page's three headings, each with its tick for the whole group (U116).
for gi, g in ipairs(S.TOAST_GROUPS) do
  local kinds = g[2]
  add({ { "toastgroup:" .. gi, g[1], nil, default = true,
    get = function() for _, k in ipairs(kinds) do if not S:ToastOn(k) then return false end end return true end,
    set = function(v) for _, k in ipairs(kinds) do S:SetToast(k, v) end end } })
  for _, kind in ipairs(kinds) do
    add({ { "toast:" .. kind, "TOAST_" .. kind:upper(), nil, default = S.DEFAULTS.toasts[kind] ~= false,
      get = function() return S:ToastOn(kind) end, set = function(v) S:SetToast(kind, v) end } })
  end
end
add({
  { button = "toastMove", "TOAST_POSITION", "TOAST_MOVE", "TOAST_POSITION_HINT", fn = function()
    local T = ns.Toasts
    if T.moving then return T:StopMove() end
    T:StartMove()
    -- (Closing the game's Settings ends it, as leaving the book's Settings page does, unless that page is up: the review
    -- of 24 Nov 2026 found the sample left up for good, every ask waiting and every toast lost.)
    local panel = rawget(_G, "SettingsPanel")
    if panel and panel.HookScript and not GW.moveHooked then
      GW.moveHooked = true
      panel:HookScript("OnHide", function()
        local W = ns.Window
        if ns.Toasts.moving and not (W:IsOpen() and W.current == "settings") then ns.Toasts:StopMove() end
      end)
    end
  end },
  { button = "toastReset", "TOAST_POSITION", "TOAST_RESET", nil, fn = function() ns.Toasts:ResetPosition() end },
  { head = "TRACKER" },
  { "tracker", "TRACKER", "TRACKER_HINT" },
})
for _, key in ipairs(S.TRACKER_LINES) do
  add({ { "line:" .. key, "TRACK_LINE_" .. key:upper(), nil, default = S.DEFAULTS.trackerLines[key] ~= false,
    get = function() return S:TrackerLineOn(key) end, set = function(v) S:SetTrackerLine(key, v) end } })
end
add({
  { "trackerDock", "TRACKER_DOCK", "TRACKER_DOCK_HINT" }, -- (with the tracker's own, as on the book's page since 28 Nov 2026)
  { "trackerHover", "TRACKER_HOVER", "TRACKER_HOVER_HINT" },
  { "trackerPeek", "TRACKER_PEEK", "TRACKER_PEEK_HINT" },
  { "trackerHideCombat", "TRACKER_HIDE_COMBAT", nil },
  { "trackerHideInstance", "TRACKER_HIDE_INSTANCE", "TRACKER_HIDE_INSTANCE_HINT" },
  { head = "SET_DUNGEONS" },
  { "dungeonsShow", "DUNGEONS_SHOW", "DUNGEONS_SHOW_HINT", SHOW },
  { "raidsShow", "RAIDS_SHOW", "RAIDS_SHOW_HINT", SHOW },
  { "storyFrom", "STORY_FROM", "STORY_FROM_HINT", { { "SPOKEN", "spoken" }, { "LORE_FOREVER", "lore" } } },
  { head = "SET_SHARING" },
  { "sharePlay", "SHARE_PLAY", "SHARE_PLAY_HINT" },
  { "shareGear", "SHARE_GEAR", "SHARE_GEAR_HINT" },
})
-- The keys in order (a button's as "button:" .. its key), for the test that holds them against the book's page.
function GW.SettingKeys()
  local out = {}
  for _, d in ipairs(GW.SETTINGS) do
    if d.button then out[#out + 1] = "button:" .. d.button elseif d[1] then out[#out + 1] = d[1] end
  end
  return out
end

-- The list of commands, a page of its own under ours (the game's Settings have no lines of plain text; the owner's
-- pick, U301): each command and what it does, in the game's fonts.
local function commandsPage(API, cat)
  if not API.RegisterCanvasLayoutSubcategory then return end
  local p = CreateFrame("Frame")
  local title = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightHuge")
  title:SetPoint("TOPLEFT", 10, -10)
  title:SetText(L.COMMANDS)
  local y = -48
  for _, cmd in ipairs(ns.COMMANDS) do
    local code = p:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    code:SetPoint("TOPLEFT", 16, y)
    code:SetText(cmd[1])
    local what = p:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    what:SetPoint("TOPLEFT", 200, y)
    what:SetText(cmd[2])
    y = y - 20
  end
  API.RegisterCanvasLayoutSubcategory(cat, p, L.COMMANDS)
  GW.commandsPage = p
end

function GW:SettingsCategory()
  local API = Settings
  if self.category ~= nil or type(API) ~= "table" or not (API.RegisterVerticalLayoutCategory and API.RegisterAddOnCategory
    and API.RegisterProxySetting and API.CreateCheckbox) then return self.category end
  local vars, inits = {}, {}
  local ok, cat = pcall(function()
    local c, layout = API.RegisterVerticalLayoutCategory(L.ADDON_NAME)
    local VT = API.VarType or {}
    local header = rawget(_G, "CreateSettingsListSectionHeaderInitializer")
    local button = rawget(_G, "CreateSettingsButtonInitializer")
    local function put(init) if layout and layout.AddInitializer and init then layout:AddInitializer(init) end end
    for _, d in ipairs(self.SETTINGS) do
      if d.head then
        if header then put(header(L[d.head])) end
      elseif d.button then
        if button then put(button(L[d[1]], L[d[2]], d.fn, d[3] and L[d[3]] or nil, true)) end
      else
        local key = d[1]
        local get = d.get or function() return S:Get(key) end
        local set = d.set or function(v) S:Set(key, v) end
        local default = d.default
        if default == nil then default = S.DEFAULTS[key] end
        local kind = type(default) == "boolean" and (VT.Boolean or "boolean") or (type(default) == "number" and (VT.Number or "number"))
          or (VT.String or "string")
        local var = "JTF_" .. key:gsub(":", "_")
        vars[#vars + 1] = var
        local s = API.RegisterProxySetting(c, var, kind, L[d[2]], default, get, set)
        local init
        if d.slider then
          if API.CreateSlider and API.CreateSliderOptions then
            API.CreateSlider(c, s, API.CreateSliderOptions(d.slider[1], d.slider[2], d.slider[3]), d[3] and L[d[3]] or nil)
          end
        elseif d[4] and API.CreateDropdown and API.CreateControlTextContainer then
          local opts = d[4]
          init = API.CreateDropdown(c, s, function()
            local box = API.CreateControlTextContainer()
            for _, o in ipairs(opts) do box:Add(o[2], L[o[1]]) end
            return box:GetData()
          end, d[3] and L[d[3]] or nil)
        elseif not d[4] then
          init = API.CreateCheckbox(c, s, d[3] and L[d[3]] or nil)
        end
        inits[key] = init
        -- (A part's tick under its window's, never greyed: U377.)
        local parent = d.under and inits[d.under]
        if parent and type(init) == "table" and init.SetParentInitializer then
          pcall(init.SetParentInitializer, init, parent, function() return true end)
        end
      end
    end
    API.RegisterAddOnCategory(c)
    commandsPage(API, c)
    return c
  end)
  self.category = ok and cat or false
  self.settingsError = not ok and tostring(cat) or nil
  self.vars = ok and vars or nil
  return self.category
end

-- A setting changed anywhere (the book's page, the setup guide, a toast group) shows in the game's Settings at once,
-- while they are open (U301).
ns:On("SETTING", function()
  local API, panel = Settings, rawget(_G, "SettingsPanel")
  if not (GW.vars and type(API) == "table" and API.NotifyUpdate and panel and panel:IsShown()) or GW.notifying then return end
  GW.notifying = true
  for _, var in ipairs(GW.vars) do pcall(API.NotifyUpdate, var) end
  GW.notifying = false
end)

---------------------------------------------------------------------------
-- Made once, out of combat, and only once Part of the game is picked: whoever keeps Its own book (the default)
-- gets none of these hooks.
---------------------------------------------------------------------------
function GW:Install()
  if InCombatLockdown() or S:Get("lives") ~= "game" then return end
  if S:InGame("gamesettings") then self:SettingsCategory() end
  if self.installed then return end
  self.installed = true
  if Menu and Menu.ModifyMenu then
    for _, tag in ipairs(self.MENUS) do pcall(Menu.ModifyMenu, tag, menuHook(tag)) end
    self.menus = true
  end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, tipHook)
    self.tooltip = true
  end
  self:EscButton()
end
ns:On("LOGIN", function() GW:Install() end)
ns:On("COMBAT", function(inCombat) if not inCombat then GW:Install() end end)
ns:On("SETTING", function(key) if key == "lives" then GW:Install() end end)
