-- Requests from chat, for riders without the addon. Off by default. It only reads and asks: nothing happens without a click.
local _, ns = ...
local Chat = {}
ns.Chat = Chat
local function set(s) local t = {} for w in s:gmatch("%S+") do t[w] = true end return t end

local ASK = set("wtb lf need needs any anyone can could pls plz please who want suche such sucht brauche brauch kaufe kann wer jemand bitte "
	.. "cherche besoin qqn achete svp stp peut busco necesito compro alguien puede favor")
local SELL = set("wts wtt selling sell sells offering offer available avail free vk verkaufe biete vends vend vendo ofrezco dispo disponible service services tips")
local GROUP = set("lfm lfg lfw tank tanks heal heals healer healers dps boost boosts carry guild gilde guilde hermandad recruiting raid addon")
local TO = set("to nach zu zum zur vers pour a para hacia")
local FROM = set("from von aus de desde depuis at")
local SUMMON = set("summon summons summ sum sommon invoc invo invocation invocacion beschworung beschwor beschworen")
local PORT = set("port ports portal portals portale portail portails portales tp teleport")
local FOOD = set("water food wasser essen agua comida eau nourriture")
local NOFOOD = set("essence elemental elementar breath breathing walking fish fishing potion holy")
local LOCK = set("lockpick lockpicking lockpicker lockbox lockboxes unlock schlossknacken crochetage crocheter ganzua")
local KOREAN = { summon = "소환", portal = "차원문", food = "음식", lock = "자물쇠" }

-- Returns the service and the destination, or nil if this is not a request for this driver.
function Chat.Parse(text, whisper)
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h.-|h", " ")
	text = ns.Places.Fold(text):lower()
	text = text:gsub("dark portal", " "):gsub("dunkle[sn]? portal", " "):gsub("portail des tenebres", " ")
	local w, has = {}, {}
	for x in text:gmatch("[%w'\128-\255]+") do
		w[#w + 1] = x
		if SELL[x] or GROUP[x] or x:find("^lf%d+m$") then return nil end
		if ASK[x] then has.ask = true end
		if SUMMON[x] then has.summon = true end
		if PORT[x] then has.port = true end
		if FOOD[x] then has.food = true end
		if NOFOOD[x] then has.nofood = true end
		if LOCK[x] then has.lock = true end
	end
	for svc, k in pairs(KOREAN) do if text:find(k, 1, true) then has[svc == "portal" and "port" or svc] = true end end
	if not (has.ask or whisper or text:find("?", 1, true)) then return nil end

	-- Places in the text: in "from X to Y" Y counts, without such a word the last one. Whoever lists three places is advertising.
	local dest, sure, seen, n, i, row = nil, false, {}, 0, 1, false
	while i <= #w do
		local step, found = 1, false
		for len = math.min(4, #w - i + 1), 1, -1 do
			local name = table.concat(w, " ", i, i + len - 1)
			local before, after = w[i - 1] or "", w[i + len] or ""
			local place = ns.Places.Exact(name)
			-- Two-letter abbreviations are often ordinary words ("if").
			if place and #name <= 2 and not (row or TO[before] or PORT[before] or SUMMON[before] or ASK[before] or FROM[before] or PORT[after] or SUMMON[after]) then place = nil end
			if place then
				if not seen[place.id] then seen[place.id], n = true, n + 1 end
				if TO[before] then dest, sure = place, true elseif not FROM[before] and not sure then dest = place end
				step, found = len, true
				break
			end
		end
		i, row = i + step, found
	end
	if n > 2 then return nil end
	local D = ns.Driver
	if (has.summon or has.port) and D.Serves("summon") and dest and D.place and ns.Places.Fit(D.place, dest) then return "summon", D.place end
	if has.port and not has.summon and D.Serves("portal") and dest and ns.PORTALS[dest.id] and dest.side == ns.faction and ns.Knows(ns.PORTALS[dest.id]) then return "portal", dest end
	if has.food and not has.nofood and D.Serves("food") then return "food" end
	if has.lock and D.Serves("lock") then return "lock" end
end

local heard = {}
local function look(text, name, whisper)
	local D = ns.Driver
	if not ns.Get("chatRead") or not D.open or D.last or D.State() == "paused" or type(text) ~= "string" or type(name) ~= "string" then return end
	local key, now = ns.Key(name), GetTime()
	if not key or key == ns.Key(ns.Me()) or ns.Block.Is(key) or D.Find(name) or ns.Directory.IsDriver(name) or now - (heard[key] or -1e9) < 600 then return end
	if #D.queue >= ns.Get("maxQueue") then return end
	local svc, place = Chat.Parse(text, whisper)
	if not svc then return end
	heard[key] = now
	name = ns.PlainName(name)
	ns.Fire("CHAT_RIDER", name, svc, place)
	ns.Sound()
	ns.Toast(ns.T("TOAST_CHAT", name, place and place.label or ns.L["SVC_" .. svc:upper()]), ns.L.BTN_TAKE, function() D.TakeChat(name, svc, place) end)
end
for _, e in ipairs({ "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER" }) do
	ns.On(e, function(text, name) look(text, name, e == "CHAT_MSG_WHISPER") end)
end
