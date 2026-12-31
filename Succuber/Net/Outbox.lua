-- Outbox: sends sparingly (4 at once, then 1 per second and network) and retries when the game throttles.
local _, ns = ...
local Outbox = { queue = { own = {}, open = {} }, offline = {} }
ns.Outbox = Outbox
local BURST, RATE = 4, 1
local bucket = { own = { n = BURST, at = 0 }, open = { n = BURST, at = 0 } }
local holdUntil = 0
local ANSWER = 12 -- s: how long an answer to someone who is only looking for drivers is worth sending
local whispered = {} -- player -> when an addon message was last sent to them

local function restricted()
	return ns.Call(IsTrialAccount) or ns.Call(IsVeteranTrialAccount) or ns.Call(IsRestrictedAccount) or false
end
Outbox.Restricted = restricted

ns.Listen("READY", function()
	for _, net in pairs(ns.Wire.NETS) do ns.Call(C_ChatInfo.RegisterAddonMessagePrefix, net.prefix) end
end)

function Outbox.Raw(...) return pcall(C_ChatInfo.SendAddonMessage, ...) end
local function flush(id)
	local b, q, now = bucket[id], Outbox.queue[id], GetTime()
	b.n = math.min(BURST, b.n + (now - b.at) * RATE)
	b.at = now
	if now < holdUntil then return end
	while b.n >= 1 and q[1] do
		local m = table.remove(q, 1)
		if now <= m.till then
			local target = m.to
			if m.channel then target = ns.Channels.Index(id, m.name) end
			if target then
				local ok, result = Outbox.Raw(ns.Wire.NETS[id].prefix, m.text, m.channel and "CHANNEL" or "WHISPER", target)
				result = ok and ns.Clean(result) or 9
				if result == true then result = 0 end
				b.n = b.n - 1
				if m.to then whispered[ns.Key(m.to) or ""] = now end
				if m.channel and result ~= 3 and result ~= 8 and result ~= 11 then
					local home = ns.Channels.Home(id)
					ns.Channels.Sent(m.name or home and home.name, result == nil or result == 0)
				end
				if result == 3 or result == 8 or result == 11 then
					-- 11: the game is blocking chat right now (combat, battleground). Try again later.
					holdUntil = now + (result == 11 and 5 or 2)
					table.insert(q, 1, m)
					return
				elseif result == 12 and m.to then
					ns.Fire("OFFLINE", m.to)
				end
			end
		end
	end
end
-- rank: 1 ride and sign-off, 2 channel, 3 answers to people searching. Order is kept within a rank.
local function push(id, m, rank)
	m.rank = rank
	local q = Outbox.queue[id]
	-- A newer message of the same kind to the same recipient replaces the waiting one.
	for i, old in ipairs(q) do
		if m.once and old.once == m.once and old.to == m.to and old.rank == rank then q[i] = m return end
	end
	if #q > 40 and rank > 1 then return end
	local i = #q + 1
	while i > 1 and q[i - 1].rank > rank do i = i - 1 end
	table.insert(q, i, m)
	flush(id)
end
-- name: a specific channel, otherwise our own slot in the network
function Outbox.Channel(id, name, once, kind, ...)
	local text = ns.Wire.Encode(kind, ...)
	if text and not restricted() then push(id, { text = text, channel = true, name = name, once = once .. (name or ""), till = GetTime() + 30 }, kind == "X" and 1 or 2) end
end
function Outbox.Whisper(id, to, kind, ...)
	local text = ns.Wire.Encode(kind, ...)
	local reply = kind == "D" or kind == "O"
	if text and to and not restricted() then push(id, { text = text, to = to, till = GetTime() + (reply and ANSWER or 45) }, reply and 3 or 1) end
end
-- Drop waiting answers because the taxi is on a break or closed; with all also our own postings.
function Outbox.DropOffers(id, all)
	local q = Outbox.queue[id]
	for i = #q, 1, -1 do if q[i].rank == 3 or all and q[i].once and q[i].once:find("^[DO]") then table.remove(q, i) end end
end
C_Timer.NewTicker(0.5, function()
	if not ns.ready then return end
	flush("own")
	flush("open")
end)

-- "No player named …": this is how the game reports that someone is offline.
local function missing(text)
	text = ns.Clean(text)
	if type(text) ~= "string" or not ERR_CHAT_PLAYER_NOT_FOUND_S then return end
	return (text:match("^" .. ERR_CHAT_PLAYER_NOT_FOUND_S:gsub("[%(%)%.%-%+%[%]%?%^%$%*]", "%%%0"):gsub("%%s", "(.+)") .. "$"))
end
ns.On("CHAT_MSG_SYSTEM", function(text)
	local name = missing(text)
	if name then ns.Fire("OFFLINE", name) end
end)
-- The line does not belong in chat if only the addon wrote. The player's own whispers are left alone.
ns.Listen("READY", function()
	ns.Call(ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter, "CHAT_MSG_SYSTEM", function(_, _, text)
		local name = missing(text)
		return name and GetTime() - (whispered[ns.Key(name) or ""] or -100) < 8 or false
	end)
end)
