-- Taxi nearby: portals, food and lockpicking only work face to face. If someone is about a minute away, a hint appears.
local _, ns = ...
local CLOSE, FRESH = 60, 300 -- s of walking, s since the report
local GAP, AGAIN = 300, 1800 -- s between two hints, s until the next one for the same person
local told, last = {}, -1e9

local function quiet()
	return not ns.Get("near") or not ns.ready or ns.Rider.Active() or ns.Driver.open or ns.Window.IsOpen()
		or InCombatLockdown() or ns.Call(IsInInstance) or false
end
ns.Every(10, function()
	if not ns.ready or not ns.Get("near") then return end
	-- Without a channel you hear nobody: this one stays open as long as the hint is switched on.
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
