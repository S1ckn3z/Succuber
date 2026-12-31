-- Grundgerüst: Ereignisse, geschützte Werte, Einstellungen, Namen, Geld.
local ADDON, ns = ...

ns.VERSION = "1.0.0"
ns.ADDON = ADDON
ns.GOLD = 10000

-- Das Spiel gibt im Kampf und in Schlachtfeldern manche Werte nur "geheim" heraus. Sie zu vergleichen löst Fehler aus,
-- deshalb geht jeder fremde Wert zuerst hier durch.
local issecret = issecretvalue or function() return false end
function ns.Clean(v)
	if issecret(v) then return nil end
	return v
end
local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if not ok then return nil end
	return ns.Clean(a), ns.Clean(b), ns.Clean(c)
end
ns.Call = call

-- Die letzten Fehler für den kopierbaren Bericht
ns.errors = {}
local function report(err)
	if #ns.errors < 10 then ns.errors[#ns.errors + 1] = tostring(ns.Clean(err) or "?"):sub(1, 400) end
	local h = geterrorhandler and geterrorhandler()
	if h then h(err) end
end
function ns.Guard(fn, ...)
	local args, n = { ... }, select("#", ...)
	return xpcall(function() return fn(unpack(args, 1, n)) end, report)
end

-- Spielereignisse
local frame, handlers = CreateFrame("Frame"), {}
function ns.On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		pcall(frame.RegisterEvent, frame, event)
	end
	table.insert(handlers[event], fn)
end
frame:SetScript("OnEvent", function(_, event, ...)
	local args, n = { ... }, select("#", ...)
	for i = 1, n do args[i] = ns.Clean(args[i]) end
	for _, fn in ipairs(handlers[event]) do ns.Guard(fn, unpack(args, 1, n)) end
end)

-- Eigene Nachrichten zwischen den Teilen des Addons
local listeners = {}
function ns.Listen(msg, fn)
	listeners[msg] = listeners[msg] or {}
	table.insert(listeners[msg], fn)
end
function ns.Fire(msg, ...)
	for _, fn in ipairs(listeners[msg] or {}) do ns.Guard(fn, ...) end
end

function ns.Every(seconds, fn)
	C_Timer.NewTicker(seconds, function() ns.Guard(fn) end)
end
function ns.After(seconds, fn)
	C_Timer.After(seconds, function() ns.Guard(fn) end)
end

-- Einstellungen: gespeichert wird nur, was vom Standard abweicht.
ns.DEFAULTS = {
	maxFare = 20 * ns.GOLD, autoNext = true, acceptInvite = true, payReminder = true, near = true,
	price = { summon = 4 * ns.GOLD, portal = 2 * ns.GOLD, food = 1 * ns.GOLD, lock = 1 * ns.GOLD },
	serve = { summon = true, portal = true, food = true, lock = true },
	reserve = 0, maxQueue = 10, share = 0, friendsFree = false, friendsFirst = false,
	pauseInside = true, chatRead = false, greet = false,
	sound = "horn", soundOn = true, scale = 100, minimap = true, minimapAngle = 215, mapPins = true, motion = true,
}
function ns.Get(key)
	local v = ns.db.settings[key]
	if v == nil then return ns.DEFAULTS[key] end
	return v
end
function ns.Set(key, value)
	if value == ns.DEFAULTS[key] then value = nil end
	ns.db.settings[key] = value
	ns.Fire("SETTING", key)
end
function ns.GetFor(key, svc)
	local own = ns.db.settings[key]
	if own and own[svc] ~= nil then return own[svc] end
	return ns.DEFAULTS[key][svc]
end
function ns.SetFor(key, svc, value)
	ns.db.settings[key] = ns.db.settings[key] or {}
	ns.db.settings[key][svc] = value
	ns.Fire("SETTING", key)
end

ns.On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	SuccuberDB = type(SuccuberDB) == "table" and SuccuberDB or {}
	ns.db = SuccuberDB
	for _, k in ipairs({ "settings", "block", "notes", "fav", "history", "refused" }) do
		if type(ns.db[k]) ~= "table" then ns.db[k] = {} end
	end
	ns.db.version = 1
end)
ns.On("PLAYER_LOGIN", function()
	ns.faction = call(UnitFactionGroup, "player") == "Alliance" and "A" or "H"
	ns.class = select(2, UnitClass("player"))
	ns.ready = true
	ns.Fire("READY")
end)

-- Namen: Das Spiel nennt Personen "Vorname Nachname". Schlüssel sind klein geschrieben, Flüster-Makros brauchen einen Bindestrich.
function ns.Key(name)
	name = ns.Clean(name)
	if type(name) ~= "string" or name == "" then return nil end
	return (name:gsub("%-", " "):lower())
end
function ns.UnitFull(unit)
	local a, b = call(UnitName, unit)
	if not a then return nil end
	return b and b ~= "" and a .. " " .. b or a
end
function ns.Me()
	return ns.UnitFull("player") or ""
end
function ns.MacroName(name)
	return (name:gsub("%s+", "-"):gsub("[|;/\\%[%]\n]", ""))
end
-- Zum Anvisieren mit Leerzeichen, nur beim Flüstern, Einladen und Entfernen steht der Bindestrich.
function ns.PlainName(name)
	return (name:gsub("%-", " "):gsub("[|;/\\%[%]\n]", ""))
end
function ns.UnitOf(name)
	local key, n = ns.Key(name), call(GetNumGroupMembers) or 0
	local raid = call(IsInRaid)
	for i = 1, raid and n or math.max(0, n - 1) do
		local unit = (raid and "raid" or "party") .. i
		if ns.Key(ns.UnitFull(unit)) == key then return unit end
	end
end
function ns.IsFriend(name)
	local key = ns.Key(name)
	for i = 1, call(C_FriendList and C_FriendList.GetNumFriends) or 0 do
		local info = call(C_FriendList.GetFriendInfoByIndex, i)
		if type(info) == "table" and ns.Key(info.name) == key then return true end
	end
	local n = call(IsInGuild) and call(GetNumGuildMembers) or 0
	for i = 1, n do
		if ns.Key(call(GetGuildRosterInfo, i)) == key then return true end
	end
	return false
end

-- Geld
local COIN = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
function ns.Money(copper, plain)
	copper = math.max(0, math.floor(tonumber(copper) or 0))
	local g, s = math.floor(copper / 10000), math.floor(copper % 10000 / 100)
	local t = s > 0 and ("%d,%02d"):format(g, s) or tostring(g)
	if ns.locale == "enUS" or ns.locale == "koKR" then t = t:gsub(",", ".") end
	return plain and t or t .. COIN
end

-- Texte: ns.L.SCHLUESSEL, fehlende fallen auf Englisch zurück.
ns.locale = GetLocale and GetLocale() or "enUS"
if ns.locale == "esMX" then ns.locale = "esES" elseif ns.locale == "enGB" then ns.locale = "enUS" end
local text = {}
ns.L = setmetatable({}, { __index = function(_, k) return text[k] or k end })
function ns.Locale(lang, t)
	ns.locales = ns.locales or {}
	ns.locales[lang] = t
	if lang == "enUS" or lang == ns.locale then
		for k, v in pairs(t) do text[k] = v end
	end
end
function ns.T(key, ...)
	return ns.L[key]:format(...)
end

function ns.Print(msg)
	print("|cfff6b90aSuccuber:|r " .. msg)
end

-- Eigene Töne liegen im Ordner Sounds, die übrigen kommen aus dem Spiel.
ns.SOUNDS = { { "horn", "horn.ogg" }, { "bell", "bell.ogg" }, { "till", "till.ogg" }, { "ping", 3175 }, { "gong", 5274 }, { "alarm", 12889 } }
function ns.Sound(force, which)
	if not (force or ns.Get("soundOn")) then return end
	for _, s in ipairs(ns.SOUNDS) do
		if s[1] == (which or ns.Get("sound")) then
			if type(s[2]) == "string" then
				ns.Call(PlaySoundFile, "Interface\\AddOns\\Succuber\\Sounds\\" .. s[2], "Master")
			else
				ns.Call(PlaySound, s[2], "Master")
			end
		end
	end
end

-- Dienste und wer sie anbieten kann
ns.SERVICES = { "summon", "portal", "food", "lock" }
ns.CLASS = { summon = "WARLOCK", portal = "MAGE", food = "MAGE", lock = "ROGUE" }
ns.RITUAL, ns.SHARD = 698, 6265
ns.PORTALS = { stormwind = 10059, ironforge = 11416, darnassus = 11419, orgrimmar = 11417, undercity = 11418, thunderbluff = 11420 }
function ns.SpellName(id)
	return call(C_Spell and C_Spell.GetSpellName, id)
end
function ns.Knows(id)
	return call(C_SpellBook and C_SpellBook.IsSpellKnown, id) or call(IsPlayerSpell, id) or false
end

function ns.InBattle()
	local inside, kind = call(IsInInstance)
	return inside and (kind == "pvp" or kind == "arena") or false
end
-- Whisper nur vorbereiten: abschicken tut ihn der Spieler selbst mit Enter.
function ns.PrepareWhisper(name, msg)
	call(ChatFrameUtil and ChatFrameUtil.OpenChat, "/w " .. ns.MacroName(name) .. " " .. msg)
end
