-- DEVELOPMENT ONLY: records what the addon does. tools/release.py leaves this file out of the package.
-- The log is kept in SuccuberLog and saved on /reload or logout. To read it: python tools/log.py
--   /suclog           save (reloads the UI)
--   /suclog <note>    write a note to the log
local _, ns = ...
local SESSIONS, MAX = 5, 6000
local lines, missed = {}, 0
local clock = GetTimePreciseSec or GetTime
local start = clock()

local function show(v)
	v = ns.Clean(v)
	if v == nil then return "-" end
	if type(v) == "table" then return v.name or v.en or "{}" end
	return (tostring(v):gsub("[%c]", " "))
end
local function add(tag, ...)
	local out = {}
	for i = 1, select("#", ...) do out[i] = show((select(i, ...))) end
	lines[#lines + 1] = ("%9.2f %-6s %s"):format(clock() - start, tag, table.concat(out, " "))
	if #lines > MAX then
		-- Keep the start of the session, then drop the oldest lines
		local keep = {}
		for i = 1, #lines do if i <= 300 or i > 1500 then keep[#keep + 1] = lines[i] end end
		missed = missed + #lines - #keep
		wipe(lines)
		for i, l in ipairs(keep) do lines[i] = l end
		lines[301] = ("--- %d lines removed ---"):format(missed)
	end
end
ns.Log = add

-- Errors with their call stack
local guard = ns.Guard
function ns.Guard(fn, ...)
	local args, n = { ... }, select("#", ...)
	return guard(function()
		local ok, err = xpcall(function() return fn(unpack(args, 1, n)) end, function(e)
			add("ERROR", e, debugstack and debugstack(2, 12, 0) or "")
			return e
		end)
		if not ok then error(err, 0) end
	end)
end

-- Network: everything that goes out (with the game's answer) and comes in
local raw = ns.Outbox.Raw
function ns.Outbox.Raw(prefix, text, kind, target)
	local ok, result = raw(prefix, text, kind, target)
	add("OUT", prefix, kind, target, "=>", ok and result or "error: " .. show(result), text)
	return ok, result
end
ns.On("CHAT_MSG_ADDON", function(prefix, text, kind, sender, _, _, number, channel)
	if not (prefix and ns.Wire.BY_PREFIX[prefix]) then return end
	add(ns.Key(sender) == ns.Key(ns.Me()) and "ECHO" or "IN", prefix, kind, channel, number, sender, text)
end)
for _, fn in ipairs({ "JoinTemporaryChannel", "LeaveChannelByName", "InitiateTrade", "AcceptGroup" }) do
	if _G[fn] then hooksecurefunc(_G, fn, function(a) add("CALL", fn, a) end) end
end

-- Messages between the parts of the addon
local fire, SKIP = ns.Fire, { OFFERS = true, DRIVE = true, RIDE = true, TRADE_LOOK = true }
local ride, queue
function ns.Fire(msg, ...)
	if not SKIP[msg] then add("MSG", msg, ...) end
	fire(msg, ...)
	local r = ns.Rider.ride
	local now = r and table.concat({ r.svc, r.stage, show(r.reason), show(r.driver), show(r.price), "counter", show(r.counter), "paid", show(r.paid), "position", show(r.position) }, " ") or "none"
	if now ~= ride then ride = now add("RIDE", now) end
	local q = { ns.Driver.State() }
	for _, x in ipairs(ns.Driver.queue) do q[#q + 1] = x.name .. ":" .. x.stage .. ":" .. show(x.price) .. "/" .. show(x.paid) end
	now = table.concat(q, " ")
	if now ~= queue then queue = now add("TAXI", now) end
end
ns.Directory.Hear = (function(hear)
	return function(o)
		if not ns.Directory.Get(o.svc, o.name) then add("NEW", o.svc, o.name, o.net, o.state, o.price, o.placeText, o.place and "place known" or "PLACE UNKNOWN", o.told and "passed on") end
		return hear(o)
	end
end)(ns.Directory.Hear)

-- Game events a ride depends on
for _, e in ipairs({ "PARTY_INVITE_REQUEST", "GROUP_ROSTER_UPDATE", "CONFIRM_SUMMON", "CANCEL_SUMMON", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
	"TRADE_SHOW", "TRADE_CLOSED", "TRADE_MONEY_CHANGED", "TRADE_ACCEPT_UPDATE", "UI_INFO_MESSAGE", "UI_ERROR_MESSAGE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	"CHANNEL_PASSWORD_REQUEST" }) do
	ns.On(e, function(...) add("GAME", e, ...) end)
end
-- System lines only during a ride, otherwise it is just noise
ns.On("CHAT_MSG_SYSTEM", function(text) if ns.Rider.Active() or ns.Driver.open then add("GAME", "SYSTEM", text) end end)
ns.On("CHAT_MSG_CHANNEL_NOTICE", function(what, _, _, full) add("GAME", "CHANNEL", what, full) end)
for _, e in ipairs({ "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
	ns.On(e, function(unit, _, spell) if unit == "player" then add("SPELL", e:sub(16), spell, spell and ns.SpellName(spell)) end end)
end
for _, e in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
	ns.On(e, function(addon, what) if addon == ns.ADDON then add("BLOCK", e, what) ns.Print("Blocked by the game: " .. show(what)) end end)
end

-- User actions: pages, buttons, the floating taximeter
local page = ns.Window.Show
function ns.Window.Show(id)
	page(id)
	local f = ns.Window.Frame()
	add("PAGE", ns.Window.current, "left", math.floor(f:GetLeft() or -1), "bottom", math.floor(f:GetBottom() or -1), "scale", f:GetEffectiveScale())
end
local pick = ns.Book.Pick
function ns.Book.Pick(id, place) add("DEST", id, place) return pick(id, place) end
local button = ns.Theme.Button
function ns.Theme.Button(...)
	local b = button(...)
	b:HookScript("OnClick", function(self) add("CLICK", self.label:GetText()) end)
	return b
end
local refresh, plan = ns.Meter.Refresh, nil
function ns.Meter.Refresh()
	refresh()
	local b = SuccuberMeter
	local p = b and b.plan
	local now = p and table.concat({ p.act, p.rider and p.rider.name or "-", show(p.warn), p.click and "click" or show(p.macro) }, " ") or "off"
	if now ~= plan then plan = now add("BUTTON", now) end
end

-- What does this game not have?
local NEED = { "JoinTemporaryChannel", "GetChannelName", "GetChannelList", "LeaveChannelByName", "GetServerTime", "CreateFontFamily", "StaticPopup_Hide", "InitiateTrade",
	"UnitFactionGroup", "CheckInteractDistance", "C_ChatInfo.SendAddonMessage", "C_ChatInfo.RegisterAddonMessagePrefix", "C_AddOns.IsAddOnLoaded", "C_PartyInfo.InviteUnit",
	"C_PartyInfo.ConvertToRaid", "C_SummonInfo.ConfirmSummon", "C_Map.SetUserWaypoint", "C_Map.GetWorldPosFromMapPos", "CreateVector2D",
	"C_Spell.GetSpellName", "C_SpellBook.IsSpellKnown", "C_Item.GetItemCount",
	"C_FriendList.GetFriendInfoByIndex", "MenuUtil.CreateContextMenu", "TradeFrameTradeButton", "WorldMapFrame", "AddonCompartmentFrame" }
local function missing()
	local out = {}
	for _, path in ipairs(NEED) do
		local v = _G
		for part in path:gmatch("[^.]+") do v = type(v) == "table" and v[part] or nil end
		if v == nil then out[#out + 1] = path end
	end
	return #out > 0 and table.concat(out, ", ") or "nothing"
end
ns.On("ADDON_LOADED", function(name)
	if name ~= ns.ADDON then return end
	SuccuberLog = type(SuccuberLog) == "table" and SuccuberLog or {}
	table.insert(SuccuberLog, { at = date("%Y-%m-%d %H:%M:%S"), lines = lines })
	while #SuccuberLog > SESSIONS do table.remove(SuccuberLog, 1) end
end)
local last
ns.Listen("READY", function()
	local version, build = GetBuildInfo()
	add("START", ns.VERSION, version, build, ns.locale, ns.Me(), ns.class, ns.faction, "services:", table.concat(ns.Driver.Services(), ","), "missing spell:", ns.Driver.Missing() or "none")
	add("START", "missing in the game:", missing())
	add("START", "screen", UIParent:GetWidth(), "x", UIParent:GetHeight(), "scale", UIParent:GetEffectiveScale(), "trial account", ns.Outbox.Restricted(),
		"Wuber", ns.Call(C_AddOns and C_AddOns.IsAddOnLoaded, "Wuber"))
	for k, v in pairs(ns.db.settings) do if type(v) ~= "table" then add("START", "setting", k, v) end end
	ns.Print("Development version, the log is running. /suclog saves, /suclog <note> adds a note.")
	ns.Every(5, function()
		local names = {}
		local r = { pcall(GetChannelList) }
		for i = 3, #r, 3 do names[#names + 1] = show(r[i - 1]) .. "." .. show(r[i]) end
		local now = ns.Channels.Status() .. " offers=" .. ns.Directory.OpenCount() .. " list: " .. table.concat(names, " ")
		if now ~= last then last = now add("STATE", now) end
	end)
end)

SLASH_SUCCUBERLOG1 = "/suclog"
SlashCmdList.SUCCUBERLOG = function(note)
	if note and note:match("%S") then
		add("NOTE", note)
		return ns.Print("Noted: " .. note)
	end
	add("NOTE", "saved")
	ReloadUI()
end
