-- NUR FÜR DIE ENTWICKLUNG: schreibt mit, was das Addon tut. tools/release.py lässt diese Datei im Paket weg.
-- Das Protokoll steht in SuccuberLog und wird beim /reload oder Ausloggen gespeichert. Lesen: python tools/log.py
--   /suclog           speichern (lädt die Oberfläche neu)
--   /suclog <Notiz>   eine Notiz ins Protokoll schreiben
local _, ns = ...
local SESSIONS, MAX = 5, 6000
local lines, missed = {}, 0
local clock = GetTimePreciseSec or GetTime
local start = clock()

local function show(v)
	v = ns.Clean(v)
	if v == nil then return "-" end
	if type(v) == "table" then return v.name or v.en or "{}" end
	return (tostring(v):gsub("[%c]", " "))
end
local function add(tag, ...)
	local out = {}
	for i = 1, select("#", ...) do out[i] = show((select(i, ...))) end
	lines[#lines + 1] = ("%9.2f %-6s %s"):format(clock() - start, tag, table.concat(out, " "))
	if #lines > MAX then
		-- Anfang der Sitzung behalten, danach das Älteste wegwerfen
		local keep = {}
		for i = 1, #lines do if i <= 300 or i > 1500 then keep[#keep + 1] = lines[i] end end
		missed = missed + #lines - #keep
		wipe(lines)
		for i, l in ipairs(keep) do lines[i] = l end
		lines[301] = ("--- %d Zeilen entfernt ---"):format(missed)
	end
end
ns.Log = add

-- Fehler mit Aufrufliste
local guard = ns.Guard
function ns.Guard(fn, ...)
	local args, n = { ... }, select("#", ...)
	return guard(function()
		local ok, err = xpcall(function() return fn(unpack(args, 1, n)) end, function(e)
			add("FEHLER", e, debugstack and debugstack(2, 12, 0) or "")
			return e
		end)
		if not ok then error(err, 0) end
	end)
end

-- Netz: alles, was hinausgeht (mit der Antwort des Spiels) und hereinkommt
local raw = ns.Outbox.Raw
function ns.Outbox.Raw(prefix, text, kind, target)
	local ok, result = raw(prefix, text, kind, target)
	add("RAUS", prefix, kind, target, "=>", ok and result or "Fehler: " .. show(result), text)
	return ok, result
end
ns.On("CHAT_MSG_ADDON", function(prefix, text, kind, sender, _, _, number, channel)
	if not (prefix and ns.Wire.BY_PREFIX[prefix]) then return end
	add(ns.Key(sender) == ns.Key(ns.Me()) and "ECHO" or "REIN", prefix, kind, channel, number, sender, text)
end)
for _, fn in ipairs({ "JoinTemporaryChannel", "LeaveChannelByName", "InitiateTrade", "AcceptGroup" }) do
	if _G[fn] then hooksecurefunc(_G, fn, function(a) add("RUF", fn, a) end) end
end

-- Meldungen zwischen den Teilen des Addons
local fire, SKIP = ns.Fire, { OFFERS = true, DRIVE = true, RIDE = true, TRADE_LOOK = true }
local ride, queue
function ns.Fire(msg, ...)
	if not SKIP[msg] then add("MELD", msg, ...) end
	fire(msg, ...)
	local r = ns.Rider.ride
	local now = r and table.concat({ r.svc, r.stage, show(r.reason), show(r.driver), show(r.price), "Gegenangebot", show(r.counter), "bezahlt", show(r.paid), "Platz", show(r.position) }, " ") or "keine"
	if now ~= ride then ride = now add("FAHRT", now) end
	local q = { ns.Driver.State() }
	for _, x in ipairs(ns.Driver.queue) do q[#q + 1] = x.name .. ":" .. x.stage .. ":" .. show(x.price) .. "/" .. show(x.paid) end
	now = table.concat(q, " ")
	if now ~= queue then queue = now add("TAXI", now) end
end
ns.Directory.Hear = (function(hear)
	return function(o)
		if not ns.Directory.Get(o.svc, o.name) then add("NEU", o.svc, o.name, o.net, o.state, o.price, o.placeText, o.place and "Ort bekannt" or "ORT UNBEKANNT", o.told and "weitergesagt") end
		return hear(o)
	end
end)(ns.Directory.Hear)

-- Spielereignisse, an denen eine Fahrt hängt
for _, e in ipairs({ "PARTY_INVITE_REQUEST", "GROUP_ROSTER_UPDATE", "CONFIRM_SUMMON", "CANCEL_SUMMON", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
	"TRADE_SHOW", "TRADE_CLOSED", "TRADE_MONEY_CHANGED", "TRADE_ACCEPT_UPDATE", "UI_INFO_MESSAGE", "UI_ERROR_MESSAGE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	"CHANNEL_PASSWORD_REQUEST" }) do
	ns.On(e, function(...) add("SPIEL", e, ...) end)
end
-- Systemzeilen nur während einer Fahrt, sonst ist es Rauschen
ns.On("CHAT_MSG_SYSTEM", function(text) if ns.Rider.Active() or ns.Driver.open then add("SPIEL", "SYSTEM", text) end end)
ns.On("CHAT_MSG_CHANNEL_NOTICE", function(what, _, _, full) add("SPIEL", "KANAL", what, full) end)
for _, e in ipairs({ "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
	ns.On(e, function(unit, _, spell) if unit == "player" then add("ZAUBER", e:sub(16), spell, spell and ns.SpellName(spell)) end end)
end
for _, e in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
	ns.On(e, function(addon, what) if addon == ns.ADDON then add("SPERRE", e, what) ns.Print("Vom Spiel gesperrt: " .. show(what)) end end)
end

-- Bedienung: Seiten, Knöpfe, der schwebende Taxameter
local page = ns.Window.Show
function ns.Window.Show(id)
	page(id)
	local f = ns.Window.Frame()
	add("SEITE", ns.Window.current, "links", math.floor(f:GetLeft() or -1), "unten", math.floor(f:GetBottom() or -1), "Größe", f:GetEffectiveScale())
end
local pick = ns.Book.Pick
function ns.Book.Pick(id, place) add("ZIEL", id, place) return pick(id, place) end
local button = ns.Theme.Button
function ns.Theme.Button(...)
	local b = button(...)
	b:HookScript("OnClick", function(self) add("KLICK", self.label:GetText()) end)
	return b
end
local refresh, plan = ns.Meter.Refresh, nil
function ns.Meter.Refresh()
	refresh()
	local b = SuccuberMeter
	local p = b and b.plan
	local now = p and table.concat({ p.act, p.rider and p.rider.name or "-", show(p.warn), p.click and "Klick" or show(p.macro) }, " ") or "aus"
	if now ~= plan then plan = now add("KNOPF", now) end
end

-- Was gibt es in diesem Spiel nicht?
local NEED = { "JoinTemporaryChannel", "GetChannelName", "GetChannelList", "LeaveChannelByName", "GetServerTime", "CreateFontFamily", "StaticPopup_Hide", "InitiateTrade",
	"UnitFactionGroup", "CheckInteractDistance", "C_ChatInfo.SendAddonMessage", "C_ChatInfo.RegisterAddonMessagePrefix", "C_AddOns.IsAddOnLoaded", "C_PartyInfo.InviteUnit",
	"C_PartyInfo.ConvertToRaid", "C_SummonInfo.ConfirmSummon", "C_Map.SetUserWaypoint", "C_Map.GetWorldPosFromMapPos", "CreateVector2D",
	"C_Spell.GetSpellName", "C_SpellBook.IsSpellKnown", "C_Item.GetItemCount",
	"C_FriendList.GetFriendInfoByIndex", "MenuUtil.CreateContextMenu", "TradeFrameTradeButton", "WorldMapFrame", "AddonCompartmentFrame" }
local function missing()
	local out = {}
	for _, path in ipairs(NEED) do
		local v = _G
		for part in path:gmatch("[^.]+") do v = type(v) == "table" and v[part] or nil end
		if v == nil then out[#out + 1] = path end
	end
	return #out > 0 and table.concat(out, ", ") or "nichts"
end
ns.On("ADDON_LOADED", function(name)
	if name ~= ns.ADDON then return end
	SuccuberLog = type(SuccuberLog) == "table" and SuccuberLog or {}
	table.insert(SuccuberLog, { at = date("%Y-%m-%d %H:%M:%S"), lines = lines })
	while #SuccuberLog > SESSIONS do table.remove(SuccuberLog, 1) end
end)
local last
ns.Listen("READY", function()
	local version, build = GetBuildInfo()
	add("START", ns.VERSION, version, build, ns.locale, ns.Me(), ns.class, ns.faction, "Dienste:", table.concat(ns.Driver.Services(), ","), "fehlender Zauber:", ns.Driver.Missing() or "keiner")
	add("START", "fehlt im Spiel:", missing())
	add("START", "Bildschirm", UIParent:GetWidth(), "x", UIParent:GetHeight(), "Größe", UIParent:GetEffectiveScale(), "Testkonto", ns.Outbox.Restricted(),
		"Wuber", ns.Call(C_AddOns and C_AddOns.IsAddOnLoaded, "Wuber"))
	for k, v in pairs(ns.db.settings) do if type(v) ~= "table" then add("START", "Einstellung", k, v) end end
	ns.Print("Entwicklerfassung, das Protokoll läuft. /suclog speichert, /suclog <Notiz> merkt etwas an.")
	ns.Every(5, function()
		local names = {}
		local r = { pcall(GetChannelList) }
		for i = 3, #r, 3 do names[#names + 1] = show(r[i - 1]) .. "." .. show(r[i]) end
		local now = ns.Channels.Status() .. " Angebote=" .. ns.Directory.OpenCount() .. " Liste: " .. table.concat(names, " ")
		if now ~= last then last = now add("STAND", now) end
	end)
end)

SLASH_SUCCUBERLOG1 = "/suclog"
SlashCmdList.SUCCUBERLOG = function(note)
	if note and note:match("%S") then
		add("NOTIZ", note)
		return ns.Print("Notiert: " .. note)
	end
	add("NOTIZ", "gespeichert")
	ReloadUI()
end
