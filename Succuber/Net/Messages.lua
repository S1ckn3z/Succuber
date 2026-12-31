-- Verbindet das Netz mit Liste, Fahrgast und Fahrer.
local _, ns = ...
local Net = { peers = { own = 0, open = 0 } }
ns.Net = Net
local Out, Wire = ns.Outbox, ns.Wire

-- ===== Fahrer: sich zeigen
local function offerFields(svc)
	local D = ns.Driver
	local detail = ""
	if svc == "portal" then
		local list = {}
		for id, spell in pairs(ns.PORTALS) do if ns.Knows(spell) then list[#list + 1] = id end end
		table.sort(list)
		detail = table.concat(list, " ")
	end
	return svc, D.place and D.place.en or "", D.map or 0, (D.x or 0) * 1000, (D.y or 0) * 1000, ns.GetFor("price", svc), D.State(),
		#D.queue, detail, ns.VERSION
end
local function openFields()
	local D = ns.Driver
	-- Felder des gemeinsamen Netzes: Ziel, Karte, x, y, Preis, Dienst, Stand, Gruppe, Plätze, Fraktion, Version, Abzeichen, Schlange, hört Kanal
	return D.place and D.place.en or "", D.map or 0, (D.x or 0) * 1000, (D.y or 0) * 1000, ns.GetFor("price", "summon"), "", D.State(),
		1, math.max(0, ns.Get("maxQueue") - #D.queue), ns.faction, "SU" .. ns.VERSION, "", #D.queue, ns.Channels.Ready("open") and "1" or ""
end
local lastBeacon, nextBeacon = -100, 0
local function beacon()
	local D = ns.Driver
	if not D.open then return end
	D.Locate()
	for _, svc in ipairs(ns.SERVICES) do
		if D.Serves(svc) then
			Out.Channel("own", nil, "O" .. svc, "O", offerFields(svc))
		end
	end
	if D.Serves("summon") then
		Out.Channel("open", nil, "D", "D", openFields())
	end
	lastBeacon = GetTime()
	-- Je mehr Fahrer es gibt, desto seltener meldet sich jeder einzelne.
	nextBeacon = lastBeacon + math.max(60, math.min(540, ns.Directory.OpenCount() * 3)) + math.random(-8, 8)
end
local due
local function soon()
	if due or not ns.Driver.open then return end
	due = true
	ns.After(math.max(0.5, 5 - (GetTime() - lastBeacon)), function() due = nil beacon() end)
end
ns.Listen("BEACON", soon)
ns.Listen("SETTING", function(key) if key == "price" or key == "serve" then soon() end end)
-- In der Pause nützt ein Angebot niemandem: nichts Wartendes mehr verschicken.
ns.Listen("DRIVE", function()
	if ns.Driver.State() == "paused" then for id in pairs(Wire.NETS) do Out.DropOffers(id) end end
end)
ns.Listen("CLOSING", function()
	for id in pairs(Wire.NETS) do Out.DropOffers(id, true) end
	Out.Channel("own", nil, "X", "X")
	Out.Channel("open", nil, "X", "X")
end)

-- ===== Fahrgast: fragen, wer da ist
local askedAt, askedIn = { own = -100, open = -100 }, {}
function Net.Ask(id, name)
	if id == "own" then Out.Channel("own", name, "Q", "Q") else Out.Channel("open", name, "Q", "Q", "1", "", "", "", "l", "", "SU" .. ns.VERSION, Wire.Id():sub(1, 4)) end
end
local function ask(id)
	local home = ns.Channels.Home(id)
	if not ns.Channels.Ready(id) or home.name == askedIn[id] and GetTime() - askedAt[id] < 45 then return end
	askedAt[id], askedIn[id] = GetTime(), home.name
	Net.Ask(id)
end
function Net.Look()
	ns.Channels.Need("own")
	ns.Channels.Need("open")
	ask("own")
	ask("open")
end
ns.Listen("CHANNEL", function(id)
	if ns.Window.IsOpen() or ns.Rider.Active() or id == "own" and ns.Get("near") and not ns.Driver.open then ns.After(1, function() ask(id) end) end
	soon()
end)
ns.Every(5, function()
	if ns.Driver.open or ns.Rider.Active() then
		ns.Channels.Need("own")
		ns.Channels.Need("open")
	end
	if ns.Driver.open and GetTime() > nextBeacon then beacon() end
	if ns.Window and ns.Window.IsOpen() then Net.Look() end
end)

-- ===== Eingang
local answered = {}
local function answer(id, to)
	local D = ns.Driver
	if not D.open or D.last or D.State() == "paused" or (answered[to] or -100) > GetTime() - 5 then return end
	answered[to] = GetTime()
	if id == "own" then
		for _, svc in ipairs(ns.SERVICES) do if D.Serves(svc) then Out.Whisper("own", to, "O", offerFields(svc)) end end
	elseif D.Serves("summon") then
		Out.Whisper("open", to, "D", openFields())
	end
end
local STATES = { open = "open", busy = "busy", paused = "paused", o = "open", b = "busy", p = "paused" }
local function coord(s)
	local n = Wire.Int(s, 0, 1000)
	return n and n / 1000
end
local on = {}
function on.O(id, name, f, direct)
	if id ~= "own" or not ns.CLASS[f[1]] then return end
	local map, x, y, price = Wire.Int(f[3], 0, 99999), coord(f[4]), coord(f[5]), Wire.Int(f[6], 0, 1e8)
	if not price or not STATES[f[7]] then return end
	ns.Directory.Hear({ net = "own", svc = f[1], name = name, placeText = f[2], place = ns.Places.Match(f[2], map, x, y), map = map, x = x, y = y,
		price = price, state = STATES[f[7]], queue = Wire.Int(f[8], 0, 99) or 0, detail = f[9], ttl = direct and 660 or 620 })
end
function on.D(id, name, f, direct)
	if id ~= "open" then return end
	-- Der Fahrer will nicht gelistet werden.
	if f[16] == "0" then return end
	local map, x, y, price = Wire.Int(f[2], 0, 99999), coord(f[3]), coord(f[4]), Wire.Int(f[5], 0, 1e8)
	if not price or not STATES[f[7]] or (f[10] ~= "" and f[10] ~= ns.faction) then return end
	ns.Directory.Hear({ net = "open", svc = "summon", name = name, placeText = f[1], place = ns.Places.Match(f[1], map, x, y), map = map, x = x, y = y,
		price = price, state = STATES[f[7]], queue = Wire.Int(f[13], 0, 99) or 0, ttl = direct and 660 or 600 })
end
function on.M(id, _, f)
	if id ~= "open" then return end
	-- Weitergesagte Liste: Orte in Feld 3, danach Name:Stand:Preis:Alter:Zeichen:Ort
	local places = {}
	for p in (f[3] .. ";"):gmatch("(.-);") do places[#places + 1] = p end
	for i = 5, math.min(#f, 24) do
		local who, state, price, age, _, at = f[i]:match("^([^:]+):(%a):(%d+):(%d+):(%d*):?(%d*)")
		if who and STATES[state] and tonumber(age) < 600 then
			local text = places[tonumber(at) or 1] or ""
			ns.Directory.Hear({ net = "open", svc = "summon", name = who, placeText = text, place = ns.Places.Exact(text),
				price = tonumber(price), state = STATES[state], queue = 0, told = true, ttl = 300 })
		end
	end
end
function on.X(_, name) ns.Directory.Drop(name) end
function on.Q(id, name, _, direct, at)
	if direct then return answer(id, name) end
	if at and at.role == "post" then
		-- An den Ausweichnamen fragen Fahrgäste, die sonst niemanden finden. Andere Fahrer fragen dort nur, ob der Kanal lebt.
		if not ns.Directory.IsDriver(name) then answer(id, name) end
		return
	end
	-- Auf eine öffentliche Frage antworten im Schnitt drei Fahrer, nicht alle.
	if math.random() < math.min(1, 3 / math.max(1, ns.Directory.OpenCount())) then
		ns.After(0.5 + math.random() * 4, function() answer(id, name) end)
	end
end
function on.R(id, name, f, direct)
	local price = Wire.Int(f[3], 0, 1e8)
	if not direct or not f[1]:match("^%w+$") or #f[1] > 12 or not price then return end
	local svc = id == "own" and f[10] ~= "" and f[10] or "summon"
	if not ns.CLASS[svc] or svc == "portal" and not ns.PORTALS[f[11]] then return end
	local D = ns.Driver
	local result, r = D.Request(name, id, f[1], { svc = svc, dest = f[2]:sub(1, 40), price = price, detail = f[11]:sub(1, 40), count = Wire.Int(f[12], 1, 40) or 1 })
	if result == "ok" then
		Out.Whisper(id, name, "A", f[1], r.price, (r.position or 1) * 60)
		if id == "own" and r.position then Out.Whisper(id, name, "P", f[1], r.position) end
	else
		Out.Whisper(id, name, "N", f[1], result, result == "closed" and "closed" or nil, id == "own" and result == "price" and r or nil)
	end
end
function on.A(_, name, f) ns.Rider.OnAnswer(name, f) end
function on.N(_, name, f) ns.Rider.OnRefuse(name, f) end
function on.S(_, name, f) ns.Rider.OnStage(name, f) end
function on.P(_, name, f) ns.Rider.OnPosition(name, f) end
function on.C(_, name, f) ns.Driver.OnCancel(name, f[1]) end
function on.L(_, name, f) ns.Driver.OnLanded(name, f[1]) end
function on.Y(_, name, f) ns.Driver.OnConfirmed(name, f[1]) end
function on.H(id, name, f)
	local amount = Wire.Int(f[3], 1, 1e8)
	if id == "own" and amount then ns.Driver.OnHelperPaid(name, f[1], f[2], amount) end
end
local PRIVATE = { M = true, A = true, N = true, S = true, P = true, C = true, L = true, Y = true, H = true }

ns.On("CHAT_MSG_ADDON", function(prefix, text, kind, sender, _, _, number, channel)
	local net = prefix and Wire.BY_PREFIX[prefix]
	if not net or not text or not sender or not ns.ready then return end
	local direct = kind == "WHISPER"
	if not direct and kind ~= "CHANNEL" then return end
	if ns.Key(sender) == ns.Key(ns.Me()) then
		if not direct then ns.Channels.Echo(channel, number) end
		return
	end
	local what, f = Wire.Decode(text)
	if not what or not on[what] or PRIVATE[what] and not direct then return end
	local at = not direct and ns.Channels.Heard(channel, number, what == "D" or what == "O") or nil
	on[what](net.id, sender, f, direct, at)
end)

-- Was gerade üblich ist: der Mittelwert (Median) der aktuellen Angebote.
function Net.UsualPrice(svc)
	local list = {}
	for _, o in ipairs((ns.Directory.List(svc))) do list[#list + 1] = o.price end
	table.sort(list)
	return #list >= 3 and list[math.ceil(#list / 2)] or nil
end
