local ADDON, ns = ...

-- Localization.
--
-- Keys are the English text itself, so English needs no translation file and any text a language
-- has not translated yet falls back to readable English instead of a blank label or a raw key.
--
-- The language is a setting (db.language), not the client's locale: "auto" follows the client,
-- anything else is the locale code the player picked in the setup tour or the settings page. Every
-- translation file is loaded whichever client this is, because the player may pick a language the
-- client is not running in.
--
-- Adding a language:
--   1. Copy Locales\frFR.lua to Locales\<code>.lua, change the code and name in the Register call,
--      and translate the values. Leave the keys exactly as they are.
--   2. Add the file to GrandCompassHUD.toc beside the other locale files.
--   3. Optionally add a "## Notes-<code>:" line to the TOC for the addon list description.
-- The language lists in the settings page and the setup tour are built from what is registered,
-- so nothing else has to change.
--
-- Showing translated text:
--   ns.L["English text"]          looked up when it runs, so it is always in the current language
--   ns.LocText(fontString, key)   for text set once on a widget; re-applied when the language changes
--   ns.OnLocaleChange(fn)         for anything else that has to be rebuilt or re-read

local DEFAULT = "enUS"

local locales = {}        -- code -> { name = display name, strings = { [english] = translated } }
local order = {}          -- codes in the order the language lists show them
local active = {}         -- the strings table in use; empty for English

-- Registers one language: its locale code, its name written in that language, and its strings.
-- Registering a code twice replaces its strings and keeps its place in the list.
function ns.RegisterLocale(code, name, strings)
  if type(code) ~= "string" or code == "" or type(strings) ~= "table" then return end
  if not locales[code] then order[#order + 1] = code end
  locales[code] = { name = (type(name) == "string" and name ~= "") and name or code, strings = strings }
end

ns.RegisterLocale(DEFAULT, "English", {})   -- English is the keys, so its table stays empty

-- Looks up one text in the language in use. A key with no translation is returned unchanged.
ns.L = setmetatable({}, { __index = function(_, key) return active[key] or key end })

-- The language the client itself runs in, when there is a translation for it; English otherwise.
local function ClientLocale()
  local ok, code = pcall(GetLocale)
  if ok and type(code) == "string" and locales[code] then return code end
  return DEFAULT
end

-- The locale code actually in use: the saved choice, or the client's own while the choice is "auto"
-- or names a language this copy of the addon does not have.
function ns.CurrentLocale()
  local pick = ns.db and ns.db.language or "auto"
  if pick == "auto" or not locales[pick] then return ClientLocale() end
  return pick
end

-- The display name of a locale code ("frFR" -> "Français"), or the code itself if it is unknown.
function ns.LocaleName(code)
  local l = locales[code]
  return l and l.name or code
end

-- The choices for the language dropdowns: { value = "auto" or a locale code, text = label }, in
-- registration order with Automatic first. "Automatic" names the language it currently resolves to.
function ns.LanguageList()
  local list = { { value = "auto", text = format(ns.L["Automatic (%s)"], ns.LocaleName(ClientLocale())) } }
  for i = 1, #order do
    local code = order[i]
    list[#list + 1] = { value = code, text = locales[code].name }
  end
  return list
end

-- The label for the language setting's own button: the saved choice, shown the way the list shows it.
function ns.LanguageLabel()
  local pick = ns.db and ns.db.language or "auto"
  if pick == "auto" or not locales[pick] then
    return format(ns.L["Automatic (%s)"], ns.LocaleName(ClientLocale()))
  end
  return locales[pick].name
end

-- Live text ----------------------------------------------------------------------------------
-- Text that is set once when a widget is built has to be set again when the language changes.
-- Text that is built from numbers or names is not registered here: the code that formats it runs
-- again through its own refresh, and re-applying a plain key would wipe the formatted value.

local texts = {}
-- Shows the translation of `key` on a widget now, and again whenever the language changes.
-- Returns the widget, so it can wrap a constructor call.
function ns.LocText(obj, key)
  if type(obj) ~= "table" or type(obj.SetText) ~= "function" then return obj end
  if type(key) == "string" and key ~= "" then texts[#texts + 1] = { obj = obj, key = key } end
  pcall(obj.SetText, obj, ns.L[key])
  return obj
end

local callbacks = {}
-- Registers something to run after a language change, once the registered texts are back in step:
-- used for lists, formatted labels and anything else that has to be read again.
function ns.OnLocaleChange(fn)
  if type(fn) == "function" then callbacks[#callbacks + 1] = fn end
end

-- Puts the chosen language in use: swaps the strings table, re-applies every registered text and
-- runs the callbacks. One widget or callback failing is reported and does not stop the rest.
function ns.ApplyLocale()
  local code = ns.CurrentLocale()
  active = locales[code] and locales[code].strings or {}
  for i = 1, #texts do
    local t = texts[i]
    local ok, err = pcall(t.obj.SetText, t.obj, ns.L[t.key])
    if not ok then geterrorhandler()(err) end
  end
  for i = 1, #callbacks do
    local ok, err = pcall(callbacks[i])
    if not ok then geterrorhandler()(err) end
  end
end

-- Saves a language choice and puts it in use. `code` is "auto" or a registered locale code;
-- anything else is ignored so a bad value cannot leave the addon with no language.
function ns.SetLanguage(code)
  if not ns.db then return end
  if code ~= "auto" and not locales[code] then return end
  if ns.db.language == code then return end
  ns.db.language = code
  ns.ApplyLocale()
end
