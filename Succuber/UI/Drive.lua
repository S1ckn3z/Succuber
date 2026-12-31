-- Driving: earnings and prices at the top, the queue below, the big button at the bottom.
local _, ns = ...
local T = ns.Theme
local p

local function buildRow(r)
	r.pos = T.Text(r, 18, "yellow", true, "CENTER")
	r.pos:SetPoint("LEFT", 4, 0)
	r.pos:SetWidth(22)
	r.name = T.Text(r, 16, "cream")
	r.name:SetPoint("TOPLEFT", 30, -2)
	r.name:SetWidth(136)
	r.what = T.Text(r, 12, "dim")
	r.what:SetPoint("TOPLEFT", 30, -20)
	r.what:SetWidth(136)
	r.price = T.Text(r, 16, "cream", true, "RIGHT")
	r.price:SetPoint("TOPRIGHT", -32, -2)
	r.price:SetWidth(60)
	r.stage = T.Text(r, 12, "cream", false, "RIGHT")
	r.stage:SetPoint("TOPRIGHT", -32, -20)
	r.stage:SetWidth(80)
	r.x = T.Button(r, 26, 26, "×", "ghost", function() ns.Driver.Remove(r.item, "removed") end, 20)
	r.x:SetPoint("RIGHT", -2, 0)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r:SetScript("OnClick", function(self, button) if button == "RightButton" then ns.Book.Menu(self, self.item.name) end end)
	r:SetScript("OnEnter", function(self)
		local q = self.item
		ns.Book.Tip(self, q.name, { ns.L["SVC_" .. q.svc:upper()] .. (q.count > 1 and " × " .. q.count or ""), ns.Directory.IsDriver(q.name) and ns.L.TIP_IS_DRIVER or nil })
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function drawRow(r, q)
	r.pos:SetText(q.position or "")
	r.name:SetText(q.name)
	local place = ns.Places.Exact(q.dest)
	local what = place and place.label or q.dest
	if q.svc == "food" then what = ns.L["FOOD_" .. (q.detail == "food" and "FOOD" or q.detail == "water" and "WATER" or "BOTH")] .. " × " .. q.count
	elseif q.svc == "lock" then what = ns.L.SVC_LOCK .. " × " .. q.count
	elseif q.svc == "portal" then what = ns.Places.Label(q.detail) end
	r.what:SetText(what)
	r.stage:SetText(ns.L["Q_" .. q.stage:upper()])
	T.Color(r.stage, q.stage == "arrived" and "glow" or q.stage == "paid" and "green" or "cream")
	r.price:SetText(ns.Money(q.price, true))
end

local function make(f)
	p = { f = f, rows = {} }
	local services = ns.Driver.Services()
	p.where = T.Text(f, 18, "yellow", true)
	p.where:SetPoint("TOPLEFT", 16, -12)
	p.where:SetWidth(274)
	p.title = T.Text(f, 15, "dim")
	p.title:SetPoint("TOPLEFT", 16, -46)
	p.title:SetWidth(160)
	p.digits = T.Digits(f, 40)
	p.digits:SetSize(110, 42)
	p.digits:SetPoint("TOPRIGHT", -16, -34)
	p.digits.text:ClearAllPoints()
	p.digits.text:SetPoint("RIGHT")
	p.digits.text:SetJustifyH("RIGHT")
	-- Per service: switch and price
	p.prices = {}
	for i, svc in ipairs(services) do
		local row = CreateFrame("Frame", nil, f)
		row:SetSize(282, 32)
		row:SetPoint("TOPLEFT", 12, -82 - (i - 1) * 36)
		T.Round(row, "deep", 16)
		row.toggle = T.Switch(row, function() ns.SetFor("serve", svc, not ns.GetFor("serve", svc)) end)
		row.toggle:SetPoint("LEFT", 6, 0)
		local label = T.Text(row, 16, "cream")
		label:SetPoint("LEFT", 58, 0)
		label:SetWidth(108)
		label:SetText(ns.L["SVC_" .. svc:upper()])
		local function shift(by) ns.SetFor("price", svc, math.max(ns.GOLD / 2, math.min(500 * ns.GOLD, ns.GetFor("price", svc) + by * ns.GOLD / 2))) end
		row.minus = T.Button(row, 28, 28, "–", "dark", function() shift(IsShiftKeyDown() and -10 or -1) end, 20)
		row.minus:SetPoint("LEFT", 168, 0)
		row.price = T.Text(row, 18, "yellow", true, "CENTER")
		row.price:SetPoint("LEFT", 196, 0)
		row.price:SetWidth(54)
		row.plus = T.Button(row, 28, 28, "+", "dark", function() shift(IsShiftKeyDown() and 10 or 1) end, 20)
		row.plus:SetPoint("LEFT", 250, 0)
		p.prices[svc] = row
	end
	local y = -82 - math.max(1, #services) * 36
	p.info = T.Text(f, 14, "dim")
	p.info:SetPoint("TOPLEFT", 16, y - 2)
	p.info:SetSize(274, 36)
	p.info:SetWordWrap(true)
	p.info:SetJustifyV("TOP")
	p.list = T.List(f, 282, #services > 1 and 4 or 5, 42, buildRow, drawRow)
	p.list:SetPoint("TOPLEFT", 12, y - 42)
	p.empty = CreateFrame("Frame", nil, f)
	p.empty:SetSize(282, 170)
	p.empty:SetPoint("TOPLEFT", 12, y - 48)
	T.Icon(p.empty, "seat", 80, "red"):SetPoint("TOP", 0, -6)
	p.emptyText = T.Text(p.empty, 15, "dim", false, "CENTER")
	p.emptyText:SetPoint("TOP", 0, -94)
	p.emptyText:SetSize(250, 74)
	p.emptyText:SetWordWrap(true)
	p.emptyText:SetJustifyV("TOP")
	p.main = T.Button(f, 282, 44, "", "main", function() if ns.Driver.open then ns.Driver.Close() else ns.Driver.Open() end ns.Window.Refresh() end)
	p.main:SetPoint("BOTTOMLEFT", 12, 10)
	p.last = T.Button(f, 162, 30, ns.L.BTN_LAST, "dark", function() ns.Driver.LastRide() end)
	p.last:SetPoint("BOTTOMLEFT", 12, 60)
	T.Tip(p.last, ns.L.LAST_TIP)
	p.pause = T.Button(f, 114, 30, ns.L.BTN_PAUSE, "dark", function() ns.Driver.TogglePause() end)
	p.pause:SetPoint("BOTTOMLEFT", 180, 60)
end
local function refresh()
	local D, services = ns.Driver, ns.Driver.Services()
	local missing = D.Missing()
	local can = #services > 0 and not missing
	p.list:Set(D.queue)
	p.empty:SetShown(#D.queue == 0)
	p.emptyText:SetText(missing and ns.T("DRIVE_LEARN", missing) or ns.L[not can and "DRIVE_NOCLASS" or not D.open and "DRIVE_CLOSED" or "DRIVE_WAITING"])
	local here = (D.open and D.place or ns.Places.Here())
	p.where:SetText(can and (here and ns.T("STAND_AT", here.label) or ns.L.STAND_UNKNOWN) or "")
	local earned, rides = ns.History.Today("driver")
	p.title:SetText(ns.T("TODAY_RIDES", rides))
	p.digits:Set(earned)
	for svc, row in pairs(p.prices) do
		row.toggle:Set(ns.GetFor("serve", svc))
		row.price:SetText(ns.Money(ns.GetFor("price", svc), true))
		row:SetAlpha(D.Can(svc) and 1 or .4)
	end
	local lines = {}
	if D.inside then lines[1] = ns.L.TOAST_INSIDE elseif D.noShards then lines[1] = D.ShardText() end
	for name, gold in pairs(D.owed) do lines[#lines + 1] = ns.T("OWED", name, ns.Money(gold)) end
	table.sort(lines)
	if #lines == 0 then
		local svc = services[1]
		local usual = svc and ns.Net.UsualPrice(svc)
		if usual then lines[1] = ns.T("USUAL", ns.Money(usual)) end
		if svc == "summon" and can then lines[#lines + 1] = ns.T("SHARDS", D.Shards()) end
	end
	p.info:SetText(table.concat(lines, "\n", 1, math.min(2, #lines)))
	p.main:Text(D.open and ns.L.BTN_CLOSE or ns.L.BTN_OPEN)
	p.main:Enable2(can)
	p.last:SetShown(D.open or false)
	p.pause:SetShown(D.open or false)
	p.last.on, p.pause.on = D.last, D.paused
	p.last:Paint()
	p.pause:Paint()
	ns.Window.Count(can and ns.L["STATE_" .. D.State():upper()] or "")
end
ns.Window.Page("drive", make, refresh)
ns.Listen("NEW_RIDER", function(r) if not ns.Window.IsOpen() then ns.Toast(ns.T("TOAST_NEW", r.name, ns.Money(r.price))) end end)
