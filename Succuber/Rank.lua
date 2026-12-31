-- THE ORDER OF DRIVERS. Everything that decides it is here and nowhere else.
--
--  1. Your own favorites (only you set them, they exist only on your computer)
--  2. Whoever stands exactly at the destination, before those in the same zone.
--     For portals, food and lockpicking: whoever is at most five minutes' walk away, before everyone else
--  3. Free drivers before busy ones, busy ones before those on a break
--  4. The lower price
--  5. The shorter queue
--  6. The draw: reshuffled every session, so that nobody stays on top for good
--
-- There are no name lists, no badges and no codes that move a driver up.
local _, ns = ...
local Rank = {}
ns.Rank = Rank

Rank.salt = math.random(1, 1e6)
function Rank.Lot(key)
	local h = Rank.salt
	-- The square shuffles properly. Only multiplying and adding would always leave similar names in the same order.
	for i = 1, #key do h = (h * h + h * 33 + key:byte(i) * 7919 + Rank.salt) % 2147483 end
	return h
end
local STATE = { open = 0, busy = 1, paused = 2 }
function Rank.Before(a, b, isFavourite)
	local fa, fb = isFavourite(a.key) and 0 or 1, isFavourite(b.key) and 0 or 1
	if fa ~= fb then return fa < fb end
	if (a.fit or 0) ~= (b.fit or 0) then return (a.fit or 0) < (b.fit or 0) end
	local sa, sb = STATE[a.state] or 3, STATE[b.state] or 3
	if sa ~= sb then return sa < sb end
	if a.price ~= b.price then return a.price < b.price end
	if (a.queue or 0) ~= (b.queue or 0) then return (a.queue or 0) < (b.queue or 0) end
	local la, lb = Rank.Lot(a.key), Rank.Lot(b.key)
	if la ~= lb then return la < lb end
	return a.key < b.key
end
