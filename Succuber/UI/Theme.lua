-- Aussehen: Farben, Schrift und wenige Bausteine. Alles andere im Fenster besteht daraus.
local _, ns = ...
local T = {}
ns.Theme = T
T.C = { yellow = { .965, .725, .04 }, ink = { .11, .04, .05 }, wine = { .227, .043, .086 }, deep = { .133, .02, .047 }, night = { .086, .012, .03 },
	cream = { 1, .914, .722 }, dim = { .76, .6, .5 }, red = { .557, .06, .153 }, glow = { 1, .353, .212 }, green = { .56, .82, .3 } }
local DIR = "Interface\\AddOns\\Succuber\\"
T.ART = DIR .. "Art\\"

-- Eigene Schrift für lateinische Buchstaben, für alle anderen Schriften die des Spiels.
local LATIN = { enUS = true, deDE = true, esES = true, frFR = true, itIT = true, ptBR = true }
local FILE = { [false] = DIR .. "Fonts\\SairaCondensed-SemiBold.ttf", [true] = DIR .. "Fonts\\SairaCondensed-ExtraBold.ttf" }
local fonts = {}
local function font(size, bold)
	local id = size .. (bold and "b" or "")
	if fonts[id] then return fonts[id] end
	local file, game = FILE[bold or false], STANDARD_TEXT_FONT
	if not LATIN[ns.locale] then file = game end
	if CreateFontFamily then
		local ok, f = pcall(CreateFontFamily, "SuccuberFont" .. id, {
			{ alphabet = "roman", file = file, height = size, flags = "" },
			{ alphabet = "korean", file = "Fonts\\2002.TTF", height = size, flags = "" },
			{ alphabet = "russian", file = "Fonts\\FRIZQT___CYR.TTF", height = size, flags = "" },
			{ alphabet = "simplifiedchinese", file = "Fonts\\ARKai_T.ttf", height = size, flags = "" },
			{ alphabet = "traditionalchinese", file = "Fonts\\blei00d.TTF", height = size, flags = "" } })
		if ok and f then fonts[id] = f return f end
	end
	local f = CreateFont("SuccuberFont" .. id)
	f:SetFont(file, size, "")
	fonts[id] = f
	return f
end

function T.Fill(parent, color, layer, alpha)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND")
	local c = T.C[color]
	t:SetColorTexture(c[1], c[2], c[3], alpha or 1)
	return t
end
-- Fläche mit runden Ecken: vier Viertelscheiben und drei Rechtecke. flat = unten eckig.
local Round = {}
Round.__index = Round
function Round:SetAlpha(a) for _, t in ipairs(self.parts) do t:SetAlpha(a) end end
function Round:SetShown(v) for _, t in ipairs(self.parts) do t:SetShown(v) end end
function Round:Color(c, alpha)
	for i, t in ipairs(self.parts) do
		if i <= self.corners then t:SetVertexColor(c[1], c[2], c[3]) t:SetAlpha(alpha) else t:SetColorTexture(c[1], c[2], c[3], alpha) end
	end
end
local EDGE = { { "TOPLEFT", 0, .5, 0, .5 }, { "TOPRIGHT", .5, 1, 0, .5 }, { "BOTTOMLEFT", 0, .5, .5, 1 }, { "BOTTOMRIGHT", .5, 1, .5, 1 } }
function T.Round(parent, color, r, layer, flat)
	local o = setmetatable({ parts = {}, corners = flat and 2 or 4 }, Round)
	layer = layer or "BACKGROUND"
	for i = 1, o.corners do
		local e = EDGE[i]
		local t = parent:CreateTexture(nil, layer)
		t:SetTexture(T.ART .. "round.tga")
		t:SetTexCoord(e[2], e[3], e[4], e[5])
		t:SetSize(r, r)
		t:SetPoint(e[1])
		o.parts[i] = t
	end
	local low = flat and 0 or r
	for i, at in ipairs({ { r, 0, -r, 0 }, { 0, -r, false, low }, { false, -r, 0, low } }) do
		local t = parent:CreateTexture(nil, layer)
		if i == 1 then
			t:SetPoint("TOPLEFT", at[1], 0)
			t:SetPoint("BOTTOMRIGHT", at[3], 0)
		else
			local side = i == 2 and "LEFT" or "RIGHT"
			t:SetPoint("TOP" .. side, 0, at[2])
			t:SetPoint("BOTTOM" .. side, 0, at[4])
			t:SetWidth(r)
		end
		o.parts[#o.parts + 1] = t
	end
	T.Color(o, color)
	return o
end
function T.Color(t, color, alpha)
	local c = T.C[color]
	if t.parts then return t:Color(c, alpha or 1) end
	if t.SetColorTexture then t:SetColorTexture(c[1], c[2], c[3], alpha or 1) else t:SetTextColor(c[1], c[2], c[3], alpha or 1) end
end
function T.Text(parent, size, color, bold, justify)
	local f = parent:CreateFontString(nil, "OVERLAY")
	f:SetFontObject(font(size, bold))
	f:SetJustifyH(justify or "LEFT")
	f:SetWordWrap(false)
	T.Color(f, color or "cream")
	return f
end
function T.Icon(parent, file, size, color)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetTexture(T.ART .. file .. ".tga")
	t:SetSize(size, size)
	if color then local c = T.C[color] t:SetVertexColor(c[1], c[2], c[3]) end
	return t
end
function T.Checker(parent, height)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetTexture(T.ART .. "checker.tga", "REPEAT", "REPEAT")
	t:SetHorizTile(true)
	t:SetVertTile(true)
	t:SetHeight(height)
	return t
end
local function tip(self)
	if not self.tip then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(self.tip, 1, .82, 0, 1, true)
	GameTooltip:Show()
end
function T.Tip(frame, text)
	frame.tip = text
	frame:HookScript("OnEnter", tip)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- style: "main" gelb, "dark" dunkel, "soft" dunkel auf Schwarz, "ghost" nur Text, "mark" nur Text auf Gelb
function T.Button(parent, w, h, label, style, onClick, size)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	b.bg = T.Round(b, "deep", h >= 40 and 14 or h / 2)
	b.label = T.Text(b, size or h >= 40 and 20 or 15, "ink", style == "main", "CENTER")
	b.label:SetPoint("LEFT", 5, 0)
	b.label:SetPoint("RIGHT", -5, 0)
	function b:Paint()
		local off = not self:IsEnabled()
		if style == "main" then
			T.Color(self.bg, off and "red" or self.over and "cream" or "yellow", off and .45 or 1)
			T.Color(self.label, off and "dim" or "ink")
		elseif style == "dark" or style == "soft" then
			T.Color(self.bg, self.on and "yellow" or self.over and "red" or style == "soft" and "wine" or "deep")
			T.Color(self.label, off and "dim" or self.on and "ink" or "cream")
		else
			T.Color(self.bg, "deep", 0)
			T.Color(self.label, style == "mark" and (self.over and "red" or "ink") or self.over and "yellow" or "dim")
		end
	end
	function b:Text(t) self.label:SetText(t) end
	function b:Enable2(v) if v then self:Enable() else self:Disable() end self:Paint() end
	b:SetScript("OnEnter", function(self) self.over = true self:Paint() end)
	b:SetScript("OnLeave", function(self) self.over = false self:Paint() end)
	b:SetScript("OnClick", function(self, ...) ns.Guard(onClick, self, ...) end)
	b:Text(label or "")
	b:Paint()
	return b
end

-- e.keep: Fläche, die zum Feld gehört. Jeder andere Klick gibt die Tastatur wieder frei.
function T.Edit(parent, w, h, hint, size, max)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(w, h)
	e:SetAutoFocus(false)
	e:SetFontObject(font(size or 18))
	e:SetTextInsets(14, 14, 0, 0)
	e:SetMaxLetters(max or 40)
	T.Color(e, "cream")
	T.Round(e, "deep", h / 2)
	e.hint = T.Text(e, size or 18, "dim")
	e.hint:SetPoint("LEFT", 14, 0)
	e.hint:SetPoint("RIGHT", -10, 0)
	e.hint:SetText(hint or "")
	e:SetScript("OnEscapePressed", e.ClearFocus)
	ns.On("GLOBAL_MOUSE_DOWN", function()
		if e:HasFocus() and not e:IsMouseOver() and not (e.keep and e.keep:IsMouseOver()) then e:ClearFocus() end
	end)
	return e
end

-- Zeilenliste aus Karten mit Mausrad. draw(row, eintrag) füllt eine Zeile.
function T.List(parent, w, rows, height, build, draw)
	local list = CreateFrame("Frame", nil, parent)
	list:SetSize(w, rows * height)
	list:EnableMouseWheel(true)
	list.rows, list.items, list.offset = {}, {}, 0
	for i = 1, rows do
		local r = CreateFrame("Button", nil, list)
		r:SetSize(w, height - 4)
		r:SetPoint("TOPLEFT", 0, -(i - 1) * height)
		r.bg = T.Round(r, "deep", 10)
		build(r)
		list.rows[i] = r
	end
	list.bar = T.Fill(list, "yellow", "ARTWORK")
	list.bar:SetWidth(3)
	function list:Refresh()
		local n = #self.items
		self.offset = math.max(0, math.min(self.offset, n - rows))
		for i, r in ipairs(self.rows) do
			local item = self.items[i + self.offset]
			r.item = item
			r:SetShown(item ~= nil)
			if item then draw(r, item) end
		end
		self.bar:SetShown(n > rows)
		if n > rows then
			local size = rows * height
			self.bar:ClearAllPoints()
			self.bar:SetHeight(math.max(12, size * rows / n))
			self.bar:SetPoint("TOPRIGHT", 7, -(size - math.max(12, size * rows / n)) * self.offset / (n - rows))
		end
	end
	function list:Set(items) self.items = items self:Refresh() end
	function list:Roll(delta) self.offset = self.offset - delta self:Refresh() end
	list:SetScript("OnMouseWheel", list.Roll)
	return list
end

-- Schalter wie am Handy
function T.Switch(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(44, 24)
	b.bg = T.Round(b, "deep", 12)
	b.knob = CreateFrame("Frame", nil, b)
	b.knob:SetSize(18, 18)
	b.dot = T.Round(b.knob, "cream", 9, "ARTWORK")
	function b:Set(on)
		T.Color(self.bg, on and "yellow" or "deep")
		T.Color(self.dot, on and "ink" or "dim")
		self.knob:ClearAllPoints()
		self.knob:SetPoint("LEFT", on and 23 or 3, 0)
	end
	b:SetScript("OnClick", function(self, ...) ns.Guard(onClick, self, ...) end)
	return b
end

-- Taxameter: die Zahl läuft zum neuen Betrag, statt zu springen.
function T.Digits(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f.text = T.Text(f, size, "glow", true)
	f.text:SetPoint("LEFT")
	f.amount, f.goal = 0, 0
	local function put() f.text:SetText(ns.Money(math.floor(f.amount / 100) * 100, true)) end
	local function step(self, dt)
		local gap = self.goal - self.amount
		if math.abs(gap) < 200 then self.amount = self.goal self:SetScript("OnUpdate", nil) else self.amount = self.amount + gap * math.min(1, dt * 9) end
		put()
	end
	function f:Set(copper, instant)
		self.goal = copper or 0
		if instant or not ns.Get("motion") then self.amount = self.goal self:SetScript("OnUpdate", nil) put() elseif self.goal ~= self.amount then self:SetScript("OnUpdate", step) else put() end
	end
	return f
end
