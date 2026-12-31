-- Channels: one hidden chat channel per network and faction. Joined only while it is needed.
--
-- A full channel looks perfectly normal in the game: you have "joined" but receive nothing. So only proof counts:
-- our own message has to come back. If it does not, the name is mute and the next one gets its turn.
-- This spreads drivers over several names. Whoever knows only a few drivers also looks into the other names one by one.
local _, ns = ...
local Channels = { state = {}, held = {}, looks = 0, echoes = 0 }
ns.Channels = Channels
local held = Channels.held -- lower-case name -> { id, name, role = home | look | post, joinAt, inAt, askAt, sentAt, echoAt, miss, heard }
local bad = {} -- lower-case name -> skipped until when
local seen = {} -- lower-case name -> when we last looked in
local WORDS = { "Ride", "Lift", "Road", "Trip", "Fare", "Route", "Wheel", "Lane", "Mile", "Path", "Hop", "Way" }
local WALK = { open = 12, own = 4 }
local ECHO, ANSWER, JOIN = 6, 5, 6 -- s: echo, answers, joining
local BAD, AGAIN = 600, 240 -- s: mute name, the same name again
local RETRY = 30 -- s: the first names often let you in shortly afterwards: after 30 s, then twice as long each time
local GAME_MAX, KEEP_FREE = 20, 4 -- Slots the game has; this many always stay free for the player
local ENOUGH, POSTS, LOOKS = 5, 3, 5
local REFUSED, DEAD = 1200, 4 -- s: how long a refusal counts, even after logging out; refused names may take up at most this many slots
local fails = {}
local gone = {} -- lower-case name -> { n = attempts, at = next attempt }: left, but maybe still in the list

function Channels.Name(id, n)
	if id == "own" then return "Succuber" .. ns.faction .. (n > 1 and n or "") end
	return "Wuber" .. WORDS[(n - 1) % #WORDS + 1] .. ns.faction
end
-- The fallback names of the shared network: 100 per day, the day changes at 9:00 UTC.
local function stop()
	local day = math.floor(((ns.Call(GetServerTime) or time()) - 32400) / 86400) % 25
	return "WuberStop" .. ns.faction .. day * 1600 + math.random(100)
end
local function ours(name)
	if type(name) ~= "string" then return false end
	return name:find("^[Ww]uber%a+%d*$") ~= nil or name:find("^[Ss]uccuber[HhAa]%d*$") ~= nil
end
for id in pairs(ns.Wire.NETS) do Channels.state[id] = { want = 0 } end

local function index(name)
	local i = ns.Call(GetChannelName, name)
	return i and i > 0 and i or nil
end
function Channels.Home(id)
	for _, e in pairs(held) do if e.id == id and e.role == "home" then return e end end
end
-- Number of a name, without a name that of our own slot
function Channels.Index(id, name)
	local e = name and held[name:lower()] or not name and Channels.Home(id)
	return e and e.inAt and index(e.name) or nil
end
function Channels.Ready(id) return Channels.Index(id) ~= nil end
-- How long the channel is needed; after that we leave it within two minutes.
function Channels.Need(id) Channels.state[id].want = GetTime() + 120 end
function Channels.Searching()
	local h = Channels.Home("open")
	return not (h and h.echoAt) or Channels.looks < 25 and ns.Directory.OpenCount() < ENOUGH
end

-- If the network's other addon is running too, its channels belong to it: leave nothing, join nothing extra.
local function shared() return ns.Call(C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded, "Wuber") and true or false end
local function mayLeave(e) return e.id == "own" or not shared() end
local function listed()
	local out, r = {}, { pcall(GetChannelList) }
	if r[1] then
		for i = 3, #r, 3 do local n = ns.Clean(r[i]) if type(n) == "string" then out[#out + 1] = n end end
	end
	return out, r[1] and math.floor((#r - 1) / 3) or 0
end
local function hide(name)
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		local f = _G["ChatFrame" .. i]
		if f then ns.Call(ChatFrame_RemoveChannel or ChatFrameUtil and ChatFrameUtil.RemoveChannel or f.RemoveChannel, f, name) end
	end
end
local function leave(e, badFor, refused)
	local l = e.name:lower()
	held[l] = nil
	if badFor then
		fails[l] = (fails[l] or 0) + 1
		if e.first and not refused then badFor = math.min(badFor, RETRY * 2 ^ (fails[l] - 1)) seen[l] = nil end
		bad[l] = GetTime() + badFor
	end
	gone[l] = { n = 0, at = GetTime() + 2 }
	if mayLeave(e) then ns.Call(LeaveChannelByName, e.name) end
end
-- A refused join stays in the channel list until logout and takes up a slot. It cannot be removed by name or
-- by number (checked in the game), so we remember refusals and do not try again there right away.
-- This cleans up what is left from before a /reload and leaves whatever got stuck the first time.
local function sweep(names, now)
	for _, name in ipairs(names) do
		local l = name:lower()
		if ours(name) and not held[l] then
			local g = gone[l] or { n = 0, at = now }
			gone[l] = g
			if g.n < 2 and now >= g.at then
				g.n, g.at = g.n + 1, now + 3
				ns.Call(LeaveChannelByName, name)
			end
		end
	end
end
local loginAt, joinedAt = 0, -100
local function join(id, name, role)
	joinedAt = GetTime()
	seen[name:lower()] = joinedAt
	held[name:lower()] = { id = id, name = name, role = role, first = name == Channels.Name(id, 1) or name == Channels.Name(id, 2), joinAt = joinedAt, heard = 0, miss = 0 }
	if gone[name:lower()] or not index(name) then ns.Call(JoinTemporaryChannel or JoinChannelByName, name) end
end

-- The next usable name of the fixed series. If all are mute, it starts over after a pause.
local function nextHome(id)
	local s, now = Channels.state[id], GetTime()
	if (s.restTill or 0) > now then return nil end
	for n = 1, WALK[id] do
		local l = Channels.Name(id, n):lower()
		if (bad[l] or 0) <= now then return Channels.Name(id, n) end
	end
	s.restTill = now + 60
	for n = 1, WALK[id] do bad[Channels.Name(id, n):lower()] = nil end
end
local function free(l, now) return not held[l] and (bad[l] or 0) <= now and now - (seen[l] or -1e9) > AGAIN end
local function dead()
	local n = 0
	for _, name in ipairs((listed())) do if ours(name) and not held[name:lower()] then n = n + 1 end end
	return n
end
local function nextLook(id)
	local now, s = GetTime(), Channels.state[id]
	s.turn = (s.turn or 0) + 1
	-- First the first names of the series, then fallback names and the rest in turn.
	for n = 1, dead() < DEAD and WALK[id] or 0 do
		local name = Channels.Name(id, n)
		if free(name:lower(), now) and (n <= 6 or s.turn % 2 == 0) then return name end
	end
	if id ~= "open" then return nil end
	if free("wubernet", now) then return "WuberNet" end
	for _ = 1, 20 do
		local name = stop()
		if free(name:lower(), now) then return name end
	end
end

local function count(id, role)
	local n = 0
	for _, e in pairs(held) do if e.id == id and e.role == role then n = n + 1 end end
	return n
end
-- One step for a name we are in or want to be in
local function step(e, now)
	if not e.inAt then
		if index(e.name) then
			e.inAt = now
			hide(e.name)
			if e.role == "home" then ns.Fire("CHANNEL", e.id) end
		elseif now - e.joinAt > JOIN then
			leave(e, BAD)
		end
		return
	end
	if not index(e.name) then held[e.name:lower()] = nil return end -- kicked out
	if e.role ~= "home" and not e.askAt and now - e.inAt > .4 then
		e.askAt = now
		ns.Net.Ask(e.id, e.name)
	end
	if e.sentAt and now - e.sentAt > ECHO then
		-- No echo. A proven channel may be silent once, because a single message can get lost.
		e.sentAt, e.miss = nil, e.miss + 1
		if not e.echoAt or e.miss >= 2 then return leave(e, BAD) end
	end
	if e.role == "look" and (e.echoAt and now - e.echoAt > ANSWER or now - e.inAt > 20) then
		local home = Channels.Home(e.id)
		-- If there is more going on here than at our own slot, we move. Drivers stay where they are heard.
		local walk = not e.name:find("Stop") and e.name ~= "WuberNet"
		if walk and e.echoAt and e.heard > 0 and not ns.Driver.open and (not home or home.heard == 0) then
			if home then leave(home) end
			e.role = "home"
		else
			leave(e, not e.echoAt and BAD or nil)
		end
	end
end
local function plan(id, now)
	local s = Channels.state[id]
	if s.want < now then
		for _, e in pairs(held) do if e.id == id then leave(e) return end end
		return
	end
	if now - joinedAt < 1 then return end
	local home = Channels.Home(id)
	if not home then
		local name = nextHome(id)
		if name then join(id, name, "home") end
		return
	end
	if shared() or not home.inAt then return end
	local _, total = listed()
	if total >= GAME_MAX - KEEP_FREE then return end
	if ns.Driver.open then
		-- Drivers also stand at a few fallback names, so that riders locked out of the first channels find them too.
		if id == "open" and ns.Driver.Serves("summon") and home.echoAt and count(id, "post") < POSTS then
			local name = stop()
			if free(name:lower(), now) then join(id, name, "post") end
		end
		return
	end
	if id == "own" then
		-- For the "taxi nearby" hint alone our own slot is enough, without searching.
		if home.heard > 0 or now < (s.lookAt or 0) or not (ns.Window.IsOpen() or ns.Rider.Active()) then return end
		s.lookAt = now + 20
	else
		local known = ns.Directory.OpenCount()
		if known >= 25 or count(id, "look") >= LOOKS or now < (s.lookAt or 0) then return end
		-- Our own slot gets the first chance.
		if not home.echoAt and now - home.inAt < 3 then return end
		s.lookAt = now + ((known >= ENOUGH or Channels.looks > 60) and 20 or 1.5)
	end
	local name = nextLook(id)
	if name then
		if id == "open" then Channels.looks = Channels.looks + 1 end
		join(id, name, "look")
	end
end

-- Reports from the network
function Channels.Sent(name, ok)
	local e = name and held[name:lower()]
	if not e then return end
	if not ok then return leave(e, BAD) end
	if not e.sentAt then e.sentAt = GetTime() end
end
local function find(name, number)
	if type(name) == "string" and held[name:lower()] then return held[name:lower()] end
	if number then for _, e in pairs(held) do if index(e.name) == number then return e end end end
end
function Channels.Echo(name, number)
	local e = find(name, number)
	if not e then return end
	if not e.echoAt then Channels.echoes = Channels.echoes + 1 end
	e.echoAt, e.sentAt, e.miss, fails[e.name:lower()] = GetTime(), nil, 0, nil
	ns.db.refused[e.name:lower()] = nil
end
function Channels.Heard(name, number, offer)
	local e = find(name, number)
	if e and offer then e.heard = e.heard + 1 end
	return e
end
function Channels.Status()
	local out = {}
	for _, e in pairs(held) do
		out[#out + 1] = e.name .. ":" .. e.role .. (e.echoAt and "+" or e.inAt and "?" or "-") .. e.heard
	end
	table.sort(out)
	return table.concat(out, " ") .. " looks=" .. Channels.looks .. " echo=" .. Channels.echoes
end

-- A password or a kick on one of our names: on to the next one, without a window and without a chat line.
local function locked(name)
	if not ours(name) then return end
	local e = held[name:lower()]
	ns.db.refused[name:lower()] = time()
	if e then leave(e, REFUSED, true) end
end
ns.On("CHANNEL_PASSWORD_REQUEST", function(name)
	if not ours(name) or shared() then return end
	locked(name)
	ns.After(0, function() ns.Call(StaticPopup_Hide, "CHAT_CHANNEL_PASSWORD") end)
end)
local NOTICES = { WRONG_PASSWORD = true, BANNED = true, NOT_ALLOWED_IN_CHANNEL = true }
ns.On("CHAT_MSG_CHANNEL_NOTICE", function(what, _, _, full, _, _, _, _, base)
	if NOTICES[what] then locked(ours(base) and base or type(full) == "string" and full:gsub("^%d+%.%s*", "") or nil) end
end)
local function quiet(_, _, _, _, _, full, _, _, _, _, base)
	base, full = ns.Clean(base), ns.Clean(full)
	return ours(base) or type(full) == "string" and ours((full:gsub("^%d+%.%s*", "")))
end

ns.Listen("READY", function()
	loginAt = GetTime()
	for l, at in pairs(ns.db.refused) do
		local left = type(at) == "number" and at + REFUSED - time() or 0
		if left > 0 and left <= REFUSED then bad[l] = loginAt + left else ns.db.refused[l] = nil end
	end
	ns.Call(ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter, "CHAT_MSG_CHANNEL_NOTICE", quiet)
	ns.Every(.5, function()
		-- Channel commands are blocked in battlegrounds.
		if ns.InBattle() then return end
		local now = GetTime()
		-- Join only after the game's channels, otherwise /1 and /2 move to other numbers.
		local names, total = listed()
		if total == 0 and now - loginAt < 60 then return end
		if not shared() then sweep(names, now) end
		if not Channels.swept then Channels.swept = true return end
		local all = {}
		for _, e in pairs(held) do all[#all + 1] = e end
		for _, e in ipairs(all) do if held[e.name:lower()] == e then step(e, now) end end
		plan("open", now)
		plan("own", now)
	end)
end)
