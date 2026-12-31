-- Taxi in der Nähe: Portale, Essen und Schlösser gibt es nur beim Treffen. Steht jemand etwa eine Minute entfernt, kommt ein Hinweis.
local _, ns = ...
local CLOSE, FRESH = 60, 300 -- s Fußweg, s Alter der Meldung
local GAP, AGAIN = 300, 1800 -- s zwischen zwei Hinweisen, s bis zum nächsten für dieselbe Person
local told, last = {}, -1e9

local function quiet()
	return not ns.Get("near") or not ns.ready or ns.Rider.Active() or ns.Driver.open or ns.Window.IsOpen()
		or InCombatLockdown() or ns.Call(IsInInstance) or false
end
ns.Every(10, function()
	if not ns.ready or not ns.Get("near") then return end
	-- Ohne Kanal hört man niemanden: Dieser eine bleibt offen, solange der Hinweis eingeschaltet ist.
	ns.Channels.Need("own")
	local now = GetTime()
	if quiet() or now - last < GAP then return end
	local best
	for _, svc in ipairs(ns.SERVICES) do
		if svc ~= "summon" and ns.CLASS[svc] ~= ns.class then
			for _, o in ipairs((ns.Directory.List(svc, nil, ns.Get("maxFare")))) do
				if o.state == "open" and o.walk and o.walk <= CLOSE and now - o.at < FRESH and now - (told[o.key] or -1e9) > AGAIN
					and (not best or o.walk < best.walk) then best = o end
			end
		end
	end
	if not best then return end
	last, told[best.key] = now, now
	ns.Fire("NEAR", best)
	ns.Toast(ns.T("TOAST_NEAR", best.name, ns.L["SVC_" .. best.svc:upper()]), ns.L.BTN_SHOW, function() ns.Book.Open(best.svc, best.key) end)
end)
