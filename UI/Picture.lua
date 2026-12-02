-- The picture moment (SPEC §5): when a dungeon's final boss dies, a small banner asks whether to take a picture of
-- the group before everyone leaves. Take a picture saves a screenshot (the game's own, into the Screenshots folder);
-- Without the interface hides the whole interface for that picture (only out of combat: hiding it in a fight is not
-- allowed); Done or a few minutes close it. The game has no photo mode an addon can open, so this is the screenshot.
-- The banner is made at login, never in combat (the boss dies in combat).
local _, ns = ...
local L = ns.L
local UI, Combat, Settings = ns.UI, ns.Combat, ns.Settings
-- 60 seconds, low on the screen above the action bars, away from the book (over the header it covered the
-- fellowship's name; seen in the tour). Leaving the instance closes it too. CALM: the seconds the whole group must be
-- out of combat before it shows.
local P = { STAY = 60, CALM = 5, taken = 0, W = 530, DONE_GAP = 16 }
ns.Picture = P

function P:Build()
  if self.frame then return self.frame end
  local f = CreateFrame("Frame", nil, UIParent)
  f:SetSize(P.W, 128)
  f:SetFrameStrata("DIALOG")
  -- Above three rows of action bars (at 190 it covered the top row; seen in the check, 29 Oct 2026).
  f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 300)
  f:SetClampedToScreen(true)
  -- The toasts' dark slip in both windows (U340; the owner's style guide picks, 28 Nov 2026 evening: banners the same
  -- in Book and Frame, black paper with golden words): the cover's dark leather with its brass corners.
  f.slip = ns.Book.Slip(f, ns.Toasts.SLIP_EDGE, ns.Toasts.SLIP_BRASS)
  for _, t in ipairs(f.slip.leather) do ns.Book.Leather(t, ns.Toasts.SLIP_SHADE) end -- (dark, as the toasts' edge)
  for _, t in ipairs(f.slip.all) do t:Show() end
  ns.Theme:Register(function() ns.Toasts.Blacken(f.slip.paper, f.slip.wash) end)
  f.title = UI.Text(f, 20, "titleGold", "title")
  f.title:SetPoint("TOPLEFT", 20, -14)
  f.title:SetShadowOffset(0, -1); f.title:SetShadowColor(0, 0, 0, 1)
  f.title:SetText(L.PIC_TITLE)
  f.text = UI.WrapText(f, 13, "toastText", 490, "body")
  f.text:SetPoint("TOPLEFT", 20, -40)
  -- Take a picture is the one main button (red); the others are the dark buttons beside it (the style guide's
  -- buttons: one red per card, dark for every other action).
  f.take = UI.TextButton(f, L.PIC_TAKE, function() P:Take(false) end, "primary", 13)
  f.take:SetPoint("BOTTOMLEFT", 20, 16)
  f.clean = UI.TextButton(f, L.PIC_CLEAN, function() P:Take(true) end, "plain", 13)
  f.clean:SetPoint("LEFT", f.take, "RIGHT", 6, 0)
  -- The group photo on the whole screen (UI/Photo.lua), here in the dungeon.
  f.photo = UI.TextButton(f, L.PIC_PHOTO, function() if ns.Photo:Open() then P:Hide() end end, "plain", 13)
  f.photo:SetPoint("LEFT", f.clean, "RIGHT", 6, 0)
  f.done = UI.TextButton(f, L.PIC_DONE, function() P:Hide() end, "plain", 13)
  f.done:SetPoint("BOTTOMRIGHT", -20, 16)
  -- As wide as its four buttons need, Done clear of the others ("Picture without interface" is longer than the words
  -- it replaced: the check of 29 Nov 2026, shot 291).
  local need = 20 + f.take:GetWidth() + 6 + f.clean:GetWidth() + 6 + f.photo:GetWidth() + P.DONE_GAP + f.done:GetWidth() + 20
  f:SetWidth(math.max(P.W, math.ceil(need)))
  f.text:SetWidth(f:GetWidth() - 40)
  f:Hide()
  self.frame = f
  return f
end

-- Is anyone in the group fighting, you first? A value the game keeps secret counts as calm: your own combat and the
-- wait for the calm then decide.
function P:Fighting()
  if Combat:InCombat() then return true end
  local raid = IsInRaid()
  for i = 1, GetNumGroupMembers() - (raid and 0 or 1) do
    local v = UnitAffectingCombat((raid and "raid" or "party") .. i)
    if not (issecretvalue and issecretvalue(v)) and v then return true end
  end
  return false
end

-- Offered for the dungeon whose final boss just died (key), unless turned off in Settings. It shows once the whole
-- group has been out of combat for CALM seconds (the owner, 14 and 21 Nov 2026: adds were still left after the final
-- boss; combat drops for a moment when it dies, then the adds pull you back in, and the banner covered the game's
-- frames in the fight).
function P:Offer(key)
  if not Settings:Get("picture") or not self.frame then return false end
  self.waiting, self.calm = key, 0
  self.ticker = self.ticker or C_Timer.NewTicker(1, function() P:Tick() end)
  return true
end

-- Each second while one waits: the calm counts up, and any fight starts it over.
function P:Tick()
  if self.waiting then
    self.calm = self:Fighting() and 0 or self.calm + 1
    if self.calm < self.CALM then return end
    self:Show(self.waiting)
  end
  if self.ticker then self.ticker:Cancel(); self.ticker = nil end
end

-- The banner itself, now (the tour's picture; Offer comes here once the group is calm).
function P:Show(key)
  local f = self.frame
  if not f then return false end
  self.waiting = nil
  local d = ns.Dungeon(key)
  self.key, self.taken, self.token = key, 0, (self.token or 0) + 1
  f.text:SetText(L.PIC_TEXT:format(d and d[2] or key))
  self:Refresh()
  f:Show()
  local token = self.token
  C_Timer.After(self.STAY, function() if P.token == token then P:Hide() end end)
  return true
end

function P:Refresh()
  local f = self.frame
  if not f then return end
  f.clean:SetEnabled(not Combat:InCombat())
  f.photo:SetEnabled(not Combat:InCombat())
  if self.taken > 0 then f.text:SetText(L.PIC_TAKEN:format(self.taken)) end
end

function P:Hide()
  self.waiting = nil -- (Done, or the moment has passed: none still to come)
  self.token = (self.token or 0) + 1
  if self.frame then self.frame:Hide() end
end

-- One picture. clean: without the interface (out of combat only); it comes back right after.
function P:Take(clean)
  if clean and Combat:InCombat() then return false end
  local f = self.frame
  if clean then
    UIParent:Hide()
    C_Timer.After(0.1, function()
      if Screenshot then Screenshot() end
      C_Timer.After(0.4, function() UIParent:Show() end)
    end)
  else
    -- The banner itself stays out of the picture.
    f:SetAlpha(0)
    C_Timer.After(0.05, function()
      if Screenshot then Screenshot() end
      C_Timer.After(0.3, function() f:SetAlpha(1) end)
    end)
  end
  self.taken = self.taken + 1
  -- Kept for Moments and Discord (Fellowship/Moments.lua): when, where and with whom.
  ns.Moments:Picture(ns.Fellowship:Current(), self.key)
  self:Refresh()
  return true
end

ns:On("LOGIN", function() Combat:AfterCombat(function() P:Build() end) end)
-- A fight while it shows (more adds): it steps aside, and comes back after the next calm if no picture was taken yet.
ns:On("COMBAT", function(inCombat)
  if not (inCombat and P.frame and P.frame:IsShown()) then return end
  local key, taken = P.key, P.taken
  P:Hide()
  if taken == 0 then P:Offer(key) end
end)
-- Out of the dungeon: the moment has passed. One still waiting for the fight to end goes at any loading screen (the
-- review of 14 Nov 2026: through a portal into another instance it came up there).
ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
  P.waiting = nil
  local _, kind = IsInInstance()
  if P.frame and P.frame:IsShown() and kind ~= "party" and kind ~= "raid" then P:Hide() end
end)
