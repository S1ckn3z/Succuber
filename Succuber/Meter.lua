-- Der schwebende Taxameter: ein Knopf für den jeweils nächsten Schritt des Fahrers.
-- Er erscheint erst, wenn ein Fahrgast da ist. Das × blendet ihn für die jetzigen Fahrgäste aus.
-- Er ist geschützt (er zielt und zaubert). Deshalb hängt er nicht am Fenster und ändert sich nie im Kampf.
local _, ns = ...
local Meter = {}
ns.Meter = Meter
local b, T
local away = setmetatable({}, { __mode = "k" }) -- Fahrgäste, für die der Taxameter weggeklickt wurde
local HINT = { WARN_OFFLINE = true, WARN_DEAD = true, WARN_NOSHARD = true, WARN_HELPERS = true, WARN_MOUNT = true }

-- Kleine Knöpfe rechts unten. Sie sind nicht geschützt und gehen auch im Kampf.
local function small(x, tip, onClick)
	local k = CreateFrame("Button", nil, b)
	k:SetSize(24, 24)
	k:SetPoint("TOPRIGHT", x, -46)
	k:SetFrameLevel(b:GetFrameLevel() + 5)
	T.Round(k, "wine", 12)
	k.over = T.Fill(k, "yellow", "HIGHLIGHT", .25)
	k.over:SetPoint("TOPLEFT", 5, -5)
	k.over:SetPoint("BOTTOMRIGHT", -5, 5)
	T.Tip(k, tip)
	k:SetScript("OnClick", function() ns.Guard(onClick) end)
	return k
end
local function build()
	T = ns.Theme
	b = CreateFrame("Button", "SuccuberMeter", UIParent, "SecureActionButtonTemplate")
	b:SetSize(270, 84)
	local p = ns.db.settings.meterAt
	if p then b:SetPoint(p[1], UIParent, p[1], p[2], p[3]) else b:SetPoint("CENTER", 0, -250) end
	b:SetMovable(true)
	b:SetClampedToScreen(true)
	b:RegisterForClicks("LeftButtonUp")
	b:RegisterForDrag("RightButton")
	b:SetAttribute("type", "macro")
	b:SetAttribute("useOnKeyDown", false)
	b:SetFrameStrata("MEDIUM")
	T.Round(b, "yellow", 18)
	local inner = CreateFrame("Frame", nil, b)
	inner:SetPoint("TOPLEFT", 3, -3)
	inner:SetPoint("BOTTOMRIGHT", -3, 3)
	inner:SetFrameLevel(b:GetFrameLevel())
	T.Round(inner, "night", 15, "BORDER")
	local c = T.Checker(b, 6)
	c:SetPoint("BOTTOMLEFT", 18, 6)
	c:SetPoint("BOTTOMRIGHT", -18, 6)
	b.act = T.Text(b, 22, "yellow", true)
	b.act:SetPoint("TOPLEFT", 14, -8)
	b.act:SetPoint("RIGHT", -84, 0)
	b.who = T.Text(b, 15, "cream")
	b.who:SetPoint("TOPLEFT", 14, -34)
	b.who:SetPoint("RIGHT", -84, 0)
	b.warn = T.Text(b, 13, "glow")
	b.warn:SetPoint("TOPLEFT", 14, -52)
	b.warn:SetPoint("RIGHT", -68, 0)
	b.sum = T.Digits(b, 30)
	b.sum:SetSize(70, 34)
	b.sum:SetPoint("TOPRIGHT", -10, -10)
	b.sum.text:ClearAllPoints()
	b.sum.text:SetPoint("RIGHT")
	b.sum.text:SetJustifyH("RIGHT")
	b.over = T.Fill(b, "yellow", "HIGHLIGHT", .12)
	b.over:SetPoint("TOPLEFT", 10, -4)
	b.over:SetPoint("BOTTOMRIGHT", -10, 4)
	b.phone = small(-38, ns.L.METER_PHONE, function()
		if ns.Window.IsOpen() then ns.Window.Toggle() else ns.Window.Show("drive") end
	end)
	local case = T.Fill(b.phone, "cream", "ARTWORK")
	case:SetSize(9, 15)
	case:SetPoint("CENTER")
	local screen = T.Fill(b.phone, "wine", "OVERLAY")
	screen:SetSize(6, 9)
	screen:SetPoint("CENTER", 0, 1)
	b.close = small(-10, ns.L.METER_HIDE, Meter.Hide)
	local cross = T.Text(b.close, 20, "cream", true, "CENTER")
	cross:SetPoint("CENTER")
	cross:SetText("×")
	T.Tip(b, ns.L.METER_TIP)
	b:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
	b:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, _, x, y = self:GetPoint()
		ns.db.settings.meterAt = { point, x, y }
	end)
	b:HookScript("PostClick", function(self)
		if self.plan and not InCombatLockdown() then
			ns.Guard(ns.Driver.After, self.plan)
			ns.After(0.1, Meter.Refresh)
		end
	end)
	b:Hide()
end

-- Weg, bis ein neuer Fahrgast kommt oder die Fahrerseite geöffnet wird. Im Kampf verschwindet er erst danach.
function Meter.Hide()
	for _, r in ipairs(ns.Driver.queue) do away[r] = true end
	Meter.Refresh()
end
function Meter.Reveal()
	for r in pairs(away) do away[r] = nil end
	Meter.Refresh()
end
local function wanted()
	for _, r in ipairs(ns.Driver.queue) do if not away[r] then return true end end
	return false
end
function Meter.Refresh()
	if not b or InCombatLockdown() then return end
	local plan = wanted() and ns.Driver.Next() or nil
	b.plan = plan
	b:SetShown(plan ~= nil)
	b:SetAttribute("type", plan and plan.click and "click" or "macro")
	b:SetAttribute("clickbutton", plan and plan.click)
	b:SetAttribute("macrotext", plan and plan.macro or "")
	if not plan then return end
	local r = plan.rider
	b.act:SetText(ns.L["ACT_" .. plan.act:upper()])
	local place = r and ns.Places.Exact(r.dest)
	b.who:SetText(r and r.name .. "  " .. (place and place.label or r.dest) or ns.L["STATE_" .. ns.Driver.State():upper()])
	b.warn:SetText(plan.warn and HINT[plan.warn] and ns.L[plan.warn] or "")
	b.sum:Set(r and r.price - r.paid > 0 and r.price - r.paid or ns.Driver.earned)
end
ns.Listen("READY", function()
	if #ns.Driver.Services() == 0 then return end
	build()
	for _, m in ipairs({ "DRIVE", "TRADE_LOOK", "SETTING" }) do ns.Listen(m, Meter.Refresh) end
end)
-- Kurz bevor der Kampf den Knopf sperrt: Makro leeren, damit ein Klick im Kampf nichts tut.
ns.On("PLAYER_REGEN_DISABLED", function()
	if b then
		b.plan = nil
		b:SetAttribute("type", "macro")
		b:SetAttribute("macrotext", "")
		b.warn:SetText(ns.L.WARN_COMBAT)
	end
end)
ns.On("PLAYER_REGEN_ENABLED", function() Meter.Refresh() end)
