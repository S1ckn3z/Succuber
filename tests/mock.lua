-- Nachgestellte WoW-Welt: mehrere Clients mit Kanälen, Flüstern, Gruppe, Beschwörung und Handel.
-- Jeder Client lädt das ganze Addon in einer eigenen Umgebung.
local Mock = assert(loadfile("tests/region.lua"))()
local region = Mock.region
local DIR = "Succuber/"
local function nop() end
Mock.SECRET = setmetatable({}, { __eq = function() error("geheimer Wert verglichen") end })

function Mock.World() return { clients = {}, sent = {} } end
local function key(n) return (n:gsub("%-", " "):lower()) end
function Mock.Find(w, name)
	for _, c in ipairs(w.clients) do if key(c.name) == key(name) then return c end end
end

-- o: name, class, faction, locale, zone, x, y, money, db, trial
function Mock.New(w, o)
	local c = { regions = {}, now = 1000, timers = {}, printed = {}, sounds = {}, errors = {}, opt = o, name = o.name, channels = { "General" }, zone = o.zone or 1454,
		x = o.x or .5, y = o.y or .5, money = o.money or 1000000, shards = o.shards or 5, combat = false, instance = nil, online = true, w = w, group = nil }
	w.clients[#w.clients + 1] = c
	local G = setmetatable({}, { __index = _G })
	c.env, G._G = G, G
	local function names(n) return n:match("^(%S+)%s*(.*)$") end
	local function unitClient(u)
		if u == "player" then return c end
		if u == "target" then return c.target end
		if u == "NPC" then return c.trade and c.trade.other end
		local i = tonumber(u:match("^party(%d+)$") or u:match("^raid(%d+)$"))
		if not i or not c.group then return nil end
		if u:match("^raid") then return c.group[i] end
		local n = 0
		for _, m in ipairs(c.group) do if m ~= c then n = n + 1 if n == i then return m end end end
	end
	c.unit = unitClient
	local function U(fn) return function(u, ...) local t = unitClient(u) if t then return fn(t, ...) end end end
	G.xpcall = function(fn, h) return xpcall(fn, function(e) return h(e .. "\n" .. debug.traceback()) end) end
	G.geterrorhandler = function() return function(e) c.errors[#c.errors + 1] = tostring(e) return e end end
	G.print = function(t) c.printed[#c.printed + 1] = t end
	G.issecretvalue = function(v) return rawequal(v, Mock.SECRET) end
	G.date, G.time = os.date, function() return 1798700000 + math.floor(c.now) end
	G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
	G.tinsert = table.insert
	G.STANDARD_TEXT_FONT, G.OKAY, G.CANCEL = "Fonts\\FRIZQT__.TTF", "OK", "Cancel"
	G.UISpecialFrames, G.StaticPopupDialogs, G.SlashCmdList = {}, {}, {}
	G.NUM_CHAT_WINDOWS = 1
	G.ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."
	G.ERR_TRADE_COMPLETE = "Trade complete."
	G.UIParent = region(c, "frame")
	G.UIParent:SetSize(1920, 1080)
	G.ChatFrame1 = region(c, "frame", G.UIParent)
	G.ChatFrame1.RemoveChannel = nop
	G.Minimap = region(c, "frame", G.UIParent)
	G.Minimap:SetSize(140, 140)
	G.GameTooltip = region(c, "frame", G.UIParent)
	G.GameTooltip.font = "x"
	G.CreateFrame = function(kind, name, parent, template)
		local f = region(c, "frame", parent)
		f.type, f.template, f.size = kind, template, 16
		if name then G[name] = f end
		return f
	end
	local font = function(name) local f = region(c, "font") G[name] = f return f end
	G.CreateFont = font
	G.CreateFontFamily = function(name, m) local f = font(name) f.font, f.size = m[1].file, m[1].height return f end
	G.ChatFontNormal = { font = "x", size = 14 }
	G.AddonCompartmentFrame = { RegisterAddon = function(_, e) c.compartment = e end }
	G.MenuUtil = { CreateContextMenu = function(owner, fn)
		c.menu = {}
		fn(owner, { CreateTitle = nop, CreateButton = function(_, t, run) c.menu[#c.menu + 1] = { t, run } end })
	end }
	G.GetLocale = function() return o.locale or "enUS" end
	G.GetBuildInfo = function() return "1.60.1", "70009" end
	G.GetTime = function() return c.now end
	G.C_Timer = { After = function(s, fn) c.timers[#c.timers + 1] = { at = c.now + s, fn = fn } end,
		NewTicker = function(s, fn) c.timers[#c.timers + 1] = { at = c.now + s, fn = fn, every = s } end }
	G.UnitName = U(function(t) return names(t.name) end)
	G.UnitClass = U(function(t) return t.opt.class, t.opt.class or "WARRIOR" end)
	G.UnitFactionGroup = U(function(t) return t.opt.faction or "Horde" end)
	G.UnitIsConnected = U(function(t) return t.online end)
	G.UnitIsDeadOrGhost = U(function(t) return t.dead or false end)
	G.CheckInteractDistance = U(function(t) return t.zone == c.zone end)
	G.GetMoney = function() return c.money end
	G.IsShiftKeyDown = function() return false end
	G.IsMounted = function() return false end
	G.InCombatLockdown = function() return c.combat end
	G.IsInInstance = function() return c.instance ~= nil, c.instance end
	G.IsTrialAccount = function() return o.trial or false end
	G.IsVeteranTrialAccount, G.IsRestrictedAccount = function() return false end, function() return false end
	G.IsInGuild = function() return false end
	G.C_FriendList = { GetNumFriends = function() return #(o.friends or {}) end, GetFriendInfoByIndex = function(i) return { name = o.friends[i] } end }
	G.PlaySound = function(id) c.sounds[#c.sounds + 1] = id end
	G.PlaySoundFile = function(f)
		local h = assert(io.open((f:gsub("Interface\\AddOns\\", ""):gsub("\\", "/")), "rb"), "Ton fehlt: " .. f)
		h:close()
		c.sounds[#c.sounds + 1] = f:match("([^\\]+)%.ogg$")
	end
	G.C_Spell = { GetSpellName = function(id) return "Spell" .. id end }
	G.C_SpellBook = { IsSpellKnown = function(id) return not c.unknown or not (c.unknown == true or c.unknown[id]) end }
	G.C_Item = { GetItemCount = function(id) return id == 6265 and c.shards or 0 end }
	G.CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(s) return s.x, s.y end } end
	G.C_Map = { GetBestMapForUnit = function() return c.zone end, GetPlayerMapPosition = function() return G.CreateVector2D(c.x, c.y) end,
		GetWorldPosFromMapPos = function(m, v) return m == 1411 and 2 or 1, G.CreateVector2D(m * 20000 + v.x * 1000, v.y * 700) end,
		CanSetUserWaypointOnMap = function() return true end, SetUserWaypoint = function(p) c.waypoint = p end }
	G.UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m, x, y } end }
	c.filters = {}
	G.ChatFrameUtil = { OpenChat = function(t) c.chat = t end, AddMessageEventFilter = function(e, fn) c.filters[e] = fn end }
	G.ReloadUI = nop
	G.hooksecurefunc = function(t, n, fn) local old = t[n] t[n] = function(...) old(...) fn(...) end end

	-- Kanäle und Addon-Nachrichten
	local function index(name) for i = 1, 20 do if c.channels[i] == name then return i end end end
	G.GetChannelList = function()
		if o.noChannels then return end
		local out = {}
		for i = 1, 20 do if c.channels[i] then out[#out + 1] = i out[#out + 1] = c.channels[i] out[#out + 1] = false end end
		return unpack(out)
	end
	G.GetServerTime = function() return 1798700000 + math.floor(c.now) end
	G.GetChannelName = function(n) return index(n) or 0 end
	G.JoinTemporaryChannel = function(n)
		assert(c.instance ~= "pvp", "Kanalbefehl im Schlachtfeld")
		if w.dead and w.dead[n] then return end
		c.joins = (c.joins or 0) + 1
		if w.locked and w.locked[n] then c:Fire("CHANNEL_PASSWORD_REQUEST", n) return end
		-- Wie im Spiel: Ein abgewiesener Kanal bleibt bis zum Ausloggen in der Liste stehen, Verlassen wirkt nicht.
		local i = index(n)
		if i and not c.refused[n] then return end
		if not i then for k = 1, 20 do if not c.channels[k] then i = k break end end end
		if not i then return end
		c.channels[i], c.refused[n] = n, w.refuse and w.refuse[n]
		if c.refused[n] then c:Fire("CHAT_MSG_CHANNEL_NOTICE", "NOT_ALLOWED_IN_CHANNEL", "", "", i .. ". " .. n, "", "", 0, i, n) end
	end
	c.refused = {}
	G.LeaveChannelByName = function(n)
		assert(c.instance ~= "pvp", "Kanalbefehl im Schlachtfeld")
		local i = index(n) or c.channels[tonumber(n)] and tonumber(n)
		if i and not c.refused[c.channels[i]] then c.channels[i] = nil end
	end
	G.C_ChatInfo = { RegisterAddonMessagePrefix = nop, SendAddonMessage = function(prefix, text, kind, target)
		assert(#text <= 255 and not text:find("[|%c]"), "ungültige Nachricht: " .. text)
		if c.lockdown then return 11 end
		w.sent[#w.sent + 1] = { from = c.name, prefix = prefix, text = text, kind = kind, to = target, at = c.now }
		if kind == "WHISPER" then
			local t = Mock.Find(w, target)
			if not t or not t.online then c:Fire("CHAT_MSG_SYSTEM", G.ERR_CHAT_PLAYER_NOT_FOUND_S:format(target)) return 0 end
			t.inbox[#t.inbox + 1] = { prefix, text, kind, c.name }
		else
			local name = assert(c.channels[target], "falsche Kanalnummer")
			for _, t in ipairs(w.clients) do
				if t.opt.faction == o.faction then
					for i = 1, 20 do if t.channels[i] == name and not t.refused[name] and not (w.full and w.full(name, t, c)) then t.inbox[#t.inbox + 1] = { prefix, text, kind, c.name, "", 0, i, name } end end
				end
			end
		end
		return 0
	end }

	-- Gruppe
	local function roster(g) for _, m in ipairs({ unpack(g) }) do m:Fire("GROUP_ROSTER_UPDATE") end end
	local function leave(m)
		local g = m.group
		if not g then return end
		for i, v in ipairs(g) do if v == m then table.remove(g, i) break end end
		m.group = nil
		m:Fire("GROUP_ROSTER_UPDATE")
		roster(g)
	end
	c.Leave = leave
	G.GetNumGroupMembers = function() return c.group and #c.group or 0 end
	G.IsInRaid = function() return c.group and c.group.raid or false end
	G.C_PartyInfo = { InviteUnit = function(n)
		local t = Mock.Find(w, n)
		if t and not t.group then t.invite = c t:Fire("PARTY_INVITE_REQUEST", c.name) end
	end, ConvertToRaid = function() if not c.clicking then forbidden("ConvertToRaid ohne Klick")() end if c.group then c.group.raid = true end end }
	G.AcceptGroup = function()
		local host = c.invite
		if not host then return end
		c.invite = nil
		host.group = host.group or { host }
		host.group[#host.group + 1] = c
		c.group = host.group
		roster(c.group)
	end
	G.StaticPopup_ForEachShownDialog = function(fn) fn({ which = "PARTY_INVITE" }) end
	G.StaticPopup_Hide = function(which) c.hidden = which end
	G.StaticPopup_Show = function(which, _, _, data) c.popup = { which, data } end

	-- Beschwörung: Der Fahrer zaubert, der Gast bekommt die Frage.
	G.C_SummonInfo = { ConfirmSummon = function()
		local from = c.summoner
		if not from then return end
		c.summoner = nil
		c.zone, c.x, c.y = from.zone, from.x, from.y
		c.loading = c.now + 2
	end }
	-- Handel
	local function tradeEvent(t, e, ...) t.a:Fire(e, ...) t.b:Fire(e, ...) end
	G.InitiateTrade = function(u)
		local t = unitClient(u)
		if not t or c.trade or t.trade then return end
		local tr = { a = c, b = t, money = { [c] = 0, [t] = 0 }, ok = {} }
		c.trade, t.trade = setmetatable({ other = t }, { __index = tr }), setmetatable({ other = c }, { __index = tr })
		c.tr, t.tr = tr, tr
		tradeEvent(tr, "TRADE_SHOW")
	end
	G.GetTargetTradeMoney = function() return c.tr and c.tr.money[c.trade.other] or 0 end
	G.GetPlayerTradeMoney = function() return c.tr and c.tr.money[c] or 0 end
	-- Diese Aufrufe verbietet das Spiel jedem Addon, auch bei einem Klick. ns.Call fängt Fehler ab, deshalb werden sie notiert.
	G.TradeFrameTradeButton = { press = function() c:AcceptTrade() end }
	local function forbidden(name) return function() c.errors[#c.errors + 1] = "verboten: " .. name error("verboten") end end
	G.C_TradeInfo = { SetTradeMoney = forbidden("SetTradeMoney") }
	G.MoneyInputFrame_SetCopper, G.AcceptTrade, G.SendChatMessage = forbidden("SetCopper"), forbidden("AcceptTrade"), forbidden("SendChatMessage")
	function c:Pay(n) self.tr.money[self] = n tradeEvent(self.tr, "TRADE_MONEY_CHANGED") end
	function c:AcceptTrade()
		local tr = assert(self.tr, "kein Handel offen")
		tr.ok[self] = true
		if not (tr.ok[tr.a] and tr.ok[tr.b]) then return end
		local ma, mb = tr.money[tr.a], tr.money[tr.b]
		tr.a.money, tr.b.money = tr.a.money - ma + mb, tr.b.money - mb + ma
		tradeEvent(tr, "UI_INFO_MESSAGE", 1, G.ERR_TRADE_COMPLETE)
		tr.a.tr, tr.b.tr, tr.a.trade, tr.b.trade = nil, nil, nil, nil
		tradeEvent(tr, "TRADE_CLOSED")
	end
	function c:CancelTrade()
		local tr = self.tr
		tr.a.tr, tr.b.tr, tr.a.trade, tr.b.trade = nil, nil, nil, nil
		tradeEvent(tr, "TRADE_CLOSED")
	end

	c.inbox = {}
	function c:Fire(event, ...)
		for i = 1, #self.regions do
			local r = self.regions[i]
			if r.events[event] then r.scripts.OnEvent(r, event, ...) end
		end
	end
	function c:Step(dt)
		self.now = self.now + dt
		local box = self.inbox
		self.inbox = {}
		if self.online then for _, m in ipairs(box) do self:Fire("CHAT_MSG_ADDON", unpack(m, 1, 8)) end end
		if self.loading and self.now >= self.loading then self.loading = nil self:Fire("PLAYER_ENTERING_WORLD") end
		for i = #self.timers, 1, -1 do
			local t = self.timers[i]
			if self.now >= t.at then
				if t.every then t.at = self.now + t.every else table.remove(self.timers, i) end
				t.fn()
			end
		end
		for i = 1, #self.regions do
			local r = self.regions[i]
			if r.scripts.OnUpdate and Mock.visible(r) then r.scripts.OnUpdate(r, dt) end
		end
	end
	-- Klick auf den Taxameter: erst das Makro (vom Spiel ausgeführt), dann PostClick.
	function c:Meter()
		local b = assert(G.SuccuberMeter, "kein Taxameter")
		assert(Mock.visible(b), "Taxameter unsichtbar")
		local macro = b.attr.macrotext or ""
		if not self.combat then
			for line in macro:gmatch("[^\n]+") do
				local cmd, arg = line:match("^(/%S+)%s*(.*)$")
				if cmd == "/target" then
					local unit = arg:match("^%[@(%w+)%]$")
					assert(unit or not arg:find("^party%d") and not arg:find("^raid%d"), "Ziel ohne [@…]: " .. arg)
					c.target = unit and unitClient(unit) or Mock.Find(w, arg)
				elseif cmd == "/w" then assert(#line <= 255) w.whispers = w.whispers or {} table.insert(w.whispers, arg)
				elseif cmd == "/uninvite" then leave(Mock.Find(w, arg))
				elseif cmd == "/cast" and arg == "Spell698" then
					c.shards = c.shards - 1
					local t = c.target
					G.C_Timer.After(.3, function()
						c:Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "x", 698)
						if t then t.summoner = c t:Fire("CONFIRM_SUMMON", 0, false) end
					end)
					c:Fire("BAG_UPDATE_DELAYED")
				elseif cmd == "/cast" then c:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", tonumber(arg:match("%d+")))
				else assert(cmd == "/dismount", "unbekannter Befehl: " .. line) end
			end
			if b.attr.type == "click" then b.attr.clickbutton.press() end
		end
		c.clicking = true
		b.scripts.PostClick(b, "LeftButton")
		c.clicking = false
		return macro
	end
	function c:Click(label, button)
		for i = #self.regions, 1, -1 do
			local r = self.regions[i]
			if r.scripts.OnClick and r.label and r.label.text == label and Mock.visible(r) and not r.disabled then
				r.scripts.OnClick(r, button or "LeftButton")
				return
			end
		end
		error("Knopf nicht sichtbar oder gesperrt: " .. label, 2)
	end
	function c:Texts()
		local out = {}
		for _, r in ipairs(self.regions) do if r.kind == "text" and r.text and r.text ~= "" and Mock.visible(r) then out[#out + 1] = r.text end end
		return table.concat(out, "\n")
	end

	c.ns = {}
	G.SuccuberDB = o.db
	for line in io.lines(DIR .. "Succuber.toc") do
		line = line:gsub("\r", "")
		if line:match("%.lua$") then
			local chunk = assert(loadfile(DIR .. line:gsub("\\", "/")))
			setfenv(chunk, G)
			chunk("Succuber", c.ns)
		end
	end
	c:Fire("ADDON_LOADED", "Succuber")
	c:Fire("PLAYER_LOGIN")
	return c
end
function Mock.Run(w, seconds, dt)
	dt = dt or .25
	for _ = 1, seconds / dt do for _, c in ipairs(w.clients) do c:Step(dt) end end
end
return Mock
