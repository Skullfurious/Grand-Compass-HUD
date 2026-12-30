local ADDON, ns = ...
local L = ns.L
local Kit = ns.ThemeKit

-- A theme is a snapshot of the "look": every color and layout/behavior key, except things
-- that are not part of a look (position, width, lock state, the CPU setting, the themes list itself).
-- (mk_native, Original Icon Colors, is a preference like those: picking a theme must not switch it, and it must not stop a theme matching.)
local EXCLUDE = { locked = true, optimize = true, glitchFx = true, xpPulse = true, width = true, mk_native = true,
  partyArrows = true, partyArrowTarget = true, partyArrowShape = true, partyArrowScale = true }
local KEYS = {}
for _, list in ipairs({ ns.COLOR_KEYS, ns.BEHAVIOR_KEYS }) do
  for _, k in ipairs(list) do
    if not EXCLUDE[k] then KEYS[#KEYS + 1] = k end
  end
end

-- The themes themselves, their colors and the format they are saved in are in ThemeKit.lua, which every Grand addon shares. New themes
-- are made in Grand Creator Kit.

-- Sets the default colors from your faction (Alliance, Horde or neutral). This runs at ADDON_LOADED, before saved variables are
-- merged, so a fresh install, "Reset" and the built-in Default theme all agree.
function ns.ApplyFactionDefaults()
  for k, v in pairs(Kit.ToCompass(Kit.Faction())) do ns.defaults[k] = v end
end

-- Built-in themes (cannot be deleted). Default is empty: it is the faction-aware defaults.
ns.BuiltinNames = Kit.BUILTIN
local BUILTIN = {}
for _, name in ipairs(Kit.BUILTIN) do
  BUILTIN[name] = name == Kit.DEFAULT and {} or Kit.ToCompass(Kit.Builtin(name))
end

-- The look you had before you picked a theme, when it was not a theme itself. It is kept so that picking one never loses it.
ns.CUSTOM_LOOK = "\1custom"

-- The text shown for a theme name: built-in names are translated, names the player saved are shown as saved.
-- The stored name is never translated, so saved themes are unaffected by the client language.
function ns.ThemeLabel(name)
  if name == ns.CUSTOM_LOOK then return L["Your Custom Look"] end
  if BUILTIN[name] then return L[name] end
  return name
end

-- Daylight is a toggle, not a theme: while it is on, the colors follow the game's clock in half-hour steps and the color
-- controls are locked. Turning it off puts back the colors the player had. Each keyframe is { hour, bg, accent, text,
-- north, xp }; the half-hour in between is blended from its two neighbours.
local DAY = {
  { 0.0,  { 0.03, 0.04, 0.10 }, { 0.55, 0.62, 0.95 }, { 0.80, 0.84, 0.95 }, { 0.95, 0.55, 0.60 }, { 0.35, 0.40, 0.85 } },  -- midnight
  { 5.5,  { 0.18, 0.10, 0.18 }, { 1.00, 0.62, 0.45 }, { 1.00, 0.90, 0.85 }, { 1.00, 0.85, 0.60 }, { 0.95, 0.50, 0.40 } },  -- dawn
  { 8.0,  { 0.10, 0.16, 0.24 }, { 1.00, 0.85, 0.45 }, { 0.95, 0.96, 1.00 }, { 1.00, 1.00, 0.90 }, { 0.40, 0.70, 0.95 } },  -- morning
  { 12.0, { 0.08, 0.20, 0.32 }, { 1.00, 0.92, 0.55 }, { 1.00, 1.00, 1.00 }, { 1.00, 0.95, 0.80 }, { 0.30, 0.75, 1.00 } },  -- noon
  { 17.0, { 0.24, 0.13, 0.06 }, { 1.00, 0.70, 0.25 }, { 1.00, 0.93, 0.80 }, { 1.00, 0.85, 0.50 }, { 1.00, 0.60, 0.20 } },  -- golden hour
  { 19.5, { 0.20, 0.08, 0.22 }, { 0.95, 0.50, 0.60 }, { 1.00, 0.88, 0.92 }, { 1.00, 0.75, 0.55 }, { 0.80, 0.35, 0.60 } },  -- dusk
  { 22.0, { 0.05, 0.06, 0.14 }, { 0.60, 0.65, 1.00 }, { 0.82, 0.86, 0.98 }, { 0.95, 0.55, 0.60 }, { 0.40, 0.45, 0.90 } },  -- night
  { 24.0, { 0.03, 0.04, 0.10 }, { 0.55, 0.62, 0.95 }, { 0.80, 0.84, 0.95 }, { 0.95, 0.55, 0.60 }, { 0.35, 0.40, 0.85 } },  -- midnight again
}
-- Blends two colors: f = 0 gives a, f = 1 gives b.
local function Mix(a, b, f)
  return { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f }
end
-- The half-hour of the game's day (0-47). GetGameTime is the realm clock the in-game UI shows.
local function DayBucket()
  local h, m = 12, 0
  if GetGameTime then
    local ok, hh, mm = pcall(GetGameTime)
    if ok and type(hh) == "number" and type(mm) == "number" then h, m = hh, mm end
  end
  return h * 2 + (m >= 30 and 1 or 0)
end
-- The palette for one half-hour of the game day, blended between the day cycle's colors.
local function DaylightPalette(bucket)
  local t = bucket / 2
  local a, b = DAY[1], DAY[#DAY]
  for i = 1, #DAY - 1 do
    if t >= DAY[i][1] and t <= DAY[i + 1][1] then a, b = DAY[i], DAY[i + 1]; break end
  end
  local f = (t - a[1]) / max(b[1] - a[1], 0.001)
  return Kit.ToCompass({ bg = Mix(a[2], b[2], f), accent = Mix(a[3], b[3], f), text = Mix(a[4], b[4], f),
    north = Mix(a[5], b[5], f), xp = Mix(a[6], b[6], f) })
end

-- Daylight changes colors only, the marker icon color included (it takes the palette's accent, like a theme does). Turning
-- Daylight off puts back every color it replaced.
local function ApplyDaylightColors()
  local bucket = DayBucket()
  for k, v in pairs(DaylightPalette(bucket)) do ns.db[k] = v end
  ns.db.dayBucket = bucket
end

-- True when the day and night color cycle is on.
function ns.DaylightOn() return ns.db and ns.db.daylight == true end
-- Turns the day and night color cycle on or off.
function ns.SetDaylight(on)
  local db = ns.db
  if on and not db.daylight then
    local keep = {}
    for _, k in ipairs(ns.COLOR_KEYS) do keep[k] = ns.Copy(db[k]) end
    db.preDaylight, db.daylight = keep, true
    ApplyDaylightColors()
  elseif not on and db.daylight then
    for k, v in pairs(db.preDaylight or {}) do db[k] = ns.Copy(v) end
    db.preDaylight, db.daylight, db.dayBucket = nil, nil, nil
  end
  ns.Apply()
  ns.TellOthers()
  if ns.RefreshSettings then ns.RefreshSettings() end
end

local before   -- the player's own look, kept here while a theme from Grand Creator Kit is being previewed

-- The id of the theme in use, or nil for Daylight and for a look that is no theme.
local function CurrentId()
  if before and before.daylight or ns.DaylightOn() then return nil end
  local name = ns.MatchTheme(before and before.look)
  if not name then return nil end
  return BUILTIN[name] and name or Kit.SavedId(name)
end

-- Passes a theme picked here on to the other Grand addons, while they match. They follow a look that is no theme live.
function ns.TellOthers() Kit.Picked(CurrentId() or Kit.LIVE) end

-- Deep comparison of two values.
local function Equal(a, b)
  if type(a) == "table" and type(b) == "table" then
    for k, v in pairs(a) do if not Equal(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
  elseif type(a) == "number" and type(b) == "number" then
    return math.abs(a - b) < 0.0005          -- slider/color-picker floats
  end
  return a == b
end

-- The settings of a saved theme: from Grand Creator Kit, or as this addon saved it before themes were made there.
local function SavedSettings(name)
  local creator = _G.GrandCreatorKit
  local made = type(creator) == "table" and creator.Themes and creator.Themes()[name]
  if made then return Kit.ToCompass(made) end
  if ns.db.themes and ns.db.themes[name] then return ns.db.themes[name] end
  local kept = ns.db.themeCache   -- a theme another Grand addon handed over
  return kept and kept.id == Kit.SavedId(name) and Kit.ToCompass(kept.theme) or nil
end

-- Full key set for a theme. Missing keys fall back to defaults, so themes saved by an older
-- version still work after new settings are added.
function ns.GetThemeData(name)
  local src = BUILTIN[name]
  if name == ns.CUSTOM_LOOK then src = ns.db.customLook end
  if not src then src = SavedSettings(name) end
  if not src then return nil end
  local data = {}
  for _, k in ipairs(KEYS) do
    local v = src[k]
    if v == nil then v = ns.defaults[k] end
    data[k] = ns.Copy(v)
  end
  return data
end

-- The names of your saved themes, sorted.
function ns.UserThemeNames() return Kit.SavedNames() end

-- A copy of the current value of every theme setting.
function ns.SnapshotTheme()
  local snap = {}
  for _, k in ipairs(KEYS) do snap[k] = ns.Copy(ns.db[k]) end
  return snap
end

-- Name of the saved/built-in theme the current settings (or the given ones) equal, or nil if they match none.
function ns.MatchTheme(look)
  local snap = look or ns.SnapshotTheme()
  if not look and ns.db and type(ns.db.pickedTheme) == "string" then
    local picked = ns.db.pickedTheme
    local cached = type(ns.db.themeCache) == "table" and ns.db.themeCache.id == Kit.SavedId(picked)
    if BUILTIN[picked] or Kit.Saved(picked) or cached then
      local data = ns.GetThemeData(picked)
      if data and Equal(snap, data) then return picked end
    end
  end
  for _, n in ipairs(ns.BuiltinNames) do
    if Equal(snap, ns.GetThemeData(n)) then return n end
  end
  for _, n in ipairs(ns.UserThemeNames()) do
    if Equal(snap, ns.GetThemeData(n)) then return n end
  end
  return nil
end

-- Active flat theme palette for drawing shared effects (scanlines, corner ornaments) on the bar, tooltip and popups.
function ns.ThemePalette()
  local prev = Kit.Previewing()
  if prev then return Kit.Flat(prev) end
  local id = CurrentId()
  if id then return Kit.Palette(id, ns.db) end
  local kept = ns.db and ns.db.themeCache
  if type(kept) == "table" and type(kept.theme) == "table" then
    local src = Kit.ToCompass(kept.theme)
    local full = {}
    for _, k in ipairs(KEYS) do
      local v = src[k]
      if v == nil then v = ns.defaults[k] end
      full[k] = v
    end
    if Equal(ns.SnapshotTheme(), full) then return Kit.Flat(kept.theme) end
  end
  return Kit.CompassLook() or Kit.Flat(Kit.Faction())
end

-- Applies a built-in or saved theme by name.
function ns.ApplyTheme(name)
  local data = ns.GetThemeData(name)
  if not data then return end
  if name ~= ns.CUSTOM_LOOK and not ns.DaylightOn() and not Kit.Previewing() and not ns.MatchTheme() then ns.db.customLook = ns.SnapshotTheme() end
  for _, k in ipairs(KEYS) do ns.db[k] = data[k] end
  if name == ns.CUSTOM_LOOK then
    ns.db.pickedTheme, ns.db.themeCache = nil, nil
  elseif BUILTIN[name] then
    ns.db.pickedTheme, ns.db.themeCache = name, nil
  else
    ns.db.pickedTheme = name
    Kit.Theme(Kit.SavedId(name), ns.db) -- cache saved theme so scanlines/ornaments survive without Grand Creator Kit
  end
  ns.db.daylight, ns.db.preDaylight, ns.db.dayBucket = nil, nil, nil   -- a theme sets every color itself, so Daylight turns off
  ns.Apply()
  ns.TellOthers()
  if ns.RefreshSettings then ns.RefreshSettings() end
end

-- Grand Creator Kit ----------------------------------------------------------------------------------------

-- Shows the theme being edited in Grand Creator Kit, or puts the player's own look back. The bar draws from the saved settings, so
-- they are lent to the preview and restored after it, at logout too.
local function ShowPreview()
  local db, theme = ns.db, Kit.Previewing()
  if theme then
    if not before then
      before = { look = ns.SnapshotTheme(), daylight = db.daylight, preDaylight = db.preDaylight, dayBucket = db.dayBucket }
    end
    local data = Kit.ToCompass(theme)
    for _, k in ipairs(KEYS) do
      local v = data[k]
      if v == nil then v = ns.defaults[k] end
      db[k] = ns.Copy(v)
    end
    db.daylight, db.preDaylight, db.dayBucket = nil, nil, nil
  elseif before then
    for k, v in pairs(before.look) do db[k] = v end
    db.daylight, db.preDaylight, db.dayBucket = before.daylight, before.preDaylight, before.dayBucket
    before = nil
  else
    return
  end
  ns.Apply()
end

Kit.Connect({
  id = ADDON, title = "Grand Compass HUD",
  Get = CurrentId,
  Set = function(id)   -- (Kit.LIVE is no theme here, so nothing happens)
    local name = Kit.SavedName(id) or id
    if not before then return ns.ApplyTheme(name) end
    local data = ns.GetThemeData(name)
    if data then
      before = { look = data }   -- picked during a preview: it shows when the preview ends
      if BUILTIN[name] then
        ns.db.pickedTheme, ns.db.themeCache = name, nil
      elseif name ~= ns.CUSTOM_LOOK then
        ns.db.pickedTheme = name
        Kit.Theme(Kit.SavedId(name), ns.db)
      end
    end
    ns.TellOthers()
  end,
  Store = function() return ns.db end,
  Refresh = function()
    if not ns.db then return end
    ShowPreview()
    if ns.RefreshSettings then ns.RefreshSettings() end
  end,
  -- The themes saved by this addon before Grand Creator Kit, with every setting filled in. Grand Creator Kit copies them.
  Legacy = function()
    if not ns.db then return nil end
    local out = {}
    for name, saved in pairs(ns.db.themes or {}) do
      local full = {}
      for _, k in ipairs(KEYS) do
        local v = saved[k]
        if v == nil then v = ns.defaults[k] end
        full[k] = ns.Copy(v)
      end
      out[name] = full
    end
    return out
  end,
})

Kit.RegisterHub("compass", {
  title = "Grand Compass HUD",
  order = 10,
  open = function()
    if ns.categoryID and Settings and Settings.OpenToCategory then
      Settings.OpenToCategory(ns.categoryID)
    end
  end,
  store = function() return ns.db end,
  refresh = function() if ns.RefreshSettings then ns.RefreshSettings() end end,
})

-- Concise status summary for the shared /gdebug command.
local function DebugStatus()
  local ver = "?"
  if C_AddOns and C_AddOns.GetAddOnMetadata then
    local ok, v = pcall(C_AddOns.GetAddOnMetadata, ADDON, "Version")
    if ok and type(v) == "string" and v ~= "" then ver = v end
  end
  local bar = _G.GCHFrame
  local shown = bar and bar.IsShown and (select(2, pcall(bar.IsShown, bar)) and "shown" or "hidden") or "not-built"
  local lock = (ns.db and ns.db.locked == false) and "unlocked" or "locked"
  local theme = CurrentId() or "custom"
  local prov = ns.Path and ns.Path.Active and ns.Path.Active()
  local route = prov and prov.label or "none"
  local daylight = ns.DaylightOn and ns.DaylightOn() and "on" or "off"
  local lowCPU = (ns.db and ns.db.optimize ~= false) and "on" or "off"
  return {
    string.format("v%s | bar=%s (%s) | theme=%s | route=%s", ver, shown, lock, tostring(theme), route),
    string.format("daylight=%s | lowCPU=%s | matchAll=%s", daylight, lowCPU, Kit.Linked() and "on" or "off"),
  }
end

Kit.RegisterDebug("compass", {
  title = "Grand Compass HUD",
  order = 10,
  aliases = { "hud", "gcompass" },
  status = DebugStatus,
  detail = function(rest) if ns.RunDebug then ns.RunDebug(rest or "") end end,
})

-- Refreshes the settings panel if it is currently built.
local function RefreshSettings()
  if ns.RefreshSettings then ns.RefreshSettings() end
end

-- Publishes Grand Compass HUD's key boolean toggles into the shared GrandThemeLink.settings registry (idempotent on locale change).
local function RegisterCompassSettings()
  if not Kit.RegisterSettings then return end
  Kit.RegisterSettings("GrandCompassHUD", {
    {
      id = "compass.unlock",
      label = L["Unlock (Drag To Move)"],
      get = function() return ns.db ~= nil and ns.db.locked == false end,
      set = function(v)
        if not ns.db then return end
        ns.db.locked = not v
        if ns.Apply then ns.Apply() end
        RefreshSettings()
      end,
      combatSafe = true,
      keywords = "compass unlock lock bar move drag position",
    },
    {
      id = "compass.xpBar",
      label = L["XP Bar + Hover Tooltip"],
      get = function() return ns.db ~= nil and ns.db.xpBar ~= false end,
      set = function(v)
        if not ns.db then return end
        ns.db.xpBar = v and true or false
        if ns.Apply then ns.Apply() end
        RefreshSettings()
      end,
      combatSafe = true,
      keywords = "compass xp experience bar tooltip show hide",
    },
    {
      id = "compass.defaultXP",
      label = L["Default XP Bar"],
      get = function() return ns.db ~= nil and not ns.db.hideBlizzXP end,
      set = function(v)
        if not ns.db then return end
        ns.db.hideBlizzXP = not v
        if ns.ApplyBlizzXP then ns.ApplyBlizzXP() end
        RefreshSettings()
      end,
      combatSafe = false,
      keywords = "compass blizzard default xp bar hide show",
    },
    {
      id = "compass.fadeOn",
      label = L["Fade Out When Idle"],
      get = function() return ns.db ~= nil and ns.db.fadeOn == true end,
      set = function(v)
        if not ns.db then return end
        ns.db.fadeOn = v and true or false
        RefreshSettings()
      end,
      combatSafe = true,
      keywords = "compass fade idle hide bar auto",
    },
    {
      id = "compass.partyArrows",
      label = L["Party Portrait Arrows"],
      get = function() return ns.db ~= nil and ns.db.partyArrows ~= false end,
      set = function(v)
        if not ns.db then return end
        ns.db.partyArrows = v and true or false
        if ns.PartyArrows and ns.PartyArrows.Refresh then ns.PartyArrows.Refresh() end
        RefreshSettings()
      end,
      combatSafe = true,
      keywords = "compass party portrait arrows direction group",
    },
    {
      id = "compass.daylight",
      label = L["Daylight: Auto Colors"],
      get = function() return ns.DaylightOn and ns.DaylightOn() or false end,
      set = function(v)
        if ns.SetDaylight then ns.SetDaylight(v and true or false) end
        RefreshSettings()
      end,
      combatSafe = true,
      keywords = "compass daylight auto colors time clock theme",
    },
    {
      id = "compass.scanlines",
      label = L["Scanlines (Bar + Tooltip)"],
      get = function() return ns.db ~= nil and ns.db.scanlines ~= false end,
      set = function(v)
        if not ns.db then return end
        ns.db.scanlines = v and true or false
        if ns.Apply then ns.Apply() end
        RefreshSettings()
      end,
      combatSafe = true,
      keywords = "compass scanlines bar tooltip crt lines",
    },
    {
      id = "compass.optimize",
      label = L["Low-CPU Rendering"],
      get = function() return ns.db ~= nil and ns.db.optimize ~= false end,
      set = function(v)
        if not ns.db then return end
        ns.db.optimize = v and true or false
        if ns.Apply then ns.Apply() end
        RefreshSettings()
      end,
      combatSafe = true,
      keywords = "compass cpu performance optimize fps",
    },
    {
      id = "compass.matchAll",
      label = L["Match All Grand Addons"],
      get = Kit.Linked,
      set = function(v) Kit.SetLinked(v and true or false); RefreshSettings() end,
      combatSafe = true,
      keywords = "compass theme match all grand addons link sync",
    },
    {
      id = "compass.hub",
      label = L["Grand Minimap Button"],
      get = Kit.HubShown,
      set = function(v) Kit.SetHubShown(v and true or false); RefreshSettings() end,
      combatSafe = true,
      keywords = "compass minimap button hub icon",
    },
  })
end
if ns.OnLocaleChange then ns.OnLocaleChange(RegisterCompassSettings) end
RegisterCompassSettings()

local logout = CreateFrame("Frame")
logout:RegisterEvent("PLAYER_LOGOUT")
logout:SetScript("OnEvent", function() if before then Kit.client.Preview(nil) end end)

-- Keeps Daylight in step with the game clock: when the half-hour has changed, the new colors are applied. The first check
-- runs right away (so login catches up), then one every 30 real seconds.
local dayAcc = 30
local dayFrame = CreateFrame("Frame")
dayFrame:SetScript("OnUpdate", function(_, elapsed)
  dayAcc = dayAcc + elapsed
  if dayAcc < 30 then return end
  local db = ns.db
  if not db then return end
  dayAcc = 0
  if db.daylight and db.dayBucket ~= DayBucket() then
    ApplyDaylightColors()
    ns.Apply()
    Kit.RefreshHub()
    if ns.RefreshSettings then ns.RefreshSettings() end
  end
end)
