-- Walking routes come from another addon. This file asks whichever of Grand Navigator, Shortest Path Forever or PathLab is
-- installed (Grand Navigator first) for two things: how far a node is to walk, so the Next Node can be the shortest walk, and
-- which way to head, so the pointer aims along the route (a point a little way ahead on the planned line). The addons are optional. Without one, everything points in a straight line.
-- Nothing is planned here: no map data, no search, no route code.
local _, ns = ...
local L = ns.L

local P = {}
ns.Path = P

local sqrt, atan2, deg, exp = math.sqrt, math.atan2, math.deg, math.exp
local floor, min, max, abs, pi = math.floor, math.min, math.max, math.abs, math.pi

-- Providers in order of preference. `addon` is the folder name the game knows the addon by; `get` returns its API table or nil.
local PROVIDERS = {
  { id = "gn", addon = "GrandNavigator", label = "Grand Navigator", url = "curseforge.com/wow/addons/grand-navigator",
    get = function() local a = _G.GrandNavigatorAPI; return type(a) == "table" and a.version == 1 and a or nil end },
  { id = "spf", addon = "ShortestPathForever", label = "Shortest Path Forever", url = "curseforge.com/wow/addons/shortest-path-forever",
    get = function()
      local core = _G.ForeverCore
      local kit = type(core) == "table" and core.APIKit
      if not (kit and kit.Addons) then return nil end
      local ok, list = pcall(kit.Addons)
      if not (ok and type(list) == "table") then return nil end
      for _, e in ipairs(list) do if e.name == "ShortestPathForever" then return e.api end end
    end },
  { id = "pathlab", addon = "Pathlab", label = "PathLab", url = "curseforge.com/wow/addons/pathlab-precision-pathfinding",
    get = function() local a = _G.PathlabAPI; return type(a) == "table" and a or nil end },
}
P.providers = PROVIDERS

local WALK_SPEED = 7        -- yards per second, only to turn Shortest Path Forever's walking seconds into comparable yards
P.DETOUR = 1.3              -- a guess for a node with no price yet: straight yards times this, so it still ranks
local CANDIDATES = 4        -- the nearest few nodes by straight line are priced
local PRICE_AGE = 8         -- seconds before a price is asked for again
local ARRIVE = 6            -- yards: this close to the goal the straight line is the answer
local ARRIVE_BLEND = 20     -- yards: smoothly blend from routed aim to direct aim between ARRIVE_BLEND and ARRIVE
local LOST_GRACE = 1.5      -- seconds: hold last smoothed bearing across transient route gaps before blending to straight-line
local SMOOTH = 0.28         -- seconds: time constant of the pointer's glide toward its aim
local MAX_PX = 220          -- pixels per second: the fastest a marker may slide along the bar while it glides (a small span makes a degree wider)
local SNAP = 0.08           -- degrees: this close to its aim the pointer sits exactly on it
local AHEAD = 14            -- yards ahead of you on a route that the pointer aims at outdoors
local AHEAD_MAX = 42        -- yards: cap on continuous Pure-Pursuit lookahead when running parallel to a route
local AHEAD_INDOOR = 4.5    -- yards: tight interior lookahead when IsIndoors() is true so guidance never cuts through walls
local OWN_NEAR = 15         -- yards: Grand Navigator's own destination this close to a goal is the same spot
local REPLAN_OFF = 20       -- yards off the planned line before it is planned again outdoors
local REPLAN_OFF_INDOOR = 6 -- yards off the planned line before replanning indoors
local REPLAN_WAIT = 1.2     -- seconds the player must stay off-line before requesting a fresh route from the provider
local REPLAN_AGE = 20       -- seconds before a line is planned again while moving
local REPLAN_MOVE = 15      -- yards the player must move before a time-based replan or price refresh runs
local REPLAN_FAIL = 5       -- seconds to wait after a failed route request before trying again while standing still
local NEAREST_MAX = 1500    -- yards: within this range ask Grand Navigator for the closest walkable spot when the goal is slightly off-mesh
local SWITCH_PCT = 0.08     -- a new route must save at least this fraction plus SWITCH_YD over the current line to replace it while on-line
local SWITCH_YD = 8

local function IsIndoorsSafe()
  if type(_G.IsIndoors) ~= "function" then return false end
  local ok, v = pcall(_G.IsIndoors)
  return ok and v == true or false
end

-- Which addons are on ----------------------------------------------------------------------------------------------------

-- Whether the game has this addon switched on for the current character.
local function Enabled(name)
  if not (C_AddOns and C_AddOns.GetAddOnEnableState) then return false end
  local ok, st = pcall(C_AddOns.GetAddOnEnableState, name, UnitName("player"))
  return ok and type(st) == "number" and st > 0
end

-- Providers that are switched on and have loaded their API.
function P.Available()
  local out = {}
  for _, p in ipairs(PROVIDERS) do
    if Enabled(p.addon) and p.get() then out[#out + 1] = p end
  end
  return out
end

-- The provider in use: the player's pick when it is available, else the first available one. nil when none or when pathing is off.
function P.Active()
  local choice = ns.db and ns.db.pathProvider or "auto"
  if choice == "off" then return nil end
  local list = P.Available()
  if choice ~= "auto" then
    for _, p in ipairs(list) do if p.id == choice then return p end end
  end
  return list[1]
end

-- Whether routes are being asked for at all.
function P.On() return P.Active() ~= nil end

-- Says once per login when more than one provider is switched on, since each draws its own line and waypoint.
local function WarnMany()
  if not ns.db or ns.db.pathWarn == false then return end
  local on = {}
  for _, p in ipairs(PROVIDERS) do if Enabled(p.addon) then on[#on + 1] = p.label end end
  if #on < 2 then return end
  local use = P.Active()
  print("|cffffd100Grand Compass HUD:|r " .. format(L["%s are all switched on. Using %s for the compass. Each of them draws its own line and waypoint, so switch off the ones you do not need."],
    table.concat(on, ", "), use and use.label or L["none"]))
end

-- World positions -------------------------------------------------------------------------------------------------------------

-- The world point (continent id, x, y) of a position on a map, or nil when the client cannot place it.
function P.World(uiMap, mx, my)
  if not (uiMap and mx and my and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, uiMap, CreateVector2D(mx, my))
  if not (ok and cont and pos) then return nil end
  local ok2, x, y = pcall(pos.GetXY, pos)
  if not (ok2 and x and y) then return nil end
  if issecretvalue and (issecretvalue(x) or issecretvalue(y) or issecretvalue(cont)) then return nil end
  return cont, x, y
end

-- The map fractions of a world point on map `uiMap`, or nil.
local function MapPos(cont, wx, wy, uiMap)
  if not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
  local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, cont, CreateVector2D(wx, wy), uiMap)
  if not (ok and pos) then return nil end
  local ok2, x, y = pcall(pos.GetXY, pos)
  if ok2 and x and y then return x, y end
end

local pw = {}
-- The player's world position, worked out once per position.
function P.PlayerWorld(pm, px, py)
  if pw.pm ~= pm or pw.px ~= px or pw.py ~= py then
    pw.pm, pw.px, pw.py = pm, px, py
    pw.cont, pw.x, pw.y = P.World(pm, px, py)
  end
  return pw.cont, pw.x, pw.y
end

-- A target's world position (continent, x, y), kept on the target until it moves.
function P.TargetWorld(t)
  if t.wsrc ~= t.mapID or t.wx0 ~= t.x or t.wy0 ~= t.y then
    t.wsrc, t.wx0, t.wy0 = t.mapID, t.x, t.y
    t.wcont, t.wx, t.wy = P.World(t.mapID, t.x, t.y)
  end
  return t.wcont, t.wx, t.wy
end

-- The key a target's route is kept under.
function P.Key(t) return t.key or t.label or t.kind or "?" end

-- East and north yards from the player to a world point, read off the map so no world axis convention is assumed.
-- Falls back to the WoW world frame (x north, y west) if the map API returns nil near a map border or micro-map.
local function EastNorth(cont, wx, wy, pm, px, py, pwx, pwy)
  local u, v = MapPos(cont, wx, wy, pm)
  local ok, w, h = false, nil, nil
  if u and C_Map and C_Map.GetMapWorldSize then ok, w, h = pcall(C_Map.GetMapWorldSize, pm) end
  if ok and u and w and h and w > 0 and h > 0 then
    return (u - px) * w, -(v - py) * h
  end
  if pwx and pwy then return -(wy - pwy), wx - pwx end
  return nil
end

-- Nearest nodes ---------------------------------------------------------------------------------------------------------------

-- The nearest few candidates by straight line, kept sorted in P.topT / P.topD / P.topN (reused, so a pick allocates nothing).
P.topT, P.topD, P.topN = {}, {}, 0
function P.TopReset() P.topN = 0 end
function P.TopAdd(t, d)
  local topT, topD, n = P.topT, P.topD, P.topN
  if n >= CANDIDATES and d >= topD[n] then return end
  local i = (n < CANDIDATES) and n + 1 or n
  P.topN = i
  while i > 1 and topD[i - 1] > d do topT[i], topD[i] = topT[i - 1], topD[i - 1]; i = i - 1 end
  topT[i], topD[i] = t, d
end

-- Prices -----------------------------------------------------------------------------------------------------------------------

local prices = {}   -- key -> { v = yards | false (unreachable), at = GetTime(), pending = bool }
P.onPrice = nil     -- set by Markers: called when a price arrives, so the Next Node is picked again

-- The price of a node: walking yards, false when the provider says there is no way on foot, nil when unknown.
function P.Cost(key)
  local e = prices[key]
  return e and e.v
end

-- Stores an answer for a node and tells Markers.
local function Priced(key, v)
  local e = prices[key]
  if not e then return end
  e.pending, e.at, e.v = nil, GetTime(), v
  if P.onPrice then P.onPrice() end
end

-- Asks the active provider for the walking distance to each goal ({ key, x, y, m, u, v }: world yards on continent `cont`, and the same spot as map `m`, fractions `u`, `v`), from the
-- player's world position (wx, wy). Answers arrive later through P.Cost and P.onPrice. Goals priced recently are left alone.
function P.Costs(cont, goals, wx, wy, pm, px, py)
  local prov = P.Active()
  if not prov then return end
  local api, now = prov.get(), GetTime()
  for i = 1, #goals do
    local g = goals[i]
    local e = prices[g.key]
    if not e then e = {}; prices[g.key] = e end
    local moved = not e.px or ((wx - e.px) * (wx - e.px) + (wy - e.py) * (wy - e.py) > REPLAN_MOVE * REPLAN_MOVE)
    local stalePrice = not e.at or (moved and now - e.at > PRICE_AGE) or (now - e.at > PRICE_AGE * 4)
    if not e.pending and stalePrice then
      e.pending = true
      e.px, e.py = wx, wy
      local key = g.key
      if prov.id == "gn" then
        local ok = pcall(api.Route, nil, { map = cont, x = g.x, y = g.y }, { audit = false, log = false, nearest = true },
          function(res) Priced(key, (res and res.ok and tonumber(res.length)) or false) end)
        if not ok then e.pending = nil end
      elseif prov.id == "pathlab" then
        local ok, started = pcall(api.FindWorldPath, cont, wx, wy, g.x, g.y,
          function(path) Priced(key, path and tonumber(path.length) or false) end)
        if not (ok and started ~= false) then e.pending = nil end
      elseif prov.id == "spf" then
        -- Shortest Path Forever takes a map and 0-1 fractions on it, so the node's own map position is passed.
        local ok, secs = pcall(api.Estimate, pm, px, py, g.m, g.u, g.v)
        if ok and type(secs) == "number" then Priced(key, secs * WALK_SPEED)
        else e.pending, e.at = nil, now end
      end
    end
  end
end

-- Aiming ---------------------------------------------------------------------------------------------------------------------

local shown = {}    -- key -> { b = shown bearing, t = last update, gap = degrees still to glide, lost = time the route went missing }
local gnDest, gnHooked   -- Grand Navigator's own destination { map, x, y, z, src }, kept up to date by its "destination" event
local aimed = {}    -- key -> per-goal state: the planned line (st.pts), where it was planned, and the segment you are on
local gnSeg = {}    -- key -> lightweight segment cursor when reading Grand Navigator's live route spine
P.onRoute = nil     -- set by Markers: called when a walking route arrives or updates while standing still
P.onDest = nil      -- set by Markers: called when Grand Navigator's active destination changes

-- Forgets everything kept for goals that are no longer followed. `keep` is a set of keys.
function P.Prune(keep)
  for key in pairs(aimed) do if not keep[key] then aimed[key] = nil end end
  for key in pairs(shown) do if not keep[key] then shown[key] = nil end end
  for key in pairs(gnSeg) do if not keep[key] then gnSeg[key] = nil end end
end

-- Lightweight exponential bearing smoother for non-routed markers (objectives, turn-ins, givers) so spawn switches and
-- close-range parallax glide smoothly across the compass bar instead of snapping.
function P.SmoothBearing(key, want, tau)
  if not (key and want) then return want end
  local now = GetTime()
  local st = shown[key]
  if not st or now - st.t > 10 then
    shown[key] = { b = want % 360, t = now, gap = 0 }
    return want % 360
  end
  local dt = min(max(now - st.t, 0), 0.5)
  local diff = (want - st.b + 540) % 360 - 180
  local step = diff * (1 - exp(-dt / (tau or 0.14)))
  local db = ns.db
  if db and db.span and db.span > 0 and db.width and db.width > 0 then
    local cap = MAX_PX / (db.width / db.span) * dt
    step = step > cap and cap or (step < -cap and -cap or step)
  end
  local b = (st.b + step) % 360
  if math.abs(diff - step) < SNAP then b = want % 360 end
  st.b, st.t = b, now
  st.gap = math.abs((want - b + 540) % 360 - 180)
  return b
end

-- Tightens outdoor lookahead toward AHEAD_INDOOR when the upcoming path bends sharply (switchbacks, stairs) or climbs/descends steeply.
local function SmartAhead(pts, bi, px, py, ahead)
  local n = #pts
  local walked, turnSum, dzSum = 0, 0, 0
  local prevAng
  local cx, cy = px, py
  local prevZ = pts[bi] and pts[bi].z
  for i = bi, n - 1 do
    local a, b = pts[i], pts[i + 1]
    if not (a.kind == "drop" and b.kind == "land") then
      local dx, dy = b.x - cx, b.y - cy
      local len = sqrt(dx * dx + dy * dy)
      if len > 0.25 then
        local ang = atan2(dy, dx)
        if prevAng then
          local d = (ang - prevAng + pi) % (2 * pi) - pi
          turnSum = turnSum + abs(d)
        end
        prevAng = ang
      end
      if prevZ and b.z then
        local frac = len > 0 and min(1, max(0, (ahead - walked) / len)) or 1
        dzSum = dzSum + abs(b.z - prevZ) * frac
      end
      walked = walked + len
      if walked >= ahead then break end
    end
    cx, cy, prevZ = b.x, b.y, b.z
  end
  local curveFactor = min(1, max(0, (turnSum - 0.55) / 0.85))
  local climbFactor = min(1, max(0, (dzSum - 1.5) / 2.5))
  local tight = max(curveFactor, climbFactor)
  if tight <= 0 then return ahead end
  return ahead - (ahead - AHEAD_INDOOR) * tight
end

-- Where a planned line says to head from (wx, wy): continuous Pure-Pursuit lookahead along the line from the nearest point
-- (tightens on sharp bends and climbs outdoors, grows smoothly with off-line distance; tightens to AHEAD_INDOOR and respects corners indoors),
-- the yards left to the end, and how many yards you are off the line.
-- `st.seg` remembers the segment you are on, so the search starts there. nil when the line has fewer than two points.
local function LineAim(st, pts, wx, wy)
  local n = #pts
  if n < 2 then return nil end
  local bi, bu, bd = nil, 0, math.huge
  for pass = 1, 2 do
    local from = pass == 1 and max(1, (st.seg or 1) - 2) or 1
    local to = pass == 1 and min(n - 1, (st.seg or 1) + 25) or n - 1
    for i = from, to do
      local a, b = pts[i], pts[i + 1]
      if not (a.kind == "drop" and b.kind == "land") then
        local ax, ay = a.x, a.y
        local dx, dy = b.x - ax, b.y - ay
        local l2 = dx * dx + dy * dy
        local u = l2 > 0 and ((wx - ax) * dx + (wy - ay) * dy) / l2 or 0
        u = u < 0 and 0 or (u > 1 and 1 or u)
        local d = (ax + dx * u - wx) ^ 2 + (ay + dy * u - wy) ^ 2
        if d < bd then bi, bu, bd = i, u, d end
      end
    end
    if bd < 36 then break end   -- within 6 yd of the local window: no need to scan the whole line
  end
  if not bi then return nil end
  st.seg = bi
  local off = sqrt(bd)
  local px, py = pts[bi].x + (pts[bi + 1].x - pts[bi].x) * bu, pts[bi].y + (pts[bi + 1].y - pts[bi].y) * bu
  local indoors = IsIndoorsSafe()
  local baseAhead = indoors and AHEAD_INDOOR or SmartAhead(pts, bi, px, py, AHEAD)
  local need = indoors and AHEAD_INDOOR or min(AHEAD_MAX, baseAhead + 1.4 * max(0, off - 1))
  local left, found = 0, false
  local ax, ay = pts[n].x, pts[n].y
  if indoors then
    -- Indoors: never cut across a doorway/hallway corner closer than AHEAD_INDOOR, unless already standing on that vertex.
    local nx, ny = pts[bi + 1].x, pts[bi + 1].y
    local nd = sqrt((nx - px) ^ 2 + (ny - py) ^ 2)
    if nd >= 1 and nd <= AHEAD_INDOOR then
      ax, ay, found = nx, ny, true
    end
  end
  for i = bi, n - 1 do
    local a, b = pts[i], pts[i + 1]
    local ex, ey = b.x, b.y
    if not (a.kind == "drop" and b.kind == "land") then
      local seg = sqrt((ex - px) ^ 2 + (ey - py) ^ 2)
      if not found then
        if seg >= need and seg > 0 then
          local f = need / seg
          ax, ay, found = px + (ex - px) * f, py + (ey - py) * f, true
        else
          need = need - seg
        end
      end
      left = left + seg
    end
    px, py = ex, ey
  end
  return ax, ay, left + off, off
end

-- Grand Navigator's own destination, or nil. The events are hooked on first use and the current destination is read once.
local function GNDest(api)
  if not gnHooked then
    gnHooked = true
    pcall(api.On, "destination", function(d)
      gnDest = d
      for k in pairs(gnSeg) do gnSeg[k] = nil end
      if P.onDest then P.onDest() end
    end)
    pcall(api.On, "route", function()
      for k in pairs(gnSeg) do gnSeg[k] = nil end
      if P.onRoute then P.onRoute() end
    end)
    local ok, cur = pcall(api.Current)
    if ok and type(cur) == "table" then gnDest = cur.destination end
  end
  return gnDest
end

-- Where Grand Navigator is heading when it is the provider in use: continent, world x, y and what set it ("pin", "way", "go",
-- "api", "trip", "quest", "corpse"). nil when it has no destination.
function P.Destination()
  local prov = P.Active()
  if not (prov and prov.id == "gn") then return nil end
  local d = GNDest(prov.get())
  if type(d) == "table" and d.map and d.x and d.y then return d.map, d.x, d.y, d.src end
end

-- The map fractions on `uiMap` of a world point on the same continent, or nil.
function P.OnMap(cont, wx, wy, uiMap)
  if P.World(uiMap, 0.5, 0.5) ~= cont then return nil end
  return MapPos(cont, wx, wy, uiMap)
end

-- Asks for an aim on this goal from the active provider: returns east, north (yards) and yards left, or nil. Grand Navigator and
-- PathLab both give the planned line; the aim is a point a little further along that line (see LineAim), which turns smoothly at
-- corners where the line's next vertex would swing around. The line is planned again when you are off it or it is old. When Grand
-- Navigator is already following a route to this same spot (its own arrow), its own aim is used so the two arrows agree.
local function Follow(prov, key, t, cont, gx, gy, wx, wy, pm, px, py)
  local api = prov.get()
  local st = aimed[key]
  if not st or st.prov ~= prov.id or (st.gx - gx) ^ 2 + (st.gy - gy) ^ 2 > 4 then
    st = { gx = gx, gy = gy, prov = prov.id }
    aimed[key] = st
  else
    st.gx, st.gy = gx, gy
  end
  if prov.id == "gn" then
    local d = GNDest(api)
    if d and d.map == cont and (d.x - gx) ^ 2 + (d.y - gy) ^ 2 < OWN_NEAR * OWN_NEAR then
      -- Prefer Grand Navigator's own steered aim directly (floor-aware, curvature-aware, zero-copy, matches its arrow).
      local ok, a = pcall(api.Aim)
      if ok and type(a) == "table" and a.steered and a.east and a.north then
        return a.east, a.north, a.left or a.dist
      end
      -- Fallback for older Grand Navigator builds without steered Aim(): sample its live route via LineAim.
      local okC, cur = pcall(api.Current)
      local spine = okC and type(cur) == "table" and cur.map == cont and (cur.points or cur.full)
      if type(spine) == "table" and #spine >= 2 then
        local gst = gnSeg[key]
        if not gst then gst = {}; gnSeg[key] = gst end
        local lastPt = spine[#spine]
        if gst.n ~= #spine or gst.lx ~= lastPt.x or gst.ly ~= lastPt.y then
          gst.seg, gst.n, gst.lx, gst.ly = nil, #spine, lastPt.x, lastPt.y
        end
        local ax, ay, left = LineAim(gst, spine, wx, wy)
        if ax then
          local e, n = EastNorth(cont, ax, ay, pm, px, py, wx, wy)
          if e then return e, n, cur.left or left end
        end
      end
      if ok and type(a) == "table" and a.east and a.north then return a.east, a.north, a.left or a.dist end
      -- Grand Navigator owns this exact destination and is planning, paused or waiting: do not fire a competing duplicate search.
      if okC and type(cur) == "table" and (cur.state == "planning" or cur.state == "waiting" or cur.state == "paused" or cur.state == "failed") then
        return nil
      end
    end
  end
  local now = GetTime()
  local offLim = IsIndoorsSafe() and REPLAN_OFF_INDOOR or REPLAN_OFF
  local curOff = st.off or 0
  if st.pts and curOff > offLim then
    st.offSince = st.offSince or now
  else
    st.offSince = nil
  end
  local moved = not st.px or ((wx - st.px) * (wx - st.px) + (wy - st.py) * (wy - st.py) > REPLAN_MOVE * REPLAN_MOVE)
  local offPersisted = st.offSince and (now - st.offSince >= REPLAN_WAIT)
  local failReady = not st.failAt or (now - st.failAt >= REPLAN_FAIL) or moved
  local needPlan = (not st.pts and failReady) or offPersisted or (moved and curOff > 8 and now - (st.at or 0) > REPLAN_AGE)
  if not st.pending and needPlan then
    st.pending = true
    st.px, st.py = wx, wy
    local function Planned(pts, newLen)
      local doneAt = GetTime()
      st.pending, st.at = nil, doneAt
      if not pts then
        st.failAt = doneAt
        -- Keep a usable existing line across a transient failed search instead of snapping to straight-line.
        if st.pts and (st.off or 0) <= REPLAN_OFF * 2 then return end
        st.pts, st.seg, st.off = nil, nil, nil
        return
      end
      st.failAt = nil
      -- Hysteresis: while still on the existing route, switch only if the new route is clearly shorter (prevents left/right path flipping).
      if st.pts and (st.off or 0) <= REPLAN_OFF and st.left and newLen and newLen + SWITCH_YD >= st.left * (1 - SWITCH_PCT) then
        return
      end
      st.pts, st.seg, st.off = pts, nil, nil
      if P.onRoute then P.onRoute() end
    end
    if prov.id == "gn" then
      local dx, dy = gx - wx, gy - wy
      local opts = { audit = false, log = false, nearest = (dx * dx + dy * dy < NEAREST_MAX * NEAREST_MAX) or nil }
      local ok = pcall(api.Route, nil, { map = cont, x = gx, y = gy }, opts,
        function(res) Planned(res and res.ok and res.points or nil, res and res.ok and tonumber(res.length) or nil) end)
      if not ok then st.pending, st.at, st.failAt = nil, now, now end
    elseif prov.id == "pathlab" then
      local ok, started = pcall(api.FindWorldPath, cont, wx, wy, gx, gy,
        function(path) Planned(path and path.points or nil, path and tonumber(path.length) or nil) end)
      if not (ok and started ~= false) then st.pending, st.at, st.failAt = nil, now, now end
    end
  end
  if not st.pts then return nil end
  local ax, ay, left, off = LineAim(st, st.pts, wx, wy)
  if not ax then return nil end
  st.off, st.left = off, left
  local e, n = EastNorth(cont, ax, ay, pm, px, py, wx, wy)
  if e then return e, n, left end
  return nil
end

-- Points a target's bearing along a walking route instead of straight at it, and sets t.pdist to the walking yards left. Until a
-- route exists the target keeps its straight-line bearing (t.east, t.north, t.dist).
function P.AimTarget(t, pm, px, py)
  t.pdist = nil
  t.sbearing = deg(atan2(t.east, t.north)) % 360   -- the straight line, for anything that asks where the target really is
  local prov = P.Active()
  local key = P.Key(t)
  local east, north, rem
  if prov then
    local cont, wx, wy = P.PlayerWorld(pm, px, py)
    local gc, gx, gy = P.TargetWorld(t)
    if cont and gc == cont then
      local e, n, left = Follow(prov, key, t, cont, gx, gy, wx, wy, pm, px, py)
      if e then east, north, rem = e, n, left end
    end
  end
  if rem and rem <= ARRIVE then
    east, north, rem = nil, nil, t.dist or rem
  elseif rem == nil and t.dist and t.dist < ARRIVE then
    rem = t.dist
  end
  local now = GetTime()
  local st = shown[key]
  if rem == nil then
    -- Transient route loss (replan in flight, combat pause, brief API gap): hold the last smoothed bearing for LOST_GRACE
    -- seconds instead of snapping straight to t.sbearing, then smoothly glide back toward t.sbearing if the route stays absent.
    if not st then return end
    st.lost = st.lost or now
    local elapsedLost = now - st.lost
    if elapsedLost <= LOST_GRACE then
      local rad = math.rad(st.b)
      local len = sqrt(t.east * t.east + t.north * t.north)
      t.east, t.north = math.sin(rad) * len, math.cos(rad) * len
      st.t = now
      st.gap = 0
      return
    end
    local dt = min(max(now - st.t, 0), 0.5)
    local diff = (t.sbearing - st.b + 540) % 360 - 180
    local step = diff * (1 - exp(-dt / SMOOTH))
    local b = (st.b + step) % 360
    if math.abs(diff - step) < SNAP then
      shown[key] = nil
      return
    end
    st.b, st.t = b, now
    st.gap = math.abs((t.sbearing - b + 540) % 360 - 180)
    local rad = math.rad(b)
    local len = sqrt(t.east * t.east + t.north * t.north)
    t.east, t.north = math.sin(rad) * len, math.cos(rad) * len
    return
  end
  -- Smooth approach blend between ARRIVE_BLEND (20 yd) and ARRIVE (6 yd) when the walking path itself is close
  -- (never blends straight through a wall, cliff or floor when the walking route around it is much longer).
  local aimE, aimN = east or t.east, north or t.north
  if east and north and t.dist and t.dist > ARRIVE and t.dist < ARRIVE_BLEND and rem and rem <= ARRIVE_BLEND * 1.5 then
    local alpha = (t.dist - ARRIVE) / (ARRIVE_BLEND - ARRIVE)
    local rlen = sqrt(east * east + north * north)
    local dlen = sqrt(t.east * t.east + t.north * t.north)
    if rlen > 1e-4 and dlen > 1e-4 then
      aimE = (east / rlen) * alpha + (t.east / dlen) * (1 - alpha)
      aimN = (north / rlen) * alpha + (t.north / dlen) * (1 - alpha)
    end
  end
  local want = deg(atan2(aimE, aimN)) % 360
  if not st or now - st.t > 60 then
    st = { b = t.sbearing, t = now }
    shown[key] = st
  end
  st.lost = nil
  local dt = min(max(now - st.t, 0), 0.5)
  local diff = (want - st.b + 540) % 360 - 180
  local step = diff * (1 - exp(-dt / SMOOTH))
  local db = ns.db
  local cap = db and db.span > 0 and MAX_PX / (db.width / db.span) * dt or step   -- degrees this frame may turn: a fixed speed on screen
  step = step > cap and cap or (step < -cap and -cap or step)
  local b = (st.b + step) % 360
  if math.abs(diff - step) < SNAP then b = want % 360 end
  st.b, st.t = b, now
  st.gap = math.abs((want - b + 540) % 360 - 180)
  t.pdist = rem
  local len = sqrt(aimE * aimE + aimN * aimN)
  local rad = math.rad(b)
  t.east, t.north = math.sin(rad) * len, math.cos(rad) * len
end

-- True while any shown bearing is still gliding to its aim, so the markers keep updating while you stand still.
function P.Settling()
  for _, st in pairs(shown) do
    if st.gap and st.gap > 0.05 then return true end
  end
  return false
end

-- Status and the login warning ---------------------------------------------------------------------------------------------

-- One line per provider for the debug report and the settings page. The addon names are left as
-- they are; the state after each one is translated.
function P.Status()
  local lines = {}
  local use = P.Active()
  for _, p in ipairs(PROVIDERS) do
    local on, api = Enabled(p.addon), p.get() ~= nil
    local state
    if not on then state = L["off or not installed"]
    elseif not api then state = L["on, not ready"]
    else state = L["on and ready"] end
    lines[#lines + 1] = format("%s: %s%s", p.label, state, use == p and L["  <- in use"] or "")
  end
  return lines
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self)
  self:UnregisterAllEvents()
  C_Timer.After(6, WarnMany)   -- after the other addons have loaded their APIs
end)
