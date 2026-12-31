-- Das Handy: Gehäuse mit Hörnern, Statusleiste, Kopf, Inhalt und App-Leiste.
local _, ns = ...
local T = ns.Theme
local Window = { pages = {}, W = 330, H = 640 }
ns.Window = Window
local f
local EDGE = 12 -- Rand des Gehäuses um den Bildschirm
local TABS = { { "ride", "TAB_RIDE", "pin" }, { "services", "TAB_SERVICES", "mug" }, { "drive", "TAB_DRIVE", "wheel" },
	{ "history", "TAB_HISTORY", "receipt" }, { "settings", "TAB_SETTINGS", "gear" } }

-- Empfang: 0 kein Kanal, 1 beigetreten, 2 der Kanal lebt, 3 Fahrer gehört, 4 viele Fahrer
local function signal()
	local home, n = ns.Channels.Home("open"), ns.Directory.OpenCount()
	return n >= 5 and 4 or n > 0 and 3 or home and home.echoAt and 2 or home and home.inAt and 1 or 0
end
local function status()
	f.clock:SetText(date("%H:%M"))
	local n = signal()
	for i, bar in ipairs(f.bars) do bar:SetAlpha(i <= n and 1 or .25) end
end
local function build()
	f = CreateFrame("Frame", "SuccuberWindow", UIParent)
	f:SetSize(Window.W, Window.H)
	local p = ns.db.settings.phoneAt
	if p then f:SetPoint(p[1], UIParent, p[1], p[2], p[3]) else f:SetPoint("RIGHT", -220, 10) end
	f:SetScale(ns.Get("scale") / 100)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:SetClampRectInsets(0, 0, 40, 0)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, _, x, y = self:GetPoint()
		ns.db.settings.phoneAt = { point, x, y }
	end)
	local screen = T.Fill(f, "wine")
	screen:SetPoint("TOPLEFT", EDGE, -EDGE)
	screen:SetPoint("BOTTOMRIGHT", -EDGE, EDGE)
	local top = T.Fill(f, "yellow", "BORDER")
	top:SetPoint("TOPLEFT", EDGE, -EDGE)
	top:SetPoint("TOPRIGHT", -EDGE, -EDGE)
	top:SetHeight(62)
	local c = T.Checker(f, 8)
	c:SetPoint("TOPLEFT", EDGE, -EDGE - 62)
	c:SetPoint("TOPRIGHT", -EDGE, -EDGE - 62)
	-- Das Gehäuse liegt über allem und hat ein Loch mit runden Ecken. Es nimmt keine Klicks an.
	local case = CreateFrame("Frame", nil, f)
	case:SetPoint("TOPLEFT", 0, 40)
	case:SetPoint("BOTTOMRIGHT")
	case:SetFrameLevel(f:GetFrameLevel() + 40)
	local shell = case:CreateTexture(nil, "ARTWORK")
	shell:SetAllPoints()
	shell:SetTexture(T.ART .. "phone.tga")
	-- Statusleiste
	f.clock = T.Text(f, 13, "ink", true)
	f.clock:SetPoint("TOPLEFT", 36, -18)
	f.bars = {}
	for i = 1, 4 do
		local bar = T.Fill(f, "ink", "ARTWORK")
		bar:SetSize(4, 2 + i * 2.5)
		bar:SetPoint("BOTTOMLEFT", f, "TOPRIGHT", -62 + (i - 1) * 6, -31)
		f.bars[i] = bar
	end
	-- Kopf
	local cap = T.Icon(f, "cap", 30, "red")
	cap:SetPoint("TOPLEFT", 24, -40)
	local name = T.Text(f, 25, "ink", true)
	name:SetPoint("TOPLEFT", 60, -40)
	name:SetText("Succuber")
	f.count = T.Text(f, 14, "ink", false, "RIGHT")
	f.count:SetPoint("TOPRIGHT", -56, -47)
	f.count:SetWidth(118)
	-- Der Schließen-Knopf ist ein eigener, einfacher Knopf ganz oben: Er geht immer, auch wenn sonst etwas hakt.
	local x = CreateFrame("Button", nil, f)
	x:SetSize(32, 32)
	x:SetPoint("TOPRIGHT", -20, -39)
	x:SetFrameLevel(f:GetFrameLevel() + 50)
	x.label = T.Text(x, 26, "ink", true, "CENTER")
	x.label:SetPoint("CENTER")
	x.label:SetText("×")
	x:SetScript("OnClick", function() f:Hide() end)
	f.close = x
	-- App-Leiste
	local bar = T.Fill(f, "night", "BORDER")
	bar:SetPoint("BOTTOMLEFT", EDGE, EDGE)
	bar:SetPoint("BOTTOMRIGHT", -EDGE, EDGE)
	bar:SetHeight(56)
	f.tabs = {}
	for i, t in ipairs(TABS) do
		local b = CreateFrame("Button", nil, f)
		b:SetSize(59, 52)
		b:SetPoint("BOTTOMLEFT", EDGE + 5.5 + (i - 1) * 59, EDGE + 3)
		b.icon = T.Icon(b, t[3], 22, "dim")
		b.icon:SetPoint("TOP", 0, -5)
		b.label = T.Text(b, 11.5, "dim", false, "CENTER")
		b.label:SetPoint("TOP", 0, -30)
		b.label:SetWidth(60)
		b.label:SetText(ns.L[t[2]])
		b:SetScript("OnClick", function() Window.Show(t[1]) end)
		b:SetScript("OnEnter", function(self) self.icon:SetAlpha(1) self.label:SetAlpha(1) end)
		b:SetScript("OnLeave", function(self) self:Paint() end)
		function b:Paint()
			local on = Window.current == t[1]
			local col = T.C[on and "yellow" or "cream"]
			self.icon:SetVertexColor(col[1], col[2], col[3])
			T.Color(self.label, on and "yellow" or "cream")
			self.icon:SetAlpha(on and 1 or .55)
			self.label:SetAlpha(on and 1 or .7)
		end
		f.tabs[t[1]] = b
	end
	f:SetScript("OnShow", function() ns.Net.Look() status() end)
	tinsert(UISpecialFrames, "SuccuberWindow")
	f:Hide()
end
function Window.Page(id, make, refresh)
	Window.pages[id] = { make = make, refresh = refresh }
end
function Window.IsOpen() return f and f:IsShown() or false end
function Window.Refresh()
	if not Window.IsOpen() then return end
	local p = Window.pages[Window.current]
	if p and p.frame then ns.Guard(p.refresh, p.frame) end
	status()
end
function Window.Show(id)
	if not f then build() end
	id = id or Window.current or (ns.Driver.open and "drive" or "ride")
	Window.current = id
	for k, p in pairs(Window.pages) do
		if k == id and not p.frame then
			p.frame = CreateFrame("Frame", nil, f)
			p.frame:SetPoint("TOPLEFT", EDGE, -EDGE - 70)
			p.frame:SetPoint("BOTTOMRIGHT", -EDGE, EDGE + 56)
			ns.Guard(p.make, p.frame)
		end
		if p.frame then p.frame:SetShown(k == id) end
	end
	for _, b in pairs(f.tabs) do b:Paint() end
	f:Show()
	Window.Refresh()
	if id == "drive" then ns.Meter.Reveal() end
end
function Window.Toggle() if Window.IsOpen() then f:Hide() else Window.Show() end end
function Window.Count(text) if f then f.count:SetText(text or "") end end
function Window.Frame() return f end

local queued
local function later()
	if queued then return end
	queued = true
	ns.After(0.15, function() queued = false Window.Refresh() end)
end
for _, m in ipairs({ "OFFERS", "RIDE", "DRIVE", "HISTORY", "BLOCK", "SETTING", "TRADE_LOOK" }) do ns.Listen(m, later) end
ns.Listen("SETTING", function(key) if key == "scale" and f then f:SetScale(ns.Get("scale") / 100) end end)
ns.Every(1, function()
	if ns.Rider.Active() then Window.Refresh() elseif Window.IsOpen() then status() end
end)

SLASH_SUCCUBER1, SLASH_SUCCUBER2 = "/suc", "/succuber"
SlashCmdList.SUCCUBER = function(msg)
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = cmd:lower()
	if cmd == "sos" then
		ns.Net.Look()
		local ok, why = ns.Rider.Sos(rest)
		if not ok then ns.Print(ns.L["FAIL_" .. (why or "none"):upper()]) end
		Window.Show("ride")
	elseif cmd == "cancel" then ns.Rider.Cancel()
	elseif cmd == "drive" then Window.Show("drive")
	elseif cmd == "report" then ns.Report()
	elseif cmd == "help" then ns.Print(ns.L.HELP)
	elseif cmd ~= "" then
		local p = ns.Places.Search(msg, 1)[1]
		Window.Show("ride")
		if p then ns.Book.Pick("ride", p) end
	else Window.Toggle() end
end
