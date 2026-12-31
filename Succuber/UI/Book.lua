-- Booking: destination and offers at the top (or the state of the ride), the order sheet with the one big button at the bottom.
local _, ns = ...
local T = ns.Theme
local Book = {}
ns.Book = Book
local PAGE = { ride = { "summon" }, services = { "portal", "food", "lock" } }
local pages = {}
local STATE_COLOR = { open = "green", busy = "yellow", paused = "dim" }

-- ===== Right-click menu
StaticPopupDialogs.SUCCUBER_NOTE = {
	text = "%s", button1 = OKAY, button2 = CANCEL, hasEditBox = true, timeout = 0, whileDead = true, hideOnEscape = true,
	OnShow = function(self, name)
		local e = self.EditBox or self.editBox
		e:SetText(ns.Block.Note(name or self.data) or "")
	end,
	OnAccept = function(self, name) ns.Block.Note(name, (self.EditBox or self.editBox):GetText():sub(1, 120)) ns.Fire("BLOCK") end,
}
function Book.Menu(owner, name)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
	local key = ns.Key(name)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(name)
		root:CreateButton(ns.db.fav[key] and ns.L.MENU_UNFAV or ns.L.MENU_FAV, function() ns.db.fav[key] = not ns.db.fav[key] and name or nil ns.Fire("OFFERS") end)
		root:CreateButton(ns.L.MENU_NOTE, function() StaticPopup_Show("SUCCUBER_NOTE", ns.T("NOTE_FOR", name), nil, name) end)
		root:CreateButton(ns.L.MENU_WHISPER, function() ns.PrepareWhisper(name, "") end)
		root:CreateButton(ns.Block.Is(name) and ns.L.MENU_UNBLOCK or ns.L.MENU_BLOCK, function() ns.Block.Set(name, not ns.Block.Is(name) and "manual" or nil) end)
	end)
end
function Book.Tip(owner, name, lines)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(name, 1, .82, 0)
	for _, l in ipairs(lines) do GameTooltip:AddLine(l, 1, .91, .72, true) end
	local note = ns.Block.Note(name)
	if note then GameTooltip:AddLine(note, 1, .5, .4, true) end
	GameTooltip:AddLine(ns.L.TIP_RIGHTCLICK, .6, .6, .6)
	GameTooltip:Show()
end

-- Set a marker on the map
function Book.Waypoint(o)
	if not (o and o.map and o.x) then return end
	if ns.Call(C_Map.CanSetUserWaypointOnMap, o.map) and UiMapPoint then
		ns.Call(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(o.map, o.x, o.y))
		ns.Call(C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint, true)
		ns.Print(ns.T("WAYPOINT_SET", o.place and o.place.label or o.placeText))
	end
end

local function options(p)
	local o = { svc = p.svc, count = 1 }
	if p.svc == "portal" then o.detail = p.want and p.want.id
	elseif p.svc == "food" then o.detail, o.count = p.what, p.count * (p.what == "both" and 2 or 1)
	elseif p.svc == "lock" then o.count = p.count end
	return o
end
local function call(p)
	local ok, why = ns.Rider.Book(p.want, p.sel, options(p))
	if not ok and why == "trial" and p.sel then
		-- Trial accounts may not send addon messages: prepare a whisper.
		local o = ns.Directory.Get(p.svc, p.sel)
		if o then ns.PrepareWhisper(o.name, ns.T("TRIAL_WHISPER", p.want and p.want.en or o.placeText, ns.Money(o.price, true))) end
	end
	if not ok and not ns.Rider.ride then ns.Toast(ns.L["FAIL_" .. (why or "none"):upper()]) end
end

-- ===== Order sheet
local STEPS = { summon = { "asking", "accepted", "grouped", "summoning", "arrived" }, portal = { "asking", "accepted", "grouped", "arrived" },
	food = { "asking", "accepted", "arrived" }, lock = { "asking", "accepted", "arrived" } }
local LEVEL = { asking = 1, counter = 1, accepted = 2, invited = 2, grouped = 3, summoning = 4, popup = 4, arrived = 5, done = 9 }

-- Meeting point, with walking time if possible
local function spot(o)
	local where, walk = o.place and o.place.label or o.placeText, o.svc ~= "summon" and ns.Places.WalkText(o.walk)
	return walk and where .. ", " .. walk or where
end
local function meter(p)
	local r = ns.Rider.ride
	if r and PAGE[p.id][1] ~= r.svc and p.id == "ride" then r = nil end
	if r and p.id == "services" and r.svc == "summon" then r = nil end
	p.ride = r
	local offer = not r and p.sel and ns.Directory.Get(p.svc, p.sel) or r and r.offer
	local o = options(p)
	local main, mainOn = ns.L.BTN_CALL, true
	local sub
	p.sosBtn:SetShown(not r and p.id == "ride")
	p.second:SetShown(r ~= nil)
	p.sheet:SetHeight(r and 206 or 134)
	p.sub:SetHeight(r and 74 or 36)
	p.main:SetWidth(not r and p.id == "ride" and 200 or 282)
	p.digits:SetShown(true)
	if not r then
		p.title:SetText(offer and offer.name or ns.L.METER_IDLE)
		p.digits:Set(offer and offer.price * o.count or 0, not offer)
		p.digits:SetShown(offer ~= nil)
		if offer then
			local price = o.count > 1 and ns.T("PER_PIECE", ns.Money(offer.price), o.count) or ns.L[p.svc == "summon" and "PAY_AFTER" or "PAY_MEET"]
			local where = offer.place and offer.place.label or offer.placeText
			sub = price .. (p.svc ~= "summon" and where ~= "" and "\n" .. ns.T("MEET_AT", spot(offer)) or "")
			if offer.price * o.count > (ns.Call(GetMoney) or 0) then sub, mainOn = ns.L.FAIL_GOLD, false end
		else
			sub, mainOn = p.svc == "summon" and ns.L.PICK_FIRST or "", false
		end
		p.act = function() call(p) end
		if ns.Rider.Active() then mainOn, sub = false, ns.L.FAIL_ACTIVE end
	else
		p.title:SetText(r.driver or "")
		p.digits:Set(ns.Rider.Active() and math.max(0, r.price - r.paid) or r.paid)
		p.second:Text(ns.L.BTN_CANCEL)
		p.undo = ns.Rider.Cancel
		local t = ns.Trade.now
		local trading = t and not t.closed and ns.Key(t.name) == ns.Key(r.driver)
		local due = ns.Rider.Due()
		sub = ns.L["RIDE_" .. (r.svc ~= "summon" and r.stage == "accepted" and "meet" or r.stage):upper()]
		if r.position and (r.stage == "accepted" or r.stage == "grouped") then sub = sub .. "\n" .. ns.T("QUEUE_POS", r.position) end
		if r.stage == "counter" then
			p.digits:Set(r.counter)
			sub, main = ns.L.RIDE_COUNTER, ns.T("BTN_COUNTER", ns.Money(r.counter))
			p.act = ns.Rider.TakeCounter
			p.second:Text(ns.L.BTN_NEXT)
			p.undo = ns.Rider.DeclineCounter
		elseif r.stage == "failed" then
			sub, main = ns.L["FAIL_" .. (r.reason or "nobody"):upper()], ns.L.BTN_AGAIN
			p.act = function() ns.Rider.Dismiss() call(p) end
			p.second:Text(ns.L.BTN_BACK)
			p.undo = ns.Rider.Dismiss
		elseif r.stage == "done" then
			local fav = ns.db.fav[ns.Key(r.driver)]
			main = ns.L.BTN_BACK
			p.act = ns.Rider.Dismiss
			p.second:Text(fav and ns.L.MENU_UNFAV or ns.L.MENU_FAV)
			p.undo = function() ns.db.fav[ns.Key(r.driver)] = not fav and r.driver or nil ns.Fire("OFFERS") end
		elseif trading and due > 0 then
			local full = (t.gave or 0) >= due
			-- In this game only the player may put gold into the trade window.
			main, mainOn = full and ns.L.BTN_NOW_TRADE or ns.T("BTN_ENTER", ns.Money(due)), false
			if not full then sub = ns.T("TRADE_HOW", ns.Money(due)) end
		elseif r.stage == "popup" then
			main = ns.L.BTN_ACCEPT
			p.act = ns.Rider.AcceptSummon
			mainOn = not r.confirmed
		elseif r.stage == "arrived" or r.svc == "portal" and r.stage == "grouped" then
			main = ns.L.BTN_TRADE
			p.act = function()
				local unit = ns.UnitOf(r.driver)
				if unit then ns.Call(InitiateTrade, unit) end
			end
		elseif r.svc ~= "summon" and r.stage ~= "asking" and r.offer and r.offer.x then
			main = ns.L.BTN_WAYPOINT
			p.act = function() Book.Waypoint(r.offer) end
		else
			main, mainOn = ns.L.BTN_WAIT, false
		end
	end
	p.sub:SetText(sub)
	p.main:Text(main)
	p.main:Enable2(mainOn)
end

-- ===== List and state of the ride
local function buildRow(r)
	r.heart = T.Icon(r, "heart", 13, "glow")
	r.heart:SetPoint("TOPLEFT", 12, -10)
	r.name = T.Text(r, 18, "cream")
	r.name:SetWidth(170)
	r.place = T.Text(r, 14, "dim")
	r.place:SetPoint("TOPLEFT", 12, -28)
	r.place:SetWidth(160)
	r.price = T.Text(r, 20, "cream", true, "RIGHT")
	r.price:SetPoint("TOPRIGHT", -12, -4)
	r.price:SetWidth(76)
	r.state = T.Text(r, 14, "green", false, "RIGHT")
	r.state:SetPoint("TOPRIGHT", -12, -28)
	r.state:SetWidth(94)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function drawRow(p, r, o)
	local on, fav = p.sel == o.key, ns.db.fav[o.key] ~= nil
	T.Color(r.bg, on and "yellow" or "deep")
	r.heart:SetShown(fav)
	r.name:ClearAllPoints()
	r.name:SetPoint("TOPLEFT", fav and 29 or 12, -5)
	r.name:SetText(o.name)
	T.Color(r.name, on and "ink" or "cream")
	r.place:SetText(spot(o))
	T.Color(r.place, on and "ink" or "dim")
	r.state:SetText(o.queue > 0 and ns.T("N_WAITING", o.queue) or ns.L["STATE_" .. o.state:upper()])
	T.Color(r.state, on and "ink" or STATE_COLOR[o.state])
	r.price:SetText(ns.Money(o.price))
	T.Color(r.price, on and "ink" or "cream")
	r:SetScript("OnClick", function(self, button)
		if button == "RightButton" then return Book.Menu(self, o.name) end
		p.sel = o.key
		Book.Refresh(p)
	end)
	r:SetScript("OnEnter", function(self)
		Book.Tip(self, o.name, { ns.T("TIP_SEEN", math.max(0, math.floor((GetTime() - o.at) / 60))), ns.L[o.net == "own" and "TIP_OWN" or "TIP_OPEN"], o.told and ns.L.TIP_TOLD or nil })
	end)
end
local function progress(p)
	local r = p.ride
	p.prog:SetShown(r ~= nil)
	p.left:SetShown(r == nil)
	if not r then return end
	local steps, at = STEPS[r.svc], LEVEL[r.stage] or 0
	if r.stage == "failed" then at = 0 end
	p.prog.taxi:ClearAllPoints()
	p.prog.taxi:SetShown(at > 0 and r.stage ~= "done")
	for i, s in ipairs(p.prog.steps) do
		local id = steps[i]
		s:SetShown(id ~= nil)
		if id then
			local lv = LEVEL[id]
			local state = r.stage == "done" and "past" or lv < at and "past" or lv == at and "now" or "next"
			T.Color(s.box, state == "past" and "yellow" or state == "now" and "glow" or "deep")
			s.line:SetShown(steps[i + 1] ~= nil)
			T.Color(s.line, state == "past" and "yellow" or "deep")
			s.box:SetShown(state ~= "now")
			if state == "now" then p.prog.taxi:SetPoint("CENTER", s, "LEFT", 15, 0) end
			s.text:SetText(ns.L["STEP_" .. (r.svc ~= "summon" and id == "arrived" and "pay" or id):upper()])
			T.Color(s.text, state == "next" and "dim" or "cream")
		end
	end
	p.prog.head:SetText(r.want and r.want.label or r.offer and ns.L["SVC_" .. r.svc:upper()] or "")
	p.prog.time:SetText(("%d:%02d"):format(math.floor((GetTime() - r.started) / 60), (GetTime() - r.started) % 60))
	p.prog.time:SetShown(ns.Rider.Active() ~= nil)
end

function Book.Refresh(p)
	p = p or pages[ns.Window.current]
	if not p then return end
	local want = p.want
	local offers, n = ns.Directory.List(p.svc, want, ns.Get("maxFare"))
	if p.sel and not ns.Directory.Get(p.svc, p.sel) then p.sel = nil end
	if not p.sel and offers[1] and offers[1].state ~= "paused" and (want or p.svc ~= "summon") then p.sel = offers[1].key end
	p.list:Set(offers)
	local empty = #offers == 0
	p.empty:SetShown(empty)
	p.emptyText:SetText(not ns.Channels.Ready("own") and not ns.Channels.Ready("open") and ns.L.EMPTY_CONNECT
		or p.svc == "summon" and ns.Directory.OpenCount() == 0 and ns.Channels.Searching() and ns.L.EMPTY_SEARCH or ns.L["EMPTY_" .. p.svc:upper()])
	local head = ns.T("COUNT", n.total, n.open)
	if n.hidden > 0 then head = head .. ", " .. ns.T("COUNT_HIDDEN", n.hidden, ns.Money(ns.Get("maxFare"))) end
	p.head:SetText(empty and n.hidden == 0 and "" or head)
	ns.Window.Count("")
	if p.chips then
		for svc, b in pairs(p.chips) do b.on = svc == p.svc b:Paint() end
		for svc, row in pairs(p.rows) do row:SetShown(svc == p.svc) end
		for id, b in pairs(p.cities) do b.on = p.want and p.want.id == id b:Paint() end
		for id, b in pairs(p.foods) do b.on = p.what == id b:Paint() end
		for _, c in ipairs(p.counts) do c:SetText(p.count) end
	end
	meter(p)
	progress(p)
end
function Book.Open(svc, key)
	ns.Window.Show(svc == "summon" and "ride" or "services")
	local p = pages[ns.Window.current]
	p.svc, p.sel, p.want = svc, key, nil
	Book.Refresh(p)
end
function Book.Pick(id, place)
	local p = pages[id]
	if not p then return end
	p.want, p.sel = place, nil
	p.list.offset = 0
	if p.edit then p.edit:SetText(place and place.label or "") p.edit:ClearFocus() p.suggest:Hide() end
	Book.Refresh(p)
end

local function stepper(p, parent, x)
	local minus = T.Button(parent, 30, 30, "–", "dark", function() p.count = math.max(1, p.count - 1) Book.Refresh(p) end)
	minus:SetPoint("LEFT", x, 0)
	local n = T.Text(parent, 18, "cream", true, "CENTER")
	n:SetPoint("LEFT", x + 30, 0)
	n:SetWidth(28)
	table.insert(p.counts, n)
	local plus = T.Button(parent, 30, 30, "+", "dark", function() p.count = math.min(20, p.count + 1) Book.Refresh(p) end)
	plus:SetPoint("LEFT", x + 58, 0)
end

local WIDE = 282 -- usable width of the screen
local function make(id, f)
	local p = { id = id, svc = PAGE[id][1], count = 1, what = "both", counts = {} }
	pages[id] = p
	p.left = CreateFrame("Frame", nil, f)
	p.left:SetAllPoints()
	local top, rows = -74, 5
	if id == "ride" then
		p.edit = T.Edit(p.left, WIDE, 38, ns.L.WHERE_TO)
		p.edit:SetPoint("TOPLEFT", 12, -12)
	else
		top, rows, p.chips, p.rows, p.cities, p.foods = -106, 4, {}, {}, {}, {}
		for i, svc in ipairs(PAGE.services) do
			local b = T.Button(p.left, 90, 32, ns.L["SVC_" .. svc:upper()], "dark", function() p.svc, p.sel, p.want = svc, nil, nil Book.Refresh(p) end, 14)
			b:SetPoint("TOPLEFT", 12 + (i - 1) * 96, -12)
			p.chips[svc] = b
			local row = CreateFrame("Frame", nil, p.left)
			row:SetSize(WIDE, 30)
			row:SetPoint("TOPLEFT", 12, -50)
			p.rows[svc] = row
		end
		local i = 0
		for _, city in ipairs(ns.PlaceData) do
			if ns.PORTALS[city.id] and city.side == ns.faction then
				local b = T.Button(p.rows.portal, 90, 30, city.label, "dark", function() p.want = p.want ~= city and city or nil p.sel = nil Book.Refresh(p) end, 13)
				b:SetPoint("LEFT", i * 96, 0)
				p.cities[city.id] = b
				i = i + 1
			end
		end
		for k, what in ipairs({ "both", "food", "water" }) do
			local b = T.Button(p.rows.food, 60, 30, ns.L["FOOD_" .. what:upper()], "dark", function() p.what = what Book.Refresh(p) end, 14)
			b:SetPoint("LEFT", (k - 1) * 63, 0)
			p.foods[what] = b
		end
		stepper(p, p.rows.food, 194)
		local boxes = T.Text(p.rows.lock, 16, "cream")
		boxes:SetPoint("LEFT", 4, 0)
		boxes:SetText(ns.L.HOW_MANY_BOXES)
		stepper(p, p.rows.lock, 194)
	end
	p.head = T.Text(p.left, 14, "dim")
	p.head:SetPoint("TOPLEFT", 16, top + 20)
	p.head:SetWidth(WIDE - 8)
	p.list = T.List(p.left, WIDE, rows, 54, buildRow, function(r, o) drawRow(p, r, o) end)
	p.list:SetPoint("TOPLEFT", 12, top)
	p.empty = CreateFrame("Frame", nil, p.left)
	p.empty:SetSize(WIDE, 200)
	p.empty:SetPoint("TOPLEFT", 12, top - 14)
	T.Icon(p.empty, "stand", 100, "red"):SetPoint("TOP", 0, -8)
	p.emptyText = T.Text(p.empty, 16, "dim", false, "CENTER")
	p.emptyText:SetPoint("TOP", 0, -118)
	p.emptyText:SetSize(250, 64)
	p.emptyText:SetWordWrap(true)
	p.emptyText:SetJustifyV("TOP")

	-- Destination picker: lies over the list, scrolls with the mouse wheel. Without input, places with free drivers are on top.
	if p.edit then
		local s = CreateFrame("Frame", nil, p.left)
		p.suggest = s
		s:SetSize(WIDE, 288)
		s:SetPoint("TOPLEFT", 12, -54)
		s:SetFrameLevel(p.left:GetFrameLevel() + 20)
		s:EnableMouse(true)
		T.Round(s, "night", 14)
		s.list = T.List(s, WIDE - 18, 8, 35, function(r)
			r.name = T.Text(r, 16, "cream")
			r.name:SetPoint("LEFT", 12, 0)
			r.name:SetWidth(142)
			r.side = T.Text(r, 14, "dim", false, "RIGHT")
			r.side:SetPoint("RIGHT", -10, 0)
			r.side:SetWidth(100)
			r:SetScript("OnEnter", function(self) T.Color(self.bg, "red") end)
			r:SetScript("OnLeave", function(self) T.Color(self.bg, "deep") end)
			r:SetScript("OnClick", function(self) ns.Guard(Book.Pick, id, self.item.place) end)
		end, function(r, item)
			r.name:SetText(item.place.label)
			r.side:SetText(item.free > 0 and ns.T("PLACE_FREE", item.free) .. "  " .. ns.Money(item.price) or ns.L["KIND_" .. item.place.kind:upper()])
			T.Color(r.side, item.free > 0 and "green" or "dim")
		end)
		s.list:SetPoint("TOPLEFT", 4, -6)
		s:EnableMouseWheel(true) -- do not move the list behind it, even at the edge
		s:SetScript("OnMouseWheel", function(_, delta) s.list:Roll(delta) end)
		s:SetScript("OnShow", function() p.list:Hide() end)
		s:SetScript("OnHide", function() p.list:Show() end)
		s:Hide()
		local function suggest()
			local typed, items = p.edit:GetText() or "", {}
			for i, place in ipairs(ns.Places.Search(typed, 999)) do
				local free, price = ns.Directory.Free(place, ns.Get("maxFare"))
				items[i] = { place = place, free = free, price = price, at = i }
			end
			if typed == "" then
				-- first places with free drivers, then their zones, then the rest
				for _, x in ipairs(items) do x.group = x.free == 0 and 3 or x.place.kind == "zone" and 2 or 1 end
				table.sort(items, function(a, b)
					if a.group ~= b.group then return a.group < b.group end
					if a.free ~= b.free then return a.free > b.free end
					return a.at < b.at
				end)
			end
			s.list.offset = 0
			s.list:Set(items)
			s:SetShown(p.edit:HasFocus() and #items > 0)
		end
		p.edit:SetScript("OnTextChanged", function(self, user)
			self.hint:SetShown(self:GetText() == "")
			if not user then return end
			if self:GetText() == "" then p.want, p.sel = nil, nil Book.Refresh(p) end
			suggest()
		end)
		p.edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() suggest() end)
		p.edit:SetScript("OnEditFocusLost", function() s:Hide() end)
		p.edit:SetScript("OnEnterPressed", function(self)
			local first = self:GetText() ~= "" and s.list.items[1]
			if first then Book.Pick(id, first.place) else self:ClearFocus() end
		end)
		p.edit.keep = s
	end

	-- State of the ride
	p.prog = CreateFrame("Frame", nil, f)
	p.prog:SetSize(WIDE, 280)
	p.prog:SetPoint("TOPLEFT", 12, -10)
	p.prog.head = T.Text(p.prog, 24, "yellow", true)
	p.prog.head:SetPoint("TOPLEFT", 4, -4)
	p.prog.head:SetWidth(210)
	p.prog.time = T.Text(p.prog, 20, "dim", false, "RIGHT")
	p.prog.time:SetPoint("TOPRIGHT", -4, -6)
	p.prog.time:SetWidth(60)
	p.prog.steps = {}
	for i = 1, 5 do
		local s = CreateFrame("Frame", nil, p.prog)
		s:SetSize(WIDE, 40)
		s:SetPoint("TOPLEFT", 4, -42 - (i - 1) * 45)
		s.line = T.Fill(s, "deep", "BORDER")
		s.line:SetSize(4, 28)
		s.line:SetPoint("TOPLEFT", 13, -28)
		local dot = CreateFrame("Frame", nil, s)
		dot:SetSize(18, 18)
		dot:SetPoint("LEFT", 6, 0)
		s.box = T.Round(dot, "deep", 9)
		s.text = T.Text(s, 18, "cream")
		s.text:SetPoint("LEFT", 42, 0)
		s.text:SetWidth(232)
		p.prog.steps[i] = s
	end
	-- The taxi stands at the current step.
	p.prog.taxi = CreateFrame("Frame", nil, p.prog)
	p.prog.taxi:SetSize(34, 34)
	p.prog.taxi:SetFrameLevel(p.prog:GetFrameLevel() + 5)
	T.Icon(p.prog.taxi, "taxi", 34):SetPoint("CENTER")

	-- Order sheet
	local m = CreateFrame("Frame", nil, f)
	p.sheet = m
	m:SetPoint("BOTTOMLEFT")
	m:SetPoint("BOTTOMRIGHT")
	m:SetHeight(134)
	T.Round(m, "night", 18, nil, true)
	p.title = T.Text(m, 19, "cream")
	p.title:SetPoint("TOPLEFT", 16, -12)
	p.title:SetWidth(170)
	p.digits = T.Digits(m, 38)
	p.digits:SetSize(90, 40)
	p.digits:SetPoint("TOPRIGHT", -16, -4)
	p.digits.text:ClearAllPoints()
	p.digits.text:SetPoint("RIGHT")
	p.digits.text:SetJustifyH("RIGHT")
	p.sub = T.Text(m, 15, "cream")
	p.sub:SetPoint("TOPLEFT", 16, -40)
	p.sub:SetSize(274, 36)
	p.sub:SetWordWrap(true)
	p.sub:SetJustifyV("TOP")
	p.main = T.Button(m, WIDE, 44, "", "main", function() p.act() Book.Refresh(p) end)
	p.main:SetPoint("BOTTOMRIGHT", -12, 10)
	p.second = T.Button(m, WIDE, 30, "", "soft", function() p.undo() Book.Refresh(p) end)
	p.second:SetPoint("BOTTOMRIGHT", -12, 60)
	p.sosBtn = T.Button(m, 74, 44, "SOS", "soft", function()
		local ok, why = ns.Rider.Sos(p.edit and p.want and p.want.en or "")
		if not ok and not ns.Rider.ride then ns.Toast(ns.L["FAIL_" .. (why or "none"):upper()]) end
	end)
	p.sosBtn:SetPoint("BOTTOMLEFT", 12, 10)
	T.Tip(p.sosBtn, ns.L.SOS_TIP)
	p.act, p.undo = function() end, function() end
end
ns.Window.Page("ride", function(f) make("ride", f) end, function() Book.Refresh(pages.ride) end)
ns.Window.Page("services", function(f) make("services", f) end, function() Book.Refresh(pages.services) end)

-- Messages in case the window is closed
ns.Listen("RIDE", function(r)
	if not r or ns.Window.IsOpen() then return end
	if r.stage == "counter" then ns.Toast(ns.T("TOAST_COUNTER", r.driver, ns.Money(r.counter)), ns.L.BTN_YES, ns.Rider.TakeCounter)
	elseif r.stage == "popup" then ns.Toast(ns.L.RIDE_POPUP, ns.L.BTN_ACCEPT, ns.Rider.AcceptSummon)
	elseif r.stage == "accepted" or r.stage == "arrived" then ns.Toast(ns.L["RIDE_" .. (r.svc ~= "summon" and "meet" or r.stage):upper()])
	elseif r.stage == "failed" then ns.Toast(ns.L["FAIL_" .. (r.reason or "nobody"):upper()], ns.L.BTN_SHOW, function() ns.Window.Show("ride") end) end
end)
ns.Listen("PAY_REMINDER", function(r) ns.Toast(ns.T("TOAST_PAY", r.driver, ns.Money(ns.Rider.Due()))) end)
