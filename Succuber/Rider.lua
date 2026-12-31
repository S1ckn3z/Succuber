-- Fahrgast: eine Fahrt vom Anfragen bis zum Bezahlen. Es gibt immer höchstens eine.
--
-- asking -> accepted -> invited -> grouped -> summoning -> popup -> arrived -> done
--                                                          jederzeit -> failed (bleibt stehen, bis der Spieler sie schließt)
local _, ns = ...
local Rider = {}
ns.Rider = Rider
local ASK_AGAIN, ASK_NEXT, ASK_ALL = 8, 20, 90

function Rider.Active()
	local r = Rider.ride
	return r and r.stage ~= "done" and r.stage ~= "failed" and r or nil
end
local function stage(s, reason)
	local r = Rider.ride
	if not r or r.stage == s then return end
	r.stage, r.reason, r.at = s, reason, GetTime()
	ns.Fire("RIDE", r)
end
local function say(kind, ...)
	local r = Rider.ride
	ns.Outbox.Whisper(r.net, r.driver, kind, r.id, ...)
end
local function log(result)
	local r = Rider.ride
	ns.History.Add({ role = "rider", svc = r.svc, name = r.driver, place = r.placeText, price = r.paid or 0, result = result })
end
local function fail(reason)
	stage("failed", reason)
	ns.Sound()
end

local function sendRequest()
	local r = Rider.ride
	if r.net == "own" then
		say("R", r.placeText, r.price, 0, 0, ns.VERSION, "", "", "", r.svc, r.detail, r.count)
	else
		say("R", r.placeText, r.price, 0, 0, ns.VERSION)
	end
	r.sent = GetTime()
end
local function askNext(first)
	local r = Rider.ride
	local offers = ns.Directory.List(r.svc, r.want, math.floor(r.limit / r.count))
	local pick
	for _, o in ipairs(offers) do
		if not r.tried[o.key] and o.state ~= "paused" and (not r.only or o.key == r.only) then pick = o break end
	end
	if not pick then return fail(first and "none" or r.reason or "nobody") end
	r.only = nil
	r.tried[pick.key] = true
	r.id, r.driver, r.net = ns.Wire.Id(), pick.name, pick.net
	r.price, r.unit, r.offer = pick.price * r.count, pick.price, pick
	r.meet, r.resent = pick.place, false
	r.at = GetTime()
	sendRequest()
	ns.Fire("RIDE", r)
end

-- want: Ziel (Ort oder nil), first: Schlüssel des gewählten Fahrers, o: { svc, detail, count }
function Rider.Book(want, first, o)
	if Rider.Active() then return false, "active" end
	if ns.Outbox.Restricted() then return false, "trial" end
	local offer = first and ns.Directory.Get(o.svc, first)
	local count = o.count or 1
	local limit = math.max(ns.Get("maxFare"), offer and offer.price * count or 0)
	if (ns.Call(GetMoney) or 0) < (offer and offer.price * count or 0) then return false, "gold" end
	Rider.ride = { svc = o.svc, want = want, only = first, tried = {}, count = count, detail = o.detail or "",
		limit = math.min(limit, ns.Call(GetMoney) or limit), started = GetTime(), stage = "asking", at = GetTime(),
		placeText = want and want.en or offer and offer.place and offer.place.en or "", paid = 0, reminders = 0 }
	askNext(true)
	return Rider.Active() ~= nil, Rider.ride.reason
end
function Rider.Sos(text)
	local want = text and text ~= "" and ns.Places.Search(text, 1)[1] or ns.Places.Get(ns.db.settings.lastPlace or "")
	if not want then return false, "noplace" end
	return Rider.Book(want, nil, { svc = "summon" })
end
function Rider.Cancel()
	local r = Rider.Active()
	if not r then return end
	say("C")
	log("cancelled")
	Rider.ride = nil
	ns.Fire("RIDE")
end
function Rider.Dismiss()
	if Rider.Active() then return end
	Rider.ride = nil
	ns.Fire("RIDE")
end

-- Antworten des Fahrers. Alles zu einer alten Fahrt-Nummer wird ignoriert.
local function mine(name, id)
	local r = Rider.Active()
	return r and r.id == id and ns.Key(name) == ns.Key(r.driver) and r or nil
end
function Rider.OnAnswer(name, f)
	local r = mine(name, f[1])
	if not r or r.stage ~= "asking" then return end
	local price = ns.Wire.Int(f[2], 0, 1e8)
	if price and price > r.price then
		-- Teurer als in der Liste: nicht stillschweigend annehmen.
		say("C", "n")
		r.reason = "price"
		return askNext()
	end
	r.price = price or r.price
	stage("accepted")
	ns.Sound()
end
local REASON = { busy = true, full = true, closed = true, blocked = true, price = true }
-- Der Fahrer nennt einen höheren Preis. Annehmen darf nur der Spieler, und über den Höchstpreis geht es nie.
function Rider.TakeCounter()
	local r = Rider.Active()
	if not r or r.stage ~= "counter" then return end
	r.price, r.resent, r.askFrom = r.counter, false, GetTime()
	stage("asking")
	sendRequest()
end
function Rider.DeclineCounter()
	local r = Rider.Active()
	if not r or r.stage ~= "counter" then return end
	r.reason, r.askFrom = "price", GetTime()
	if not ns.Get("autoNext") then return fail("price") end
	r.stage = "asking"
	askNext()
end
function Rider.OnRefuse(name, f)
	local r = mine(name, f[1])
	if f[3] == "closed" or f[2] == "closed" then ns.Directory.Drop(name) end
	if not r then return end
	r.reason = REASON[f[2]] and f[2] or "busy"
	local due = r.stage == "asking" and r.net == "own" and r.reason == "price" and ns.Wire.Int(f[4], 1, 1e8)
	if due and due > r.price and due <= r.limit then
		r.counter = due
		stage("counter")
		return ns.Sound()
	end
	if r.stage == "asking" and ns.Get("autoNext") then return askNext() end
	fail(r.reason)
end
function Rider.OnStage(name, f)
	local r = mine(name, f[1])
	if not r then return end
	local s = f[2]
	if s == "invited" and r.stage == "accepted" then stage("invited")
	elseif (s == "summoning" or s == "portal") and (r.stage == "grouped" or r.stage == "accepted") then stage("summoning")
	elseif s == "gift" then r.price = 0
	elseif s == "paid" or s == "done" then Rider.Finish()
	elseif s == "failed" then fail("driver") end
end
function Rider.OnPosition(name, f)
	local r = mine(name, f[1])
	if r then
		r.position = ns.Wire.Int(f[2], 0, 99)
		ns.Fire("RIDE", r)
	end
end
function Rider.Finish()
	local r = Rider.Active()
	if not r then return end
	log("done")
	if r.want and r.svc == "summon" then ns.db.settings.lastPlace = r.want.id end
	stage("done")
	ns.Sound(false, "till")
end

-- Gruppe: Nur die Einladung des gebuchten Fahrers wird angenommen, und nur die Gruppe selbst gilt als Beweis.
ns.On("PARTY_INVITE_REQUEST", function(name)
	local r = Rider.Active()
	if not r or ns.Key(name) ~= ns.Key(r.driver) then return end
	stage("invited")
	ns.Sound()
	if not ns.Get("acceptInvite") then return end
	ns.Call(AcceptGroup)
	-- Dem Dialog sagen, dass angenommen wurde. Sonst lehnt er beim Schließen wieder ab.
	if StaticPopup_ForEachShownDialog then
		ns.Call(StaticPopup_ForEachShownDialog, function(d) if d.which == "PARTY_INVITE" then d.inviteAccepted = 1 end end)
		ns.Call(StaticPopup_Hide, "PARTY_INVITE")
	end
end)
ns.On("GROUP_ROSTER_UPDATE", function()
	local r = Rider.Active()
	if not r then return end
	local inGroup = ns.UnitOf(r.driver) ~= nil
	if inGroup and (r.stage == "accepted" or r.stage == "invited") then
		stage("grouped")
	elseif not inGroup and (r.stage == "grouped" or r.stage == "summoning" or r.stage == "popup") then
		fail("removed")
	end
end)

-- Beschwörung
ns.On("CONFIRM_SUMMON", function()
	local r = Rider.Active()
	if not r or r.svc ~= "summon" then return end
	if r.stage ~= "arrived" then
		stage("popup")
		ns.Sound()
	end
end)
ns.On("CANCEL_SUMMON", function()
	local r = Rider.Active()
	if r and r.stage == "popup" and not r.confirmed then stage("grouped") end
end)
function Rider.AcceptSummon()
	ns.Call(C_SummonInfo.ConfirmSummon)
	ns.Call(StaticPopup_Hide, "CONFIRM_SUMMON")
end
local function arrived()
	local r = Rider.Active()
	if not r or not r.confirmed then return end
	r.confirmed = nil
	say("L")
	if r.price == 0 then return Rider.Finish() end
	stage("arrived")
end
if C_SummonInfo and hooksecurefunc then
	hooksecurefunc(C_SummonInfo, "ConfirmSummon", function()
		local r = Rider.Active()
		if not r or r.stage ~= "popup" then return end
		r.confirmed = GetTime()
		say("Y")
		-- Am selben Ort gibt es keinen Ladebildschirm, deshalb zählt nach 15 Sekunden auch die Zeit.
		ns.After(15, function() if Rider.ride == r then arrived() end end)
	end)
end
-- Angekommen ist man nach dem Ladebildschirm, nicht nach Ortsnamen.
ns.On("PLAYER_ENTERING_WORLD", function() ns.After(1, arrived) end)
ns.On("ZONE_CHANGED_NEW_AREA", function() ns.After(1, arrived) end)

-- Bezahlen: an den Fahrer oder an jemanden aus seiner Gruppe
function Rider.Due()
	local r = Rider.Active()
	return r and math.max(0, r.price - r.paid) or 0
end
ns.Listen("TRADED", function(name, _, gave)
	local r = Rider.Active()
	if not r or gave <= 0 then return end
	local driver = ns.Key(name) == ns.Key(r.driver)
	if not driver and not (ns.UnitOf(name) and ns.UnitOf(r.driver)) then return end
	r.paid = r.paid + gave
	if not driver and r.net == "own" then say("H", name, gave) end
	if r.paid >= r.price then Rider.Finish() else ns.Fire("RIDE", r) end
end)

ns.Every(1, function()
	local r = Rider.Active()
	if not r then return end
	local now = GetTime()
	if r.stage == "asking" then
		if now - (r.askFrom or r.started) > ASK_ALL then
			say("C", "t")
			return fail("nobody")
		end
		if not r.resent and now - r.at > ASK_AGAIN then r.resent = true sendRequest() end
		if now - r.at > ASK_NEXT then
			say("C", "t")
			r.reason = "silent"
			if ns.Get("autoNext") then askNext() else fail("silent") end
		end
	elseif r.stage == "counter" and now - r.at > 60 then
		Rider.DeclineCounter()
	elseif r.stage == "arrived" and ns.Get("payReminder") and r.reminders < 3 and now - r.at > 60 * (r.reminders + 1) then
		r.reminders = r.reminders + 1
		ns.Fire("PAY_REMINDER", r)
	end
end)
ns.Listen("OFFLINE", function(name)
	local r = Rider.Active()
	if r and r.stage == "asking" and ns.Key(name) == ns.Key(r.driver) then
		r.reason = "offline"
		if ns.Get("autoNext") then askNext() else fail("offline") end
	end
end)
