-- Interface for other addons. Read-only, booking works the same way as in the window.
--   Succuber.GetOffers(service [, place])  copy of the list in the order set by Rank.lua
--   Succuber.GetRide()                     { stage, driver, price, service, position } or nil
--   Succuber.Book(place [, driver])        books a summon; returns ok, reason
--   Succuber.Listen(event, fn)             event: "OFFERS", "RIDE", "DRIVE"
local _, ns = ...
local PUBLIC = { OFFERS = true, RIDE = true, DRIVE = true }
Succuber = {
	version = ns.VERSION,
	GetOffers = function(svc, place)
		if not ns.CLASS[svc] then return {} end
		local out = {}
		for i, o in ipairs((ns.Directory.List(svc, place and ns.Places.Exact(place)))) do
			out[i] = { name = o.name, service = o.svc, place = o.place and o.place.en or o.placeText, price = o.price, state = o.state, queue = o.queue }
		end
		return out
	end,
	GetRide = function()
		local r = ns.Rider.ride
		return r and { stage = r.stage, driver = r.driver, price = r.price, service = r.svc, position = r.position } or nil
	end,
	Book = function(place, driver)
		local want = place and ns.Places.Exact(place)
		if place and not want then return false, "noplace" end
		return ns.Rider.Book(want, driver and ns.Key(driver), { svc = "summon" })
	end,
	Listen = function(event, fn)
		if PUBLIC[event] and type(fn) == "function" then ns.Listen(event, function() fn() end) end
	end,
}
