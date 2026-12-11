-- Inbox panel (SPEC §4.13): invitations, asks to group up (Join / Not now), cap warnings, the tournament and, for the
-- Leader, what needs attention (U144; Fellowship/Attention.lua).
local _, ns = ...
local L = ns.L
local UI, Theme = ns.UI, ns.Theme
local Inbox = {}
ns.Inbox = Inbox

-- A button that closes the Inbox and opens a page.
local function go(page) return function() ns.Window:HidePanels(); ns.Window:ShowPage(page) end end

-- { text, important, actions = { { label, fn, style } }, notice } items (style "primary", red, only for what costs
-- something; else the dark button in gold words: Accept, Coming, Yes and Join too, the owner's pick on the check of 29
-- Nov 2026 19:18, shots 162 and 227): what waits for your answer first (invitations,
-- Gatherings, votes, asks to group up, the size's rules, your next duel), counted until answered; then the notices,
-- dimmed, with a button to where each is handled and never on the count (U212, the owner, 15 Nov 2026: "Only
-- answers"; their Seen, U105, came back on the badge with each new level).
function Inbox:Items()
  local answers, notices = {}, {}
  for _, item in ipairs(self:Gather()) do
    local list = item.notice and notices or answers
    list[#list + 1] = item
  end
  for _, item in ipairs(notices) do answers[#answers + 1] = item end
  return answers
end

function Inbox:Gather()
  local items = {}
  -- (Over the Join page, which has the same invitation with Accept and Decline: its line alone, U306.)
  local onJoin = ns.Window:IsOpen() and ns.Window.current == "join"
  for _, item in ipairs(ns.Fellowship:MyInvites()) do
    -- Accept / Decline here too (the item was text only; seen in the tour). The role is the Join page's choice.
    local fid = item.fid
    items[#items + 1] = { text = ns.Fellowship:InviteText(item.inv), important = true,
      actions = not onJoin and { { L.ACCEPT, function() ns.Fellowship:AcceptInvite(fid, ns.CreateState.role) end, "plain" },
        { L.DECLINE, function() ns.Fellowship:DeclineInvite(fid) end, "plain" } } or nil }
  end
  -- Gatherings I have not answered.
  local cur = ns.Fellowship:Current()
  for _, g in ipairs(cur and ns.Gatherings:Unanswered(cur) or {}) do
    local G, acts = ns.Gatherings, {}
    -- (Coming / Maybe / Can't come, as the Gathering's own card.)
    for i, a in ipairs(ns.GATHER_ANSWERS) do acts[i] = { a[1], function() G:Answer(g.id, a[2]) end } end
    items[#items + 1] = { text = L.INBOX_GATHER:format(ns.Short(g.by), G.What(g), G.When(g.at)), important = true, actions = acts }
  end
  -- Rule votes I have not voted on, and votes to go on without someone (U376).
  for _, v in ipairs(cur and ns.Votes:Unvoted(cur) or {}) do
    local R = ns.Rules
    local text = v.who and ns.Votes:Text(cur, v) or L.INBOX_VOTE:format(ns.Short(v.by), R.Name(v.key), R.ValueText(v.key, v.value),
      R.ValueText(v.key, cur.rules[v.key]))
    items[#items + 1] = { text = text, important = true, actions = {
      { L.G_YES, function() ns.Votes:Vote(v.id, true) end }, { L.G_NO, function() ns.Votes:Vote(v.id, false) end } } }
  end
  for _, a in ipairs(ns.Quests:Asks()) do
    items[#items + 1] = { text = L.GROUP_ASKED_TEXT:format(ns.Short(a.from), a.q), important = true, actions = {
      { L.JOIN_GROUP, function() ns.Quests:Answer(a.from, true) end, "plain" },
      { L.NOT_NOW, function() ns.Quests:Answer(a.from, false) end, "plain" } } }
  end
  -- The Captain: rules for the fellowship's new size?
  local sizeKey = cur and ns.Together:SizeHint(cur)
  if sizeKey then
    items[#items + 1] = { text = L.INBOX_SIZE:format(ns.Fellowship:Count(cur), ns.Rules.SizeWord(sizeKey)), important = true, actions = {
      { L.SIZE_USE, function() ns.Together:UseSize(sizeKey) end, "primary" },
      { L.SIZE_KEEP, function() ns.Together:KeepSize(sizeKey) end, "plain" } } }
  end
  -- The cap warning (Settings: Warn before the cap).
  local f = ns.Fellowship:Current()
  local ch = f and ns.Journey:Current(f)
  local cap = f and ns.Progress:CapState(f, ch)
  if cap then
    items[#items + 1] = { notice = true, important = cap == "at",
      text = cap == "at" and L.WARN_AT_CAP or L.WARN_CLOSE:format(ch.cap), actions = { { L.OPEN_CHAPTER, go("chapter"), "primary" } } }
  end
  -- For the Leader, what needs attention (U144): each with its button.
  for _, a in ipairs(f and ns.Attention:Gather(f) or {}) do
    local act = a.act[2]
    items[#items + 1] = { notice = true, text = a.text, important = false,
      actions = { { a.act[1], function() ns.Window:HidePanels(); act() end, "primary" } } }
  end
  -- The tournament: sign-up open, my next duel, and for the Guild Master the hand-over.
  local t = f and f.tourney
  if t then
    local me = ns.Me()
    local open = { { L.INBOX_OPEN_TOURNEY, go("tourney"), "primary" } }
    if t.phase == "signup" and not t.signed[me] and not ns.Fellowship:IsFriend(f, me) and not ns.Tourney:OverCap(f, ns.Hero:Level(f, me)) then
      items[#items + 1] = { notice = true, text = L.INBOX_T_SIGNUP, important = false, actions = open }
    end
    local m, other = ns.Tourney:MyMatch(f, me)
    if m then
      items[#items + 1] = { text = L.INBOX_T_DUEL:format(ns.Short(other)), important = true, actions = open }
    end
    local _, _, rankIndex = GetGuildInfo("player")
    if t.phase == "done" and t.champion and t.champion ~= me and rankIndex == 0 then
      items[#items + 1] = { notice = true, text = L.INBOX_T_HANDOVER:format(ns.Short(t.champion)),
        important = true, actions = open }
    end
  end
  return items
end

-- Yours, also on the header's badge while the book draws another character's fellowship (it counted that one's,
-- #123, the check of 26 Nov 2026); the tour's sample is drawn as yours, its Inbox too.
function Inbox:Count()
  local Wt = ns.Watch
  local was = Wt.rendering
  if not Wt.demo then Wt.rendering = false end
  local n = 0
  for _, item in ipairs(self:Gather()) do if not item.notice then n = n + 1 end end
  Wt.rendering = was
  return n
end

local function build(p)
  p.rows = UI.Pool(function()
    local r = UI.Card(p.body)
    r:SetWidth(p.width)
    r.bar = UI.Solid(r, "ARTWORK", "line")
    r.bar:SetPoint("TOPLEFT", 4, -4); r.bar:SetPoint("BOTTOMLEFT", 4, 4); r.bar:SetWidth(4)
    r.text = UI.WrapText(r, 14, "ink", p.width - 24)
    r.text:SetPoint("TOPLEFT", 14, -12)
    -- Each answer its own style: the dark buttons, and one red for an answer marked "primary" (the style was ignored:
    -- the first answer was always red, shot 162).
    r.buttons, r.red = {}, UI.TextButton(r, "", function(b) if b.fn then b.fn() end end, "primary", 12)
    for i = 1, 3 do
      r.buttons[i] = UI.TextButton(r, "", function(b) if b.fn then b.fn() end end, "plain", 12)
    end
    return r
  end)
  p.empty = UI.WrapText(p.body, 12, "ink2", p.width)
  p.empty:SetText(L.INBOX_EMPTY)
end

local function refresh(p)
  local items = Inbox:Items()
  local stack = UI.Stack(p.body)
  stack:Skip(10)
  local shown = 0
  for i, item in ipairs(items) do
    local r = p.rows:Get(i)
    if not r then break end
    shown = i
    r.text:SetText(item.text)
    r.text:SetTextColor(Theme:RGBA(item.notice and "ink2" or "ink"))
    r.bar:SetColorTexture(Theme:RGBA(item.important and not item.notice and "C0392B" or "line"))
    local h = r.text:GetStringHeight() + 24
    local x = 14
    r.red:Hide()
    for j, plain in ipairs(r.buttons) do
      local a = item.actions and item.actions[j]
      local b = a and a[3] == "primary" and r.red or plain
      plain:SetShown(a ~= nil and b == plain)
      if a then
        b.fn = a[2]; b:Show()
        b:SetLabel(a[1])
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", r, "TOPLEFT", x, -(h - 6))
        x = x + b:GetWidth() + 8
      end
    end
    if item.actions then h = h + 30 end
    r:SetHeight(h)
    stack:Place(r, r:GetHeight(), 10)
  end
  p.rows:HideFrom(shown + 1)
  p.empty:SetShown(#items == 0)
  if #items == 0 then stack:Place(p.empty, 16, 0) end
  p.scroll:SetContentHeight(stack.y + 10)
end

ns.Window:RegisterPanel("inbox", { title = L.INBOX, build = build, refresh = refresh })

-- The Seen marks went with U212 (notices never count), 1.4's Needs attention ones too; the pages' first visits with
-- U146 (walkPages).
ns:On("DB_READY", function()
  local c = ns.char
  c.inboxSeen, c.attSeen, c.walkPages = nil, nil, nil
end)
