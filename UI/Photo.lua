-- Group photo (asked for 29 Oct 2026, after Narcissus's photo mode). The whole screen: the interface hides and the
-- fellowship stands together in one 3D scene, over the world or a backdrop. It is a ModelScene, as Blizzard's own
-- party pose: one camera and one light for everyone, so a gnome stands as tall as a gnome next to a tauren. Click
-- someone to choose them, drag to turn them, give them a pose (or everyone, with nobody chosen); the wheel zooms and
-- right-drag moves the camera. Take the photo hides the controls for the game's own screenshot (the Screenshots
-- folder); it is kept with your pictures (Moments, and Discord when Pictures from runs is on).
-- WoW draws a player only as a unit: yourself, and another member while in your group and near enough. An actor
-- keeps the model it loaded, so members drawn earlier this session stay, as on the Adventurers page (UI/Models.lua);
-- the others are left out and named in a line (decided 29 Oct 2026). Opens only out of combat (hiding the
-- interface is not allowed in a fight) and closes when a fight starts.
-- A big fellowship stands in even rows, each row between the heads of the one in front, the camera looking down
-- more for every row (asked for 10 and more, 30 Oct 2026). Over the world the game's camera goes to first person, so
-- the world is the backdrop; Look around gives the mouse back to the game to walk and turn and find the place, the
-- group staying in front (30 Oct 2026). The camera's distance comes back when the photo closes.
-- U342 (the owner's picks of 29 Nov 2026, its look-only version approved 6 Dec 2026): a Scene in the bar sets the
-- backdrop and its light at once; Change... opens a side panel with a tab for each part (backdrop, light, frame,
-- poses, props). More poses, Weapons drawn, Move people, the group's class pets and each one's last ride. The choices
-- are remembered on every character (ns.db.photo), the poses back at Stand.
local _, ns = ...
local L = ns.L
local UI, Theme, Combat = ns.UI, ns.Theme, ns.Combat
local F, Comm = ns.Fellowship, ns.Comm

local PH = {
  actors = {},      -- [name] = actor, kept for the session once its model loaded
  cast = {},        -- who stands in the photo now: { name, actor, x, y, pose, label }
  ROW = 6,          -- members in a row at most; more stand in rows behind, the rows as even as can be
  GAP = 1.1,        -- yards between members in a row, at least (PH:Measure: wider models stand further apart)
  BACK = 1.5,       -- how far behind each row stands
  HEIGHT = 2.1,     -- about a tall member, until PH:Measure knows: the camera's aim and the click areas
  ROOM = 0.2,       -- yards between the widest two neighbours
  HEADROOM = 1.15,  -- the framed height, times the tallest member
  PITCH = 0.06,     -- the camera looks down a little; ROW_PITCH more for each row behind, up to PITCH_MAX
  ROW_PITCH = 0.12,
  PITCH_MAX = 0.4,
  ZOOM = { 0.35, 2.5 }, -- times the framed distance
  TICK = 10,
  MOUNT = 40,       -- Window: Book (U340): the parchment border round the photo, and under it (the caption's room)
  MOUNT_FOOT = 150,
  CORNER = 64,      -- the brass photo corners
  taken = 0,
}
ns.Photo = PH

-- Poses: { text, animation, plays once } with the game's animation IDs (0 Stand, 26 Ready1H, 68 EmoteCheer, ...).
-- The game's Emotes table marks Cheer, Salute, Wave and the like ONESHOT: the model plays them once and stands, so
-- they start again every AGAIN seconds (PH:Again). Stand, Ready, Dance, Kneel and Sit go on by themselves. Sit is 97
-- (SitGround, what /sit holds): the check of 30 Oct 2026 found that a player model has no 72 (EmoteSitGround), and
-- stood.
PH.POSES = {
  { "PHOTO_POSE_STAND", 0 }, { "PHOTO_POSE_READY", 26 }, { "PHOTO_POSE_CHEER", 68, true },
  { "PHOTO_POSE_SALUTE", 113, true }, { "PHOTO_POSE_FLEX", 82, true }, { "PHOTO_POSE_ROAR", 74, true },
  { "PHOTO_POSE_WAVE", 67, true }, { "PHOTO_POSE_BOW", 66, true }, { "PHOTO_POSE_LAUGH", 70, true },
  { "PHOTO_POSE_POINT", 84, true }, { "PHOTO_POSE_DANCE", 69 }, { "PHOTO_POSE_KNEEL", 75 }, { "PHOTO_POSE_SIT", 97 },
  -- U342: more of the game's emotes (EmoteApplaud 80 to EmoteBeg 79 play once; EmoteEat 61 goes on; Sleep 100, the
  -- loop, as Sit's 97). One a model lacks is left out where the game can say (HasAnimation).
  { "PHOTO_POSE_APPLAUD", 80, true }, { "PHOTO_POSE_TALK", 60, true }, { "PHOTO_POSE_SHOUT", 81, true },
  { "PHOTO_POSE_SHY", 83, true }, { "PHOTO_POSE_CRY", 77, true }, { "PHOTO_POSE_RUDE", 73, true },
  { "PHOTO_POSE_CHICKEN", 78, true }, { "PHOTO_POSE_BEG", 79, true }, { "PHOTO_POSE_KISS", 76, true },
  { "PHOTO_POSE_EAT", 61 }, { "PHOTO_POSE_SLEEP", 100 },
}
PH.AGAIN = 4 -- seconds from one start of a pose that plays once to the next
-- Backdrops (U342): the world itself (the interface hidden), the place's loading screen (a dungeon's: outside one we
-- know none), the chapter's picture, three studio colours and our four painted sets (Media\Photo*.tga, made in the
-- Gemini app; one whose picture is missing is left out).
PH.BACKDROPS = { "world", "dungeon", "chapter", "light", "studio", "colours", "tavern", "camp", "road", "throne" }
PH.SETS = { tavern = "PhotoTavern", camp = "PhotoCamp", road = "PhotoRoad", throne = "PhotoThrone" }
-- Light to match, the scene's one light: { ambient, diffuse, direction }. "world" follows the realm's hour.
PH.LIGHTS = {
  day = { { 0.6, 0.57, 0.55 }, { 0.95, 0.9, 0.82 }, { -0.7, 0.3, -0.65 } },
  dusk = { { 0.42, 0.34, 0.36 }, { 1, 0.62, 0.38 }, { -0.9, 0.45, -0.2 } },
  night = { { 0.2, 0.24, 0.38 }, { 0.42, 0.52, 0.85 }, { -0.6, 0.3, -0.7 } },
  fire = { { 0.24, 0.16, 0.12 }, { 1, 0.58, 0.24 }, { -0.95, 0.15, 0.1 } },
}
PH.LIGHT_KEYS = { "day", "dusk", "night", "fire", "world" }
-- Frames: none, the Chronicle page (U340's border), the game's gold frame, the book's leather. Not picked: the
-- window's own (the Chronicle page in Book, none in Frame).
PH.FRAMES = { "none", "chronicle", "gold", "leather" }
PH.GOLD_EDGE = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border"
-- Scenes (the bar): a backdrop with its light, the frame the window's own. "own" is the side panel's last mix.
PH.SCENES = { "world", "studio", "chapter", "dungeon", "tavern", "camp", "road", "throne" }
PH.SCENE_LIGHT = { world = "world", studio = "day", chapter = "day", dungeon = "day", tavern = "fire", camp = "fire",
  road = "day", throne = "day" }
PH.TABS = { "backdrop", "light", "frame", "poses", "props" }
PH.PANEL_W, PH.ROW_H, PH.PANEL_POSES = 340, 26, 12
-- A pet stands this far behind its owner (yards), and this part of a place to the right: in front, a bear hid the next
-- Adventurer and their name (the check of 11 Dec 2026).
PH.PET = { -0.6, 0.5 }
-- What is remembered on every character (ns.db.photo), with its first value. frameKind false: the window's own.
PH.KEEP = { backdrop = "world", light = "world", frameKind = false, own = false, weapons = false, pets = true,
  mounts = false, showNames = true, showCaption = true }
PH.rides = {} -- [name] = the mount ID each one last rode (false: none), as they answered this session

---------------------------------------------------------------------------
-- Where everyone stands
---------------------------------------------------------------------------
-- How many rows n stand in: rows of `row` at most.
function PH.Rows(n, row) return math.max(1, math.ceil(n / row)) end

-- n places in rows of `row` at most, as even as can be (10 in two rows of five, the front row the fuller one): the
-- first in the middle of the front row, the next beside them in turn (right, left, right, ...), each row behind the
-- last. Each row stands between the heads of the row in front (straight behind it, the faces were hidden): half a
-- place to the side when the counts alone do not do it, to the right and the left in turn. { x (forward), y (right) }
-- in yards, the front row at x = 0.
function PH.Places(n, row, gap, back)
  local out = {}
  local rows = PH.Rows(n, row)
  local i, phase, sign = 0, nil, 1
  for r = 0, rows - 1 do
    local count = math.ceil((n - i) / (rows - r))
    -- Where the row stands across, in places: an even count is half a place off the middle.
    local base = count % 2 == 0 and 0.5 or 0
    local off = 0
    if phase then
      off = (phase + 0.5 - base) % 1
      if off > 0 then off, sign = off * sign, -sign end
    end
    phase = (base + off) % 1
    for k = 1, count do
      local side = k % 2 == 0 and k / 2 or -(k - 1) / 2
      out[#out + 1] = { x = -r * back, y = (side - base + off) * gap }
    end
    i = i + count
  end
  return out
end

-- How far the camera looks down for a group of n: more for every row, so the rows behind show over the heads.
function PH.Pitch(n, row)
  return math.min(PH.PITCH_MAX, PH.PITCH + PH.ROW_PITCH * (PH.Rows(n, row) - 1))
end

-- How far the camera stands to fit a row of n (and the rows behind): the first guess, before PH:Fit measures.
function PH.Distance(n, row, gap)
  local front = math.min(n, row)
  local rows = math.ceil(math.max(n, 1) / row)
  return math.max(3.6, (front - 1) * gap * 0.85 + 2.6) + (rows - 1) * 0.8
end

-- The camera's distance and height that frame a group: `span` is how tall and wide it shows now (in pixels), `mid`
-- where its middle shows (pixels from the bottom). The group should take FILL of the screen's height (or WIDE of
-- its width) with its middle at AIM. A thing's size on the screen goes with 1 / distance, so one step comes close
-- and a second one lands.
PH.FILL, PH.WIDE, PH.AIM = 0.62, 0.8, 0.5
function PH.Framing(dist, tz, spanH, spanW, mid, screenW, screenH, height)
  local k = math.max(spanH / (screenH * PH.FILL), spanW / (screenW * PH.WIDE))
  if k <= 0 then return dist, tz end
  -- pixels per yard after the move; the middle moves towards the screen's centre as the camera backs off.
  local perYard = spanH / height / k
  local centre = screenH / 2
  local midAfter = centre + (mid - centre) / k
  return dist * k, tz + (midAfter - screenH * PH.AIM) / perYard
end

---------------------------------------------------------------------------
-- Models
---------------------------------------------------------------------------
-- The pose an actor holds. A model loads after SetModelByUnit returns and then takes the unit's own stance: you
-- crouched as on your mount in the twelve-person photo (seen in the check, 30 Oct 2026). It is set again once loaded.
local function hold(a, pose)
  if a.riding then a.anim, a.once = nil, nil; return end -- (on a mount: the ride's own pose, AttachToMount)
  a.anim, a.once, a.since = pose[2], pose[3], GetTime()
  a:SetAnimation(pose[2])
end
-- drawn: its model came in once (the tour waits for them, PH:Drawn).
local function onLoaded(a) a.drawn = true; if a.anim then a:SetAnimation(a.anim) end end
local function newActor(scene)
  local a = scene:CreateActor()
  if a.SetScript then a.tells = pcall(a.SetScript, a, "OnModelLoaded", onLoaded) end
  return a
end

-- A pose that plays once starts again every AGAIN seconds (a ticker while the photo is open). The game says nothing
-- when it ends: an actor made in Lua takes no OnAnimFinished handler (check of 30 Oct 2026; only Blizzard's XML
-- templates have one). A frame of standing first, as setting the same animation again may not start it over. PH.restarts
-- counts them, for the self-test.
function PH:Again(now)
  for _, c in ipairs(self.cast or {}) do
    local a = c.actor
    if a.once and now - a.since >= self.AGAIN then
      a.since = now
      self.restarts = (self.restarts or 0) + 1
      a:SetAnimation(0)
      ns.After(0, function() if a.once then a:SetAnimation(a.anim) end end)
    end
  end
end

-- Loads a member's model when the game can draw them now (also with the photo closed, while grouped). Returns the
-- actor once it has a model (now or earlier this session). No actors are made in combat.
function PH:Load(name)
  local a = self.actors[name]
  local unit = ns.Models:DrawableUnit(name)
  if not unit or not self.frame then return a and a.loaded and a or nil end
  if not a then
    if Combat:InCombat() then return nil end
    a = newActor(self.frame.scene)
    self.actors[name] = a
  end
  -- sheathed unless Weapons drawn (U342); the game says false when the unit cannot be drawn.
  a.drawn = nil
  if a:SetModelByUnit(unit, not PH.weapons) ~= false then a.loaded = true end
  return a.loaded and a or nil
end

-- A stand-in (developer tools and the tour, one character): your own model under another member's name.
function PH:StandIn(name)
  local key = "standin:" .. name
  local a = self.actors[key]
  if not a then
    if Combat:InCombat() then return nil end
    a = newActor(self.frame.scene)
    self.actors[key] = a
  end
  a.drawn = nil
  if a:SetModelByUnit("player", not PH.weapons) ~= false then a.loaded = true end
  return a.loaded and a or nil
end

-- Every model in the photo came in (where the game says when: an actor without OnModelLoaded counts as drawn).
function PH:Drawn()
  for _, c in ipairs(self.cast or {}) do
    if c.actor.tells and not c.actor.drawn then return false end
  end
  return true
end

-- In the background: the members in your group whom the game can draw now, once each. Opening the photo loads them
-- all again (fresh gear); reloading them every TICK with the photo closed made the game stutter (7 Nov 2026).
function PH:Preload(name)
  local a = self.actors[name]
  if not (a and a.loaded) then self:Load(name) end
end

function PH:Tick()
  local f = F:Current()
  if not f or not self.frame then return end
  for name in pairs(f.members) do
    if name ~= ns.Me() then self:Preload(name) end
  end
end

---------------------------------------------------------------------------
-- The screen
---------------------------------------------------------------------------
local function shadow(fs) fs:SetShadowOffset(1, -1); fs:SetShadowColor(0, 0, 0, 1) end

-- A band of black fading out from one edge (top or bottom), so the words over a bright world stay readable.
local function fade(parent, edge, h, alpha)
  local t = parent:CreateTexture(nil, "BORDER")
  t:SetPoint(edge .. "LEFT"); t:SetPoint(edge .. "RIGHT"); t:SetHeight(h)
  t:SetColorTexture(1, 1, 1, 1)
  local dark, clear = CreateColor(0, 0, 0, alpha), CreateColor(0, 0, 0, 0)
  if edge == "TOP" then t:SetGradient("VERTICAL", clear, dark) else t:SetGradient("VERTICAL", dark, clear) end
  return t
end

-- A stepper for the bar: the game's page arrows round a light label.
local function stepper(parent, width, onDown, onUp, getText)
  local s = UI.Stepper(parent, onDown, onUp, getText)
  s.value:SetWidth(width)
  -- As a role, so the theme does not paint it back to the book's ink (dark on the dark bar; seen in the tour).
  Theme:TextColor(s.value, "goldText")
  shadow(s.value)
  s:SetWidth(26 + 4 + width + 4 + 26)
  s:Refresh()
  return s
end

function PH:Build()
  if self.frame then return self.frame end
  if Combat:InCombat() then return nil end
  self:Restore()
  -- No parent: it stays when the interface (UIParent) hides; the interface's scale, so sizes match the book's.
  local f = CreateFrame("Frame", nil, nil)
  f:SetFrameStrata("FULLSCREEN_DIALOG")
  f:SetScale(UIParent:GetEffectiveScale())
  f:SetAllPoints(UIParent)
  f:EnableMouse(true)
  f:EnableKeyboard(true)
  -- Escape closes it; every other key goes on to the game (the screenshot key too).
  f:SetScript("OnKeyDown", function(frame, key)
    local esc = key == "ESCAPE"
    frame:SetPropagateKeyboardInput(not esc)
    if esc then PH:Close() end
  end)
  f:Hide()

  -- The backdrop (none over the world) and a darker veil over pictures.
  f.bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  f.bg:SetAllPoints()
  f.veil = f:CreateTexture(nil, "BACKGROUND", nil, -7)
  f.veil:SetAllPoints()
  f.veil:SetColorTexture(0, 0, 0, 0.35)
  f.fadeTop = fade(f, "TOP", 150, 0.6)
  f.fadeBottom = fade(f, "BOTTOM", 190, 0.75)

  -- The scene: one camera, one light.
  local s = CreateFrame("ModelScene", nil, f)
  s:SetAllPoints()
  s:SetCameraNearClip(0.1)
  s:SetCameraFarClip(200)
  s:SetCameraFieldOfView(0.75)
  s:SetLightVisible(true)
  s:SetLightType((Enum and Enum.ModelLightType and Enum.ModelLightType.Directional) or 1)
  s:SetLightDirection(-0.7, 0.3, -0.65)
  s:SetLightAmbientColor(0.6, 0.57, 0.55)
  s:SetLightDiffuseColor(0.95, 0.9, 0.82)
  s:EnableMouse(true)
  s:EnableMouseWheel(true)
  s:SetScript("OnMouseDown", function(_, button)
    local x, y = GetCursorPosition()
    PH.drag = { button = button, x = x, y = y }
    if button == "LeftButton" then PH:Choose(PH:At(x, y)) end
  end)
  s:SetScript("OnMouseUp", function() PH.drag = nil end)
  s:SetScript("OnUpdate", function() PH:Dragging() end)
  s:SetScript("OnMouseWheel", function(_, delta) PH:Zoom(delta) end)
  f.scene = s

  -- Names under everyone's feet, above the scene.
  f.over = CreateFrame("Frame", nil, f)
  f.over:SetAllPoints()
  f.over:SetFrameLevel(s:GetFrameLevel() + 5)
  f.labels = {}

  -- Window: Book (U340, the owner's pick "Banner and photo"): the photo as a picture pasted into the Chronicle, a
  -- parchment border round the scene (one sheet across its four sides), brass photo corners on it when their picture
  -- is there, the caption in ink under it. Shown by PH:Mount.
  f.mount = CreateFrame("Frame", nil, f)
  f.mount:SetAllPoints()
  f.mount:SetFrameLevel(s:GetFrameLevel() + 3)
  -- U342: the same border in the book's leather (dark as the book's own) or dark round the game's gold frame.
  f.mount.sides, f.mount.leather, f.mount.dark = {}, {}, {}
  for i = 1, 4 do
    local t = UI.PagePaper(f.mount, "BACKGROUND", 0)
    t.base = { t:GetTexCoord() }
    f.mount.sides[i] = t
    local l = f.mount:CreateTexture(nil, "BACKGROUND", nil, 0)
    if l:SetTexture(ns.MEDIA .. "BookFront") == false then Theme:Fill(l, "frame") else ns.Book.Leather(l) end
    l.base = { 0, 0, 0, 1, 1, 0, 1, 1 }
    f.mount.leather[i] = l
    local d = f.mount:CreateTexture(nil, "BACKGROUND", nil, 0)
    d:SetColorTexture(0.045, 0.035, 0.025, 1)
    f.mount.dark[i] = d
  end
  for _, sd in ipairs({ f.mount.sides, f.mount.leather, f.mount.dark }) do
    sd[1]:SetPoint("TOPLEFT"); sd[1]:SetPoint("BOTTOMRIGHT", s, "TOPRIGHT", PH.MOUNT, 0)
    sd[2]:SetPoint("TOPLEFT", s, "BOTTOMLEFT", -PH.MOUNT, 0); sd[2]:SetPoint("BOTTOMRIGHT")
    sd[3]:SetPoint("TOPLEFT", s, "TOPLEFT", -PH.MOUNT, 0); sd[3]:SetPoint("BOTTOMRIGHT", s, "BOTTOMLEFT")
    sd[4]:SetPoint("TOPLEFT", s, "TOPRIGHT"); sd[4]:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", PH.MOUNT, 0)
  end
  -- The game's gold dialog edge round the photo; left out of the choices where the client lacks the picture.
  f.mount.gold = CreateFrame("Frame", nil, f.mount, "BackdropTemplate")
  f.mount.gold:SetPoint("TOPLEFT", s, "TOPLEFT", -10, 10); f.mount.gold:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 10, -10)
  f.mount.gold:SetBackdrop({ edgeFile = PH.GOLD_EDGE, edgeSize = 32 })
  local probe = f.mount:CreateTexture()
  self.goldOk = probe:SetTexture(PH.GOLD_EDGE) ~= false
  probe:Hide()
  f.mount.corners = {}
  for i, c in ipairs({ { "TOPLEFT", 0, 1, 0, 1 }, { "TOPRIGHT", 1, 0, 0, 1 }, { "BOTTOMLEFT", 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, 0, 1, 0 } }) do
    local t = f.mount:CreateTexture(nil, "ARTWORK")
    t:SetSize(PH.CORNER, PH.CORNER)
    t:SetPoint(c[1], s, c[1], c[1]:find("LEFT") and -4 or 4, c[1]:find("TOP") and 4 or -4)
    t.ok = t:SetTexture(ns.MEDIA .. "BookPhotoCorner") ~= false
    t:SetShown(t.ok)
    t:SetTexCoord(c[2], c[3], c[4], c[5])
    f.mount.corners[i] = t
  end
  f.mount:Hide()

  -- The caption, top left: the crest, the fellowship's name, and where and when.
  f.caption = CreateFrame("Frame", nil, f.over)
  f.caption:SetPoint("TOPLEFT", 40, -36)
  f.caption:SetSize(700, 72)
  f.crest = UI.Crest(f.caption, 52, 64)
  f.crest:SetPoint("TOPLEFT")
  f.title = UI.Text(f.caption, 28, "goldText", "title")
  f.title:SetPoint("TOPLEFT", f.crest, "TOPRIGHT", 16, -6)
  shadow(f.title)
  f.sub = UI.Text(f.caption, 14, "chipText")
  f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
  shadow(f.sub)

  -- The controls: a dark band at the bottom, the hint above it. All hidden for the photo. Who is not there is not
  -- named (the owner, 31 Oct 2026: a photo shows only who is there).
  f.chrome = CreateFrame("Frame", nil, f.over)
  f.chrome:SetAllPoints()
  local bar = CreateFrame("Frame", nil, f.chrome)
  bar:SetPoint("BOTTOMLEFT"); bar:SetPoint("BOTTOMRIGHT"); bar:SetHeight(60)
  bar.bg = bar:CreateTexture(nil, "BACKGROUND")
  bar.bg:SetAllPoints(); bar.bg:SetColorTexture(0.03, 0.02, 0.01, 0.82)
  bar.line = bar:CreateTexture(nil, "BORDER")
  bar.line:SetPoint("TOPLEFT"); bar.line:SetPoint("TOPRIGHT"); bar.line:SetHeight(1)
  bar.line:SetColorTexture(Theme:RGBA("gold"))
  f.bar = bar
  f.pose = stepper(bar, 220, function() PH:StepPose(-1) end, function() PH:StepPose(1) end, function() return PH:PoseText() end)
  f.pose:SetPoint("LEFT", 24, 0)
  f.scenes = stepper(bar, 180, function() PH:StepScene(-1) end, function() PH:StepScene(1) end,
    function() return L.PHOTO_SCENE:format(L["PHOTO_SCENE_" .. PH:Scene():upper()]) end)
  f.scenes:SetPoint("LEFT", f.pose, "RIGHT", 24, 0)
  f.change = UI.TextButton(bar, L.PHOTO_CHANGE, function() PH:Panel(not PH.frame.panel:IsShown()) end, "plain", 13)
  f.change:SetPoint("LEFT", f.scenes, "RIGHT", 8, 0)
  f.names = UI.Checkbox(bar, function() return PH.showNames end, function(v) PH.showNames = v; PH:Labels(); PH:Save() end)
  f.names:SetPoint("LEFT", f.change, "RIGHT", 20, 0)
  f.namesText = UI.Text(bar, 13, "goldText")
  f.namesText:SetPoint("LEFT", f.names, "RIGHT", 2, 0)
  f.namesText:SetText(L.PHOTO_NAMES)
  f.cap = UI.Checkbox(bar, function() return PH.showCaption end,
    function(v) PH.showCaption = v; f.caption:SetShown(v); PH:Save() end)
  f.cap:SetPoint("LEFT", f.namesText, "RIGHT", 16, 0)
  f.capText = UI.Text(bar, 13, "goldText")
  f.capText:SetPoint("LEFT", f.cap, "RIGHT", 2, 0)
  f.capText:SetText(L.PHOTO_CAPTION)
  f.mountsBox = UI.Checkbox(bar, function() return PH.mounts end, function(v) PH:SetMounts(v) end)
  f.mountsBox:SetPoint("LEFT", f.capText, "RIGHT", 16, 0)
  f.mountsText = UI.Text(bar, 13, "goldText")
  f.mountsText:SetPoint("LEFT", f.mountsBox, "RIGHT", 2, 0)
  f.mountsText:SetText(L.PHOTO_MOUNTS)
  f.close = UI.TextButton(bar, L.PHOTO_CLOSE, function() PH:Close() end, "plain", 13)
  f.close:SetPoint("RIGHT", -24, 0)
  f.take = UI.TextButton(bar, L.PHOTO_TAKE, function() PH:Take() end, "primary", 14)
  f.take:SetPoint("RIGHT", f.close, "LEFT", -10, 0)
  f.look = UI.TextButton(bar, L.PHOTO_LOOK, function() PH:Look(true) end, "plain", 13)
  f.look:SetPoint("RIGHT", f.take, "LEFT", -10, 0)
  f.hint = UI.Text(f.chrome, 13, "chipText", "body", "CENTER") -- (13: tiny at 12, the check of 29 Nov 2026, shot 069)
  f.hint:SetPoint("BOTTOM", bar, "TOP", 0, 10)
  f.hint:SetText(L.PHOTO_HINT)
  shadow(f.hint)
  -- Looking around: what to do, and the way back to the photo.
  f.looking = CreateFrame("Frame", nil, f.over)
  f.looking:SetPoint("BOTTOMLEFT"); f.looking:SetPoint("BOTTOMRIGHT"); f.looking:SetHeight(90)
  f.looking.back = UI.TextButton(f.looking, L.PHOTO_LOOK_DONE, function() PH:Look(false) end, "primary", 14)
  f.looking.back:SetPoint("BOTTOM", 0, 18)
  f.looking.text = UI.Text(f.looking, 13, "goldText", "body", "CENTER")
  f.looking.text:SetPoint("BOTTOM", f.looking.back, "TOP", 0, 10)
  f.looking.text:SetText(L.PHOTO_LOOK_HINT)
  shadow(f.looking.text)
  f.looking:Hide()
  -- After a photo: where it went.
  f.saved = UI.Text(f.over, 14, "goldText", "body", "CENTER")
  f.saved:SetPoint("TOP", s, "TOP", 0, -40)
  shadow(f.saved)
  f.saved:Hide()
  self:BuildPanel(f)

  self.frame = f
  -- (After the caption's own painters: in the mount it stays in ink when the theme repaints.)
  Theme:Register(function() PH:PaintCaption() end)
  return f
end

-- The frame round the photo (PH.FRAMES; true is the Chronicle page, Window: Book's mount of U340), or none: the whole
-- screen with the caption top left. The scene, and so the framing, the clicks and the names, is the picture inside
-- the border.
function PH:Mount(kind)
  if kind == true then kind = "chronicle" elseif not kind then kind = "none" end
  local fr = self.frame
  local s, m = fr.scene, fr.mount
  local on = kind ~= "none"
  self.mounted = kind
  s:ClearAllPoints()
  if on then
    s:SetPoint("TOPLEFT", fr, "TOPLEFT", self.MOUNT, -self.MOUNT)
    s:SetPoint("BOTTOMRIGHT", fr, "BOTTOMRIGHT", -self.MOUNT, self.MOUNT_FOOT)
  else s:SetAllPoints() end
  m:SetShown(on)
  for i = 1, 4 do
    m.sides[i]:SetShown(kind == "chronicle"); m.leather[i]:SetShown(kind == "leather"); m.dark[i]:SetShown(kind == "gold")
  end
  for _, c in ipairs(m.corners) do c:SetShown(kind == "chronicle" and c.ok) end
  m.gold:SetShown(kind == "gold")
  fr.fadeTop:SetShown(not on); fr.fadeBottom:SetShown(not on)
  fr.caption:ClearAllPoints()
  if on then fr.caption:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -14) else fr.caption:SetPoint("TOPLEFT", 40, -36) end
  -- Each side shows its own part of one sheet (the screen's): the paper, or the leather.
  local w, h = UIParent:GetWidth(), UIParent:GetHeight()
  if on and w and h and w > 0 and h > 0 then
    local mx, my, foot = self.MOUNT / w, self.MOUNT / h, 1 - self.MOUNT_FOOT / h
    for _, set in ipairs({ m.sides, m.leather }) do
      for i, part in ipairs({ { 0, 1, 0, my }, { 0, 1, foot, 1 }, { 0, mx, my, foot }, { 1 - mx, 1, my, foot } }) do
        local t = set[i]
        local l, top, _, bottom, r = unpack(t.base)
        if l and r then
          t:SetTexCoord(l + (r - l) * part[1], l + (r - l) * part[2], top + (bottom - top) * part[3], top + (bottom - top) * part[4])
        end
      end
    end
  end
  self:PaintCaption()
end

-- The frame shown: the one picked, else the window's own.
function PH:FrameNow()
  local k = self.frameKind
  for _, x in ipairs(self.FRAMES) do
    if x == k and (k ~= "gold" or self.goldOk) then return k end
  end
  return ns.Book:On() and "chronicle" or "none"
end

function PH:PaintCaption()
  local fr, book = self.frame, self.mounted == "chronicle"
  if not fr then return end
  fr.title:SetTextColor(Theme:RGBA(book and "ink" or "goldText"))
  fr.sub:SetTextColor(Theme:RGBA(book and "ink2" or "chipText"))
  -- (The hint too: on the mount's paper in ink, light grey read faintly there; the check of 29 Nov 2026.)
  fr.hint:SetTextColor(Theme:RGBA(book and "ink2" or "chipText"))
  for _, x in ipairs({ fr.title, fr.sub, fr.hint }) do x:SetShadowOffset(book and 0 or 1, book and 0 or -1) end
end

---------------------------------------------------------------------------
-- Opening, arranging, closing
---------------------------------------------------------------------------
-- The dungeon of this photo: the one you are in, or the one whose picture banner is up (UI/Picture.lua).
function PH:DungeonHere()
  local _, kind, _, _, _, _, _, instID = GetInstanceInfo()
  if kind == "party" or kind == "raid" then
    local keys = ns.Clears:KeysHere(instID, (GetInstanceInfo()))
    if keys[1] then return keys[1] end
  end
  local pic = ns.Picture
  return pic and pic.frame and pic.frame:IsShown() and pic.key or nil
end

-- Who stands in the photo, the leader first (in the middle): those with a model, the others missing. With
-- standIns (developer tools), the missing stand in as yourself; extra adds pretend members (a big fellowship).
function PH:Cast(f, standIns, extra)
  local names = F:Members(f)
  for _, n in ipairs(extra or {}) do names[#names + 1] = n end
  table.sort(names, function(a, b)
    if (a == f.leader) ~= (b == f.leader) then return a == f.leader end
    return a < b
  end)
  local cast, missing = {}, {}
  for _, name in ipairs(names) do
    local a, stand = self:Load(name), nil
    if not a and standIns then a = self:StandIn(name); stand = a ~= nil or nil end
    if a then cast[#cast + 1] = { name = name, actor = a, standIn = stand } else missing[#missing + 1] = name end
  end
  return cast, missing
end

function PH:Open(opts)
  opts = opts or {}
  if Combat:InCombat() then ns:Toast(nil, L.PHOTO_TITLE, L.PHOTO_COMBAT); return false end
  local f = F:Current()
  if not f or not self:Build() then return false end
  local fr = self.frame
  fr:SetScale(UIParent:GetEffectiveScale()) -- the interface's scale may have changed
  for _, a in pairs(self.actors) do
    if a.riding then self:Unride(a) end
    a:Hide()
  end
  local cast, missing = self:Cast(f, opts.standIns, opts.extra)
  self.cast, self.missing, self.chosen, self.key = cast, missing, nil, self:DungeonHere()
  self.gap, self.height, self.measured = self.GAP, self.HEIGHT, false
  -- Everyone stands again, and the bar says so (it kept the last photo's "Everyone: Salute"; seen in the check).
  self.allPose = nil
  self.pitch = PH.Pitch(#cast, self.ROW)
  local places = PH.Places(#cast, self.ROW, self.gap, self.BACK)
  for i, c in ipairs(cast) do
    c.x, c.y, c.pose = places[i].x, places[i].y, 1
    c.actor:SetPosition(c.x, c.y, 0)
    c.actor:SetYaw(0)
    hold(c.actor, self.POSES[1])
    c.actor:Show()
    -- 20 with the class icon in front, like the game's nameplates (U16, 31 Oct 2026: 14 was hard to read at 4K).
    local label = fr.labels[i] or UI.Text(fr.over, PH.NAME_SIZE, "white", "title", "CENTER")
    shadow(label)
    -- A dark plate behind each name: over a bright floor the names could hardly be read (the check of 28 Nov 2026
    -- 15:28).
    if not label.plate then
      label.plate = fr.over:CreateTexture(nil, "BACKGROUND")
      label.plate:SetColorTexture(0, 0, 0, PH.PLATE)
      label.plate:SetPoint("TOPLEFT", label, "TOPLEFT", -8, 3); label.plate:SetPoint("BOTTOMRIGHT", label, "BOTTOMRIGHT", 8, -3)
      hooksecurefunc(label, "SetShown", function(l, on) l.plate:SetShown(on and true or false) end)
      hooksecurefunc(label, "Hide", function(l) l.plate:Hide() end)
      hooksecurefunc(label, "Show", function(l) l.plate:Show() end)
      label.plate:SetShown(label:IsShown())
    end
    fr.labels[i] = label
    c.label = label
  end
  for i = #cast + 1, #fr.labels do fr.labels[i]:Hide() end
  -- The caption: the fellowship, then the dungeon (or the chapter) and the day.
  fr.crest:Set(f.color, f.emblem)
  fr.title:SetText(f.name)
  local d = self.key and ns.Dungeon(self.key)
  local ch = ns.Journey:Current(f)
  local where = d and d[2] or (ch and L.PHOTO_CHAPTER:format(ns.Journey.Roman(ch.n), ch.name) or L.BN_JOURNEY_DONE)
  fr.sub:SetText(L.PHOTO_SUB:format(where, date(L.MO_DAY)))
  fr.caption:SetShown(self.showCaption)
  self.moving, self.moved = false, false
  self:Hint()
  fr.panel:Hide()
  self:Mount(self:FrameNow())
  -- The camera: a first guess, everyone in, the middle of the front row at chest height; PH:Fit measures and
  -- corrects it once the scene is on the screen.
  self.dist, self.tx, self.ty, self.tz = PH.Distance(#cast, self.ROW, self.GAP), 0, 0, 1.05
  self:Camera()
  self.zoom = nil
  self:SetLight(self.light)
  self:SetBackdrop(self.backdrop)
  self:Props()
  if self.mounts then self:AskRides() end
  self:Look(false)
  self:Refresh()
  -- The interface goes; the photo stays (it has no parent). The book comes back with the interface.
  self.book = ns.Window:IsOpen()
  if UIParent:IsShown() then self.hidUI = true; UIParent:Hide() end
  self:WorldNames(false)
  fr:Show()
  self:BarFit()
  -- The scene is drawn from the next frame on: measure and frame the group then, twice, then the names.
  ns.After(0, function()
    PH:Fit()
    ns.After(0, function() PH:Fit(); PH:Labels(); PH:Hold() end)
  end)
  -- A model that loads late is measured a moment later; the group is spaced and framed again then.
  ns.After(0.4, function()
    if PH:IsOpen() and not PH.measured then PH:Fit(); PH:Fit(); PH:Labels() end
    if PH:IsOpen() then PH:Hold() end
  end)
  if self.again then self.again:Cancel() end
  self.again = ns.NewTicker(0.25, function() PH:Again(GetTime()) end)
  return true
end

-- Everyone in their pose again, once the models have loaded (see hold).
function PH:Hold()
  for _, c in ipairs(self.cast or {}) do hold(c.actor, self.POSES[c.pose]) end
end

function PH:IsOpen() return self.frame ~= nil and self.frame:IsShown() end

function PH:Close()
  if not self.frame then return end
  self.moving = false
  self:Look(false)
  self.frame:Hide()
  self.drag = nil
  if self.again then self.again:Cancel(); self.again = nil end
  self:WorldNames(true)
  self:GameCamera(false)
  if self.hidUI then
    self.hidUI = nil
    -- UIParent's OnShow closes the game's windows (CloseAllWindows), and the book is one of them (UISpecialFrames):
    -- it closed under the photo (seen in the check, 29 Oct 2026). Out of that list while the interface comes back.
    local name = ns.Window.frame and ns.Window.frame:GetName()
    local at
    for i, n in ipairs(UISpecialFrames or {}) do if n == name then at = i end end
    if at then table.remove(UISpecialFrames, at) end
    UIParent:Show()
    if at then table.insert(UISpecialFrames, at, name) end
    if self.book and not ns.Window:IsOpen() then ns.Window.frame:Show() end
  end
  self.book = nil
end

-- Nameplates and the names over heads belong to the world, not the interface: they stay when it hides and stood
-- over the photo (seen in the check). Off while the photo is open; saved first, so a reload with the photo open
-- puts them back at the next login.
-- Hostile, interactive and special NPCs and pets have names of their own ("Gnoll Assailant" stood over the photo in
-- the check of 30 Oct 2026); a name this client does not have is left alone.
-- (nameplateShowFriendlyPlayers / Npcs: Midnight's names, as the client lists them; retail 12.1.5 has no
-- nameplateShowFriends, 31 Oct 2026.)
PH.WORLD_CVARS = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowFriends", "nameplateShowFriendlyPlayers",
  "nameplateShowFriendlyNpcs", "UnitNameNPC",
  "UnitNameOwn", "UnitNameFriendlyPlayerName", "UnitNameEnemyPlayerName", "UnitNameNonCombatCreatureName",
  "UnitNameHostleNPC", "UnitNameInteractiveNPC", "UnitNameFriendlySpecialNPCName", "UnitNameFriendlyPetName",
  "UnitNameFriendlyGuardianName", "UnitNameFriendlyTotemName", "UnitNameFriendlyMinionName", "UnitNameEnemyPetName",
  "UnitNameEnemyGuardianName", "UnitNameEnemyTotemName", "UnitNameEnemyMinionName" }
function PH:WorldNames(on)
  local cv = C_CVar
  if not cv or not ns.char then return end
  if on then
    for k, v in pairs(ns.char.photoCVars or {}) do pcall(cv.SetCVar, k, v) end
    ns.char.photoCVars = nil
  elseif not ns.char.photoCVars then
    local saved = {}
    for _, k in ipairs(self.WORLD_CVARS) do
      local v = cv.GetCVar(k)
      if v ~= nil and v ~= "0" then saved[k] = v; pcall(cv.SetCVar, k, "0") end
    end
    ns.char.photoCVars = saved
  end
end

-- Over the world, the game's camera in first person: your own character goes, and the world is the backdrop. Its
-- distance is saved first (also over a reload with the photo open) and comes back when the photo closes: all the
-- way in and back by the difference (the fire's FU.CameraTo: "in 50, out by it" summed below 0 and stayed in first
-- person, the check of 29 Nov 2026 19:18). Given back a moment ago, the camera may still be gliding out: then the
-- distance it is going to is saved, not where it is (the tour's photos one after the other).
function PH:GameCamera(first)
  local FU = ns.FiresideUI
  if not ns.char then return end
  if first then
    if ns.char.photoZoom == nil then ns.char.photoZoom = FU.CameraNow() end
    FU.CameraTo(0)
  elseif ns.char.photoZoom ~= nil then
    local was = ns.char.photoZoom
    ns.char.photoZoom = nil
    FU.CameraTo(was)
  end
end

-- Look around (the world backdrop): the controls go and the mouse and the wheel go to the game, so you walk, turn
-- and zoom as always to find the place; the group stays where it stands on the screen. Back to the photo with the
-- button (Esc closes the photo as always).
function PH:Look(on)
  local fr = self.frame
  if not fr then return end
  self.looking = on and true or false
  if on then ns.FiresideUI.zoomTo = nil end -- (the wheel is yours now: the camera is where it is, not where we sent it)
  fr:EnableMouse(not on)
  fr.scene:EnableMouse(not on)
  fr.scene:EnableMouseWheel(not on)
  fr.looking:SetShown(on)
  if on then self.drag = nil; self:Choose(nil) end
  self:Chrome(not on)
end

-- How wide and tall the widest and the tallest member stand, from the models' own bounds (yards), or nil while the
-- game cannot say. A troll's shoulders and weapons took more than GAP and overlapped the neighbour, and the heads
-- came near the top of the screen (seen in the seventh check).
function PH:Measure()
  local wide, tall
  for _, c in ipairs(self.cast) do
    local a = c.mount or c.actor
    if not a.GetActiveBoundingBox then return nil end
    local ok, x1, y1, z1, x2, y2, z2 = pcall(a.GetActiveBoundingBox, a)
    -- (Two vectors in some clients, six numbers in others.)
    if ok and type(x1) == "table" and type(y1) == "table" then
      x1, y1, z1, x2, y2, z2 = x1.x, x1.y, x1.z, y1.x, y1.y, y1.z
    end
    if not ok or type(z2) ~= "number" or type(z1) ~= "number" or z2 - z1 <= 0 then return nil end
    -- Across the row, whichever way the model is drawn: its width or its depth, the larger.
    wide = math.max(wide or 0, math.abs(y2 - y1), math.abs(x2 - x1))
    tall = math.max(tall or 0, (z2 - z1) * (c.mount and 1.5 or 1)) -- (on a mount: the rider sits above it)
  end
  return wide, tall
end

-- Spaces the cast by the widest member and frames by the tallest, once the models can be measured.
function PH:Spread()
  if self.measured then return end
  local wide, tall = self:Measure()
  if not wide then return end
  self.measured = true
  self.gap = ns.Clamp(wide + self.ROOM, self.GAP, 3)
  self.height = ns.Clamp(tall, 1, 4)
  -- (Moved by hand, U342: they stay where they were put, on their ride or off it.)
  local places = not self.moved and PH.Places(#self.cast, self.ROW, self.gap, self.BACK)
  for i, c in ipairs(self.cast) do
    if places then c.x, c.y = places[i].x, places[i].y end
    self:Place(c)
  end
end

-- A member where they stand (their mount, when riding), their pet beside them.
function PH:Place(c)
  local a = c.mount or c.actor
  a:SetPosition(c.x, c.y, 0)
  if c.pet then c.pet:SetPosition(c.x + self.PET[1], c.y + self.PET[2] * (self.gap or self.GAP), 0) end
end

-- The bar on one line; on a narrow screen (its ticks would run under Look around: about 1300 wide) the steppers at
-- the top and the ticks on a second line under them.
function PH:BarFit()
  local f = self.frame
  f.bar:SetHeight(60)
  f.pose:ClearAllPoints(); f.pose:SetPoint("LEFT", 24, 0)
  f.names:ClearAllPoints(); f.names:SetPoint("LEFT", f.change, "RIGHT", 20, 0)
  local r, l = f.mountsText:GetRight(), f.look:GetLeft()
  if r and l and r + 16 > l then
    f.bar:SetHeight(96)
    f.pose:ClearAllPoints(); f.pose:SetPoint("TOPLEFT", 24, -12)
    f.names:ClearAllPoints(); f.names:SetPoint("TOPLEFT", f.pose, "BOTTOMLEFT", 0, -10)
  end
end

-- Back in a row: everyone where the photo first put them, facing the camera.
function PH:InARow()
  local places = PH.Places(#self.cast, self.ROW, self.gap or self.GAP, self.BACK)
  for i, c in ipairs(self.cast) do
    c.x, c.y, c.yaw = places[i].x, places[i].y, 0
    local a = c.mount or c.actor
    a:SetYaw(0)
    self:Place(c)
  end
  self.moved = false
  self:Labels()
end

-- Framed again a frame later (a new frame or mounts change the picture's size or the group's); respace: spaced
-- again by the models too.
function PH:Refit(respace)
  if respace then self.measured = false end
  ns.After(0, function() if PH:IsOpen() then PH:Fit(); PH:Fit(); PH:Labels() end end)
end

-- Frames the group from what the scene draws (Project3DPointTo2D): the guessed distance showed only legs, about
-- 2.5 times too close (seen in the check, 29 Oct 2026). Each member's feet and the tallest one's head with room
-- above it, and half a place to each side.
function PH:Fit()
  local fr = self.frame
  if not fr or not fr:IsShown() or #self.cast == 0 then return end
  self:Spread()
  local s = fr.scene
  local eff = s:GetEffectiveScale()
  local w, h = (s:GetWidth() or 0) * eff, (s:GetHeight() or 0) * eff
  if w <= 0 or h <= 0 then return end
  local lo, hi, left, right
  local half, top = (self.gap or self.GAP) / 2, (self.height or self.HEIGHT) * self.HEADROOM
  for _, c in ipairs(self.cast) do
    for _, p in ipairs({ { c.y - half, 0 }, { c.y + half, top } }) do
      local px, py = s:Project3DPointTo2D(c.x, p[1], p[2])
      if not px or not py then return end
      lo, hi = math.min(lo or py, py), math.max(hi or py, py)
      left, right = math.min(left or px, px), math.max(right or px, px)
    end
  end
  if hi - lo < 1 then return end
  self.dist, self.tz = PH.Framing(self.dist, self.tz, hi - lo, right - left, (lo + hi) / 2, w, h, top)
  self.fit = self.dist
  self:Camera()
end

-- The camera on its target, from the front (the actors face +x), a little above.
function PH:Camera()
  local s = self.frame.scene
  local p = self.pitch or self.PITCH
  s:SetCameraOrientationByYawPitchRoll(math.pi, p, 0)
  s:SetCameraPosition(self.tx + self.dist * math.cos(p), self.ty, self.tz + self.dist * math.sin(p))
end

-- The wheel: from close up to far, measured from the framing PH:Fit found.
function PH:Zoom(delta)
  local fit = self.fit or self.dist
  self.dist = ns.Clamp(self.dist * (delta > 0 and 0.9 or 1.1), fit * self.ZOOM[1], fit * self.ZOOM[2])
  self:Camera()
  self:Labels()
end

-- The studio's colours, bottom then top: dark, light, and the fellowship's own (as its crest).
local function studio(kind, f)
  if kind == "light" then return { 0.62, 0.6, 0.56, 1 }, { 0.92, 0.9, 0.86, 1 } end
  if kind == "colours" then
    local r, g, b = ns.Hex((f and f.color) or ns.BANNERS[1][2])
    return { r * 0.25, g * 0.25, b * 0.25, 1 }, { r * 0.75, g * 0.75, b * 0.75, 1 }
  end
  return { 0.02, 0.015, 0.01, 1 }, { 0.16, 0.12, 0.08, 1 }
end

-- The backdrops shown now: the dungeon's only in one, a painted set only with its picture.
function PH:Backdrops()
  local list = {}
  self.setOk = self.setOk or {}
  for _, k in ipairs(self.BACKDROPS) do
    local set = self.SETS[k]
    if set and self.setOk[k] == nil and self.frame then
      local t = self.frame.over:CreateTexture()
      self.setOk[k] = t:SetTexture(ns.MEDIA .. set) ~= false
      t:Hide()
    end
    if (k ~= "dungeon" or self.key) and (not set or self.setOk[k]) then list[#list + 1] = k end
  end
  return list
end

function PH:SetBackdrop(kind)
  local fr, f = self.frame, F:Current()
  -- A backdrop not here now (the dungeon outside one, a painted set without its picture): the world. Here, not only at
  -- Open: your own mix keeps its backdrop from another photo (the audit of 11 Dec 2026).
  local here = false
  for _, k in ipairs(self:Backdrops()) do if k == kind then here = true end end
  if not here then kind = "world" end
  self.backdrop = kind
  -- The interface's size: the same as the photo's (same scale and place), and known before the photo is first shown.
  local w, h = UIParent:GetWidth(), UIParent:GetHeight()
  if kind == "world" then self:GameCamera(true) end
  fr.look:SetShown(kind == "world")
  fr.bg:SetShown(kind ~= "world")
  fr.veil:SetShown(kind == "chapter" or kind == "dungeon")
  fr.bg:SetTexCoord(0, 1, 0, 1)
  if kind == "studio" or kind == "light" or kind == "colours" then
    fr.bg:SetColorTexture(1, 1, 1, 1)
    UI.SetGradient(fr.bg, "VERTICAL", studio(kind, f))
  elseif self.SETS[kind] then
    fr.bg:SetGradient("VERTICAL", CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1))
    if fr.bg:SetTexture(ns.MEDIA .. self.SETS[kind]) ~= false then UI.Cover(fr.bg, 2, w, h, 0.5) end
  elseif kind == "chapter" and f then
    fr.bg:SetGradient("VERTICAL", CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1))
    ns.Pages:SetChapterArt(fr.bg, ns.Pages:ArtOf(f, ns.Journey:CurrentIndex(f)) or 1, w, h, 0.5)
  elseif kind == "dungeon" and self.key then
    fr.bg:SetGradient("VERTICAL", CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1))
    ns.SetDungeonArt(fr.bg, self.key, w, h)
  end
  self:Refresh()
end

-- The light the scene has now: the one picked, or as the world is (day inside a dungeon; dusk and night by the
-- realm's hour, as the game's sky).
function PH:LightNow()
  if self.light ~= "world" then return self.LIGHTS[self.light] and self.light or "day" end
  if IsInInstance() then return "day" end
  local hour = GetGameTime and GetGameTime() or 12
  if hour >= 7 and hour < 18 then return "day" end
  if (hour >= 18 and hour < 21) or (hour >= 5 and hour < 7) then return "dusk" end
  return "night"
end

function PH:SetLight(k)
  self.light = (self.LIGHTS[k] or k == "world") and k or "day"
  local l, s = self.LIGHTS[self:LightNow()], self.frame.scene
  s:SetLightAmbientColor(unpack(l[1]))
  s:SetLightDiffuseColor(unpack(l[2]))
  s:SetLightDirection(unpack(l[3]))
end

-- The scene now: the one whose backdrop and light these are with the window's own frame, else "own".
function PH:Scene()
  if not self.frameKind then
    for _, k in ipairs(self.SCENES) do
      if self.backdrop == k and self.light == self.SCENE_LIGHT[k] then return k end
    end
  end
  return "own"
end

function PH:SetScene(k)
  local o = k == "own" and self.own
  if o then
    self.frameKind = o.frameKind or false
    self:SetLight(o.light)
    self:SetBackdrop(o.backdrop)
  else
    self.frameKind = false
    self:SetLight(self.SCENE_LIGHT[k])
    self:SetBackdrop(k)
  end
  self:Mount(self:FrameNow())
  self:Refit()
  self:Save()
  self:Refresh()
end

-- The bar's Scene: the scenes there are here, then your own mix once you made one.
function PH:StepScene(dir)
  local list, have = {}, {}
  for _, k in ipairs(self:Backdrops()) do have[k] = true end
  for _, k in ipairs(self.SCENES) do if have[k] then list[#list + 1] = k end end
  if self.own then list[#list + 1] = "own" end
  local cur, at = self:Scene(), nil
  for i, k in ipairs(list) do if k == cur then at = i end end
  at = at or (dir > 0 and 0 or #list + 1)
  self:SetScene(list[(at - 1 + dir) % #list + 1])
end

-- A pick in the side panel. A mix that is no scene is kept as your own.
function PH:Pick(what, v)
  if what == "backdrop" then self:SetBackdrop(v)
  elseif what == "light" then self:SetLight(v)
  else
    self.frameKind = v ~= (ns.Book:On() and "chronicle" or "none") and v or false
    self:Mount(self:FrameNow())
    self:Refit()
  end
  if self:Scene() == "own" then self.own = { backdrop = self.backdrop, light = self.light, frameKind = self.frameKind } end
  self:Save()
  self:Refresh()
end

function PH:Restore()
  local t = ns.db and ns.db.photo or {}
  for k, v in pairs(self.KEEP) do
    if t[k] == nil then self[k] = v else self[k] = t[k] end
  end
end

function PH:Save()
  if not ns.db then return end
  local t = {}
  for k in pairs(self.KEEP) do t[k] = self[k] end
  ns.db.photo = t
end

-- The bar and the side panel, as they stand.
function PH:Refresh()
  local fr = self.frame
  if not fr then return end
  fr.pose:Refresh(); fr.scenes:Refresh(); fr.names:Refresh(); fr.cap:Refresh(); fr.mountsBox:Refresh()
  self:PanelRefresh()
end

function PH:Hint()
  self.frame.hint:SetText(self.moving and L.PHOTO_HINT_MOVE or L.PHOTO_HINT)
end

-- Whether a's model has animation id; where the game cannot say, it has.
local function has(a, id)
  if not (a and a.HasAnimation) then return true end
  return a:HasAnimation(id) and true or false
end

-- The next pose from cur that ok allows (what a model lacks is left out); none allowed: the next one, as before.
local function nextPose(cur, dir, ok)
  local n, at = #PH.POSES, cur
  for _ = 1, n do
    at = (at - 1 + dir) % n + 1
    if ok(PH.POSES[at][2]) then return at end
  end
  return (cur - 1 + dir) % n + 1
end

-- The pose of the one chosen, or everyone's (nobody chosen).
function PH:PoseText()
  local c = self.chosen and self.cast[self.chosen]
  return L.PHOTO_POSE:format(c and ns.Short(c.name) or L.PHOTO_EVERYONE, self:PoseName(self.chosen or 0))
end

-- The name of who's pose (0: everyone's).
function PH:PoseName(who)
  local c = who and who > 0 and self.cast[who]
  return L[self.POSES[(c and c.pose) or self.allPose or 1][1]]
end

-- who: the index of someone in the photo, 0 for everyone; nil: the one chosen, or everyone.
function PH:StepPose(dir, who)
  who = who or self.chosen or 0
  local c = who > 0 and self.cast[who]
  if c then
    c.pose = nextPose(c.pose, dir, function(id) return has(c.actor, id) end)
    hold(c.actor, self.POSES[c.pose])
  else
    self.allPose = nextPose(self.allPose or 1, dir, function(id)
      for _, x in ipairs(self.cast) do if has(x.actor, id) then return true end end
      return false
    end)
    for _, x in ipairs(self.cast) do x.pose = self.allPose end
    self:Hold()
  end
  self:Refresh()
end

function PH:SetWeapons(on)
  self.weapons = on and true or false
  for _, c in ipairs(self.cast or {}) do
    if c.actor.SetSheathed then c.actor:SetSheathed(not self.weapons) end
  end
  self:Save()
  self:Refresh()
end

function PH:SetPets(on)
  self.pets = on and true or false
  if self:IsOpen() then self:Props() end
  self:Save()
  self:Refresh()
end

function PH:SetMounts(on)
  self.mounts = on and true or false
  if self:IsOpen() then
    if self.mounts then self:AskRides() end
    self:Props()
    self:Refit(true)
  end
  self:Save()
  self:Refresh()
end

---------------------------------------------------------------------------
-- Props: the class pets and the mounts (U342)
---------------------------------------------------------------------------
-- The pet unit of a member's unit: yours, and those in your party or raid (hunters' and warlocks' pets).
function PH.PetUnit(unit)
  if unit == "player" then return "pet" end
  local kind, n = (unit or ""):match("^(%a+)(%d+)$")
  if kind == "party" or kind == "raid" then return kind .. "pet" .. n end
  return nil
end

-- A pet's creature display. Drawn by its unit, a hunter's bear came out white, with no fur or eyes (the check of 11 Dec
-- 2026), so a pet is drawn by its display, as the game's Stable draws it: yours from the Stable's active pets (by its
-- name), any other from a hidden model of the unit. Neither: no pet, never a white one. Also says which way it came.
function PH:PetDisplay(unit)
  local S = C_StableInfo
  if unit == "pet" and S and S.GetActivePetList then
    local name = UnitName("pet")
    for _, p in ipairs(not ns.Secret(name) and S.GetActivePetList() or {}) do
      local id = p.displayID
      if p.name == name and type(id) == "number" and id > 0 then return id, "stable" end
    end
  end
  local m = self.petProbe
  if not m then
    if Combat:InCombat() then return nil end
    m = CreateFrame("PlayerModel", nil, self.frame)
    m:SetSize(1, 1); m:SetAlpha(0)
    self.petProbe = m
  end
  if not (m.SetUnit and m.GetDisplayInfo) then return nil end
  m:SetUnit(unit)
  local id = m:GetDisplayInfo()
  if not ns.Secret(id) and type(id) == "number" and id > 0 then return id, "model" end
  return nil
end

-- Each one's pet and ride, as ticked. A stand-in has neither.
function PH:Props()
  for _, c in ipairs(self.cast or {}) do
    local key = "pet:" .. c.name
    local pet = self.actors[key]
    local unit = not c.standIn and PH.PetUnit(ns.Models:DrawableUnit(c.name))
    c.pet, c.petFrom = nil, nil
    local display, from
    if self.pets and unit and UnitExists(unit) then display, from = self:PetDisplay(unit) end
    if display then
      if not pet and not Combat:InCombat() then pet = newActor(self.frame.scene); self.actors[key] = pet end
      if pet and pet:SetModelByCreatureDisplayID(display) ~= false then
        c.pet, c.petFrom = pet, from
        pet:SetYaw(0); pet:Show()
      end
    end
    if pet and not c.pet then pet:Hide() end
    self:Ride(c)
    self:Place(c)
  end
end

-- Off the mount: standing again at full size, in their pose.
function PH:Unride(a)
  if a.DetachFromMount then a:DetachFromMount() end
  if a.SetRequestedScale then a:SetRequestedScale(1) end
  a.riding = nil
end

-- A rider on their last ride (yours from the mount journal, the others' as they answered), as the game's mount
-- journal seats you: the mount by its creature display, the rider scaled to it and attached with the mount's own
-- animation and spell visual. A mount that is a form (no rider) is left out.
function PH:Ride(c)
  local MJ = C_MountJournal
  local id = self.mounts and (c.name == ns.Me() and ns.char and ns.char.ride or self.rides[c.name])
  local display, selfMount, anim, kit, noRider
  if id and MJ and MJ.GetMountInfoExtraByID then
    local _
    display, _, _, selfMount, _, _, anim, kit, noRider = MJ.GetMountInfoExtraByID(id)
  end
  local a, key = c.actor, "mount:" .. c.name
  local m = self.actors[key]
  if type(display) == "number" and display > 0 and not selfMount and not noRider then
    if not m and not Combat:InCombat() then m = newActor(self.frame.scene); self.actors[key] = m end
    if m and m:SetModelByCreatureDisplayID(display) ~= false then
      m:SetYaw(c.yaw or 0)
      m:SetAnimation(0)
      m:Show()
      local k = m.CalculateMountScale and m:CalculateMountScale(a)
      if type(k) == "number" and k > 0 and a.SetRequestedScale then a:SetRequestedScale(1 / k) end
      a.riding = true
      m:AttachToMount(a, anim, kit)
      c.mount = m
      return
    end
  end
  if m then m:Hide() end
  if c.mount or a.riding then
    c.mount = nil
    self:Unride(a)
    a:SetYaw(c.yaw or 0)
    hold(a, self.POSES[c.pose or 1])
  end
end

-- Your last ride: the mount the journal says is active, kept on this character when you mount.
function PH:MyRide()
  local MJ = C_MountJournal
  if not (ns.char and IsMounted and IsMounted() and MJ and MJ.GetMountIDs) then return end
  for _, id in ipairs(MJ.GetMountIDs() or {}) do
    local _, _, _, active = MJ.GetMountInfoByID(id)
    if active then ns.char.ride = id; return end
  end
end

-- The others' rides, asked when a photo opens with Mounts ticked: everyone in it who is drawn as themselves. Not
-- inside a dungeon (addon messages wait there): the rides they gave earlier this session stand.
function PH:AskRides()
  local f = F:Current()
  if not f or Comm:Held() then return end
  local to = {}
  for _, c in ipairs(self.cast or {}) do
    if c.name ~= ns.Me() and not c.standIn then to[#to + 1] = c.name end
  end
  if #to > 0 then Comm:SendAll(to, "RIDEQ", { fid = f.id }, true, true) end
end

-- Your last ride for the others' photos: only while Share my gear is on (a mount is part of your look; the owner's
-- pick, 7 Dec 2026). Off, you stand in their photos.
function PH:RideToShare() return ns.Hero:SharingGear() and ns.char and ns.char.ride or nil end

Comm:On("RIDEQ", function(sender, d)
  local f = type(d) == "table" and F:Get(d.fid)
  if not f or f ~= F:Current() or not f.members[sender] or Comm:Held() then return end
  Comm:Send(sender, "RIDE", { fid = f.id, m = PH:RideToShare() }, true, true)
end)

Comm:On("RIDE", function(sender, d)
  local f = type(d) == "table" and F:Get(d.fid)
  if not f or f ~= F:Current() or not f.members[sender] then return end
  local id = tonumber(d.m)
  PH.rides[sender] = id and id > 0 and id < 1e7 and math.floor(id) or false -- (a mount's id, never a huge number)
  if not (PH:IsOpen() and PH.mounts) then return end
  for _, c in ipairs(PH.cast) do
    if c.name == sender then PH:Ride(c); PH:Place(c); PH:Refit(true) end
  end
end)

---------------------------------------------------------------------------
-- The side panel (Change...)
---------------------------------------------------------------------------
local BAR = "Interface\\Buttons\\WHITE8X8"

local function tabButton(parent, text, onClick)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetBackdrop({ bgFile = BAR, edgeFile = BAR, edgeSize = 1 })
  b.text = UI.Text(b, 13, "chipText", "body", "CENTER")
  b.text:SetPoint("CENTER")
  b.text:SetText(text)
  b:SetSize(math.max(40, b.text:GetStringWidth() + 16), 24)
  b:SetScript("OnClick", onClick)
  function b:SetOn(on)
    self:SetBackdropColor(on and 0.2 or 0.125, on and 0.14 or 0.09, on and 0.06 or 0.055, 1)
    self:SetBackdropBorderColor(on and 0.54 or 0.29, on and 0.42 or 0.22, on and 0.2 or 0.125, 1)
    Theme:TextColor(self.text, on and "goldText" or "chipText")
  end
  return b
end

-- The panel on the right, above the bar: its title, a tab for each part, the rows of the tab shown.
function PH:BuildPanel(f)
  local p = CreateFrame("Frame", nil, f.chrome, "BackdropTemplate")
  p:SetWidth(self.PANEL_W)
  p:SetPoint("TOPRIGHT", -24, -40)
  p:SetPoint("BOTTOMRIGHT", f.bar, "TOPRIGHT", -24, 44)
  p:SetBackdrop({ bgFile = BAR, edgeFile = BAR, edgeSize = 2 })
  p:SetBackdropColor(0.055, 0.04, 0.027, 0.94)
  p:SetBackdropBorderColor(0.37, 0.27, 0.15, 1)
  p:EnableMouse(true) -- (a click on it does not choose anyone behind it)
  p.title = UI.Text(p, 19, "goldText", "title")
  p.title:SetPoint("TOPLEFT", 14, -12)
  p.title:SetText(L.PHOTO_PANEL)
  p.tabs = {}
  local x = 10
  for i, key in ipairs(self.TABS) do
    local b = tabButton(p, L["PHOTO_TAB_" .. key:upper()], function() PH.tab = key; PH:PanelRefresh() end)
    b:SetPoint("TOPLEFT", x, -44)
    b.key = key
    x = x + b:GetWidth() + 2
    p.tabs[i] = b
  end
  p.line = p:CreateTexture(nil, "ARTWORK")
  p.line:SetHeight(1)
  p.line:SetPoint("TOPLEFT", 8, -68); p.line:SetPoint("TOPRIGHT", -8, -68)
  p.line:SetColorTexture(0.42, 0.32, 0.2, 1)
  p.rows = {}
  p:Hide()
  f.panel = p
  self.tab = "backdrop"
end

function PH:Panel(on)
  self.frame.panel:SetShown(on and true or false)
  self:PanelRefresh()
end

-- A row of the panel (pooled): a pick or a tick (a check when on), a heading, a note, a button, or a pose stepper.
local function panelRow(p, i)
  if p.rows[i] then return p.rows[i] end
  local r = CreateFrame("Button", nil, p)
  r:SetSize(PH.PANEL_W - 28, PH.ROW_H)
  r.check = UI.Check(r, 14)
  r.check:SetPoint("LEFT", 2, 0)
  r.text = UI.Text(r, 13, "chipText")
  r.sub = UI.Text(r, 12, "chipText")
  r.sub:SetPoint("LEFT", r.text, "RIGHT", 8, 0)
  r.sub:SetAlpha(0.7)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(); hl:SetColorTexture(1, 0.85, 0.45, 0.08)
  r.pose = stepper(r, 110, function() PH:StepPose(-1, r.who) end, function() PH:StepPose(1, r.who) end,
    function() return PH:PoseName(r.who) end)
  r.pose:SetPoint("RIGHT")
  r.button = UI.TextButton(r, "", function() if r.fn then r.fn() end end, "plain", 13)
  r.button:SetPoint("LEFT")
  r:SetScript("OnClick", function() if r.fn then ns.Sound("choose"); r.fn() end end)
  p.rows[i] = r
  return r
end

-- The rows of a tab: { text, sub, on, fn } a pick or a tick, { head }, { note }, { button, fn }, { text, who } a pose.
function PH:PanelItems(tab)
  local out = {}
  local function add(t) out[#out + 1] = t end
  if tab == "backdrop" then
    local studioHead, setsHead
    for _, k in ipairs(self:Backdrops()) do
      if (k == "light" or k == "studio" or k == "colours") and not studioHead then
        studioHead = true; add({ head = L.PHOTO_HEAD_STUDIO })
      end
      if self.SETS[k] and not setsHead then setsHead = true; add({ head = L.PHOTO_HEAD_SETS }) end
      add({ text = L["PHOTO_BG_" .. k:upper()], sub = k == "world" and L.PHOTO_BG_WORLD_SUB or nil,
        on = self.backdrop == k, fn = function() PH:Pick("backdrop", k) end })
    end
  elseif tab == "light" then
    for _, k in ipairs(self.LIGHT_KEYS) do
      add({ text = L["PHOTO_LIGHT_" .. k:upper()], on = self.light == k, fn = function() PH:Pick("light", k) end })
    end
  elseif tab == "frame" then
    local now = self:FrameNow()
    for _, k in ipairs(self.FRAMES) do
      if k ~= "gold" or self.goldOk then
        add({ text = L["PHOTO_FRAME_" .. k:upper()], on = now == k, fn = function() PH:Pick("frame", k) end })
      end
    end
  elseif tab == "poses" then
    add({ text = L.PHOTO_EVERYONE, who = 0 })
    local room = self.poseRoom or self.PANEL_POSES
    for i, c in ipairs(self.cast or {}) do
      if i <= room then add({ text = ns.Short(c.name), who = i }) end
    end
    local more = #(self.cast or {}) - room
    if more > 0 then add({ note = L.PHOTO_MORE:format(more) }) end
    add({ head = L.PHOTO_FOR_PHOTO })
    add({ text = L.PHOTO_WEAPONS, on = self.weapons, fn = function() PH:SetWeapons(not PH.weapons) end })
    add({ text = L.PHOTO_MOVE, on = self.moving, fn = function() PH.moving = not PH.moving; PH:Hint(); PH:PanelRefresh() end })
    add({ button = L.PHOTO_ROW, fn = function() PH:InARow() end })
    add({ note = L.PHOTO_POSES_NOTE })
  else
    add({ head = L.PHOTO_HEAD_PETS })
    add({ text = L.PHOTO_PETS, sub = L.PHOTO_PETS_SUB, on = self.pets, fn = function() PH:SetPets(not PH.pets) end })
    add({ text = L.PHOTO_MOUNTS, sub = L.PHOTO_MOUNTS_SUB, on = self.mounts, fn = function() PH:SetMounts(not PH.mounts) end })
  end
  return out
end

function PH:PanelRefresh()
  local p = self.frame and self.frame.panel
  if not (p and p:IsShown()) then return end
  for _, b in ipairs(p.tabs) do b:SetOn(b.key == self.tab) end
  self.poseRoom = nil
  local last = self:PanelRows(p)
  -- (A short screen: the Poses tab's rows for each one give way until it fits, with "And N more" for the rest; 40
  -- for that line when it is new.)
  local over = last and (p:GetBottom() or 0) - (last:GetBottom() or 0)
  if self.tab == "poses" and over and over > 0 then
    self.poseRoom = math.max(0, math.min(#(self.cast or {}), self.PANEL_POSES) - math.ceil((over + 40) / self.ROW_H))
    self:PanelRows(p)
  end
end

-- Lays out the open tab's rows; returns the last one.
function PH:PanelRows(p)
  local items, y, w = self:PanelItems(self.tab), -78, self.PANEL_W - 28
  local last
  for i, it in ipairs(items) do
    local r = panelRow(p, i)
    local kind = (it.head and "head") or (it.note and "note") or (it.who and "pose") or (it.button and "button") or "pick"
    r.fn, r.who, r.kind = it.fn, it.who, kind
    r.check:SetShown(kind == "pick" and it.on == true)
    r.pose:SetShown(kind == "pose")
    r.button:SetShown(kind == "button")
    r.text:SetShown(kind ~= "button")
    r:EnableMouse(kind == "pick")
    r.text:ClearAllPoints()
    r.text:SetWordWrap(kind == "note")
    r.text:SetWidth(kind == "note" and w or 0)
    if kind == "note" then r.text:SetPoint("TOPLEFT", 0, -4)
    elseif kind == "head" then r.text:SetPoint("BOTTOMLEFT", 0, 5)
    else r.text:SetPoint("LEFT", kind == "pick" and 22 or 0, 0) end
    Theme:TextColor(r.text, (kind == "head" or (kind == "pick" and it.on)) and "goldText" or "chipText")
    r.text:SetText(it.head or it.note or it.text or "")
    r.sub:SetText(it.sub or "")
    if kind == "button" then r.button:SetLabel(it.button) end
    if kind == "pose" then r.pose:Refresh() end
    local h = (kind == "note" and (r.text:GetStringHeight() or 13) + 10) or (kind == "head" and 30) or
      (kind == "button" and 34) or self.ROW_H
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 14, y); r:SetHeight(h); r:Show()
    y, last = y - h, r
  end
  for i = #items + 1, #p.rows do p.rows[i]:Hide() end
  return last
end

-- Chooses the one at index i (nil: nobody); their name turns gold.
function PH:Choose(i)
  self.chosen = i
  self:Labels()
  self.frame.pose:Refresh()
end

-- A point on the ground or above it, on the screen (physical pixels from the screen's corner), or nil.
function PH:Screen(x, y, z)
  local s = self.frame.scene
  local px, py = s:Project3DPointTo2D(x, y, z)
  if not px or not py then return nil end
  local eff = s:GetEffectiveScale()
  return (s:GetLeft() or 0) * eff + px, (s:GetBottom() or 0) * eff + py
end

-- Who is under the cursor (physical pixels): the one whose body the point is on, the nearest in front first.
function PH:At(cx, cy)
  local best, bestD
  for i, c in ipairs(self.cast) do
    local fx, fy = self:Screen(c.x, c.y, 0)
    local _, hy = self:Screen(c.x, c.y, self.height or self.HEIGHT)
    if fx and hy then
      local half = math.max(24, (hy - fy) * 0.22)
      local d = math.abs(cx - fx) - c.x * 10 -- the front row wins a tie
      if math.abs(cx - fx) <= half and cy >= fy - 12 and cy <= hy + 12 and (not bestD or d < bestD) then best, bestD = i, d end
    end
  end
  return best
end

-- Names under the feet of the front row and over the heads of the rows behind (their feet are hidden), while Names
-- is ticked.
function PH:Labels()
  local fr = self.frame
  if not fr then return end
  local f = F:Current()
  local s = fr.scene
  local eff = s:GetEffectiveScale()
  local top = (self.height or self.HEIGHT) * 1.02
  local gold = fr.chrome:IsShown() and self.chosen -- not in the photo itself
  for k, c in ipairs(self.cast) do
    local front = c.x > -0.01
    local px, py = s:Project3DPointTo2D(c.x, c.y, front and 0 or top)
    local show = self.showNames and px ~= nil and py ~= nil
    c.label:SetShown(show == true)
    if show then
      c.label:SetText(PH.NameText(f, c.name, k == gold))
      c.label:ClearAllPoints()
      if front then c.label:SetPoint("TOP", s, "BOTTOMLEFT", px / eff, py / eff - 6)
      else c.label:SetPoint("BOTTOM", s, "BOTTOMLEFT", px / eff, py / eff + 4) end
    end
  end
end

-- A name under (or over) its Adventurer: the class icon, then the name in the class colour (U16), or in gold for the
-- one chosen (a colour code, as SetTextColor is under the class colour's code). Pretend ones of the developer tools
-- have no class: the name alone, in white.
PH.NAME_SIZE = 20
PH.PLATE = 0.55
function PH.NameText(f, name, chosen)
  local token = f and select(2, ns.Hero:ClassName(f, name)) or nil
  local icon = ns.ClassIconMarkup(token, PH.NAME_SIZE)
  local hex = chosen and Theme.FIXED.goldText or ns.ClassHex(token, false)
  local short = ns.Short(name)
  return (icon ~= "" and (icon .. " ") or "") .. (hex and ("|cff" .. hex .. short .. "|r") or short)
end

-- Left-drag turns the one chosen; right-drag moves the camera.
function PH:Dragging()
  local d = self.drag
  if not d then return end
  local x, y = GetCursorPosition()
  local dx, dy = x - d.x, y - d.y
  if dx == 0 and dy == 0 then return end
  d.x, d.y = x, y
  local c = self.chosen and self.cast[self.chosen]
  if d.button == "LeftButton" and c and self.moving then
    -- Move people (U342): across the screen is across the row (+y to the right), up the screen further back.
    local k = self.dist / 900
    c.y = ns.Clamp(c.y + dx * k, -12, 12)
    c.x = ns.Clamp(c.x - dy * k * 2, -8, 3)
    self.moved = true
    self:Place(c)
    self:Labels()
  elseif d.button == "LeftButton" and c then
    c.yaw = (c.yaw or 0) + dx / 90
    local a = c.mount or c.actor
    a:SetYaw(c.yaw)
  elseif d.button == "RightButton" then
    local k = self.dist / 900
    self.ty, self.tz = self.ty - dx * k, self.tz - dy * k
    self:Camera()
    self:Labels()
  end
end

-- The controls and hints; off for the photo itself (the caption and the names stay, as chosen).
function PH:Chrome(on)
  local fr = self.frame
  fr.chrome:SetShown(on)
  self:Labels()
end

-- The photo: the controls go, the game's screenshot, the controls come back. Kept with your pictures.
function PH:Take()
  local fr = self.frame
  if not self:IsOpen() then return false end
  self:Chrome(false)
  fr.saved:Hide()
  ns.After(0.1, function()
    if Screenshot then Screenshot() end
    ns.After(0.4, function()
      if PH:IsOpen() then PH:Chrome(true); fr.saved:Show() end
    end)
  end)
  self.taken = self.taken + 1
  fr.saved:SetText(L.PHOTO_SAVED:format(self.taken))
  local names = {}
  for i, c in ipairs(self.cast) do names[i] = c.name end
  ns.Moments:Picture(F:Current(), self.key, names, true)
  return true
end

ns:On("LOGIN", function()
  PH:WorldNames(true) -- after a reload with the photo open
  PH:GameCamera(false)
  PH:MyRide()
  Combat:AfterCombat(function() PH:Build() end)
  ns.NewTicker(PH.TICK, function() PH:Tick() end)
end)
ns:RegisterEvent("GROUP_ROSTER_UPDATE", function() PH:Tick() end)
ns:RegisterEvent("PLAYER_MOUNT_DISPLAY_CHANGED", function() PH:MyRide() end)
-- A fight: back to the interface (this event comes before the lockdown).
ns:RegisterEvent("PLAYER_REGEN_DISABLED", function() if PH:IsOpen() then PH:Close() end end)
