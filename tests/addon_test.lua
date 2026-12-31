-- Das ganze Addon in der nachgestellten Welt. Aufruf: lua5.1 tests/addon_test.lua
local Mock = assert(loadfile("tests/mock.lua"))()
math.randomseed(7)
local G, fails, count = 10000, 0, 0
local function test(name, fn)
	count = count + 1
	local w = Mock.World()
	local ok, err = xpcall(function() fn(w) end, function(e) return e .. "\n" .. debug.traceback("", 2):sub(1, 700) end)
	for _, c in ipairs(w.clients) do if ok and c.errors[1] then ok, err = false, c.name .. ": " .. c.errors[1] end end
	if not ok then fails = fails + 1 print("FEHLER " .. name .. "\n  " .. tostring(err)) end
end
local function eq(a, b, what) if a ~= b then error((what or "") .. " erwartet " .. tostring(b) .. ", ist " .. tostring(a), 2) end end
local lock = function(w, o) o = o or {} o.class, o.zone, o.x, o.y = o.class or "WARLOCK", o.zone or 1446, o.x or .51, o.y or .29 o.name = o.name or "Morvena Dusk" return Mock.New(w, o) end
local rider = function(w, o) o = o or {} o.name = o.name or "Karl Grau" o.class = o.class or "WARRIOR" return Mock.New(w, o) end
local helper = function(w, d, n) local h = Mock.New(w, { name = n, class = "PRIEST", zone = 1446 }) d.group = d.group or { d } table.insert(d.group, h) h.group = d.group return h end
local function book(r, place, svc, o)
	r.ns.Window.Show("ride")
	Mock.Run(r.w, 12)
	local want = place and r.ns.Places.Exact(place)
	o = o or {} o.svc = svc or "summon"
	local first = r.ns.Directory.List(o.svc, want)[1]
	return r.ns.Rider.Book(want, first and first.key, o)
end

test("Ganze Fahrt: buchen, einladen, beschwören, zahlen, verabschieden", function(w)
	local d = lock(w) helper(w, d, "Ada Eins") helper(w, d, "Bea Zwei")
	d.ns.Set("share", 25)
	local r = rider(w)
	d.ns.Driver.Open()
	assert(book(r, "Gadgetzan"))
	Mock.Run(w, 3)
	eq(r.ns.Rider.ride.stage, "accepted")
	d:Meter() Mock.Run(w, 2)
	eq(r.ns.Rider.ride.stage, "grouped")
	eq(d.ns.Driver.Next().act, "summon")
	d:Meter() Mock.Run(w, 1)
	eq(r.ns.Rider.ride.stage, "popup") eq(d.ns.Driver.queue[1].stage, "summoning")
	r:Click("Accept summon") Mock.Run(w, 6)
	eq(r.ns.Rider.ride.stage, "arrived") eq(d.ns.Driver.queue[1].stage, "arrived")
	d:Meter() Mock.Run(w, 1)
	Mock.Run(w, 1) assert(r:Texts():find("Type 4.- into the trade window")) r:Pay(4 * G) Mock.Run(w, 1) assert(r:Texts():find("Now click Trade"))
	r:AcceptTrade() Mock.Run(w, 1)
	d:Meter() Mock.Run(w, 2)
	eq(r.ns.Rider.ride.stage, "done") eq(d.money, 1000000 + 4 * G)
	eq(d.ns.Driver.owed["Ada Eins"], G) eq(d.ns.Driver.owed["Bea Zwei"], G)
	eq(d.ns.Driver.Next().act, "remove")
	d:Meter() Mock.Run(w, 2)
	eq(#d.ns.Driver.queue, 0) eq(d.ns.Driver.earned, 4 * G)
	eq(d.ns.db.history[1].price, 4 * G) eq(r.ns.db.history[1].result, "done")
end)
test("Fahrt über das gemeinsame Netz", function(w)
	local d, r = lock(w), rider(w)
	d.ns.Driver.Open()
	r.ns.Window.Show("ride")
	Mock.Run(w, 12)
	-- Eigenes Netz ausblenden, als hätte der Fahrer ein anderes Addon
	r.ns.Directory.offers = {}
	for _, m in ipairs(w.sent) do if m.prefix == "WUBER" and m.text:match("^D~") then r:Fire("CHAT_MSG_ADDON", "WUBER", m.text, "CHANNEL", d.name) end end
	local o = r.ns.Directory.List("summon", r.ns.Places.Exact("gadgetzan"))[1]
	eq(o.net, "open") eq(o.price, 4 * G)
	assert(r.ns.Rider.Book(o.place, o.key, { svc = "summon" }))
	Mock.Run(w, 3)
	eq(r.ns.Rider.ride.stage, "accepted") eq(d.ns.Driver.queue[1].net, "open")
	for _, m in ipairs(w.sent) do if m.prefix == "WUBER" then
		assert(not m.text:match("^H"), "eigene Nachrichtenart im gemeinsamen Netz")
		if m.text:match("^D") then local n = select(2, m.text:gsub("~", "")) assert(n <= 15, "Felder für Codes dürfen nicht belegt sein: " .. m.text) end
	end end
end)
test("Absage: der nächste Fahrer wird gefragt, nie über dem Höchstpreis", function(w)
	local a, b, c = lock(w, { name = "Aa Eins" }), lock(w, { name = "Bb Zwei" }), lock(w, { name = "Cc Drei" })
	a.ns.SetFor("price", "summon", 2 * G) b.ns.SetFor("price", "summon", 3 * G) c.ns.SetFor("price", "summon", 90 * G)
	local r = rider(w)
	for _, d in ipairs({ a, b, c }) do d.ns.Driver.Open() end
	a.ns.Block.Set(r.name, "x")
	assert(book(r, "Gadgetzan"))
	Mock.Run(w, 4)
	eq(r.ns.Rider.ride.driver, "Bb Zwei") eq(r.ns.Rider.ride.stage, "accepted")
	r.ns.Rider.Cancel() Mock.Run(w, 2)
	eq(#b.ns.Driver.queue, 0)
	b.ns.Block.Set(r.name, "x")
	r.ns.Rider.Book(r.ns.Places.Exact("Gadgetzan"), nil, { svc = "summon" })
	Mock.Run(w, 8)
	eq(r.ns.Rider.ride.stage, "failed") eq(r.ns.Rider.ride.reason, "blocked")
	local _, n = r.ns.Directory.List("summon", nil, 20 * G)
	eq(n.total, 2) eq(n.hidden, 1)
end)
test("Schweigender Fahrer: Anfrage bleibt nie hängen und der Bildschirm bleibt stehen", function(w)
	local d, r = lock(w), rider(w)
	d.ns.Driver.Open()
	r.ns.Window.Show("ride") Mock.Run(w, 12)
	d.online = false
	d.Step = function(self, dt) self.now = self.now + dt end
	w.clients[1].inbox = {}
	local o = r.ns.Directory.List("summon")[1]
	r.ns.Rider.Book(o.place, o.key, { svc = "summon" })
	Mock.Run(w, 100)
	eq(r.ns.Rider.ride.stage, "failed")
	r:Click("Back to list")
	eq(r.ns.Rider.ride, nil)
end)
test("Abgemeldete Fahrer kommen durch Hörensagen nicht zurück", function(w)
	local r = rider(w)
	local D = r.ns.Directory
	D.Hear({ net = "open", svc = "summon", name = "Zilla Hex", price = G, state = "open", queue = 0 })
	r:Fire("CHAT_MSG_ADDON", "WUBER", "X~1", "CHANNEL", "Zilla Hex")
	eq(#D.List("summon"), 0)
	r:Fire("CHAT_MSG_ADDON", "WUBER", "M~1~1~f~Gadgetzan;Tanaris~~Zilla Hex:o:40000:12:0:1~Neu Hier:b:50000:3:0:2", "WHISPER", "Any Body")
	local l = D.List("summon")
	eq(#l, 1) eq(l[1].name, "Neu Hier") eq(l[1].place.id, "tanaris")
	r:Fire("CHAT_MSG_ADDON", "WUBER", "D~1~Gadgetzan~1446~510~290~40000~~open", "CHANNEL", "Zilla Hex")
	eq(#D.List("summon"), 2)
end)
test("Geheime Werte und Schlachtfeld lösen keine Fehler aus", function(w)
	local d, r = lock(w), rider(w)
	d.ns.Driver.Open() r.ns.Window.Show("ride")
	Mock.Run(w, 10)
	local S = Mock.SECRET
	for _, c in ipairs({ d, r }) do
		c.instance = "pvp"
		for _, e in ipairs({ "CHAT_MSG_SYSTEM", "UI_INFO_MESSAGE", "PARTY_INVITE_REQUEST", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED", "CHAT_MSG_ADDON", "TRADE_SHOW", "TRADE_ACCEPT_UPDATE" }) do c:Fire(e, S, S, S, S) end
	end
	Mock.Run(w, 150)
	eq(#r.errors, 0)
end)
test("Chatsperre: Nachrichten warten und gehen danach raus", function(w)
	local d, r = lock(w), rider(w)
	d.ns.Driver.Open() r.ns.Window.Show("ride") Mock.Run(w, 12)
	r.lockdown = true
	local o = r.ns.Directory.List("summon")[1]
	r.ns.Rider.Book(o.place, o.key, { svc = "summon" })
	Mock.Run(w, 6) eq(r.ns.Rider.ride.stage, "asking")
	r.lockdown = false Mock.Run(w, 9)
	eq(r.ns.Rider.ride.stage, "accepted")
end)
test("Preiserhöhung nach der Anfrage wird nicht stillschweigend angenommen", function(w)
	local r = rider(w)
	rider(w, { name = "Zilla Hex" })
	r.ns.Directory.Hear({ net = "open", svc = "summon", name = "Zilla Hex", price = 2 * G, state = "open", queue = 0 })
	r.ns.Rider.Book(nil, "zilla hex", { svc = "summon" })
	r:Fire("CHAT_MSG_ADDON", "WUBER", "A~1~" .. r.ns.Rider.ride.id .. "~90000~60", "WHISPER", "Zilla Hex")
	eq(r.ns.Rider.ride.stage, "failed") eq(r.ns.Rider.ride.reason, "price")
end)
test("Zu wenig Gold: gar nicht erst fragen", function(w)
	local r = rider(w, { money = G })
	r.ns.Directory.Hear({ net = "open", svc = "summon", name = "Zilla Hex", price = 2 * G, state = "open", queue = 0 })
	local ok, why = r.ns.Rider.Book(nil, "zilla hex", { svc = "summon" })
	eq(ok, false) eq(why, "gold") eq(r.ns.Rider.ride, nil)
end)
test("Fremde Einladungen und fremde Antworten bleiben ohne Wirkung", function(w)
	local d, r = lock(w), rider(w)
	local x = Mock.New(w, { name = "Fremd Person", class = "ROGUE" })
	d.ns.Driver.Open()
	assert(book(r, "Gadgetzan")) Mock.Run(w, 3)
	x.env.C_PartyInfo.InviteUnit("Karl-Grau")
	eq(r.group, nil) eq(r.ns.Rider.ride.stage, "accepted")
	r:Fire("CHAT_MSG_ADDON", "SUCCUBER", "S~1~" .. r.ns.Rider.ride.id .. "~paid", "WHISPER", "Fremd Person")
	eq(r.ns.Rider.ride.stage, "accepted")
	d:Fire("CHAT_MSG_ADDON", "SUCCUBER", "C~1~" .. r.ns.Rider.ride.id, "WHISPER", "Fremd Person")
	eq(#d.ns.Driver.queue, 1)
end)
test("Abgelehnte Einladung gilt nicht als angenommen", function(w)
	local d, r = lock(w), rider(w)
	r.ns.Set("acceptInvite", false)
	d.ns.Driver.Open() assert(book(r, "Gadgetzan")) Mock.Run(w, 3)
	d:Meter() r.invite = nil Mock.Run(w, 3)
	eq(r.ns.Rider.ride.stage, "invited")
	Mock.Run(w, 62) eq(d.ns.Driver.Next().act, "invite")
end)
test("Splitter-Reserve macht Pause und öffnet wieder", function(w)
	local d = lock(w, { shards = 3 })
	d.ns.Set("reserve", 3) d.ns.Driver.Open()
	eq(d.ns.Driver.State(), "paused")
	d.shards = 4 d:Fire("BAG_UPDATE_DELAYED") eq(d.ns.Driver.State(), "open")
end)
test("Letzte Fahrt: nimmt nichts mehr an und schließt von selbst", function(w)
	local d, r = lock(w), rider(w)
	d.ns.Driver.Open() assert(book(r, "Gadgetzan")) Mock.Run(w, 3)
	d.ns.Driver.LastRide()
	eq(d.ns.Driver.Request("Neu Hier", "own", "abcdef", { svc = "summon", price = 9 * G, count = 1, dest = "" }), "closed")
	r.ns.Rider.Cancel() Mock.Run(w, 2)
	eq(d.ns.Driver.open, false)
end)
test("Nichtzahler: Hinweis mit Sperren-Knopf, Zahler nie", function(w)
	local d, r = lock(w), rider(w)
	helper(w, d, "Ada Eins") helper(w, d, "Bea Zwei")
	d.ns.Driver.Open() assert(book(r, "Gadgetzan")) Mock.Run(w, 3)
	d:Meter() Mock.Run(w, 1) d:Meter() Mock.Run(w, 1)
	r.ns.Rider.AcceptSummon() Mock.Run(w, 5)
	r.Leave(r) Mock.Run(w, 12)
	eq(d.ns.db.history[1].result, "unpaid")
	d:Click("Block") eq(d.ns.Block.Is(r.name), true)
	eq(r.ns.Rider.ride.stage, "failed")
end)
test("Zahlung an einen Helfer: Fahrer bekommt die Meldung", function(w)
	local d, r = lock(w), rider(w)
	local h = helper(w, d, "Ada Eins") helper(w, d, "Bea Zwei")
	d.ns.Driver.Open() assert(book(r, "Gadgetzan")) Mock.Run(w, 3)
	d:Meter() Mock.Run(w, 1) d:Meter() Mock.Run(w, 1) r.ns.Rider.AcceptSummon() Mock.Run(w, 14)
	h.target = r h.env.InitiateTrade("target") r:Pay(4 * G) r:AcceptTrade() h:AcceptTrade()
	eq(r.ns.Rider.ride.stage, "done")
	Mock.Run(w, 2) d:Click("Correct")
	eq(d.ns.Driver.queue[1].stage, "paid")
end)
test("Überzahlung und Zahlung in zwei Teilen", function(w)
	local d, r = lock(w), rider(w)
	helper(w, d, "Ada Eins") helper(w, d, "Bea Zwei")
	d.ns.Driver.Open() assert(book(r, "Gadgetzan")) Mock.Run(w, 3)
	d:Meter() Mock.Run(w, 1) d:Meter() Mock.Run(w, 1) r.ns.Rider.AcceptSummon() Mock.Run(w, 5)
	for _, gold in ipairs({ 1, 5 }) do
		r.target = d r.env.InitiateTrade("target") r:Pay(gold * G) r:AcceptTrade() d:AcceptTrade() Mock.Run(w, 4)
	end
	eq(r.ns.Rider.ride.stage, "done") eq(d.ns.Driver.earned, 6 * G)
end)
test("Abgebrochener Handel zählt nicht als Zahlung", function(w)
	local d, r = lock(w), rider(w)
	helper(w, d, "Ada Eins") helper(w, d, "Bea Zwei")
	d.ns.Driver.Open() assert(book(r, "Gadgetzan")) Mock.Run(w, 3)
	d:Meter() Mock.Run(w, 1) d:Meter() Mock.Run(w, 1) r.ns.Rider.AcceptSummon() Mock.Run(w, 5)
	r.target = d r.env.InitiateTrade("target") r:Pay(4 * G) r:CancelTrade() Mock.Run(w, 5)
	eq(r.ns.Rider.ride.stage, "arrived") eq(d.ns.Driver.earned, 0)
end)
test("Portal: Treffpunkt, vorher zahlen, dann Portal", function(w)
	local d, r = lock(w, { class = "MAGE", zone = 1454 }), rider(w)
	d.ns.Driver.Open()
	assert(book(r, "Undercity", "portal", { detail = "undercity" })) Mock.Run(w, 3)
	d:Meter() Mock.Run(w, 1)
	eq(d.ns.Driver.Next().act, "trade") d:Meter() Mock.Run(w, 1)
	r:Pay(2 * G) r:AcceptTrade() d:Meter() Mock.Run(w, 1)
	eq(r.ns.Rider.ride.stage, "done") eq(d.ns.Driver.Next().act, "portal")
	assert(d:Meter():find("11418")) Mock.Run(w, 1)
	eq(d.ns.Driver.Next().act, "remove")
end)
test("Essen: Preis mal Menge, ohne Gruppe", function(w)
	local d, r = lock(w, { class = "MAGE", zone = 1454 }), rider(w)
	d.ns.Driver.Open()
	assert(book(r, nil, "food", { detail = "water", count = 3 })) Mock.Run(w, 3)
	eq(r.ns.Rider.ride.price, 3 * G) eq(d.ns.Driver.queue[1].price, 3 * G)
	d:Meter() Mock.Run(w, 1) r:Pay(3 * G) r:AcceptTrade() d:Meter() Mock.Run(w, 1)
	eq(#d.ns.Driver.queue, 0) eq(r.ns.Rider.ride.stage, "done")
end)
test("Schlösserknacken beim Schurken", function(w)
	local d, r = lock(w, { class = "ROGUE", zone = 1454 }), rider(w)
	d.ns.Driver.Open()
	assert(book(r, nil, "lock", { count = 2 })) Mock.Run(w, 3)
	eq(d.ns.Driver.queue[1].svc, "lock") eq(d.ns.Driver.queue[1].count, 2)
end)
test("Zu billige oder gefälschte Anfragen werden abgelehnt", function(w)
	local d, r = lock(w), rider(w)
	d.ns.Driver.Open() Mock.Run(w, 8)
	for _, t in ipairs({ "R~1~abcdef~Gadgetzan~1", "R~1~abc;ef~Gadgetzan~99999", "R~1~abcdef~Gadgetzan~-5", "R~1~abcdef~Gadgetzan~99999~~~~~~~hack", "R", "~~~~", "R~2~abcdef~G~99999" }) do
		d:Fire("CHAT_MSG_ADDON", "SUCCUBER", t, "WHISPER", r.name)
	end
	eq(#d.ns.Driver.queue, 0)
end)
test("Freunde: ohne Einstellung keine Sonderrolle", function(w)
	local d = lock(w, { friends = { "Karl Grau" } })
	d.ns.Driver.Open()
	local q = function(n, p) return d.ns.Driver.Request(n, "own", "abcdef", { svc = "summon", price = p, count = 1, dest = "" }) end
	eq(q("Karl Grau", G), "price")
	q("Erst Da", 4 * G) q("Karl Grau", 4 * G) eq(d.ns.Driver.queue[2].name, "Karl Grau")
	d.ns.Driver.Remove(d.ns.Driver.queue[2])
	d.ns.Set("friendsFirst", true) d.ns.Set("friendsFree", true) q("Karl Grau", G)
	eq(d.ns.Driver.queue[1].name, "Karl Grau") eq(d.ns.Driver.queue[1].price, 0)
end)
test("Reihenfolge ist fair und hängt nie am Namen", function(w)
	local r = rider(w)
	local Rank, none = r.ns.Rank, function() return false end
	local first = {}
	for s = 1, 600 do
		Rank.salt = s * 1571
		local l = {}
		for _, n in ipairs({ "aa a", "bb b", "cc c", "karma x" }) do l[#l + 1] = { key = n, state = "open", price = G, queue = 0, fit = 0 } end
		table.sort(l, function(a, b) return Rank.Before(a, b, none) end)
		first[l[1].key] = (first[l[1].key] or 0) + 1
	end
	for n, c in pairs(first) do assert(c > 90 and c < 230, n .. " " .. c) end
	assert(Rank.Before({ key = "z", state = "open", price = 1 }, { key = "a", state = "open", price = 2 }, none))
	assert(Rank.Before({ key = "z", state = "open", price = 9 }, { key = "a", state = "busy", price = 2 }, none))
	-- Kein VIP-Code im Addon, auch nicht versteckt
	for line in io.lines("Succuber/Succuber.toc") do
		local f = line:gsub("\r", ""):gsub("\\", "/")
		if f:match("%.lua$") and not f:match("^Locales") and not f:match("^UI") then
			local h = io.open("Succuber/" .. f, "rb") local s = h:read("*a"):lower() h:close()
			for _, bad in ipairs({ "founder", "whitelist", "vig%f[%A]", "premium" }) do assert(not s:find(bad), f .. ": " .. bad) end
		end
	end
end)
test("Orte: Akzente, Kürzel, Sprachen, Hyjal über die Karten-ID", function(w)
	for loc, q in pairs({ koKR = "하이잘", esES = "camara", frFR = "chateau", deDE = "hugel", enUS = "brd" }) do
		local c = rider(w, { name = "X " .. loc, locale = loc })
		assert(#c.ns.Places.Search(q) > 0 or loc == "esES" or loc == "frFR", loc .. " " .. q)
		c.zone = 2482 c.x, c.y = .2, .2
		eq(c.ns.Places.Here().id, "mounthyjal")
		for _, p in ipairs(c.ns.PlaceData) do assert(p.label and p.label ~= "" and p.map > 1000 and p.x >= 0 and p.x <= 1 and p.y >= 0 and p.y <= 1, p.id) end
	end
	local es = Mock.Find(w, "X esES")
	eq(es.ns.Places.Search("capilla de la esperanza")[1].id, "lightshopechapel")
	eq(es.ns.Places.Exact("The Crossroads").id, "crossroads")
	eq(Mock.Find(w, "X koKR").ns.Places.Exact("화약심지 항구").id, "powderfuseport")
	for _, p in ipairs(es.ns.Places.Search("", 200)) do assert(p.side ~= "A") end
end)
test("Testkonto: vorbereiteter Whisper statt stiller Fehlschlag", function(w)
	local r = rider(w, { trial = true })
	r.ns.Window.Show("ride")
	r.ns.Directory.Hear({ net = "open", svc = "summon", name = "Zilla Hex", place = r.ns.Places.Exact("Gadgetzan"), placeText = "Gadgetzan", price = 2 * G, state = "open", queue = 0 })
	r.ns.Book.Pick("ride", r.ns.Places.Exact("Gadgetzan"))
	r:Click("Call taxi")
	assert(r.chat:find("^/w Zilla%-Hex .*Gadgetzan"), r.chat)
	eq(#w.sent, 0)
end)
test("Gesperrter Kanal: nächster Name, und nach zwei Minuten wieder raus", function(w)
	w.dead = { WuberRideH = true, SuccuberH = true }
	local r = rider(w)
	r.ns.Set("near", false)
	r.ns.Window.Show("ride") Mock.Run(w, 25)
	eq(r.ns.Channels.Home("open").name, "WuberLiftH") eq(r.ns.Channels.Ready("own"), true)
	r.ns.Window.Toggle() Mock.Run(w, 135)
	for i = 2, 20 do eq(r.channels[i], nil) end
end)
test("Voller Kanal: beigetreten, aber stumm. Der Fahrgast findet die Fahrer trotzdem", function(w)
	w.full = function(name) return name == "WuberRideH" or name == "SuccuberH" end
	local d = lock(w)
	d.ns.Driver.Open() Mock.Run(w, 30)
	eq(d.ns.Channels.Home("open").name, "WuberLiftH") eq(d.ns.Channels.Home("own").name, "SuccuberH2")
	local r = rider(w)
	r.ns.Window.Show("ride") Mock.Run(w, 15)
	eq(#r.ns.Directory.List("summon"), 1)
	assert(r.joins < 14, r.joins)
end)
test("Nur der Fahrgast ist ausgesperrt: er schaut in anderen Kanälen nach", function(w)
	-- Der Fahrer steht im ersten Kanal, den der Fahrgast nicht hört; gefunden wird er am Ausweichnamen.
	local d = lock(w)
	d.ns.Driver.Open() Mock.Run(w, 40)
	eq(d.ns.Channels.Home("open").name, "WuberRideH")
	local posts = {}
	for _, e in pairs(d.ns.Channels.held) do if e.role == "post" then posts[e.name] = true eq(e.echoAt ~= nil, true) end end
	local old = math.random
	local list = {} for n in pairs(posts) do list[#list + 1] = tonumber(n:match("%d+$")) end
	eq(#list, 3)
	local r = rider(w)
	w.full = function(name, to) return to == r and (name == "WuberRideH" or name:find("^Succuber")) end
	r.ns.Window.Show("ride")
	Mock.Run(w, 30)
	local base = math.floor((r.env.GetServerTime() - 32400) / 86400) % 25 * 1600
	math.random = function(...) if ... == 100 then return list[1] - base end return old(...) end
	Mock.Run(w, 40) math.random = old
	eq(#r.ns.Directory.List("summon"), 1)
end)
test("Kanäle: Plätze des Spielers bleiben frei, Passwort-Fenster geht zu, Reste werden aufgeräumt", function(w)
	w.locked = { WuberRideH = true }
	local r = rider(w)
	for i = 2, 15 do r.channels[i] = "Gilde" .. i end
	r.channels[16] = "WuberStopH17"
	r.ns.Window.Show("ride") Mock.Run(w, 40)
	local n = 0 for i = 1, 20 do local c = r.channels[i] if c then n = n + 1 assert(c ~= "WuberStopH17", "Rest") end end
	assert(n <= 18, n) eq(r.hidden, "CHAT_CHANNEL_PASSWORD") eq(r.ns.Channels.Home("open").name, "WuberLiftH")
	for i = 2, 15 do eq(r.channels[i], "Gilde" .. i) end
end)
test("Läuft das andere Addon mit, bleiben dessen Kanäle unberührt", function(w)
	local r = rider(w)
	r.env.C_AddOns = { IsAddOnLoaded = function(n) return n == "Wuber" end }
	r.ns.Set("near", false)
	r.channels[2], r.channels[3] = "WuberRideH", "WuberStopH9"
	r.ns.Window.Show("ride") Mock.Run(w, 30) r.ns.Window.Toggle() Mock.Run(w, 140)
	eq(r.channels[2], "WuberRideH") eq(r.channels[3], "WuberStopH9") eq(r.channels[4], nil)
end)
test("Sendebremse: höchstens 4 am Stück und 1 je Sekunde", function(w)
	local r = rider(w)
	for i = 1, 30 do r.ns.Outbox.Whisper("open", "Zilla Hex", "Q", i) end
	Mock.Run(w, 10)
	assert(#w.sent <= 15, #w.sent)
end)
test("Viele Fahrer: Kanal bleibt ruhig", function(w)
	for i = 1, 25 do lock(w, { name = "Fahrer N" .. i }).ns.Driver.Open() end
	local r = rider(w)
	r.ns.Window.Show("ride") Mock.Run(w, 90, .5)
	eq(#r.ns.Directory.List("summon"), 25)
	assert(#w.sent < 260, #w.sent)
end)
test("Kampf: Taxameter wird nie im Kampf geändert", function(w)
	local d, r = lock(w), rider(w)
	d.ns.Driver.Open() assert(book(r, "Gadgetzan")) Mock.Run(w, 3)
	d:Fire("PLAYER_REGEN_DISABLED") d.combat = true
	Mock.Run(w, 10) d:Meter() Mock.Run(w, 2)
	eq(r.group, nil)
	d.combat = false d:Fire("PLAYER_REGEN_ENABLED") d:Meter() Mock.Run(w, 1) eq(r.ns.Rider.ride.stage, "grouped")
end)
test("Raid bei mehr als fünf, Makro zielt auf die richtige Person", function(w)
	local d = lock(w)
	for i = 1, 4 do helper(w, d, "Hilf N" .. i) end
	local r = rider(w)
	d.ns.Driver.Open() assert(book(r, "Gadgetzan")) Mock.Run(w, 3)
	d:Meter() Mock.Run(w, 1) eq(d.group.raid, true)
	assert(d.ns.Driver.Next().macro:find("/target [@raid6]", 1, true))
end)
test("SOS nimmt den günstigsten zum letzten Ziel", function(w)
	local r = rider(w, { db = { settings = { lastPlace = "gadgetzan" } } })
	local p = r.ns.Places.Exact("Gadgetzan")
	for n, g in pairs({ ["Teuer X"] = 9, ["Billig X"] = 3, ["Mittel X"] = 5 }) do rider(w, { name = n }) r.ns.Directory.Hear({ net = "open", svc = "summon", name = n, place = p, price = g * G, state = "open", queue = 0 }) end
	r.env.SlashCmdList.SUCCUBER("sos")
	eq(r.ns.Rider.ride.driver, "Billig X")
end)
test("Alle Seiten in allen Sprachen, auch leer und mit kaputten Daten", function(w)
	for _, loc in ipairs({ "enUS", "deDE", "esES", "frFR", "koKR", "ruRU" }) do
		for _, class in ipairs({ "WARLOCK", "MAGE", "ROGUE", "WARRIOR" }) do
			local c = Mock.New(w, { name = loc .. " " .. class, class = class, locale = loc, zone = 99999, db = { settings = 5, history = "x" } })
			for _, p in ipairs({ "ride", "services", "drive", "history", "settings" }) do c.ns.Window.Show(p) c:Step(.3) end
			c.ns.Driver.Open() c:Step(3) c.ns.Report() c.ns.Driver.Close()
			for k in c:Texts():gmatch("%f[%w_]%u%u+_%u+%f[^%w_]") do error("Text fehlt: " .. k) end
			c.ns.Window.Frame().close.scripts.OnClick() eq(c.ns.Window.IsOpen(), false)
		end
	end
	local en = w.clients[1].ns.locales
	for l, t in pairs(en) do for k in pairs(en.enUS) do assert(t[k], l .. " " .. k) end end
end)
test("Entwicklerprotokoll: schreibt Netz, Fahrt und Fehler mit, bleibt klein", function(w)
	local d, r = lock(w), rider(w)
	d.ns.Driver.Open() Mock.Run(w, 12) assert(book(r, "Gadgetzan")) Mock.Run(w, 5)
	local s = r.env.SuccuberLog[1]
	local all = table.concat(s.lines, "\n")
	for _, t in ipairs({ "START", "RAUS", "REIN", "ECHO", "NEU", "FAHRT", "SEITE", "STAND" }) do assert(all:find(" " .. t .. " "), t) end
	r.ns.Guard(function() error("Probe") end)
	assert(s.lines[#s.lines]:find("Probe")) r.errors[1] = nil r.ns.errors[1] = nil
	for i = 1, 9000 do r.ns.Log("X", i) end
	assert(#s.lines <= 6000 and s.lines[#s.lines]:find("9000") and table.concat(s.lines, "\n", 1, 5):find("START"))
end)
test("Abgewiesene Kanäle: weicht aus, belegt wenige Plätze, merkt sie sich, versucht es später wieder", function(w)
	w.refuse = {}
	for _, n in ipairs({ "Ride", "Lift", "Trip", "Fare", "Route", "Wheel", "Lane", "Mile", "Path", "Hop", "Way" }) do w.refuse["Wuber" .. n .. "H"] = true end
	local function dead(c) local n = 0 for i = 1, 20 do if w.refuse[c.channels[i] or ""] then n = n + 1 end end return n end
	local r = rider(w)
	r.channels[7] = "MeinKanal"
	for _ = 1, 10 do r.ns.Window.Show("ride") Mock.Run(w, 30) end
	eq(r.ns.Channels.Home("open").name, "WuberRoadH") eq(r.ns.Channels.Ready("open"), true)
	eq(dead(r), 4) eq(r.channels[7], "MeinKanal") assert(r.ns.Channels.looks > 10)
	-- Neu eingeloggt: sofort der brauchbare Kanal, ohne die abgewiesenen noch einmal zu versuchen
	local n = rider(w, { name = "Neu", db = { settings = {}, refused = r.ns.db.refused } })
	n.ns.Window.Show("ride") Mock.Run(w, 5)
	eq(n.ns.Channels.Home("open").name, "WuberRoadH") eq(n.channels[1] == "WuberRideH", false)
	-- Nach der Sperrfrist geht es wieder, und ein Echo löscht den Vermerk.
	w.refuse = {} Mock.Run(w, 1300)
	n.ns.Window.Show("ride") Mock.Run(w, 60)
	assert(n.ns.Channels.looks > 0) eq(n.ns.db.refused.wuberrideh, nil)
end)
test("Ansturm: Pause und Schließen stoppen Antworten, Abmeldung geht vor, Offline-Zeilen bleiben aus dem Chat", function(w)
	local d = lock(w)
	d.ns.Driver.Open() Mock.Run(w, 20)
	local function crowd(tag) for i = 1, 30 do d:Fire("CHAT_MSG_ADDON", "WUBER", "Q~1~1", "WHISPER", "Weg " .. tag .. i) end end
	local function answers(from) local n = 0 for i = from, #w.sent do if w.sent[i].kind == "WHISPER" and w.sent[i].text:find("^D") then n = n + 1 end end return n end
	local from = #w.sent + 1
	crowd("a") Mock.Run(w, 30)
	local n = answers(from) assert(n >= 8 and n <= 18, n) -- was nach 12 s noch wartet, verfällt
	local line = function(name) return d.filters.CHAT_MSG_SYSTEM(nil, "CHAT_MSG_SYSTEM", ("No player named '%s' is currently playing."):format(name)) end
	crowd("b") eq(line("Weg b1"), true) eq(line("Fremder Name"), false)
	eq(d.filters.CHAT_MSG_SYSTEM(nil, "CHAT_MSG_SYSTEM", "Willkommen"), false)
	Mock.Run(w, 40) eq(line("Weg b1"), false)
	crowd("c") from = #w.sent + 1
	d.ns.Driver.Close() Mock.Run(w, 5)
	eq(answers(from), 0)
	local bye for i = from, #w.sent do if w.sent[i].prefix == "WUBER" and w.sent[i].text == "X~1" then bye = w.sent[i].at end end
	assert(bye and d.now - bye > 3, "Abmeldung kam nicht sofort")
	d.ns.Driver.Open() Mock.Run(w, 20)
	d.ns.Driver.TogglePause() from = #w.sent + 1
	crowd("d") Mock.Run(w, 10) eq(answers(from), 0)
end)
test("Ohne Seelensplitter: Fahrerseite sagt, warum das Taxi Pause macht, und es öffnet von selbst", function(w)
	local d = lock(w, { shards = 0 })
	d.ns.Window.Show("drive") d.ns.Driver.Open() Mock.Run(w, 3)
	local function says() for _, x in ipairs(d.regions) do if x.text and x.text == d.ns.L.NO_SHARDS and Mock.visible(x) then return true end end return false end
	eq(d.ns.Driver.State(), "paused") eq(says(), true)
	d.shards = 1 d:Fire("BAG_UPDATE_DELAYED") Mock.Run(w, 6)
	eq(d.ns.Driver.State(), "open")
end)
test("Taxameter: nur mit Fahrgast da, lässt sich ausblenden, öffnet das Handy", function(w)
	local d = lock(w)
	d.ns.Driver.Open() Mock.Run(w, 2)
	local b = d.env.SuccuberMeter
	local function click(k) k.scripts.OnClick(k, "LeftButton") end
	eq(Mock.visible(b), false)
	assert(book(rider(w), "Gadgetzan")) Mock.Run(w, 3) eq(Mock.visible(b), true)
	click(b.phone) eq(d.ns.Window.IsOpen(), true) eq(d.ns.Window.current, "drive")
	click(b.phone) eq(d.ns.Window.IsOpen(), false)
	click(b.close) Mock.Run(w, 5) eq(Mock.visible(b), false) eq(#d.ns.Driver.queue, 1)
	assert(book(rider(w, { name = "Zweiter Gast" }), "Gadgetzan")) Mock.Run(w, 3) eq(Mock.visible(b), true)
	click(b.close) eq(Mock.visible(b), false)
	d.ns.Window.Show("drive") eq(Mock.visible(b), true)
	d:Fire("PLAYER_REGEN_DISABLED") d.combat = true click(b.close) eq(Mock.visible(b), true)
	d.combat = false d:Fire("PLAYER_REGEN_ENABLED") eq(Mock.visible(b), false)
end)
test("Minikarte: links Fahrgast, rechts Fahrer, wechselt die Seite, zweiter Klick schließt", function(w)
	local d = lock(w)
	local b, W = d.env.SuccuberMinimapButton, d.ns.Window
	local function click(button, page) b.scripts.OnClick(b, button) eq(W.IsOpen() and W.current or nil, page) end
	W.Show("settings") W.Toggle()
	click("LeftButton", "ride") click("RightButton", "drive") click("LeftButton", "ride") click("LeftButton", nil)
	click("RightButton", "drive") click("RightButton", nil) click("LeftButton", "ride")
end)
test("Zauber noch nicht gelernt: kein Taxi, die Seite nennt den Zauber, nach dem Lernen geht es", function(w)
	for class, spell in pairs({ WARLOCK = 698, MAGE = 5504, ROGUE = 1804 }) do
		local d = lock(w, { class = class, name = "Jung " .. class })
		d.unknown = true d.ns.Window.Show("drive")
		eq(d.ns.Driver.Open(), false) eq(d.ns.Driver.State(), "closed")
		assert(d:Texts():find("Spell" .. spell, 1, true), d:Texts())
		d.unknown = nil d:Fire("SPELLS_CHANGED") Mock.Run(w, 1)
		assert(not d:Texts():find("Spell" .. spell, 1, true)) d:Click(d.ns.L.BTN_OPEN) assert(d.ns.Driver.open)
	end
	-- Magier ohne Portale: nur Essen wird angeboten
	local m = lock(w, { class = "MAGE", name = "Ohne Portal" }) m.unknown = {}
	for _, id in pairs(m.ns.PORTALS) do m.unknown[id] = true end
	eq(m.ns.Driver.Open(), true) eq(m.ns.Driver.Serves("portal"), false) eq(m.ns.Driver.Serves("food"), true)
end)
test("Dienst aus: Taxi schließt, Wartende werden noch gefahren, Öffnen schaltet ihn wieder ein", function(w)
	local d, r = lock(w), rider(w)
	d.ns.Driver.Open() d.ns.SetFor("serve", "summon", false) eq(d.ns.Driver.open, false)
	eq(d.ns.Driver.Open(), true) eq(d.ns.GetFor("serve", "summon"), true) eq(d.ns.Driver.State(), "open")
	assert(book(r, "Gadgetzan")) Mock.Run(w, 3)
	d.ns.SetFor("serve", "summon", false) eq(d.ns.Driver.open, true) eq(d.ns.Driver.last, true) eq(#d.ns.Driver.queue, 1)
end)
test("Zielauswahl: rollt durch alle Orte, freie Fahrer zuerst, schließt beim Klick daneben", function(w)
	local r = rider(w)
	r.ns.Window.Show("ride")
	for i, place in ipairs({ "Booty Bay", "Booty Bay", "Gadgetzan" }) do
		rider(w, { name = "Fahrer N" .. i })
		r.ns.Directory.Hear({ net = "open", svc = "summon", name = "Fahrer N" .. i, place = r.ns.Places.Exact(place), price = i * G, state = "open", queue = 0 })
	end
	local edit, panel
	for _, x in ipairs(r.regions) do if x.type == "EditBox" and Mock.visible(x) then edit = x end end
	edit:SetText("") edit:SetFocus()
	for _, x in ipairs(r.regions) do if x.list and x.shown and x.list.items then panel = x end end
	local list = panel.list
	eq(list.items[1].place.en, "Booty Bay") eq(list.items[1].free, 2) eq(list.items[1].price, G) eq(list.items[2].place.en, "Gadgetzan")
	eq(#list.items, #r.ns.Places.Search("", 999)) assert(#list.items > 50)
	for _ = 1, 200 do panel.scripts.OnMouseWheel(panel, -1) end
	eq(list.offset, #list.items - 8) eq(list.rows[8].item, list.items[#list.items])
	edit.scripts.OnEnterPressed(edit) eq(panel.shown, false) eq(r.ns.Rider.ride, nil)
	edit:SetFocus() eq(panel.shown, true) eq(list.offset, 0)
	panel.over = true r:Fire("GLOBAL_MOUSE_DOWN", "LeftButton") eq(panel.shown, true)
	panel.over = false r:Fire("GLOBAL_MOUSE_DOWN", "LeftButton") eq(panel.shown, false)
	edit:SetFocus() list.rows[1].scripts.OnClick(list.rows[1]) eq(panel.shown, false) eq(edit:GetText(), "Booty Bay")
end)
test("Gegenangebot: annehmen, ablehnen, Zeit läuft ab, nie über dem Höchstpreis", function(w)
	local d, r = lock(w), rider(w)
	d.ns.Driver.Open()
	local function ask(price)
		if r.ns.Rider.ride then r.ns.Rider.Cancel() r.ns.Rider.Dismiss() end
		Mock.Run(w, 3) r.ns.Window.Show("ride") Mock.Run(w, 9)
		local o = r.ns.Directory.List("summon")[1]
		o.price = 2 * G -- die Liste kennt noch den alten Preis
		d.ns.db.settings.price = { summon = price }
		assert(r.ns.Rider.Book(o.place, o.key, { svc = "summon" })) Mock.Run(w, 3)
	end
	ask(5 * G)
	eq(r.ns.Rider.ride.stage, "counter") eq(r.ns.Rider.ride.counter, 5 * G) eq(#d.ns.Driver.queue, 0)
	r:Click(r.ns.T("BTN_COUNTER", r.ns.Money(5 * G))) Mock.Run(w, 3)
	eq(r.ns.Rider.ride.stage, "accepted") eq(r.ns.Rider.ride.price, 5 * G) eq(d.ns.Driver.queue[1].price, 5 * G)
	ask(6 * G) r:Click("No, ask the next driver") eq(r.ns.Rider.ride.stage, "failed") eq(r.ns.Rider.ride.reason, "price")
	ask(6 * G) eq(r.ns.Rider.ride.stage, "counter") Mock.Run(w, 62) eq(r.ns.Rider.ride.stage, "failed")
	ask(21 * G) eq(r.ns.Rider.ride.stage, "failed") eq(#d.ns.Driver.queue, 0)
	-- Fenster zu: eine Meldung mit Knopf
	r.ns.Rider.Dismiss() ask(5 * G) r.ns.Rider.Cancel()
end)
test("Taxi in der Nähe: ein Hinweis, Fußweg in der Liste, Ferne ans Ende", function(w)
	local m = lock(w, { name = "Pip Nah", class = "MAGE", zone = 1454, x = .5, y = .5 })
	local f = lock(w, { name = "Fee Fern", class = "MAGE", zone = 1411, x = .5, y = .5 })
	f.ns.SetFor("price", "food", G / 2)
	local r = rider(w, { zone = 1454, x = .6, y = .5 })
	m.ns.Driver.Open() f.ns.Driver.Open()
	Mock.Run(w, 150)
	assert(r:Texts():find("Pip Nah is close by") or r.env.SuccuberToast, "kein Hinweis")
	local n = 0
	for _, l in ipairs(r.env.SuccuberLog[1].lines) do if l:find("MELD   NEAR") then n = n + 1 assert(l:find("Pip Nah")) end end
	eq(n, 1) eq(r.channels[3], nil)
	local list = r.ns.Directory.List("food")
	eq(list[1].name, "Pip Nah") eq(list[2].name, "Fee Fern") eq(list[2].walk, math.huge)
	eq(r.ns.Places.WalkText(list[1].walk), "right here")
	r.x = .5 r.y = .5 r.zone = 1454 m.x = .9
	r.ns.Book.Open("food", list[1].key) assert(r:Texts():find("Orgrimmar, right here"))
	eq(r.ns.Places.WalkText(130), "2 min walk") eq(r.ns.Places.WalkText(math.huge), nil)
end)
test("Instanz: Taxi macht Pause und öffnet danach wieder", function(w)
	local d = lock(w)
	d.ns.Driver.Open() Mock.Run(w, 3) eq(d.ns.Driver.State(), "open")
	d.instance = "party" Mock.Run(w, 3) eq(d.ns.Driver.State(), "paused")
	eq(d.ns.Driver.Request("Karl Grau", "own", "abcdef", { svc = "summon", price = 9 * G, count = 1, dest = "" }), "busy")
	d.instance = nil Mock.Run(w, 3) eq(d.ns.Driver.State(), "open")
	d.ns.Set("pauseInside", false) d.instance = "party" Mock.Run(w, 3) eq(d.ns.Driver.State(), "open")
end)
test("Begrüßung: nur mit Klick, eigener Text, nie zu lang", function(w)
	local d, r = lock(w), rider(w)
	d.ns.Driver.Open() assert(book(r, "Gadgetzan")) Mock.Run(w, 3)
	eq(d.ns.Driver.Next().macro, nil)
	d.ns.Set("greet", true) d.ns.Set("greetText", "Hey {name}, {price} in {place} %1 {x}|")
	Mock.Run(w, 3) eq(w.whispers, nil)
	d:Meter() eq(#w.whispers, 1) eq(w.whispers[1], "Karl-Grau Hey Karl Grau, 4g in Gadgetzan %1 {x} ")
	d.ns.Set("greetText", ("ä한"):rep(80))
	local line = d.ns.Driver.Greeting(d.ns.Driver.queue[1])
	assert(#line <= 250 and #line > 240) assert(line:match("[\194-\244][\128-\191]+$"))
	-- Einstellungen: tippen speichert, leer heißt Standard
	d.ns.Window.Show("settings") d:Click("Driver")
	local e for _, x in ipairs(d.regions) do if x.type == "EditBox" and Mock.visible(x) then e = x end end
	e.text = "Moin {name}" e.scripts.OnTextChanged(e, true) eq(d.ns.Get("greetText"), "Moin {name}") assert(d:Texts():find("Moin Morvena Dusk"))
	e.text = " " e.scripts.OnTextChanged(e, true) eq(d.ns.Get("greetText"), nil)
end)
test("Chat: ab Werk aus, erkennt Anfragen und keine Werbung", function(w)
	local d = lock(w) helper(w, d, "Ada Eins") helper(w, d, "Bea Zwei")
	local r = rider(w)
	d.ns.Driver.Open() Mock.Run(w, 2)
	d:Fire("CHAT_MSG_CHANNEL", "WTB summon to gadgetzan", "Karl-Grau") eq(d.ns.Driver.Find("Karl Grau"), nil) assert(not d:Texts():find("in chat"))
	d.ns.Set("chatRead", true)
	local P = d.ns.Chat.Parse
	for _, t in ipairs({ "WTB summon to gadgetzan", "anyone summon gadget pls?", "suche port nach Gadgetzan", "besoin invocation vers Gadgetzan svp", "LF summ tanaris", "가젯잔 소환?" }) do eq(P(t), "summon", t) end
	for _, t in ipairs({ "WTS summon to gadgetzan 4g", "LFM ZF need tank, summon gadgetzan", "summons available gadgetzan", "gadgetzan is nice", "wtb summon to orgrimmar", "need summon from gadgetzan to winterspring",
		"wtb summon", "summons gadgetzan everlook booty bay pst?", "hey, does anyone know where gadgetzan is?" }) do eq(P(t), nil, t) end
	eq(P("summon gadgetzan"), nil) eq(P("summon gadgetzan", true), "summon")
	local S = Mock.SECRET d:Fire("CHAT_MSG_WHISPER", S, S)
	d:Fire("CHAT_MSG_CHANNEL", "WTB summon to gadgetzan", "Karl-Grau") Mock.Run(w, .5)
	d:Fire("CHAT_MSG_CHANNEL", "WTB summon to gadgetzan!!", "Karl-Grau")
	eq(#d.ns.Driver.queue, 0) assert(d:Texts():find("Karl Grau asks in chat: Gadgetzan"))
	local before = #w.sent
	d:Click("Take ride") eq(#d.ns.Driver.queue, 1) eq(d.ns.Driver.queue[1].price, 4 * G)
	-- Ohne Addon bis zum Ende: flüstern und einladen, beschwören, handeln, verabschieden
	d:Meter() eq(w.whispers[1], "Karl-Grau Hi Karl Grau, your Succuber is at Gadgetzan. Fare: 4g.")
	r.env.AcceptGroup() Mock.Run(w, 1) eq(d.ns.Driver.Next().act, "summon")
	d:Meter() Mock.Run(w, 1) r.env.C_SummonInfo.ConfirmSummon() Mock.Run(w, 9)
	eq(d.ns.Driver.queue[1].stage, "arrived")
	d:Meter() r:Pay(4 * G) r:AcceptTrade() Mock.Run(w, .5) d:Meter() Mock.Run(w, 1)
	eq(d.ns.Driver.queue[1].stage, "paid") d:Meter() Mock.Run(w, 1) eq(#d.ns.Driver.queue, 0)
	for i = before + 1, #w.sent do assert(w.sent[i].from ~= d.name or not w.sent[i].text:find("^[ANSP]~"), w.sent[i].text) end
	-- Magier und Schurke
	local m = lock(w, { name = "Pip Funke", class = "MAGE", zone = 1454 }) m.ns.Driver.Open() Mock.Run(w, 1)
	for t, want in pairs({ ["wtb port uc"] = "undercity", ["port from org to tb pls"] = "thunderbluff", ["org -> uc port?"] = "undercity", ["LF portal UC"] = "undercity" }) do
		local svc, place = m.ns.Chat.Parse(t) eq(svc, "portal", t) eq(place.id, want, t)
	end
	for _, t in ipairs({ "who opens the dark portal to org?", "can you check if this works", "wtb port gadgetzan", "ports uc tb org pls tip", "need essence of water", "wtb port sw" }) do eq(m.ns.Chat.Parse(t), nil, t) end
	eq(m.ns.Chat.Parse("any mage food and water?"), "food")
	eq(m.ns.Driver.TakeChat("Karl Grau", "food"), "ok") eq(m.ns.Driver.Next().act, "whisper") m:Meter() eq(m.ns.Driver.Next().act, "trade")
	local s = lock(w, { name = "Tom Dietrich", class = "ROGUE", zone = 1454 }) s.ns.Driver.Open()
	eq(s.ns.Chat.Parse("LF lockpicking"), "lock")
end)
test("Tagesübersicht: Heute zählt ab Mitternacht, Kopfzeile je Tag", function(w)
	local r = rider(w)
	local H, now = r.ns.History, r.env.time()
	local day = H.Midnight(now)
	r.ns.db.history = {}
	for _, e in ipairs({ { day - 90000, "driver", 9, "done" }, { day - 60, "driver", 7, "done" }, { day + 1, "driver", 4, "done" }, { day + 2, "driver", 4, "unpaid" }, { day + 3, "rider", 2, "done" } }) do
		table.insert(r.ns.db.history, 1, { at = e[1], role = e[2], svc = "summon", name = "Wer Da", place = "", price = e[3] * G, result = e[4] })
	end
	local gold, n = H.Today("driver") eq(gold, 4 * G) eq(n, 1)
	local list = H.Days() eq(#list, 8) eq(list[1].earned, 4 * G) eq(list[1].spent, 2 * G) eq(list[1].taken, 1)
	r.ns.Window.Show("history") local t = r:Texts() assert(t:find("Today") and t:find("Yesterday") and t:find("Driven: 1, booked: 1"))
end)
test("Schnittstelle für andere Addons", function(w)
	local r = rider(w)
	r.ns.Directory.Hear({ net = "open", svc = "summon", name = "Zilla Hex", place = r.ns.Places.Exact("Gadgetzan"), price = 2 * G, state = "open", queue = 0 })
	rider(w, { name = "Zilla Hex" })
	local S = r.env.Succuber
	eq(S.GetOffers("summon", "Gadgetzan")[1].name, "Zilla Hex") eq(S.Book("Nirgendwo"), false) eq(S.Book("Gadgetzan"), true) eq(S.GetRide().stage, "asking")
end)
print(count .. " Tests, " .. fails .. " Fehler")
os.exit(fails == 0 and 0 or 1)
