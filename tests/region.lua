-- Nachgestellte Rahmen und Texturen
local Mock = {}
local function nop() end
local Region = {}
Region.__index = function(t, k)
	local v = Region[k]
	if k == "SetColorTexture" and t.kind ~= "texture" then return nil end
	if v == nil and type(k) == "string" and k:match("^[A-Z]") then
		error("Methode im Nachbau unbekannt: " .. k, 2)
	end
	return v
end

for _, n in ipairs({ "SetSnapToPixelGrid", "SetTexelSnappingBias", "SetToplevel", "SetClampRectInsets", "SetClampedToScreen",
	"EnableMouse", "SetMovable", "RegisterForDrag", "RegisterForClicks", "StartMoving", "StopMovingOrSizing",
	"SetShadowOffset", "SetShadowColor", "SetOwner", "AddLine", "SetVertTile", "SetAutoFocus", "SetTextInsets", "SetMaxLetters", "SetMultiLine",
	"HighlightText", "EnableMouseWheel" }) do
	Region[n] = nop
end

function Region:SetPoint(point, rel, relPoint, x, y)
	if type(rel) == "number" then
		rel, relPoint, x, y = nil, nil, rel, relPoint
	elseif type(relPoint) == "number" then
		relPoint, x, y = nil, relPoint, x
	end
	self.points[point] = { rel or self.parent, relPoint or point, x or 0, y or 0 }
	self.firstPoint = self.firstPoint or point
end
function Region:ClearAllPoints() self.points, self.firstPoint = {}, nil end
function Region:SetAllPoints() self:SetPoint("TOPLEFT") self:SetPoint("BOTTOMRIGHT") end
function Region:GetPoint()
	local p = self.points[self.firstPoint]
	return self.firstPoint, p[1], p[2], p[3], p[4]
end
function Region:SetSize(w, h) self.w, self.h = w, h end
function Region:SetWidth(w) self.w = w end
function Region:SetHeight(h) self.h = h end
function Region:GetWidth() return self.w or 0 end
function Region:GetHeight() return self.h or 0 end
function Region:GetLeft() return 0 end
function Region:GetBottom() return 0 end
function Region:SetScale(s) assert(s > 0) self.scale = s end
function Region:SetIgnoreParentScale(v) self.ignoreScale = v end
function Region:GetEffectiveScale() return 1 end
function Region:GetCenter() return 0, 0 end
function Region:SetFrameLevel(l) self.level = l end
function Region:GetFrameLevel() return self.level end
function Region:SetClipsChildren(v) self.clips = v end
function Region:GetID() return 77 end
local function visible(r)
	while r do
		if not r.shown then return false end
		r = r.parent
	end
	return true
end
Mock.visible = visible
function Region:IsShown() return self.shown end
function Region:IsVisible() return visible(self) end
function Region:Show()
	local was = self.shown
	self.shown = true
	if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Region:Hide()
	local was = self.shown
	self.shown = false
	if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Region:SetShown(v) if v then self:Show() else self:Hide() end end
function Region:SetScript(n, fn) self.scripts[n] = fn end
function Region:RegisterEvent(e) self.events[e] = true end
function Region:EnableKeyboard(v)
	assert(not self.client.combat, "EnableKeyboard im Kampf ist gesperrt")
	self.keyboard = v
end
function Region:SetPropagateKeyboardInput(v)
	assert(not self.client.combat, "SetPropagateKeyboardInput im Kampf ist gesperrt")
	self.propagate = v
end
function Region:SetTexture(f, _, _, filter) self.file, self.filter, self.color = f, filter, nil return true end
function Region:SetColorTexture(r, g, b, a) self.color, self.file = { r, g, b, a or 1 }, nil end
function Region:SetTexCoord(l, r, t, b) self.coord = { l, r, t, b } end
function Region:SetDrawLayer(l, s) self.layer, self.sub = l, s end
function Region:SetFont(f, s) assert(f and s > 0) self.font, self.size = f, s return true end
function Region:SetFontObject(o) self.font, self.size = o.font, o.size end
function Region:SetText(t)
	assert(self.font or self.template or self.kind == "frame", "Text ohne Schrift")
	self.text = t and tostring(t) or ""
	if self.type == "EditBox" and self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, false) end
end
function Region:HookScript(n, fn)
	local old = self.scripts[n]
	self.scripts[n] = function(...) if old then old(...) end fn(...) end
end
function Region:SetFrameStrata(v) self.strata = v end
function Region:SetWordWrap(v) self.wrap = v end
function Region:SetJustifyV(v) self.top = v == "TOP" end
function Region:SetHorizTile(v) self.tile = v end
function Region:SetAlpha(a) self.alpha = a end
function Region:SetVertexColor(r, g, b) self.tint = { r, g, b } end
function Region:SetAttribute(k, v)
	assert(not self.client.combat, "SetAttribute im Kampf ist gesperrt")
	self.attr = self.attr or {}
	self.attr[k] = v
end
function Region:Enable() self.disabled = false end
function Region:Disable() self.disabled = true end
function Region:IsEnabled() return not self.disabled end
function Region:SetFocus()
	if self.focus then return end
	self.focus = true
	if self.scripts.OnEditFocusGained then self.scripts.OnEditFocusGained(self) end
end
function Region:ClearFocus()
	if not self.focus then return end
	self.focus = false
	if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
end
function Region:IsMouseOver() return self.over or false end
function Region:HasFocus() return self.focus or false end
function Region:GetText() return self.text end
function Region:SetTextColor(r, g, b) self.textColor = { r, g, b } end
function Region:SetJustifyH(j) self.justify = j end
function Region:GetStringWidth()
	local plain = (self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	local _, n = plain:gsub("[^\128-\191]", "")
	return n * (self.size or 12) * 0.47
end
function Region:SetChecked(v) self.checked = v end
function Region:GetChecked() return self.checked end

local function region(client, kind, parent, layer, sub)
	local r = setmetatable({ client = client, kind = kind, parent = parent, points = {}, scripts = {}, events = {},
		shown = true, layer = layer, sub = sub or 0, level = parent and parent.level and parent.level + 1 or 0 }, Region)
	client.regions[#client.regions + 1] = r
	r.order = #client.regions
	return r
end
function Region:CreateTexture(_, layer, _, sub) return region(self.client, "texture", self, layer or "ARTWORK", sub) end
function Region:CreateFontString(_, layer, template)
	local f = region(self.client, "text", self, layer or "ARTWORK")
	f.template = template
	return f
end

Mock.region, Mock.class = region, Region
return Mock
