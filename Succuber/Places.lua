-- Places: search that ignores accents, names in the game's language, location by map ID instead of zone text.
local _, ns = ...
local Places = {}
ns.Places = Places

local FOLD = { ["á"] = "a", ["à"] = "a", ["â"] = "a", ["ä"] = "a", ["ã"] = "a", ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
	["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i", ["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["ö"] = "o", ["ú"] = "u", ["ù"] = "u",
	["û"] = "u", ["ü"] = "u", ["ñ"] = "n", ["ç"] = "c", ["œ"] = "oe", ["ß"] = "ss", ["Á"] = "a", ["À"] = "a", ["Â"] = "a", ["Ä"] = "a",
	["É"] = "e", ["È"] = "e", ["Ê"] = "e", ["Ë"] = "e", ["Í"] = "i", ["Î"] = "i", ["Ï"] = "i", ["Ó"] = "o", ["Ô"] = "o", ["Ö"] = "o",
	["Ú"] = "u", ["Û"] = "u", ["Ü"] = "u", ["Ñ"] = "n", ["Ç"] = "c", ["Œ"] = "oe", ["’"] = "" }
function Places.Fold(s) return (s:gsub("[\194-\223][\128-\191]", FOLD)) end
local function norm(s)
	s = Places.Fold(s or ""):gsub("’", ""):lower():gsub("^the ", "")
	return (s:gsub("[%s%p%c]", ""))
end
Places.Norm = norm

local ALIAS = {
	orgrimmar = "og org", undercity = "uc", thunderbluff = "tb", stormwind = "sw stormwindcity", ironforge = "if", darnassus = "darn",
	gadgetzan = "gadget", bootybay = "bb booty", crossroads = "xr xroads", feathermoon = "feathermoonstronghold",
	grommashhold = "", tarrenmill = "tm", lightshopechapel = "lhc lightshope", cenarionhold = "ch", menethilharbor = "menethil",
	blackrockdepths = "brd", blackrockspire = "brs ubrs lbrs", moltencore = "mc", blackwinglair = "bwl", zulfarrak = "zf",
	zulgurub = "zg", scarletmonastery = "sm", scholomance = "scholo", stratholme = "strat strath", maraudon = "mara", diremaul = "dm",
	razorfenkraul = "rfk", razorfendowns = "rfd", wailingcaverns = "wc", shadowfangkeep = "sfk", blackfathomdeeps = "bfd",
	gnomeregan = "gnomer", sunkentemple = "st", uldaman = "ulda", onyxiaslair = "ony", ragefirechasm = "rfc", deadmines = "vc dm",
	ruinsofahnqiraj = "aq aq20 ahnqiraj", ahnqirajtemple = "aq40 templeofahnqiraj", stranglethornvale = "stv", easternplaguelands = "epl",
	westernplaguelands = "wpl", ungorocrater = "ungoro", swampofsorrows = "sos", mounthyjal = "hyjal", winterspring = "ws",
}

-- One mountain, many entrances: drivers usually just call it "Blackrock Mountain".
table.insert(ns.PlaceData, { id = "blackrockmountain", kind = "dungeon", en = "Blackrock Mountain", map = 1428, x = 0.29, y = 0.25,
	n = { deDE = "Schwarzfels", esES = "Montaña Roca Negra", frFR = "Mont Blackrock", koKR = "검은바위 산" } })
ALIAS.blackrockmountain = "brm blackrock"

local byId, exact = {}, {}
for _, p in ipairs(ns.PlaceData) do
	byId[p.id] = p
	p.label = p.n and p.n[ns.locale] or p.en
	p.keys = { norm(p.en), norm(p.label) }
	for word in (ALIAS[p.id] or ""):gmatch("%S+") do p.keys[#p.keys + 1] = word end
	for _, name in pairs(p.n or {}) do p.keys[#p.keys + 1] = norm(name) end
	for _, k in ipairs(p.keys) do exact[k] = exact[k] or p end
end
function Places.Get(id) return byId[id] end
function Places.Label(id) return byId[id] and byId[id].label or id end
function Places.Exact(text)
	local k = norm(text)
	return k ~= "" and exact[k] or nil
end

-- Matches: exact name, then start of a word, then anywhere in the name. Places of the other faction are left out.
local KIND = { city = 1, town = 2, dungeon = 3, zone = 4 }
function Places.Search(text, limit)
	local q, out = norm(text), {}
	for _, p in ipairs(ns.PlaceData) do
		if not p.side or p.side == ns.faction then
			local best = q == "" and 3 or nil
			for _, k in ipairs(p.keys) do
				local at = q ~= "" and k:find(q, 1, true)
				local s = k == q and 0 or at == 1 and 1 or at and #q > 2 and 2 or nil
				if s and (not best or s < best) then best = s end
			end
			if best then out[#out + 1] = { p = p, s = best * 10 + KIND[p.kind] } end
		end
	end
	table.sort(out, function(a, b) if a.s ~= b.s then return a.s < b.s end return a.p.label < b.p.label end)
	for i = 1, #out do out[i] = i <= (limit or 8) and out[i].p or nil end
	return out
end

local function near(map, x, y)
	local best, dist
	for _, p in ipairs(ns.PlaceData) do
		if p.map == map and p.kind ~= "zone" then
			if p.kind == "city" then return p end
			local d = ((p.x - x) * 1.5) ^ 2 + (p.y - y) ^ 2
			if d < 0.07 ^ 2 and (not dist or d < dist) then best, dist = p, d end
		end
	end
	return best
end
local function zoneOf(map)
	for _, p in ipairs(ns.PlaceData) do
		if p.map == map and (p.kind == "zone" or p.kind == "city") then return p end
	end
end

-- Where am I? Returns place, map and position.
function Places.Here()
	local map = ns.Call(C_Map.GetBestMapForUnit, "player")
	if not map then return nil end
	local pos = ns.Call(C_Map.GetPlayerMapPosition, map, "player")
	local x, y
	if type(pos) == "table" and pos.GetXY then x, y = ns.Call(pos.GetXY, pos) end
	return x and near(map, x, y) or zoneOf(map), map, x, y
end

-- Walking time in seconds (straight line, 7 yards per second). math.huge: another continent, nil: unknown
local function world(map, x, y)
	if not (map and map > 0 and x and y and CreateVector2D) then return end
	local land, pos = ns.Call(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
	if not land or type(pos) ~= "table" or not pos.GetXY then return end
	local a, b = ns.Call(pos.GetXY, pos)
	if a and b then return { land, a, b } end
end
local me, meAt
function Places.Walk(o)
	if o.spot == nil then o.spot = world(o.map, o.x, o.y) or false end
	if not o.spot then return nil end
	if meAt ~= GetTime() then
		local _, map, x, y = Places.Here()
		me, meAt = world(map, x, y), GetTime()
	end
	if not me then return nil end
	if me[1] ~= o.spot[1] then return math.huge end
	return math.sqrt((me[2] - o.spot[2]) ^ 2 + (me[3] - o.spot[3]) ^ 2) / 7
end
-- "2 min walk", or nil if it is too far or unknown
function Places.WalkText(seconds)
	if not seconds or seconds > 1200 then return nil end
	return seconds < 20 and ns.L.WALK_HERE or ns.T("WALK", math.max(1, math.floor(seconds / 60 + .5)))
end

-- Place of another driver: the name first, otherwise the map.
function Places.Match(text, map, x, y)
	return Places.Exact(text) or map and map > 0 and (x and near(map, x, y) or zoneOf(map)) or nil
end

-- Does a driver fit the destination? 0 = exactly there, 1 = same zone, nil = no
function Places.Fit(offerPlace, want)
	if not want then return 0 end
	if not offerPlace then return nil end
	if offerPlace.id == want.id then return 0 end
	if offerPlace.map == want.map then return want.kind == "zone" and 0 or 1 end
	return nil
end
