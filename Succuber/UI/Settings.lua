-- Einstellungen in drei Reitern: als Fahrgast, als Fahrer und wie die App aussieht.
local _, ns = ...
local T = ns.Theme
local rows = {}
local G = ns.GOLD
local RIDER = {
	{ "RIDER" }, { "maxFare", step = G, min = G, max = 500 * G, show = ns.Money }, { "autoNext" }, { "acceptInvite" }, { "payReminder" }, { "near" },
}
local DRIVER = {
	{ "DRIVER" }, { "reserve", step = 1, min = 0, max = 30 }, { "maxQueue", step = 1, min = 1, max = 30 },
	{ "share", step = 5, min = 0, max = 45, show = function(v) return v .. " %" end }, { "friendsFree" }, { "friendsFirst" },
	{ "pauseInside" }, { "chatRead" }, { "greet" },
}
local APP = {
	{ "LOOK" }, { "scale", step = 5, min = 70, max = 140, show = function(v) return v .. " %" end }, { "motion" }, { "minimap" }, { "mapPins" },
	{ "SOUND" }, { "soundOn" }, { "sound", pick = true },
}
local function shift(o, by)
	if o.pick then
		local at = 1
		for i, s in ipairs(ns.SOUNDS) do if s[1] == ns.Get("sound") then at = i end end
		ns.Set("sound", ns.SOUNDS[(at - 1 + by) % #ns.SOUNDS + 1][1])
		return ns.Sound(true)
	end
	if IsShiftKeyDown() then by = by * 5 end
	ns.Set(o[1], math.max(o.min, math.min(o.max, ns.Get(o[1]) + by * o.step)))
end
local function column(f, list)
	local y = 0
	for _, o in ipairs(list) do
		local key = o[1]
		if key == key:upper() then
			if y < 0 then y = y - 8 end
			local t = T.Text(f, 19, "yellow", true)
			t:SetPoint("TOPLEFT", 16, y)
			t:SetText(ns.L["SET_" .. key])
			y = y - 28
		else
			local hit = CreateFrame("Frame", nil, f)
			hit:SetPoint("TOPLEFT", 12, y)
			hit:SetSize(282, 30)
			hit:EnableMouse(true)
			T.Tip(hit, ns.L["TIP_" .. key])
			local t = T.Text(hit, 16, "cream")
			t:SetPoint("LEFT", 4, 0)
			t:SetWidth(166)
			t:SetText(ns.L["OPT_" .. key])
			if o.step or o.pick then
				local a = T.Button(hit, 26, 26, "–", "dark", function() shift(o, -1) end, 18)
				a:SetPoint("RIGHT", -82, 0)
				local v = T.Text(hit, 16, "yellow", true, "CENTER")
				v:SetPoint("RIGHT", -26, 0)
				v:SetWidth(56)
				local b = T.Button(hit, 26, 26, "+", "dark", function() shift(o, 1) end, 18)
				b:SetPoint("RIGHT")
				rows[#rows + 1] = function() v:SetText(o.pick and ns.L["SOUND_" .. ns.Get(key):upper()] or o.show and o.show(ns.Get(key)) or ns.Get(key)) end
			else
				local b = T.Switch(hit, function() ns.Set(key, not ns.Get(key)) end)
				b:SetPoint("RIGHT")
				rows[#rows + 1] = function() b:Set(ns.Get(key)) end
			end
			y = y - 33
		end
	end
	return y
end

-- Kopierbarer Fehlerbericht: Version, Netz und letzte Fehler, keine Namen anderer Spieler.
function ns.Report()
	local _, build = GetBuildInfo()
	local lines = { "Succuber " .. ns.VERSION, "Build " .. tostring(build) .. " " .. ns.locale .. " " .. tostring(ns.class) .. " " .. tostring(ns.faction),
		"own=" .. tostring(ns.Channels.Ready("own")) .. " open=" .. tostring(ns.Channels.Ready("open")) .. " offers=" .. ns.Directory.OpenCount(),
		ns.Channels.Status(),
		"ride=" .. (ns.Rider.ride and ns.Rider.ride.stage or "-") .. " drive=" .. ns.Driver.State() .. " queue=" .. #ns.Driver.queue }
	for _, e in ipairs(ns.errors) do lines[#lines + 1] = "! " .. e end
	local r = ns.reportFrame
	if not r then
		r = CreateFrame("Frame", "SuccuberReport", UIParent)
		r:SetSize(520, 260)
		r:SetPoint("CENTER")
		r:SetFrameStrata("FULLSCREEN_DIALOG")
		r:EnableMouse(true)
		T.Fill(r, "yellow"):SetAllPoints()
		local bg = T.Fill(r, "night", "BORDER")
		bg:SetPoint("TOPLEFT", 4, -40)
		bg:SetPoint("BOTTOMRIGHT", -4, 4)
		local t = T.Text(r, 18, "ink", true)
		t:SetPoint("TOPLEFT", 12, -10)
		t:SetText(ns.L.REPORT_COPY)
		T.Button(r, 30, 30, "×", "mark", function() r:Hide() end):SetPoint("TOPRIGHT", -4, -5)
		r.edit = CreateFrame("EditBox", nil, r)
		r.edit:SetMultiLine(true)
		r.edit:SetAutoFocus(false)
		r.edit:SetFontObject(ChatFontNormal)
		r.edit:SetPoint("TOPLEFT", 14, -50)
		r.edit:SetSize(490, 200)
		r.edit:SetScript("OnEscapePressed", function() r:Hide() end)
		tinsert(UISpecialFrames, "SuccuberReport")
		ns.reportFrame = r
	end
	r.edit:SetText(table.concat(lines, "\n"))
	r:Show()
	r.edit:SetFocus()
	r.edit:HighlightText()
	return table.concat(lines, "\n")
end

local seg, at = {}, "RIDER"
ns.Window.Page("settings", function(f)
	for i, id in ipairs({ "RIDER", "DRIVER", "APP" }) do
		local b = T.Button(f, 90, 32, ns.L["SEG_" .. id], "dark", function() at = id ns.Window.Refresh() end)
		b:SetPoint("TOPLEFT", 12 + (i - 1) * 96, -12)
		b.page = CreateFrame("Frame", nil, f)
		b.page:SetPoint("TOPLEFT", 0, -56)
		b.page:SetPoint("BOTTOMRIGHT")
		seg[id] = b
	end
	column(seg.RIDER.page, RIDER)
	-- Eigene Begrüßung mit Vorschau
	local own = seg.DRIVER.page
	local top = column(own, DRIVER) - 4
	local e = T.Edit(own, 282, 32, ns.L.GREET_HINT, 14, 160)
	e:SetPoint("TOPLEFT", 12, top)
	local note = T.Text(own, 13, "dim")
	note:SetPoint("TOPLEFT", 16, top - 40)
	note:SetSize(274, 64)
	note:SetWordWrap(true)
	note:SetJustifyV("TOP")
	local function preview()
		local _, text = ns.Driver.Greeting({ name = ns.Me(), price = ns.GetFor("price", ns.Driver.Services()[1] or "summon") }):match("^(/w %S+) (.*)$")
		note:SetText(ns.L.GREET_HOW .. "\n" .. text)
	end
	e:SetScript("OnTextChanged", function(self, user)
		self.hint:SetShown(self:GetText() == "")
		if user then ns.Set("greetText", self:GetText():find("%S") and self:GetText() or nil) end
		preview()
	end)
	e:SetScript("OnEnterPressed", e.ClearFocus)
	rows[#rows + 1] = function() if not e:HasFocus() then e:SetText(ns.Get("greetText") or "") end end
	local app = seg.APP.page
	local y = column(app, APP) - 10
	T.Button(app, 138, 32, ns.L.BTN_REPORT, "dark", ns.Report):SetPoint("TOPLEFT", 12, y)
	T.Button(app, 138, 32, ns.L.BTN_UNBLOCK, "dark", function(self)
		MenuUtil.CreateContextMenu(self, function(_, root)
			root:CreateTitle(ns.L.BTN_UNBLOCK)
			for key, b in pairs(ns.db.block) do root:CreateButton(b.name or key, function() ns.Block.Set(key, nil) end) end
		end)
	end):SetPoint("TOPLEFT", 156, y)
	local fair = T.Text(app, 14, "dim")
	fair:SetPoint("TOPLEFT", 16, y - 44)
	fair:SetSize(274, 72)
	fair:SetWordWrap(true)
	fair:SetJustifyV("TOP")
	fair:SetText(ns.L.FAIR)
end, function()
	for _, fn in ipairs(rows) do fn() end
	for id, b in pairs(seg) do
		b.on = at == id
		b:Paint()
		b.page:SetShown(b.on)
	end
	ns.Window.Count(ns.VERSION)
end)
