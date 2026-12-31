-- Taxis on the world map: one icon per place where someone is offering right now. A click opens the booking to it.
local _, ns = ...
local pins, layer = {}, nil

-- Position of a place on a parent map
local function project(place, map)
	if place.map == map then return place.x, place.y end
	local cont, world = ns.Call(C_Map.GetWorldPosFromMapPos, place.map, CreateVector2D(place.x, place.y))
	if not cont then return end
	local _, pos = ns.Call(C_Map.GetMapPosFromWorldPos, cont, world, map)
	if type(pos) == "table" and pos.GetXY then
		local x, y = pos:GetXY()
		if x > 0 and x < 1 and y > 0 and y < 1 then return x, y end
	end
end
local function pin(i)
	if pins[i] then return pins[i] end
	---@type table a button plus place, count and best, set in update
	local b = CreateFrame("Button", nil, layer)
	b:SetSize(26, 26)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexture(ns.Theme.ART .. "taxi.tga")
	b.icon:SetAllPoints()
	b.n = ns.Theme.Text(b, 14, "cream", true, "CENTER")
	b.n:SetPoint("TOP", b, "BOTTOM", 0, 4)
	b:SetScript("OnClick", function()
		ns.Window.Show("ride")
		ns.Book.Pick("ride", b.place)
	end)
	b:SetScript("OnEnter", function()
		GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
		GameTooltip:SetText(b.place.label, 1, .82, 0)
		GameTooltip:AddLine(ns.T("PIN_TIP", b.count, ns.Money(b.best)), 1, .91, .72)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	pins[i] = b
	return b
end
local function update()
	if not layer then return end
	for _, b in ipairs(pins) do b:Hide() end
	if not WorldMapFrame:IsShown() or not ns.Get("mapPins") then return end
	local map = ns.Call(WorldMapFrame.GetMapID, WorldMapFrame)
	local info = map and ns.Call(C_Map.GetMapInfo, map)
	if not info or info.mapType < 2 then return end
	local by = {}
	for _, o in ipairs((ns.Directory.List("summon"))) do
		if o.place and o.state ~= "paused" then
			local e = by[o.place.id] or { place = o.place, n = 0, best = o.price }
			e.n, e.best = e.n + 1, math.min(e.best, o.price)
			by[o.place.id] = e
		end
	end
	local i, w, h = 0, layer:GetWidth(), layer:GetHeight()
	for _, e in pairs(by) do
		local x, y = project(e.place, map)
		if x then
			i = i + 1
			local b = pin(i)
			b.place, b.count, b.best = e.place, e.n, e.best
			b.n:SetText(e.n > 1 and e.n or "")
			b:ClearAllPoints()
			b:SetPoint("CENTER", layer, "TOPLEFT", x * w, -y * h)
			b:Show()
		end
	end
end
ns.Listen("READY", function()
	if not WorldMapFrame then return end
	local canvas = ns.Call(WorldMapFrame.GetCanvas, WorldMapFrame)
	if not canvas then return end
	layer = CreateFrame("Frame", nil, canvas)
	layer:SetAllPoints()
	layer:SetFrameLevel(2000)
	-- The map has sizes of its own: icons stay the same size when zooming.
	local since, last = 0, nil
	layer:SetScript("OnUpdate", function(_, dt)
		since = since + dt
		local map = ns.Call(WorldMapFrame.GetMapID, WorldMapFrame)
		if map == last and since < 1 then return end
		since, last = 0, map
		local s = ns.Call(WorldMapFrame.GetCanvasScale, WorldMapFrame) or 1
		ns.Guard(update)
		for _, b in ipairs(pins) do b:SetSize(26 / s, 26 / s) b.n:SetScale(1 / s) end
	end)
	WorldMapFrame:HookScript("OnShow", function() ns.Net.Look() end)
end)
