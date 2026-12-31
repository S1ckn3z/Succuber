-- Schreibt Fenster aus der nachgestellten Welt als Liste (Tabulator getrennt). tools/draw.py macht daraus Bilder.
-- Aufruf: lua5.1 tests/draw.lua <ordner> [sprache]
local Mock = assert(loadfile("tests/mock.lua"))()
local dir, LOC = arg[1], arg[2] or "enUS"
local WIDTHS = assert(loadfile(dir .. "/widths.lua"))()
local FX = { TOPLEFT = { 0, 0 }, TOP = { .5, 0 }, TOPRIGHT = { 1, 0 }, LEFT = { 0, .5 }, CENTER = { .5, .5 }, RIGHT = { 1, .5 },
	BOTTOMLEFT = { 0, 1 }, BOTTOM = { .5, 1 }, BOTTOMRIGHT = { 1, 1 } }
local STRATA = { MEDIUM = 1, HIGH = 2, DIALOG = 3, FULLSCREEN_DIALOG = 4 }
local G = 10000

function Mock.class:GetStringWidth()
	local t, n = (self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "\1"), 0
	local set = WIDTHS[(self.font or ""):find("Extra") and 2 or 1]
	for ch in t:gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + (ch == "\1" and 1 or set[ch] or .95) end
	return n * (self.size or 12)
end
local function rect(r)
	if not r.parent then return 0, 0, 1920, 1080 end
	local xs, ys, w, h = {}, {}, r.w, r.h
	if r.kind == "text" then w, h = w or r:GetStringWidth(), h or r.size * 1.2 end
	for p, a in pairs(r.points) do
		local x, y, pw, ph = rect(a[1])
		local f, t = FX[p], FX[a[2]]
		xs[f[1]], ys[f[2]] = x + pw * t[1] + a[3], y + ph * t[2] - a[4]
	end
	if xs[0] and xs[1] then w = xs[1] - xs[0] elseif xs[0] and xs[.5] and not r.w then w = (xs[.5] - xs[0]) * 2 end
	if ys[0] and ys[1] then h = ys[1] - ys[0] end
	w, h = w or 0, h or 0
	local x = xs[0] or xs[1] and xs[1] - w or (xs[.5] or 960) - w / 2
	local y = ys[0] or ys[1] and ys[1] - h or (ys[.5] or 540) - h / 2
	return x, y, w, h
end
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4 }
local function dump(c, file, roots)
	local list = {}
	for _, r in ipairs(c.regions) do
		if r.kind ~= "frame" and r.kind ~= "font" and r.layer ~= "HIGHLIGHT" and Mock.visible(r) then
			local p, inside, alpha, strata = r.parent, false, r.alpha or 1, nil
			while p do
				for _, root in ipairs(roots) do inside = inside or p == root end
				alpha, strata, p = alpha * (p.alpha or 1), strata or p.strata, p.parent
			end
			if inside then list[#list + 1] = { r = r, a = alpha, key = (STRATA[strata] or 1) * 1e9 + r.parent.level * 1e6 + LAYER[r.layer] * 1e4 } end
		end
	end
	for _, r in ipairs(c.regions) do
		if r.type == "EditBox" and Mock.visible(r) and (r.text or "") ~= "" then
			for _, root in ipairs(roots) do if r.parent.parent.parent == root then list[#list + 1] = { r = r, a = 1, key = 2.9e9, edit = true } end end
		end
	end
	table.sort(list, function(a, b) if a.key ~= b.key then return a.key < b.key end return a.r.order < b.r.order end)
	local out = assert(io.open(file, "w"))
	for _, root in ipairs(roots) do local x, y, w, h = rect(root) local up = root == c.ns.Window.Frame() and 40 or 0 out:write(table.concat({ "root", x, y - up, w, h + up }, "\t"), "\n") end
	for _, e in ipairs(list) do
		local r = e.r
		local x, y, w, h = rect(r)
		if e.edit then x, w = x + 14, w - 28 end
		if r.kind == "text" or e.edit then
			local tc = r.textColor
			out:write(table.concat({ "text", x, y, w, h, e.a, r.size, (r.font or ""):find("Extra") and 1 or 0, e.edit and "LEFT" or r.justify or "CENTER",
				r.wrap and 1 or 0, r.top and 1 or 0, tc[1], tc[2], tc[3], (r.w or r.points.LEFT and r.points.RIGHT or r.points.TOPLEFT and r.points.RIGHT) and 1 or 0, ((r.text or ""):gsub("\n", "\\n")) }, "\t"), "\n")
		elseif r.color then
			out:write(table.concat({ "fill", x, y, w, h, e.a * r.color[4], r.color[1], r.color[2], r.color[3] }, "\t"), "\n")
		elseif r.file then
			local t = r.tint or { 1, 1, 1 }
			out:write(table.concat({ "img", x, y, w, h, e.a, r.file:match("([^\\]+)$"), r.tile and 1 or 0, t[1], t[2], t[3], unpack(r.coord or { 0, 1, 0, 1 }) }, "\t"), "\n")
		end
	end
	out:close()
end

local function new(w, o)
	o.locale, o.db = LOC, o.db or { settings = {} }
	return Mock.New(w, o)
end
local DRIVERS = { { "Morvena Dusk", 3, "open", 0 }, { "Bramblewick Fen", 3.5, "open", 0 }, { "Seraphel Ashdown", 4, "open", 0 }, { "Orin Coalhand", 4, "busy", 2 },
	{ "Tazzik Fuse", 5, "busy", 1 }, { "Ilvane Thorne", 5, "paused", 0 }, { "Grumma Stonehoof", 6, "open", 0 }, { "Nyx Lowlight", 8, "busy", 4 } }
local function hear(c, svc, list, place, detail)
	for _, d in ipairs(list) do
		if not Mock.Find(c.w, d[1]) then Mock.New(c.w, { name = d[1], class = "WARRIOR" }) end
		local p = c.ns.Places.Exact(d[5] or place)
		c.ns.Directory.Hear({ net = "own", svc = svc, name = d[1], place = p, placeText = p.en, map = p.map, x = p.x, y = p.y, price = d[2] * G, state = d[3], queue = d[4], detail = detail })
	end
	c.ns.Rank.salt = 7
end
local function finish(c, file, extra)
	c.ns.Window.Refresh()
	for _ = 1, 30 do c:Step(.1) end
	assert(#c.errors == 0, c.errors[1])
	local roots = { c.ns.Window.Frame() }
	for _, r in ipairs(extra or {}) do roots[#roots + 1] = c.env[r] end
	dump(c, dir .. "/" .. LOC .. "-" .. file .. ".txt", roots)
end
local ME = "Karl Grau"

do -- Buchen
	local c = new(Mock.World(), { name = ME, class = "WARRIOR", money = 60 * G })
	c.ns.Window.Show("ride") c:Step(3)
	hear(c, "summon", DRIVERS, "Gadgetzan")
	c.ns.db.fav["bramblewick fen"] = "Bramblewick Fen"
	c.ns.Book.Pick("ride", c.ns.Places.Exact("Gadgetzan"))
	finish(c, "1-book")
	hear(c, "summon", { { "Zilla Hex", 1.3, "open", 0, "Booty Bay" }, { "Rook Ember", 12.45, "open", 0, "Blackrock Mountain" } })
	for _, r in ipairs(c.regions) do if r.type == "EditBox" and Mock.visible(r) then r:SetText("") r:SetFocus() end end
	finish(c, "19-where")
end
local function drive(rides, stop)
	local w = Mock.World()
	local d = new(w, { name = "Morvena Dusk", class = "WARLOCK", zone = 1446, x = .51, y = .29, shards = 14 })
	d.ns.SetFor("price", "summon", 4 * G)
	local r = new(w, { name = ME, class = "WARRIOR", money = 60 * G })
	for _, n in ipairs({ "Thistle Marrow", "Odo Brightwick" }) do
		local h = Mock.New(w, { name = n, class = "PRIEST", zone = 1446 })
		d.group = d.group or { d } table.insert(d.group, h) h.group = d.group
	end
	d.ns.Driver.Open()
	r.ns.Window.Show("ride")
	Mock.Run(w, 12)
	local o = r.ns.Directory.List("summon")[1]
	assert(r.ns.Rider.Book(r.ns.Places.Exact("Gadgetzan"), o.key, { svc = "summon" }))
	Mock.Run(w, 3)
	d:Meter() Mock.Run(w, 2) d:Meter() Mock.Run(w, 2)
	return d, r, w, rides, stop
end
do -- laufende Fahrt und Fahrer
	local d, r, w = drive()
	finish(r, "2-ride")
	for i, n in ipairs({ "Bramblewick Fen", "Tazzik Fuse", "Nyx Lowlight" }) do
		Mock.New(w, { name = n, class = "ROGUE" })
		d.ns.Driver.Request(n, "own", "abcde" .. i, { svc = "summon", price = 4 * G, count = 1, dest = "Gadgetzan" })
	end
	d.ns.Driver.earned, d.ns.Driver.rides = 36 * G, 9
	for _ = 1, 9 do d.ns.History.Add({ role = "driver", svc = "summon", name = "Odo Brightwick", place = "Gadgetzan", price = 4 * G, result = "done" }) end
	d.ns.db.settings.share = 25
	d.ns.Driver.owed = { ["Thistle Marrow"] = 9 * G, ["Odo Brightwick"] = 9 * G }
	r.ns.Rider.AcceptSummon() Mock.Run(w, 6)
	d.ns.Window.Show("drive")
	finish(d, "3-drive") dump(d, dir .. "/" .. LOC .. "-17-meter.txt", { d.env.SuccuberMeter })
	finish(r, "7-arrived")
	r.target = d r.env.InitiateTrade("target") finish(r, "15-trade") r:CancelTrade()
	r.ns.Rider.Finish() finish(r, "8-done")
	d.ns.Driver.Close() for _ = 1, 3 do d:Step(.3) end finish(d, "9-closed")
end
do -- Dienste
	local c = new(Mock.World(), { name = ME, class = "WARRIOR", money = 60 * G })
	c.ns.Window.Show("services") c:Step(3)
	hear(c, "portal", { { "Lirael Frostwick", 1, "open", 0, "Orgrimmar" }, { "Pip Sparkwell", 1.5, "open", 0, "Orgrimmar" }, { "Vaelin Mistral", 2, "busy", 1, "Undercity" } }, "Orgrimmar", "")
	hear(c, "food", { { "Lirael Frostwick", .5, "open", 0 }, { "Pip Sparkwell", 1, "open", 0 }, { "Vaelin Mistral", 1, "busy", 1, "Undercity" } }, "Orgrimmar", "")
	c.ns.Book.Pick("services", c.ns.Places.Exact("Undercity")) finish(c, "4-services")
	c:Click(c.ns.L.SVC_FOOD) finish(c, "10-food")
	c:Click(c.ns.L.SVC_LOCK) finish(c, "11-lock")
end
do -- Einstellungen, leere Zustände, Verlauf
	local c = new(Mock.World(), { name = ME, class = "WARLOCK" })
	c.ns.Window.Show("settings") finish(c, "5-settings") c:Click(c.ns.L.SEG_DRIVER) c.ns.Set("greet", true) finish(c, "20-driver") c:Click(c.ns.L.SEG_APP) finish(c, "16-app")
	c.ns.Window.Show("history") finish(c, "12-history-empty")
	for i, e in ipairs({ { "rider", "summon", "Morvena Dusk", "Gadgetzan", 4, "done" }, { "driver", "summon", "Tazzik Fuse", "Light's Hope Chapel", 5, "done" },
		{ "driver", "summon", "Nyx Lowlight", "Blackrock Mountain", 0, "unpaid" }, { "rider", "portal", "Pip Sparkwell", "Undercity", 0, "cancelled" }, { "rider", "food", "Lirael Frostwick", "", 2, "done" } }) do
		c.ns.History.Add({ role = e[1], svc = e[2], name = e[3], place = e[4], price = e[5] * G, result = e[6] }) c.now = c.now + i * 700
	end
	finish(c, "6-history")
	c.ns.Window.Show("ride") finish(c, "13-ride-empty")
	c.ns.Rider.ride = { svc = "summon", stage = "failed", reason = "price", driver = "Seraphel Ashdown", price = 0, paid = 0, started = c.now, want = c.ns.Places.Exact("Gadgetzan") }
	c.ns.Toast(c.ns.T("TOAST_UNPAID", "Seraphel Ashdown"), c.ns.L.BTN_BLOCK, function() end)
	finish(c, "14-failed")
	c.ns.Rider.ride.stage, c.ns.Rider.ride.counter, c.ns.Rider.ride.at = "counter", 12.5 * G, c.now finish(c, "21-counter")
	c.ns.Rider.ride.stage = "failed" c.ns.Window.Refresh() dump(c, dir .. "/" .. LOC .. "-18-toast.txt", { c.env.SuccuberToast })
end
