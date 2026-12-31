-- Wer gerade etwas anbietet. Jeder Eintrag gilt nur, solange der Anbieter sich meldet.
local _, ns = ...
local Directory = { offers = {}, closed = {} }
ns.Directory = Directory

local function slot(svc, key) return svc .. ":" .. key end
function Directory.Get(svc, name) return Directory.offers[slot(svc, ns.Key(name))] end

-- o: svc, name, place, map, x, y, price, state, queue, net, told (aus zweiter Hand), note, detail
function Directory.Hear(o)
	local key, now = ns.Key(o.name), GetTime()
	if not key or key == ns.Key(ns.Me()) or ns.Block.Is(key) then return end
	local id = slot(o.svc, key)
	-- Wer sich abgemeldet hat, kommt durch Hörensagen nicht zurück.
	if o.told and (Directory.closed[key] or 0) > now then return end
	if not o.told then Directory.closed[key] = nil end
	local old = Directory.offers[id]
	if old then
		if o.told and not old.told then return end
		if o.net == "open" and old.net == "own" and now < old.till then return end
	end
	o.key, o.at = key, now
	o.till = now + (o.ttl or 150)
	Directory.offers[id] = o
	ns.Fire("OFFERS")
end
function Directory.Drop(name, svc)
	local key = ns.Key(name)
	if not key then return end
	Directory.closed[key] = GetTime() + 180
	for _, s in ipairs(ns.SERVICES) do
		if not svc or s == svc then Directory.offers[slot(s, key)] = nil end
	end
	ns.Fire("OFFERS")
end
function Directory.IsDriver(name)
	local key, now = ns.Key(name), GetTime()
	for _, s in ipairs(ns.SERVICES) do
		local o = Directory.offers[slot(s, key)]
		if o and o.till > now then return true end
	end
	return false
end

-- Liste und Zahlen kommen aus demselben Lauf, damit Überschrift und Zeilen immer zusammenpassen.
function Directory.List(svc, want, maxFare)
	local out, count, now = {}, { open = 0, total = 0, hidden = 0 }, GetTime()
	for id, o in pairs(Directory.offers) do
		if o.till <= now then
			Directory.offers[id] = nil
		elseif o.svc == svc then
			local fit
			if svc == "portal" and want then
				fit = (not o.detail or o.detail == "" or (" " .. o.detail .. " "):find(" " .. want.id .. " ", 1, true)) and 0 or nil
			elseif svc == "summon" then
				fit = ns.Places.Fit(o.place, want)
			else
				fit = 0
			end
			if fit and svc ~= "summon" then
				o.walk = ns.Places.Walk(o)
				fit = (o.walk or 0) <= 300 and 0 or 1
			end
			if fit then
				if maxFare and o.price > maxFare then
					count.hidden = count.hidden + 1
				else
					o.fit = fit
					out[#out + 1] = o
					count.total = count.total + 1
					if o.state == "open" then count.open = count.open + 1 end
				end
			end
		end
	end
	local fav = function(key) return ns.db.fav[key] end
	table.sort(out, function(a, b) return ns.Rank.Before(a, b, fav) end)
	return out, count
end
-- Freie Beschwörer genau an diesem Ort (bei Gebieten: im ganzen Gebiet) und der günstigste Preis
function Directory.Free(place, maxFare)
	local n, low, now = 0, nil, GetTime()
	for _, o in pairs(Directory.offers) do
		if o.svc == "summon" and o.state == "open" and o.till > now and not (maxFare and o.price > maxFare) and ns.Places.Fit(o.place, place) == 0 then
			n = n + 1
			low = math.min(low or o.price, o.price)
		end
	end
	return n, low
end
function Directory.OpenCount()
	local n, now = 0, GetTime()
	for _, o in pairs(Directory.offers) do
		if o.svc == "summon" and o.till > now then n = n + 1 end
	end
	return n
end
ns.Listen("OFFLINE", function(name) Directory.Drop(name) end)
