-- Handel: merkt sich, wer wie viel Gold gibt, und meldet erst, wenn der Handel wirklich durch ist.
local _, ns = ...
local Trade = {}
ns.Trade = Trade

local function look()
	local t = Trade.now
	if not t then return end
	local got, gave = ns.Call(GetTargetTradeMoney), ns.Call(GetPlayerTradeMoney)
	-- Beim Schließen meldet das Spiel oft schon 0. Der letzte echte Betrag zählt.
	if not t.closed then t.got, t.gave = got or t.got, gave or t.gave end
	ns.Fire("TRADE_LOOK", t)
end
local function done()
	local t = Trade.now
	if not t or t.done then return end
	t.done = true
	Trade.now = nil
	ns.Fire("TRADED", t.name, t.got, t.gave)
	ns.Fire("TRADE_LOOK")
end
ns.On("TRADE_SHOW", function()
	Trade.now = { name = ns.UnitFull("NPC") or "", got = 0, gave = 0, purse = ns.Call(GetMoney) or 0 }
	look()
	ns.Fire("TRADE_OPEN", Trade.now)
end)
for _, e in ipairs({ "TRADE_MONEY_CHANGED", "PLAYER_TRADE_MONEY", "TRADE_ACCEPT_UPDATE", "TRADE_UPDATE" }) do
	ns.On(e, function(mine, theirs)
		if e == "TRADE_ACCEPT_UPDATE" and Trade.now then Trade.now.mine, Trade.now.theirs = mine, theirs end
		look()
	end)
end
ns.On("TRADE_CLOSED", function()
	local t = Trade.now
	if not t or t.closed then return end
	t.closed = true
	ns.After(3, function()
		if Trade.now == t then
			Trade.now = nil
			ns.Fire("TRADE_LOOK")
		end
	end)
end)
ns.On("UI_INFO_MESSAGE", function(_, msg)
	if msg and msg == ERR_TRADE_COMPLETE then done() end
end)
-- Rückfallebene: Der Geldbeutel hat sich genau um den Handelsbetrag geändert.
ns.On("PLAYER_MONEY", function()
	local t = Trade.now
	if t and t.closed and (t.got > 0 or t.gave > 0) and (ns.Call(GetMoney) or 0) - t.purse == t.got - t.gave then done() end
end)
