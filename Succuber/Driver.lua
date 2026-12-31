-- Fahrer: offen oder zu, Warteschlange, nächster Schritt.
local _, ns = ...
local Driver = { queue = {}, earned = 0, rides = 0, owed = {} }
ns.Driver = Driver

function Driver.Services()
	local out = {}
	for _, s in ipairs(ns.SERVICES) do
		if ns.CLASS[s] == ns.class then out[#out + 1] = s end
	end
	return out
end
-- Klasse allein genügt nicht: Den Zauber muss man auch gelernt haben, in irgendeinem Rang.
local SPELLS = { summon = { ns.RITUAL }, lock = { 1804 }, portal = {},
	food = { 5504, 587, 5505, 597, 5506, 990, 6127, 6129, 10138, 10144, 10139, 10145, 10140, 28612 } }
for _, id in pairs(ns.PORTALS) do table.insert(SPELLS.portal, id) end
function Driver.Can(svc)
	if ns.CLASS[svc] ~= ns.class then return false end
	for _, id in ipairs(SPELLS[svc]) do if ns.Knows(id) then return true end end
	return false
end
-- nil: es kann losgehen (oder die Klasse fährt gar nicht), sonst der Name des Zaubers, der noch fehlt
function Driver.Missing()
	local list = Driver.Services()
	for _, svc in ipairs(list) do if Driver.Can(svc) then return nil end end
	local svc = ns.CLASS.food == ns.class and "food" or list[1]
	return svc and (ns.SpellName(SPELLS[svc][1]) or ns.L["SVC_" .. svc:upper()])
end
function Driver.Serves(svc) return Driver.Can(svc) and ns.GetFor("serve", svc) end
function Driver.Any()
	for _, svc in ipairs(Driver.Services()) do if Driver.Serves(svc) then return true end end
	return false
end
-- Den letzten Dienst ausschalten heißt Feierabend; wer schon wartet, wird noch gefahren.
ns.Listen("SETTING", function(key)
	if key ~= "serve" or not Driver.open or Driver.last or Driver.Any() then return end
	Driver.LastRide()
end)
ns.On("SPELLS_CHANGED", function() if ns.ready then ns.Fire("DRIVE") end end)
local function changed(beacon)
	ns.Fire("DRIVE")
	if beacon then ns.Fire("BEACON") end
end

-- Seelensplitter: unter der Reserve macht das Taxi Pause und öffnet wieder, sobald genug da sind.
function Driver.Shards()
	return ns.Call(C_Item and C_Item.GetItemCount, ns.SHARD) or 0
end
function Driver.State()
	if not Driver.open then return "closed" end
	if Driver.paused or Driver.noShards or Driver.inside then return "paused" end
	return #Driver.queue > 0 and "busy" or "open"
end
function Driver.ShardText() return Driver.Shards() == 0 and ns.L.NO_SHARDS or ns.L.TOAST_SHARDS end
function Driver.CheckShards()
	local low = Driver.open and Driver.Serves("summon") and Driver.Shards() <= ns.Get("reserve") or false
	if low == (Driver.noShards or false) then return end
	Driver.noShards = low
	if low then ns.Toast(Driver.ShardText()) end
	changed(true)
end
-- In Dungeons, Schlachtzügen und Schlachtfeldern macht das Taxi von selbst Pause.
function Driver.CheckInside()
	local inside = Driver.open and ns.Get("pauseInside") and ns.Call(IsInInstance) or false
	if inside == (Driver.inside or false) then return end
	Driver.inside = inside
	if inside then ns.Toast(ns.L.TOAST_INSIDE) end
	changed(true)
end
-- Standort neu lesen. Gibt true zurück, wenn sich Ort oder Karte geändert haben.
function Driver.Locate()
	local place, map, x, y = ns.Places.Here()
	if not map then return false end
	local moved = map ~= Driver.map or place ~= Driver.place
	Driver.place, Driver.map, Driver.x, Driver.y = place, map, x, y
	return moved
end
function Driver.Open()
	if #Driver.Services() == 0 or Driver.Missing() then return false end
	-- Alles ausgeschaltet: Wer öffnet, will fahren. Also wieder anbieten, was man kann.
	if not Driver.Any() then
		for _, svc in ipairs(Driver.Services()) do if Driver.Can(svc) then ns.SetFor("serve", svc, true) end end
	end
	Driver.open, Driver.last, Driver.paused, Driver.noShards, Driver.inside = true, false, false, false, false
	Driver.place, Driver.map, Driver.x, Driver.y = ns.Places.Here()
	Driver.earned, Driver.rides, Driver.owed = 0, 0, {}
	Driver.CheckShards()
	Driver.CheckInside()
	changed(true)
	return true
end
function Driver.Close()
	if not Driver.open then return end
	for i = #Driver.queue, 1, -1 do Driver.Remove(Driver.queue[i], "closed") end
	Driver.open, Driver.last = false, false
	ns.Fire("CLOSING")
	changed()
end
function Driver.TogglePause() Driver.paused = not Driver.paused changed(true) end
-- Letzte Fahrt: nichts Neues annehmen, die Schlange abarbeiten, dann schließen.
function Driver.LastRide()
	Driver.last = not Driver.last
	if Driver.last and #Driver.queue == 0 then return Driver.Close() end
	changed(true)
end

function Driver.Find(name)
	local key = ns.Key(name)
	for i, r in ipairs(Driver.queue) do
		if r.key == key then return r, i end
	end
end
-- Wer aus dem Chat kommt, hat kein Addon und bekommt keine Addon-Nachrichten.
function Driver.Say(r, kind, ...) if r.net then ns.Outbox.Whisper(r.net, r.name, kind, r.id, ...) end end
function Driver.Positions()
	for i, r in ipairs(Driver.queue) do
		if r.position ~= i and r.net == "own" then Driver.Say(r, "P", i) end
		r.position = i
	end
end
function Driver.Remove(r, reason)
	local _, i = Driver.Find(r.name)
	if not i then return end
	table.remove(Driver.queue, i)
	if reason and r.stage ~= "paid" then Driver.Say(r, "S", "failed") end
	Driver.Positions()
	if Driver.last and #Driver.queue == 0 then return Driver.Close() end
	changed(true)
end

-- Eine Anfrage. Gibt "ok" und die Fahrt zurück, sonst den Ablehnungsgrund (bei "price" dazu den verlangten Preis).
function Driver.Request(name, net, id, o)
	local old = Driver.Find(name)
	if not Driver.open then return "closed" end
	if ns.Block.Is(name) then return "blocked" end
	if not Driver.Serves(o.svc) or Driver.last then return "closed" end
	if Driver.State() == "paused" then return "busy" end
	if old then
		old.id, old.net, old.chat = id, net, o.chat
		return "ok", old
	end
	if #Driver.queue >= ns.Get("maxQueue") then return "full" end
	local friend = ns.IsFriend(name)
	local due = ns.GetFor("price", o.svc) * o.count
	if friend and ns.Get("friendsFree") then due = 0 elseif o.price < due then return "price", due end
	local r = { name = name, key = ns.Key(name), id = id, net = net, svc = o.svc, detail = o.detail, count = o.count, price = due,
		paid = 0, stage = "waiting", at = GetTime(), dest = o.dest, friend = friend, chat = o.chat }
	local pos = #Driver.queue + 1
	if friend and ns.Get("friendsFirst") then
		pos = 1
		while Driver.queue[pos] and (Driver.queue[pos].stage ~= "waiting" or Driver.queue[pos].friend) do pos = pos + 1 end
	end
	table.insert(Driver.queue, pos, r)
	Driver.Positions()
	if not o.chat then
		ns.Sound()
		ns.Fire("NEW_RIDER", r)
	end
	changed(true)
	return "ok", r
end
function Driver.TakeChat(name, svc, place)
	return Driver.Request(name, nil, nil, { svc = svc, price = math.huge, -- der Preis des Fahrers gilt
		count = 1, dest = place and place.en or "", detail = svc == "portal" and place.id or svc == "food" and "both" or "", chat = true })
end
-- Begrüßung: Sie geht als Makro mit dem Klick auf den Taxameter hinaus, nie von allein.
function Driver.Greeting(r)
	local place = Driver.open and Driver.place or ns.Places.Here()
	local fill = { name = ns.PlainName(r.name), place = place and place.label or "?", price = ns.Money(r.price, true) .. "g" }
	local text = (ns.Get("greetText") or ns.L.GREET_DEFAULT):gsub("{(%a+)}", fill):gsub("[|%c]", " ")
	local line = "/w " .. ns.MacroName(r.name) .. " " .. text
	-- Ein Makro fasst 255 Zeichen. Nicht mitten in einem Buchstaben kürzen.
	while #line > 250 do line = line:gsub("[%z\1-\127\194-\244][\128-\191]*$", "") end
	return line
end
local function greets(r) return not r.greeted and (r.chat or ns.Get("greet")) end
function Driver.OnCancel(name, id)
	local r = Driver.Find(name)
	if not r or r.id ~= id then return end
	r.stage = r.stage == "paid" and "paid" or "cancelled"
	Driver.Remove(r)
	ns.Toast(ns.T("TOAST_CANCELLED", r.name))
end
function Driver.OnLanded(name, id)
	local r = Driver.Find(name)
	if not r or r.id ~= id or r.stage == "paid" then return end
	r.stage = r.price - r.paid <= 0 and "paid" or "arrived"
	r.at = GetTime()
	changed()
end
function Driver.OnConfirmed(name, id)
	local r = Driver.Find(name)
	if r and r.id == id then r.confirmed = true changed() end
end

-- Helfer: alle in der Gruppe, die keine Fahrgäste sind
function Driver.Helpers()
	local out, raid = {}, ns.Call(IsInRaid)
	local n = ns.Call(GetNumGroupMembers) or 0
	for i = 1, raid and n or math.max(0, n - 1) do
		local name = ns.UnitFull((raid and "raid" or "party") .. i)
		if name and ns.Key(name) ~= ns.Key(ns.Me()) and not Driver.Find(name) then out[#out + 1] = name end
	end
	return out
end
function Driver.Paid(r, amount)
	r.paid = r.paid + amount
	Driver.earned = Driver.earned + amount
	if r.paid >= r.price and r.stage ~= "paid" then
		r.stage = "paid"
		Driver.rides = Driver.rides + 1
		local helpers, share = r.svc == "summon" and Driver.Helpers() or {}, ns.Get("share")
		for _, name in ipairs(share > 0 and helpers or {}) do
			Driver.owed[name] = (Driver.owed[name] or 0) + math.floor(r.paid * share / 100)
		end
		ns.History.Add({ role = "driver", svc = r.svc, name = r.name, place = r.dest, price = r.paid, result = "done" })
		Driver.Say(r, "S", "paid")
		ns.Sound(false, "till")
		-- Essen und Schlösser brauchen keine Gruppe: damit ist die Bestellung erledigt.
		if r.svc == "food" or r.svc == "lock" then Driver.Remove(r) end
	end
	changed()
end
ns.Listen("TRADED", function(name, got, gave)
	local r = Driver.Find(name)
	if r and got > 0 then return Driver.Paid(r, got) end
	if gave > 0 and Driver.owed[name] then
		Driver.owed[name] = math.max(0, Driver.owed[name] - gave)
		if Driver.owed[name] == 0 then Driver.owed[name] = nil end
		changed()
	end
end)
-- Der Fahrgast hat einem Helfer statt dem Fahrer gezahlt.
function Driver.OnHelperPaid(name, id, helper, amount)
	local r = Driver.Find(name)
	if not r or r.id ~= id or not ns.UnitOf(helper) then return end
	r.toHelper = { helper, amount }
	ns.Toast(ns.T("TOAST_HELPER_PAID", r.name, ns.Money(amount), helper), ns.L.BTN_CONFIRM, function() Driver.Paid(r, amount) end)
end

ns.On("GROUP_ROSTER_UPDATE", function()
	for i = #Driver.queue, 1, -1 do
		local r = Driver.queue[i]
		local inside = ns.UnitOf(r.name) ~= nil
		if inside and (r.stage == "waiting" or r.stage == "invited") and (r.svc == "summon" or r.svc == "portal") then
			r.stage, r.at = "grouped", GetTime()
		elseif not inside and r.wasIn then
			if r.stage == "arrived" or r.stage == "summoning" and r.confirmed then
				ns.History.Add({ role = "driver", svc = r.svc, name = r.name, place = r.dest, price = 0, result = "unpaid" })
				ns.Toast(ns.T("TOAST_UNPAID", r.name), ns.L.BTN_BLOCK, function() ns.Block.Set(r.name, "unpaid") end)
			end
			Driver.Remove(r, r.stage ~= "paid" and "left" or nil)
		end
		r.wasIn = inside
	end
	changed()
end)
ns.On("BAG_UPDATE_DELAYED", function() if Driver.open then Driver.CheckShards() end end)
ns.On("UNIT_SPELLCAST_CHANNEL_START", function(unit, _, spell)
	if unit ~= "player" or spell ~= ns.RITUAL or not Driver.casting then return end
	local r = Driver.casting
	r.stage, r.at, r.confirmed = "summoning", GetTime(), nil
	Driver.Say(r, "S", "summoning")
	changed()
end)
ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spell)
	if unit ~= "player" then return end
	for _, id in pairs(ns.PORTALS) do
		if spell == id then
			for _, r in ipairs(Driver.queue) do
				if r.svc == "portal" and ns.PORTALS[r.detail] == id and ns.UnitOf(r.name) then
					r.cast = true
					Driver.Say(r, "S", "portal")
				end
			end
			changed()
		end
	end
end)

-- Vor der Beschwörung prüfen, was schiefgehen würde.
local function check(r, unit)
	if ns.Call(UnitIsConnected, unit) == false then return "WARN_OFFLINE" end
	if ns.Call(UnitIsDeadOrGhost, unit) then return "WARN_DEAD" end
	if Driver.Shards() == 0 then return "WARN_NOSHARD" end
	if #Driver.Helpers() + 1 < 3 and #Driver.queue < 3 and (ns.Call(GetNumGroupMembers) or 0) < 4 then return "WARN_HELPERS" end
	if r.price > 0 and ns.Call(IsMounted) then return "WARN_MOUNT" end
end
local function near(unit)
	return ns.Call(CheckInteractDistance, unit, 2) == true
end

-- Der nächste Schritt für den einen Knopf: { act, rider, macro oder click, warn }
function Driver.Next()
	if not Driver.open then return nil end
	local t = ns.Trade.now
	if t and not t.closed then
		local r = Driver.Find(t.name)
		-- Der Klick wird an den Handeln-Knopf des Spiels weitergereicht. Fragt das Spiel noch einmal nach, reicht ein zweiter Klick.
		if r and (t.got or 0) >= r.price - r.paid and r.price - r.paid > 0 and t.mine ~= 1 then
			return { act = "accept", rider = r, click = TradeFrameTradeButton }
		end
		return { act = "wait", rider = r }
	end
	local summon
	for _, r in ipairs(Driver.queue) do
		local unit, who = ns.UnitOf(r.name), ns.MacroName(r.name)
		if r.stage == "paid" and unit and (r.svc ~= "portal" or r.cast) then return { act = "remove", rider = r, macro = "/uninvite " .. who } end
		if r.svc == "summon" and unit then
			if r.stage == "arrived" or r.stage == "summoning" and r.confirmed and near(unit) then
				return { act = "trade", rider = r, macro = "/target [@" .. unit .. "]" }
			end
			local stuck = r.stage == "summoning" and GetTime() - r.at > 45
			if not summon and (r.stage == "grouped" or stuck) then
				local warn = check(r, unit)
				local macro = "/dismount\n/target [@" .. unit .. "]\n/cast " .. (ns.SpellName(ns.RITUAL) or "Ritual of Summoning")
				summon = { act = "summon", rider = r, macro = macro, warn = warn }
				-- Wer offline oder tot ist, hält die anderen nicht auf.
				if warn == "WARN_OFFLINE" or warn == "WARN_DEAD" then Driver.skipped, summon = summon, nil end
			end
		elseif r.svc == "portal" and unit then
			if r.stage == "paid" then
				return { act = "portal", rider = r, macro = "/cast " .. (ns.SpellName(ns.PORTALS[r.detail]) or "") }
			end
			return { act = "trade", rider = r, macro = "/target [@" .. unit .. "]" }
		elseif r.svc == "food" or r.svc == "lock" then
			if greets(r) then return { act = "whisper", rider = r, macro = Driver.Greeting(r) } end
			return { act = "trade", rider = r, macro = "/target " .. ns.PlainName(r.name) }
		end
	end
	if summon then return summon end
	for _, r in ipairs(Driver.queue) do
		if r.stage == "waiting" and (r.svc == "summon" or r.svc == "portal") then return { act = "invite", rider = r, macro = greets(r) and Driver.Greeting(r) or nil } end
	end
	return { act = "wait", rider = Driver.queue[1] }
end
-- Was der Klick außer dem Makro noch tut (nichts davon ist im Kampf erlaubt oder nötig).
function Driver.After(plan)
	local r = plan.rider
	if (plan.act == "invite" or plan.act == "whisper") and plan.macro then r.greeted = true end
	if plan.act == "invite" then
		if (ns.Call(GetNumGroupMembers) or 0) >= 5 and not ns.Call(IsInRaid) then ns.Call(C_PartyInfo.ConvertToRaid) end
		-- Erst merken, dann einladen: Wer sofort annimmt, darf nicht auf "eingeladen" zurückfallen.
		r.stage, r.at = "invited", GetTime()
		Driver.Say(r, "S", "invited")
		ns.Call(C_PartyInfo.InviteUnit, ns.MacroName(r.name))
	elseif plan.act == "summon" then
		Driver.casting = r
	elseif plan.act == "trade" then
		ns.Call(InitiateTrade, "target")
	end
	changed()
end

ns.Every(2, function()
	if not Driver.open then return end
	for _, r in ipairs(Driver.queue) do
		-- Einladung abgelaufen: noch einmal anbieten.
		if r.stage == "invited" and GetTime() - r.at > 60 then r.stage = "waiting" end
		-- Ohne Addon meldet niemand die Ankunft. Dann zählt, dass der Fahrgast neben dem Fahrer steht.
		local unit = r.chat and r.stage == "summoning" and GetTime() - r.at > 5 and ns.UnitOf(r.name)
		if unit and near(unit) then Driver.OnLanded(r.name, r.id) end
	end
	Driver.CheckInside()
	if Driver.Locate() then changed(true) end
	ns.Fire("DRIVE")
end)
