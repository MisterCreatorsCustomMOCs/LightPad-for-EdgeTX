-- TNS|LightPad Editor|TNE
---------------------------------------------------------------------------
-- LightPad Editor - edit configs.lua of the LightPad widgets on the radio --
--                                                                       --
-- Author:  MisterCreators Custom MOCs                                   --
-- Date:    26.11.2026                                                   --
-- Version: 1.4                                                          --
--                                                                       --
-- License GPLv2: http://www.gnu.org/licenses/gpl-2.0.html               --
---------------------------------------------------------------------------

-- Install: /SCRIPTS/TOOLS/LPEdit.lua, start it from SYS -> Tools.
-- Needs EdgeTX 2.11 or newer on a colour radio (LVGL user interface).
--
-- Finds every LightPad widget copy in /WIDGETS/ (folders with configs.lua and output.lua),
-- shows its configs as blocks with text fields, dropdowns and toggles, and writes configs.lua
-- back. The old file is kept as configs.bak. If the new file does not load, the old one is
-- restored. Keys the editor doesn't know are kept as they are.

local VERSION = "1.4"
local LANG_FILE = "/SCRIPTS/mclang.txt" -- language of all MisterCreators programs (de / en)

local lang = "en"
local DE = {
	["off"] = "aus", ["none"] = "keine", ["auto"] = "auto", ["toggle"] = "umschalten", ["follow"] = "folgen",
	["up"] = "oben", ["mid"] = "Mitte", ["down"] = "unten",
	["off after turn"] = "aus nach Kurve", ["on when steering"] = "an beim Lenken",
	["configs.lua does not return a table"] = "configs.lua liefert keine Tabelle",
	["Error: could not write configs.lua"] = "Fehler: configs.lua kann nicht geschrieben werden",
	["Error: new file did not load, old file restored"] = "Fehler: neue Datei lädt nicht, alte wiederhergestellt",
	["Saved. Restart the radio to apply."] = "Gespeichert. Funke neu starten.",
	["Unsaved changes"] = "Nicht gespeichert", ["Leave without saving?"] = "Ohne Speichern verlassen?",
	["Hazards name"] = "Warnblinker Name", ["Hazards src"] = "Warnblinker Quelle",
	["Hazards mode"] = "Warnblinker Modus", ["Hazards pos"] = "Warnblinker Position",
	["Driving name"] = "Fahrt Name", ["Driving src"] = "Fahrt Quelle",
	["Steering name"] = "Lenkung Name", ["Steering src"] = "Lenkung Quelle",
	["Button "] = "Taste ", ["Up"] = "Hoch", ["Down"] = "Runter", ["Del"] = "Lösch",
	["Title"] = "Titel", ["Function"] = "Funktion", ["Automatic"] = "Automatik",
	["Invert direction"] = "Richtung umkehren", ["Dimmed with"] = "Gedimmt mit",
	["Momentary"] = "Taster", ["Switch mode"] = "Schaltmodus",
	["Src (fallback)"] = "Quelle (Ersatz)", ["Src position"] = "Quelle Position",
	["No LightPad widget found in /WIDGETS/."] = "Kein LightPad-Widget in /WIDGETS/ gefunden.",
	["A LightPad folder needs configs.lua and output.lua."] = "Ein LightPad-Ordner braucht configs.lua und output.lua.",
	["Choose the widget to edit:"] = "Widget zum Bearbeiten wählen:",
	["configs.lua could not be loaded:"] = "configs.lua konnte nicht geladen werden:",
	["unknown error"] = "unbekannter Fehler",
	["Fix the file on the PC (or restore configs.bak) and start the editor again."] =
		"Datei am PC reparieren (oder configs.bak zurückholen) und den Editor neu starten.",
	["  - not saved"] = "  - nicht gespeichert",
	["Save"] = "Speichern", ["Reload"] = "Neu laden", ["Discard all changes?"] = "Alle Änderungen verwerfen?",
	["Widgets"] = "Widgets", ["Widget"] = "Widget", ["Stream (LPn)"] = "Stream (LPn)",
	["Auto mixer"] = "Auto-Mischer", ["Show advanced"] = "Erweitert anzeigen",
	["Configuration"] = "Konfiguration", ["Config"] = "Konfig", ["New"] = "Neu", ["Copy"] = "Kopie",
	["Delete"] = "Löschen", ["Delete config "] = "Konfig löschen ",
	["\"? The configs after it move up one number."] = "\"? Die Konfigs danach rücken eine Nummer auf.",
	["Delete \""] = "\"", ["Name"] = "Name",
	["Brake light time"] = "Bremslicht-Zeit", ["Blink on time"] = "Blinker an-Zeit", ["Blink off time"] = "Blinker aus-Zeit",
	["Blinker on at steering"] = "Blinker an ab Lenkung", ["Blinker off delay"] = "Blinker aus-Verzögerung",
	["Flash time"] = "Blitz-Zeit", ["Double flash period"] = "Doppelblitz-Periode",
	["+ Add button"] = "+ Taste hinzufügen", ["Light "] = "Licht ",
	["LightPad Editor needs EdgeTX 2.11+"] = "LightPad Editor braucht EdgeTX 2.11+",
	["on a colour radio."] = "auf einer Farb-Funke.",
}
-- German text when the language is German, otherwise the English text itself
local function T(s)
	if lang == "de" and type(s) == "string" then
		return DE[s] or s
	end
	return s
end

-- translated copy of a list of display values (the values themselves stay English)
local function TL(list)
	local r = { }
	for i, v in ipairs(list) do
		r[i] = T(v)
	end
	return r
end

local function loadLang()
	for _, p in ipairs({ LANG_FILE, "/SCRIPTS/TOOLS/BrickConnect/config.txt" }) do
		local f = io.open(p, "r")
		if f then
			local txt = io.read(f, 64) or ""
			io.close(f)
			local l = string.match(txt, "lang=(%a%a)")
			if l == "de" or l == "en" then
				lang = l
				return
			end
		end
	end
	if getGeneralSettings then
		local ok, gs = pcall(getGeneralSettings)
		if ok and gs and type(gs.language) == "string" and string.lower(string.sub(gs.language, 1, 2)) == "de" then
			lang = "de"
		end
	end
end

local function saveLang()
	local f = io.open(LANG_FILE, "w")
	if f then
		io.write(f, "lang=" .. lang .. "\n")
		io.close(f)
	end
end

local MAX_CONFIGS = 10 -- the widget's "Config" setting goes up to 10
local MAX_BUTTONS = 8  -- outputs of the light module

local MODES     = { "auto", "toggle", "follow" }
local POSITIONS = { "up", "mid", "down" }
local TASTER    = { 0, 20, 50, 100, 200, 300, 500, 1000 } -- 10 ms ticks, 0 = off
local BRAKE     = { 30, 50, 100, 150, 200, 300, 500 }      -- 10 ms ticks
local BRAKE_DEFAULT = 100                                  -- BRAKE_TIME in functions.lua
local BLINK     = { 20, 25, 30, 35, 40, 50, 60, 75, 100, 150 } -- 10 ms ticks, max. 255
local BLINK_DEFAULT = 50                                   -- BLINK_DEFAULT in loadable.lua
local STEER_ON  = { 10, 15, 20, 25, 30, 40, 50 }           -- %, blinker mode "steer"
local STEER_ON_DEFAULT = 30                                -- STEER_ON in functions.lua
local STEER_HOLD = { 0, 20, 30, 50, 75, 100, 150, 200 }    -- 10 ms ticks, blinker mode "steer"
local STEER_HOLD_DEFAULT = 50                              -- STEER_HOLD in functions.lua
local FLASH_ON  = { 3, 4, 5, 6, 8, 10 }                    -- 10 ms ticks, double flash
local FLASH_ON_DEFAULT = 5                                 -- FLASH_ON_DEFAULT in loadable.lua
local FLASH_PERIOD = { 50, 60, 70, 80, 100, 120, 150, 200 } -- 10 ms ticks, double flash
local FLASH_PERIOD_DEFAULT = 80                            -- FLASH_PERIOD_DEFAULT in loadable.lua

-- Automatic of the blinkers: off, off after a turn (auto = true), on while steering (auto = "steer")
local BLINKER_AUTO = { "off", "off after turn", "on when steering" }
local BLINKER_AUTO_VALUES = { false, true, "steer" }

local BTN_ORDER = { "title", "func", "auto", "invert", "dimWith", "taster", "mode", "src", "pos" }
local SUB_ORDER = { "title", "src", "mode", "pos" }
local SUBS      = { "hazards", "driving", "steering" }

local widgets = { } -- LightPad widget folders found on the SD card
local wd            -- widget being edited: { name = ..., dir = ... }
local doc           -- loaded file: { stream, autoMixer, configs, extra }
local funcDefs = { } -- functions.lua of the widget
local funcNames = { } -- names for the function dropdown
local loadError
local cur = 1       -- selected config
local modified = false
local advanced = false
local status = ""
local statusErr = false
local needBuild = true
local exitTool = false
local scrollY, ignoreScroll = 0, 0
local W, CX, CW     -- layout: block width, x and width of the controls

---------------------------------------------------------------- files

local function fileExists(path)
	local f = io.open(path, "r")
	if f then
		io.close(f)
		return true
	end
	return false
end

local function readFile(path)
	local f = io.open(path, "r")
	if not f then
		return nil
	end
	local parts = { }
	while true do
		local s = io.read(f, 512)
		if not s or #s == 0 then
			break
		end
		parts[#parts + 1] = s
	end
	io.close(f)
	return table.concat(parts)
end

local function writeFile(path, text)
	local f = io.open(path, "w")
	if not f then
		return false
	end
	for pos = 1, #text, 512 do
		io.write(f, string.sub(text, pos, pos + 511))
	end
	io.close(f)
	return true
end

local function findWidgets()
	local seen = { }
	local function check(name)
		if seen[name] then
			return
		end
		seen[name] = true
		local d = "/WIDGETS/" .. name .. "/"
		if fileExists(d .. "configs.lua") and fileExists(d .. "output.lua") then
			widgets[#widgets + 1] = { name = name, dir = d }
		end
	end
	if dir then
		pcall(function()
			for n in dir("/WIDGETS") do
				if n ~= "." and n ~= ".." then
					check(n)
				end
			end
		end)
	end
	check("LightPad")
	for i = 2, 6 do
		check("LightPad" .. i)
	end
	table.sort(widgets, function(a, b) return a.name < b.name end)
end

---------------------------------------------------------------- data

local function deepCopy(t)
	if type(t) ~= "table" then
		return t
	end
	local c = { }
	for k, v in pairs(t) do
		c[k] = deepCopy(v)
	end
	return c
end

local function newConfig()
	local cfg = { name = "LightPad", buttons = { } }
	for i = 1, MAX_BUTTONS do
		cfg.buttons[i] = { title = T("Light ") .. i }
	end
	return cfg
end

local function loadFunctions(w)
	funcDefs, funcNames = { }, { }
	local chunk = loadScript(w.dir .. "functions.lua", "tc")
	local ok, t = false, nil
	if chunk then
		ok, t = pcall(chunk)
	end
	if ok and type(t) == "table" then
		funcDefs = t
		for k in pairs(t) do
			-- hazards is the built-in function of the hazard button, not for output buttons
			if type(k) == "string" and k ~= "hazards" then
				funcNames[#funcNames + 1] = k
			end
		end
	end
	table.sort(funcNames)
end

local function loadDoc(w)
	doc, loadError = nil, nil
	local chunk, err = loadScript(w.dir .. "configs.lua", "tc")
	if not chunk then
		loadError = tostring(err)
		return
	end
	local ok, t = pcall(chunk)
	if not ok or type(t) ~= "table" then
		loadError = ok and T("configs.lua does not return a table") or tostring(t)
		return
	end
	doc = { stream = t.stream or 1, autoMixer = t.autoMixer ~= false, configs = { }, extra = { } }
	for i, cfg in ipairs(t) do
		if type(cfg) == "table" then
			cfg.buttons = cfg.buttons or { }
			doc.configs[#doc.configs + 1] = cfg
		end
	end
	for k, v in pairs(t) do
		if type(k) == "string" and k ~= "stream" and k ~= "autoMixer" then
			doc.extra[k] = v
		end
	end
	if #doc.configs == 0 then
		doc.configs[1] = newConfig()
	end
	loadFunctions(w)
	cur, modified, status = 1, false, ""
end

local function changed()
	modified = true
	status = ""
end

-- Does a config need the hazard button / the driving or steering input?
local function cfgNeeds(cfg, what)
	for _, b in ipairs(cfg.buttons) do
		if what == "hazards" then
			if b.func == "blinkerL" or b.func == "blinkerR" then
				return true
			end
		else
			local f = b.func and funcDefs[b.func]
			for _, n in ipairs(f and f.needs or { }) do
				if n == what then
					return true
				end
			end
		end
	end
	return false
end

-- Does a config have a button with this function?
local function cfgHasFunc(cfg, name)
	for _, b in ipairs(cfg.buttons) do
		if b.func == name then
			return true
		end
	end
	return false
end

local function isBlinkerFunc(name)
	return name == "blinkerL" or name == "blinkerR"
end

-- Does a config have a blinker in mode "steer"?
local function cfgSteerBlinker(cfg)
	for _, b in ipairs(cfg.buttons) do
		if isBlinkerFunc(b.func) and b.auto == "steer" then
			return true
		end
	end
	return false
end

-- Does a config have a double flash button?
local function cfgFlashes(cfg)
	for _, b in ipairs(cfg.buttons) do
		local f = b.func and funcDefs[b.func]
		if f and f.flash then
			return true
		end
	end
	return false
end

-- Does a config have a blinking button (blinkers)?
local function cfgBlinks(cfg)
	for _, b in ipairs(cfg.buttons) do
		local f = b.func and funcDefs[b.func]
		if f and f.blink and not f.flash then
			return true
		end
	end
	return false
end

-- Buttons were moved or deleted: map(old number) gives the new number (nil = deleted),
-- fix the dimWith references of all buttons
local function remapDimWith(list, map)
	for _, b in ipairs(list) do
		if type(b.dimWith) == "number" then
			b.dimWith = map(b.dimWith)
		end
	end
end

local function swapButtons(list, i, j)
	list[i], list[j] = list[j], list[i]
	remapDimWith(list, function(n)
		if n == i then return j elseif n == j then return i end
		return n
	end)
end

local function hasAuto(name)
	local f = name and funcDefs[name]
	return f ~= nil and f.auto ~= nil
end

local function subGet(cfg, key, field)
	local t = cfg[key]
	return t and t[field]
end

local function subSet(cfg, key, field, v)
	cfg[key] = cfg[key] or { }
	cfg[key][field] = v
end

local function clean(s)
	if type(s) == "string" then
		s = string.match(s, "^%s*(.-)%s*$")
		if s == "" then
			return nil
		end
	end
	return s
end

-- src as typed: a number stays a number (source index), everything else a name like "sh"
local function srcValue(s)
	s = clean(s)
	if type(s) == "string" and string.match(s, "^%d+$") then
		return tonumber(s)
	end
	return s
end

-- Tidy up before saving: drop empty and default values
local function normalize()
	for _, cfg in ipairs(doc.configs) do
		cfg.name = clean(cfg.name) or "LightPad"
		for _, k in ipairs(SUBS) do
			local t = cfg[k]
			if type(t) == "table" then
				t.title = clean(t.title)
				t.src = srcValue(t.src)
				if t.mode == "auto" then t.mode = nil end
				if not t.src then t.pos = nil end
				if next(t) == nil then cfg[k] = nil end
			end
		end
		for i, b in ipairs(cfg.buttons) do
			b.title = clean(b.title) or (T("Light ") .. i)
			if b.func then
				if not (b.auto == "steer" and isBlinkerFunc(b.func)) then
					b.auto = (b.auto == true or b.auto == "steer")
				end
				b.invert = (b.invert == true)
			else
				b.auto, b.invert = nil, nil
			end
			local dw = b.dimWith
			if type(dw) ~= "number" or dw < 1 or dw > #cfg.buttons or dw == i then b.dimWith = nil end
			if b.taster == 0 then b.taster = nil end
			if b.mode == "auto" then b.mode = nil end
			b.src = srcValue(b.src)
			if not b.src then b.pos = nil end
		end
		if type(cfg.timing) == "table" and next(cfg.timing) == nil then cfg.timing = nil end
	end
end

---------------------------------------------------------------- writing configs.lua

local HEADER = [==[
---------------------------------------------------------------------------
-- LightPad - button configurations                                       --
--                                                                       --
-- Author:  MisterCreators Custom MOCs                                   --
-- Saved with the LightPad Editor %s                              --
--                                                                       --
-- License GPLv2: http://www.gnu.org/licenses/gpl-2.0.html               --
---------------------------------------------------------------------------

-- Easiest way to change this file: SYS -> Tools -> LightPad Editor on the radio.
--
-- Widget settings (one widget copy = one light module):
--   stream    = stream number 1-6, must be different for every widget copy.
--               Stream n is the output "LPn" of the mix script lpout.lua.
--   autoMixer = true:  the widget adds the mixer line "LPn" on the Output Channel if the channel is empty
--               false: set up the mixer line yourself
--
-- Button configurations, selected with the "Config" widget setting (max. 8 buttons each).
-- Per button:
--   title  = label shown on the button
--   taster = optional momentary time in 10ms ticks (100 = 1s), button falls back to OFF afterwards
--   src    = optional input (e.g. "sh") used when no switch is selected in the widget settings
--   pos    = only together with src: position that counts as active, "up", "mid" or "down" (default "down")
--   mode   = optional input mode: "auto" (default), "toggle" (button) or "follow" (switch)
--   func   = optional function from functions.lua: "reverse", "brake", "blinkerL", "blinkerR",
--            "flashA", "flashB" (double flash, A and B flash in turn, light module 1.6+)
--            or one you programmed yourself
--   auto   = true to let the function switch the button automatically (default false)
--            blinkers: true = off after a turn, "steer" = on while steering in their direction
--            flashB:   true = follows the flashA buttons (automatic when both use the same switch)
--   invert = true flips the direction of the driving and steering channel for this button
--   dimWith = optional number of another button (1-8): while that button is on and this one is off,
--            the output is dimmed (e.g. brake light with the tail light), light module 1.3+
--
-- Optional per config:
--   hazards  = { title = "...", src = "...", mode = "...", pos = "..." }  (only used with blinkers)
--   driving  = { title = "...", src = "..." }   setting "<title> Src", default "Driving Src"
--   steering = { title = "...", src = "..." }   setting "<title> Src", default "Steering Src"
--   timing   = { brake = 100, blinkOn = 50, blinkOff = 50 }   in 10ms ticks (defaults shown):
--              brake light time, blink on / off time (screen and light module 1.4+, max. 255)
--              more: steerOn = 30 (%%), steerHold = 50 (blinker mode "steer"),
--                    flashOn = 5, flashPeriod = 80 (double flash, light module 1.6+)
-- See "How to.txt" for the full description.
]==]

local function quote(s)
	s = string.gsub(tostring(s), "\\", "\\\\")
	s = string.gsub(s, "\"", "\\\"")
	s = string.gsub(s, "\n", "\\n")
	return "\"" .. s .. "\""
end

local function keyStr(k)
	if type(k) == "string" and string.match(k, "^[%a_][%w_]*$") then
		return k
	end
	if type(k) == "string" then
		return "[" .. quote(k) .. "]"
	end
	return "[" .. tostring(k) .. "]"
end

local value

-- Any table on one line: array part first, then the other keys sorted
local function tableStr(t)
	local parts, n = { }, #t
	for i = 1, n do
		parts[#parts + 1] = value(t[i])
	end
	local keys = { }
	for k in pairs(t) do
		if not (type(k) == "number" and k >= 1 and k <= n and k % 1 == 0) then
			keys[#keys + 1] = k
		end
	end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, k in ipairs(keys) do
		parts[#parts + 1] = keyStr(k) .. " = " .. value(t[k])
	end
	if #parts == 0 then
		return "{ }"
	end
	return "{ " .. table.concat(parts, ", ") .. " }"
end

value = function(v)
	if type(v) == "string" then
		return quote(v)
	elseif type(v) == "table" then
		return tableStr(v)
	end
	return tostring(v)
end

-- Table on one line with known keys in a fixed order, unknown keys after them
local function fields(t, order)
	local parts, seen = { }, { }
	for _, k in ipairs(order) do
		seen[k] = true
		if t[k] ~= nil then
			parts[#parts + 1] = k .. " = " .. value(t[k])
		end
	end
	local rest = { }
	for k in pairs(t) do
		if not seen[k] then
			rest[#rest + 1] = k
		end
	end
	table.sort(rest, function(a, b) return tostring(a) < tostring(b) end)
	for _, k in ipairs(rest) do
		parts[#parts + 1] = keyStr(k) .. " = " .. value(t[k])
	end
	return "{ " .. table.concat(parts, ", ") .. " }"
end

local function serialize()
	local dt = getDateTime and getDateTime()
	local date = dt and string.format("%04d-%02d-%02d", dt.year, dt.mon, dt.day) or "          "
	local out = { string.format(HEADER, date), "return {" }
	out[#out + 1] = "\tstream    = " .. tostring(doc.stream) .. ","
	out[#out + 1] = "\tautoMixer = " .. tostring(doc.autoMixer) .. ","
	for k, v in pairs(doc.extra) do
		out[#out + 1] = "\t" .. keyStr(k) .. " = " .. value(v) .. ","
	end

	for i, cfg in ipairs(doc.configs) do
		out[#out + 1] = ""
		out[#out + 1] = "\t-- Config " .. i
		out[#out + 1] = "\t{"
		out[#out + 1] = "\t\tname = " .. quote(cfg.name) .. ","
		for _, k in ipairs(SUBS) do
			if cfg[k] then
				out[#out + 1] = "\t\t" .. string.format("%-8s", k) .. " = " .. fields(cfg[k], SUB_ORDER) .. ","
			end
		end
		for k, v in pairs(cfg) do
			if k ~= "name" and k ~= "buttons" and k ~= "hazards" and k ~= "driving" and k ~= "steering" then
				out[#out + 1] = "\t\t" .. keyStr(k) .. " = " .. value(v) .. ","
			end
		end
		out[#out + 1] = "\t\tbuttons = {"
		for _, b in ipairs(cfg.buttons) do
			out[#out + 1] = "\t\t\t" .. fields(b, BTN_ORDER) .. ","
		end
		out[#out + 1] = "\t\t},"
		out[#out + 1] = "\t},"
	end
	out[#out + 1] = "}"
	return table.concat(out, "\n") .. "\n"
end

local function save()
	normalize()
	local path = wd.dir .. "configs.lua"
	local old = readFile(path)
	if old then
		writeFile(wd.dir .. "configs.bak", old)
	end
	if not writeFile(path, serialize()) then
		status, statusErr = T("Error: could not write configs.lua"), true
		return
	end
	-- Check the new file; "c" also renews the compiled .luac the widget loads
	local chunk = loadScript(path, "tc")
	local ok, t = false, nil
	if chunk then
		ok, t = pcall(chunk)
	end
	if not ok or type(t) ~= "table" then
		if old then
			writeFile(path, old)
			loadScript(path, "tc")
		end
		status, statusErr = T("Error: new file did not load, old file restored"), true
		return
	end
	modified = false
	status, statusErr = T("Saved. Restart the radio to apply."), false
	needBuild = true
end

---------------------------------------------------------------- user interface

local function rebuild()
	needBuild = true
end

-- language switch DE / EN, shared with the other MisterCreators programs
local function langButton()
	return { type = "button", text = string.upper(lang), w = 60, press = function()
		lang = (lang == "de") and "en" or "de"
		saveLang()
		needBuild = true
	end }
end

local function closeTool()
	exitTool = true
end

local function toWidgetList()
	wd, doc = nil, nil
	scrollY = 0
	rebuild()
end

-- Ask before throwing away changes, then do the action
local function leaveWith(action)
	if doc and modified then
		lvgl.confirm({
			title = T("Unsaved changes"),
			message = T("Leave without saving?"),
			confirm = action,
		})
	else
		action()
	end
end

-- Close button (top right) and RTN: exit the tool
local function onBack()
	leaveWith(closeTool)
end

local function openWidget(w)
	wd = w
	loadDoc(w)
	scrollY = 0
	rebuild()
end

local function label(text, font)
	return { type = "label", text = T(text), w = W, font = font }
end

local function sep()
	return { type = "rectangle", w = W, h = 2, filled = true, color = COLOR_THEME_SECONDARY1 }
end

-- One settings row: title on the left, control at CX
local function row(title, control, visible)
	control.x = CX
	return { type = "setting", title = T(title), w = W, visible = visible, children = { control } }
end

local function textRow(title, get, set, visible)
	local v = get()
	return row(title, {
		type = "textEdit", w = CW, length = 32,
		value = v and tostring(v) or "",
		set = function(s) set(s) changed() end,
	}, visible)
end

local function choiceRow(title, values, get, set, active, visible)
	return row(title, {
		type = "choice", w = CW, title = T(title), values = TL(values),
		get = get,
		set = function(i) set(i) changed() end,
		active = active,
	}, visible)
end

local function toggleRow(title, get, set, active, visible)
	return row(title, {
		type = "toggle",
		get = function() return get() and 1 or 0 end,
		set = function(v) set(v == 1) changed() end,
		active = active,
	}, visible)
end

local function indexOf(list, v, default)
	for i, x in ipairs(list) do
		if x == v then
			return i
		end
	end
	return default
end

local function buttonRow(children)
	for _, c in ipairs(children) do
		if c.type == "button" and type(c.text) == "string" then c.text = T(c.text) end
	end
	return { type = "box", w = W, flexFlow = lvgl.FLOW_ROW, flexPad = lvgl.PAD_MEDIUM, children = children }
end

local function isAdvanced()
	return advanced
end

-- Fields of the hazards / driving / steering entry of a config
local function subRows(items, cfg, key, title, visible, withMode)
	items[#items + 1] = textRow(title .. " name",
		function() return subGet(cfg, key, "title") end,
		function(s) subSet(cfg, key, "title", s) end, visible)
	local function advVisible()
		return advanced and visible()
	end
	items[#items + 1] = textRow(title .. " src",
		function() return subGet(cfg, key, "src") end,
		function(s) subSet(cfg, key, "src", s) end, advVisible)
	if withMode then
		items[#items + 1] = choiceRow(title .. " mode", MODES,
			function() return indexOf(MODES, subGet(cfg, key, "mode"), 1) end,
			function(i) subSet(cfg, key, "mode", MODES[i]) end, nil, advVisible)
		items[#items + 1] = choiceRow(title .. " pos", POSITIONS,
			function() return indexOf(POSITIONS, subGet(cfg, key, "pos"), 3) end,
			function(i) subSet(cfg, key, "pos", POSITIONS[i]) end,
			function() return clean(subGet(cfg, key, "src")) ~= nil end, advVisible)
	end
end

-- Dropdown for a value of timing = { ... } in 10 ms ticks, an unusual value from the file stays selectable
local function timingRow(items, cfg, title, key, choices, default, visible, fmt)
	local ticks = { }
	for _, t in ipairs(choices) do
		ticks[#ticks + 1] = t
	end
	local cv = subGet(cfg, "timing", key)
	if cv and not indexOf(ticks, cv) then
		ticks[#ticks + 1] = cv
	end
	local tv = { }
	for n, t in ipairs(ticks) do
		tv[n] = fmt and fmt(t) or string.format("%g s", t / 100)
	end
	items[#items + 1] = choiceRow(title, tv,
		function() return indexOf(ticks, subGet(cfg, "timing", key) or default, 1) end,
		function(n) subSet(cfg, "timing", key, ticks[n]) end,
		nil, visible)
end

-- One block per button
local function buttonBlock(items, cfg, i)
	local list = cfg.buttons
	local b = list[i]

	items[#items + 1] = sep()
	items[#items + 1] = buttonRow({
		{ type = "label", w = W - 3 * 70 - 30, font = BOLD,
			text = function() return T("Button ") .. i .. ": " .. (b.title or "") end },
		{ type = "button", text = "Up", w = 64,
			active = function() return i > 1 end,
			press = function()
				swapButtons(list, i, i - 1)
				changed() rebuild()
			end },
		{ type = "button", text = "Down", w = 64,
			active = function() return i < #list end,
			press = function()
				swapButtons(list, i, i + 1)
				changed() rebuild()
			end },
		{ type = "button", text = "Del", w = 64,
			active = function() return #list > 1 end,
			press = function()
				table.remove(list, i)
				remapDimWith(list, function(n)
					if n == i then return nil elseif n > i then return n - 1 end
					return n
				end)
				changed() rebuild()
			end },
	})

	items[#items + 1] = textRow("Title",
		function() return b.title end,
		function(s) b.title = s rebuild() end) -- the "Dimmed with" lists show the titles

	-- Function dropdown, a function unknown to functions.lua stays selectable
	local fv = { "none" }
	for _, n in ipairs(funcNames) do
		fv[#fv + 1] = n
	end
	if b.func and not indexOf(fv, b.func) then
		fv[#fv + 1] = b.func
	end
	items[#items + 1] = choiceRow("Function", fv,
		function() return indexOf(fv, b.func, 1) end,
		function(n)
			if n == 1 then
				b.func = nil
			else
				b.func = fv[n]
				local f = funcDefs[b.func]
				if b.auto == nil and hasAuto(b.func) and not (f and f.autoDefault == false) then
					b.auto = true
				end
			end
		end)

	items[#items + 1] = toggleRow("Automatic",
		function() return b.auto == true or b.auto == "steer" end,
		function(v) b.auto = v end,
		function() return hasAuto(b.func) end,
		function() return not isBlinkerFunc(b.func) end)
	-- Blinkers: off / off after a turn / on while steering
	items[#items + 1] = choiceRow("Automatic", BLINKER_AUTO,
		function()
			for n, v in ipairs(BLINKER_AUTO_VALUES) do
				if b.auto == v or (v == false and not b.auto) then
					return n
				end
			end
			return 1
		end,
		function(n) b.auto = BLINKER_AUTO_VALUES[n] end,
		nil,
		function() return isBlinkerFunc(b.func) end)
	items[#items + 1] = toggleRow("Invert direction",
		function() return b.invert == true end,
		function(v) b.invert = v end,
		function() return b.func ~= nil end)

	-- Dimmed while another button is on (e.g. brake light with the tail light)
	local dimNums, dv = { 0 }, { "off" }
	for n, other in ipairs(list) do
		if n ~= i then
			dimNums[#dimNums + 1] = n
			dv[#dv + 1] = n .. ": " .. (other.title or "")
		end
	end
	items[#items + 1] = choiceRow("Dimmed with", dv,
		function() return indexOf(dimNums, b.dimWith or 0, 1) end,
		function(n) b.dimWith = (dimNums[n] ~= 0) and dimNums[n] or nil end)

	-- Momentary time, an unusual value from the file stays selectable
	local ticks = { }
	for _, t in ipairs(TASTER) do
		ticks[#ticks + 1] = t
	end
	if b.taster and not indexOf(ticks, b.taster) then
		ticks[#ticks + 1] = b.taster
	end
	local tv = { }
	for n, t in ipairs(ticks) do
		tv[n] = (t == 0) and "off" or string.format("%g s", t / 100)
	end
	items[#items + 1] = choiceRow("Momentary", tv,
		function() return indexOf(ticks, b.taster or 0, 1) end,
		function(n) b.taster = (ticks[n] ~= 0) and ticks[n] or nil end)

	items[#items + 1] = choiceRow("Switch mode", MODES,
		function() return indexOf(MODES, b.mode, 1) end,
		function(n) b.mode = MODES[n] end)

	items[#items + 1] = textRow("Src (fallback)",
		function() return b.src end,
		function(s) b.src = s end, isAdvanced)
	items[#items + 1] = choiceRow("Src position", POSITIONS,
		function() return indexOf(POSITIONS, b.pos, 3) end,
		function(n) b.pos = POSITIONS[n] end,
		function() return clean(b.src) ~= nil end, isAdvanced)
end

local function newPage(title, subtitle, back)
	lvgl.clear()
	return lvgl.page({
		title = title,
		subtitle = subtitle,
		back = back,
		backButton = true, -- close button top right, calls back
		flexFlow = lvgl.FLOW_COLUMN,
		flexPad = lvgl.PAD_SMALL,
		-- keep the scroll position when the page is rebuilt (e.g. after moving a button)
		scrolled = function(x, y)
			if getTime() > ignoreScroll then
				scrollY = y
			end
		end,
		scrollTo = function() return 0, scrollY end,
	})
end

local function buildList()
	local page = newPage("LightPad Editor", "Version " .. VERSION, closeTool)
	local items = { buttonRow({ langButton() }) }
	if #widgets == 0 then
		items[#items + 1] = label("No LightPad widget found in /WIDGETS/.")
		items[#items + 1] = label("A LightPad folder needs configs.lua and output.lua.")
	else
		items[#items + 1] = label("Choose the widget to edit:")
		for _, w in ipairs(widgets) do
			items[#items + 1] = { type = "button", text = w.name, w = W, press = function() openWidget(w) end }
		end
	end
	page:build(items)
end

local function buildError()
	local page = newPage("LightPad Editor", wd.name, closeTool)
	page:build({
		label("configs.lua could not be loaded:", BOLD),
		label(loadError or T("unknown error")),
		label("Fix the file on the PC (or restore configs.bak) and start the editor again."),
	})
end

local function buildEditor()
	local cfgs = doc.configs
	if cur > #cfgs then cur = #cfgs end
	local cfg = cfgs[cur]

	local page = newPage("LightPad Editor",
		function() return wd.name .. (modified and T("  - not saved") or "") end, onBack)
	local items = { }

	-- Save / reload / widget list and status
	local actions = {
		{ type = "button", text = "Save", w = 100,
			active = function() return modified end,
			press = save },
		{ type = "button", text = "Reload", w = 100,
			press = function()
				if modified then
					lvgl.confirm({ title = T("Reload"), message = T("Discard all changes?"),
						confirm = function() openWidget(wd) end })
				else
					openWidget(wd)
				end
			end },
	}
	if #widgets > 1 then
		actions[#actions + 1] = { type = "button", text = "Widgets", w = 100,
			press = function() leaveWith(toWidgetList) end }
	end
	actions[#actions + 1] = langButton()
	actions[#actions + 1] = { type = "label", w = W - 30 - 110 * (#actions - 1) - 70,
		text = function() return status end,
		color = function()
			return statusErr and COLOR_THEME_WARNING or COLOR_THEME_PRIMARY1
		end }
	items[#items + 1] = buttonRow(actions)

	-- File settings
	items[#items + 1] = sep()
	items[#items + 1] = label("Widget", BOLD)
	items[#items + 1] = row("Stream (LPn)", {
		type = "numberEdit", w = 80, min = 1, max = 6,
		get = function() return doc.stream end,
		set = function(v) doc.stream = v changed() end,
	})
	items[#items + 1] = toggleRow("Auto mixer",
		function() return doc.autoMixer end,
		function(v) doc.autoMixer = v end)
	items[#items + 1] = row("Show advanced", {
		type = "toggle",
		get = function() return advanced and 1 or 0 end,
		set = function(v) advanced = (v == 1) end,
	})

	-- Config selection
	items[#items + 1] = sep()
	items[#items + 1] = label("Configuration", BOLD)
	local cv = { }
	for i, c in ipairs(cfgs) do
		cv[i] = i .. ": " .. (c.name or "")
	end
	items[#items + 1] = row("Config", {
		type = "choice", w = CW, title = "Config", values = cv,
		get = function() return cur end,
		set = function(i) cur = i rebuild() end,
	})
	items[#items + 1] = buttonRow({
		{ type = "button", text = "New", w = 90,
			active = function() return #cfgs < MAX_CONFIGS end,
			press = function()
				cfgs[#cfgs + 1] = newConfig()
				cur = #cfgs
				changed() rebuild()
			end },
		{ type = "button", text = "Copy", w = 90,
			active = function() return #cfgs < MAX_CONFIGS end,
			press = function()
				local c = deepCopy(cfg)
				c.name = (c.name or "LightPad") .. " 2"
				table.insert(cfgs, cur + 1, c)
				cur = cur + 1
				changed() rebuild()
			end },
		{ type = "button", text = "Delete", w = 90,
			active = function() return #cfgs > 1 end,
			press = function()
				lvgl.confirm({
					title = T("Delete config ") .. cur,
					message = T("Delete \"") .. (cfg.name or "") .. T("\"? The configs after it move up one number."),
					confirm = function()
						table.remove(cfgs, cur)
						changed() rebuild()
					end,
				})
			end },
	})
	items[#items + 1] = textRow("Name",
		function() return cfg.name end,
		function(s) cfg.name = s rebuild() end)
	subRows(items, cfg, "hazards", "Hazards", function() return cfgNeeds(cfg, "hazards") end, true)
	subRows(items, cfg, "driving", "Driving", function() return cfgNeeds(cfg, "drive") end, false)
	subRows(items, cfg, "steering", "Steering", function() return cfgNeeds(cfg, "steer") end, false)

	-- Timing of the automatic functions
	timingRow(items, cfg, "Brake light time", "brake", BRAKE, BRAKE_DEFAULT,
		function() return cfgHasFunc(cfg, "brake") end)
	timingRow(items, cfg, "Blink on time", "blinkOn", BLINK, BLINK_DEFAULT,
		function() return cfgBlinks(cfg) end)
	timingRow(items, cfg, "Blink off time", "blinkOff", BLINK, BLINK_DEFAULT,
		function() return cfgBlinks(cfg) end)
	timingRow(items, cfg, "Blinker on at steering", "steerOn", STEER_ON, STEER_ON_DEFAULT,
		function() return cfgSteerBlinker(cfg) end, function(v) return v .. " %" end)
	timingRow(items, cfg, "Blinker off delay", "steerHold", STEER_HOLD, STEER_HOLD_DEFAULT,
		function() return cfgSteerBlinker(cfg) end)
	timingRow(items, cfg, "Flash time", "flashOn", FLASH_ON, FLASH_ON_DEFAULT,
		function() return cfgFlashes(cfg) end)
	timingRow(items, cfg, "Double flash period", "flashPeriod", FLASH_PERIOD, FLASH_PERIOD_DEFAULT,
		function() return cfgFlashes(cfg) end)

	-- Buttons
	for i = 1, #cfg.buttons do
		buttonBlock(items, cfg, i)
	end
	items[#items + 1] = sep()
	items[#items + 1] = { type = "button", text = T("+ Add button"), w = W,
		active = function() return #cfg.buttons < MAX_BUTTONS end,
		press = function()
			cfg.buttons[#cfg.buttons + 1] = { title = T("Light ") .. (#cfg.buttons + 1) }
			changed() rebuild()
		end }

	page:build(items)
end

---------------------------------------------------------------- script

local function init()
	loadLang()
	W = LCD_W - 30
	CX = math.floor(W * 0.4)
	CW = W - CX - 16
	findWidgets()
	if #widgets == 1 then
		openWidget(widgets[1])
	end
end

local function run(event, touchState)
	if lvgl == nil then
		lcd.clear()
		lcd.drawText(10, 10, T("LightPad Editor needs EdgeTX 2.11+"), 0)
		lcd.drawText(10, 40, T("on a colour radio."), 0)
		if event == EVT_VIRTUAL_EXIT then
			return 1
		end
		return 0
	end
	if exitTool then
		return 1
	end
	-- Rebuild here and not inside a control's callback, the control would be deleted under itself
	if needBuild then
		needBuild = false
		ignoreScroll = getTime() + 50
		if not wd then
			buildList()
		elseif not doc then
			buildError()
		else
			buildEditor()
		end
	end
	return 0
end

return { init = init, run = run, useLvgl = true }
