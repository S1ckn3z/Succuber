-- Knopf an der Minikarte und Eintrag im Addon-Menü des Spiels.
local _, ns = ...
local b
local function place()
	local a = math.rad(ns.Get("minimapAngle"))
	local r = Minimap:GetWidth() / 2 + 8
	b:ClearAllPoints()
	b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end
-- Links die Fahrgastseite, rechts die Fahrerseite. Ist sie schon offen, schließt derselbe Klick das Handy.
local function click(_, button)
	local page = button == "RightButton" and "drive" or "ride"
	if ns.Window.IsOpen() and ns.Window.current == page then ns.Window.Toggle() else ns.Window.Show(page) end
end
local function tooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
	GameTooltip:SetText("Succuber", 1, .82, 0)
	GameTooltip:AddLine(ns.L.MINIMAP_TIP, 1, .91, .72, true)
	GameTooltip:Show()
end
ns.Listen("READY", function()
	b = CreateFrame("Button", "SuccuberMinimapButton", Minimap)
	b:SetSize(32, 32)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	local t = b:CreateTexture(nil, "ARTWORK")
	t:SetTexture(ns.Theme.ART .. "icon.tga")
	t:SetAllPoints()
	b:SetScript("OnClick", click)
	b:SetScript("OnEnter", tooltip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local x, y = GetCursorPosition()
			local mx, my = Minimap:GetCenter()
			local s = Minimap:GetEffectiveScale()
			ns.db.settings.minimapAngle = math.deg(math.atan2(y / s - my, x / s - mx)) % 360
			place()
		end)
	end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	place()
	b:SetShown(ns.Get("minimap"))
	ns.Listen("SETTING", function(key) if key == "minimap" then b:SetShown(ns.Get("minimap")) end end)
	if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
		ns.Call(AddonCompartmentFrame.RegisterAddon, AddonCompartmentFrame, { text = "Succuber", icon = ns.Theme.ART .. "icon.tga", notCheckable = true,
			func = function(_, info) click(nil, type(info) == "table" and info.buttonName or "LeftButton") end })
	end
end)
