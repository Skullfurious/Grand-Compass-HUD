local ADDON, ns = ...
local L, LocKey = ns.L, ns.LocKey

-- Party portrait arrows: draws a class-colored direction arrow on each party member's portrait
-- (FlareUI party tiles or Blizzard's PartyFrame) pointing toward where they are, and optionally
-- also on TargetFrame and FocusFrame when a party member is targeted or focused.
--
-- Standalone (no dependency on GrandNavigator). Every client call is guarded with pcall and
-- secret-value checks, Blizzard frames are only read and anchored to (never modified or tainted),
-- and the OnUpdate loop performs zero table or string allocations.

local floor, min, max, sqrt, pi, huge = math.floor, math.min, math.max, math.sqrt, math.pi, math.huge
local atan2 = math.atan2 or function(y, x) return math.atan(y / x) + ((x < 0) and (y >= 0 and pi or -pi) or 0) end

local PA = {}
ns.PartyArrows = PA

PA.TICK = 0.1
PA.MAX = 4
PA.SIZE_MIN, PA.SIZE_MAX = 14, 72
PA.TEXTURE = "Interface\\Minimap\\MinimapArrow"

PA.SHAPES = {
  { "flat", LocKey("Flat arrow") },
  { "classic", LocKey("3D classic") },
  { "dart", LocKey("3D dart") },
  { "chevron", LocKey("3D chevron") },
  { "circle", LocKey("3D teardrop") },
}
PA.SHAPE_DEFAULT = "classic"
PA.FRAMES, PA.STEP, PA.UP_FRAME = 48, 7.5, 24
PA.SHEET_PX, PA.CELL_PX, PA.COLS = 1024, 128, 7

local SHAPE_PATHS = {
  classic = "Interface\\AddOns\\GrandCompassHUD\\media\\arrow_classic",
  dart    = "Interface\\AddOns\\GrandCompassHUD\\media\\arrow_dart",
  chevron = "Interface\\AddOns\\GrandCompassHUD\\media\\arrow_chevron",
  circle  = "Interface\\AddOns\\GrandCompassHUD\\media\\arrow_circle",
}

-- Arrow size as a share of the portrait's width (the sprite art fills about three quarters of its
-- square, so 100% sits cleanly inside the portrait ring).
PA.SCALES = {
  { "small",  0.7, LocKey("Small") },
  { "medium", 1.0, LocKey("Medium") },
  { "large",  1.3, LocKey("Large") },
  { "huge",   1.6, LocKey("Huge") },
}
PA.SCALE_DEFAULT = "medium"

-- Pre-allocated lookup tables so OnUpdate performs zero allocations.
local UNIT_IDS = { "party1", "party2", "party3", "party4" }
local FLARE_PARTY = { "FlareUI_Party1", "FlareUI_Party2", "FlareUI_Party3", "FlareUI_Party4" }
local BLIZZ_PARTY = { "MemberFrame1", "MemberFrame2", "MemberFrame3", "MemberFrame4" }
local TARGET_FRAMES = { "FlareUI_Target", "FlareUI_TargetFrame", "TargetFrame" }
local FOCUS_FRAMES = { "FlareUI_Focus", "FlareUI_FocusFrame", "FocusFrame" }
local SLOT_KEYS = { 1, 2, 3, 4, "target", "focus" }

-- Safe client reads ----------------------------------------------------------

-- True when v is a client secret value that cannot be compared or used in arithmetic.
local function IsSecret(v)
  return issecretvalue and issecretvalue(v) and true or false
end

-- True when v is a real, readable, finite number.
local function Finite(v)
  return type(v) == "number" and not IsSecret(v) and v == v and v ~= huge and v ~= -huge
end

-- Calls fn under pcall and returns a plain boolean (false on error, nil, or secret value).
local function SafeBool(fn, a, b)
  if type(fn) ~= "function" then return false end
  local ok, v = pcall(fn, a, b)
  if not ok or IsSecret(v) then return false end
  return v == true or v == 1
end

-- True when the player is inside an instance (dungeon, raid, battleground, arena) where the client
-- withholds unit positions or facing.
local function Restricted()
  if type(IsInInstance) ~= "function" then return false end
  local ok, inst, kind = pcall(IsInInstance)
  if not ok or IsSecret(inst) or IsSecret(kind) then return true end
  if inst and kind and kind ~= "none" then return true end
  return false
end

-- Reused Vector2D for GetWorldPosFromMapPos to avoid allocating every tick.
local mapVec

-- Converts a UI map fraction (u, v) to world coordinates (continent, x, y); nil when unavailable.
local function World(uiMap, u, v)
  if not (uiMap and u and v and C_Map and C_Map.GetWorldPosFromMapPos) then return nil end
  if not mapVec and CreateVector2D then
    local ok, vec = pcall(CreateVector2D, 0, 0)
    if ok then mapVec = vec end
  end
  if not mapVec then return nil end
  if mapVec.SetXY then
    local ok = pcall(mapVec.SetXY, mapVec, u, v)
    if not ok then return nil end
  elseif CreateVector2D then
    local ok, vec = pcall(CreateVector2D, u, v)
    if not ok or not vec then return nil end
    mapVec = vec
  else
    return nil
  end
  local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, uiMap, mapVec)
  if not (ok and cont and pos) or IsSecret(cont) then return nil end
  local ok2, x, y = pcall(pos.GetXY, pos)
  if not (ok2 and Finite(cont) and Finite(x) and Finite(y)) then return nil end
  return cont, x, y
end

-- Reads the player's world position (continent, x, y) and current UI map ID; nil when hidden.
local function PlayerWorld()
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
  local okm, pm = pcall(C_Map.GetBestMapForUnit, "player")
  if not (okm and Finite(pm)) then return nil end
  local okp, pos = pcall(C_Map.GetPlayerMapPosition, pm, "player")
  if not (okp and pos) then return nil end
  local okxy, u, v = pcall(pos.GetXY, pos)
  if not (okxy and Finite(u) and Finite(v)) or (u == 0 and v == 0) then return nil end
  local cont, x, y = World(pm, u, v)
  if not cont then return nil end
  return cont, x, y, pm
end

-- Reads a party unit's world position on the player's UI map or up to 3 parent maps above it.
local function UnitWorld(unit, uiMap)
  if not (uiMap and C_Map and C_Map.GetPlayerMapPosition) then return nil end
  local m = uiMap
  for _ = 1, 4 do
    local okp, pos = pcall(C_Map.GetPlayerMapPosition, m, unit)
    if okp and pos then
      local okxy, u, v = pcall(pos.GetXY, pos)
      if okxy and Finite(u) and Finite(v) and not (u == 0 and v == 0) then
        return World(m, u, v)
      end
    end
    if not C_Map.GetMapInfo then return nil end
    local oki, info = pcall(C_Map.GetMapInfo, m)
    m = oki and type(info) == "table" and info.parentMapID or nil
    if not Finite(m) or m == 0 then return nil end
  end
  return nil
end

-- Reads the player's facing angle in radians (0 = north, counter-clockwise); nil when hidden.
local function Facing()
  if type(GetPlayerFacing) ~= "function" then return nil end
  local ok, f = pcall(GetPlayerFacing)
  if not (ok and Finite(f)) then return nil end
  return f
end

-- Relative angle in (-pi, pi] from straight ahead (positive to the left) and distance in yards.
-- World x runs north and y runs west; facing 0 is north and grows counter-clockwise.
local function Angle(px, py, facing, tx, ty)
  if not (Finite(px) and Finite(py) and Finite(facing) and Finite(tx) and Finite(ty)) then return nil end
  local dx, dy = tx - px, ty - py
  local dist = sqrt(dx * dx + dy * dy)
  if dist < 0.01 then return 0, 0 end
  local rel = (atan2(dy, dx) - facing + pi) % (2 * pi) - pi
  if rel <= -pi then rel = pi end
  return rel, dist
end

-- Reads a unit's class color (r, g, b); white when unavailable.
local function ClassColor(unit)
  if type(UnitClass) ~= "function" then return 1, 1, 1 end
  local ok, _, file = pcall(UnitClass, unit)
  if not ok or IsSecret(file) or type(file) ~= "string" then return 1, 1, 1 end
  local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
  if c and Finite(c.r) and Finite(c.g) and Finite(c.b) then return c.r, c.g, c.b end
  return 1, 1, 1
end

-- Options helpers ------------------------------------------------------------

-- True when party portrait arrows are enabled.
function PA.On()
  return ns.db and ns.db.partyArrows ~= false
end

-- True when target/focus portrait arrows are enabled.
function PA.TargetOn()
  return PA.On() and ns.db.partyArrowTarget ~= false
end

-- Active arrow shape ID ("flat", "classic", "dart", "chevron", "circle") and its localized label.
function PA.Shape()
  local v = ns.db and ns.db.partyArrowShape
  for i = 1, #PA.SHAPES do
    if PA.SHAPES[i][1] == v then return v, L[PA.SHAPES[i][2]] end
  end
  for i = 1, #PA.SHAPES do
    if PA.SHAPES[i][1] == PA.SHAPE_DEFAULT then return PA.SHAPES[i][1], L[PA.SHAPES[i][2]] end
  end
  return PA.SHAPE_DEFAULT, PA.SHAPE_DEFAULT
end

-- Cycles to the next arrow shape and refreshes immediately.
function PA.NextShape()
  local cur = PA.Shape()
  local idx = 1
  for i = 1, #PA.SHAPES do
    if PA.SHAPES[i][1] == cur then idx = i; break end
  end
  ns.db.partyArrowShape = PA.SHAPES[idx % #PA.SHAPES + 1][1]
  PA.Refresh()
end

-- Active size preset ID, portrait width multiplier, and localized label.
function PA.Scale()
  local v = ns.db and ns.db.partyArrowScale
  for i = 1, #PA.SCALES do
    if PA.SCALES[i][1] == v then return v, PA.SCALES[i][2], L[PA.SCALES[i][3]] end
  end
  for i = 1, #PA.SCALES do
    if PA.SCALES[i][1] == PA.SCALE_DEFAULT then return PA.SCALES[i][1], PA.SCALES[i][2], L[PA.SCALES[i][3]] end
  end
  return PA.SCALE_DEFAULT, 1.0, PA.SCALE_DEFAULT
end

-- Cycles to the next arrow size preset and refreshes immediately.
function PA.NextScale()
  local cur = PA.Scale()
  local idx = 1
  for i = 1, #PA.SCALES do
    if PA.SCALES[i][1] == cur then idx = i; break end
  end
  ns.db.partyArrowScale = PA.SCALES[idx % #PA.SCALES + 1][1]
  PA.Refresh()
end

-- Pixel size of an arrow over a region of `width` pixels, clamped to SIZE_MIN..SIZE_MAX.
function PA.Size(width)
  if not Finite(width) or width <= 0 then return PA.SIZE_MIN end
  local _, share = PA.Scale()
  return floor(min(PA.SIZE_MAX, max(PA.SIZE_MIN, width * share)) + 0.5)
end

-- Sprite sheet frame index (0..47) closest to relative angle `rel` radians.
function PA.Frame(rel)
  if not Finite(rel) then rel = 0 end
  return floor(PA.UP_FRAME + rel * 180 / pi / PA.STEP + 0.5) % PA.FRAMES
end

-- Texture coordinates (left, right, top, bottom) of sprite sheet frame `i`, inset by half a texel.
function PA.TexCoords(i)
  if not Finite(i) then i = PA.UP_FRAME end
  i = floor(i) % PA.FRAMES
  local col, row = i % PA.COLS, floor(i / PA.COLS)
  local cell, inset = PA.CELL_PX / PA.SHEET_PX, 0.5 / PA.SHEET_PX
  return col * cell + inset, (col + 1) * cell - inset, row * cell + inset, (row + 1) * cell - inset
end

-- Frame lookup (read-only, never writes to Blizzard or third-party frames) ---

-- True when frame/region f exists and IsShown() returns true safely.
local function RegionShown(f)
  if type(f) ~= "table" or type(f.IsShown) ~= "function" then return false end
  local ok, shown = pcall(f.IsShown, f)
  return ok and not IsSecret(shown) and (shown == true or shown == 1)
end

-- True when frame f exists and IsVisible() returns true safely.
local function FrameVisible(f)
  if type(f) ~= "table" or type(f.IsVisible) ~= "function" then return false end
  local ok, vis = pcall(f.IsVisible, f)
  return ok and not IsSecret(vis) and (vis == true or vis == 1)
end

-- Finds the visible party tile for `unit` (FlareUI first, else Blizzard PartyFrame) and its portrait.
local function FindPartyTile(unit)
  for i = 1, PA.MAX do
    local f = _G[FLARE_PARTY[i]]
    if f and f.fuiUnit == unit and FrameVisible(f) then
      return f, RegionShown(f.Portrait) and f.Portrait or f
    end
  end
  local pf = _G.PartyFrame
  if pf then
    for i = 1, PA.MAX do
      local f = pf[BLIZZ_PARTY[i]]
      if f and f.unit == unit and FrameVisible(f) then
        return f, RegionShown(f.Portrait) and f.Portrait or f
      end
    end
  end
  return nil
end

-- Finds the first visible unit frame from `candidates` (TargetFrame / FocusFrame or FlareUI equivalent)
-- and its portrait region.
local function FindUnitTile(candidates)
  for i = 1, #candidates do
    local f = _G[candidates[i]]
    if FrameVisible(f) then
      local c = f.TargetFrameContainer
      local p = type(c) == "table" and c.Portrait or nil
      if RegionShown(p) then return f, p end
      if RegionShown(f.Portrait) then return f, f.Portrait end
      if RegionShown(f.portrait) then return f, f.portrait end
      return f, f
    end
  end
  return nil
end

-- Arrow slots (parented to UIParent so Blizzard unit frames are never modified) -

local slots = {}
local anyShown = false

-- Returns the arrow overlay frame for slot `key`, creating it once on first need.
local function GetSlot(key)
  local s = slots[key]
  if s then return s end
  if type(CreateFrame) ~= "function" then return nil end
  s = CreateFrame("Frame", nil, UIParent)
  s:SetSize(PA.SIZE_MIN, PA.SIZE_MIN)
  s.tex = s:CreateTexture(nil, "OVERLAY")
  s.tex:SetAllPoints()
  s:Hide()
  slots[key] = s
  return s
end

-- Hides every arrow slot immediately.
function PA.HideAll()
  if not anyShown then return end
  anyShown = false
  for i = 1, #SLOT_KEYS do
    local s = slots[SLOT_KEYS[i]]
    if s and s:IsShown() then s:Hide() end
  end
end

-- Updates a slot's texture and rotation/sprite frame only when the shape or frame actually changed.
local function Paint(s, rel)
  local shape = PA.Shape()
  if s.shape ~= shape then
    s.shape, s.idx, s.rot = shape, nil, nil
    if shape == "flat" then
      s.tex:SetTexture(PA.TEXTURE)
      s.tex:SetTexCoord(0, 1, 0, 1)
    else
      s.tex:SetTexture(SHAPE_PATHS[shape] or SHAPE_PATHS.classic)
      s.tex:SetRotation(0)
    end
  end
  if shape == "flat" then
    if s.rot ~= rel then
      s.tex:SetRotation(rel)
      s.rot = rel
    end
    return
  end
  local n = PA.Frame(rel)
  if n ~= s.idx then
    s.tex:SetTexCoord(PA.TexCoords(n))
    s.idx = n
  end
end

-- Anchors and sizes slot `s` centered on `anchor` above `tile` (only touches layout when changed).
local function Attach(s, tile, anchor)
  if s.anchor ~= anchor then
    s.anchor = anchor
    s:ClearAllPoints()
    s:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    local okS, strata = pcall(tile.GetFrameStrata, tile)
    if okS and type(strata) == "string" and not IsSecret(strata) then
      s:SetFrameStrata(strata)
    end
    local okL, level = pcall(tile.GetFrameLevel, tile)
    if okL and Finite(level) then
      s:SetFrameLevel(min(level + 50, 10000))
    end
  end
  local okW, w = pcall(anchor.GetWidth, anchor)
  local width = (okW and Finite(w)) and w or PA.SIZE_MIN
  if tile.GetEffectiveScale and UIParent and UIParent.GetEffectiveScale then
    local okT, ts = pcall(tile.GetEffectiveScale, tile)
    local okU, us = pcall(UIParent.GetEffectiveScale, UIParent)
    if okT and okU and Finite(ts) and Finite(us) and us > 0 and ts > 0 then
      width = width * min(2, max(0.5, ts / us))
    end
  end
  local size = PA.Size(width)
  if s.size ~= size then
    s.size = size
    s:SetSize(size, size)
  end
end

-- Pre-allocated per-pass state (zero allocations per Update).
local members = { {}, {}, {}, {} }
local drawn = {}

-- Draws one arrow slot with the given geometry, bearing, color and opacity.
local function DrawSlot(key, tile, anchor, rel, r, g, b, alpha)
  local s = GetSlot(key)
  if not s then return end
  local ok = pcall(Attach, s, tile, anchor)
  if not ok then return end
  Paint(s, rel)
  if s.r ~= r or s.g ~= g or s.b ~= b then
    s.r, s.g, s.b = r, g, b
    s.tex:SetVertexColor(r, g, b)
  end
  if s.alpha ~= alpha then
    s.alpha = alpha
    s:SetAlpha(alpha)
  end
  if not s:IsShown() then s:Show() end
  drawn[key] = true
  anyShown = true
end

-- Updates the Target or Focus arrow slot if `unitToken` is one of the active party members.
local function UpdateUnitSlot(slotKey, unitToken, candidates)
  if not SafeBool(UnitExists, unitToken) then return end
  for i = 1, PA.MAX do
    local m = members[i]
    if m.hasBearing and SafeBool(UnitIsUnit, unitToken, UNIT_IDS[i]) then
      local ok, tile, anchor = pcall(FindUnitTile, candidates)
      if ok and tile and anchor then
        DrawSlot(slotKey, tile, anchor, m.rel, m.r, m.g, m.b, m.alpha)
      end
      return
    end
  end
end

-- One full update pass over party1..4 plus TargetFrame and FocusFrame.
function PA.Update()
  if not PA.On() or SafeBool(IsInRaid) or Restricted() then
    PA.HideAll()
    return
  end
  if type(GetNumSubgroupMembers) == "function" then
    local ok, n = pcall(GetNumSubgroupMembers)
    if ok and Finite(n) and n == 0 then
      PA.HideAll()
      return
    end
  end

  local activeCount = 0
  for i = 1, PA.MAX do
    local m = members[i]
    local unit = UNIT_IDS[i]
    m.hasBearing = false
    if SafeBool(UnitExists, unit) and SafeBool(UnitIsConnected, unit) then
      m.active = true
      m.dead = SafeBool(UnitIsDeadOrGhost, unit)
      activeCount = activeCount + 1
    else
      m.active = false
    end
  end

  if activeCount == 0 then
    PA.HideAll()
    return
  end

  local map, px, py, uiMap = PlayerWorld()
  local facing = map and Facing() or nil
  if not (map and facing and uiMap) then
    PA.HideAll()
    return
  end

  for i = 1, #SLOT_KEYS do drawn[SLOT_KEYS[i]] = false end

  for i = 1, PA.MAX do
    local m = members[i]
    if m.active then
      local unit = UNIT_IDS[i]
      local cont, tx, ty = UnitWorld(unit, uiMap)
      if cont == map then
        local rel = Angle(px, py, facing, tx, ty)
        if rel then
          local r, g, b = ClassColor(unit)
          local alpha = m.dead and 0.5 or 1
          m.hasBearing, m.rel, m.r, m.g, m.b, m.alpha = true, rel, r, g, b, alpha
          local ok, tile, anchor = pcall(FindPartyTile, unit)
          if ok and tile and anchor then
            DrawSlot(i, tile, anchor, rel, r, g, b, alpha)
          end
        end
      end
    end
  end

  if PA.TargetOn() then
    UpdateUnitSlot("target", "target", TARGET_FRAMES)
    UpdateUnitSlot("focus", "focus", FOCUS_FRAMES)
  end

  anyShown = false
  for i = 1, #SLOT_KEYS do
    local key = SLOT_KEYS[i]
    local s = slots[key]
    if s then
      if drawn[key] then
        anyShown = true
      elseif s:IsShown() then
        s:Hide()
      end
    end
  end
end

-- Refreshes arrows immediately after a settings change or event.
function PA.Refresh()
  if not PA.On() then
    PA.HideAll()
    return
  end
  pcall(PA.Update)
end

-- Driver frame ---------------------------------------------------------------

if type(CreateFrame) == "function" then
  local driver = CreateFrame("Frame")
  local waited = 0
  driver:SetScript("OnUpdate", function(_, dt)
    waited = waited + dt
    if waited < PA.TICK then return end
    waited = 0
    if ns.db then pcall(PA.Update) end
  end)
  pcall(driver.RegisterEvent, driver, "PLAYER_TARGET_CHANGED")
  pcall(driver.RegisterEvent, driver, "PLAYER_FOCUS_CHANGED")
  pcall(driver.RegisterEvent, driver, "GROUP_ROSTER_UPDATE")
  pcall(driver.RegisterEvent, driver, "PLAYER_ENTERING_WORLD")
  pcall(driver.RegisterEvent, driver, "ZONE_CHANGED_NEW_AREA")
  driver:SetScript("OnEvent", function()
    waited = 0
    if ns.db then pcall(PA.Update) end
  end)
end
